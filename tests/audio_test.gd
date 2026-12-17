extends Node
## Exercise the real mixer, including a short capture via the headless audio driver.
## godot --headless --path . res://tests/audio_test.tscn

var errors := 0
var checks := 0
var capture := AudioEffectCapture.new()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("Audio: " + message)


func check_assets() -> void:
	for id in Sound.MUSIC + Sound.SHAFT:
		var stream := Sound._score(id)
		check(stream != null and stream.loop and stream.get_length() >= 39.0, "Loop " + id)
		if id in Sound.SHAFT:
			check(absf(stream.get_length()-80.0) < .001, "Synchronous length " + id)
	for id in Sound.EFFECTS:
		for i in int(Sound.VARIANTS.get(id,1)):
			var name_id: String = id + (str(i+1) if i else "")
			var stream := load(Sound.ROOT + "fx/" + name_id + ".wav") as AudioStreamWAV
			check(stream != null and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED
					and stream.get_length() > .045, "One-shot " + name_id)


func check_fades() -> void:
	Sound.music("title")
	Sound._process(.50)
	check(Sound._players.title.playing,"Title plays")
	Sound.music("dive")
	Sound._process(.22)
	check(Sound._energy.title > 0 and Sound._energy.dive > 0,"Crossfade started")
	check(is_equal_approx(Sound._energy.title+Sound._energy.dive,1.0),"Constant power")
	Sound.music("depths")
	Sound._process(.05)
	var stream := Sound._ensemble
	Sound.music("battle")
	Sound._process(.1)
	Sound.music("boss")
	Sound._process(.31)
	check(Sound._energy == {"boss":1.0},"Redirect interrupted fades")
	check(stream == Sound._ensemble and Sound._players.shaft.playing,"Keep one shaft transport")
	check(not Sound._players.title.playing,"Outgoing channel retired")
	for i in Sound.SHAFT.size():
		var db_level := stream.get_sync_stream_volume(i)
		check(db_level > -.01 if i == 3 else db_level < -70,"Isolated shaft layer %s" % i)
	Sound.music("boss")
	check(Sound._fade_left == 0.0, "Repeating a cue does not reset playback")


func check_effects() -> void:
	Sound.fx("dig", -.67)
	Sound.fx("dig", -.67)
	check(count_voices()==1,"Duplicate impacts debounced")
	check(Sound._voices[0].bus == Sound._pan_bus(-2),"Spatial left send")
	var variant := int(Sound._last_variant.dig)
	Sound._effect("dig")
	check(Sound._last_variant.dig != variant,"Avoid immediate timbre repeats")
	Sound.fx("achievement")
	Sound.fx("win")
	Sound._process(.16)
	check(count_voices()==2, "No doubled victory fanfare")
	check(Sound._duck > .9,"Focus effect ducks music")
	Sound.set_levels(.73,.5,0)
	Sound.fx("alarm")
	check(count_voices()==2,"Muted effects skipped")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(Sound.FX_BUS)),"Mute effects bus")
	Sound.set_levels(0,0,1)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(Sound.OUT_BUS)),"Master mute")
	for player in Sound._voices:
		player.stop()
	Sound.set_levels(1,1,1)
	Sound._process(2.0)


func count_voices() -> int:
	var count := 0
	for player in Sound._voices:
		if player.playing:
			count += 1
	return count


func wait_mixer(ms: int) -> void:
	# The dummy driver runs in real time even during fixed-fps testing.
	var end := Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<end:
		await get_tree().process_frame


func check_output() -> void:
	capture.buffer_length = 1.0
	AudioServer.add_bus_effect(0,capture)
	for id in ["boss","dive","depths","battle","dinner"]:
		Sound.music(id)
		Sound._process(1.0)
		await wait_mixer(88)
		capture.clear_buffer()
		await wait_mixer(171)
		var count := capture.get_frames_available()
		check(count > 1024,"Audio thread delivered " + id)
		if count:
			var buffer := capture.get_buffer(count)
			var peak := 0.0
			for frame in buffer:
				peak = maxf(peak,maxf(absf(frame.x),absf(frame.y)))
			check(peak > .002 and peak < 1.0, "Non-silent unclipped " + id)
	Sound.music("silence")
	Sound._process(.6)
	check(Sound._energy.is_empty(),"Fade to silence")
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	await wait_mixer(113)


func check_loop_points() -> void:
	# Seek close to the end and verify that actual decoding crosses the splice.
	var probes: Array[AudioStreamPlayer] = []
	for id in Sound.MUSIC + Sound.SHAFT:
		var p := AudioStreamPlayer.new()
		p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		p.bus = Sound.SCORE_BUS
		p.volume_db = -26.0
		add_child(p)
		p.stream = Sound._score(id)
		p.play(p.stream.get_length() - .24)
		probes.append(p)
	var end := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < end:
		await wait_mixer(50)
		if probes.all(func(p): return p.get_playback_position() < 5.0):
			break
	for p in probes:
		check(p.playing and p.get_playback_position() < 5.0, "Loop point " + p.stream.resource_path)
		p.stop()


func _ready() -> void:
	Sound.set_process(false)
	check_assets()
	check_fades()
	check_effects()
	await check_output()
	await check_loop_points()
	Sound.music("boss")
	Sound.fx("landing")
	await Sound.shutdown()
	check(count_voices()==0 and not Sound._players.shaft.playing, "Graceful audio shutdown")
	print("AUDIO · %d checks | %d failed" % [checks,errors])
	get_tree().quit(1 if errors else 0)
