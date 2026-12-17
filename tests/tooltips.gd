extends Node
## Test tooltips in an isolated graphical display using real pointer input.
const Main=preload("res://game/main.tscn")
var app
var dest:=""
var errors:=0
var count:=0

func _ready() -> void:
	Game.test_mode=true
	Game.settings.master=0.
	Game.settings.autopause=false
	Game.settings.hints=true
	Game.storage.folder="user://hover-test"
	app=Main.instantiate()
	add_child(app)
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty():
		dest=args[0]
		DirAccess.make_dir_recursive_absolute(dest)
	await run()
	await Sound.shutdown()
	print("HOVER · %d checks, %d failed" % [count,errors])
	get_tree().quit(1 if errors else 0)

func check(cond:bool, note:String) -> void:
	count+=1
	if not cond:
		errors+=1
		push_error(note)

func point(at:Vector2) -> void:
	var p:=at*Vector2(get_window().size)/Vector2(1440,810)
	Input.warp_mouse(p)
	var m:=InputEventMouseMotion.new()
	m.position=p
	m.global_position=p
	m.relative=Vector2(6,3)
	Input.parse_input_event(m)
	Input.flush_buffered_events()

func capture(file:String) -> void:
	await RenderingServer.frame_post_draw
	if not dest.is_empty():
		var image:=get_viewport().get_texture().get_image()
		image.save_png(dest.path_join(file+".png"))

func popup() -> Rect2:
	for window in get_viewport().get_embedded_subwindows():
		if window.visible:
			var target:=Rect2(window.position,window.size)
			print("Embedded ",target)
			return target
	return Rect2()

func run() -> void:
	Game.s=Game._initial("story",42)
	Game.playing=true
	Game.s.phase="dinner"
	Game.s.stock.meat=1
	app._mount("dinner")
	point(Vector2(822,175))
	await get_tree().create_timer(.6).timeout
	var meal=app.screen
	check(popup().size==Vector2.ZERO,"No prompt on entry")
	point(meal.menu[0].button.get_global_rect().get_center())
	await get_tree().create_timer(.7).timeout
	await capture("hover-soup")
	var hint:=popup()
	check(hint.size.x>0 and hint.end.y<=594,"No menu text obscured")
	point(Vector2(952,186))
	await get_tree().create_timer(.13).timeout
	check(popup().size==Vector2.ZERO,"Hover dismissed")
	Game.s=Game._initial("story",42)
	Game.s.phase="dive"
	app._mount("dive")
	var d=app.screen
	d.set_physics_process(false)
	await get_tree().process_frame
	for i in range(95):
		d.advance(1.0/60,0,true,false,Vector2.DOWN)
		if d.depth>=6 and d.grounded: break
	for i in 38: d.advance(1.0/60)
	var actor:Vector2=(d.actor-d.view.cam)*3.
	var found:=false
	var target:=Vector2.ZERO
	for foe in d.fauna.mobs:
		if foe.kind=="crab" and foe.p.distance_to(d.actor)<100:
			found=true
			target=(foe.p-d.view.cam)*3.
			break
	check(found, "Encounter")
	point(target)
	d._physics_process(1.0/60)
	await get_tree().create_timer(.7).timeout
	await capture("key-crab")
	hint=popup()
	check(hint.size.x>0 and not hint.grow(30.).has_point(actor) and not hint.grow(27.).has_point(target),"No occlusion of diver or target")
	point(Vector2(1438,250))
	Game.s=Game._initial("story",42)
	Game.s.phase="base"
	app._mount("base")
	point(Vector2(675,389))
	await get_tree().create_timer(.4).timeout
	check(popup().size==Vector2.ZERO,"Camp entry has no automatic controls")
	point(Vector2(1276,733))
	await get_tree().create_timer(.7).timeout
	await capture("hover-camp")
	check(popup().has_area(),"Camp action responds to hover")
	point(Vector2(675,389))
	await get_tree().create_timer(.2).timeout
	check(not popup().has_area(),"Camp tooltip disappears when the pointer leaves")
	app.screen.open_book(1)
	await capture("shop")
	app.screen.overlay.select(4,"log")
	await capture("log")
