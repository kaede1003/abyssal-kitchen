extends Node
## End-to-end input via the same viewport as the desktop game.
const Root=preload("res://game/main.gd")
const Tape=preload("res://game/replay/tape.gd")
var host
var deck
var checks:=0
var failed:=0
var path:=""
var proof:=""


func check(value:bool,reason:String)->bool:
	checks+=1
	if not value:
		failed+=1
		push_error(reason)
	return value


func key(code:int)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=code
		get_viewport().push_input(e,true)


func click(p:Vector2)->void:
	var over:=InputEventMouseMotion.new()
	over.position=p
	over.global_position=p
	get_viewport().push_input(over,true)
	for down in [true,false]:
		var b:=InputEventMouseButton.new()
		b.position=p
		b.global_position=p
		b.button_index=MOUSE_BUTTON_LEFT
		b.pressed=down
		b.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		get_viewport().push_input(b,true)


func wait_ticks(number:int)->void:
	for i in number:await get_tree().physics_frame


func wait_for(phase:String)->bool:
	for i in 160:
		await get_tree().process_frame
		if host.phase==phase and not host.changing:return true
	return check(false,"Cannot reach "+phase+" from "+host.phase+" · "+deck.error)


func shot(name:String)->void:
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(proof.path_join(name+".png"))==OK,"Screenshot "+name)


func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	Game.test_mode=true
	Game.settings.motion=false
	Game.settings.autopause=false
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="):proof=arg.trim_prefix("--proof=")
	if not proof.is_empty():DirAccess.make_dir_recursive_absolute(proof)
	path=ProjectSettings.globalize_path("user://replays/self-%d.akrep"%OS.get_process_id())
	host=Root.new()
	host.size=Vector2(1440,810)
	add_child(host)
	deck=host.replay
	await wait_ticks(3)
	await _exercise()
	if is_instance_valid(host):
		deck.stop_playback(false)
		if deck.recording:deck.save_recording("","")
		host.queue_free()
		await get_tree().process_frame
	if proof.is_empty() and FileAccess.file_exists(path):DirAccess.remove_absolute(path)
	await Sound.shutdown()
	print("REPLAY ROUNDTRIP · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))


func _exercise()->void:
	key(KEY_F8)
	if not check(deck.opened and get_tree().paused,"F8 opens the library"):return
	await shot("library")
	if not check(deck.start_recording() and deck.armed,"Arm at title"):return
	Game.new_game("story",42)
	if not await wait_for("intro"):return
	if not check(deck.recording,"Recording on first mount"):return
	key(KEY_SPACE)
	if not await wait_for("base"):return
	var pack_btn:Control=host.screen.hud.get_node("Pack")
	click(pack_btn.get_global_rect().get_center())
	await wait_ticks(20)
	if not check(is_instance_valid(host.screen.overlay),"Real pack opens"):return
	key(KEY_ESCAPE)
	await wait_ticks(6)
	key(KEY_ENTER)
	if not await wait_for("dive"):return
	var d=host.screen
	d.set_physics_process(false)
	# Supply deterministic held inputs even on display-less workers.
	for i in 160:
		d.advance(1./60.,0,true,false,Vector2.DOWN)
		await get_tree().physics_frame
	key(KEY_TAB)
	await wait_ticks(7)
	check(d.card=="map","Real map")
	key(KEY_TAB)
	for i in 40:
		d.advance(1./60.,0,false,false,Vector2.ZERO,Vector2.RIGHT)
		await get_tree().physics_frame
	var at:Vector2=d.actor
	var air:float=d.oxygen
	var current:int=deck.record_ticks
	key(KEY_F8)
	await wait_ticks(5)
	check(current==deck.record_ticks,"Opening the library does not record idle time")
	await shot("saving")
	if not check(deck.save_recording(path,"实际航行 · 光井归途"),"Save "+deck.error):return
	deck.close_library()
	var file:=Tape.new()
	if not check(file.open(path),"Open "+file.error):return
	check(file.info.seed==42 and file.info.total>200,"Metadata")
	if not check(file.info.parts.size()==3,"Intro, surface and dive"):return
	var record:=file.get_part(2)
	print("RECORDED ",file.info," | ",record.events.size()," dive events")
	check(record.events.size()<28,"Held actions compressed")
	file.close()
	var credits:int=Game.s.credits
	var old_slot:int=Game.slot
	var old_scene=host.screen
	var ledger:Dictionary=Game.s
	if not check(deck.open_replay(path),"Load replay "+deck.error):return
	check(Game.replay_playing,"Replay guard")
	key(KEY_SPACE)
	var held:int=deck.position_ticks
	await wait_ticks(6)
	check(deck.paused and held==deck.position_ticks,"Pause")
	# Exercise the hit targets through the viewport, without moving the OS pointer.
	click(Vector2(715,734))
	if not check(deck.panel.transport.cuts.visible,"Open chapter selector during pause"):return
	click(Vector2(715,734))
	check(not deck.panel.transport.cuts.visible,"Close chapter selector")
	key(KEY_EQUAL)
	check(deck.speed==2,"Double speed")
	key(KEY_RIGHT)
	check(deck.index==1 and host.phase=="base","Next chapter")
	key(KEY_LEFT)
	check(deck.index==0,"Previous chapter")
	deck.set_speed(.25)
	check(deck.speed==.25,"Slow motion")
	deck.set_speed(8.)
	var opened_pack:=false
	for i in 280:
		await get_tree().process_frame
		if host.phase=="base" and is_instance_valid(host.screen.overlay):opened_pack=true
		if deck.finished:break
	check(opened_pack,"Pack is visible in playback")
	var transport=deck.panel.transport
	var meter:Rect2=preload("res://game/world/dive_hud.gd").BOSS
	check(not meter.intersects(transport.bar.get_rect()),"Expanded replay controls clear the boss")
	check(not meter.intersects(transport.tab.get_rect()),"Collapsed player clears the boss")
	check(transport.cuts.get_rect().end.y<transport.bar.position.y,"Chapter list clears playback controls")
	if not check(deck.finished and deck.error.is_empty() and host.phase=="dive","End of replay "+deck.error):return
	print("REPLAY END ",host.screen.actor," vs ",at," air ",host.screen.oxygen," vs ",air)
	check(host.screen.actor.is_equal_approx(at) and absf(host.screen.oxygen-air)<.001,"Exact end position and oxygen")
	await shot("ending")
	key(KEY_R)
	check(deck.index==0 and not deck.finished,"Restart")
	Game.s.credits+=111
	Game.fleet["test"]=true
	Game.test_mode=false
	check(Game.save_game() and not Game.read_slot(1),"Persistence locked")
	Game.test_mode=true
	key(KEY_ESCAPE)
	check(deck.opened and not Game.replay_playing,"Exit to library")
	deck.close_library()
	check(is_same(Game.s,ledger) and host.screen==old_scene and Game.slot==old_slot,"Live game restored")
	check(Game.s.credits==credits and not Game.fleet.has("test") and host.screen.actor==at,"Live state unmodified")
	check(not deck.open_replay(path+".missing") and host.screen==old_scene,"Bad file leaves game alone")
