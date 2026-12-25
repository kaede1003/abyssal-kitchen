extends RefCounted
## Local flight recorder and permanent fabrication knowledge. Discoveries
## are indexed by what the crew did, never by repetition count or elapsed time.
const TRACKS:=[
	["event/rescue","event/tune"],
	["event/fossil","event/pollinate","dish/shell"],
	["event/forge","event/jet","dish/smoke"],
	["event/cargo","event/lens","dish/ember"],
	["hunt/ram","hunt/bell","hunt/moth"]]
const TITLES:=["求救的频率","沉没的水道","地热的脉搏","封存的星光","穿岩的兽群","浅海的气压","风暴的航向","裂谷的坐标"]
const HINTS:=["护送灯雀，或敲响听潮古钟。","取化石、引蝶授粉，或送出月白蚌私房菜。","铸印、采浮空籽，或送出琥珀熏串。","送回冰卵、校准星镜，或端上火种宴。","追猎一种巢兽，或击败三种地层首领。",
	"救出船医，或修复灯盏峡的逆潮泵井。",
	"救出轮机师，或在黑潮港拦截驳船。",
	"救出瞭望员，或去灰脊岭缝合断层。"]
const SIGNALS:=[
	"从噪声中分离出遇险航标。发信人的编号，和你的一模一样。",
	"河床里埋着一艘救生艇。航行记录停在了明天。",
	"地下热泉每次跳动，天上的碎石带就会裂开一道缝。",
	"星镜把信号送回了昨天。提醒你躲开撞击的，正是返航后的你。",
	"兽群在震波到达前就开始转向。跟着它们的节拍，能找到安全的起飞窗口。",
	"气压曲线画出了第一条暗流。出发时，先让引擎顺流漂一段。",
	"涡轮的哨音补齐了风向。两次风暴的间隙，恰好容得下我们的船。",
	"两颗干扰星之间露出一线黑夜。把船头对准那里，今晚就能回家。"]
const CREW:=["doctor","engineer","lookout"]
const OPERATIONS:=["bellows","skiff","seam"]
const DEPTHS:=[28,92,184,294,238,108,212,336]
const ELITES:=["elite/26","elite/58","elite/92"]
const DRILLS:={2:0,4:1,6:2}
const EVENTS:=["rescue","tune","fossil","pollinate","forge","jet","cargo","lens"]
const HUNTS:=["ram","bell","moth"]


static func migrate(s:Dictionary)->void:
	var w:Dictionary=s.world
	if not w.has("atlas") or w.get("journey",false):return
	# Old geology remains in place. Previously earned departure rights
	# and partial M5 progress are credited only on the original migration.
	w.journey=true
	w.atlas.erase("star_fix")
	if w.atlas.required:w.atlas.legacy_credit=clampi((w.atlas.done.size()-int(w.atlas.done.has("0")))/3,0,5)


# A launch fix needs one bearing from each depth band. The extra contract
# lives only on the new crash atlas. Historic M4–M6 ships keep their permit.
static func size(s:Dictionary)->int:
	return TRACKS.size()+(CREW.size() if s.world.get("atlas",{}).get("star_fix",false) else 0)


static func solved(s:Dictionary,i:int)->bool:
	var a:Dictionary=s.world.get("atlas",{})
	if i>=TRACKS.size():
		var j:=i-TRACKS.size()
		return j<CREW.size() and (s.get("crew",{}).has(CREW[j]) or a.get("trials",{}).has(OPERATIONS[j]))
	if a.get("legacy_credit",0)>i:return true
	var marks:Dictionary=a.get("traces",{})
	if i==4 and marks.has_all(ELITES):return true
	for id in TRACKS[i]:
		if marks.has(id):return true
	return false


static func missing(s:Dictionary)->int:
	for i in size(s):
		if not solved(s,i):return i
	return -1


# Point to something reachable instead of always suggesting a late
# recovery before the winch and the drill can reach it.
static func recommended(s:Dictionary)->int:
	var depth:int=load("res://game/core/outfit.gd").depth_limit(s)
	var reach:int=Game.rope_range(int(s.gear.rope))
	for i in [0,1,5,2,6,3,7,4]:
		if i>=size(s) or solved(s,i):continue
		if i>=5 and s.repaired<[0,1,2][i-5]:continue
		if mini(depth,reach)>DEPTHS[i]:return i
	return missing(s)


static func blueprint(s:Dictionary,rank:int)->bool:
	if not DRILLS.has(rank) or not s.world.get("journey",false):return false
	for key in TRACKS[DRILLS[rank]]:
		if s.get("discoveries",{}).has(key):return true
	return false


static func bearing_recorded(s:Dictionary,i:int)->bool:
	return s.world.atlas.get("bearings",{}).has(str(i-TRACKS.size()))


static func collect(game,dinner:=false)->void:
	var s:Dictionary=game.s
	var w:Dictionary=s.world
	if not w.get("journey",false) or not w.has("atlas"):return
	var marks:Dictionary=w.atlas.get_or_add("traces",{})
	var before:=[]
	for i in size(s):
		# The field controllers already booked their survivors before this
		# debrief. Read the prior receipt to avoid losing the new message.
		before.append(solved(s,i) if i<TRACKS.size() else bearing_recorded(s,i))
	var found:=[]
	if dinner:
		for key in w.atlas.get("cookbook",{}).get("pages",{}):found.append("dish/"+key)
	else:
		for key in w.get("expeditions",{}):found.append("event/"+key)
		for key in w.get("hunt_marks",{}):
			found.append("hunt/"+key)
			# Only the fixed landing field contains the crash debris. Other
			# fields shuffle species, including their minimum equipment tier.
			if s.mode=="story" and w.district==0:
				w.atlas.get_or_add("wreckage",{})[key]=true
		if w.has("law_seed"):
			for family in w.atlas.get("law_discoveries",{}):found.append("law/"+family)
		for key in w.get("salvage",{}):found.append("harvest/"+key)
		for key in w.get("elites",{}):
			if w.elites[key]:found.append("elite/"+str(key))
		var ruins:Dictionary=w.get("sites",{}).get("progress",{})
		for key in ruins:
			if ruins[key].get("looted",false):found.append("ruin/"+key)
		if s.boss_dead:found.append("guardian/"+s.warden)
	for key in found:
		marks.get_or_add(key,s.day)
		if key.begins_with("law/") and not s.get("discoveries",{}).has(key):
			game.log_line("首次记录行星地质 · 舰载工艺 +3")
		s.get_or_add("discoveries",{}).get_or_add(key,s.seed_id)
	if s.mode=="story":
		for i in size(s):
			if not before[i] and solved(s,i):
				if i>=TRACKS.size():w.atlas.get_or_add("bearings",{})[str(i-TRACKS.size())]=s.day
				game.log_line(TITLES[i]+" · "+SIGNALS[i])
				game.notice("黑匣子 · "+TITLES[i])


static func valid_field(w:Dictionary)->bool:
	if not preload("res://game/core/crosscut.gd").valid(w):return false
	if not preload("res://game/world/assay.gd").valid(w):return false
	if not preload("res://game/core/planet_sky.gd").valid(w):return false
	if not preload("res://game/world/ruin_keepers.gd").valid(w):return false
	if not preload("res://game/core/inlays.gd").valid(w):return false
	if w.has("journey") and not w.journey is bool:return false
	if w.has("law_seed") and (not w.law_seed is int or w.law_seed<1):return false
	if not w.get("law_marks",{}) is Dictionary:return false
	for k in w.get("law_marks",{}):
		var spot:Variant=w.law_marks[k]
		if k not in ["0","1","2","3","4","5"]:return false
		if not spot is Array or spot.size()!=2 or not spot[0] is int or not spot[1] is int:return false
	if not w.get("air",{}) is Dictionary:return false
	if w.get("air",{}).has("springs"):
		var springs:Variant=w.air.springs
		if not springs is Dictionary or not springs.get("day") is int or springs.day<1:return false
		for category in ["bank","cuts","spills","launch"]:
			var cells:Variant=springs.get(category,{})
			if not cells is Dictionary:return false
			for value in cells.values():
				if not (value is int or value is float) or not is_finite(value):return false
				if category=="cuts" and (not value is int or value not in range(4)):return false
	for key in ["expeditions","hunt_marks"]:
		var store:Variant=w.get(key,{})
		if not store is Dictionary:return false
		for id in store:
			if id not in (EVENTS if key=="expeditions" else HUNTS) or not store[id] is int or store[id]<1:return false
	return true


static func known_key(key:String)->bool:
	if key.count("/")!=1:return false
	var id:=key.get_slice("/",1)
	match key.get_slice("/",0):
		"event":return id in EVENTS
		"hunt":return id in HUNTS
		"law":return id in ["0","1","2","3","4","5"]
		"dish":return id in preload("res://game/core/deep_chef.gd").IDS
		"elite":return key in ELITES
		"midboss":return id in ["tortoise","jelly","chronomoth","arachnid"]
		"relay":return id in ["s1_w","s1_c","s1_e","s2_w","s2_c","s2_e","s3_w","s3_c","s3_e","s4_w","s4_c","s4_e","s5_w","s5_c","s5_e"]
		"mech":return id in ["s1_lightroot","s2_sluice","s3_prism","s4_magrail","s5_altars"]
		"harvest":return id in ["pearls","antitoxin","cinder"]
		"guardian","ruin":
			var n:=int(id.substr(1))
			if key.begins_with("guardian/"):return n in range(1,17) and id=="B%03d"%n
			return n in range(1,33) and id=="R%03d"%n
	return false


static func valid(s:Dictionary)->bool:
	if not preload("res://game/core/rig.gd").valid(s):return false
	if not preload("res://game/world/ruin_keepers.gd").valid_save(s):return false
	if not valid_field(s.world) or s.world.get("law_seed",s.seed_id)!=s.seed_id:return false
	var a:Variant=s.world.get("atlas",{})
	if not a is Dictionary:return false
	if not a.get("star_fix",false) is bool or not a.get("bearings",{}) is Dictionary:return false
	if a.has("star_fix") and not a.get("required",false):return false
	for key in a.get("bearings",{}):
		if key not in ["0","1","2"] or not a.bearings[key] is int or a.bearings[key]<1:return false
		if not solved(s,TRACKS.size()+int(key)):return false
	if not a.get("law_discoveries",{}) is Dictionary:return false
	for key in a.get("law_discoveries",{}):
		if key not in ["0","1","2","3","4","5"] or not a.law_discoveries[key] is int or a.law_discoveries[key]<=0:return false
	var wreckage:Variant=a.get("wreckage",{})
	if not wreckage is Dictionary:return false
	for id in wreckage:
		if id not in HUNTS or not wreckage[id] is bool or not wreckage[id]:return false
		if not a.get("traces",{}) is Dictionary or not a.get("traces",{}).has("hunt/"+id):return false
	var credit:Variant=a.get("legacy_credit",0)
	if not credit is int or credit<0 or credit>5:return false
	if credit>0:
		if not a.get("required",false) or not a.get("done") is Dictionary:return false
		if credit*3>a.done.size()-int(a.done.has("0")):return false
	for store in [a.get("traces",{}),s.get("discoveries",{})]:
		if not store is Dictionary:return false
		for id in store:
			if not id is String or not known_key(id) or not store[id] is int or store[id]<1:return false
	return true
