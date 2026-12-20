extends "res://tests/warden_patterns.gd"
## Isolated collision suite. Use gate_habitats for real openings, loadouts
## and full saves. Here armour and positions are arranged for BOTH phases
## so attacks can be resolved against held, evacuated and parried targets.
const DT:=1./60.
var moves:={}


class Basin extends Arena:
	var liquid:="air"
	var layers:=0
	var east_only:=false
	func tile(x:int,y:int)->String:
		if solid(x,y):return "rock"
		if east_only and x<vault.x:return "air"
		if y>vault.y-layers and (liquid!="lava" or absi(x-vault.x)>5):return liquid
		return "air"

	func fluid_level(x:int,y:int)->float:
		return 1. if tile(x,y) in ["swamp","lava","water"] else 0.


func _ready()->void:
	Game.test_mode=true
	Game.new_scenario("endless",43)
	Game.s.clues=3
	Sound.set_levels(0,0,0)
	for number in range(1,17):
		if number==14:continue
		for side:int in [-1,1]:
			for later in [false,true]:_exercise(number,side,later)
	_cover()
	await Sound.shutdown()
	print("WARDEN PURSUIT · ",checks," checks | ",failed," failed · ",moves.keys())
	get_tree().quit(1 if failed else 0)


func _setup(n:int,side:int)->Object:
	key="B%03d"%n
	var d:=Basin.new()
	d.gate.x=10*side
	d.vault.x=d.gate.x
	match n:
		6,9:
			d.liquid="water"
			d.layers=1 if n==6 else 3
		12:
			d.liquid="swamp"
			d.layers=1
		15:
			d.liquid="lava"
			d.layers=2
	var f:=Fauna.new()
	f.dive=d
	f.wyrm=Warden.new(key)
	f.guardian=f.add("boss",d.vault)
	f.guardian.wake=true
	f.guardian.gate_pool=f.guardian.total
	return f


func _exercise(n:int,side:int,later:bool)->void:
	var f=_setup(n,side)
	var b=f.wyrm
	var d=f.dive
	var m:Dictionary=f.guardian
	if later:
		m.hp=floori(m.total*.4)
		m.ward=2
		m.ward_flip=true
	var o:Vector2=b.origin
	var first:=""
	var any_travel:=false
	var polarity:=[]
	for i in range(1,5):
		d.actor=o+Vector2(side*12,-64)
		d.vel=Vector2.ZERO
		d.impacts=0
		m.state="idle"
		var start:Vector2=m.p
		for tick in 82:
			m.cool=1.36-tick*DT
			d.elapsed+=DT
			b.pose(d,m,DT)
		any_travel=any_travel or start.distance_to(m.p)>42.
		f._prepare(m)
		if n==2:
			check(m.hunt_move.is_empty() and m.has("carapace") and m.lanes.is_empty(),"Live shell roll replaces a booked dash")
			check(m.carapace.limit==(4 if later else 3),"Extra ricochet at low health")
		elif i%2==1:
			check(m.hunt_move.is_empty() and m.pattern==Warden.PATTERNS[n],"Native volley retained")
			polarity.append(int(m.flow))
		else:
			check(m.hunt_phase=="lock" and not m.hunt_move.is_empty() and m.duration>=1.,"Readable pursuit lock")
			moves[m.hunt_move]=true
			if i==2:first=m.hunt_move
			else:check(m.hunt_move!=first,"Alternate aimed pursuit")
			if n in [6,9,12,15]:check(m.hunt_ground==d.liquid,"Live liquid selected")
			_validate(f,m,i)
		m.state="idle"
		b.finish(f,m)
	check(any_travel,"Pursuit crosses at least two cells")
	if n in [7,13]:check(polarity==[1,-1],"Native polarity still alternates")
	if n==15:
		d.east_only=true
		d.layers=1
		d.shell[d.vault+Vector2i(5,0)]=true
		d.actor=o-Vector2(0,65)
		m.hunt_turn=1
		f._prepare(m)
		check(m.hunt_ground=="lava" and m.lanes[0].x>o.x and m.lanes[1].shape=="cinder","Remaining pool launches over the east bank")
		m.state="idle"
		d.layers=0
		m.hunt_turn=1
		f._prepare(m)
		check(m.hunt_ground=="floor" and m.lanes[0].shape=="magma","Draining both banks suppresses the airborne cinder")
	if n in [6,9,12]:
		d.layers=0
		m.hunt_turn=1
		f._prepare(m)
		check(m.hunt_ground=="dry" and m.hunt_move=="strand","Dry bed cannot spawn another wave")
	d.finish()


func _safe(m:Dictionary,o:Vector2)->Vector2:
	for x:int in [-75,-40,0,40,75]:
		for y:int in [-35,-70,-111]:
			var p:=o+Vector2(x,y)
			var open:=true
			for line in m.lanes:
				var a:=Vector2(line.x,line.y)
				var tip:=Vector2(line.u,line.v)
				var nearest:=a if a==tip else Geometry2D.get_closest_point_to_segment(p,a,tip)
				if nearest.distance_to(p)<line.r+5:open=false
			if open:return p
	return Vector2.INF


func _validate(f,m:Dictionary,index:int)->void:
	var d=f.dive
	var b=f.wyrm
	var clear:=_safe(m,b.origin)
	check(clear.is_finite(),"At least one safe route")
	var marked:Array=m.lanes.duplicate(true)
	d.actor=clear
	m.timer-=.14
	b.pose(d,m,.14)
	check(m.lanes==marked,"Aiming cannot follow a dodging player")
	var saved:Dictionary=m.duplicate(true)
	# Evacuation, blade parry, deliberately standing on the mark.
	for mode in 3:
		var pilot:Dictionary=saved.duplicate(true)
		d.actor=clear if mode==0 else m.target
		d.impacts=0
		pilot.brace=mode==1
		f._strike(pilot)
		var reload_check:=false
		while pilot.timer>0:
			pilot.timer-=DT
			b.resolve(f,pilot)
			b.pose(d,pilot,DT)
			if not reload_check and pilot.fired!=0:
				reload_check=true
				var before:Vector2=pilot.p
				f.mobs[0]=pilot
				var data:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(f.packed()[0],"",false,true)))
				for k in ["p","target","vel","home"]:data[k]=Vector2(data[k][0],data[k][1])
				pilot=data
				f.mobs[0]=m
				b.pose(d,pilot,0)
				check(before.is_equal_approx(pilot.p),"Mid-strike pose survives JSON round trip")
		check(pilot.fired==(1<<pilot.lanes.size())-1,"Every marked beat fires once after reload")
		check(d.impacts<=1,"Damage does not duplicate on later beats")
		if mode<2:check(d.impacts==0,"Clear position and parry escape")
		elif index==2:check(d.impacts==1,"Unmoving direct target is struck")


func _cover()->void:
	var f=_setup(2,1)
	var d=f.dive
	var b=f.wyrm
	var m:Dictionary=f.guardian
	var o:Vector2=b.origin
	d.actor=o+Vector2(-57,-54)
	m.p=o+Vector2(79,-54)
	b.pose(d,m,0.)
	m.hunt_turn=1
	d.shell[d.vault+Vector2i(1,-2)]=true
	f._prepare(m)
	check(m.has("carapace") and m.carapace.dir<0.,"Shell starts toward the player")
	f._strike(m)
	m.timer=0.
	b.resolve(f,m)
	b.pose(d,m,0.)
	check(m.carapace.bounce>0 and m.carapace.fold==0.,"Post reverses the shell before recovery")
	b.finish(f,m)
	check(d.impacts==0 and m.p.x>o.x and m.counter>1.,"A real post protects the pilot on every pass")
	d.finish()
