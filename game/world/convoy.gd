extends RefCounted
## A single expedition through three sites in the same shaft. Each transfer
## is permanent terrain progress. The last cargo has to leave on a live ship.
const Legs:=[
	preload("res://game/world/beacon_run.gd"),
	preload("res://game/world/tow_run.gd"),
	preload("res://game/world/intercept_run.gd")]
const Ports=preload("res://game/core/districts.gd")
const Cave=preload("res://game/world/caverns.gd")
const PORT:=14
const X:=-40
const NAMES:=["潮汐信标","失重船坞","裂隙截击"]
const CHOICES:=[["救生重舱","迷航幼鲸"],["西泊位","东泊位"],["断尾驱离","击穿心脏"]]
const BOONS:=["潮息  ·  本星氧气上限增加 20 秒","棘甲  ·  本星耐久上限增加 14 点"]
var part
var stage:=0


static func logbook(s:Dictionary)->Dictionary:
	return s.get("world",{}).get("atlas",{}).get("convoy",{})


static func opened(s:Dictionary)->bool:
	var w:Dictionary=s.get("world",{})
	if not w.get("journey",false) or not w.has("atlas"):return false
	var history:Dictionary=w.atlas.get("chapters",{})
	return s.mode=="endless" or history.has("5") or history.has("6")


static func manifest(s:Dictionary)->Array:
	var data:=logbook(s)
	var chapters:Dictionary=s.world.atlas.get("chapters",{})
	var steps:Array=data.get("steps",[])
	var seed_id:=Ports.seed_for(s,PORT)
	var depth:=Cave.dimensions(seed_id,false).y
	var chart:=0 if s.world.atlas.required else posmod(hash(Vector2i(seed_id,9)),4)
	var map:int=data.get("map",chapters.get("5",{}).get("choice",chart&1))
	var rail_id:int=data.get("rail",chapters.get("6",{}).get("choice",chart>>1))
	var result:=[]
	for i in 3:
		result.append({"index":i,"port":PORT,"x":X,"y":[110,125,mini(141,depth-6)][i],
			"id":"convoy_"+str(i),"title":NAMES[i],"map":map,"rail":rail_id,
			"cargo":steps[0] if steps.size()>0 else 0,"dock":steps[1] if steps.size()>1 else 0})
	return result


static func goods(steps:Array)->Dictionary:
	if steps.size()<2:return {}
	var bundle:Dictionary={"chip":3,"crystal":2} if steps[0]==0 else {"pearls":3,"eel":4}
	bundle["ore" if steps[1]==0 else "spice"]=5 if steps[1]==0 else 4
	return bundle


static func bonus(s:Dictionary,key:String)->float:
	var book:=logbook(s)
	if not book.get("paid",false):return 0.
	if book.steps[2]==0 and key=="oxygen":return 20.
	if book.steps[2]==1 and key=="hp":return 14.
	return 0.


static func _bit(value:Variant)->bool:
	return value is int and value in [0,1]


static func _valid_book(w:Dictionary,day:int)->bool:
	if not w.get("atlas",{}) is Dictionary:return false
	var atlas:Dictionary=w.get("atlas",{})
	if not atlas.has("convoy"):return true
	var book:Variant=atlas.convoy
	if not book is Dictionary or not _bit(book.get("map")) or not _bit(book.get("rail")):return false
	var steps:Variant=book.get("steps")
	if not steps is Array or steps.size() not in [1,2,3]:return false
	for c in steps:
		if not _bit(c):return false
	if steps.size()<3:return book.size()==3
	if not book.get("paid") is bool or not book.paid:return false
	if not book.get("day") is int or book.day<1 or book.day>day:return false
	return book.size()==5+int(book.has("note")) and preload("res://game/food/convoy_letter.gd").valid(book)


static func valid(s:Dictionary)->bool:
	# Called after the planet and chapter validators check the containers.
	if not _valid_book(s.world,s.day):return false
	for record in s.get("solar",{}).get("archive",{}).values():
		if not _valid_book(record.get("world",{}),record.get("day",0)):return false
	if not s.dive.has("convoy"):return true
	var state:Variant=s.dive.convoy
	if not state is Dictionary or state.size()!=2 or not state.get("task") is Dictionary:return false
	var current:int=logbook(s).get("steps",[]).size()
	if not state.get("leg") is int or state.leg!=current or current>=3:return false
	if s.phase!="dive" or not opened(s) or s.world.district!=PORT or state.task.is_empty():return false
	if not state.task.get("returning",false) is bool:return false
	if state.task.get("returning",false) and not _bit(state.task.get("choice")):return false
	var leg=Legs[current].new()
	leg.site=manifest(s)[current]
	leg.task=state.task
	return leg.valid()


func setup(d,saved:Dictionary)->void:
	part=null
	stage=logbook(Game.s).get("steps",[]).size()
	if stage>=3 or Game.s.world.get("district",-1)!=PORT or not opened(Game.s):return
	_mount(d,saved.get("task",{}))
	if part.task.get("returning",false):_transfer(d)


func _mount(d,task:Dictionary)->void:
	part=Legs[stage].new()
	part.site=manifest(Game.s)[stage]
	part.anchor=d.center_of(Vector2i(part.site.x,part.site.y))
	part.task=task.duplicate(true)
	part.setup(d)


func packed()->Dictionary:
	if not part or part.task.is_empty():return {}
	return {"leg":part.site.index,"task":part.task.duplicate(true)}


func _transfer(d)->void:
	if stage>=3 or d.hp<=0:return
	var choice:int=part.task.choice
	stage+=1
	if stage==3:
		d.hint(CHOICES[2][choice]+"  ·  带回专列",2.2)
		return
	var atlas:Dictionary=Game.s.world.atlas
	var record:Dictionary=atlas.get_or_add("convoy",{"map":part.site.map,"rail":part.site.rail,"steps":[]})
	record.steps.append(choice)
	var title:String=CHOICES[stage-1][choice]
	_mount(d,{})
	d.hint(title+"  ·  "+part.site.title+"  ↓  %d m"%part.site.y,3.)
	Game.log_line("夜航专列 · "+title)


func land(game,dead:bool)->void:
	if not part or dead or game.s.phase!="dive" or game.s.world.district!=PORT:return
	var book:=logbook(game.s)
	if stage!=3 or book.get("steps",[]).size()!=2 or not part.task.get("returning",false):return
	book.steps.append(part.task.choice)
	book.paid=true
	book.day=game.s.day
	var delivery:=goods(book.steps)
	for id in delivery:game.give(id,delivery[id])
	game.log_line("夜航专列 · "+CHOICES[0][book.steps[0]]+" · "+BOONS[book.steps[2]])
	game.notice("专列进站 · "+game.cost_text(delivery))


func use(d,pointer:=Vector2.INF)->bool:
	if not part or stage>=3 or part.task.get("returning",false):return false
	return part.use(d,pointer)


func before_recall(d)->void:
	# R can follow E before the next physics frame.
	if part and stage<3 and part.task.get("returning",false):_transfer(d)


func tip(d,p:Vector2)->String:
	return part.tip(d,p) if part and stage<3 else ""


func tick(d,dt:float)->void:
	if not part or stage>=3:return
	if not part.task.get("returning",false):part.tick(d,dt)
	if part.task.get("returning",false):_transfer(d)


func meter()->Dictionary:
	if part and stage==2 and part.has_method("meter"):return part.meter()
	return {}


func rail(d,drop:float)->float:
	return part.rail(d,drop) if part and stage<3 else drop


func lamp(d)->void:
	if part and stage<3:part.lamp(d)


func on_shot(d,direction:Vector2,travel:=0.)->void:
	if part and stage<3:part.on_shot(d,direction,travel)


func on_drill(d,aim:Vector2,dt:float)->void:
	if part and stage<3:part.on_drill(d,aim,dt)


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if part:part.paint(d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if part:part.foreground(d,c,cam,t)
