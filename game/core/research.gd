extends RefCounted
## Permanent ship equipment. Each rig and galley has one active circuit.
## Completed districts are unique per seed, even after selling a restaurant.
const Data = preload("res://game/field/records.gd")
const IDS := ["torque","oxygen","griddle","banquet"]
const TITLES := {"torque":"增扭钻机","oxygen":"循环气舱","griddle":"鲜味铁板","banquet":"深岩焗炉"}
const ICONS := {"torque":"drill","oxygen":"oxygen","griddle":"skewer","banquet":"feast"}
const REQUIRED := [1,3,6,10,15,20,24,32]
const CREDITS := [90,200,420,780,1250,1900,2750,3600]
const YEAST := [1,2,3,4,6,8,10,12]
const MATERIAL := [
	["ore",2],["crystal",2],["chip",2],["relic",2],
	["pearls",2],["antitoxin",2],["carapace",1],["cinder",3]
]
const MAX_RANK := 8


static func available(s: Dictionary) -> bool:
	return s.get("world",{}).has("atlas")


static func open_night(s: Dictionary, returned: bool) -> void:
	if not available(s):return
	var atlas: Dictionary=s.world.atlas
	if returned:
		atlas.erase("idle_nights")
	else:
		atlas.idle_nights=mini(5,int(atlas.get("idle_nights",0))+1)


static func discount(s: Dictionary) -> int:
	var n:=int(s.world.get("atlas",{}).get("idle_nights",0))
	return clampi(n-2,0,3)*10


static func _book(s: Dictionary) -> Dictionary:
	var book: Variant = s.get("research")
	return book if book is Dictionary else {}


static func _local(s: Dictionary) -> int:
	var done: Dictionary = s.world.atlas.get("done",{})
	var n := 0
	for i in 24:
		if done.has(str(i)):n+=1
	return n


static func progress(s: Dictionary) -> int:
	if not available(s):return 0
	var records: Dictionary = _book(s).get("stars",{})
	var here := str(s.seed_id)
	var total := maxi(_local(s),int(records.get(here,0)))
	for seed_id in records:
		if seed_id != here:total+=int(records[seed_id])
	# One continent can support tier seven. Different physical phenomena
	# on later planets let explorers reach tier eight without lighting ports.
	var discoveries:=0
	var geology:=0
	for key:String in s.get("discoveries",{}):
		match key.get_slice("/",0):
			"event","hunt","dish":discoveries+=2
			"law":geology+=3
	return maxi(total,mini(24,discoveries))+geology


static func record(s: Dictionary) -> void:
	if not available(s):return
	var n := _local(s)
	if n==0:return
	var book := _book(s)
	if not book.has("stars"):book.stars={}
	var star := str(s.seed_id)
	book.stars[star]=maxi(n,int(book.stars.get(star,0)))
	s.research=book


static func slot(id: String) -> String:
	return "rig" if id in ["torque","oxygen"] else "galley"


static func rank(s: Dictionary, id: String) -> int:
	if not available(s) or id not in IDS:return 0
	return clampi(int(_book(s).get("levels",{}).get(id,0)),0,MAX_RANK)


static func active(s: Dictionary, id: String) -> bool:
	return _book(s).get(slot(id),"")==id and rank(s,id)>0


static func value(s: Dictionary, key: String, base: float) -> float:
	if not available(s):return base
	var id: String = _book(s).get("rig","")
	var level := rank(s,id)
	if level==0:return base
	if id=="torque":
		if key=="drill":return snappedf(base*(1.0+.03*level),.01)
		if key=="weight":return base+2*level
	if id=="oxygen":
		if key=="oxygen":return base+7*level
		if key=="volume":return base+level
	return base


static func _native(s: Dictionary, item: String) -> bool:
	return item.begins_with("D") and Data.field_item(item) and Data.row(item).get("zone")==s.world.get("theme",1)


static func samples(s: Dictionary) -> Array[String]:
	var options: Array[String]=[]
	if available(s):
		for item in s.get("field_stock",{}):
			if s.field_stock[item]>0 and _native(s,item):options.append(item)
		options.sort()
	return options


static func quote(s: Dictionary, id: String, sample:="") -> Dictionary:
	if id not in IDS or not available(s):return {}
	var n := rank(s,id)
	if n>=MAX_RANK:return {}
	if not sample.is_empty():
		if not _native(s,sample):return {}
		# Optional regional substitution. Never choose for the player:
		# a field sample may also be a recipe or sealed freight candidate.
		return {"credits":roundi(CREDITS[n]*.8),"yeast":YEAST[n],sample:1+n/2}
	return {"credits":CREDITS[n],"yeast":YEAST[n],MATERIAL[n][0]:MATERIAL[n][1]}


static func equip(game, id: String) -> bool:
	var s: Dictionary=game.s
	if s.phase!="base" or not rank(s,id) or active(s,id):return false
	s.research[slot(id)]=id
	game.save_game()
	return true


static func develop(game, id: String, from_rank: int, sample:="") -> bool:
	var s: Dictionary=game.s
	if s.phase!="base" or from_rank!=rank(s,id):return false
	var cost := quote(s,id,sample)
	if cost.is_empty() or progress(s)<REQUIRED[from_rank] or not game.pay(cost):return false
	record(s)
	var book := _book(s)
	if not book.has("levels"):book.levels={}
	book.levels[id]=from_rank+1
	book[slot(id)]=id
	if not sample.is_empty() and game.count(sample)==0:s.harvest.erase(sample)
	s.research=book
	game.log_line("舰载工艺 · %s升至 %d 级，已装配。"%[TITLES[id],from_rank+1])
	game.save_game()
	return true


static func gratuity(s: Dictionary, report: Dictionary, guest: Dictionary) -> int:
	# A freshly prepared snack cannot turn a stockpiled main into today's
	# catch. Keep this tip flat, outside of percentage-based price bonuses.
	if not guest.get("fresh",false):return 0
	var id: String = _book(s).get("galley","")
	var level := rank(s,id)
	if level==0:return 0
	var count := int(report.get("research_orders",0))
	var extra := 0
	if id=="griddle" and count<6 and guest.dish in ["soup","grill","skewer"]:
		extra=3*level
	if id=="banquet" and count<3 and guest.get("deep",false):
		extra=5*level
	if extra>0:
		report.research_orders=count+1
		report.research_tips=int(report.get("research_tips",0))+extra
		report.research_name=TITLES[id]
	return extra
