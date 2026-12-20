extends Node
## Exercise imported samples, asset routing and voice controls without a fight.
const Bank=preload("res://game/audio/boss_audio.gd")
var checks:=0
var failures:=0


func check(ok:bool,label:String)->void:
	checks+=1
	if ok:return
	failures+=1
	push_error(label)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(1.,0.,0.)
	Bank.play(1,"windup")
	check(Bank._loaded.is_empty(),"Disabled effects skip disk access")
	check(Bank.stream(0,"death")==null and Bank.stream(17,"attack")==null,"Unknown guardian")
	check(Bank.stream(1,"other")==null,"Unknown action")
	var seen:={}
	for no in range(1,17):
		for cue in ["attack","break","death","windup","impact","summon","slash","dash"]:
			var key:="B%03d_%s"%[no,cue]
			var clip:=Bank.stream(no,cue) as AudioStreamOggVorbis
			check(clip!=null,"Missing "+key)
			if not clip:continue
			check(not clip.loop and clip.resource_path.get_file()==key+".ogg","Non-looping "+key)
			check(clip.get_length()>.25 and clip.get_length()<3.,"Length "+key)
			check((clip.get_length()>1.5)==(cue=="death"),"Secondary fall timing "+key)
			check(is_same(clip,Bank.stream(no,cue)),"Cached "+key)
			seen[clip]=true
	check(seen.size()==128,"Each guardian action owns a distinct stream")
	Sound.set_levels(1.,0.,1.)
	var capture:=AudioEffectCapture.new()
	capture.buffer_length=1.
	var slot:=AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,capture)
	Bank.play(9,"attack",.72,-2.)
	var voice:=Sound._voices[0]
	check(voice.playing and voice.stream==Bank.stream(9,"attack"),"Active voice")
	check(voice.bus==Sound._pan_bus(2),"Right pan")
	check(voice.pitch_scale==1. and voice.volume_db==-2.,"Preserve mix")
	Bank.play(11,"death",-3.,8.)
	check(Sound._voices[1].bus==Sound._pan_bus(-3) and Sound._voices[1].volume_db==6.,"Bounded controls")
	check(Sound._duck_hold>=1.2,"Make room for death cue")
	Sound.fx("pickup")
	check(not Sound._voices[2].playing,"Reward pickup leaves the death transient clear")
	var until:=Time.get_ticks_msec()+320
	while Time.get_ticks_msec()<until:
		await get_tree().process_frame
	var peak:=Vector2.ZERO
	var samples:=capture.get_frames_available()
	if samples:
		for frame in capture.get_buffer(samples):
			peak=peak.max(frame.abs())
	AudioServer.remove_bus_effect(0,slot)
	print("GUARDIAN MASTER | ",samples," frames | peak ",peak)
	check(samples>1024 and peak.x>.01 and peak.y>.01 and maxf(peak.x,peak.y)<1.,"Audible stereo release without clipping")
	for voice_slot in Sound._voices:voice_slot.stop()
	Sound.fx("pickup")
	check(Sound._voices[0].playing,"Normal pickup resumes")
	for voice_slot in Sound._voices:voice_slot.stop()
	for i in Sound.MAX_VOICES:Bank.play(8,"summon")
	Bank.play(1,"slash",0.,-9.)
	check(Sound._voices.all(func(v):return v.stream==Bank.stream(8,"summon")),"Low priority cannot steal voices")
	Bank.play(1,"slash")
	check(Sound._voices.any(func(v):return v.stream==Bank.stream(1,"slash")),"Main strike has priority")
	await Sound.shutdown()
	Bank.play(16,"death")
	check(not Sound._voices[0].playing,"No playback after shutdown")
	print("GUARDIAN AUDIO | ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
