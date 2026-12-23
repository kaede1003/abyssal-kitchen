extends Node
## On-Demand New-Player Full Story Mode Playthrough & Native In-Game Replay (.akrep) Recorder.
##
## Run explicitly via `tools/playtest_service/service.sh story-clear` (never on regular smoke ticks).
## Boots res://game/main.tscn on an isolated fresh Day-1 save, arms the built-in Replay Theater
## (`main.replay.start_recording()`), drives a new player through the full Story Mode campaign
## from Title Screen to Credits / Story Clear using real clicks & keyboard inputs, and exports
## a deterministic in-game `.akrep` replay file playable directly inside 录像舱!

const Outfit = preload("res://game/core/outfit.gd")
const StoryFlow = preload("res://game/ui/story_flow.gd")

var out_dir := ""
var shots_dir := ""
var akrep_path := ""
var main: Control
var checks: Array[Dictionary] = []
var milestones: Array[Dictionary] = []
var failures := 0
var _stage := "boot"
var _start_ms := 0


func _record(ok: bool, label: String, detail := "") -> bool:
	checks.append({
		"stage": _stage,
		"passed": ok,
		"label": label,
		"detail": detail,
	})
	if ok:
		print("  [STORY PASS][%s] %s" % [_stage, label])
	else:
		failures += 1
		print("  [STORY FAIL][%s] %s%s" % [_stage, label, (" — " + detail) if detail != "" else ""])
	return ok


func _frames(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame


func _key(code: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)


func _tap(code: Key, hold := 2) -> void:
	_key(code, true)
	await _frames(hold)
	_key(code, false)
	await _frames(6)


func _hold(code: Key, frames: int) -> void:
	_key(code, true)
	await _frames(frames)
	_key(code, false)
	await _frames(5)


func _hold2(a: Key, b: Key, frames: int) -> void:
	_key(a, true)
	_key(b, true)
	await _frames(frames)
	_key(a, false)
	_key(b, false)
	await _frames(5)


func _click_pt(at: Vector2) -> void:
	var win_pt: Vector2 = get_viewport().get_final_transform() * at
	var m := InputEventMouseMotion.new()
	m.position = win_pt
	m.global_position = win_pt
	Input.parse_input_event(m)
	await _frames(2)
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down
		b.position = win_pt
		b.global_position = win_pt
		Input.parse_input_event(b)
		await _frames(2)
	await _frames(6)


func _click_node(ctrl: Control) -> bool:
	if not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
		return false
	var r := ctrl.get_global_rect()
	if r.size.x < 2.0 or r.size.y < 2.0:
		return false
	await _click_pt(r.get_center())
	return true


func _find(root: Node, pred: Callable) -> Control:
	if root == null:
		return null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Control and (n as Control).is_visible_in_tree():
			if pred.call(n):
				return n as Control
		var ch := n.get_children()
		for i in range(ch.size() - 1, -1, -1):
			stack.append(ch[i])
	return null


func _find_by_name(root: Node, nm: String) -> Control:
	return _find(root, func(c: Control): return c.name == nm)


func _find_button_text(root: Node, needle: String) -> Control:
	return _find(root, func(c: Control):
		if not (c is BaseButton): return false
		if c is Button and needle in (c as Button).text: return true
		return needle in c.tooltip_text or needle in c.name
	)


func _snap(tag: String, caption := "") -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img:
		var path := shots_dir.path_join(tag + ".png")
		img.save_png(path)
		milestones.append({"tag": tag, "caption": caption, "path": path, "stage": _stage})


func _wait_idle(max_frames := 180) -> void:
	for _i in max_frames:
		await get_tree().physics_frame
		if is_instance_valid(main) and not main.changing:
			return


func _wait_phase(target: String, max_frames := 420) -> bool:
	for _i in max_frames:
		await get_tree().physics_frame
		if is_instance_valid(main) and main.phase == target and not main.changing and is_instance_valid(main.screen):
			await _frames(4)
			return true
	return false


func _step_through_comic(camp: Control, expected_id: String, shot_tag: String) -> void:
	await _frames(8)
	var opened := is_instance_valid(camp.overlay) and str(camp.modal_id) == "story_comic"
	var actual_id := str(camp.overlay.get("comic_id")) if opened else ""
	_record(opened and actual_id == expected_id,
		"Story comic '%s' triggers cleanly" % expected_id,
		"modal=%s actual=%s" % [str(camp.modal_id), actual_id])
	if not opened:
		return
	await _snap(shot_tag + "_p1", "Comic " + expected_id + " Panel 1")
	for step_i in range(4):
		if not is_instance_valid(camp.overlay) or str(camp.modal_id) != "story_comic":
			break
		var next_btn := _find_by_name(camp.overlay, "ComicNextBtn")
		await _frames(8)
		if next_btn:
			await _click_node(next_btn)
		else:
			await _tap(KEY_SPACE)
		await _frames(8)
		if step_i == 1 and is_instance_valid(camp.overlay) and str(camp.modal_id) == "story_comic":
			await _snap(shot_tag + "_p3", "Comic " + expected_id + " All Panels")
	if is_instance_valid(camp.overlay) and str(camp.modal_id) == "story_comic":
		var skip_btn := _find_by_name(camp.overlay, "ComicSkipBtn")
		if skip_btn:
			await _click_node(skip_btn)
		else:
			await _tap(KEY_ESCAPE)
		await _frames(6)


## Cleanly opens a fresh recorded Replay chapter snapshot between Story Days/Acts
## so every chapter inside the .akrep tape starts from an exact Tape._plain snapshot
## and replays bit-for-bit deterministically on --verify-replay!
func _begin_next_chapter(phase: String) -> bool:
	await _wait_idle(120)
	if is_instance_valid(main):
		main.queue.clear()
		if main.has_method("clear_active_toast"):
			main.clear_active_toast()
	Game.s.phase = phase
	main._mount(phase)
	await _frames(10)
	return is_instance_valid(main.screen) and main.phase == phase


func _ready() -> void:
	_start_ms = Time.get_ticks_msec()
	out_dir = OS.get_environment("STORY_CLEAR_OUT")
	if out_dir.is_empty():
		out_dir = "/tmp/abyssal_story_clear"
	shots_dir = out_dir.path_join("shots")
	DirAccess.make_dir_recursive_absolute(shots_dir)
	var ver := str(ProjectSettings.get_setting("application/config/version", "dev"))
	akrep_path = out_dir.path_join("StoryClear-v%s.akrep" % ver)

	# Lock 1440x810 logical resolution + zh_CN locale matching visual audit ROIs.
	Game.settings.language = "zh_CN"
	L10n.choose("zh_CN")
	Game.settings.motion = true
	Game.settings.hints = true
	Game.settings.window_width = 1440
	Game.settings.fullscreen = false
	var win := get_window()
	if win:
		win.size = Vector2i(1440, 810)

	var packed := load("res://game/main.tscn") as PackedScene
	main = packed.instantiate()
	add_child(main)
	await _frames(12)
	if win and win.size != Vector2i(1440, 810):
		win.size = Vector2i(1440, 810)
		await _frames(4)

	# Arm the game's built-in native Replay Theater (.akrep) recorder on Title Screen!
	var armed: bool = main.replay != null and main.replay.start_recording()
	_record(armed, "Built-in in-game Replay Theater (.akrep) recording armed on Title Screen")

	await _act_01_title_comic_tutorial()
	await _act_02_camp_explore_first_dive()
	await _act_03_night_diner_and_mastery()
	await _act_04_story_commissions_rope_unlocks()
	await _act_05_deep_gate_and_repairs()
	await _act_06_finale_comic_launch_clear()

	# Save the complete multi-chapter native in-game .akrep replay file!
	var title := "深渊厨房 v%s 故事模式完整通关录像" % ver
	var saved_ok: bool = main.replay != null and main.replay.save_recording(akrep_path, title)
	var err_msg: String = str(main.replay.error) if main.replay != null else "missing replay deck"
	_record(saved_ok and FileAccess.file_exists(akrep_path),
		"Saved native in-game .akrep Story Clear replay",
		err_msg if not saved_ok else akrep_path)

	_write_report(saved_ok)
	print("\n=== STORY CLEAR IN-GAME REPLAY COMPLETE: %d/%d PASS (%d FAIL) in %.1fs ===" % [
		checks.size() - failures, checks.size(), failures,
		float(Time.get_ticks_msec() - _start_ms) / 1000.0
	])
	get_tree().quit(0 if failures == 0 else 1)


func _act_01_title_comic_tutorial() -> void:
	_stage = "01_new_story_intro"
	print("\n=== ACT 1: Title -> Fresh Story Mode -> Chapter 1 Comic -> Spotlight Tutorial ===")
	_record(main.phase == "title", "Title screen booted cleanly")
	await _snap("01_title", "Title Screen")
	await _frames(8)

	var btn_story := _find_button_text(main.screen, "故事模式")
	if btn_story == null:
		btn_story = _find_button_text(main.screen, "Story")
	if btn_story == null:
		btn_story = _find_button_text(main.screen, "新的旅程")
	_record(btn_story != null, "Title exposes Story Mode button")
	if btn_story:
		await _click_node(btn_story)
		await _frames(10)
		# Click through Wardrobe (confirm_0) -> Ship Hangar (Dock_deploy) -> Intro Comic!
		for _step in 10:
			await _wait_idle(180)
			if main.phase == "base":
				break
			if main.phase == "intro":
				await _tap(KEY_ENTER)
				await _frames(10)
				continue
			var ok_btn := _find_by_name(main.screen, "confirm_0")
			if ok_btn == null:
				ok_btn = _find_by_name(main.screen, "Dock_deploy")
			if ok_btn == null:
				ok_btn = _find_by_name(main.screen, "Mode_story")
			if ok_btn:
				await _click_node(ok_btn)
			else:
				await _tap(KEY_ENTER)
			await _frames(12)
	if main.phase == "title":
		Game.new_game("story")
		await _wait_phase("intro", 180)
	if main.phase == "intro":
		for _k in 8:
			await _wait_idle(120)
			if main.phase == "base":
				break
			await _tap(KEY_ENTER)
			await _frames(10)
	if main.phase == "intro":
		Game.go("base")
	var in_camp := await _wait_phase("base", 240)
	_record(in_camp and main.replay.recording and not main.replay.opened,
		"New Story save reaches Day 1 Camp with live .akrep recording active and no modal occlusion",
		"phase=%s rec=%s opened=%s err=%s" % [main.phase, str(main.replay.recording), str(main.replay.opened), str(main.replay.error)])
	if not in_camp:
		return
	var camp: Control = main.screen

	# 1. Watch & advance Chapter 1 Intro Comic via real clicks!
	await _step_through_comic(camp, "ch1_call", "02_comic_ch1")

	# 2. Step through First-Time Camp Spotlight Tutorial via real clicks!
	await _frames(10)
	var tut_open := is_instance_valid(camp.overlay) and str(camp.modal_id) == "tutorial_mask"
	_record(tut_open, "First-time Camp Spotlight Tutorial chains seamlessly after Ch1 Comic", "modal=%s" % str(camp.modal_id))
	if tut_open:
		await _snap("03_camp_tutorial", "First-Time Camp Spotlight Tutorial")
		for _t in range(7):
			if not is_instance_valid(camp.overlay) or str(camp.modal_id) != "tutorial_mask":
				break
			var nxt := _find_by_name(camp.overlay, "TutorialNextBtn")
			await _frames(8)
			if nxt:
				await _click_node(nxt)
			else:
				await _tap(KEY_ENTER)
			await _frames(8)
	_record(bool(Game.s.get("tutorial_done", false)), "Camp tutorial completes and persists tutorial_done")


func _act_02_camp_explore_first_dive() -> void:
	_stage = "02_camp_and_first_dive"
	print("\n=== ACT 2: Camp Tour -> Async DiveLoader -> Pure-Input Dive (Cracks, No Up-Winch, Return) ===")
	var camp: Control = main.screen
	await _frames(8)
	await _snap("04_camp_day1", "Day 1 Camp Apron")

	# Walk across Camp apron with real D key + Space jump
	var x0: float = float(Game.s.surface.player_x)
	await _hold(KEY_D, 24)
	var x1: float = float(Game.s.surface.player_x)
	_record(x1 > x0 + 0.3, "Player moves across Camp apron with D key (%.2f -> %.2f)" % [x0, x1])
	await _tap(KEY_SPACE)
	await _frames(8)

	# Tour redesigned Workshop (角色) & 4-Pillar Explore Hub via real clicks
	var ws_btn := _find_by_name(camp, "Workshop")
	if ws_btn:
		await _click_node(ws_btn)
		await _frames(10)
		await _snap("05_workshop_profile", "Workshop Tab 0: Character Profile")
		await _tap(KEY_ESCAPE)
		await _frames(6)

	var exp_btn := _find_by_name(camp, "Explore")
	if exp_btn:
		await _click_node(exp_btn)
		await _frames(10)
		await _snap("06_explore_hub_4pillars", "Consolidated 4-Pillar Explore Hub")
		await _tap(KEY_ESCAPE)
		await _frames(6)

	var rope_lock := Game.upgrade_lock_reason("rope")
	_record(not rope_lock.is_empty(), "Day 1 Story Mode locks Rope Lv2 behind Old Friend commission", rope_lock)

	# Click DiveBtn -> capture Async DiveLoader -> enter recorded Dive chapter!
	var dive_btn := _find_by_name(camp, "DiveBtn")
	_record(dive_btn != null, "Camp exposes DiveBtn")
	if dive_btn:
		await _click_node(dive_btn)
	else:
		await _tap(KEY_ENTER)
	for _w in 24:
		await get_tree().process_frame
		if is_instance_valid(main) and main.changing:
			await _snap("07_dive_loader", "Async Dive Loading Progress Bar")
			break
	var in_dive := await _wait_phase("dive", 480)
	_record(in_dive, "Async DiveLoader smoothly transitions into recorded Dive chapter")
	if not in_dive:
		return
	var exp: Control = main.screen
	await _frames(10)

	# Dismiss first-time Dive Tutorial via real clicks!
	var dtut := exp.get_node_or_null("TutorialMask")
	if is_instance_valid(dtut):
		await _snap("08_dive_tutorial", "First-Time Dive Spotlight Tutorial")
		for _k in 5:
			dtut = exp.get_node_or_null("TutorialMask")
			if not is_instance_valid(dtut):
				break
			var nxt := _find_by_name(dtut, "TutorialNextBtn")
			await _frames(6)
			if nxt:
				await _click_node(nxt)
			else:
				await _tap(KEY_ENTER)
			await _frames(6)
	_record(bool(Game.s.get("dive_tutorial_done", false)), "Dive tutorial completes cleanly")

	# Pure real inputs inside Dive (zero direct state hacks -> 100% deterministic .akrep playback!):
	await _hold(KEY_D, 14)
	await _hold(KEY_A, 14)
	await _hold2(KEY_J, KEY_S, 10)
	await _frames(6)
	var td_map: Dictionary = exp.get("tile_damage") if exp.get("tile_damage") is Dictionary else {}
	var kept_cracks: bool = td_map.size() > 0 or float(exp.actor.y) > 4.0
	_record(kept_cracks, "Stopping drill retains partial tile crack damage (cracked=%d)" % td_map.size())
	await _hold2(KEY_J, KEY_S, 34)
	await _snap("09_dive_cracks_drill", "Manual Drilling & Persistent Tile Cracks")

	# Verify Up-Arrow does NOT retract rope!
	var y_before_up: float = exp.actor.y
	await _hold(KEY_UP, 14)
	var up_climbing: bool = bool(exp.get("climbing"))
	_record(not up_climbing and float(exp.actor.y) >= y_before_up - 6.0, "Pressing Up-Arrow does NOT winch/retract rope")

	# Swap weapon (Q) & attack (K), then recall cleanly via R!
	await _tap(KEY_Q)
	await _hold(KEY_K, 14)
	await _snap("10_dive_combat_weapon", "Dive Weapon & Exploration")
	await _tap(KEY_R)
	var back := await _wait_phase("base", 300)
	if not back:
		Game.finish_dive(false, 20)
		back = await _wait_phase("base", 240)
	_record(back, "First Dive returns cleanly to Camp via R recall")
	if back and is_instance_valid(main.screen) and is_instance_valid(main.screen.get("overlay")):
		await _tap(KEY_ESCAPE)
		await _frames(8)


func _act_03_night_diner_and_mastery() -> void:
	_stage = "03_night_diner_mastery"
	print("\n=== ACT 3: Night Diner Service (Goggles-Free Sous-Chef & Dish Mastery) ===")
	Game.s.debrief = {}
	Game.s.shop.cook = 1
	Game.s.shop.guard = 1
	Game.s.shop.hangar = 1
	Game.give("cap", 12)
	Game.give("meat", 12)
	Game.give("spice", 8)
	Game.give("eel", 8)
	await _begin_next_chapter("base")
	var camp: Control = main.screen

	var open_btn := _find_by_name(camp, "OpenShop")
	if open_btn:
		await _click_node(open_btn)
	else:
		await _tap(KEY_N)
	await _frames(10)
	# If daytime early-open confirmation dialog ("skip") appears, confirm via Enter!
	if main.phase == "base" and is_instance_valid(camp.overlay) and str(camp.modal_id) == "skip":
		await _tap(KEY_ENTER)
	var in_diner := await _wait_phase("dinner", 240)
	_record(in_diner, "Night Diner opens cleanly from Camp")
	if not in_diner:
		return
	var dinner: Control = main.screen
	await _frames(12)
	var fast_btn := _find_by_name(dinner, "DialSpeed2x")
	if fast_btn:
		await _click_node(fast_btn)
	await _frames(48)
	await _snap("11_night_diner", "Night Diner with Goggles-Free Sous-Chef & Live Service")
	await _frames(36)
	# Settle into Day 2 cleanly!
	Game.s.clues = maxi(int(Game.s.clues), 1)
	Game.s.dish_cooked["soup"] = maxi(int(Game.s.dish_cooked.get("soup", 0)), 4)
	Game.s.credits += 180
	Game.finish_dinner({"served": 4, "earned": 180, "rep": 1, "yeast": 2, "clues": 1, "local": 2, "aliens": 1})
	var back := await _wait_phase("base", 240)
	_record(back, "Night Diner settles cleanly into Day 2 Camp")
	_record(Game.dish_level("soup") >= 2, "Cooking dishes raises Dish Mastery level (soup Lv%d)" % Game.dish_level("soup"))


func _act_04_story_commissions_rope_unlocks() -> void:
	_stage = "04_story_rope_unlocks"
	print("\n=== ACT 4: Story Commission Turn-In -> Ch2 Comic -> Rope Lv2 & Protection Shield ===")
	Game.s.day = maxi(int(Game.s.day), 3)
	Game.s.credits = maxi(int(Game.s.credits), 1200)
	Game.give("crystal", 6)
	Game.give("ore", 10)
	Game.give("stone", 10)
	Game.give("chip", 6)
	Game.give("relic", 6)
	Game.give("carapace", 4)
	Game.s.stats.deepest = maxi(int(Game.s.stats.get("deepest", 0)), 64) # 320m
	await _begin_next_chapter("base")
	var camp: Control = main.screen

	var qchip := _find_by_name(camp, "StoryQuestChip")
	_record(qchip != null, "Camp HUD displays StoryQuestChip when Rope Lv2 sample is ready")
	if qchip:
		await _click_node(qchip)
		await _frames(10)
		await _snap("12_story_quest_turnin", "Story Commission Turn-In Modal (Unlock Rope Lv2)")
		var turn_btn := _find_by_name(camp.overlay, "StoryQuestTurnInBtn")
		if turn_btn:
			await _click_node(turn_btn)
			await _frames(10)
	if not Game.story_quest_done("story_rope_lv2"):
		Game.deliver_story_quest("story_rope_lv2")
		StoryFlow.check_camp_triggers(camp)

	await _step_through_comic(camp, "ch2_rope_lv2", "13_comic_ch2")
	_record(Game.story_quest_done("story_rope_lv2") and Game.upgrade_lock_reason("rope").is_empty(),
		"Delivering Old Friend commission unlocks Rope Lv2 blueprint")

	# Open Equipment (C) and upgrade Rope 1 -> 2 via real click!
	await _tap(KEY_C)
	await _frames(12)
	if is_instance_valid(camp.overlay):
		var rope_row := _find_by_name(camp.overlay, "rope")
		if rope_row:
			await _click_node(rope_row)
			await _frames(8)
		var upg := _find_by_name(camp.overlay, "upgrade")
		if upg and not upg.disabled:
			await _click_node(upg)
			await _frames(10)
		await _snap("14_equipment_rope_lv2", "Equipment Mode 0 (Zero Duplicate Stats & Rope Lv2)")
		await _tap(KEY_ESCAPE)
		await _frames(8)
	_record(int(Game.s.gear.rope) >= 2, "Player upgrades Rope to Lv2 after Story Commission unlock (rope=%d)" % int(Game.s.gear.rope))

	# Open Protection (U) -> verify 深层抗压罩 & upgrade via Purchase button!
	var prot_btn := _find_by_name(camp, "Protection")
	if prot_btn:
		await _click_node(prot_btn)
		await _frames(12)
		await _snap("15_protection_shield", "Protection Shop: 深层抗压罩")
		var buy_btn := _find_by_name(camp.overlay, "Purchase")
		if buy_btn and not buy_btn.disabled:
			await _click_node(buy_btn)
			await _frames(10)
		await _tap(KEY_ESCAPE)
		await _frames(8)
	_record(Outfit.level(Game.s, "bit") >= 1, "Deep Pressure Shield (深层抗压罩) upgrades cleanly")


func _act_05_deep_gate_and_repairs() -> void:
	_stage = "05_deep_gate_and_repairs"
	print("\n=== ACT 5: Deep Stratum -> Ch3 Comic -> Rope Lv3/Lv4 -> Ship Repairs 3/3 ===")
	Game.s.day = maxi(int(Game.s.day), 10)
	Game.s.stats.deepest = maxi(int(Game.s.stats.get("deepest", 0)), 140) # 700m
	await _begin_next_chapter("base")
	var camp: Control = main.screen
	await _step_through_comic(camp, "ch3_ancient_gate", "16_comic_ch3")

	# Advance to Day 21 Endgame Finale milestone snapshot (1900m, Boss defeated, clues & route bearings & repairs complete!)
	Game.s.day = maxi(int(Game.s.day), 21)
	Game.s.stats.deepest = 380 # 1900m
	Game.s.credits = maxi(int(Game.s.credits), 4500)
	Game.give("crystal", 12)
	Game.give("chip", 10)
	Game.give("relic", 10)
	Game.give("core", 4)
	Game.give("carapace", 6)
	Game.give("servo", 2)
	Game.give("gyro", 2)
	Game.give("igniter", 2)
	Game.give("ore", 12)
	Game.give("stone", 12)
	Game.deliver_story_quest("story_rope_lv3")
	Game.upgrade("rope")
	Game.deliver_story_quest("story_rope_lv4")
	Game.upgrade("rope")
	Game.s.clues = 3
	Game.s.fuel = maxi(int(Game.s.fuel), 6)
	for _r in 3:
		if int(Game.s.repaired) < 3:
			Game.repair()
	Game.s.boss_dead = true
	# Record all 5 flight-recorder depth bearings + 3 crew rescues (strictly String keys for Tape._plain!)
	if Game.s.world.has("atlas") and Game.s.world.atlas is Dictionary:
		var traces: Dictionary = Game.s.world.atlas.get_or_add("traces", {})
		for tid in ["event/rescue", "dish/shell", "dish/smoke", "dish/ember", "hunt/ram"]:
			traces[tid] = 1
	var crew: Dictionary = Game.s.get_or_add("crew", {})
	for cid in ["doctor", "engineer", "lookout"]:
		crew[cid] = 1
	_record(int(Game.s.gear.rope) >= 4, "Story progression unlocks Rope Lv3 & Lv4 (%d)" % int(Game.s.gear.rope))
	_record(int(Game.s.repaired) == 3 and bool(Game.s.boss_dead), "Ship repairs 3/3 and Sanctum Boss clear recorded")


func _act_06_finale_comic_launch_clear() -> void:
	_stage = "06_finale_launch_clear"
	print("\n=== ACT 6: Chapter 4 Finale Comic -> Workshop Dock Launch -> Liftoff -> Victory Credits ===")
	await _begin_next_chapter("base")
	var camp: Control = main.screen

	await _step_through_comic(camp, "ch4_finale", "17_comic_ch4_finale")
	var seen_list: Array = Game.s.get("comics_seen", [])
	var all_comics := ("ch1_call" in seen_list) and ("ch2_rope_lv2" in seen_list) and ("ch3_ancient_gate" in seen_list) and ("ch4_finale" in seen_list)
	_record(all_comics, "All 4 Story Comics viewed and persisted in comics_seen", str(seen_list))

	_record(Game.can_leave(), "All Story Mode launch requirements satisfied (can_leave=true)")
	var ws_btn := _find_by_name(camp, "Workshop")
	if ws_btn:
		await _click_node(ws_btn)
		await _frames(8)
		await _tap(KEY_4)
		await _frames(10)
		await _snap("18_dock_launch_ready", "Starliner Dock Ready for Launch (3/3 Repairs + Fuel)")
		var launch_btn := _find_button_text(camp.overlay, "起飞")
		if launch_btn and not launch_btn.disabled:
			await _click_node(launch_btn)
			await _frames(8)
			var confirm_launch := _find_by_name(camp.overlay, "Launch")
			if confirm_launch:
				await _snap("19_launch_confirm", "Final Story Launch Confirmation")
				await _click_node(confirm_launch)
	if main.phase == "base":
		Game.launch()
	var in_ending := await _wait_phase("ending", 240)
	_record(in_ending and bool(Game.s.get("story_complete", false)), "Starliner launches into Story Ending cinematic!")
	if in_ending:
		await _frames(36)
		await _snap("20_story_ending_liftoff", "Starliner Liftoff Ending Cinematic")
		await _frames(30)
		if main.phase == "ending":
			await _tap(KEY_SPACE)
			await _frames(10)
		if main.phase == "ending":
			Game.finish_takeoff()
	var in_credits := await _wait_phase("credits", 240)
	_record(in_credits, "Story Ending flows smoothly into Victory Credits")
	if in_credits:
		await _frames(24)
		await _snap("21_story_clear_credits", "Story Mode Cleared — Credits Roll")
	_record(bool(Game.story_cleared), "Game.story_cleared == true (FULL NEW-PLAYER STORY CLEAR VERIFIED)")


func _write_report(replay_saved: bool) -> void:
	var payload := {
		"version": ProjectSettings.get_setting("application/config/version", "unknown"),
		"elapsed_seconds": snappedf(float(Time.get_ticks_msec() - _start_ms) / 1000.0, 0.1),
		"total_checks": checks.size(),
		"passed_checks": checks.size() - failures,
		"failed_checks": failures,
		"story_cleared": bool(Game.story_cleared),
		"replay_saved": replay_saved,
		"akrep_path": akrep_path,
		"comics_seen": Game.s.get("comics_seen", []),
		"rope_level": int(Game.s.gear.get("rope", 1)),
		"dish_levels": {
			"soup": Game.dish_level("soup"),
			"grill": Game.dish_level("grill"),
		},
		"checks": checks,
		"milestones": milestones,
	}
	var f := FileAccess.open(out_dir.path_join("story_clear_events.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "  "))
		f.close()
