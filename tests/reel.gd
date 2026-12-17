extends Node
## Real-time visual approval recordings. All inputs below target actual game
## scenes. Curated equipment and inventory states are never used in campaigns.
const Main=preload("res://game/main.tscn")
const FPS=30
var app
var mouse
var pointer:=Vector2(-50,-50)
var kind:="orbit"
var snap_dir:=""

class Pointer extends Node2D:
	var ripple:float=0
	func _process(dt:float) -> void:
		ripple=maxf(0,ripple-dt)
		queue_redraw()
	func _draw() -> void:
		var p:=PackedVector2Array([Vector2.ZERO,Vector2(3,22),Vector2(8,16),Vector2(13,25),Vector2(17,23),Vector2(12,14),Vector2(20,13)])
		draw_colored_polygon(p,Color("fff2d1"))
		p.append(Vector2.ZERO)
		draw_polyline(p,Color("111827"),2)
		if ripple>0: draw_arc(Vector2.ZERO,13+55*(.44-ripple),0,TAU,30,Color(1,.8,.38,ripple*2),3,true)

func _ready() -> void:
	Game.test_mode=true
	Game.storage.folder="user://review-set"
	Game.settings.autopause=false
	Game.settings.motion=true
	Game.settings.hints=true
	Game.settings.master=.88
	Game.settings.music=.74
	Game.settings.fx=.95
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			snap_dir=arg.trim_prefix("out=")
			DirAccess.make_dir_recursive_absolute(snap_dir)
		else:kind=arg
	app=Main.instantiate()
	add_child(app)
	mouse=Pointer.new()
	add_child(mouse)
	mouse.z_index=120
	mouse.visible=false
	Game.s=Game._initial("endless",47961)
	Game.s.fuel=5
	Game.playing=true
	Game.slot=1
	match kind:
		"orbit":await _orbit()
		"dinner":await _dinner()
		"dive":await _dive()
		"deploy":await _deploy()
	print("CAPTURE OK ",kind)
	await Sound.shutdown()
	get_tree().quit()

func frames(n:int) -> void:
	for j in n:
		await get_tree().process_frame

func snap(id:String) -> void:
	if snap_dir.is_empty(): return
	await RenderingServer.frame_post_draw
	var file:=snap_dir.path_join(kind+"-"+id+".png")
	get_viewport().get_texture().get_image().save_png(file)

func move(p:Vector2) -> void:
	var event:=InputEventMouseMotion.new()
	event.position=p
	event.global_position=p
	event.relative=p-pointer
	pointer=p
	mouse.position=p
	get_viewport().push_input(event,true)

func click(p:Vector2) -> void:
	move(p)
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		event.position=p
		event.global_position=p
		get_viewport().push_input(event,true)
	mouse.ripple=.44

func key(code:Key) -> void:
	for down in [true,false]:
		var input:=InputEventKey.new()
		input.pressed=down
		input.keycode=code
		get_viewport().push_input(input,true)

func glide(p:Vector2,seconds:float) -> void:
	var start:=pointer
	var ticks:=ceili(seconds*FPS)
	for i in range(ticks):
		move(start.lerp(p,smoothstep(0,ticks-1,i)))
		await get_tree().process_frame

func _orbit() -> void:
	Game.prepare_routes()
	Game.s.phase="space"
	app._mount("space")
	var chart=app.screen
	await frames(28)
	await snap("system")
	mouse.visible=true
	move(Vector2(970,595))
	await glide(chart.sector.planet(3,.77),.77)
	await frames(12)
	await snap("hover")
	click(chart.sector.planet(3))
	assert(Game.s.flight.target==3)
	await frames(14)
	move(Vector2(-100,-100))
	mouse.visible=false
	await frames(47)
	await snap("transfer")
	for i in range(210):
		if not Game.Nav.busy(Game.s): break
		await get_tree().process_frame
	assert(Game.s.flight.at==3)
	await frames(27)
	await snap("arrival")
	mouse.visible=true
	move(chart.selected_ship.position+Vector2(12,42))
	await glide(chart.action.get_global_rect().get_center(),.8)
	await frames(11)
	click(chart.action.get_global_rect().get_center())
	await frames(5)
	mouse.visible=false
	move(Vector2(-100,-100))
	await frames(63)
	assert(Game.s.phase=="landing")
	await snap("lander")
	await frames(103)
	await snap("open")
	await frames(39)
	key(KEY_ENTER)
	await frames(46)
	assert(Game.s.phase=="base")

func _restaurant_fixture() -> void:
	Game.s=Game._initial("endless",58913)
	Game.s.shop={"seats":2,"hangar":2,"guard":1,"cook":1,"stove":2}
	Game.s.credits=381
	Game.s.rep=43
	Game.s.day=5
	Game.s.total_days=5
	Game.s.fuel=6
	Game.s.stock={"cap":3,"meat":5,"spice":2,"eel":3,"yeast":3}
	Game.s.clues=3
	Game.s.evening=true

func _deploy() -> void:
	_restaurant_fixture()
	Game.s.phase="landing"
	Game.s.landing={"sale":240,"cost":4,"qty":2,"gift":"crystal"}
	app._mount("landing")
	await frames(41)
	await snap("approach")
	await frames(29)
	await snap("landed")
	await frames(28)
	await snap("unfold")
	await frames(50)
	await snap("open")
	await frames(37)
	key(KEY_ENTER)
	await frames(66)
	await snap("port")
	Game.launch()
	await frames(34)
	await snap("close")
	await frames(49)
	await snap("lift")
	await frames(30)
	await snap("ignition")
	await frames(83)

func _dinner() -> void:
	_restaurant_fixture()
	Game.s.phase="base"
	app._mount("base")
	await frames(42)
	await snap("camp")
	key(KEY_ENTER)
	await frames(40)
	await snap("menu")
	key(KEY_ENTER)
	await frames(40)
	await snap("shuttle")
	key(KEY_X)
	for i in range(940):
		if app.screen.stage=="report": break
		if i%12==4: key(KEY_SPACE)
		if i==100: key(KEY_T)
		if i in [80,155,236]:await snap("orders"+str(i))
		await get_tree().process_frame
	assert(app.screen.stage=="report")
	await frames(24)
	await snap("receipt")
	await frames(34)
	key(KEY_ENTER)
	await frames(41)
	key(KEY_4)
	await frames(30)
	click(Vector2(1138,686))
	await frames(34)
	click(Vector2(870,560))
	await frames(225)
	assert(Game.s.phase=="space")

func _dive() -> void:
	Game.s=Game._initial("story",42)
	Game.s.phase="dive"
	app._mount("dive")
	var d=app.screen
	d.set_physics_process(false)
	await frames(39)
	await snap("entry")
	for i in 315:
		for k in range(2):
			if i in range(68,141) or d.fauna.combat:
				d.advance(1./60.,0,false,false,Vector2.ZERO,d.fauna.assist(Vector2.RIGHT),true)
			else: d.advance(1./60.,0,true,false,Vector2.DOWN)
		if i in [64,88,142,192,276]: await snap("depth"+str(i))
		await get_tree().process_frame
	key(KEY_M)
	await frames(26)
	await snap("map")
	key(KEY_ESCAPE)
	key(KEY_TAB)
	await frames(29)
	await snap("pack")
	key(KEY_ESCAPE)
	key(KEY_R)
	await frames(18)
	key(KEY_ENTER)
	d.set_physics_process(true)
	await frames(80)
	assert(Game.s.phase=="base")
	await snap("haul")
