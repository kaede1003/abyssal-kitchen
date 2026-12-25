extends RefCounted
## Live2D Cubism v3 (.motion3.json) multi-part articulated & 2.5D mesh-deformed
## alien visitor renderer. Drives all 6 Caravan & Quest alien NPCs with:
## - Real restricted cubic Bézier .motion3.json parameter curves (walk/idle/greet/talk/bye)
## - Subdivided 2.5D mesh deformation (elastic breathing, cloak/tail/tentacle silk wave,
##   and subtle 2.5D head-turn parallax via CanvasItem.draw_polygon)
## - Natural eye-blink cycle, happy ^ ^ dialogue expressions, gaze tracking toward the Chef,
##   and soft volumetric prop luminescence (lantern, crystal orb, firefly jar, tasting spoon).

const RigData = preload("res://game/art/visitors/visitor_rig_data.gd")
const MOTION_DIR := "res://game/art/visitor_motion/"
const PART_DIR := "res://game/art/visitors/"
const INK := Color("181228")

const CHANNELS := {
	"ParamAngleZ": "angle_z",
	"ParamBodyAngleX": "body_x",
	"ParamBreath": "breath",
	"ParamStep": "step",
	"ParamRise": "rise",
	"ParamSquash": "squash",
	"ParamPropWave": "prop_wave",
	"ParamHairCloth": "cloth",
}

static var _clips: Dictionary = {}
static var _tex_cache: Dictionary = {}


static func _clip(key: String) -> Dictionary:
	if _clips.has(key):
		return _clips[key]
	var path := MOTION_DIR + key + ".motion3.json"
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(raw is Dictionary and int(raw.get("Version", 0)) == 3, "Invalid motion3 clip: " + path)
	var d: Dictionary = raw
	var out: Dictionary = {"duration": maxf(0.1, float(d.Meta.Duration))}
	for curve in d.Curves:
		var cid := str(curve.Id)
		if not CHANNELS.has(cid):
			continue
		var pts := PackedFloat32Array()
		var flat: Array = curve.Segments
		for i in range(2, flat.size(), 7):
			pts.append_array(PackedFloat32Array([
				float(flat[i - 1]), float(flat[i + 2]),
				float(flat[i + 4]), float(flat[i + 6]),
			]))
		out[CHANNELS[cid]] = pts
	_clips[key] = out
	return out


static func _eval_curve(pts: PackedFloat32Array, u: float) -> float:
	if pts.size() < 4:
		return 0.0
	var segs := pts.size() / 4
	var pos := clampf(u, 0.0, 1.0) * float(segs)
	var idx := mini(segs - 1, floori(pos))
	var frac := pos - float(idx)
	var base := idx * 4
	return bezier_interpolate(pts[base], pts[base + 1], pts[base + 2], pts[base + 3], frac)


static func sample_motion(clip_name: String, t: float, phase: float = 0.0) -> Dictionary:
	var c := _clip(clip_name if clip_name in ["idle", "walk", "greet", "talk", "bye"] else "idle")
	var dur := float(c.duration)
	var u := fposmod((t + phase) / dur, 1.0)
	var out: Dictionary = {}
	for ch in CHANNELS.values():
		out[ch] = _eval_curve(c.get(ch, PackedFloat32Array()), u)
	return out


static func _tex(visitor_id: String, part: String) -> Texture2D:
	var k := visitor_id + "/" + part
	if _tex_cache.has(k):
		return _tex_cache[k]
	var path := PART_DIR + visitor_id + "/" + part + ".png"
	var t: Texture2D = load(path)
	_tex_cache[k] = t
	return t


static func _piv(parent: Transform2D, pivot: Vector2, rot: float = 0.0, scl: Vector2 = Vector2.ONE, shift: Vector2 = Vector2.ZERO) -> Transform2D:
	return parent * Transform2D(rot, pivot + shift) * Transform2D(0.0, scl, 0.0, -pivot)


const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")
const SOUS_HEAD_PATH := "res://game/art/v23/diner/sous_rig/sous_head_chef.png"
const SOUS_BODY_PATH := "res://game/art/v23/diner/sous_rig/sous_body_chef.png"
# Pixel-measured eye centers on sous_head_chef.png (142x156) when bottom-aligned to quest_courier/head.png ([66, -20, 142, 156])
const SOUS_HEAD_EYES := [[123.0, 89.0, 12.5, 13.5], [179.5, 87.5, 9.0, 12.0]]
static var _sous_head_cache: Texture2D = null
static var _sous_body_cache: Texture2D = null


static func _sous_head_tex() -> Texture2D:
	if _sous_head_cache != null:
		return _sous_head_cache
	if ResourceLoader.exists(SOUS_HEAD_PATH):
		var res := load(SOUS_HEAD_PATH)
		if res is Texture2D:
			_sous_head_cache = res as Texture2D
			return _sous_head_cache
	var img := Image.load_from_file(ProjectSettings.globalize_path(SOUS_HEAD_PATH))
	if img != null and not img.is_empty():
		_sous_head_cache = ImageTexture.create_from_image(img)
	return _sous_head_cache


static func _sous_body_tex() -> Texture2D:
	if _sous_body_cache != null:
		return _sous_body_cache
	if ResourceLoader.exists(SOUS_BODY_PATH):
		var res := load(SOUS_BODY_PATH)
		if res is Texture2D:
			_sous_body_cache = res as Texture2D
			return _sous_body_cache
	var img := Image.load_from_file(ProjectSettings.globalize_path(SOUS_BODY_PATH))
	if img != null and not img.is_empty():
		_sous_body_cache = ImageTexture.create_from_image(img)
	return _sous_body_cache


static func _soft_glow(c: CanvasItem, pos: Vector2, radius: float, col: Color, alpha: float) -> void:
	if alpha <= 0.005 or radius <= 0.5:
		return
	var sz := Vector2(radius * 2.0, radius * 2.0)
	c.draw_texture_rect(SOFT_GLOW, Rect2(pos - Vector2(radius, radius), sz), false, Color(col, clampf(alpha * 0.82, 0.0, 1.0)))


## Draw a part with Live2D-style subdivided 2.5D mesh deformation (smooth shear,
## sinusoidal cloth/tentacle ripple, and organic breathing elasticity).
static func _draw_mesh_part(
		c: CanvasItem, base_xf: Transform2D, visitor_id: String, part: String,
		rect: Array, part_xf: Transform2D, tint: Color,
		cols: int = 1, rows: int = 1,
		shear_x: float = 0.0, wave_amp: float = 0.0, wave_phase: float = 0.0,
		pin_top: bool = true, inflate_x: float = 0.0, override_tex: Texture2D = null) -> void:
	var tex := override_tex if override_tex != null else _tex(visitor_id, part)
	if tex == null:
		return
	var x0 := float(rect[0])
	var y0 := float(rect[1])
	var w := float(rect[2])
	var h := float(rect[3])
	c.draw_set_transform_matrix(base_xf * part_xf)
	if cols <= 1 and rows <= 1 and absf(shear_x) < 0.01 and absf(wave_amp) < 0.01 and absf(inflate_x) < 0.001:
		c.draw_texture_rect(tex, Rect2(x0, y0, w, h), false, tint)
		return
	var nx := maxi(1, cols)
	var ny := maxi(1, rows)
	var grid_pts: Array[Vector2] = []
	var grid_uvs: Array[Vector2] = []
	grid_pts.resize((nx + 1) * (ny + 1))
	grid_uvs.resize((nx + 1) * (ny + 1))
	for j in range(ny + 1):
		var v := float(j) / float(ny)
		var flex := v if pin_top else (1.0 - v)
		var y_base := y0 + v * h
		var bulge := sin(v * PI) * inflate_x * w
		for i in range(nx + 1):
			var u := float(i) / float(nx)
			var dx := (flex * flex) * shear_x
			if absf(wave_amp) > 0.01:
				dx += sin(wave_phase + v * 3.8 + u * 2.5) * (flex * flex) * wave_amp
			dx += (u - 0.5) * 2.0 * bulge
			var dy := 0.0
			if absf(wave_amp) > 0.01:
				dy = cos(wave_phase + u * 3.1 + v * 2.0) * flex * wave_amp * 0.22
			var idx := j * (nx + 1) + i
			grid_pts[idx] = Vector2(x0 + u * w + dx, y_base + dy)
			grid_uvs[idx] = Vector2(u, v)
	var quad_cols := PackedColorArray([tint, tint, tint, tint])
	for j in range(ny):
		for i in range(nx):
			var i00 := j * (nx + 1) + i
			var i10 := i00 + 1
			var i01 := i00 + (nx + 1)
			var i11 := i01 + 1
			var q_pts := PackedVector2Array([grid_pts[i00], grid_pts[i10], grid_pts[i11], grid_pts[i01]])
			var q_uvs := PackedVector2Array([grid_uvs[i00], grid_uvs[i10], grid_uvs[i11], grid_uvs[i01]])
			c.draw_polygon(q_pts, quad_cols, q_uvs, tex)


const VISITOR_STRIDE_HALF := 13.0


static func stride_px(disp_h: float) -> float:
	# Exact 2-step linear stance travel in screen pixels (4 * VISITOR_STRIDE_HALF * sc) for zero foot-sliding!
	return (4.0 * VISITOR_STRIDE_HALF) * (disp_h / 214.0)


static func _visitor_walk_foot(u_foot: float) -> Array:
	var f := fposmod(u_foot, 1.0)
	if f < 0.5:
		var st := f * 2.0
		return [Vector2(lerpf(VISITOR_STRIDE_HALF, -VISITOR_STRIDE_HALF, st), 0.0), 0.0]
	var sw := (f - 0.5) * 2.0
	var x := lerpf(-VISITOR_STRIDE_HALF, VISITOR_STRIDE_HALF, smoothstep(0.0, 1.0, sw))
	var y := -sin(sw * PI) * 11.0
	var rot := -sin(sw * PI) * 0.16
	return [Vector2(x, y), rot]


## Main world-space Live2D visitor draw call.
## `foot_pos` is the screen anchor at the visitor's feet (or stool cushion when seated);
## `disp_h` is desired height in canvas px; `look_x` ∈ [-1, 1] drives head/eye gaze tracking.
static func draw_visitor(
		c: CanvasItem, visitor_id: String, foot_pos: Vector2, disp_h: float,
		facing: int, action: String, t: float, phase: float = 0.0,
		look_x: float = 0.0, dusk: float = 0.0, tint: Color = Color.WHITE,
		motion_enabled: bool = true, walk_phase: float = -1.0, hide_prop: bool = false, hit_u: float = -1.0,
		sous_chef_mode: bool = false) -> void:
	var rig: Dictionary = RigData.RIGS.get(visitor_id, {})
	if rig.is_empty():
		return
	var anim_t := t if motion_enabled else 0.0
	var is_hit := (action == "hit") or (hit_u >= 0.0)
	var is_seated := action in ["sit", "eat", "brawl", "hit"]
	var clip_action := "talk" if action == "eat" else ("idle" if is_seated else action)
	var p := sample_motion(clip_action, anim_t, phase)
	var is_walk := action == "walk"
	var is_happy := (not is_hit) and (action in ["greet", "talk", "bye", "eat"])
	var is_brawl := action == "brawl" and not is_hit
	var breath := float(p.breath)
	var step := float(p.step)
	var rise := float(p.rise)
	var squash := float(p.squash)
	var angle_z := float(p.angle_z)
	var body_x := float(p.body_x)
	var prop_wave := float(p.prop_wave)
	var cloth := float(p.cloth)
	var gaze := clampf(look_x * (-1.0 if facing < 0 else 1.0), -1.0, 1.0)

	var dusk_tint := tint
	if dusk > 0.06:
		dusk_tint = dusk_tint.lerp(Color("c6d4ec") * tint, dusk * 0.34)
	if is_brawl:
		dusk_tint = dusk_tint * Color(1.18, 0.88, 0.86, 1.0)

	# Natural periodic Live2D eyelid blink
	var blink_u := fposmod(anim_t + phase * 1.7 + 0.6, 3.8)
	var blink_amt := sin(blink_u / 0.14 * PI) if (motion_enabled and blink_u < 0.14) else 0.0

	var rig_h := maxf(1.0, float(rig.foot_y) - 30.0)
	var sc := disp_h / rig_h
	var dir := -1.0 if facing < 0 else 1.0
	var anchor := Vector2(float(rig.anchor_x), float(rig.foot_y))
	var base_xf := Transform2D(0.0, Vector2(dir * sc, sc), 0.0, foot_pos) * Transform2D(0.0, -anchor)
	var parts: Dictionary = rig.get("parts", {})

	var w_u := fposmod(walk_phase, 1.0) if walk_phase >= 0.0 else fposmod(anim_t * 1.45 + phase * 0.16, 1.0)
	# Keep torso bob subtle so grounded stance never pulls boots off the deck!
	var body_bob := -absf(sin(w_u * TAU)) * 3.4 if is_walk else (breath - 0.5) * 2.0
	var hit_p := clampf(hit_u, 0.0, 1.0) if hit_u >= 0.0 else 0.45
	var hit_recoil := sin(hit_p * PI) if is_hit else 0.0
	var hit_jolt := sin(hit_p * TAU * 4.0) * (1.0 - hit_p * 0.5) if is_hit else 0.0
	if is_hit:
		body_bob = -hit_recoil * 12.0 + absf(hit_jolt) * 4.0
		body_x += hit_recoil * 5.2 + hit_jolt * 2.4
	elif action == "eat":
		body_bob = -absf(sin(anim_t * 6.4 + phase)) * 5.2
	elif is_brawl:
		body_bob = sin(anim_t * 28.0 + phase) * 3.5
		body_x += sin(anim_t * 32.0 + phase) * 2.0
	var body_sx := 1.0 + squash * 0.020 + (hit_recoil * 0.12 if is_hit else 0.0)
	var body_sy := 1.0 - squash * 0.020 - (hit_recoil * 0.10 if is_hit else 0.0)
	var body_rot := angle_z * (0.040 if is_happy else 0.022) + (sin(anim_t * 24.0) * 0.07 if is_brawl else 0.0)
	if is_hit:
		# Snap torso sharply back away from guard's baton strike!
		body_rot = 0.28 * hit_recoil + hit_jolt * 0.08

	var use_sous_head := (visitor_id == "quest_courier") and (sous_chef_mode or hide_prop)
	if str(rig.get("kind", "biped")) == "jelly":
		_draw_jelly_rig(c, base_xf, visitor_id, rig, parts, anim_t, phase, is_walk, is_happy, is_seated,
			breath, rise, squash, angle_z, body_x, prop_wave, cloth, gaze, blink_amt, dusk, dusk_tint, is_hit, hit_p)
	else:
		_draw_biped_rig(c, base_xf, visitor_id, rig, parts, anim_t, phase, is_walk, is_happy, is_seated,
			breath, w_u, rise, squash, angle_z, body_x, prop_wave, cloth, gaze, blink_amt,
			body_bob, body_sx, body_sy, body_rot, dusk, dusk_tint, hide_prop, is_hit, hit_p, use_sous_head)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _draw_biped_rig(
		c: CanvasItem, base_xf: Transform2D, visitor_id: String, rig: Dictionary, parts: Dictionary,
		anim_t: float, phase: float, is_walk: bool, is_happy: bool, is_seated: bool,
		breath: float, walk_u: float, _rise: float, _squash: float, angle_z: float, body_x: float,
		prop_wave: float, cloth: float, gaze: float, blink_amt: float,
		body_bob: float, body_sx: float, body_sy: float, body_rot: float,
		dusk: float, tint: Color, hide_prop: bool = false, is_hit: bool = false, hit_p: float = 0.0,
		use_sous_head: bool = false) -> void:
	var leg_y := float(rig.leg_y)
	var seat_drop := 6.0 if is_seated else 0.0
	var body_piv := Vector2(float(rig.anchor_x), leg_y)
	var torso_xf := _piv(Transform2D.IDENTITY, body_piv, body_rot, Vector2(body_sx, body_sy), Vector2(body_x * 2.0, body_bob + seat_drop))
	var hit_rec := sin(hit_p * PI) if is_hit else 0.0

	# 1. Back layer (backpack+lantern / flowing cape / avian wing / curling cat tail)
	if parts.has("back"):
		var bp := Vector2(float(rig.back_piv[0]), float(rig.back_piv[1]))
		var b_rot := cloth * (0.12 if visitor_id in ["quest_courier", "quest_critic"] else 0.065)
		if is_hit:
			b_rot = -0.38 * hit_rec
		elif visitor_id == "quest_courier" and (is_walk or is_happy):
			b_rot = sin(anim_t * 11.0 + phase) * 0.16 - 0.04
		elif visitor_id == "quest_critic":
			b_rot = sin(anim_t * (5.0 if is_happy else 2.8) + phase) * 0.16
		var back_xf := _piv(torso_xf, bp, b_rot, Vector2.ONE, Vector2(0.0, -absf(cloth) * 0.6))
		var use_cloth := visitor_id in ["caravan_mystic", "quest_scholar"]
		_draw_mesh_part(c, base_xf, visitor_id, "back", parts.back, back_xf, tint,
			3 if use_cloth else 1, 4 if use_cloth else 1,
			(cloth * 4.2 + (12.0 * hit_rec if is_hit else 0.0)) if use_cloth else 0.0,
			3.8 if use_cloth else 0.0, anim_t * 4.0 + phase, true)
		var glow: Dictionary = rig.get("glow", {})
		if str(glow.get("part", "")) == "back":
			c.draw_set_transform_matrix(base_xf * back_xf)
			var gp := Vector2(float(glow.pos[0]), float(glow.pos[1]))
			var ga := (0.34 + 0.38 * dusk) * (0.86 + 0.14 * sin(anim_t * 5.2 + phase))
			_soft_glow(c, gp, float(glow.r) * (1.0 + 0.25 * dusk), Color(str(glow.col)), ga)

	# 2. Grounded standing/walking legs (EXACT linear-stance foot-pinning — zero ground sliding!)
	var ll_piv := Vector2(float(rig.leg_l_piv[0]), float(rig.leg_l_piv[1]))
	var lr_piv := Vector2(float(rig.leg_r_piv[0]), float(rig.leg_r_piv[1]))
	if not is_seated:
		var fl := _visitor_walk_foot(walk_u) if is_walk else [Vector2.ZERO, 0.0]
		var fr := _visitor_walk_foot(walk_u + 0.5) if is_walk else [Vector2.ZERO, 0.0]
		var l_shift: Vector2 = fl[0]
		var l_rot: float = fl[1]
		var r_shift: Vector2 = fr[0]
		var r_rot: float = fr[1]
		if parts.has("leg_l"):
			var ll_xf := _piv(Transform2D.IDENTITY, ll_piv, l_rot, Vector2.ONE, l_shift)
			_draw_mesh_part(c, base_xf, visitor_id, "leg_l", parts.leg_l, ll_xf, tint)
		if parts.has("leg_r"):
			var lr_xf := _piv(Transform2D.IDENTITY, lr_piv, r_rot, Vector2.ONE, r_shift)
			_draw_mesh_part(c, base_xf, visitor_id, "leg_r", parts.leg_r, lr_xf, tint)

	# 3. Torso / Vest / Coat with subtle 2.5D Live2D elastic breathing mesh!
	if parts.has("body"):
		var body_override: Texture2D = _sous_body_tex() if use_sous_head else null
		_draw_mesh_part(c, base_xf, visitor_id, "body", parts.body, torso_xf, tint,
			3, 3, body_x * 2.0 + gaze * 1.5, 0.0, 0.0, false, (breath - 0.5) * 0.038, body_override)

	# 3b. Seated legs/boots drawn IN FRONT of lower hem, kicking upward in shock when hit!
	if is_seated:
		var swing_spd := 5.2 if is_happy else 2.2
		var swing_amp := 0.14 if is_happy else 0.05
		var l_sw := (-0.52 * hit_rec - sin(hit_p * 24.0) * 0.14) if is_hit else sin(anim_t * swing_spd + phase) * swing_amp
		var r_sw := (-0.34 * hit_rec + sin(hit_p * 24.0) * 0.14) if is_hit else sin(anim_t * swing_spd + phase + 1.8) * swing_amp
		var seat_scl := Vector2(0.95, 0.92)
		if parts.has("leg_l"):
			var ll_xf := _piv(torso_xf, ll_piv, -0.14 + l_sw, seat_scl, Vector2(3.0 - 4.0 * hit_rec, 1.5 - 5.0 * hit_rec))
			_draw_mesh_part(c, base_xf, visitor_id, "leg_l", parts.leg_l, ll_xf, tint)
		if parts.has("leg_r"):
			var lr_xf := _piv(torso_xf, lr_piv, -0.08 + r_sw, seat_scl, Vector2(4.0 - 2.0 * hit_rec, 1.5 - 3.5 * hit_rec))
			_draw_mesh_part(c, base_xf, visitor_id, "leg_r", parts.leg_r, lr_xf, tint)

	# 4. Head articulating on neck pivot — snaps sharply backward in shock on guard strike!
	var neck := Vector2(float(rig.neck[0]), float(rig.neck[1]))
	var head_rot := (0.34 * hit_rec + sin(hit_p * 30.0) * 0.09) if is_hit else (angle_z * 0.075 + gaze * 0.048)
	var head_shift := Vector2(8.5 * hit_rec, -6.0 * hit_rec) if is_hit else Vector2(gaze * 2.4, -breath * 1.1)
	var head_xf := _piv(torso_xf, neck, head_rot, Vector2.ONE, head_shift)
	if parts.has("head"):
		var head_rect: Array = parts.head
		var head_override: Texture2D = null
		if use_sous_head:
			var sous_tex := _sous_head_tex()
			if sous_tex != null:
				# sous_head_chef.png is 142x156 vs head.png 142x108 (+48px taller upward for the white-and-teal toque).
				# Align bottom-center identically to head.png's chin/neck anchor (y0 = 28 - 48 = -20, bottom = 136).
				var sous_h := float(sous_tex.get_height())
				var h_extra := sous_h - float(head_rect[3])
				head_rect = [float(head_rect[0]), float(head_rect[1]) - h_extra, float(head_rect[2]), sous_h]
				head_override = sous_tex
		_draw_mesh_part(c, base_xf, visitor_id, "head", head_rect, head_xf, tint,
			3, 3, (gaze * 3.2 + angle_z * 1.4) + (6.0 * hit_rec if is_hit else 0.0),
			2.0 if visitor_id == "quest_scholar" else 0.0, anim_t * 3.2 + phase, false, (breath - 0.5) * 0.015, head_override)
	_draw_face_live2d(c, base_xf * head_xf, visitor_id, rig, anim_t, phase, gaze, blink_amt, is_happy, tint, is_hit, hit_p, use_sous_head and _sous_head_tex() != null)

	# 5. Signature interactive prop (flails upward in shock when struck by guard!)
	if parts.has("prop") and not hide_prop:
		var pp := Vector2(float(rig.prop_piv[0]), float(rig.prop_piv[1]))
		var is_float_orb := visitor_id == "caravan_mystic"
		var is_wrist_locked := visitor_id in ["quest_scholar", "quest_critic"]
		var p_rot := (-0.58 * hit_rec) if is_hit else prop_wave * (0.06 if is_float_orb else (0.055 if is_wrist_locked else 0.11))
		var p_shift := Vector2(4.0 * hit_rec, -14.0 * hit_rec) if is_hit else Vector2(
			sin(anim_t * 2.8 + phase) * 2.6 if is_float_orb else (0.0 if is_wrist_locked else prop_wave * 1.1),
			(cos(anim_t * 3.4 + phase) * 5.5 - 2.0) if is_float_orb else (-breath * 0.6 if is_wrist_locked else (-absf(prop_wave) * 2.0 - breath * 0.9))
		)
		var prop_xf := _piv(torso_xf, pp, p_rot, Vector2.ONE, p_shift)
		var glow: Dictionary = rig.get("glow", {})
		if str(glow.get("part", "")) == "prop":
			c.draw_set_transform_matrix(base_xf * prop_xf)
			var gp := Vector2(float(glow.pos[0]), float(glow.pos[1]))
			var ga := (0.34 + 0.34 * dusk) * (0.85 + 0.15 * sin(anim_t * 4.8 + phase))
			_soft_glow(c, gp, float(glow.r), Color(str(glow.col)), ga)
		_draw_mesh_part(c, base_xf, visitor_id, "prop", parts.prop, prop_xf, tint)
		if visitor_id == "quest_scholar":
			c.draw_set_transform_matrix(base_xf * prop_xf)
			var fpos := Vector2(190.0 + sin(anim_t * 4.2 + phase) * 4.2, 166.0 + cos(anim_t * 5.6 + phase) * 3.8)
			c.draw_circle(fpos, 4.2, Color("f6ff8a88"))
			c.draw_circle(fpos, 1.9, Color("ffffff"))
		elif visitor_id == "quest_critic" and sin(anim_t * 3.6 + phase) > 0.45:
			c.draw_set_transform_matrix(base_xf * prop_xf)
			_draw_spark(c, Vector2(214.0, 122.0), Color("fff2a6"), 4.8)


static func _draw_jelly_rig(
		c: CanvasItem, base_xf: Transform2D, visitor_id: String, rig: Dictionary, parts: Dictionary,
		anim_t: float, phase: float, is_walk: bool, is_happy: bool, is_seated: bool,
		breath: float, rise: float, squash: float, angle_z: float, body_x: float,
		prop_wave: float, cloth: float, gaze: float, blink_amt: float,
		dusk: float, tint: Color, is_hit: bool = false, hit_p: float = 0.0) -> void:
	var pulse := anim_t * (5.8 if is_walk else 3.2) + phase
	var hit_rec := sin(hit_p * PI) if is_hit else 0.0
	var float_y := (-1.5 + sin(pulse) * 2.5 - hit_rec * 12.0) if is_seated else (-5.5 + sin(pulse) * 4.5 - rise * (4.0 if is_walk else 2.0))
	var bell_sx := 1.0 + 0.048 * cos(pulse) + squash * 0.022 + (0.16 * hit_rec if is_hit else 0.0)
	var bell_sy := 1.0 - 0.048 * cos(pulse) - squash * 0.022 - (0.14 * hit_rec if is_hit else 0.0)
	var bell_rot := (0.36 * hit_rec + sin(hit_p * 28.0) * 0.08) if is_hit else ((0.055 if is_walk else 0.0) + angle_z * 0.055 + gaze * 0.04)
	var bell_piv := Vector2(float(rig.neck[0]), float(rig.neck[1]))
	var bell_xf := _piv(Transform2D.IDENTITY, bell_piv, bell_rot, Vector2(bell_sx, bell_sy), Vector2(body_x * 2.2 + 7.0 * hit_rec, float_y))

	# Soft bioluminescent aura behind jellyfish bell
	var glow: Dictionary = rig.get("glow", {})
	if not glow.is_empty():
		c.draw_set_transform_matrix(base_xf * bell_xf)
		_soft_glow(c, Vector2(float(glow.pos[0]), float(glow.pos[1])), float(glow.r), Color(str(glow.col)), 0.30 + 0.28 * dusk)

	# 1. Unified Tentacles + Spice Pouch driven by 6×5 Live2D silky sinusoidal mesh deformation!
	if parts.has("tentacles"):
		var t_piv := Vector2(float(rig.tent_piv[0]), float(rig.tent_piv[1]))
		var t_xf := _piv(bell_xf, t_piv, (-0.28 * hit_rec) if is_hit else ((0.12 if is_walk else 0.0) + cloth * 0.05))
		_draw_mesh_part(c, base_xf, visitor_id, "tentacles", parts.tentacles, t_xf, tint,
			6, 5, ((-10.0 if is_walk else 0.0) + cloth * 4.5) + (16.0 * hit_rec if is_hit else 0.0),
			12.0 if is_hit else (7.5 if is_walk else 5.2), pulse * (2.2 if is_hit else 1.15), true)

	# 2. Translucent Starry Bell & Mint Face with 2.5D elastic mesh!
	if parts.has("head"):
		_draw_mesh_part(c, base_xf, visitor_id, "head", parts.head, bell_xf, tint,
			4, 3, gaze * 2.8, 0.0, 0.0, false, (breath - 0.5) * 0.036)
	_draw_face_live2d(c, base_xf * bell_xf, visitor_id, rig, anim_t, phase, gaze, blink_amt, is_happy, tint, is_hit, hit_p)

	# 3. Miniature Brass Captain Cap pops slightly up in shock when hit!
	if parts.has("prop"):
		var cap_piv := Vector2(float(rig.prop_piv[0]), float(rig.prop_piv[1]))
		var cap_rot := (-0.34 * hit_rec) if is_hit else (prop_wave * 0.06 - cos(pulse - 0.5) * 0.025)
		var cap_dy := (-12.0 * hit_rec) if is_hit else (-maxf(0.0, sin(pulse - 0.6)) * 0.6)
		var cap_xf := _piv(bell_xf, cap_piv, cap_rot, Vector2.ONE, Vector2(3.0 * hit_rec, cap_dy))
		_draw_mesh_part(c, base_xf, visitor_id, "prop", parts.prop, cap_xf, tint)


static func _draw_oval(c: CanvasItem, center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 16:
		var a := float(k) / 16.0 * TAU
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	c.draw_colored_polygon(pts, col)


static func _draw_face_live2d(
		c: CanvasItem, head_xform: Transform2D, visitor_id: String, rig: Dictionary,
		anim_t: float, phase: float, gaze: float, blink_amt: float, is_happy: bool, tint: Color,
		is_hit: bool = false, hit_p: float = 0.0, use_sous_head: bool = false) -> void:
	c.draw_set_transform_matrix(head_xform)
	var eyes: Array = SOUS_HEAD_EYES if use_sous_head else rig.get("eyes", [])
	var lid_col := (Color("f4fbff") if use_sous_head else Color(str(rig.get("lid", "#deb58f")))) * tint
	var is_glow_eyes := bool(rig.get("glow_eyes", false))

	for ei in eyes.size():
		var e: Array = eyes[ei]
		var ex := float(e[0])
		var ey := float(e[1])
		var rx := float(e[2])
		var ry := float(e[3]) if e.size() > 3 else rx
		if is_hit:
			# Crisp anime > < wince/stun eyes when struck by the security guard!
			_draw_oval(c, Vector2(ex, ey), rx + 1.0, ry + 1.0, lid_col)
			var wince_col := Color("ffe87a") if is_glow_eyes else INK
			var sx := -1.0 if ei == 0 else 1.0
			var pts := PackedVector2Array([
				Vector2(ex - sx * rx * 0.68, ey - ry * 0.56),
				Vector2(ex + sx * rx * 0.52, ey),
				Vector2(ex - sx * rx * 0.68, ey + ry * 0.56),
			])
			c.draw_polyline(pts, wince_col * tint, 3.2, true)
		elif is_happy and sin(anim_t * 3.8 + phase) > 0.62 and visitor_id not in ["caravan_jelly", "quest_critic"]:
			# Joyful Live2D curved ^ ^ smile eyes with full-coverage oval lid strictly inside eye socket/glasses!
			_draw_oval(c, Vector2(ex, ey), rx + 0.8, ry + 0.8, lid_col)
			var arc_col := Color("ffcf58") if is_glow_eyes else INK
			var pts := PackedVector2Array()
			for k in 7:
				var u := float(k) / 6.0 * 2.0 - 1.0
				pts.append(Vector2(ex + u * rx * 0.78, ey + (u * u - 0.35) * ry * 0.52))
			c.draw_polyline(pts, arc_col * tint, 2.8, true)
		elif blink_amt > 0.14:
			# Smooth full-coverage Live2D oval eyelid sweep (zero stray pupil edges peeking out!)
			var lid_r_y := (ry + 0.8) * blink_amt
			var top_y := ey - (ry + 0.8)
			var cover_h := (ry + 0.8) * 2.0 * blink_amt
			if blink_amt > 0.78:
				_draw_oval(c, Vector2(ex, ey), rx + 0.8, ry + 0.8, lid_col)
			else:
				c.draw_rect(Rect2(ex - rx - 0.6, top_y, (rx + 0.6) * 2.0, cover_h), lid_col)
			var lash_y := top_y + minf(cover_h, lid_r_y * 1.95)
			var lash_col := Color("ffcf58") if is_glow_eyes else INK
			c.draw_line(Vector2(ex - rx * 0.75, lash_y), Vector2(ex + rx * 0.75, lash_y), lash_col * tint, 2.4, true)
		else:
			# Live gaze highlight glint shifting smoothly toward the Chef!
			var gx := ex + gaze * (rx * 0.30)
			var gy := ey - ry * 0.22
			if is_glow_eyes:
				c.draw_circle(Vector2(gx, gy + 1.5), rx * 0.62, Color("ffe894", 0.30) * tint)
				c.draw_circle(Vector2(gx, gy + 1.0), rx * 0.28, Color("fffbe0") * tint)
			else:
				c.draw_circle(Vector2(gx + 0.8, gy), maxf(1.4, rx * 0.24), Color("ffffffd8") * tint)

	# Shocked open mouth + orbiting dizzy stars during guard hit-react!
	if is_hit:
		if rig.has("mouth") and not is_glow_eyes:
			var mp := Vector2(float(rig.mouth[0]), float(rig.mouth[1]))
			_draw_oval(c, mp, 4.6, 5.2, INK)
			_draw_oval(c, mp + Vector2(0.0, 0.8), 3.2, 3.6, Color("d95868"))
		var crown_c := Vector2(float(rig.anchor_x), float(rig.neck[1]) - 78.0)
		for k in 3:
			var ang := hit_p * TAU * 1.8 + float(k) * TAU / 3.0
			var sp := crown_c + Vector2(cos(ang) * 28.0, sin(ang) * 8.0)
			_draw_spark(c, sp, Color("ffe66e") if k % 2 == 0 else Color("7ef8ff"), 5.8)
	elif is_happy and rig.has("mouth") and not is_glow_eyes:
		var talk_open := maxf(0.0, sin(anim_t * 14.0 + phase))
		if talk_open > 0.45:
			var mp := Vector2(float(rig.mouth[0]), float(rig.mouth[1]))
			c.draw_circle(mp, 2.0 + talk_open * 1.3, Color("d96874") * tint)
			c.draw_circle(mp + Vector2(0.0, 0.5), 1.0, Color("ffa8b0") * tint)
	if is_happy and sin(anim_t * 4.2 + phase) > 0.60:
		var spark_off := Vector2(56.0, -96.0) if use_sous_head else Vector2(34.0, -68.0)
		_draw_spark(c, Vector2(float(rig.anchor_x), float(rig.neck[1])) + spark_off, Color("ffe998"), 5.5)


static func _draw_spark(c: CanvasItem, p: Vector2, col: Color, r: float) -> void:
	c.draw_line(Vector2(p.x - r, p.y), Vector2(p.x + r, p.y), col, 2.2)
	c.draw_line(Vector2(p.x, p.y - r), Vector2(p.x, p.y + r), col, 2.2)
	c.draw_circle(p, 1.8, Color("ffffff"))


## High-resolution Live2D Portrait / Bust renderer for Visitor Quest & Caravan Shop modals!
static func draw_portrait(c: CanvasItem, visitor_id: String, rect: Rect2, action: String, t: float) -> void:
	# Borderless recessed cosmic stage (no nested double border, halo stays strictly inside!)
	var UI_ref = preload("res://game/ui/ui.gd")
	c.draw_style_box(UI_ref.box(Color("0a1424b8"), Color(0, 0, 0, 0), 12, 0), rect)
	var cx := rect.position.x + rect.size.x * 0.5
	var cy := rect.position.y + rect.size.y * 0.54
	var rig: Dictionary = RigData.RIGS.get(visitor_id, {})
	var glow_col := Color(str(rig.get("glow", {}).get("col", "#72ece1")))
	var max_r := minf(rect.size.x, rect.size.y) * 0.42
	_soft_glow(c, Vector2(cx, cy - 6.0), max_r, glow_col, 0.26)
	# Subtle starlight motes
	for i in 5:
		var ang := t * 0.55 + float(i) * 1.25
		var sx := cx + cos(ang) * (rect.size.x * 0.34)
		var sy := cy - 14.0 + sin(ang * 1.3) * (rect.size.y * 0.26)
		var sa := 0.32 + 0.32 * sin(t * 3.5 + float(i))
		c.draw_circle(Vector2(sx, sy), 1.6, Color(glow_col, sa))
	var foot := Vector2(cx, rect.position.y + rect.size.y - 10.0)
	draw_visitor(c, visitor_id, foot, rect.size.y * 0.86, 1, action, t, 0.0, 0.25, 0.0, Color.WHITE, true)
