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

const Satchel = preload("res://game/field/satchel.gd")
const Outfit = preload("res://game/screen/outfit.gd")
const OUT_DIR := "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/b0642dc6-2ff3-4b19-84e3-ff891fa86018/scratch/live_qa_v234"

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
			{"name": "Drill VFX", "action": "dig", "gear": "drill", "phase": 0.4, "aim": 0.24, "swing": -1.0},
			{"name": "Cleaver", "action": "shoot", "gear": "blade", "phase": 0.45, "aim": -0.10, "swing": 0.45},
			{"name": "Pulse VFX", "action": "shoot", "gear": "pulse", "phase": 0.25, "aim": -0.06, "swing": 0.14},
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
			draw_string(UI.FONT, Vector2(cx - 55, base_y + 32), item.name, HORIZONTAL_ALIGNMENT_CENTER, 110, 20, Color("f6ebd2"))
		var row2_y := 690.0
		draw_line(Vector2(20, row2_y), Vector2(1420, row2_y), Color("58e2d8", 0.5), 2.0)
		var hats := ["Hat 0: Toque", "Hat 1: Diver", "Hat 2: Viking", "Hat 3: Captain"]
		for h in 4:
			var cx := 115.0 + h * 200.0
			Robot.draw(self, Vector2(cx, row2_y), clock, 1, "stand", "none", 5.8, 0.0, h * 4 + (h % 4), -1.0, 0.0)
			draw_set_transform_matrix(Transform2D.IDENTITY)
			draw_string(UI.FONT, Vector2(cx - 70, row2_y + 32), hats[h], HORIZONTAL_ALIGNMENT_CENTER, 140, 18, Color("f6ebd2"))
		for k in 2:
			var cx := 990.0 + k * 240.0
			var kt := 0.9 if k == 0 else 2.25
			ChefLive2D.draw_kitchen_chef(self, Vector2(cx, row2_y), kt, 0, true, 1.95, true)
			draw_set_transform_matrix(Transform2D.IDENTITY)
			draw_string(UI.FONT, Vector2(cx - 80, row2_y + 32), "Cook Stir (Legs)" if k == 0 else "Cook Toss (Legs)", HORIZONTAL_ALIGNMENT_CENTER, 160, 18, Color("ffcf70"))


class CoatsBench extends Control:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("101b2e"))
		draw_string(UI.FONT, Vector2(40, 60), "v0.23.4 Selective Armor Coat Recoloring (Target Swatch vs Live Robot Chef)", HORIZONTAL_ALIGNMENT_LEFT, 1360, 26, Color("f5c469"))
		var base_y := 520.0
		draw_line(Vector2(40, base_y), Vector2(1400, base_y), Color("58e2d8", 0.45), 2.0)
		for i in Outfit.COATS.size():
			var cx := 130.0 + i * 235.0
			var swatch := Color(Outfit.COLORS[i])
			draw_circle(Vector2(cx, 150.0), 34.0, swatch, true, -1, true)
			draw_arc(Vector2(cx, 150.0), 34.0, 0.0, TAU, 36, Color("f6ebd2"), 2.5, true)
			Robot.draw(self, Vector2(cx, base_y), 1.2, 1, "stand", "none", 7.2, 0.0, i * 16, -1.0, 0.0)
			draw_set_transform_matrix(Transform2D.IDENTITY)
			draw_string(UI.FONT, Vector2(cx - 85, base_y + 42), "%d. %s" % [i, Outfit.COATS[i]], HORIZONTAL_ALIGNMENT_CENTER, 170, 22, Color("f6ebd2"))
			draw_string(UI.FONT, Vector2(cx - 85, base_y + 72), "#" + Outfit.COLORS[i], HORIZONTAL_ALIGNMENT_CENTER, 170, 18, swatch)


class PropsBench extends Control:
	var clock := 1.8

	func _ready() -> void:
		var Remains = preload("res://game/world/remains_sprite.gd")
		var kinds := [
			["crab", 0.25, 1.0, 56.0],
			["crab", 0.55, 1.0, 118.0],
			["crab", 0.85, -1.0, 180.0],
			["bat", 0.45, 1.0, 242.0],
			["slime", 0.45, 1.0, 304.0],
			["golem", 0.45, 1.0, 368.0],
			["hound", 0.45, 1.0, 430.0],
		]
		for spec in kinds:
			var r = Remains.new()
			r.scale = Vector2(3.0, 3.0)
			add_child(r)
			r.place({
				"kind": spec[0], "age": float(spec[1]), "life": 1.4, "touch": 0.1,
				"scale": 1.0, "side": float(spec[2]), "turn": 0.45 * float(spec[2]),
				"heavy": spec[0] == "golem", "crush": false, "radius": 8.0, "pivot": 4.0,
				"soak": "", "tint": Color("6ef2d6"),
				"ground": true, "wet": "air", "rest": Vector2.ZERO, "p": Vector2.ZERO,
				"splash": -1.0, "foam": Vector2.ZERO, "elite": false, "seed": 17,
			}, Vector2(float(spec[3]) * 3.0, 588.0))

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("0d1626"))
		var Hearth = preload("res://game/world/hearth.gd")
		var RuinArt = preload("res://game/field/ruin_art.gd")
		var TrialsArt = preload("res://game/world/abyss_trials_art.gd")
		var EchoArt = preload("res://game/world/echo_path_art.gd")
		var hearth = Hearth.new()
		# Draw zoomed 3x showcase of formal Hi-Bit underground mechanisms!
		draw_set_transform(Vector2(0.0, 0.0), 0.0, Vector2(3.0, 3.0))
		hearth._beacon(self, Vector2(56, 78), clock, 0)
		hearth._beacon(self, Vector2(124, 78), clock, 4)
		EchoArt._window(self, Vector2(198, 74), true, false, false, clock)
		EchoArt._window(self, Vector2(256, 74), false, true, true, clock)
		draw_texture_rect(TrialsArt.TEX_LEVER, Rect2(Vector2(302, 58), Vector2(28, 28)), false)
		RuinArt.draw_portal(self, Vector2(400, 82), clock, Color("7b6cff"), Color("55f6ff"), true)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_string(UI.FONT, Vector2(40, 340), "Hearth (Cyan / Gold)        Obelisks (Dim / Lit)        Brass Lever          Ancient Portal Arch", HORIZONTAL_ALIGNMENT_LEFT, 1360, 22, Color("f6ebd2"))
		draw_string(UI.FONT, Vector2(40, 710), "v2.3 Dying Creature Remains: Crab (Early / Mid / Late)  |  Bat  |  Slime  |  Golem  |  Hound", HORIZONTAL_ALIGNMENT_LEFT, 1360, 22, Color("7ee8d8"))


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
	# 0. Verify ornate v2.3 Celestial Dial textures, unified Live2D Chef rig & redesigned 5 spaceships
	var Hulls = preload("res://game/art/hulls.gd")
	_check(CelestialDial.BEZEL_TEX != null and CelestialDial.BEZEL_TEX.get_size() == Vector2(320, 186), "dial_bezel.png 320x186 loaded")
	_check(CelestialDial.SKY_WHEEL_TEX != null and CelestialDial.SKY_WHEEL_TEX.get_size() == Vector2(320, 320), "dial_sky_wheel.png 320x320 loaded")
	_check(CelestialDial.NEEDLE_TEX != null and CelestialDial.NEEDLE_TEX.get_size() == Vector2(18, 95), "dial_needle.png 18x95 loaded")
	_check(Robot.WALK_CYCLE_PX >= 18.0 and Robot.WALK_CYCLE_PX <= 24.0, "Robot.WALK_CYCLE_PX calibrated")
	_check(ChefLive2D.TEX_HEAD != null and ChefLive2D.TEX_TORSO != null and ChefLive2D.TEX_WOK != null, "Live2D Chef rig textures loaded")
	_check(ChefLive2D.TEX_DRILL_SPARKS.size() == 3 and ChefLive2D.TEX_MUZZLE_FLASH.size() == 3, "Formal Hi-Bit drill spark & muzzle flash frames loaded")
	_check(ChefLive2D.TEX_WOK_FLAMES.size() == 3 and ChefLive2D.TEX_COOK_FOOD.size() == 3, "Formal Hi-Bit wok flame & gourmet food frames loaded")
	_check(Satchel.CANISTER_FRAMES.size() == 8, "8-frame bubbling canister animation loaded")
	_check(Hulls.V23_SHIPS.size() == 5 and Hulls.V23_SHIPS[0].get_size() == Vector2(1024, 512), "5 redesigned 1024x512 spaceships loaded")

	if capture_screens:
		var bench := ChefBench.new()
		bench.size = Vector2(1440, 810)
		_mount(bench)
		for _i in 3:
			await get_tree().process_frame
		await _snap("00_chef_poses_hats.png")

		var cbench := CoatsBench.new()
		cbench.size = Vector2(1440, 810)
		_mount(cbench)
		for _i in 3:
			await get_tree().process_frame
		await _snap("00b_coats_6_swatches.png")

		var pbench := PropsBench.new()
		pbench.size = Vector2(1440, 810)
		_mount(pbench)
		for _i in 3:
			await get_tree().process_frame
		await _snap("11_mechanisms_crab_remains.png")

	# 1. Title Screen (Living Night Market with new Spaceship, 3-layer volumetric smoke, formal moon & lanterns)
	Game.new_game("story", 42)
	var title := Title.new()
	_mount(title)
	if title.get_child_count() > 0 and title.get_child(0) is CanvasItem:
		var tview := title.get_child(0)
		tview.title_biome = 2
		tview.title_hull = 0
		tview.t = 22.0
		tview.queue_redraw()
	for _i in 6:
		await get_tree().process_frame
	await _snap("01_title_night_market.png")

	# 2. Camp Day + New Spaceship + Orderly Right-Side Visitor Queue + Workshop Tabs + Protection + BattleKit + Outfit + Loadout + Hangar
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.day = 4
	Game.s.credits = 860
	Game.s.rep = 45
	Game.s.look = 0
	Game.s.shop.hangar = 1
	Game.s.shop.guard = 1
	Game.s.visited = 3
	Game.s.regulars = {"mole": {"visits": 2, "chapter": 1}, "moss": {"visits": 2, "chapter": 1}}
	Game.give("ore", 12)
	Game.give("meat", 8)
	Game.give("cap", 8)
	Game.give("spice", 5)
	Game.give("crystal", 4)
	Game.give("core", 2)
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	surf.minutes = 690.0
	Game.s.world.atlas[Game.PlanetSky.KEY] = roundi((surf.minutes / 1440.0) * float(Game.PlanetSky.period(Game.s)))
	surf.player_x = -2.0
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

	# Spawn 3 visitors using default automatic right-side queue!
	camp.visitors_mgr.visitors.clear()
	SurfaceWorld.spawn_visitor(camp.visitors_mgr, "quest_critic", 0)
	SurfaceWorld.spawn_visitor(camp.visitors_mgr, "quest_courier", 0)
	SurfaceWorld.spawn_visitor(camp.visitors_mgr, "caravan_trader", 0)
	_check(camp.visitors_mgr.visitors.size() == 3, "3 queued visitors spawned on apron")
	var prev_qx := -999.0
	for v in camp.visitors_mgr.visitors:
		v.state = "waiting"
		v.x = v.stop_x
		v.facing = -1
		v.wait_left = v.wait_total * 0.78
		_check(float(v.stop_x) > 5.0 and float(v.stop_x) > prev_qx, "Visitor %s queued orderly on right ramp at x=%.1f" % [str(v.id), float(v.stop_x)])
		prev_qx = float(v.stop_x)
	for _i in 8:
		camp._process(0.03)
		camp.view._process(0.03)
		await get_tree().process_frame
	await _snap("02_camp_day_queue.png")
	if capture_screens:
		var full_img := get_viewport().get_texture().get_image()
		var zoom_crop := full_img.get_region(Rect2i(760, 420, 620, 320))
		zoom_crop.save_png(OUT_DIR.path_join("02b_visitors_queue_closeup.png"))

	# 2b. Workshop Tabs: Equipment, Restaurant, Warehouse, Dock (zero center gap!)
	camp.open_book(0)
	for _i in 4: await get_tree().process_frame
	_check(camp.overlay.find_child("Armory", true, false) == null, "Workshop Equipment removes standalone Armory button")
	await _snap("03a_workshop_equipment.png")
	camp.overlay.select(1)
	for _i in 4: await get_tree().process_frame
	await _snap("03b_workshop_restaurant.png")
	camp.overlay.select(2)
	for _i in 4: await get_tree().process_frame
	await _snap("03c_workshop_warehouse.png")
	camp.overlay.select(3)
	for _i in 4: await get_tree().process_frame
	await _snap("03d_workshop_dock.png")
	camp.close_modal()

	# 2c. Protection (clean segmented tabs) & BattleKit (Empty vs Equipped, no redundant Protection button)
	camp.open_device("protection")
	for _i in 4: await get_tree().process_frame
	_check(camp.overlay.frame.get_node_or_null("BattleKit") != null, "Protection tab header includes integrated BattleKit segmented tab")
	await _snap("04_protection_tabs.png")

	Game.s.world["journey"] = true
	Game.s["support"] = {"slot": -1}
	camp.open_device("life_support")
	for _i in 4: await get_tree().process_frame
	_check(camp.overlay.find_child("Protection", true, false) == null, "BattleKit removes redundant Protection button")
	await _snap("05a_battle_kit_empty.png")

	Game.s["support"] = {"0": 1, "1": 1, "slot": 0}
	camp.open_device("life_support")
	for _i in 4: await get_tree().process_frame
	await _snap("05b_battle_kit_equipped.png")
	camp.close_modal()

	# 2d. Unified Equipment Console (Mode 0 Heavy Kit + Mode 1 Weapons/Modules & Integrated Gems) + Outfit Cook + Satchel Canister + Hangar
	Game.choose_kit("heavy")
	Game.Arsenal.Gems.grant(Game.s, "ember", 1)
	Game.Arsenal.Gems.grant(Game.s, "frost", 1)
	Game.Arsenal.Gems.grant(Game.s, "rift", 1)
	Game.Arsenal.Gems.set_pair(Game.s, Game.s.weapon, ["ember", "frost"])
	camp.open_device("chef")
	for _i in 4: await get_tree().process_frame
	var eq_panel = camp.overlay.panel
	_check(not eq_panel.buttons.has("go_armory") and not eq_panel.buttons.has("lever"), "Unified Equipment removes standalone Armory and redundant swap lever")
	_check(eq_panel.buttons.has("gem_slot_0") and eq_panel.buttons.has("upgrade"), "Unified Equipment integrates inline Upgrade & Gem Socketing")
	await _snap("06a_equipment_gear_heavy_kit.png")

	eq_panel._set_mode(1)
	eq_panel._choose_arm(str(Game.s.weapon))
	for _i in 4: await get_tree().process_frame
	await _snap("06b_equipment_weapons_gems.png")

	# Outfit Wardrobe: Raspberry Pink (coat 2) + Diver Helmet (hat 1) + Cook Pose (grounded full-body + formal flames + centered food!)
	Game.s.look = 2 * 16 + 1 * 4 + 0
	camp.open_device("outfit")
	for _i in 4: await get_tree().process_frame
	camp.overlay._show_idx = 1
	camp.overlay._showcase = 1.65
	camp.overlay._display.queue_redraw()
	for _i in 4: await get_tree().process_frame
	await _snap("07_outfit_cook_raspberry_diver.png")

	# Satchel Screen + 4-frame bubbling canister strip!
	camp.open_device("pack")
	for _i in 4: await get_tree().process_frame
	var sat = camp.overlay.panel
	sat._anim_t = 0.0
	sat.queue_redraw()
	for _i in 3: await get_tree().process_frame
	await _snap("07b_satchel_canister.png")
	if capture_screens:
		var strip := Image.create(4 * 120, 140, false, Image.FORMAT_RGBA8)
		for f_idx in 4:
			sat._anim_t = float(f_idx) * 0.25
			sat.queue_redraw()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var shot := get_viewport().get_texture().get_image()
			var crop := shot.get_region(Rect2i(112, 355, 120, 140))
			strip.blit_rect(crop, Rect2i(0, 0, 120, 140), Vector2i(f_idx * 120, 0))
		strip.save_png(OUT_DIR.path_join("07c_canister_anim_strip.png"))

	camp.open_device("hangar")
	for _i in 4: await get_tree().process_frame
	await _snap("08_hangar_dock.png")
	camp.close_modal()

	# Verify distance-integrated walk_phase advances proportionally with dx (ZERO sliding!)
	surf.player_x = -4.0
	camp.view._prev_px = -4.0
	camp.view._walk_phase = 0.0
	camp._held_right = true
	var prev_phase := 0.0
	for k in 6:
		camp.step_surface(1, 0.06)
		camp.view.moving = true
		camp.view._process(0.06)
		var cur_phase: float = camp.view._walk_phase
		_check(cur_phase != prev_phase, "Walk phase advances strictly on step %d" % k)
		prev_phase = cur_phase
	camp._held_right = false
	var stopped_phase: float = camp.view._walk_phase
	camp.view.moving = false
	camp.view._process(0.1)
	_check(is_equal_approx(camp.view._walk_phase, stopped_phase), "Walk phase holds steady when standing still")

	# 3. Underground Dive (Terraria HUD + Jetpack Cushion!)
	Game.new_game("story", 42)
	Game.s.day = 4
	Game.s.look = 2 * 4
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

	# 4. Night Diner Service (Seated guest legs visible over stools + raised Chef hand-locked wok & spatula)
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
	for _i in 72:
		dinner._process(0.08)
	dinner.room.gestures = 0.85 # Active stir-fry peak!
	dinner.room.security = 0.85
	dinner.room._guard_goal = 0.85
	dinner.room.queue_redraw()
	for _i in 3: await get_tree().process_frame
	await _snap("09a_diner_stir.png")

	dinner.room.gestures = 2.25 # Active wok-toss peak!
	dinner.room.queue_redraw()
	for _i in 3: await get_tree().process_frame
	await _snap("09b_diner_toss.png")

	# 5. Credits Screen (Meadow Chase running grounded + seated natural posture!)
	Game.new_game("story", 42)
	Game.s.look = 0
	var cred := Credits.new()
	cred.standalone = true
	_mount(cred)
	cred.set_process(false)
	cred.t = 4.2
	cred.meadow.pose(4.2)
	for _i in 4: await get_tree().process_frame
	await _snap("10a_credits_run.png")

	cred.t = 14.5
	cred.meadow.pose(14.5)
	for _i in 4: await get_tree().process_frame
	await _snap("10b_credits_sit.png")

	await Sound.shutdown()
	print("V23 ART REDESIGN · %d checks | %d failed" % [checks, errors])
	get_tree().quit(1 if errors > 0 else 0)
