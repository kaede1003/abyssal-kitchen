extends RefCounted
## Eight physical encounters, local to the planet. Register by immutable
## index, never by array position in a filtered UI or by quest name.
const Tide=preload("res://game/world/tide_chapter.gd")
const Canopy=preload("res://game/world/canopy_chapter.gd")
const Forge=preload("res://game/world/forge_chapter.gd")
const Rail=preload("res://game/world/rail_recovery.gd")
const Vault=preload("res://game/world/vault_chapter.gd")
const Trench=preload("res://game/world/trench_chapter.gd")
const Cave=preload("res://game/world/caverns.gd")
const Ports=preload("res://game/core/districts.gd")
const Scripts:=[Tide,Tide,Canopy,Canopy,Forge,Vault,Vault,Trench]
const Offset:=[0,1,0,1,0,0,1,0]
const GIFTS:=[
	[{"ore":3,"stone":2,"cap":3},{"ore":2,"stone":4,"meat":3}],
	[{"chip":1,"crystal":2,"ore":2},{"chip":1,"ore":4,"spice":2}],
	[{"pearls":1,"crystal":3},{"pearls":1,"ore":4,"cap":4}],
	[{"chip":2,"eel":3},{"relic":1,"crystal":2}],
	[{"carapace":1,"crystal":3},{"carapace":1,"chip":2}],
	[{"relic":2,"chip":1},{"chip":3,"crystal":2}],
	[{"cinder":1,"chip":3},{"cinder":1,"relic":2}],
	[{"yeast":3},{"yeast":3}]]
var parts:Dictionary={}


static func manifest(s:Dictionary)->Array:
	var w:Dictionary=s.get("world",{})
	if not w.get("journey",false) or not w.has("atlas"):return []
	var result:=[]
	var ledger:Dictionary=w.atlas.get("chapters",{})
	for i in Scripts.size():
		var row:Dictionary=Scripts[i].SITES[Offset[i]].duplicate(true)
		var width:=Cave.dimensions(Ports.seed_for(s,row.port),row.port==0 and w.atlas.required)
		row.y=mini(row.y,width.y-6)
		row.index=i
		row.done=ledger.has(str(i))
		row.choice=ledger.get(str(i),{}).get("choice",-1)
		row.reward=GIFTS[i][maxi(row.choice,0)].duplicate()
		result.append(row)
	return result


static func _valid_ledger(w:Dictionary,day:int,found:Dictionary)->bool:
	if not w.get("atlas",{}) is Dictionary:return false
	if not Rail.valid(w):return false
	var records:Variant=w.get("atlas",{}).get("chapters",{})
	if not records is Dictionary:return false
	for key in records:
		if not key is String or key.length()!=1 or key not in ["0","1","2","3","4","5","6","7"]:return false
		var receipt:Variant=records[key]
		if not receipt is Dictionary or not receipt.get("day") is int or receipt.day<1 or receipt.day>day:return false
		if not receipt.get("choice") is int or receipt.choice not in [0,1]:return false
		if not found.get(key) is int or (found[key] & (1<<receipt.choice))==0:return false
	return true


static func valid(s:Dictionary)->bool:
	if not s.get("souvenirs",{}) is Dictionary:return false
	var found:Variant=s.get("souvenirs",{}).get("found",{})
	if not found is Dictionary or not _valid_ledger(s.world,s.day,found):return false
	if not s.get("solar",{}) is Dictionary:return false
	var archive:Variant=s.get("solar",{}).get("archive",{})
	if not archive is Dictionary:return false
	for berth in archive.values():
		if not berth is Dictionary or not berth.get("world",{}) is Dictionary:return false
		if not berth.get("day",0) is int or not _valid_ledger(berth.get("world",{}),berth.get("day",0),found):return false
	var saved:Variant=s.dive.get("chapters",{})
	if not saved is Dictionary:return false
	if saved.is_empty():return true
	if s.phase!="dive":return false
	var rows:=manifest(s)
	for key in saved:
		if not key is String or key not in ["0","1","2","3","4","5","6","7"]:return false
		var i:=int(key)
		if i>=rows.size() or rows[i].port!=s.world.district or rows[i].done:return false
		var record:Variant=saved[key]
		if not record is Dictionary or record.is_empty():return false
		if not record.get("returning",false) is bool:return false
		if record.get("returning",false) and (not record.get("choice") is int or record.choice not in [0,1]):return false
		var part=Scripts[i].new()
		part.site=rows[i]
		part.task=record
		if not part.valid():return false
		if i==6 and not part.matches_switch(s.world):return false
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


func packed()->Dictionary:
	var data:={}
	for i in parts:
		if not parts[i].task.is_empty():data[str(i)]=parts[i].task.duplicate(true)
	return data


func land(game,dead:bool)->void:
	var s:Dictionary=game.s
	if s.phase=="dive" and parts.has(6):Rail.land(s,parts[6],dead)
	if dead or s.phase!="dive":return
	for i in parts:
		var part=parts[i]
		if not part.task.get("returning",false) or part.site.port!=s.world.district:continue
		var book:Dictionary=s.world.atlas.get_or_add("chapters",{})
		if book.has(str(i)):continue
		var choice:int=part.task.choice
		book[str(i)]={"day":s.day,"choice":choice}
		game.Keepsakes.learn(s,i,choice)
		var goods:Dictionary=GIFTS[i][choice]
		for item in goods:game.give(item,goods[item])
		game.log_line(part.site.title+" · "+part.site.choices[choice]+" · "+game.Keepsakes.NAMES[i])
		game.notice(part.site.title+" · "+game.cost_text(goods))


func use(d,pointer:=Vector2.INF)->bool:
	for part in parts.values():
		if not part.task.get("returning",false) and part.use(d,pointer):return true
	return false


func tip(d,p:Vector2)->String:
	for part in parts.values():
		if part.task.get("returning",false):continue
		var text:String=part.tip(d,p)
		if not text.is_empty():return text
	return ""


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	for part in parts.values():part.paint(d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	for part in parts.values():part.foreground(d,c,cam,t)


func tick(d,dt:float)->void:
	for part in parts.values():
		if d.hp>0 and not part.task.get("returning",false):part.tick(d,dt)


func lamp(d)->void:
	for part in parts.values():
		if not part.task.get("returning",false):part.lamp(d)


func on_shot(d,direction:Vector2,travel:=0.)->void:
	for part in parts.values():
		if not part.task.get("returning",false):part.on_shot(d,direction,travel)


func on_drill(d,aim:Vector2,dt:float)->void:
	for part in parts.values():
		if not part.task.get("returning",false):part.on_drill(d,aim,dt)


func rail(d,drop:float)->float:
	for part in parts.values():drop=part.rail(d,drop)
	return drop
