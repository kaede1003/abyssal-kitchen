extends "res://tests/gate_ceremony.gd"
## Hold each owner in its ordinary recovery so other hazards can't mask
## a blocked shot, unauthorised drop or a second hit after restoring.
const Skills = preload("res://game/world/warden_skills.gd")


func _ready() -> void:
	Game.test_mode = true
	Game.settings.motion = true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name() != "headless":
			shots = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	Game.new_scenario("endless",43)
	Game.s.gear.rope = 3
	Game.s.clues = 3
	Game.s.site_x = -10
	Game.go("base")
	check(Game.start_dive(), "Start fixture")
	_mount()
	Game.s.weapon = "pulse"
	for no in range(1,17): await _wave(no)
	for no in [1,4,14]: _cover(no)
	_live()
	d.free()
	await _field_kin()
	d.free()
	await Sound.shutdown()
	print("WARDEN SKILLS · %d checks | %d failed | %d stills" % [checks,failures,captured])
	get_tree().quit(1 if failures else 0)


func _resident(no: int) -> Dictionary:
	var f = d.fauna
	f.mobs.clear()
	f.clear_aftermath()
	d.view._effects.clear()
	d.hp = d.hp_max
	if is_instance_valid(d.flash): d.flash.modulate.a = 0.
	d.invincible = 0.
	d.hint_time = 0.
	d.vel = Vector2.ZERO
	Game.s.warden = "B%03d" % no
	f.wyrm = f.Wyrm.new() if no == 14 else f.Wardens.new(Game.s.warden)
	f.guardian = f.add("boss",d.cave.vault)
	var b: Dictionary = f.guardian
	b.gate_pool = b.total
	b.merge(f.Endurance.RESET)
	b.wake = true
	b.hp = floori(.48 * b.total)
	b.ward = 2
	b.cool = 1.5
	f.boss_active = true
	# Stay outside the full-size wardens' body colliders. This fixture
	# exercises a direct countershot, so the pulse needs a clear muzzle.
	_place(d.cave.vault+Vector2i(3,-3))
	d._aim(d.actor.direction_to(b.p))
	return b


func _advance_skills(frames: int) -> void:
	for j in frames:
		d.elapsed += DT
		d._tick_timers(DT)
		Skills.tick(d.fauna,DT,true)
		d.view.tick(DT)
		d.hud.tick(DT)


func _kin() -> Array:
	return d.fauna.mobs.filter(func(m):return m.has("familiar"))


func _wave(no: int) -> void:
	var b := _resident(no)
	if no==14:b.state="turn"
	var label := "B%03d" % no
	_advance_skills(98)
	check(b.has("hatch") and _kin().is_empty(),label+" gives warning before spawn")
	if no in [1,6,10,13]: await _shot(label+"-incantation")
	_advance_skills(33)
	var units := _kin()
	check(not units.is_empty() and units.size()<=2,label+" bounded familiars")
	if units.is_empty():return
	var m: Dictionary = units[0]
	var at: Vector2 = m.p
	check(d.hp == d.hp_max and d.fauna._target_visible(m, at), label+" visible harmless arrival")
	_advance_skills(62)
	check(m.p.distance_to(at)>1. and m.state=="charge",label+" flew then locked")
	if m.state!="charge":return
	var aim: Vector2 = m.target
	var time: float = m.timer
	if no in [6,10,13,15,16]:
		var perch: Vector2i = d.tile_at(d.actor)
		_reload()
		m = _kin()[0]
		b = d.fauna.guardian
		check(m.target==aim and is_equal_approx(time,m.timer) and m.state=="charge",label+" reload preserves lock")
		# This isolated scene puts the pilot on a perch without a paid-out
		# rope. Restore the fixture perch alongside the actual saved foes.
		d.fauna.boss_active = true
		_place(perch)
		d.hud.tick(0.)
	await _shot(label+"-warning")
	# Resolve just one attacker. The other can still be killed by weapons.
	if units.size()>1:_kin()[1].cool=5.
	_advance_skills(ceili(time/DT)+14)
	check(m.state=="strike" and m.target==aim,label+" fixed strike")
	if no in [3,7,10,13,14,16]:await _shot(label+"-strike")
	_advance_skills(25)
	check(m.cadence==1 and m.state=="walk",label+" paid once then recovered")
	if no in [1,4,6,7,8,10,11,12,13,14,15,16]:
		check(d.hp < d.hp_max,label+" hits a stationary target")
	var kills := int(Game.s.stats.get("kills",0))
	var contents: Dictionary = Game.s.bag.duplicate(true)
	var victim: Dictionary = _kin()[0]
	for target in _kin():
		if d.actor.distance_to(target.p) < d.actor.distance_to(victim.p):victim = target
	# An escort that just crossed the aim line can now shield its sibling.
	var prior := int(victim.hp)
	for j in 3:
		if victim.hp <= 0:break
		d.fauna.attack(d.actor.direction_to(victim.p),true,false)
	check(victim.hp<prior and victim.hp<=0 and not d.fauna.mobs.has(victim),label+" shot down by direct weapon")
	check(b.get("opening",0.)>0. and b.has("retort"),label+" returns an opening")
	check(kills==int(Game.s.stats.get("kills",0)) and contents==Game.s.bag,label+" no wildlife credit or loot")
	if no==10:
		_advance_skills(9)
		await _shot(label+"-counter")
	Skills.retire(d.fauna,b)
	b.wake = false
	Skills.tick(d.fauna,DT,false)
	check(_kin().is_empty() and not b.has("hatch"),label+" retired without residue")


func _cover(no: int) -> void:
	# Close a lane *after* the lock, before the projectile/charge leaves.
	# A beam, a seed and a rushing body must all respect the new wall.
	var b := _resident(no)
	b.hp = b.total
	_advance_skills(133)
	var label := "B%03d" % no
	check(_kin().size()==1,label+" one escort while healthy")
	if _kin().is_empty():return
	var m: Dictionary = _kin()[0]
	m.p = d.actor + Vector2(66.,0.)
	Skills._lock(d.fauna,m)
	var block: Vector2i = d.tile_at(d.actor + Vector2(34.,0.))
	var old: String = d.cave.tile(block.x, block.y)
	var end: Vector2 = m.target
	check(m.state=="charge" and d.fauna._visible(m.p,end),label+" originally clear lock")
	d.cave._put(block.x,block.y,"rock")
	_advance_skills(90)
	check(d.hp==d.hp_max and m.target!=end and m.state=="walk",label+" cover arrests attack")
	d.cave._put(block.x,block.y,old)
	_advance_skills(400)
	check(_kin().is_empty() and m.cadence<=2 and not b.has("retort"),label+" finite attacks and no expiry bonus")


func _live() -> void:
	var b := _resident(10)
	var f = d.fauna
	b.hp = b.total
	b.ward = 0
	b.cool = 2.2
	f.wyrm.pose(d,b,0.)
	_step(138)
	check(_kin().size()>=1,"Live fauna loop spawns during the first cycle")
	if _kin().is_empty():return
	b.ward = 1
	_step(1)
	check(_kin().is_empty(),"Resonance clears the field")


func _field_kin() -> void:
	# Reach the first conch with a real cable. The gate remains asleep
	# throughout this duel and must never receive the familiar bonus.
	Game.new_game("endless",43)
	Game.s.protection={"bit":8,"lamp":3,"rod":3,"shell":3,"mask":3}
	for id in Game.s.gear:Game.s.gear[id]=4
	Game.go("base")
	check(Game.start_dive(),"Enter a continental map")
	_mount()
	for i in 2200:
		if d.depth>=16:break
		d.advance(DT,0,true,false,Vector2.DOWN)
	var f = d.fauna
	var g = f.free_guard
	check(g.count()==1 and not d.summon_guard() and g.count()==1,"First conch saved for a deep ruin")
	check(preload("res://tests/warden_ruin.gd").enter(d),"Cable reaches a deep ruin")
	check(d.summon_guard() and g.count()==0,"Conch calls the lantern")
	if g.active.is_empty():return
	var warned := false
	var armed := false
	for i in 640:
		_step(1)
		if not warned and g.active.has("hatch"):
			warned = true
			check(g.active.wake and _kin().is_empty(),"Field warning precedes arrival")
		if _kin().is_empty() or _kin()[0].state!="charge":continue
		armed = true
		break
	check(armed and warned,"Free guardian launches in a deep hall")
	if not armed:return
	var m: Dictionary = _kin()[0]
	var at: Vector2 = m.p
	var remaining: float = m.timer
	var perch: Vector2 = d.actor
	check(m.wild_kin and not f.boss_active and not f.guardian.wake,"Independent owner")
	_reload()
	f = d.fauna
	g = f.free_guard
	check(d.actor.is_equal_approx(perch),"Tether restores the diver in the hall")
	if _kin().is_empty() or g.active.is_empty():
		check(false,"Field kin reload")
		return
	m = _kin()[0]
	check(m.p==at and is_equal_approx(m.timer,remaining),"Exact field lock survives a real save")
	d.view.cam = d.view._target()
	d.view._focus = d.view.cam
	_step(15)
	await _shot("field")
	f._damage(m,100,true)
	check(g.active.get("opening",0.)>0. and not f.guardian.has("opening"),"Field counter only opens its own boss")
	g._leave(f)
	_step(1)
	check(_kin().is_empty() and g.active.is_empty(),"No escort after departure")
