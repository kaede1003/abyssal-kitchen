extends Node
## Send viewport events in physical pixels. Run with --resolution 2048x1114
## under a window server to include Godot's letterbox and native transforms.
const App=preload("res://game/main.tscn")
const Dinner=preload("res://game/food/dinner.gd")
var host
var window:Window
var checks:=0
var failures:=0
var baseline:Dictionary
var pictures:=""


func check(ok:bool,detail:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		push_error("Checkout: "+detail)
	return ok


func key(k:Key)->void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=k
		e.pressed=down
		window.push_input(e,true)


func mouse(p:Vector2,down:bool)->void:
	var px:Vector2=(window.get_screen_transform()*p).round()
	var m:=InputEventMouseMotion.new()
	m.position=px
	m.global_position=px
	window.push_input(m,false)
	var e:=InputEventMouseButton.new()
	e.position=px
	e.global_position=px
	e.pressed=down
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	e.button_index=MOUSE_BUTTON_LEFT
	window.push_input(e,false)


func click(p:Vector2)->void:
	mouse(p,true)
	mouse(p,false)


func picture(tag:String)->void:
	if pictures.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	check(window.get_texture().get_image().save_png(pictures.path_join(tag+".png"))==OK,"capture "+tag)


func mount(state:Dictionary)->Dinner:
	Game.s=state.duplicate(true)
	Game.playing=true
	host._mount("dinner")
	host.screen.set_process(false)
	return host.screen


func launch(outpost:bool)->Dictionary:
	var s:=baseline.duplicate(true)
	s.shop.hangar=2 if outpost else 0
	s.stock.cap=4
	var d:=mount(s)
	if not outpost:
		check(d.guidance.visible and d.guidance.shortcut=="Enter","Guide opening")
		Game.settings.hints=false
		d._process(.01)
		check(not d.guidance.visible,"Hide tutorial with hints")
		Game.settings.hints=true
		d._process(.01)
		check(d.guidance.visible,"Restore hints without rebuilding")
		await picture("prep")
	click(Vector2(1240,715))
	if not check(d.stage=="service","Open at the bell"):return {}
	var start:int=Game.s.credits
	var calls:=0
	var watched:=false
	var drain:=false
	var cruise:=false
	for i in 1000:
		if d.stage=="report":break
		if d.shift.urgent()>=0 and d.shift.d.ticket<0:
			if not watched:
				if not outpost:
					check(d.guidance.visible and d.guidance.shortcut=="空格","Guide taking orders")
					await picture("service")
				watched=true
			click(Vector2(1290,725))
			calls+=1
		elif d.shift.all_seats_clear() and d.shift.d.shuttle.phase!="away":
			if not cruise:
				cruise=true
				click(Vector2(1290,725))
				check(Game.s.phase=="dinner" and not d.closing,"Cannot close before shuttle flight")
				check(d.guidance.visible and d.guidance.flash>0. and d.guidance.symbol=="shuttle","Explain shuttle wait")
		elif d.shift.d.report.served==d.shift.d.report.total:
			if not drain:
				drain=true
				click(Vector2(1290,725))
				check(Game.s.phase=="dinner" and not d.closing,"Guest is still leaving")
				check(d.guidance.visible and d.guidance.flash>0. and d.serve.caption.text=="送客","Explain departure wait")
				if not outpost:await picture("departure")
		d._process(.1)
	if not check(d.stage=="report","End service after all departures"):return {}
	var r:Dictionary=d.shift.d.report
	check(watched and drain and calls>=r.total,"Visited orders and last table")
	check(not outpost or cruise,"Watched the shuttle")
	check(d.shift.all_seats_clear() and d.shift.d.shuttle.phase=="away","All guests gone")
	check(r.lost==0 and r.total==r.served and r.earned==Game.s.credits-start,"Everyone paid once")
	print("SHIFT served=",r.served," earned=",r.earned," trips=",r.aliens," clock=",d.shift.d.clock)
	check(d.checkout.button.get_global_rect()==Dinner.CHECKOUT,"Full checkout plate is clickable")
	if not outpost:
		check(d.guidance.visible and d.guidance.shortcut=="Enter","Guide closing")
		await picture("report")
	return Game.s.duplicate(true)


func settlement(receipt:Dictionary,point:Vector2,mode:String)->void:
	if receipt.is_empty():return
	var d:=mount(receipt)
	var day:int=Game.s.day
	var wallet:int=Game.s.credits
	var report:Dictionary=receipt.dinner.report
	var nights:int=Game.s.stats.get("nights",0)
	d._process(.25)
	if mode=="pause":
		host.show_menu("pause")
		click(point)
		check(not d.closing and Game.s.phase=="dinner","Pause swallows pointer")
		host.close_menu()
	elif mode=="late_press":
		# The same action surface remains visible if settings are edited.
		mouse(point,true)
		Game.settings.hints=not Game.settings.hints
		d._process(.016)
		mouse(point,false)
	elif mode=="return":key(KEY_ENTER)
	elif mode=="guide":click(d.guidance.get_global_rect().get_center())
	elif mode=="quick":
		d=mount(receipt)
		key(KEY_ENTER)
	if mode in ["pause","button"]:click(point)
	if not check(Game.s.phase=="base" and d.closing and Game.s.day==day+1,"One action closes "+mode+" "+str(point)):
		print("MISS ",mode," at ",point," under ",window.gui_get_hovered_control())
		return
	click(point)
	key(KEY_ENTER)
	check(Game.s.phase=="base" and Game.s.stats.nights==nights+1 and Game.s.day==day+1,"No double click or input bleed")
	check(Game.s.credits==wallet and Game.s.report==report,"Day transition does not re-credit dishes")
	while host.changing:await get_tree().process_frame
	check(host.phase=="base" and Game.s.phase=="base","Mounted next morning")


func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			pictures=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(pictures)
	window=get_window()
	Game.test_mode=true
	Game.storage.folder="user://checkout-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	Game.settings.motion=false
	Game.settings.autopause=false
	Game.settings.hints=true
	Game.new_game("story",42)
	Game.go("base")
	Game.start_dinner()
	baseline=Game.s.duplicate(true)
	host=App.instantiate()
	add_child(host)
	await get_tree().process_frame
	print("WINDOW ",window.size," logical ",window.get_visible_rect()," screen ",window.get_screen_transform())
	var original:Dictionary=await launch(false)
	var later:=baseline.duplicate(true)
	later.stats.nights=1
	check(not mount(later).guidance.visible,"No redundant tutorial after the first night")
	if not original.is_empty():
		await settlement(original,Vector2(1290,722),"guide")
		await settlement(original,Vector2(1296,720),"button")
		await settlement(original,Vector2(1206,720),"button")
		await settlement(original,Vector2(1403,729),"button")
		await settlement(original,Vector2(1274,786),"button")
		await settlement(original,Vector2(1290,722),"late_press")
		await settlement(original,Vector2(1290,722),"quick")
		await settlement(original,Vector2(1290,722),"return")
		await settlement(original,Vector2(1290,722),"pause")
	Game.settings.hints=false
	var travellers:Dictionary=await launch(true)
	await settlement(travellers,Vector2(1268,762),"button")
	host.free()
	await Sound.shutdown()
	print("CHECKOUT · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
