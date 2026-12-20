extends "res://tests/warden_pursuit.gd"
## Run the real preparation and contact code in a chamber whose tiles can
## be installed or removed between individual simulation ticks.
const Beam=preload("res://game/world/warden_laser.gd")


func _ready()->void:
	Game.test_mode=true
	Game.new_scenario("endless",43)
	Game.s.clues=3
	Sound.set_levels(0.,0.,0.)
	for no in [13,16]:
		for field in [false,true]:
			for side in [-1,1]:
				for late in [false,true]:
					for mode in ["direct","edge","clear","parry","shelter","opened","seal","after","enter","echo","reload","sidewall"]:
						_trial(no,field,side,late,mode)
	await Sound.shutdown()
	print("LASER · ",checks," checks | ",failed," failed")
	get_tree().quit(1 if failed else 0)


func _trial(no:int,field:bool,side:int,late:bool,mode:String)->void:
	var f=_setup(no,side)
	var b=f.wyrm
	var d=f.dive
	var m:Dictionary=f.guardian
	var n:=4 if no==13 else 2
	var label:="%d %s %s %s "%[no,field,late,mode]
	var focus:Vector2=b.origin+Vector2(7.41,-74.51416)
	d.actor=focus
	m.p=b.origin+Vector2(61.*side,-49)
	m.round=n-1
	if field:
		m.erase("gate_pool")
		m.field_boss=true
		m.field_chasing=false
		m.field_x=b.origin.x
		m.field_y=b.origin.y
	else:
		b.pose(d,m,0.)
		m.hunt_turn=n-1
	if late:m.hp=floori(m.total*.4)
	f._prepare(m)
	if not m.has("laser"):
		check(false,label+"scheduled")
		d.finish()
		return
	check(m.lanes.size()==(2 if no==13 else 3)+int(late),label+"phase count")
	var lane:Dictionary=m.lanes[0]
	var area:=Beam.bounds(d,lane)
	for bar in m.lanes:
		check(Beam.bounds(d,bar).size.y>150.,label+"ceiling-safe fractional emitter "+str(bar.x))
	check(area.has_point(focus),label+"real lock")
	check(f.wyrm.supports(f,m).is_empty(),label+"no false support target")
	m.timer=.001
	b.resolve(f,m)
	check(not Beam.live(m,lane) and d.impacts==0 and m.fired==0,label+"thin shaft")
	var block:Vector2i=d.vault+Vector2i(0,-5)
	var away:=focus+Vector2(-26,0)
	match mode:
		"clear","after","enter","echo":d.actor=away
		"edge":d.actor.x=area.end.x-.03
		"parry":m.brace=true
		"shelter","opened":d.shell[block]=true
		"sidewall":
			d.shell[d.vault+Vector2i(1,-4)]=true
			var clipped:=Beam.bounds(d,lane)
			check(is_equal_approx(clipped.end.x,(d.vault.x+1)*20.),label+"neighbour clamps beam")
			d.actor.x=(d.vault.x+1)*20.+1.
		"seal":
			d.shell[d.tile_at(Vector2(lane.x,lane.y))]=true
			check(not Beam.bounds(d,lane).has_area(),label+"sealed aperture")
	f._strike(m)
	check((m.fired&1)!=0,label+"first release")
	if mode=="reload":
		var p:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(f.packed()[0],"",false,true)))
		for prop in ["target","home","vel","p"]:p[prop]=Vector2(p[prop][0],p[prop][1])
		m=p
		check(m.grazed and m.fired==1 and Beam.live(m,m.lanes[0]),label+"resume live shaft")
	if mode in ["shelter","seal","opened"]:
		check(d.impacts==0 and not Beam.bounds(d,lane).has_point(focus),label+"clipped at solid cover")
		if mode=="opened":
			d.shell.clear()
			check(not Beam.bounds(d,lane).has_point(focus),label+"absorbed beam cannot tunnel after cover removal")
	if mode=="enter":
		m.timer=m.window-lane.live*.67
		d.actor=focus
		b.resolve(f,m)
	if mode=="after":
		m.timer=m.window-lane.live-.001
		d.actor=focus
		b.resolve(f,m)
		check(d.impacts==0 and not Beam.live(m,lane),label+"fade is harmless")
		d.actor=away
	if mode=="echo":
		d.actor=Vector2(m.lanes[1].x,focus.y)
		m.timer=m.window-m.lanes[1].delay+.001
		b.resolve(f,m)
		check(d.impacts==0,label+"delayed lane harmless until actual beat")
	while m.timer>0.:
		m.timer=maxf(0.,m.timer-DT)
		b.resolve(f,m)
	check(m.fired==(1<<m.lanes.size())-1,label+"all shots spent")
	var expected:=int(mode in ["direct","edge","enter","echo","reload"])
	# The final chime is an independent shot after the cover is removed.
	if no==16 and late and mode=="opened":expected=1
	check(d.impacts==expected,label+"expected "+str(expected)+" hit got "+str(d.impacts))
	m.state="idle"
	b.finish(f,m)
	check(not m.has("laser") and m.lanes.is_empty(),label+"clean exit")
	d.finish()
