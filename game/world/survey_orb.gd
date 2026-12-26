extends RefCounted
## The survey orb is a light on the tether layer, behind the pilot and
## beneath the exploration mask. Its position never changes fog discovery.
const Outfit := preload("res://game/core/outfit.gd")
const TEX_BODY := "res://game/art/v38/props/lantern_drone_body.png"
const TEX_LENS := "res://game/art/v38/props/lantern_drone_lens.png"
const TEX_THRUSTER := "res://game/art/v38/props/lantern_drone_thruster.png"
const TEX_GLOW := "res://game/art/v23/vfx/soft_glow.png"
const SHELL := Color("10182d")
const BRASS := Color("d27b36")
const GOLD := Color("ffca65")
const AQUA := Color("5ae8de")
const RIM := Color("e5ffed")
const RADIUS := Vector2(4.0, 4.0)
static var _tex_cache: Dictionary = {}
var active := false
var position := Vector2.ZERO
var axis := Vector2.RIGHT
var rank := 0
var clock := 0.0
var light := preload("res://game/world/survey_light.gd").new()


static func _tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var loaded: Texture2D = null
	if ResourceLoader.exists(path, "Texture2D") and (OS.has_feature("standalone") or FileAccess.file_exists(path + ".import")):
		var res = load(path)
		if res is Texture2D:
			loaded = res
	if loaded == null:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				loaded = ImageTexture.create_from_image(img)
	_tex_cache[path] = loaded
	return loaded


static func fits(d, p: Vector2) -> bool:
	var lo: Vector2i = d.tile_at(p - RADIUS)
	var hi: Vector2i = d.tile_at(p + RADIUS)
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			if d.cave.solid(x, y):
				return false
	return d.rope.clear(d.actor, p, Vector2.ONE * 1.5)


func advance(d, dt: float) -> void:
	if not "field_kit" in d or not d.field_kit or d.field_kit.lamp <= 0 or d.depth <= 0 or d.recovering or not d.combat_tuning.is_empty():
		active = false
		return
	var moving: bool = Game.settings.get("motion", true)
	clock = d.elapsed if moving else 0.0
	rank = clampi(int(d.field_kit.lamp), 0, 3)
	var side := 1.0 if d.facing >= 0 else -1.0
	if d._cursor_valid:
		var delta: float = d.pointer().x - d.actor.x
		if absf(delta) > 2.0:
			side = signf(delta)
	# Smooth only the carrier. The lens pivots in the actual cursor
	# direction on this same frame, even while crossing shoulders.
	var bob := 1.2 * sin(3.7 * clock) + 0.38 * sin(7.4 * clock)
	var target := Vector2(-side * 16.0, -15.0 + bob)
	var track: bool = active and moving and position.distance_squared_to(d.actor) < 45.0 * 45.0
	if track:
		target -= Vector2(d.vel * 0.043).limit_length(4.4)
		var offset: Vector2 = (position - d.actor).lerp(target, 1.0 - exp(-dt * 11.0))
		offset.y = minf(offset.y, -14.0 - 8.0 * (1.0 - smoothstep(0.0, 15.0, absf(offset.x))) + bob)
		target = offset.limit_length(25.0)
	# Move to an open side of a low passage. In a single-cell pocket
	# the orb docks behind the backpack, never inside the rock.
	var picked := false
	var low := Vector2(target.x, lerpf(0.5, -6.25, smoothstep(8.0, 15.0, absf(target.x))))
	for shift: Vector2 in [target, low, Vector2(target.x, 0.6), Vector2(0.0, -21.0), Vector2(side * 16.0, -15.0), Vector2(side * 16.0, -4.0), Vector2(-side * 5.0, 0.0), Vector2.ZERO]:
		var point: Vector2 = d.actor + shift
		if fits(d, point):
			position = point
			picked = true
			break
	active = picked
	if active:
		aim_at(d)


func reach() -> float:
	return float(Outfit.LAMP_BEAM[clampi(rank, 0, 3)])


func cone_spread() -> float:
	return float(Outfit.LAMP_CONE[clampi(rank, 0, 3)])


func aim_at(d) -> void:
	# The recorded cursor uses the same logical pixels and camera as
	# pointer(). A keyboard or older tape without a mouse keeps tool aim.
	var look: Vector2 = d.aim.normalized()
	var side := 1.0 if d.facing >= 0 else -1.0
	if look.is_zero_approx() or (d.drill_cell == d.NONE and d.strike_cooldown <= 0.0 and look.x * side <= 0.01):
		look = Vector2(side, -0.035).normalized()
	var target: Vector2 = d.pointer() if d._cursor_valid else d.actor + look * maxf(64.0, reach())
	axis = position.direction_to(target)
	if axis.is_zero_approx():
		axis = look


func ray_tip(d, ray: Vector2) -> Vector2:
	# Boundary traversal matches the fragment pass, including the two
	# neighbouring cells at a sealed diagonal. Never step over a sliver.
	if ray.is_zero_approx():
		return position
	var dir := ray.normalized()
	var cell: Vector2i = d.tile_at(position)
	var step := Vector2i(1 if dir.x >= 0.0 else -1, 1 if dir.y >= 0.0 else -1)
	var gap := Vector2(20.0 / maxf(absf(dir.x), 0.000001), 20.0 / maxf(absf(dir.y), 0.000001))
	var start := position - Vector2(cell * 20)
	var edge := Vector2(start.x if step.x < 0 else 20.0 - start.x, start.y if step.y < 0 else 20.0 - start.y) * gap / 20.0
	var max_reach := reach()
	for j in 28:
		var next := minf(edge.x, edge.y)
		if next >= max_reach:
			break
		if absf(edge.x - edge.y) < 0.0001:
			if d.cave.solid(cell.x + step.x, cell.y) and d.cave.solid(cell.x, cell.y + step.y):
				return position + dir * next
			cell += step
			edge += gap
		elif edge.x < edge.y:
			cell.x += step.x
			edge.x += gap.x
		else:
			cell.y += step.y
			edge.y += gap.y
		if d.cave.solid(cell.x, cell.y):
			return position + dir * next
	return position + dir * max_reach


func draw(c: CanvasItem, _d, cam: Vector2) -> void:
	if not active:
		return
	var p := position - cam
	if not Rect2(-110, -110, 700, 490).has_point(p):
		return
	var glow_tex := _tex(TEX_GLOW)
	var pulse := 0.5 + 0.5 * sin(clock * 6.4)
	var aura_r := 11.0 + float(rank) * 3.5 + pulse * 1.4
	if glow_tex != null:
		c.draw_texture_rect(glow_tex, Rect2(p - Vector2(aura_r, aura_r), Vector2(aura_r * 2.0, aura_r * 2.0)), false,
			Color(GOLD, 0.24 + 0.07 * float(rank) + 0.04 * pulse))
	var body_tex := _tex(TEX_BODY)
	if body_tex != null:
		var lens_tex := _tex(TEX_LENS)
		var thruster_tex := _tex(TEX_THRUSTER)
		var side := 1.0 if axis.x >= 0.0 else -1.0
		var tilt := clampf(axis.y * 0.16, -0.22, 0.22) * side
		var body_h := 13.5 + float(rank - 1) * 0.9
		var body_w := body_h * float(body_tex.get_width()) / maxf(1.0, float(body_tex.get_height()))
		if thruster_tex != null:
			var th_scale := 0.86 + 0.20 * sin(clock * 14.0)
			var th_h := body_h * 0.60 * th_scale
			var th_w := th_h * float(thruster_tex.get_width()) / maxf(1.0, float(thruster_tex.get_height()))
			var nozzle := Vector2(-side * body_w * 0.11, body_h * 0.34).rotated(tilt)
			c.draw_set_transform(p + nozzle, tilt + side * 0.28, Vector2(side, 1.0))
			c.draw_texture_rect(thruster_tex, Rect2(-th_w * 0.5, -th_h * 0.10, th_w, th_h), false, Color(1.0, 1.0, 1.0, 0.88 + 0.10 * pulse))
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
		c.draw_set_transform(p, tilt, Vector2(side, 1.0))
		c.draw_texture_rect(body_tex, Rect2(-body_w * 0.5, -body_h * 0.5, body_w, body_h), false)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		if lens_tex != null:
			var lens_h := body_h * 0.46
			var lens_w := lens_h * float(lens_tex.get_width()) / maxf(1.0, float(lens_tex.get_height()))
			var socket := Vector2(side * body_w * 0.23, body_h * 0.01).rotated(tilt)
			var lens_pos := p + socket + axis * 0.9
			var lens_rot := axis.angle() if side > 0.0 else (axis * Vector2(-1.0, 1.0)).angle()
			c.draw_set_transform(lens_pos, lens_rot * side, Vector2(-side, 1.0))
			c.draw_texture_rect(lens_tex, Rect2(-lens_w * 0.5, -lens_h * 0.5, lens_w, lens_h), false)
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
		if glow_tex != null:
			var tip_pos := p + Vector2(side * body_w * 0.28, 0.0).rotated(tilt) + axis * 2.2
			var flare_r := 5.4 + float(rank) * 1.4
			c.draw_texture_rect(glow_tex, Rect2(tip_pos - Vector2(flare_r, flare_r), Vector2(flare_r * 2.0, flare_r * 2.0)), false,
				Color(Color("fff0b8"), 0.52 + 0.10 * pulse))
		return
	# Fallback minimal brass gimbal if v38 layered drone PNGs are not yet present.
	c.draw_set_transform((p * 3.0).round() / 3.0, 0.0, Vector2.ONE / 3.0)
	var side := 1.0 if axis.x >= 0.0 else -1.0
	var shift := Vector2(side, 0.0)
	var lens := (axis * 4.0).round()
	var fin := Vector2(-side * 10.0, -2.0)
	for i in [-1.0, 1.0]:
		var vent := fin + Vector2(0.0, i * 4.0)
		c.draw_line(vent + shift * 3.0, vent - shift * 3.0 + Vector2.UP * 2.0, SHELL, 4.0)
		c.draw_line(vent + shift * 2.0, vent - shift * 2.0 + Vector2.UP * 2.0, GOLD, 1.5)
	var fuel := sin(clock * 11.0) * 1.7
	c.draw_rect(Rect2(-4, 8, 8, 5), SHELL)
	c.draw_rect(Rect2(-3, 10, 6, 2), Color("59878f"))
	c.draw_rect(Rect2(-2, 12, 4, 1), RIM)
	c.draw_line(Vector2(0, 13), Vector2(0, 16 + fuel), Color(AQUA, 0.82), 2.0)
	c.draw_circle(Vector2.ZERO, 11.0, SHELL)
	c.draw_circle(Vector2.ZERO, 9.6, Color("955030"))
	c.draw_circle(Vector2(0, -1), 8.9, BRASS)
	c.draw_arc(Vector2.ZERO, 8.75, -2.74, -0.44, 14, GOLD, 2.6)
	c.draw_arc(Vector2.ZERO, 9.0, -2.56, -1.85, 6, Color("fff0b1"), 1.45)
	c.draw_arc(Vector2.ZERO, 8.6, 0.58, 2.54, 12, Color("573743"), 2.3)
	c.draw_circle(lens, 7.6, SHELL)
	c.draw_circle(lens, 6.35, Color("618192"))
	c.draw_circle(lens, 5.3, Color("092338"))
	c.draw_circle(lens + axis, 3.9, Color("107478"))
	c.draw_circle(lens + axis, 2.7, AQUA)
	c.draw_circle(lens + axis + Vector2(-0.5, -1.0), 1.45, RIM)
	c.draw_line(lens + Vector2(-3, -3), lens + Vector2(-1, -4), RIM, 1.0)
	c.draw_rect(Rect2(-shift * 7.0 + Vector2(-1, -1), Vector2(2, 2)), Color("ffdf96"))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

