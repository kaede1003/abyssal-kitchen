extends Node
## First-day acceptance routes using real movement, time, combat and range.
## godot --headless res://tests/sites_walk.tscn
## Pass -- --shots=/absolute/path with a display to retain game frames.
const Dive=preload("res://game/world/expedition.gd")
const DT:=1.0/60.0
var d
var errors:=0
var checks:=0
var shots:=""


func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(label)


func _start(x:int) -> void:
	Game.new_scenario("story",42)
	Game.s.site_x=x
	Game.go("base")
	check(Game.start_dive(),"Deploy to landing pad %d"%x)
	_enter()
	for t in range(180):
		d.advance(DT,0,true,false,Vector2.DOWN)
		if d.depth>=6 and d.grounded:break
	for t in range(132):
		d.advance(DT,0,false,false,Vector2.ZERO,d.fauna.assist(Vector2.LEFT),true)


func _enter() -> void:
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)


func _reload() -> void:
	d.sync_save()
	var state:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s,"",false,true)))
	check(Game.storage._valid(state),"Real shift state validates")
	d.free()
	Game.s=state
	_enter()


func _action() -> void:
	var input:=InputEventKey.new()
	input.keycode=KEY_E
	input.pressed=true
	d._unhandled_input(input)


func _walk(x:int) -> void:
	var dest:=20*x+10
	for t in range(190):
		if absf(dest-d.actor.x)<4.2:break
		var dir:=signi(dest-roundi(d.actor.x))
		var where:Vector2i=d.find_tile(Vector2(dir,0))
		var kind:String=d.cave.tile(where.x,where.y)
		var aim:=Vector2(dir,0) if kind in ["site_pot","site_crate"] and absi(where.x)<=absi(x) else Vector2.ZERO
		d.advance(DT,dir,false,false,aim)
	for i in 24:d.advance(DT)
	print("Walking to ",x," reached ",d.tile_at(d.actor)," at ",d.actor," rope ",d.rope.length," depth ",d.depth)


func _break(target:Vector2i) -> void:
	for i in 50:
		if not d.cave.solid(target.x,target.y):break
		var aim:Vector2=(d.center_of(target)-d.actor).normalized()
		if d.find_tile(aim)!=target:break
		d.advance(DT,0,false,false,aim)


func _shot(file:String) -> void:
	if shots.is_empty():return
	d.view.queue_redraw()
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	check(image.save_png(shots.path_join(file+".png"))==OK,file)


func _micro() -> void:
	_start(0)
	var r:Dictionary=d.cave.sites.rooms[0]
	check(r.id=="R001" and d.cave.tile(-4,6)=="site_pot","Shrine to west of starter well")
	check(not d.cave.sites.use(d,r.lever) and not d.cave.sites.use(d,r.chest),"No interaction at a distance")
	_walk(-3)
	await _shot("01-shrine")
	check(not d.cave.sites.use(d,r.lever),"Pot protects the lever")
	var before:=Game.count("cap",true)
	_break(r.entry)
	check(Game.count("cap",true)==before+1,"Drill breaks pottery and earns exactly one cap")
	check(not d.cave.sites.use(d,r.chest),"Door blocks chest")
	_action()
	check(r.state.open and not d.cave.solid(-5,6),"E pulls the nearby lever")
	_walk(-5)
	await _shot("02-shrine-open")
	before=Game.count("relic",true)
	_action()
	check(r.state.looted and Game.count("relic",true)==before+1,"Open shrine chest")
	_reload()
	r=d.cave.sites.rooms[0]
	check(not d.cave.sites.use(d,r.chest) and r.state.looted and r.state.open,"Reloaded shrine stays looted and open")
	check(Game.count("relic",true)==before+1 and not d.cave.solid(-6,6),"No duplication after restore")
	await _shot("03-shrine-looted")
	d.free()


func _west() -> void:
	_start(-20)
	var r:Dictionary=d.cave.sites.rooms[1]
	check(r.id=="R005" and r.mode=="sluice","Western condensate tower")
	_walk(-26)
	await _shot("04-reservoir")
	check(not r.state.open and d.cave.tile(-26,5)=="site_wall","Dry wheel waits on a drilled plug")
	_break(r.plug)
	for t in range(38):
		d.advance(DT)
		if t==4:await _shot("05-water-release")
	check(r.state.open,"Flow activates rotor and retracts door")
	check(not d.cave.solid(-34,7),"Western passage is open")
	_walk(-35)
	await _shot("06-water-chest")
	check(d.cave.sites.use(d,r.chest) and r.state.looted,"Reach the western chest from the west landing")
	d.free()


func _east() -> void:
	_start(20)
	var r:Dictionary=d.cave.sites.rooms[2]
	check(r.id=="R007" and r.mode=="weight","Eastern orchard lift")
	_walk(25)
	await _shot("07-counterweight")
	check(not r.state.open and d.cave.tile(27,4)=="dense","The counterweight begins hanging over the plate")
	_action()
	check(not r.state.open and d.cave.tile(27,5)=="air","Pulling a lever only releases the pin")
	for i in range(15):d.advance(DT)
	await _shot("08-falling-key")
	_reload()
	r=d.cave.sites.rooms[2]
	for t in range(50):d.advance(DT)
	check(r.state.open and d.cave.tile(27,7)=="dense","Reload in flight, actual heavy block reaches the plate")
	await _shot("09-weight-open")
	d.free()


func _ready() -> void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	await _micro()
	await _west()
	await _east()
	await Sound.shutdown()
	print("SITES WALK · ",checks," checks | ",errors," failed")
	get_tree().quit(1 if errors else 0)
