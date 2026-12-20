extends "res://tests/warden_pursuit.gd"


func _ready()->void:
	Game.test_mode=true
	Game.new_scenario("endless",43)
	Game.s.clues=3
	Sound.set_levels(0,0,0)
	for n in [7,10,16]:
		for side in [-1,1]:
			for test in ["still","guard","wall","save"]:_cast(n,side,test)
	await Sound.shutdown()
	print("WARDEN SORCERY · ",checks," checks | ",failed," failed")
	get_tree().quit(1 if failed else 0)


func _cast(n:int,side:int,mode:String)->void:
	var f=_setup(n,side)
	var b=f.wyrm
	var d=f.dive
	var m:Dictionary=f.guardian
	var o:Vector2=d.center_of(d.vault)+Vector2.DOWN*10.
	m.p=o+Vector2(side*59,-80)
	d.actor=o+Vector2(-side*50,-55)
	m.round=2
	m.hunt_turn=2
	m.state="charge"
	m.target=d.actor
	b.prepare(f,m)
	if not m.has("storm"):
		check(false,"Third native cast "+str(n))
		d.finish()
		return
	if mode=="wall":
		if n==16:
			for x in range(-8,9):d.shell[Vector2i(d.vault.x+x,d.vault.y-4)]=1
		else:
			for y in range(8):d.shell[Vector2i(d.vault.x,d.vault.y-y)]=1
	m.brace=mode=="guard"
	check(m.lanes.size()>=11 and m.fired==0 and d.impacts==0,"No preview damage")
	b.strike(f,m)
	var locked:Vector2=m.target
	check(d.impacts==0,"Contact follows travel")
	for frame in ceili(m.window/DT)+1:
		m.timer=maxf(0.,m.timer-DT)
		if frame==21 and mode=="save":
			m.lanes=Game.storage._as_ints(JSON.parse_string(JSON.stringify(m.lanes,"",false,true)))
		b.resolve(f,m)
		if d.impacts==0 and frame<7:check(m.target==locked,"Fixed emission position")
	check(m.fired==(1<<m.lanes.size())-1,"All projectiles terminated")
	check(d.impacts==(1 if mode in ["still","save"] else 0),"Cover and contact %d %s %d hits %d"%[n,mode,side,d.impacts])
	b.finish(f,m)
	check(not m.has("storm") and m.lanes.is_empty(),"No stale projectile")
	d.finish()
