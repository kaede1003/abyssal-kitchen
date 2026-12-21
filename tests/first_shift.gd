extends Node
## Route the click through the viewport. Exercise focus ownership separately
## from the window manager, including a missed application notification.
const Main=preload("res://game/main.tscn")
var app
var failed:=0
var checks:=0


func expect(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		push_error(label)
		failed+=1


func settle()->void:
	for i in 15:await get_tree().process_frame
	expect(not app.changing,"Transition finished")


func click(p:Vector2)->void:
	var motion:=InputEventMouseMotion.new()
	motion.position=p
	motion.global_position=p
	get_viewport().push_input(motion,true)
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		event.position=p
		event.global_position=p
		get_viewport().push_input(event,true)


func focus_check()->void:
	var scene:Control=app.screen
	app._focus_lost()
	app._focus_lost()
	expect(get_tree().paused and app.focus_hold and not is_instance_valid(app.menu),"Only one temporary hold")
	app._tick_focus(.04,false)
	expect(not is_instance_valid(app.focus_indicator),"No overlay in a quick screenshot")
	app._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	expect(not get_tree().paused and not app.focus_hold and not app.save_on_suspend,"Automatically resumed")
	app._focus_lost()
	app._tick_focus(1.1,false)
	expect(is_instance_valid(app.focus_indicator) and not app.save_on_suspend,"Long absence checkpointed once")
	app._tick_focus(.01,true)
	expect(not get_tree().paused and app.screen==scene and not is_instance_valid(app.focus_indicator),"Window-only return")
	app.show_menu()
	app._focus_lost()
	app._focus_returned()
	expect(is_instance_valid(app.menu) and get_tree().paused,"Manual pause stayed open")
	app.close_menu()
	Game.settings.autopause=false
	app._focus_lost()
	expect(not get_tree().paused and not app.focus_hold,"Autopause off")
	app._focus_returned()
	Game.settings.autopause=true


func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	Game.test_mode=true
	Game.settings.motion=false
	Game.settings.hints=true
	Game.settings.autopause=true
	Game.storage.folder="user://first-shift-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Game.new_game("story",42)
	Game.go("base")
	app=Main.instantiate()
	add_child(app)
	app._mount("base")
	await settle()
	var cue=app.screen.hud.get_node("FirstShift")
	expect(cue.is_visible_in_tree() and cue.shortcut=="Enter","Actionable opening")
	expect(not cue.get_global_rect().intersects(Rect2(546,626,348,61)),"No overlap with district station")
	Game.settings.hints=false
	await get_tree().process_frame
	await get_tree().process_frame
	expect(not cue.visible,"Hints disabled immediately")
	Game.settings.hints=true
	await get_tree().process_frame
	await get_tree().process_frame
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--image=") and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			expect(get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--image="))==OK,"Capture first shift")
	click(cue.key.get_global_rect().get_center())
	await settle()
	expect(app.phase=="dive","First click started a dive")
	if app.phase=="dive":
		focus_check()
		var age:float=app.screen.elapsed
		await get_tree().physics_frame
		await get_tree().physics_frame
		expect(app.screen.elapsed>age,"Physics resumes after focus")
		Game.finish_dive(false,1)
		await settle()
		app.screen.close_modal()
		var next=app.screen.hud.get_node("FirstShift")
		expect(next.prompt=="把收获做成晚餐","Dinner follows return")
		click(next.key.get_global_rect().get_center())
		await settle()
		expect(app.phase=="dinner","Start dinner by clicking the prompt")
		focus_check()
	await Sound.shutdown()
	print("FIRST SHIFT · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))
