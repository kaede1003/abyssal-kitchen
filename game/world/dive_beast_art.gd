extends RefCounted
## Terrain-specific tells in the same art pixels as the expedition renderer.
## Color, motion and the marked contact face remain visible with hints off.

const Cast = preload("res://game/art/cast.gd")
const MOLE = preload("res://game/world/dive_mole.png")
const COLD := Color("84f5ff")
const HOT := Color("ffae47")
const RED := Color("ff6551")
const INK := Color("11162c")
const CREAM := Color("fff5ce")


static func _pixel(c: CanvasItem, p: Vector2, color: Color, w := 1.0, h := 1.0) -> void:
	c.draw_rect(Rect2(p.round(), Vector2(w, h)), color)


static func mark(c: CanvasItem, center: Vector2, progress: float, tint: Color) -> void:
	var lip := center.round() - Vector2(10, 10)
	var color := tint.lerp(CREAM, 0.45 * progress)
	c.draw_rect(Rect2(lip, Vector2(20, 20)), Color(tint, 0.07 + 0.21 * progress))
	for i in [-1, 1]:
		for j in [-1, 1]:
			var corner := center.round() + Vector2(i, j) * 9.0
			c.draw_line(corner, corner - Vector2(i * 5, 0), INK, 2)
			c.draw_line(corner, corner - Vector2(0, j * 5), INK, 2)
			c.draw_line(corner, corner - Vector2(i * 5, 0), color, 1)
			c.draw_line(corner, corner - Vector2(0, j * 5), color, 1)
	var crack := PackedVector2Array([lip + Vector2(13, 1), lip + Vector2(6, 8), lip + Vector2(12, 10),
		lip + Vector2(6, 17)])
	c.draw_polyline(crack, INK, 2)
	for i in 3:
		var u := clampf(progress * 3.0 - i, 0.0, 1.0)
		if u > 0:
			c.draw_line(crack[i], crack[i].lerp(crack[i + 1], u), color, 1)


static func _mole(c: CanvasItem, feet: Vector2, t: float, m: Dictionary, action: String) -> void:
	var moving: bool = action in ["walk", "burrow"]
	var mining: bool = m.state == "dig"
	var stride := sin(t * (17 if moving else 5))
	var stroke := sin(t * 39) if mining else 0.0
	var lift := -1.45 * absf(stride) if moving else 0.35 * stride
	var forward := 1.8 * stroke if mining else (1.9 if action == "strike" else -0.4)
	var tilt := 0.055 * stride + 0.083 * stroke
	if action == "windup":
		tilt = -0.18
		forward = -1.6
	if mining:
		tilt += clampf((m.target.y - m.p.y) * 0.024, -0.41, 0.41)
	var facing := int(m.facing)
	var scale := 0.40 if m.elite else 0.246
	var breath := 0.024 * sin(t * (7.0 if moving else 3.8))
	var stretch := Vector2(1.0 + breath, 1.0 - breath)
	if action == "windup":
		stretch = Vector2(1.08, 0.92)
	elif action == "strike":
		stretch = Vector2(0.94, 1.06)
	c.draw_set_transform(feet + Vector2(forward * facing, lift), tilt * facing, Vector2(-facing * stretch.x, stretch.y) * scale)
	var pigment := Color("ff9695") if action == "hurt" else Color.WHITE
	for side in [-1, 1]:
		var foot := Vector2(side * 17 + stride * side * 9, -9 - maxf(0.0, cos(t * 17.0) * side) * 6).round()
		c.draw_line(Vector2(side * 15, -24), foot, INK, 11)
		c.draw_line(Vector2(side * 15, -24), foot, Color("8a5a35"), 7)
		c.draw_line(Vector2(side * 14, -24), foot + Vector2(-1, -1), Color("bd8449"), 3)
		c.draw_rect(Rect2(foot - Vector2(8, 5), Vector2(16, 10)), INK)
		c.draw_rect(Rect2(foot - Vector2(6, 3), Vector2(12, 6)), Color("a47140"))
		c.draw_rect(Rect2(foot - Vector2(6, 3), Vector2(9, 3)), Color("d9a35b"))
	c.draw_texture(MOLE, Vector2(-58, -96), pigment)
	# Two opposite-phase highlights travel down the brass augers.
	for i in 2:
		var root := Vector2(-29, -30) if i == 0 else Vector2(15, -27)
		var tip := Vector2(-48, -9) if i == 0 else Vector2(1, -3)
		var spin := t * (6.0 if mining else 1.2) + 0.5 * i
		for j in 2:
			var f := fposmod(spin + 0.5 * j, 1.0)
			var center := root.lerp(tip, f)
			var edge := Vector2(6.0, 3.0 + sin(spin * TAU) * 2.4) * (1.0 - f * 0.66)
			c.draw_line(center - edge, center + edge, Color(CREAM, 0.85 if mining else 0.55), 2.2)
	# The ear-crystal lights up as soon as the drill is heard, before a tile
	# is targeted. Its wave is directional and never used as a control prompt.
	if m.echo > 0.0:
		var ear := Vector2(52, -69)
		var pulse := fposmod(t * 1.9, 1.0)
		c.draw_circle(ear, 9.0 + 3.0 * sin(t * 11), Color("ff9c3b56"))
		c.draw_arc(ear, 8.0 + 20.0 * pulse, -2.3, -0.52, 8, Color(HOT, 1.0 - pulse), 3.3)
		c.draw_line(ear + Vector2(-5, 0), ear + Vector2(5, 0), Color("ffe9a7"), 2.8)
		c.draw_line(ear + Vector2(0, -6), ear + Vector2(0, 6), CREAM, 2.8)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _water(c: CanvasItem, feet: Vector2, t: float, fleeing: bool) -> void:
	for i in 5:
		var f := fposmod(t * 1.9 + i * 0.2, 1.0)
		var side := -1 if i % 2 else 1
		var dx := side * (5.0 + f * 6.0)
		var dy := -4 - 4 * (1 - f) * f * 10 if fleeing else -12 + f * 13
		var at := feet + Vector2(dx, dy)
		_pixel(c, at, COLD, 1, 2)
		_pixel(c, at + Vector2.UP, Color.WHITE)
	if not fleeing:
		c.draw_arc(feet + Vector2(0, -2), 5.5, 0.17, PI - 0.17, 9, COLD, 1)


static func _heat(c: CanvasItem, feet: Vector2, t: float, m: Dictionary) -> void:
	if m.cracked:
		for side in [-1.0, 1.0]:
			var path := PackedVector2Array([feet + Vector2(side * 5, -14), feet + Vector2(side * 3, -10),
				feet + Vector2(side * 6, -9), feet + Vector2(side * 4, -4)])
			c.draw_polyline(path, INK, 2.0)
			c.draw_polyline(path, COLD, 0.9)
		_pixel(c, feet + Vector2(-1, -10), COLD, 2, 3)
		_pixel(c, feet + Vector2(0, -10), Color.WHITE)
	elif m.heat > 0.18:
		for i in 3:
			var f := fposmod(t * 1.4 + i * 0.33, 1.0)
			_pixel(c, feet + Vector2(-8 + i * 7 + 2 * sin(t * 4 + i), -9 - f * 11),
				Color(HOT, m.heat * (1 - f)), 1, 2)


static func paint(squad, c: CanvasItem, feet: Vector2, t: float, m: Dictionary, action: String) -> void:
	var d = squad.dive
	if m.has("hunt"):
		preload("res://game/world/deep_hunt_art.gd").paint(d,m,c,feet-Vector2(0,7),t)
		return
	if m.kind == "mole":
		if m.state == "dig":
			var point: Vector2 = d.center_of(d.tile_at(m.target)) - d.view.cam
			mark(c, point, 1.0 - m.timer / m.duration, HOT)
		_mole(c, feet, t, m, action)
	else:
		var time := t + fposmod(m.home.x, 1.37)
		var pose := "walk" if action in ["warm", "flee"] else action
		if m.state == "soaked":
			# Keep the folded wings grounded despite the normal flight bob.
			feet.y += 1.0 - roundf(sin(t * 7.0 + m.home.x) * 2.0)
			time = sin(t * 7.0) * 0.012
			pose = "strike"
		Cast.beast(c, feet, time, m.kind, int(m.facing), pose, 1.66 if m.elite else 1.0)
		if m.kind == "golem":
			_heat(c, feet, t, m)
		if m.exposed > 0.0 and m.kind in ["crab", "bat"]:
			_water(c, feet, t, m.kind == "crab")
	if m.elite or m.has("pack_id") or m.has("link_cool"):
		preload("res://game/world/district_hunters.gd").adorn(c,feet,t,m)
	if m.stun > 0:
		for i in 3:
			var phi := t * 6 + i * TAU / 3
			_pixel(c, feet + Vector2(6 * cos(phi), -26 + 2 * sin(phi)), HOT, 2, 2)
