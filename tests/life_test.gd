extends Node
## Integration routes use ordinary controls. The census section independently
## positions the sampling probe in each habitat to check all catalogue rows.
const Dive=preload("res://game/world/expedition.gd")
const Life=preload("res://game/field/life.gd")
const Habitats=preload("res://game/field/life_habitat.gd")
const Motion=preload("res://game/field/life_motion.gd")
const Data=preload("res://game/field/records.gd")
const DT:=1.0/60.0
var d
var checks:=0
var errors:=0
var shots:=""


func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		if errors<=15:push_error(label)


func _enter() -> void:
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)


func _start(site:int) -> void:
	Game.new_scenario("story",42)
	Game.s.site_x=site
	Game.go("base")
	check(Game.start_dive(),"First departure")
	_enter()
	for i in range(135):
		d.advance(DT,0,true,false,Vector2.DOWN)
		if d.grounded and d.depth>=6:break
	for i in 113:d.advance(DT,0,false,false,Vector2.ZERO,d.fauna.assist(Vector2.LEFT),true)


func _reload() -> void:
	d.sync_save()
	var state:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s,"",false,true)))
	check(Game.storage._valid(state),"Real save with native life ledger")
	d.free()
	Game.s=state
	_enter()


func _press_e() -> void:
	var event:=InputEventKey.new()
	event.keycode=KEY_E
	event.pressed=true
	d._unhandled_input(event)


func _species(id:String) -> Dictionary:
	for m in d.life.actors:
		if m.id==id:return m
	return {}


func _capture(label:String) -> void:
	if shots.is_empty():return
	d.view.queue_redraw()
	await RenderingServer.frame_post_draw
	var img:=get_viewport().get_texture().get_image()
	check(img.save_png(shots.path_join(label+".png"))==OK,"Captured "+label)


func _ordinary() -> void:
	_start(0)
	await _capture("01-central")
	var fungus:=_species("C001")
	check(not fungus.is_empty() and fungus.awake,"First mushroom is in the starter chamber")
	check(not d.life.use(d,Vector2i(5,4)),"Cannot sample through the cistern wall or out of reach")
	check(d.life.tip(d.tile_at(fungus.p)).contains("灯菇芽"),"Species and harvest visible on hover")
	var prior:=Game.count("D001",true)
	_press_e()
	check(Game.count("D001",true)==prior+1 and Game.s.book.seen.has("C001"),"E observes and awards a real bag item")
	check(_species("C001").is_empty(),"One sample per visit")
	_reload()
	check(_species("C001").is_empty() and Game.count("D001",true)==1,"Harvest does not return on reload")
	for i in 36:
		d.advance(DT,1)
		if d.actor.x>=47:break
	for i in 23:d.advance(DT)
	for i in 42:
		d.advance(DT,0,false,false,Vector2.RIGHT)
		if d.cave.tile(3,6)=="air":break
	for i in 140:d.advance(DT)
	await _capture("02-lower-pool")
	var fish:=_species("C018")
	check(not fish.is_empty() and fish.home.y>=7 and d.cave.fluid_level(fish.home.x,fish.home.y)>.24,"Aquatic specimen follows the collapsing bowl into actual water")
	for i in 64:
		if fish.awake and d.actor.distance_to(fish.p)<=37.0:break
		d.advance(DT,1 if d.actor.x<98 else 0)
	_press_e()
	check(Game.count("D018",true)==1 and Game.s.book.seen.has("C018"),"Swim down to the relocated loach and gather it with E")
	d._finish(false)
	d.free()
	check(Game.count("D001")==1,"Catch arrives in the warehouse")
	check(Game.start_dinner(),"Normal dinner remains available")
	Game.finish_dinner({"served":1})
	check(Game.start_dive(),"Next morning")
	_enter()
	check(Game.s.world.life.day==2 and Game.s.world.life.taken.is_empty(),"Next-day population has a fresh claim ledger")
	check(Game.s.book.seen.has("C001"),"Repopulation retains the field journal")
	d.free()
	_start(20)
	await _capture("03-vine")
	var vine:=_species("C031")
	check(not vine.is_empty() and vine.awake,"The eastern start always introduces honeyvine")
	print("C031 home ",vine.home," east diver ",d.tile_at(d.actor))
	if d.actor.distance_to(vine.p)>Life.DISTANCE:
		for i in 8:d.advance(DT,signi(roundi(vine.p.x-d.actor.x)))
	_press_e()
	check(Game.s.book.seen.has("C031") and Game.count("D031",true)==1,"Honey fruit reachable without a gear upgrade")
	d._finish(false)
	d.free()
	check(Game.process_sample("C031") and Game.count("P031")==1,"The sample makes amber pudding through the live workshop")


func _overflow() -> void:
	_start(0)
	Game.s.bag.clear()
	Game.carry("stone",999)
	var specimen:=_species("C001")
	check(d.life.use(d,d.tile_at(specimen.p)),"Pointer collection")
	check(d.caches.size()==1 and d.caches[0].items.get("D001",0)==1 and Game.count("D001",true)==0,"Full backpack leaves one specimen cache")
	_reload()
	check(d.caches.size()==1 and _species("C001").is_empty(),"A full-bag cache is not a respawn point")
	Game.s.bag.clear()
	for i in 11:d.advance(DT,-1)
	_press_e()
	check(d.caches.is_empty() and Game.count("D001",true)==1,"Take the previously cached item")
	d.free()


func _survey() -> void:
	_start(0)
	var actors_seen:Dictionary={}
	var shapes:Dictionary={}
	var count_by_day:=[]
	var ai_samples:=[]
	for day in range(1,19):
		Game.s.day=day
		d.cave.day=day
		if day>1:d.life.setup(d)
		var roster:Array=d.life.actors.duplicate()
		check(roster.size()<=44 and roster.size()>=29,"Sparse global population")
		count_by_day.append(roster.size())
		for m in roster:
			var cell:Vector2i=m.home
			check(Habitats.Zones.zone_at(cell.x,cell.y,d.cave.seed_id,Game.s.climate)==int(m.spec.zone),"Actual biome for "+str(m.id))
			check(not (cell.y in range(44,54) and absi(cell.x-d.cave.gate.x)<=9),"Outside the guardian room")
			check(not d.cave.sites.pieces.has(cell),"No harvest prompt over mechanism")
			if m.id in actors_seen:continue
			# This section exhaustively checks each field pickup independently
			# of progression, hostile AI and a player's previously dug shaft.
			d.rope.center=d.center_of(cell)
			d.life.tick(d,DT)
			check(m.awake,"Active specimen "+m.id)
			if not m.awake:continue
			if m.kind==5:
				check(d.cave.fluid_level(m.home.x,m.home.y)>.24,"Aquatic creature is actually wet")
			if m.kind in [0,1,4]:
				check(d.cave.solid(m.home.x,m.home.y+1),"Dry creature has substrate")
			if m.kind==3:
				check(Motion._wall(d.cave,m.home)!=0,"Climber maintains contact")
			shapes[m.kind]=true
			var where:Vector2i=d.tile_at(m.p)
			check(not d.cave.solid(where.x,where.y),"Visible body does not sit inside a wall")
			Game.s.bag.clear()
			check(d.life.use(d,where),"Collectible "+m.id)
			check(Game.count(m.raw,true)==1 and Game.s.book.seen.has(m.id),"Correct raw item and observed species "+m.id)
			actors_seen[m.id]=day
		for i in 30:
			var u:=Time.get_ticks_usec()
			d.life.tick(d,DT)
			ai_samples.append(Time.get_ticks_usec()-u)
		if actors_seen.size()==160:break
	var missing:=[]
	for n in range(1,161):
		if not actors_seen.has("C%03d"%n):missing.append("C%03d"%n)
	check(missing.is_empty() and shapes.size()==7,"All 160 species and seven motion types. Missing "+str(missing))
	ai_samples.sort()
	print("Living field ",actors_seen.size()," unique, ",count_by_day," specimens per day; motion median ",ai_samples[ai_samples.size()/2]," µs")
	d.free()


func _ready() -> void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	await _ordinary()
	_overflow()
	_survey()
	await Sound.shutdown()
	print("LIFE · ",checks," checks | ",errors," failed")
	get_tree().quit(1 if errors else 0)
