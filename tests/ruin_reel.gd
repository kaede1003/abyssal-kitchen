extends "res://tests/wyrm_showcase.gd"
## A short inspection of the story planet's tribal lamp hall. Start from
## a portable winch installed inside the approach, with ordinary movement,
## visibility, aim, actors and inventory. Optional --out=/absolute/folder
## records 24 fps while the simulation retains its 60 Hz physics step.
var hall:Dictionary={}
var trace:=false
var checks:=0

func _test(ok:bool,note:String)->void:
	checks+=1
	if ok:return
	failed=true
	push_error(note)

func _press(key:Key)->void:
	var event:=InputEventKey.new()
	event.keycode=key
	event.pressed=true
	d._unhandled_input(event)

func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):output=arg.trim_prefix("--out=")
		if arg=="--trace":trace=true
	recording=not output.is_empty() and DisplayServer.get_name()!="headless"
	Game.new_game("story")
	Game.go("base")
	Game.s.gear.armor=3
	Game.s.gear.drill=3
	Game.s.gear.rope=4
	Game.s.protection={"mask":3,"lamp":3,"bit":8,"rod":3,"shell":3}
	_test(Game.start_dive(),"Story dive")
	_mount()
	for room in d.cave.sites.rooms:
		if room.mode=="lamps" and room.culture==2:hall=room
	_test(not hall.is_empty(),"Lamp puzzle available")
	if not failed:await _walk_hall()
	d.free()
	await Sound.shutdown()
	print("RUIN REEL · ",checks," checks | ",int(failed)," failed")
	get_tree().quit(int(failed))

func _cell(x:int,y:int)->Vector2i:
	return hall.origin+Vector2i(hall.dir*x,y)

func _walk_hall()->void:
	var side:int=hall.dir
	var start:Vector2=d.center_of(_cell(1,5))
	var anchor:Vector2=d.center_of(_cell(1,1))
	var origin:Vector2=d.center_of(_cell(0,6))
	d.rope.setup(d.cave,anchor,Game.attr("rope"),[[start.x,start.y]])
	d._braked=false
	d.facing=-side
	d._update_position()
	d.view._focus=d.view._target()
	d.view.cam=d.view._focus.round()
	d._reveal(d.tile_at(d.actor))
	_test(not hall.state.open and not hall.state.looted and hall.state.lamps.is_empty(),"Start locked")
	var relics:=Game.count("relic",true)
	var cargo:=Game.count("crystal",true)
	print("Hall ",hall.id," ",hall.title," winch ",anchor," start ",start)
	if recording:
		stem="ruin-gameplay"
		DirAccess.make_dir_recursive_absolute(output)
		_open_stream()
		if failed:return
	for k in 450:
		var at:float=side*(d.actor.x-origin.x)/20.0
		var move:=0
		var mine:=Vector2.ZERO
		if k>=21 and k<75 and d.cave.solid(hall.entry.x,hall.entry.y):
			mine=Vector2(-side,0)
		if k>=66 and k<80 and at<1.08:move=side
		if k==87:_press(KEY_E)
		if k==114:
			_test(hall.state.lamps.size()==1 and not hall.state.open,"One lever leaves the gate locked")
		if k>=117 and k<212 and at<7.1:
			move=side
			if at>5.2 and d.cave.solid(hall.crate.x,hall.crate.y):
				mine=Vector2(side,0)
		if k==212:_press(KEY_SPACE)
		if k==230:_press(KEY_E)
		if k==248:_test(hall.state.open and hall.state.lamps.size()==2,"Two signals retract the door")
		if k>=224 and k<259 and at<8.8:move=side
		if k>=293 and k<334 and at<10.65:move=side
		if k==345:_press(KEY_E)
		# Once the coffer stops bracing the cracked floor, winch back
		# along the cable. Leave room for both the lintel and the player.
		d.advance(STEP,move,false,k>=355,mine)
		d.view.cam.y=roundf(hall.origin.y*20.-52.+maxf(0,d.actor.y-origin.y))
		_test(Rect2(22,31,436,176).has_point(d.actor-d.view.cam),"Keep the pilot inside the usable HUD area")
		if trace and k%15==0:print(k," u ",snapped(at,.01)," p ",d.actor," hp ",d.hp," ",hall.state," ",d.hint_text)
		if recording and floori(k*FPS/60.)>=frame_count:await _sample()
	_test(hall.state.broken.size()>=2,"The entrance pot and crate were drilled")
	_test(hall.state.looted and Game.count("relic",true)>relics and Game.count("crystal",true)>cargo,"Open the chest within reach and collect both rewards")
	_test(d.hp>0 and d.card.is_empty(),"Continue exploration after looting")
	if recording:
		movie.close()
		while OS.is_process_running(encoder.pid):await get_tree().process_frame
		_test(OS.get_process_exit_code(encoder.pid)==0,"H.264 export")
		encoder.stderr.close()
		encoder={}
