extends Node2D
## Full-bleed Hi-Bit v2.3 Night Diner cutaway stage (matching 14_night_restaurant_scene.jpg).
## Keeps exact API compatibility with dinner.gd, hulls_test.gd, and campaign_clock.gd.
const Cast = preload("res://game/art/cast.gd")
const Hulls = preload("res://game/art/hulls.gd")
const Interior = preload("res://game/food/interior.gd")
const Motion = preload("res://game/food/service_motion.gd")
const Shift = preload("res://game/food/shift.gd")
const Post = preload("res://game/food/convoy_post.gd")
const BentoArt = preload("res://game/food/bento_art.gd")
const WildTray = preload("res://game/food/wild_tray.gd")

const BG_DINER: Texture2D = preload("res://game/art/v23/stages/stage_03_night_diner.jpg")
const BAR_MASK: Texture2D = preload("res://game/art/v23/stages/stage_03_bar_front_mask.png")
const CHEF_COOK_0: Texture2D = preload("res://game/art/v23/diner/diner_chef_cook_0.png")
const CHEF_COOK_1: Texture2D = preload("res://game/art/v23/diner/diner_chef_cook_1.png")
const GUARD_TEX: Texture2D = preload("res://game/art/v23/diner/diner_security.png")
const BRAWLER_TEX: Texture2D = preload("res://game/art/v23/diner/diner_brawler.png")
const DISH_TEXS := [
	preload("res://game/art/v23/diner/diner_dish_0.png"),
	preload("res://game/art/v23/diner/diner_dish_1.png"),
	preload("res://game/art/v23/diner/diner_dish_2.png"),
	preload("res://game/art/v23/diner/diner_dish_3.png"),
]
const SEAT_TEXS := {
	"gulu": preload("res://game/art/v23/diner/diner_seat_gulu.png"),
	"cat": preload("res://game/art/v23/diner/diner_seat_cat.png"),
	"octo": preload("res://game/art/v23/diner/diner_seat_octo.png"),
	"fluff": preload("res://game/art/v23/diner/diner_seat_fluff.png"),
	"avian": preload("res://game/art/v23/diner/diner_seat_avian.png"),
}
const WALK_TEXS := {
	"gulu": preload("res://game/art/v23/visitors/strip_gulu_merchant.png"),
	"octo": preload("res://game/art/v23/visitors/strip_octopus_trader.png"),
	"cat": preload("res://game/art/v23/visitors/npc_cat.png"),
	"fluff": preload("res://game/art/v23/visitors/npc_fluff.png"),
	"avian": preload("res://game/art/v23/visitors/npc_avian.png"),
}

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


func _kind_archetype(kind: String) -> String:
	match kind:
		"jelly", "slug", "coral", "octo", "traveler":
			return "octo"
		"pilot", "courier", "avian":
			return "avian"
		"cat", "critic", "merchant":
			return "cat"
		"moss", "scholar", "fluff":
			return "fluff"
		_:
			return "gulu"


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


func _depart(kind: String) -> void:
	var at := t
	if not motion.samples.is_empty():
		at = motion.start + (shift.d.clock - motion.clock)
	departures.append({"kind": kind, "start": at})


func advance_story(duration: float) -> void:
	motion.begin(shift.d, t)
	shift.advance(duration, motion.remember)


func animate(dt: float) -> void:
	t += dt
	gestures += dt / sqrt(float(shift.d.speed)) if shift.d.stage == "service" else dt
	elapsed += dt
	while not departures.is_empty() and t - departures.front().start > 3.2:
		departures.pop_front()
	if shift.level("guard") > 0:
		var target := 0.0
		for guest in shift.d.slots:
			var st := str(guest.get("state", ""))
			if st == "brawl" or (guest.get("saved", false) and st == "wait"):
				target = 1.0
		_guard_goal = target
		security = move_toward(security, target, 1.8 * dt)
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


func _glow(pos: Vector2, r: float, col: Color, a: float) -> void:
	draw_circle(pos, r, Color(col, a * 0.16))
	draw_circle(pos, r * 0.62, Color(col, a * 0.28))
	draw_circle(pos, r * 0.30, Color(col.lightened(0.30), a * 0.40))


func _steam(pos: Vector2, count: int, spread := 18.0) -> void:
	if not Game.settings.motion:
		return
	for i in count:
		var u := fposmod(_draw_time * 0.72 + float(i) / float(count), 1.0)
		var p := pos + Vector2(sin(u * 8.0 + float(i)) * spread * 0.45 + float(i % 3 - 1) * 5.0, -u * 52.0)
		var r := 3.5 + u * 6.5
		draw_circle(p, r, Color("ffefd4", 0.34 * (1.0 - u)))
		draw_circle(p - Vector2(1.0, 1.0), r * 0.52, Color("ffffff", 0.28 * (1.0 - u)))


func _draw_chef_and_crew() -> void:
	var cooking: bool = view.stage == "prep"
	var helper_busy := false
	for guest in view.slots:
		if guest.get("state") == "cook":
			if guest.lane == "cook":
				helper_busy = true
			else:
				cooking = true
	var chef_pos := _stage_pt(505.0, 428.0)
	var chef_tex: Texture2D = CHEF_COOK_0 if (cooking and posmod(floori(_draw_gestures * 4.5), 2) == 1) else CHEF_COOK_1
	if not cooking:
		chef_tex = CHEF_COOK_0
	var ch := 148.0
	var cw := ch * (float(chef_tex.get_width()) / maxf(1.0, float(chef_tex.get_height())))
	var bob := sin(_draw_gestures * 4.2) * 3.0 if cooking else sin(_draw_gestures * 2.4) * 1.5
	draw_texture_rect(chef_tex, Rect2(chef_pos.x - cw * 0.5, chef_pos.y - ch * 0.82 + bob, cw, ch), false)
	if cooking:
		var wok := _stage_pt(495.0, 386.0)
		_glow(wok, 62.0, Color("ff9e42"), 0.55 + 0.16 * sin(_draw_time * 18.0))
		for i in 5:
			var fh := 16.0 + 9.0 * sin(_draw_time * 16.0 + float(i) * 2.1)
			var bx := wok.x - 16.0 + float(i) * 8.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(bx - 4.0, wok.y + 8.0), Vector2(bx + 4.0, wok.y + 8.0), Vector2(bx, wok.y + 8.0 - fh)
			]), Color("ff6c2b", 0.88))
			draw_colored_polygon(PackedVector2Array([
				Vector2(bx - 2.0, wok.y + 8.0), Vector2(bx + 2.0, wok.y + 8.0), Vector2(bx, wok.y + 8.0 - fh * 0.58)
			]), Color("ffe67d", 0.92))
		_steam(wok + Vector2(0, -10), 6, 22.0)

	# Sous-chef helper when hired
	if shift.level("cook") > 0:
		var hp := _stage_pt(592.0, 420.0)
		var htex: Texture2D = WALK_TEXS["avian"]
		var h_bob := sin(_draw_gestures * (5.5 if helper_busy else 2.6)) * 2.5
		draw_texture_rect(htex, Rect2(hp.x - 46.0, hp.y - 92.0 + h_bob, 92.0, 92.0), false)
		if helper_busy:
			_steam(hp + Vector2(0, -48), 3, 12.0)


func _draw_seated_guest(i: int, guest: Dictionary) -> void:
	var sx1120 := _seat_x1120(i)
	var sp := _stage_pt(sx1120, 448.0)
	var arch := _kind_archetype(str(guest.kind))
	var st := str(guest.state)
	var tex: Texture2D = BRAWLER_TEX if st == "brawl" else SEAT_TEXS[arch]
	var aspect := float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
	var gh := 120.0 if arch == "octo" else 132.0
	var gw := gh * aspect
	var bob := 0.0
	var jitter := 0.0
	if st == "eat":
		bob = -absf(sin(_draw_time * 7.5 + float(i))) * 4.5
	elif st == "brawl":
		jitter = sin(_draw_time * 32.0 + float(i)) * 4.0
	else:
		bob = sin(_draw_time * 2.8 + float(i) * 1.1) * 1.8
	# Anchor seated guest cleanly ON the wooden barstool top (y=448 -> feet/tentacles drape cleanly!)
	var gx := sp.x + jitter
	var gy := sp.y - gh * (0.62 if arch == "octo" else 0.72) + bob
	draw_texture_rect(tex, Rect2(gx - gw * 0.5, gy, gw, gh), false)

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
	var door_x := 200.0
	var x1120 := lerpf(door_x, dest_x, smoothstep(0.0, 0.82, u)) if arriving else lerpf(dest_x, door_x, smoothstep(0.18, 1.0, u))
	# Full enter -> hop-up onto stool (final 18% of arrive) / hop-down off stool -> exit (first 18% of leave)
	var hop := smoothstep(0.82, 1.0, u) if arriving else (1.0 - smoothstep(0.0, 0.18, u))
	var y630 := lerpf(486.0, 448.0, hop) - sin(hop * PI) * 14.0
	var pos := _stage_pt(x1120, y630)
	var arch := _kind_archetype(str(guest.kind))
	var facing := 1.0 if arriving else -1.0
	var is_strip := arch in ["gulu", "octo"]
	var tex: Texture2D = WALK_TEXS[arch]
	var gh := 134.0
	var gw := gh
	var bob := -absf(sin(_draw_time * 9.0 + float(i))) * (6.0 if (u < 0.82 or u > 0.18) else 0.0)
	draw_set_transform_matrix(_inv_xf() * Transform2D(0.0, Vector2(facing, 1.0), 0.0, pos + Vector2(0.0, bob)))
	if is_strip:
		var fr := posmod(floori(_draw_time * 8.0 + float(i)), 6)
		draw_texture_rect_region(tex, Rect2(-gw * 0.5, -gh * 0.72, gw, gh), Rect2(float(fr) * 280.0, 0.0, 280.0, 280.0))
	else:
		draw_texture_rect(tex, Rect2(-gw * 0.5, -gh * 0.72, gw, gh), false)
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
			var start_p := _stage_pt(505.0, 392.0)
			var cur := start_p.lerp(dp, u) - Vector2(0.0, sin(u * PI) * 86.0)
			_glow(cur, 30.0, GOLD, 0.55)
			var dtex: Texture2D = DISH_TEXS[_dish_idx(str(guest.dish))]
			draw_texture_rect(dtex, Rect2(cur.x - 26.0, cur.y - 26.0, 52.0, 42.0), false)
		elif st in ["wait", "cook"]:
			# Tiny glowing tea mug on the bar counter
			draw_rect(Rect2(dp.x - 8.0, dp.y - 12.0, 16.0, 16.0), Color("162436"))
			draw_rect(Rect2(dp.x - 6.0, dp.y - 10.0, 12.0, 12.0), Color("5dc4bc"))
			draw_rect(Rect2(dp.x - 4.0, dp.y - 10.0, 4.0, 10.0), Color("aef4ea"))


func _draw_departures_and_guard() -> void:
	for actor in departures:
		var age := _draw_time - float(actor.start)
		if age < 0.0:
			continue
		var x1120 := lerpf(420.0, 140.0, clampf(age / 2.2, 0.0, 1.0))
		var pos := _stage_pt(x1120, 486.0)
		var arch := _kind_archetype(str(actor.kind))
		var tex: Texture2D = WALK_TEXS[arch]
		draw_set_transform_matrix(_inv_xf() * Transform2D(0.0, Vector2(-1.0, 1.0), 0.0, pos))
		if arch in ["gulu", "octo"]:
			var fr := posmod(floori(_draw_time * 8.0), 6)
			draw_texture_rect_region(tex, Rect2(-64.0, -96.0, 128.0, 128.0), Rect2(float(fr) * 280.0, 0.0, 280.0, 280.0))
		else:
			draw_texture_rect(tex, Rect2(-64.0, -96.0, 128.0, 128.0), false)
		draw_set_transform_matrix(_inv_xf())

	if shift.level("guard") > 0:
		var g_prog := move_toward(security, _guard_goal, 1.25 * _fraction)
		var gx1120 := lerpf(240.0, 465.0, g_prog)
		var gp := _stage_pt(gx1120, 486.0)
		var gh := 152.0
		var gw := gh * (float(GUARD_TEX.get_width()) / maxf(1.0, float(GUARD_TEX.get_height())))
		if g_prog > 0.12:
			_glow(gp + Vector2(36.0, -76.0), 46.0, Color("66f2ff"), 0.42 * g_prog)
		draw_texture_rect(GUARD_TEX, Rect2(gp.x - gw * 0.5, gp.y - gh * 0.78, gw, gh), false)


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
	# 2. Chef & Sous-chef cooking behind the bar
	_draw_chef_and_crew()
	# 3. Exact counter-front occlusion mask (hides Chef's legs naturally behind wooden bar!)
	draw_texture_rect(BAR_MASK, STAGE_RECT, false)
	# 4. Counter dishes & flying sizzling plates
	_draw_plates()
	# 5. Moving / entering / leaving guests
	for i in range(view.slots.size()):
		var guest: Dictionary = view.slots[i]
		if guest.get("state") in ["arrive", "leave"]:
			_draw_moving_guest(i, guest)
	# 6. Seated guests sitting squarely on the wooden barstools
	for i in range(view.slots.size()):
		var guest: Dictionary = view.slots[i]
		if not guest.is_empty() and not guest.state in ["arrive", "leave"]:
			_draw_seated_guest(i, guest)
	# 7. Departures & Security Guard confronting brawlers
	_draw_departures_and_guard()
	# Clean dark bottom border edge seamlessly blending into ticket rail at y=570
	draw_rect(Rect2(0, 566, 1440, 244), Color("0a1120"))
	draw_set_transform_matrix(Transform2D.IDENTITY)
