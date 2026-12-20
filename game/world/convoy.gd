extends RefCounted
## A single expedition through three sites in the same shaft. Each transfer
## is permanent terrain progress. The last cargo has to leave on a live ship.
const Echo=preload("res://game/world/echo_path.gd")
const Legs:=[
	preload("res://game/world/beacon_run.gd"),
	preload("res://game/world/tow_run.gd"),
	preload("res://game/world/intercept_run.gd")]
const Ports=preload("res://game/core/districts.gd")
const Cave=preload("res://game/world/caverns.gd")
const PORT:=14
const X:=-40
const NAMES:=["潮汐信标","失重船坞","裂隙截击"]
const FORK:=Vector2(29,-26)
const CHOICES:=[["救生重舱","迷航幼鲸"],["西泊位","东泊位"],["断尾驱离","击穿心脏","引航避战"]]
const BOONS:=["潮息  ·  本星氧气上限增加 20 秒","棘甲  ·  本星耐久上限增加 14 点","回声  ·  本星氧气 +10 秒，耐久 +7"]
var detour:=false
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
			"echo":data.get("echo",{}).duplicate() if i==2 else {},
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
	if book.steps[2]==2:
		if key=="oxygen":return 10.
		if key=="hp":return 7.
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
	for i in steps.size():
		if not _bit(steps[i]) and not (i==2 and steps[i] is int and steps[i]==2):return false
	if book.has("echo"):
		if steps.size()!=2 or book.size()!=4 or not book.echo is Dictionary:return false
		return Echo.valid_checkpoint(book.echo)
	if steps.size()<3:return book.size()==3
	if not book.get("paid") is bool or not book.paid:return false
	if not book.get("day") is int or book.day<1 or book.day>day:return false
	if book.has("bento") and (not book.bento is int or book.bento<book.day or book.bento>day):return false
	return book.size()==5+int(book.has("note"))+int(book.has("bento")) and preload("res://game/food/convoy_letter.gd").valid(book)


static func valid(s:Dictionary)->bool:
	# Called after the planet and chapter validators check the containers.
	if not _valid_book(s.world,s.day):return false
	for record in s.get("solar",{}).get("archive",{}).values():
		if not _valid_book(record.get("world",{}),record.get("day",0)):return false
	if not s.dive.has("convoy"):return true
	var state:Variant=s.dive.convoy
	if not state is Dictionary or not state.get("task") is Dictionary:return false
	if not state.get("detour",false) is bool:return false
	var echo:bool=state.get("detour",false)
	if state.size()!=2+int(echo) or (echo and state.get("leg")!=2):return false
	var current:int=logbook(s).get("steps",[]).size()
	if not state.get("leg") is int or state.leg!=current or current>=3:return false
	if s.phase!="dive" or not opened(s) or s.world.district!=PORT or state.task.is_empty():return false
	if not state.task.get("returning",false) is bool:return false
	if state.task.get("returning",false):
		if echo:
			if not state.task.get("choice") is int or state.task.choice!=2:return false
		elif not _bit(state.task.get("choice")):return false
	var leg=Echo.new() if echo else Legs[current].new()
	leg.site=manifest(s)[current]
	if echo:
		leg.site.title="回声栈道"
		var mark:Dictionary=leg.site.echo
		if not mark.is_empty():
			if state.task.get("arm")!=mark.arm or state.task.get("rise")!=mark.rise:return false
			if not state.task.get("step") is int or state.task.step<mark.step:return false
	leg.task=state.task
	return leg.valid()


func setup(d,saved:Dictionary)->void:
	part=null
	detour=saved.get("detour",false)
	stage=logbook(Game.s).get("steps",[]).size()
	if stage>=3 or Game.s.world.get("district",-1)!=PORT or not opened(Game.s):return
	_mount(d,saved.get("task",{}))
	if part.task.get("returning",false):_transfer(d)


func _mount(d,task:Dictionary)->void:
	part=Echo.new() if detour else Legs[stage].new()
	part.site=manifest(Game.s)[stage]
	if detour:part.site.title="回声栈道"
	part.anchor=d.center_of(Vector2i(part.site.x,part.site.y))
	part.task=task.duplicate(true)
	part.setup(d)


func packed()->Dictionary:
	if not part or part.task.is_empty():return {}
	var state:={"leg":part.site.index,"task":part.task.duplicate(true)}
	if detour:state.detour=true
	return state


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
	var stop:String="截击或绕行" if stage==2 else part.site.title
	d.hint(title+"  ·  "+stop+"  ↓  %d m"%part.site.y,3.)
	Game.log_line("夜航专列 · "+title)


func land(game,dead:bool)->void:
	if not part or game.s.phase!="dive" or game.s.world.district!=PORT:return
	var book:=logbook(game.s)
	if detour and (dead or stage<3) and book.get("steps",[]).size()==2:
		var mark:Dictionary=part.checkpoint()
		if Echo.valid_checkpoint(mark):book.echo=mark
	if dead:return
	if stage!=3 or book.get("steps",[]).size()!=2 or not part.task.get("returning",false):return
	book.erase("echo")
	book.steps.append(part.task.choice)
	book.paid=true
	book.day=game.s.day
	var delivery:=goods(book.steps)
	for id in delivery:game.give(id,delivery[id])
	game.log_line("夜航专列 · "+CHOICES[0][book.steps[0]]+" · "+BOONS[book.steps[2]])
	game.notice("专列进站 · "+game.cost_text(delivery))


func _at_fork(d)->bool:
	return stage==2 and part and not detour and part.task.is_empty() and d.actor.distance_to(part.anchor)<29. and part._clear(d,part.anchor)


func _sign(pointer:Vector2)->int:
	for side:int in [-1,1]:
		if pointer.distance_to(part.anchor+FORK*Vector2(side,1))<=12.:return side
	return 0


func use(d,pointer:=Vector2.INF)->bool:
	if not part or stage>=3 or part.task.get("returning",false):return false
	if pointer.is_finite() and _at_fork(d):
		match _sign(pointer):
			-1:
				lamp(d)
				return true
			1:return part.use(d)
	return part.use(d,pointer)


func before_recall(d)->void:
	# R can follow E before the next physics frame.
	if part and stage<3 and part.task.get("returning",false):_transfer(d)


func tip(d,p:Vector2)->String:
	if not part or stage>=3:return ""
	if _at_fork(d):
		match _sign(p):
			-1:return "回声栈道  ·  L 进侧道\n按明暗护送绕行，保留避难棚进度。"
			1:return "裂隙截击  ·  E 迎战\n"+part.hint()
	var content:String=part.tip(d,p)
	if stage==2 and not detour and part.task.is_empty() and not content.is_empty():
		content+="\nL 打开回声栈道，护送绕行"
	return content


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
	if not part or stage>=3:return
	if _at_fork(d):
		if d.fauna.boss_active or d.fauna.hunting() or not d.hearth.task.is_empty():return
		detour=true
		_mount(d,{})
		part.use(d)
		if part.task.is_empty():
			detour=false
			_mount(d,{})
		return
	part.lamp(d)


func on_blade(d,direction:Vector2,reach:float)->void:
	if part and stage==2 and not detour:part.on_blade(d,direction,reach)


func on_shot(d,direction:Vector2,travel:=0.)->void:
	if part and stage<3:part.on_shot(d,direction,travel)


func on_drill(d,aim:Vector2,dt:float)->void:
	if part and stage<3:part.on_drill(d,aim,dt)


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if part:part.paint(d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if part:part.foreground(d,c,cam,t)
	if not _at_fork(d):return
	# These two holograms belong to the same winch, not to undiscovered rock.
	var origin:Vector2=part.anchor-cam
	for side:int in [-1,1]:
		var at:Vector2=(origin+FORK*Vector2(side,1)).round()
		var tone:=Color("6defd5") if side<0 else Color("ff9760")
		var glow:float=.42+.14*sin(3*t+side)
		c.draw_dashed_line(origin+Vector2(9*side,-10),at,Color(tone,.68),1.,3.)
		c.draw_circle(at,12.,Color(tone,glow*.32))
		c.draw_circle(at,10.,Color("0b1629"))
		c.draw_arc(at,10.,0.,TAU,20,tone,1.)
		preload("res://game/art/cast.gd").item(c,at,"crystal" if side<0 else "blade",.78)
