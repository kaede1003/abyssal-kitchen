extends Node
## Two independent mixers. The shaft uses four phase-locked arrangements,
## so changing threat or depth never restarts a phrase or drops the beat.

const ROOT := "res://game/audio/"
const MUSIC := ["title","intro","base","dinner","credits","space"]
const SHAFT := ["dive","depths","battle","boss"]
const EFFECTS := [
	"click","back","select","deny","buy","upgrade","launch","open","type",
	"step","dig","break","break2","pickup","splash","swing","shoot","hit","hurt",
	"death","alarm","rope","jump","roar","win","bell","cook","serve","angry",
	"cash","clue","achievement","whoosh","tea","bomb","hiss","charge","blast",
	"bubble","seal","landing","servo","thruster",
	"riposte","trinity","ion_snap","fuse_pop","lash_crack","primora_splash"
]
const VARIANTS := {"step":3, "dig":3, "break":2, "hit":3, "hurt":2, "shoot":2}
const COOLDOWN_MS := {
	"riposte":114, "trinity":290, "ion_snap":82, "fuse_pop":105, "lash_crack":122,
	"select":54, "type":43, "deny":164, "step":104, "dig":107, "break":84,
	"pickup":118, "hit":61, "hurt":114, "alarm":600, "bubble":600, "hiss":360,
	"splash":220, "jump":95, "rope":168, "bell":146, "cook":82, "cash":104,
	"thruster":150, "servo":155, "landing":540, "serve":83, "angry":227, "achievement":620, "blast":104, "roar":720
}
const PITCH_JITTER := {
	"ion_snap":.046, "fuse_pop":.073, "lash_crack":.08,
	"step":.096, "dig":.062, "break":.093, "hit":.102, "hurt":.045, "shoot":.061,
	"rope":.043, "swing":.071, "jump":.056, "type":.124, "splash":.094, "cook":.107,
	"servo":.038, "thruster":.061, "bubble":.149, "angry":.071, "hiss":.08, "bomb":.041
}
const FOCUS := ["win","death","launch","seal","roar","achievement","upgrade","clue","primora_splash"]
const MAX_VOICES := 16
const OUT_BUS := &"Kitchen Out"
const SCORE_BUS := &"Kitchen Score"
const FX_BUS := &"Kitchen FX"

var _master := .9
var _music_level := .8
var _fx_level := 1.0
var _paused_mix := 0.0
var _duck := 0.0
var _duck_hold := 0.0
var _filter := AudioEffectLowPassFilter.new()

var _selected := "silence"
var _energy := {}
var _players := {}
var _resume := {}
var _ensemble: AudioStreamSynchronized
var _fade_left := 0.0

var _voices: Array[AudioStreamPlayer] = []
var _breath_voice: AudioStreamPlayer
var _one_shots := {}
var _last_time := {}
var _last_variant := {}
var _rng := RandomNumberGenerator.new()
var _pending_reward := false
var _focus_until := 0
var _shutdown_at := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.2
	limiter.release = .12
	AudioServer.add_bus_effect(_make_bus(OUT_BUS, &"Master"), limiter)
	_filter.cutoff_hz = 17000.0
	AudioServer.add_bus_effect(_make_bus(SCORE_BUS, OUT_BUS), _filter)
	_make_bus(FX_BUS, OUT_BUS)
	# Fixed pan sends keep localized sounds independent without a world camera.
	for i in [-3,-2,-1,1,2,3]:
		var panner := AudioEffectPanner.new()
		panner.pan = i * .25
		AudioServer.add_bus_effect(_make_bus(_pan_bus(i), FX_BUS), panner)
	# Keep both music and one-shots on the Godot DSP path on Web as well.
	for i in range(MAX_VOICES):
		var player := AudioStreamPlayer.new()
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		player.bus = FX_BUS
		add_child(player)
		_voices.append(player)
	set_levels(_master, _music_level, _fx_level)


func _make_bus(bus: StringName, target: StringName) -> int:
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus)
	AudioServer.set_bus_send(index, target)
	return index


func _pan_bus(index: int) -> StringName:
	return FX_BUS if index == 0 else StringName("Kitchen Pan %d" % index)


func _level(bus: StringName, value: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_mute(index, value <= 0.0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value,.0001)))


func set_levels(master: float, music_level: float, fx_level: float) -> void:
	_master = clampf(master,0.0,1.0)
	_music_level = clampf(music_level,0.0,1.0)
	_fx_level = clampf(fx_level,0.0,1.0)
	_level(OUT_BUS, _master)
	_update_score_level()
	_level(FX_BUS, _fx_level)


func _score(id: String) -> AudioStreamOggVorbis:
	var stream := load(ROOT + "music/" + id + ".ogg") as AudioStreamOggVorbis
	if stream:
		stream.loop = true
	return stream


func _start(group: String) -> void:
	if not _players.has(group):
		var player := AudioStreamPlayer.new()
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		player.bus = SCORE_BUS
		if group == "shaft":
			_ensemble = AudioStreamSynchronized.new()
			_ensemble.stream_count = SHAFT.size()
			for i in SHAFT.size():
				_ensemble.set_sync_stream(i, _score(SHAFT[i]))
				_ensemble.set_sync_stream_volume(i, -80.0)
			player.stream = _ensemble
		else:
			player.stream = _score(group)
			player.volume_db = -80.0
		_players[group] = player
		add_child(player)
	var channel: AudioStreamPlayer = _players[group]
	if not channel.playing:
		channel.play(float(_resume.get(group,0.0)))


func music(id: String) -> void:
	if _shutdown_at >= 0 or id == _selected:
		return
	if id != "silence" and id not in MUSIC and id not in SHAFT:
		push_warning("Unknown music cue: " + id)
		return
	_fade_left = .92
	if id in SHAFT and _selected in SHAFT:
		_fade_left = .29 if id in ["battle","boss"] else .87
	elif _selected == "silence":
		_fade_left = .47
	elif id == "silence":
		_fade_left = .54
	_selected = id
	if id != "silence":
		_energy[id] = _energy.get(id, 0.0)
		_start("shaft" if id in SHAFT else id)


func _crossfade(delta: float) -> void:
	# Interpolate power rather than dB. Every unfinished fade can be redirected.
	var fraction := minf(delta / _fade_left, 1.0)
	_fade_left = maxf(_fade_left-delta,0.0)
	var shaft_audible := false
	for id in _energy.keys():
		var weight := lerpf(float(_energy[id]), 1.0 if id == _selected else 0.0, fraction)
		var gain_db := linear_to_db(maxf(.0001,sqrt(weight)))
		if id in SHAFT:
			_ensemble.set_sync_stream_volume(SHAFT.find(id), gain_db)
			shaft_audible = shaft_audible or weight > 0.0 or id == _selected
		else:
			_players[id].volume_db = gain_db
			if weight <= 0.0 and id != _selected:
				_stop(id)
		if weight <= 0.0 and id != _selected:
			_energy.erase(id)
		else:
			_energy[id] = weight
	if not shaft_audible and _ensemble:
		_stop("shaft")


func _stop(group: String) -> void:
	var player: AudioStreamPlayer = _players[group]
	if not player.playing:
		return
	# Continue long day/night themes across short visits to the surface.
	if group in ["base","dinner","shaft"]:
		_resume[group] = player.get_playback_position()
	player.stop()


func _choose_voice(important: bool) -> AudioStreamPlayer:
	var oldest: AudioStreamPlayer
	var age := -1.0
	for voice in _voices:
		if not voice.playing:
			return voice
		if important:
			var played := voice.get_playback_position()
			if played > age:
				oldest = voice
				age = played
	return oldest


func _effect(id: String) -> AudioStream:
	var file := id
	if VARIANTS.has(id):
		var count: int = VARIANTS[id]
		var i := (int(_last_variant.get(id,0)) + _rng.randi_range(1,count-1)) % count
		_last_variant[id] = i
		if i:
			file += str(i+1)
	if not _one_shots.has(file):
		_one_shots[file] = load(ROOT+"fx/"+file+".wav")
	return _one_shots[file]


func fx(id: String, pan: float = 0.0) -> void:
	if _shutdown_at >= 0 or _master <= 0 or _fx_level <= 0:
		return
	if id not in EFFECTS:
		push_warning("Unknown sound cue: " + id)
		return
	# Awards can share a frame with a longer victory or upgrade fanfare.
	if id == "achievement":
		_pending_reward = true
		return
	_play(id, pan)


# Bubble cues are also used by wildlife, plants and collectibles. Only
# the diver's own breath should be cut short on surfacing or recall.
func exhale() -> void:
	if _breath_voice and _breath_voice.playing:return
	if _shutdown_at<0 and _master>0 and _fx_level>0:_play("bubble",0.,true)


func stop_breath() -> void:
	if _breath_voice:
		_breath_voice.stop()
		_breath_voice=null


func _play(id: String, pan: float, breath:=false) -> void:
	var now := Time.get_ticks_msec()
	var elapsed := now - int(_last_time.get(id,-10000))
	if elapsed < int(COOLDOWN_MS.get(id,36)):
		return
	var important := id in FOCUS
	var voice := _choose_voice(important or id in ["alarm","hurt","charge","blast"])
	if not voice:
		return
	var stream := _effect(id)
	if not stream:
		return
	_last_time[id] = now
	var variation := float(PITCH_JITTER.get(id,0.0))
	if voice==_breath_voice:_breath_voice=null
	if breath:_breath_voice=voice
	voice.stream = stream
	voice.pitch_scale = 1.0 + _rng.randf_range(-variation,variation)
	voice.volume_db = -2.7 if elapsed < 260 and not important else 0.0
	voice.bus = _pan_bus(roundi(clampf(pan,-1.0,1.0)*3.0))
	voice.play()
	if important:
		_focus_until = now + 700
		_duck_hold = .87 if id in ["win","death","launch","roar"] else .35


## Authored stereo effects use the same FX slider, voice budget, pause
## policy, panners and limiter as other sounds. Preserve their pitch and
## onset timing, including when a replay runs faster than wall time.
func guardian(clip: AudioStream, cue: String, pan: float, gain_db: float) -> void:
	if _shutdown_at >= 0 or _master <= 0.0 or _fx_level <= 0.0 or not clip:return
	var important:=cue=="death" or (gain_db>=-6. and cue in ["attack","impact","dash","slash"])
	var voice:=_choose_voice(important)
	if not voice:return
	if voice==_breath_voice:_breath_voice=null
	voice.stream=clip
	voice.pitch_scale=1.
	voice.volume_db=clampf(gain_db,-48.,6.)
	voice.bus=_pan_bus(roundi(clampf(pan,-1.,1.)*3.))
	voice.play()
	if cue=="death":
		# The reward can arrive on this frame. Let the death transient
		# take its place for one normal pickup cooldown.
		var now:=Time.get_ticks_msec()
		_last_time["pickup"]=now
		_focus_until=now+1200
		_duck_hold=maxf(_duck_hold,1.24)
	elif cue in ["attack","dash","slash"]:
		_duck_hold=maxf(_duck_hold,.22)


func _process(delta: float) -> void:
	if _pending_reward:
		_pending_reward = false
		if Time.get_ticks_msec() >= _focus_until:
			_play("achievement",0.0)
	if _fade_left > 0:
		_crossfade(delta)
	var old_pause := _paused_mix
	var old_duck := _duck
	_paused_mix = move_toward(_paused_mix,1.0 if get_tree().paused else 0.0,delta*5.2)
	_duck_hold = maxf(0.0,_duck_hold-delta)
	_duck = move_toward(_duck,1.0 if _duck_hold>0 else 0.0,delta*(13.0 if _duck_hold>0 else 1.85))
	if old_pause != _paused_mix or old_duck != _duck:
		_filter.cutoff_hz = 17000.0 * pow(.087, _paused_mix)
		_update_score_level()


func _update_score_level() -> void:
	_level(SCORE_BUS, _music_level * db_to_linear(-5.3*_duck - 6.0*_paused_mix))


## Call once the last save has succeeded, before SceneTree.quit().
## The mixer releases its playback refs asynchronously. Use wall time because
## tests can run many simulated frames per physical audio block.
func shutdown() -> void:
	if _shutdown_at < 0:
		_shutdown_at = Time.get_ticks_msec() + 125
		set_process(false)
		for player in _players.values():
			player.stop()
		for voice in _voices:
			voice.stop()
	while Time.get_ticks_msec() < _shutdown_at:
		await get_tree().process_frame
