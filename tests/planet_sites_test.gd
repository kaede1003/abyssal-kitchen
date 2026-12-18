extends "res://tests/wyrm_showcase.gd"
## A local test winch near each planet's intact first chamber. The expedition
## handles all jump, movement, drilling, fluid, interaction and loot decisions.
const Planet=preload("res://game/field/planet_sites.gd")
var checks:=0
var errors:=0
var hall:Dictionary={}
var trace:=false
var ticks:=0
var shots:=""

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		errors+=1
		if errors<12:push_error(label)

func press(code:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	d._unhandled_input(e)

func cell(x:int,y:=6)->Vector2i:
	return hall.origin+Vector2i(x*hall.dir,y)

func move_to(x:int)->void:
	var at:Vector2=d.center_of(cell(x))
	d.rope.setup(d.cave,at,Game.attr("rope"),[])
	d._braked=false
	d.vel=Vector2.ZERO
	d.grounded=true
	d._update_position()
	d.view._focus=d.view._target()
	d.view.cam=d.view._focus.round()

func walk(steps:int,to:= -1,drill:=Vector2i(-999,-999))->void:
	for j in steps:
		var steer:=0
		if to>=0:
			var gap:float=d.center_of(cell(to)).x-d.actor.x
			steer=signi(roundi(gap)) if absf(gap)>4.2 else 0
		var aim:=Vector2.ZERO
		if drill!=d.NONE and d.cave.solid(drill.x,drill.y):
			aim=d.actor.direction_to(d.center_of(drill))
		d.advance(STEP,steer,false,false,aim)
		if trace and ticks%20==0:print(ticks," at ",d.actor," state ",hall.state," drill ",d.drill_cell)
		if not shots.is_empty() and ticks in [12,96,142,398,438,682,728,749,779]:
			d.view.cam.y=roundf(hall.origin.y*20.0-49.0)
			await RenderingServer.frame_post_draw
			var img:=get_viewport().get_texture().get_image()
			check(img.save_png(shots.path_join("%s-%d.png"%[hall.mode,ticks]))==OK,"Save frame")
		if recording:
			d.view.cam.y=roundf(hall.origin.y*20.0-49.0)
			if floori(ticks*FPS/60.0)>=frame_count:await _sample()
		ticks+=1

func reload_disk()->void:
	d.sync_save()
	var old:Dictionary=hall.state.duplicate(true)
	var tag:String=hall.id
	var pos:Vector2=d.actor
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Read room snapshot")
	d.free()
	_mount()
	d.fauna.mobs.clear()
	hall={}
	for room in d.cave.sites.rooms:
		if room.id==tag:hall=room
	check(hall.state==old,"Persistent mechanism progress "+tag)
	move_to(roundi((pos.x-d.center_of(hall.origin).x)/20)*hall.dir)

func _case(index:int)->void:
	Game.new_game("endless",42+index)
	check(Game.s.world.continent.get("routes",0)==2,"New endless chart")
	Game.s.site_x=20
	Game.go("base")
	check(Game.start_dive(),"Enter planet")
	_mount()
	d.fauna.mobs.clear()
	var count:=0
	hall={}
	for room in d.cave.sites.rooms:
		if room.mode in Planet.IDS:
			check(room.mode==Planet.IDS[index],"Only the native mechanism")
			count+=1
			if room.id=="R002":hall=room
	check(not hall.is_empty() and count==2,"Two dedicated rooms per planet")
	if hall.is_empty():
		d.free()
		return
	check(d.cave.sites.tip(hall.first).contains(Planet.NAMES[index]),"Hover clue")
	check(not d.cave.sites.use(d,hall.first),"Out of reach")
	move_to(3)
	await walk(18)
	check(not hall.state.open,"Plain standing is not a solution")
	match index:
		0:
			press(KEY_SPACE)
			await walk(65)
			check(hall.state.get("struck",false) and not hall.state.open,"Jump lands on the hot plate")
			await walk(42,6)
			check(not hall.state.open,"Walking between plates is insufficient")
			if not recording:reload_disk()
			press(KEY_SPACE)
			await walk(66)
		1:
			press(KEY_E)
			check(not hall.state.get("picked",false),"Dry roots yield no pollen")
			await walk(55,-1,hall.plug)
			check(hall.state.get("bloom",false),"The water reaches the roots")
			press(KEY_E)
			check(hall.state.get("picked",false) and not hall.state.open,"Pick pollen")
			if not recording:reload_disk()
			await walk(69,6)
			press(KEY_E)
		2:
			for turn in 3:
				if int(hall.state.prisms[0])==2:break
				press(KEY_E)
				await walk(15)
			if not recording:reload_disk()
			await walk(46,6)
			for turn in 3:
				if int(hall.state.prisms[1])==0:break
				press(KEY_E)
				await walk(15)
			check(not hall.state.open and d.cave.solid(hall.shutter.x,hall.shutter.y),"Ice interrupts aligned prisms")
			await walk(30,-1,hall.shutter)
	await walk(10)
	check(hall.state.open,"Open "+Planet.NAMES[index])
	for p in hall.doors:check(not d.cave.solid(p.x,p.y),"Physical door clearance")
	var product:String=Planet.FOOD[index]
	var earlier:int=Game.count(product,true)
	await walk(34,8,hall.crate)
	await walk(66,11)
	press(KEY_E)
	await walk(22)
	check(hall.state.looted and Game.count(product,true)==earlier+1,"Bank native ingredient once")
	check(not d.cave.sites.use(d,hall.chest),"Spent treasure")
	print("Planet ",index," ",hall.mode," opened ",hall.state.open," cargo ",Game.s.bag)
	if not recording:
		reload_disk()
		check(not d.cave.sites.use(d,hall.chest),"No payout after reload")
		for other in d.cave.sites.rooms:
			if other.mode==hall.mode and other.id!=hall.id:
				if other.mode=="pollen":
					# A diverted spring cannot be replaced by ship supplies.
					for h in [1,2,3,4]:
						d.cave.dig(other.first.x,other.origin.y+h)
					d.rope.setup(d.cave,d.center_of(other.first),220,[])
					Game.give("cap",1)
					var stored:=Game.count("cap")
					check(d.cave.sites.use(d,other.first) and not other.state.has("bloom"),"Dry roots cannot draw on storage")
					check(Game.carry("cap")==1,"A mushroom in the pack")
					check(d.cave.sites.use(d,other.first) and Game.count("cap",true)==1 and not other.state.has("bloom"),"Sowing requires confirmation")
					check(d.cave.sites.use(d,other.first) and Game.count("cap",true)==0 and Game.count("cap")==stored and other.state.get("bloom",false),"Dry spring recovery costs exactly one carried mushroom")
				var amount:int=Game.count(product,true)
				var rear:Vector2=d.center_of(other.chest-Vector2i(other.dir,0))
				d.rope.setup(d.cave,rear,220,[])
				check(d.cave.sites.use(d,other.chest),"Reach the chest around the rear wall")
				check(other.state.looted and not other.state.open and Game.count(product,true)==amount,"Bypassing a locked door does not pay the puzzle bonus")
				break
	d.free()

func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://planet-rooms-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):output=arg.trim_prefix("--out=")
		if arg=="--trace":trace=true
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	recording=not output.is_empty() and DisplayServer.get_name()!="headless"
	if recording:
		DirAccess.make_dir_recursive_absolute(output)
		stem="planet-sites"
		_open_stream()
	for old in [{"version":1,"story":true,"routes":2},{"version":1,"story":false}]:
		var map:=Dive.Caverns.new()
		map.setup(42,0,1,{"continent":old})
		for room in map.sites.rooms:
			check(room.mode not in Planet.IDS,"Original room preserved")
	for i in 3:await _case(i)
	if recording:
		movie.close()
		while OS.is_process_running(encoder.pid):await get_tree().process_frame
		check(OS.get_process_exit_code(encoder.pid)==0,"Movie export")
		encoder.stderr.close()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("PLANET SITES · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0 or failed))
