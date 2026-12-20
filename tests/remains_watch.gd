extends "res://tests/remains.gd"
## --hd --movie=/absolute/remains.mp4. Real-time lab, tight camera.
## The fixture changes only initial placement, pool material and inputs.
## Damage, rewards, body steering, settling and erosion all run at 60 Hz.
const Recorder=preload("res://tests/story_recorder.gd")
const DEMO:=[["crab","air","岩蟹"],["bat","water","晶翼蝠"],["golem","lava","熔岩傀儡"],["E026","air","镜钳岩蟹"]]


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var film:=Recorder.new()
	if not film.open(self):
		push_error(film.error)
		get_tree().quit(1)
		return
	for take in DEMO:
		var d:=_arena(take[0],take[1])
		d.scale=Vector2.ONE*1.92
		d.position=Vector2(720,475 if take[1]=="air" else 417)-Vector2(247,194)*3.*d.scale
		film.mark(take[2])
		while d.outcome.is_empty():
			_fire(d)
			if film.due(Trial.DT):await film.sample()
		_check(d.outcome=="clear" and d.meter.kills==1 and d.meter.landed>0,"weapon kill "+take[2])
		var sim=d.fauna.aftermath.remains
		_check(sim.bodies.size()==1,"death model "+take[2])
		var ticks:=0
		while ticks<216 and not sim.bodies.is_empty():
			d.advance(Trial.DT)
			if film.due(Trial.DT):await film.sample()
			ticks+=1
		print("REMAINS DEMO ",take[0]," at ",d.frame," shots ",d.meter.shots," hits ",d.meter.landed," ttl frames ",ticks)
		_check(sim.bodies.is_empty() and ticks>(60 if take[1]=="lava" else 120),"final decay "+take[2])
		d.free()
	if film.enabled:_check(film.frames>=144,"at least six seconds at 24 fps")
	var ok:=await film.close()
	await Sound.shutdown()
	get_tree().quit(int(not ok or failures>0))
