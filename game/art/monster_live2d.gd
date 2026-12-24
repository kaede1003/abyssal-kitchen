extends RefCounted
## Full Hierarchical Live2D Skeletal Renderer for Cavern Monsters, Elites & Bosses.
## Assembles the 33 isolated RGBA body-part PNGs under `res://game/art/v23/monster_rigs/`
## using exact parent-child Transform2D bone chains with zero detached joints, grounded
## bottom alignment, expressive skeletal wind-up anticipation (`前摇动作`), and strict
## 1:1 full-size defeated poses (zero shrinking on death).

const RIG_DIR := "res://game/art/v23/monster_rigs/"

# 5-tier monster size taxonomy (logical px; player chef is ~34-36 px):
# Small: bat 24, gecko 24, moth 26, crab 27
# Medium: slime 32, mole 34, hound 36
# Large: golem 46
# Elite (巨型首领): crab 66, mole 74, golem 84 (fallback clampf(base * 1.95, 64, 84))
# Boss (超巨型): 132
const SIZE_CLASS := {
	"bat": "small",
	"moth": "small",
	"gecko": "small",
	"crab": "small",
	"slime": "medium",
	"mole": "medium",
	"hound": "medium",
	"golem": "large",
	"boss": "boss",
}
const SPECIES_HEIGHT := {
	"crab": 27.0,
	"bat": 24.0,
	"moth": 26.0,
	"slime": 32.0,
	"golem": 46.0,
	"hound": 36.0,
	"mole": 34.0,
	"gecko": 24.0,
	"boss": 132.0,
}
const TIER_SCALE := [1.0, 1.04, 1.12, 1.24]
const RARE_SCALE := 1.10
const ELITE_HEIGHT := {
	"crab": 66.0,
	"mole": 74.0,
	"golem": 84.0,
}
const ELITE_SCALE := 1.95

# Calibrated rig-space nominal heights matching exact ground-to-crown bounds of each rig.
const RIG_HEIGHT := {
	"crab": 235.0,
	"bat": 255.0,
	"slime": 325.0,
	"golem": 265.0,
	"hound": 225.0,
	"mole": 285.0,
	"gecko": 220.0,
	"boss": 470.0,
}

const FAR_TINT := Color(0.76, 0.74, 0.84, 1.0)
const MID_FAR_TINT := Color(0.86, 0.85, 0.92, 1.0)
const DEAD_DESAT := Color(0.72, 0.70, 0.78, 1.0)
const ELITE_EMBER := Color(1.10, 0.99, 0.91, 1.0)

static var _tex_cache: Dictionary = {}


static func _tex(sp: String, part: String) -> Texture2D:
	var key := sp + "/" + part
	if _tex_cache.has(key):
		return _tex_cache[key]
	var path := RIG_DIR + key + ".png"
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is Texture2D:
			t = res
	if t == null:
		var img := Image.new()
		var abs_path := ProjectSettings.globalize_path(path)
		if img.load(abs_path) == OK and not img.is_empty():
			t = ImageTexture.create_from_image(img)
	_tex_cache[key] = t
	return t


static func normalize_kind(kind: String) -> String:
	if kind == "moth":
		return "bat"
	if RIG_HEIGHT.has(kind):
		return kind
	return "gecko"


static func has_rig(kind: String) -> bool:
	return kind == "moth" or RIG_HEIGHT.has(kind)


static func world_height(kind: String, elite: bool = false, scale_mult: float = 1.0, tier: int = 0, rare: bool = false) -> float:
	var base: float = float(SPECIES_HEIGHT.get(kind, 32.0))
	if elite:
		return float(ELITE_HEIGHT.get(kind, clampf(base * ELITE_SCALE, 64.0, 84.0))) * scale_mult
	if kind == "boss":
		return base * scale_mult
	var tier_mult := float(TIER_SCALE[clampi(tier, 0, TIER_SCALE.size() - 1)])
	var rare_mult := RARE_SCALE if rare else 1.0
	return base * tier_mult * rare_mult * scale_mult


static func _norm_act(act: String) -> String:
	match act:
		"move", "walk", "burrow", "warm", "flee":
			return "move"
		"windup", "charge", "mark", "omen", "sight":
			return "windup"
		"attack", "strike", "bite", "jaw", "dig", "lunge", "tunnel":
			return "attack"
		"hit", "hurt":
			return "hit"
		"dead":
			return "dead"
		_:
			return "idle"


static func _xf(pos: Vector2, rot: float = 0.0, scl: Vector2 = Vector2.ONE) -> Transform2D:
	return Transform2D(rot, scl, 0.0, pos)


static func _draw_part(
		c: CanvasItem, root_xf: Transform2D, bone_xf: Transform2D,
		sp: String, part: String, pivot_px: Vector2, part_scale: Vector2, tint: Color) -> void:
	var tex := _tex(sp, part)
	if tex == null:
		return
	var m := root_xf * bone_xf * Transform2D(0.0, part_scale, 0.0, Vector2.ZERO)
	c.draw_set_transform_matrix(m)
	c.draw_texture_rect(tex, Rect2(-pivot_px, tex.get_size()), false, tint)


static func _draw_soft_glow(
		c: CanvasItem, root_xf: Transform2D, bone_xf: Transform2D,
		local_pos: Vector2, radius: float, col: Color, alpha: float) -> void:
	if alpha <= 0.01 or radius <= 0.5:
		return
	c.draw_set_transform_matrix(root_xf * bone_xf)
	c.draw_circle(local_pos, radius, Color(col.r, col.g, col.b, clampf(alpha * 0.08, 0.0, 1.0)))
	c.draw_circle(local_pos, radius * 0.76, Color(col.r, col.g, col.b, clampf(alpha * 0.14, 0.0, 1.0)))
	c.draw_circle(local_pos, radius * 0.54, Color(col.r, col.g, col.b, clampf(alpha * 0.24, 0.0, 1.0)))
	c.draw_circle(local_pos, radius * 0.34, Color(col.r, col.g, col.b, clampf(alpha * 0.44, 0.0, 1.0)))
	c.draw_circle(local_pos, radius * 0.17, Color(1.0, 0.97, 0.88, clampf(alpha * 0.78, 0.0, 1.0)))


static func _draw_elite_aura(c: CanvasItem, root_xf: Transform2D, rig_h: float, t: float, w_amt: float) -> void:
	var core := Vector2(0.0, -rig_h * 0.56)
	var pulse := 0.5 + 0.5 * sin(t * 4.6)
	_draw_soft_glow(c, root_xf, Transform2D.IDENTITY, core, rig_h * (0.28 + 0.08 * w_amt), Color("ff9e3d"), 0.22 + 0.16 * w_amt + 0.06 * pulse)
	# Subtle golden-crimson orbiting ember sparks around the elite's core/crown
	c.draw_set_transform_matrix(root_xf)
	var crown_y := -rig_h * 0.86
	for i in 5:
		var ang := t * (2.6 + 0.8 * w_amt) + float(i) * TAU / 5.0
		var rx := rig_h * (0.30 + 0.04 * sin(t * 3.0 + float(i)))
		var ry := rig_h * 0.10
		var sp := Vector2(cos(ang) * rx, crown_y + sin(ang) * ry - fposmod(t * 0.8 + float(i) * 0.23, 1.0) * rig_h * 0.14)
		var ember_col := Color("ffcf5c") if i % 2 == 0 else Color("ff5c47")
		var r := rig_h * (0.018 + 0.010 * w_amt)
		c.draw_circle(sp, r * 2.1, Color(ember_col, 0.28))
		c.draw_circle(sp, r, Color(ember_col, 0.88))
		c.draw_circle(sp, r * 0.45, Color(1.0, 0.98, 0.88, 0.95))


static func draw_monster(
		c: CanvasItem, kind: String, foot_pos: Vector2, height: float, facing: int,
		act: String, t: float, seed: float = 0.0, windup: float = 0.0,
		hit_u: float = 0.0, tint: Color = Color.WHITE, elite: bool = false) -> void:
	var sp := normalize_kind(kind)
	var state := _norm_act(act)
	var anim_t := t + seed
	var is_dead := state == "dead"
	var is_wind := state == "windup"
	var is_atk := state == "attack"
	var is_move := state == "move"
	var is_hit := state == "hit" or hit_u > 0.01

	var w_amt := clampf(windup, 0.0, 1.0) if is_wind else 0.0
	if is_wind and w_amt <= 0.001:
		w_amt = 0.72 + 0.28 * (0.5 + 0.5 * sin(anim_t * 6.0))
	var tremble := sin(anim_t * 48.0) * (3.2 * w_amt) if is_wind else 0.0
	var h_amt := clampf(maxf(hit_u, 0.72 if state == "hit" else 0.0), 0.0, 1.0)

	var col := tint
	if is_dead:
		col = Color(col.r * DEAD_DESAT.r, col.g * DEAD_DESAT.g, col.b * DEAD_DESAT.b, col.a)
	else:
		if elite:
			col = Color(col.r * ELITE_EMBER.r, col.g * ELITE_EMBER.g, col.b * ELITE_EMBER.b, col.a)
		if is_hit:
			col = Color(col.r * (1.0 + 1.35 * h_amt), col.g * (1.0 + 1.15 * h_amt), col.b * (1.0 + 1.15 * h_amt), col.a)

	var rig_h: float = float(RIG_HEIGHT[sp])
	var sc := maxf(0.01, height) / rig_h
	var natural_left := sp in ["crab", "bat"]
	var face_sign := (-1.0 if facing < 0 else 1.0) * (-1.0 if natural_left else 1.0)
	var root_xf := Transform2D(0.0, Vector2(face_sign * sc, sc), 0.0, foot_pos)

	if elite and not is_dead:
		_draw_elite_aura(c, root_xf, rig_h, anim_t, w_amt)

	match sp:
		"crab":
			_draw_crab(c, root_xf, anim_t, is_move, is_wind, is_atk, is_hit, is_dead, w_amt, tremble, h_amt, col, elite)
		"bat":
			_draw_bat(c, root_xf, anim_t, is_move, is_wind, is_atk, is_hit, is_dead, w_amt, tremble, h_amt, col, elite)
		"slime":
			_draw_slime(c, root_xf, anim_t, is_move, is_wind, is_atk, is_hit, is_dead, w_amt, tremble, h_amt, col, elite)
		"golem":
			_draw_golem(c, root_xf, anim_t, is_move, is_wind, is_atk, is_hit, is_dead, w_amt, tremble, h_amt, col, elite)
		"hound":
			_draw_hound(c, root_xf, anim_t, is_move, is_wind, is_atk, is_hit, is_dead, w_amt, tremble, h_amt, col, elite)
		"mole":
			_draw_mole(c, root_xf, anim_t, is_move, is_wind, is_atk, is_hit, is_dead, w_amt, tremble, h_amt, col, elite)
		"gecko":
			_draw_gecko(c, root_xf, anim_t, is_move, is_wind, is_atk, is_hit, is_dead, w_amt, tremble, h_amt, col, elite)
		"boss":
			_draw_boss(c, root_xf, anim_t, is_move, is_wind, is_atk, is_hit, is_dead, w_amt, tremble, h_amt, col, elite)

	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _draw_crab(
		c: CanvasItem, root_xf: Transform2D, t: float,
		is_move: bool, is_wind: bool, is_atk: bool, is_hit: bool, is_dead: bool,
		w_amt: float, tremble: float, h_amt: float, tint: Color, elite: bool) -> void:
	var breath := sin(t * 3.4)
	var stride := sin(t * 11.0) if is_move else 0.0
	var body_x := 0.0
	var body_y := -132.0 + breath * 3.5
	var body_rot := 0.0
	var body_scl := Vector2(1.0 + breath * 0.025, 1.0 - breath * 0.025)
	var claw_f_rot := 0.30 + breath * 0.09
	var claw_b_rot := 0.24 - breath * 0.08
	var legs_rot := 0.0

	if is_dead:
		body_y = -90.0
		body_rot = -0.06
		body_scl = Vector2(1.05, 0.95)
		claw_f_rot = 0.52
		claw_b_rot = 0.42
		legs_rot = -0.34
	elif is_wind:
		body_x = 18.0 * w_amt + tremble * 0.6
		body_y = -136.0 - 16.0 * w_amt + absf(tremble) * 0.4
		body_rot = 0.26 * w_amt
		body_scl = Vector2(1.0 - 0.05 * w_amt, 1.0 + 0.07 * w_amt)
		claw_f_rot = 0.30 + 1.38 * w_amt + tremble * 0.03
		claw_b_rot = 0.24 + 1.24 * w_amt - tremble * 0.03
		legs_rot = -0.10 * w_amt
	elif is_atk:
		body_x = -24.0
		body_y = -124.0
		body_rot = -0.16
		body_scl = Vector2(1.08, 0.92)
		claw_f_rot = -0.16
		claw_b_rot = -0.10
	elif is_move:
		body_y = -132.0 - absf(stride) * 7.0
		body_rot = stride * 0.07
		legs_rot = stride * 0.14
		claw_f_rot = 0.34 + stride * 0.16
		claw_b_rot = 0.22 - stride * 0.14

	if is_hit and not is_dead:
		body_x += 14.0 * h_amt
		body_rot += 0.18 * h_amt
		claw_f_rot += 0.32 * h_amt
		claw_b_rot += 0.24 * h_amt

	var body_xf := _xf(Vector2(body_x, body_y), body_rot, body_scl)
	var legs_far_xf := body_xf * _xf(Vector2(-34.0, 26.0), -legs_rot * 0.8 + (0.34 if is_dead else 0.0))
	var cb_xf := body_xf * _xf(Vector2(-56.0, 6.0), claw_b_rot)
	var legs_xf := body_xf * _xf(Vector2(12.0, 22.0), legs_rot)
	var cf_xf := body_xf * _xf(Vector2(12.0, 24.0), claw_f_rot)

	_draw_part(c, root_xf, legs_far_xf, "crab", "legs", Vector2(50.0, 48.0), Vector2(-0.70, 0.74), tint * FAR_TINT)
	_draw_part(c, root_xf, cb_xf, "crab", "claw_b", Vector2(96.0, 26.0), Vector2(0.82, 0.82), tint * MID_FAR_TINT)
	_draw_part(c, root_xf, legs_xf, "crab", "legs", Vector2(46.0, 48.0), Vector2(0.84, 0.80), tint)
	_draw_part(c, root_xf, body_xf, "crab", "body", Vector2(100.0, 70.0), Vector2(1.02, 1.02), tint)
	_draw_part(c, root_xf, cf_xf, "crab", "claw_f", Vector2(118.0, 26.0), Vector2(0.84, 0.84), tint)

	if (is_wind or elite) and not is_dead:
		var ga := (0.38 + 0.62 * w_amt) if is_wind else 0.36
		var gcol := Color("ffc448") if elite else Color("7cf2ff")
		_draw_soft_glow(c, root_xf, body_xf, Vector2(-44.0, 4.0), 16.0 + 11.0 * w_amt, gcol, ga)
		_draw_soft_glow(c, root_xf, body_xf, Vector2(8.0, 6.0), 16.0 + 11.0 * w_amt, gcol, ga)


static func _draw_bat(
		c: CanvasItem, root_xf: Transform2D, t: float,
		is_move: bool, is_wind: bool, is_atk: bool, is_hit: bool, is_dead: bool,
		w_amt: float, tremble: float, h_amt: float, tint: Color, elite: bool) -> void:
	var flap_spd := 15.0 if (is_move or is_wind) else 8.5
	var beat := sin(t * flap_spd)
	var body_x := 0.0
	var body_y := -132.0 + beat * 11.0
	var body_rot := 0.06 * cos(t * flap_spd)
	var head_rot := -0.05 * beat
	var wf_rot := -0.10 + beat * 0.58
	var wb_rot := -0.04 + sin(t * flap_spd - 0.35) * 0.48
	var wf_sy := 0.85 + 0.18 * cos(t * flap_spd)

	if is_dead:
		body_y = -76.0
		body_rot = 0.10
		head_rot = 0.20
		wf_rot = 0.22
		wb_rot = 0.12
		wf_sy = 0.56
	elif is_wind:
		body_x = 20.0 * w_amt + tremble * 0.6
		body_y = -152.0 - 16.0 * w_amt
		body_rot = 0.28 * w_amt
		head_rot = -0.22 * w_amt
		wf_rot = -0.68 * w_amt + sin(t * 36.0) * 0.12
		wb_rot = -0.52 * w_amt - sin(t * 36.0) * 0.10
		wf_sy = 1.06
	elif is_atk:
		body_x = -26.0
		body_y = -105.0
		body_rot = -0.34
		head_rot = 0.18
		wf_rot = 0.55
		wb_rot = 0.42
		wf_sy = 0.78
	elif is_move:
		body_rot = -0.20 + 0.08 * beat
		head_rot = 0.14

	if is_hit and not is_dead:
		body_x += 16.0 * h_amt
		body_rot += 0.26 * h_amt
		wf_rot -= 0.35 * h_amt

	var body_xf := _xf(Vector2(body_x, body_y), body_rot)
	var wb_xf := body_xf * _xf(Vector2(8.0, -24.0), wb_rot, Vector2(0.96, wf_sy * 0.96))
	var head_xf := body_xf * _xf(Vector2(-34.0, -10.0), head_rot)
	var wf_xf := body_xf * _xf(Vector2(-2.0, -14.0), wf_rot, Vector2(1.0, wf_sy))

	_draw_part(c, root_xf, wb_xf, "bat", "wing_b", Vector2(16.0, 34.0), Vector2(1.02, 1.02), tint * MID_FAR_TINT)
	_draw_part(c, root_xf, body_xf, "bat", "body", Vector2(80.0, 64.0), Vector2(0.96, 0.96), tint)
	_draw_part(c, root_xf, head_xf, "bat", "head", Vector2(84.0, 150.0), Vector2(0.92, 0.92), tint)
	_draw_part(c, root_xf, wf_xf, "bat", "wing_f", Vector2(16.0, 128.0), Vector2(1.05, 1.05), tint)

	if (is_wind or elite) and not is_dead:
		var ga := (0.38 + 0.62 * w_amt) if is_wind else 0.38
		var gcol := Color("ffd454")
		_draw_soft_glow(c, root_xf, head_xf, Vector2(-60.0, -28.0), 16.0 + 12.0 * w_amt, gcol, ga)
		_draw_soft_glow(c, root_xf, head_xf, Vector2(-24.0, -25.0), 16.0 + 12.0 * w_amt, gcol, ga)


static func _draw_slime(
		c: CanvasItem, root_xf: Transform2D, t: float,
		is_move: bool, is_wind: bool, is_atk: bool, is_hit: bool, is_dead: bool,
		w_amt: float, tremble: float, h_amt: float, tint: Color, elite: bool) -> void:
	var sway := sin(t * (7.5 if is_move else 3.2))
	var base_scl := Vector2(1.0 + sway * 0.035, 1.0 - sway * 0.035)
	var base_y := 0.0
	var stem_rot := sway * 0.11
	var head_rot := -sway * 0.09
	var jaw_rot := -0.10 + absf(sway) * 0.07
	var jaw_shift := Vector2(-6.0, -4.0)
	var jaw_sc := 0.68

	if is_dead:
		base_scl = Vector2(1.06, 0.92)
		stem_rot = 0.92
		head_rot = 0.16
		jaw_rot = 0.06
		jaw_shift = Vector2(4.0, 0.0)
		jaw_sc = 0.66
	elif is_wind:
		base_scl = Vector2(1.0 + 0.14 * w_amt, 1.0 - 0.14 * w_amt)
		stem_rot = -0.58 * w_amt + tremble * 0.025
		head_rot = -0.44 * w_amt
		jaw_rot = 0.30 * w_amt + sin(t * 32.0) * 0.06
		jaw_shift = Vector2(10.0 * w_amt, 6.0 * w_amt)
		jaw_sc = 0.68 + 0.10 * w_amt
	elif is_atk:
		base_scl = Vector2(0.94, 1.06)
		stem_rot = 0.48
		head_rot = 0.22
		jaw_rot = 0.08
		jaw_shift = Vector2(30.0, -2.0)
		jaw_sc = 0.86
	elif is_move:
		var hop := maxf(0.0, sin(t * 9.0))
		base_y = -hop * 22.0
		base_scl = Vector2(0.92, 1.08) if hop > 0.2 else Vector2(1.08, 0.92)
		stem_rot = 0.14 + sway * 0.18

	if is_hit and not is_dead:
		stem_rot -= 0.36 * h_amt
		head_rot -= 0.26 * h_amt
		jaw_rot += 0.22 * h_amt

	var base_xf := _xf(Vector2(0.0, base_y), 0.0, base_scl)
	var stem_xf := base_xf * _xf(Vector2(-2.0, -114.0), stem_rot)
	var head_xf := stem_xf * _xf(Vector2(24.0, -124.0), head_rot)
	var jaw_xf := head_xf * _xf(Vector2(34.0, 14.0) + jaw_shift, jaw_rot)

	_draw_part(c, root_xf, base_xf, "slime", "base", Vector2(105.0, 158.0), Vector2(0.94, 0.94), tint)
	_draw_part(c, root_xf, stem_xf, "slime", "stem", Vector2(88.0, 194.0), Vector2(0.92, 0.92), tint)
	_draw_part(c, root_xf, head_xf, "slime", "head", Vector2(48.0, 126.0), Vector2(0.88, 0.88), tint)
	_draw_part(c, root_xf, jaw_xf, "slime", "jaw", Vector2(36.0, 48.0), Vector2(jaw_sc, jaw_sc), tint)

	if (is_wind or elite) and not is_dead:
		var ga := (0.38 + 0.62 * w_amt) if is_wind else 0.38
		var gcol := Color("ffc448") if elite else Color("b4ff58")
		_draw_soft_glow(c, root_xf, head_xf, Vector2(60.0, -64.0), 18.0 + 13.0 * w_amt, gcol, ga)
		_draw_soft_glow(c, root_xf, jaw_xf, Vector2(46.0, 8.0), 22.0 + 16.0 * w_amt, Color("baff4d"), ga * 0.85)


static func _draw_golem(
		c: CanvasItem, root_xf: Transform2D, t: float,
		is_move: bool, is_wind: bool, is_atk: bool, is_hit: bool, is_dead: bool,
		w_amt: float, tremble: float, h_amt: float, tint: Color, elite: bool) -> void:
	var cyc := t * (8.2 if is_move else 3.0)
	var sw := sin(cyc)
	var base_tilt := 0.46
	var body_x := 0.0
	var body_y := -156.0 + (-absf(sw) * 7.0 if is_move else sw * 3.0)
	var body_rot := base_tilt + (sw * 0.04 if is_move else 0.0)
	var head_rot := -base_tilt + 0.04 + sw * 0.04
	var lf_rot := -base_tilt + sw * (0.38 if is_move else 0.04)
	var lb_rot := -base_tilt - sw * (0.34 if is_move else 0.04)

	if is_dead:
		body_y = -114.0
		body_rot = base_tilt + 0.22
		head_rot = -base_tilt + 0.32
		lf_rot = -base_tilt + 0.62
		lb_rot = -base_tilt - 0.56
	elif is_wind:
		body_x = -20.0 * w_amt + tremble * 0.6
		body_y = -162.0 - 16.0 * w_amt
		body_rot = base_tilt - 0.36 * w_amt
		head_rot = -base_tilt - 0.32 * w_amt
		lf_rot = -base_tilt - 0.82 * w_amt + tremble * 0.025
		lb_rot = -base_tilt + 0.24 * w_amt
	elif is_atk:
		body_x = 26.0
		body_y = -146.0
		body_rot = base_tilt + 0.22
		head_rot = -base_tilt + 0.26
		lf_rot = -base_tilt + 0.32
		lb_rot = -base_tilt - 0.30

	if is_hit and not is_dead:
		body_x -= 16.0 * h_amt
		body_rot -= 0.18 * h_amt
		head_rot -= 0.24 * h_amt

	var body_xf := _xf(Vector2(body_x, body_y), body_rot)
	var lb_far := body_xf * _xf(Vector2(-24.0, 2.0), -base_tilt - (lb_rot + base_tilt) * 0.85 - 0.08)
	var lf_far := body_xf * _xf(Vector2(44.0, 10.0), -base_tilt - (lf_rot + base_tilt) * 0.85 + 0.14)
	var lb_near := body_xf * _xf(Vector2(-48.0, -18.0), lb_rot)
	var lf_near := body_xf * _xf(Vector2(24.0, 12.0), lf_rot)
	var head_xf := body_xf * _xf(Vector2(38.0, -40.0), head_rot)

	_draw_part(c, root_xf, lb_far, "golem", "leg_b", Vector2(58.0, 32.0), Vector2(0.76, 0.78), tint * FAR_TINT)
	_draw_part(c, root_xf, lf_far, "golem", "leg_f", Vector2(64.0, 30.0), Vector2(0.78, 0.80), tint * FAR_TINT)
	_draw_part(c, root_xf, body_xf, "golem", "body", Vector2(90.0, 105.0), Vector2(1.06, 1.06), tint)
	_draw_part(c, root_xf, lb_near, "golem", "leg_b", Vector2(58.0, 32.0), Vector2(0.86, 0.84), tint)
	_draw_part(c, root_xf, lf_near, "golem", "leg_f", Vector2(64.0, 30.0), Vector2(0.86, 0.84), tint)
	_draw_part(c, root_xf, head_xf, "golem", "head", Vector2(54.0, 112.0), Vector2(0.94, 0.94), tint)

	if (is_wind or elite) and not is_dead:
		var ga := (0.42 + 0.58 * w_amt) if is_wind else 0.42
		_draw_soft_glow(c, root_xf, head_xf, Vector2(60.0, -16.0), 22.0 + 16.0 * w_amt, Color("ff822e"), ga)
		_draw_soft_glow(c, root_xf, head_xf, Vector2(124.0, -68.0), 28.0 + 18.0 * w_amt, Color("ffd24c"), ga * 0.85)


static func _draw_hound(
		c: CanvasItem, root_xf: Transform2D, t: float,
		is_move: bool, is_wind: bool, is_atk: bool, is_hit: bool, is_dead: bool,
		w_amt: float, tremble: float, h_amt: float, tint: Color, elite: bool) -> void:
	var cyc := t * (12.5 if is_move else 3.4)
	var sw := sin(cyc)
	var body_x := 0.0
	var body_y := -118.0 + (-absf(sw) * 10.0 if is_move else sw * 2.5)
	var body_rot := (-0.06 + sw * 0.11) if is_move else 0.0
	var head_rot := -body_rot * 0.6 + sin(t * 3.4 - 0.5) * 0.05
	var tail_rot := sin(t * (10.0 if is_move else 4.5)) * 0.24
	var lf_rot := sw * (0.62 if is_move else 0.05)
	var lb_rot := -sw * (0.58 if is_move else 0.05)

	if is_dead:
		body_y = -62.0
		body_rot = 0.06
		head_rot = 0.22
		lf_rot = -1.10
		lb_rot = 1.08
		tail_rot = 0.42
	elif is_wind:
		body_x = -22.0 * w_amt + tremble * 0.6
		body_y = -108.0 + 6.0 * w_amt
		body_rot = 0.20 * w_amt
		head_rot = -0.32 * w_amt
		lf_rot = -0.45 * w_amt
		lb_rot = 0.50 * w_amt
		tail_rot = -0.42 * w_amt + sin(t * 34.0) * 0.14
	elif is_atk:
		body_x = 28.0
		body_y = -126.0
		body_rot = -0.18
		head_rot = 0.14
		lf_rot = -0.72
		lb_rot = 0.72
		tail_rot = 0.25

	if is_hit and not is_dead:
		body_x -= 16.0 * h_amt
		body_rot -= 0.18 * h_amt
		head_rot -= 0.22 * h_amt

	var body_xf := _xf(Vector2(body_x, body_y), body_rot)
	var tail_xf := body_xf * _xf(Vector2(-86.0, -4.0), tail_rot)
	var lb_far := body_xf * _xf(Vector2(-42.0, 12.0), -lb_rot * 0.85)
	var lf_far := body_xf * _xf(Vector2(48.0, 22.0), -lf_rot * 0.85)
	var lb_near := body_xf * _xf(Vector2(-54.0, 14.0), lb_rot)
	var lf_near := body_xf * _xf(Vector2(38.0, 22.0), lf_rot)
	var head_xf := body_xf * _xf(Vector2(76.0, -4.0), head_rot)

	_draw_part(c, root_xf, tail_xf, "hound", "tail", Vector2(16.0, 26.0), Vector2(-0.82, 0.82), tint)
	_draw_part(c, root_xf, lb_far, "hound", "leg_b", Vector2(52.0, 20.0), Vector2(0.68, 0.62), tint * FAR_TINT)
	_draw_part(c, root_xf, lf_far, "hound", "leg_f", Vector2(60.0, 20.0), Vector2(0.68, 0.62), tint * FAR_TINT)
	_draw_part(c, root_xf, body_xf, "hound", "body", Vector2(100.0, 58.0), Vector2(1.02, 1.02), tint)
	_draw_part(c, root_xf, lb_near, "hound", "leg_b", Vector2(52.0, 20.0), Vector2(0.72, 0.66), tint)
	_draw_part(c, root_xf, lf_near, "hound", "leg_f", Vector2(60.0, 20.0), Vector2(0.72, 0.66), tint)
	_draw_part(c, root_xf, head_xf, "hound", "head", Vector2(58.0, 112.0), Vector2(0.78, 0.78), tint)

	if (is_wind or elite) and not is_dead:
		var ga := (0.42 + 0.58 * w_amt) if is_wind else 0.42
		var gcol := Color("ffbf48") if elite else Color("ff445d")
		_draw_soft_glow(c, root_xf, head_xf, Vector2(52.0, -16.0), 18.0 + 14.0 * w_amt, gcol, ga)


static func _draw_mole(
		c: CanvasItem, root_xf: Transform2D, t: float,
		is_move: bool, is_wind: bool, is_atk: bool, is_hit: bool, is_dead: bool,
		w_amt: float, tremble: float, h_amt: float, tint: Color, elite: bool) -> void:
	var cyc := t * (10.5 if is_move else 3.6)
	var sw := sin(cyc)
	var body_x := 0.0
	var body_y := -118.0 + (-absf(sw) * 6.0 if is_move else sw * 2.5)
	var body_rot := sw * 0.05 if is_move else 0.0
	var head_rot := sin(t * 3.6 - 0.4) * 0.05
	var arm_f_rot := -0.10 + sin(t * 14.0) * 0.04
	var arm_b_rot := -0.22 - sin(t * 14.0) * 0.04
	var arm_spin_sy := 1.0 + sin(t * 28.0) * 0.03
	var foot_f_rot := sw * (0.42 if is_move else 0.0)
	var foot_b_rot := -foot_f_rot

	if is_dead:
		body_y = -78.0
		body_rot = -1.06
		head_rot = 0.24
		arm_f_rot = 0.28
		arm_b_rot = 0.14
		arm_spin_sy = 1.0
		foot_f_rot = 0.22
		foot_b_rot = -0.16
	elif is_wind:
		body_x = -18.0 * w_amt + tremble * 0.6
		body_y = -112.0 + 6.0 * w_amt
		body_rot = -0.24 * w_amt
		head_rot = 0.14 * w_amt
		arm_f_rot = -1.15 * w_amt + tremble * 0.04
		arm_b_rot = -1.05 * w_amt - tremble * 0.04
		arm_spin_sy = 1.0 + sin(t * 52.0) * 0.06
	elif is_atk:
		body_x = 24.0
		body_y = -114.0
		body_rot = 0.22
		head_rot = -0.12
		arm_f_rot = -0.68
		arm_b_rot = -0.58
		arm_spin_sy = 1.0 + sin(t * 60.0) * 0.07

	if is_hit and not is_dead:
		body_x -= 15.0 * h_amt
		body_rot -= 0.20 * h_amt
		arm_f_rot -= 0.45 * h_amt

	var body_xf := _xf(Vector2(body_x, body_y), body_rot)
	var foot_b_xf := body_xf * _xf(Vector2(24.0, 62.0), foot_b_rot)
	var arm_b_xf := body_xf * _xf(Vector2(52.0, -38.0), arm_b_rot, Vector2(0.88, 0.88 * arm_spin_sy))
	var foot_f_xf := body_xf * _xf(Vector2(-24.0, 62.0), foot_f_rot)
	var head_xf := body_xf * _xf(Vector2(16.0, -64.0), head_rot)
	var arm_f_xf := body_xf * _xf(Vector2(-20.0, -22.0), arm_f_rot, Vector2(0.96, 0.96 * arm_spin_sy))

	_draw_part(c, root_xf, foot_b_xf, "mole", "foot", Vector2(66.0, 34.0), Vector2(0.52, 0.48), tint * FAR_TINT)
	_draw_part(c, root_xf, body_xf, "mole", "body", Vector2(98.0, 100.0), Vector2(1.0, 1.0), tint)
	_draw_part(c, root_xf, arm_b_xf, "mole", "drill_arm", Vector2(50.0, 38.0), Vector2(0.94, 0.94), tint * MID_FAR_TINT)
	_draw_part(c, root_xf, foot_f_xf, "mole", "foot", Vector2(66.0, 34.0), Vector2(0.54, 0.50), tint)
	_draw_part(c, root_xf, head_xf, "mole", "head", Vector2(86.0, 142.0), Vector2(0.90, 0.90), tint)
	_draw_part(c, root_xf, arm_f_xf, "mole", "drill_arm", Vector2(50.0, 38.0), Vector2(0.96, 0.96), tint)

	if (is_wind or elite) and not is_dead:
		var ga := (0.40 + 0.60 * w_amt) if is_wind else 0.40
		var gcol := Color("ffd44c")
		_draw_soft_glow(c, root_xf, head_xf, Vector2(36.0, -64.0), 18.0 + 12.0 * w_amt, gcol, ga)
		_draw_soft_glow(c, root_xf, head_xf, Vector2(74.0, -64.0), 16.0 + 10.0 * w_amt, gcol, ga)
		_draw_soft_glow(c, root_xf, arm_f_xf, Vector2(120.0, 124.0), 22.0 + 14.0 * w_amt, Color("fff08c"), ga * 0.8)


static func _draw_gecko(
		c: CanvasItem, root_xf: Transform2D, t: float,
		is_move: bool, is_wind: bool, is_atk: bool, is_hit: bool, is_dead: bool,
		w_amt: float, tremble: float, h_amt: float, tint: Color, elite: bool) -> void:
	var cyc := t * (12.0 if is_move else 3.8)
	var sw := sin(cyc)
	var body_x := 0.0
	var body_y := -94.0 + (-absf(sw) * 5.0 if is_move else sw * 2.5)
	var body_rot := (-0.04 + sw * 0.07) if is_move else 0.0
	var head_rot := -body_rot * 0.7 + sin(t * 3.8 - 0.6) * 0.06
	var tail_rot := sin(t * (9.5 if is_move else 4.2)) * 0.22
	var lf_rot := sw * (0.55 if is_move else 0.04)
	var lb_rot := -lf_rot

	if is_dead:
		body_y = -50.0
		body_rot = 0.06
		head_rot = 0.18
		lf_rot = -1.04
		lb_rot = 1.04
		tail_rot = 0.34
	elif is_wind:
		body_x = -16.0 * w_amt + tremble * 0.5
		body_y = -88.0 + 4.0 * w_amt
		body_rot = -0.18 * w_amt
		head_rot = -0.24 * w_amt
		tail_rot = -0.38 * w_amt + sin(t * 30.0) * 0.12
		lf_rot = -0.35 * w_amt
		lb_rot = 0.35 * w_amt
	elif is_atk:
		body_x = 24.0
		body_y = -96.0
		body_rot = 0.12
		head_rot = 0.10
		lf_rot = -0.58
		lb_rot = 0.58
		tail_rot = 0.28

	if is_hit and not is_dead:
		body_x -= 15.0 * h_amt
		body_rot -= 0.16 * h_amt
		head_rot -= 0.20 * h_amt

	var body_xf := _xf(Vector2(body_x, body_y), body_rot)
	var tail_xf := body_xf * _xf(Vector2(-94.0, 2.0), tail_rot)
	var lb_far := body_xf * _xf(Vector2(-34.0, 9.0), -lb_rot * 0.85)
	var lf_far := body_xf * _xf(Vector2(56.0, 11.0), -lf_rot * 0.85)
	var lb_near := body_xf * _xf(Vector2(-46.0, 11.0), lb_rot)
	var lf_near := body_xf * _xf(Vector2(46.0, 13.0), lf_rot)
	var head_xf := body_xf * _xf(Vector2(82.0, -7.0), head_rot)

	_draw_part(c, root_xf, tail_xf, "gecko", "tail", Vector2(22.0, 92.0), Vector2(-0.64, 0.64), tint)
	_draw_part(c, root_xf, lb_far, "gecko", "leg", Vector2(82.0, 24.0), Vector2(0.58, 0.56), tint * FAR_TINT)
	_draw_part(c, root_xf, lf_far, "gecko", "leg", Vector2(82.0, 24.0), Vector2(0.58, 0.56), tint * FAR_TINT)
	_draw_part(c, root_xf, body_xf, "gecko", "body", Vector2(128.0, 58.0), Vector2(0.86, 0.86), tint)
	_draw_part(c, root_xf, lb_near, "gecko", "leg", Vector2(82.0, 24.0), Vector2(0.62, 0.60), tint)
	_draw_part(c, root_xf, lf_near, "gecko", "leg", Vector2(82.0, 24.0), Vector2(0.62, 0.60), tint)
	_draw_part(c, root_xf, head_xf, "gecko", "head", Vector2(36.0, 90.0), Vector2(0.72, 0.72), tint)

	if (is_wind or elite) and not is_dead:
		var ga := (0.40 + 0.60 * w_amt) if is_wind else 0.40
		_draw_soft_glow(c, root_xf, head_xf, Vector2(55.0, -20.0), 16.0 + 12.0 * w_amt, Color("ffe24c"), ga)


static func _draw_boss(
		c: CanvasItem, root_xf: Transform2D, t: float,
		is_move: bool, is_wind: bool, is_atk: bool, is_hit: bool, is_dead: bool,
		w_amt: float, tremble: float, h_amt: float, tint: Color, elite: bool) -> void:
	var breath := sin(t * 2.4)
	var slither := sin(t * 5.2) if is_move else 0.0
	var tail_scl := Vector2(1.0 + breath * 0.025 + (slither * 0.04 if is_move else 0.0), 1.0 - breath * 0.020)
	var body_rot := breath * 0.035 + (0.08 + slither * 0.06 if is_move else 0.0)
	var body_shift := Vector2(0.0, breath * 3.5)
	var head_rot := -breath * 0.045
	var arm_f_rot := breath * 0.09 + (slither * 0.18 if is_move else 0.0)
	var arm_b_rot := -0.22 - breath * 0.08 - (slither * 0.16 if is_move else 0.0)

	if is_dead:
		tail_scl = Vector2(1.06, 0.92)
		body_rot = 0.44
		body_shift = Vector2(12.0, 18.0)
		head_rot = 0.36
		arm_f_rot = 0.36
		arm_b_rot = 0.24
	elif is_wind:
		tail_scl = Vector2(1.0 + 0.06 * w_amt, 1.0 - 0.06 * w_amt)
		body_rot = -0.26 * w_amt + tremble * 0.012
		body_shift = Vector2(-6.0 * w_amt, 4.0 * w_amt)
		head_rot = -0.34 * w_amt
		arm_f_rot = -2.18 * w_amt + tremble * 0.025
		arm_b_rot = -2.02 * w_amt - tremble * 0.025
	elif is_atk:
		body_rot = 0.24
		body_shift = Vector2(18.0, 12.0)
		head_rot = 0.18
		arm_f_rot = 0.28
		arm_b_rot = -0.02

	if is_hit and not is_dead:
		body_rot -= 0.18 * h_amt
		head_rot -= 0.24 * h_amt
		arm_f_rot -= 0.42 * h_amt

	var tail_xf := _xf(Vector2.ZERO, 0.0, tail_scl)
	var body_xf := tail_xf * _xf(Vector2(22.0, -188.0) + body_shift, body_rot)
	var arm_b_xf := body_xf * _xf(Vector2(72.0, -158.0), arm_b_rot)
	var head_xf := body_xf * _xf(Vector2(18.0, -220.0), head_rot)
	var arm_f_xf := body_xf * _xf(Vector2(-66.0, -158.0), arm_f_rot)

	_draw_part(c, root_xf, tail_xf, "boss", "tail_base", Vector2(146.0, 232.0), Vector2.ONE, tint)
	_draw_part(c, root_xf, arm_b_xf, "boss", "arm", Vector2(126.0, 38.0), Vector2(0.86, 0.88), tint * FAR_TINT)
	_draw_part(c, root_xf, body_xf, "boss", "body", Vector2(142.0, 254.0), Vector2.ONE, tint)
	_draw_part(c, root_xf, head_xf, "boss", "head", Vector2(82.0, 194.0), Vector2(0.94, 0.94), tint)
	_draw_part(c, root_xf, arm_f_xf, "boss", "arm", Vector2(126.0, 38.0), Vector2(0.96, 0.96), tint)

	if not is_dead:
		var ga := (0.48 + 0.52 * w_amt) if is_wind else (0.18 + 0.08 * breath + (0.20 if elite else 0.0))
		_draw_soft_glow(c, root_xf, body_xf, Vector2(6.0, -120.0), 34.0 + 26.0 * w_amt, Color("ff8228"), ga)
		_draw_soft_glow(c, root_xf, body_xf, Vector2(58.0, -124.0), 28.0 + 22.0 * w_amt, Color("ffa632"), ga * 0.9)
		_draw_soft_glow(c, root_xf, head_xf, Vector2(80.0, -82.0), 20.0 + 18.0 * w_amt, Color("ffdc50"), ga * 1.1)
