extends Control
## Exercise the actual comic, bus routing and orbital flight code without
## touching slots. godot --headless res://tests/opening_test.tscn
const Comic = preload("res://game/screen/comic.gd")
const Opening = preload("res://game/art/opening.gd")
const UI = preload("res://game/ui/ui.gd")

var checks := 0
var errors := 0
var scene: Comic
var phases: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.test_mode = true
	Game.settings.autopause = false
	Game.settings.motion = true
	theme = UI.make_theme()
	Game.phase_changed.connect(func(phase: String): phases.append(phase))
	await _timeline()
	await _audio()
	await _inputs()
	_travel()
	scene.free()
	await Sound.shutdown()
	print("OPENING · %d checks | %d failed" % [checks,errors])
	get_tree().quit(1 if errors else 0)


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(note)


func _open(phase := "intro", legacy := false) -> void:
	if is_instance_valid(scene):
		scene.free()
	phases.clear()
	Game.s = Game._initial("story",72633)
	Game.s.phase = phase
	Game.s.look = 49
	Game.s.hull = 3
	Game.s.intro_page = 1 if legacy else 0
	scene = Comic.new()
	scene.process_mode = Node.PROCESS_MODE_PAUSABLE
	scene.size = UI.RECT.size
	add_child(scene)
	scene.set_process(false)


func _area(points: PackedVector2Array) -> float:
	var square := 0.0
	for i in points.size():
		square += points[i-1].cross(points[i])
	return absf(square*.5)


func _timeline() -> void:
	_open()
	var comic: Opening = scene.page
	_check(scene.stage=="page" and scene.skip.text=="跳过","Intro jumps straight into the comic")
	_check(scene.find_children("*","Button",true,false).size() == 1,"Skip is the only button")
	var expected := (Opening.RIGHT-Opening.LEFT)*(Opening.BOTTOM-Opening.TOP)
	for calm in [false,true]:
		Game.settings.motion = not calm
		for step in 961:
			var t := step/60.0
			comic.seek(t)
			var coverage := 0.0
			var seen := []
			for i in comic.frames.size():
				var frame := comic.frames[i]
				if frame.visible:
					coverage += _area(frame.polygon)
					seen.append(i)
			# A sub-ten-pixel sliver is discarded behind the panel ink.
			_check(absf(coverage-expected) < expected*.018,"Panel coverage %.3f at %.3fs" % [coverage/expected,t])
			if step == 15: _check(seen == [0],"Voyage")
			if step == 113: _check(seen == [0,1],"Delivery")
			if step == 306: _check(seen == [0,1,2],"Impact")
			if step == 520: _check(seen == [3],"Descent")
			if step == 668: _check(seen == [3,4],"Soup")
			if step == 907: _check(seen == [3,4,5],"Service")
	Game.settings.motion = true
	_check(not comic.voice.playing,"Inspection is silent")
	_open()
	scene._process(15.98)
	_check(Game.s.phase=="intro","No automatic early dismissal")
	scene._process(.03)
	_check(phases==["base"] and scene.stage=="done","Natural 16-second exit")
	scene._process(.6)
	scene._next()
	_check(phases==["base"],"Only one transition")
	_check(Game.s.intro_page==1 and Game.s.look==49 and Game.s.hull==3,"Loadout remains intact")
	await get_tree().process_frame


func _audio() -> void:
	_open()
	var comic: Opening = scene.page
	var expected := [2.76,2.729,2.95,2.60]
	for i in 4:
		var clip: AudioStream = comic.vocals[i]
		_check(clip!=null,"Mandarin line %d" % (i+1))
		if not clip: continue
		_check(absf(clip.get_length()-expected[i]) < .12,"Voice duration")
		comic.seek(Opening.VOICE_TIMES[i]-.012)
		comic.stop()
		comic.advance(.005)
		_check(not comic.voice.playing,"No early speech")
		comic.advance(.017)
		_check(comic.voice.stream==clip and comic.voice.playing,"Voice cue %d" % (i+1))
	_check(comic.voice.bus==Sound.FX_BUS,"Voice follows effects level")
	for player in comic._players:
		_check(player.bus==Sound.FX_BUS,"Scene effect follows effects level")
	Sound.set_levels(1,1,0)
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index(comic.voice.bus)),"Muted effects")
	Sound.set_levels(0,1,1)
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index(Sound.OUT_BUS)),"Muted master")
	var before := comic.at
	scene.set_process(true)
	get_tree().paused = true
	await get_tree().process_frame
	_check(comic.at==before and not comic.voice.can_process(),"Paused animation")
	_check(comic.voice.stream_paused,"Paused voice")
	get_tree().paused = false
	scene.set_process(false)
	_check(not comic.voice.stream_paused,"Resumed voice")
	await get_tree().process_frame
	comic.seek(4.08)
	comic.advance(.1)
	var heard := false
	for player in comic._players:
		heard = heard or player.playing
	_check(heard,"Impact sound")
	_check(scene.handle_back(),"Escape integration")
	_check(not comic.voice.playing,"Skip cuts speech")
	for player in comic._players:
		_check(not player.playing,"Skip cuts crash sounds")
	_check(phases == ["base"],"Game enters the camp immediately")


func _key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	get_viewport().push_input(event,true)


func _inputs() -> void:
	for code in [KEY_ESCAPE,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
		_open()
		await get_tree().process_frame
		_key(KEY_A)
		_check(Game.s.phase=="intro","Unrelated key ignored")
		_key(code)
		_check(phases == ["base"],"Skip key %d" % code)
	_open()
	await get_tree().process_frame
	var p := scene.skip.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.global_position = p
	motion.position = p
	get_viewport().push_input(motion,true)
	for pressed in [true,false]:
		var click := InputEventMouseButton.new()
		click.pressed = pressed
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = p
		click.global_position = p
		get_viewport().push_input(click,true)
	_check(phases == ["base"],"Mouse skip")


func _travel() -> void:
	_open("intro",true)
	_check(scene.stage=="entry" and not scene.flight.depart,"Resume legacy landing save")
	scene._process(6)
	_check(phases==["base"],"Old save recovers to camp")
	_open("ending")
	_check(scene.stage=="exit" and scene.flight.depart,"Takeoff")
	_check(not scene.handle_back(),"Back still opens pause in flight")
	scene._next()
	_check(phases==["credits"],"Story departure")
	_open("landing")
	Game.s.landing = {"sale":132,"cost":3,"gift":"stone","qty":1}
	_check(scene.stage=="entry" and not scene.flight.depart,"Orbital landing retained")
	scene._process(6)
	_check(scene.stage=="summary" and phases.is_empty(),"Landing summary")
	scene._next()
	_check(phases==["base"] and Game.s.landing.is_empty(),"New planet opens")
