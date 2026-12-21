extends Node
## End-to-end verification + OpenGL3 visual QA suite for v0.19.0 overhaul.
## Run headless for functional checks, or under xvfb-run --rendering-driver opengl3
## with `-- --shots=/path/to/dir` to capture visual QA screenshots of every changed screen.

const UI = preload("res://game/ui/ui.gd")
const Camp = preload("res://game/screen/camp.gd")
const Dinner = preload("res://game/food/dinner.gd")
const Shift = preload("res://game/food/shift.gd")
const Sales = preload("res://game/world/bazaar.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const WindCurrent = preload("res://game/world/wind_current.gd")
const Market = preload("res://game/screen/market.gd")
const Hangar = preload("res://game/field/hangar.gd")
const Satchel = preload("res://game/field/satchel.gd")
const RegularBook = preload("res://game/food/regular_book.gd")
const TideBook = preload("res://game/screen/tidebook.gd")
const OutfitShop = preload("res://game/screen/outfit_shop.gd")

var checks := 0
var failures := 0
var shot_dir := ""


func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		return
	failures += 1
	push_error("FAIL: " + msg)


func _snap(node: Node, filename: String) -> void:
	if shot_dir.is_empty():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(shot_dir.path_join(filename))
	var _unused := node


func _mount_screen(ctrl: Control) -> Control:
	ctrl.theme = UI.make_theme()
	ctrl.size = UI.RECT.size
	add_child(ctrl)
	return ctrl


func _ready() -> void:
	Game.test_mode = true
	Game.settings.motion = true
	Sound.set_levels(0.0, 0.0, 0.0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shot_dir = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shot_dir)
		elif arg.begins_with("--lang="):
			L10n._activate(arg.trim_prefix("--lang="))

	await _test_finite_shops_and_no_supply_station()
	await _test_surface_roam_npcs_merchants_rover_and_1900()
	await _test_scrollable_debrief()
	await _test_ui_screens_and_regulars()
	await _test_automated_restaurant_consumption_and_brawls()
	_test_wind_current_anti_reversal()
	_test_gate_boss_single_sortie_rebalance()

	await Sound.shutdown()
	print("VERIFY_V19 · %d checks | %d failed" % [checks, failures])
	get_tree().quit(int(failures != 0))


func _test_finite_shops_and_no_supply_station() -> void:
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.credits = 500
	# 1. Ship supply station must be completely removed
	check(Sales.ids({}).is_empty(), "Ship supply station offers empty")
	check(not Sales.buy(null, {}, "med"), "Cannot buy from ship supply station")
	check(not Game.trade("cap", true, 1), "Direct warehouse buying disabled")
	# 2. Surface merchants have strict finite per-round stock (never refresh same day)
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	check(surf.shops.size() == 2, "Two surface merchants generated (trader + mystic)")
	var trader: Dictionary = surf.shops[0]
	var mystic: Dictionary = surf.shops[1]
	var q0 := Sales.quote(null, trader, "cap")
	check(q0.left == 3 and q0.reason.is_empty(), "Trader starts with finite cap quota 3")
	var bought := 0
	for _i in 5:
		if Sales.buy(null, trader, "cap"):
			bought += 1
	check(bought == 3, "Cannot buy past daily finite cap quota (bought=%d)" % bought)
	var q_out := Sales.quote(null, trader, "cap")
	check(q_out.left == 0 and q_out.reason == "本回合售罄", "Sold out item reports 本回合售罄 and does not refresh")
	# Re-ensuring same day MUST NOT refresh stock
	SurfaceWorld.ensure(Game.s, Game.cave_seed())
	check(Sales.quote(null, trader, "cap").left == 0, "Stock stays sold out within same day")
	# Mystic merchant sells rare materials with finite limit (chip quota = 1)
	check(Sales.buy(null, mystic, "chip"), "Mystic merchant sells 1 chip")
	check(not Sales.buy(null, mystic, "chip"), "Mystic merchant chip cannot be rebought same round")
	# Open stylized market UI screenshot
	var m := Market.new()
	m.setup(null, trader)
	_mount_screen(m)
	await _snap(m, "02_surface_merchant.png")
	m.queue_free()
	await get_tree().process_frame


func _test_surface_roam_npcs_merchants_rover_and_1900() -> void:
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.credits = 600
	Game.give("stone", 10)
	Game.give("ore", 10)
	Game.give("chip", 3)
	Game.s.shop.hangar = 1
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var layout := SurfaceWorld.build_layout(Game.cave_seed(), SurfaceWorld.limit(Game.s))
	check(layout.residents.size() == 4, "4 surface residents generated")
	check(layout.wildlife.size() >= 8, "8 surface wildlife creatures generated")
	check(layout.flora.size() >= 70, "Rich surface vegetation generated")

	# Craft single ATV & verify max 1 unit rule
	check(SurfaceWorld.rover_unlocked(Game.s), "ATV unlocked after hangar upgrade")
	check(Game.craft_rover(), "ATV crafted successfully")
	check(not Game.craft_rover(), "Cannot craft second ATV while first is intact")

	var camp := Camp.new()
	_mount_screen(camp)
	# Walk west toward oasis & resident
	camp.step_surface(-1, 2.4)
	check(float(surf.player_x) < -15.0, "Character walks freely west on surface")
	check(SurfaceWorld.zone_at(float(surf.player_x)).id == "oasis", "Entered Spore Oasis landform")
	# Move directly beside resident & talk
	surf.player_x = float(layout.residents[0].x)
	camp.step_surface(0, 0.05)
	check(camp.interact_surface(), "Resident dialogue triggers on E")
	check(is_instance_valid(camp.dialogue_box), "Resident dialogue card displayed")
	camp._close_dialogue()

	# Mount ATV & drive east, verifying fuel burn and faster speed
	var r := SurfaceWorld.ensure_rover(Game.s)
	surf.player_x = float(r.x)
	check(camp.toggle_rover() and r.mounted, "Mounted ATV near vehicle")
	var fuel_before := float(r.fuel)
	var x_before := float(surf.player_x)
	camp.step_surface(1, 1.5)
	check(float(surf.player_x) > x_before + 25.0, "ATV travels faster than walking")
	check(float(r.fuel) < fuel_before, "ATV consumes fuel while driving")

	# Snapshot free-roam surface with stylized intact trees/mushrooms & ATV parked near oasis/apron edge
	surf.player_x = -20.0
	r.x = -16.0
	r.mounted = false
	camp.view.cam_x = -19.0
	camp.step_surface(0, 0.05)
	await _snap(camp, "01_surface_roam_rover.png")

	# Verify stylized trees/giant shrooms can be chopped/broken with 2 hits -> stump + loot + falling FX
	var tree_prop: Dictionary = {}
	for fp in layout.flora:
		if str(fp.kind) in ["tree", "giant_shroom"] and float(fp.x) < -13.0 and float(fp.x) > -50.0:
			tree_prop = fp
			break
	check(not tree_prop.is_empty(), "Found stylized breakable tree/shroom in oasis")
	if not tree_prop.is_empty():
		var fid := str(tree_prop.id)
		var loot_id := str(SurfaceWorld.flora_info(str(tree_prop.kind)).loot)
		var loot_before := Game.count(loot_id)
		surf.player_x = float(tree_prop.x) - 1.2
		camp.view.cam_x = float(tree_prop.x)
		camp.step_surface(0, 0.05)
		check(camp.chop_nearest_tree(), "First chop strikes breakable tree")
		check(not SurfaceWorld.is_flora_broken(Game.s, fid), "Tree survives first chop with 1/2 HP")
		check(camp.chop_nearest_tree(), "Second chop breaks tree into stump")
		check(SurfaceWorld.is_flora_broken(Game.s, fid), "Broken tree persisted in surf.chopped")
		check(Game.count(loot_id) == loot_before + 1, "Breaking tree awards surface loot")
		camp.view._process(0.18)
		await _snap(camp, "11_surface_trees_chopped.png")

	# Verify ATV break -> cannot mount -> hangar repair restores intact & parked at ship
	camp._damage_rover(r, 120.0, "test wreck")
	check(r.broken and not r.mounted, "ATV enters broken state at 0 HP")
	check(Game.repair_rover(), "Hangar repairs broken ATV using materials")
	check(not r.broken and float(r.hp) >= 99.0 and absf(float(r.x) - 6.0) < 0.1, "Repaired ATV restored beside ship")

	# Verify dig-anywhere & return away from ship -> must return near ship to open restaurant
	surf.player_x = -36.0
	camp.step_surface(0, 0.05)
	camp._primary()
	check(Game.s.phase == "dive" and Game.s.site_x == -36, "Digging from -36 enters shaft at -36")
	Game.finish_dive(false, 12)
	check(Game.s.phase == "base" and Game.s.evening, "Surfaced to evening base")
	check(int(SurfaceWorld.ensure(Game.s, Game.cave_seed()).minutes) >= SurfaceWorld.OPEN_MINUTES, "Surfacing sets clock >= 19:00")
	check(not SurfaceWorld.near_ship(Game.s), "Surfaced at drill site away from ship")
	# Temporarily test non-test_mode proximity gate
	Game.test_mode = false
	check(not Game.start_dinner(), "Opening restaurant blocked when far from ship")
	Game.test_mode = true
	camp.queue_free()
	await get_tree().process_frame

	# Workshop Dock ATV Bay screenshot
	Game.s.evening = false
	Game.s.debrief = {}
	surf.player_x = 0.0
	var camp2 := Camp.new()
	_mount_screen(camp2)
	camp2.open_book(3)
	await _snap(camp2, "03_workshop_dock_atv.png")
	camp2.queue_free()
	await get_tree().process_frame


func _test_scrollable_debrief() -> void:
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.debrief = {
		"dead": false, "depth": 48,
		"haul": {
			"cap": 4, "stone": 6, "ore": 5, "meat": 3, "spice": 2, "eel": 2,
			"crystal": 3, "chip": 1, "relic": 1, "D001": 2, "D003": 1, "D006": 2, "D009": 1
		}
	}
	var camp := Camp.new()
	_mount_screen(camp)
	var sc := camp.overlay.find_child("HaulScroll", true, false)
	check(sc is ScrollContainer, "Return debrief uses ScrollContainer instead of pagination")
	await _snap(camp, "08_debrief_scroll.png")
	camp.queue_free()
	await get_tree().process_frame


func _test_ui_screens_and_regulars() -> void:
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.credits = 400
	Game.give("cap", 4)
	Game.give("D001", 3)

	# 1. Protection HD icons & no restock buy button
	var prot := OutfitShop.new()
	_mount_screen(prot)
	check(prot.find_child("Restock_med", true, false) == null, "Protection shop has no Restock buy button")
	await _snap(prot, "04_protection_hd_icons.png")
	prot.queue_free()
	await get_tree().process_frame

	# 2. Hangar hides 可用 1/5
	var hangar := Hangar.new()
	_mount_screen(hangar)
	check(hangar._labels.fleet.text == "" and not hangar._labels.fleet.visible, "Hangar hides 可用 1 / 5 text")
	await _snap(hangar, "05_hangar.png")
	hangar.queue_free()
	await get_tree().process_frame

	# 3. Satchel (no 1 格, clean hover portrait)
	var satchel := Satchel.new()
	satchel.setup(false)
	_mount_screen(satchel)
	await _snap(satchel, "05b_satchel.png")
	satchel.queue_free()
	await get_tree().process_frame

	# 4. Regular guestbook
	Game.s.regulars = {"moss": {"visits": 3, "last_dish": "soup", "chapter": 1}, "mole": {"visits": 1, "last_dish": "grill", "chapter": 0}}
	Game.s.invited = "moss"
	var reg := RegularBook.new()
	_mount_screen(reg)
	await _snap(reg, "06_regular_book.png")
	reg.queue_free()
	await get_tree().process_frame

	# 5. Tidebook (stylized, no middle dots, no 前往井口)
	var tide := TideBook.new()
	_mount_screen(tide)
	check(tide.find_child("Berth", true, false) == null, "Tidebook has no 前往井口 button")
	await _snap(tide, "07_tidebook.png")
	tide.queue_free()
	await get_tree().process_frame


func _test_automated_restaurant_consumption_and_brawls() -> void:
	# Part A: Late-game automated service WITHOUT guard -> brawl causes revenue loss + ingredients consumed
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.day = 6
	Game.s.credits = 200
	Game.s.shop.hangar = 1
	Game.s.shop.guard = 0
	Game.give("cap", 4)
	Game.give("meat", 3)
	Game.give("stone", 4)
	Game.give("D001", 3) # Raw wild ingredient MUST be cooked & consumed!
	var cap_before := Game.count("cap")
	var d001_before := Game.count("D001")
	Game.start_dinner(true)
	var dinner := Dinner.new()
	_mount_screen(dinner)
	check(dinner.stage == "service", "Dinner auto-starts directly in automated service stage")
	check(dinner.speed_buttons.size() == 4, "4 speed buttons (1x/2x/4x/8x) available")
	dinner._set_speed(4)
	check(int(dinner.shift.d.speed) == 4, "Speed changes to 4x cleanly")
	# Advance partway so guests & brawl are visible for screenshot
	dinner.shift.advance(7.0)
	dinner.room.animate(2.0)
	dinner._refresh()
	await _snap(dinner, "09_dinner_auto_service.png")
	# Fast-forward straight to settlement
	dinner._fast_forward()
	check(dinner.stage == "report", "Fast-forward transitions straight to settlement report")
	var rep: Dictionary = dinner.shift.d.report
	check(int(rep.served) > 0, "Automated service served guests with zero manual clicks")
	check(Game.count("cap") < cap_before or Game.count("meat") < 3, "Main ingredients consumed during automated service")
	check(Game.count("D001") < d001_before, "Raw wild ingredient D001 cooked & consumed during service")
	check(not rep.get("consumed", {}).is_empty(), "Report records consumed ingredients")
	check(int(rep.get("riots", 0)) >= 1 and int(rep.get("brawl_loss", 0)) > 0, "Unprotected late-game brawl causes revenue loss")
	check(int(Game.s.stats.earned) == int(rep.earned), "Lifetime stats.earned matches net report.earned after brawl loss")
	await _snap(dinner, "10_dinner_receipt_brawl.png")
	dinner.queue_free()
	await get_tree().process_frame

	# Part B: Late-game automated service WITH Lv2 Security Guard -> pacifies brawls with 0 loss
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.day = 6
	Game.s.credits = 200
	Game.s.shop.hangar = 1
	Game.s.shop.guard = 2
	Game.give("cap", 5)
	Game.start_dinner(true)
	var dinner2 := Dinner.new()
	_mount_screen(dinner2)
	dinner2._fast_forward()
	var rep2: Dictionary = dinner2.shift.d.report
	check(int(rep2.get("interventions", 0)) >= 1 and int(rep2.get("brawl_loss", 0)) == 0, "Lv2 security guard pacifies late-game brawl with zero loss")
	dinner2.queue_free()
	await get_tree().process_frame


func _test_wind_current_anti_reversal() -> void:
	# Verify U-turn wind arch return leg (arc.side=-1, local flow +1 RIGHT) NEVER pulls player right when pressing LEFT!
	var arc := {
		"side": -1,
		"cells": [Vector2i(10, 10), Vector2i(9, 10), Vector2i(8, 11), Vector2i(9, 12), Vector2i(10, 12)]
	}
	check(WindCurrent.local_side([arc, 0]) == -1, "Upper leg flows left (-1)")
	check(WindCurrent.local_side([arc, 2]) == 1, "Lower U-turn return leg flows right (+1), NOT stale arc.side (-1)")
	check(WindCurrent.local_side([arc, 3]) == 1, "Tail of lower return leg also flows right (+1)")


func _test_gate_boss_single_sortie_rebalance() -> void:
	const Endurance = preload("res://game/world/gate_endurance.gd")
	var base_pool: int = Endurance.pool(645)
	var max_pool: int = Endurance.pool(1365)
	check(base_pool >= 14000 and base_pool <= 22000, "Gate Boss base HP rebalanced for single sortie (%d)" % base_pool)
	check(max_pool <= 24000, "Gate Boss max HP stays within single-sortie range (%d)" % max_pool)
	Game.new_game("story", 42)
	Game.go("dive")
	Game.s.boss_dead = false
	Game.s.world["guardian_hp"] = 4321
	Game.s.world["guardian_pool"] = base_pool
	Game.s.world["guardian_body"] = {"plates": [100]}
	Game.s.world["guardian_ward"] = 1
	Game.finish_dive(false, 25)
	check(not Game.s.world.has("guardian_hp"), "Mid-fight retreat clears guardian_hp (no cross-day continuation)")
	check(not Game.s.world.has("guardian_pool"), "Mid-fight retreat clears guardian_pool")
	check(not Game.s.world.has("guardian_body"), "Mid-fight retreat clears guardian_body")
	check(not Game.s.world.has("guardian_ward"), "Mid-fight retreat clears guardian_ward")

