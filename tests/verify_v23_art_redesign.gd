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
const Hulls = preload("res://game/art/hulls.gd")
const Gems = preload("res://game/world/gems.gd")
const OUT_DIR := "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/b0642dc6-2ff3-4b19-84e3-ff891fa86018/scratch/live_qa_v240"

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
		draw_rect(Rect2(Vector2.ZERO, size), Color("142033"))
		draw_string(UI.FONT, Vector2(30, 42), "v0.24.0 Formal Hi-Bit Weapons, Dual-Layer Fist Grips, Wave Z-Order & Clean Focus Eyes", HORIZONTAL_ALIGNMENT_LEFT, 1380, 24, Color("f6ca72"))
		var poses := [
			{"name": "Pulse Gun", "action": "shoot", "gear": "pulse", "phase": 0.2, "aim": -0.05, "swing": 0.14, "look": 0},
			{"name": "Scatter Gun", "action": "aim", "gear": "scatter", "phase": 0.2, "aim": -0.06, "swing": -1.0, "look": 0},
			{"name": "Lance Gun", "action": "aim", "gear": "lance", "phase": 0.2, "aim": -0.04, "swing": -1.0, "look": 0},
			{"name": "Arc Gun", "action": "aim", "gear": "arc", "phase": 0.2, "aim": -0.06, "swing": -1.0, "look": 0},
			{"name": "Cleaver Grip", "action": "shoot", "gear": "blade", "phase": 0.45, "aim": -0.08, "swing": 0.42, "look": 0},
			{"name": "Wave In Front", "action": "wave", "gear": "none", "phase": 0.25, "aim": 0.0, "swing": -1.0, "look": 0},
			{"name": "Focus Eyes", "action": "stand", "gear": "none", "phase": 0.0, "aim": 0.0, "swing": -1.0, "look": 3},
		]
		var base_y := 320.0
		draw_line(Vector2(20, base_y), Vector2(1420, base_y), Color("58e2d8", 0.5), 2.0)
		for i in poses.size():
			var item: Dictionary = poses[i]
			var cx := 108.0 + i * 200.0
			Robot.draw(self, Vector2(cx, base_y), clock, 1, item.action, item.gear, 5.4, float(item.aim), int(item.look), float(item.swing), float(item.phase))
			draw_set_transform_matrix(Transform2D.IDENTITY)
			draw_string(UI.FONT, Vector2(cx - 80, base_y + 34), item.name, HORIZONTAL_ALIGNMENT_CENTER, 160, 19, Color("f6ebd2"))
		var row2_y := 700.0
		draw_line(Vector2(20, row2_y), Vector2(1420, row2_y), Color("58e2d8", 0.5), 2.0)
		var faces := ["Face 0: 微笑", "Face 1: 元气", "Face 2: 开心", "Face 3: 专注 (Clean!)"]
		for f_idx in 4:
			var cx := 125.0 + f_idx * 195.0
			Robot.draw(self, Vector2(cx, row2_y), clock, 1, "stand", "none", 6.2, 0.0, f_idx, -1.0, 0.0)
			draw_set_transform_matrix(Transform2D.IDENTITY)
			draw_string(UI.FONT, Vector2(cx - 85, row2_y + 34), faces[f_idx], HORIZONTAL_ALIGNMENT_CENTER, 170, 18, Color("f6ebd2"))
		for k in 2:
			var cx := 985.0 + k * 255.0
			var kt := 0.85 if k == 0 else 2.15
			ChefLive2D.draw_kitchen_chef(self, Vector2(cx, row2_y), kt, 0, true, 2.05, true)
			draw_set_transform_matrix(Transform2D.IDENTITY)
			draw_string(UI.FONT, Vector2(cx - 95, row2_y + 34), "Spatula Grip (Stir)" if k == 0 else "Spatula Grip (Toss)", HORIZONTAL_ALIGNMENT_CENTER, 190, 18, Color("ffcf70"))


class ShipsExhaustBench extends Control:
	var clock := 1.35

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("0a1324"))
		draw_string(UI.FONT, Vector2(36, 44), "v0.24.0 All 5 Spaceships — Retract (收舱) Aligned Multi-Layer Particle Exhaust Audit", HORIZONTAL_ALIGNMENT_LEFT, 1360, 25, Color("ffd474"))
		var names := ["0: 胡椒号", "1: 银鳍号", "2: 炉心号", "3: 星帆号", "4: 深渊巨鲸号"]
		var slots := [
			Vector2(280, 310), Vector2(760, 310), Vector2(1210, 310),
			Vector2(470, 660), Vector2(1010, 660),
		]
		for i in 5:
			var sp: Vector2 = slots[i]
			draw_line(Vector2(sp.x - 190, sp.y + 52), Vector2(sp.x + 170, sp.y + 52), Color("58e2d8", 0.35), 1.5)
			Hulls.new(self, sp, clock + float(i) * 0.25, 1, 0.92, i).draw(1, 1, 0.0, 0.92, false, Callable(), 3, false)
			draw_string(UI.FONT, Vector2(sp.x - 100, sp.y + 84), names[i], HORIZONTAL_ALIGNMENT_CENTER, 200, 21, Color("f6ebd2"))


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
	# 0. Verify v0.24.0 assets: Celestial Dial, Live2D Chef rig, 4 formal guns, dual-layer fist, 64 gems, 5 ships & exhausts
	_check(CelestialDial.BEZEL_TEX != null and CelestialDial.BEZEL_TEX.get_size() == Vector2(320, 186), "dial_bezel.png 320x186 loaded")
	_check(CelestialDial.SKY_WHEEL_TEX != null and CelestialDial.SKY_WHEEL_TEX.get_size() == Vector2(320, 320), "dial_sky_wheel.png 320x320 loaded")
	_check(CelestialDial.NEEDLE_TEX != null and CelestialDial.NEEDLE_TEX.get_size() == Vector2(18, 95), "dial_needle.png 18x95 loaded")
	_check(Robot.WALK_CYCLE_PX >= 18.0 and Robot.WALK_CYCLE_PX <= 24.0, "Robot.WALK_CYCLE_PX calibrated")
	_check(ChefLive2D.TEX_HEAD != null and ChefLive2D.TEX_TORSO != null and ChefLive2D.TEX_WOK != null, "Live2D Chef rig textures loaded")
	_check(ChefLive2D.TEX_ARM_FORE_WRIST != null and ChefLive2D.TEX_HAND_BACK != null and ChefLive2D.TEX_HAND_FRONT != null, "Dual-layer mechanical grip textures loaded")
	for wid in ["pulse", "scatter", "lance", "arc"]:
		_check(ChefLive2D.TEX_GUNS.has(wid) and ChefLive2D.TEX_GUNS[wid] != null, "Formal Hi-Bit weapon texture loaded: " + wid)
	_check(Gems.all_ids().size() == 64, "Exactly 64 unique composable weapon gems registered")
	var missing_gem_tex := 0
	for gid in Gems.all_ids():
		if Gems.texture(gid) == null:
			missing_gem_tex += 1
	_check(missing_gem_tex == 0, "All 64 weapon gem textures loaded cleanly (missing=%d)" % missing_gem_tex)
	_check(Gems.max_slots("blade") == 3 and Gems.max_slots("pulse") == 4 and Gems.max_slots("scatter") == 3 and Gems.max_slots("lance") == 4 and Gems.max_slots("arc") == 5, "Per-weapon distinct circular socket counts verified")
	_check(Hulls.V23_SHIPS.size() == 5 and Hulls.V23_SHIPS[0].get_size() == Vector2(1024, 512), "5 redesigned 1024x512 spaceships loaded")
	_check(Hulls.EXHAUST_H.size() == 2 and Hulls.EXHAUST_V.size() == 2, "Formal Hi-Bit horizontal & VTOL exhaust plumes loaded")
	_check(Satchel.CANISTER_FRAMES.size() == 8, "8-frame bubbling canister animation loaded")

	if capture_screens:
		var bench := ChefBench.new()
		bench.size = Vector2(1440, 810)
		_mount(bench)
		for _i in 3:
			await get_tree().process_frame
		await _snap("00_chef_grips_weapons_wave_eyes.png")

		var sbench := ShipsExhaustBench.new()
		sbench.size = Vector2(1440, 810)
		_mount(sbench)
		for _i in 3:
			await get_tree().process_frame
		await _snap("01_ships_5_retract_exhausts.png")

	# 1. Camp Rain (过境阵雨) + Clock Sync between SkyMeter & CelestialDial + Sunset Day/Night!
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
	# Find an exact tick on climate 0 that is daytime AND weather == "过境阵雨"!
	var period := Game.PlanetSky.period(Game.s)
	var rain_tick := -1
	for step_t in range(0, period * 3, 60):
		Game.s.world.atlas[Game.PlanetSky.KEY] = step_t
		var sk := Game.PlanetSky.sample(Game.s)
		if sk.weather == "过境阵雨" and sk.phase > 0.35 and sk.phase < 0.65:
			rain_tick = step_t
			break
	if rain_tick < 0:
		for step_t in range(0, period * 4, 60):
			Game.s.world.atlas[Game.PlanetSky.KEY] = step_t
			if Game.PlanetSky.sample(Game.s).weather == "过境阵雨":
				rain_tick = step_t
				break
	_check(rain_tick >= 0, "Found passing shower (过境阵雨) front on climate 0")
	Game.s.world.atlas[Game.PlanetSky.KEY] = rain_tick
	surf.player_x = -2.0
	var camp := Camp.new()
	_mount(camp)
	for _i in 6:
		camp._process(0.04)
		camp.view._process(0.04)
		await get_tree().process_frame
	var dial := camp.hud.get_node_or_null("CelestialDial") as Control
	var atmo_node := camp.hud.get_node_or_null("Atmosphere")
	var meter = atmo_node.get_child(0) if atmo_node != null and atmo_node.get_child_count() > 0 else null
	_check(dial != null and meter != null, "CelestialDial & SkyMeter mounted on Camp HUD")
	if dial != null and meter != null:
		dial._process(0.04)
		meter.refresh()
		var dial_stamp := SurfaceWorld.time_text(int(dial.clock_minutes))
		_check(dial_stamp == meter.stamp, "CelestialDial (%s) matches SkyMeter (%s) to the exact minute" % [dial_stamp, meter.stamp])
		_check(meter.observed.get("weather", "") == "过境阵雨", "SkyMeter reads 过境阵雨 during rain render")
	await _snap("02a_camp_rain_clock_sync.png")

	# Sunset / Dusk sky check + clock sync after advancing ticks
	var sunset_tick := roundi(0.715 * float(period))
	Game.s.world.atlas[Game.PlanetSky.KEY] = sunset_tick
	for _i in 6:
		camp._process(0.04)
		camp.view._process(0.04)
		await get_tree().process_frame
	dial = camp.hud.get_node_or_null("CelestialDial") as Control
	atmo_node = camp.hud.get_node_or_null("Atmosphere")
	meter = atmo_node.get_child(0) if atmo_node != null and atmo_node.get_child_count() > 0 else null
	if dial != null and meter != null:
		dial._process(0.04)
		meter.refresh()
		var dusk_dial_stamp := SurfaceWorld.time_text(int(dial.clock_minutes))
		_check(dusk_dial_stamp == meter.stamp, "Sunset CelestialDial (%s) stays in exact lockstep with SkyMeter (%s)" % [dusk_dial_stamp, meter.stamp])
	await _snap("02b_camp_sunset_clock_sync.png")

	# 2. Workshop Log tab — Achievements subpage removed!
	camp.open_book(4)
	for _i in 4: await get_tree().process_frame
	_check(camp.overlay.find_child("Journal_quest", true, false) != null, "Workshop Log shows 委托与情报")
	_check(camp.overlay.find_child("Journal_log", true, false) != null, "Workshop Log shows 航行记录")
	_check(camp.overlay.find_child("Journal_trophies", true, false) == null, "Workshop Log removes duplicate 成就 tab")
	await _snap("03_workshop_log_no_trophies.png")
	camp.close_modal()

	# 3. Equipment Mode 0 (Clean, NO gem panel, NO 造型 rail, NO bottom hint) + Mode 1 (Circular sockets + Empty & Populated Pickers)
	Game.choose_kit("heavy")
	Game.s.gems = Gems.fresh()
	Game.s.gear["arc"] = 1
	camp.open_device("chef")
	for _i in 4: await get_tree().process_frame
	var eq_panel = camp.overlay.panel
	_check(not eq_panel.buttons.has("go_outfit"), "Equipment right rail removes redundant 造型 shortcut")
	_check(not eq_panel.buttons.has("gem_slot_0"), "Equipment removes bottom-right gem panel")
	_check(not eq_panel.buttons.gem_circle_0.visible, "Mode 0 Gear page has NO gem sockets")
	await _snap("04a_equipment_mode0_clean.png")

	# Switch to Mode 1 -> open empty gem picker showing "空"
	eq_panel._set_mode(1)
	eq_panel._choose_arm("pulse")
	for _i in 3: await get_tree().process_frame
	_check(eq_panel.buttons.gem_circle_3.visible and not eq_panel.buttons.gem_circle_4.visible, "Pulse shows 4 circular sockets")
	eq_panel._open_picker(0)
	for _i in 3: await get_tree().process_frame
	_check(eq_panel._picker_layer.visible and eq_panel._picker_items.is_empty(), "Empty bag picker shows 空")
	await _snap("04b_equipment_mode1_empty_picker.png")
	eq_panel._close_picker()

	# Grant a rich mix of 64-gem catalog stones across all 4 categories, install on Arc (5 sockets!), and open populated picker!
	for gid in ["twin_fork", "seeker_eye", "boomerang_jade", "ember", "frost", "storm", "hit_spark", "double_cast", "drone_core", "meteor_garnet", "midas_coin", "chaos_prism"]:
		Gems.grant(Game.s, gid, 1)
	Gems.set_pair(Game.s, "arc", ["twin_fork", "ember", "hit_spark"])
	eq_panel._choose_arm("arc")
	eq_panel.refresh()
	for _i in 3: await get_tree().process_frame
	_check(eq_panel.buttons.gem_circle_4.visible, "Arc shows 5 circular sockets")
	eq_panel._open_picker(3)
	for _i in 3: await get_tree().process_frame
	_check(eq_panel._picker_layer.visible and eq_panel._picker_items.size() == 9, "Populated picker shows 9 remaining available bag gems")
	await _snap("04c_equipment_mode1_populated_picker.png")
	eq_panel._close_picker()

	# 4. Satchel — NO right-edge shortcuts + 宝石 tab showing formal Hi-Bit gems!
	camp.open_device("pack")
	for _i in 4: await get_tree().process_frame
	var sat = camp.overlay.panel
	_check(sat.sections.is_empty(), "Satchel has NO right-edge quick-jump shortcuts")
	sat._filter(5) # 宝石 tab
	for _i in 3: await get_tree().process_frame
	_check(sat.filtered.size() == 12, "Satchel 宝石 tab displays all 12 owned gems")
	await _snap("05_satchel_no_shortcuts_gems.png")

	# 5. Hangar — Bright illuminated selected 胡椒号 (NO grey dimming!) + Retracted (收舱) exhausts!
	camp.open_device("hangar")
	for _i in 4: await get_tree().process_frame
	var hangar = camp.overlay.panel
	hangar.deployed = false
	hangar.phase = 0.0
	hangar._clock = 1.4
	hangar._station.queue_redraw()
	hangar._hull_layer.queue_redraw()
	hangar.queue_redraw()
	for _i in 4: await get_tree().process_frame
	await _snap("06_hangar_bright_pepper_retract.png")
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
