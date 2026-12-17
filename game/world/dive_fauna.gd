extends RefCounted
## Enemy decisions and combat resolution are independent from animation.
## All attacks telegraph a locked target, then damage exactly once.

const STATS := {
	# Name, health, damage, move speed, strike range, reach to aggro, charge.
	"crab":  ["岩蟹", 24, 10, 29.0, 25.0, 62.0, 0.55],
	"bat":   ["晶翼蝠", 18, 9, 49.0, 34.0, 104.0, 0.44],
	"slime": ["沼团", 36, 13, 27.0, 30.0, 74.0, 0.65],
	"golem": ["熔岩傀儡", 58, 16, 15.0, 126.0, 132.0, 0.98],
	"boss":  ["古门守卫", 410, 24, 0.0, 318.0, 318.0, 1.30],
}
const LOOT := {"crab": "meat", "bat": "meat", "slime": "spice", "golem": "crystal", "boss": "core"}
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
var _difficulty := 1.0


func setup(screen, saved: Array, restoring: bool) -> void:
	dive = screen
	_difficulty = 1.0 + 0.075 * mini(6, maxi(0, int(Game.s.visited) - 1))
	if restoring:
		for data in saved:
			var m: Dictionary = data.duplicate()
			for field in ["p", "vel", "target", "home"]:
				m[field] = Vector2(data[field][0], data[field][1])
			mobs.append(m)
			if m.kind == "boss":
				guardian = m
		return
	for spawn in dive.cave.spawns:
		add(spawn.kind, Vector2i(spawn.x, spawn.y))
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
	mobs.append(m)
	return m


func _visible(origin: Vector2, target: Vector2) -> bool:
	return dive.rope.clear(origin, target, SENSOR)


func assist(fallback: Vector2) -> Vector2:
	var direction := fallback
	var reach := PULSE_REACH if Game.s.weapon == "pulse" else BLADE_REACH
	var best := reach + BOSS_RADIUS
	for m in mobs:
		if boss_active and m.kind != "boss":
			continue
		var delta: Vector2 = m.p - dive.actor
		var distance := delta.length()
		if distance > best or distance > reach + (BOSS_RADIUS if m.kind == "boss" else 8.0):
			continue
		if _visible(dive.actor, m.p):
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
		var delta: Vector2 = m.p - from
		var radius := BOSS_RADIUS if m.kind == "boss" else 8.0
		if delta.length() > (length if ranged else BLADE_REACH) + radius:
			continue
		if not _visible(from, m.p):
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
			_damage(m, power, false)
	if ranged:
		if not closest.is_empty():
			tip = from + direction * length
			_damage(closest, power, true)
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


func _damage(m: Dictionary, amount: int, pulse: bool) -> void:
	var boss: bool = m.kind == "boss"
	if boss and not _inside():
		dive.hint("结界阻挡了攻击", 1.4)
		return
	var weak: bool = boss and pulse and m.state == "charge"
	var value := amount * (3 if weak else 1)
	m.hp = maxi(0, int(m.hp) - value)
	if boss:
		Game.s.world.guardian_hp = int(m.hp)
	m.hurt = 0.15
	if not boss:
		m.wake = true
		m.vel += (m.p - dive.actor).normalized() * (24.0 if pulse else 82.0)
	dive.view.burst(m.p, Color("6beeff") if pulse else Color("ffd098"), 5, 38)
	dive.view.quake(1.5 if weak else 0.65)
	dive.hud.float_text(m.p + Vector2.UP * 8.0,
		("击穿 %d" if weak else "%d") % value, Color("8effec") if weak else Color("fff1d5"))
	Sound.fx("hit", clampf((m.p.x - dive.actor.x) / 225.0, -1.0, 1.0))
	if int(m.hp) <= 0:
		_defeat(m)


func _defeat(m: Dictionary) -> void:
	mobs.erase(m)
	dive.view.burst(m.p, Color("ffc576"), 21, 79)
	Game.inc("kills")
	if m.kind == "boss":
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
	dive.award(LOOT[m.kind], 1, m.p)


func tick(dt: float) -> void:
	combat = false
	boss_active = false
	var in_vault := _inside()
	for m in mobs:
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
				continue
			if not m.wake:
				Sound.fx("roar")
				dive.view.quake(2.6)
				m.cool = 1.1
			visible = true
		elif in_vault:
			m.state = "idle"
		if visible:
			m.wake = true
			combat = true
		elif distance > float(stats[5]) * 1.45:
			m.wake = false
		if m.state == "charge" or m.state == "strike":
			m.timer -= dt
			if m.timer <= 0.0:
				if m.state == "charge":
					_strike(m)
				else:
					m.state = "idle"
					m.cool = 1.36 if boss else 0.87
		elif visible:
			m.facing = -1 if to_player.x < 0.0 else 1
			if m.cool <= 0.0 and distance <= float(stats[4]) * (1.0 if boss else 0.85):
				_prepare(m)
			else:
				m.state = "walk" if not boss and distance > float(stats[4]) * 0.70 else "idle"
		else:
			m.state = "idle"
		if not boss:
			_move(m, to_player, dt)


func _prepare(m: Dictionary) -> void:
	m.state = "charge"
	m.target = dive.actor
	m.duration = STATS[m.kind][6]
	if m.kind == "boss":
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


func _strike(m: Dictionary) -> void:
	m.state = "strike"
	m.timer = 0.26
	var stats: Array = STATS[m.kind]
	var hit := false
	var danger := Color("ff6754")
	match m.pattern:
		"laser":
			var nearest := Geometry2D.get_closest_point_to_segment(dive.actor, m.p, m.target)
			hit = nearest.distance_to(dive.actor) <= 11.0
			dive.view.beam(m.p, m.target, danger, 5.0 if m.kind == "boss" else 2.0, 0.28)
			dive.view.burst(m.target, danger, 10, 54)
			Sound.fx("blast")
		"quake":
			for offset in QUAKES:
				var floor_pos := Vector2(m.target.x + offset, m.p.y + BOSS_HALF_HEIGHT - 1)
				dive.view.burst(floor_pos, danger, 16, 83)
				dive.view.beam(floor_pos, floor_pos + Vector2.UP * 50, danger, 13, 0.28)
				if absf(floor_pos.x - dive.actor.x) <= 12.0 and dive.actor.y >= floor_pos.y - 57.0:
					hit = true
			dive.view.quake(2.8)
			Sound.fx("blast")
		_:
			hit = dive.actor.distance_to(m.p) <= float(stats[4])
			dive.view.ring(m.p, danger, stats[4], 0.18)
	if hit and _visible(m.p, dive.actor):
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
	var speed: float = STATS[m.kind][3] if m.state == "walk" else 0.0
	var horizontal: float = to_player.normalized().x if m.kind == "bat" else float(m.facing)
	m.vel.x = move_toward(m.vel.x, horizontal * speed, 340.0 * dt)
	if m.kind == "bat":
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
