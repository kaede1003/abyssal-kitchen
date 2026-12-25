extends RefCounted
## Wildlife poses and reactions in the same art pixels as the expedition.

const Cast = preload("res://game/art/cast.gd")
const MonsterLive2D = preload("res://game/art/monster_live2d.gd")
const MOLE = preload("res://game/world/dive_mole.png")
const COLD := Color("84f5ff")
const HOT := Color("ffae47")
const RED := Color("ff6551")
const INK := Color("11162c")
const CREAM := Color("fff5ce")


static func _pixel(c: CanvasItem, p: Vector2, color: Color, w := 1.0, h := 1.0) -> void:
	c.draw_rect(Rect2(p.round(), Vector2(w, h)), color)


static func _windup_u(m: Dictionary, action: String) -> float:
	if m.state == "charge" or action == "windup":
		var dur := maxf(0.01, float(m.get("duration", 0.6)))
		return clampf(1.0 - float(m.get("timer", 0.0)) / dur, 0.08, 1.0)
	return 0.0


static func _act_for(m: Dictionary, action: String, hit_u: float) -> String:
	if m.state == "charge" or action == "windup":
		return "windup"
	if action == "strike" or m.state in ["strike", "dig"]:
		return "attack"
	if hit_u > 0.01 or action == "hurt":
		return "hit"
	if action in ["walk", "burrow", "warm", "flee", "move"] or m.state in ["walk", "burrow", "warm", "flee"]:
		return "move"
	return "idle"


static func _mole(c: CanvasItem, feet: Vector2, t: float, m: Dictionary, action: String) -> void:
	var mining: bool = m.state == "dig"
	var facing := int(m.facing)
	var is_elite := bool(m.get("elite", 0))
	var tier := int(m.get("tier", 0))
	var is_rare := bool(m.has("pack_id"))
	var h := MonsterLive2D.world_height("mole", is_elite, 1.0, tier, is_rare)
	var scale := h / 34.0
	var seed := fposmod(float(m.home.x) * 0.13 + float(m.home.y) * 0.07, TAU)
	var windup := _windup_u(m, action)
	var hit_u := clampf(float(m.get("hurt", 0.0)) / 0.15, 0.0, 1.0)
	var act := _act_for(m, action, hit_u)
	var drill_feet := feet
	if mining:
		drill_feet.x += sin(t * 28.0) * 1.4 * scale * facing
	MonsterLive2D.draw_monster(c, "mole", drill_feet, h, facing, act, t, seed, windup, hit_u, Color.WHITE, is_elite)
	# Spinning auger glint sparks when actively drilling rock or striking!
	if mining or action == "strike":
		c.draw_set_transform(drill_feet, 0.0, Vector2(facing, 1.0))
		for i in 3:
			var sp := fposmod(t * 7.5 + float(i) * 0.33, 1.0)
			var gx := h * (0.36 + sp * 0.18)
			var gy := -h * (0.34 + sin(sp * TAU + float(i)) * 0.12)
			c.draw_circle(Vector2(gx, gy), (1.4 - sp * 0.7) * scale, Color(CREAM, 0.92 * (1.0 - sp)))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	# Directional ear-crystal echo ring when drill vibration is heard
	if m.echo > 0.0:
		c.draw_set_transform(drill_feet, 0.0, Vector2(facing, 1.0))
		var ear := Vector2(-h * 0.16, -h * 0.72)
		var pulse := fposmod(t * 1.9, 1.0)
		c.draw_circle(ear, (3.2 + sin(t * 11.0)) * scale, Color("ff9c3b56"))
		c.draw_arc(ear, (3.0 + 7.5 * pulse) * scale, -2.3, -0.52, 8, Color(HOT, 1.0 - pulse), 1.4 * scale)
		c.draw_line(ear + Vector2(-2.0, 0.0) * scale, ear + Vector2(2.0, 0.0) * scale, Color("ffe9a7"), 1.2 * scale)
		c.draw_line(ear + Vector2(0.0, -2.4) * scale, ear + Vector2(0.0, 2.4) * scale, CREAM, 1.2 * scale)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _water(c: CanvasItem, feet: Vector2, t: float, fleeing: bool, scale := 1.0) -> void:
	for i in 5:
		var f := fposmod(t * 1.9 + i * 0.2, 1.0)
		var side := -1 if i % 2 else 1
		var dx := side * (6.0 + f * 7.5) * scale
		var dy := (-5.0 - 4.0 * (1.0 - f) * f * 12.0 if fleeing else -16.0 + f * 17.0) * scale
		var at := feet + Vector2(dx, dy)
		_pixel(c, at, COLD, 1, 2)
		_pixel(c, at + Vector2.UP, Color.WHITE)
	if not fleeing:
		c.draw_arc(feet + Vector2(0, -2), 6.5 * scale, 0.17, PI - 0.17, 9, COLD, 1)


static func _heat(c: CanvasItem, feet: Vector2, t: float, m: Dictionary, scale := 1.0) -> void:
	const Stage = preload("res://game/world/warden_stage.gd")
	if m.cracked:
		var pulse := 0.72 + 0.24 * sin(t * 7.5)
		var sz := Vector2(28.0, 28.0) * scale
		Stage.draw_sprite(c, Stage.VFX_DIR + "vfx_crack_glow_overlay.png", feet + Vector2(0.0, -14.0 * scale), sz, 0.0, Color(0.68, 0.96, 1.0, pulse))
		Stage.draw_sprite(c, Stage.VFX_DIR + "vfx_loot_orb_glow.png", feet + Vector2(0.0, -14.0 * scale), sz * 0.72, 0.0, Color(COLD, 0.30 * pulse))
	elif m.heat > 0.18:
		for i in 3:
			var f := fposmod(t * 1.15 + i * 0.33, 1.0)
			var puff_p := feet + Vector2((-8.0 + i * 8.0 + 2.5 * sin(t * 4.0 + i)) * scale, (-13.0 - f * 16.0) * scale)
			var puff_sz := Vector2.ONE * (7.0 + f * 7.0) * scale
			Stage.draw_sprite(c, Stage.VFX_DIR + "vfx_smoke_cloud_%d.png" % (i % 3), puff_p, puff_sz, t * 0.6 + i, Color(HOT.lerp(Color("ffebd2"), 0.35), m.heat * 0.45 * (1.0 - f)))


static func paint(squad, c: CanvasItem, feet: Vector2, t: float, m: Dictionary, action: String) -> void:
	var d = squad.dive
	if m.has("hunt"):
		preload("res://game/world/deep_hunt_art.gd").paint(d, m, c, feet - Vector2(0, 7), t)
		return
	var is_elite := bool(m.get("elite", 0))
	var tier := int(m.get("tier", 0))
	var is_rare := bool(m.has("pack_id"))
	var h := MonsterLive2D.world_height(m.kind, is_elite, 1.0, tier, is_rare)
	var vfx_scale := h / 34.0
	if m.kind == "mole":
		_mole(c, feet, t, m, action)
	elif m.kind in MonsterLive2D.MIDBOSS_KINDS:
		var seed := fposmod(float(m.home.x) * 0.13 + float(m.home.y) * 0.07, TAU)
		var windup := _windup_u(m, action)
		var hit_u := clampf(float(m.get("hurt", 0.0)) / 0.15, 0.0, 1.0)
		var act := _act_for(m, action, hit_u)
		MonsterLive2D.draw_monster(c, m.kind, feet, h, int(m.facing), act, t, seed, windup, hit_u, Color.WHITE, is_elite, m)
		if float(m.get("stun", 0.0)) > 0.0:
			var sc := h / float(MonsterLive2D.RIG_HEIGHT[m.kind])
			var xf := Transform2D(0.0, Vector2(sc, sc), 0.0, feet)
			for i in 3:
				var phi := t * 5.2 + float(i) * TAU / 3.0
				var sp := Vector2(cos(phi) * 76.0, -float(MonsterLive2D.RIG_HEIGHT[m.kind]) * 0.94 + sin(phi) * 18.0)
				MonsterLive2D._draw_vfx_glow(c, xf, Transform2D.IDENTITY, sp, 26.0, HOT, 0.78)
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	else:
		var seed := fposmod(float(m.home.x) * 0.13 + float(m.home.y) * 0.07, TAU)
		var windup := _windup_u(m, action)
		var hit_u := clampf(float(m.get("hurt", 0.0)) / 0.15, 0.0, 1.0)
		var act := _act_for(m, action, hit_u)
		var draw_t := t
		var draw_feet := feet
		if m.state == "soaked":
			# Keep the soaked bat grounded despite the normal flight bob.
			draw_feet.y += 4.0 - roundf(sin(t * 7.0 + m.home.x) * 2.0)
			draw_t = sin(t * 7.0) * 0.02
			act = "idle"
		MonsterLive2D.draw_monster(c, m.kind, draw_feet, h, int(m.facing), act, draw_t, seed, windup, hit_u, Color.WHITE, is_elite, m)
		if m.kind == "golem":
			_heat(c, feet, t, m, vfx_scale)
		if m.exposed > 0.0 and m.kind in ["crab", "bat"]:
			_water(c, feet, t, m.kind == "crab", vfx_scale)
	if is_elite or m.has("pack_id") or m.has("link_cool"):
		preload("res://game/world/district_hunters.gd").adorn(c, feet, t, m)
	if m.stun > 0:
		for i in 3:
			var phi := t * 6.0 + i * TAU / 3.0
			_pixel(c, feet + Vector2(8.0 * vfx_scale * cos(phi), -h * 0.94 + 2.2 * sin(phi)), HOT, 2, 2)
