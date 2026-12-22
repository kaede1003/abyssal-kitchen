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
		pin_top: bool = true, inflate_x: float = 0.0) -> void:
	var tex := _tex(visitor_id, part)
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


## Main world-space Live2D visitor draw call.
## `foot_pos` is the screen anchor at the visitor's feet (or stool cushion when seated);
## `disp_h` is desired height in canvas px; `look_x` ∈ [-1, 1] drives head/eye gaze tracking.
static func draw_visitor(
		c: CanvasItem, visitor_id: String, foot_pos: Vector2, disp_h: float,
		facing: int, action: String, t: float, phase: float = 0.0,
		look_x: float = 0.0, dusk: float = 0.0, tint: Color = Color.WHITE,
		motion_enabled: bool = true) -> void:
	var rig: Dictionary = RigData.RIGS.get(visitor_id, {})
	if rig.is_empty():
		return
	var anim_t := t if motion_enabled else 0.0
	var is_seated := action in ["sit", "eat", "brawl"]
	var clip_action := "talk" if action == "eat" else ("idle" if is_seated else action)
	var p := sample_motion(clip_action, anim_t, phase)
	var is_walk := action == "walk"
	var is_happy := action in ["greet", "talk", "bye", "eat"]
	var is_brawl := action == "brawl"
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

	# Keep torso bob subtle so grounded stance never pulls boots off the deck!
	var body_bob := -absf(step) * 3.6 if is_walk else (breath - 0.5) * 2.0
	if action == "eat":
		body_bob = -absf(sin(anim_t * 6.4 + phase)) * 5.2
	elif is_brawl:
		body_bob = sin(anim_t * 28.0 + phase) * 3.5
		body_x += sin(anim_t * 32.0 + phase) * 2.0
	var body_sx := 1.0 + squash * 0.020
	var body_sy := 1.0 - squash * 0.020
	var body_rot := angle_z * (0.040 if is_happy else 0.022) + (sin(anim_t * 24.0) * 0.07 if is_brawl else 0.0)

	if str(rig.get("kind", "biped")) == "jelly":
		_draw_jelly_rig(c, base_xf, visitor_id, rig, parts, anim_t, phase, is_walk, is_happy, is_seated,
			breath, rise, squash, angle_z, body_x, prop_wave, cloth, gaze, blink_amt, dusk, dusk_tint)
	else:
		_draw_biped_rig(c, base_xf, visitor_id, rig, parts, anim_t, phase, is_walk, is_happy, is_seated,
			breath, step, rise, squash, angle_z, body_x, prop_wave, cloth, gaze, blink_amt,
			body_bob, body_sx, body_sy, body_rot, dusk, dusk_tint)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _draw_biped_rig(
		c: CanvasItem, base_xf: Transform2D, visitor_id: String, rig: Dictionary, parts: Dictionary,
		anim_t: float, phase: float, is_walk: bool, is_happy: bool, is_seated: bool,
		breath: float, step: float, _rise: float, _squash: float, angle_z: float, body_x: float,
		prop_wave: float, cloth: float, gaze: float, blink_amt: float,
		body_bob: float, body_sx: float, body_sy: float, body_rot: float,
		dusk: float, tint: Color) -> void:
	var leg_y := float(rig.leg_y)
	var seat_drop := 6.0 if is_seated else 0.0
	var body_piv := Vector2(float(rig.anchor_x), leg_y)
	var torso_xf := _piv(Transform2D.IDENTITY, body_piv, body_rot, Vector2(body_sx, body_sy), Vector2(body_x * 2.0, body_bob + seat_drop))

	# 1. Back layer (backpack+lantern / flowing cape / avian wing / curling cat tail)
	if parts.has("back"):
		var bp := Vector2(float(rig.back_piv[0]), float(rig.back_piv[1]))
		var b_rot := cloth * (0.14 if visitor_id in ["quest_courier", "quest_critic"] else 0.065)
		if visitor_id == "quest_courier" and (is_walk or is_happy):
			b_rot = sin(anim_t * 12.0 + phase) * 0.20 - 0.05
		elif visitor_id == "quest_critic":
			b_rot = sin(anim_t * (5.2 if is_happy else 2.8) + phase) * 0.18
		var back_xf := _piv(torso_xf, bp, b_rot, Vector2.ONE, Vector2(0.0, -absf(cloth) * 0.8))
		var use_cloth := visitor_id in ["caravan_mystic", "quest_scholar"]
		_draw_mesh_part(c, base_xf, visitor_id, "back", parts.back, back_xf, tint,
			3 if use_cloth else 1, 4 if use_cloth else 1,
			cloth * 4.2 if use_cloth else 0.0,
			3.8 if use_cloth else 0.0, anim_t * 4.0 + phase, true)
		var glow: Dictionary = rig.get("glow", {})
		if str(glow.get("part", "")) == "back":
			c.draw_set_transform_matrix(base_xf * back_xf)
			var gp := Vector2(float(glow.pos[0]), float(glow.pos[1]))
			var ga := (0.34 + 0.38 * dusk) * (0.86 + 0.14 * sin(anim_t * 5.2 + phase))
			_soft_glow(c, gp, float(glow.r) * (1.0 + 0.25 * dusk), Color(str(glow.col)), ga)

	# 2. Grounded standing/walking legs (drawn BEHIND torso hem, stance foot 100% locked at y=0!)
	var ll_piv := Vector2(float(rig.leg_l_piv[0]), float(rig.leg_l_piv[1]))
	var lr_piv := Vector2(float(rig.leg_r_piv[0]), float(rig.leg_r_piv[1]))
	if not is_seated:
		var l_rot := -step * 0.20 if is_walk else 0.0
		var r_rot := step * 0.20 if is_walk else 0.0
		# Stance foot stays strictly at y=0 (flush on deck!), swing foot lifts cleanly
		var l_shift := Vector2(step * 6.0, -maxf(0.0, -step) * 6.8) if is_walk else Vector2.ZERO
		var r_shift := Vector2(-step * 6.0, -maxf(0.0, step) * 6.8) if is_walk else Vector2.ZERO
		if parts.has("leg_l"):
			var ll_xf := _piv(Transform2D.IDENTITY, ll_piv, l_rot, Vector2.ONE, l_shift)
			_draw_mesh_part(c, base_xf, visitor_id, "leg_l", parts.leg_l, ll_xf, tint)
		if parts.has("leg_r"):
			var lr_xf := _piv(Transform2D.IDENTITY, lr_piv, r_rot, Vector2.ONE, r_shift)
			_draw_mesh_part(c, base_xf, visitor_id, "leg_r", parts.leg_r, lr_xf, tint)

	# 3. Torso / Vest / Coat with subtle 2.5D Live2D elastic breathing mesh!
	if parts.has("body"):
		_draw_mesh_part(c, base_xf, visitor_id, "body", parts.body, torso_xf, tint,
			3, 3, body_x * 2.0 + gaze * 1.5, 0.0, 0.0, false, (breath - 0.5) * 0.038)

	# 3b. Seated legs/boots drawn IN FRONT of lower hem, dangling naturally over the front of the barstool!
	if is_seated:
		var swing_spd := 5.2 if is_happy else 2.2
		var swing_amp := 0.14 if is_happy else 0.05
		var l_sw := sin(anim_t * swing_spd + phase) * swing_amp
		var r_sw := sin(anim_t * swing_spd + phase + 1.8) * swing_amp
		var seat_scl := Vector2(0.95, 0.92)
		if parts.has("leg_l"):
			var ll_xf := _piv(torso_xf, ll_piv, -0.14 + l_sw, seat_scl, Vector2(3.0, 1.5))
			_draw_mesh_part(c, base_xf, visitor_id, "leg_l", parts.leg_l, ll_xf, tint)
		if parts.has("leg_r"):
			var lr_xf := _piv(torso_xf, lr_piv, -0.08 + r_sw, seat_scl, Vector2(4.0, 1.5))
			_draw_mesh_part(c, base_xf, visitor_id, "leg_r", parts.leg_r, lr_xf, tint)

	# 4. Head articulating on neck pivot + Live2D 2.5D gaze-turn parallax + facial expressions!
	var neck := Vector2(float(rig.neck[0]), float(rig.neck[1]))
	var head_rot := angle_z * 0.075 + gaze * 0.048
	var head_shift := Vector2(gaze * 2.4, -breath * 1.1)
	var head_xf := _piv(torso_xf, neck, head_rot, Vector2.ONE, head_shift)
	if parts.has("head"):
		_draw_mesh_part(c, base_xf, visitor_id, "head", parts.head, head_xf, tint,
			3, 3, gaze * 3.2 + angle_z * 1.4,
			2.0 if visitor_id == "quest_scholar" else 0.0, anim_t * 3.2 + phase, false, (breath - 0.5) * 0.015)
	_draw_face_live2d(c, base_xf * head_xf, visitor_id, rig, anim_t, phase, gaze, blink_amt, is_happy, tint)

	# 5. Signature interactive prop (floating crystal orb / holo clipboard / firefly jar / golden spoon)
	if parts.has("prop"):
		var pp := Vector2(float(rig.prop_piv[0]), float(rig.prop_piv[1]))
		var is_float_orb := visitor_id == "caravan_mystic"
		var p_rot := prop_wave * (0.06 if is_float_orb else 0.13)
		var p_shift := Vector2(
			sin(anim_t * 2.8 + phase) * 2.6 if is_float_orb else prop_wave * 1.4,
			(cos(anim_t * 3.4 + phase) * 5.5 - 2.0) if is_float_orb else (-absf(prop_wave) * 2.8 - breath * 1.0)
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
			var fpos := Vector2(192.0 + sin(anim_t * 4.2 + phase) * 4.5, 166.0 + cos(anim_t * 5.6 + phase) * 4.0)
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
		dusk: float, tint: Color) -> void:
	var pulse := anim_t * (5.8 if is_walk else 3.2) + phase
	var float_y := (-1.5 + sin(pulse) * 2.5) if is_seated else (-5.5 + sin(pulse) * 4.5 - rise * (4.0 if is_walk else 2.0))
	var bell_sx := 1.0 + 0.048 * cos(pulse) + squash * 0.022
	var bell_sy := 1.0 - 0.048 * cos(pulse) - squash * 0.022
	var bell_rot := (0.055 if is_walk else 0.0) + angle_z * 0.055 + gaze * 0.04
	var bell_piv := Vector2(float(rig.neck[0]), float(rig.neck[1]))
	var bell_xf := _piv(Transform2D.IDENTITY, bell_piv, bell_rot, Vector2(bell_sx, bell_sy), Vector2(body_x * 2.2, float_y))

	# Soft bioluminescent aura behind jellyfish bell
	var glow: Dictionary = rig.get("glow", {})
	if not glow.is_empty():
		c.draw_set_transform_matrix(base_xf * bell_xf)
		_soft_glow(c, Vector2(float(glow.pos[0]), float(glow.pos[1])), float(glow.r), Color(str(glow.col)), 0.30 + 0.28 * dusk)

	# 1. Unified Tentacles + Spice Pouch driven by 6×5 Live2D silky sinusoidal mesh deformation!
	if parts.has("tentacles"):
		var t_piv := Vector2(float(rig.tent_piv[0]), float(rig.tent_piv[1]))
		var t_xf := _piv(bell_xf, t_piv, (0.12 if is_walk else 0.0) + cloth * 0.05)
		_draw_mesh_part(c, base_xf, visitor_id, "tentacles", parts.tentacles, t_xf, tint,
			6, 5, (-10.0 if is_walk else 0.0) + cloth * 4.5,
			7.5 if is_walk else 5.2, pulse * 1.15, true)

	# 2. Translucent Starry Bell & Mint Face with 2.5D elastic mesh!
	if parts.has("head"):
		_draw_mesh_part(c, base_xf, visitor_id, "head", parts.head, bell_xf, tint,
			4, 3, gaze * 2.8, 0.0, 0.0, false, (breath - 0.5) * 0.036)
	_draw_face_live2d(c, base_xf * bell_xf, visitor_id, rig, anim_t, phase, gaze, blink_amt, is_happy, tint)

	# 3. Miniature Brass Captain Cap bouncing gently with spring lag on top of the bell!
	if parts.has("prop"):
		var cap_piv := Vector2(float(rig.prop_piv[0]), float(rig.prop_piv[1]))
		var cap_rot := prop_wave * 0.09 - cos(pulse - 0.5) * 0.04
		var cap_dy := -maxf(0.0, sin(pulse - 0.6)) * 2.2
		var cap_xf := _piv(bell_xf, cap_piv, cap_rot, Vector2.ONE, Vector2(0.0, cap_dy))
		_draw_mesh_part(c, base_xf, visitor_id, "prop", parts.prop, cap_xf, tint)


static func _draw_face_live2d(
		c: CanvasItem, head_xform: Transform2D, visitor_id: String, rig: Dictionary,
		anim_t: float, phase: float, gaze: float, blink_amt: float, is_happy: bool, tint: Color) -> void:
	c.draw_set_transform_matrix(head_xform)
	var eyes: Array = rig.get("eyes", [])
	var lid_col := Color(str(rig.get("lid", "#deb58f"))) * tint
	var is_glow_eyes := bool(rig.get("glow_eyes", false))

	for e in eyes:
		var ex := float(e[0])
		var ey := float(e[1])
		var er := float(e[2])
		if is_happy and sin(anim_t * 3.8 + phase) > 0.62 and visitor_id not in ["caravan_jelly", "quest_critic"]:
			# Joyful Live2D curved ^ ^ smile eyes with soft circular lid blend!
			c.draw_circle(Vector2(ex, ey), er * 0.96, lid_col)
			var arc_col := Color("ffcf58") if is_glow_eyes else INK
			var pts := PackedVector2Array([
				Vector2(ex - er * 0.85, ey + er * 0.25),
				Vector2(ex, ey - er * 0.45),
				Vector2(ex + er * 0.85, ey + er * 0.25),
			])
			c.draw_polyline(pts, arc_col * tint, 3.0, true)
		elif blink_amt > 0.14:
			# Smooth Live2D eyelid close (upper eyelid sweeps cleanly over eye!)
			var cover_h := er * 2.0 * blink_amt
			c.draw_rect(Rect2(ex - er, ey - er, er * 2.0, cover_h), lid_col)
			var lash_y := ey - er + cover_h
			var lash_col := Color("ffcf58") if is_glow_eyes else INK
			c.draw_line(Vector2(ex - er * 0.9, lash_y), Vector2(ex + er * 0.9, lash_y), lash_col * tint, 2.2)
		else:
			# Live gaze highlight glint shifting smoothly toward the Chef!
			var gx := ex + gaze * (er * 0.35)
			var gy := ey - er * 0.22
			if is_glow_eyes:
				c.draw_circle(Vector2(gx, gy + 1.5), er * 0.65, Color("ffe894", 0.30) * tint)
				c.draw_circle(Vector2(gx, gy + 1.0), er * 0.28, Color("fffbe0") * tint)
			else:
				c.draw_circle(Vector2(gx + 1.0, gy), maxf(1.4, er * 0.26), Color("ffffffd8") * tint)

	# Subtle animated mouth pulse while talking + joyful floating sparkles
	if is_happy and rig.has("mouth") and not is_glow_eyes:
		var talk_open := maxf(0.0, sin(anim_t * 14.0 + phase))
		if talk_open > 0.45:
			var mp := Vector2(float(rig.mouth[0]), float(rig.mouth[1]))
			c.draw_circle(mp, 2.0 + talk_open * 1.4, Color("d96874") * tint)
			c.draw_circle(mp + Vector2(0.0, 0.6), 1.1, Color("ffa8b0") * tint)
	if is_happy and sin(anim_t * 4.2 + phase) > 0.60:
		_draw_spark(c, Vector2(float(rig.anchor_x) + 34.0, float(rig.neck[1]) - 68.0), Color("ffe998"), 5.5)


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
