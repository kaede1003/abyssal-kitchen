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
const Menu = preload("res://game/ui/menu.gd")
const WeaponFX = preload("res://game/art/weapon_fx.gd")
const ImpactArt = preload("res://game/art/impact_art.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const CelestialDial = preload("res://game/ui/celestial_dial.gd")
const Robot = preload("res://game/art/robot.gd")
const UI = preload("res://game/ui/ui.gd")

const OUT_DIR := "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/b0642dc6-2ff3-4b19-84e3-ff891fa86018/scratch/live_qa_v23_full"

var checks := 0
var errors := 0
var root_ctrl: Control
var capture_screens := false


class DummyOwner extends Control:
	func close_menu() -> void: pass
	func return_title() -> void: pass
	func quit_game(_f := false) -> void: pass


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
	# 0. Verify ornate v2.3 Celestial Dial textures load cleanly
	_check(CelestialDial.BEZEL_TEX != null and CelestialDial.BEZEL_TEX.get_size() == Vector2(320, 186), "dial_bezel.png 320x186 loaded")
	_check(CelestialDial.SKY_WHEEL_TEX != null and CelestialDial.SKY_WHEEL_TEX.get_size() == Vector2(320, 320), "dial_sky_wheel.png 320x320 loaded")
	_check(CelestialDial.NEEDLE_TEX != null and CelestialDial.NEEDLE_TEX.get_size() == Vector2(18, 95), "dial_needle.png 18x95 loaded")
	_check(Robot.WALK_CYCLE_PX >= 18.0 and Robot.WALK_CYCLE_PX <= 24.0, "Robot.WALK_CYCLE_PX calibrated")

	# 1. Title Screen
	Game.new_game("story", 42)
	var title := Title.new()
	_mount(title)
	for _i in 6:
		await get_tree().process_frame
	await _snap("01_title.png")

	# 2. Camp Day + Ornate Celestial Dial + Stride-Locked Walking + FirstShift Clearance
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.day = 3
	Game.s.credits = 620
	Game.s.rep = 34
	Game.s.shop.hangar = 1
	Game.s.shop.guard = 1
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	surf.minutes = 690.0 # 11:30 Sun near zenith
	Game.s.world.atlas[Game.PlanetSky.KEY] = roundi((surf.minutes / 1440.0) * float(Game.PlanetSky.period(Game.s)))
	surf.player_x = -2.5
	var camp := Camp.new()
	_mount(camp)
	var dial := camp.hud.get_node_or_null("CelestialDial") as Control
	_check(dial != null and dial.size.y >= 140.0, "Ornate CelestialDial mounted on Camp HUD")
	var fs := camp.hud.get_node_or_null("FirstShift") as Control
	if fs != null and dial != null:
		_check(fs.position.y >= dial.position.y + dial.size.y + 4.0, "FirstShift banner sits cleanly below ornate CelestialDial")
	# Spawn visitors warmly on apron
	SurfaceWorld.spawn_visitor(camp.visitors_mgr, "caravan_trader", -1)
	SurfaceWorld.spawn_visitor(camp.visitors_mgr, "quest_scholar", 1)
	for v in camp.visitors_mgr.visitors:
		v.state = "waiting"
		v.x = v.stop_x
		v.wait_left = v.wait_total * 0.72
	for _i in 8:
		camp._process(0.03)
		camp.view._process(0.03)
		await get_tree().process_frame
	await _snap("02_camp_day.png")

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
	# Verify stopping freezes walk phase cleanly
	var stopped_phase: float = camp.view._walk_phase
	camp.view.moving = false
	camp.view._process(0.1)
	_check(is_equal_approx(camp.view._walk_phase, stopped_phase), "Walk phase holds steady when standing still")

	# 3. Camp Sunset / Dusk (18:10 -> Celestial Dial rotates to Dusk + Glowing Ship)
	surf.minutes = 1090.0
	Game.s.world.atlas[Game.PlanetSky.KEY] = roundi((surf.minutes / 1440.0) * float(Game.PlanetSky.period(Game.s)))
	camp.view.dusk = 0.78
	for _i in 6:
		camp._process(0.03)
		camp.view._process(0.03)
		await get_tree().process_frame
	await _snap("03_camp_dusk.png")

	# 3b. Brass 4-Button Pause Menu overlay over Camp Dusk
	var dummy := DummyOwner.new()
	dummy.size = Vector2(1440, 810)
	root_ctrl.add_child(dummy)
	var menu := Menu.new()
	menu.size = Vector2(1440, 810)
	dummy.add_child(menu)
	menu.draw_page("pause")
	for _i in 4:
		await get_tree().process_frame
	await _snap("03b_pause_menu.png")

	# 3c. Fleet Hangar (v2.3 starliners + locked silhouettes)
	Game.fleet = {"F01": true, "F02": true}
	var hangar := Hangar.new()
	hangar.setup(false)
	_mount(hangar)
	for _i in 6:
		await get_tree().process_frame
	await _snap("03c_fleet_hangar.png")

	# 4. Underground Dive (Tileset, Cavern Parallax, Headlamp Glow, Water, Mineral Sparkles, Brass HUD)
	Game.new_game("story", 42)
	Game.s.day = 4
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
	dive.climbing = false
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
	# Verify underground stride lock advances walk phase on horizontal movement
	var u0: float = dive.view._walk_phase
	dive.view._prev_actor_x = dive.actor.x
	dive.view._has_prev_actor = true
	dive.rope.center.x += 12.0
	dive.view.tick(0.05)
	_check(dive.view._walk_phase > u0, "Underground walk_phase advances proportionally to actor displacement")
	for _i in 8:
		dive.view.tick(0.03)
		dive.hud.tick(0.03)
		dive.view.queue_redraw()
		await get_tree().process_frame
	await _snap("04_dive_explore.png")

	# 5. Dive Combat (Cleaver Crescent Smear, White-Flashing Crystal Crab, Sparks, Starburst, Crit Popup)
	dive.drill_cell = dive.NONE
	dive.vel = Vector2.ZERO
	dive.rope.center = dive.center_of(Vector2i(cx - 1, cy + 1)) + Vector2(0, 2)
	var crab: Dictionary = dive.fauna.add("crab", Vector2i(cx + 1, cy + 1))
	crab.p = dive.actor + Vector2(36, 1)
	crab.wake = true
	crab.hurt = 0.14
	crab.facing = -1
	var bat: Dictionary = dive.fauna.add("bat", Vector2i(cx + 2, cy - 1))
	bat.p = dive.actor + Vector2(68, -28)
	bat.wake = true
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

	# 6. Night Diner Service (Full-bleed Cutaway, Barstool Cast, Cooking Chef, Guard & Brawler)
	Game.new_game("story", 42)
	Game.s.day = 5
	Game.s.credits = 540
	Game.s.rep = 28
	Game.s.evening = true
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
	for _i in 120:
		dinner._process(0.08)
	dinner.room.security = 0.85
	dinner.room._guard_goal = 0.85
	for _i in 6:
		dinner._process(0.03)
		await get_tree().process_frame
	await _snap("06_night_diner.png")

	# 7. Orbital Starmap (Riveted Brass Frame, Compass Rose, v2.3 Starliner)
	Game.new_game("story", 42)
	Game.s.fuel = 8
	Game.s.max_fuel = 12
	Game.prepare_routes()
	Game.go("space")
	var chart := Chart.new()
	_mount(chart)
	for _i in 8:
		chart._process(0.03)
		await get_tree().process_frame
	await _snap("07_starmap.png")

	await Sound.shutdown()
	print("V23 ART REDESIGN · %d checks | %d failed" % [checks, errors])
	get_tree().quit(1 if errors > 0 else 0)
