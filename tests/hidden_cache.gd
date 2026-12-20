extends Node
## Runs the real origin winch, drill, life, tether, shots and return. Gear
## and district access are fixed fixtures. No teleporting or clearing rooms.
const Trail=preload("res://game/world/hidden_cache.gd")
const Dive=preload("res://game/world/expedition.gd")
const Map=preload("res://game/world/caverns.gd")
const DT:=1./60.
var checks:=0
var failed:=0
var pictures:=""
var tracing:=false
var d
var elapsed:Array[float]=[]

func check(ok:bool,why:String)->bool:
	checks+=1
	if not ok:
		failed+=1
		push_error(why)
	return ok

func prepare(seed_id:int,place:int)->void:
	Game.new_game("endless" if seed_id else "story",seed_id)
	Game.go("base")
	Game.s.repaired=3
	Game.s.protection={"bit":8,"mask":3,"rod":3,"lamp":3,"shell":3,"jet":3}
	for part in Game.s.gear:Game.s.gear[part]=4
	if place:check(Game.move_district(place),"Unlocked mineral field")

func scan(seed_id:int,place:int)->void:
	prepare(seed_id,place)
	var area:=Trail.entry(Game.s)
	var c:=Map.new()
	c.setup(Game.cave_seed(),Game.s.biome,Game.s.day,Game.s.world)
	var route:=Trail.plan(c,area)
	if not check(not route.is_empty(),"No side passage "+str([seed_id,place,area])):return
	var origin:=Vector2i(area.x,area.y)
	check(area.x in c.stops,"Legal winch")
	var rocks:=0
	for y in area.y+1:
		var solid:=c.solid(area.x,y)
		if solid:rocks+=1
		check(not solid or c.hardness(area.x,y)>0.,"Drillable start "+str([seed_id,place,area.x,y]))
	for x in range(1,route.span+1):
		for y in range(mini(0,route.slope),maxi(0,route.slope)+1):
			var p:=origin+Vector2i(x*route.side,y)
			if c.solid(p.x,p.y):
				rocks+=1
				check(c.hardness(p.x,p.y)>0.,"Clearable crosscut "+str(p))
	for i in range(1,4):
		var p:=Trail.mark(origin,route,i)
		check(absi(p.x)<c.half_width and p.y<c.ceiling and not c.sites.pieces.has(p),"No overlay on ruin controls")
	var length:int=area.y+1+route.span+absi(route.slope)
	check(length<Game.attr("rope"),"Fit cable")
	print("SCAN ",seed_id," ",place," ",area.x," ",area.y," ",route.span," ",route.side," ",route.slope," ",rocks," ",length)

func key(code:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	d._unhandled_input(e)

func mount()->void:
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)

func reload()->void:
	d.sync_save()
	var saved:Dictionary=d.trek.packed()
	for bad in [{"step":8},{"span":1},{"side":0},{"slope":99},{"seed":-1},{"id":"cache/override"}]:
		var state:=Game.s.duplicate()
		state.dive=Game.s.dive.duplicate()
		state.dive.hidden=saved.merged(bad,true)
		check(not Trail.valid(state),"Corrupt active cache blocked")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Read active crosscut")
	d.free()
	mount()
	check(saved==d.trek.packed(),"Same site and same objective after load")

func snap(tag:String)->void:
	if pictures.is_empty():return
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(pictures.path_join(tag+".png"))==OK,"Photo")

func walk(step:int)->void:
	var p:Vector2i=d.trek.target()
	var v:Vector2=d.center_of(p)-d.actor
	var kind:int=-1 if step in [0,3] else d.trek.row.steps[step-1]
	var close:bool=d.trek._close(d,p,30. if kind==Trail.STRIKE else 21.)
	d.jet_held=false
	if close:
		match kind:
			Trail.LIFT:
				d.jet_held=true
				d.advance(DT)
			Trail.PULL:d.advance(DT,0,false,true)
			Trail.STRIKE:d.advance(DT,0,false,false,Vector2.ZERO,v.normalized())
			Trail.TURN:d.advance(DT,-d.trek.task.side)
			_:
				key(KEY_E)
				d.advance(DT)
		return
	if step==0 and d.actor.y<d.center_of(p).y-10.:
		d.advance(DT,0,true,false,Vector2.DOWN)
		return
	var dir:=signi(roundi(v.x)) if absf(v.x)>5 else 0
	var cut:=v.normalized()
	if v.y< -8.:
		d.jet_held=true
		if d.jet_fuel<.05:
			if d.grounded:key(KEY_SPACE)
			else:
				d.advance(DT,0,false,true)
				return
	if absf(v.x)>32:
		var offset:float=clampf(v.y*.065,-1.,1.)
		cut=Vector2(dir,offset).normalized()
	d.advance(DT,dir,v.y>17,false,cut)

func live(seed_id:int,place:int,save_once:bool)->void:
	prepare(seed_id,place)
	var info:=Trail.entry(Game.s)
	Game.s.site_x=info.x
	check(Game.start_dive(),"Start from indicated shaft")
	mount()
	if Game.s.weapon!="pulse":key(KEY_Q)
	var root:Vector2=d.center_of(d.trek.start)
	check(not d.trek.use(d,root) and d.trek.tip(d,root).is_empty(),"No use through fog")
	var stage:=-1
	var side_start:=0.
	var peak:=0.
	var best:=INF
	var idle:=0
	var recover:=false
	for i in 5000:
		if d.hp<=0 or not d.card.is_empty():break
		var step:int=d.trek.task.get("step",0)
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<30 and Game.s.consumables.air>0:key(KEY_2)
		if step!=stage:
			stage=step
			best=INF
			idle=0
			recover=false
			if stage==1:
				side_start=d.elapsed
				check(not d.trek.use(d,root),"No double activation")
				if save_once:reload()
			if stage in [1,2,3]:
				await snap("route-%d-%d-%d"%[seed_id,place,stage])
		peak=maxf(peak,d.rope.length/20.)
		if step==4:break
		if tracing and i%25==0:
			print("STEP ",i," ",step," ",d.actor," -> ",d.trek.target()," hp ",d.hp," jet ",d.jet_fuel," foot ",d.grounded," aim ",d.aim," contact ",d.drill_cell)
			if step and i%250==0:
				var cell:Vector2i=d.tile_at(d.actor)
				for dy in [-1,0,1]:
					var tiles:=[]
					for dx in range(-2,3):tiles.append(d.cave.tile(cell.x+dx,cell.y+dy))
					print("Tiles ",cell," ",dy," ",tiles)
		# Hanging under an overhang with an empty jet cannot be solved
		# by alternating one frame of reel with one of lateral movement.
		# Land on an intact ledge before making the next attempt.
		var distance:float=d.actor.distance_to(d.center_of(d.trek.target()))
		idle+=1
		if distance+1.<best:
			best=distance
			idle=0
		if step>0 and idle>100 and d.jet_fuel<.05:recover=true
		if recover:
			d.jet_held=false
			d.advance(DT,0,d.wet())
			if d.jet_fuel>.9:
				recover=false
				best=INF
			continue
		walk(step)
	if not check(stage==4 and d.hp>0,"Arrival "+str([seed_id,place,d.actor,d.trek.target(),d.trek.task,info.steps,d.hp,d.exposure,d.death_cause])):
		d.free()
		return
	check(absi(d.tile_at(d.actor).x-info.x)>=d.trek.task.span-1,"Traversed the gallery")
	var seconds:float=d.elapsed
	elapsed.append(seconds)
	print("TREK ",seed_id," ",place," ",info.x," ",info.y," ",d.trek.task.span," ",snappedf(seconds,.01)," ",snappedf(seconds-side_start,.01)," ",snappedf(peak,.1)," ",snappedf(d.hp,.1)," ",info.steps)
	d.trek.land(Game,true)
	check(not Trail.entry(Game.s).done,"No payment on fatal ascent")
	var before:={}
	for k in info.goods:before[k]=Game.count(k)+Game.count(k,true)
	key(KEY_R)
	key(KEY_ENTER)
	for i in 90:
		d._physics_process(DT)
		if Game.s.phase=="base":break
	check(Trail.entry(Game.s).done,"Certified on return")
	for k in info.goods:check(Game.count(k)==before[k]+info.goods[k],"Pay exact quantities")
	d.free()
	if save_once:
		check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and Trail.entry(Game.s).done,"No reroll on load")
		check(not Game.s.world.atlas.hidden_caches.has(str((place+1)%24)),"No other field was paid")
		Game.s.evening=false
		check(Game.move_district((place+1)%24) and not Trail.entry(Game.s).done,"Next district has its own trail")
		check(Game.move_district(place) and Trail.entry(Game.s).done,"Return to a paid field")
		Game.s.world.atlas.hidden_caches["24"]=1
		check(not Game.storage._valid(Game.s),"Invalid district rejected")

func budgets()->void:
	var prev:=0
	var bands:={}
	for n in range(18,141):
		var value:=0
		for item in Trail._supply(n):
			var prices:Array=Game.Catalog.ITEMS[item]
			check(prices[4]>prices[3] and prices[3]>0,"Never a gated trophy")
			value+=Trail._supply(n)[item]*prices[4]
		check(value>=prev,"No reversal in rewards")
		bands[value]=true
		prev=value
	check(bands.keys()==[60,115,170,208,251,341,439],"Seven non-farmable reward bands")
	var chapters:={}
	var routes:={}
	for planet in range(100,164):
		for port in 24:
			var state:={"seed_id":planet,"world":{"journey":true,"atlas":{},"law_seed":planet,"district":port,"theme":1}}
			var info:=Trail.entry(state)
			chapters[info.title]=true
			routes[info.steps]=true
			check(info==Trail.entry(state) and info.steps[0]!=info.steps[1],"Seeded clues")
	check(chapters.size()==24 and routes.size()==12,"Distinct letters and all ordered pairs")


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://treasure-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	var args:=OS.get_cmdline_user_args()
	var seed_id:=0
	var port:=-1
	for arg in args:
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			pictures=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(pictures)
		if arg.begins_with("--seed="):seed_id=arg.trim_prefix("--seed=").to_int()
		if arg.begins_with("--port="):port=arg.trim_prefix("--port=").to_int()
	tracing="--trace" in args
	budgets()
	if "--sweep" in args:
		for key_id in [0,51,46,56]:
			for i in 24:scan(key_id,i)
	elif "--all" in args:
		for i in 24:await live(seed_id,i,i==0)
	elif port>=0:await live(seed_id,port,true)
	else:
		for here in [[0,0],[51,4],[46,13],[56,22]]:await live(here[0],here[1],true)
	if not elapsed.is_empty():print("RANGE ",elapsed.min()," … ",elapsed.max())
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("TREASURE · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))
