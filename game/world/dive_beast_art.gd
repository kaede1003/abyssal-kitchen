extends RefCounted
## Wildlife poses and reactions in the same art pixels as the expedition.

const Cast = preload("res://game/art/cast.gd")
const MOLE = preload("res://game/world/dive_mole.png")
const COLD := Color("84f5ff")
const HOT := Color("ffae47")
const RED := Color("ff6551")
const INK := Color("11162c")
const CREAM := Color("fff5ce")


static func _pixel(c: CanvasItem, p: Vector2, color: Color, w := 1.0, h := 1.0) -> void:
	c.draw_rect(Rect2(p.round(), Vector2(w, h)), color)


static func _mole(c: CanvasItem, feet: Vector2, t: float, m: Dictionary, action: String) -> void:
	var moving: bool = action in ["walk", "burrow"]
	var mining: bool = m.state == "dig"
	var facing := int(m.facing)
	var scale := 1.66 if m.elite else 1.0
	var sz: float = float(Cast.Beasts.SPECIES_SIZE["mole"]) * scale
	var yoff: float = float(Cast.Beasts.SPECIES_YOFF["mole"])
	var frame := 0
	if action == "hurt":
		frame = 4
	elif action == "strike" or mining:
		frame = 3 if (not mining or posmod(floori(t * 12.0), 2) == 0) else 2
	elif action == "windup":
		frame = 2
	elif moving:
		frame = posmod(floori(t * 8.5), 2)
	else:
		frame = 0 if fposmod(t * 1.4, 2.0) < 1.35 else 1
	var tilt := clampf((m.target.y - m.p.y) * 0.018, -0.28, 0.28) if mining else 0.0
	var dx := (1.6 * sin(t * 28.0) if mining else (2.2 if action == "strike" else (-1.8 if action == "hurt" else 0.0))) * scale
	var pigment := Color(2.3, 2.1, 2.1, 1.0) if action == "hurt" else Color.WHITE
	c.draw_set_transform(feet + Vector2(dx * facing, 0.0), tilt * facing, Vector2(facing, 1.0))
	c.draw_texture_rect_region(Cast.Beasts.V23_MOLE_STRIP, Rect2(-sz * 0.5, -sz * yoff, sz, sz), Rect2(float(frame) * 280.0, 0.0, 280.0, 280.0), pigment)
	# Spinning auger glint sparks when actively drilling rock!
	if mining or action == "strike":
		for i in 3:
			var sp := fposmod(t * 7.5 + float(i) * 0.33, 1.0)
			var gx := sz * (0.28 + sp * 0.16)
			var gy := -sz * (0.30 + sin(sp * TAU + float(i)) * 0.12)
			c.draw_circle(Vector2(gx, gy), (1.3 - sp * 0.7) * scale, Color(CREAM, 0.92 * (1.0 - sp)))
	# Directional ear-crystal echo ring when drill vibration is heard
	if m.echo > 0.0:
		var ear := Vector2(-sz * 0.18, -sz * 0.62)
		var pulse := fposmod(t * 1.9, 1.0)
		c.draw_circle(ear, (3.2 + sin(t * 11.0)) * scale, Color("ff9c3b56"))
		c.draw_arc(ear, (3.0 + 7.5 * pulse) * scale, -2.3, -0.52, 8, Color(HOT, 1.0 - pulse), 1.4 * scale)
		c.draw_line(ear + Vector2(-2.0, 0.0) * scale, ear + Vector2(2.0, 0.0) * scale, Color("ffe9a7"), 1.2 * scale)
		c.draw_line(ear + Vector2(0.0, -2.4) * scale, ear + Vector2(0.0, 2.4) * scale, CREAM, 1.2 * scale)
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
