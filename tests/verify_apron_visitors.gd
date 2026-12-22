extends Node
## Comprehensive functional & OpenGL3 visual QA verification for v0.21.0:
## - Ship-apron movement & manual diving strictly bounded to [-14m, +14m]
## - Chef jump physics (Space/W/Up), squash-and-stretch, dust puffs, ZERO surface combat/attack
## - All 6 Alien-Diner-style Live2D Caravans & Quest NPCs (.motion3.json clips + decomposed PNG parts)
## - Off-screen arrival -> greet -> waiting (radial overhead countdown ring, pauses during interaction) ->
##   Caravan finite-stock shop & Quest NPC modal (accept/deliver + daily micro-order) -> bye -> off-screen departure
## - Unused surface art cleanup audit (ensuring zero dead ATV/beast/tree/old-NPC files remain)

const UI = preload("res://game/ui/ui.gd")
const Camp = preload("res://game/screen/camp.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const VisitorLive2D = preload("res://game/art/visitor_live2d.gd")
const VisitorRigData = preload("res://game/art/visitors/visitor_rig_data.gd")
const Sales = preload("res://game/world/bazaar.gd")

var checks := 0
var failures := 0
var shot_dir := ""


func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		return
	failures += 1
	push_error("FAIL: " + msg)


func _snap(filename: String) -> void:
	if shot_dir.is_empty():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(shot_dir.path_join(filename))


func _mount(ctrl: Control) -> Control:
	ctrl.theme = UI.make_theme()
	ctrl.size = UI.RECT.size
	add_child(ctrl)
	return ctrl


func _ready() -> void:
	Game.test_mode = true
	Game.settings.motion = true
	Sound.set_levels(0.0, 0.0, 0.0)
	var lang := "zh_CN"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shot_dir = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shot_dir)
		elif arg.begins_with("--lang="):
			lang = arg.trim_prefix("--lang=")
	L10n._activate(lang)

	_test_asset_cleanup_and_live2d_rigs()
	await _test_apron_bounds_jump_and_no_combat()
	await _test_visitor_lifecycle_countdown_and_modals()

	await Sound.shutdown()
	print("VERIFY_APRON_VISITORS · %d checks | %d failed" % [checks, failures])
	get_tree().quit(int(failures != 0))


func _test_asset_cleanup_and_live2d_rigs() -> void:
	# 1. Verify old unused surface PNGs & surface_combat.gd are completely gone
	check(not FileAccess.file_exists("res://game/world/surface_combat.gd"), "Deleted obsolete surface_combat.gd")
	var kept := ["prop_lantern_post.png", "prop_banner.png", "prop_cairn.png", "prop_flower.png"]
	var dir := DirAccess.open("res://game/art/surface")
	check(dir != null, "game/art/surface directory readable")
	var png_files: Array[String] = []
	if dir:
		dir.list_dir_begin()
		var fn := dir.get_next()
		while not fn.is_empty():
			if fn.ends_with(".png"):
				png_files.append(fn)
			fn = dir.get_next()
		dir.list_dir_end()
	check(png_files.size() == 4, "Exactly 4 active surface prop PNGs remain (found %d)" % png_files.size())
	for k in kept:
		check(k in png_files, "Kept active surface prop: " + k)

	# 2. Verify all 5 Live2D .motion3.json clips evaluate smoothly
	for clip_name in ["idle", "walk", "greet", "talk", "bye"]:
		var params: Dictionary = VisitorLive2D.sample_motion(clip_name, 0.35)
		check(params.has("breath") and params.has("angle_z") and params.has("prop_wave"),
			"Live2D motion3.json clip '%s' loaded & sampled" % clip_name)

	# 3. Verify all 6 alien visitors have valid decomposed part textures & specs
	check(SurfaceWorld.VISITOR_ROSTER.size() == 6, "6 Alien-Diner-style visitors in roster")
	for sp in SurfaceWorld.VISITOR_ROSTER:
		var vid := str(sp.id)
		var rig: Dictionary = VisitorRigData.RIGS.get(vid, {})
		check(not rig.is_empty(), "Rig data exists for " + vid)
		var parts: Dictionary = rig.get("parts", {})
		for part_name in parts.keys():
			var tex: Texture2D = VisitorLive2D._tex(vid, str(part_name))
			check(tex != null and tex.get_width() > 0, "Loaded part texture %s/%s" % [vid, str(part_name)])


func _test_apron_bounds_jump_and_no_combat() -> void:
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.credits = 500
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var camp := Camp.new()
	_mount(camp)

	# Zero combat systems exist on Camp
	check(not ("combat" in camp), "Camp has no surface combat engine")
	check(not camp.has_method("combat_attack"), "Camp has no combat_attack method")
	check(not camp.has_method("toggle_rover"), "Camp has no ATV toggle_rover method")

	# Strict apron bounds [-14m, +14m]
	camp.step_surface(-1, 5.0)
	check(absf(float(surf.player_x) + SurfaceWorld.APRON_LIMIT) < 0.01, "West movement clamped strictly at -14m")
	check(Game.s.site_x == -14, "Manual site_x clamped at -14m")
	camp.step_surface(1, 8.0)
	check(absf(float(surf.player_x) - SurfaceWorld.APRON_LIMIT) < 0.01, "East movement clamped strictly at +14m")
	check(Game.s.site_x == 14, "Manual site_x clamped at +14m")

	# Jump via Space key event (NOT diving!)
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.pressed = true
	camp._unhandled_input(ev)
	check(Game.s.phase == "base", "Space key jumps instead of starting dive")
	camp.view._process(0.14)
	check(camp.view.jump_y > 10.0, "Chef jumps upward on Space (jump_y=%.1f)" % camp.view.jump_y)
	check(not camp.jump_surface(), "Cannot double-jump midair")
	for _i in 45:
		camp.view._process(0.03)
	check(camp.view.jump_y == 0.0, "Chef lands cleanly on apron")

	# Manual diving allowed strictly within apron
	surf.player_x = -6.0
	camp.step_surface(0, 0.05)
	camp._primary()
	check(Game.s.phase == "dive" and Game.s.site_x == -6, "Manual dive starts at apron coordinate -6m")

	camp.queue_free()
	await get_tree().process_frame


func _test_visitor_lifecycle_countdown_and_modals() -> void:
	Game.new_game("story", 42)
	Game.go("base")
	Game.s.credits = 640
	Game.give("ore", 5)
	Game.give("cap", 5)
	Game.give("meat", 5)
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	surf.player_x = -1.5
	surf.facing = 1

	var camp := Camp.new()
	_mount(camp)
	camp.visitors_mgr.visitors.clear()
	camp.visitors_mgr.next_spawn = 999.0

	# Spawn Caravan (left) and Quest NPC (right) from off-screen viewport edges (±22.5m)
	var cv := SurfaceWorld.spawn_visitor(camp.visitors_mgr, "caravan_trader", -1)
	var qv := SurfaceWorld.spawn_visitor(camp.visitors_mgr, "quest_courier", 1)
	check(float(cv.x) <= -SurfaceWorld.VIEWPORT_EDGE_X + 0.1, "Caravan spawns off-screen left (-22.5m)")
	check(float(qv.x) >= SurfaceWorld.VIEWPORT_EDGE_X - 0.1, "Quest NPC spawns off-screen right (+22.5m)")
	check(str(cv.state) == "entering" and str(qv.state) == "entering", "Both start in entering walk state")

	# Walk both into apron stopping spots beside the ship
	for _i in 120:
		SurfaceWorld.tick_visitors(camp.visitors_mgr, 0.05, float(surf.player_x))
	check(str(cv.state) == "waiting" and str(qv.state) == "waiting", "Both arrive at ship apron and enter waiting state")
	check(absf(float(cv.x)) < 12.5 and absf(float(qv.x)) < 12.5, "Both stop comfortably beside the Pepper ship")
	# Set crisp greeting bubble & healthy countdown for Shot 1
	cv.bubble = str(SurfaceWorld.visitor_spec("caravan_trader").greet)
	cv.bubble_t = 2.8
	qv.bubble = str(SurfaceWorld.visitor_spec("quest_courier").greet)
	qv.bubble_t = 2.8
	cv.wait_left = float(cv.wait_total) * 0.78
	qv.wait_left = float(qv.wait_total) * 0.62
	surf.player_x = float(cv.x) + 2.4
	surf.facing = -1
	camp.view.cam_x = -1.0
	camp.step_surface(0, 0.05)
	camp.view._process(0.12)
	await _snap("01_apron_visitors_arriving.png")

	# Shot 2: Chef mid-jump + different visitors (caravan_jelly & quest_critic) + urgent coral countdown ring!
	camp.visitors_mgr.visitors.clear()
	var cj := SurfaceWorld.spawn_visitor(camp.visitors_mgr, "caravan_jelly", -1)
	var qc := SurfaceWorld.spawn_visitor(camp.visitors_mgr, "quest_critic", 1)
	cj.x = -10.5
	cj.stop_x = -10.5
	cj.state = "waiting"
	cj.facing = 1
	cj.wait_left = float(cj.wait_total) * 0.18 # Urgent glowing red-coral countdown!
	qc.x = 10.2
	qc.stop_x = 10.2
	qc.state = "waiting"
	qc.facing = -1
	qc.wait_left = float(qc.wait_total) * 0.42 # Warm amber countdown
	surf.player_x = 0.0
	surf.facing = 1
	camp.view.cam_x = 0.0
	camp.jump_surface()
	camp.step_surface(0, 0.05)
	camp.view._process(0.16)
	await _snap("02_chef_jump_countdown_urgent.png")
	for _i in 45:
		camp.view._process(0.03)

	# Test Quest NPC interaction: countdown MUST pause while talking!
	var q_wait_before := float(qc.wait_left)
	surf.player_x = float(qc.x) - 1.2
	camp.step_surface(0, 0.05)
	check(camp.interact_surface() and camp.modal_id == "visitor", "Opened Live2D Quest NPC modal")
	for _i in 30:
		SurfaceWorld.tick_visitors(camp.visitors_mgr, 0.1, float(surf.player_x), camp.active_visitor_uid)
	check(absf(float(qc.wait_left) - q_wait_before) < 0.001, "Visitor countdown pauses while player talks in modal")
	# Accept main quest & snap Shot 3 (Live2D Quest NPC modal with quest + micro-order)
	camp.overlay._accept_quest()
	check(not Game.s.quest.is_empty(), "Accepted main Starport quest from Quest NPC")
	camp.overlay._process(0.25)
	await _snap("03_quest_npc_live2d_modal.png")
	# Complete daily visitor micro-order
	var cr_before: int = int(Game.s.credits)
	camp.overlay._complete_micro()
	check(Game.s.credits > cr_before, "Completed daily visitor micro-order for credits & rep")
	check(SurfaceWorld.micro_order_available(Game.s, "quest_critic").is_empty(), "Daily micro-order marked done for today")
	camp.close_modal()
	check(camp.active_visitor_uid.is_empty(), "Closing modal clears active_visitor_uid")

	# Test Caravan Shop interaction (Live2D Caravan portrait + finite stock purchase!)
	surf.player_x = float(cj.x) + 1.2
	camp.step_surface(0, 0.05)
	check(camp.interact_surface() and camp.modal_id == "market", "Opened Live2D Caravan shop modal")
	camp.overlay._buy(0)
	camp.overlay._process(0.20)
	await _snap("04_caravan_shop_live2d_modal.png")
	camp.close_modal()

	# Test countdown expiration -> bye wave -> walk off-screen -> despawn cleanly
	cj.wait_left = 0.05
	SurfaceWorld.tick_visitors(camp.visitors_mgr, 0.1, float(surf.player_x))
	check(str(cj.state) == "bye", "Visitor transitions to bye wave when countdown hits 0")
	for _i in 30:
		SurfaceWorld.tick_visitors(camp.visitors_mgr, 0.05, float(surf.player_x))
	check(str(cj.state) == "leaving", "Visitor turns outward and walks away after bye wave")
	for _i in 120:
		SurfaceWorld.tick_visitors(camp.visitors_mgr, 0.05, float(surf.player_x))
	var still_present := false
	for v in camp.visitors_mgr.visitors:
		if str(v.uid) == str(cj.uid):
			still_present = true
	check(not still_present, "Departed visitor walks past viewport edge and despawns cleanly")

	camp.queue_free()
	await get_tree().process_frame
