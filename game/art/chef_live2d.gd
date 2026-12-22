extends RefCounted
## Unified Multi-Part Live2D Skeletal + 2.5D Mesh Chef Robot Renderer.
## Renders the EXACT same ceramic-and-coral Chef Robot with constant scale,
## proportions, coat palette, swappable hat, and live animated visor across:
## - Camp apron (idle, 1:1 ground-locked IK walk, jump, wave)
## - Underground dive (drill, cleaver slash, ranged aim/shoot/reload, jetpack, climb, hurt, land)
## - Night Diner kitchen (rich 60fps Live2D wok-toss, flying ingredients, stirring spatula, burner flame strictly under wok)
## - Credits meadow chase (reusable head/hat/torso/boot helpers)

const Weapons = preload("res://game/art/weapon_art.gd")

const TEX_HEAD: Texture2D = preload("res://game/art/v23/chef/rig/head.png")
const TEX_TORSO: Texture2D = preload("res://game/art/v23/chef/rig/torso.png")
const TEX_JETPACK: Texture2D = preload("res://game/art/v23/chef/rig/jetpack.png")
const TEX_ARM_UP: Texture2D = preload("res://game/art/v23/chef/rig/arm_upper.png")
const TEX_ARM_FORE: Texture2D = preload("res://game/art/v23/chef/rig/arm_fore.png")
const TEX_LEG_THIGH: Texture2D = preload("res://game/art/v23/chef/rig/leg_thigh.png")
const TEX_LEG_BOOT: Texture2D = preload("res://game/art/v23/chef/rig/leg_boot.png")
const TEX_HATS := [
	preload("res://game/art/v23/chef/rig/hat_0.png"),
	preload("res://game/art/v23/chef/rig/hat_1.png"),
	preload("res://game/art/v23/chef/rig/hat_2.png"),
	preload("res://game/art/v23/chef/rig/hat_3.png"),
]
const TEX_WOK: Texture2D = preload("res://game/art/v23/chef/rig/tool_wok.png")
const TEX_SPATULA: Texture2D = preload("res://game/art/v23/chef/rig/tool_spatula.png")
const TEX_CLEAVER: Texture2D = preload("res://game/art/v23/chef/rig/tool_cleaver.png")
const TEX_DRILL: Texture2D = preload("res://game/art/v23/chef/rig/tool_drill.png")

const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")
const RIG_TO_LOGICAL := 0.285
const LEG_S := 0.185
const TORSO_S := 0.275
const HEAD_S := 0.360
const JET_S := 0.245
const ARM_S := 0.195

const L_THIGH := 71.3 * LEG_S
const L_SHIN := 85.2 * LEG_S
const L_ARM_UP := 86.6 * ARM_S
const L_ARM_FORE := 112.0 * ARM_S

const THIGH_REST := 1.486
const BOOT_REST := 1.499
const ARM_UP_REST := 1.686
const ARM_FORE_REST := 1.494

const CYAN := Color("6cfaf0")
const CYAN_GLOW := Color("d6fffc")
const VISOR_DARK := Color("101e2e")
const INK := Color("261b2d")

const COAT_PALETTES := [
	[],
	[Color(52.0 / 255.0, 134.0 / 255.0, 138.0 / 255.0), Color(222.0 / 255.0, 184.0 / 255.0, 108.0 / 255.0)],
	[Color(164.0 / 255.0, 96.0 / 255.0, 52.0 / 255.0), Color(118.0 / 255.0, 66.0 / 255.0, 38.0 / 255.0)],
	[Color(232.0 / 255.0, 166.0 / 255.0, 54.0 / 255.0), Color(178.0 / 255.0, 112.0 / 255.0, 34.0 / 255.0)],
	[Color(244.0 / 255.0, 238.0 / 255.0, 218.0 / 255.0), Color(94.0 / 255.0, 176.0 / 255.0, 220.0 / 255.0)],
	[Color(54.0 / 255.0, 62.0 / 255.0, 74.0 / 255.0), Color(72.0 / 255.0, 224.0 / 255.0, 206.0 / 255.0)],
]
static var _coat_cache: Dictionary = {}


static func coat_tex(base_tex: Texture2D, coat: int, key: String) -> Texture2D:
	if coat <= 0 or coat >= COAT_PALETTES.size():
		return base_tex
	var cid := key + "_" + str(coat)
	if _coat_cache.has(cid):
		return _coat_cache[cid]
	var img := base_tex.get_image()
	if img == null or img.is_empty():
		return base_tex
	var copy := img.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	copy.convert(Image.FORMAT_RGBA8)
	var pal: Array = COAT_PALETTES[coat]
	var body_c: Color = pal[0]
	var acc_c: Color = pal[1]
	var w := copy.get_width()
	var h := copy.get_height()
	for y in h:
		for x in w:
			var col := copy.get_pixel(x, y)
			if col.a < 0.12:
				continue
			var lum := 0.299 * col.r + 0.587 * col.g + 0.114 * col.b
			var is_cyan := (col.b > col.r + 0.08) and (col.g > col.r + 0.06)
			var is_coral := (col.r > 0.50) and (col.r - col.b > 0.14) and (col.g < col.r * 0.85)
			if is_coral:
				var f := 0.50 + lum * 0.75
				copy.set_pixel(x, y, Color(clampf(acc_c.r * f, 0.0, 1.0), clampf(acc_c.g * f, 0.0, 1.0), clampf(acc_c.b * f, 0.0, 1.0), col.a))
			elif not is_cyan and lum > 0.36:
				var f2 := 0.45 + lum * 0.72
				copy.set_pixel(x, y, Color(clampf(body_c.r * f2, 0.0, 1.0), clampf(body_c.g * f2, 0.0, 1.0), clampf(body_c.b * f2, 0.0, 1.0), col.a))
	var tex := ImageTexture.create_from_image(copy)
	_coat_cache[cid] = tex
	return tex


static func _solve_2bone_ik(a: Vector2, target: Vector2, l1: float, l2: float, bend_sign: float) -> Vector2:
	var diff := target - a
	var d := diff.length()
	var max_r := (l1 + l2) * 0.992
	var min_r := absf(l1 - l2) + 0.8
	if d < 0.001:
		return a + Vector2(0.0, l1)
	if d > max_r:
		diff = diff * (max_r / d)
		d = max_r
	elif d < min_r:
		diff = diff * (min_r / d)
		d = min_r
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var ang := diff.angle() + bend_sign * acos(cos_a)
	return a + Vector2.from_angle(ang) * l1


static func _draw_part_piv(c: CanvasItem, space: Transform2D, tex: Texture2D, anchor_world: Vector2, rot: float, piv_px: Vector2, s: float, tint := Color.WHITE, flip_x := false) -> void:
	var sz := tex.get_size() * s
	var p_off := piv_px * s
	var sx := -1.0 if flip_x else 1.0
	var xf := space * Transform2D(rot, anchor_world) * Transform2D(0.0, Vector2(sx, 1.0), 0.0, Vector2.ZERO)
	c.draw_set_transform_matrix(xf)
	c.draw_texture_rect(tex, Rect2(-p_off, sz), false, tint)


static func _draw_torso_mesh(c: CanvasItem, space: Transform2D, tex: Texture2D, torso_xf: Transform2D, breath: float, sway_x: float, tint: Color) -> void:
	var sz := tex.get_size() * TORSO_S
	var piv := Vector2(68.0, 134.0) * TORSO_S
	var x0 := -piv.x
	var y0 := -piv.y
	var w := sz.x
	var h := sz.y
	c.draw_set_transform_matrix(space * torso_xf)
	var nx := 3
	var ny := 4
	var pts: Array[Vector2] = []
	var uvs: Array[Vector2] = []
	pts.resize((nx + 1) * (ny + 1))
	uvs.resize((nx + 1) * (ny + 1))
	for j in range(ny + 1):
		var v := float(j) / float(ny)
		var apron_flex := maxf(0.0, (v - 0.55) / 0.45)
		var bulge := sin(v * PI) * breath * 1.15
		for i in range(nx + 1):
			var u := float(i) / float(nx)
			var dx := (u - 0.5) * 2.0 * bulge + apron_flex * apron_flex * sway_x
			var dy := (v - 0.5) * (-breath * 0.65)
			var idx := j * (nx + 1) + i
			pts[idx] = Vector2(x0 + u * w + dx, y0 + v * h + dy)
			uvs[idx] = Vector2(u, v)
	var cols := PackedColorArray([tint, tint, tint, tint])
	for j in ny:
		for i in nx:
			var i00 := j * (nx + 1) + i
			var i10 := i00 + 1
			var i01 := i00 + (nx + 1)
			var i11 := i01 + 1
			c.draw_polygon(PackedVector2Array([pts[i00], pts[i10], pts[i11], pts[i01]]), cols, PackedVector2Array([uvs[i00], uvs[i10], uvs[i11], uvs[i01]]), tex)


static func _blink_amount(t: float) -> float:
	var u := fposmod(t + 0.9, 3.6)
	if u < 0.13:
		return sin(u / 0.13 * PI)
	return 0.0


static func draw_head_and_hat(c: CanvasItem, space: Transform2D, head_xf: Transform2D, coat: int, hat: int, eye: int, t: float, gaze: Vector2, expr: String, hat_lag: float, tint := Color.WHITE) -> void:
	var h_tex := coat_tex(TEX_HEAD, coat, "head")
	var blink := _blink_amount(t)
	var is_diver := hat == 1
	c.draw_set_transform_matrix(space * head_xf)
	if is_diver:
		var dh_tex: Texture2D = TEX_HATS[1]
		var dsz := dh_tex.get_size() * (HEAD_S * 1.12)
		c.draw_texture_rect(dh_tex, Rect2(-dsz.x * 0.49, -dsz.y * 0.84, dsz.x, dsz.y), false, tint)
		# Dark recessed interior glass behind porthole so cyan eyes pop brightly
		var pc := Vector2(6.8, -19.5)
		c.draw_circle(pc, 10.6, Color(VISOR_DARK, 0.94) * tint)
		c.draw_arc(pc, 10.0, PI * 1.05, PI * 1.55, 10, Color("9ef5fa", 0.55) * tint, 1.4, true)
		_draw_visor_eyes(c, pc + gaze * 1.4, 0.78, eye, expr, blink, t, tint)
		return
	var hsz := h_tex.get_size() * HEAD_S
	var hpiv := Vector2(64.0, 96.0) * HEAD_S
	c.draw_texture_rect(h_tex, Rect2(-hpiv, hsz), false, tint)
	# Live visor face right on top of the blank glossy dark visor!
	var visor_c := Vector2(6.2, -13.2) + gaze * 1.8
	_draw_visor_eyes(c, visor_c, 0.94, eye, expr, blink, t, tint)
	# Subtle curved forehead contact shadow right where the hat band hugs the helmet dome
	var hat_tex: Texture2D = TEX_HATS[clampi(hat, 0, 3)]
	var hat_rot := clampf(hat_lag, -0.22, 0.22)
	c.draw_arc(Vector2(1.0, -16.5), 18.0, PI * 1.15, PI * 1.88, 16, Color(INK, 0.34 * tint.a), 2.8, true)
	# Single clean swappable hat seated snugly over the crown brow (ZERO floating gap!)
	match hat:
		0: # Chef Toque — snug wide pleated band hugging the dome right above the visor
			var hat_xf := head_xf * Transform2D(hat_rot + 0.07, Vector2(0.5, -24.8))
			c.draw_set_transform_matrix(space * hat_xf)
			var sz0 := hat_tex.get_size() * (HEAD_S * 1.08)
			c.draw_texture_rect(hat_tex, Rect2(-sz0.x * 0.52, -sz0.y * 0.80, sz0.x, sz0.y), false, tint)
		2: # Viking horned headband — wraps tightly across the brow
			var hat_xf := head_xf * Transform2D(hat_rot, Vector2(0.5, -24.5))
			c.draw_set_transform_matrix(space * hat_xf)
			var sz2 := hat_tex.get_size() * (HEAD_S * 1.12)
			c.draw_texture_rect(hat_tex, Rect2(-sz2.x * 0.52, -sz2.y * 0.68, sz2.x, sz2.y), false, tint)
		3: # Starliner captain cap — snug dark brim just above the glossy visor
			var hat_xf := head_xf * Transform2D(hat_rot + 0.04, Vector2(1.0, -24.2))
			c.draw_set_transform_matrix(space * hat_xf)
			var sz3 := hat_tex.get_size() * (HEAD_S * 1.12)
			c.draw_texture_rect(hat_tex, Rect2(-sz3.x * 0.45, -sz3.y * 0.72, sz3.x, sz3.y), false, tint)


static func _draw_visor_eyes(c: CanvasItem, center: Vector2, sc: float, eye: int, expr: String, blink: float, t: float, tint: Color) -> void:
	var col := CYAN * tint
	var bright := CYAN_GLOW * tint
	var glow := Color(col.r, col.g, col.b, 0.24 * tint.a)
	var ex_off := 5.8 * sc
	if expr == "hurt":
		for sx: float in [-1.0, 1.0]:
			var ex := center.x + sx * ex_off
			c.draw_line(Vector2(ex - 2.6 * sc * sx, center.y - 2.6 * sc), Vector2(ex + 2.2 * sc * sx, center.y), col, 2.0 * sc, true)
			c.draw_line(Vector2(ex + 2.2 * sc * sx, center.y), Vector2(ex - 2.6 * sc * sx, center.y + 2.6 * sc), col, 2.0 * sc, true)
		c.draw_arc(center + Vector2(0.0, 5.2 * sc), 2.8 * sc, PI * 1.1, PI * 1.9, 10, col, 1.5 * sc, true)
		return
	var use_happy := (expr == "happy") or (eye == 1 and expr != "focus" and expr != "blink")
	var use_focus := (expr == "focus") or (eye == 2 and expr != "happy" and expr != "blink")
	var use_star := (eye == 3 and not use_happy and not use_focus and expr != "blink")
	if expr == "blink" or (blink > 0.55 and not use_happy):
		for sx: float in [-1.0, 1.0]:
			var ex := center.x + sx * ex_off
			c.draw_line(Vector2(ex - 2.6 * sc, center.y + 0.4 * sc), Vector2(ex + 2.6 * sc, center.y + 0.4 * sc), col, 1.8 * sc, true)
	elif use_happy:
		for sx: float in [-1.0, 1.0]:
			var ex := center.x + sx * ex_off
			var pts := PackedVector2Array([
				Vector2(ex - 3.0 * sc, center.y + 1.0 * sc),
				Vector2(ex, center.y - 2.6 * sc),
				Vector2(ex + 3.0 * sc, center.y + 1.0 * sc),
			])
			c.draw_polyline(pts, col, 2.1 * sc, true)
		c.draw_arc(center + Vector2(0.0, 2.6 * sc), 3.1 * sc, 0.25, PI - 0.25, 10, col, 1.5 * sc, true)
		return
	elif use_star:
		var pulse := 1.0 + 0.14 * sin(t * 7.0)
		for sx: float in [-1.0, 1.0]:
			var ex := center.x + sx * ex_off
			var r1 := 3.6 * sc * pulse
			var r2 := 1.3 * sc * pulse
			var pts := PackedVector2Array()
			for k in 8:
				var a := float(k) * PI * 0.25
				var rr := r1 if k % 2 == 0 else r2
				pts.append(Vector2(ex + cos(a) * rr, center.y + sin(a) * rr))
			c.draw_circle(Vector2(ex, center.y), r1 * 1.1, glow)
			c.draw_colored_polygon(pts, col)
			c.draw_circle(Vector2(ex, center.y), 1.1 * sc, bright)
	else:
		var ey_h := maxf(1.0, 3.6 * sc * (1.0 - blink * 0.85))
		for sx: float in [-1.0, 1.0]:
			var ex := center.x + sx * ex_off
			c.draw_circle(Vector2(ex, center.y), 4.2 * sc, glow)
			c.draw_rect(Rect2(ex - 2.3 * sc, center.y - ey_h, 4.6 * sc, ey_h * 2.0), col)
			c.draw_circle(Vector2(ex, center.y - ey_h + 1.2 * sc), 2.2 * sc, col)
			c.draw_circle(Vector2(ex, center.y + ey_h - 1.2 * sc), 2.2 * sc, col)
			c.draw_circle(Vector2(ex - 0.8 * sc, center.y - ey_h * 0.45), 1.0 * sc, bright)
			if use_focus:
				c.draw_colored_polygon(PackedVector2Array([
					Vector2(ex - 3.0 * sc, center.y - ey_h - 1.2 * sc),
					Vector2(ex + 3.0 * sc, center.y - ey_h - 1.2 * sc),
					Vector2(ex + sx * 3.0 * sc, center.y - ey_h + 2.2 * sc),
				]), VISOR_DARK * tint)
	if use_focus:
		c.draw_line(center + Vector2(-2.5 * sc, 5.2 * sc), center + Vector2(2.5 * sc, 5.2 * sc), col, 1.5 * sc, true)
	else:
		c.draw_arc(center + Vector2(0.0, 3.0 * sc), 3.0 * sc, 0.28, PI - 0.28, 10, col, 1.5 * sc, true)


static func _draw_leg(c: CanvasItem, space: Transform2D, hip: Vector2, foot: Vector2, sole_pitch: float, coat: int, tint: Color) -> void:
	# Knee bends cleanly forward (+X in right-facing space -> bend_sign = -1 in Y-down screen coords!)
	var knee := _solve_2bone_ik(hip, foot, L_THIGH, L_SHIN, -1.0)
	var thigh_rot := (knee - hip).angle() - THIGH_REST
	var shin_rot := (foot - knee).angle() - BOOT_REST + sole_pitch * 0.35
	var t_tex := coat_tex(TEX_LEG_THIGH, coat, "leg_thigh")
	var b_tex := coat_tex(TEX_LEG_BOOT, coat, "leg_boot")
	_draw_part_piv(c, space, t_tex, hip, thigh_rot, Vector2(24.0, 18.0), LEG_S, tint)
	_draw_part_piv(c, space, b_tex, knee, shin_rot, Vector2(38.0, 19.0), LEG_S, tint)


static func _draw_arm(c: CanvasItem, space: Transform2D, shoulder: Vector2, hand: Vector2, coat: int, tint: Color, bend_sign := 1.0) -> float:
	# bend_sign = +1 bends elbow cleanly DOWN/BACK (+Y/+X natural elbow flexion, NEVER hyperextending backward!)
	var elbow := _solve_2bone_ik(shoulder, hand, L_ARM_UP, L_ARM_FORE, bend_sign)
	var up_rot := (elbow - shoulder).angle() - ARM_UP_REST
	var fore_rot := (hand - elbow).angle() - ARM_FORE_REST
	var u_tex := coat_tex(TEX_ARM_UP, coat, "arm_up")
	var f_tex := coat_tex(TEX_ARM_FORE, coat, "arm_fore")
	_draw_part_piv(c, space, u_tex, shoulder, up_rot, Vector2(38.0, 26.0), ARM_S, tint)
	_draw_part_piv(c, space, f_tex, elbow, fore_rot, Vector2(36.0, 22.0), ARM_S, tint)
	return (hand - elbow).angle()


static func _draw_jetpack(c: CanvasItem, space: Transform2D, torso_xf: Transform2D, coat: int, jetting: bool, t: float, tint: Color) -> void:
	var j_tex := coat_tex(TEX_JETPACK, coat, "jetpack")
	var jet_xf := torso_xf * Transform2D(-0.08, Vector2(-15.5, -18.0))
	if jetting:
		c.draw_set_transform_matrix(space * jet_xf)
		for nx: float in [-4.5, 10.5]:
			var fl := 24.0 + 9.0 * sin(t * 36.0 + nx)
			var w := 5.2 + 1.2 * cos(t * 28.0 + nx)
			var np := Vector2(nx, 14.5)
			c.draw_circle(np + Vector2(0.0, 7.0), 10.0, Color("ff9e42", 0.28))
			c.draw_colored_polygon(PackedVector2Array([
				np + Vector2(-w, 0.0), np + Vector2(w, 0.0), np + Vector2(0.0, fl)
			]), Color("ff7a30", 0.94))
			c.draw_colored_polygon(PackedVector2Array([
				np + Vector2(-w * 0.56, 0.0), np + Vector2(w * 0.56, 0.0), np + Vector2(0.0, fl * 0.66)
			]), Color("72f6ff", 0.96))
			c.draw_circle(np + Vector2(0.0, fl * 0.28), 2.5, Color("ffffff", 0.94))
	_draw_part_piv(c, space * jet_xf, j_tex, Vector2.ZERO, 0.0, Vector2(48.0, 66.0), JET_S, tint)


static func _draw_slash_arc(c: CanvasItem, space: Transform2D, origin: Vector2, aim: float, swing: float) -> void:
	if swing < 0.14 or swing > 0.74:
		return
	var u := clampf((swing - 0.14) / 0.60, 0.0, 1.0)
	var alpha := sin(u * PI) * 0.92
	var a_start := aim - 1.55 + u * 0.65
	var a_end := aim - 1.35 + minf(1.0, u * 1.45) * 2.85
	var segs := 14
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var mid := PackedVector2Array()
	for i in range(segs + 1):
		var f := float(i) / float(segs)
		var ang := lerpf(a_start, a_end, f)
		var taper := sin(f * PI)
		var r_out := 48.0 + 4.0 * taper
		var r_in := r_out - (14.5 * taper)
		outer.append(origin + Vector2.from_angle(ang) * r_out)
		inner.append(origin + Vector2.from_angle(ang) * r_in)
		mid.append(origin + Vector2.from_angle(ang) * lerpf(r_in, r_out, 0.62))
	var poly := PackedVector2Array()
	poly.append_array(outer)
	for i in range(segs, -1, -1):
		poly.append(inner[i])
	c.draw_set_transform_matrix(space)
	c.draw_colored_polygon(poly, Color("6cf5eb", alpha * 0.42))
	c.draw_polyline(outer, Color("fff6d6", alpha * 0.95), 3.4, true)
	c.draw_polyline(mid, Color("ff9e4c", alpha * 0.72), 2.2, true)


## Main unified gameplay draw call (Camp, Dive, Outfit previews, Title Night Market).
## Preserves EXACT constant height & character style across EVERY action!
static func draw(canvas: CanvasItem, p: Vector2, t: float, facing: int, action: String, gear: String, size: float, aim: float, look: int, swing: float = -1.0, clip_phase: float = -1.0) -> void:
	var pose := _pose(action, gear)
	if pose == "cook":
		draw_kitchen_chef(canvas, p, t, look, true, RIG_TO_LOGICAL * size)
		return
	look = clampi(look, 0, 95)
	var coat := look / 16
	var hat := (look / 4) % 4
	var eye := look % 4
	var dir := -1.0 if facing < 0 else 1.0
	var base_p := (p * 3.0).round() / 3.0
	var s := RIG_TO_LOGICAL * size
	var space := Transform2D(0.0, Vector2(dir * s, s), 0.0, base_p)

	var tint := Color.WHITE
	var far_tint := Color(0.84, 0.85, 0.92, 1.0)
	var breath := sin(t * 2.8)
	# Grounded, planted idle stance: hip strictly inside 2-bone reach so BOTH boot soles
	# sit 100% flat & flush on y = 0 (zero floating gap above shadow) with natural relaxed arms!
	var hip_y := -25.6 + breath * 0.45
	var hip_x := 0.0
	var torso_rot := breath * 0.012
	var head_rot := -breath * 0.010
	var apron_sway := sin(t * 2.0) * 0.85
	var hat_lag := -torso_rot * 0.65
	var gaze := Vector2(0.35, 0.0)
	var expr := "normal"

	var foot_far := Vector2(6.2, 0.0)
	var foot_near := Vector2(-6.2, 0.0)
	var pitch_far := 0.0
	var pitch_near := 0.0
	var hand_far := Vector2(16.0, -21.5 + breath * 0.55)
	var hand_near := Vector2(-15.0, -20.5 + breath * 0.55)
	var arm_bend_far := 1.0
	var arm_bend_near := 1.0

	var is_walking := pose in ["walk", "walk_free"]
	var is_air := pose in ["jump", "jump_free", "jet", "fall", "swim"]
	var is_slashing := action == "shoot" and gear == "blade" and swing >= 0.0
	var is_digging := action == "dig"
	var is_ranged := action in ["shoot", "aim", "reload"] and (gear == "pulse" or gear in Weapons.TOOLS)
	var show_tool := gear != "none" and not pose in ["walk_free", "jump_free", "empty", "climb", "wave"]
	var tool_angle := clampf(aim, -PI * 0.5, PI * 0.5)
	var recoil := 0.0

	if is_walking:
		var u := fposmod(clip_phase, 1.0) if clip_phase >= 0.0 else fposmod(t * 1.65, 1.0)
		var ph := u * TAU
		var s_near := sin(ph)
		var s_far := sin(ph + PI)
		var lift_near := maxf(0.0, -cos(ph))
		var lift_far := maxf(0.0, -cos(ph + PI))
		foot_near = Vector2(s_near * 13.0, -lift_near * 7.2)
		foot_far = Vector2(s_far * 13.0, -lift_far * 7.2)
		pitch_near = -cos(ph) * 0.26
		pitch_far = -cos(ph + PI) * 0.26
		hip_y = -25.4 - absf(sin(ph)) * 1.8
		torso_rot = 0.08 + sin(ph) * 0.032
		head_rot = -0.045 + sin(ph * 2.0) * 0.022
		apron_sway = -3.4 - sin(ph) * 2.5
		hat_lag = -0.08 - sin(ph) * 0.055
		hand_near = Vector2(-4.0 - s_near * 12.5, -26.0 - absf(s_near) * 2.5)
		hand_far = Vector2(8.0 - s_far * 11.5, -26.5 - absf(s_far) * 2.5)
	elif is_air:
		var flutter := sin(t * (14.0 if pose == "jet" else 5.5))
		hip_y = -29.0 + flutter * 1.1
		torso_rot = 0.14 if pose == "jet" else (0.10 if pose == "fall" else 0.06)
		head_rot = -0.08
		apron_sway = -5.5 + flutter * 1.6
		hat_lag = -0.14 + flutter * 0.05
		foot_near = Vector2(-9.5, -5.5 + flutter * 1.5)
		foot_far = Vector2(8.5, -8.0 - flutter * 1.5)
		pitch_near = 0.35
		pitch_far = 0.25
		hand_near = Vector2(-15.0, -34.0 + flutter * 1.8)
		hand_far = Vector2(18.0, -36.0 - flutter * 1.8)
		if pose == "jet":
			expr = "focus"
	elif pose == "climb":
		var uc := fposmod(clip_phase, 1.0) if clip_phase >= 0.0 else fposmod(t * 1.5, 1.0)
		var pc := uc * TAU
		var alt := sin(pc)
		hip_y = -26.5 + absf(alt) * 2.2
		torso_rot = alt * 0.05
		foot_near = Vector2(-5.0, -4.0 - maxf(0.0, alt) * 8.0)
		foot_far = Vector2(6.0, -4.0 - maxf(0.0, -alt) * 8.0)
		hand_near = Vector2(-2.0, -54.0 - maxf(0.0, -alt) * 14.0)
		hand_far = Vector2(12.0, -54.0 - maxf(0.0, alt) * 14.0)
		arm_bend_near = -1.0
		arm_bend_far = -1.0
	elif pose == "land":
		var ul := clampf(clip_phase, 0.0, 1.0) if clip_phase >= 0.0 else 0.35
		var drop := sin(ul * PI)
		hip_y = -25.6 + drop * 6.2
		torso_rot = drop * 0.14
		hat_lag = drop * 0.16
		foot_near = Vector2(-8.2, 0.0)
		foot_far = Vector2(8.2, 0.0)
		hand_near = Vector2(-16.5, -22.0 + drop * 4.0)
		hand_far = Vector2(18.5, -23.0 + drop * 4.0)
	elif pose == "hurt":
		hip_y = -26.0
		hip_x = -3.0
		torso_rot = -0.22
		head_rot = -0.18
		hat_lag = 0.22
		expr = "hurt"
		tint = Color(1.65, 1.38, 1.38, 1.0)
		far_tint = Color(1.42, 1.18, 1.20, 1.0)
		hand_near = Vector2(-18.0, -42.0)
		hand_far = Vector2(16.0, -46.0)
	elif pose == "wave":
		expr = "happy"
		var wv := sin(t * 9.5)
		hand_far = Vector2(22.0 + wv * 6.0, -64.0 + absf(wv) * 3.0)
		arm_bend_far = 1.0
		head_rot = 0.06 * wv

	# Weapon / Drill / Cleaver upper-body overrides — SAME constant body & scale!
	var weapon_hand := Vector2.ZERO
	var draw_cleaver := false
	var draw_drill := false
	var draw_gun := false
	if is_slashing:
		expr = "focus"
		var su := clampf(swing, 0.0, 1.0)
		var slash_ang := tool_angle
		if su < 0.20:
			var wu := su / 0.20
			torso_rot -= wu * 0.16
			head_rot += wu * 0.08
			slash_ang = tool_angle - 1.55 * wu
			weapon_hand = Vector2(-4.0 - wu * 8.0, -54.0 - wu * 10.0)
		elif su < 0.62:
			var au := smoothstep(0.20, 0.62, su)
			torso_rot += lerpf(-0.16, 0.20, au)
			hip_x += sin(au * PI) * 4.0
			apron_sway -= sin(au * PI) * 5.0
			slash_ang = lerpf(tool_angle - 1.55, tool_angle + 1.38, au)
			weapon_hand = Vector2(2.0, -44.0) + Vector2.from_angle(slash_ang) * 26.0
		else:
			var ru := (su - 0.62) / 0.38
			torso_rot += lerpf(0.20, 0.0, ru)
			slash_ang = lerpf(tool_angle + 1.38, tool_angle - 0.35, ru)
			weapon_hand = Vector2(2.0, -44.0) + Vector2.from_angle(slash_ang) * lerpf(26.0, 20.0, ru)
		hand_near = weapon_hand
		hand_far = Vector2(14.0, -32.0) - Vector2.from_angle(slash_ang) * 6.0
		tool_angle = slash_ang
		draw_cleaver = true
		gaze = Vector2.from_angle(clampf(aim, -1.0, 1.0)) * 0.9
	elif is_digging or (show_tool and gear == "drill"):
		var vib := sin(t * 48.0) * (1.4 if is_digging else 0.0)
		if is_digging:
			expr = "focus"
			torso_rot += clampf(tool_angle, -0.5, 0.5) * 0.14
		else:
			tool_angle = 0.12 + 0.04 * sin(t * 4.0)
		var dir_v := Vector2.from_angle(tool_angle)
		weapon_hand = Vector2(6.0, -42.0) + dir_v * (16.0 - vib)
		hand_near = weapon_hand
		hand_far = weapon_hand + dir_v * 7.5 + Vector2(0.0, -2.5)
		draw_drill = true
		gaze = dir_v * 0.85
	elif is_ranged or (show_tool and (gear == "pulse" or gear in Weapons.TOOLS)):
		if action == "shoot" and swing >= 0.0:
			expr = "focus"
			var kick: float = {"pulse": 4.2, "scatter": 7.5, "lance": 6.5, "arc": 3.0}.get(gear, 4.0)
			recoil = kick * maxf(0.0, 1.0 - swing * 2.4)
			tool_angle -= recoil * 0.025
		elif action not in ["aim", "reload"]:
			tool_angle = 0.12 + 0.03 * sin(t * 4.0)
		var dir_v := Vector2.from_angle(tool_angle)
		weapon_hand = Vector2(5.0, -43.0) + dir_v * (15.5 - recoil)
		hand_near = weapon_hand
		hand_far = weapon_hand + dir_v * 11.0
		draw_gun = true
		gaze = dir_v * 0.85
	elif show_tool and gear == "blade":
		tool_angle = -0.45 + 0.04 * sin(t * 4.0)
		weapon_hand = Vector2(18.0, -38.0 + breath * 0.8)
		hand_near = weapon_hand
		draw_cleaver = true

	# Compute articulated torso & head transforms
	var torso_xf := Transform2D(torso_rot, Vector2(hip_x, hip_y))
	var neck_pos := torso_xf * Vector2(1.5, -31.5)
	var head_xf := Transform2D(torso_rot * 0.45 + head_rot, neck_pos)
	var hip_far := torso_xf * Vector2(5.6, -1.0)
	var hip_near := torso_xf * Vector2(-5.6, -1.0)
	var sh_far := torso_xf * Vector2(9.5, -24.5)
	var sh_near := torso_xf * Vector2(-10.5, -24.5)

	# 1. Jetpack behind torso
	_draw_jetpack(canvas, space, torso_xf, coat, pose == "jet", t, tint)
	# 2. Far leg + Far arm
	_draw_leg(canvas, space, hip_far, foot_far, pitch_far, coat, far_tint)
	_draw_arm(canvas, space, sh_far, hand_far, coat, far_tint, arm_bend_far)
	# 3. Near leg
	_draw_leg(canvas, space, hip_near, foot_near, pitch_near, coat, tint)
	# 4. Torso + Canvas Apron with Live2D 2.5D breathing & apron-hem sway mesh
	var t_tex := coat_tex(TEX_TORSO, coat, "torso")
	_draw_torso_mesh(canvas, space, t_tex, torso_xf, breath * 0.85, apron_sway, tint)
	# 5. Head + Live animated cyan visor + single swappable Hat
	draw_head_and_hat(canvas, space, head_xf, coat, hat, eye, t, gaze, expr, hat_lag, tint)
	# 6. Held tool/weapon (sandwiched cleanly with near arm!)
	if draw_cleaver:
		_draw_part_piv(canvas, space, TEX_CLEAVER, weapon_hand, tool_angle + 0.74, Vector2(28.0, 86.0), 0.30, tint)
		if is_slashing:
			_draw_slash_arc(canvas, space, torso_xf * Vector2(4.0, -18.0), aim, swing)
	elif draw_drill:
		_draw_part_piv(canvas, space, TEX_DRILL, weapon_hand, tool_angle, Vector2(40.0, 74.0), 0.255, tint)
		if is_digging:
			var tip := weapon_hand + Vector2.from_angle(tool_angle) * 26.5
			canvas.draw_set_transform_matrix(space)
			var sc := Color("6cf5ff") if posmod(floori(t * 22.0), 2) == 0 else Color("ffd86b")
			canvas.draw_circle(tip, 6.2, Color(sc, 0.42))
			canvas.draw_rect(Rect2(tip.x - 5.5, tip.y - 1.2, 11.0, 2.4), sc)
			canvas.draw_rect(Rect2(tip.x - 1.2, tip.y - 5.5, 2.4, 11.0), sc)
			canvas.draw_circle(tip, 2.2, Color("fffbe6"))
	elif draw_gun:
		var gun_xf := space * Transform2D(tool_angle, weapon_hand) * Transform2D(0.0, Vector2(0.82, 0.82), 0.0, Vector2.ZERO)
		canvas.draw_set_transform_matrix(gun_xf)
		var su := clampf(swing, 0.0, 1.0) if swing >= 0.0 else 0.0
		if gear == "pulse":
			canvas.draw_rect(Rect2(-8, -9, 34, 13), INK)
			canvas.draw_rect(Rect2(-6, -7, 30, 9), Color("46536b"))
			canvas.draw_rect(Rect2(-4, -8, 16, 4), Color("e6744c"))
			canvas.draw_rect(Rect2(-2, -7, 12, 1.5), Color("ffbe86"))
			canvas.draw_rect(Rect2(2, -4, 20, 3.5), CYAN)
			canvas.draw_rect(Rect2(4, -3.5, 16, 1.5), CYAN_GLOW)
			canvas.draw_rect(Rect2(24, -7, 10, 7), INK)
			canvas.draw_rect(Rect2(25, -5.5, 8, 4), Color("7f94b0"))
			canvas.draw_rect(Rect2(31, -6.5, 3, 6), Color("eab258"))
			canvas.draw_rect(Rect2(-4, 2, 7, 9), INK)
			canvas.draw_rect(Rect2(-3, 2, 5, 7), Color("39445a"))
		else:
			Weapons.hand(canvas, gear, su if action == "shoot" else -1.0)
			if action == "reload":
				Weapons.cycle(canvas, gear, su)
		if action == "shoot" and swing >= 0.0 and swing < 0.38:
			var mp: Vector2 = Weapons.MUZZLE.get(gear, Vector2(36, -3))
			var fc: Color = Weapons.FLASH.get(gear, CYAN)
			var r := 7.0 * (1.0 - swing / 0.38)
			canvas.draw_circle(mp, r * 1.4, Color(fc, 0.48))
			canvas.draw_circle(mp, r * 0.7, Color("fffce8", 0.92))
	# 7. Near arm in foreground gripping the tool cleanly
	_draw_arm(canvas, space, sh_near, hand_near, coat, tint, arm_bend_near)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


## Draw a compact gloved finger-wrap cap over a tool handle so the spatula/wok stays
## visually welded INSIDE Chef's hand (dual-layer grip).
static func _draw_grip_fingers(c: CanvasItem, space: Transform2D, hand_pos: Vector2, rot: float, tint := Color.WHITE) -> void:
	c.draw_set_transform_matrix(space * Transform2D(rot, hand_pos))
	c.draw_circle(Vector2(0.0, 0.0), 4.6, INK * tint)
	c.draw_circle(Vector2(0.0, 0.0), 3.4, Color("5c667a") * tint)
	c.draw_circle(Vector2(-0.8, -0.8), 1.6, Color("9cb0c8") * tint)


## Rich 60fps Live2D Skeletal Master Wok Choreography for the Night Diner!
## Mathematically welds left hand onto the wok handle & right hand around the wooden spatula:
## Phase 1: Figure-8 sizzling stir-fry with spatula blade actively folding food inside wok
## Phase 2: Dynamic dip + upward Wok-Toss with parabolic flying colorful ingredients & wok hei flame
## Phase 3: Cushioned wok catch & sizzling spice-shimmer fold
## Phase 4: Proud aroma check & happy nod!
static func draw_kitchen_chef(canvas: CanvasItem, base_pos: Vector2, t: float, look: int, cooking: bool, scale_px := 1.48) -> void:
	look = clampi(look, 0, 95)
	var coat := look / 16
	var hat := (look / 4) % 4
	var eye := look % 4
	var s := scale_px
	var space := Transform2D(0.0, Vector2(s, s), 0.0, base_pos)

	var cycle := fposmod(t, 6.4)
	var breath := sin(t * 3.0)
	var hip_y := -26.0 + breath * 0.6
	var torso_rot := breath * 0.018
	var head_rot := sin(t * 1.6) * 0.025
	var hat_lag := -torso_rot * 0.75
	var apron_sway := sin(t * 2.4) * 1.1
	var gaze := Vector2(0.60, 0.14)
	var expr := "normal"

	# Wok sits clearly to Chef's RIGHT above the wooden counter (x ≈ +42, y ≈ -36)
	var wok_pos := Vector2(42.0, -36.0)
	var wok_rot := 0.04
	var hand_near := Vector2(20.0, -48.0)
	# Spatula sprite points blade at -45 deg (-0.785 rad); blade_ang is world direction of spatula blade!
	var blade_ang := 0.85
	var toss_u := -1.0
	var flare := 0.0
	var season_u := -1.0
	var sizzle_mix := 0.0

	if cooking:
		if cycle < 2.0:
			# Phase 1: Rhythmic figure-8 stir-fry inside the sizzling wok!
			var stir := t * 7.8
			sizzle_mix = 1.0
			hip_y = -26.0 + sin(stir) * 1.5
			torso_rot = 0.06 + sin(stir * 0.5) * 0.032
			wok_pos = Vector2(42.0 + cos(stir) * 2.2, -36.0 + sin(stir) * 1.2)
			wok_rot = 0.04 + sin(stir) * 0.055
			# Right hand orbits smoothly above left rim, aiming wooden spatula blade straight into wok bowl!
			hand_near = wok_pos + Vector2(-14.0 + cos(stir) * 4.5, -18.0 + sin(stir * 2.0) * 2.2)
			var bowl_pt := wok_pos + Vector2(3.5 + sin(stir) * 5.0, -2.5)
			blade_ang = (bowl_pt - hand_near).angle()
			gaze = Vector2(0.88, 0.24)
			flare = 0.58 + 0.22 * sin(t * 15.0)
		elif cycle < 3.6:
			# Phase 2: Anticipation Dip -> Energetic Upward Wok-Toss -> Smooth Catch!
			var u := (cycle - 2.0) / 1.6
			var dip := sin(clampf(u / 0.24, 0.0, 1.0) * PI) if u < 0.24 else 0.0
			var flick := sin(clampf((u - 0.18) / 0.34, 0.0, 1.0) * PI) if (u >= 0.18 and u < 0.52) else 0.0
			var catch_dip := sin(clampf((u - 0.74) / 0.24, 0.0, 1.0) * PI) if (u >= 0.74 and u < 0.98) else 0.0
			hip_y = -26.0 + (dip + catch_dip * 0.7) * 4.2 - flick * 3.5
			torso_rot = 0.07 + dip * 0.09 - flick * 0.14 + catch_dip * 0.06
			hat_lag = dip * 0.13 - flick * 0.20 + catch_dip * 0.10
			apron_sway = -3.2 * flick + 2.0 * dip
			wok_pos = Vector2(42.0 + flick * 3.8 - catch_dip * 1.5, -36.0 + dip * 3.6 - flick * 10.5 + catch_dip * 3.0)
			wok_rot = 0.04 + dip * 0.10 - flick * 0.34 + catch_dip * 0.12
			# Right hand lifts spatula gracefully aside while watching the tossing food arc!
			hand_near = Vector2(18.0 + flick * 5.0, -52.0 - flick * 9.0 + dip * 3.0)
			blade_ang = lerpf(0.35, -0.58, flick)
			if u >= 0.22 and u <= 0.92:
				toss_u = (u - 0.22) / 0.70
				head_rot = -0.24 * sin(toss_u * PI)
				gaze = Vector2(0.82, -0.78 * sin(toss_u * PI))
			if u > 0.72:
				expr = "happy"
			flare = 0.92 * flick + 0.42
		elif cycle < 5.0:
			# Phase 3: Folding stir & golden seasoning sparkle!
			var u := (cycle - 3.6) / 1.4
			var shake := sin(u * PI * 5.0)
			sizzle_mix = 0.85
			hip_y = -26.0 + sin(u * PI * 2.0) * 1.2
			torso_rot = 0.05 + shake * 0.024
			wok_pos = Vector2(42.0 + shake * 1.4, -36.0 + absf(shake) * 1.1)
			wok_rot = 0.03 + shake * 0.05
			hand_near = wok_pos + Vector2(-13.0 + shake * 4.0, -19.5 + absf(shake) * 2.2)
			var bowl_pt := wok_pos + Vector2(2.5 - shake * 4.0, -3.0)
			blade_ang = (bowl_pt - hand_near).angle()
			season_u = u
			gaze = Vector2(0.84, 0.18)
			flare = 0.64 + 0.24 * sin(t * 18.0)
		else:
			# Phase 4: Proud Aroma Check & Cheerful Smile!
			var u := (cycle - 5.0) / 1.4
			var nod := sin(u * PI * 2.0)
			expr = "happy"
			hip_y = -26.0 - absf(nod) * 1.6
			torso_rot = -0.03 + nod * 0.035
			head_rot = nod * 0.09
			hat_lag = -nod * 0.13
			wok_pos = Vector2(42.0, -36.0)
			wok_rot = 0.02
			hand_near = Vector2(20.0 + nod * 2.5, -54.0 - absf(nod) * 3.5)
			blade_ang = -0.45 + nod * 0.18
			gaze = Vector2(0.42, -0.08)
			flare = 0.36
	else:
		# Cozy idle behind counter: warm gaze toward guests, spatula held relaxed near stove
		var sway := sin(t * 2.1)
		torso_rot = sway * 0.024
		head_rot = sin(t * 1.2) * 0.05
		gaze = Vector2(sin(t * 0.9) * 0.65, 0.05)
		hand_near = Vector2(9.0 + sway * 2.0, -34.0 + breath * 1.0)
		blade_ang = -0.45 + sway * 0.10

	# Mathematically lock Chef's far (left) hand onto the EXACT rotated wooden wok handle grip!
	var wok_xf := Transform2D(wok_rot, wok_pos)
	var hand_far := wok_xf * Vector2(-15.5, -10.8) if cooking else Vector2(22.0, -36.0 + breath * 1.0)
	var spat_rot := blade_ang + 0.785398

	var torso_xf := Transform2D(torso_rot, Vector2(0.0, hip_y))
	var neck_pos := torso_xf * Vector2(1.5, -31.5)
	var head_xf := Transform2D(torso_rot * 0.45 + head_rot, neck_pos)
	var sh_far := torso_xf * Vector2(9.5, -24.5)
	var sh_near := torso_xf * Vector2(-10.5, -24.5)
	var far_tint := Color(0.86, 0.87, 0.94, 1.0)

	# 1. Smooth radial stove burner glow & crisp flame tongues STRICTLY UNDER the wok
	if cooking:
		canvas.draw_set_transform_matrix(space)
		var burner := Vector2(44.0, -25.5)
		var gr := 26.0 * (1.0 + flare * 0.25)
		canvas.draw_texture_rect(SOFT_GLOW, Rect2(burner - Vector2(gr, gr), Vector2(gr * 2.0, gr * 2.0)), false, Color("ff9e42", 0.38 + flare * 0.22))
		for i in 5:
			var fx := burner.x - 10.0 + float(i) * 5.0
			var fh := (6.5 + 4.8 * flare) * (0.75 + 0.35 * sin(t * 20.0 + float(i) * 1.7))
			canvas.draw_colored_polygon(PackedVector2Array([
				Vector2(fx - 2.6, burner.y + 1.5), Vector2(fx + 2.6, burner.y + 1.5), Vector2(fx, burner.y + 1.5 - fh)
			]), Color("ff6c2b", 0.88))
			canvas.draw_colored_polygon(PackedVector2Array([
				Vector2(fx - 1.3, burner.y + 1.5), Vector2(fx + 1.3, burner.y + 1.5), Vector2(fx, burner.y + 1.5 - fh * 0.56)
			]), Color("fff09a", 0.94))

	# 2. Jetpack behind torso + Far arm welded to the wok handle!
	_draw_jetpack(canvas, space, torso_xf, coat, false, t, Color.WHITE)
	_draw_arm(canvas, space, sh_far, hand_far, coat, far_tint, 1.0)

	# 3. Torso + Canvas Apron with Live2D 2.5D breathing & sway
	var t_tex := coat_tex(TEX_TORSO, coat, "torso")
	_draw_torso_mesh(canvas, space, t_tex, torso_xf, breath * 0.9, apron_sway, Color.WHITE)

	# 4. Head + Animated Live2D Cyan Eyes + Swappable Hat with spring bounce
	draw_head_and_hat(canvas, space, head_xf, coat, hat, eye, t, gaze, expr, hat_lag, Color.WHITE)

	# 5. Cast-iron Wok + sizzling food inside rim + flying wok-toss morsels + wok hei flame!
	if cooking:
		_draw_part_piv(canvas, space, TEX_WOK, wok_pos, wok_rot, Vector2(68.0, 56.0), 0.34, Color.WHITE, true)
		# Gripped left fingers wrapped cleanly over the wok handle end!
		_draw_grip_fingers(canvas, space, hand_far, wok_rot, far_tint)
		# Sizzling colorful food bits bubbling inside the wok during stir-fry!
		if sizzle_mix > 0.1 and toss_u < 0.0:
			canvas.draw_set_transform_matrix(space * wok_xf)
			var bits := [Color("ff7a52"), Color("82e872"), Color("ffd864"), Color("ff9eb8")]
			for b in 4:
				var bx := -5.0 + float(b) * 3.8 + sin(t * 9.0 + float(b) * 1.9) * 2.4
				var by := -5.0 - absf(sin(t * 11.0 + float(b) * 1.4)) * 3.6
				canvas.draw_circle(Vector2(bx, by), 2.3, INK)
				canvas.draw_circle(Vector2(bx, by), 1.6, bits[b])
		# Soft wok hei flame lick rising from inside the wok rim during high sizzle/toss
		if flare > 0.45:
			canvas.draw_set_transform_matrix(space)
			var w_top := wok_pos + Vector2(3.0, -5.0)
			for i in 3:
				var lx := w_top.x - 6.0 + float(i) * 6.0 + sin(t * 16.0 + float(i)) * 1.5
				var lh := (5.0 + 8.0 * (flare - 0.35)) * (0.7 + 0.3 * sin(t * 22.0 + float(i) * 2.3))
				canvas.draw_colored_polygon(PackedVector2Array([
					Vector2(lx - 2.4, w_top.y), Vector2(lx + 2.4, w_top.y), Vector2(lx, w_top.y - lh)
				]), Color("ff9238", 0.74))
				canvas.draw_colored_polygon(PackedVector2Array([
					Vector2(lx - 1.1, w_top.y), Vector2(lx + 1.1, w_top.y), Vector2(lx, w_top.y - lh * 0.58)
				]), Color("fff5b0", 0.88))
		# Tossed colorful pixel ingredients arcing smoothly out of the wok & caught!
		if toss_u >= 0.0:
			canvas.draw_set_transform_matrix(space)
			var morsel_cols := [Color("ff7a52"), Color("82e872"), Color("ffd864"), Color("ff9eb8"), Color("7ceef0")]
			for m in 5:
				var mu := clampf((toss_u - float(m) * 0.045) / 0.78, 0.0, 1.0)
				if mu <= 0.0 or mu >= 1.0:
					continue
				var arc_h := (26.0 + float(m % 3) * 8.0) * sin(mu * PI)
				var mx := wok_pos.x - 4.0 + float(m - 2) * 4.4 + sin(mu * PI) * float(m - 2) * 1.9
				var my := wok_pos.y - 4.0 - arc_h
				var mc: Color = morsel_cols[m]
				canvas.draw_circle(Vector2(mx, my), 2.9, INK)
				canvas.draw_circle(Vector2(mx, my), 2.1, mc)
				canvas.draw_circle(Vector2(mx - 0.6, my - 0.6), 0.85, Color("fffbe6"))
		# Golden seasoning shimmer sparkles in Phase 3
		if season_u >= 0.0:
			canvas.draw_set_transform_matrix(space)
			for sp in 6:
				var su := fposmod(season_u * 2.2 + float(sp) * 0.17, 1.0)
				var sp_p := wok_pos + Vector2(-8.0 + float(sp) * 3.2 + sin(su * 8.0) * 2.0, -24.0 + su * 20.0)
				var sa := sin(su * PI) * 0.9
				canvas.draw_circle(sp_p, 1.5, Color("ffe87a", sa))
		# Fragrant soft translucent steam curls rising cleanly above the wok
		canvas.draw_set_transform_matrix(space)
		for st in 4:
			var su := fposmod(t * 0.65 + float(st) * 0.25, 1.0)
			var sp_p := wok_pos + Vector2(-4.0 + float(st - 1) * 4.5 + sin(su * 6.0 + float(st)) * 3.5, -9.0 - su * 36.0)
			var sr := 2.4 + su * 4.2
			canvas.draw_circle(sp_p, sr, Color("fff2d8", 0.30 * (1.0 - su)))

	# 6. Dual-layer gripped wooden spatula: Near arm behind -> Spatula handle welded at hand_near -> Gripped finger cap on top!
	_draw_arm(canvas, space, sh_near, hand_near, coat, Color.WHITE, 1.0)
	_draw_part_piv(canvas, space, TEX_SPATULA, hand_near, spat_rot, Vector2(26.0, 90.0), 0.265, Color.WHITE)
	_draw_grip_fingers(canvas, space, hand_near, blade_ang, Color.WHITE)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _pose(action: String, gear: String) -> String:
	match action:
		"dig", "shoot", "aim", "reload":
			return "aim"
		"jump", "walk":
			return action + "_free" if gear == "none" else action
		"climb", "cook", "serve", "hurt", "wave", "jet", "swim", "fall", "land":
			return action
	if gear == "none":
		return "empty"
	return "stand" if gear == "drill" else "aim"
