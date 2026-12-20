extends "res://tests/wyrm_test.gd"
## Geometry and state regressions for the live articulated worm. Attack
## through exactly the same ray path as the player. Direct callbacks below
## deliberately send invalid contacts to check the second line of defence.


func _ready() -> void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	_contact_geometry()
	_osseous_damage()
	_ordinary()
	if is_instance_valid(d):d.free()
	await Sound.shutdown()
	print("ENEMY CONTRACT · %d checks | %d failed" % [checks,failures])
	get_tree().quit(1 if failures else 0)


func _contact_geometry() -> void:
	if not _enter(43):return
	d.swap_weapon()
	var f=d.fauna
	var m:Dictionary=f.guardian
	var rig=f.wyrm
	var hand:Vector2=d.actor
	var hp:=int(m.hp)
	check(m.plates.size()==6 and rig.spine.size()==24,"Separate 24 vertebrae in six physical groups")
	f.attack(Vector2.UP,true,false)
	f.attack(Vector2.UP,false,false)
	check(m.hp==hp,"Firing and swinging into the empty shaft deal no damage")
	f._damage(m,900,true,false,false,Vector2.INF)
	f._damage(m,900,true,false,false,m.p+Vector2(0,81))
	check(m.hp==hp,"Missing and empty contacts cannot reach a segment")
	var circles: Array=f._targets(m,true)
	var plate:=Vector2.INF
	var skull:=Vector2.INF
	for pt in circles:
		var center:=Vector2(pt.x,pt.y)
		if rig.section(center)==-1: skull=center
		if rig.section(center)>=0 and hand.distance_to(center)>62: plate=center
	check(skull.is_finite() and plate.is_finite(),"There are visible head and body contacts on entry")
	if not skull.is_finite() or not plate.is_finite():return
	f._damage(m,900,true,false,false,skull)
	check(m.hp==hp and m.skull_hp>0,"The plated skull repels even a lethal hit")
	var camera:Vector2=d.view.cam
	d.view.cam=plate+Vector2(1200,1200)
	f._damage(m,900,true,false,false,plate)
	check(m.hp==hp and f._targets(m,true).is_empty(),"Off-camera geometry is never selected")
	d.view.cam=camera
	var wall:=Dive.tile_at(hand.lerp(plate,0.47))
	var original:String=d.cave.tile(wall.x,wall.y)
	d.cave._put(wall.x,wall.y,"dense")
	check(not f._target_visible(m,plate),"A solid obstacle blocks the marked hit")
	f._damage(m,900,true,false,false,plate)
	check(m.hp==hp,"No direct or assisted hit through cover")
	d.cave._put(wall.x,wall.y,original)
	var chosen:=int(rig.section(plate))
	var old:Array=m.plates.duplicate()
	f._damage(m,900,true,false,false,plate)
	check(m.plates[chosen]==0 and m.hp==hp-old[chosen],"Excess shot damage cannot jump to the next plate")
	f._damage(m,900,true,false,false,plate)
	check(m.hp==hp-old[chosen],"A severed plate leaves the hit list immediately")
	check(f.aftermath.events.size()==1 and f.aftermath.events[0].shell,"One detached group becomes four physical fragments")
	var body:Vector2=m.p
	var old_vent:Vector2=rig.vents[-1]
	for i in 46:d.advance(DT)
	check(body.distance_to(m.p)>41 and rig.vents[-1].distance_to(old_vent)>15,"The head and trailing joints travel, not just their sprites")
	check(rig.spine.size()==20 and not rig.owners.has(chosen),"The broken four-bone group does not reappear")
	var phase:float=m.roam
	_reload()
	m=d.fauna.guardian
	check(m.plates[chosen]==0 and is_equal_approx(phase,m.roam),"A mid-orbit snapshot retains phase and every break")
	check(d.fauna.aftermath.events.is_empty(),"A visual fragment cannot be farmed after restoring")


func _osseous_damage() -> void:
	if not _enter(43):return
	d.swap_weapon()
	var prev:=0
	var loaded:=false
	var source:Vector2=d.actor
	for frame in 1450:
		if Game.s.boss_dead or d.hp<=0:break
		HuntPilot.run(d,DT)
		if d.fauna.guardian.is_empty():break
		var m:Dictionary=d.fauna.guardian
		var gone:=int(m.plates.count(0))
		check(gone>=prev and gone<=prev+1,"Each physical shot removes at most its own group")
		prev=gone
		var expected:=int(m.skull_hp)
		for n in m.plates:expected+=n
		check(expected==m.hp,"Health equals the still-visible head plus live armour")
		if m.state=="resonance" and not loaded:
			var marker:=Vector2(m.mark_x,m.mark_y)
			var beat:=float(m.timer)
			var before:=int(m.hp)
			_reload()
			m=d.fauna.guardian
			check(marker.is_equal_approx(Vector2(m.mark_x,m.mark_y)) and is_equal_approx(beat,m.timer),"The hazard cannot retarget during a reload")
			check(m.hp==before and m.ward==1 and gone==6,"Resonance occurs only after the sixth plate")
			loaded=true
	check(prev==6 and loaded and Game.s.boss_dead,"Real shots and repositioning can finish all six groups")
	check(d.actor.distance_to(source)>15.0,"Winch changes the player's altitude")
	check(d.fauna.aftermath.focus>0 and not d.fauna.aftermath.events.is_empty(),"The final death has a distinct aftermath")
	var span:float=d.fauna.aftermath.events[-1].life
	for i in ceili(span/DT)+3:d.advance(DT)
	check(d.fauna.aftermath.focus==0 and d.fauna.aftermath.events.is_empty(),"The remains settle and expire")
	check(Game.count("core",true)==1,"One real core, no fragment rewards")


func _ordinary() -> void:
	if is_instance_valid(d):d.free()
	Game.new_scenario("story",43)
	Game.go("base")
	Game.start_dive()
	_mount()
	var f=d.fauna
	f.mobs.clear()
	var tier:=-1
	var health:=0
	var damage:=0.0
	for y in [6,21,41,72]:
		var m:Dictionary=f.add("crab",Vector2i(1,y))
		check(m.tier>tier and m.total>health and m.damage_scale>damage,"Increasing depth strengthens health, tactics and damage")
		tier=m.tier
		health=m.total
		damage=m.damage_scale
	f.mobs.clear()
	for kind in ["crab","bat","mole","slime","golem"]:
		var unit:Dictionary=f.add(kind,Vector2i(0,6))
		var events:int=f.aftermath.events.size()
		var kills:=int(Game.s.stats.get("kills",0))
		f._damage(unit,1000,true)
		f._damage(unit,1000,true)
		check(f.aftermath.events.size()==events+1 and Game.s.stats.kills==kills+1,"Single death and aftermath for "+kind)
	for i in 45:f.tick(DT)
	check(f.aftermath.events.is_empty(),"Ordinary deaths never linger as collision bodies")
	for x in range(-6,7):
		for y in range(3,8):d.cave._put(x,y,"bedrock" if y==7 else "air")
	d.rope.center=Dive.center_of(Vector2i(1,6))
	d._update_position()
	for kind in ["crab","mole","bat","slime"]:
		var m:Dictionary=f.add(kind,Vector2i(-1,6))
		m.tier=3
		f._prepare(m)
		check(m.pattern in f.Hunt.LEAPS and m.timer>=0.34,kind+" announces a real traversal")
		var mark:Vector2=m.target
		var first:Vector2=m.p
		f._strike(m)
		for i in 35:
			if m.state!="strike":break
			f.Hunt.step(f,m,DT)
		check(m.p.distance_to(first)>8 and m.p.is_equal_approx(mark),kind+" reaches its committed position")
		f.mobs.erase(m)
