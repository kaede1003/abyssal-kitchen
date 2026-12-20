extends "res://tests/reef_gun.gd"
## --hd --movie=/absolute/tide.mp4. Four consecutive live range trials.
## Each is 81 physics frames, sampled at 24 fps and 0.6x playback (54 images).
## Five mobile bats enter each trial with 44 HP. Inputs below are scripted,
## and the range supplies all subsequent motion, hit tests and effects.
const Recorder=preload("res://tests/story_recorder.gd")
const FORMATIONS:=[
	[Vector2(93,-49),Vector2(-19,-33),Vector2(3,41),Vector2(55,-3),Vector2(48,-49)],
	[Vector2(115,-43),Vector2(39,-4),Vector2(-8,-39),Vector2(59,-63),Vector2(-44,-27)],
	[Vector2(84,-57),Vector2(16,-52),Vector2(50,4),Vector2(82,-40),Vector2(35,-72)],
	[Vector2(85,-37),Vector2(42,-19),Vector2(67,-40),Vector2(14,-68),Vector2(47,-88)]]


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var film:=Recorder.new()
	if not film.open(self):
		push_error(film.error)
		get_tree().quit(1)
		return
	for i in 4:
		var parts:Vector2i=SETS[5+i]
		var d:=_arena(parts,{"still":false,"health":44,"armor":4})
		var center:Vector2=d.start_at+FORMATIONS[i][0]
		for j in 5:
			var m:Dictionary=d.meter.mobs[j]
			var at:Vector2=center if not j else center+FORMATIONS[i][j]
			m.p=at
			m.home=at
			m.target=at
		film.mark(Gun.title(parts))
		var branches:=0
		for tick in 81:
			var shot:=Vector2.ZERO
			if tick in [6,29,51,70]:
				shot=d.actor.direction_to(d.foe.p) if d.foe.hp>0 else d.meter.assist(Vector2.RIGHT)
			d.step({"shot":shot,"steer":-1 if tick in range(42,55) else 0})
			if not shot.is_zero_approx() and not d.reef.gun.flares.is_empty():
				branches+=d.reef.gun.flares.back().lines.size()/2
			if film.due(d.DT,.6):await film.sample()
		print("TIDE_DEMO ",Gun.title(parts)," shots ",d.meter.shots," hits ",d.meter.landed," side contacts ",branches," kills ",d.meter.kills)
		_check(d.meter.landed>=3 and branches>=1,"Live hits for "+Gun.title(parts))
		d.free()
	if film.enabled:_check(film.frames==216,"24fps duration")
	var ok:=await film.close()
	await Sound.shutdown()
	get_tree().quit(int(not ok or failures>0))
