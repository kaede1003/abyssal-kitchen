extends Node2D
## Full-bleed Hi-Bit v2.3 Night Diner cutaway stage (matching 14_night_restaurant_scene.jpg).
## Keeps exact API compatibility with dinner.gd, hulls_test.gd, and campaign_clock.gd.
const Cast = preload("res://game/art/cast.gd")
const ChefLive2D = preload("res://game/art/chef_live2d.gd")
const VisitorLive2D = preload("res://game/art/visitor_live2d.gd")
const GuardLive2D = preload("res://game/art/guard_live2d.gd")
const Hulls = preload("res://game/art/hulls.gd")
const Interior = preload("res://game/food/interior.gd")
const Motion = preload("res://game/food/service_motion.gd")
const Shift = preload("res://game/food/shift.gd")
const Post = preload("res://game/food/convoy_post.gd")
const BentoArt = preload("res://game/food/bento_art.gd")
const WildTray = preload("res://game/food/wild_tray.gd")

const BG_DINER: Texture2D = preload("res://game/art/v23/stages/stage_03_night_diner.jpg")
const BAR_MASK: Texture2D = preload("res://game/art/v23/stages/stage_03_bar_front_mask.png")
const DOOR_MASK: Texture2D = preload("res://game/art/v23/stages/stage_03_door_front_mask.png")
const DISH_TEXS := [
	preload("res://game/art/v23/diner/diner_dish_0.png"),
	preload("res://game/art/v23/diner/diner_dish_1.png"),
	preload("res://game/art/v23/diner/diner_dish_2.png"),
	preload("res://game/art/v23/diner/diner_dish_3.png"),
]
const SOUS_PAN: Texture2D = preload("res://game/art/v23/diner/sous_rig/frying_pan.png")
const SOUS_HAND_PAN: Texture2D = preload("res://game/art/v23/diner/sous_rig/hand_pan.png")
const SOUS_HAND_PAN_BACK: Texture2D = preload("res://game/art/v23/diner/sous_rig/hand_pan_back.png")
const SOUS_HAND_SPAT: Texture2D = preload("res://game/art/v23/diner/sous_rig/hand_spat.png")
const SOUS_HAND_SPAT_BACK: Texture2D = preload("res://game/art/v23/diner/sous_rig/hand_spat_back.png")
const SOUS_CUFF: Texture2D = preload("res://game/art/v23/diner/sous_rig/sleeve_cuff.png")
const SOUS_SLEEVE: Texture2D = preload("res://game/art/v23/diner/sous_rig/sleeve.png")
const SOUS_HAT: Texture2D = preload("res://game/art/v23/diner/sous_rig/sous_chef_hat.png")
const GUARD_HIT_VFX := [
	preload("res://game/art/v23/vfx/guard_hit_0.png"),
	preload("res://game/art/v23/vfx/guard_hit_1.png"),
	preload("res://game/art/v23/vfx/guard_hit_2.png"),
]

const GOLD := Color("ffc966")
const MINT := Color("6ee6c2")
const HOT := Color("ff6744")
const INK := Color("130f21")
const ZOOM := 2.25
const GROUND := 570
const DOCK_TIME := 1.45
const DOOR_OFFSET := Vector2(-3, -4)
const BOARDING_END := 34.0
# Native 16:9 stage shifted up by 86px so counter/stools/floor sit cleanly above the y=570 ticket rail!
const STAGE_RECT := Rect2(0.0, -86.0, 1440.0, 810.0)
const BASE_SEATS_X_1120 := [390.0, 460.0, 530.0, 602.0, 670.0]

var shift: Shift
var decor: Interior
var t := 0.0
var motion := Motion.new()
var view: Dictionary
var gestures := 0.0
var _fraction := 0.0
var _guard_goal := 0.0
var _guard_walk_phase := 0.0
var _guard_facing := 1
var _guard_moving := false
var _guard_flash_t := 0.0
var _guard_target_seat := -1
var _draw_time: float:
	get: return t + _fraction
var _draw_gestures: float:
	get: return gestures + _fraction / sqrt(float(shift.d.speed)) if shift.d.stage == "service" else gestures + _fraction
var scenery: Node2D
var last_sky := -1.0
var elapsed := 0.0
var security := 0.0
var focus_index := -1
var departures: Array[Dictionary] = []


static func _stage_pt(x1120: float, y630: float) -> Vector2:
	return Vector2(x1120 * (1440.0 / 1120.0), y630 * (810.0 / 630.0) - 86.0)


func guest_hit_rect(i: int) -> Rect2:
	var sx1120 := _seat_x1120(i)
	var anchor := _stage_pt(sx1120, 456.0) + Vector2(0.0, 14.0)
	var gh := 108.0
	var w := 76.0 if decor.amount <= 5 else 64.0
	return Rect2(roundf(anchor.x - w * 0.5), roundf(anchor.y - gh - 48.0), w, gh + 62.0)


func trigger_guard(seat_idx: int) -> void:
	_guard_flash_t = 1.45
	_guard_target_seat = seat_idx


func _seat_x1120(i: int) -> float:
	var n: int = maxi(1, decor.amount)
	match n:
		1:
			return 530.0
		2:
			return [460.0, 602.0][clampi(i, 0, 1)]
		3:
			return [390.0, 530.0, 670.0][clampi(i, 0, 2)]
		4:
			return [390.0, 460.0, 602.0, 670.0][clampi(i, 0, 3)]
		5:
			return BASE_SEATS_X_1120[clampi(i, 0, 4)]
	var lo := 372.0 if n >= 6 else 402.0
	var hi := 688.0 if n >= 6 else 658.0
	return lerpf(lo, hi, float(i) / float(n - 1))


## Unified Live2D visitor rig ID for every diner archetype — identical across walking-in, seated, eating & leaving!
func _kind_visitor_id(kind: String) -> String:
	match kind:
		"jelly", "slug", "coral", "octo", "traveler":
			return "caravan_jelly"
		"pilot", "courier", "avian":
			return "quest_courier"
		"cat", "critic", "merchant":
			return "quest_critic"
		"moss", "scholar", "fluff":
			return "quest_scholar"
		"mystic", "oracle":
			return "caravan_mystic"
		_:
			return "caravan_trader"


func _dish_idx(dish_id: String) -> int:
	return posmod(dish_id.hash(), DISH_TEXS.size())


func _init(model: Shift) -> void:
	shift = model
	shift.departing.connect(_depart)
	decor = Interior.new(Hulls.selected(), shift.d.slots.size(), shift.level("stove"), shift.level("cook") > 0)
	scale = Vector2(ZOOM, ZOOM)
	var framed := shift.level("hangar") > 0 or int(Game.s.get("climate", 0)) > 0
	var center: int = [849, 825, 838, 851, 831][decor.hull] if framed else 760
	position = (Vector2(center, GROUND) - decor.pivot * ZOOM).round()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	scenery = Node2D.new()
	scenery.show_behind_parent = true
	add_child(scenery)
	t = float(shift.d.clock)
	gestures = t
	view = shift.d
	if shift.d.stage != "prep":
		elapsed = DOCK_TIME - (float(shift.d.next) if shift.d.index == 0 else 0.0)


func _step_height(x: float, traveller: bool) -> float:
	if not traveller and x < 0:
		return lerpf(decor.area.size.y, decor.pivot.y, clampf(-x / decor.ramp_width, 0.0, 1.0))
	return decor.area.size.y


func docking_delay() -> float:
	if shift.d.shuttle.total > 0 and Game.settings.motion:
		return maxf(0.0, DOCK_TIME - elapsed)
	return 0.0


func _depart(_kind: String) -> void:
	# _draw_moving_guest already walks every leaving guest cleanly out through
	# the arched doorway to alpha=0 during Shift.LEAVING; never spawn a second ghost.
	departures.clear()


func advance_story(duration: float) -> void:
	motion.begin(shift.d, t)
	shift.advance(duration, motion.remember)


func animate(dt: float) -> void:
	t += dt
	gestures += dt / sqrt(float(shift.d.speed)) if shift.d.stage == "service" else dt
	elapsed += dt
	if not departures.is_empty():
		departures.clear()
	if _guard_flash_t > 0.0:
		_guard_flash_t = maxf(0.0, _guard_flash_t - dt)
		if _guard_flash_t <= 0.0:
			_guard_target_seat = -1
	if shift.level("guard") > 0:
		var target := 1.0 if _guard_flash_t > 0.0 else 0.0
		for guest in shift.d.slots:
			var st := str(guest.get("state", ""))
			if st == "brawl" or (guest.get("saved", false) and st == "wait"):
				target = 1.0
		_guard_goal = target
		var old_sec := security
		security = move_toward(security, target, 1.8 * dt)
		var d_sec := security - old_sec
		if absf(d_sec) > 0.0002:
			_guard_facing = 1 if d_sec > 0.0 else -1
			_guard_moving = true
			var dx_px := absf(d_sec) * (468.0 - 286.0) * (1440.0 / 1120.0)
			_guard_walk_phase = fposmod(_guard_walk_phase + dx_px / GuardLive2D.stride_px(138.0), 1.0)
		else:
			_guard_moving = false
			_guard_facing = 1
	queue_redraw()


# DEV_REPLAY_BEGIN
func present_replay(seconds: float) -> void:
	var rate := float(shift.d.speed) if shift.d.stage == "service" else 1.0
	_fraction = seconds * rate
	queue_redraw()
# DEV_REPLAY_END


func pose() -> Dictionary:
	return motion.frame(shift.d, t, _fraction)


func seat(i: int) -> Vector2:
	return position + Vector2(decor.seat(i), decor.table_y) * ZOOM


func hit_area(i: int) -> Rect2:
	var at := seat(i)
	var left := maxf(at.x - 61, position.x)
	var right := minf(at.x + 61, position.x + decor.area.size.x * ZOOM)
	if i > 0:
		left = maxf(left, (seat(i - 1).x + at.x) * 0.5)
	if i + 1 < decor.amount:
		right = minf(right, (seat(i + 1).x + at.x) * 0.5)
	var top := position.y + minf(-1, decor.order_y - 14) * ZOOM
	return Rect2(roundf(left), roundf(top), roundf(right) - roundf(left), roundf(at.y + 14) - roundf(top))


const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")


func _glow(pos: Vector2, r: float, col: Color, a: float) -> void:
	if a <= 0.005 or r <= 0.5:
		return
	draw_texture_rect(SOFT_GLOW, Rect2(pos - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, Color(col, clampf(a * 0.85, 0.0, 1.0)))


func _steam(pos: Vector2, count: int, spread := 18.0) -> void:
	if not Game.settings.motion:
		return
	for i in count:
		var u := fposmod(_draw_time * 0.72 + float(i) / float(count), 1.0)
		var p := pos + Vector2(sin(u * 8.0 + float(i)) * spread * 0.45 + float(i % 3 - 1) * 5.0, -u * 52.0)
		var r := 3.5 + u * 6.5
		draw_circle(p, r, Color("ffefd4", 0.34 * (1.0 - u)))
		draw_circle(p - Vector2(1.0, 1.0), r * 0.52, Color("ffffff", 0.28 * (1.0 - u)))


static func _sous_elbow_ik(shoulder: Vector2, wrist: Vector2, l1: float, l2: float, bend_sign: float) -> Vector2:
	# Analytical 2-bone elbow IK (bend_sign = -1 bends elbow downward when facing left, preventing hyperextension).
	var diff := wrist - shoulder
	var raw_d := maxf(0.001, diff.length())
	var d := clampf(raw_d, absf(l1 - l2) + 2.0, (l1 + l2) * 0.96)
	var dir := diff / raw_d
	var perp := Vector2(-dir.y, dir.x) * bend_sign
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(0.0, l1 * l1 - a * a))
	return shoulder + dir * a + perp * h


func _draw_capsule_seg(a: Vector2, b: Vector2, r_a: float, r_b: float, col: Color) -> void:
	draw_circle(a, r_a, col)
	draw_circle(b, r_b, col)
	var diff := b - a
	if diff.length_squared() < 0.01:
		return
	var n := Vector2(-diff.y, diff.x).normalized()
	draw_colored_polygon(PackedVector2Array([
		a + n * r_a,
		b + n * r_b,
		b - n * r_b,
		a - n * r_a,
	]), col)


func _draw_sous_cuff(wrist: Vector2, forearm_dir: Vector2, sc: float, tint := Color.WHITE) -> void:
	var ang := forearm_dir.angle() + PI
	var sz := SOUS_CUFF.get_size() * sc
	draw_set_transform_matrix(_inv_xf() * Transform2D(ang, wrist))
	draw_texture_rect(SOUS_CUFF, Rect2(-sz * 0.5, sz), false, tint)
	draw_set_transform_matrix(_inv_xf())


func _draw_sous_arm(shoulder: Vector2, elbow: Vector2, wrist: Vector2, tint := Color.WHITE, draw_cuff := true, is_far := false) -> void:
	# Two-pass outline-first concentric 2-segment teal jacket sleeve:
	# Guarantees ZERO elbow cut-lines, ZERO shoulder gaps, and seamless wrist-to-glove connection!
	draw_set_transform_matrix(_inv_xf())
	var r_sh := 5.6 if is_far else 6.1
	var r_el := 5.1 if is_far else 5.5
	var r_wr := 4.4 if is_far else 4.7
	var out_w := 1.85
	var ink := Color("1e1b38") * tint
	var teal_sh := Color("346c78") * tint
	var teal_mid := Color("52a8a2") * tint
	var teal_hi := Color("7cdace") * tint

	# Pass 1: Continuous unified dark-indigo silhouette around shoulder, elbow hinge, and forearm
	_draw_capsule_seg(shoulder, elbow, r_sh + out_w, r_el + out_w, ink)
	_draw_capsule_seg(elbow, wrist, r_el + out_w, r_wr + out_w, ink)

	# Pass 2: Full shadow-teal interior (erases any internal elbow seam line!)
	_draw_capsule_seg(shoulder, elbow, r_sh, r_el, teal_sh)
	_draw_capsule_seg(elbow, wrist, r_el, r_wr, teal_sh)

	# Pass 3: Upper-lit mid-teal volume
	var up := Vector2(0.0, -0.85)
	_draw_capsule_seg(shoulder + up, elbow + up, r_sh * 0.78, r_el * 0.78, teal_mid)
	_draw_capsule_seg(elbow + up, wrist + up, r_el * 0.78, r_wr * 0.78, teal_mid)

	# Pass 4: Crisp top fabric highlight ridge
	var hi_sh := shoulder + Vector2(0.0, -r_sh * 0.42)
	var hi_el := elbow + Vector2(0.0, -r_el * 0.42)
	var hi_wr := wrist + Vector2(0.0, -r_wr * 0.42)
	_draw_capsule_seg(hi_sh, hi_el, 1.55, 1.35, teal_hi)
	_draw_capsule_seg(hi_el, hi_wr, 1.35, 1.20, teal_hi)

	# Pass 5: Subtle short inner-elbow cloth fold crease (never crosses full width)
	var u1 := (shoulder - elbow).normalized()
	var u2 := (wrist - elbow).normalized()
	var bis := (u1 + u2)
	if bis.length_squared() > 0.01:
		var crease_dir := bis.normalized()
		draw_line(elbow + crease_dir * (r_el * 0.25), elbow + crease_dir * (r_el * 0.78), Color("243e58") * tint, 1.3, true)

	if draw_cuff:
		var fa_dir := (wrist - elbow).normalized()
		_draw_sous_cuff(wrist, fa_dir, 0.56 if is_far else 0.59, tint)


func _draw_sous_chef(cooking: bool) -> void:
	# Anatomically unbroken 2-bone IK Sous-Chef standing behind the right stove burner:
	# - Clean sous_body_chef.png torso & crisp white chef apron (zero clipboard smear, zero 3rd glove)
	# - Far (right) arm emerges from behind front-left chest -> elbow -> forearm -> dual-layer glove gripping spatula
	# - Near (left) arm emerges from right shoulder -> downward-bent elbow -> forearm -> dual-layer glove gripping pan handle
	var gt := _draw_gestures
	var stir := gt * 6.8 + 1.3
	var hp := Vector2(776.0, 458.0)
	var pan_base := Vector2(698.0, 416.0)
	var cycle := fposmod(gt + 2.1, 4.8)
	var toss_u := clampf((cycle - 2.6) / 0.95, 0.0, 1.0) if (cooking and cycle >= 2.6 and cycle <= 3.55) else -1.0
	var flick := sin(clampf((cycle - 2.5) / 0.42, 0.0, 1.0) * PI) if (cooking and cycle >= 2.5 and cycle < 2.92) else 0.0
	var flare := (0.48 + 0.22 * sin(gt * 13.0) + 0.42 * flick) if cooking else 0.20

	# Sync shoulder sockets with VisitorLive2D's exact torso breathing & sway so arms stay 100% locked!
	var h_act := "greet" if cooking else "idle"
	var m := VisitorLive2D.sample_motion(h_act, gt if Game.settings.motion else 0.0, 0.8)
	var rig_sc := 120.0 / 214.0
	var body_off := Vector2(-float(m.body_x) * 2.0 * rig_sc, (float(m.breath) - 0.5) * 2.0 * rig_sc)

	# 1. Animated burner flames strictly UNDER Sous-Chef's frying pan on the right stove burner
	var flame_p := pan_base + Vector2(0.0, 12.0)
	_glow(flame_p, 26.0 + flare * 8.0, Color("ff9a3c"), 0.30 + flare * 0.22)
	var wf_tex: Texture2D = ChefLive2D.TEX_WOK_FLAMES[posmod(floori(gt * 10.0 + 1.0), ChefLive2D.TEX_WOK_FLAMES.size())]
	var fw := 36.0 + flare * 7.0
	var fh := 30.0 + flare * 8.0
	draw_texture_rect(wf_tex, Rect2(flame_p.x - fw * 0.5, flame_p.y - fh * 0.85, fw, fh), false, Color(1.0, 1.0, 1.0, 0.95 if cooking else 0.55))

	# Compute frying pan transform (slight clockwise +0.07 rad keeps wooden handle comfortably below the far arm!)
	var pan_p := pan_base + Vector2(-cos(stir) * 2.0 - flick * 2.0 if cooking else 0.0, sin(stir) * 1.2 - flick * 5.8 if cooking else 0.0)
	var pan_rot := (0.07 - sin(stir) * 0.038 + flick * 0.18) if cooking else 0.07
	var pan_sc := 0.68
	var pan_xf := Transform2D(pan_rot, pan_p)
	# Measured on frying_pan.png (128x41): bowl center=(34,21), wooden handle=(96..126, y=4..11); gripping at (111,8.5) shows wood emerging from fingers!
	var handle_grip := pan_xf * (Vector2(111.0 - 34.0, 8.5 - 21.0) * pan_sc)
	var bowl_c := pan_xf * Vector2(0.0, -3.0)

	# Compute Far (spatula) arm kinematics: shoulder behind chest -> natural bent elbow cleanly ABOVE near hand -> forearm -> aligned wrist
	var sh_far := hp + Vector2(-14.0, -56.0) + body_off
	var spat_grip := pan_p + Vector2(18.0 + (cos(stir) * 3.8 if cooking else sin(gt * 2.2) * 1.1), -23.0 + (sin(stir * 2.0) * 2.0 - flick * 1.8 if cooking else 0.0))
	var tip_target := bowl_c + Vector2(sin(stir) * 5.5 if cooking else 0.0, -1.0)
	var spat_ang := (tip_target - spat_grip).angle()
	var hsp_sc := 0.56
	# First estimate elbow using nominal wrist, then lock hand_spat_rot smoothly toward forearm axis so ZERO wrist kink occurs!
	var est_wrist_far := spat_grip + Vector2(7.5, 2.2)
	var elbow_far := _sous_elbow_ik(sh_far, est_wrist_far, 20.5, 19.5, -1.0)
	var fa_far_ang := (est_wrist_far - elbow_far).angle() + PI
	var hand_spat_rot := clampf(lerpf((spat_ang - 2.33) * 0.5 + 0.22, fa_far_ang, 0.55), -0.10, 0.55)
	# Exact wrist socket inside hand_spat.png (36x34): grip=(13,15), wrist socket=(26.5,17)
	var wrist_far := spat_grip + (Vector2(26.5 - 13.0, 17.0 - 15.0) * hsp_sc).rotated(hand_spat_rot)
	elbow_far = _sous_elbow_ik(sh_far, wrist_far, 20.5, 19.5, -1.0)
	var far_tint := Color(0.90, 0.92, 0.96, 1.0)

	# Compute Near (pan-holding) arm kinematics: right shoulder -> relaxed downward elbow -> forearm -> wrist socket
	var sh_near := hp + Vector2(17.0, -48.0) + body_off
	var hpn_sc := 0.58
	var hand_pan_rot := pan_rot * 0.85 - 0.10
	# Exact wrist socket inside hand_pan.png (36x28): grip=(13,14), wrist socket=(26.5,14)
	var wrist_near := handle_grip + (Vector2(26.5 - 13.0, 14.0 - 14.0) * hpn_sc).rotated(hand_pan_rot)
	var elbow_near := _sous_elbow_ik(sh_near, wrist_near, 20.5, 19.5, -1.0)

	# 2. Far Arm Sleeve drawn BEHIND torso (shoulder root seamlessly occluded behind front-left chest!)
	_draw_sous_arm(sh_far, elbow_far, wrist_far, far_tint, false, true)

	# 3. Sous-Chef Live2D actor (clean sous_body_chef.png + goggles-free sous_head_chef.png; facing LEFT!)
	VisitorLive2D.draw_visitor(self, "quest_courier", _inv_xf() * hp, 120.0 / ZOOM, -1, h_act, gt, 0.8, -0.55, 0.0, Color.WHITE, Game.settings.motion, -1.0, true, -1.0, true)
	draw_set_transform_matrix(_inv_xf())

	# 4. Dual-layer Near Hand Back Palm (behind pan handle!) -> Cast-Iron Frying Pan -> Sizzling Food & Steam
	var hpn_sz := SOUS_HAND_PAN.get_size() * hpn_sc
	draw_set_transform_matrix(_inv_xf() * Transform2D(hand_pan_rot, handle_grip))
	draw_texture_rect(SOUS_HAND_PAN_BACK, Rect2(-Vector2(13.0, 14.0) * hpn_sc, hpn_sz), false, Color.WHITE)
	var psz := SOUS_PAN.get_size() * pan_sc
	draw_set_transform_matrix(_inv_xf() * pan_xf)
	draw_texture_rect(SOUS_PAN, Rect2(-Vector2(34.0, 21.0) * pan_sc, psz), false, Color.WHITE)
	draw_set_transform_matrix(_inv_xf())

	if cooking:
		if toss_u >= 0.0:
			for m_i in 3:
				var mu := clampf((toss_u - float(m_i) * 0.07) / 0.80, 0.0, 1.0)
				if mu <= 0.0 or mu >= 1.0:
					continue
				var arc_h := (24.0 + float(m_i % 2) * 9.0) * sin(mu * PI)
				var mx := bowl_c.x + float(m_i - 1) * 7.5 * (0.7 + 0.35 * sin(mu * PI))
				var my := bowl_c.y - 3.0 - arc_h
				var ftex: Texture2D = ChefLive2D.TEX_COOK_FOOD[(m_i + 1) % ChefLive2D.TEX_COOK_FOOD.size()]
				draw_set_transform_matrix(_inv_xf() * Transform2D(mu * TAU * (-1.0 if m_i % 2 == 0 else 1.0), Vector2(mx, my)))
				draw_texture_rect(ftex, Rect2(-7.0, -7.0, 14.0, 14.0), false, Color.WHITE)
		else:
			for b in 3:
				var bx := bowl_c.x + float(b - 1) * 7.2 + sin(gt * 8.5 + float(b) * 1.9) * 1.8
				var by := bowl_c.y - 2.0 - absf(sin(gt * 10.0 + float(b) * 1.7)) * 3.5
				var ftex: Texture2D = ChefLive2D.TEX_COOK_FOOD[(b + 1) % ChefLive2D.TEX_COOK_FOOD.size()]
				draw_set_transform_matrix(_inv_xf() * Transform2D(sin(gt * 6.5 + float(b)) * 0.25, Vector2(bx, by)))
				draw_texture_rect(ftex, Rect2(-6.5, -6.5, 13.0, 13.0), false, Color.WHITE)
		draw_set_transform_matrix(_inv_xf())
		_steam(bowl_c + Vector2(0.0, -8.0), 3, 10.0)
	else:
		_steam(bowl_c + Vector2(0.0, -6.0), 2, 7.0)

	# 5. Dual-layer Far Spatula Grip (back palm -> wooden spatula dipping INTO bowl -> front curled fingers -> rolled wrist cuff!)
	var hsp_sz := SOUS_HAND_SPAT.get_size() * hsp_sc
	draw_set_transform_matrix(_inv_xf() * Transform2D(hand_spat_rot, spat_grip))
	draw_texture_rect(SOUS_HAND_SPAT_BACK, Rect2(-Vector2(13.0, 15.0) * hsp_sc, hsp_sz), false, Color.WHITE)
	var stex := ChefLive2D.TEX_SPATULA
	var s_sc := 0.31
	var ssz := stex.get_size() * s_sc
	draw_set_transform_matrix(_inv_xf() * Transform2D(spat_ang + 0.768, spat_grip))
	draw_texture_rect(stex, Rect2(-Vector2(45.0, 71.0) * s_sc, ssz), false, Color.WHITE)
	draw_set_transform_matrix(_inv_xf() * Transform2D(hand_spat_rot, spat_grip))
	draw_texture_rect(SOUS_HAND_SPAT, Rect2(-Vector2(13.0, 15.0) * hsp_sc, hsp_sz), false, Color.WHITE)
	# Rolled teal cuff closes cleanly OVER the far white glove's wrist socket, locking seamlessly to the forearm sleeve!
	_draw_sous_cuff(wrist_far, (wrist_far - elbow_far).normalized(), 0.56, far_tint)

	# 6. Near Hand Front Fingers (wrapping OVER wooden pan handle!) -> Near 2-Bone IK Arm Sleeve + Rolled Cuff!
	draw_set_transform_matrix(_inv_xf() * Transform2D(hand_pan_rot, handle_grip))
	draw_texture_rect(SOUS_HAND_PAN, Rect2(-Vector2(13.0, 14.0) * hpn_sc, hpn_sz), false, Color.WHITE)
	_draw_sous_arm(sh_near, elbow_near, wrist_near, Color.WHITE, true, false)
	draw_set_transform_matrix(_inv_xf())


func _draw_chef_and_crew() -> void:
	var cooking: bool = view.stage == "prep"
	var helper_busy: bool = view.stage == "prep"
	for guest in view.slots:
		if guest.get("state") == "cook":
			if guest.lane == "cook":
				helper_busy = true
			else:
				cooking = true
	# Rich 60fps Live2D Skeletal Chef elevated cleanly behind the wooden bar counter (left stove burner)
	var chef_pos := _stage_pt(456.0, 424.0)
	var look := int(Game.s.get("look", 0))
	ChefLive2D.draw_kitchen_chef(self, _inv_xf() * chef_pos, _draw_gestures, look, cooking, 1.54 / ZOOM)
	draw_set_transform_matrix(_inv_xf())

	# Live2D Sous-Chef cooking actively on the right stove burner when hired!
	if shift.level("cook") > 0:
		_draw_sous_chef(helper_busy or cooking)


func _guard_strike_info() -> Dictionary:
	var brawl_idx := -1
	for i in range(view.slots.size()):
		if str(view.slots[i].get("state", "")) == "brawl":
			brawl_idx = i
			break
	var g_prog := move_toward(security, _guard_goal, 1.8 * _fraction)
	var target_x1120 := clampf(_seat_x1120(brawl_idx) - 62.0, 310.0, 626.0) if brawl_idx >= 0 else 468.0
	var g_act := "idle"
	if _guard_moving or absf(g_prog - _guard_goal) > 0.02:
		g_act = "walk"
	elif g_prog > 0.72 and brawl_idx >= 0:
		g_act = "strike"
	var strike_u := fposmod(_draw_time * 1.9, 1.0)
	var hit_u := -1.0
	if shift.level("guard") > 0 and g_act == "strike" and strike_u >= 0.38 and strike_u <= 0.80:
		hit_u = clampf((strike_u - 0.38) / 0.42, 0.0, 1.0)
	return {
		"brawl_idx": brawl_idx,
		"g_prog": g_prog,
		"target_x1120": target_x1120,
		"g_act": g_act,
		"strike_u": strike_u,
		"hit_u": hit_u,
	}


func _draw_seated_guest(i: int, guest: Dictionary, ginfo: Dictionary) -> void:
	var sx1120 := _seat_x1120(i)
	var sp := _stage_pt(sx1120, 456.0)
	var vid := _kind_visitor_id(str(guest.kind))
	var st := str(guest.state)
	var live_act := "eat" if st == "eat" else ("brawl" if st == "brawl" else "sit")
	# Exact same Live2D character as walking-in: hips rest squarely ON wooden barstool seat,
	# legs/boots clearly visible dangling naturally in front of the stool!
	var anchor := sp + Vector2(0.0, 0.0 if vid == "caravan_jelly" else 14.0)
	var guest_tint := Color.WHITE
	var hit_u := float(ginfo.hit_u) if int(ginfo.brawl_idx) == i else -1.0
	if hit_u >= 0.0:
		live_act = "hit"
		# Crisp knockback recoil, shiver shake & bright electric stun flash when struck by guard's plasma baton!
		var recoil := sin(hit_u * PI)
		var shake := sin(hit_u * TAU * 3.5) * (1.0 - hit_u)
		anchor += Vector2(recoil * 11.0 + shake * 3.5, -recoil * 4.5 + absf(shake) * 2.5)
		var flash := sin(clampf(hit_u / 0.52, 0.0, 1.0) * PI)
		guest_tint = Color.WHITE.lerp(Color(1.95, 2.15, 2.35, 1.0), flash * 0.88)
	var gh := 108.0
	VisitorLive2D.draw_visitor(self, vid, _inv_xf() * anchor, gh / ZOOM, 1, live_act, _draw_time, float(i) * 1.37, 0.15, 0.0, guest_tint, Game.settings.motion, -1.0, false, hit_u)
	draw_set_transform_matrix(_inv_xf())

	var gx := anchor.x
	var gy := anchor.y - gh
	var bubble_pos := Vector2(gx, gy - 18.0)
	if st in ["mad", "brawl"]:
		_glow(Vector2(gx, gy + 30.0), 48.0, HOT, 0.42 if st == "brawl" else 0.25)
		draw_circle(bubble_pos, 18.0, Color("381018ee"))
		draw_arc(bubble_pos, 18.0, 0, TAU, 24, HOT, 2.5, true)
		draw_rect(Rect2(bubble_pos.x - 2.5, bubble_pos.y - 11.0, 5.0, 13.0), GOLD)
		draw_rect(Rect2(bubble_pos.x - 2.5, bubble_pos.y + 5.0, 5.0, 4.5), GOLD)
	elif st == "wait":
		var tint := MINT if view.ticket == i else (HOT if Shift.time_left(guest) < 5 else GOLD)
		var by := bubble_pos.y + sin(_draw_time * 2.8 + float(i)) * 3.0
		if focus_index == i:
			by -= 5.0
			_glow(Vector2(gx, by), 36.0, tint, 0.48)
		draw_circle(Vector2(gx, by), 22.0, Color("0d182ae8"))
		draw_arc(Vector2(gx, by), 22.0, 0, TAU, 28, tint, 2.5, true)
		var dtex: Texture2D = DISH_TEXS[_dish_idx(str(guest.dish))]
		draw_texture_rect(dtex, Rect2(gx - 15.0, by - 13.0, 30.0, 26.0), false)
	elif st == "eat":
		if guest.time < 1.2:
			_glow(bubble_pos, 26.0, GOLD, 0.42)
		var heart_u := fposmod(_draw_time * 0.9 + float(i) * 0.37, 1.0)
		var hp := bubble_pos + Vector2(sin(heart_u * TAU) * 10.0, -heart_u * 26.0)
		draw_circle(hp, 3.2, Color(GOLD, sin(heart_u * PI) * 0.85))
	if guest.get("courier", false):
		Post.messenger(self, bubble_pos + Vector2(0, -18), guest, _draw_time)


func _inv_xf() -> Transform2D:
	return Transform2D(0.0, Vector2.ONE / ZOOM, 0.0, -position / ZOOM)


func _draw_moving_guest(i: int, guest: Dictionary) -> void:
	var arriving: bool = guest.state == "arrive"
	var duration := float(guest.duration) if arriving else Shift.LEAVING
	var u := clampf(float(guest.time) / maxf(0.01, duration), 0.0, 1.0)
	var dest_x := _seat_x1120(i)
	# Route cleanly THROUGH the real arched wooden doorway (x1120=221..270 -> corridor behind wall at 196)!
	var door_x := 196.0
	var x1120 := lerpf(door_x, dest_x, smoothstep(0.0, 0.82, u)) if arriving else lerpf(dest_x, door_x, smoothstep(0.18, 1.0, u))
	# Transition smoothly from doorway floor threshold (y630=472) onto main aisle (496) -> barstool hop (446)
	var aisle_t := smoothstep(232.0, 284.0, x1120)
	var floor_y := lerpf(472.0, 496.0, aisle_t)
	var hop := smoothstep(0.82, 1.0, u) if arriving else (1.0 - smoothstep(0.0, 0.18, u))
	var y630 := lerpf(floor_y, 446.0, hop) - sin(hop * PI) * 14.0
	var pos := _stage_pt(x1120, y630)
	var vid := _kind_visitor_id(str(guest.kind))
	var facing := 1 if arriving else -1
	var act := "sit" if hop > 0.72 else "walk"
	var dist_px := absf((x1120 - door_x) if arriving else (dest_x - x1120)) * (1440.0 / 1120.0)
	var w_phase := fposmod(dist_px / VisitorLive2D.stride_px(106.0), 1.0)
	var alpha := smoothstep(194.0, 218.0, x1120)
	if alpha <= 0.01:
		return
	VisitorLive2D.draw_visitor(self, vid, _inv_xf() * pos, 106.0 / ZOOM, facing, act, _draw_time, float(i) * 1.37, 0.0, 0.0, Color(1.0, 1.0, 1.0, alpha), Game.settings.motion, w_phase)
	draw_set_transform_matrix(_inv_xf())


func _draw_plates() -> void:
	for i in range(view.slots.size()):
		var sx1120 := _seat_x1120(i)
		var dp := _stage_pt(sx1120, 404.0)
		var guest: Dictionary = view.slots[i]
		var st := str(guest.get("state", ""))
		if view.stage == "prep":
			var dtex: Texture2D = DISH_TEXS[i % DISH_TEXS.size()]
			draw_texture_rect(dtex, Rect2(dp.x - 24.0, dp.y - 24.0, 48.0, 38.0), false)
		elif st == "eat":
			var dtex: Texture2D = DISH_TEXS[_dish_idx(str(guest.dish))]
			draw_texture_rect(dtex, Rect2(dp.x - 26.0, dp.y - 28.0, 52.0, 42.0), false)
			_steam(dp + Vector2(0, -18), 3, 10.0)
		elif st == "fly":
			var u := clampf(float(guest.time) / Shift.FLIGHT, 0.0, 1.0)
			var start_p := _stage_pt(515.0, 392.0)
			var cur := start_p.lerp(dp, u) - Vector2(0.0, sin(u * PI) * 86.0)
			_glow(cur, 30.0, GOLD, 0.55)
			var dtex: Texture2D = DISH_TEXS[_dish_idx(str(guest.dish))]
			draw_texture_rect(dtex, Rect2(cur.x - 26.0, cur.y - 26.0, 52.0, 42.0), false)
		elif st in ["wait", "cook"]:
			# Tiny glowing tea mug on the bar counter
			draw_rect(Rect2(dp.x - 8.0, dp.y - 12.0, 16.0, 16.0), Color("162436"))
			draw_rect(Rect2(dp.x - 6.0, dp.y - 10.0, 12.0, 12.0), Color("5dc4bc"))
			draw_rect(Rect2(dp.x - 4.0, dp.y - 10.0, 4.0, 10.0), Color("aef4ea"))


func _draw_departures() -> void:
	# Leaving guests already exit cleanly through the doorway in _draw_moving_guest.
	return


func _draw_guard(ginfo: Dictionary) -> void:
	if shift.level("guard") <= 0:
		return
	var g_prog := float(ginfo.g_prog)
	var target_x1120 := float(ginfo.target_x1120)
	var gx1120 := lerpf(286.0, target_x1120, g_prog)
	var gp := _stage_pt(gx1120, 498.0)
	var g_h := 138.0
	var g_act := str(ginfo.g_act)
	var frac_dx := absf(g_prog - security) * absf(target_x1120 - 286.0) * (1440.0 / 1120.0)
	var g_phase := fposmod(_guard_walk_phase + frac_dx / GuardLive2D.stride_px(g_h), 1.0)
	GuardLive2D.draw_guard(self, _inv_xf() * gp, g_h / ZOOM, _guard_facing, g_act, _draw_time, g_phase, float(ginfo.strike_u))
	draw_set_transform_matrix(_inv_xf())

	# Formal 3-frame electric impact starburst + flying stun sparks right on the struck guest!
	var hit_u := float(ginfo.hit_u)
	var brawl_idx := int(ginfo.brawl_idx)
	if hit_u >= 0.0 and brawl_idx >= 0:
		var impact_pt := _stage_pt(_seat_x1120(brawl_idx), 426.0) + Vector2(sin(hit_u * PI) * 8.0, -4.0)
		var h_idx := clampi(int(hit_u * float(GUARD_HIT_VFX.size())), 0, GUARD_HIT_VFX.size() - 1)
		var h_tex: Texture2D = GUARD_HIT_VFX[h_idx]
		var burst_sc := 0.82 + 0.46 * sin(hit_u * PI)
		var hsz := h_tex.get_size() * burst_sc
		var alpha := clampf(1.0 - maxf(0.0, (hit_u - 0.65) / 0.35), 0.0, 1.0)
		_glow(impact_pt, 56.0 * burst_sc, Color("6cf8ff"), 0.52 * alpha)
		draw_texture_rect(h_tex, Rect2(impact_pt - hsz * 0.5, hsz), false, Color(1.0, 1.0, 1.0, alpha))
		for k in 6:
			var ang := -0.9 + float(k) * 0.58 + hit_u * 0.25
			var r0 := 14.0 + hit_u * 34.0
			var r1 := r0 + (1.0 - hit_u) * 14.0
			var col := Color("78f8ff", alpha) if k % 2 == 0 else Color("ffe898", alpha)
			draw_line(impact_pt + Vector2.from_angle(ang) * r0, impact_pt + Vector2.from_angle(ang) * r1, col, 2.4, true)


func _draw() -> void:
	view = pose()
	draw_set_transform_matrix(_inv_xf())
	# 1. Full-bleed Night Diner interior cutaway (14_night_restaurant_scene.jpg)
	draw_texture_rect(BG_DINER, STAGE_RECT, false)
	# Subtle twinkling stars outside the panoramic spacecraft glass & warm hanging lantern glow
	if Game.settings.motion:
		for i in 12:
			var fi := float(i)
			var sx := 980.0 + fposmod(fi * 43.0, 340.0)
			var sy := 150.0 + fposmod(fi * 31.0, 180.0)
			var sa := 0.35 + 0.55 * absf(sin(_draw_time * 2.2 + fi * 1.4))
			draw_circle(Vector2(sx, sy), 1.6 if i % 3 else 2.4, Color("fffbe6", sa))
		for lx in [490.0, 620.0, 760.0, 895.0]:
			var pulse := 0.16 + 0.04 * sin(_draw_time * 2.6 + lx * 0.02)
			_glow(Vector2(lx, 260.0), 68.0, Color("ffbe62"), pulse)
	# 2. Chef & Sous-Chef cooking actively on both stove burners behind the bar
	_draw_chef_and_crew()
	# 3. Exact counter-front occlusion mask (hides Chef & Sous-Chef legs naturally behind wooden bar!)
	draw_texture_rect(BAR_MASK, STAGE_RECT, false)
	# 4. Counter dishes & flying sizzling plates
	_draw_plates()
	# 5. Moving / entering / leaving guests passing through the arched doorway (never drawn during settlement report!)
	var in_report: bool = str(view.get("stage", "")) == "report" or (shift != null and str(shift.d.get("stage", "")) == "report")
	if not in_report:
		for i in range(view.slots.size()):
			var guest: Dictionary = view.slots[i]
			if guest.get("state") in ["arrive", "leave"]:
				_draw_moving_guest(i, guest)
	# 5b. Foreground Left Bulkhead & Arched Doorway Jamb Mask — guests exit cleanly BEHIND wall & frame!
	draw_texture_rect(DOOR_MASK, STAGE_RECT, false)
	# 6. Seated guests sitting squarely on the wooden barstools (with guard impact recoil/flash!)
	var ginfo := _guard_strike_info()
	for i in range(view.slots.size()):
		var guest: Dictionary = view.slots[i]
		if not guest.is_empty() and not guest.state in ["arrive", "leave"]:
			_draw_seated_guest(i, guest, ginfo)
	# 7. Articulated Live2D Security Guard patrolling, striking with plasma slash VFX & triggering target hit burst
	_draw_guard(ginfo)
	# Extend warm starport diner framing cleanly down to y=636 (dock top); warm walnut base sits solely behind/below the dock.
	draw_rect(Rect2(0, 636, 1440, 174), Color("1e140d"))
	draw_set_transform_matrix(Transform2D.IDENTITY)
