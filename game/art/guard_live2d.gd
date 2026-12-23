extends RefCounted
## High-Quality Articulated Live2D Golden Armored Security Guard (警卫).
## Built from 8 formal Hi-Bit pixel-art armor segments with 2-bone leg IK,
## zero-slide linear-stance foot-pinning, glowing visor scan, and plasma-baton strike VFX.

const TEX_HELMET: Texture2D = preload("res://game/art/v23/diner/guard_rig/helmet.png")
const TEX_TORSO: Texture2D = preload("res://game/art/v23/diner/guard_rig/torso.png")
const TEX_BATON: Texture2D = preload("res://game/art/v23/diner/guard_rig/baton.png")
const TEX_ARM_UP: Texture2D = preload("res://game/art/v23/diner/guard_rig/arm_upper.png")
const TEX_ARM_FORE: Texture2D = preload("res://game/art/v23/diner/guard_rig/arm_fore.png")
const TEX_THIGH: Texture2D = preload("res://game/art/v23/diner/guard_rig/thigh.png")
const TEX_BOOT_FRONT: Texture2D = preload("res://game/art/v23/diner/guard_rig/boot_front.png")
const TEX_BOOT_BACK: Texture2D = preload("res://game/art/v23/diner/guard_rig/boot_back.png")
const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")
const TEX_SLASH := [
	preload("res://game/art/v23/vfx/guard_slash_0.png"),
	preload("res://game/art/v23/vfx/guard_slash_1.png"),
	preload("res://game/art/v23/vfx/guard_slash_2.png"),
	preload("res://game/art/v23/vfx/guard_slash_3.png"),
]

# Rig normalized height: feet sole at y = 0, helmet crest at y = -286 -> sc = target_h / 286.0
const RIG_H := 286.0
const STRIDE_HALF := 46.0
const L_THIGH := 56.0
const L_SHIN := 96.0
const L_ARM_UP := 56.0
const L_ARM_FORE := 68.0

const THIGH_REST := 1.640
const SHIN_REST := 1.530
const ARM_UP_REST := 1.710
const ARM_FORE_REST := 1.430


static func stride_px(target_h: float) -> float:
	# Exact full 2-step cycle travel in screen pixels (4 * STRIDE_HALF * sc) for zero foot-sliding!
	return (4.0 * STRIDE_HALF) * (target_h / RIG_H)


static func _solve_2bone(a: Vector2, b: Vector2, l1: float, l2: float, bend_sign: float) -> Vector2:
	var ab := b - a
	var d := clampf(ab.length(), absf(l1 - l2) + 1.0, l1 + l2 - 0.5)
	var dir := ab.normalized() if ab.length_squared() > 0.0001 else Vector2.DOWN
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / maxf(0.001, 2.0 * l1 * d), -1.0, 1.0)
	var ang := acos(cos_a)
	return a + dir.rotated(bend_sign * ang) * l1


static func _draw_piv(c: CanvasItem, space: Transform2D, tex: Texture2D, pos: Vector2, rot: float, piv: Vector2, tint: Color = Color.WHITE) -> void:
	var xf := space * Transform2D(rot, pos)
	c.draw_set_transform_matrix(xf)
	c.draw_texture_rect(tex, Rect2(-piv, tex.get_size()), false, tint)


static func _walk_foot(u: float) -> Array:
	var f := fposmod(u, 1.0)
	if f < 0.5:
		var st := f * 2.0
		return [Vector2(lerpf(STRIDE_HALF, -STRIDE_HALF, st), 0.0), 0.0, true]
	var sw := (f - 0.5) * 2.0
	var x := lerpf(-STRIDE_HALF, STRIDE_HALF, smoothstep(0.0, 1.0, sw))
	var y := -sin(sw * PI) * 24.0
	var pitch := -cos(sw * PI) * 0.24
	return [Vector2(x, y), pitch, false]


static func _draw_leg(c: CanvasItem, space: Transform2D, hip: Vector2, foot: Vector2, pitch: float, is_back: bool, flat: bool, tint: Color) -> void:
	# Knee bends cleanly forward (+X in right-facing space -> bend_sign = -1 in Y-down!)
	var ankle := foot + Vector2(-4.0, -4.0)
	var knee := _solve_2bone(hip, ankle, L_THIGH, L_SHIN, -1.0)
	var t_rot := (knee - hip).angle() - THIGH_REST
	var s_rot := (ankle - knee).angle() - SHIN_REST + pitch * 0.35
	if flat:
		s_rot = clampf(s_rot * 0.14, -0.05, 0.06)
	var leg_tint := tint * (Color(0.84, 0.85, 0.90, 1.0) if is_back else Color.WHITE)
	_draw_piv(c, space, TEX_THIGH, hip, t_rot, Vector2(34.0, 20.0), leg_tint)
	var b_tex := TEX_BOOT_BACK if is_back else TEX_BOOT_FRONT
	var b_piv := Vector2(42.0, 20.0) if is_back else Vector2(42.0, 22.0)
	_draw_piv(c, space, b_tex, knee, s_rot, b_piv, tint)


static func _draw_arm(c: CanvasItem, space: Transform2D, shoulder: Vector2, hand: Vector2, bend_sign: float, tint: Color) -> Vector2:
	var elbow := _solve_2bone(shoulder, hand, L_ARM_UP, L_ARM_FORE, bend_sign)
	var u_rot := (elbow - shoulder).angle() - ARM_UP_REST
	var f_rot := (hand - elbow).angle() - ARM_FORE_REST
	_draw_piv(c, space, TEX_ARM_UP, shoulder, u_rot, Vector2(38.0, 34.0), tint)
	_draw_piv(c, space, TEX_ARM_FORE, elbow, f_rot, Vector2(24.0, 18.0), tint)
	return elbow


## Draws the articulated Security Guard grounded cleanly at `foot_pos` (sole contact y).
## `action`: "idle", "walk", "strike". `walk_phase` in [0, 1) locks footsteps 1:1 to ground displacement.
static func draw_guard(
		c: CanvasItem, foot_pos: Vector2, target_h: float, facing: int,
		action: String, t: float, walk_phase: float = -1.0, strike_u: float = 0.0,
		tint: Color = Color.WHITE) -> void:
	var sc := target_h / RIG_H
	var dir := -1.0 if facing < 0 else 1.0
	var space := Transform2D(0.0, Vector2(dir * sc, sc), 0.0, foot_pos)
	var back_tint := tint * Color(0.80, 0.82, 0.88, 1.0)

	var breath := sin(t * 2.4)
	var hip_x := 0.0
	var hip_y := -134.0 + breath * 1.8
	var torso_rot := breath * 0.014
	var head_rot := sin(t * 1.1) * 0.025

	var foot_near := Vector2(-20.0, 0.0)
	var foot_far := Vector2(24.0, -2.0)
	var pitch_near := 0.0
	var pitch_far := 0.0
	var flat_near := true
	var flat_far := true

	var hand_near := Vector2(-38.0, -124.0 + breath * 1.8)
	var hand_far := Vector2(62.0, -148.0 + breath * 1.6)
	var baton_ang := 0.32 + breath * 0.04
	var swing_arc := 0.0
	var slash_u := -1.0

	if action == "walk":
		var u := fposmod(walk_phase, 1.0) if walk_phase >= 0.0 else fposmod(t * 1.4, 1.0)
		var fn := _walk_foot(u)
		var ff := _walk_foot(u + 0.5)
		foot_near = fn[0]
		pitch_near = fn[1]
		flat_near = fn[2]
		foot_far = ff[0]
		pitch_far = ff[1]
		flat_far = ff[2]
		var ph := u * TAU
		var sw := cos(ph)
		hip_y = -130.0 - absf(sin(ph)) * 6.0
		torso_rot = 0.065 + sw * 0.032
		head_rot = -0.04 + sin(ph * 2.0) * 0.02
		hand_near = Vector2(-24.0 - sw * 30.0, -122.0 - absf(sw) * 6.0)
		hand_far = Vector2(54.0 + sw * 26.0, -146.0 - absf(sw) * 6.0)
		baton_ang = 0.36 + sw * 0.22
	elif action == "strike":
		var su := fposmod(strike_u if strike_u > 0.0 else t * 2.1, 1.0)
		var wind := sin(clampf(su / 0.32, 0.0, 1.0) * PI * 0.5) if su < 0.32 else 0.0
		var slash := smoothstep(0.32, 0.62, su) if su >= 0.32 else 0.0
		var rec := smoothstep(0.68, 1.0, su)
		hip_x = lerpf(-6.0, 14.0, slash) * (1.0 - rec * 0.5)
		hip_y = -128.0 + sin(slash * PI) * 8.0
		torso_rot = lerpf(-0.14 * wind, 0.20 * (1.0 - rec * 0.6), slash)
		head_rot = -torso_rot * 0.5
		foot_near = Vector2(-30.0, 0.0)
		foot_far = Vector2(34.0, 0.0)
		if su < 0.32:
			hand_far = Vector2(28.0 - wind * 20.0, -216.0 - wind * 22.0)
			baton_ang = lerpf(0.25, -1.55, wind)
		elif su < 0.72:
			var a := lerpf(-1.55, 0.85, slash)
			hand_far = Vector2(34.0, -184.0) + Vector2.from_angle(a) * 62.0
			baton_ang = a + 1.18
			slash_u = clampf((su - 0.32) / 0.40, 0.0, 0.999)
			swing_arc = sin(slash_u * PI)
		else:
			hand_far = Vector2(68.0, -152.0).lerp(Vector2(62.0, -148.0), rec)
			baton_ang = lerpf(1.25, 0.32, rec)
		hand_near = Vector2(-42.0 - slash * 10.0, -124.0)

	var torso_xf := Transform2D(torso_rot, Vector2(hip_x, hip_y))
	var hip_far := torso_xf * Vector2(18.0, -6.0)
	var hip_near := torso_xf * Vector2(-18.0, -6.0)
	var sh_far := torso_xf * Vector2(30.0, -94.0)
	var sh_near := torso_xf * Vector2(-30.0, -92.0)
	var neck_pos := torso_xf * Vector2(2.0, -118.0)

	# Soft grounded contact shadow right under boots
	c.draw_set_transform_matrix(space)
	c.draw_set_transform_matrix(space * Transform2D(0.0, Vector2(1.0, 0.24), 0.0, Vector2(0.0, 2.0)))
	c.draw_circle(Vector2.ZERO, 62.0, Color("060a1482"))
	c.draw_circle(Vector2.ZERO, 38.0, Color("03060daa"))

	# 1. Far (back) leg
	_draw_leg(c, space, hip_far, foot_far, pitch_far, true, flat_far, tint)
	# 2. Far (right) baton arm + glowing electric plasma baton!
	_draw_arm(c, space, sh_far, hand_far, 1.0, back_tint)
	# Baton held cleanly in far gauntlet grip at (11, 130)
	var baton_xf := space * Transform2D(baton_ang, hand_far)
	c.draw_set_transform_matrix(baton_xf)
	var pulse := 0.55 + 0.35 * sin(t * 7.5)
	c.draw_texture_rect(SOFT_GLOW, Rect2(-46.0, -138.0, 92.0, 148.0), false, Color("56f0ff", 0.36 * pulse + swing_arc * 0.45))
	c.draw_texture_rect(TEX_BATON, Rect2(-11.0, -130.0, 22.0, 153.0), false, tint)

	# 3. Near (front) leg
	_draw_leg(c, space, hip_near, foot_near, pitch_near, false, flat_near, tint)
	# 4. Heavy Golden Armored Torso (pelvis pivot at 58, 140)
	_draw_piv(c, space, TEX_TORSO, Vector2(hip_x, hip_y), torso_rot, Vector2(58.0, 140.0), tint)
	# 5. Armored Helmet + Animated Glowing Cyan Visor Scan!
	var head_xf := Transform2D(torso_rot * 0.5 + head_rot, neck_pos)
	_draw_piv(c, space, TEX_HELMET, head_xf.origin, head_xf.get_rotation(), Vector2(48.0, 86.0), tint)
	c.draw_set_transform_matrix(space * head_xf)
	var scan_x := sin(t * 3.0) * 8.0
	c.draw_texture_rect(SOFT_GLOW, Rect2(14.0 + scan_x - 24.0, -39.0 - 16.0, 48.0, 32.0), false, Color("66f8ff", 0.42 + 0.18 * pulse))
	# 6. Near (front) armored pauldron + arm
	_draw_arm(c, space, sh_near, hand_near, 1.0, tint)
	# 7. Formal 4-frame Hi-Bit plasma baton slash swoosh VFX layered cleanly in front during strike!
	if slash_u >= 0.0:
		var sf_idx := clampi(int(slash_u * float(TEX_SLASH.size())), 0, TEX_SLASH.size() - 1)
		var sf_tex: Texture2D = TEX_SLASH[sf_idx]
		var arc_c := torso_xf * Vector2(92.0, -96.0)
		var sc_arc := 2.45 + swing_arc * 0.28
		var sz := sf_tex.get_size() * sc_arc
		c.draw_set_transform_matrix(space * Transform2D(0.10, arc_c))
		c.draw_texture_rect(SOFT_GLOW, Rect2(-sz.x * 0.65, -sz.y * 0.65, sz.x * 1.3, sz.y * 1.3), false, Color("58f2ff", 0.34 * swing_arc))
		c.draw_texture_rect(sf_tex, Rect2(-sz * 0.5, sz), false, Color(1.0, 1.0, 1.0, 0.96))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
