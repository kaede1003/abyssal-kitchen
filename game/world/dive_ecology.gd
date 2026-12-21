extends RefCounted
## Decisions that depend on a moving environment. All memories belong to the
## individual creature and are ordinary save fields. A route commits one tile
## at a time, so a changed support or a rising pool can invalidate the next step.

const District = preload("res://game/world/district_hunters.gd")
const WATER := ["water", "swamp"]
const EARSHOT := 124.0
const DRILL_TIME := 0.72
const DIRECTIONS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN]
const WET := Color("90f2ff")
const GOLD := Color("ffd278")
const MEMORY := {
	"rock_guard": 0.0, "stun": 0.0, "exposed": 0.0, "probe": 0.0,
}
const MOLE_MEMORY := {"echo": 0.0, "sound_x": 0, "sound_y": 0}
const HOT_MEMORY := {"heat": 1.0, "cracked": false, "bank": 0}


static func initialize(m: Dictionary) -> void:
	# Never overwrite an in-progress wind-up when loading an older save.
	m.merge(MEMORY)
	if m.kind == "mole":
		m.merge(MOLE_MEMORY)
	if m.kind == "golem":
		m.merge(HOT_MEMORY)


static func populate(squad) -> void:
	var d = squad.dive
	# Near the surface the east bank of the cistern is audible from the
	# brittle lip. Drilling straight down the starter shaft leaves it asleep.
	var bank := Vector2i(8, 6)
	var used := {}
	for m in squad.mobs:
		used[d.tile_at(m.p)] = true
	if not used.has(bank) and d.cave.tile(bank.x, bank.y) == "air" and d.cave.solid(bank.x, bank.y + 1):
		squad.add("mole", bank)
		used[bank] = true
	# Other dens sit along mineral seams. Existing wildlife and the player's
	# planned descent stay clear; this never inserts new enemies on reload.
	var counts := {}
	for spawn in d.cave.spawns:
		var depth := int(spawn.y)
		if depth < 13 or depth > d.cave.depth-3 or (depth>=d.cave.gate.y-5 and depth<=d.cave.vault.y+2 and absi(spawn.x-d.cave.gate.x)<15):
			continue
		var band := 0 if depth < 24 else (1 if depth < 40 else 2+(depth-40)/28)
		if counts.get(band,0) >= maxi(3,d.cave.width/36+band):
			continue
		for dx in [-4, 4, -3, 3]:
			var x := int(spawn.x) + int(dx)
			var den := Vector2i(x, depth)
			if absi(x) > d.cave.half_width-2 or absi(x - int(Game.s.site_x)) < 7 or used.has(den):
				continue
			if d.cave.tile(x, depth) != "air" or not d.cave.solid(x, depth + 1):
				continue
			if not (d.cave.tile(x - 1, depth) == "rock" or d.cave.tile(x + 1, depth) == "rock"):
				continue
			squad.add("mole", den)
			used[den] = true
			counts[band] = counts.get(band,0)+1
			break
	District.pair(squad)


static func _permitted(d, cell: Vector2i) -> bool:
	if cell.y <= 0 or cell.y >= d.cave.depth or absi(cell.x) >= d.cave.half_width:
		return false
	return not (cell.y >= d.cave.gate.y and cell.y <= d.cave.vault.y and absi(cell.x - d.cave.gate.x) <= 9)


static func soft(d, cell: Vector2i) -> bool:
	# A mole can strip clay from under a heavy block. It cannot bore through
	# a dense block itself, the seal, bedrock or any resource-bearing vein.
	return _permitted(d, cell) and d.cave.tile(cell.x, cell.y) == "rock" and d.cave.can_break_support(cell.x, cell.y)


static func _dry_bank(d, cell: Vector2i) -> bool:
	return d.cave.tile(cell.x, cell.y) == "air" and d.cave.solid(cell.x, cell.y + 1)


static func next_cell(d, start: Vector2i, goal: Vector2i, swimming: bool) -> Vector2i:
	# A small local breadth-first search. It never searches through the
	# sanctuary even if an open gate would otherwise be the shortest route.
	var nodes: Array[Vector2i] = [start]
	var depth := {start: 0}
	var first := {start: start}
	var cursor := 0
	var nearest := start
	var best := INF
	var limit := 5 if swimming else 10
	var order := DIRECTIONS.duplicate()
	if not swimming:
		var delta := goal - start
		var preferred := Vector2i(signi(delta.x), 0) if absi(delta.x) >= absi(delta.y) else Vector2i(0, signi(delta.y))
		if preferred != Vector2i.ZERO:
			order.erase(preferred)
			order.push_front(preferred)
		if start == goal:
			return start
	while cursor < nodes.size():
		var here := nodes[cursor]
		cursor += 1
		var cost := int(depth[here])
		if swimming:
			if here != start and _dry_bank(d, here):
				# Prefer a higher shelf to another puddle at the waterline.
				var rank := float(cost) + 1.65 * (here.y - start.y)
				if rank < best:
					nearest = here
					best = rank
		elif here == goal:
			return first[here]
		elif here.distance_squared_to(goal) == 1 and cost < best:
			nearest = here
			best = cost
		if cost >= limit:
			continue
		for offset in order:
			var cell: Vector2i = here + offset
			if depth.has(cell) or not _permitted(d, cell):
				continue
			var tile: String = d.cave.tile(cell.x, cell.y)
			if tile == "lava" or (d.cave.solid(cell.x, cell.y) and (swimming or not soft(d, cell))):
				continue
			if offset == Vector2i.UP and tile == "air" and d.cave.tile(here.x, here.y) == "air":
				# No vertical flight across open shafts. The creature needs a
				# wall, a rock to grip, or liquid underneath its feet.
				if not d.cave.solid(here.x + 1, here.y) and not d.cave.solid(here.x - 1, here.y):
					continue
			first[cell] = cell if here == start else first[here]
			depth[cell] = cost + 1
			nodes.append(cell)
	if swimming and nearest == start and d.cave.tile(start.x, start.y - 1) in WATER:
		return start + Vector2i.UP
	return first[nearest]


static func _arrive(squad, m: Dictionary, speed: float, dt: float) -> bool:
	# A route can become solid between planning and movement. Do not snap
	# through it, even if the step was restored from disk mid-animation.
	var next: Vector2 = m.p.move_toward(m.target, speed * dt)
	if not squad._free(next):
		m.target = m.p
		m.probe = 0.21
		return true
	m.vel = Vector2.ZERO
	m.p = next
	m.ground = not squad._free(next + Vector2.DOWN)
	return next.is_equal_approx(m.target)


static func _mole(squad, m: Dictionary, dt: float, visible: bool) -> bool:
	var d = squad.dive
	m.echo = maxf(0.0, m.echo - dt)
	if d.drill_cell != d.NONE and d.drill_part > 0.0:
		var sound: Vector2 = d.center_of(d.drill_cell)
		if m.p.distance_squared_to(sound) <= EARSHOT * EARSHOT:
			if m.echo <= 0.0:
				d.view.ring(m.p, GOLD, 22, 0.32)
				d.hud.float_text(m.p + (Vector2(-26,-14) if m.elite else Vector2.UP*9), "追声", GOLD)
			m.sound_x = d.drill_cell.x
			m.sound_y = d.drill_cell.y
			m.echo = 6.1
	# A crawl step is only valid while the claws still have contact. A
	# support can vanish mid-step, especially when the whole cistern drops.
	# Give control back to gravity until we reach water or a landing.
	var body: Vector2i = d.tile_at(m.p)
	var grip: bool = m.state in ["dig", "burrow"] and (d.cave.solid(body.x - 1, body.y)
		or d.cave.solid(body.x + 1, body.y) or d.cave.solid(body.x, body.y - 1))
	if not grip and squad._free(m.p + Vector2.DOWN * 1.05) and d.cave.fluid_at(m.p) == "air":
		if m.state in ["dig", "burrow"]:
			m.state = "idle"
		return false
	if m.state == "dig":
		var locked: Vector2i = d.tile_at(m.target)
		m.timer = maxf(0.0, m.timer - dt)
		if m.timer > 0.0 and soft(d, locked):
			return true
		# Recheck both material and range after the telegraph. A settled
		# dense stone must not inherit a strike meant for a removed support.
		if m.p.distance_to(m.target) <= 24.0 and soft(d, locked):
			d.break_support(locked)
		m.state = "idle" if d.cave.solid(locked.x, locked.y) else "burrow"
		return true
	if m.state == "burrow":
		if _arrive(squad, m, 43.0, dt):
			m.state = "idle"
		return true
	if m.state in ["charge", "strike"] or m.echo <= 0.0 or m.probe > 0.0:
		return false
	if visible and m.p.distance_to(d.actor) < 50.0:
		return false
	var here: Vector2i = d.tile_at(m.p)
	var hold: Vector2 = d.center_of(here) + Vector2(0, 3)
	var goal := Vector2i(int(m.sound_x), int(m.sound_y))
	if m.p.distance_to(hold) > 0.75:
		m.target = hold
		m.state = "burrow"
		return true
	var step := next_cell(d, here, goal, false)
	if step == here:
		m.probe = 0.65
		m.echo = 0.0 if here == goal else m.echo
		if here != goal and goal.x != here.x:
			m.facing = -signi(goal.x - here.x)
		return false
	if step.x != here.x:
		m.facing = signi(step.x - here.x)
	m.target = d.center_of(step) + Vector2(0, 3)
	m.vel = Vector2.ZERO
	if soft(d, step):
		m.state = "dig"
		m.timer = DRILL_TIME
		m.duration = DRILL_TIME
		d.view.burst(m.p + (m.target - m.p) * 0.52, GOLD, 4, 25)
		Sound.fx("dig", clampf((m.p.x - d.actor.x) / 225.0, -1.0, 1.0))
	else:
		m.state = "burrow"
	return true


static func _crab(squad, m: Dictionary, dt: float, wet: bool) -> bool:
	var d = squad.dive
	if wet:
		m.exposed = 1.4
		if m.state != "flee":
			m.state = "flee"
			m.vel = Vector2.ZERO
			m.target = m.p
			m.probe = 0.0
			d.view.bubbles(m.p, d.cave.fluid_at(m.p))
			d.hud.float_text(m.p + Vector2.UP * 9, "避水", WET)
	if m.state != "flee":
		return false
	m.cool = maxf(m.cool, 0.73)
	if not m.p.is_equal_approx(m.target):
		_arrive(squad, m, 47.0, dt)
		return true
	var current: Vector2i = d.tile_at(m.p)
	if not wet and (_dry_bank(d, current) or m.exposed <= 0.0):
		m.state = "idle"
		return true
	if m.probe <= 0.0:
		var step := next_cell(d, current, current, true)
		if step == current:
			m.probe = 0.28
			if not wet:
				m.state = "idle"
		else:
			if step.x != current.x:
				m.facing = signi(step.x - current.x)
			m.target = d.center_of(step) + Vector2(0, 3)
			d.view.bubbles(m.p, d.cave.fluid_at(m.p))
	return true


static func _reserve_heat(squad, m: Dictionary, dt: float, liquid: String) -> bool:
	var d = squad.dive
	var hot := liquid == "lava"
	var rate := 1.65 if hot else (-4.4 if liquid in WATER else (-0.048 if m.elite else -0.43))
	m.heat = clampf(m.heat + dt * rate, 0.0, 1.0)
	if not m.cracked and m.heat <= 0.0:
		m.cracked = true
		m.stun = 0.65
		m.cool = maxf(m.cool, 0.92)
		m.state = "stun"
		d.view.burst(m.p, WET, 8, 30)
		d.hud.float_text(m.p + Vector2.UP * 11, "冷却破甲", WET)
		Sound.fx("hiss", clampf((m.p.x - d.actor.x) / 225.0, -1.0, 1.0))
		return true
	if m.cracked and m.heat >= 0.82:
		m.cracked = false
		d.view.burst(m.p, GOLD, 6, 34)
		d.hud.float_text(m.p + Vector2.UP * 11, "复燃", GOLD)
	if hot or m.heat >= 0.86 or m.state in ["charge", "strike"]:
		m.bank = 0
		return false
	if m.probe <= 0.0:
		m.probe = 0.31
		m.bank = 0
		var tile: Vector2i = d.tile_at(m.p)
		for dx in range(1, 6):
			for side in [-1, 1]:
				for dy in [0, 1, -1]:
					var target := tile + Vector2i(dx * side, dy)
					if d.cave.tile(target.x, target.y) != "lava" or d.cave.fluid_level(target.x, target.y) < 0.19:
						continue
					if squad._visible(m.p, d.center_of(target)):
						m.bank = side
						break
				if m.bank != 0:
					break
			if m.bank != 0:
				break
	if m.bank != 0:
		m.state = "warm"
		m.facing = m.bank
		return true
	return false


static func react(squad, m: Dictionary, dt: float, visible: bool) -> bool:
	if _terrain(squad,m,dt,visible):return true
	if m.has("pack_id"):District.rally(squad,m,dt,visible)
	return m.has("link_cool") and District.advance(squad,m,dt)


static func _terrain(squad, m: Dictionary, dt: float, visible: bool) -> bool:
	m.stun = maxf(0.0, m.stun - dt)
	m.probe = maxf(0.0, m.probe - dt)
	m.exposed = maxf(0.0, m.exposed - dt)
	# Interrupt ground-anchored moves if the player destroys their
	# footing. Airborne attacks still react to the environment below.
	if m.state in ["charge","strike"] and m.pattern in ["heave","pinch","resin","slag"]:
		if squad._free(m.p+Vector2.DOWN*1.1):
			m.stun=maxf(m.stun,.32)
			m.cool=maxf(m.cool,.68)
	if m.stun > 0.0:
		m.state = "stun"
		return true
	if m.kind == "mole":
		return _mole(squad, m, dt, visible)
	if m.kind == "slime":
		return false
	var d = squad.dive
	var liquid: String = d.cave.fluid_at(m.p + Vector2(0, 5.5 if m.kind != "bat" else 1.5))
	match m.kind:
		"crab":
			return _crab(squad, m, dt, liquid in WATER)
		"bat":
			# Narrow, falling spillways can catch the wing tips or crown
			# before the stream reaches the bat's centre.
			if liquid=="air":
				for probe in [Vector2(0,-8),Vector2(-7,-4),Vector2(7,-4)]:
					liquid=d.cave.fluid_at(m.p+probe)
					if liquid in WATER:break
			if liquid in WATER:
				if m.exposed <= 0.0:
					d.view.bubbles(m.p, liquid)
					d.hud.float_text(m.p + Vector2.UP * 8, "湿翼", WET)
				m.exposed = 1.85
			if m.exposed > 0.0:
				m.state = "soaked"
				m.cool = maxf(m.cool, 0.55)
				return true
		"golem":
			return _reserve_heat(squad, m, dt, liquid)
	return false
