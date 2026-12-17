extends RefCounted
## Enemy decisions and combat resolution are independent from animation.
## All attacks telegraph a locked target, then damage exactly once.

const Wyrm = preload("res://game/art/wyrm.gd")
const Wardens = preload("res://game/world/dive_wardens.gd")
const BeastArt = preload("res://game/world/dive_beast_art.gd")
const Ecology = preload("res://game/world/dive_ecology.gd")
const STATS := {
	# Name, health, damage, move speed, strike range, reach to aggro, charge.
	"crab":  ["岩蟹", 24, 10, 29.0, 25.0, 62.0, 0.55],
	"mole":  ["掘金鼹", 38, 12, 34.0, 27.0, 60.0, 0.56],
	"bat":   ["晶翼蝠", 18, 9, 49.0, 34.0, 104.0, 0.44],
	"slime": ["沼团", 36, 13, 27.0, 30.0, 74.0, 0.65],
	"golem": ["熔岩傀儡", 58, 16, 15.0, 126.0, 132.0, 0.98],
	"boss":  ["断层吞掘者", 410, 24, 0.0, 318.0, 318.0, 1.30],
}
const LOOT := {"mole": "chip", "crab": "meat", "bat": "meat", "slime": "spice", "golem": "crystal", "boss": "core"}
const BLADE_REACH := 36.0
const PULSE_REACH := 197.0
const QUAKES := [-52.0, 0.0, 52.0]
const SENSOR := Vector2(0.5, 0.5)
const BOSS_RADIUS := 25.0
const BOSS_HALF_HEIGHT := 27.0
var dive
var mobs: Array = []
var combat := false
var boss_active := false
var guardian: Dictionary = {}
var wyrm = Wyrm.new()
var _difficulty := 1.0


func boss_name() -> String:
	return wyrm.title() if wyrm is Wardens else STATS.boss[0]


func boss_hint() -> String:
	return wyrm.advice() if wyrm is Wardens else "蓄力时命中发光节甲。脉冲枪三倍，热能刃双倍。临击挥刃格挡，收绳躲地刺。"


func paint(canvas: CanvasItem, feet: Vector2, t: float, m: Dictionary, action: String) -> void:
	if m.kind == "boss":
		wyrm.draw(self, canvas, t, m)
		if boss_active and m.state == "charge":
			for cell in _supports(m):
				BeastArt.mark(canvas, dive.center_of(cell) - dive.view.cam, wyrm.fraction, Color("ff6247"))
		return
	BeastArt.paint(self, canvas, feet, t, m, action)


func setup(screen, saved: Array, restoring: bool) -> void:
	dive = screen
	var key := str(Game.s.get("warden", "B014"))
	if Game.s.mode == "endless" and Wardens.supported(key):
		wyrm = Wardens.new(key)
	_difficulty = 1.0 + 0.075 * mini(6, maxi(0, int(Game.s.visited) - 1))
	if restoring:
		for data in saved:
			var m: Dictionary = data.duplicate()
			for field in ["p", "vel", "target", "home"]:
				m[field] = Vector2(data[field][0], data[field][1])
			Ecology.initialize(m)
			mobs.append(m)
			if m.kind == "boss":
				Wyrm.initialize(m)
				if wyrm is Wardens:
					wyrm.configure(m)
				wyrm.pose(dive, m, 0.0)
				guardian = m
		return
	for spawn in dive.cave.spawns:
		add(spawn.kind, Vector2i(spawn.x, spawn.y))
	Ecology.populate(self)
	if not Game.s.boss_dead:
		guardian = add("boss", dive.cave.vault)
		guardian.hp = Game.s.world.get("guardian_hp", guardian.total)


func packed() -> Array:
	var result := []
	for m in mobs:
		var data: Dictionary = m.duplicate()
		for field in ["p", "vel", "target", "home"]:
			data[field] = [m[field].x, m[field].y]
		result.append(data)
	return result


func add(kind: String, cell: Vector2i) -> Dictionary:
	var profile: Array = STATS[kind]
	var health := roundi(float(profile[1]) * _difficulty)
	# The open shaft is five tiles across. Leave a clean landing area
	# between it and the guardian so both silhouettes read on entry.
	var point: Vector2 = dive.center_of(cell) + Vector2(0, 3)
	if kind == "boss":
		point += Vector2(82 * signi(cell.x), 7.0 - BOSS_HALF_HEIGHT)
	var m := {
		"kind": kind, "hp": health, "total": health, "p": point, "home": point,
		"vel": Vector2.ZERO, "target": point, "facing": 1 if cell.x < 0 else -1,
		"state": "idle", "timer": 0.0, "cool": 0.0, "hurt": 0.0, "ground": true,
		"pattern": "bite", "round": 0, "duration": 0.0, "wake": false,
	}
	Ecology.initialize(m)
	if kind == "boss":
		Wyrm.initialize(m)
		if wyrm is Wardens:
			wyrm.configure(m)
			m.total = wyrm.health(_difficulty)
			m.hp = m.total
			wyrm.pose(dive, m, 0.0)
	mobs.append(m)
	return m


func _visible(origin: Vector2, target: Vector2) -> bool:
	return dive.rope.clear(origin, target, SENSOR)


func _targets(m: Dictionary, ranged: bool) -> Array[Vector3]:
	if m.kind == "boss":
		if not _inside():
			return []
		return wyrm.targets(m, dive.actor, ranged)
	return [Vector3(m.p.x, m.p.y, 8.0)]


func assist(fallback: Vector2) -> Vector2:
	var direction := fallback
	var ranged: bool = Game.s.weapon == "pulse"
	var reach := PULSE_REACH if ranged else BLADE_REACH
	var best := reach + BOSS_RADIUS
	for m in mobs:
		if boss_active and m.kind != "boss":
			continue
		if m.kind != "boss" and dive.actor.distance_squared_to(m.p) > (reach + 8) * (reach + 8):
			continue
		for point in _targets(m, ranged):
			var p := Vector2(point.x, point.y)
			var delta: Vector2 = p - dive.actor
			var distance := delta.length()
			if distance <= best and distance <= reach + point.z and _visible(dive.actor, p):
				best = distance
				direction = delta.normalized() if distance > 0.01 else fallback
	return direction


func _trace(p: Vector2, direction: Vector2, distance: float) -> Vector2:
	if direction.is_zero_approx():
		return p
	var ray := direction.normalized()
	for step in range(1, ceili(distance), 2):
		var tile: Vector2i = dive.tile_at(p + ray * step)
		if dive.cave.solid(tile.x, tile.y):
			return p + ray * (step - 1)
	return p + ray * distance


func attack(direction: Vector2, ranged: bool, assisted: bool) -> void:
	var weapon: String = "pulse" if ranged else "blade"
	var power := int(Game.attr(weapon))
	var from: Vector2 = dive.actor
	var tip := _trace(from, direction, PULSE_REACH if ranged else BLADE_REACH)
	var closest: Dictionary = {}
	var length := from.distance_to(tip)
	Sound.fx("shoot" if ranged else "swing")
	for i in range(mobs.size() - 1, -1, -1):
		var m: Dictionary = mobs[i]
		if m.kind != "boss" and from.distance_squared_to(m.p) > (PULSE_REACH + 8) * (PULSE_REACH + 8):
			continue
		for point in _targets(m, ranged):
			var p := Vector2(point.x, point.y)
			var delta := p - from
			var radius := point.z
			if delta.length() > (length if ranged else BLADE_REACH) + radius or not _visible(from, p):
				continue
			if ranged:
				var projection := delta.dot(direction)
				var spread := 3.0 if assisted else 2.0
				if projection < -radius or absf(delta.cross(direction)) > radius + spread:
					continue
				var dist := maxf(0.0, projection - radius * 0.6)
				if dist <= length:
					closest = m
					length = dist
			elif delta.dot(direction) >= -radius:
				_damage(m, power, false, false, true, p)
				break
	if ranged:
		if not closest.is_empty():
			tip = from + direction * length
			_damage(closest, power, true, false, false, tip)
		dive.view.beam(from + direction * 10.0, tip, Color("68ecff"), 1.0, 0.14)
		dive.view.burst(tip, Color("6ff8ff"), 4, 30)
	else:
		dive.view.slash(from, direction, BLADE_REACH)


func explode() -> void:
	for i in range(mobs.size() - 1, -1, -1):
		var m: Dictionary = mobs[i]
		if dive.actor.distance_to(m.p) <= 58.0 and _visible(dive.actor, m.p):
			_damage(m, 44, false)


func _inside() -> bool:
	var cell: Vector2i = dive.tile_at(dive.actor)
	var gate: Vector2i = dive.cave.gate
	return int(Game.s.clues) >= 3 and cell.y > gate.y and cell.y <= dive.cave.vault.y and absi(cell.x - gate.x) < 9


func rock_hit(cell: Vector2i, kind: String, speed: float) -> void:
	# The grid reports a moving block once per crossed tile. A short guard
	# keeps a single falling column from charging for the same hit twice.
	if speed < 5.0:
		return
	var center: Vector2 = dive.center_of(cell)
	var dense := kind == "dense"
	var power := roundi(clampf(speed, 0.0, 270.0) * (0.135 if dense else 0.095)) + (25 if dense else 7)
	for i in range(mobs.size() - 1, -1, -1):
		var m: Dictionary = mobs[i]
		var boss: bool = m.kind == "boss"
		if m.rock_guard > 0.0 or (boss and not _inside()):
			continue
		var offset: Vector2 = (m.p - center).abs()
		if offset.x >= (34.5 if boss else 15.9) or offset.y >= (36.5 if boss else 16.9):
			continue
		m.rock_guard = 0.25
		if not boss:
			m.stun = 0.92 if dense else 0.50
			m.state = "stun"
			m.vel = Vector2.ZERO
			m.cool = maxf(m.cool, m.stun + 0.35)
		_damage(m, power, false, true)


func _damage(m: Dictionary, amount: int, pulse: bool, impact := false, blade := false,
		contact: Vector2 = Vector2.INF) -> void:
	var boss: bool = m.kind == "boss"
	if boss and not _inside():
		dive.hint("结界阻挡了攻击", 1.4)
		return
	var regional := boss and wyrm is Wardens
	if regional and wyrm.reflect(self, m, pulse):
		return
	var riposte: bool = regional and m.counter > 0.0 and (blade or pulse)
	var weak: bool = boss and pulse and m.state == "charge"
	var exposed: bool = not boss and not impact and (m.exposed > 0.0 or m.get("cracked", false))
	var parry: bool = boss and blade and m.state == "charge"
	if parry and m.timer <= 0.46 and not m.brace:
		m.brace = true
		dive.view.ring(dive.actor, Color("83ffef"), 24, 0.41)
		dive.hud.float_text(dive.actor - Vector2(0, 12), "格挡", Color("83ffef"))
	var value := amount * (3 if weak else (2 if exposed or parry or riposte else 1))
	m.hp = maxi(0, int(m.hp) - value)
	if boss:
		Game.s.world.guardian_hp = int(m.hp)
	m.hurt = 0.15
	if not boss:
		m.wake = true
		if not impact:
			m.vel += (m.p - dive.actor).normalized() * (24.0 if pulse else 82.0)
			if m.state == "dig":
				m.stun = 0.68
				m.echo = 0.0
				m.state = "stun"
	var at: Vector2 = contact if boss and contact.is_finite() else m.p
	dive.view.burst(at, Color("6beeff") if pulse else Color("ffd098"), 5, 38)
	dive.view.quake(1.5 if weak else 0.65)
	dive.hud.float_text(at + Vector2.UP * 8.0,
		("岩击 %d" if impact else ("击穿 %d" if weak or exposed or riposte else "%d")) % value,
		Color("8effec") if weak or exposed or riposte else Color("fff1d5"))
	Sound.fx("hit", clampf((m.p.x - dive.actor.x) / 225.0, -1.0, 1.0))
	if int(m.hp) <= 0:
		_defeat(m)


func _defeat(m: Dictionary) -> void:
	mobs.erase(m)
	dive.view.burst(m.p, Color("ffc576"), 21, 79)
	Game.inc("kills")
	if Game.has_method("record_beast"):
		Game.call("record_beast", m.kind)
	if m.kind == "boss":
		for point in wyrm.vents:
			dive.view.burst(point, Color("ffe896"), 12, 64)
			dive.view.ring(point, Color("78eeff"), 26, 0.39)
		Game.s.boss_dead = true
		guardian = {}
		boss_active = false
		dive.view.ring(m.p, Color("fff5a1"), 115, 0.62)
		dive.view.quake(4.0)
		Sound.fx("win")
		Game.achieve("boss")
		dive.hint("获得地心焰", 2.8)
	# A full pack leaves the drop on the cleared tile. This includes the
	# unique core, which remains on the map even after leaving the planet's shaft.
	# The hovering throat is not a stable cache position. Rest the core
	# near the original entrance-side anchor, clear of both support pillars.
	var rest: Vector2 = m.home if m.kind == "boss" else m.p
	var cell: Vector2i = dive.tile_at(rest)
	if dive.cave.solid(cell.x, cell.y):
		rest = dive._nearest_gap(cell)
	dive.award(LOOT[m.kind], 1, rest)


func tick(dt: float) -> void:
	combat = false
	boss_active = false
	var in_vault := _inside()
	for m in mobs:
		# Terrain continues off camera, so the impact guard must expire there too.
		m.rock_guard = maxf(0.0, m.rock_guard - dt)
		var boss: bool = m.kind == "boss"
		var to_player: Vector2 = dive.actor - m.p
		if not boss and (absf(to_player.x) >= 289.0 or absf(to_player.y) >= 186.0):
			continue
		m.hurt = maxf(0.0, m.hurt - dt)
		m.cool = maxf(0.0, m.cool - dt)
		var stats: Array = STATS[m.kind]
		var distance := to_player.length()
		var visible: bool = (not in_vault and distance < float(stats[5]) * (1.45 if m.wake else 1.0)
			and _visible(m.p, dive.actor))
		if boss:
			boss_active = in_vault
			if not boss_active:
				m.state = "idle"
				m.wake = false
				m.after = 0.0
				if wyrm is Wardens:
					m.lanes = []
					m.counter = 0.0
					m.brace = false
				continue
			if not m.wake:
				Sound.fx("roar")
				dive.view.quake(2.6)
				m.cool = 2.20 if wyrm is Wardens else 1.1
				dive.view.burst(m.home, Color("e6964d"), 18, 67)
				dive.view.ring(m.home, Color("75edfc"), 46, 0.53)
			visible = true
		elif in_vault:
			m.state = "idle"
		elif Ecology.react(self, m, dt, visible):
			if m.state not in ["dig", "burrow", "flee"]:
				_move(m, to_player, dt)
			continue
		if visible:
			m.wake = true
			combat = true
		elif distance > float(stats[5]) * 1.45:
			m.wake = false
		if m.state == "charge" or m.state == "strike":
			m.timer -= dt
			if boss and wyrm is Wardens and m.state == "strike":
				wyrm.resolve(self, m)
			if m.timer <= 0.0:
				if m.state == "charge":
					_strike(m)
				else:
					m.state = "idle"
					m.cool = 1.36 if boss else 0.87
					if boss and wyrm is Wardens:
						wyrm.finish(self, m)
		elif visible:
			m.facing = -1 if to_player.x < 0.0 else 1
			if m.cool <= 0.0 and distance <= float(stats[4]) * (1.0 if boss else 0.85):
				_prepare(m)
			else:
				m.state = "walk" if not boss and distance > float(stats[4]) * 0.70 else "idle"
		else:
			m.state = "idle"
		if boss:
			wyrm.pose(dive, m, dt)
		else:
			_move(m, to_player, dt)


func _prepare(m: Dictionary) -> void:
	m.state = "charge"
	m.target = dive.actor
	m.duration = STATS[m.kind][6]
	if m.kind == "boss":
		Wyrm.lock(m)
		if wyrm is Wardens:
			wyrm.prepare(self, m)
			return
		m.pattern = "laser" if int(m.round) % 2 == 0 else "quake"
		m.round = int(m.round) + 1
		if m.hp <= m.total * 0.5:
			m.duration *= 0.75
	elif m.kind == "golem":
		m.pattern = "laser"
	if m.pattern == "laser":
		var direction: Vector2 = m.target - m.p
		if direction.length_squared() < 0.001:
			direction = Vector2.LEFT
		m.target = _trace(m.p, direction, STATS[m.kind][4])
	if m.pattern != "bite":
		Sound.fx("charge")
	m.timer = m.duration


func beam_end(m: Dictionary) -> Vector2:
	# A new obstacle can shorten a committed ray, never stretch or redirect it.
	return _trace(m.p, m.target - m.p, m.p.distance_to(m.target))


func _support_at(tip: Vector2, axis: Vector2) -> Vector2i:
	# _trace strides two pixels and returns one pixel before a sample.
	# At an oblique tangent the tip can already be inside a tile corner.
	# Always stop at the first solid, including nonbreakable cover.
	for delta in [0.0, 1.0, 2.2]:
		var cell: Vector2i = dive.tile_at(tip + axis * delta)
		if not dive.cave.solid(cell.x, cell.y):
			continue
		var center: Vector2i = dive.cave.vault
		if cell.y > dive.cave.gate.y and cell.y <= center.y and absi(cell.x - center.x) < 9:
			if dive.cave.can_break_support(cell.x, cell.y):
				return cell
		break
	return dive.NONE


func _supports(m: Dictionary) -> Array[Vector2i]:
	# Only the marked faces inside the open vault can be struck. The floor,
	# seal, outer shell and prospectable veins never inherit the shock wave.
	var result: Array[Vector2i] = []
	if m.kind != "boss" or not _inside():
		return result
	if wyrm is Wardens:
		return wyrm.supports(self, m)
	var center: Vector2i = dive.cave.vault
	if m.pattern == "laser":
		var cell := _support_at(beam_end(m), (m.target - m.p).normalized())
		if cell != dive.NONE:
			result.append(cell)
	elif m.pattern == "quake":
		for offset in QUAKES:
			var cell: Vector2i = dive.tile_at(m.target + Vector2(offset, 0))
			if absi(cell.x - center.x) >= 9:
				continue
			for y in [center.y, center.y - 1]:
				if dive.cave.can_break_support(cell.x, y):
					result.append(Vector2i(cell.x, y))
					break
	return result


func _strike(m: Dictionary) -> void:
	if m.kind == "boss" and wyrm is Wardens:
		wyrm.strike(self, m)
		return
	m.state = "strike"
	m.timer = 0.26
	var stats: Array = STATS[m.kind]
	var hit := false
	var danger := Color("ff6754")
	# Resolve cover before breaking the obstacle. A wall protects against
	# the current beam, even when its own fracture exposes the next one.
	var clear := _visible(m.p, dive.actor)
	match m.pattern:
		"laser":
			m.target = beam_end(m)
			var nearest := Geometry2D.get_closest_point_to_segment(dive.actor, m.p, m.target)
			hit = nearest.distance_to(dive.actor) <= 11.0
			if m.kind == "boss":
				m.after = 0.29
			else:
				dive.view.beam(m.p, m.target, danger, 2.0, 0.28)
			dive.view.burst(m.target, danger, 10, 54)
			Sound.fx("blast")
		"quake":
			m.after = 0.56
			for offset in QUAKES:
				var floor_pos := Vector2(m.target.x + offset, wyrm.floor_y(dive) - 1)
				if absf(floor_pos.x - dive.center_of(dive.cave.vault).x) > 168:
					continue
				dive.view.burst(floor_pos, danger, 16, 83)
				if absf(floor_pos.x - dive.actor.x) <= 12.0 and dive.actor.y >= floor_pos.y - 57.0:
					hit = true
			dive.view.quake(2.8)
			Sound.fx("blast")
		_:
			hit = dive.actor.distance_to(m.p) <= float(stats[4])
			dive.view.ring(m.p, danger, stats[4], 0.18)
	if m.kind == "boss":
		for cell in _supports(m):
			dive.break_support(cell)
	if hit and clear and not m.get("brace", false):
		dive.hurt(roundf(float(stats[2]) * _difficulty), m.p, "遭遇" + str(stats[0]))


func _free(p: Vector2) -> bool:
	var a: Vector2i = dive.tile_at(p - Vector2(5.99, 6.99))
	var b: Vector2i = dive.tile_at(p + Vector2(5.99, 6.99))
	# The sanctuary wards keep ordinary creatures from dropping through
	# the gate and obscuring its two deliberately telegraphed attacks.
	if b.y >= dive.cave.gate.y and b.y <= dive.cave.vault.y and absi(b.x - dive.cave.gate.x) < 9:
		return false
	return not (dive.cave.solid(a.x, a.y) or dive.cave.solid(b.x, b.y)
		or dive.cave.solid(a.x, b.y) or dive.cave.solid(b.x, a.y))


func _move(m: Dictionary, to_player: Vector2, dt: float) -> void:
	var speed: float = 25.0 if m.state == "warm" else (STATS[m.kind][3] if m.state == "walk" else 0.0)
	if m.kind == "golem" and m.state == "walk" and dive.cave.fluid_at(m.p + Vector2(0, 5.5)) == "lava":
		speed = 0.0
		m.state = "idle"
	var flying: bool = m.kind == "bat" and m.state not in ["soaked", "stun"]
	var horizontal: float = to_player.normalized().x if flying else float(m.facing)
	m.vel.x = move_toward(m.vel.x, horizontal * speed, 340.0 * dt)
	if flying:
		m.vel.y = move_toward(m.vel.y, to_player.normalized().y * speed, 310.0 * dt)
	else:
		m.vel.y = minf(152.0, m.vel.y + 345.0 * dt)
		if m.ground and speed > 0.0 and m.kind == "slime" and to_player.y < 10.0:
			m.vel.y = -101.0
	var x_next: Vector2 = m.p + Vector2(m.vel.x * dt, 0)
	if _free(x_next):
		m.p = x_next
	elif m.kind != "bat" and m.ground and speed > 0.0:
		m.vel.y = -124.0
	var y_next: Vector2 = m.p + Vector2(0, m.vel.y * dt)
	m.ground = false
	if _free(y_next):
		m.p = y_next
	else:
		m.ground = m.vel.y > 0
		m.vel.y = 0.0
