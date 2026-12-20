extends "res://tests/warden_pursuit.gd"
## Isolate the terrain commitment: all reactions happen after lock. These
## fixtures can open exactly one tile or drain a pool without player gear.
const Tactics = preload("res://game/world/warden_tactics.gd")
const Cascade = preload("res://game/world/bore_cascade.gd")


func _ready() -> void:
	Game.test_mode=true
	Game.new_scenario("endless",43)
	Game.s.clues=3
	Sound.set_levels(0,0,0)
	for no in range(1,17):
		if no==14:continue
		for side: int in [-1,1]:
			var f=_setup(no,side)
			_attack(f,no)
			f.dive.finish()
	for no in [4,16]: _cut_roof(no)
	for no in [2,3,15]: _cut_floor(no)
	_water()
	for field in [false,true]:
		for reaction in ["hold","cut","parry","evade"]:_seam(field,reaction)
	await Sound.shutdown()
	print("WARDEN TACTICS · ",checks," checks | ",failed," failed")
	get_tree().quit(1 if failed else 0)


func _lock(f,no:int) -> bool:
	var m:Dictionary=f.guardian
	var b=f.wyrm
	var d=f.dive
	m.state="idle"
	b.pose(d,m,0.)
	m.hunt_turn=1 if no in Tactics.Early else 3
	m.target=d.actor
	m.anchor_x=m.p.x
	m.anchor_y=m.p.y
	m.state="charge"
	m.duration=1.1
	m.phase2=true
	m.hunt_phase="lock"
	m.round=2
	return Tactics.prepare(b,f,m)


func _attack(f,no:int) -> void:
	var d=f.dive
	var b=f.wyrm
	var m:Dictionary=f.guardian
	d.actor=b.origin+Vector2(-11,-64)
	m.p=b.origin+Vector2(76,-81)
	if no==13:
		d.liquid="water"
		d.layers=2
	check(_lock(f,no),"Tactic prepared")
	if not m.has("tactic"):return
	check(m.tactic.key==Tactics.NAMES[no] and m.tactic.hint!="","Unique approach and hint")
	check(m.lanes.size()>1 and m.lanes.size()<=24 and m.window<2.,"Bounded cast")
	var safe:=_safe(m,b.origin)
	check(safe.is_finite(),"Reachable safe position")
	var lock:Array=m.lanes.duplicate(true)
	d.actor=safe
	Tactics.tick(b,d,m,DT)
	check(lock==m.lanes,"No retarget after moving")
	var packed:Dictionary=Game.storage._as_ints(JSON.parse_string(JSON.stringify(f.packed()[0],"",false,true)))
	check(packed.tactic.key==m.tactic.key and packed.lanes.size()==m.lanes.size(),"Saveable geometry")
	for field in ["p","target","vel","home"]:packed[field]=Vector2(packed[field][0],packed[field][1])
	for i in packed.lanes.size():check(not Tactics.resolve(b,f,packed,i),"Pinned tiles survived save")
	m.brace=true
	f._strike(m)
	m.timer=0.
	b.resolve(f,m)
	check(d.impacts==0 and m.fired==(1<<m.lanes.size())-1,"Parry protects whole sequence")


func _cut_roof(no:int) -> void:
	var f=_setup(no,1)
	var d=f.dive
	var m:Dictionary=f.guardian
	var location:Vector2i=d.vault+Vector2i(0,-5)
	d.actor=f.wyrm.origin+Vector2(0,-44)
	d.shell[location]=true
	check(_lock(f,no),"Lock from hanging rock")
	d.shell.erase(location)
	Tactics.tick(f.wyrm,d,m,DT)
	check(m.lanes.all(func(lane):return lane.has("cut")),"Breaking anchor severs all descendants")
	check(m.get("opening",0.)>1.,"Physical break opens armour")
	d.finish()


func _cut_floor(no:int) -> void:
	var f=_setup(no,1)
	var d=f.dive
	var m:Dictionary=f.guardian
	d.layers=0
	for x in range(-5,6):d.shell[d.vault+Vector2i(x,0)]=true
	d.actor=f.wyrm.origin+Vector2(0,-45)
	m.p=f.wyrm.origin+Vector2(-78,-53)
	check(_lock(f,no),"Shock booked against shelf")
	var gap:Vector2i=d.vault+Vector2i(1 if no==3 else -2,0)
	d.shell.erase(gap)
	Tactics.tick(f.wyrm,d,m,DT)
	var blocked:=false
	var usable:=false
	for lane in m.lanes:
		if lane.x>gap.x*20.+20.:blocked=lane.has("cut")
		if lane.x<gap.x*20.-2. and not lane.has("cut"):usable=true
	check(blocked and usable,"Trench stops only the far side of the wave")
	d.finish()


func _water() -> void:
	var f=_setup(13,1)
	var d=f.dive
	var m:Dictionary=f.guardian
	d.actor=f.wyrm.origin+Vector2(0,-55)
	d.liquid="water"
	d.layers=1
	check(_lock(f,13),"Water landing")
	check(m.lanes.size()>=10,"Connected water carries electricity")
	d.east_only=true
	Tactics.tick(f.wyrm,d,m,DT)
	var split:bool=m.lanes.any(func(l):return l.has("cut"))
	check(split and not m.lanes[0].has("cut"),"Drainage removes conduction, not original bolt")
	d.finish()


func _seam(field:bool,reaction:String) -> void:
	var f=Fauna.new()
	var d:=Basin.new()
	f.dive=d
	key="B014"
	var at:=d.center_of(d.vault)+Vector2.UP*25.
	d.actor=at
	var roof:=d.vault+Vector2i(0,-5)
	d.shell[roof]=true
	var m:={"round":3 if field else 2,"pattern":"bore","state":"charge","timer":1.,
		"target":at+Vector2.RIGHT*76.,"anchor_x":at.x-78.,"anchor_y":at.y,
		"brace":reaction=="parry","p":at,"bore_hit":false,"damage_scale":1.}
	if field:m.field_boss=true
	else:m.gate_pool=500
	Cascade.book(f,m)
	check(m.has("seam"),"Pressurized seam on the second run")
	if reaction=="cut":d.shell.erase(roof)
	if reaction=="evade":d.actor.x+=31.
	Cascade.update(f,m,DT)
	check(d.impacts==0,"No damage before drill crosses mark")
	if reaction=="cut":check(m.get("opening",0.)>1. and not m.has("seam"),"Drilling roof disables rockfall")
	m.state="strike"
	for i in 18:Cascade.update(f,m,DT)
	check(d.impacts==(1 if reaction=="hold" else 0),"Dodge, parry, or disarm falling seam")
	d.finish()
