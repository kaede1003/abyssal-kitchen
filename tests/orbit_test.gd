extends Node
## Exercise the actual root scene and its pointer handlers. This fixture
## supplies a fueled ship. tests/voyage_test covers reaching this point.
const Main=preload("res://game/main.tscn")
var app
var errors:=0
var checks:=0
var capture:=""
var folder:=""
var pointer:=Vector2.ZERO

func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	Game.test_mode=true
	Game.settings.autopause=false
	Game.settings.motion=true
	Game.settings.master=0.0
	folder="user://orbits-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(folder)
	Game.storage.folder=folder
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			capture=arg.trim_prefix("out=")
			DirAccess.make_dir_recursive_absolute(capture)
	app=Main.instantiate()
	add_child(app)
	await _exercise()
	for f in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(f))
	DirAccess.remove_absolute(folder)
	await Sound.shutdown()
	print("ORBIT INPUT · %d / %d  |  %d failed" % [checks-errors,checks,errors])
	get_tree().quit(1 if errors else 0)

func check(test:bool, reason:String) -> bool:
	checks+=1
	if not test:
		push_error(reason)
		errors+=1
	return test

func frames(count: int) -> void:
	for i in range(count): await get_tree().process_frame

func ready_at(phase: String) -> bool:
	for i in 550:
		if not app.changing and app.phase==phase:
			await frames(2)
			return check(true,phase)
		await get_tree().process_frame
	return check(false,"Expected %s, got %s (game=%s)"%[phase,app.phase,Game.s.phase])

func shot(name_:String) -> void:
	if capture.is_empty(): return
	await RenderingServer.frame_post_draw
	var img:=get_viewport().get_texture().get_image()
	check(img.save_png(capture.path_join(name_+".png"))==OK,"Image "+name_)

func move(p:Vector2) -> void:
	var m:=InputEventMouseMotion.new()
	m.position=p
	m.global_position=p
	m.relative=p-pointer
	pointer=p
	get_viewport().push_input(m,true)

func mouse(p:Vector2, pressed:bool, button:int=MOUSE_BUTTON_LEFT) -> void:
	var b:=InputEventMouseButton.new()
	b.button_index=button
	b.pressed=pressed
	b.position=p
	b.global_position=p
	get_viewport().push_input(b,true)

func click(p:Vector2) -> void:
	move(p)
	mouse(p,true)
	mouse(p,false)

func key(code:Key) -> void:
	for down in [true,false]:
		var k:=InputEventKey.new()
		k.pressed=down
		k.keycode=code
		get_viewport().push_input(k,true)

func _exercise() -> void:
	await frames(4)
	# Set up exactly the same system for comparisons across resolutions.
	Game.s=Game._initial("endless",47961)
	Game.s.fuel=5
	Game.playing=true
	Game.slot=1
	Game.prepare_routes()
	Game.go("space")
	if not await ready_at("space"): return
	await shot("star-system")
	var chart=app.screen
	key(KEY_RIGHT)
	await frames(1)
	check(chart.selected==2 and chart.sector.highlighted==2 and chart.hover==-1,"Keyboard selection is visible without showing a mouse hint")
	move(chart.sector.planet(4))
	await frames(1)
	check(chart.hover==4 and not chart.using_keys,"Mouse takes over")
	Game.s.solar.time+=17.0
	await frames(3)
	check(chart.hover!=4,"A moving planet leaves a stationary pointer")
	Game.s.solar.time-=17.0
	move(Vector2(1375,46))
	await frames(2)
	check(chart.hover==-1,"No chart tooltip over the pause control")
	app.show_menu("settings")
	app.menu._toggle("hints")
	check(chart.home.tooltip_text.is_empty(),"Turning hints off applies to live HUD")
	app.menu._toggle("hints")
	check(not chart.home.tooltip_text.is_empty(),"Turning hints back on restores HUD")
	app.close_menu()
	var p:Vector2=chart.sector.planet(3)
	# Pick a planet after zooming and panning. Reset to the starting frame.
	move(p)
	mouse(p,true,MOUSE_BUTTON_WHEEL_UP)
	mouse(p,false,MOUSE_BUTTON_WHEEL_UP)
	check(chart.sector.zoom>1.0,"Zoom in at pointer")
	mouse(Vector2(395,485),true)
	move(Vector2(433,531))
	mouse(Vector2(433,531),false)
	check(chart.sector.offset.length()>10 and not Game.Nav.busy(Game.s),"Drag never confirms travel")
	key(KEY_HOME)
	check(chart.sector.offset==Vector2.ZERO and chart.sector.zoom==1.0,"Camera reset")
	await frames(2)
	move(chart.sector.planet(3))
	await frames(3)
	check(chart.hover==3,"Hover moving planet")
	await shot("hover")
	var origin:Vector2=chart.selected_ship.position
	click(chart.sector.planet(3))
	if not check(Game.s.flight.target==3 and Game.s.fuel==1,"Click begins flight and charges only once"): return
	await frames(20)
	check(chart.selected_ship.position.distance_to(origin)>5.0,"Ship is visibly under way")
	key(KEY_L)
	check(Game.s.phase=="space","Cannot land before arrival")
	click(chart.sector.planet(0))
	check(Game.s.fuel==1 and Game.s.flight.target==3,"Motion locks route")
	key(KEY_ESCAPE)
	var when:float=Game.s.solar.time
	await frames(8)
	check(get_tree().paused and Game.s.solar.time==when,"Pause freezes system")
	key(KEY_ESCAPE)
	check(not get_tree().paused,"Resume flight")
	check(Game.storage.write(1,Game.s,true),"Real checkpoint")
	var paid: int=Game.s.fuel
	check(Game.read_slot(1),"Reload flight")
	if not await ready_at("space"): return
	chart=app.screen
	check(Game.s.flight.target==3 and Game.s.fuel==paid,"Fuel and target retained")
	var half:=false
	for frame_i in range(630):
		await get_tree().process_frame
		if Game.s.flight.target==-1: break
		if Game.s.flight.elapsed>Game.s.flight.duration*.5 and not half:
			await shot("transfer")
			half=true
	if not check(Game.s.flight.at==3 and Game.s.fuel==1 and Game.s.flight.legs==1,"Orbit reached"): return
	check(chart.action.visible,"Landing command exposed")
	key(KEY_RIGHT)
	check(chart.selected==4 and chart.sector.highlighted==4,"Choose another orbit while the land command remains available")
	key(KEY_LEFT)
	check(chart.selected==3,"Select current orbit again")
	await frames(10)
	await shot("orbit")
	var target:String=Game.s.routes[3].planet
	click(chart.action.get_global_rect().get_center())
	if not await ready_at("landing"): return
	check(Game.s.planet==target and Game.s.fuel==1,"Land once on targeted planet")
	key(KEY_ENTER)
	await frames(2)
	key(KEY_ENTER)
	if not await ready_at("base"): return
	check(Game.s.visited==2 and Game.s.day==1,"Fresh surface day")
	await shot("new-camp")
	click(Vector2(74,721))
	await frames(3)
	if not check(is_instance_valid(app.screen.overlay),"Equipment tray pointer hit"): return
	key(KEY_ESCAPE)
	await frames(2)
	check(not is_instance_valid(app.screen.overlay),"Return from equipment")
	key(KEY_N)
	key(KEY_ENTER)
	if not await ready_at("dinner"): return
	check(app.screen.stage in ["prep","service"],"Destination remains playable")
	if app.screen.stage=="prep":
		key(KEY_ENTER)
		await frames(6)
	check(app.screen.stage=="service","Can reopen on destination")
