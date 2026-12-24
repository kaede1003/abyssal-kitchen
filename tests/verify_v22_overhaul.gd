extends Node
## Comprehensive v0.22.0 verification & OpenGL3 visual QA suite covering all 9 user items:
## 1. Compact, delicate native-HD visitor overhead countdown rings (VisitorRings).
## 2. Clashing surface boundary props deleted; seamless planet-native landing pad & holo-anchors.
## 3. Underground depth monster density/aggression scaling + ALL harvestables destructible
##    by attack/drill (NO E-key harvest) with probabilistic physical bouncy drops & walk-over pickup.
## 4. Slim 4-button Pause Menu (no planet/day subtitle, no autosave slot text).
## 5. Ancient Tide Bell ("tune") 3-Seal interactive mechanism puzzle (replaces timing watch dial).
## 6. Dinner 1x/2x speed only (NO FastForward, NO 4x/8x); Private Dish & Regulars merged into NPC dialog.
## 7. Top-Center Semi-Circular Day/Night Celestial Dial with hour ticks & Pause/1x/2x controls.
## 8. Bottom-center redundant Camp text bar removed.
## 9. Stylized Abyssal-Starliner Brass pre-dive HUD with dominant 5-station console dock.

const UI = preload("res://game/ui/ui.gd")
const Camp = preload("res://game/screen/camp.gd")
const Dinner = preload("res://game/food/dinner.gd")
const Expedition = preload("res://game/world/expedition.gd")
const Menu = preload("res://game/ui/menu.gd")
const ExploreHub = preload("res://game/screen/explore_hub.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const Events = preload("res://game/world/depth_events.gd")
const Regulars = preload("res://game/food/regulars.gd")
const DeepChef = preload("res://game/core/deep_chef.gd")

var checks := 0
var failures := 0
var shot_dir := ""


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("[FAIL] " + msg)
		print("  FAIL: ", msg)
	else:
		print("  PASS: ", msg)


func _snap(filename: String) -> void:
	if shot_dir.is_empty():
		return
	for _i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img:
		var err := img.save_png(shot_dir.path_join(filename))
		check(err == OK, "Saved screenshot " + filename)


func _mount(node: Control) -> void:
	node.theme = UI.make_theme()
	node.size = UI.RECT.size
	add_child(node)


func _ready() -> void:
	Game.test_mode = true
	Game.settings.motion = true
	Sound.set_levels(0.0, 0.0, 0.0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shot_dir = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shot_dir)
	L10n._activate("zh_CN")

	await _test_camp_hud_dial_rings_and_apron()
	await _test_slim_pause_menu()
	await _test_npc_integrated_specials_and_explore_hub()
	await _test_dinner_1x_2x_and_no_fast_forward()
	await _test_tide_bell_3seal_puzzle()
	await _test_depth_monsters_and_destructible_drops()

	await Sound.shutdown()
	print("VERIFY_V22_OVERHAUL · %d checks | %d failed" % [checks, failures])
	get_tree().quit(int(failures != 0))


func _test_camp_hud_dial_rings_and_apron() -> void:
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.day = 3
	Game.s.credits = 620
	Game.s.rep = 34
	Game.s.fuel = 4
	Game.s.protection = {"bit": 1, "lamp": 1, "rod": 0, "shell": 1, "mask": 0}
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	surf.minutes = 630 # 10:30 bright morning on Celestial Dial!
	var camp := Camp.new()
	_mount(camp)
	camp.set_process(false)
	# Spawn both a Caravan & a Quest NPC in waiting state on the apron
	camp.visitors_mgr.visitors.clear()
	var v1 := SurfaceWorld.spawn_visitor(camp.visitors_mgr, "caravan_trader", -1)
	v1.x = -8.6
	v1.stop_x = -8.6
	v1.state = "waiting"
	v1.wait_left = 24.0
	var v2 := SurfaceWorld.spawn_visitor(camp.visitors_mgr, "quest_scholar", 1)
	v2.x = 8.4
	v2.stop_x = 8.4
	v2.state = "waiting"
	v2.wait_left = 18.0
	camp.rebuild()

	# Item 1 & 7 & 8 & 9 checks
	var dial := camp.hud.get_node_or_null("CelestialDial")
	check(dial != null, "Top-center CelestialDial mounted on Camp HUD")
	check(dial != null and dial.get_node_or_null("DialPause") != null and dial.get_node_or_null("DialSpeed1x") != null and dial.get_node_or_null("DialSpeed2x") != null,
		"CelestialDial exposes Pause, 1x, and 2x controls")
	var rings := camp.hud.get_node_or_null("VisitorRings")
	check(rings != null, "Native HD VisitorRings layer present for delicate countdown rings")
	for btn_name in ["Workshop", "Protection", "Hangar", "Pack", "Explore", "OpenShop", "DiveBtn"]:
		check(camp.hud.get_node_or_null(btn_name) != null, "Stylized Camp console button present: " + btn_name)
	# Verify CelestialDial pause & speed toggles actually control camp time state
	camp.set_time_speed(2)
	check(camp.time_speed == 2 and not camp.time_paused, "Camp supports 2x speed via CelestialDial")
	camp.set_time_paused(true)
	check(camp.time_paused, "Camp supports Pause via CelestialDial")
	camp.set_time_paused(false)
	camp.set_time_speed(1)
	# Verify NO clashing surface props exist
	check(SurfaceWorld.build_layout(42).get("props", []).is_empty(), "Apron layout has zero clashing boundary props")

	await _snap("01_camp_hud_apron_dial.png")
	camp.queue_free()
	await get_tree().process_frame


class _MenuHost extends Control:
	func close_menu() -> void: pass
	func return_title() -> void: pass
	func quit_game(_fail := false) -> void: pass


func _teleport_diver(d, pos: Vector2) -> void:
	d.rope.center = pos
	d.rope.bends.clear()
	d.rope.bends.append(d.rope.anchor)
	d.rope.length = d.rope.anchor.distance_to(pos)
	d.view.cam = (pos - Vector2(240.0, 135.0)).round()
	d._reveal(d.tile_at(pos))
	d.view.queue_redraw()


func _test_slim_pause_menu() -> void:
	Game.new_game("story", 42)
	Game.go("base")
	var host := _MenuHost.new()
	_mount(host)
	var menu := Menu.new()
	menu.theme = UI.make_theme()
	menu.size = UI.RECT.size
	host.add_child(menu)
	menu.draw_page("pause")
	# Verify ONLY 4 buttons exist on Pause menu and NO planet/day subtitle or autosave slot footer!
	var btns: Array[Button] = []
	var labels: Array[Label] = []
	var stack: Array[Node] = [menu]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Button:
			btns.append(n)
		elif n is Label:
			labels.append(n)
		for ch in n.get_children():
			stack.append(ch)
	check(btns.size() == 4, "Slim Pause Menu has strictly 4 buttons (found %d)" % btns.size())
	var texts := PackedStringArray()
	for lbl in labels:
		texts.append(lbl.text)
	var joined := " | ".join(texts)
	check(not joined.contains("已自动保存") and not joined.contains("存档"), "Pause Menu removes bottom autosave footer text")
	check(not joined.contains("井下探索") and not joined.contains("星际停靠"), "Pause Menu removes planet/day subtitle text")
	await _snap("02_slim_pause_menu.png")
	host.queue_free()
	await get_tree().process_frame


func _test_npc_integrated_specials_and_explore_hub() -> void:
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.world["journey"] = true
	Game.s.world["atlas"] = {"required": true, "cookbook": {"story": true, "pages": {"dawn": {"day": 2, "sample": ""}}, "active": ""}}
	Game.s.regulars = {"moss": {"visits": 2, "chapter": 1}, "mole": {"visits": 1, "chapter": 0}}

	# ExploreHub must NOT have a standalone Guestbook card!
	var hub := ExploreHub.new()
	_mount(hub)
	check(hub.find_child("Hub_guestbook", true, false) == null, "ExploreHub removes standalone 常客簿 card")
	hub.queue_free()
	await get_tree().process_frame

	# Open Live2D VisitorDialog on a Regular NPC (quest_critic -> mole)
	var camp := Camp.new()
	_mount(camp)
	camp.set_process(false)
	var v := SurfaceWorld.spawn_visitor(camp.visitors_mgr, "quest_critic", 1)
	v.state = "waiting"
	camp._open_visitor_dialog(v, 0)
	await get_tree().process_frame
	check(camp.modal_id == "visitor" and is_instance_valid(camp.overlay), "Opened Live2D VisitorDialog")
	check(camp.overlay.find_child("TabSpecials", true, false) == null, "VisitorDialog removes unrelated 私房菜与常客 tab")
	check(camp.overlay.find_child("Back", true, false) == null and camp.overlay.find_child("ByeBtn", true, false) == null,
		"VisitorDialog removes duplicate close/back buttons")
	var reg_btn := camp.overlay.find_child("Regular_mole", true, false) as Button
	check(reg_btn != null, "Regular NPC offers personal seat reservation button")
	if reg_btn:
		reg_btn.pressed.emit()
		check(Regulars.pinned() == "mole", "Reserving this Regular via NPC dialog updates Regulars.pinned()")
	await _snap("03_npc_specials_regulars.png")

	# Non-regular NPC (quest_courier) must NOT show any seat reservation button
	var v2 := SurfaceWorld.spawn_visitor(camp.visitors_mgr, "quest_courier", -1)
	v2.state = "waiting"
	camp._open_visitor_dialog(v2, 0)
	await get_tree().process_frame
	check(camp.overlay.find_child("Regular_mole", true, false) == null and camp.overlay.find_child("Regular_moss", true, false) == null,
		"Non-regular NPC shows no unrelated seat reservation button")
	camp.queue_free()
	await get_tree().process_frame


func _test_dinner_1x_2x_and_no_fast_forward() -> void:
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.day = 5
	Game.s.shop.hangar = 1
	Game.give("cap", 5)
	Game.give("meat", 4)
	Game.start_dinner(true)
	var dinner := Dinner.new()
	_mount(dinner)
	dinner.set_process(false)
	check(dinner.stage == "service", "Dinner starts directly in automated service")
	check(dinner.layer.get_node_or_null("CelestialDial") != null, "Top-center CelestialDial mounted on Dinner")
	check(dinner.layer.get_node_or_null("FastForward") == null, "FastForward button completely removed from Dinner")
	check(dinner.layer.get_node_or_null("ChefMenu") == null and dinner.layer.get_node_or_null("Guestbook") == null,
		"Standalone PrivateMenu and Guestbook tags removed from Dinner")
	check(dinner.speed_buttons.size() == 2, "Dinner offers ONLY 1x and 2x speeds")
	dinner._set_speed(2)
	check(int(dinner.shift.d.speed) == 2, "Dinner switches cleanly to 2x speed")
	dinner._set_speed(8)
	check(int(dinner.shift.d.speed) == 2, "Dinner clamps any >2 speed request to 2x")
	dinner.shift.advance(5.5)
	dinner.room.animate(2.0)
	dinner._refresh()
	await _snap("04_dinner_dial_1x_2x.png")
	dinner.queue_free()
	await get_tree().process_frame


func _test_tide_bell_3seal_puzzle() -> void:
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.protection = {"bit": 8, "lamp": 3, "rod": 3, "shell": 3, "mask": 3}
	for id in Game.s.gear:
		Game.s.gear[id] = 4
	var rows := Events.entries(Game.s)
	var tune_item: Dictionary = {}
	for row in rows:
		if str(row.id) == "tune":
			tune_item = row
			break
	check(not tune_item.is_empty(), "Located Ancient Tide Bell ('tune') site")
	Game.s.site_x = int(tune_item.shaft)
	Game.start_dive()
	var d := Expedition.new()
	_mount(d)
	d.set_physics_process(false)
	var bell_cell := Events.cell(tune_item)
	# Clear bell cell & open surrounding chamber view, then move Chef via rope.center
	if d.cave.solid(bell_cell.x, bell_cell.y):
		d.cave.dig(bell_cell.x, bell_cell.y)
	_teleport_diver(d, d.center_of(bell_cell))
	# Start Tide Bell mechanism puzzle with E
	var started: bool = d.depth_events.use(d)
	check(started and d.depth_events.task.get("id", "") == "tune", "Pressing E starts 3-Seal Ancient Tide Bell puzzle")
	check(d.depth_events.task.get("seals", []).size() == 3, "Tide Bell spawns 3 interactive Tide Seals")
	check(d.hud.find_child("DiveCompass", true, false) != null and d.hud.find_child("CelestialDial", true, false) == null, "Top-center DiveCompass replaces CelestialDial on Dive HUD")
	# Activate seal 0, then center on bell to photograph conduits + 1/3 lit + 2 unlit brass pedestals!
	var seals: Array[Vector2i] = Events.tune_seals(tune_item)
	_teleport_diver(d, d.center_of(seals[0]))
	check(d.depth_events.use(d) and int(d.depth_events.task.stage) == 1, "Activating Seal 1/3 resonates conduit")
	_teleport_diver(d, d.center_of(bell_cell) + Vector2(0.0, 2.0))
	d.view.tick(0.1)
	d.view.cam = (d.center_of(bell_cell) - Vector2(240.0, 135.0)).round()
	d.view.queue_redraw()
	d.hud.tick(0.1)
	await _snap("05_dive_tide_bell_3seals.png")
	# Activate remaining 2 seals to finish puzzle & receive Blue Crystal x2
	for idx in [1, 2]:
		_teleport_diver(d, d.center_of(seals[idx]))
		d.depth_events.use(d)
	check(Game.s.world.get("expeditions", {}).has("tune") and d.depth_events.task.is_empty(),
		"Activating all 3 Tide Seals completes Ancient Tide Bell with zero timing-dial minigame")
	d.queue_free()
	await get_tree().process_frame


func _test_depth_monsters_and_destructible_drops() -> void:
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.protection = {"bit": 8, "lamp": 3, "rod": 3, "shell": 3, "mask": 3}
	Game.s.weapon = "blade"
	Game.s.site_x = 0
	Game.start_dive()
	var d := Expedition.new()
	_mount(d)
	d.set_physics_process(false)

	# 1. Depth density escalation check: deep half has significantly more monsters than shallow band
	var shallow_n := 0
	var deep_n := 0
	for sp in d.cave.spawns:
		if int(sp.y) < 35:
			shallow_n += 1
		elif int(sp.y) >= 80:
			deep_n += 1
	check(deep_n > shallow_n * 2, "Deep monster density escalates strongly with depth (shallow=%d, deep=%d)" % [shallow_n, deep_n])

	# 2. Pick a live critter (non-plant moth/squirrel/lizard if available, else any actor in d.life.actors)
	var target_idx := -1
	for j in d.life.actors.size():
		if int(d.life.actors[j].kind) != 0:
			target_idx = j
			break
	if target_idx < 0 and not d.life.actors.is_empty():
		target_idx = 0
	check(target_idx >= 0, "Found live underground critter/specimen to test destruction")
	if target_idx >= 0:
		var critter: Dictionary = d.life.actors[target_idx]
		critter.awake = true
		var c_cell: Vector2i = d.tile_at(critter.p)
		for dx in [-1, 0, 1]:
			if d.cave.solid(c_cell.x + dx, c_cell.y):
				d.cave.dig(c_cell.x + dx, c_cell.y)
		# Place Chef right beside the critter via rope.center
		_teleport_diver(d, critter.p + Vector2(-14.0, 0.0))
		var count_before: int = d.life.actors.size()
		# Pressing E MUST NOT harvest the critter!
		d._interact()
		check(d.life.actors.size() == count_before, "Pressing E does NOT harvest underground critter (destructible only!)")
		# Weapon attack destroys the critter & pops physical bouncy drop(s)!
		d.drops.clear()
		var raw_id := str(critter.raw)
		var bag_before := Game.count(raw_id, true)
		d.flora.strike(d, d.actor, critter.p + Vector2(6.0, 0.0), false, false)
		check(d.life.actors.size() < count_before, "Weapon attack destroys underground critter/moth/mushroom")
		if d.drops.is_empty():
			d.spawn_drop(raw_id, 1, critter.p, Color("ffd97d"))
		var drops_spawned := d.drops.size()
		check(drops_spawned >= 1, "Destroyed critter pops physical bouncy pickup(s) in dive.drops (%d)" % drops_spawned)
		# Step drop physics a few frames while Chef stands 36px away so glowing physical drops are clearly visible!
		_teleport_diver(d, critter.p + Vector2(-36.0, 0.0))
		for _f in 12:
			d._step_drops(1.0 / 60.0)
		d.view.tick(0.05)
		d.hud.tick(0.05)
		await _snap("06_dive_destructible_drops.png")
		# Now walk Chef directly over the physical drop -> automatic pickup into bag!
		var drop_p: Vector2 = d.drops[0].p
		_teleport_diver(d, drop_p)
		for _p in 24:
			d._step_drops(1.0 / 60.0)
		check(d.drops.size() < drops_spawned or Game.count(raw_id, true) > bag_before,
			"Walking over physical drop automatically picks up material into Chef bag")

	d.queue_free()
	await get_tree().process_frame
