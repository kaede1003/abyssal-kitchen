extends Node
## Exercise the real tape reader, viewport key injection and display clock.
## The ordinary movie starts via F8. The other uses the campaign compiler.
const Root=preload("res://game/main.gd")
const Pack=preload("res://tests/story_pack.gd")
const Shift=preload("res://game/food/shift.gd")
const DT:=1./60.
var checks:=0
var failures:=0
var host
var deck
var sample:Dictionary
var expected:Dictionary={}
var draws:=0


func check(ok:bool,reason:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		if failures<=8:push_error(reason)
	return ok


func key(code:Key)->void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		get_viewport().push_input(e,true)


func _hand(path:String)->bool:
	Game.s=sample.duplicate(true)
	Game.playing=true
	host._mount("dinner")
	key(KEY_F8)
	if not check(deck.opened and deck.start_recording(),"Record via the library"):return false
	var dinner=host.screen
	for i in 4400:
		if i==26:key(KEY_1)
		if i==113:key(KEY_ENTER)
		if i%23==0 and dinner.stage=="service" and dinner.shift.urgent()>=0:key(KEY_SPACE)
		deck._physics_process(DT)
		if dinner.stage=="report":break
	if not check(dinner.stage=="report","Hand input reached service report"):return false
	expected[path]=[dinner.shift.d.report.duplicate(true),Game.s.credits,Game.s.stock.duplicate(true)]
	key(KEY_F8)
	if not check(deck.save_recording(path,"手录晚市"),"Export hand movie "+deck.error):return false
	deck.close_library()
	return true


func _story(path:String)->bool:
	Game.s=sample.duplicate(true)
	var model:=Shift.new()
	model.select("soup")
	model.begin(0.)
	var ticks:=0
	while ticks<5000 and model.d.stage=="service":
		model.choose()
		model.advance(.2)
		ticks+=12
	if not check(model.d.stage=="report","Reference ledger reaches report"):return false
	expected[path]=[model.d.report.duplicate(true),Game.s.credits,Game.s.stock.duplicate(true)]
	var part:={"state":sample.duplicate(true),"phase":"dinner","ticks":ticks,"events":[],
		"extra":{"selected":"soup","course":"","tasting":-1,"report":model.d.report}}
	var pack:=Pack.new()
	var ok:bool=pack.tape.create(path,"随船晚市",42) and pack._meal(part) and pack._write(part) and pack.tape.finish()
	check(ok,"Compile story "+pack.tape.error)
	pack.tape.close()
	pack.free()
	return ok


func _play(path:String,rate:float,cadence:Array,render:=false)->void:
	if not check(deck.open_replay(path),"Open "+deck.error):return
	deck.set_speed(rate)
	var dinner=host.screen
	var room=dinner.room
	var seq:=0
	var samples:=0
	var repeats:=0
	var worst:=0.
	var walking:=0
	var boarding:=0
	var pause_test:=false
	var previous:={}
	var actual_draws:=0
	draws=0
	room.draw.connect(func():draws+=1)
	while not deck.finished and seq<26000:
		var dt:float=DT*cadence[seq%cadence.size()]
		seq+=1
		deck._process(dt)
		if dinner.stage!="service":continue
		var pose:Dictionary=room.pose()
		var current:={}
		for seat in pose.slots.size():
			var actor:Dictionary=pose.slots[seat]
			if actor.get("state") not in ["arrive","leave"] or actor.time<=.12:continue
			var end:float=actor.duration if actor.state=="arrive" else Shift.LEAVING
			if actor.time>end-.12:continue
			current[str(seat)+actor.state]=actor.time
			walking+=1
		for j in pose.shuttle.walkers.size():
			var rider:Dictionary=pose.shuttle.walkers[j]
			if rider.time<=.14 or rider.time>1.18:continue
			current["pier"+str(pose.shuttle.aboard+j)]=rider.time
			boarding+=1
		for id in current:
			if not previous.has(id):continue
			var delta:float=current[id]-previous[id]
			if absf(delta)<.000001:repeats+=1
			worst=maxf(worst,absf(delta-dt*rate))
			samples+=1
		previous=current
		if samples>5 and not pause_test:
			var before:int=deck.position_ticks
			deck.toggle_pause()
			deck._process(.25)
			var stay:Dictionary=room.pose()
			check(deck.position_ticks==before and pose==stay,"Pause preserves the rendered pose")
			deck.toggle_pause()
			pause_test=true
		if render and not current.is_empty() and actual_draws<72:
			var before:=draws
			await RenderingServer.frame_post_draw
			if draws>before:actual_draws+=1
			check(draws>before and room.view.slots==pose.slots,"Draw uses the sampled pose")
	check(deck.finished and deck.error.is_empty(),"End "+deck.error)
	check(expected[path]==[dinner.shift.d.report,Game.s.credits,Game.s.stock],"Exact report, payments and inventory")
	print("REPLAY SERVICE ",path.get_file()," rate ",rate," cadence ",cadence," intervals ",samples," repeated ",repeats," worst ms ",snappedf(1000.*worst,.001)," boarding ",boarding," draws ",actual_draws)
	check(samples>150 and walking>60 and boarding>15,"Exercise arrival, exit and passengers")
	check(repeats==0 and worst<.00001,"Continuous delivery at actual display cadence")
	if render:check(actual_draws==72,"Frame delivery to the renderer")
	deck.stop_playback(false)
	await get_tree().process_frame


func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	Game.test_mode=true
	Game.settings.autopause=false
	Game.settings.motion=true
	Sound.set_levels(0.,0.,0.)
	Game.new_scenario("story",42)
	Game.s.phase="dinner"
	Game.s.day=5
	Game.s.total_days=5
	Game.s.dinner={}
	Game.s.shop={"seats":1,"cook":2,"stove":2,"guard":1,"hangar":2}
	Game.s.stock={"meat":18,"cap":16,"spice":12,"eel":8}
	Game.s.protected_sky=true
	sample=Game.s.duplicate(true)
	host=Root.new()
	host.size=Vector2(1440,810)
	add_child(host)
	deck=host.replay
	# Supply both clocks here, including real 0/2-tick display frames.
	deck.set_process(false)
	deck.set_physics_process(false)
	await get_tree().process_frame
	var base:=ProjectSettings.globalize_path("user://replays/service-%d-"%OS.get_process_id())
	var hand:=base+"manual.akrep"
	var story:=base+"story.akrep"
	if _hand(hand) and _story(story):
		for path in [hand,story]:
			await _play(path,1.,[.92,1.08],DisplayServer.get_name()!="headless")
			await _play(path,1.,[1.])
			await _play(path,.5,[1.])
			await _play(path,2.,[.41,.58,.50,.51])
	for path in [hand,story]:
		if FileAccess.file_exists(path):DirAccess.remove_absolute(path)
	deck.stop_playback(false)
	host.queue_free()
	await get_tree().process_frame
	await Sound.shutdown()
	print("REPLAY SERVICE · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
