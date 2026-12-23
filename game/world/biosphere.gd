extends "res://game/world/field_group.gd"
## One harvest per habitat on this planet. Travelling keeps the niche and
## specimen with its native world. Returning to the same berth restores both.
const Ports=preload("res://game/core/districts.gd")
const Scripts:=[preload("res://game/world/wild_root.gd"),preload("res://game/world/wild_shoal.gd"),
	preload("res://game/world/wild_drift.gd"),preload("res://game/world/wild_crown.gd")]
const HOMES:=[
	{"port":0,"x":-60,"y":32,"title":"菇伞苗圃","icon":"cap","hint":"顺菌丝凿到伞根取穗，收绳去上层嫁接。回母床留种，在大伞采鲜。"},
	{"port":3,"x":60,"y":92,"title":"飞鳍洄湾","icon":"eel","hint":"凿开两岸鱼巢，L 引群入汇流口。护送回湾，朝左 E 留种，朝右 E 采鲜。"},
	{"port":7,"x":-40,"y":196,"title":"浮鲸葬谷","icon":"relic","hint":"凿开鲸颚，E 卸尾锚。踩骨让琥珀入环，按 L 锁定。下潜取心，E 尾留种、颚采鲜。"},
	{"port":12,"x":40,"y":286,"title":"冠羽猎场","icon":"meat","hint":"探侧巢，射寄甲。引枭撞蜂群，避扑破冠。护送种荚留种，钻开采鲜。"}]
const GIFTS:=[{"ore":2,"stone":2,"cap":2},{"crystal":2,"ore":2,"meat":2},
	{"chip":1,"crystal":3,"eel":2},{"relic":1,"chip":2,"spice":2}]
const NAMES:=["孢灯","浪鳍","鲸笛","猎羽"]


static func variant_for(s:Dictionary,i:int)->int:
	if s.world.atlas.required:return 0
	return posmod(hash(Vector2i(s.seed_id,53+i))-hash(Vector2i(51,53+i))+1,3)


static func slot(s:Dictionary)->int:
	return s.world.get("atlas",{}).get("symbiont",-1)


static func mount(game,i:int)->bool:
	var s:Dictionary=game.s
	if s.phase!="base" or i not in range(4) or s.world.get("atlas",{}).get("wilds",{}).get(str(i),{}).get("choice",-1)!=0:return false
	s.world.atlas.symbiont=-1 if slot(s)==i else i
	return game._done(("共生 · " if slot(s)==i else "休眠 · ")+NAMES[i],"servo")


static func manifest(s:Dictionary)->Array:
	var w:Dictionary=s.get("world",{})
	if not w.get("journey",false) or not w.has("atlas"):return []
	var rows:=[]
	var book:Dictionary=w.atlas.get("wilds",{})
	for i in HOMES.size():
		var row:Dictionary=HOMES[i].duplicate()
		row.index=i
		row.variant=variant_for(s,i)
		row.done=book.has(str(i))
		row.choice=book.get(str(i),{}).get("choice",-1)
		row.choices=["留种","采鲜"]
		rows.append(row)
	return rows


static func _ledger(w:Dictionary,day:int)->bool:
	var atlas:Variant=w.get("atlas",{})
	if not atlas is Dictionary:return false
	var ledger:Variant=atlas.get("wilds",{})
	if not ledger is Dictionary:return false
	if not ledger.is_empty() and not w.get("journey",false):return false
	for key in ledger:
		if key not in ["0","1","2","3"]:return false
		var item:Variant=ledger[key]
		if not item is Dictionary or item.size()!=2 or not item.get("day") is int or item.day<1 or item.day>day:return false
		if not item.get("choice") is int or item.choice not in [0,1]:return false
	var equipped:Variant=atlas.get("symbiont",-1)
	return equipped is int and (equipped==-1 or ledger.get(str(equipped),{}).get("choice",-1)==0)


static func valid(s:Dictionary)->bool:
	if not _ledger(s.world,s.day):return false
	if s.dive.has("symbiont") and s.phase!="dive":return false
	if not preload("res://game/world/symbiont.gd").valid(slot(s),s.dive.get("symbiont",{})):return false
	if not s.get("solar",{}) is Dictionary or not s.get("solar",{}).get("archive",{}) is Dictionary:return false
	for berth in s.get("solar",{}).get("archive",{}).values():
		if not berth is Dictionary or not berth.get("world",{}) is Dictionary or not berth.get("day",0) is int:return false
		if not _ledger(berth.get("world",{}),berth.get("day",0)):return false
	var saved:Variant=s.dive.get("wilds",{})
	if not saved is Dictionary:return false
	if saved.is_empty():return true
	if s.phase!="dive":return false
	var rows:=manifest(s)
	for key in saved:
		if key not in ["0","1","2","3"]:return false
		var i:=int(key)
		if i>=rows.size() or rows[i].port!=s.world.district or rows[i].done:return false
		var task:Variant=saved[key]
		if not task is Dictionary or not task.get("returning") is bool:return false
		if task.returning and (not task.get("choice") is int or task.choice not in [0,1]):return false
		var part=Scripts[i].new()
		part.site=rows[i]
		part.task=task
		if not part.valid():return false
	return true


func setup(d,saved:Dictionary)->void:
	parts.clear()
	for row in manifest(Game.s):
		if row.done or row.port!=Game.s.world.district:continue
		var part=Scripts[row.index].new()
		part.site=row
		part.anchor=d.center_of(Vector2i(row.x,row.y))
		part.task=saved.get(str(row.index),{}).duplicate(true)
		parts[row.index]=part
		part.setup(d)


func meter()->Dictionary:
	for part in parts.values():
		if part.has_method("meter"):return part.meter()
	return {}


func on_blade(d,direction:Vector2,travel:float)->void:
	for part in parts.values():
		if not part.task.get("returning",false) and part.has_method("on_blade"):
			part.on_blade(d,direction,travel)


func land(game,dead:bool)->void:
	var s:Dictionary=game.s
	if dead or s.phase!="dive":return
	for i in parts:
		var part=parts[i]
		if not part.task.get("returning",false) or part.site.port!=s.world.district:continue
		var book:Dictionary=s.world.atlas.get_or_add("wilds",{})
		if book.has(str(i)):continue
		var choice:int=part.task.choice
		book[str(i)]={"day":s.day,"choice":choice}
		for item in GIFTS[i]:game.give(item,GIFTS[i][item])
		var nameplate:String=part.site.title+" · "+part.site.choices[choice]
		game.log_line(nameplate)
		game.notice(nameplate+" · "+game.cost_text(GIFTS[i]))
