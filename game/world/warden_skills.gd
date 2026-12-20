extends RefCounted
## Each familiar is a real flying foe. Only four vectors use the packer's
## point codec. Remaining cast and flight data are plain numbers and arrays.
const Art = preload("res://game/world/warden_familiars.gd")
const Voice = preload("res://game/world/warden_sound.gd")
const LEAD := .84
const LIFE := 7.8
const HALF := Vector2(4, 4)
const LIMIT := 2
const NAMES := ["", "灯萤", "甲卫", "沙蛉", "浆果蜂", "石鳞", "回潮螺", "孢伞", "霜镜",
	"追潮鱼", "晶蛾", "月影", "骨灯", "鸣电雀", "断齿钻", "炉芯", "报时鸟"]
# Glide into the marked lane, fire from a perch, or drop a delayed seed.
const RUSH := Art.RUSH
const SEED := Art.SEED
const WINDUP := [0., .89, .83, .71, .74, .92, .94, .82, .93, .72, .89, .81, .87, .72, .81, .92, .95]
const REACH := [0., 76.,93.,82.,69.,91.,83.,52.,97.,76.,85.,71.,78.,94.,98.,67.,89.]


static func _number(m: Dictionary) -> int:
	return int(str(m.get("warden", "B014")).substr(1))


static func _owner(f, field: bool) -> Dictionary:
	return f.free_guard.active if field else f.guardian


static func _active(b: Dictionary) -> bool:
	return (not b.is_empty() and (b.has("gate_pool") or b.get("field_boss", false))
		and b.wake and b.hp > 0 and not b.get("field_chasing", false)
		and b.get("ward", 0) != 1 and b.state != "rebound")


static func retire(f, b: Dictionary) -> void:
	# _defeat can be nested in a descending terrain/bomb iteration. Make
	# the children inert now, remove the entries at the next tick boundary.
	f.set_meta("kin_cleanup", true)
	b.erase("hatch")
	b.erase("hatch_wait")
	b.erase("kin_pause")
	b.erase("retort")
	for m in f.mobs:
		if m.has("familiar") and m.wild_kin == b.get("field_boss", false):
			m.hp = 0


static func _space(d, at: Vector2) -> bool:
	for offset in [Vector2(-4,-4), Vector2(4,-4), Vector2(-4,4), Vector2(4,4)]:
		var cell: Vector2i = d.tile_at(at + offset)
		if d.cave.solid(cell.x, cell.y): return false
	return true


static func _site(f, b: Dictionary, no: int, side: int, previous: Vector2) -> Vector2:
	var d = f.dive
	var p: Vector2 = d.actor
	# Start on an exposed flank. Lower escorts try the sea floor first,
	# bells and rock shards prefer the roof. Search locally in tight shafts.
	var high := no in [1,5,7,10,13,16]
	var lift := -.08 if no in RUSH else (-1.24 if high else -.62)
	for i in 18:
		var turn := lift + float([0., .46, -.46, .92, -.92, 1.55][i % 6])
		var r := float(REACH[no]) * (1. if i < 6 else (.72 if i < 12 else .54))
		var at := p + Vector2.from_angle(turn)*Vector2(side, 1)*r
		if at.distance_to(b.p) < 42. or at.distance_to(previous) < 40.: continue
		if _space(d, at) and f._target_visible(b, at) and f._visible(b.p, at):
			return at
	return Vector2.INF


static func _call(f, b: Dictionary, no: int) -> void:
	var nests := []
	var prior := Vector2.INF
	var flank := -1 if b.p.x > f.dive.actor.x else 1
	var count := LIMIT if b.hp*2 <= b.total or no in [6,10,11] else 1
	for side: int in [flank, -flank]:
		var at := _site(f, b, no, side, prior)
		if not at.is_finite(): continue
		nests.append([at.x, at.y, side])
		prior = at
		if nests.size() >= count: break
	if nests.is_empty():
		b.hatch_wait = .6
		return
	b.hatch = {"left": LEAD, "nests": nests}
	Voice.play(no,"summon",b.p,f.dive.actor,-3.)


static func _hatch(f, b: Dictionary, no: int) -> void:
	var i := 0
	for row in b.hatch.nests:
		var at := Vector2(row[0], row[1])
		if i >= LIMIT: break
		if not _space(f.dive, at) or not f._target_visible(b, at): continue
		# A flying collider shares the existing blade, projectile, rock,
		# perfect-counter and gem interactions. It never awards bat loot.
		var m: Dictionary = f.add("bat", f.dive.tile_at(at))
		m.familiar = no
		m.wild_kin = b.get("field_boss", false)
		m.p = at
		m.home = at
		m.target = f.dive.actor
		m.facing = -int(row[2])
		m.flank = int(row[2])
		m.hp = 23 if no in [2,5,14,15] else 16
		m.total = m.hp
		m.wake = true
		m.ground = false
		m.state = "walk"
		m.cool = .68 + .54*i
		m.pattern = "escort"
		m.maneuver = 0.
		m.cadence = 0
		m.step_hit = false
		f.dive.view.burst(at, Art.tint(no), 4, 36.)
		if i==0:Voice.play(no,"impact",at,f.dive.actor,-11.,"escort")
		i += 1
	b.erase("hatch")
	b.hatch_wait = 10.5 if b.hp*2 <= b.total else 13.


static func _goal(m: Dictionary, p: Vector2) -> Vector2:
	var s: float = m.flank
	var t: float = m.maneuver
	var w := sin(t*4.)
	match int(m.familiar):
		1: return p + Vector2(43*s + 19*w, -55+9*cos(6*t))
		2: return p + Vector2((43+18*w)*s, -5)
		3: return p + Vector2(66*s, -26-26*sin(t*6))
		4: return p + Vector2(70*s*cos(1.7*t), -43-16*absf(w))
		5: return Vector2(p.x+13*s, m.home.y-18.)
		6: return p + Vector2(72*s, -18-9*w)
		7: return p + Vector2(32*s, -47+19*sin(t*2))
		8: return p + Vector2(74*s, m.home.y-p.y-19*w)
		9: return p + Vector2(52*s, -12-32*absf(w))
		10: return p + Vector2(75*s*cos(1.3*t), -44+25*w*s)
		11: return p + Vector2(65*s, -32+23*s*w)
		12: return m.home + Vector2(31*s*sin(t*2), -9*w)
		13: return p + Vector2(62*s*w, -69+19*cos(t*6.))
		14: return p + Vector2(76*s, clampf(p.y-m.p.y,-12,12))
		15: return p + Vector2(57*s, -31-26*absf(sin(2*t)))
		_: return m.home + Vector2(19*cos(t*3), 19*sin(t*3))


static func _move(f, m: Dictionary, dt: float) -> void:
	var delta: Vector2 = _goal(m, f.dive.actor) - m.p
	var speed := 82. if m.familiar in [3,9,10,13] else 54.
	m.vel = m.vel.move_toward((delta*3.).limit_length(speed), dt*280.)
	for shift in [Vector2(m.vel.x*dt, 0), Vector2(0, m.vel.y*dt)]:
		var end: Vector2 = m.p + shift
		if _space(f.dive, end) and f.dive.rope.clear(m.p, end, HALF):
			m.p = end
	if absf(f.dive.actor.x-m.p.x) > 2.: m.facing = signi(roundi(f.dive.actor.x-m.p.x))


static func _lock(f, m: Dictionary) -> void:
	var p: Vector2 = f.dive.actor
	if p.distance_to(m.p) > 148. or not f._target_visible(m, m.p): return
	var no := int(m.familiar)
	var goal := p
	# Return shells record the first launch point. Watch birds ring at
	# the position sampled on hatch or on the previous warning beat.
	if no == 16:
		goal = m.target
		m.home = p
	elif no == 6 and m.cadence > 0: goal = m.home
	elif no in [3,9,13]:
		goal += (Vector2(f.dive.vel)*.18).limit_length(19.)
	elif no == 5: goal.x = m.p.x
	elif no == 2: goal.y = m.p.y
	if no not in SEED: goal += m.p.direction_to(goal)*22.
	m.target = f._trace(m.p, goal-m.p, m.p.distance_to(goal))
	m.cast_x = m.p.x
	m.cast_y = m.p.y
	m.timer = WINDUP[no]
	m.duration = m.timer
	m.state = "charge"
	m.vel = Vector2.ZERO
	m.step_hit = false
	m.cadence += 1
	Voice.play(no,"windup",m.p,p,-12.,"escort")


static func _hurt(f, m: Dictionary, near: Vector2, radius: float) -> void:
	if m.step_hit or near.distance_to(f.dive.actor) > radius: return
	if not f._visible(near, f.dive.actor) or not f._target_exposed(m, m.p): return
	m.step_hit = true
	f.dive.hurt(6. if m.familiar in SEED else 5., near, NAMES[m.familiar])


static func _strike(f, m: Dictionary) -> void:
	var a := Vector2(m.cast_x, m.cast_y)
	var u := clampf(1.-m.timer/m.duration, 0., 1.)
	var goal: Vector2 = m.target
	if m.familiar in RUSH:
		var end := a.lerp(goal, smoothstep(0., .84, u))
		if not _space(f.dive, end) or not f.dive.rope.clear(m.p, end, HALF):
			m.target = m.p
			m.timer = 0.
		else:
			var near: Vector2 = m.p
			if near.distance_squared_to(end) > .0001:
				near = Geometry2D.get_closest_point_to_segment(f.dive.actor, m.p, end)
			m.p = end
			_hurt(f, m, near, 10.)
	else:
		# The moving tracer and collision share the same progressive tip.
		# A new obstacle may shorten a shot, never retarget it beyond cover.
		var last: Vector2 = Vector2(m.track_x, m.track_y)
		var tip := a.lerp(goal, minf(1., u/.72))
		if not f._visible(last, tip):
			tip = f._trace(last, tip-last, tip.distance_to(last))
			m.target = tip
			m.timer = 0.
		m.track_x = tip.x
		m.track_y = tip.y
		if m.familiar in SEED:
			if u >= .72 and not m.step_hit and tip == goal:
				Voice.play(m.familiar,"impact",tip,f.dive.actor,-7.,"escort")
				_hurt(f, m, tip, Art.BLAST)
				m.step_hit = true
		elif last.distance_squared_to(tip) > .0001:
			var near := Geometry2D.get_closest_point_to_segment(f.dive.actor, last, tip)
			_hurt(f, m, near, 7.)
	if m.timer <= 0.:
		m.state = "walk"
		m.cool = .63 if m.familiar == 6 else 1.1
		if m.familiar == 16: m.target = m.home
		if m.cadence >= 2: m.maneuver = maxf(m.maneuver, LIFE - .44)


static func _step(f, b: Dictionary, m: Dictionary, dt: float) -> bool:
	m.maneuver += dt
	if m.maneuver >= LIFE or not _space(f.dive, m.p): return false
	for key in ["rock_guard", "cool", "hurt", "stun", "timer"]:
		m[key] = maxf(0., m[key]-dt)
	if m.stun > 0.: return true
	match m.state:
		"charge":
			if m.timer <= 0.:
				m.state = "strike"
				m.duration = .52 if m.familiar in RUSH else .43
				m.timer = m.duration
				m.track_x = m.cast_x
				m.track_y = m.cast_y
				Voice.play(m.familiar,"dash" if m.familiar in RUSH else "attack",m.p,f.dive.actor,-8.,"escort")
		"strike": _strike(f, m)
		_:
			m.state = "walk"
			_move(f, m, dt)
			# Stagger assists away from the guardian's own impact frames.
			if m.cool <= 0. and m.cadence < 2 and m.maneuver < LIFE-1.7 and b.state != "strike" and b.kin_pause <= 0.:
				if b.state != "charge" or b.timer > 1.65:
					_lock(f, m)
					if m.state == "charge": b.kin_pause = .52
	return true


static func tick(f, dt: float, in_vault: bool) -> void:
	var field := _owner(f, true)
	var b: Dictionary = f.guardian if in_vault else field
	var active := _active(b)
	# Avoid a second traversal during normal exploration.
	if not active and not f.guardian.has("hatch_wait") and not field.has("hatch_wait"):
		if not f.has_meta("kin_cleanup"): return
	if f.has_meta("kin_cleanup"): f.remove_meta("kin_cleanup")
	if active: b.kin_pause = maxf(0., b.get("kin_pause", 0.) - dt)
	var live := 0
	for i in range(f.mobs.size()-1, -1, -1):
		var m: Dictionary = f.mobs[i]
		if not m.has("familiar"): continue
		if active and m.hp > 0 and m.wild_kin == (not in_vault) and m.familiar == _number(b) and live < LIMIT:
			if _step(f, b, m, dt):
				live += 1
				continue
		if m.hp > 0: f.dive.view.burst(m.p, Art.tint(m.familiar), 4, 36.)
		f.mobs.remove_at(i)
	if not active:
		for owner in [f.guardian, field]:
			owner.erase("hatch")
			owner.erase("hatch_wait")
			owner.erase("kin_pause")
			owner.erase("retort")
		return
	var no := _number(b)
	if no < 1 or no > 16: return
	if b.has("retort"):
		b.retort.left -= dt
		if b.retort.left <= 0.: b.erase("retort")
	b.hatch_wait = maxf(0., b.get("hatch_wait", 1.3) - dt)
	if b.has("hatch"):
		b.hatch.left -= dt
		if b.hatch.left <= 0.: _hatch(f, b, no)
	# The burrower changes bearing between runs without going idle.
	elif live == 0 and b.hatch_wait <= 0. and b.state in ["idle","turn"]:
		_call(f, b, no)


static func fallen(f, m: Dictionary) -> void:
	var b := _owner(f, m.wild_kin)
	f.dive.view.burst(m.p, Art.tint(m.familiar), 6, 64.)
	if not _active(b) or _number(b) != m.familiar: return
	b.retort = {"x": m.p.x, "y": m.p.y, "left": .46}
	b.opening = maxf(b.get("opening", 0.), 1.5)
	b.opening_span = b.opening
	f.dive.hud.float_text(m.p + Vector2.UP*13., "破绽", Color("77ffdf"))
	Sound.fx("riposte")


static func paint(f, c: CanvasItem, m: Dictionary, t: float) -> void:
	if m.hp > 0: Art.paint(c, m, f.dive.view.cam, t, LIFE)


static func draw(f, c: CanvasItem, cam: Vector2, t: float) -> void:
	for b in [f.guardian, _owner(f, true)]:
		if b.has("hatch") or b.has("retort"): Art.cast(c, b, _number(b), cam, t, LEAD)
