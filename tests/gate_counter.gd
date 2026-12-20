extends "res://tests/warden_pursuit.gd"
## Controlled inputs against the production lock, contact and strike paths.
## The live descent and continuous player controls run in gate_endurance.
const Counter = preload("res://game/world/gate_counter.gd")
const Drill = preload("res://game/world/dive_borer.gd")


class Chamber extends Basin:
	const TILE := 20
	var depth := 80
	var support := {"kit": -1}
	var exposure := "air"
	var firing := 0.
	var firing_weapon := ""
	var drill_part := 0.
	var climbing := false


func _ready() -> void:
	Game.test_mode = true
	Game.new_scenario("endless", 43)
	Game.s.clues = 3
	Sound.set_levels(0, 0, 0)
	for no in range(1, 17):
		for side: int in [-1, 1]:
			for later: bool in [false, true]:
				_challenge(no, side, later)
	await Sound.shutdown()
	print("GATE COUNTERS · %d checks | %d failed" % [checks, failed])
	get_tree().quit(int(failed > 0))


func _challenge(no: int, side: int, later: bool) -> void:
	key = "B%03d" % no
	var d := Chamber.new()
	d.gate.x = side * 10
	d.vault.x = d.gate.x
	var f := Fauna.new()
	f.dive = d
	if no != 14: f.wyrm = Warden.new(key)
	var m: Dictionary = f.add("boss", d.vault)
	f.guardian = m
	m.gate_pool = m.total
	m.merge(f.Endurance.RESET)
	var o: Vector2 = f.wyrm.origin
	d.actor = d.center_of(d.gate) + Vector2.DOWN * 22
	check(f._inside() and not f._engaged(), "Broken seal has a quiet lip")
	match no:
		1, 10:
			d.firing = .1
			d.firing_weapon = "blade" if no == 10 else "pulse"
		2, 8, 11: d.actor.x += 41 * side
		3, 14: d.drill_part = .25
		4: d.climbing = true
		5, 16: d.vel = Vector2.DOWN * 162
		6, 9: d.exposure = "water"
		12: d.exposure = "swamp"
		7, 13, 15: d.suspended = true
	check(f._engaged(), "Resident senses the appropriate disturbance")
	d.actor = o + Vector2.UP * 53
	d.vel = Vector2.ZERO
	d.suspended = false
	d.climbing = false
	d.drill_part = 0.
	d.firing = 0.
	d.exposure = "air"
	check(f._engaged(), "Passive descent always triggers the encounter")
	m.wake = true
	if later:
		m.hp = floori(m.total * .4)
		m.ward = 2
		m.ward_flip = true
	f.wyrm.pose(d, m, 0.)
	if no != 14:
		var hull: Array[Vector3] = f.wyrm.targets(m, d.actor, true)
		check(hull.size() >= 3, "Each body has multiple physical contact zones")
		if no == 9:
			var tips: Array[float] = []
			for sphere in hull: tips.append(sphere.x)
			check(tips.max()-tips.min()>120.,
				"Whale head and tail are both attackable")
		if no == 11:
			check(hull.size() == 4, "Two targets per running wolf")
			for part in hull:
				check(m.p.distance_to(Vector2(part.x,part.y)) > part.z, "No phantom body between wolves")
	if no == 14:
		m.heading = 1 if d.actor.x > m.p.x else -1
		if later:
			m.round = 1
			d.vel.y = 92.
		Drill._charge(f, m)
	else:
		f._prepare(m)
	if no==2:
		check(m.state=="charge" and m.has("carapace") and not m.has("tell"),"Only the fold reveals the roll")
	else:check(m.state == "charge" and m.get("tell", "") != "", "Native attack forecasts its counter")
	var saved: Dictionary = Game.storage._as_ints(JSON.parse_string(JSON.stringify(f.packed()[0], "", false, true)))
	if no==2:
		check(saved.carapace.dir==m.carapace.dir and is_equal_approx(saved.timer,m.timer),"Roll direction persists")
	else:check(saved.tell == m.tell and is_equal_approx(saved.timer, m.timer), "Lock survives JSON")
	var before: int = m.hp
	match no:
		1:
			f._damage(m, 8, true)
			check(m.tell == "再击一次" and m.state == "charge", "First lamp only")
			f._damage(m, 8, true)
		2:
			d.actor.y=o.y-119.
			f._strike(m)
			m.timer=0.
			f.wyrm.resolve(f,m)
			check(d.impacts==0 and not m.brace,"Jump clears each pass without disarming it")
			f.wyrm.finish(f,m)
			check(m.opening>1. and m.opening==m.opening_span,"Missed roll exposes the neck")
			d.finish()
			return
		3: d.actor.x += side * 52
		4:
			d.actor = m.p + Vector2.DOWN * 27
			f._damage(m, 8, false, false, true)
		5: d.actor.x += side * 22
		6:
			d.actor.x += signf(m.p.x - d.actor.x) * 20
			f._damage(m, 8, true)
		7: d.actor.y = o.y - 93
		8:
			d.actor = _safe(m, o)
			f._damage(m, 8, true)
		9: d.actor.x -= 135 * side
		10:
			f._damage(m, 8, true)
			check(m.state == "charge", "An early note does not interrupt the chord")
			m.timer = .4
			f._damage(m, 8, true)
		11: d.actor.x += m.escape * 38
		12: d.actor = Vector2(m.safe_x, o.y - 27)
		13: d.actor.x += m.escape * 26
		14:
			if later: check(m.target.y > d.actor.y + 20, "Wounded head leads the descent")
			d.actor = Drill.route(m, .5)
			Counter.hit(f, m)
			check(not m.brace, "Directly in the bore path offers no opening")
			d.actor.y -= 66
			Counter.hit(f, m)
		15:
			d.actor.y = o.y - 94
			f._damage(m, 8, true)
		16: d.actor.x -= side * 85
	if no in [1, 4, 6, 8, 10, 15]:
		check(m.hp < before and m.state == "idle" and m.lanes.is_empty(), "Weapon snaps the attack")
	elif no != 14:
		f._strike(m)
		m.timer = 0.
		f.wyrm.resolve(f, m)
		check(m.brace and d.impacts == 0, "All delayed lanes are disarmed")
		if no == 16: check(m.echoes.is_empty(), "Avoiding all marks resets the next chime")
	else:
		check(m.brace and m.state == "charge", "Deflected bore keeps its booked path")
	check(m.get("opening", 0.) > 0. and m.tell == "" and m.opening == m.opening_span, "One readable opening")
	d.finish()
