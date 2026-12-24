extends RefCounted
## A blueprint stays with the current planet's atlas across district changes.
## Each unique material seats in a matching tool. No duplicate copies to farm.
const Keepers=preload("res://game/world/ruin_keepers.gd")
const NAMES:=["","萤髓","层纹钛","浮沙瓷","愈合树脂","石肺","虹珊瑚","云母翼","霜芯",
	"鲸滤膜","鸣晶刃","净蚀菌","莲蜡","雷瓷","古械棘轮","熔盾鳞","折星棱镜"]
const TARGET:=["","折叠背包","折叠背包","勘探服","医疗包","氧气瓶","氧气罐","喷气背包","勘探服",
	"氧气瓶","冲击钻","防毒面具","防毒面具","避雷针","喷气背包","隔热甲","随行探灯"]
const BONUS:=["","容量 +2","负重 +3 kg","坠落伤害 −25%","额外治疗 12","氧气上限 +12",
	"额外补氧 20","落地充能 +15%","生命上限 +8","水下耗氧 −20%","横向钻速 +20%",
	"毒雾耗氧 −25%","毒液耗氧 −20%","电弧伤害 −30%","喷气续航 +0.18 秒","熔岩伤害 −25%","照明半径 +15%"]
const TASK:=["","蛛丝里的灯","沉锤归位","沙下的瓷音","缝合树心","暗河换气","潮汐调色盘","拨动悬钟","解冻花弦",
	"随旗鱼潜航","回声凿壁","穿过假面","沼泽封蜡","避开雷隙","逆转螺旋","炉前取鳞","追回一秒"]
const PAY:=[{},{"crystal":2},{"chip":1},{"crystal":2},{"crystal":2,"chip":1},
	{"crystal":3},{"chip":2},{"crystal":3},{"chip":2},{"crystal":3},
	{"crystal":2,"chip":1},{"chip":2},{"crystal":2},{"chip":1},{"crystal":2},{"chip":1},{"relic":1}]
const LEDGER:="inlays"
const CARRY:="patterns"


static func enabled(s:Dictionary)->bool:
	var world:Dictionary=s.get("world",{})
	return world.get("continent",{}).has("relief") and world.has("atlas")


static func has(s:Dictionary,zone:int)->bool:
	return s.get("world",{}).get("atlas",{}).get(LEDGER,{}).has(str(zone))


static func pending(s:Dictionary,zone:int)->bool:
	return s.get("world",{}).get(CARRY,{}).has(str(zone))


static func jet_capacity(s:Dictionary,base:float)->float:
	return base+((.4 if tuned(s,14) else .18) if has(s,14) else 0.)


static func value(s:Dictionary,key:String,base:float)->float:
	match key:
		"volume":return base+(5 if tuned(s,1) else 2) if has(s,1) else base
		"weight":return base+(7 if tuned(s,2) else 3) if has(s,2) else base
		"oxygen":return base+(30 if tuned(s,5) else 12) if has(s,5) else base
		"hp":return base+(20 if tuned(s,8) else 8) if has(s,8) else base
	return base


static func deep_count(s:Dictionary)->int:
	var n:=0
	for record in s.get("world",{}).get("atlas",{}).get(LEDGER,{}).values():
		if record.depth>=101:n+=1
	return n


static func bit_hint(s:Dictionary,rank:int)->String:
	if rank<7 or rank>8 or not s.get("world",{}).get("atlas",{}).get("inlay_plan",false):return ""
	if s.get("mode","")!="story" or deep_count(s)>=rank-6:return ""
	if rank==7:
		var marks:Dictionary=s.get("discoveries",{})
		if s.get("story_quests",{}).has("story_s4_sanctum") or marks.has("event/lens") or marks.has("event/cargo"):return ""
		return "完成主线「古械圣殿密匙」，或深层镶片、校准星镜"
	return "" if s.world.atlas.get("chapters",{}).has("6") else "两种深层镶片，或修复余烬列车"


static func valid(w:Dictionary)->bool:
	var a:Variant=w.get("atlas",{})
	if not a is Dictionary or not a.get("inlay_plan",false) is bool:return false
	var seen:={}
	for table in [a.get(LEDGER,{}),w.get(CARRY,{})]:
		if not table is Dictionary or table.size()>16:return false
		for key in table:
			var row:Variant=table[key]
			if seen.has(key) or not row is Dictionary or not key is String:return false
			var zone:=Keepers.zone_of(row.get("room"))
			if not zone or str(zone)!=key or row.get("via") not in ["hunt","key"]:return false
			if not row.get("depth") is int or row.depth<1 or row.depth>192:return false
			if not row.get("district") is int or row.district<0 or row.district>=24:return false
			if not row.get("day") is int or row.day<1:return false
			seen[key]=true
	if a.has("tuned_inlay"):
		var z:Variant=a.tuned_inlay
		if not z is int or z<1 or z>16 or not a.get(LEDGER,{}).has(str(z)):return false
		if not a.get("traces",{}) is Dictionary or not a.get("chapters",{}) is Dictionary or not _done(a,z):return false
	return true


static func bank(game,dead:bool)->void:
	var s:Dictionary=game.s
	var w:Dictionary=s.world
	var cargo:Dictionary=w.get(CARRY,{})
	w.erase(CARRY)
	if dead or cargo.is_empty() or not enabled(s):return
	var records:Dictionary=w.atlas.get_or_add(LEDGER,{})
	for key in cargo:
		if records.has(key):continue
		var row:Dictionary=cargo[key]
		if row.day!=s.day or row.district!=w.district:continue
		records[key]=row
		var zone:=int(key)
		for item in PAY[zone]:game.give(item,PAY[zone][item])
		game.log_line("%s  ·  %s  ·  %s"%[NAMES[zone],TARGET[zone],BONUS[zone]])


static func report(s:Dictionary)->Array:
	var lines:=[]
	for key in s.world.get("atlas",{}).get(LEDGER,{}):
		var row:Dictionary=s.world.atlas[LEDGER][key]
		if row.day!=s.day:continue
		var z:=int(key)
		lines.append([L10n.t(NAMES[z]),L10n.t(TARGET[z]),L10n.t(BONUS[z]),Game.cost_text(PAY[z])])
	return lines


# Index by height once on entry. Only crossing the nave then reaching
# the coffer gives a pattern. Bombs from a neighbouring shaft don't count.
var by_row:={}
var entered:={}
var last_room:=""


func setup(d)->void:
	by_row.clear()
	entered.clear()
	if not enabled(Game.s) or not d.combat_tuning.is_empty():return
	for room in d.cave.sites.rooms:
		if room.micro or room.mode=="district":continue
		var zone:=Keepers.zone_of(room.id)
		if not zone or has(Game.s,zone) or pending(Game.s,zone):continue
		for y in range(room.origin.y+1,room.origin.y+7):
			by_row.get_or_add(y,[]).append(room)
		if room.state.get("crossed",false):entered[room.id]=true


func tick(d)->void:
	if by_row.is_empty() or d.hp<=0 or d.recovering:return
	var p:Vector2i=d.tile_at(d.actor)
	if not by_row.has(p.y):
		last_room=""
		return
	for room in by_row[p.y]:
		var u:int=room.dir*(p.x-room.origin.x)
		if u<0 or u>12:continue
		var zone:=Keepers.zone_of(room.id)
		var s:Dictionary=Game.s
		if pending(s,zone) or has(s,zone):continue
		var hunted:=Keepers.cleared(s.world,room)
		if u>=4 and u<=8:
			entered[room.id]=true
			room.state.crossed=true
		if u>=10 and room.state.looted and entered.has(room.id) and (hunted or room.state.open):
			if d.actor.distance_to(d.center_of(room.chest))>46.:continue
			s.world.get_or_add(CARRY,{})[str(zone)]={"room":room.id,"day":s.day,"district":s.world.district,
				"via":"hunt" if hunted else "key","depth":room.chest.y}
			d.view.ring(d.actor,Keepers.TINT[zone],42.,.52)
			d.view.burst(d.actor,Keepers.TINT[zone],16,37)
			d.hud.float_text(d.actor+Vector2.UP*16,L10n.t(NAMES[zone]),Keepers.TINT[zone])
			d.hint(L10n.t(NAMES[zone])+"  ·  "+L10n.t("安全返航"),2.0)
			Sound.fx("pickup")
		elif last_room!=room.id and u>0:
			last_room=room.id
			var hint:="深入遗迹，接近宝箱" if hunted or room.state.open else "开门或击退守兽"
			d.hint(L10n.t(TASK[zone])+"  ·  "+L10n.t(hint),2.4)


# Mastery uses the atlas of this planet only. Discovery and recovery may
# happen in either order. One free, reversible tuning socket on the robot.
const QUEST:=["","护送灯雀","敲响听潮古钟","击败镜钳岩蟹","完成蜜帆果园","复原琥珀鱼龙","带回月白蚌",
	"采到浮空籽","护送冰卵","追猎月潮伞母","校准双月星盘","校准星镜","采回毒沼琥珀",
	"击败焚脉傀儡","修复余烬列车","带回焰心果","完成昨日的餐桌"]
const EVIDENCE:=["","event/rescue","event/tune","elite/26","chapter/0","event/fossil","harvest/pearls",
	"event/jet","event/cargo","hunt/bell","chapter/5","event/lens","harvest/antitoxin",
	"elite/92","chapter/6","harvest/cinder","chapter/7"]
const ENHANCED:=["","容量 +5","负重 +7 kg","坠落伤害 −50%","额外治疗 24","氧气上限 +30","额外补氧 45",
	"落地充能 +35%","生命上限 +20","水下耗氧 −38%","横向钻速 +45%","毒雾耗氧 −50%","毒液耗氧 −40%",
	"电弧伤害 −55%","喷气续航 +0.4 秒","熔岩伤害 −45%","照明半径 +30%"]


static func condition(_s:Dictionary,z:int)->String:
	return QUEST[z]


static func enhanced(z:int)->String:
	return ENHANCED[z]


static func _done(a:Dictionary,z:int)->bool:
	var id:String=EVIDENCE[z]
	if id.begins_with("chapter/"):return a.get("chapters",{}).has(id.get_slice("/",1))
	return a.get("traces",{}).has(id)


static func ready(s:Dictionary,z:int)->bool:
	return z>0 and z<=16 and has(s,z) and _done(s.world.atlas,z)


static func tuned(s:Dictionary,z:int)->bool:
	return z>0 and s.get("world",{}).get("atlas",{}).get("tuned_inlay",0)==z


static func tune(game,z:int)->bool:
	var s:Dictionary=game.s
	if s.phase!="base" or not ready(s,z):return false
	if tuned(s,z):s.world.atlas.erase("tuned_inlay")
	else:s.world.atlas.tuned_inlay=z
	Sound.fx("servo")
	game.save_game()
	return true
