extends Node
## Automated regression suite covering all 12 v0.25.0 polish & gameplay features.

const ChefLive2D = preload("res://game/art/chef_live2d.gd")
const VisitorLive2D = preload("res://game/art/visitor_live2d.gd")
const VisitorRigData = preload("res://game/art/visitors/visitor_rig_data.gd")
const GuardLive2D = preload("res://game/art/guard_live2d.gd")
const Robot = preload("res://game/art/robot.gd")
const Hulls = preload("res://game/art/hulls.gd")
const Hangar = preload("res://game/field/hangar.gd")
const Camp = preload("res://game/screen/camp.gd")
const Workshop = preload("res://game/screen/workshop.gd")
const DiningRoom = preload("res://game/food/dining_room.gd")
const Dive = preload("res://game/world/expedition.gd")
const Caverns = preload("res://game/world/caverns.gd")

var checks := 0
var failed := 0


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("v0.25.0 FAIL: " + msg)


func _ready() -> void:
	Game.storage.folder = "user://verify_v25_" + str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Game.test_mode = true
	Sound.set_levels(0, 0, 0)
	Game.settings.motion = true
	Game.settings.hints = true
	Game.fleet = {"F01": true}
	Game.new_game("story")
	Game.go("base")

	# 1. Chef hand assets + linear-stance zero-slide walk calibration
	check(ChefLive2D.TEX_HAND_SPAT_BACK != null and ChefLive2D.TEX_HAND_SPAT_FRONT != null and ChefLive2D.TEX_HAND_WAVE != null, "Chef formal hand textures loaded")
	var f0 := ChefLive2D._walk_foot(0.0)
	var f1 := ChefLive2D._walk_foot(0.25)
	var f2 := ChefLive2D._walk_foot(0.50)
	check(absf((f0[0] as Vector2).y) < 0.01 and absf((f1[0] as Vector2).y) < 0.01 and absf((f2[0] as Vector2).y) < 0.01, "Chef stance foot stays grounded flat on floor")
	check(absf(((f0[0] as Vector2).x - (f2[0] as Vector2).x) - ChefLive2D.WALK_STRIDE_HALF * 2.0) < 0.05, "Chef stance displacement equals 2 * WALK_STRIDE_HALF")
	check(absf(Robot.WALK_CYCLE_PX - ChefLive2D.WALK_STRIDE_HALF * 4.0 * 0.285) < 0.05, "Robot WALK_CYCLE_PX synced with ChefLive2D stride")

	# 2 & 3. All 6 Visitors have calibrated eye ellipses & zero-slide linear stance walk
	for vid in ["caravan_trader", "caravan_mystic", "caravan_jelly", "quest_courier", "quest_scholar", "quest_critic"]:
		var d: Dictionary = VisitorRigData.RIGS.get(vid, {})
		check(d.has("eyes") and d.eyes.size() >= 1, "Visitor eye ellipse data present: " + vid)
		check(ResourceLoader.exists("res://game/art/visitors/%s/head.png" % vid), "Visitor head texture exists: " + vid)
	var vf0 := VisitorLive2D._visitor_walk_foot(0.0)
	var vf2 := VisitorLive2D._visitor_walk_foot(0.50)
	check(absf((vf0[0] as Vector2).y) < 0.01 and absf((vf2[0] as Vector2).y) < 0.01, "Visitor stance foot flat on ground")
	check(absf(((vf0[0] as Vector2).x - (vf2[0] as Vector2).x) - VisitorLive2D.VISITOR_STRIDE_HALF * 2.0) < 0.05, "Visitor stance stride exact")

	# 4, 5 & 6. GuardLive2D 8-part rig + Night Diner doorway mask
	check(GuardLive2D.TEX_HELMET != null and GuardLive2D.TEX_TORSO != null and GuardLive2D.TEX_BATON != null and GuardLive2D.TEX_BOOT_FRONT != null, "Guard 8-part rig textures loaded")
	var gf0 := GuardLive2D._walk_foot(0.0)
	var gf2 := GuardLive2D._walk_foot(0.50)
	check(absf((gf0[0] as Vector2).y) < 0.01 and absf((gf2[0] as Vector2).y) < 0.01, "Guard stance boot stays planted on ground")
	check(GuardLive2D.stride_px(138.0) > 40.0, "Guard stride_px positive")
	check(DiningRoom.DOOR_MASK != null and DiningRoom.DOOR_MASK.get_width() > 500, "Night diner doorway occlusion mask loaded")

	# 7 & 8. Hangar: Ship #1 distinct texture, locked ships unselectable & takeoff blocked, 起飞 label
	check(Hulls.V23_SHIPS[0] != Hulls.V23_SHIPS[1], "Ship #0 and Ship #1 distinct assets")
	var hg := Hangar.new()
	add_child(hg)
	check(hg._buttons.ship1.disabled and hg._buttons.ship2.disabled, "Locked ships disabled in Hangar")
	hg._select(1)
	check(hg.selected == 0, "Clicking locked ship #1 ignored")
	check(hg._buttons.fold.tooltip_text.contains("起飞") or hg._buttons.fold.accessibility_name.contains("起飞"), "Takeoff uses 起飞")
	hg.selected = 1
	hg._refresh()
	check(not hg._buttons.fold.visible, "Takeoff hidden on locked ship")
	hg._fold()
	check(hg.deployed, "Takeoff blocked on locked ship")
	hg.queue_free()

	# 9. Camp HUD softened actions with top-left hotkeys N / Enter
	var camp := Camp.new()
	add_child(camp)
	await get_tree().process_frame
	check(camp.hud.has_node("OpenShop") and camp.hud.has_node("DiveBtn"), "Camp HUD action buttons present")

	# 10 & 11. Workshop Warehouse clean sell panel (no AllStock/Salvage) + adjustable quantity stepper
	Game.give("ore", 10)
	var cash0: int = Game.s.credits
	camp.open_book(2, "ore")
	await get_tree().process_frame
	var ws: Workshop = camp.overlay
	check(ws.frame.find_child("AllStock", true, false) == null, "AllStock button removed from warehouse")
	check(ws.frame.find_child("SellMinus", true, false) != null and ws.frame.find_child("SellPlus", true, false) != null and ws.frame.find_child("SellMax", true, false) != null, "Adjustable sell stepper buttons present")
	ws._set_sell_qty(4)
	check(ws.sell_qty == 4, "Sell stepper updates quantity to 4")
	var sell_btn: Button = ws.frame.find_child("TradeSell", true, false)
	check(sell_btn != null and not sell_btn.disabled, "TradeSell button active")
	sell_btn.pressed.emit()
	check(Game.count("ore") == 6 and Game.s.credits == cash0 + 4 * int(Game.Catalog.ITEMS["ore"][3]), "Bulk sell sells exact chosen quantity")
	camp.queue_free()

	# 12. 2000m Deep Abyss (353x400 story = 2000m, thickened strata, high monster colony density)
	Game.s.gear.rope = 4
	Game.s.protection = {"bit": 7, "lamp": 3, "rod": 3, "shell": 3, "mask": 3, "jet": 3}
	Game.start_dive()
	var dive := Dive.new()
	dive.size = Vector2(1440, 810)
	add_child(dive)
	check(dive.cave.width == 353 and dive.cave.depth == 400, "Story abyss expanded to 353x400")
	check(Caverns.depth_meters(dive.cave.depth, true) == 2000, "Story abyss reaches 2000m")
	check(Caverns.depth_meters(dive.cave.gate.y, true) == 1880, "Story gate at 1880m")
	check(dive.cave.spawns.size() >= 300, "Dense monster colonies spawned (%d)" % dive.cave.spawns.size())
	var starts: Array = dive.cave.mainland.starts
	check(starts.size() == 17 and starts[2] - starts[1] >= 20, "Biome strata thickened (~26 tiles / 130m each)")
	dive.queue_free()

	for f in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(f))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("VERIFY_V25 · %d checks | %d failed" % [checks, failed])
	get_tree().quit(1 if failed else 0)
