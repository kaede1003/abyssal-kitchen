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
const TEX_ARM_FORE_WRIST: Texture2D = preload("res://game/art/v23/chef/rig/arm_fore_wrist.png")
const TEX_HAND_BACK: Texture2D = preload("res://game/art/v23/chef/rig/hand_grip_back.png")
const TEX_HAND_FRONT: Texture2D = preload("res://game/art/v23/chef/rig/hand_grip_front.png")
const TEX_HAND_SPAT_BACK: Texture2D = preload("res://game/art/v23/chef/rig/hand_spatula_back.png")
const TEX_HAND_SPAT_FRONT: Texture2D = preload("res://game/art/v23/chef/rig/hand_spatula_front.png")
const TEX_HAND_CLEAV_BACK: Texture2D = preload("res://game/art/v23/chef/rig/hand_cleaver_back.png")
const TEX_HAND_CLEAV_FRONT: Texture2D = preload("res://game/art/v23/chef/rig/hand_cleaver_front.png")
const TEX_HAND_WAVE: Texture2D = preload("res://game/art/v23/chef/rig/hand_wave_open.png")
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
const TEX_GUNS := {
	"pulse": preload("res://game/art/v23/chef/rig/tool_pulse.png"),
	"scatter": preload("res://game/art/v23/chef/rig/tool_scatter.png"),
	"lance": preload("res://game/art/v23/chef/rig/tool_lance.png"),
	"arc": preload("res://game/art/v23/chef/rig/tool_arc.png"),
}
# Exact 20px-grid measured [grip_pivot_px, muzzle_tip_px, sprite_scale] for each formal Hi-Bit weapon (160x120)
const GUN_SPECS := {
	"pulse": [Vector2(32.0, 74.0), Vector2(150.0, 38.0), 0.255],
	"scatter": [Vector2(34.0, 72.0), Vector2(148.0, 46.0), 0.280],
	"lance": [Vector2(44.0, 72.0), Vector2(154.0, 52.0), 0.300],
	"arc": [Vector2(32.0, 76.0), Vector2(142.0, 48.0), 0.275],
}

const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")
const TEX_DRILL_SPARKS := [
	preload("res://game/art/v23/vfx/drill_spark_0.png"),
	preload("res://game/art/v23/vfx/drill_spark_1.png"),
	preload("res://game/art/v23/vfx/drill_spark_2.png"),
]
const TEX_MUZZLE_FLASH := [
	preload("res://game/art/v23/vfx/muzzle_flash_0.png"),
	preload("res://game/art/v23/vfx/muzzle_flash_1.png"),
	preload("res://game/art/v23/vfx/muzzle_flash_2.png"),
]
const TEX_WOK_FLAMES := [
	preload("res://game/art/v23/vfx/wok_flame_0.png"),
	preload("res://game/art/v23/vfx/wok_flame_1.png"),
	preload("res://game/art/v23/vfx/wok_flame_2.png"),
]
const TEX_COOK_FOOD := [
	preload("res://game/art/v23/vfx/cook_food_0.png"),
	preload("res://game/art/v23/vfx/cook_food_1.png"),
	preload("res://game/art/v23/vfx/cook_food_2.png"),
]
const RIG_TO_LOGICAL := 0.285
const WALK_STRIDE_HALF := 12.6
const LEG_S := 0.185
const TORSO_S := 0.275
const HEAD_S := 0.360
const JET_S := 0.245
const ARM_S := 0.195
const HAND_S := 0.190
const CLEAV_HAND_S := 0.215
const SPAT_HAND_S := 0.200
const WAVE_HAND_S := 0.195
# Measured fist grip axis in hand_cleaver/spatula (99x69): grip_piv=(67,37), wrist_piv=(6,36.5),
# rod exits thumb-side at -74.56 deg (-1.3013 rad) and pinky-side at +105.44 deg (+1.8403 rad).
const FIST_GRIP_PIV := Vector2(67.0, 37.0)
const FIST_ROD_THUMB_ANG := -1.3013
const FIST_ROD_PINKY_ANG := 1.8403

const L_THIGH := 71.3 * LEG_S
const L_SHIN := 85.2 * LEG_S
const L_ARM_UP := 86.6 * ARM_S
const L_ARM_FORE := 112.0 * ARM_S
const L_ARM_FORE_WRIST := 74.0 * ARM_S

const THIGH_REST := 1.486
const BOOT_REST := 1.499
const ARM_UP_REST := 1.686
const ARM_FORE_REST := 1.494

const CYAN := Color("6cfaf0")
const CYAN_GLOW := Color("d6fffc")
const VISOR_DARK := Color("101e2e")
const INK := Color("261b2d")

# Exact 6 coat palettes matching outfit.gd:
# 0: 日落橘 (#ff762b — original), 1: 潮汐蓝 (#1bb4b2), 2: 树莓粉 (#fa6f99),
# 3: 薄雾紫 (#967cec), 4: 苔叶绿 (#72be52), 5: 蜂蜜黄 (#ffb421)
# Each entry: [target_hue (0..1), sat_mult, val_mult, subtle_ceramic_tint]
const COAT_PALETTES := [
	[],
	[0.498, 1.05, 0.96, Color(0.92, 1.00, 1.00)],
	[0.946, 0.95, 1.04, Color(1.00, 0.95, 0.97)],
	[0.712, 0.88, 1.00, Color(0.96, 0.95, 1.00)],
	[0.292, 0.96, 0.96, Color(0.95, 1.00, 0.95)],
	[0.112, 1.12, 1.08, Color(1.00, 0.99, 0.93)],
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
	var target_h: float = float(pal[0])
	var s_mult: float = float(pal[1])
	var v_mult: float = float(pal[2])
	var shell_tint: Color = pal[3]
	var w := copy.get_width()
	var h := copy.get_height()
	for y in h:
		for x in w:
			var col := copy.get_pixel(x, y)
			if col.a < 0.10:
				continue
			var hh := col.h # 0..1
			var ss := col.s
			var vv := col.v
			# Detect painted Sunset Orange armor/trim plates (pauldrons, ear-cups, cuffs, boot toes, jetpack):
			# Warm orange/coral hue (<= 0.135 or >= 0.93), saturated (>= 0.27), non-outline (>= 0.24)
			var is_orange_armor := (hh <= 0.135 or hh >= 0.93) and ss >= 0.27 and vv >= 0.24 and (col.r > col.b + 0.12)
			if is_orange_armor:
				# Smoothly blend armor paint into the exact selected coat color while preserving crisp pixel highlights & shading!
				var blend := clampf((ss - 0.24) / 0.22, 0.0, 1.0)
				var new_s := clampf(ss * s_mult, 0.24, 0.95)
				var new_v := clampf(vv * v_mult, 0.20, 1.0)
				var painted := Color.from_hsv(target_h, new_s, new_v, col.a)
				copy.set_pixel(x, y, col.lerp(painted, blend))
			elif ss < 0.22 and vv > 0.56:
				# Keep crisp white apron & ivory ceramic pure with only an ultra-subtle harmonious sheen!
				copy.set_pixel(x, y, Color(col.r * shell_tint.r, col.g * shell_tint.g, col.b * shell_tint.b, col.a))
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
		# Pixel-measured circular brass porthole center in hat_1.png (79.5, 69.5) -> local (+8.35, -13.30), rx=7.05, ry=7.85
		var pc := Vector2(8.35, -13.30)
		var rx := 7.05
		var ry := 7.85
		c.draw_set_transform_matrix(space * head_xf * Transform2D(0.0, Vector2(1.0, ry / rx), 0.0, pc))
		c.draw_circle(Vector2.ZERO, rx, Color(VISOR_DARK, 0.94) * tint)
		c.draw_arc(Vector2.ZERO, rx - 0.6, PI * 1.08, PI * 1.62, 12, Color("a2f6fc", 0.48) * tint, 1.1, true)
		c.draw_set_transform_matrix(space * head_xf)
		_draw_visor_eyes(c, pc + gaze * 0.85, 0.54, eye, expr, blink, t, tint)
		return
	var hsz := h_tex.get_size() * HEAD_S
	var hpiv := Vector2(64.0, 96.0) * HEAD_S
	c.draw_texture_rect(h_tex, Rect2(-hpiv, hsz), false, tint)
	# Live visor face right on top of the blank glossy dark visor!
	var visor_c := Vector2(6.2, -13.2) + gaze * 1.8
	_draw_visor_eyes(c, visor_c, 0.94, eye, expr, blink, t, tint)
	# Subtle curved forehead contact shadow right where the reshaped hat hugs the helmet dome
	var hat_tex: Texture2D = TEX_HATS[clampi(hat, 0, 3)]
	var hat_rot := clampf(hat_lag, -0.20, 0.20)
	c.draw_arc(Vector2(1.5, -18.0), 17.5, PI * 1.16, PI * 1.86, 16, Color(INK, 0.28 * tint.a), 2.2, true)
	# Reshaped crown-hugging hats (hollow undersides trimmed cleanly so hats sit ON TOP of head, never in front of face!)
	match hat:
		0: # Chef Toque — curved front band hugs the rounded dome right above the visor
			var hat_xf := head_xf * Transform2D(hat_rot + 0.04, Vector2(0.8, -23.6))
			c.draw_set_transform_matrix(space * hat_xf)
			var sz0 := hat_tex.get_size() * (HEAD_S * 1.06)
			c.draw_texture_rect(hat_tex, Rect2(-sz0.x * 0.52, -sz0.y * 0.84, sz0.x, sz0.y), false, tint)
		2: # Viking horned headband — wraps tightly across the rounded crown above the brow
			var hat_xf := head_xf * Transform2D(hat_rot, Vector2(0.4, -23.4))
			c.draw_set_transform_matrix(space * hat_xf)
			var sz2 := hat_tex.get_size() * (HEAD_S * 1.10)
			c.draw_texture_rect(hat_tex, Rect2(-sz2.x * 0.52, -sz2.y * 0.72, sz2.x, sz2.y), false, tint)
		3: # Starliner captain cap — cap crown sits firmly on dome with glossy visor bill shading the brow
			var hat_xf := head_xf * Transform2D(hat_rot + 0.02, Vector2(1.8, -23.8))
			c.draw_set_transform_matrix(space * hat_xf)
			var sz3 := hat_tex.get_size() * (HEAD_S * 1.10)
			c.draw_texture_rect(hat_tex, Rect2(-sz3.x * 0.45, -sz3.y * 0.78, sz3.x, sz3.y), false, tint)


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
			c.draw_circle(Vector2(ex, center.y), 4.0 * sc, glow)
			if use_focus:
				# Crisp slanted determined glowing cyan eye directly (ZERO opaque dark cover-up triangles!)
				var inner_drop := 2.0 * sc
				var outer_top := center.y - ey_h + 0.2 * sc
				var inner_top := center.y - ey_h + inner_drop
				var top_l := inner_top if sx > 0.0 else outer_top
				var top_r := outer_top if sx > 0.0 else inner_top
				var bot_y := center.y + ey_h - 0.5 * sc
				var poly := PackedVector2Array([
					Vector2(ex - 2.3 * sc, top_l),
					Vector2(ex + 2.3 * sc, top_r),
					Vector2(ex + 2.3 * sc, bot_y - 0.8 * sc),
					Vector2(ex + 1.4 * sc, bot_y + 0.6 * sc),
					Vector2(ex - 1.4 * sc, bot_y + 0.6 * sc),
					Vector2(ex - 2.3 * sc, bot_y - 0.8 * sc),
				])
				c.draw_colored_polygon(poly, col)
				c.draw_circle(Vector2(ex - 0.6 * sc * sx, center.y + 0.2 * sc), 0.9 * sc, bright)
			else:
				c.draw_rect(Rect2(ex - 2.3 * sc, center.y - ey_h, 4.6 * sc, ey_h * 2.0), col)
				c.draw_circle(Vector2(ex, center.y - ey_h + 1.2 * sc), 2.2 * sc, col)
				c.draw_circle(Vector2(ex, center.y + ey_h - 1.2 * sc), 2.2 * sc, col)
				c.draw_circle(Vector2(ex - 0.8 * sc, center.y - ey_h * 0.45), 1.0 * sc, bright)
	if use_focus:
		c.draw_line(center + Vector2(-2.5 * sc, 5.2 * sc), center + Vector2(2.5 * sc, 5.2 * sc), col, 1.5 * sc, true)
	else:
		c.draw_arc(center + Vector2(0.0, 3.0 * sc), 3.0 * sc, 0.28, PI - 0.28, 10, col, 1.5 * sc, true)


static func _draw_leg(c: CanvasItem, space: Transform2D, hip: Vector2, foot: Vector2, sole_pitch: float, coat: int, tint: Color, grounded_flat := false) -> void:
	# Knee bends cleanly forward (+X in right-facing space -> bend_sign = -1 in Y-down screen coords!)
	var knee := _solve_2bone_ik(hip, foot, L_THIGH, L_SHIN, -1.0)
	var thigh_rot := (knee - hip).angle() - THIGH_REST
	var shin_rot := (foot - knee).angle() - BOOT_REST + sole_pitch * 0.35
	if grounded_flat:
		# Keep planted standing boot soles strictly horizontal & flush with the ground (zero tiptoe hover!)
		shin_rot = clampf(shin_rot * 0.18, -0.05, 0.06)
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


static func _clamp_wrist_reach(shoulder: Vector2, target_wrist: Vector2) -> Vector2:
	var diff := target_wrist - shoulder
	var d := diff.length()
	var max_r := (L_ARM_UP + L_ARM_FORE_WRIST) * 0.965
	var min_r := absf(L_ARM_UP - L_ARM_FORE_WRIST) + 1.2
	if d < 0.001:
		return shoulder + Vector2(min_r, 0.0)
	if d > max_r:
		return shoulder + diff * (max_r / d)
	if d < min_r:
		return shoulder + diff * (min_r / d)
	return target_wrist


static func _draw_arm_grip_back(c: CanvasItem, space: Transform2D, shoulder: Vector2, grip_pos: Vector2, grip_rot: float, coat: int, tint: Color, bend_sign := 1.0) -> Vector2:
	# Draws upper arm + clean cuff-ended forearm + closed back palm & locking thumb BEHIND the held tool handle,
	# clamping strictly to reachable IK forearm tip so the wrist NEVER detaches!
	var wrist_off := Vector2.from_angle(grip_rot) * 5.2
	var wrist_pos := _clamp_wrist_reach(shoulder, grip_pos - wrist_off)
	var elbow := _solve_2bone_ik(shoulder, wrist_pos, L_ARM_UP, L_ARM_FORE_WRIST, bend_sign)
	var fore_dir := (wrist_pos - elbow).normalized()
	var actual_wrist := elbow + fore_dir * L_ARM_FORE_WRIST
	var locked_grip := actual_wrist + wrist_off
	var up_rot := (elbow - shoulder).angle() - ARM_UP_REST
	var fore_rot := fore_dir.angle() - ARM_FORE_REST
	var u_tex := coat_tex(TEX_ARM_UP, coat, "arm_up")
	var fw_tex := coat_tex(TEX_ARM_FORE_WRIST, coat, "arm_fore_wrist")
	_draw_part_piv(c, space, u_tex, shoulder, up_rot, Vector2(38.0, 26.0), ARM_S, tint)
	_draw_part_piv(c, space, fw_tex, elbow, fore_rot, Vector2(36.0, 22.0), ARM_S, tint)
	_draw_part_piv(c, space, TEX_HAND_BACK, locked_grip, grip_rot, Vector2(50.0, 52.0), HAND_S, tint)
	return locked_grip


static func _draw_hand_grip_front(c: CanvasItem, space: Transform2D, grip_pos: Vector2, grip_rot: float, tint: Color) -> void:
	# Draws 4 segmented curled mechanical knuckles WRAPPING IN FRONT OF the held tool handle!
	_draw_part_piv(c, space, TEX_HAND_FRONT, grip_pos, grip_rot, Vector2(48.0, 52.0), HAND_S, tint)


static func _draw_arm_cleaver_back(c: CanvasItem, space: Transform2D, shoulder: Vector2, grip_pos: Vector2, fist_rot: float, coat: int, tint: Color, bend_sign := 1.0) -> Vector2:
	# Connects forearm cuff directly to wrist_piv=(6,36.5) of the 99x69 formal hammer-grip fist (grip_piv=67,37).
	var wrist_off := Vector2.from_angle(fist_rot) * (54.0 * CLEAV_HAND_S)
	var wrist_pos := _clamp_wrist_reach(shoulder, grip_pos - wrist_off)
	var elbow := _solve_2bone_ik(shoulder, wrist_pos, L_ARM_UP, L_ARM_FORE_WRIST, bend_sign)
	var fore_dir := (wrist_pos - elbow).normalized()
	var actual_wrist := elbow + fore_dir * L_ARM_FORE_WRIST
	var locked_grip := actual_wrist + wrist_off
	var up_rot := (elbow - shoulder).angle() - ARM_UP_REST
	var fore_rot := fore_dir.angle() - ARM_FORE_REST
	var u_tex := coat_tex(TEX_ARM_UP, coat, "arm_up")
	var fw_tex := coat_tex(TEX_ARM_FORE_WRIST, coat, "arm_fore_wrist")
	var hb_tex := coat_tex(TEX_HAND_CLEAV_BACK, coat, "hand_cleav_back")
	_draw_part_piv(c, space, u_tex, shoulder, up_rot, Vector2(38.0, 26.0), ARM_S, tint)
	_draw_part_piv(c, space, fw_tex, elbow, fore_rot, Vector2(36.0, 22.0), ARM_S, tint)
	_draw_part_piv(c, space, hb_tex, locked_grip, fist_rot, FIST_GRIP_PIV, CLEAV_HAND_S, tint)
	return locked_grip


static func _draw_hand_cleaver_front(c: CanvasItem, space: Transform2D, grip_pos: Vector2, fist_rot: float, coat: int, tint: Color) -> void:
	# Chunky dark-grey articulated 4 fingers + locking thumb wrapping seamlessly IN FRONT OF the cleaver handle!
	var hf_tex := coat_tex(TEX_HAND_CLEAV_FRONT, coat, "hand_cleav_front")
	_draw_part_piv(c, space, hf_tex, grip_pos, fist_rot, FIST_GRIP_PIV, CLEAV_HAND_S, tint)


static func _draw_arm_spatula_back(c: CanvasItem, space: Transform2D, shoulder: Vector2, grip_pos: Vector2, fist_rot: float, coat: int, tint: Color) -> Vector2:
	# Matches chef_spatula_wave_ref_v250: forearm cuff locks 1:1 onto wrist cylinder (zero detachment at any angle!).
	# Wrist cuff sits 50px behind grip_piv=(67,37) so the dark cuff rim seats 4px INSIDE the forearm sleeve socket.
	var wrist_off := Vector2.from_angle(fist_rot) * (50.0 * SPAT_HAND_S)
	var wrist_pos := _clamp_wrist_reach(shoulder, grip_pos - wrist_off)
	var elbow := _solve_2bone_ik(shoulder, wrist_pos, L_ARM_UP, L_ARM_FORE_WRIST, 1.0)
	var fore_dir := (wrist_pos - elbow).normalized()
	var actual_wrist := elbow + fore_dir * L_ARM_FORE_WRIST
	var locked_grip := actual_wrist + wrist_off
	var up_rot := (elbow - shoulder).angle() - ARM_UP_REST
	var fore_rot := fore_dir.angle() - ARM_FORE_REST
	var u_tex := coat_tex(TEX_ARM_UP, coat, "arm_up")
	var fw_tex := coat_tex(TEX_ARM_FORE_WRIST, coat, "arm_fore_wrist")
	var sb_tex := coat_tex(TEX_HAND_SPAT_BACK, coat, "hand_spat_back")
	_draw_part_piv(c, space, u_tex, shoulder, up_rot, Vector2(38.0, 26.0), ARM_S, tint)
	_draw_part_piv(c, space, fw_tex, elbow, fore_rot, Vector2(36.0, 22.0), ARM_S, tint)
	_draw_part_piv(c, space, sb_tex, locked_grip, fist_rot, FIST_GRIP_PIV, SPAT_HAND_S, tint)
	return locked_grip


static func _draw_hand_spatula_front(c: CanvasItem, space: Transform2D, grip_pos: Vector2, fist_rot: float, coat: int, tint: Color) -> void:
	# Style-matched cream/orange cuff + dark-grey mechanical fingers wrapping cleanly OVER the wooden spatula handle!
	var sf_tex := coat_tex(TEX_HAND_SPAT_FRONT, coat, "hand_spat_front")
	_draw_part_piv(c, space, sf_tex, grip_pos, fist_rot, FIST_GRIP_PIV, SPAT_HAND_S, tint)


static func _draw_wave_arm(c: CanvasItem, space: Transform2D, shoulder: Vector2, wv: float, coat: int, tint: Color, far_tint: Color) -> void:
	# Far waving arm anchored cleanly behind the outer right torso contour (step 2, BEFORE torso & head!).
	# Upper arm angles naturally outward & slightly upward; elbow bends steeply upward with acute flexion (zero hyperextension),
	# lifting the open mechanical palm cleanly beside the helmet without colliding with the apron or visor.
	var up_ang := -0.36 + wv * 0.09
	var elbow := shoulder + Vector2.from_angle(up_ang) * L_ARM_UP
	var fore_ang := -1.26 + wv * 0.24
	var wrist := elbow + Vector2.from_angle(fore_ang) * L_ARM_FORE_WRIST
	var up_rot := up_ang - ARM_UP_REST
	var fore_rot := fore_ang - ARM_FORE_REST
	var u_tex := coat_tex(TEX_ARM_UP, coat, "arm_up")
	var fw_tex := coat_tex(TEX_ARM_FORE_WRIST, coat, "arm_fore_wrist")
	var hw_tex := coat_tex(TEX_HAND_WAVE, coat, "hand_wave")
	var up_tint := tint.lerp(far_tint, 0.35)
	var hand_tint := tint.lerp(far_tint, 0.10)
	_draw_part_piv(c, space, u_tex, shoulder, up_rot, Vector2(38.0, 26.0), ARM_S, up_tint)
	_draw_part_piv(c, space, fw_tex, elbow, fore_rot, Vector2(36.0, 22.0), ARM_S, hand_tint)
	var hand_rot := fore_ang + PI * 0.5 + wv * 0.14
	_draw_part_piv(c, space, hw_tex, wrist, hand_rot, Vector2(48.0, 96.0), WAVE_HAND_S, hand_tint)


static func _walk_foot(u_foot: float) -> Array:
	# Exact zero-slide linear-stance walk law:
	# [0.0, 0.5): STANCE — planted flat sole sweeps linearly from +WALK_STRIDE_HALF -> -WALK_STRIDE_HALF at constant ground speed!
	# [0.5, 1.0): SWING  — smooth forward lift arc from -WALK_STRIDE_HALF -> +WALK_STRIDE_HALF.
	var f := fposmod(u_foot, 1.0)
	if f < 0.5:
		var st := f * 2.0
		return [Vector2(lerpf(WALK_STRIDE_HALF, -WALK_STRIDE_HALF, st), 0.0), 0.0, true]
	var sw := (f - 0.5) * 2.0
	var x := lerpf(-WALK_STRIDE_HALF, WALK_STRIDE_HALF, smoothstep(0.0, 1.0, sw))
	var y := -sin(sw * PI) * 7.6
	var pitch := -cos(sw * PI) * 0.28
	return [Vector2(x, y), pitch, false]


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


static func muzzle_world_pos(base_pos: Vector2, facing: int, gear: String, aim: float, scale_px: float = 1.0) -> Vector2:
	var dir := -1.0 if facing < 0 else 1.0
	var base_p := (base_pos * 3.0).round() / 3.0
	var s := RIG_TO_LOGICAL * scale_px
	var space := Transform2D(0.0, Vector2(dir * s, s), 0.0, base_p)
	var tool_angle := clampf(aim, -PI * 0.5, PI * 0.5)
	if gear == "blade":
		var hand_local := Vector2(2.0, -44.0) + Vector2.from_angle(tool_angle) * 22.0
		return space * hand_local
	var gkey := gear if GUN_SPECS.has(gear) else "pulse"
	var spec: Array = GUN_SPECS[gkey]
	var gpiv: Vector2 = spec[0]
	var gmuz: Vector2 = spec[1]
	var gsc: float = float(spec[2])
	var dir_v := Vector2.from_angle(tool_angle)
	var weapon_hand := Vector2(5.0, -41.0) + dir_v * 14.5
	var sh_near := Vector2(-10.5, -51.7)
	var wrist_off := dir_v * 5.2
	var wrist_pos := _clamp_wrist_reach(sh_near, weapon_hand - wrist_off)
	var elbow := _solve_2bone_ik(sh_near, wrist_pos, L_ARM_UP, L_ARM_FORE_WRIST, 1.0)
	var fore_dir := (wrist_pos - elbow).normalized()
	var locked_grip := elbow + fore_dir * L_ARM_FORE_WRIST + wrist_off
	var mp_local := (gmuz - gpiv) * gsc
	var muz_xf := space * Transform2D(tool_angle, locked_grip) * Transform2D(0.0, mp_local)
	return muz_xf.origin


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
	var breath := sin(t * 2.5)
	var sway_idle := sin(t * 1.25)
	# Sturdy, grounded idle stance: upright hip with relaxed slight knee softness,
	# both feet planted wide on flat horizontal soles (zero tiptoe/floating look!), arms relaxed at hips.
	var hip_y := -27.2 + breath * 0.38
	var hip_x := sway_idle * 0.45
	var torso_rot := breath * 0.014 + sway_idle * 0.012
	var head_rot := -breath * 0.012 + sin(t * 0.9) * 0.024
	var apron_sway := sway_idle * 0.75
	var hat_lag := -torso_rot * 0.65
	var gaze := Vector2(0.32 + sin(t * 0.85) * 0.14, 0.0)
	var expr := "normal"

	var foot_far := Vector2(8.2, -1.0)
	var foot_near := Vector2(-5.4, 0.0)
	var pitch_far := 0.0
	var pitch_near := 0.0
	var hand_far := Vector2(14.5 + sway_idle * 0.6, -24.5 + breath * 0.55)
	var hand_near := Vector2(-11.8 + sway_idle * 0.5, -24.0 + breath * 0.55)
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

	var flat_near := false
	var flat_far := false
	var wave_val := 0.0
	if is_walking:
		var u := fposmod(clip_phase, 1.0) if clip_phase >= 0.0 else fposmod(t * 1.65, 1.0)
		var fn_res := _walk_foot(u)
		var ff_res := _walk_foot(u + 0.5)
		foot_near = fn_res[0]
		pitch_near = fn_res[1]
		flat_near = fn_res[2]
		foot_far = ff_res[0]
		pitch_far = ff_res[1]
		flat_far = ff_res[2]
		var ph := u * TAU
		var s_near := cos(ph)
		var s_far := -s_near
		hip_y = -25.2 - absf(sin(ph)) * 1.9
		torso_rot = 0.075 + cos(ph) * 0.028
		head_rot = -0.042 + sin(ph * 2.0) * 0.020
		apron_sway = -3.2 - cos(ph) * 2.4
		hat_lag = -0.075 - cos(ph) * 0.048
		hand_near = Vector2(-4.0 - s_near * 11.8, -26.0 - absf(s_near) * 2.2)
		hand_far = Vector2(8.0 - s_far * 10.8, -26.5 - absf(s_far) * 2.2)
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
		wave_val = sin(clip_phase * TAU) if clip_phase >= 0.0 else sin(t * 8.5)
		torso_rot = -0.03 + wave_val * 0.018
		head_rot = 0.055 * wave_val
		hat_lag = -0.07 * wave_val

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
			tool_angle = 0.06 + 0.03 * sin(t * 4.0)
		var dir_v := Vector2.from_angle(tool_angle)
		weapon_hand = Vector2(5.0, -41.0) + dir_v * (14.5 - recoil)
		hand_near = weapon_hand
		hand_far = weapon_hand + dir_v * 11.0 + Vector2(0.0, -3.0)
		draw_gun = true
		gaze = dir_v * 0.85
	elif show_tool and gear == "blade":
		# Confident chef combat grip (matches chef_grip_anatomy_ref): cleaver angled upward ~38 deg!
		tool_angle = -0.10 + 0.04 * sin(t * 3.8)
		weapon_hand = Vector2(18.0, -37.0 + breath * 0.8)
		hand_near = weapon_hand
		draw_cleaver = true

	# Compute articulated torso & head transforms
	var torso_xf := Transform2D(torso_rot, Vector2(hip_x, hip_y))
	var neck_pos := torso_xf * Vector2(1.5, -31.5)
	var head_xf := Transform2D(torso_rot * 0.45 + head_rot, neck_pos)
	var hip_far := torso_xf * Vector2(5.6, -1.0)
	var hip_near := torso_xf * Vector2(-5.6, -1.0)
	var sh_far := torso_xf * Vector2(10.5, -24.5)
	var sh_wave := torso_xf * Vector2(17.6, -23.8)
	var sh_near := torso_xf * Vector2(-10.5, -24.5)

	# 1. Jetpack behind torso
	_draw_jetpack(canvas, space, torso_xf, coat, pose == "jet", t, tint)
	# 2. Far leg + Far arm (flat horizontal soles whenever standing grounded or in stance phase!)
	var standing_flat := not is_walking and not is_air and pose != "climb"
	_draw_leg(canvas, space, hip_far, foot_far, pitch_far, coat, far_tint, standing_flat or flat_far)
	if pose == "wave":
		# Raised waving far arm exits cleanly from BEHIND the outer right torso/apron contour!
		_draw_wave_arm(canvas, space, sh_wave, wave_val, coat, tint, far_tint)
	else:
		_draw_arm(canvas, space, sh_far, hand_far, coat, far_tint, arm_bend_far)
	# 3. Near leg
	_draw_leg(canvas, space, hip_near, foot_near, pitch_near, coat, tint, standing_flat or flat_near)
	# 4. Torso + Canvas Apron with Live2D 2.5D breathing & apron-hem sway mesh
	var t_tex := coat_tex(TEX_TORSO, coat, "torso")
	_draw_torso_mesh(canvas, space, t_tex, torso_xf, breath * 0.85, apron_sway, tint)
	# 5. Head + Live animated cyan visor + single swappable Hat
	draw_head_and_hat(canvas, space, head_xf, coat, hat, eye, t, gaze, expr, hat_lag, tint)
	# 6. Held tool/weapon SANDWICHED inside dual-layer closed mechanical fist (arm_wrist + hand_back -> tool -> hand_front!)
	if draw_cleaver:
		# Exact coaxial hammer grip: tool_cleaver.png handle points at -45 deg (-0.7854 rad) with grip center (34, 78).
		# Align fist_rot so the fist's thumb-side rod slot (FIST_ROD_THUMB_ANG = -74.56 deg) matches handle axis identically!
		var cleaver_rot := tool_angle + 0.14
		var fist_rot := (cleaver_rot - 0.785398) - FIST_ROD_THUMB_ANG
		var locked_grip := _draw_arm_cleaver_back(canvas, space, sh_near, weapon_hand, fist_rot, coat, tint, arm_bend_near)
		_draw_part_piv(canvas, space, TEX_CLEAVER, locked_grip, cleaver_rot, Vector2(34.0, 78.0), 0.30, tint)
		_draw_hand_cleaver_front(canvas, space, locked_grip, fist_rot, coat, tint)
		if is_slashing:
			_draw_slash_arc(canvas, space, torso_xf * Vector2(4.0, -18.0), aim, swing)
	elif draw_drill:
		var locked_grip := _draw_arm_grip_back(canvas, space, sh_near, weapon_hand, tool_angle, coat, tint, arm_bend_near)
		_draw_part_piv(canvas, space, TEX_DRILL, locked_grip, tool_angle, Vector2(40.0, 74.0), 0.255, tint)
		_draw_hand_grip_front(canvas, space, locked_grip, tool_angle, tint)
		if is_digging:
			var tip_xf := space * Transform2D(tool_angle, locked_grip) * Transform2D(0.0, Vector2(24.0, -8.4))
			canvas.draw_set_transform_matrix(tip_xf)
			var df_idx := posmod(floori(t * 16.0), TEX_DRILL_SPARKS.size())
			var df_tex: Texture2D = TEX_DRILL_SPARKS[df_idx]
			var gr := 12.0 + 2.5 * sin(t * 28.0)
			canvas.draw_texture_rect(SOFT_GLOW, Rect2(-gr * 0.6, -gr, gr * 2.0, gr * 2.0), false, Color(0.55, 0.96, 1.0, 0.42))
			canvas.draw_texture_rect(df_tex, Rect2(-2.5, -13.5, 27.0, 27.0), false, Color.WHITE)
	elif draw_gun:
		var gkey := gear if TEX_GUNS.has(gear) else "pulse"
		var gtex: Texture2D = TEX_GUNS[gkey]
		var spec: Array = GUN_SPECS[gkey]
		var gpiv: Vector2 = spec[0]
		var gmuz: Vector2 = spec[1]
		var gsc: float = float(spec[2])
		var locked_grip := _draw_arm_grip_back(canvas, space, sh_near, weapon_hand, tool_angle, coat, tint, arm_bend_near)
		_draw_part_piv(canvas, space, gtex, locked_grip, tool_angle, gpiv, gsc, tint)
		_draw_hand_grip_front(canvas, space, locked_grip, tool_angle, tint)
		if action == "shoot" and swing >= 0.0 and swing < 0.38:
			var mp_local := (gmuz - gpiv) * gsc
			var muz_xf := space * Transform2D(tool_angle, locked_grip) * Transform2D(0.0, mp_local)
			canvas.draw_set_transform_matrix(muz_xf)
			var fc: Color = Weapons.FLASH.get(gkey, CYAN)
			var mf_idx := clampi(int(swing / 0.13), 0, TEX_MUZZLE_FLASH.size() - 1)
			var mf_tex: Texture2D = TEX_MUZZLE_FLASH[mf_idx]
			var fade := clampf(1.0 - swing / 0.38, 0.25, 1.0)
			canvas.draw_texture_rect(SOFT_GLOW, Rect2(-10.0, -12.0, 26.0, 24.0), false, Color(fc.r, fc.g, fc.b, 0.45 * fade))
			canvas.draw_texture_rect(mf_tex, Rect2(-3.0, -14.0, 30.0, 28.0), false, Color(1.0, 1.0, 1.0, fade).lerp(Color(fc.r, fc.g, fc.b, fade), 0.28))
	else:
		# 7. Free-hand near arm (idle, walk, jump, wave, climb)
		_draw_arm(canvas, space, sh_near, hand_near, coat, tint, arm_bend_near)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


## Rich 60fps Live2D Skeletal Master Wok Choreography for Night Diner & Outfit Preview!
## Draws FULL grounded legs (hidden naturally by bar counter in Diner, visible on Outfit pedestal!),
## formal Hi-Bit stove flames, and gourmet seared ingredients strictly centered inside the wok bowl!
static func draw_kitchen_chef(canvas: CanvasItem, base_pos: Vector2, t: float, look: int, cooking: bool, scale_px := 1.48, show_burner := true) -> void:
	look = clampi(look, 0, 95)
	var coat := look / 16
	var hat := (look / 4) % 4
	var eye := look % 4
	var s := scale_px
	var space := Transform2D(0.0, Vector2(s, s), 0.0, base_pos)

	var cycle := fposmod(t, 6.4)
	var breath := sin(t * 3.0)
	var hip_y := -27.2 + breath * 0.45
	var torso_rot := breath * 0.016
	var head_rot := sin(t * 1.6) * 0.025
	var hat_lag := -torso_rot * 0.75
	var apron_sway := sin(t * 2.4) * 0.9
	var gaze := Vector2(0.62, 0.14)
	var expr := "normal"

	# Wok sits clearly to Chef's RIGHT within natural bent-elbow reach (bowl center = wok_xf * (+7.5, -4.0))
	var wok_pos := Vector2(30.0, -34.5)
	var wok_rot := 0.04
	var hand_near := Vector2(23.0, -49.5)
	# Spatula sprite points blade at -44 deg (-0.768 rad); blade_ang is world direction of spatula blade dipping into wok!
	var blade_ang := 1.32
	var toss_u := -1.0
	var flare := 0.0
	var sizzle_mix := 0.0

	if cooking:
		if cycle < 2.0:
			# Phase 1: Rhythmic figure-8 stir-fry inside the sizzling wok!
			var stir := t * 7.4
			sizzle_mix = 1.0
			hip_y = -27.0 + sin(stir) * 1.1
			torso_rot = 0.05 + sin(stir * 0.5) * 0.028
			wok_pos = Vector2(30.0 + cos(stir) * 1.4, -34.5 + sin(stir) * 0.9)
			wok_rot = 0.04 + sin(stir) * 0.045
			# Right hand orbits comfortably above the wok bowl with bent elbow & zero wrist detachment!
			hand_near = wok_pos + Vector2(-5.5 + cos(stir) * 2.6, -15.5 + sin(stir * 2.0) * 1.4)
			var bowl_pt := wok_pos + Vector2(6.0 + sin(stir) * 3.2, -3.5)
			blade_ang = (bowl_pt - hand_near).angle()
			gaze = Vector2(0.86, 0.22)
			flare = 0.56 + 0.20 * sin(t * 14.0)
		elif cycle < 3.6:
			# Phase 2: Anticipation Dip -> Energetic Upward Wok-Toss -> Smooth Catch!
			var u := (cycle - 2.0) / 1.6
			var dip := sin(clampf(u / 0.24, 0.0, 1.0) * PI) if u < 0.24 else 0.0
			var flick := sin(clampf((u - 0.18) / 0.34, 0.0, 1.0) * PI) if (u >= 0.18 and u < 0.52) else 0.0
			var catch_dip := sin(clampf((u - 0.74) / 0.24, 0.0, 1.0) * PI) if (u >= 0.74 and u < 0.98) else 0.0
			hip_y = -27.0 + (dip + catch_dip * 0.7) * 2.8 - flick * 2.2
			torso_rot = 0.06 + dip * 0.08 - flick * 0.12 + catch_dip * 0.05
			hat_lag = dip * 0.12 - flick * 0.18 + catch_dip * 0.09
			apron_sway = -2.6 * flick + 1.6 * dip
			wok_pos = Vector2(30.0 + flick * 2.2 - catch_dip * 1.0, -34.5 + dip * 2.6 - flick * 7.2 + catch_dip * 2.0)
			wok_rot = 0.04 + dip * 0.09 - flick * 0.30 + catch_dip * 0.10
			hand_near = Vector2(22.0 + flick * 2.4, -50.0 - flick * 5.0 + dip * 2.0)
			blade_ang = lerpf(1.30, 0.98, flick)
			if u >= 0.22 and u <= 0.92:
				toss_u = (u - 0.22) / 0.70
				head_rot = -0.20 * sin(toss_u * PI)
				gaze = Vector2(0.80, -0.68 * sin(toss_u * PI))
			if u > 0.72:
				expr = "happy"
			flare = 0.92 * flick + 0.42
		elif cycle < 5.0:
			# Phase 3: Folding stir inside wok bowl!
			var u := (cycle - 3.6) / 1.4
			var shake := sin(u * PI * 4.5)
			sizzle_mix = 0.90
			hip_y = -27.0 + sin(u * PI * 2.0) * 0.9
			torso_rot = 0.04 + shake * 0.022
			wok_pos = Vector2(30.0 + shake * 1.1, -34.5 + absf(shake) * 0.8)
			wok_rot = 0.03 + shake * 0.045
			hand_near = wok_pos + Vector2(-5.2 + shake * 2.4, -15.5 + absf(shake) * 1.4)
			var bowl_pt := wok_pos + Vector2(6.0 - shake * 2.8, -3.5)
			blade_ang = (bowl_pt - hand_near).angle()
			gaze = Vector2(0.82, 0.18)
			flare = 0.62 + 0.20 * sin(t * 16.0)
		else:
			# Phase 4: Proud Aroma Check & Cheerful Smile!
			var u := (cycle - 5.0) / 1.4
			var nod := sin(u * PI * 2.0)
			expr = "happy"
			sizzle_mix = 0.55
			hip_y = -27.0 - absf(nod) * 1.1
			torso_rot = -0.02 + nod * 0.03
			head_rot = nod * 0.08
			hat_lag = -nod * 0.11
			wok_pos = Vector2(30.0, -34.5)
			wok_rot = 0.02
			hand_near = Vector2(22.5 + nod * 1.6, -50.5 - absf(nod) * 2.0)
			blade_ang = 1.18 + nod * 0.12
			gaze = Vector2(0.45, -0.06)
			flare = 0.34
	else:
		# Cozy idle behind counter: warm gaze toward guests, spatula held relaxed near stove
		var sway := sin(t * 2.1)
		torso_rot = sway * 0.022
		head_rot = sin(t * 1.2) * 0.045
		gaze = Vector2(sin(t * 0.9) * 0.62, 0.05)
		hand_near = Vector2(18.0 + sway * 2.0, -42.0 + breath * 1.0)
		blade_ang = 1.28 + sway * 0.08

	# Mathematically lock Chef's far (left) hand onto the EXACT rotated wooden wok handle grip!
	var wok_xf := Transform2D(wok_rot, wok_pos)
	var hand_far := wok_xf * Vector2(-16.5, -11.5) if cooking else Vector2(20.0, -35.0 + breath * 1.0)
	var spat_rot := blade_ang + 0.768

	var torso_xf := Transform2D(torso_rot, Vector2(0.0, hip_y))
	var neck_pos := torso_xf * Vector2(1.5, -31.5)
	var head_xf := Transform2D(torso_rot * 0.45 + head_rot, neck_pos)
	var hip_far := torso_xf * Vector2(5.6, -1.0)
	var hip_near := torso_xf * Vector2(-5.6, -1.0)
	var sh_far := torso_xf * Vector2(9.5, -24.5)
	var sh_near := torso_xf * Vector2(-10.5, -24.5)
	var far_tint := Color(0.86, 0.87, 0.94, 1.0)
	var foot_far := Vector2(8.0, -1.0)
	var foot_near := Vector2(-5.4, 0.0)

	# 1. Formal Hi-Bit animated gas burner flames STRICTLY UNDER the wok base (zero procedural triangles!)
	if cooking and show_burner:
		canvas.draw_set_transform_matrix(space)
		var burner_c := Vector2(wok_pos.x + 7.5, wok_pos.y + 13.5)
		var gr := 22.0 * (0.95 + flare * 0.22)
		canvas.draw_texture_rect(SOFT_GLOW, Rect2(burner_c - Vector2(gr, gr * 0.8), Vector2(gr * 2.0, gr * 1.6)), false, Color("ff9e42", 0.34 + flare * 0.18))
		var wf_tex: Texture2D = TEX_WOK_FLAMES[posmod(floori(t * 10.0), TEX_WOK_FLAMES.size())]
		var fw := 30.0 + flare * 4.0
		var fh := 28.0 + flare * 6.0
		canvas.draw_texture_rect(wf_tex, Rect2(burner_c.x - fw * 0.5, burner_c.y - fh * 0.88, fw, fh), false, Color.WHITE)

	# 2. Jetpack behind torso + FULL GROUNDED LEGS (visible on Outfit pedestal, tucked naturally behind counter in Diner!)
	_draw_jetpack(canvas, space, torso_xf, coat, false, t, Color.WHITE)
	_draw_leg(canvas, space, hip_far, foot_far, 0.0, coat, far_tint, true)
	_draw_arm(canvas, space, sh_far, hand_far, coat, far_tint, 1.0)
	_draw_leg(canvas, space, hip_near, foot_near, 0.0, coat, Color.WHITE, true)

	# 3. Torso + Canvas Apron with Live2D 2.5D breathing & sway
	var t_tex := coat_tex(TEX_TORSO, coat, "torso")
	_draw_torso_mesh(canvas, space, t_tex, torso_xf, breath * 0.85, apron_sway, Color.WHITE)

	# 4. Head + Animated Live2D Cyan Eyes + Swappable Hat
	draw_head_and_hat(canvas, space, head_xf, coat, hat, eye, t, gaze, expr, hat_lag, Color.WHITE)

	# 5. Cast-iron Wok + Formal Hi-Bit sizzling gourmet ingredients strictly centered INSIDE the wok bowl!
	if cooking:
		_draw_part_piv(canvas, space, TEX_WOK, wok_pos, wok_rot, Vector2(68.0, 56.0), 0.34, Color.WHITE, true)
		var bowl_center := wok_xf * Vector2(7.5, -4.0)
		# Sizzling formal gourmet food sprites (crab claw, glowing mushroom, chili+herb) dancing INSIDE the bowl!
		if sizzle_mix > 0.1 and toss_u < 0.0:
			canvas.draw_set_transform_matrix(space)
			for b in 3:
				var bx := bowl_center.x + float(b - 1) * 5.2 + sin(t * 8.0 + float(b) * 2.1) * 1.4
				var by := bowl_center.y - 1.5 - absf(sin(t * 10.5 + float(b) * 1.6)) * 2.8
				var ftex: Texture2D = TEX_COOK_FOOD[b]
				var fsz := 9.2
				canvas.draw_set_transform_matrix(space * Transform2D(sin(t * 7.0 + float(b)) * 0.25, Vector2(bx, by)))
				canvas.draw_texture_rect(ftex, Rect2(-fsz * 0.5, -fsz * 0.5, fsz, fsz), false, Color.WHITE)
		# Formal Hi-Bit wok-hei flame lick rising cleanly from the center of the wok during peak toss!
		if flare > 0.62:
			canvas.draw_set_transform_matrix(space)
			var lick_tex: Texture2D = TEX_WOK_FLAMES[1 + posmod(floori(t * 12.0), 2)]
			var la := clampf((flare - 0.58) * 1.6, 0.0, 0.82)
			var lw := 24.0
			var lh := 22.0 * (0.75 + flare * 0.35)
			canvas.draw_texture_rect(lick_tex, Rect2(bowl_center.x - lw * 0.5, bowl_center.y - lh * 0.85, lw, lh), false, Color(1.0, 1.0, 1.0, la))
		# Tossed gourmet Hi-Bit ingredients launching cleanly straight UP out of the wok bowl & caught back inside!
		if toss_u >= 0.0:
			for m in 3:
				var mu := clampf((toss_u - float(m) * 0.06) / 0.82, 0.0, 1.0)
				if mu <= 0.0 or mu >= 1.0:
					continue
				var arc_h := (20.0 + float(m % 2) * 7.0) * sin(mu * PI)
				var mx := bowl_center.x + float(m - 1) * 5.0 * (0.7 + 0.45 * sin(mu * PI))
				var my := bowl_center.y - 2.0 - arc_h
				var ftex: Texture2D = TEX_COOK_FOOD[m]
				var fsz := 10.2
				var spin := mu * TAU * (1.0 if m % 2 == 0 else -1.0)
				canvas.draw_set_transform_matrix(space * Transform2D(spin, Vector2(mx, my)))
				canvas.draw_texture_rect(ftex, Rect2(-fsz * 0.5, -fsz * 0.5, fsz, fsz), false, Color.WHITE)
		# Soft radial steam wisps rising gently above the wok bowl center
		canvas.draw_set_transform_matrix(space)
		for st in 3:
			var su := fposmod(t * 0.62 + float(st) * 0.33, 1.0)
			var sp_p := bowl_center + Vector2(float(st - 1) * 4.5 + sin(su * 5.5 + float(st)) * 2.5, -8.0 - su * 28.0)
			var sr := 4.5 + su * 5.0
			canvas.draw_texture_rect(SOFT_GLOW, Rect2(sp_p - Vector2(sr, sr), Vector2(sr * 2.0, sr * 2.0)), false, Color(1.0, 0.96, 0.88, 0.28 * (1.0 - su)))

	# 6. Wooden Spatula gripped coaxially inside Chef's style-matched mechanical fist (wrist locked 1:1 to forearm!)
	var spat_grip_rot := blade_ang - FIST_ROD_PINKY_ANG
	var locked_spat := _draw_arm_spatula_back(canvas, space, sh_near, hand_near, spat_grip_rot, coat, Color.WHITE)
	_draw_part_piv(canvas, space, TEX_SPATULA, locked_spat, spat_rot, Vector2(45.0, 71.0), 0.265, Color.WHITE)
	_draw_hand_spatula_front(canvas, space, locked_spat, spat_grip_rot, coat, Color.WHITE)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _clip_poly_edge(poly: Array[Vector2], edge: float, axis: int, keep_greater: bool) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n := poly.size()
	if n < 3:
		return out
	for i in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		var va := a.x if axis == 0 else a.y
		var vb := b.x if axis == 0 else b.y
		var a_in := (va >= edge) if keep_greater else (va <= edge)
		var b_in := (vb >= edge) if keep_greater else (vb <= edge)
		if a_in:
			out.append(a)
		if a_in != b_in:
			var denom := vb - va
			if absf(denom) > 0.00001:
				var frac := (edge - va) / denom
				out.append(a.lerp(b, frac))
	return out


static func _draw_tex_clipped_circle(c: CanvasItem, tex: Texture2D, dst: Rect2, clip_center: Vector2, clip_r: float, tint := Color.WHITE) -> void:
	if tex == null or dst.size.x <= 0.5 or dst.size.y <= 0.5 or clip_r <= 0.5:
		return
	var poly: Array[Vector2] = []
	for k in 36:
		var ang := float(k) * TAU / 36.0
		poly.append(clip_center + Vector2(cos(ang), sin(ang)) * clip_r)
	poly = _clip_poly_edge(poly, dst.position.x, 0, true)
	poly = _clip_poly_edge(poly, dst.end.x, 0, false)
	poly = _clip_poly_edge(poly, dst.position.y, 1, true)
	poly = _clip_poly_edge(poly, dst.end.y, 1, false)
	if poly.size() < 3:
		return
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	for pt in poly:
		pts.append(pt)
		uvs.append(Vector2(
			(pt.x - dst.position.x) / dst.size.x,
			(pt.y - dst.position.y) / dst.size.y
		))
		cols.append(tint)
	c.draw_polygon(pts, cols, uvs, tex)


## Crisp circular head-and-upper-shoulders portrait of the v2.3 ChefLive2D rig using the EXACT
## selected coat palette (look / 16), hat ((look % 16) / 4), and visor expression (look % 4),
## cleanly clipped inside the circular porthole frame with dark slate backdrop and gold rim.
static func draw_portrait(
		c: CanvasItem, center: Vector2, radius: float, look: int,
		rim_col: Color = Color("e2b262"), rim_w: float = 2.0, y_shift: float = 0.0) -> void:
	look = clampi(look, 0, 95)
	var coat := look / 16
	var hat := (look % 16) / 4
	var eye := look % 4
	var clip_r := maxf(4.0, radius - 1.2)
	var is_diver := hat == 1

	# 1. Dark recessed slate porthole backdrop with subtle ambient cyan/steel top highlight
	c.draw_circle(center, radius, Color("0a1728"))
	c.draw_circle(center + Vector2(0.0, -radius * 0.14), clip_r * 0.84, Color("152a4068"))

	# 2. Scale & anchor upper shoulders + head + hat cleanly inside the circular porthole
	var sc := (radius / 38.5) if is_diver else (radius / 43.5)
	var origin := Vector2(center.x - 1.5 * sc, center.y + ((41.5 if is_diver else 46.5) * sc) + y_shift)
	var far_tint := Color(0.86, 0.88, 0.94, 1.0)

	# 3. Far shoulder pauldron, coat torso + white apron straps, near shoulder pauldron (clipped to circle!)
	var a_tex := coat_tex(TEX_ARM_UP, coat, "arm_up")
	var a_sz := a_tex.get_size() * (ARM_S * sc)
	var a_piv := Vector2(38.0, 26.0) * (ARM_S * sc)
	var sh_far := origin + Vector2(10.5, -24.5) * sc
	_draw_tex_clipped_circle(c, a_tex, Rect2(sh_far - a_piv, a_sz), center, clip_r, far_tint)

	var t_tex := coat_tex(TEX_TORSO, coat, "torso")
	var t_sz := t_tex.get_size() * (TORSO_S * sc)
	var t_piv := Vector2(68.0, 134.0) * (TORSO_S * sc)
	_draw_tex_clipped_circle(c, t_tex, Rect2(origin - t_piv, t_sz), center, clip_r, Color.WHITE)

	var sh_near := origin + Vector2(-10.5, -24.5) * sc
	_draw_tex_clipped_circle(c, a_tex, Rect2(sh_near - a_piv, a_sz), center, clip_r, Color.WHITE)

	# 4. Head + live visor eyes + swappable hat (exact same assets & coat recolor as gameplay!)
	var neck_pos := origin + Vector2(1.5, -31.5) * sc
	if is_diver:
		var dh_tex: Texture2D = TEX_HATS[1]
		var dsz := dh_tex.get_size() * (HEAD_S * 1.12 * sc)
		var d_rect := Rect2(neck_pos + Vector2(-dsz.x * 0.49, -dsz.y * 0.84), dsz)
		_draw_tex_clipped_circle(c, dh_tex, d_rect, center, clip_r, Color.WHITE)
		# Brass diver circular porthole + glowing cyan eyes
		var pc := neck_pos + Vector2(8.35, -13.30) * sc
		var rx := 7.05 * sc
		var ry := 7.85 * sc
		var oval := PackedVector2Array()
		for k in 24:
			var a := float(k) * TAU / 24.0
			oval.append(pc + Vector2(cos(a) * rx, sin(a) * ry))
		c.draw_colored_polygon(oval, Color(VISOR_DARK, 0.94))
		var glint := PackedVector2Array()
		for k in 10:
			var a := lerpf(PI * 1.08, PI * 1.62, float(k) / 9.0)
			glint.append(pc + Vector2(cos(a) * (rx - 0.6 * sc), sin(a) * (ry - 0.6 * sc)))
		c.draw_polyline(glint, Color("a2f6fc", 0.48), maxf(1.0, 1.1 * sc), true)
		_draw_visor_eyes(c, pc + Vector2(0.3, 0.0) * sc, 0.54 * sc, eye, "normal", 0.0, 0.0, Color.WHITE)
	else:
		var h_tex := coat_tex(TEX_HEAD, coat, "head")
		var hsz := h_tex.get_size() * (HEAD_S * sc)
		var hpiv := Vector2(64.0, 96.0) * (HEAD_S * sc)
		_draw_tex_clipped_circle(c, h_tex, Rect2(neck_pos - hpiv, hsz), center, clip_r, Color.WHITE)
		var visor_c := neck_pos + Vector2(6.5, -13.2) * sc
		_draw_visor_eyes(c, visor_c, 0.94 * sc, eye, "normal", 0.0, 0.0, Color.WHITE)
		# Subtle curved forehead contact shadow under hat band
		c.draw_arc(neck_pos + Vector2(1.5, -18.0) * sc, 17.5 * sc, PI * 1.16, PI * 1.86, 16, Color(INK, 0.28), maxf(1.2, 2.2 * sc), true)
		var hat_tex: Texture2D = TEX_HATS[clampi(hat, 0, 3)]
		match hat:
			0: # Chef Toque
				var sz0 := hat_tex.get_size() * (HEAD_S * 1.06 * sc)
				var p0 := neck_pos + Vector2(0.8, -23.6) * sc
				_draw_tex_clipped_circle(c, hat_tex, Rect2(p0 - Vector2(sz0.x * 0.52, sz0.y * 0.84), sz0), center, clip_r, Color.WHITE)
			2: # Viking Horned Headband
				var sz2 := hat_tex.get_size() * (HEAD_S * 1.10 * sc)
				var p2 := neck_pos + Vector2(0.4, -23.4) * sc
				_draw_tex_clipped_circle(c, hat_tex, Rect2(p2 - Vector2(sz2.x * 0.52, sz2.y * 0.72), sz2), center, clip_r, Color.WHITE)
			3: # Starliner Captain Cap
				var sz3 := hat_tex.get_size() * (HEAD_S * 1.10 * sc)
				var p3 := neck_pos + Vector2(1.8, -23.8) * sc
				_draw_tex_clipped_circle(c, hat_tex, Rect2(p3 - Vector2(sz3.x * 0.45, sz3.y * 0.78), sz3), center, clip_r, Color.WHITE)

	# 5. Subtle recessed glass rim shadow + crisp gold outer bezel
	c.draw_arc(center, clip_r, 0.0, TAU, 36, Color("07101ca8"), 1.6, true)
	c.draw_arc(center, radius, 0.0, TAU, 40, rim_col, rim_w, true)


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
