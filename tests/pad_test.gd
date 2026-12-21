extends Control
## Feed Godot's controller event types through the real scene tree. No OS
## input or physical device is needed for automated regression coverage.
const Main=preload("res://game/main.gd")
var app:Main
var checks:=0
var failures:=0
var shots:=""


func snap(name_:String)->void:
	if shots.is_empty():return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots.path_join(name_+".png"))



func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)


func axis(id:JoyAxis,value:float,device:=17)->void:
	var event:=InputEventJoypadMotion.new()
	event.device=device
	event.axis=id
	event.axis_value=value
	get_viewport().push_input(event,true)


func button(id:JoyButton,pressed:bool)->void:
	var event:=InputEventJoypadButton.new()
	event.device=17
	event.button_index=id
	event.pressed=pressed
	get_viewport().push_input(event,true)


func tap(id:JoyButton)->void:
	button(id,true)
	button(id,false)


func arrive(phase:String)->bool:
	for frame in 100:
		if app.phase==phase and not app.changing:
			check(true,"Arrive "+phase)
			return true
		await get_tree().process_frame
	check(false,"Expected "+phase+" reached "+app.phase)
	return false


func opening()->void:
	var title=app.screen
	axis(JOY_AXIS_LEFT_X,.14)
	app.pad._process(.03)
	check(app.pad.device==-1 and not app.pad.pointing,"Idle sticks do not claim the first controller")
	tap(JOY_BUTTON_DPAD_DOWN)
	check(title.selection==1,"Navigate title")
	tap(JOY_BUTTON_DPAD_UP)
	tap(JOY_BUTTON_A)
	check(is_instance_valid(title.modal),"Choose story")
	if not is_instance_valid(title.modal):return
	tap(JOY_BUTTON_DPAD_RIGHT)
	tap(JOY_BUTTON_A)
	check(title.modal.has_method("_fold"),"Confirm chef and reach hangar")
	tap(JOY_BUTTON_A)
	if not await arrive("intro"):return
	tap(JOY_BUTTON_A)
	if not await arrive("base"):return
	await manual()
	tap(JOY_BUTTON_LEFT_STICK)
	tap(JOY_BUTTON_X)
	check(app.screen.modal_id=="chapters","From local chart to deep journal")
	if app.screen.modal_id=="chapters":
		tap(JOY_BUTTON_LEFT_STICK)
		check(app.screen.modal_id=="convoy","Open night train from journal")
		tap(JOY_BUTTON_X)
		check(app.screen.overlay.peaceful and app.screen.overlay.selected==2,"Preview the echo path via controller")
		tap(JOY_BUTTON_A)
		check(app.screen.modal_id=="convoy" and Game.s.world.district==0,"Locked train does not relocate")
		tap(JOY_BUTTON_B)
		check(app.screen.modal_id=="chapters","Return to journal")
		tap(JOY_BUTTON_DPAD_DOWN)
		tap(JOY_BUTTON_RIGHT_SHOULDER)
		check(app.screen.overlay.selected==1 and app.screen.overlay.preview==1,"Preview the other outcome")
		tap(JOY_BUTTON_BACK)
		check(app.screen.modal_id=="workshop","Jump to the recommended rope")
		tap(JOY_BUTTON_B)
		check(app.screen.modal_id=="chapters","Back from workshop returns to chapters")
		tap(JOY_BUTTON_B)
	tap(JOY_BUTTON_LEFT_STICK)
	tap(JOY_BUTTON_Y)
	check(app.screen.modal_id=="journey","From local chart to recorder")
	if app.screen.modal_id=="journey":
		Game.s.discoveries={"event/rescue":42}
		tap(JOY_BUTTON_LEFT_SHOULDER)
		tap(JOY_BUTTON_LEFT_SHOULDER)
		check(app.screen.overlay.page==4 and Game.Commissions.pending(Game.s),"Reward is available")
		var before:int=Game.s.credits
		tap(JOY_BUTTON_RIGHT_SHOULDER)
		check(app.screen.overlay.page==5 and Game.Commissions.pending(Game.s) and Game.s.credits==before,"Turning the page never cashes a report")
		tap(JOY_BUTTON_LEFT_SHOULDER)
		tap(JOY_BUTTON_Y)
		check(Game.s.credits==before+115 and not Game.Commissions.pending(Game.s),"Y explicitly takes cash")
		tap(JOY_BUTTON_B)
		check(app.screen.modal_id=="district","Back from journey returns to local chart")
		tap(JOY_BUTTON_B)
	tap(JOY_BUTTON_Y)
	check(app.screen.modal_id=="chef","Open equipment")
	tap(JOY_BUTTON_DPAD_RIGHT)
	check(Game.s.kit=="light","Real keyboard route selects kit")
	tap(JOY_BUTTON_B)
	check(not is_instance_valid(app.screen.overlay),"Back closes card only")
	tap(JOY_BUTTON_A)
	await arrive("dive")


func manual()->void:
	tap(JOY_BUTTON_BACK)
	check(get_tree().paused and app.menu.page=="help","Open manual using gamepad")
	var page=app.menu.get_node("Manual")
	check(page.gamepad and "LT" in page._paper.accessibility_description,"Show actual gamepad bindings")
	await snap("pad-manual")
	tap(JOY_BUTTON_DPAD_RIGHT)
	check(page.chapter==1 and "LB / RB" in page._paper.accessibility_description,"Controller dinner guide")
	tap(JOY_BUTTON_X)
	var copy:String=page._paper.accessibility_description
	check(not page.gamepad and "Q / E" in copy and "J" in copy and "F" in copy,"Keyboard guide includes current dinner and freight actions")
	for hand in [true,false]:
		page.gamepad=hand
		for chapter in page.TABS.size():
			page.chapter=chapter
			for row in page._lessons():
				for index in [1,2]:
					var width:=0.0
					for part in row[index].split("@"):
						width+=page.UI.FONT.get_string_size(part,0,-1,19).x
					check(width<=399,"Guide line fits "+row[index])
	page.gamepad=true
	page.chapter=0
	page._turn(3)
	check(page.chapter==3 and "沿岸矿区" in page._paper.accessibility_description and "LB" in page._paper.accessibility_description,"M5 Coastal Hearth chapter in manual (gamepad)")
	await snap("pad-manual-m5")
	tap(JOY_BUTTON_X)
	check(not page.gamepad and "复燃遗灶" in page._paper.accessibility_description and "舰载工艺" in page._paper.accessibility_description,"M5 Coastal Hearth chapter in manual (keyboard)")
	await snap("key-manual-m5")
	tap(JOY_BUTTON_B)
	check(not get_tree().paused,"Close manual")


func field()->void:
	var d=app.screen
	d.set_physics_process(false)
	axis(JOY_AXIS_LEFT_X,1.0,12)
	check(d._controls().steer==0,"Second pad cannot take over")
	axis(JOY_AXIS_LEFT_X,.9)
	var before:Vector2=d.actor
	for i in 17:d._physics_process(1.0/60)
	check(d.actor.x>before.x+10,"Stick moves physical actor")
	axis(JOY_AXIS_LEFT_X,0)
	axis(JOY_AXIS_RIGHT_X,-.8)
	axis(JOY_AXIS_RIGHT_Y,.6)
	axis(JOY_AXIS_TRIGGER_RIGHT,.9)
	var controls:Dictionary=d._controls()
	check(controls.shot.distance_to(Vector2(-.8,.6))<.01 and not controls.assist,"Right stick aimed shot")
	axis(JOY_AXIS_RIGHT_X,0)
	axis(JOY_AXIS_RIGHT_Y,0)
	check(d._controls().assist,"Neutral trigger uses usual assisted attack")
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	axis(JOY_AXIS_RIGHT_Y,1)
	axis(JOY_AXIS_TRIGGER_LEFT,1)
	check(d._controls().mine==Vector2.DOWN,"Directional drill")
	axis(JOY_AXIS_TRIGGER_LEFT,0)
	axis(JOY_AXIS_RIGHT_Y,0)
	axis(JOY_AXIS_LEFT_Y,1)
	for i in 100:
		d._physics_process(1.0/60)
		if d.depth>=2:break
	check(d.depth>=2,"Cut through actual terrain")
	axis(JOY_AXIS_LEFT_Y,-1)
	check(d._controls().winch,"Reel")
	axis(JOY_AXIS_LEFT_Y,0)
	button(JOY_BUTTON_LEFT_SHOULDER,true)
	var fuel:float=d.jet_fuel
	d._physics_process(1.0/60)
	check(d.jet_fuel<fuel,"Consume jet fuel")
	button(JOY_BUTTON_LEFT_SHOULDER,false)
	check(not app.pad.jet,"Release thruster")
	axis(JOY_AXIS_TRIGGER_RIGHT,1)
	tap(JOY_BUTTON_BACK)
	check(d.card=="map" and not app.pad.shoot,"Map clears held weapons")
	tap(JOY_BUTTON_BACK)
	check(d.card.is_empty(),"Close map")
	axis(JOY_AXIS_TRIGGER_RIGHT,1)
	app.pad._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	axis(JOY_AXIS_TRIGGER_RIGHT,1)
	check(not app.pad.shoot,"Ignore input while unfocused")
	app.pad._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	axis(JOY_AXIS_LEFT_X,.8)
	app.pad._connection(17,false)
	check(app.pad.device==-1 and app.pad.move.is_zero_approx() and get_tree().paused,"Unplug clears and pauses")
	tap(JOY_BUTTON_START)
	check(not get_tree().paused and d.card.is_empty(),"Reconnect and resume")
	tap(JOY_BUTTON_B)
	check(d.card=="return","Request recall")
	tap(JOY_BUTTON_A)
	d._physics_process(1.0/60)
	if not await arrive("base"):return
	Game.give("yeast",4)
	tap(JOY_BUTTON_A)
	await arrive("dinner")


func dinner()->void:
	var dinner=app.screen
	dinner.set_process(false)
	app.pad._sync()
	check(app.pad._key(JOY_BUTTON_RIGHT_STICK)==KEY_B,"Prep reserves a bowl with the right stick")
	if not is_instance_valid(app.displayed_toast):
		app._queue_toast("返航")
		app._show_toast()
	check(not app.displayed_toast.get_global_rect().intersects(dinner.signboard.get_global_rect()),"Notices clear of the live menu")
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(dinner.signboard.choice=="chef","Chef night")
	tap(JOY_BUTTON_Y)
	check(is_instance_valid(dinner.guestbook),"Open guests")
	tap(JOY_BUTTON_B)
	check(not is_instance_valid(dinner.guestbook),"Close guestbook")
	# Drive from the middle of the viewport onto the first sign button.
	axis(JOY_AXIS_LEFT_Y,-1)
	for i in 22:app.pad._process(1.0/60)
	axis(JOY_AXIS_LEFT_Y,0)
	axis(JOY_AXIS_LEFT_X,-1)
	for i in 8:app.pad._process(1.0/60)
	axis(JOY_AXIS_LEFT_X,0)
	check(app.pad.pointing and dinner.signboard.buttons.normal.get_global_rect().has_point(app.pad.pointer),"Virtual pointer")
	await snap("pad-cursor")
	tap(JOY_BUTTON_A)
	check(dinner.signboard.choice=="normal" and dinner.stage=="prep","Click without leaking Enter")
	var mouse:=InputEventMouseMotion.new()
	mouse.position=Vector2(30,300)
	get_viewport().push_input(mouse,true)
	check(not app.pad.active and not app.pad.pointing,"Hardware mouse takes over")
	tap(JOY_BUTTON_LEFT_SHOULDER)
	check(dinner.signboard.choice=="rush" and not app.pad.pointing,"Directional navigation reclaims cursor")
	tap(JOY_BUTTON_A)
	check(dinner.stage=="service","Open")
	tap(JOY_BUTTON_Y)
	check(dinner.shift.d.speed==2,"Service speed")
	for i in 650:
		if dinner.stage=="report":break
		tap(JOY_BUTTON_A)
		dinner._process(.12)
	check(dinner.stage=="report" and dinner.shift.d.report.served>0,"Serve and settle")
	dinner._process(.23)
	dinner._process(.1)
	tap(JOY_BUTTON_A)
	await arrive("base")
	check(Game.s.day==2,"Next morning")


func navigation()->void:
	Game.new_game("endless",47961)
	if not await arrive("base"):return
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	tap(JOY_BUTTON_DPAD_LEFT)
	var work=app.screen.overlay
	check(work.page==4,"Workshop navigation")
	tap(JOY_BUTTON_Y)
	check(is_instance_valid(work.confirm),"Freight manifest")
	tap(JOY_BUTTON_B)
	tap(JOY_BUTTON_B)
	check(not is_instance_valid(app.screen.overlay),"Back out without signing")
	Game.s.fuel=Game.s.max_fuel
	Game.prepare_routes()
	Game.go("space")
	if not await arrive("space"):return
	var chart=app.screen
	tap(JOY_BUTTON_DPAD_RIGHT)
	var target:int=chart.selected
	var fuel:int=Game.s.fuel
	tap(JOY_BUTTON_A)
	check(Game.s.flight.target==target and Game.s.fuel<fuel,"Set course by D-pad")
	chart._tick(9)
	check(Game.s.flight.at==target and Game.s.flight.legs==1,"Reach orbit")
	tap(JOY_BUTTON_X)
	check(Game.s.phase=="landing","Land by button")
	if not await arrive("landing"):return
	tap(JOY_BUTTON_A)
	await arrive("base")


func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):shots=arg.trim_prefix("--shots=")
	Game.test_mode=true
	Game.settings.motion=false
	Game.settings.autopause=false
	Game.storage.folder="user://pad-test-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	app=Main.new()
	add_child(app)
	await get_tree().process_frame
	await opening()
	if app.phase=="dive":await field()
	if app.phase=="dinner":await dinner()
	if app.phase=="base":await navigation()
	get_tree().paused=false
	app.free()
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("GAMEPAD · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
