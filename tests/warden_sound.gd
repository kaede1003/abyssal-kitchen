extends "res://tests/gate_finale.gd"
## Gameplay dispatch to the actual FX voices. Calls triggered by offscreen
## fixtures or repeated damage callbacks must not spend extra mixer slots.
const Voice=preload("res://game/world/warden_sound.gd")
const Pattern=preload("res://tests/warden_patterns.gd")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0.,0.,0.)
	Game.new_scenario("endless",43)
	Game.s.clues=3
	Game.s.gear.rope=3
	Game.s.warden="B001"
	Game.s.site_x=-10
	Game.go("base")
	check(Game.start_dive(),"Enter the test vault")
	_mount()
	d.hide()
	d.rope.center=Dive.center_of(d.cave.vault+Vector2i(1,-1))
	d._update_position()
	d.view.cam=d.view._target()
	Sound.set_levels(.85,0.,1.)
	var matrix:=Pattern.new()
	for no in range(1,17):
		_reset()
		if no==14:
			var f=d.fauna
			f.wyrm=f.Wyrm.new()
			var m:Dictionary=f.add("boss",d.cave.vault)
			f.guardian=m
			f._prepare(m)
			f._strike(m)
		else:matrix._sequence(no,1)
		var name_id:="B%03d_"%no
		check(_count(name_id+"windup")==1,name_id+"wind-up on prepare")
		var attack:=_count(name_id+"attack")+_count(name_id+"slash")+_count(name_id+"dash")
		check(attack>0 and attack<6,name_id+"attack dispatch")
		_reset()
		_fall(no,true)
		check(_count(name_id+"death")==1,name_id+"single death after duplicate defeat signal")
		check(_count("win")==0,name_id+"no overlapping generic victory cue")
	check(matrix.failed==0,"Stationary contacts still resolve")
	matrix.free()
	_limits()
	d.free()
	await Sound.shutdown()
	print("WARDEN SOUND · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))


func _reset()->void:
	for player in Sound._voices:player.stop()
	Voice._recent.clear()


func _count(cue:String)->int:
	var num:=0
	for player in Sound._voices:
		if player.playing and player.stream.resource_path.get_file().get_basename()==cue:num+=1
	return num


func _limits()->void:
	_reset()
	var at:=Vector2(98.,20.)
	for i in 35:Voice.rock(3,at,Vector2.ZERO,1+i)
	check(_count("B003_break")==1,"Simultaneous tile contacts coalesce")
	check(Sound._voices[0].bus==Sound._pan_bus(2),"Right-hand face")
	var light:=Sound._voices[0].volume_db
	_reset()
	Voice.rock(3,-at,Vector2.ZERO,6)
	check(Sound._voices[0].bus==Sound._pan_bus(-2) and Sound._voices[0].volume_db>light,"Louder cluster on the other side")
	Voice.play(8,"attack",Vector2(600.,0.),Vector2.ZERO)
	check(_count("B008_attack")==0,"Distant strikes do not starve the pool")
	Voice.play(13,"dash",at,Vector2.ZERO,-9.,"escort")
	Voice.play(13,"dash",at,Vector2.ZERO)
	check(_count("B013_dash")==2,"Minor and major voices are independent")
	Sound.set_levels(.85,0.,0.)
	Voice.play(1,"summon",at,Vector2.ZERO)
	check(_count("B001_summon")==0,"Muted FX")
	Sound.set_levels(0.,0.,1.)
	Voice.play(9,"death",-at,Vector2.ZERO)
	check(_count("B009_death")==0,"Muted output")
