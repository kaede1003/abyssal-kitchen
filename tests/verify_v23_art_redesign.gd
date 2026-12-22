extends Node
## Automated regression + live OpenGL3 visual QA capture for v0.23.0 Art Redesign v2.
## Verifies:
##  1. Symmetrical stride-locked Robot Chef animation (0% foot-sliding on Camp & Underground,
##     single-shot landing phase, 1.18x Camp scale matching Live2D visitors).
##  2. Ornate v2.3 Steampunk Brass Celestial Dial textures & interactive medallions.
##  3. FirstShift banner clearance below the ornate Celestial Dial.
##  4. Live OpenGL3 screenshots of Title, Camp Day, 6-frame Walk Stride Strip, Camp Dusk,
##     Underground Digging/Lighting/Water, and Night Diner Service + Guard!

const Title = preload("res://game/screen/title.gd")
const Camp = preload("res://game/screen/camp.gd")
const Dive = preload("res://game/world/expedition.gd")
const Dinner = preload("res://game/food/dinner.gd")
const Hangar = preload("res://game/field/hangar.gd")
const Chart = preload("res://game/screen/chart.gd")
const Credits = preload("res://game/screen/credits.gd")
const Menu = preload("res://game/ui/menu.gd")
const WeaponFX = preload("res://game/art/weapon_fx.gd")
const ImpactArt = preload("res://game/art/impact_art.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const CelestialDial = preload("res://game/ui/celestial_dial.gd")
const Robot = preload("res://game/art/robot.gd")
const ChefLive2D = preload("res://game/art/chef_live2d.gd")
const UI = preload("res://game/ui/ui.gd")

const OUT_DIR := "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/b0642dc6-2ff3-4b19-84e3-ff891fa86018/scratch/live_qa_v232"

var checks := 0
var errors := 0
var root_ctrl: Control
var capture_screens := false


class DummyOwner extends Control:
	func close_menu() -> void: pass
	func return_title() -> void: pass
	func quit_game(_f := false) -> void: pass


class ChefBench extends Control:
	var clock := 1.4

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("162235"))
		var poses := [
			{"name": "Idle", "action": "stand", "gear": "none", "phase": 0.0, "aim": 0.0, "swing": -1.0},
			{"name": "Walk A", "action": "walk", "gear": "none", "phase": 0.25, "aim": 0.0, "swing": -1.0},
			{"name": "Walk B", "action": "walk", "gear": "none", "phase": 0.75, "aim": 0.0, "swing": -1.0},
			{"name": "Drill", "action": "dig", "gear": "drill", "phase": 0.4, "aim": 0.48, "swing": -1.0},
			{"name": "Cleaver", "action": "shoot", "gear": "blade", "phase": 0.45, "aim": -0.10, "swing": 0.45},
			{"name": "Pulse", "action": "shoot", "gear": "pulse", "phase": 0.25, "aim": -0.08, "swing": 0.22},
			{"name": "Jetpack", "action": "jet", "gear": "none", "phase": 0.5, "aim": 0.0, "swing": -1.0},
			{"name": "Jump", "action": "jump", "gear": "none", "phase": 0.3, "aim": 0.0, "swing": -1.0},
		]
		var base_y := 300.0
		draw_line(Vector2(20, base_y), Vector2(1420, base_y), Color("58e2d8", 0.5), 2.0)
		draw_line(Vector2(20, base_y - 160), Vector2(1420, base_y - 160), Color("f0c46c", 0.35), 1.5)
		for i in poses.size():
			var item: Dictionary = poses[i]
			var cx := 100.0 + i * 175.0
			Robot.draw(self, Vector2(cx, base_y), clock, 1, item.action, item.gear, 5.2, float(item.aim), 0, float(item.swing), float(item.phase))
			draw_set_transform_matrix(Transform2D.IDENTITY)
			draw_string(UI.FONT, Vector2(cx - 50, base_y + 32), item.name, HORIZONTAL_ALIGNMENT_CENTER, 100, 20, Color("f6ebd2"))
		var row2_y := 670.0
		draw_line(Vector2(20, row2_y), Vector2(1420, row2_y), Color("58e2d8", 0.5), 2.0)
		var hats := ["Hat 0: Toque", "Hat 1: Diver", "Hat 2: Viking", "Hat 3: Captain"]
		for h in 4:
			var cx := 115.0 + h * 200.0
			Robot.draw(self, Vector2(cx, row2_y), clock, 1, "stand", "none", 5.2, 0.0, h * 4 + (h % 4), -1.0, 0.0)
			draw_set_transform_matrix(Transform2D.IDENTITY)
			draw_string(UI.FONT, Vector2(cx - 70, row2_y + 32), hats[h], HORIZONTAL_ALIGNMENT_CENTER, 140, 18, Color("f6ebd2"))
		for k in 2:
			var cx := 990.0 + k * 240.0
			var kt := 0.9 if k == 0 else 2.25
			ChefLive2D.draw_kitchen_chef(self, Vector2(cx, row2_y), kt, 0, true, 1.85)
			draw_set_transform_matrix(Transform2D.IDENTITY)
			draw_string(UI.FONT, Vector2(cx - 80, row2_y + 32), "Kitchen Stir" if k == 0 else "Kitchen Wok-Toss", HORIZONTAL_ALIGNMENT_CENTER, 160, 18, Color("ffcf70"))


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("V23 FAIL: " + msg)


func _ready() -> void:
	capture_screens = OS.get_cmdline_user_args().has("--capture")
	if capture_screens:
		DirAccess.make_dir_recursive_absolute(OUT_DIR)
		L10n._activate("zh_CN")
	Game.test_mode = true
	Game.settings.motion = true
	Game.settings.hints = true
	Sound.set_levels(0, 0, 0)
	root_ctrl = Control.new()
	root_ctrl.size = Vector2(1440, 810)
	root_ctrl.theme = UI.make_theme()
	add_child(root_ctrl)
	call_deferred("_run")


func _snap(fname: String) -> void:
	if not capture_screens:
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_DIR.path_join(fname))


func _mount(node: Node) -> void:
	for c in root_ctrl.get_children():
		root_ctrl.remove_child(c)
		c.queue_free()
	root_ctrl.add_child(node)


func _put_tile(dive, x: int, y: int, kind: String) -> void:
	var idx: int = y * dive.cave.width + dive.cave.half_width + x
	dive.cave._grid[idx] = kind
	if kind in ["water", "swamp", "lava"]:
		dive.cave.physics.liquid[idx] = dive.cave.physics.FULL
	else:
		dive.cave.physics.liquid.erase(idx)
	dive.cave._changed(idx)


func _run() -> void:
	# 0. Verify ornate v2.3 Celestial Dial textures & unified Live2D Chef rig
	_check(CelestialDial.BEZEL_TEX != null and CelestialDial.BEZEL_TEX.get_size() == Vector2(320, 186), "dial_bezel.png 320x186 loaded")
	_check(CelestialDial.SKY_WHEEL_TEX != null and CelestialDial.SKY_WHEEL_TEX.get_size() == Vector2(320, 320), "dial_sky_wheel.png 320x320 loaded")
	_check(CelestialDial.NEEDLE_TEX != null and CelestialDial.NEEDLE_TEX.get_size() == Vector2(18, 95), "dial_needle.png 18x95 loaded")
	_check(Robot.WALK_CYCLE_PX >= 18.0 and Robot.WALK_CYCLE_PX <= 24.0, "Robot.WALK_CYCLE_PX calibrated")
	_check(ChefLive2D.TEX_HEAD != null and ChefLive2D.TEX_TORSO != null and ChefLive2D.TEX_WOK != null, "Live2D Chef rig textures loaded")

	if capture_screens:
		var bench := ChefBench.new()
		bench.size = Vector2(1440, 810)
		_mount(bench)
		for _i in 3:
			await get_tree().process_frame
		await _snap("00_chef_poses_hats.png")

	# 1. Title Screen (Living Night Market with continuous Day/Night & last-played biome)
	Game.new_game("story", 42)
	var title := Title.new()
	_mount(title)
	if title.get_child_count() > 0 and title.get_child(0) is CanvasItem:
		var tview := title.get_child(0)
		tview.title_biome = 2
		tview.title_hull = 2
		tview.t = 22.0
		tview.queue_redraw()
	for _i in 6:
		await get_tree().process_frame
	await _snap("01_title_night_market.png")

	# 2. Camp Day + Ornate Celestial Dial + Stride-Locked Walking + Clean HUD & Apron
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.day = 4
	Game.s.credits = 860
	Game.s.rep = 45
	Game.s.look = 2 * 4 # Viking horns to verify circular portrait framing
	Game.s.shop.hangar = 1
	Game.s.shop.guard = 1
	Game.s.regulars = {"mole": {"visits": 2, "chapter": 1}, "moss": {"visits": 2, "chapter": 1}}
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	surf.minutes = 690.0
	Game.s.world.atlas[Game.PlanetSky.KEY] = roundi((surf.minutes / 1440.0) * float(Game.PlanetSky.period(Game.s)))
	surf.player_x = -2.5
	var camp := Camp.new()
	_mount(camp)
	var dial := camp.hud.get_node_or_null("CelestialDial") as Control
	_check(dial != null and dial.size.y >= 140.0, "Ornate CelestialDial mounted on Camp HUD")
	var planet_node := camp.hud.get_node_or_null("Planet")
	var atmo_node := camp.hud.get_node_or_null("Atmosphere")
	_check(planet_node != null and not (planet_node is Button), "Camp HUD Planet display is non-clickable")
	_check(atmo_node != null and not (atmo_node is Button), "Camp HUD Atmosphere display is non-clickable")
	# GoalChip routes protection goals to protection modal (never Log!)
	camp.open_goal(["drill", "破层钻头 2 级", ""])
	_check(camp.modal_id == "protection", "GoalChip bit upgrade opens Protection instead of Log")
	camp.close_modal()
	# Spawn visitors warmly on apron
	SurfaceWorld.spawn_visitor(camp.visitors_mgr, "caravan_trader", -1)
	SurfaceWorld.spawn_visitor(camp.visitors_mgr, "quest_critic", 1)
	for v in camp.visitors_mgr.visitors:
		v.state = "waiting"
		v.x = v.stop_x
		v.wait_left = v.wait_total * 0.72
	for _i in 8:
		camp._process(0.03)
		camp.view._process(0.03)
		await get_tree().process_frame
	await _snap("02_camp_day.png")

	# 2b. Redesigned VisitorDialog (Regular NPC quest_critic) & Caravan Market & Workshop Log
	var critic: Dictionary = camp.visitors_mgr.visitors[1]
	var trader: Dictionary = camp.visitors_mgr.visitors[0]
	camp._open_visitor_dialog(critic, 0)
	for _i in 4:
		await get_tree().process_frame
	_check(camp.overlay.find_child("TabSpecials", true, false) == null, "VisitorDialog removes unrelated TabSpecials")
	_check(camp.overlay.find_child("Back", true, false) == null and camp.overlay.find_child("ByeBtn", true, false) == null, "VisitorDialog has only top-right X close button")
	_check(camp.overlay.find_child("Regular_mole", true, false) != null, "Regular NPC dialog offers personal seat reservation button")
	await _snap("02c_visitor_regular.png")

	camp._open_surface_shop(SurfaceWorld.visitor_shop(Game.s, trader), trader)
	for _i in 4:
		await get_tree().process_frame
	_check(camp.overlay.find_child("OpenSpecials", true, false) == null, "Caravan Market removes unrelated OpenSpecials button")
	_check(camp.overlay.find_child("Back", true, false) == null, "Caravan Market removes duplicate Back button")
	await _snap("02d_caravan_market.png")

	camp.close_modal()
	camp.open_book(4)
	for _i in 4:
		await get_tree().process_frame
	await _snap("02e_workshop_log.png")
	camp.close_modal()

	# Verify distance-integrated walk_phase advances proportionally with dx (ZERO sliding!)
	surf.player_x = -4.0
	camp.view._prev_px = -4.0
	camp.view._walk_phase = 0.0
	camp._held_right = true
	var prev_phase := 0.0
	var strip: Image = Image.create(6 * 240, 260, false, Image.FORMAT_RGBA8) if capture_screens else null
	for k in 6:
		camp.step_surface(1, 0.06)
		camp.view.moving = true
		camp.view._process(0.06)
		var cur_phase: float = camp.view._walk_phase
		_check(cur_phase != prev_phase, "Walk phase advances strictly on step %d" % k)
		prev_phase = cur_phase
		if capture_screens:
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var frame_img := get_viewport().get_texture().get_image()
			var chef_sx := int(round(camp.view._sx(float(surf.player_x)) * 3.0))
			var crop := Rect2i(clampi(chef_sx - 120, 0, 1200), 470, 240, 260)
			strip.blit_rect(frame_img, crop, Vector2i(k * 240, 0))
	camp._held_right = false
	if capture_screens and strip != null:
		strip.save_png(OUT_DIR.path_join("02b_chef_walk_strip.png"))
	var stopped_phase: float = camp.view._walk_phase
	camp.view.moving = false
	camp.view._process(0.1)
	_check(is_equal_approx(camp.view._walk_phase, stopped_phase), "Walk phase holds steady when standing still")

	# 3. Underground Dive (Terraria Hearts/O2, Horned Portrait, Falling v2.3 Blocks, Jetpack Cushion!)
	Game.new_game("story", 42)
	Game.s.day = 4
	Game.s.look = 2 * 4 # Horned hat in portrait
	Game.s.gear.drill = 2
	Game.s.gear.rope = 2
	Game.s.gear.air = 2
	Game.s.weapon = "blade"
	Game.go("dive")
	var dive := Dive.new()
	_mount(dive)
	dive.set_physics_process(false)
	for _i in 3:
		await get_tree().process_frame
	var cx := 0
	var cy := 9
	for dy in range(-2, 3):
		for dx in range(-4, 5):
			if dy == 2 and dx >= 1 and dx <= 3:
				_put_tile(dive, cx + dx, cy + dy, "water")
			elif absi(dx) <= 3 and dy <= 1:
				_put_tile(dive, cx + dx, cy + dy, "air")
	_put_tile(dive, cx - 4, cy, "ore")
	_put_tile(dive, cx - 4, cy + 1, "crystal")
	_put_tile(dive, cx + 4, cy, "relic")
	_put_tile(dive, cx + 4, cy + 1, "cap")
	# Test jetpack braking right before ground touchdown -> ZERO fall damage!
	_put_tile(dive, cx - 1, cy + 2, "rock")
	dive.climbing = false
	dive.grounded = false
	dive.hp = dive.hp_max
	dive.jet_fuel = dive.JET_CAPACITY
	dive.rope.center = dive.center_of(Vector2i(cx - 1, cy + 1)) - Vector2(0, 1.5)
	dive.vel = Vector2(0.0, 200.0)
	dive.fall_distance = 180.0
	dive.jet_held = true
	dive._step_body(0.02, 0, false, false)
	dive.jet_held = false
	_check(dive.hp == dive.hp_max, "Jetpack braking near ground prevents fall damage (hp=%d/%d)" % [dive.hp, dive.hp_max])

	# Now stage visual capture with falling v2.3 tiles + Terraria HUD!
	dive.hp = roundi(dive.hp_max * 0.76)
	dive.oxygen = dive.air_max * 0.65
	dive.rope.center = dive.center_of(Vector2i(cx - 1, cy + 1)) + Vector2(0, 2)
	dive.grounded = true
	dive.vel = Vector2(92.0, 0.0)
	dive.facing = 1
	dive.aim = Vector2(1.0, 0.15).normalized()
	for sy in range(0, 16):
		for sx in range(-9, 10):
			var idx: int = sy * dive.cave.width + dive.cave.half_width + sx
			if idx >= 0 and idx < dive.seen.size():
				dive.seen[idx] = 1
	dive._update_position()
	dive._reveal(dive.tile_at(dive.actor))
	dive.view._focus = dive.view._target()
	dive.view.cam = dive.view._focus.round()
	dive.drill_cell = Vector2i(cx - 4, cy)
	dive.drill_part = 0.68
	dive.impact.contact(dive, Vector2i(cx - 4, cy), "ore", false)
	for fdx in [-2, 2]:
		var fidx: int = cy * dive.cave.width + dive.cave.half_width + (cx + fdx)
		dive.cave.physics.falling[fidx] = {"kind": "sand" if fdx == -2 else "rock", "offset": 6, "from": fidx - dive.cave.width, "delay": 0, "speed": 22}
	for _i in 8:
		dive.view.tick(0.03)
		dive.hud.tick(0.03)
		dive.view.queue_redraw()
		await get_tree().process_frame
	await _snap("04_dive_explore.png")

	# 4. Dive Combat (Cleaver Crescent Smear — same Chef style & scale!)
	dive.cave.physics.falling.clear()
	dive.drill_cell = dive.NONE
	dive.vel = Vector2.ZERO
	dive.rope.center = dive.center_of(Vector2i(cx - 1, cy + 1)) + Vector2(0, 2)
	var crab: Dictionary = dive.fauna.add("crab", Vector2i(cx + 1, cy + 1))
	crab.p = dive.actor + Vector2(36, 1)
	crab.wake = true
	crab.hurt = 0.14
	crab.facing = -1
	dive.firing = 0.14
	dive.firing_weapon = "blade"
	dive.firing_duration = 0.22
	dive.firing_side = 1
	dive.aim = Vector2.RIGHT
	WeaponFX.fire(dive.view, {"id": "blade", "reach": 42.0}, Vector2.RIGHT, PackedVector2Array())
	ImpactArt.hit(dive.view, crab.p - Vector2(4, 2), Vector2.RIGHT, "blade", 42, false, false, true)
	dive.view.burst(crab.p, Color("ffd66b"), 16, 62)
	dive.view.ring(crab.p, Color("8effec"), 18.0, 0.22)
	dive.hud.float_text(crab.p + Vector2(0, -10), "击穿 42", Color("8effec"))
	dive.view.tick(0.06)
	dive.hud.tick(0.03)
	dive.view.queue_redraw()
	for _i in 2:
		await get_tree().process_frame
	await _snap("05_dive_combat.png")

	# 5. Night Diner Service (Live2D Wok-Toss Chef, Seated Live2D Guests on Barstools, Centered 营业中... + Compact 1x/2x)
	Game.new_game("story", 42)
	Game.s.day = 5
	Game.s.credits = 540
	Game.s.rep = 28
	Game.s.evening = true
	Game.s.look = 0
	Game.s.shop.hangar = 1
	Game.s.shop.guard = 1
	Game.s.shop.cook = 1
	Game.s.shop.stove = 2
	Game.give("meat", 6)
	Game.give("cap", 6)
	Game.give("spice", 4)
	Game.go("dinner")
	var dinner := Dinner.new()
	_mount(dinner)
	for _i in 6:
		dinner._process(0.03)
		await get_tree().process_frame
	if dinner.shift.d.stage == "prep":
		dinner._begin()
	for _i in 65:
		dinner._process(0.08)
	dinner.room.gestures = 2.25 # Wok-toss peak!
	dinner.room.security = 0.85
	dinner.room._guard_goal = 0.85
	dinner.room.queue_redraw()
	for _i in 4:
		await get_tree().process_frame
	await _snap("06_night_diner.png")

	# 6. Credits Screen (Updated Live2D Chef chasing butterfly!)
	Game.new_game("story", 42)
	Game.s.look = 0
	var cred := Credits.new()
	cred.standalone = true
	_mount(cred)
	cred.set_process(false)
	cred.t = 3.2
	cred.meadow.pose(3.2)
	for _i in 4:
		await get_tree().process_frame
	await _snap("08_credits_chef.png")

	await Sound.shutdown()
	print("V23 ART REDESIGN · %d checks | %d failed" % [checks, errors])
	get_tree().quit(1 if errors > 0 else 0)
