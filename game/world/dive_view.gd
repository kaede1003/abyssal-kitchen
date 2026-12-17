extends Node2D
## Renders the 480 × 270 pixel-art stage. Text and actionable controls live
## on the unscaled HUD instead, so Chinese characters stay sharp.

const Cast = preload("res://game/art/cast.gd")
const Vista = preload("res://game/art/vista.gd")
const INK := Color("101728")
const AMBER := Color("ffc363")
const MINT := Color("6ee6c2")
const RED := Color("ff7160")
const CREAM := Color("fff1d5")
const SCREEN := Rect2(-36, -35, 552, 355)
var dive
var cam := Vector2.ZERO
var _focus := Vector2.ZERO
var _shake := 0.0
var _effects: Array = []
var _pieces: Array = []
var _rng := RandomNumberGenerator.new()


func setup(screen) -> void:
	dive = screen
	_rng.seed = int(Game.s.seed_id)
	_focus = _target()
	cam = _focus.round()


func _target() -> Vector2:
	var point: Vector2 = dive.actor - Vector2(240, 124)
	point.x += clampf(dive.vel.x * 0.21, -22, 22)
	point.y += clampf(dive.vel.y * 0.085, -12, 14)
	if dive.fauna.boss_active:
		var arena: Vector2 = dive.center_of(dive.cave.vault)
		point = Vector2(arena.x - 240, arena.y - 197)
	# Keep the entire tool and helmet inside the frame at the bedrock edge.
	var left: float = -(dive.cave.HALF_WIDTH + 1) * dive.TILE
	var right: float = (dive.cave.HALF_WIDTH + 2) * dive.TILE - 480
	point.x = clampf(point.x, left, right)
	return point


func tick(dt: float) -> void:
	_focus = _focus.lerp(_target(), 1.0 - exp(-dt * (24.0 if dive.recovering else 10.0)))
	var offset := Vector2(_rng.randf_range(-_shake, _shake), _rng.randf_range(-_shake, _shake))
	cam = (_focus + offset).round()
	_shake = maxf(0.0, _shake - dt * 12.5)
	for i in range(_pieces.size() - 1, -1, -1):
		var bit: Dictionary = _pieces[i]
		bit.life -= dt
		if bit.life <= 0.0:
			_pieces.remove_at(i)
		else:
			bit.v.y += dt * bit.g
			bit.p += bit.v * dt
	for i in range(_effects.size() - 1, -1, -1):
		var e: Dictionary = _effects[i]
		e.age += dt
		if e.age >= e.ttl:
			_effects.remove_at(i)
	queue_redraw()


func quake(power: float) -> void:
	if not Game.settings.get("motion", true):
		return
	_shake = maxf(_shake, power)


func burst(p: Vector2, color: Color, count: int, force: float) -> void:
	for i in count:
		var angle := _rng.randf_range(-PI - 0.35, 0.35)
		var v := Vector2.from_angle(angle) * force * _rng.randf_range(0.38, 1.3)
		var tint := color.lerp(CREAM, _rng.randf() * 0.45).darkened(_rng.randf() * 0.18)
		_pieces.append({"p": p, "life": _rng.randf_range(0.18, 0.48), "v": v,
			"size": _rng.randi_range(1, 3), "tint": tint, "g": 151.0})


func bubbles(p: Vector2, fluid: String) -> void:
	var tint := Color("88ebff")
	if fluid == "swamp":
		tint = Color("cef087")
	elif fluid == "lava":
		tint = Color("ffba5e")
	_pieces.append({"p": p + Vector2(_rng.randf_range(-9, 9), 0), "life": 0.7,
		"v": Vector2(_rng.randf_range(-9, 9), -16), "size": 2, "tint": tint, "g": -28.0})


func beam(p: Vector2, tip: Vector2, color: Color, width: float, life: float) -> void:
	_effects.append({"kind": "beam", "a": p, "b": tip, "color": color,
		"size": width, "ttl": life, "age": 0.0})


func ring(p: Vector2, color: Color, radius: float, life: float) -> void:
	_effects.append({"kind": "ring", "a": p, "color": color, "size": radius, "ttl": life, "age": 0.0})


func slash(p: Vector2, direction: Vector2, radius: float) -> void:
	_effects.append({"kind": "slash", "a": p, "phi": direction.angle(), "color": Color("ffbd6a"),
		"size": radius, "ttl": 0.20, "age": 0.0})


func _draw() -> void:
	var t: float = dive.elapsed
	var feet: Vector2 = dive.actor + dive.FOOT
	dive.cave.render(self, cam, feet, t)
	var rig: Vector2 = (dive.rope.anchor + dive.FOOT - cam).round()
	if rig.y > -1 and rig.y < 372:
		_surface(rig, t)
	_tether(t)
	for cache in dive.caches:
		var p: Vector2 = dive.cache_pos(cache) - cam
		if SCREEN.has_point(p):
			_cache(p, t, cache)
	for m in dive.fauna.mobs:
		var p: Vector2 = (m.p - cam).round()
		if SCREEN.has_point(p):
			_beast(p, t, m)
	_diver((feet - cam).round(), t)
	dive.cave.foreground(self, cam, feet, t)
	_combat_fx()
	if dive.hover_cell != dive.NONE and not dive.recovering:
		_reticle(dive.hover_cell, t)


func _box(origin: Vector2, x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2(origin + Vector2(x, y), Vector2(w, h)), color)


func _surface(p: Vector2, t: float) -> void:
	Vista.lander(self, p + Vector2(122, 0), t, 1, Game.s.shop.hangar, Game.s.shop.stove,
		0.75, 0.0, false, Game.s.biome, 3 + int(Game.s.shop.seats))
	# A riveted portable gantry, bolted just outside the vertical shaft.
	var iron := Color("364260")
	var steel := Color("7287a5")
	var glint := Color("c2e2e9")
	var rust := Color("ba4d39")
	_box(p, -44, -5, 34, 5, INK)
	_box(p, -43, -4, 32, 2, steel)
	_box(p, -42, -4, 29, 1, glint)
	_box(p, -38, -11, 22, 6, INK)
	_box(p, -37, -10, 20, 4, rust)
	_box(p, -36, -10, 11, 1, AMBER)
	for i in 4:
		var x := i * 5 - 34
		draw_line(p + Vector2(x, -10), p + Vector2(x - 2, -6), INK, 2)
		draw_line(p + Vector2(x + 2, -10), p + Vector2(x, -6), AMBER, 1.5)
	_box(p, -33, -47, 10, 38, INK)
	_box(p, -32, -46, 8, 36, iron)
	_box(p, -31, -46, 2, 36, steel)
	_box(p, -31, -46, 1, 35, glint)
	for i in 4:
		_box(p, -32, -17 - i * 7, 8, 2, steel)
		_box(p, -29, -16 - i * 7, 4, 1, iron)
		draw_line(p + Vector2(-30, -18 - i * 7), p + Vector2(-25, -22 - i * 7), steel, 1.0)
	draw_line(p + Vector2(-26, -25), p + Vector2(-6, -44), INK, 6)
	draw_line(p + Vector2(-26, -25), p + Vector2(-6, -44), steel, 3)
	draw_line(p + Vector2(-24, -25), p + Vector2(-4, -44), iron, 1)
	_box(p, -35, -49, 41, 8, INK)
	_box(p, -34, -48, 39, 6, rust)
	_box(p, -34, -48, 39, 2, AMBER)
	draw_line(p + Vector2(-33, -48), p + Vector2(5, -48), CREAM, 0.75)
	for i in 6:
		_box(p, -31 + i * 5, -45, 2, 2, iron)
		_box(p, -31 + i * 5, -45, 1, 1, glint)
	_box(p, -4, -44, 9, 8, INK)
	_box(p, -3, -44, 7, 7, steel)
	_box(p, -2, -43, 5, 5, iron)
	_box(p, -1, -42, 3, 3, AMBER)
	var lead := PackedVector2Array([p + Vector2(-25, -23), p + Vector2(-6, -46),
		p + Vector2(1, -46), p + Vector2(4, -43), p + Vector2(4, -39)])
	draw_polyline(lead, INK, 2.5)
	draw_polyline(lead, AMBER, 1.0)
	_box(p, -32, -52, 6, 3, INK)
	_box(p, -31, -54, 4, 4, RED if sin(t * 4.2) < 0.0 else AMBER)
	_box(p, -30, -53, 2, 2, CREAM)
	draw_circle(p + Vector2(-29, -52), 5, Color(AMBER, 0.14 + 0.09 * sin(t * 4.2)))
	_box(p, -37, -28, 18, 16, INK)
	_box(p, -36, -27, 16, 14, steel)
	_box(p, -34, -28, 12, 16, iron)
	_box(p, -34, -26, 12, 12, INK)
	_box(p, -32, -24, 8, 8, rust)
	var phase: float = dive.rope.length * 0.083
	var axle := p + Vector2(-28, -20)
	draw_circle(axle, 6.6, INK)
	draw_circle(axle, 5.6, rust)
	draw_arc(axle, 5.5, -PI, -0.3, 10, Color("ffad69"), 0.75)
	for i in 6:
		var arm := Vector2.from_angle(i * PI / 3.0 + phase)
		draw_line(axle + arm, axle + arm * 4.1, iron, 1.5)
	for i in 4:
		var bolt := axle + Vector2(-6.8 if i < 2 else 6.8, -6.2 if i % 2 else 6.2)
		draw_rect(Rect2(bolt, Vector2.ONE), glint)
	draw_circle(axle, 2.9, INK)
	draw_circle(axle, 2.1, steel)
	draw_circle(axle + Vector2(-0.5, -0.5), 1.1, glint)
	_box(p, 14, -10, 11, 10, INK)
	_box(p, 15, -9, 9, 8, iron)
	_box(p, 15, -9, 9, 1, glint)
	_box(p, 17, -7, 5, 3, MINT)
	_box(p, 17, -3, 2, 1, AMBER)
	_box(p, 20, -3, 1, 1, RED)
	draw_line(p + Vector2(18, -5.5), p + Vector2(21, -5.5), Color("227b82"), 0.6)


func _tether(t: float) -> void:
	var points := PackedVector2Array()
	points.append((dive.rope.anchor - cam + Vector2(0, -30)).round())
	for bend in dive.rope.bends:
		if bend != dive.rope.anchor or dive.rope.length > 20.0:
			points.append((bend - cam).round())
	var guides := points.size()
	var mount: Vector2 = (dive.actor - cam + Vector2(-dive.facing * 7, -2)).round()
	if points[-1].y < mount.y - 12:
		points.append(mount + Vector2(-dive.facing, -10))
	points.append(mount)
	var taut: bool = dive.rope.length > dive.rope.max_length - 2.0
	var color := RED if taut else (MINT if dive.suspended else AMBER)
	draw_polyline(points, Color("161832e6"), 3.0)
	draw_polyline(points, color, 1.0)
	var step := fposmod((-32.0 if dive.climbing else 7.0) * t, 12.0)
	for i in range(1, points.size()):
		var delta := points[i] - points[i - 1]
		var span := delta.length()
		while step < span:
			var a := points[i - 1] + delta.normalized() * step
			if SCREEN.has_point(a):
				_box(a.round(), -1, -1, 2, 2, Color("faefbb") if not taut else Color("ffab94"))
			step += 12.0
		step -= span
		if i < guides and i > 1:
			_box(points[i], -2, -2, 4, 4, INK)
			_box(points[i], -1, -1, 2, 2, color)
	if dive.suspended:
		_box(mount, -3, -11, 6, 5, INK)
		_box(mount, -2, -10, 4, 3, MINT)
		_box(mount, -1, -10, 2, 1, CREAM)


func _diver(p: Vector2, t: float) -> void:
	var action := "idle"
	var gear := "drill"
	if dive.grounded:
		_box(p, -8, -1, 16, 2, Color("0d102772"))
	if dive.invincible > 0.6:
		action = "hurt"
	elif dive.firing > 0.0:
		action = "shoot"
		gear = Game.s.weapon
	elif dive.drill_cell != dive.NONE:
		action = "dig"
	elif dive.climbing:
		action = "climb"
	elif not dive.grounded:
		action = "jump"
	elif absf(dive.vel.x) > 7:
		action = "walk"
	var pitch := atan2(dive.aim.y, absf(dive.aim.x))
	Cast.chef(self, p, t, dive.facing, action, gear, 1.0, pitch)
	if dive.invincible > 0.0 and sin(t * 37.0) > 0.0:
		_box(p, -9, -17, 2, 5, RED)
		_box(p, 8, -18, 2, 5, RED)


func _beast(p: Vector2, t: float, m: Dictionary) -> void:
	var boss: bool = m.kind == "boss"
	var feet := p + Vector2(0, dive.fauna.BOSS_HALF_HEIGHT if boss else 7)
	var action: String = m.state
	if action == "charge":
		action = "windup"
		_warning(p, t, m)
	elif m.hurt > 0:
		action = "hurt"
	if m.kind == "bat":
		feet.y += roundf(sin(t * 7.0 + m.home.x) * 2.0)
	else:
		var half := 27 if boss else 8
		_box(feet, -half, -1, half * 2, 2, Color("100e2c80"))
	Cast.beast(self, feet, t + fposmod(m.home.x, 1.37), m.kind, int(m.facing), action,
		1.5 if boss else 1.0)
	if not boss and (m.hp < m.total or m.state == "charge"):
		_box(p, -10, -16, 20, 4, INK)
		_box(p, -9, -15, maxi(1, roundi(18.0 * m.hp / m.total)), 2, RED)
	if boss and m.state == "charge":
		# Cyan ticks on a charging core communicate the pulse opening.
		for i in 4:
			var u := Vector2.from_angle(i * PI / 2 + t * 2.2)
			_box(p + (u * 33).round(), -1, -1, 3, 3, MINT)


func _warning(p: Vector2, t: float, m: Dictionary) -> void:
	var fraction: float = clampf(1.0 - m.timer / m.duration, 0.0, 1.0)
	var target: Vector2 = (m.target - cam).round()
	var alpha := 0.32 + 0.55 * fraction
	var paint := Color("ff584c")
	match m.pattern:
		"laser":
			draw_line(p, target, Color(paint, 0.12 + fraction * 0.12), 7)
			draw_dashed_line(p, target, Color(paint, alpha), 2, 5)
			draw_line(p, p.lerp(target, fraction), Color("ffe3a5"), 1)
		"quake":
			for offset in dive.fauna.QUAKES:
				var base := Vector2(target.x + offset, p.y + dive.fauna.BOSS_HALF_HEIGHT - 1)
				_box(base, -11, -52, 22, 52, Color(paint, fraction * 0.24))
				_box(base, -11, -2, 22, 2, paint)
				_box(base, -11, -3, int(22.0 * fraction), 1, CREAM)
				for i in 3:
					var y := -int(fposmod(t * 36 + i * 17, 52))
					_box(base, -2, y, 4, 2, Color(paint, alpha))
		_:
			var reach: float = dive.fauna.STATS[m.kind][4]
			draw_circle(p, reach, Color(paint, 0.12))
			draw_arc(p, reach, -PI / 2, -PI / 2 + TAU * fraction, 24, Color(paint, alpha), 1)
			_box(p, -1, -25, 2, 5, AMBER)
			_box(p, -1, -19, 2, 1, CREAM)


func _cache(p: Vector2, t: float, entry: Dictionary) -> void:
	var color := MINT
	if entry.kind == "lost":
		color = RED
	if entry.items.has("core"):
		color = AMBER
	_box(p, -8, -7, 16, 15, INK)
	_box(p, -7, -6, 14, 12, Color("394667"))
	_box(p, -6, -5, 12, 1, color)
	_box(p, -7, 5, 14, 1, color)
	Cast.item(self, p, "core" if entry.items.has("core") else "pack")
	var y := -15 + roundi(sin(t * 4.0) * 2.0)
	for i in 4:
		_box(p, i - 4, y + i, 9 - i * 2, 1, color)


func _combat_fx() -> void:
	for e in _effects:
		var u: float = e.age / e.ttl
		var tint := Color(e.color, 1.0 - u)
		var from: Vector2 = (e.a - cam).round()
		match e.kind:
			"beam":
				var tip: Vector2 = (e.b - cam).round()
				var weight := maxf(1.0, e.size * (1.0 - u))
				draw_line(from, tip, Color(tint, tint.a * 0.32), weight + 6)
				draw_line(from, tip, tint, weight + 2)
				draw_line(from, tip, Color("fff5d7", tint.a), weight)
			"ring":
				draw_arc(from, maxf(0.3, e.size * sqrt(u)), 0.0, TAU, 36, tint, 1.5)
			"slash":
				var middle: float = e.phi - 1.10 + 2.2 * u
				draw_arc(from, e.size - 4, middle - 0.88, middle + 0.79, 17, Color(tint, tint.a * 0.36), 5)
				draw_arc(from, e.size - 1, middle - 0.74, middle + 0.76, 16, tint, 2)
	for bit in _pieces:
		var p: Vector2 = (bit.p - cam).round()
		var side := maxi(1, ceili(bit.size * minf(1.0, bit.life * 7.0)))
		_box(p, 0, 0, side, side, bit.tint)
		if side >= 2:
			_box(p, 0, side - 1, side, 1, bit.tint.darkened(0.33))
			_box(p, 0, 0, 1, 1, CREAM)


func _reticle(cell: Vector2i, t: float) -> void:
	var p: Vector2 = dive.center_of(cell) - cam
	var active: bool = dive.drill_cell == cell
	var invalid: bool = dive.cave.hardness(cell.x, cell.y) < 0.0
	if dive.cave.tile(cell.x, cell.y) == "gate" and int(Game.s.clues) < 3:
		invalid = true
	var paint := RED if invalid else (AMBER if active else Color("ffead8"))
	if dive.surveying:
		paint = Color("95e7ff")
	draw_rect(Rect2(p - Vector2(10, 10), Vector2(20, 20)), Color(paint, 0.09 + 0.05 * sin(t * 8.0)))
	for dx in [-1, 1]:
		for dy in [-1, 1]:
			var a := p + Vector2(dx * 10, dy * 10)
			draw_line(a, a - Vector2(dx * 5, 0), paint, 2)
			draw_line(a, a - Vector2(0, dy * 5), paint, 2)
	if active and not invalid:
		_box(p, -11, 11, 22, 4, INK)
		_box(p, -10, 12, maxi(1, roundi(20 * dive.drill_part)), 2, AMBER)
		var u: float = dive.drill_part
		for i in range(ceili(5 * u)):
			var a := Vector2.from_angle(i * 2.4)
			draw_line(p, (p + a * 8.0 * u).round(), Color("25193099"), 1)
