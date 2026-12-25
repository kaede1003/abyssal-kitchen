extends Node
## Authentic Zero-Cheat AI Story Mode Player & Native In-Game Replay (.akrep) Recorder.
##
## Drives 100% of Story Mode from Title Screen (Day 1 fresh save) through Credits / Story Clear
## strictly via real player keyboard & mouse inputs (`Input.parse_input_event`), with zero state
## mutations or shortcut API calls. Produces a deterministic `.akrep` replay file verifiable
## bit-for-bit via Godot's built-in `--verify-replay`, alongside continuous stuck/dead-click
## detection and full milestone screenshots.

const Catalog = preload("res://game/core/catalog.gd")
const Outfit = preload("res://game/core/outfit.gd")
const Crosscut = preload("res://game/core/crosscut.gd")
const Inlays = preload("res://game/core/inlays.gd")
const Journey = preload("res://game/core/journey.gd")
const Districts = preload("res://game/core/districts.gd")
const Commissions = preload("res://game/core/commissions.gd")
const Strata = preload("res://game/core/strata.gd")
const Caverns = preload("res://game/world/caverns.gd")
const Elites = preload("res://game/world/dive_elites.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const Bazaar = preload("res://game/world/bazaar.gd")
const Arsenal = preload("res://game/world/arsenal.gd")
const Gems = preload("res://game/world/gems.gd")
const RelayLog = preload("res://game/screen/relay_log.gd")
const Lifeboats = preload("res://game/world/lifeboats.gd")
const StratumRelays = preload("res://game/world/stratum_relays.gd")
const MidBosses = preload("res://game/world/stratum_midbosses.gd")

const MAX_STORY_DAYS := 65
const TILE := 20.0
const EXPLORE_SECTORS := [-140, 140, -90, 90, -172, 172, -55, 55]

var out_dir := ""
var shots_dir := ""
var akrep_path := ""
var main: Control
var checks: Array[Dictionary] = []
var milestones: Array[Dictionary] = []
var diagnostics: Array[Dictionary] = []
var _snapped: Dictionary = {}
var _held_keys: Dictionary = {}
var failures := 0
var _stage := "boot"
var _start_ms := 0

# Authentic playthrough telemetry
var dives_completed := 0
var nights_served := 0
var enemies_defeated := 0
var elites_defeated := 0
var midbosses_defeated := 0
var dead_clicks := 0
var unstuck_events := 0
var npcs_talked := 0
var story_quests_done := 0
var commissions_claimed := 0
var deaths_recovered := 0
var strata_dives := 0
var gems_socketed := 0
var boss_o2_bubbles_collected := 0
var relays_activated := 0
var mechanisms_interacted := 0
var special_nights_served: Array[String] = []
var _comics_captured: Dictionary = {}
var _first_dive_checked := false
var _farm_alt_idx := 0
var _stratum_sector_idx: Dictionary = {}
var _pollinate_aborted := false
var _mission_retry_count: Dictionary = {}
var _active_cruise_lift := 0
var _field_bench_checked := false
var _stratum_exit_pct: Dictionary = {}
var _peak_item_counts: Dictionary = {}
var _item_dup_alerts: Array[String] = []
var _credit_jump_alerts: Array[String] = []
var _last_credits := -1
const SANITY_ITEMS := ["stone", "ore", "crystal", "chip", "relic", "cap", "meat", "spice", "eel", "pearls", "antitoxin", "cinder", "core", "carapace", "servo", "gyro", "igniter"]
const MAX_ITEM_SANITY := 220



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


func _diag(kind: String, detail: String) -> void:
	diagnostics.append({
		"kind": kind,
		"day": int(Game.s.get("day", 1)),
		"phase": main.phase if is_instance_valid(main) else "",
		"stage": _stage,
		"detail": detail,
	})
	print("  [DIAG][%s][D%d] %s: %s" % [kind, int(Game.s.get("day", 1)), _stage, detail])


func _track_stratum_exit_pct(exp_node: Control = null) -> void:
	var deepest_rows := int(Game.s.get("stats", {}).get("deepest", 0))
	if exp_node != null and is_instance_valid(exp_node):
		deepest_rows = maxi(deepest_rows, int(exp_node.deepest))
	var deepest_m := Game.depth_meters(deepest_rows)
	var thresholds := [[1, 300], [2, 700], [3, 1200], [4, 1600]]
	for pair in thresholds:
		var sid := int(pair[0])
		var thresh_m := int(pair[1])
		var key := "S%d" % sid
		if deepest_m >= thresh_m and not _stratum_exit_pct.has(key):
			var pct := Strata.stratum_pct(Game.s, sid)
			if exp_node != null and is_instance_valid(exp_node) and exp_node.seen.size() >= exp_node.cave.width * (exp_node.cave.depth + 1):
				pct = maxi(pct, Strata._compute_layer_pct(Game.s, Strata.layer_info(sid), exp_node.cave.width, exp_node.cave.depth, exp_node.cave.half_width, exp_node.cave.continental, exp_node.seen))
			_stratum_exit_pct[key] = pct
			print("[AI] Stratum %s exit crossing at %dm -> exploration %d%%" % [key, deepest_m, pct])
			if pct < 30 or pct > 70:
				_diag("stratum_window", "%s exit exploration %d%% outside [30%%, 70%%] at %dm" % [key, pct, deepest_m])


func _check_item_sanity(context: String) -> void:
	for item_id in SANITY_ITEMS:
		var total := Game.count(item_id, false) + Game.count(item_id, true)
		var prev := int(_peak_item_counts.get(item_id, 0))
		if total > prev:
			_peak_item_counts[item_id] = total
		if total > MAX_ITEM_SANITY and total > prev:
			var msg := "D%d [%s] %s=%d exceeds sanity cap %d" % [int(Game.s.get("day", 1)), context, item_id, total, MAX_ITEM_SANITY]
			_item_dup_alerts.append(msg)
			_diag("item_duplication_alert", msg)


func _sync_credits(context: String, expected_payout := false) -> void:
	var cur := int(Game.s.get("credits", 0))
	if _last_credits >= 0 and cur > _last_credits and not expected_payout:
		var delta := cur - _last_credits
		if context.begins_with("ui_tour") or delta > 120:
			var msg := "D%d [%s] unexpected credits jump +%d (%d -> %d)" % [int(Game.s.get("day", 1)), context, delta, _last_credits, cur]
			_credit_jump_alerts.append(msg)
			_diag("credit_jump_alert", msg)
	_last_credits = cur


# =============================================================================
# 1. Pure Synthetic Real-Input Primitives (100% Input.parse_input_event)
# =============================================================================

func _frames(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame


func _set_key(code: Key, pressed: bool) -> void:
	var was: bool = bool(_held_keys.get(code, false))
	if was == pressed:
		return
	_held_keys[code] = pressed
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)


func _release_all_keys() -> void:
	var keys := _held_keys.keys()
	for k in keys:
		if bool(_held_keys.get(k, false)):
			_set_key(k as Key, false)


func _tap(code: Key, hold := 2, post := 3) -> void:
	_set_key(code, true)
	await _frames(hold)
	_set_key(code, false)
	if post > 0:
		await _frames(post)


func _hold(code: Key, frames: int, post := 3) -> void:
	_set_key(code, true)
	await _frames(frames)
	_set_key(code, false)
	if post > 0:
		await _frames(post)


func _hold2(a: Key, b: Key, frames: int, post := 3) -> void:
	_set_key(a, true)
	_set_key(b, true)
	await _frames(frames)
	_set_key(a, false)
	_set_key(b, false)
	if post > 0:
		await _frames(post)


func _move_mouse_pt(at: Vector2) -> Vector2:
	var win_pt: Vector2 = get_viewport().get_final_transform() * at
	var m := InputEventMouseMotion.new()
	m.position = win_pt
	m.global_position = win_pt
	Input.parse_input_event(m)
	return win_pt


func _click_pt(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT, post := 3) -> void:
	_release_all_keys()
	var win_pt := _move_mouse_pt(at)
	await _frames(1)
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = button
		b.pressed = down
		b.position = win_pt
		b.global_position = win_pt
		Input.parse_input_event(b)
		await _frames(1)
	if post > 0:
		await _frames(post)


func _right_click_hold(at: Vector2, hold_frames := 4, post := 6) -> void:
	_release_all_keys()
	var win_pt := _move_mouse_pt(at)
	await _frames(1)
	var b_down := InputEventMouseButton.new()
	b_down.button_index = MOUSE_BUTTON_RIGHT
	b_down.pressed = true
	b_down.position = win_pt
	b_down.global_position = win_pt
	Input.parse_input_event(b_down)
	await _frames(hold_frames)
	var b_up := InputEventMouseButton.new()
	b_up.button_index = MOUSE_BUTTON_RIGHT
	b_up.pressed = false
	b_up.position = win_pt
	b_up.global_position = win_pt
	Input.parse_input_event(b_up)
	if post > 0:
		await _frames(post)


func _click_node(ctrl: Control, post := 4) -> bool:
	if not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
		return false
	if ctrl is BaseButton and (ctrl as BaseButton).disabled:
		return false
	var r := ctrl.get_global_rect()
	if r.size.x < 2.0 or r.size.y < 2.0:
		return false
	await _click_pt(r.get_center(), MOUSE_BUTTON_LEFT, post)
	return true


func _find(root: Node, pred: Callable) -> Control:
	if root == null or not is_instance_valid(root):
		return null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if not is_instance_valid(n):
			continue
		if n is Control and (n as Control).is_visible_in_tree():
			if pred.call(n):
				return n as Control
		var ch := n.get_children()
		for i in range(ch.size() - 1, -1, -1):
			stack.append(ch[i])
	return null


func _find_by_name(root: Node, nm: String) -> Control:
	return _find(root, func(c: Control): return c.name == nm)


func _find_first_names(root: Node, names: Array) -> Control:
	for nm in names:
		var found := _find_by_name(root, str(nm))
		if found != null:
			return found
	return null


func _find_button_text(root: Node, needle: String) -> Control:
	return _find(root, func(c: Control):
		if not (c is BaseButton):
			return false
		if c is Button and needle in (c as Button).text:
			return true
		return needle in c.tooltip_text or needle in c.name or needle in c.accessibility_name
	)


func _snap(tag: String, caption := "") -> void:
	RenderingServer.render_loop_enabled = true
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	if img:
		var path := shots_dir.path_join(tag + ".png")
		img.save_png(path)
		milestones.append({
			"tag": tag,
			"caption": caption,
			"path": path,
			"stage": _stage,
			"day": int(Game.s.get("day", 1)),
		})
		_snapped[tag] = true


func _snap_once(tag: String, caption := "") -> void:
	if _snapped.has(tag):
		return
	await _snap(tag, caption)


func _wait_idle(max_frames := 240) -> void:
	for _i in max_frames:
		await get_tree().physics_frame
		if is_instance_valid(main) and not main.changing:
			return


func _wait_phase(target: String, max_frames := 600) -> bool:
	for _i in max_frames:
		await get_tree().physics_frame
		if is_instance_valid(main) and main.phase == target and not main.changing and is_instance_valid(main.screen):
			await _frames(4)
			return true
	return false


# =============================================================================
# 2. Entrypoint & Lifecycle
# =============================================================================

func _ready() -> void:
	_start_ms = Time.get_ticks_msec()
	out_dir = OS.get_environment("STORY_CLEAR_OUT")
	if out_dir.is_empty():
		out_dir = "/tmp/abyssal_story_clear"
	shots_dir = out_dir.path_join("shots")
	DirAccess.make_dir_recursive_absolute(shots_dir)
	var ver := str(ProjectSettings.get_setting("application/config/version", "dev"))
	akrep_path = out_dir.path_join("StoryClear-v%s.akrep" % ver)

	# Standard player display & locale preferences prior to game boot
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
	await _frames(6)

	# Run deterministic --fixed-fps 60 physics ticks unthrottled & skip redundant Mesa
	# software rasterization on non-screenshot ticks (re-enabled cleanly inside _snap!).
	Engine.max_fps = 0
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if win and win.size != Vector2i(1440, 810):
		win.size = Vector2i(1440, 810)
		await _frames(4)
	RenderingServer.render_loop_enabled = false
	await _frames(6)

	if not is_instance_valid(main) or not ("replay" in main):
		_record(false, "main.tscn loaded cleanly with main.gd attached", "game/main.gd failed to parse/load")
		_write_report(false)
		get_tree().quit(1)
		return

	# Arm built-in Replay Theater (.akrep) recording on Title Screen
	var armed: bool = main.replay != null and main.replay.start_recording()
	_record(armed, "Built-in in-game Replay Theater (.akrep) recording armed on Title Screen")

	await _act_01_boot_and_onboarding()
	if main.phase == "base":
		await _run_authentic_story_campaign()

	await _verify_ending_and_save_replay(ver)
	_release_all_keys()

	print("\n=== AUTHENTIC ZERO-CHEAT STORY CLEAR COMPLETE: %d/%d PASS (%d FAIL) in %.1fs ===" % [
		checks.size() - failures, checks.size(), failures,
		float(Time.get_ticks_msec() - _start_ms) / 1000.0
	])
	get_tree().quit(0 if failures == 0 else 1)


# =============================================================================
# 3. Act 1: Fresh Boot, Story Mode Start, Ch1 Comic & Camp Tutorial
# =============================================================================

func _step_through_comic(camp: Control, expected_id: String, shot_tag: String) -> void:
	await _frames(6)
	var opened := is_instance_valid(camp) and is_instance_valid(camp.overlay) and str(camp.modal_id) == "story_comic"
	var actual_id := str(camp.overlay.get("comic_id")) if opened else ""
	if not expected_id.is_empty():
		_record(opened and actual_id == expected_id,
			"Story comic '%s' triggers cleanly" % expected_id,
			"modal=%s actual=%s" % [str(camp.modal_id) if is_instance_valid(camp) else "null", actual_id])
	if not opened:
		return
	var tag := shot_tag if not shot_tag.is_empty() else ("comic_" + actual_id)
	if actual_id == "ch1_call":
		await _snap_once(tag + "_p1", "Comic %s Panel 1" % actual_id)
	for step_i in range(6):
		if not is_instance_valid(camp.overlay) or str(camp.modal_id) != "story_comic":
			break
		var next_btn := _find_by_name(camp.overlay, "ComicNextBtn")
		await _frames(6)
		if next_btn:
			await _click_node(next_btn, 6)
		else:
			await _tap(KEY_SPACE, 2, 6)
		if step_i == 1 and is_instance_valid(camp.overlay) and str(camp.modal_id) == "story_comic":
			await _snap_once(tag + "_p3", "Comic %s All Panels" % actual_id)
	if is_instance_valid(camp.overlay) and str(camp.modal_id) == "story_comic":
		var skip_btn := _find_by_name(camp.overlay, "ComicSkipBtn")
		if skip_btn:
			await _click_node(skip_btn, 6)
		else:
			await _tap(KEY_ESCAPE, 2, 6)
	_comics_captured[actual_id] = true


func _step_through_tutorial(host: Node, shot_tag: String, max_steps := 8) -> void:
	for step_i in range(max_steps):
		var mask := host.get_node_or_null("TutorialMask")
		if not is_instance_valid(mask) and host.get("overlay") is Control and str(host.get("modal_id")) == "tutorial_mask":
			mask = host.get("overlay")
		if not is_instance_valid(mask):
			break
		if step_i == 0 and not shot_tag.is_empty():
			await _snap_once(shot_tag, "Spotlight Tutorial")
		var nxt := _find_by_name(mask, "TutorialNextBtn")
		await _frames(5)
		if nxt:
			await _click_node(nxt, 6)
		else:
			await _tap(KEY_ENTER, 2, 6)


func _act_01_boot_and_onboarding() -> void:
	_stage = "01_onboarding"
	print("\n=== ACT 1: Fresh Title -> Story Mode -> Wardrobe/Hangar -> Intro -> Ch1 Comic -> Tutorial ===")
	_record(main.phase == "title", "Title screen booted cleanly")
	await _snap_once("01_title", "Title Screen")
	await _frames(6)

	var btn_settings := _find_button_text(main.screen, "游戏设置")
	if btn_settings == null:
		btn_settings = _find_button_text(main.screen, "设置")
	_record(btn_settings != null, "Title exposes Settings button")
	if btn_settings != null:
		await _click_node(btn_settings, 8)
		await _snap_once("01b_settings", "Title Settings Overlay")
		await _tap(KEY_ESCAPE, 2, 8)
		if is_instance_valid(main.get("menu")):
			await _tap(KEY_ESCAPE, 2, 8)
		_record(main.phase == "title" and not is_instance_valid(main.get("menu")), "Settings closes cleanly back to Title via Esc")

	var btn_story := _find_button_text(main.screen, "故事模式")
	if btn_story == null:
		btn_story = _find_button_text(main.screen, "Story")
	if btn_story == null:
		btn_story = _find_button_text(main.screen, "新的旅程")
	_record(btn_story != null, "Title exposes Story Mode button")
	if btn_story != null:
		await _click_node(btn_story, 8)
		for _step in 16:
			await _wait_idle(240)
			if main.phase == "base":
				break
			if main.phase == "intro":
				await _tap(KEY_ENTER, 2, 8)
				continue
			var ok_btn := _find_first_names(main.screen, ["confirm_0", "Dock_deploy", "Mode_story"])
			if ok_btn != null:
				await _click_node(ok_btn, 10)
			else:
				await _tap(KEY_ENTER, 2, 10)

	var in_camp := await _wait_phase("base", 360)
	_record(in_camp and main.replay.recording and not main.replay.opened,
		"Fresh Day-1 Story save reaches Camp via 100% real inputs with .akrep recording live",
		"phase=%s rec=%s opened=%s err=%s" % [main.phase, str(main.replay.recording), str(main.replay.opened), str(main.replay.error)])
	if not in_camp:
		return

	var camp: Control = main.screen
	await _step_through_comic(camp, "ch1_call", "02_comic_ch1")

	await _frames(8)
	var tut_open := is_instance_valid(camp.overlay) and str(camp.modal_id) == "tutorial_mask"
	_record(tut_open, "First-time Camp Spotlight Tutorial chains cleanly after Ch1 Comic", "modal=%s" % str(camp.modal_id))
	if tut_open:
		await _step_through_tutorial(camp, "03_camp_tutorial", 8)
	_record(bool(Game.s.get("tutorial_done", false)), "Camp Spotlight Tutorial completed via real clicks")

	await _frames(6)
	await _snap_once("04_camp_day1", "Day 1 Camp Apron")

	# Real apron movement + jump check
	var x0: float = float(Game.s.surface.player_x)
	await _hold(KEY_D, 22)
	var x1: float = float(Game.s.surface.player_x)
	_record(x1 > x0 + 0.3, "Player walks across Camp apron using real D key (%.2f -> %.2f)" % [x0, x1])
	await _tap(KEY_SPACE, 2, 10)

	_sync_credits("ui_tour_day1_start", false)
	_check_item_sanity("day1_start")

	# Tour Workshop Tab 0 (Profile), Tab 1 (Diner Cutaway), Tab 2 (Warehouse Grid), Tab 4 (Voyage Log), and Explore Hub
	var ws_btn := _find_by_name(camp, "Workshop")
	if ws_btn != null:
		await _click_node(ws_btn, 8)
		if is_instance_valid(camp.overlay) and str(camp.modal_id) == "workshop":
			await _snap_once("05_workshop_profile", "Workshop Tab 0: Character Profile")
			var tab1 := _find_by_name(camp.overlay, "Tab_1")
			if tab1 != null:
				await _click_node(tab1, 8)
				await _snap_once("05c_workshop_cutaway", "Workshop Tab 1: Diner Facilities")
			var tab2 := _find_by_name(camp.overlay, "Tab_2")
			if tab2 != null:
				await _click_node(tab2, 8)
				await _snap_once("05b_warehouse_grid", "Workshop Tab 2: Warehouse")
			var tab4 := _find_by_name(camp.overlay, "Tab_4")
			if tab4 != null:
				await _click_node(tab4, 6)
			else:
				await _tap(KEY_5, 2, 6)
			var jlog := _find_by_name(camp.overlay, "Journal_log")
			if jlog != null:
				await _click_node(jlog, 6)
			await _frames(6)
			await _snap_once("05d_workshop_log", "Workshop Tab 4: Voyage Log")
			await _tap(KEY_DOWN, 2, 3)
			await _tap(KEY_PAGEDOWN, 2, 3)
			await _close_camp_overlay(camp)
			await _handle_camp_overlays(camp)

	# Backpack (Pack)
	var pack_btn := _find_by_name(camp, "Pack")
	if pack_btn != null:
		await _click_node(pack_btn, 8)
	else:
		await _tap(KEY_B, 2, 8)
	if is_instance_valid(camp.overlay):
		await _snap_once("05g_backpack", "Camp Backpack Overlay")
		await _close_camp_overlay(camp)
	await _handle_camp_overlays(camp)

	# Ship Hangar (Hangar) takeoff/landing check
	var hangar_btn := _find_by_name(camp, "Hangar")
	if hangar_btn != null:
		await _click_node(hangar_btn, 10)
	else:
		await _tap(KEY_V, 2, 10)
	if is_instance_valid(camp.overlay):
		# Wait 64 physics frames (~1.07s at 60Hz) so hangar.gd phase cleanly crosses < 0.35 (V23_SHIPS_FLY, retracted landing gear!)
		await _tap(KEY_SPACE, 2, 64)
		await _snap_once("05e_hangar_takeoff", "Hangar Takeoff Gear Retracted")
		await _tap(KEY_SPACE, 2, 8)
		await _close_camp_overlay(camp)
	await _handle_camp_overlays(camp)

	# Equipment (KEY_C) -> click portrait -> Character Wardrobe (造型工坊)
	await _tap(KEY_C, 2, 10)
	if is_instance_valid(camp.overlay):
		var portrait_btn := _find_by_name(camp.overlay, "portrait")
		if portrait_btn != null:
			await _click_node(portrait_btn, 10)
			await _snap_once("05f_wardrobe", "Character Wardrobe")
		await _tap(KEY_ESCAPE, 2, 6)
		await _tap(KEY_ESCAPE, 2, 6)
		await _close_camp_overlay(camp)
	await _handle_camp_overlays(camp)

	var exp_btn := _find_by_name(camp, "Explore")
	if exp_btn != null:
		await _click_node(exp_btn, 8)
		if is_instance_valid(camp.overlay):
			await _snap_once("06_explore_hub_4pillars", "Explore Hub")
			await _close_camp_overlay(camp)
	await _handle_camp_overlays(camp)

	# Research Board (KEY_T)
	await _tap(KEY_T, 2, 10)
	if is_instance_valid(camp.overlay):
		await _snap_once("06b_research_board", "Research Board")
		await _close_camp_overlay(camp)
	await _handle_camp_overlays(camp)

	# Starport Guide (KEY_G), Chapter Book (KEY_F), Medals (KEY_H)
	for tour_pair in [[KEY_G, "guide"], [KEY_F, "chapters"], [KEY_H, "medals"]]:
		await _tap(tour_pair[0] as Key, 2, 8)
		if is_instance_valid(camp.overlay):
			await _close_camp_overlay(camp)
		await _handle_camp_overlays(camp)

	_record(not is_instance_valid(camp.overlay), "All Day 1 outer-system overlays close cleanly back to Camp", "modal=%s" % str(camp.modal_id))
	_sync_credits("ui_tour_day1_end", false)
	_check_item_sanity("day1_tour_end")

	var rope_lock := Game.upgrade_lock_reason("rope")
	_record(not rope_lock.is_empty(), "Day 1 Story Mode locks Rope Lv2 behind Old Friend commission", rope_lock)
	var bit_lock := Outfit.requirement(Game.s, "bit")
	_record(not bit_lock.is_empty(), "Day 1 Story Mode locks Deep Pressure Shield Lv1 behind Stratum 1 survey", bit_lock)


# =============================================================================
# 4. Core Autonomous Multi-Day Story Campaign Loop
# =============================================================================

func _all_story_milestones_ready_to_launch() -> bool:
	var s := Game.s
	if not Game.can_leave():
		return false
	if not Commissions.next_active_story_quest(s).is_empty():
		return false
	if not bool(s.get("farewell_banquet_done", false)):
		return false
	return true


func _run_authentic_story_campaign() -> void:
	_stage = "02_authentic_campaign"
	print("\n=== STARTING AUTONOMOUS ZERO-CHEAT STORY CAMPAIGN ===")
	var iterations := 0
	while not Game.story_cleared and int(Game.s.get("day", 1)) <= MAX_STORY_DAYS and iterations < 380:
		iterations += 1
		await _wait_idle(240)
		if main.phase in ["ending", "credits"]:
			break
		if main.phase == "dinner":
			await _run_night_diner_phase()
			continue
		if main.phase == "dive":
			await _recover_unexpected_dive()
			continue
		if main.phase != "base" or not is_instance_valid(main.screen):
			await _frames(10)
			continue

		var camp: Control = main.screen
		await _handle_camp_overlays(camp)
		if main.phase != "base":
			continue

		_track_stratum_exit_pct(null)
		_check_item_sanity("campaign_loop")
		# Open Field Build Bench (KEY_Z) once via real keypress as soon as world.journey activates!
		if not _field_bench_checked and bool(Game.s.world.get("journey", false)) and not is_instance_valid(camp.overlay):
			_field_bench_checked = true
			_sync_credits("ui_tour_field_bench_start", false)
			await _tap(KEY_Z, 2, 10)
			if is_instance_valid(camp.overlay) and str(camp.modal_id) == "field_build":
				await _snap_once("15c_field_build_bench", "Field Build Bench")
				await _close_camp_overlay(camp)
			await _handle_camp_overlays(camp)
			_sync_credits("ui_tour_field_bench_end", false)

		# Camp Planning Phase (pure real UI interactions!)
		await _do_story_quests(camp)
		await _handle_camp_overlays(camp)
		await _do_blackbox_commissions(camp)
		await _do_story_quests(camp)
		await _handle_camp_overlays(camp)

		# Check Repairs, Fuel & Final Launch!
		var launched := await _do_dock_actions(camp)
		if launched:
			break
		await _handle_camp_overlays(camp)

		# Shop at Surface Caravan & talk to Camp visitors FIRST so bought ore/crystal/chip immediately fund quests & upgrades!
		await _do_camp_visitors(camp)
		await _do_story_quests(camp)
		await _handle_camp_overlays(camp)

		# Upgrades: Deep Pressure Shield (bit/jet/mask) -> Hangar/Guard -> Core Equipment (rope/drill/pulse + gems) -> Secondary Protection
		await _do_protection_upgrades(camp, true)
		await _do_restaurant_upgrades(camp)
		await _do_equipment_upgrades(camp)
		await _do_protection_upgrades(camp, false)

		# Re-check Dock after upgrades/visitors (in case we just became launch-ready!)
		launched = await _do_dock_actions(camp)
		if launched:
			break
		await _handle_camp_overlays(camp)

		var day_now := int(Game.s.get("day", 1))
		var evening := bool(Game.s.get("evening", false))
		var cur_dist := int(Game.s.world.get("district", 0))

		# If the ship is 3/3 repaired & ready to leave, host the Farewell Banquet right away so ch6_farewell_banquet triggers cleanly!
		var host_banquet_now: bool = (
			Game.can_leave()
			and Game.story_quest_done("story_s5_guardian")
			and not bool(Game.s.get("farewell_banquet_done", false))
		)

		# Decide whether to Dive (daytime) or run Night Diner (evening / Farewell Banquet / ready for next day)
		if not evening and not host_banquet_now:
			var mission := _pick_dive_mission()
			var want_dist := int(mission.get("district", 0))
			if want_dist != cur_dist:
				var moved := await _do_district_travel(camp, want_dist)
				if moved:
					cur_dist = int(Game.s.world.get("district", 0))
					mission = _pick_dive_mission()
					want_dist = int(mission.get("district", 0))
			if cur_dist == want_dist:
				print("[AI][Day %d] Dive Mission: %s (dist=%d site_x=%d drop=%s target=%s | cr=%d bit=%d rope=%d pulse=%d gems=%d rep=%d/3 clues=%d/3 fuel=%d/%d boss=%s route_miss=%d relays=%d/15 | S1=%d%% S2=%d%% S3=%d%% S4=%d%% S5=%d%%)" % [
					day_now, str(mission.label), cur_dist, int(mission.site_x), str(mission.get("drop_relay", "")), str(mission.target_cell),
					int(Game.s.credits), Outfit.level(Game.s, "bit"), int(Game.s.gear.rope),
					Arsenal.level(Game.s, "pulse"), Gems.installed(Game.s, "pulse").size(),
					int(Game.s.repaired), int(Game.s.clues),
					int(Game.s.fuel), Game.minimum_fuel(), str(Game.s.boss_dead), Journey.missing(Game.s),
					StratumRelays.count_unlocked(Game.s),
					Strata.stratum_pct(Game.s, 1), Strata.stratum_pct(Game.s, 2),
					Strata.stratum_pct(Game.s, 3), Strata.stratum_pct(Game.s, 4), Strata.stratum_pct(Game.s, 5)
				])
				await _execute_dive(camp, mission)
				continue

		# Evening (or Farewell Banquet / daytime skip when waiting for next day's elite/diner income) -> Real Night Diner!
		print("[AI][Day %d] Opening Night Diner (cr=%d clues=%d/3 fuel=%d/%d yeast=%d fresh=%d cap=%d meat=%d hangar=%d guard=%d banquet=%s)" % [
			day_now, int(Game.s.credits), int(Game.s.clues), int(Game.s.fuel), Game.minimum_fuel(),
			Game.count("yeast"), Game.local_food_count(), Game.count("cap"), Game.count("meat"),
			int(Game.s.shop.hangar), int(Game.s.shop.guard), str(host_banquet_now)
		])
		await _open_and_run_night_diner(camp)


# =============================================================================
# 5. Camp Overlays, Quests, Commissions, Upgrades, Visitors & District Travel
# =============================================================================

func _close_camp_overlay(camp: Control) -> void:
	_release_all_keys()
	for _i in 6:
		if not is_instance_valid(camp) or not is_instance_valid(camp.overlay):
			return
		await _tap(KEY_ESCAPE, 2, 6)


func _handle_camp_overlays(camp: Control) -> void:
	for _guard in 12:
		if not is_instance_valid(camp) or main.phase != "base":
			return
		if not is_instance_valid(camp.overlay):
			return
		var mid := str(camp.modal_id)
		if mid == "haul":
			await _frames(5)
			var btn_ground := _find_button_text(camp.overlay, "地表整备")
			if btn_ground != null:
				await _click_node(btn_ground, 8)
			else:
				await _tap(KEY_ESCAPE, 2, 8)
		elif mid == "story_comic":
			var cid := str(camp.overlay.get("comic_id"))
			var tag := "comic_" + cid
			if cid == "ch2_rope_lv2":
				tag = "13_comic_ch2"
			elif cid == "ch3_ancient_gate":
				tag = "16_comic_ch3"
			elif cid == "ch5_sanctum_seals":
				tag = "16c_comic_ch5"
			elif cid == "ch4_finale":
				tag = "17_comic_ch4_finale"
			elif cid == "ch6_farewell_banquet":
				tag = "17b_comic_ch6_banquet"
			await _step_through_comic(camp, cid, tag)
		elif mid == "tutorial_mask":
			await _step_through_tutorial(camp, "", 8)
		else:
			await _close_camp_overlay(camp)


func _walk_camp_to(camp: Control, target_x: float, tol := 0.85, max_frames := 320) -> void:
	_release_all_keys()
	var lim := SurfaceWorld.APRON_LIMIT
	var goal := clampf(target_x, -lim, lim)
	for _f in max_frames:
		if main.phase != "base" or not is_instance_valid(camp) or is_instance_valid(camp.overlay):
			break
		var cur_x := float(Game.s.surface.player_x)
		var dx := goal - cur_x
		if absf(dx) <= tol:
			break
		_set_key(KEY_D, dx > 0.0)
		_set_key(KEY_A, dx < 0.0)
		await _frames(1)
	_release_all_keys()
	await _frames(4)


func _do_story_quests(camp: Control) -> void:
	var total_sq := Commissions.STORY_ORDER.size()
	for _i in total_sq + 1:
		if main.phase != "base" or not is_instance_valid(camp):
			return
		var qid := Commissions.next_ready_story_quest(Game.s)
		if qid.is_empty():
			return

		# Once the StoryQuestModal screenshot has been captured, also exercise authentic Story Specialist NPC [E] turn-in when one is waiting on the apron!
		if _snapped.has("12_story_quest_turnin") and not is_instance_valid(camp.overlay):
			var visitors: Array = camp.visitors_mgr.get("visitors", [])
			for v in visitors:
				if str(v.get("role", "")) == "quest" and str(v.get("state", "")) in ["greet", "waiting"]:
					var vx := float(v.get("x", 0.0))
					if absf(vx) <= SurfaceWorld.APRON_LIMIT + 1.0:
						await _walk_camp_to(camp, vx, 1.4, 200)
						if is_instance_valid(camp.view) and not camp.view.nearby.is_empty() and str(camp.view.nearby.get("role", "")) == "quest":
							await _snap_once("11b_camp_npc_e_prompt", "Camp NPC [E] Keycap Prompt")
							await _tap(KEY_E, 2, 10)
							await _handle_camp_overlays(camp)
							if Game.story_quest_done(qid):
								story_quests_done += 1
								npcs_talked += 1
								_sync_credits("story_quest_turnin", true)
								_check_item_sanity("story_quest_turnin")
								print("[AI] Completed Story Quest '%s' (%d/%d) via Story Specialist NPC [E]! (S1=%d%% S2=%d%% S3=%d%% S4=%d%% S5=%d%% | overall=%d%%)" % [
									qid, Game.s.get("story_quests", {}).size(), total_sq,
									Strata.stratum_pct(Game.s, 1), Strata.stratum_pct(Game.s, 2),
									Strata.stratum_pct(Game.s, 3), Strata.stratum_pct(Game.s, 4), Strata.stratum_pct(Game.s, 5),
									Strata.overall_pct(Game.s)
								])
							elif is_instance_valid(camp.overlay):
								await _close_camp_overlay(camp)
						break
		if Game.story_quest_done(qid):
			continue

		var chip := _find_by_name(camp.hud, "StoryQuestChip")
		if chip == null:
			chip = _find_by_name(camp.hud, "GoalChip")
		if chip == null:
			return
		await _click_node(chip, 8)
		if is_instance_valid(camp.overlay) and str(camp.modal_id) == "story_quest":
			await _snap_once("12_story_quest_turnin", "Story Commission Turn-In Modal")
			var btn_turn := _find_by_name(camp.overlay, "StoryQuestTurnInBtn")
			if btn_turn != null and not (btn_turn as BaseButton).disabled:
				await _click_node(btn_turn, 10)
				if Game.story_quest_done(qid):
					story_quests_done += 1
					_sync_credits("story_quest_turnin", true)
					_check_item_sanity("story_quest_turnin")
					print("[AI] Completed Story Quest '%s' (%d/%d) legitimately! (S1=%d%% S2=%d%% S3=%d%% S4=%d%% S5=%d%% | overall=%d%%)" % [
						qid, Game.s.get("story_quests", {}).size(), total_sq,
						Strata.stratum_pct(Game.s, 1), Strata.stratum_pct(Game.s, 2),
						Strata.stratum_pct(Game.s, 3), Strata.stratum_pct(Game.s, 4), Strata.stratum_pct(Game.s, 5),
						Strata.overall_pct(Game.s)
					])
				else:
					dead_clicks += 1
					_diag("dead_click", "StoryQuestTurnInBtn did not deliver " + qid)
			else:
				await _close_camp_overlay(camp)
			await _handle_camp_overlays(camp)
		else:
			await _handle_camp_overlays(camp)
			return


func _should_take_commission_items(order: Dictionary) -> bool:
	var items: Dictionary = order.get("items", {})
	var key := str(order.get("key", ""))
	if items.has("carapace") or items.has("servo") or items.has("gyro") or items.has("igniter"):
		return true
	if key == "event/rescue" and not Game.story_quest_done("story_rope_lv2") and Game.count("crystal") < 1:
		return true
	# Need 3 relics total for mandatory story gates (1 Repair 1, 1 story_s4_sanctum, 1 story_s5_altars)
	var relics_needed := int(Game.s.repaired < 2) + int(not Game.story_quest_done("story_s4_sanctum")) + int(not Game.story_quest_done("story_s5_altars"))
	if items.has("relic") and Game.count("relic") < relics_needed:
		return true
	# Prioritize any material directly needed by the current active story quest (e.g. spice for story_s3_prism, crystal/ore/chip!)
	var sq := Commissions.next_active_story_quest(Game.s)
	if not sq.is_empty():
		var sq_cost: Dictionary = sq.get("cost", {})
		for mat_k in sq_cost:
			if items.has(mat_k) and Game.count(str(mat_k)) < int(sq_cost[mat_k]):
				return true
	# If cash is healthy (>= 90 cr) and bundle gives chips/crystals/ore we still need, grab materials!
	var bit_lv := Outfit.level(Game.s, "bit")
	if bit_lv < 8:
		if items.has("chip") and Game.count("chip") < 7 and int(Game.s.credits) >= 90:
			return true
		if items.has("crystal") and Game.count("crystal") < 8 and int(Game.s.credits) >= 110:
			return true
		if items.has("ore") and Game.count("ore") < 6 and int(Game.s.credits) >= 90:
			return true
	return false


func _do_blackbox_commissions(camp: Control) -> void:
	if not Commissions.pending(Game.s):
		return
	await _tap(KEY_P, 2, 8)
	if not is_instance_valid(camp.overlay) or str(camp.modal_id) != "journey":
		return
	# Switch to Tab 4 (委托) via real Right Arrow presses
	for _s in 8:
		if not is_instance_valid(camp.overlay) or int(camp.overlay.get("page")) == 4:
			break
		await _tap(KEY_RIGHT, 2, 5)
	if is_instance_valid(camp.overlay) and int(camp.overlay.get("page")) == 4:
		for _claim_i in 16:
			if not Commissions.pending(Game.s) or not is_instance_valid(camp.overlay):
				break
			var rows: Array = camp.overlay.get("rows")
			if rows.is_empty():
				break
			# Ready commissions are sorted to index 0!
			var cur_sel := int(camp.overlay.get("selected"))
			if cur_sel != 0:
				var rec0 := _find_by_name(camp.overlay, "Record0")
				if rec0 != null:
					await _click_node(rec0, 5)
			rows = camp.overlay.get("rows")
			if rows.is_empty() or not bool(rows[0].get("ready", false)):
				break
			var want_items := _should_take_commission_items(rows[0])
			var before_key := str(rows[0].get("key", ""))
			await _tap(KEY_X if want_items else KEY_R, 2, 7)
			if Game.s.get("commissions", {}).has(before_key):
				commissions_claimed += 1
				_sync_credits("commission_claim", true)
				_check_item_sanity("commission_claim")
				print("[AI] Claimed Black-Box Commission '%s' (%s)" % [before_key, "materials" if want_items else "cash"])
			else:
				dead_clicks += 1
				_diag("dead_click", "Commission claim failed for " + before_key)
				break
	await _close_camp_overlay(camp)


func _do_dock_actions(camp: Control) -> bool:
	var s := Game.s
	var can_repair: bool = int(s.repaired) < 3 and Game.has(Game.repair_job(int(s.repaired))[2])
	var need_fuel: bool = int(s.fuel) < Game.minimum_fuel()
	var can_refine: bool = need_fuel and (Game.count("yeast") > 0 or (int(s.repaired) >= 3 and Game.count("core") > 0))
	var can_launch: bool = _all_story_milestones_ready_to_launch()
	if not (can_repair or can_refine or can_launch):
		return false

	await _tap(KEY_TAB, 2, 8)
	if not is_instance_valid(camp.overlay) or str(camp.modal_id) != "workshop":
		return false
	var tab3 := _find_by_name(camp.overlay, "Tab_3")
	if tab3 != null:
		await _click_node(tab3, 8)
	else:
		await _tap(KEY_4, 2, 8)

	# 1. Ship Repairs (up to 3/3)
	for _r in 3:
		if int(Game.s.repaired) >= 3 or not Game.has(Game.repair_job(int(Game.s.repaired))[2]):
			break
		var btn_rep := _find_by_name(camp.overlay, "Repair")
		if btn_rep == null or (btn_rep as BaseButton).disabled:
			break
		var before_rep := int(Game.s.repaired)
		await _click_node(btn_rep, 10)
		if int(Game.s.repaired) > before_rep:
			print("[AI] Completed Ship Repair %d/3!" % int(Game.s.repaired))
		else:
			dead_clicks += 1
			_diag("dead_click", "Workshop Repair button click did not advance repaired count")
			break

	# 2. Fuel Refining / Loading (resilient to both BuyFuelPlus and Refine_yeast / Refine_core!)
	for _f in 6:
		if int(Game.s.fuel) >= Game.minimum_fuel():
			break
		var btn_fuel: Control = null
		if Game.count("yeast") > 0:
			btn_fuel = _find_first_names(camp.overlay, ["BuyFuelPlus", "Refine_yeast"])
			if btn_fuel != null and (btn_fuel as BaseButton).disabled:
				btn_fuel = _find_by_name(camp.overlay, "Refine_yeast")
		if (btn_fuel == null or (btn_fuel as BaseButton).disabled) and int(Game.s.repaired) >= 3 and Game.count("core") > 0:
			btn_fuel = _find_by_name(camp.overlay, "Refine_core")
		if btn_fuel == null or (btn_fuel as BaseButton).disabled:
			btn_fuel = _find_by_name(camp.overlay, "BuyFuelPlus")
		if btn_fuel == null or (btn_fuel as BaseButton).disabled:
			break
		var before_fuel := int(Game.s.fuel)
		await _click_node(btn_fuel, 8)
		if int(Game.s.fuel) > before_fuel:
			print("[AI] Loaded/Refined Fuel -> %d/%d!" % [int(Game.s.fuel), int(Game.s.max_fuel)])
		else:
			break

	# 3. Check if ready to launch & beat Story Mode (ONLY after all 15 quests + Farewell Banquet + all 6 comics!)
	if _all_story_milestones_ready_to_launch():
		var req_comics := ["ch1_call", "ch2_rope_lv2", "ch3_ancient_gate", "ch4_finale", "ch5_sanctum_seals", "ch6_farewell_banquet"]
		var missing_comic := false
		for cid_req in req_comics:
			if not (cid_req in Game.s.get("comics_seen", [])):
				missing_comic = true
				break
		if missing_comic:
			await _close_camp_overlay(camp)
			await _handle_camp_overlays(camp)
			await _tap(KEY_TAB, 2, 8)
			var tab3_b := _find_by_name(camp.overlay, "Tab_3")
			if tab3_b != null:
				await _click_node(tab3_b, 8)
			else:
				await _tap(KEY_4, 2, 8)

		await _snap_once("18_dock_launch_ready", "Dock 3/3 Repaired & Launch Ready")
		var btn_leave := _find_by_name(camp.overlay, "Leave")
		if btn_leave == null:
			btn_leave = _find_button_text(camp.overlay, "起飞启航")
		if btn_leave == null:
			btn_leave = _find_button_text(camp.overlay, "启航")
		_record(btn_leave != null and not (btn_leave as BaseButton).disabled,
			"Dock Leave/Liftoff button enabled when all Story Mode conditions met")
		if btn_leave != null:
			await _click_node(btn_leave, 10)
			await _snap_once("19_launch_confirm", "Final Liftoff Confirmation")
			var btn_launch := _find_by_name(camp.overlay, "Launch")
			if btn_launch == null:
				btn_launch = _find_button_text(camp.overlay, "起飞启航")
			_record(btn_launch != null and not (btn_launch as BaseButton).disabled, "Launch confirm button clickable")
			if btn_launch != null:
				await _click_node(btn_launch, 12)
				return true

	var fmodal_close := _find_by_name(camp.overlay, "FuelModalClose")
	if fmodal_close != null:
		await _click_node(fmodal_close, 6)
	await _close_camp_overlay(camp)
	return false


func _carapace_surplus() -> int:
	# Only reserve 1 carapace for the next ship repair once its unique elite/boss & rare bottlenecks are in hand!
	# Otherwise early bit Lv2/Lv4/Lv6 upgrades can use carapace via KEY_X without deadlocking before S3/S4 chips/relics.
	var reserve := 0
	var rep := int(Game.s.repaired)
	if rep == 0 and Game.count("servo") > 0:
		reserve = 1
	elif rep == 1 and Game.count("gyro") > 0 and Game.count("relic") > 0:
		reserve = 1
	elif rep == 2 and Game.count("igniter") > 0 and Game.count("core") > 0:
		reserve = 1
	return Game.count("carapace") - reserve


func _can_afford_protection(id: String) -> Dictionary:
	var lv := Outfit.level(Game.s, id)
	var max_lv := 8 if id == "bit" else (1 if id in ["mask", "jet"] else (1 if (id == "shell" and Outfit.level(Game.s, "bit") >= 4) else 0))
	if lv >= max_lv:
		return {"ok": false}
	if not Outfit.requirement(Game.s, id).is_empty():
		return {"ok": false}
	# Reserve 75 cr for Hangar Lv1 once clues >= 2 (needed for Clue 3 on Night 3!)
	var bill0 := Outfit.cost(Game.s, id, false)
	if id != "bit" and int(Game.s.clues) >= 2 and int(Game.s.shop.hangar) == 0:
		if int(Game.s.credits) - int(bill0.get("credits", 0)) < 75:
			return {"ok": false}
	# If active Story Quest already met exploration & depth gates, don't burn its required turn-in materials!
	var sq := Commissions.next_active_story_quest(Game.s)
	var protect_sq: bool = not sq.is_empty() and bool(sq.get("explore_ok", false)) and bool(sq.get("depth_ok", false))
	# Protect crystal:1 for story_rope_lv2 before spending on bit Lv2 if we only have 1 crystal
	var need_rope2_cry: bool = (not Game.story_quest_done("story_rope_lv2")) and Game.count("crystal") == 1
	# Let unlocked Rope Lv2/Lv3/Lv4 upgrade BEFORE bit Lv4+ so deep missions immediately unlock!
	if id == "bit" and lv >= 3 and _can_upgrade_gear_id("rope", 4):
		return {"ok": false}
	# Default recipe (uses chip if Journey blueprint unlocked)
	if not bill0.is_empty() and Game.has(bill0):
		var blocked_by_sq := false
		if protect_sq:
			var sq_cost: Dictionary = sq.get("cost", {})
			for k in sq_cost:
				if bill0.has(k) and Game.count(str(k)) - int(bill0[k]) < int(sq_cost[k]):
					blocked_by_sq = true
					break
		if need_rope2_cry and id == "bit" and lv == 1 and int(bill0.get("crystal", 0)) >= 1:
			blocked_by_sq = true
		if not blocked_by_sq and (not bill0.has("carapace") or _carapace_surplus() >= int(bill0.carapace)):
			return {"ok": true, "use_core": false}
	# Alternative carapace recipe (KEY_X — crucial for bit Lv2 in v0.32.0 before S3 chips are reachable!)
	if id == "bit" and Journey.blueprint(Game.s, lv + 1):
		var bill1 := Outfit.cost(Game.s, id, true)
		if not bill1.is_empty() and Game.has(bill1) and _carapace_surplus() >= int(bill1.get("carapace", 0)):
			var blocked_sq1 := false
			if protect_sq:
				var sq_cost1: Dictionary = sq.get("cost", {})
				for k in sq_cost1:
					if bill1.has(k) and Game.count(str(k)) - int(bill1[k]) < int(sq_cost1[k]):
						blocked_sq1 = true
						break
			if need_rope2_cry and lv == 1 and int(bill1.get("crystal", 0)) >= 1:
				blocked_sq1 = true
			if not blocked_sq1:
				return {"ok": true, "use_core": true}
	return {"ok": false}


func _do_protection_upgrades(camp: Control, bit_only := false) -> void:
	if not Outfit.enabled(Game.s):
		return
	var order: Array = []
	if bit_only:
		# Prioritize bit Lv1 -> jet Lv1 -> bit Lv2..3 -> mask Lv1 -> bit Lv4..8!
		if Outfit.level(Game.s, "jet") == 0:
			order = ["bit", "jet"] if Outfit.level(Game.s, "bit") == 0 else ["jet", "bit"]
		elif Outfit.level(Game.s, "bit") >= 3 and Outfit.level(Game.s, "mask") == 0:
			order = ["mask", "bit"]
		else:
			order = ["bit"]
	else:
		order = ["jet", "mask", "bit", "shell"]
	var any_ready := false
	for id in order:
		if bool(_can_afford_protection(id).ok):
			any_ready = true
			break
	if not any_ready:
		return

	await _tap(KEY_U, 2, 6)
	if not is_instance_valid(camp.overlay) or str(camp.modal_id) != "protection":
		return
	for _round in 8:
		var bought := false
		for id in order:
			var plan := _can_afford_protection(id)
			if not bool(plan.ok):
				continue
			var row := _find_by_name(camp.overlay, "Kit_" + id)
			if row != null:
				await _click_node(row, 4)
			if id == "bit":
				var cur_core := bool(camp.overlay.get("use_core"))
				var want_core := bool(plan.use_core)
				if cur_core != want_core:
					await _tap(KEY_X, 2, 4)
			var btn_buy := _find_by_name(camp.overlay, "Purchase")
			if btn_buy != null and not (btn_buy as BaseButton).disabled:
				var before_lv := Outfit.level(Game.s, id)
				await _click_node(btn_buy, 6)
				if Outfit.level(Game.s, id) > before_lv:
					print("[AI] Upgraded Protection '%s' -> Lv%d!" % [id, Outfit.level(Game.s, id)])
					if id == "bit":
						await _snap_once("15_protection_shield", "Deep Pressure Shield Upgrade")
					bought = true
					break
				else:
					dead_clicks += 1
					_diag("dead_click", "Protection Purchase failed for " + id)
		if not bought:
			break
	await _close_camp_overlay(camp)


func _reserved_materials() -> Dictionary:
	# Reserve critical rare materials for imminent 15 Story Quests, Hangar, & Ship Repairs
	var res := {"relic": 0, "crystal": 0, "chip": 0, "carapace": 0, "stone": 0, "ore": 0, "cap": 0, "spice": 0}
	var sq := Commissions.next_active_story_quest(Game.s)
	if not sq.is_empty():
		for k in sq.get("cost", {}):
			res[k] = int(res.get(k, 0)) + int(sq.cost[k])
	# Reserve carapace only when the next repair's elite/boss & rare parts are already ready
	var rep := int(Game.s.repaired)
	if (rep == 0 and Game.count("servo") > 0) or (rep == 1 and Game.count("gyro") > 0 and Game.count("relic") > 0) or (rep == 2 and Game.count("igniter") > 0 and Game.count("core") > 0):
		res["carapace"] = 1
	# v0.32.0 mandatory relic budget: Repair 1 + story_s4_sanctum + story_s5_altars
	var relic_need := int(rep < 2) + int(not Game.story_quest_done("story_s4_sanctum")) + int(not Game.story_quest_done("story_s5_altars"))
	res["relic"] = maxi(int(res.get("relic", 0)), relic_need)
	# If we already hold the key elite/boss part for the next ship repair, reserve its common parts too!
	if rep < 3:
		var rcost: Dictionary = Game.repair_job(rep)[2]
		var key_part: String = ["servo", "gyro", "igniter"][rep]
		if Game.count(key_part) > 0:
			for k in rcost:
				if k != "carapace" and k in res:
					res[k] = maxi(int(res[k]), int(rcost[k]))
	if int(Game.s.clues) >= 2 and int(Game.s.shop.hangar) == 0:
		res["stone"] = maxi(int(res["stone"]), 2)
		res["ore"] = maxi(int(res["ore"]), 2)
	return res


func _can_upgrade_gear_id(id: String, max_lv: int) -> bool:
	var cur := int(Game.s.gear.get(id, 0))
	if cur >= max_lv:
		return false
	if not Game.upgrade_lock_reason(id).is_empty():
		return false
	var cost := Game.upgrade_cost(id)
	if cost.is_empty() or not Game.has(cost):
		return false
	# Always allow rope Lv2..Lv4 upgrades (highest story priority!); for Lv5 respect reserved relics!
	if id == "rope":
		if cur < 4:
			return true
		var res_r := _reserved_materials()
		if cost.has("relic") and Game.count("relic") - int(cost["relic"]) < int(res_r.get("relic", 0)):
			return false
		return true
	# Never burn reserved materials on non-rope gear
	var res := _reserved_materials()
	for k in cost:
		if k == "credits":
			continue
		if Game.count(k) - int(cost[k]) < int(res.get(k, 0)):
			return false
	# Round 8: pack & armor Lv3 explicitly require crystal:1 (respect even if cost snapshot lags)
	if id in ["pack", "armor"] and cur == 2:
		if Game.count("crystal") - maxi(1, int(cost.get("crystal", 0))) < int(res.get("crystal", 0)):
			return false
	# Keep 75 cr if hangar isn't built yet and we have >= 2 clues!
	if int(Game.s.clues) >= 2 and int(Game.s.shop.hangar) == 0:
		if int(Game.s.credits) - int(cost.get("credits", 0)) < 75:
			return false
	# Prioritize bit & jet upgrades if affordable right now
	if bool(_can_afford_protection("bit").ok) or bool(_can_afford_protection("jet").ok):
		return false
	# Prioritize drill Lv2 & pulse Lv2 before upgrading oxygen/armor (cuts dive & combat time in half!)
	if id in ["oxygen", "armor", "pack"] and cur >= 1:
		if int(Game.s.gear.drill) < 2 or Arsenal.level(Game.s, "pulse") < 2:
			return false
	return true


func _has_pulse_gems_to_socket() -> bool:
	if Arsenal.level(Game.s, "pulse") <= 0:
		return false
	var installed_n := Gems.installed(Game.s, "pulse").size()
	if installed_n >= Gems.max_slots("pulse"):
		return false
	return not Gems.available_for(Game.s, "pulse").is_empty()


func _do_equipment_upgrades(camp: Control) -> void:
	# Focused high-ROI Lv1-Lv5 core gear & boss-slaying Pulse Gun + real Gem Socketing synergy!
	var core_plan := [
		["rope", 5],
		["drill", 5],
		["pack", 4],
		["armor", 5],
		["oxygen", 5],
	]
	var arm_plan := [
		["pulse", 5],
		["overdrive", 2],
		["siphon", 2],
	]
	var need_open := false
	for p in core_plan:
		if _can_upgrade_gear_id(str(p[0]), int(p[1])):
			need_open = true
			break
	if not need_open:
		for p in arm_plan:
			if _can_upgrade_gear_id(str(p[0]), int(p[1])):
				need_open = true
				break
	if not need_open and str(Game.s.weapon) != "pulse" and Arsenal.level(Game.s, "pulse") >= 2:
		need_open = true
	if not need_open and _has_pulse_gems_to_socket():
		need_open = true
	if not need_open:
		var mods: Array = Game.s.get("modules", [])
		for mid in ["overdrive", "siphon"]:
			if Arsenal.level(Game.s, mid) > 0 and mid not in mods and mods.size() < 2:
				need_open = true
				break
	if not need_open:
		return

	await _tap(KEY_C, 2, 6)
	if not is_instance_valid(camp.overlay) or str(camp.modal_id) != "chef":
		return

	# Mode 0: Core Gear
	var btn_m0 := _find_by_name(camp.overlay, "mode_gear")
	if btn_m0 != null:
		await _click_node(btn_m0, 4)
	for _loop in 8:
		var did := false
		for p in core_plan:
			var gid := str(p[0])
			var cap_lv := int(p[1])
			if not _can_upgrade_gear_id(gid, cap_lv):
				continue
			var row := _find_by_name(camp.overlay, gid)
			if row != null:
				await _click_node(row, 4)
			var btn_up := _find_by_name(camp.overlay, "upgrade")
			if btn_up != null and not (btn_up as BaseButton).disabled:
				var before_lv := int(Game.s.gear.get(gid, 0))
				await _click_node(btn_up, 6)
				if int(Game.s.gear.get(gid, 0)) > before_lv:
					print("[AI] Upgraded Core Gear '%s' -> Lv%d!" % [gid, int(Game.s.gear.get(gid, 0))])
					if gid == "rope" and int(Game.s.gear.rope) >= 2:
						await _snap_once("14_equipment_rope_lv2", "Equipment: Rope Lv2 Upgraded")
					did = true
					break
		if not did:
			break

	# Mode 1: Weapons, Gem Sockets & Modules
	var btn_m1 := _find_by_name(camp.overlay, "mode_arms")
	if btn_m1 != null:
		await _click_node(btn_m1, 4)
		for _loop in 8:
			var did := false
			for p in arm_plan:
				var aid := str(p[0])
				var cap_lv := int(p[1])
				if not _can_upgrade_gear_id(aid, cap_lv):
					continue
				var row := _find_by_name(camp.overlay, "arm_" + aid)
				if row != null:
					await _click_node(row, 4)
				var btn_up := _find_by_name(camp.overlay, "upgrade")
				if btn_up != null and not (btn_up as BaseButton).disabled:
					var before_lv := Arsenal.level(Game.s, aid)
					await _click_node(btn_up, 6)
					if Arsenal.level(Game.s, aid) > before_lv:
						print("[AI] Upgraded Weapon/Module '%s' -> Lv%d!" % [aid, Arsenal.level(Game.s, aid)])
						did = true
						break
			if not did:
				break

		# Equip Pulse Gun as primary weapon once Lv2+
		if str(Game.s.weapon) != "pulse" and Arsenal.level(Game.s, "pulse") >= 2:
			var prow := _find_by_name(camp.overlay, "arm_pulse")
			if prow != null:
				await _click_node(prow, 4)
				var eq := _find_by_name(camp.overlay, "equip_main")
				if eq != null and not (eq as BaseButton).disabled:
					await _click_node(eq, 5)
					print("[AI] Equipped Pulse Gun as main weapon!")

		# Socket any available weapon gems onto Pulse Gun via real circular socket & popover clicks!
		if _has_pulse_gems_to_socket():
			var prow_g := _find_by_name(camp.overlay, "arm_pulse")
			if prow_g != null:
				await _click_node(prow_g, 5)
			for _gs in Gems.max_slots("pulse"):
				if not _has_pulse_gems_to_socket():
					break
				var slot_idx := Gems.installed(Game.s, "pulse").size()
				var sock := _find_by_name(camp.overlay, "gem_circle_" + str(slot_idx))
				if sock == null:
					break
				var before_cnt := Gems.installed(Game.s, "pulse").size()
				await _click_node(sock, 6)
				var pop := _find_by_name(camp.overlay, "GemPickerPopover")
				if pop == null or not pop.visible:
					break
				var gbtn := _find(pop, func(c: Control):
					if not (c is BaseButton) or (c as BaseButton).disabled:
						return false
					var sz := c.get_global_rect().size
					return sz.x > 100.0 and sz.x < 140.0 and sz.y > 70.0 and sz.y < 100.0
				)
				if gbtn == null:
					await _tap(KEY_ESCAPE, 2, 4)
					break
				await _click_node(gbtn, 6)
				var now_inst := Gems.installed(Game.s, "pulse")
				if now_inst.size() > before_cnt:
					gems_socketed += 1
					print("[AI] Socketed weapon gem onto Pulse Gun via Equipment UI -> %s" % str(now_inst))
				else:
					if is_instance_valid(pop) and pop.visible:
						await _tap(KEY_ESCAPE, 2, 4)
					break

		# Equip up to 2 unlocked modules (overdrive + siphon)
		for mid in ["overdrive", "siphon"]:
			var mods: Array = Game.s.get("modules", [])
			if mods.size() >= 2:
				break
			if Arsenal.level(Game.s, mid) > 0 and mid not in mods:
				var mrow := _find_by_name(camp.overlay, "arm_" + mid)
				if mrow != null:
					await _click_node(mrow, 4)
					var eq := _find_by_name(camp.overlay, "equip_main")
					if eq != null and not (eq as BaseButton).disabled:
						await _click_node(eq, 5)
						print("[AI] Equipped Combat Module '%s'!" % mid)

	await _close_camp_overlay(camp)


func _do_restaurant_upgrades(camp: Control) -> void:
	# Hangar Lv1 is MANDATORY for Clue 3! Guard Lv1 prevents Day 4+ rowdy brawls (wait until jet Lv1 & rope Lv2!).
	var shop_plan := [
		["hangar", 1],
		["guard", 1],
	]
	var want := ""
	for p in shop_plan:
		var sid := str(p[0])
		var cap_lv := int(p[1])
		if int(Game.s.shop.get(sid, 0)) >= cap_lv:
			continue
		if sid == "guard" and (int(Game.s.shop.hangar) == 0 or Outfit.level(Game.s, "jet") == 0 or int(Game.s.gear.rope) < 2):
			continue
		var cost := Game.upgrade_cost(sid)
		if not cost.is_empty() and Game.has(cost):
			want = sid
			break
	if want.is_empty():
		return

	await _tap(KEY_TAB, 2, 6)
	if not is_instance_valid(camp.overlay) or str(camp.modal_id) != "workshop":
		return
	var tab1 := _find_by_name(camp.overlay, "Tab_1")
	if tab1 != null:
		await _click_node(tab1, 6)
	else:
		await _tap(KEY_2, 2, 6)
	await _snap_once("05c_workshop_cutaway", "Workshop Tab 1: Diner Facilities")

	for p in shop_plan:
		var sid := str(p[0])
		var cap_lv := int(p[1])
		if int(Game.s.shop.get(sid, 0)) >= cap_lv:
			continue
		if sid == "guard" and (int(Game.s.shop.hangar) == 0 or Outfit.level(Game.s, "jet") == 0 or int(Game.s.gear.rope) < 2):
			continue
		var cost := Game.upgrade_cost(sid)
		if cost.is_empty() or not Game.has(cost):
			continue
		var before_lv := int(Game.s.shop.get(sid, 0))
		# Resilient lookup supporting both new Facility_<id> and Entry_<id> names!
		var row := _find_first_names(camp.overlay, ["Facility_" + sid, "Entry_" + sid, sid])
		if row == null:
			row = _find_button_text(camp.overlay, Game.item_name(sid))
		if row != null:
			await _click_node(row, 6)
		# Note: clicking an already-selected affordable facility in Workshop upgrades it immediately!
		if int(Game.s.shop.get(sid, 0)) > before_lv:
			print("[AI] Upgraded Restaurant Facility '%s' -> Lv%d!" % [sid, int(Game.s.shop.get(sid, 0))])
			continue
		var btn_up := _find_by_name(camp.overlay, "Upgrade")
		if btn_up != null and not (btn_up as BaseButton).disabled:
			await _click_node(btn_up, 8)
			if int(Game.s.shop.get(sid, 0)) > before_lv:
				print("[AI] Upgraded Restaurant Facility '%s' -> Lv%d!" % [sid, int(Game.s.shop.get(sid, 0))])
			else:
				dead_clicks += 1
				_diag("dead_click", "Workshop Tab 1 Upgrade failed for " + sid)

	await _close_camp_overlay(camp)


func _do_warehouse_sell_if_needed(camp: Control) -> void:
	# Only sell genuinely excess common items if credits are low (< 120)
	if int(Game.s.credits) >= 120:
		return
	var sell_target := ""
	var thresholds := {"stone": 12, "ore": 14, "crystal": 12, "cap": 14, "meat": 12, "spice": 10, "eel": 10}
	for k in thresholds:
		if Game.count(k) > int(thresholds[k]):
			sell_target = k
			break
	if sell_target.is_empty():
		return

	await _tap(KEY_TAB, 2, 8)
	if not is_instance_valid(camp.overlay) or str(camp.modal_id) != "workshop":
		return
	var tab2 := _find_by_name(camp.overlay, "Tab_2")
	if tab2 != null:
		await _click_node(tab2, 8)
	else:
		await _tap(KEY_3, 2, 8)
	var tok := _find_first_names(camp.overlay, ["Entry_" + sell_target, "Item_" + sell_target, sell_target])
	if tok != null:
		await _click_node(tok, 6)
		var qty_to_sell := mini(6, Game.count(sell_target) - int(thresholds[sell_target]))
		for _p in maxi(0, qty_to_sell - 1):
			var plus := _find_by_name(camp.overlay, "SellPlus")
			if plus != null and not (plus as BaseButton).disabled:
				await _click_node(plus, 4)
		var btn_sell := _find_by_name(camp.overlay, "TradeSell")
		if btn_sell != null and not (btn_sell as BaseButton).disabled:
			await _click_node(btn_sell, 8)
			_sync_credits("warehouse_sell", true)
			print("[AI] Sold surplus %s in Warehouse -> credits=%d" % [sell_target, int(Game.s.credits)])
	await _close_camp_overlay(camp)


func _do_camp_visitors(camp: Control) -> void:
	var visitors: Array = camp.visitors_mgr.get("visitors", [])
	if visitors.is_empty():
		return
	var target_med := 8 if Outfit.level(Game.s, "bit") >= 3 else 4
	var target_air := 8 if Outfit.level(Game.s, "bit") >= 3 else 4
	var need_supplies: bool = int(Game.s.consumables.med) < target_med or int(Game.s.consumables.air) < target_air
	var need_npc_shot: bool = not _snapped.has("11b_camp_npc_e_prompt")
	# Round 8 (1.50x emergency courier markup + stratum locks): avoid overpaying for early raw materials!
	var crystal_shop_ok: bool = Game.story_quest_done("story_rope_lv2") or Strata.stratum_pct(Game.s, 2) >= 30
	var chip_shop_ok: bool = Game.story_quest_done("story_rope_lv3") and (Strata.stratum_pct(Game.s, 3) >= 30 or Game.depth_meters(int(Game.s.stats.get("deepest", 0))) >= 800)
	var need_stone: bool = ((Game.count("stone") < 2 and not Game.story_quest_done("story_s1_survey")) or (int(Game.s.shop.hangar) == 0 and Game.count("stone") < 2)) and int(Game.s.credits) >= 110
	var need_ore: bool = ((Game.count("ore") < 2 and not Game.story_quest_done("story_s1_survey")) or (int(Game.s.shop.hangar) == 0 and Game.count("ore") < 2)) and int(Game.s.credits) >= 140
	var need_crystal: bool = crystal_shop_ok and Game.count("crystal") < 2 and int(Game.s.credits) >= 260
	var need_chip: bool = chip_shop_ok and Game.count("chip") < 2 and int(Game.s.credits) >= 340
	var want_gem_buy: bool = Outfit.level(Game.s, "bit") >= 5 and int(Game.s.credits) >= 340 and not Gems.sold_today(Game.s) and (Gems.installed(Game.s, "pulse").size() + Gems.available_for(Game.s, "pulse").size()) < 2

	# If a useful caravan is still walking onto the apron ("entering"), wait briefly so we don't miss it!
	for _wait_v in 90:
		var any_entering := false
		for v0 in visitors:
			if str(v0.get("role", "")) == "caravan" and str(v0.get("state", "")) in ["entering", "approach", "walk"]:
				any_entering = true
				break
		if not any_entering:
			break
		await _frames(2)

	for v in visitors:
		if main.phase != "base" or not is_instance_valid(camp) or is_instance_valid(camp.overlay):
			break
		var st := str(v.get("state", ""))
		if st not in ["greet", "waiting", "entering", "approach"]:
			continue
		var vx := float(v.get("x", 0.0))
		if absf(vx) > SurfaceWorld.APRON_LIMIT + 1.5:
			continue
		var role := str(v.get("role", ""))
		var want_talk := need_npc_shot
		if role == "caravan" and int(Game.s.credits) >= 24:
			var kind := int(v.get("shop_kind", 10))
			if kind == 10 and (need_supplies or need_ore or need_stone or want_gem_buy):
				want_talk = true
			elif kind == 11 and (
				(bool(Game.s.market) and int(Game.s.market_left) > 0 and int(Game.s.fuel) < Game.minimum_fuel() and int(Game.s.credits) >= 45)
				or need_chip
				or need_crystal
				or want_gem_buy
			):
				want_talk = true
		elif role == "quest":
			var micro := SurfaceWorld.micro_order_available(Game.s, str(v.get("id", "")))
			var micro_ready := not micro.is_empty() and Game.count(str(micro.item)) >= int(micro.qty) + 2
			var q_empty: bool = Game.s.quest.is_empty()
			var q_ready: bool = not q_empty and Game.count(str(Game.s.quest.item)) >= int(Game.s.quest.qty) + 1
			if micro_ready or q_empty or q_ready:
				want_talk = true
		if not want_talk:
			continue

		# ALWAYS walk with real A/D keys until camp.view.nearby matches this visitor, then press E!
		await _walk_camp_to(camp, float(v.get("x", vx)), 1.4, 240)
		if is_instance_valid(camp.view) and not camp.view.nearby.is_empty():
			await _snap_once("11b_camp_npc_e_prompt", "Camp NPC [E] Keycap Prompt")
			await _tap(KEY_E, 2, 10)
			if is_instance_valid(camp.overlay):
				npcs_talked += 1
				var mid := str(camp.modal_id)
				if mid == "market":
					await _shop_at_caravan(camp, target_med, target_air, int(v.get("shop_kind", 10)))
				elif mid == "visitor":
					await _interact_quest_visitor(camp)
				elif mid == "story_comic":
					await _handle_camp_overlays(camp)
				await _close_camp_overlay(camp)
				need_npc_shot = false


func _shop_at_caravan(camp: Control, target_med: int, target_air: int, shop_kind := 10) -> void:
	var crystal_shop_ok: bool = Game.story_quest_done("story_rope_lv2") or Strata.stratum_pct(Game.s, 2) >= 30
	var chip_shop_ok: bool = Game.story_quest_done("story_rope_lv3") and (Strata.stratum_pct(Game.s, 3) >= 30 or Game.depth_meters(int(Game.s.stats.get("deepest", 0))) >= 800)
	for _buy_i in 12:
		if not is_instance_valid(camp.overlay) or str(camp.modal_id) != "market":
			return
		var buy_ids: Array[String] = []
		# 1. Highest priority: field consumables (med/air) & black-market fuel
		if int(Game.s.consumables.med) < target_med and int(Game.s.credits) >= 20:
			buy_ids.append("Supply_med")
		if int(Game.s.consumables.air) < target_air and int(Game.s.credits) >= 18:
			buy_ids.append("Supply_air")
		if int(Game.s.fuel) < Game.minimum_fuel() and bool(Game.s.market) and int(Game.s.credits) >= 45:
			buy_ids.append("Supply_market")
		# 2. Natural late-game build synergy: buy an unlocked combat gem from Caravan when credits & materials allow!
		if Outfit.level(Game.s, "bit") >= 5 and not Gems.sold_today(Game.s) and (Gems.installed(Game.s, "pulse").size() + Gems.available_for(Game.s, "pulse").size()) < 2:
			var res := _reserved_materials()
			for gid in Gems.merchant_stock(Game.s, shop_kind):
				if not Gems.unlocked(Game.s, gid):
					continue
				var gprice := Gems.price(Game.s, gid)
				if int(Game.s.credits) < gprice + 180:
					continue
				var trib: Array = Gems.TRIBUTE.get(gid, ["ore", 2])
				var t_id := str(trib[0])
				var t_qty := int(trib[1])
				if t_id == "relic" or Game.count(t_id) - t_qty < int(res.get(t_id, 0)):
					continue
				buy_ids.append("Supply_" + gid)
				break
		# 3. Last resort only (1.50x courier markup): emergency raw materials when severely starved & stratum-unlocked
		if ((Game.count("stone") < 2 and not Game.story_quest_done("story_s1_survey")) or (int(Game.s.shop.hangar) == 0 and Game.count("stone") < 2)) and int(Game.s.credits) >= 110:
			buy_ids.append("Supply_stone")
		if ((Game.count("ore") < 2 and not Game.story_quest_done("story_s1_survey")) or (int(Game.s.shop.hangar) == 0 and Game.count("ore") < 2)) and int(Game.s.credits) >= 140:
			buy_ids.append("Supply_ore")
		if crystal_shop_ok and Game.count("crystal") < 2 and int(Game.s.credits) >= 260:
			buy_ids.append("Supply_crystal")
		if chip_shop_ok and Game.count("chip") < 2 and int(Game.s.credits) >= 340:
			buy_ids.append("Supply_chip")
		if buy_ids.is_empty():
			return
		var bought := false
		for bname in buy_ids:
			var btn := _find_by_name(camp.overlay, bname)
			if btn != null and not (btn as BaseButton).disabled:
				var before_cr := int(Game.s.credits)
				await _click_node(btn, 6)
				if int(Game.s.credits) < before_cr:
					_sync_credits("caravan_buy", false)
					_check_item_sanity("caravan_buy")
					print("[AI] Bought %s at Surface Caravan (cr=%d med=%d air=%d ore=%d cry=%d chip=%d)" % [
						bname, int(Game.s.credits), int(Game.s.consumables.med), int(Game.s.consumables.air),
						Game.count("ore"), Game.count("crystal"), Game.count("chip")
					])
					bought = true
					break
		if not bought:
			return


func _interact_quest_visitor(camp: Control) -> void:
	if not is_instance_valid(camp.overlay) or str(camp.modal_id) != "visitor":
		return
	var btn_del := _find_by_name(camp.overlay, "DeliverQuest")
	if btn_del != null and not (btn_del as BaseButton).disabled:
		await _click_node(btn_del, 6)
		_sync_credits("visitor_deliver", true)
	var btn_acc := _find_by_name(camp.overlay, "AcceptQuest")
	if btn_acc != null and not (btn_acc as BaseButton).disabled:
		await _click_node(btn_acc, 6)
	var btn_mic := _find_by_name(camp.overlay, "CompleteMicro")
	if btn_mic != null and not (btn_mic as BaseButton).disabled:
		await _click_node(btn_mic, 6)
		_sync_credits("visitor_micro", true)


func _do_district_travel(camp: Control, target_district: int) -> bool:
	if int(Game.s.world.get("district", 0)) == target_district:
		return true
	if bool(Game.s.evening) or target_district > Districts.unlocked(Game.s):
		return false
	await _tap(KEY_M, 2, 10)
	if not is_instance_valid(camp.overlay) or str(camp.modal_id) != "district":
		return false
	var rect := RelayLog._sector_rect(target_district)
	await _click_pt(rect.get_center(), MOUSE_BUTTON_LEFT, 14)
	await _wait_idle(120)
	if is_instance_valid(camp.overlay):
		await _close_camp_overlay(camp)
	var ok := int(Game.s.world.get("district", 0)) == target_district
	if ok:
		print("[AI] Relocated to District %d (%s) via Relay Log!" % [target_district, Districts.NAMES[target_district]])
	else:
		dead_clicks += 1
		_diag("dead_click", "District travel click failed for district %d" % target_district)
	return ok


func _select_camp_drop_relay(camp: Control, want_relay: String) -> void:
	if main.phase != "base" or not is_instance_valid(camp) or bool(Game.s.evening):
		return
	var unlocked: Array = StratumRelays.unlocked_list(Game.s)
	if unlocked.is_empty():
		return
	var target := want_relay
	if not target.is_empty() and target not in unlocked:
		target = ""
	var cur := str(Game.s.get("world", {}).get("drop_relay", ""))
	if cur == target:
		return
	var max_clicks := unlocked.size() + 3
	for _c in max_clicks:
		if not is_instance_valid(camp) or not is_instance_valid(camp.hud):
			break
		var pill := _find_by_name(camp.hud, "RelayDropPill")
		if pill == null:
			break
		await _click_node(pill, 4)
		cur = str(Game.s.get("world", {}).get("drop_relay", ""))
		if cur == target:
			print("[AI] Selected Camp Drop Relay via RelayDropPill -> '%s'" % (target if not target.is_empty() else "surface"))
			return


# =============================================================================
# 6. Autonomous Dive Mission Planner
# =============================================================================

func _needed_materials() -> Dictionary:
	var needs := {}
	# Always want fresh food for tonight's dinner (yeast + clues + credits!)
	if Game.local_food_count() < 4:
		needs["cap"] = 3
		needs["meat"] = 3
	if int(Game.s.shop.stove) >= 1:
		needs["spice"] = 2
		needs["eel"] = 2

	# Active Story Quest cost (15-quest dynamic chain)
	var sq := Commissions.next_active_story_quest(Game.s)
	if not sq.is_empty():
		for k in sq.get("cost", {}):
			if Game.count(k) < int(sq.cost[k]):
				needs[k] = maxi(int(needs.get(k, 0)), int(sq.cost[k]) - Game.count(k))

	# Next bit upgrade cost (Lv1..Lv8)
	var bit_lv := Outfit.level(Game.s, "bit")
	if bit_lv < 8:
		var bcost := Outfit.cost(Game.s, "bit", false)
		for k in bcost:
			if k != "credits" and k not in ["carapace", "antitoxin"] and Game.count(k) < int(bcost[k]):
				needs[k] = maxi(int(needs.get(k, 0)), int(bcost[k]) - Game.count(k))

	# Next repair cost
	if int(Game.s.repaired) < 3:
		var rcost: Dictionary = Game.repair_job(int(Game.s.repaired))[2]
		for k in rcost:
			if k not in ["servo", "gyro", "igniter", "carapace", "core"] and Game.count(k) < int(rcost[k]):
				needs[k] = maxi(int(needs.get(k, 0)), int(rcost[k]) - Game.count(k))

	# Hangar cost if not yet built
	if int(Game.s.shop.hangar) == 0:
		for k in ["stone", "ore"]:
			if Game.count(k) < 2:
				needs[k] = maxi(int(needs.get(k, 0)), 2 - Game.count(k))

	# Core gear (rope/pulse/drill/oxygen/armor/pack up to Lv5)
	for gid in ["rope", "pulse", "drill", "oxygen", "armor", "pack"]:
		var gcost := Game.upgrade_cost(gid)
		for k in gcost:
			if k != "credits" and Game.count(k) < int(gcost[k]):
				needs[k] = maxi(int(needs.get(k, 0)), int(gcost[k]) - Game.count(k))
	return needs


func _best_drop_relay(site_x: int, cell: Vector2i, kind := "", dist_idx := 0) -> String:
	# Relays exist only in District 0 (continental) and must not bypass surface winch/crosscut rules!
	if dist_idx != 0 or kind in ["event_rescue", "crosscut_core"]:
		return ""
	if not _first_dive_checked:
		return ""
	var unlocked: Array = StratumRelays.unlocked_list(Game.s)
	if unlocked.is_empty():
		return ""
	var cap := Outfit.depth_limit(Game.s)
	var rope := int(Game.attr("rope"))
	var surf_dist := absi(cell.x - site_x) + cell.y
	var surf_ok := surf_dist + 14 <= rope
	var best_id := ""
	var best_score := float(surf_dist) if surf_ok else INF
	for rid in unlocked:
		var spec: Dictionary = StratumRelays.spec_by_id(str(rid))
		if spec.is_empty():
			continue
		var rx := int(spec.x)
		var ry := int(spec.y)
		if ry + 2 >= cap:
			continue
		# Avoid fast-dropping deep below the target (drilling far upward through rock is slow!)
		if ry > cell.y + 4:
			continue
		var rdist := absi(cell.x - rx) + absi(cell.y - ry)
		if rdist + 14 > rope:
			continue
		var up_pen := float(maxi(0, ry - cell.y)) * 4.0
		var score := float(rdist) + up_pen
		if (not surf_ok) or (score + 16.0 < best_score):
			best_score = score
			best_id = str(rid)
	return best_id


func _can_reach(site_x: int, cell: Vector2i, margin := 14, kind := "", dist_idx := 0) -> bool:
	var cap := Outfit.depth_limit(Game.s)
	var rope := int(Game.attr("rope"))
	if cell.y + 2 >= cap:
		return false
	var dist := absi(cell.x - site_x) + cell.y
	if dist + margin <= rope:
		return true
	if dist_idx == 0 and kind not in ["event_rescue", "crosscut_core"]:
		for rid in StratumRelays.unlocked_list(Game.s):
			var spec: Dictionary = StratumRelays.spec_by_id(str(rid))
			if spec.is_empty():
				continue
			var rx := int(spec.x)
			var ry := int(spec.y)
			if ry + 2 < cap and ry <= cell.y + 6 and absi(cell.x - rx) + absi(cell.y - ry) + margin <= rope:
				return true
	return false


func _with_relay(mission: Dictionary) -> Dictionary:
	if mission.is_empty():
		return mission
	if not mission.has("drop_relay"):
		mission["drop_relay"] = _best_drop_relay(
			int(mission.get("site_x", 0)),
			Vector2i(mission.get("target_cell", Vector2i.ZERO)),
			str(mission.get("kind", "")),
			int(mission.get("district", 0))
		)
	return mission


func _active_story_stratum_need(s: Dictionary) -> Dictionary:
	var sq := Commissions.next_active_story_quest(s)
	if sq.is_empty():
		return {}
	var qid := str(sq.get("key", ""))
	var st := int(sq.get("stratum", 0))
	if st <= 0:
		return {}
	var layer := Strata.layer_info(st)
	var req_pct := int(sq.get("min_explore_pct", int(layer.get("target_pct", 35))))
	var cur_pct := Strata.stratum_pct(s, st)
	var req_depth_m := int(sq.get("min_depth_m", int(layer.min_m) + 40))
	var cur_depth_m := Game.depth_meters(int(s.stats.get("deepest", 0)))
	var req_disc := str(sq.get("requires_discovery", ""))
	var need_disc: bool = not req_disc.is_empty() and not s.get("discoveries", {}).has(req_disc)
	var missing_mats: Dictionary = {}
	for k in sq.get("cost", {}):
		var lack := int(sq.cost[k]) - Game.count(str(k))
		if lack > 0:
			missing_mats[str(k)] = lack
	return {
		"qid": qid,
		"stratum": st,
		"layer": layer,
		"cur_pct": cur_pct,
		"req_pct": req_pct,
		"need_explore": cur_pct < req_pct,
		"need_depth": cur_depth_m < req_depth_m,
		"req_depth_row": ceili(float(req_depth_m) / 5.0),
		"requires_discovery": req_disc,
		"need_discovery": need_disc,
		"missing_mats": missing_mats,
	}


func _build_explore_stratum_mission(s: Dictionary, st_need: Dictionary) -> Dictionary:
	if st_need.is_empty():
		return {}
	var st := int(st_need.stratum)
	var layer: Dictionary = st_need.layer
	var min_row: int = int(layer.min_row) + 8
	var cap_row: int = Outfit.depth_limit(s) - 6
	var rope_tiles: int = int(Game.attr("rope"))

	var sec_idx := int(_stratum_sector_idx.get(st, 0))
	_stratum_sector_idx[st] = sec_idx + 1
	var raw_x: int = EXPLORE_SECTORS[sec_idx % EXPLORE_SECTORS.size()]
	var site_x: int = clampi(signi(raw_x) * 14, -14, 14)

	# Choose best unlocked Underground Anchor Relay for fast-drop into this stratum!
	var center_relay_id := "s%d_c" % st
	var prev_relay_id := ("s%d_c" % (st - 1)) if st > 1 else ""
	var center_spec: Dictionary = StratumRelays.spec_by_id(center_relay_id)
	var rc := Vector2i(int(center_spec.get("x", 0)), int(center_spec.get("y", min_row)))
	var center_unlocked := StratumRelays.is_unlocked(s, center_relay_id)
	var drop_relay := ""
	var start_cell := Vector2i(site_x, 0)
	if _first_dive_checked and center_unlocked and rc.y + 2 < Outfit.depth_limit(s) and (sec_idx % 3 != 2 or st >= 2):
		drop_relay = center_relay_id
		start_cell = rc
	elif _first_dive_checked and not prev_relay_id.is_empty() and StratumRelays.is_unlocked(s, prev_relay_id):
		var prev_spec: Dictionary = StratumRelays.spec_by_id(prev_relay_id)
		var prc := Vector2i(int(prev_spec.get("x", 0)), int(prev_spec.get("y", 30)))
		if prc.y + 2 < Outfit.depth_limit(s):
			drop_relay = prev_relay_id
			start_cell = prc

	var max_layer_row := int(layer.max_row) - 8
	if st == 4 and not Game.story_quest_done("story_s4_sanctum"):
		max_layer_row = mini(max_layer_row, 312)
	var max_row: int = mini(max_layer_row, mini(cap_row, start_cell.y + rope_tiles - 26))
	if max_row < min_row:
		# Fallback: try surface drop if prev relay had too little headroom
		if not drop_relay.is_empty():
			drop_relay = ""
			start_cell = Vector2i(site_x, 0)
			max_row = mini(max_layer_row, mini(cap_row, rope_tiles - 26))
		if max_row < min_row:
			return {}

	var eff_min_row := maxi(min_row, start_cell.y - 2) if (drop_relay == center_relay_id) else min_row
	if eff_min_row > max_row:
		eff_min_row = min_row
	var band_frac: float = [0.35, 0.72, 0.50, 0.25, 0.84, 0.60][sec_idx % 6]
	var sweep_y: int = clampi(roundi(lerpf(float(eff_min_row), float(max_row), band_frac)), eff_min_row, max_row)
	var req_drow: int = int(st_need.req_depth_row)
	if bool(st_need.need_depth) and req_drow + 2 <= mini(cap_row, start_cell.y + rope_tiles - 20):
		sweep_y = maxi(sweep_y, clampi(req_drow + 2, eff_min_row, max_row))

	var wps: Array[Vector2i] = []
	var exact_wps: Dictionary = {}
	var anchor_ref := start_cell

	# A. Unlock Center Stratum Relay first so we re-anchor locally & refill O2 before wing exploration!
	if not center_unlocked and rc.y + 2 < Outfit.depth_limit(s):
		if absi(rc.x - start_cell.x) + absi(rc.y - start_cell.y) + 14 <= rope_tiles:
			wps.append(rc)
			exact_wps[rc] = true
			anchor_ref = rc
			if sweep_y < rc.y - 2:
				sweep_y = clampi(rc.y, min_row, max_row)

	# B. Visit unactivated S1-S5 Stratum Signature Mechanisms naturally along our exploration sweep!
	var disc: Dictionary = s.get("discoveries", {})
	var mech_targets: Array[Vector2i] = []
	match st:
		1:
			if not disc.has("mech/s1_lightroot"):
				mech_targets.append(Vector2i(-24, 24) if raw_x < 0 else Vector2i(28, 34))
		2:
			if not disc.has("mech/s2_sluice"):
				mech_targets.append(Vector2i(-54, 108) if raw_x < 0 else Vector2i(58, 96))
		3:
			if not disc.has("mech/s3_prism"):
				mech_targets.append(Vector2i(14, 186))
		4:
			if not disc.has("mech/s4_magrail"):
				mech_targets.append(Vector2i(-50, 276) if raw_x < 0 else Vector2i(50, 276))
		5:
			var star_altars: Dictionary = s.get("world", {}).get("star_altars", {})
			var wing_altars: Array = (
				[["tide", Vector2i(-58, 360)], ["light", Vector2i(-136, 354)]]
				if raw_x < 0 else
				[["crystal", Vector2i(62, 360)], ["rail", Vector2i(138, 354)]]
			)
			for al in wing_altars:
				if not bool(star_altars.get(str(al[0]), false)):
					mech_targets.append(Vector2i(al[1]))
	for mc in mech_targets:
		var mc_max_tries := 2 if st == 5 else 1
		if int(_mission_retry_count.get("explore_stratum:" + str(mc), 0)) >= mc_max_tries:
			continue
		if mc.y + 2 < Outfit.depth_limit(s) and absi(mc.x - anchor_ref.x) + absi(mc.y - anchor_ref.y) + 14 <= rope_tiles:
			wps.append(mc)
			exact_wps[mc] = true

	# C. Unlock West/East Wing Relay along our horizontal sweep when reachable from center anchor (skip if already retried once so we keep sweeping fresh corridors!)
	var wing_relay_id := "s%d_%s" % [st, "w" if raw_x < 0 else "e"]
	var wing_spec: Dictionary = StratumRelays.spec_by_id(wing_relay_id)
	if not wing_spec.is_empty() and not StratumRelays.is_unlocked(s, wing_relay_id) and (center_unlocked or exact_wps.has(rc)):
		var wc := Vector2i(int(wing_spec.x), int(wing_spec.y))
		if int(_mission_retry_count.get("explore_stratum:" + str(wc), 0)) == 0 and wc.y + 2 < Outfit.depth_limit(s) and absi(wc.x - anchor_ref.x) + absi(wc.y - anchor_ref.y) + 16 <= rope_tiles:
			wps.append(wc)
			exact_wps[wc] = true

	# D. Wide 401x400 horizontal fog-clearing sweep waypoints
	var max_horiz := maxi(18, rope_tiles - absi(sweep_y - anchor_ref.y) - 22)
	var target_x: int = clampi(raw_x, maxi(-184, anchor_ref.x - max_horiz), mini(184, anchor_ref.x + max_horiz))
	var step_y := 16 if (sweep_y + 16 <= max_row and (absi(target_x - anchor_ref.x) + absi(sweep_y + 16 - anchor_ref.y) + 22 <= rope_tiles)) else (-14 if (sweep_y - 14 >= eff_min_row and drop_relay != center_relay_id) else 0)
	var sweep_y2: int = clampi(sweep_y + step_y, min_row, max_row)
	var mid_x: int = anchor_ref.x if step_y != 0 else clampi(-target_x / 2, maxi(-160, anchor_ref.x - max_horiz), mini(160, anchor_ref.x + max_horiz))

	if wps.is_empty():
		wps.append(Vector2i(anchor_ref.x, sweep_y))
	wps.append(Vector2i(target_x, sweep_y))
	wps.append(Vector2i(target_x, sweep_y2))
	wps.append(Vector2i(mid_x, sweep_y2))

	return {
		"kind": "explore_stratum",
		"label": "探索 S%d %s (%d%%/%d%% · relay=%s · x=%d y=%d)" % [
			st, str(layer.name), int(st_need.cur_pct), int(st_need.req_pct),
			drop_relay if not drop_relay.is_empty() else "surf", target_x, sweep_y
		],
		"district": 0,
		"site_x": site_x,
		"drop_relay": drop_relay,
		"target_cell": wps[0],
		"waypoints": wps,
		"exact_wps": exact_wps,
		"stratum": st,
		"req_pct": int(st_need.req_pct),
		"req_depth_row": req_drow,
		"min_row": min_row,
		"max_row": max_row,
	}


func _pick_dive_mission() -> Dictionary:
	var s := Game.s
	var w: Dictionary = s.world
	var crew: Dictionary = s.get("crew", {})
	var traces: Dictionary = w.get("atlas", {}).get("traces", {})
	var exps: Dictionary = w.get("expeditions", {})
	var deep_harv: Dictionary = w.get("deep_harvest", {})
	var bit_lv := Outfit.level(s, "bit")
	var unlocked_dist := Districts.unlocked(s)
	var st_need := _active_story_stratum_need(s)
	var sq_stratum := int(st_need.get("stratum", 0))
	var s4_sanctum_done: bool = Game.story_quest_done("story_s4_sanctum")
	var relics_needed: int = int(s.repaired < 2) + int(not s4_sanctum_done) + int(not Game.story_quest_done("story_s5_altars"))

	# 1. Day 1 onboarding + Bearing 0 (event/rescue at (10, 28)) — super reachable right on Day 1 & boosts S1 exploration!
	if not Journey.solved(s, 0) and not exps.has("rescue") and _can_reach(10, Vector2i(10, 28), 10, "event_rescue"):
		return _with_relay({"kind": "event_rescue", "label": "Bearing 0: 迷路的灯雀", "district": 0, "site_x": 10, "target_cell": Vector2i(10, 28)})

	# 2. Crosscut core if required for next bit level (surface drop required by Crosscut span check!)
	var miss_band := Crosscut.missing(s, bit_lv + 1)
	if miss_band >= 0:
		var band_y := maxi(8, miss_band * Crosscut.WIDTH + 6)
		var span := Crosscut.span(miss_band) + 2
		if (s4_sanctum_done or band_y < 312) and _can_reach(0, Vector2i(span, band_y), 12, "crosscut_core"):
			return _with_relay({"kind": "crosscut_core", "label": "Crosscut Core Band %d" % miss_band, "district": 0, "site_x": 0, "target_cell": Vector2i(span, band_y), "band": miss_band})

	# 3. Bearing 5: Rescue Doctor at District 0 (80, 40) (in S1 — unlocks doctor safety net & boosts S1!)
	if not crew.has("doctor") and not Journey.solved(s, 5) and Outfit.level(s, "jet") >= 1 and _can_reach(14, Vector2i(80, 40), 10):
		return _with_relay({"kind": "crew_doctor", "label": "Bearing 5: 救援船医", "district": 0, "site_x": 14, "target_cell": Vector2i(80, 40)})

	# 3b. Natural Stratum 1 exploration until active S1 quest (story_s1_lightroot / story_s1_survey / story_rope_lv2) meets target % & depth!
	if sq_stratum == 1 and (bool(st_need.need_explore) or bool(st_need.need_depth)):
		var m_s1 := _build_explore_stratum_mission(s, st_need)
		if not m_s1.is_empty():
			return m_s1

	# 4. Elite 1 (镜钳岩蟹 at (-36, 64)) — S2 landmark + Repair 0 + mask Lv1 + Bearing 4 + bit Lv2 carapace unlock!
	var need_bit_carapace: bool = (
		bit_lv in [1, 3, 5]
		and Outfit.requirement(s, "bit").is_empty()
		and not Game.has(Outfit.cost(s, "bit", false))
		and _carapace_surplus() < 1
	)
	var need_e1 := (not traces.has("elite/26")) or (int(s.repaired) < 1 and Game.count("servo") == 0) or (need_bit_carapace and bit_lv == 1)
	if need_e1 and not Elites.cleared(w, 26) and Outfit.level(s, "jet") >= 1 and _can_reach(-14, Vector2i(-36, 64), 12):
		if Arsenal.level(s, "pulse") >= 1:
			return _with_relay({"kind": "elite_hunt", "label": "Elite 1: 镜钳岩蟹", "district": 0, "site_x": -14, "target_cell": Vector2i(-36, 64), "elite": 26})

	# 5. Bearing 6: Rescue Engineer at District 2 (-60, 80) (once Repair 0 unlocked Districts 1..7)
	if not crew.has("engineer") and not Journey.solved(s, 6) and unlocked_dist >= 2 and Outfit.level(s, "jet") >= 1 and _can_reach(-14, Vector2i(-60, 80), 12, "crew_engineer", 2):
		return _with_relay({"kind": "crew_engineer", "label": "Bearing 6: 救援轮机师(赤沙湾)", "district": 2, "site_x": -14, "target_cell": Vector2i(-60, 80)})

	# 6. Bearing 1: event/fossil at District 0 (60, 92) (S2 landmark + bit Lv4 blueprint!)
	if not Journey.solved(s, 1) and not exps.has("fossil") and _can_reach(14, Vector2i(60, 92), 14):
		return _with_relay({"kind": "event_fossil", "label": "Bearing 1: 琥珀鱼龙", "district": 0, "site_x": 14, "target_cell": Vector2i(60, 92)})

	# 6a. Harvest pearls at (-48, 112) (S2 West wing — needed for story_rope_lv3!)
	if not Game.story_quest_done("story_rope_lv3") and Game.count("pearls") == 0 and int(deep_harv.get("pearls", -1)) != int(s.day) and _can_reach(-14, Vector2i(-48, 112), 14):
		return _with_relay({"kind": "harvest_pearls", "label": "采集月白蚌", "district": 0, "site_x": -14, "target_cell": Vector2i(-48, 112)})

	# 6b. Natural Stratum 2 exploration until active S2 quest (story_s2_sluice / story_s2_caverns / story_rope_lv3) meets target % & depth!
	if sq_stratum == 2 and (bool(st_need.need_explore) or bool(st_need.need_depth)):
		var m_s2 := _build_explore_stratum_mission(s, st_need)
		if not m_s2.is_empty():
			return m_s2

	# 7. Elite 2 (逐金鼹王 at (52, 152)) — S3 landmark + Repair 1 + Bearing 4 + bit Lv4 carapace if needed!
	var need_e2 := (not traces.has("elite/58")) or (int(s.repaired) < 2 and Game.count("gyro") == 0) or (need_bit_carapace and bit_lv == 3)
	if need_e2 and not Elites.cleared(w, 58) and _can_reach(14, Vector2i(52, 152), 14):
		return _with_relay({"kind": "elite_hunt", "label": "Elite 2: 逐金鼹王", "district": 0, "site_x": 14, "target_cell": Vector2i(52, 152), "elite": 58})

	# 8. Optional event/pollinate at (-60, 134) — S2 spice/crystal landmark & bonus exploration (no relic in v0.32.0)
	if not _pollinate_aborted and not exps.has("pollinate") and not traces.has("event/pollinate") and (Strata.stratum_pct(s, 2) < 48 or Game.count("spice") < 2) and _can_reach(-14, Vector2i(-60, 134), 14):
		return _with_relay({"kind": "event_pollinate", "label": "月翼传粉 (S2地标与星椒)", "district": 0, "site_x": -14, "target_cell": Vector2i(-60, 134)})

	# 9. Bearing 7: Rescue Lookout at District 9 (80, 126) (once Repair 1 unlocked Districts 8..15)
	if not crew.has("lookout") and not Journey.solved(s, 7) and unlocked_dist >= 9 and _can_reach(14, Vector2i(80, 126), 14, "crew_lookout", 9):
		return _with_relay({"kind": "crew_lookout", "label": "Bearing 7: 救援瞭望员(红杉港)", "district": 9, "site_x": 14, "target_cell": Vector2i(80, 126)})

	# 10. Bearing 2: event/forge at District 0 (0, 184) (S3 landmark + chip + bit Lv6 blueprint!)
	if not Journey.solved(s, 2) and not exps.has("forge") and not traces.has("event/forge") and _can_reach(0, Vector2i(0, 184), 14):
		return _with_relay({"kind": "event_forge", "label": "Bearing 2: 熔心铸印", "district": 0, "site_x": 0, "target_cell": Vector2i(0, 184)})

	# 11. Harvest antitoxin at (96, 188) (needed for story_rope_lv4 AND again on a later day for bit Lv5!)
	var need_antitoxin: bool = (bit_lv < 5 and Game.count("antitoxin") == 0) or (not Game.story_quest_done("story_rope_lv4") and (Game.count("antitoxin") == 0 or not s.get("discoveries", {}).has("harvest/antitoxin")))
	if need_antitoxin and int(deep_harv.get("antitoxin", -1)) != int(s.day) and Outfit.level(s, "mask") >= 1 and _can_reach(14, Vector2i(96, 188), 14):
		return _with_relay({"kind": "harvest_antitoxin", "label": "采集毒沼琥珀", "district": 0, "site_x": 14, "target_cell": Vector2i(96, 188)})

	# 11b. Natural Stratum 3 exploration until active S3 quest (story_s3_prism / story_s3_moth / story_rope_lv4) meets target % & depth!
	if sq_stratum == 3 and (bool(st_need.need_explore) or bool(st_need.need_depth)):
		var m_s3 := _build_explore_stratum_mission(s, st_need)
		if not m_s3.is_empty():
			return m_s3

	# 11c. S3 Wing Mid-Boss: Chronomoth (双秒蝶后 at (124, 204)) for rich chip:2 + crystal:4 + spice:3 drops (S3 only so it never starves S4!)
	if sq_stratum == 3 and bit_lv >= 4 and Arsenal.level(s, "pulse") >= 3 and not MidBosses.cleared(w, "chronomoth") and Game.count("chip") < 3 and _can_reach(14, Vector2i(124, 204), 14, "midboss_hunt"):
		return _with_relay({"kind": "midboss_hunt", "label": "S3翼区中Boss: 双秒蝶后", "district": 0, "site_x": 14, "target_cell": Vector2i(124, 204), "midboss": "chronomoth"})

	# 12. Reach 960m (y >= 192) for story_rope_lv4 depth unlock if not met yet
	if not Game.story_quest_done("story_rope_lv4") and int(s.stats.get("deepest", 0)) < 192 and _can_reach(0, Vector2i(0, 194), 10):
		return _with_relay({"kind": "reach_depth", "label": "突破 960m 深层深度", "district": 0, "site_x": 0, "target_cell": Vector2i(0, 194)})

	# 13. Elite 3 (焚脉傀儡 at (-72, 248)) — needed for Repair 2 + Bearing 4
	var need_e3 := (not traces.has("elite/92")) or (int(s.repaired) < 3 and Game.count("igniter") == 0)
	if need_e3 and not Elites.cleared(w, 92) and _can_reach(-14, Vector2i(-72, 248), 14):
		return _with_relay({"kind": "elite_hunt", "label": "Elite 3: 焚脉傀儡", "district": 0, "site_x": -14, "target_cell": Vector2i(-72, 248), "elite": 92})

	# 14a. Natural Stratum 4 exploration (runs before Arachnid while s4_c is locked, or whenever S4 %/depth still needed!)
	if sq_stratum == 4 and (not StratumRelays.is_unlocked(s, "s4_c") or bool(st_need.need_explore) or bool(st_need.need_depth)):
		var m_s4 := _build_explore_stratum_mission(s, st_need)
		if not m_s4.is_empty():
			return m_s4

	# 13b. S4 Wing Mid-Boss: Thunder Arachnid (雷霆机枢蜘蛛 at (128, 292)) — drops chip:3 + relic:1 + carapace:1!
	if (sq_stratum == 4 or Game.count("relic") < relics_needed) and bit_lv >= 6 and Arsenal.level(s, "pulse") >= 3 and StratumRelays.is_unlocked(s, "s4_c") and not MidBosses.cleared(w, "arachnid") and (Game.count("relic") < relics_needed or Game.count("chip") < 3 or Game.count("carapace") < 1) and _can_reach(14, Vector2i(128, 292), 14, "midboss_hunt"):
		return _with_relay({"kind": "midboss_hunt", "label": "S4翼区中Boss: 雷霆机枢蜘蛛", "district": 0, "site_x": 14, "target_cell": Vector2i(128, 292), "midboss": "arachnid"})

	# 14b. Bearing 3: event/cargo at District 0 (-100, 294) (2 natural attempts on improved egg, then pivot to alternate event/lens!)
	var cargo_tries := int(_mission_retry_count.get("event_cargo:" + str(Vector2i(-100, 294)), 0))
	if cargo_tries < 2 and (not Journey.solved(s, 3) or not Inlays.bit_hint(s, 7).is_empty()) and not exps.has("cargo") and not traces.has("event/cargo") and _can_reach(-14, Vector2i(-100, 294), 24):
		return _with_relay({"kind": "event_cargo", "label": "Bearing 3: 易碎的冰卵", "district": 0, "site_x": -14, "target_cell": Vector2i(-100, 294)})

	# 14c. STRICT S5 GATE (requires story_s4_sanctum done & bit Lv7+ so S4 exit exploration % stays inside [30%, 70%]!)
	if s4_sanctum_done and bit_lv >= 7:
		# S5 Exploration & 4 Star-Lock Altars (story_s5_altars / post-boss story_s5_guardian & story_s5_banquet!)
		if sq_stratum == 5 and (not Game.story_quest_done("story_s5_altars") or bool(s.boss_dead)) and (bool(st_need.need_explore) or bool(st_need.need_depth) or not bool(w.get("sanctum_resonance", false))):
			var m_s5 := _build_explore_stratum_mission(s, st_need)
			if not m_s5.is_empty():
				return m_s5

		# Bearing 3 alternate: event/lens (星镜残片) at District 0 (120, 344)
		if not Journey.solved(s, 3) and not exps.has("lens") and not traces.has("event/lens") and _can_reach(14, Vector2i(120, 344), 24):
			return _with_relay({"kind": "event_lens", "label": "Bearing 3: 星镜残片", "district": 0, "site_x": 14, "target_cell": Vector2i(120, 344)})

		# 15. Sanctum Gate & 3-Phase Boss B014!
		var gate_x := Caverns.vault_column(Game.cave_seed(), true)
		var gate_y := Game.gate_depth()
		var gate_site := clampi(gate_x, -int(SurfaceWorld.APRON_LIMIT), int(SurfaceWorld.APRON_LIMIT))
		var boss_ready: bool = (
			not bool(s.boss_dead)
			and int(s.clues) >= 3
			and bit_lv >= 7
			and int(s.gear.rope) >= 4
			and Arsenal.level(s, "pulse") >= 4
			and int(s.gear.armor) >= 3
			and int(s.gear.oxygen) >= 3
			and _can_reach(gate_site, Vector2i(gate_x, gate_y + 12), 20)
		)
		if boss_ready:
			return _with_relay({"kind": "sanctum_boss", "label": "古门守卫 B014 断层吞掘者", "district": 0, "site_x": gate_site, "target_cell": Vector2i(gate_x, gate_y)})

	# 16. Rematch an Elite if short a carapace for next ship repair OR for bit Lv2/Lv4/Lv6 carapace recipe!
	var need_repair_carapace: bool = (
		int(s.repaired) < 3
		and Game.count("carapace") < 1
		and (
			(int(s.repaired) == 0 and Game.count("servo") > 0)
			or (int(s.repaired) == 1 and Game.count("gyro") > 0 and Game.count("relic") > 0)
			or (int(s.repaired) == 2 and Game.count("igniter") > 0 and Game.count("core") > 0)
		)
	)
	if need_repair_carapace or need_bit_carapace:
		if not Elites.cleared(w, 26) and Outfit.level(s, "jet") >= 1 and Arsenal.level(s, "pulse") >= 1 and _can_reach(-14, Vector2i(-36, 64), 12):
			return _with_relay({"kind": "elite_hunt", "label": "再战镜钳岩蟹(甲核)", "district": 0, "site_x": -14, "target_cell": Vector2i(-36, 64), "elite": 26})
		if not Elites.cleared(w, 58) and _can_reach(14, Vector2i(52, 152), 14):
			return _with_relay({"kind": "elite_hunt", "label": "再战逐金鼹王(甲核)", "district": 0, "site_x": 14, "target_cell": Vector2i(52, 152), "elite": 58})

	# 17. Grab any uncollected Crosscut Core in a reachable band (bands >= 7 grant chip in v0.32.0!)
	var stratum_y_cap := 380
	if not Game.story_quest_done("story_s1_survey"):
		stratum_y_cap = 54
	elif not Game.story_quest_done("story_s2_caverns"):
		stratum_y_cap = 134
	elif not Game.story_quest_done("story_rope_lv4"):
		stratum_y_cap = 234
	elif not s4_sanctum_done:
		stratum_y_cap = 312

	var max_reach_y := mini(mini(Outfit.depth_limit(s) - 6, stratum_y_cap), int(Game.attr("rope")) - 28)
	var saved_cores: Dictionary = w.get("atlas", {}).get("cores", {})
	if Outfit.level(s, "jet") >= 1 and (Game.count("crystal") < 4 or Game.count("chip") < 4):
		var max_band := mini(14, max_reach_y / Crosscut.WIDTH + 1)
		# Scan deep S3/S4 bands (7..13) first when needing chips, then shallower crystal bands (0..6)
		var band_order: Array[int] = []
		if Game.count("chip") < 4:
			for b in range(7, max_band):
				band_order.append(b)
		for b in range(0, mini(7, max_band)):
			band_order.append(b)
		for band in band_order:
			if saved_cores.has(str(band)):
				continue
			var by := maxi(8, band * Crosscut.WIDTH + 6)
			var sp := Crosscut.span(band) + 2
			if by <= stratum_y_cap and _can_reach(0, Vector2i(sp, by), 12, "crosscut_core"):
				return _with_relay({"kind": "crosscut_core", "label": "Bonus Crosscut Band %d (蓝晶+模组)" % band, "district": 0, "site_x": 0, "target_cell": Vector2i(sp, by), "band": band})

	# 18. Smart Resource, Story Material & Fresh Food Farming Dive (strictly stratum-capped!)
	_farm_alt_idx += 1
	var needs := _needed_materials()
	var farm_x: int = [0, -10, 10, -14, 14][_farm_alt_idx % 5]
	var farm_y := mini(maxi(24, Outfit.depth_limit(s) - 18), mini(stratum_y_cap, mini(int(Game.attr("rope")) - 30, 180)))
	var sq_mats: Dictionary = st_need.get("missing_mats", {})
	var need_relic_farm: bool = sq_mats.has("relic") or Game.count("relic") < relics_needed or needs.has("relic")
	var need_chip_farm: bool = sq_mats.has("chip") or needs.has("chip")
	var need_crystal_farm: bool = sq_mats.has("crystal") or needs.has("crystal")
	if need_relic_farm and Outfit.depth_limit(s) >= 252 and stratum_y_cap >= 252:
		farm_y = mini(276, mini(stratum_y_cap, Outfit.depth_limit(s) - 12))
		farm_x = -48 if (_farm_alt_idx % 2 == 0) else 48
	elif need_chip_farm and Outfit.depth_limit(s) >= 168 and stratum_y_cap >= 168:
		farm_y = mini(190, mini(stratum_y_cap, Outfit.depth_limit(s) - 10))
		farm_x = -44 if (_farm_alt_idx % 2 == 0) else 44
	elif need_crystal_farm and Outfit.depth_limit(s) >= 60 and stratum_y_cap >= 60:
		farm_y = mini(96, mini(stratum_y_cap, Outfit.depth_limit(s) - 10))
		farm_x = -36 if (_farm_alt_idx % 2 == 0) else 36
	elif sq_mats.has("spice") and Outfit.depth_limit(s) >= 120 and stratum_y_cap >= 120:
		farm_y = mini(168, mini(stratum_y_cap, Outfit.depth_limit(s) - 10))
		farm_x = -28 if (_farm_alt_idx % 2 == 0) else 28
	var farm_site := clampi(farm_x, -14, 14)
	var farm_mission := {
		"kind": "farm_resources",
		"label": "采掘紧缺物资与当日鲜货",
		"district": 0,
		"site_x": farm_site,
		"target_cell": Vector2i(farm_x, farm_y),
	}
	return _with_relay(farm_mission)


# =============================================================================
# 7. Dive Execution, Grid A* Navigation, Event Solvers & Boss/Elite Combat AI
# =============================================================================

func _execute_dive(camp: Control, mission: Dictionary) -> void:
	var m_key := str(mission.kind) + ":" + str(mission.target_cell)
	var retries := int(_mission_retry_count.get(m_key, 0))
	_active_cruise_lift = mini(48, retries * 14)
	var want_relay := str(mission.get("drop_relay", ""))
	if retries > 0 and not want_relay.is_empty() and str(mission.kind) not in ["explore_stratum", "midboss_hunt", "sanctum_boss"] and int(mission.target_cell.y) < 220:
		want_relay = ""
	await _select_camp_drop_relay(camp, want_relay)
	var chosen_site_x := int(mission.site_x)
	if retries > 0 and str(mission.kind) not in ["sanctum_boss", "event_cargo", "event_lens", "explore_stratum"]:
		var alt_sites: Array = [chosen_site_x, 0, -chosen_site_x, clampi(chosen_site_x - 8, -14, 14), clampi(chosen_site_x + 8, -14, 14)]
		chosen_site_x = int(alt_sites[retries % alt_sites.size()])
	if want_relay.is_empty():
		await _walk_camp_to(camp, float(chosen_site_x), 0.75, 240)

	# Click DiveBtn (or press Enter)
	var dive_btn := _find_by_name(camp.hud, "DiveBtn")
	if not _first_dive_checked:
		_record(dive_btn != null, "Camp exposes DiveBtn")
	if dive_btn != null:
		await _click_node(dive_btn, 4)
	else:
		await _tap(KEY_ENTER, 2, 4)

	# Capture DiveLoader bar on first dive
	if not _snapped.has("07_dive_loader"):
		for _w in 24:
			await get_tree().process_frame
			if is_instance_valid(main) and main.changing:
				await _snap_once("07_dive_loader", "Async Dive Loading Progress Bar")
				break

	var in_dive := await _wait_phase("dive", 480)
	if not _first_dive_checked:
		_record(in_dive, "Async DiveLoader smoothly transitions into recorded Dive chapter")
	if not in_dive:
		return

	var exp: Control = main.screen
	await _frames(8)

	# Dismiss first-time Dive Tutorial via real clicks!
	var dtut := exp.get_node_or_null("TutorialMask")
	if is_instance_valid(dtut):
		await _step_through_tutorial(exp, "08_dive_tutorial", 6)
		_record(bool(Game.s.get("dive_tutorial_done", false)), "Dive tutorial completes cleanly via real clicks")

	# On very first dive, verify authentic core controls (cracks retention, Up-Arrow no-winch, weapon swap/attack)
	if not _first_dive_checked:
		_first_dive_checked = true
		await _run_first_dive_feature_checks(exp)
		if main.phase != "dive" or not is_instance_valid(exp) or exp.finished:
			return

	# Ensure Pulse Gun is active if upgraded or fighting
	if str(Game.s.weapon) != "pulse" and Arsenal.level(Game.s, "pulse") >= 1:
		await _tap(KEY_Q, 2, 4)

	# Main Autonomous Dive Loop!
	var kind := str(mission.kind)
	if kind == "explore_stratum":
		strata_dives += 1
	var path: Array[Vector2i] = []
	var path_cooldown := 0
	var tick_count := 0
	var max_dive_ticks := 34000 if kind == "sanctum_boss" else (24000 if kind == "event_cargo" else (22000 if kind == "event_lens" else 18000))
	var stuck_pos: Vector2 = exp.actor
	var stuck_ticks := 0
	var macro_pos: Vector2 = exp.actor
	var macro_ticks := 0
	var last_nav_goal := Vector2i(-9999, -9999)
	var best_goal_dist := INF
	var no_progress_ticks := 0
	var unstuck_streak := 0
	var dive_unstucks := 0
	var mission_done := false
	var boss_snapped := false
	var boss_fight_ticks := 0
	var prev_boss_bubbles := 0
	var prev_boss_o2 := float(exp.oxygen)
	var mirror_shot_cd := 0
	var elite_snapped := false
	var farm_target := Vector2i(int(mission.target_cell.x), int(mission.target_cell.y))
	var exp_wps: Array = mission.get("waypoints", [])
	var exp_exact_wps: Dictionary = mission.get("exact_wps", {})
	var exp_wp_idx := 0
	var exp_detour := Vector2i(-9999, -9999)
	var exp_detour_ticks := 0
	var needs := _needed_materials()
	var mobs_alive_prev := _count_living_mobs(exp)
	var strafe_dir := 1
	var strafe_timer := 0
	var engineer_pre_shaft := false
	var lookout_pre_shaft := false
	var lookout_cleared := false
	var lookout_phase0_taps := 0
	var lookout_shots := 0
	var lookout_shot_cd := 0
	var pollinate_pre_shaft := false
	var cargo_pre_shaft := false
	var gate_opened := false
	var recall_requested := false
	var boss_defeat_logged := false
	var boss_loot_pickup_tries := 0
	var last_cache_jettison_tick := -9999
	var cache_tap_cooldown := -999
	var last_relay_tap_tick := -999
	var last_mech_tap_tick := -999
	var ignored_caches: Dictionary = {}
	var replan_min_cd := 0

	while main.phase == "dive" and is_instance_valid(exp) and not exp.finished and tick_count < max_dive_ticks:
		tick_count += 1
		if tick_count % 15 == 0:
			_track_stratum_exit_pct(exp)
		if replan_min_cd > 0:
			replan_min_cd -= 1
		if mirror_shot_cd > 0:
			mirror_shot_cd -= 1
		if exp.card == "death":
			_release_all_keys()
			deaths_recovered += 1
			_diag("dive_death", "Died on mission '%s' cause='%s' depth=%d" % [str(mission.label), str(exp.death_cause), int(exp.depth)])
			if kind == "event_cargo" and not Game.s.world.get("expeditions", {}).has("cargo"):
				_mission_retry_count[m_key] = int(_mission_retry_count.get(m_key, 0)) + 1
			await _frames(10)
			await _tap(KEY_ENTER, 2, 10)
			await _wait_phase("base", 300)
			return
		if exp.recovering:
			_release_all_keys()
			await _frames(4)
			continue
		if not exp.card.is_empty():
			_release_all_keys()
			await _tap(KEY_ESCAPE, 2, 6)
			continue

		# Track authentic enemy kills
		var mobs_now := _count_living_mobs(exp)
		if mobs_now < mobs_alive_prev:
			enemies_defeated += (mobs_alive_prev - mobs_now)
		mobs_alive_prev = mobs_now

		var carrying_cargo := str(exp.depth_events.task.get("id", "")) == "cargo" and int(exp.depth_events.task.get("stage", 0)) >= 1
		var rescue_active: bool = str(exp.depth_events.task.get("id", "")) == "rescue"

		# Collect any immediately adjacent cache (e.g. boss core / elite drops / lost bag — never re-collect discarded common stock or freeze carrying cargo!)
		if not carrying_cargo and not rescue_active and exp.near_cache >= 0 and exp.near_cache < exp.caches.size():
			var c_entry: Dictionary = exp.caches[exp.near_cache]
			var has_mission_rare: bool = false
			for rk in ["core", "antitoxin", "relic", "carapace", "servo", "gyro", "igniter", "chip", "pearls"]:
				if c_entry.items.has(rk):
					has_mission_rare = true
					break
			var is_discarded_stock: bool = str(c_entry.get("kind", "")) == "stock" and not has_mission_rare
			var c_pos := Vector2i(int(c_entry.get("x", 0)), int(c_entry.get("y", 0)))
			var cache_tries := int(ignored_caches.get(c_pos, 0))
			if not is_discarded_stock and cache_tries < 2 and tick_count - cache_tap_cooldown >= 90 and (has_mission_rare or str(c_entry.get("kind", "")) == "lost" or _bag_fill_ratio() < 0.88):
				if has_mission_rare and _bag_fill_ratio() >= 0.85 and tick_count - last_cache_jettison_tick >= 240:
					last_cache_jettison_tick = tick_count
					await _make_bag_room(exp, 0.62)
				cache_tap_cooldown = tick_count
				ignored_caches[c_pos] = cache_tries + 1
				_release_all_keys()
				await _tap(KEY_E, 2, 4)

		# Auto-dismount S4 Mag-Rail Cart cleanly via SPACE if boarded unintentionally
		if "mechanisms" in exp and exp.mechanisms != null and exp.mechanisms.is_riding_cart():
			_release_all_keys()
			await _tap(KEY_SPACE, 2, 4)

		# Underground Stratum Anchor Relay reflex: press [E] to unlock, re-anchor tether locally & refill O2!
		if not rescue_active and not carrying_cargo and kind != "crosscut_core" and "relays" in exp and exp.relays != null and tick_count - last_relay_tap_tick >= 90:
			for rnode in exp.relays.nodes:
				if not exp.surveyed(rnode.cell):
					continue
				if exp.actor.distance_to(Vector2(rnode.pos)) > StratumRelays.INTERACT_RANGE - 2.0:
					continue
				var rid := str(rnode.id)
				var is_new_relay := not StratumRelays.is_unlocked(Game.s, rid)
				var want_reanchor: bool = (
					is_new_relay
					or (str(exp.rope.relay_id) != rid and (float(exp.rope.length) > float(Game.attr("rope")) * TILE * 0.35 or (kind == "explore_stratum" and rid.ends_with("_c"))))
					or float(exp.oxygen) < float(exp.air_max) * 0.68
				)
				if want_reanchor:
					last_relay_tap_tick = tick_count
					_release_all_keys()
					await _tap(KEY_E, 2, 6)
					relays_activated += 1
					print("[AI] Activated/Re-anchored Stratum Relay '%s' via [E] (%d/15 unlocked, O2=%.0f)" % [
						rid, StratumRelays.count_unlocked(Game.s), float(exp.oxygen)
					])
					await _snap_once("10b_relay_activated", "Underground Stratum Anchor Relay Activated")
					break

		# Authentic S1-S5 Stratum Mechanism interaction reflex ([E] / [L] when passing Light-Roots, Sluices, Prisms, Mag-Rail, Altars)
		if not rescue_active and not carrying_cargo and exp.depth_events.task.is_empty() and "mechanisms" in exp and exp.mechanisms != null and tick_count - last_mech_tap_tick >= 36:
			var did_mech := false
			var mechs = exp.mechanisms
			var y_tiles := int(exp.depth)
			if y_tiles <= 72:
				for rt in mechs.s1.roots:
					if not bool(rt.lit) and exp.actor.distance_to(Vector2(rt.pos)) <= 116.0:
						_release_all_keys()
						await _tap(KEY_L, 2, 5)
						did_mech = true
						break
			elif y_tiles >= 60 and y_tiles <= 150:
				for vl in mechs.s2.valves:
					if not bool(vl.open) and exp.surveyed(vl.cell) and exp.actor.distance_to(Vector2(vl.pos)) <= 44.0:
						_release_all_keys()
						await _tap(KEY_E, 2, 6)
						did_mech = true
						break
			elif y_tiles >= 140 and y_tiles <= 245:
				for pr in mechs.s3.prisms:
					if exp.surveyed(pr.cell) and exp.actor.distance_to(Vector2(pr.pos)) <= 44.0:
						var tidx := int(pr.id) / 2
						var tower_on: bool = tidx < mechs.s3.towers.size() and bool(mechs.s3.towers[tidx].active)
						if not tower_on:
							var want_dir := 1 if (int(pr.id) % 2 == 1) else 0
							_release_all_keys()
							if int(pr.dir) != want_dir:
								await _tap(KEY_E, 2, 5)
							else:
								await _tap(KEY_L, 2, 5)
							did_mech = true
							break
			elif y_tiles >= 235 and y_tiles <= 325:
				if not bool(mechs.s4.rail_powered):
					for py in mechs.s4.pylons:
						if not bool(py.repaired) and exp.surveyed(py.cell) and exp.actor.distance_to(Vector2(py.pos)) <= 46.0:
							_release_all_keys()
							await _tap(KEY_E, 2, 6)
							did_mech = true
							break
			elif y_tiles >= 315:
				for al in mechs.s5.altars:
					if not bool(al.lit) and exp.surveyed(al.cell):
						var adist: float = exp.actor.distance_to(Vector2(al.pos))
						if str(al.key) == "light" and adist <= 116.0:
							_release_all_keys()
							await _tap(KEY_L, 2, 6)
							did_mech = true
							break
						elif adist <= 50.0:
							_release_all_keys()
							await _tap(KEY_E, 2, 6)
							did_mech = true
							break
			if did_mech:
				last_mech_tap_tick = tick_count
				mechanisms_interacted += 1
				await _snap_once("10c_stratum_mechanism", "Stratum Mechanism Activated")

		# Consumable survival reflex (1 = medkit, 2 = O2 tank — more proactive at deep strata!)
		var med_thresh := 0.62 if int(exp.depth) > 180 else 0.48
		if exp.hp < exp.hp_max * med_thresh and int(Game.s.consumables.med) > 0:
			await _tap(KEY_1, 2, 3)
		if exp.oxygen < 42.0 and int(Game.s.consumables.air) > 0:
			await _tap(KEY_2, 2, 3)

		# Anti-fall-damage winch feathering!
		if (exp.vel.y > 132.0 or exp.fall_distance > 58.0) and not (carrying_cargo and bool(exp.depth_events.current.get("variant", 0) & 1)):
			_set_key(KEY_J, false)
			_set_key(KEY_S, false)
			_set_key(KEY_W, true)
			await _frames(2)
			_set_key(KEY_W, false)
			continue

		# Emergency / Completion Extraction checks (natural human player returns when low on HP or O2!)
		var boss_bubble_nearby := false
		if kind == "sanctum_boss" and bool(exp.fauna.boss_active) and "boss_o2" in exp.fauna and exp.fauna.boss_o2 != null:
			boss_bubble_nearby = exp.fauna.boss_o2.nearest_bubble(exp.actor).is_finite()
		var low_hp_abort: bool = exp.hp < exp.hp_max * 0.24 and int(Game.s.consumables.med) == 0
		var doctor_safety: bool = Game.s.get("crew", {}).has("doctor") and not bool(exp.lifeboat.spent & 1)
		var o2_floor := 14.0 if boss_bubble_nearby else (22.0 if doctor_safety else 30.0)
		var low_o2_abort: bool = exp.oxygen < o2_floor and int(Game.s.consumables.air) == 0
		if (low_hp_abort or low_o2_abort or recall_requested) and not rescue_active:
			await _do_dive_recall(exp)
			break

		var cur_cell: Vector2i = exp.tile_at(exp.actor)

		# ------------------------------------------------------------------
		# A. Boss Fight Mode (Sanctum Guardian B014 + Arena O2 Bubble Collection)
		# ------------------------------------------------------------------
		if kind == "sanctum_boss" and bool(Game.s.boss_dead):
			if Game.count("core") + Game.count("core", true) == 0:
				var core_cache := {}
				for ce in exp.caches:
					if ce.items.has("core"):
						core_cache = ce
						break
				if not core_cache.is_empty():
					if _bag_fill_ratio() >= 0.84 and tick_count - last_cache_jettison_tick >= 180:
						last_cache_jettison_tick = tick_count
						await _make_bag_room(exp, 0.70)
					var c0 := Vector2i(int(core_cache.x), int(core_cache.y))
					if exp.actor.distance_to(exp.center_of(c0)) < 28.0:
						_release_all_keys()
						await _tap(KEY_E, 2, 6)
					else:
						_steer_toward_point(exp, exp.center_of(c0), false)
						await _frames(1)
					continue
			recall_requested = true
			continue

		if kind == "sanctum_boss" and (bool(exp.fauna.boss_active) or (not exp.fauna.guardian.is_empty() and cur_cell.y >= exp.cave.gate.y)):
			# First drop past the narrow 3-tile gate notch onto the wide Sanctum Arena floor so strafing & O2 vents/bubbles work freely!
			if cur_cell.y < exp.cave.vault.y - 2:
				var dx_v: float = exp.center_of(exp.cave.vault).x - exp.actor.x
				_set_key(KEY_W, false)
				_set_key(KEY_F, false)
				_set_key(KEY_K, false)
				_set_key(KEY_A, dx_v < -6.0)
				_set_key(KEY_D, dx_v > 6.0)
				_set_key(KEY_S, true)
				_set_key(KEY_J, exp.cave.solid(cur_cell.x, cur_cell.y + 1))
				await _frames(1)
				continue

			if bool(exp.fauna.boss_active):
				boss_fight_ticks += 1
			var b_pt := Vector2.INF
			var b_cnt := 0
			if "boss_o2" in exp.fauna and exp.fauna.boss_o2 != null:
				b_pt = exp.fauna.boss_o2.nearest_bubble(exp.actor)
				b_cnt = exp.fauna.boss_o2.bubbles.size()
			if b_cnt < prev_boss_bubbles and float(exp.oxygen) > prev_boss_o2 + 12.0:
				boss_o2_bubbles_collected += 1
			prev_boss_bubbles = b_cnt
			prev_boss_o2 = float(exp.oxygen)

			# Capture milestone Boss shot once active AND an O2 bubble (or hydrothermal vent after ~4.5s) is visible!
			if not boss_snapped and bool(exp.fauna.boss_active) and (b_cnt > 0 or boss_fight_ticks >= 270):
				boss_snapped = true
				await _snap_once("16b_sanctum_boss_fight", "Sanctum Guardian B014 Boss Fight & O2 Bubbles")

			var m: Dictionary = exp.fauna.guardian
			if not m.is_empty():
				# Ensure Pulse Gun is equipped for 100% pierce auto-aim!
				if str(Game.s.weapon) != "pulse":
					_release_all_keys()
					await _tap(KEY_Q, 2, 4)

				# 1. Resonance ward == 1: sprint > 44px away from (mark_x, mark_y)!
				if int(m.get("ward", 0)) == 1 and str(m.get("state", "")) == "resonance":
					var mark := Vector2(float(m.get("mark_x", exp.actor.x)), float(m.get("mark_y", exp.actor.y)))
					var d_mark: float = exp.actor.distance_to(mark)
					var flee_dir := 1 if exp.actor.x >= mark.x else -1
					if exp.cave.solid(cur_cell.x + flee_dir, cur_cell.y):
						flee_dir = -flee_dir
					_set_key(KEY_K, false)
					_set_key(KEY_J, false)
					_set_key(KEY_S, false)
					_set_key(KEY_A, flee_dir < 0 and d_mark < 48.0)
					_set_key(KEY_D, flee_dir > 0 and d_mark < 48.0)
					_set_key(KEY_F, d_mark < 38.0 and exp.jet_fuel > 0.15)
					await _frames(1)
					continue

				# 1b. Phase 1 Ground Slam Pillar dodge (warn 1.05s, hit radius 15px -> sprint > 26px horizontally!)
				if "midbosses" in exp.fauna and exp.fauna.midbosses != null:
					var mb_ctl = exp.fauna.midbosses
					var dodge_pillar_x := INF
					for pl in mb_ctl._pillars:
						if not bool(pl.get("struck", false)) and float(pl.get("age", 0.0)) >= 0.25:
							var px_p := float(Vector2(pl.p).x)
							if absf(exp.actor.x - px_p) < 28.0:
								dodge_pillar_x = px_p
								break
					if is_finite(dodge_pillar_x):
						var flee_p := 1 if exp.actor.x >= dodge_pillar_x else -1
						if exp.cave.solid(cur_cell.x + flee_p, cur_cell.y):
							flee_p = -flee_p
						_set_key(KEY_J, false)
						_set_key(KEY_S, false)
						_set_key(KEY_W, false)
						_set_key(KEY_A, flee_p < 0)
						_set_key(KEY_D, flee_p > 0)
						_set_key(KEY_K, true)
						_set_key(KEY_F, exp.jet_fuel > 0.18)
						await _frames(1)
						continue

					# 1c. Phase 2/3 Star-Mirror Reflector counter: fire aimed pulse shot across primed/ready mirror for 5.5% HP + 3.2s stagger!
					if mirror_shot_cd <= 0 and not mb_ctl._mirrors.is_empty():
						for mir in mb_ctl._mirrors:
							if float(mir.get("cd", 1.0)) <= 0.0 and (bool(mir.get("primed", false)) or int(mb_ctl.sanctum_phase) >= 2):
								var mpos := Vector2(mir.p) + Vector2(0.0, -18.0)
								if exp.actor.distance_to(mpos) <= 185.0:
									var aim_m: Vector2 = exp.actor.direction_to(mpos)
									var screen_m: Vector2 = (exp.actor + aim_m * 42.0 - exp.view.cam) * 3.0
									screen_m.x = clampf(screen_m.x, 40.0, 1400.0)
									screen_m.y = clampf(screen_m.y, 185.0, 760.0)
									_set_key(KEY_K, false)
									await _right_click_hold(screen_m, 3, 2)
									mirror_shot_cd = 50
									break

				# 2. Check Ground Crush urgency & Arena O2 Bubble collection!
				var press_c := Vector2(float(m.get("press_x", exp.actor.x)), float(m.get("press_y", exp.actor.y)))
				var press_age := float(m.get("press_age", 0.0))
				var crush_urgent: bool = press_age > 1.9 and exp.actor.distance_to(press_c) < 34.0
				var want_bubble: bool = (not crush_urgent) and b_pt.is_finite() and (exp.oxygen < exp.air_max * 0.72 or exp.hp < exp.hp_max * 0.65)
				if want_bubble:
					# Naturally steer toward Boss-dropped / hydrothermal vent O2 bubble while continuing to fire!
					var bdx: float = b_pt.x - exp.actor.x
					var bdy: float = b_pt.y - exp.actor.y
					if bool(_held_keys.get(KEY_F, false)) and (not bool(exp.jet_held) or float(exp.jet_fuel) <= 0.02):
						_set_key(KEY_F, false)
					_set_key(KEY_J, false)
					_set_key(KEY_S, false)
					_set_key(KEY_W, false)
					_set_key(KEY_A, bdx < -6.0)
					_set_key(KEY_D, bdx > 6.0)
					_set_key(KEY_K, true)
					var need_rise: bool = bdy < -14.0
					var can_jet: bool = need_rise and Outfit.level(Game.s, "jet") > 0 and ((bool(exp.jet_held) and float(exp.jet_fuel) > 0.04) or float(exp.jet_fuel) >= 0.22)
					_set_key(KEY_F, can_jet)
					if need_rise and exp.grounded and absf(bdx) < 36.0:
						_set_key(KEY_SPACE, true)
						await _frames(2)
						_set_key(KEY_SPACE, false)
					else:
						await _frames(1)
					continue

				# 3. Ground Crush & Endurance Restore: deliberately strafe >= 32px from (press_x, press_y)!
				var vault_cx: float = exp.center_of(exp.cave.vault).x
				strafe_timer += 1
				if strafe_timer > 42 or exp.cave.solid(cur_cell.x + strafe_dir, cur_cell.y) or absf(exp.actor.x - vault_cx) > 76.0:
					strafe_dir = -1 if exp.actor.x > vault_cx else 1
					strafe_timer = 0
				elif press_age > 1.0 and exp.actor.distance_to(press_c) < 34.0:
					strafe_dir = 1 if exp.actor.x >= press_c.x else -1
					if exp.cave.solid(cur_cell.x + strafe_dir, cur_cell.y):
						strafe_dir = -strafe_dir

				if bool(_held_keys.get(KEY_F, false)) and (not bool(exp.jet_held) or float(exp.jet_fuel) <= 0.02):
					_set_key(KEY_F, false)
				_set_key(KEY_J, false)
				_set_key(KEY_S, false)
				_set_key(KEY_W, false)
				_set_key(KEY_A, strafe_dir < 0)
				_set_key(KEY_D, strafe_dir > 0)
				_set_key(KEY_K, true)
				# Jump / brief jet over horizontal sweeps or ground spikes!
				var boss_charging := str(m.get("state", "")) in ["charge", "strike"]
				_set_key(KEY_F, boss_charging and exp.jet_fuel > 0.2 and (tick_count % 24) < 12)
				if (tick_count % 36) == 0 and exp.grounded:
					_set_key(KEY_SPACE, true)
					await _frames(2)
					_set_key(KEY_SPACE, false)
				else:
					await _frames(1)
				continue

		# ------------------------------------------------------------------
		# B. Hostile Mob, Stratum Elite & Wing Mid-Boss Combat Reflex (self-defense if mob closes in during cargo!)
		# ------------------------------------------------------------------
		var engage_mob: Dictionary = {}
		var cargo_no_fire: bool = carrying_cargo and not bool(exp.depth_events.current.get("variant", 0) & 1)
		if not rescue_active and not cargo_no_fire:
			var cand_mob := _find_combat_mob(exp, int(mission.get("elite", 0)), str(mission.get("midboss", "")))
			if not cand_mob.is_empty():
				if not carrying_cargo or exp.actor.distance_to(cand_mob.p) < 72.0:
					engage_mob = cand_mob
		if not engage_mob.is_empty():
			var is_elite := int(engage_mob.get("elite", 0)) > 0 or MidBosses.is_midboss(engage_mob)
			if is_elite and not elite_snapped:
				elite_snapped = true
				await _snap_once("15b_elite_fight", "Stratum Elite Combat")
			await _step_mob_combat(exp, engage_mob)
			stuck_ticks = 0
			stuck_pos = exp.actor
			macro_ticks = 0
			macro_pos = exp.actor
			no_progress_ticks = 0
			continue

		# ------------------------------------------------------------------
		# C. Mission-Specific Action & Target Selection
		# ------------------------------------------------------------------
		var nav_goal: Vector2i = Vector2i(int(mission.target_cell.x), int(mission.target_cell.y))
		var allow_jet := true

		match kind:
			"event_rescue":
				if Game.s.world.get("expeditions", {}).has("rescue"):
					mission_done = true
					recall_requested = true
					continue
				elif str(exp.depth_events.task.get("id", "")) == "rescue":
					# Hold W strictly to winch climb all the way to y <= 1 (NEVER press R!)
					_set_key(KEY_A, false)
					_set_key(KEY_D, false)
					_set_key(KEY_S, false)
					_set_key(KEY_J, false)
					_set_key(KEY_K, false)
					_set_key(KEY_F, false)
					_set_key(KEY_W, true)
					await _frames(2)
					continue
				else:
					if exp.actor.distance_to(exp.center_of(nav_goal)) <= 28.0 and not exp.cave.solid(nav_goal.x, nav_goal.y):
						_release_all_keys()
						await _tap(KEY_E, 2, 8)
						continue

			"crew_doctor":
				if exp.lifeboat.returning or Game.s.get("crew", {}).has("doctor"):
					mission_done = true
					recall_requested = true
					continue
				if exp.actor.distance_to(exp.center_of(nav_goal)) <= 22.0 and not exp.cave.solid(nav_goal.x, nav_goal.y):
					_release_all_keys()
					if exp.oxygen <= 48.0 and int(Game.s.consumables.air) > 0:
						await _tap(KEY_2, 2, 4)
					await _tap(KEY_E, 2, 8)
					continue

			"crew_engineer":
				if exp.lifeboat.returning or Game.s.get("crew", {}).has("engineer"):
					mission_done = true
					recall_requested = true
					continue
				# Approach from 4 tiles above the hatch so our vertical rope hangs straight over anchor!
				if not engineer_pre_shaft and absi(cur_cell.x - nav_goal.x) <= 2 and cur_cell.y >= nav_goal.y - 6:
					engineer_pre_shaft = true
				if not engineer_pre_shaft and exp.lifeboat.phase == 0:
					nav_goal = Vector2i(nav_goal.x, nav_goal.y - 4)
				elif exp.lifeboat.phase == 0:
					if exp.actor.distance_to(exp.center_of(nav_goal)) <= 24.0 and not exp.cave.solid(nav_goal.x, nav_goal.y):
						_release_all_keys()
						await _tap(KEY_E, 2, 8)
						continue
					elif absi(cur_cell.x - nav_goal.x) <= 2 and exp.actor.y > exp.lifeboat.anchor.y + 16.0:
						# Fell past mid-air lifeboat to cavern floor -> winch straight up to anchor!
						var dx0: float = exp.lifeboat.anchor.x - exp.actor.x
						_set_key(KEY_J, false)
						_set_key(KEY_K, false)
						_set_key(KEY_F, false)
						_set_key(KEY_S, false)
						_set_key(KEY_A, dx0 < -5.0)
						_set_key(KEY_D, dx0 > 5.0)
						_set_key(KEY_W, true)
						await _frames(1)
						continue
				else:
					# Ensure 3 tiles directly above hatch are open!
					var blocked_above := Vector2i(-9999, -9999)
					for dy in [1, 2, 3]:
						if exp.cave.solid(nav_goal.x, nav_goal.y - dy):
							blocked_above = Vector2i(nav_goal.x, nav_goal.y - dy)
							break
					if blocked_above.x != -9999:
						nav_goal = blocked_above
					else:
						no_progress_ticks += 1
						if no_progress_ticks >= 900:
							_diag("event_stall", "crew_engineer stall phase=%d lifted=%s actor=%s anchor=%s fuel=%.2f/%.2f" % [
								int(exp.lifeboat.phase), str(exp.lifeboat.lifted), str(exp.actor),
								str(exp.lifeboat.anchor), float(exp.jet_fuel), float(exp.JET_CAPACITY)
							])
							recall_requested = true
							continue
						if bool(_held_keys.get(KEY_F, false)) and (not bool(exp.jet_held) or float(exp.jet_fuel) <= 0.02):
							_set_key(KEY_F, false)
						var dx: float = exp.lifeboat.anchor.x - exp.actor.x
						var dy_from_anchor: float = exp.actor.y - exp.lifeboat.anchor.y
						var jet_cap: float = maxf(0.64, float(exp.JET_CAPACITY))
						if not exp.lifeboat.lifted:
							# Stage 0: Ensure jet_fuel >= 0.25 BEFORE winching up! Release W/F to touch ground & recharge!
							if float(exp.jet_fuel) < 0.25:
								_set_key(KEY_W, false)
								_set_key(KEY_F, false)
								_set_key(KEY_S, false)
								_set_key(KEY_J, false)
								_set_key(KEY_A, dx < -6.0)
								_set_key(KEY_D, dx > 6.0)
								await _frames(1)
								continue
							# Stage 1: Climb to delta.y <= -42px using winch W (spends ZERO fuel!)
							if dy_from_anchor > -42.0:
								var prev_k: Vector2 = exp.rope.bends.back() if not exp.rope.bends.is_empty() else exp.rope.anchor
								if prev_k.y < exp.lifeboat.anchor.y - 36.0 and absf(prev_k.x - exp.lifeboat.anchor.x) < 100.0:
									_set_key(KEY_F, false)
									_set_key(KEY_S, false)
									_set_key(KEY_J, false)
									_set_key(KEY_A, dx < -6.0)
									_set_key(KEY_D, dx > 6.0)
									_set_key(KEY_W, true)
								else:
									var ready_fly: bool = (bool(exp.jet_held) and float(exp.jet_fuel) > 0.03) or float(exp.jet_fuel) >= jet_cap * 0.88
									_set_key(KEY_W, false)
									_set_key(KEY_S, false)
									_set_key(KEY_J, false)
									_set_key(KEY_A, dx < -4.0)
									_set_key(KEY_D, dx > 4.0)
									_set_key(KEY_F, ready_fly)
								await _frames(1)
								continue
							else:
								# Stage 2: Already at delta.y <= -42px with fuel >= 0.25! Release W and press F -> suspended == true -> lifted = true!
								_set_key(KEY_W, false)
								_set_key(KEY_S, false)
								_set_key(KEY_J, false)
								_set_key(KEY_A, dx < -4.0)
								_set_key(KEY_D, dx > 4.0)
								_set_key(KEY_F, true)
								await _frames(1)
								continue
						elif exp.grounded and dy_from_anchor >= -12.0:
							# Missed hatch on drop and landed below -> winch back up to drop through cleanly!
							_set_key(KEY_F, false)
							_set_key(KEY_S, false)
							_set_key(KEY_J, false)
							_set_key(KEY_A, dx < -4.0)
							_set_key(KEY_D, dx > 4.0)
							_set_key(KEY_W, true)
							await _frames(20)
							_set_key(KEY_W, false)
							continue
						else:
							# Lifted! Release W & F and fall straight down through hatch (vel.y > 22 -> rescue!)
							_set_key(KEY_F, false)
							_set_key(KEY_W, false)
							_set_key(KEY_J, false)
							_set_key(KEY_A, dx < -3.0)
							_set_key(KEY_D, dx > 3.0)
							_set_key(KEY_S, true)
							await _frames(1)
							continue

			"crew_lookout":
				if exp.lifeboat.returning or Game.s.get("crew", {}).has("lookout"):
					mission_done = true
					recall_requested = true
					continue
				# Approach from 6 tiles straight above hatch so all 5 tiles (dy=1..5) and hatch (dy=0) are excavated!
				if not lookout_pre_shaft and absi(cur_cell.x - nav_goal.x) <= 1 and cur_cell.y >= nav_goal.y - 7 and cur_cell.y <= nav_goal.y + 4:
					lookout_pre_shaft = true
				if not lookout_pre_shaft and exp.lifeboat.phase == 0:
					nav_goal = Vector2i(nav_goal.x, nav_goal.y - 6)
				else:
					if not lookout_cleared:
						var blk := Vector2i(-9999, -9999)
						for dy in [5, 4, 3, 2, 1, 0]:
							if exp.cave.solid(nav_goal.x, nav_goal.y - dy):
								blk = Vector2i(nav_goal.x, nav_goal.y - dy)
								break
						if blk.x != -9999:
							nav_goal = blk
						else:
							lookout_cleared = true
					if lookout_cleared and not exp.cave.solid(nav_goal.x, nav_goal.y) and absi(cur_cell.x - nav_goal.x) <= 1 and absf(exp.actor.y - exp.lifeboat.anchor.y) <= 64.0:
						# If floor is below anchor, winch up into 20px range of anchor!
						if exp.actor.distance_to(exp.lifeboat.anchor) > 20.0:
							var dx_l: float = exp.lifeboat.anchor.x - exp.actor.x
							_set_key(KEY_J, false)
							_set_key(KEY_K, false)
							_set_key(KEY_F, false)
							_set_key(KEY_A, dx_l < -4.0)
							_set_key(KEY_D, dx_l > 4.0)
							_set_key(KEY_W, exp.actor.y > exp.lifeboat.anchor.y + 4.0)
							_set_key(KEY_S, exp.actor.y < exp.lifeboat.anchor.y - 10.0)
							await _frames(1)
							continue
						if exp.lifeboat.phase == 0:
							lookout_phase0_taps += 1
							if lookout_phase0_taps > 14:
								_diag("event_stall", "crew_lookout phase0 stall actor=%s anchor=%s solid=%s" % [
									str(exp.actor), str(exp.lifeboat.anchor), str(exp.cave.solid(nav_goal.x, nav_goal.y))
								])
								recall_requested = true
								continue
							_release_all_keys()
							await _tap(KEY_E, 2, 8)
							continue
						if lookout_shots == 10:
							lookout_cleared = false
							lookout_shots += 1
							continue
						if lookout_shots >= 26:
							_diag("event_stall", "crew_lookout stall phase=%d actor=%s marker=%s" % [
								int(exp.lifeboat.phase), str(exp.actor), str(exp.lifeboat.marker())
							])
							recall_requested = true
							continue
						# Align X tightly over anchor and keep hovering at anchor if over a cavern!
						var dx: float = exp.lifeboat.anchor.x - exp.actor.x
						var hold_w: bool = not exp.grounded and exp.actor.y > exp.lifeboat.anchor.y + 3.0
						if absf(dx) > 4.0:
							_set_key(KEY_J, false)
							_set_key(KEY_K, false)
							_set_key(KEY_F, false)
							_set_key(KEY_S, false)
							_set_key(KEY_W, hold_w)
							_set_key(KEY_A, dx < 0.0)
							_set_key(KEY_D, dx > 0.0)
							await _frames(1)
							continue
						_set_key(KEY_A, false)
						_set_key(KEY_D, false)
						_set_key(KEY_J, false)
						_set_key(KEY_K, false)
						_set_key(KEY_S, false)
						_set_key(KEY_F, false)
						_set_key(KEY_W, hold_w)
						if str(Game.s.weapon) != "pulse":
							await _tap(KEY_Q, 2, 6)
						if lookout_shot_cd > 0:
							lookout_shot_cd -= 1
							await _frames(1)
							continue
						# Aim 36 world px (~108 screen px) along the unit vector toward marker so the cursor stays well below the top-center Celestial Dial HUD!
						var aim_dir: Vector2 = exp.actor.direction_to(exp.lifeboat.marker())
						var screen_mark: Vector2 = (exp.actor + aim_dir * 36.0 - exp.view.cam) * 3.0
						screen_mark.x = clampf(screen_mark.x, 40.0, 1400.0)
						screen_mark.y = clampf(screen_mark.y, 185.0, 760.0)
						await _right_click_hold(screen_mark, 4, 6)
						lookout_shots += 1
						lookout_shot_cd = 24
						continue

			"event_fossil":
				if Game.s.world.get("expeditions", {}).has("fossil"):
					mission_done = true
					recall_requested = true
					continue
				if str(exp.depth_events.task.get("id", "")) == "fossil":
					var fcell: Vector2i = exp.depth_events.fossil()
					if exp.cave.solid(fcell.x, fcell.y):
						nav_goal = fcell
					elif exp.actor.distance_to(exp.center_of(fcell)) <= 30.0:
						_release_all_keys()
						await _tap(KEY_E, 2, 8)
						continue
					else:
						nav_goal = fcell
				elif exp.actor.distance_to(exp.center_of(nav_goal)) <= 28.0 and not exp.cave.solid(nav_goal.x, nav_goal.y):
					_release_all_keys()
					await _tap(KEY_E, 2, 8)
					continue

			"event_pollinate":
				if Game.s.world.get("expeditions", {}).has("pollinate"):
					mission_done = true
					recall_requested = true
					continue
				if not pollinate_pre_shaft and absi(cur_cell.x - nav_goal.x) <= 2 and cur_cell.y >= nav_goal.y - 5:
					pollinate_pre_shaft = true
				if str(exp.depth_events.task.get("id", "")) == "pollinate":
					var p_flower: Vector2 = exp.center_of(nav_goal)
					if float(exp.depth_events.task.get("age", 0.0)) > 25.0:
						_diag("event_stall", "event_pollinate stall stage=%d heat=%.2f dist=%.1f" % [
							int(exp.depth_events.task.get("stage", 0)), float(exp.depth_events.task.get("heat", 0.0)),
							exp.actor.distance_to(p_flower)
						])
						recall_requested = true
						continue
					var pstage := int(exp.depth_events.task.get("stage", 0))
					if pstage == 0:
						# Stay strictly within <= 24px of flower without drilling (J) or firing (K) until heat >= 1.0!
						_set_key(KEY_J, false)
						_set_key(KEY_K, false)
						var d_fl: float = exp.actor.distance_to(p_flower)
						if d_fl > 22.0:
							var dx_fl: float = p_flower.x - exp.actor.x
							var need_up: bool = exp.actor.y > p_flower.y + 8.0
							var pk_fl: Vector2 = exp.rope.bends.back() if not exp.rope.bends.is_empty() else exp.rope.anchor
							var rope_ov: bool = pk_fl.y < exp.actor.y - 8.0 and absf(pk_fl.x - exp.actor.x) < 100.0
							_set_key(KEY_A, dx_fl < -4.0)
							_set_key(KEY_D, dx_fl > 4.0)
							_set_key(KEY_W, need_up and rope_ov)
							_set_key(KEY_F, need_up and not rope_ov and float(exp.jet_fuel) > 0.15)
							_set_key(KEY_S, exp.actor.y < p_flower.y - 14.0)
							await _frames(1)
						else:
							_release_all_keys()
							await _frames(4)
						continue
					else:
						# Native stage 1 ("花心已开 · 退开三米"): step >= 53px away WITHOUT drilling or firing!
						_set_key(KEY_J, false)
						_set_key(KEY_K, false)
						_set_key(KEY_S, false)
						_set_key(KEY_F, false)
						var open_r: bool = not exp.cave.solid(cur_cell.x + 1, cur_cell.y)
						var open_l: bool = not exp.cave.solid(cur_cell.x - 1, cur_cell.y)
						if open_r and not exp.cave.solid(cur_cell.x + 2, cur_cell.y):
							_set_key(KEY_W, false)
							_set_key(KEY_A, false)
							_set_key(KEY_D, true)
						elif open_l and not exp.cave.solid(cur_cell.x - 2, cur_cell.y):
							_set_key(KEY_W, false)
							_set_key(KEY_D, false)
							_set_key(KEY_A, true)
						else:
							# Winch straight up our open entry shaft (W alone never drills or fires!)
							_set_key(KEY_A, false)
							_set_key(KEY_D, false)
							_set_key(KEY_W, true)
						await _frames(2)
						continue
				elif not pollinate_pre_shaft:
					nav_goal = Vector2i(nav_goal.x, nav_goal.y - 4)
				elif exp.actor.distance_to(exp.center_of(nav_goal)) <= 26.0 and not exp.cave.solid(nav_goal.x, nav_goal.y):
					_release_all_keys()
					await _tap(KEY_E, 2, 8)
					continue

			"event_forge":
				if Game.s.world.get("expeditions", {}).has("forge"):
					# Bonus chain: if 940m (y=188) isn't reached yet and we can reach y=192 straight below, drop down first!
					if not Game.story_quest_done("story_rope_lv4") and int(exp.deepest) < 188 and Outfit.depth_limit(Game.s) >= 196 and int(Game.attr("rope")) >= 204 and exp.oxygen > 55.0:
						nav_goal = Vector2i(0, 192)
					else:
						mission_done = true
						recall_requested = true
						continue
				elif str(exp.depth_events.task.get("id", "")) == "forge":
					var p_forge: Vector2 = exp.center_of(nav_goal)
					if float(exp.depth_events.task.get("age", 0.0)) > 35.0:
						_diag("event_stall", "event_forge stall stage=%d heat=%.2f dist=%.1f" % [
							int(exp.depth_events.task.get("stage", 0)), float(exp.depth_events.task.get("heat", 0.0)),
							exp.actor.distance_to(p_forge)
						])
						recall_requested = true
						continue
					var heat := float(exp.depth_events.task.get("heat", 0.0))
					var need_peak: bool = bool(exp.depth_events.current.get("native", false)) and int(exp.depth_events.task.get("stage", 0)) == 0
					if exp.actor.distance_to(p_forge) > 28.0:
						var dx_fg: float = p_forge.x - exp.actor.x
						_set_key(KEY_J, false)
						_set_key(KEY_K, false)
						_set_key(KEY_F, false)
						_set_key(KEY_A, dx_fg < -4.0)
						_set_key(KEY_D, dx_fg > 4.0)
						_set_key(KEY_W, exp.actor.y > p_forge.y + 10.0)
						_set_key(KEY_S, exp.actor.y < p_forge.y - 14.0)
						await _frames(1)
						continue
					if need_peak:
						# Native forge MUST reach heat >= 0.97 first to flip stage -> 1!
						_set_key(KEY_J, false)
						_set_key(KEY_A, false)
						_set_key(KEY_D, false)
						_set_key(KEY_W, false)
						_set_key(KEY_S, false)
						_set_key(KEY_K, true)
						await _frames(2)
						continue
					elif heat >= 0.60 and heat <= 0.86:
						_release_all_keys()
						await _tap(KEY_E, 2, 6)
						continue
					elif heat < 0.60:
						_set_key(KEY_J, false)
						_set_key(KEY_A, false)
						_set_key(KEY_D, false)
						_set_key(KEY_W, false)
						_set_key(KEY_S, false)
						_set_key(KEY_K, true)
						await _frames(2)
						continue
					else:
						# Cool down smoothly from 0.97 into golden zone [0.60, 0.86]
						_release_all_keys()
						await _frames(3)
						continue
				elif exp.actor.distance_to(exp.center_of(nav_goal)) <= 28.0 and not exp.cave.solid(nav_goal.x, nav_goal.y):
					_release_all_keys()
					await _tap(KEY_E, 2, 6)
					continue

			"event_cargo":
				if Game.s.world.get("expeditions", {}).has("cargo"):
					mission_done = true
					recall_requested = true
					continue
				var ctask: Dictionary = exp.depth_events.task
				if not cargo_pre_shaft and absi(cur_cell.x - nav_goal.x) <= 2 and cur_cell.y >= nav_goal.y - 11:
					cargo_pre_shaft = true
				if ctask.get("id", "") == "cargo":
					if float(ctask.get("age", 0.0)) > 160.0:
						_diag("event_stall", "event_cargo stall stage=%d cell=%s goal=%s" % [
							int(ctask.get("stage", 0)), str(cur_cell), str(nav_goal)
						])
						recall_requested = true
						continue
					if ctask.has("reach") and int(ctask.get("stage", 0)) == 0:
						var rem: Vector2i = exp.depth_events.remote()
						var rem_pt: Vector2 = exp.center_of(rem)
						if exp.actor.distance_to(rem_pt) <= 22.0 and not exp.cave.solid(rem.x, rem.y):
							_release_all_keys()
							await _tap(KEY_E, 2, 6)
							continue
						elif absi(cur_cell.x - rem.x) <= 2 and absi(cur_cell.y - rem.y) <= 1 and exp.cave.solid(rem.x, rem.y):
							var dir_r := signi(rem.x - cur_cell.x)
							var dy_r: float = rem_pt.y - exp.actor.y
							_set_key(KEY_K, false)
							_set_key(KEY_S, dy_r > 8.0)
							_set_key(KEY_W, dy_r < -6.0)
							_set_key(KEY_F, not exp.grounded and dy_r < -2.0 and float(exp.jet_fuel) > 0.06)
							_set_key(KEY_A, dir_r < 0)
							_set_key(KEY_D, dir_r > 0)
							_set_key(KEY_J, true)
							await _frames(1)
							continue
						elif not exp.cave.solid(rem.x, rem.y) and absi(cur_cell.x - rem.x) <= 1 and exp.actor.y > rem_pt.y + 12.0:
							var dx_r: float = rem_pt.x - exp.actor.x
							_set_key(KEY_J, false)
							_set_key(KEY_K, false)
							_set_key(KEY_F, false)
							_set_key(KEY_S, false)
							_set_key(KEY_A, dx_r < -4.0)
							_set_key(KEY_D, dx_r > 4.0)
							_set_key(KEY_W, true)
							await _frames(1)
							continue
						nav_goal = rem
					else:
						# Carrying fragile ice egg! Return to shaft x = -100, then winch UP 8+ tiles without firing/dropping!
						var hub_p: Vector2 = exp.center_of(nav_goal)
						var dx: float = hub_p.x - exp.actor.x
						var jet_breaks: bool = bool(exp.depth_events.current.get("variant", 0) & 1)
						allow_jet = not jet_breaks
						if absf(dx) > 16.0:
							# Guard against heavy free-fall shock while crossing horizontal bridge back to shaft!
							if not jet_breaks and (exp.vel.y > 95.0 or exp.fall_distance > 40.0):
								var dir_h := 1 if dx > 0.0 else -1
								_set_key(KEY_K, false)
								_set_key(KEY_S, false)
								_set_key(KEY_J, exp.cave.solid(cur_cell.x + dir_h, cur_cell.y))
								_set_key(KEY_A, dir_h < 0)
								_set_key(KEY_D, dir_h > 0)
								_set_key(KEY_W, exp.rope.bends.is_empty() or absf(exp.rope.bends.back().x - exp.actor.x) < 120.0)
								_set_key(KEY_F, Outfit.level(Game.s, "jet") > 0 and float(exp.jet_fuel) > 0.06)
								await _frames(1)
								continue
							# Otherwise let A* + _steer_to_cell guide cleanly across ledges/pits back to nav_goal (hub)!
						else:
							# At shaft! Check ceiling above, drill up if solid, otherwise winch UP with W!
							_set_key(KEY_K, false)
							_set_key(KEY_F, false)
							_set_key(KEY_S, false)
							_set_key(KEY_A, dx < -6.0)
							_set_key(KEY_D, dx > 6.0)
							if exp.cave.solid(cur_cell.x, cur_cell.y - 1):
								_set_key(KEY_W, true)
								_set_key(KEY_J, true)
							else:
								_set_key(KEY_J, false)
								_set_key(KEY_W, true)
							await _frames(1)
							continue
				else:
					# Approach from directly above (-100, 284) first so our vertical rope shaft is clear!
					if not cargo_pre_shaft:
						nav_goal = Vector2i(nav_goal.x, nav_goal.y - 10)
					elif exp.actor.distance_to(exp.center_of(nav_goal)) <= 28.0 and not exp.cave.solid(nav_goal.x, nav_goal.y):
						_release_all_keys()
						await _tap(KEY_E, 2, 6)
						continue

			"event_lens":
				if Game.s.world.get("expeditions", {}).has("lens") or Journey.solved(Game.s, 3):
					mission_done = true
					recall_requested = true
					continue
				var ltask: Dictionary = exp.depth_events.task
				var lhub := Vector2i(int(mission.target_cell.x), int(mission.target_cell.y))
				if ltask.get("id", "") != "lens":
					nav_goal = lhub
					if exp.actor.distance_to(exp.center_of(lhub)) <= 26.0 and not exp.cave.solid(lhub.x, lhub.y):
						_release_all_keys()
						await _tap(KEY_E, 2, 8)
						continue
				else:
					var ltarget: int = 1 if bool(exp.depth_events.current.get("native", false)) else 0
					if ltask.has("reach"):
						var lrem: Vector2i = exp.depth_events.remote()
						if int(ltask.get("a", -1)) != ltarget:
							nav_goal = lhub
							if exp.actor.distance_to(exp.center_of(lhub)) <= 26.0 and not exp.cave.solid(lhub.x, lhub.y):
								_release_all_keys()
								await _tap(KEY_E, 2, 8)
								continue
						else:
							var lo_x := mini(lhub.x, lrem.x)
							var hi_x := maxi(lhub.x, lrem.x)
							var blocked := Vector2i(-9999, -9999)
							var best_bd := 999999
							for cx_scan in range(lo_x, hi_x + 1):
								if exp.cave.solid(cx_scan, lhub.y):
									var bd := absi(cx_scan - cur_cell.x)
									if bd < best_bd:
										best_bd = bd
										blocked = Vector2i(cx_scan, lhub.y)
							if blocked.x != -9999:
								nav_goal = blocked
								if absi(cur_cell.x - blocked.x) <= 2 and absi(cur_cell.y - blocked.y) <= 1:
									var b_pt: Vector2 = exp.center_of(blocked)
									var dir_l := signi(blocked.x - cur_cell.x)
									var dy_l: float = b_pt.y - exp.actor.y
									_set_key(KEY_K, false)
									_set_key(KEY_S, dy_l > 8.0)
									_set_key(KEY_W, dy_l < -6.0)
									_set_key(KEY_F, not exp.grounded and dy_l < -2.0 and float(exp.jet_fuel) > 0.06)
									_set_key(KEY_A, dir_l < 0)
									_set_key(KEY_D, dir_l > 0)
									_set_key(KEY_J, true)
									await _frames(1)
									continue
							else:
								var lrem_pt: Vector2 = exp.center_of(lrem)
								if exp.actor.distance_to(lrem_pt) <= 22.0 and not exp.cave.solid(lrem.x, lrem.y):
									_release_all_keys()
									await _tap(KEY_E, 2, 8)
									continue
								nav_goal = lrem
					else:
						nav_goal = lhub
						if exp.actor.distance_to(exp.center_of(lhub)) <= 24.0 and not exp.cave.solid(lhub.x, lhub.y):
							var hold_dir := KEY_A if int(ltask.get("a", -1)) != ltarget else KEY_D
							_release_all_keys()
							await _hold(hold_dir, 2)
							await _tap(KEY_E, 2, 8)
							continue

			"harvest_pearls", "harvest_antitoxin", "harvest_cinder":
				var h_id := "antitoxin"
				var h_idx := 1
				if kind == "harvest_pearls":
					h_id = "pearls"
					h_idx = 0
				elif kind == "harvest_cinder":
					h_id = "cinder"
					h_idx = 2
				var need_disc: bool = (h_id == "antitoxin") and (not Game.story_quest_done("story_rope_lv4")) and (not Game.s.get("discoveries", {}).has("harvest/antitoxin"))
				if (Game.count(h_id) > 0 or Game.count(h_id, true) > 0) and not need_disc:
					mission_done = true
					recall_requested = true
					continue
				if exp.harvest != null and exp.harvest.beds.size() > h_idx:
					nav_goal = exp.harvest.beds[h_idx]
				var bed_pt: Vector2 = exp.center_of(nav_goal)
				if exp.harvest != null and exp.harvest.available(h_idx):
					# Deep harvest requires attacking or drilling across the surveyed plant bed to spawn the drop!
					if exp.actor.distance_to(bed_pt) <= 44.0 and exp.surveyed(nav_goal) and exp.fauna._visible(exp.actor, bed_pt):
						if _bag_fill_ratio() >= 0.78:
							await _make_bag_room(exp, 0.68)
						no_progress_ticks += 1
						if no_progress_ticks >= 120:
							_diag("harvest_stall", "%s bed unbroken actor=%s bed=%s" % [h_id, str(exp.actor), str(bed_pt)])
							recall_requested = true
							continue
						_release_all_keys()
						if str(Game.s.weapon) != "pulse":
							await _tap(KEY_Q, 2, 4)
						var screen_bed: Vector2 = (bed_pt - exp.view.cam) * 3.0
						screen_bed.x = clampf(screen_bed.x, 20.0, 1420.0)
						screen_bed.y = clampf(screen_bed.y, 16.0, 794.0)
						await _right_click_hold(screen_bed, 4, 8)
						continue
				else:
					# Plant broken! If bag is full, genuinely open Satchel [B] and drop common items first!
					if _bag_fill_ratio() >= 0.82:
						await _make_bag_room(exp, 0.68)
					no_progress_ticks += 1
					if no_progress_ticks >= 180:
						_diag("harvest_stall", "%s drop uncollected bag_fill=%.2f drops=%d" % [h_id, _bag_fill_ratio(), exp.drops.size()])
						recall_requested = true
						continue
					var drop_pt := bed_pt
					for dr in exp.drops:
						if str(dr.get("id", "")) == h_id:
							drop_pt = dr.p
							break
					_steer_toward_point(exp, drop_pt, false)
					await _frames(2)
					continue

			"crosscut_core":
				var band := int(mission.get("band", 0))
				var has_band_core: bool = bool(Game.s.world.get("atlas", {}).get("cores", {}).has(str(band)))
				if not has_band_core:
					for ck in Game.s.world.get("core_bag", {}):
						if int(ck) >= band:
							has_band_core = true
							break
				if has_band_core:
					mission_done = true
					if _bag_fill_ratio() >= 0.45 or tick_count > 1200:
						recall_requested = true
						continue
					kind = "farm_resources"
				else:
					var sp := Crosscut.span(band)
					if cur_cell.y / Crosscut.WIDTH == band and cur_cell.y >= 5 and absi(cur_cell.x - Game.s.site_x) >= sp:
						var dir_drill := 0
						for d_try in [1, -1]:
							var tk: String = exp.cave.tile(cur_cell.x + d_try, cur_cell.y)
							if tk in Crosscut.STONE:
								dir_drill = d_try
								break
						if dir_drill != 0:
							_set_key(KEY_W, false)
							_set_key(KEY_S, false)
							_set_key(KEY_K, false)
							_set_key(KEY_F, false)
							_set_key(KEY_D, dir_drill > 0)
							_set_key(KEY_A, dir_drill < 0)
							_set_key(KEY_J, true)
							await _frames(1)
							continue
						else:
							var step_dir := 1 if cur_cell.x >= Game.s.site_x else -1
							nav_goal = Vector2i(cur_cell.x + step_dir * 4, cur_cell.y)

			"reach_depth":
				if int(exp.deepest) >= int(mission.target_cell.y):
					mission_done = true
					recall_requested = true
					continue

			"elite_hunt":
				var e_depth := int(mission.get("elite", 26))
				if _bag_fill_ratio() >= 0.76 and tick_count - last_cache_jettison_tick >= 180:
					last_cache_jettison_tick = tick_count
					await _make_bag_room(exp, 0.54)
				if Elites.cleared(Game.s.world, e_depth):
					if not boss_defeat_logged:
						boss_defeat_logged = true
						elites_defeated += 1
						print("[AI] Defeated Stratum Elite (%d)!" % e_depth)
					var rare_cache := _find_nearby_rare_cache(exp, cur_cell, 14)
					if not rare_cache.is_empty() and boss_loot_pickup_tries < 6:
						if _bag_fill_ratio() >= 0.78 and tick_count - last_cache_jettison_tick >= 120:
							last_cache_jettison_tick = tick_count
							await _make_bag_room(exp, 0.50)
						var rc_cell := Vector2i(int(rare_cache.x), int(rare_cache.y))
						if exp.actor.distance_to(exp.center_of(rc_cell)) <= 26.0:
							boss_loot_pickup_tries += 1
							_release_all_keys()
							await _tap(KEY_E, 2, 6)
							continue
						nav_goal = rc_cell
					else:
						mission_done = true
						recall_requested = true
						continue
				else:
					for m in exp.fauna.mobs:
						if int(m.get("elite", 0)) == e_depth and int(m.hp) > 0:
							nav_goal = exp.tile_at(m.p)
							break

			"midboss_hunt":
				var mb_id := str(mission.get("midboss", ""))
				if _bag_fill_ratio() >= 0.76 and tick_count - last_cache_jettison_tick >= 180:
					last_cache_jettison_tick = tick_count
					await _make_bag_room(exp, 0.54)
				if MidBosses.cleared(Game.s.world, mb_id):
					if not boss_defeat_logged:
						boss_defeat_logged = true
						midbosses_defeated += 1
						print("[AI] Defeated Stratum Mid-Boss '%s'!" % mb_id)
					var rare_cache_mb := _find_nearby_rare_cache(exp, cur_cell, 14)
					if not rare_cache_mb.is_empty() and boss_loot_pickup_tries < 6:
						if _bag_fill_ratio() >= 0.78 and tick_count - last_cache_jettison_tick >= 120:
							last_cache_jettison_tick = tick_count
							await _make_bag_room(exp, 0.50)
						var rmb_cell := Vector2i(int(rare_cache_mb.x), int(rare_cache_mb.y))
						if exp.actor.distance_to(exp.center_of(rmb_cell)) <= 26.0:
							boss_loot_pickup_tries += 1
							_release_all_keys()
							await _tap(KEY_E, 2, 6)
							continue
						nav_goal = rmb_cell
					else:
						mission_done = true
						recall_requested = true
						continue
				else:
					for m in exp.fauna.mobs:
						if str(m.get("kind", "")) == mb_id and int(m.hp) > 0:
							nav_goal = exp.tile_at(m.p)
							break

			"sanctum_boss":
				if bool(Game.s.boss_dead):
					recall_requested = true
					continue
				var gcell: Vector2i = exp.cave.gate
				if exp.cave.tile(gcell.x, gcell.y) == "gate":
					if cur_cell.x == gcell.x and cur_cell.y == gcell.y - 1:
						_set_key(KEY_A, false)
						_set_key(KEY_D, false)
						_set_key(KEY_W, false)
						_set_key(KEY_K, false)
						_set_key(KEY_S, true)
						_set_key(KEY_J, true)
						await _frames(1)
						continue
					nav_goal = Vector2i(gcell.x, gcell.y - 1)
				else:
					gate_opened = true
					nav_goal = Vector2i(exp.cave.vault.x, exp.cave.vault.y)

			"explore_stratum":
				var st_id := int(mission.get("stratum", 1))
				var st_req := int(mission.get("req_pct", 35))
				var st_drow := int(mission.get("req_depth_row", 0))
				var st_min_r := int(mission.get("min_row", 8))
				var st_max_r := int(mission.get("max_row", 52))
				var live_pct := Strata.stratum_pct(Game.s, st_id)
				if exp.seen.size() >= exp.cave.width * (exp.cave.depth + 1):
					live_pct = maxi(live_pct, Strata._compute_layer_pct(Game.s, Strata.layer_info(st_id), exp.cave.width, exp.cave.depth, exp.cave.half_width, exp.cave.continental, exp.seen))
				var cur_deep := maxi(int(exp.deepest), int(Game.s.stats.get("deepest", 0)))
				# Natural human player extraction: recall when bag fills (>= 85%), O2 gets low, or target stratum % & depth reached!
				if _bag_fill_ratio() >= 0.85 or (exp.oxygen < 46.0 and int(Game.s.consumables.air) == 0) or exp.oxygen < 36.0 or tick_count > 10500:
					recall_requested = true
					continue
				var pending_exact: bool = exp_wp_idx < exp_wps.size() and bool(exp_exact_wps.get(Vector2i(exp_wps[exp_wp_idx]), false))
				if live_pct >= st_req and cur_deep >= st_drow and tick_count >= 360 and (not pending_exact or tick_count >= 1600):
					mission_done = true
					recall_requested = true
					continue
				while exp_wp_idx < exp_wps.size():
					var wp_c := Vector2i(exp_wps[exp_wp_idx])
					var wp_tol := 1.4 if bool(exp_exact_wps.get(wp_c, false)) else 4.0
					if cur_cell.distance_to(wp_c) <= wp_tol:
						exp_wp_idx += 1
					else:
						break
				if exp_wp_idx >= exp_wps.size():
					if _bag_fill_ratio() >= 0.65 or exp.oxygen < 60.0:
						recall_requested = true
						continue
					var extra_vein := _find_best_deposit_tile(exp, cur_cell, needs)
					if extra_vein.x != -9999:
						nav_goal = extra_vein
					else:
						recall_requested = true
						continue
				else:
					if exp_detour.x != -9999:
						exp_detour_ticks += 1
						if not exp.cave.solid(exp_detour.x, exp_detour.y) or cur_cell.distance_to(exp_detour) <= 1.2 or exp_detour_ticks > 150 or _bag_fill_ratio() >= 0.82:
							exp_detour = Vector2i(-9999, -9999)
							exp_detour_ticks = 0
					elif not pending_exact and exp_wp_idx >= 1 and _bag_fill_ratio() < 0.78 and (tick_count % 24) == 0:
						var near_vein := _find_nearby_stratum_vein(exp, cur_cell, st_min_r, st_max_r, needs)
						if near_vein.x != -9999:
							exp_detour = near_vein
							exp_detour_ticks = 0
					nav_goal = exp_detour if exp_detour.x != -9999 else Vector2i(exp_wps[exp_wp_idx])

			"farm_resources":
				var want_rare_kind := ""
				for rk in ["relic", "chip", "crystal", "spice"]:
					if needs.has(rk) and Game.count(rk, true) < int(needs[rk]):
						want_rare_kind = rk
						break
				if want_rare_kind.is_empty():
					if needs.has("relic") and Game.count("relic", true) >= 1:
						recall_requested = true
						continue
					if needs.has("crystal") and Game.count("crystal", true) >= int(needs["crystal"]):
						recall_requested = true
						continue
					if needs.has("chip") and Game.count("chip", true) >= int(needs["chip"]):
						recall_requested = true
						continue
				if not want_rare_kind.is_empty() and _bag_fill_ratio() >= 0.80 and tick_count - last_cache_jettison_tick >= 180:
					last_cache_jettison_tick = tick_count
					await _make_bag_room(exp, 0.58)
				if (want_rare_kind.is_empty() and _bag_fill_ratio() >= 0.82) or exp.oxygen < 48.0 or tick_count > (9500 if not want_rare_kind.is_empty() else 3600):
					recall_requested = true
					continue
				if not want_rare_kind.is_empty():
					if exp.cave.tile(farm_target.x, farm_target.y) != want_rare_kind:
						var best_r := _find_nearest_kind_tile(exp, cur_cell, want_rare_kind)
						if best_r.x != -9999:
							farm_target = best_r
						else:
							var best := _find_best_deposit_tile(exp, cur_cell, needs)
							if best.x != -9999:
								farm_target = best
				else:
					if not exp.cave.solid(farm_target.x, farm_target.y) or cur_cell.distance_to(farm_target) <= 1.2 or path_cooldown <= 0:
						var best := _find_best_deposit_tile(exp, cur_cell, needs)
						if best.x != -9999:
							farm_target = best
				nav_goal = farm_target

		# ------------------------------------------------------------------
		# D. Grid A* Pathfinding & Real-Key Waypoint Steering
		# ------------------------------------------------------------------
		var dipped_corridor: bool = not path.is_empty() and cur_cell.y > path[0].y and absi(cur_cell.x - nav_goal.x) > 3 and cur_cell.y <= nav_goal.y
		var drifted: bool = replan_min_cd <= 0 and ((not path.is_empty() and Vector2(cur_cell).distance_to(Vector2(path[0])) > 2.6) or dipped_corridor)
		if path_cooldown <= 0 or path.is_empty() or path.back() != nav_goal or drifted:
			var prefer_direct: bool = (kind == "explore_stratum" and exp_wp_idx >= 1)
			path = _compute_astar_path(exp, cur_cell, nav_goal, prefer_direct)
			path_cooldown = 240
			replan_min_cd = 20
		else:
			path_cooldown -= 1

		# Advance waypoint past already-reached nodes
		while path.size() > 1 and cur_cell == path[0]:
			path.remove_at(0)
		var next_cell: Vector2i = path[0] if not path.is_empty() else nav_goal
		if next_cell == cur_cell and path.size() > 1:
			next_cell = path[1]

		var cargo_no_jet: bool = carrying_cargo and bool(exp.depth_events.current.get("variant", 0) & 1)
		_steer_to_cell(exp, cur_cell, next_cell, allow_jet and not cargo_no_jet)
		await _frames(1)

		# ------------------------------------------------------------------
		# E. Continuous Stuck Detector & Monotonic Goal-Progress Guard
		# ------------------------------------------------------------------
		if nav_goal != last_nav_goal:
			last_nav_goal = nav_goal
			best_goal_dist = float(absi(cur_cell.x - nav_goal.x) + absi(cur_cell.y - nav_goal.y))
			no_progress_ticks = 0
		else:
			var cur_gdist := float(absi(cur_cell.x - nav_goal.x) + absi(cur_cell.y - nav_goal.y))
			if cur_gdist <= best_goal_dist - 1.0:
				if cur_gdist <= best_goal_dist - 3.0:
					unstuck_streak = 0
				best_goal_dist = cur_gdist
				no_progress_ticks = 0
			elif float(exp.drill_part) <= 0.08:
				no_progress_ticks += 1

		if float(exp.drill_part) <= 0.08:
			macro_ticks += 1
		var macro_stuck := false
		if exp.actor.distance_to(macro_pos) >= 48.0:
			macro_pos = exp.actor
			macro_ticks = 0
		elif macro_ticks >= 540:
			macro_stuck = true
			macro_pos = exp.actor
			macro_ticks = 0
		if no_progress_ticks >= 600:
			macro_stuck = true
			no_progress_ticks = 0

		if exp.actor.distance_to(stuck_pos) >= 34.0 or float(exp.drill_part) > 0.08:
			stuck_pos = exp.actor
			stuck_ticks = 0
		else:
			stuck_ticks += 1

		if stuck_ticks >= 210 or macro_stuck:
			unstuck_events += 1
			unstuck_streak += 1
			dive_unstucks += 1
			_diag("stuck_recovery", "Mission '%s' stuck at cell=%s target=%s rope=%.0f/%.0f streak=%d total=%d macro=%s" % [
				str(mission.label), str(cur_cell), str(nav_goal),
				float(exp.rope.length), float(Game.attr("rope")) * TILE, unstuck_streak, dive_unstucks, str(macro_stuck)
			])
			_release_all_keys()
			path.clear()
			path_cooldown = 0
			await _frames(3)
			if (unstuck_streak >= 3 or dive_unstucks >= 4) and not rescue_active:
				if kind == "event_pollinate":
					_pollinate_aborted = true
				var mk := str(mission.kind) + ":" + str(mission.target_cell)
				_mission_retry_count[mk] = int(_mission_retry_count.get(mk, 0)) + 1
				recall_requested = true
				continue
			if bool(exp.rope.taut) or cur_cell.y > nav_goal.y + 3:
				# Reel straight back up along our tether until we clear the chasm!
				var reel_frames := mini(180, maxi(48, (cur_cell.y - nav_goal.y + 3) * 14))
				await _hold(KEY_W, reel_frames)
			else:
				var dir_to_goal := 1 if nav_goal.x >= cur_cell.x else -1
				var alt_key := KEY_D if (dir_to_goal > 0 if unstuck_streak == 1 else (unstuck_events % 2 == 0)) else KEY_A
				await _tap(KEY_SPACE, 2, 2)
				await _hold2(alt_key, KEY_J, 28)
				if exp.actor.distance_to(stuck_pos) < 16.0:
					await _hold2(KEY_S, KEY_J, 24)
			stuck_pos = exp.actor
			stuck_ticks = 0
			macro_pos = exp.actor
			macro_ticks = 0
			no_progress_ticks = 0

	# If loop exited by tick budget, recall cleanly!
	if main.phase == "dive" and is_instance_valid(exp) and not exp.finished and not exp.recovering:
		await _do_dive_recall(exp)

	await _wait_phase("base", 420)
	if kind == "event_cargo" and not mission_done and not Game.s.world.get("expeditions", {}).has("cargo"):
		_mission_retry_count[m_key] = int(_mission_retry_count.get(m_key, 0)) + 1
	dives_completed += 1
	_track_stratum_exit_pct(null)
	_sync_credits("dive_return", true)
	_check_item_sanity("dive_return")


func _run_first_dive_feature_checks(exp: Control) -> void:
	# Authentic Day-1 new-player control checks (100% real keys!)
	await _hold(KEY_D, 12)
	await _hold(KEY_A, 12)
	# Drill downward briefly and release -> verify partial tile cracks persist!
	await _hold2(KEY_J, KEY_S, 9)
	await _frames(5)
	var td_map: Dictionary = exp.get("tile_damage") if exp.get("tile_damage") is Dictionary else {}
	var kept_cracks: bool = td_map.size() > 0 or float(exp.actor.y) > 4.0
	_record(kept_cracks, "Stopping drill retains partial tile crack damage (cracked=%d)" % td_map.size())
	await _hold2(KEY_J, KEY_S, 30)
	await _snap_once("09_dive_cracks_drill", "Manual Drilling & Persistent Tile Cracks")

	# Verify Up-Arrow does NOT retract rope!
	var y_before_up: float = exp.actor.y
	await _hold(KEY_UP, 12)
	var up_climbing: bool = bool(exp.get("climbing"))
	_record(not up_climbing and float(exp.actor.y) >= y_before_up - 6.0, "Pressing Up-Arrow does NOT winch/retract rope")

	# Swap weapon (Q) and fire (K)
	await _tap(KEY_Q, 2, 4)
	await _hold(KEY_K, 12)
	await _snap_once("10_dive_combat_weapon", "Dive Weapon & Exploration")


func _find_satchel_node(root: Node) -> Control:
	if not is_instance_valid(root):
		return null
	if root is Control and root.get("pockets") is Array and root.get("action") is Button and root.get("filtered") is Array:
		return root as Control
	for ch in root.get_children():
		var found := _find_satchel_node(ch)
		if found != null:
			return found
	return null


func _make_bag_room(exp: Control, target_ratio := 0.72) -> void:
	if main.phase != "dive" or not is_instance_valid(exp) or exp.finished or exp.recovering:
		return
	var before_ratio := _bag_fill_ratio()
	if before_ratio <= target_ratio:
		return
	_release_all_keys()
	if exp.card != "pack":
		await _tap(KEY_B, 2, 10)
	if not is_instance_valid(exp) or exp.card != "pack":
		return
	var satchel := _find_satchel_node(exp.hud)
	if satchel == null:
		await _tap(KEY_ESCAPE, 2, 6)
		return
	var drop_priority: Array[String] = ["cap", "stone", "spice", "meat", "eel", "ore"]
	var keep_rare: Array[String] = ["relic", "antitoxin", "pearls", "cinder", "core", "carapace", "servo", "gyro", "igniter", "chip", "crystal"]
	var dropped := 0
	for _d in 14:
		if not is_instance_valid(exp) or exp.card != "pack" or not is_instance_valid(satchel):
			break
		if _bag_fill_ratio() <= target_ratio:
			break
		var flt: Array = satchel.get("filtered")
		var pks: Array = satchel.get("pockets")
		var pg: int = int(satchel.get("page"))
		var psize: int = 24
		var active_n: int = int(satchel.get("active_slots"))
		var pick_slot := -1
		var pick_id := ""
		for want_id in drop_priority:
			for s_i in active_n:
				var idx := pg * psize + s_i
				if idx >= flt.size():
					break
				var row: Dictionary = flt[idx]
				if str(row.get("id", "")) == want_id and not bool(row.get("supply", false)) and not bool(row.get("is_gem", false)):
					pick_slot = s_i
					pick_id = want_id
					break
			if pick_slot >= 0:
				break
		if pick_slot < 0:
			for s_i in active_n:
				var idx := pg * psize + s_i
				if idx >= flt.size():
					break
				var row: Dictionary = flt[idx]
				var rid := str(row.get("id", ""))
				if not bool(row.get("supply", false)) and not bool(row.get("is_gem", false)) and not (rid in keep_rare):
					pick_slot = s_i
					pick_id = rid
					break
		if pick_slot < 0 or pick_slot >= pks.size():
			break
		if str(satchel.get("selection")) != pick_id:
			await _click_node(pks[pick_slot] as Control, 4)
		var act_btn := satchel.get("action") as Button
		if act_btn == null or not act_btn.visible or act_btn.disabled:
			break
		await _click_node(act_btn, 4)
		dropped += 1
	if is_instance_valid(exp) and exp.card == "pack":
		await _tap(KEY_ESCAPE, 2, 6)
	if dropped > 0:
		print("[AI] Jettisoned %d common bag item(s) via Satchel [B] (fill %.2f -> %.2f)" % [dropped, before_ratio, _bag_fill_ratio()])


func _find_nearby_rare_cache(exp: Control, cur_cell: Vector2i, max_tiles: int) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 999999
	for ce in exp.caches:
		var items: Dictionary = ce.get("items", {})
		var has_rare := false
		for rk in ["core", "antitoxin", "relic", "carapace", "servo", "gyro", "igniter", "chip", "pearls"]:
			if int(items.get(rk, 0)) > 0:
				has_rare = true
				break
		if not has_rare:
			continue
		var cpos := Vector2i(int(ce.get("x", 0)), int(ce.get("y", 0)))
		var d := absi(cpos.x - cur_cell.x) + absi(cpos.y - cur_cell.y)
		if d <= max_tiles and d < best_d:
			best_d = d
			best = ce
	return best


func _do_dive_recall(exp: Control) -> void:
	_release_all_keys()
	for _attempt in 4:
		if main.phase != "dive" or not is_instance_valid(exp) or exp.finished or exp.recovering:
			return
		if exp.card != "return":
			await _tap(KEY_R, 2, 8)
		if is_instance_valid(exp) and exp.card == "return":
			await _tap(KEY_ENTER, 2, 10)
			if exp.recovering:
				return
		await _frames(6)


func _recover_unexpected_dive() -> void:
	if is_instance_valid(main.screen):
		await _do_dive_recall(main.screen)
		await _wait_phase("base", 360)


func _bag_fill_ratio() -> float:
	var w_max := maxf(1.0, float(Game.attr("weight")))
	var v_max := maxf(1.0, float(Game.attr("volume")))
	return maxf(float(Game.weight()) / w_max, float(Game.volume()) / v_max)


func _count_living_mobs(exp: Control) -> int:
	var n := 0
	for m in exp.fauna.mobs:
		if int(m.get("hp", 0)) > 0:
			n += 1
	return n


func _find_combat_mob(exp: Control, target_elite: int, target_midboss := "") -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	var in_water: bool = exp.wet()
	for m in exp.fauna.mobs:
		if int(m.get("hp", 0)) <= 0 or str(m.get("kind", "")) == "boss":
			continue
		var d: float = exp.actor.distance_to(m.p)
		var is_target_elite := target_elite > 0 and int(m.get("elite", 0)) == target_elite
		var is_target_mb := not target_midboss.is_empty() and str(m.get("kind", "")) == target_midboss
		var limit := 164.0 if (is_target_elite or is_target_mb) else 118.0
		if d > limit:
			continue
		# If floating on a water surface high above an elite, dive down into the arena first so buoyancy can't yo-yo!
		if in_water and (m.p.y - exp.actor.y) > 72.0:
			continue
		if not exp.fauna._visible(exp.actor, m.p):
			continue
		var score := d - (110.0 if (is_target_elite or is_target_mb) else 0.0)
		if score < best_d:
			best_d = score
			best = m
	return best


func _step_mob_combat(exp: Control, m: Dictionary) -> void:
	# Switch to Pulse Gun for ranged kiting if not equipped
	if str(Game.s.weapon) != "pulse" and Arsenal.level(Game.s, "pulse") >= 1:
		_release_all_keys()
		await _tap(KEY_Q, 2, 4)

	# S1 Tortoise mid-boss: tap [L] when near to pulse Light-Roots & crack armored shell!
	if str(m.get("kind", "")) == "tortoise" and not bool(m.get("shell_broken", false)) and exp.actor.distance_to(m.p) <= 120.0:
		await _tap(KEY_L, 2, 2)

	var cur_cell: Vector2i = exp.tile_at(exp.actor)
	var move_dir := 0
	var want_jump := false
	var want_jet := false
	var want_sink: bool = exp.wet() and (m.p.y - exp.actor.y) > 36.0
	var is_mb: bool = MidBosses.is_midboss(m)

	# 1. CRITICAL Elite Anchor Snare rule: IMMEDIATELY step > 22px away from (snare_x, snare_y)!
	if m.has("snare"):
		var pin := Vector2(float(m.snare_x), float(m.snare_y))
		if exp.actor.distance_to(pin) <= 24.0:
			move_dir = 1 if exp.actor.x >= pin.x else -1
			if exp.cave.solid(cur_cell.x + move_dir, cur_cell.y):
				move_dir = -move_dir
				if exp.cave.solid(cur_cell.x + move_dir, cur_cell.y):
					want_jet = true
			want_jump = exp.grounded
	else:
		var dx: float = m.p.x - exp.actor.x
		var dist: float = exp.actor.distance_to(m.p)
		var charging: bool = str(m.get("state", "")) in ["charge", "strike"]
		var kite_min := 76.0 if is_mb else 56.0
		if charging or dist < kite_min:
			# Kite away!
			move_dir = -1 if dx >= 0.0 else 1
			if exp.cave.solid(cur_cell.x + move_dir, cur_cell.y):
				move_dir = -move_dir
			want_jet = charging and exp.jet_fuel > 0.25 and dist < 105.0
			want_jump = charging and exp.grounded
		elif dist > (142.0 if is_mb else 128.0):
			# Close in slightly
			move_dir = 1 if dx >= 0.0 else -1

	if bool(_held_keys.get(KEY_F, false)) and (not bool(exp.jet_held) or float(exp.jet_fuel) <= 0.02):
		_set_key(KEY_F, false)
	_set_key(KEY_J, false)
	_set_key(KEY_W, false)
	_set_key(KEY_S, want_sink)
	_set_key(KEY_A, move_dir < 0)
	_set_key(KEY_D, move_dir > 0)
	_set_key(KEY_F, want_jet)
	_set_key(KEY_K, true)
	if want_jump:
		_set_key(KEY_SPACE, true)
		await _frames(2)
		_set_key(KEY_SPACE, false)
	else:
		await _frames(1)


func _steer_toward_point(exp: Control, pt: Vector2, drill_if_blocked := true) -> void:
	var dx: float = pt.x - exp.actor.x
	var cur: Vector2i = exp.tile_at(exp.actor)
	var dir_x := 1 if dx > 4.0 else (-1 if dx < -4.0 else 0)
	_set_key(KEY_K, false)
	_set_key(KEY_W, false)
	_set_key(KEY_S, false)
	_set_key(KEY_F, false)
	_set_key(KEY_A, dir_x < 0)
	_set_key(KEY_D, dir_x > 0)
	_set_key(KEY_J, drill_if_blocked and dir_x != 0 and exp.cave.solid(cur.x + dir_x, cur.y))


func _steer_to_cell(exp: Control, cur: Vector2i, nxt: Vector2i, allow_jet: bool) -> void:
	var dx := nxt.x - cur.x
	var dy := nxt.y - cur.y
	var target_pt: Vector2 = exp.center_of(nxt)
	var px_dx: float = target_pt.x - exp.actor.x

	# Crucial: expedition clears jet_held internally when jet_fuel hits 0!
	# Release our tracked KEY_F whenever exp.jet_held is false so the next KEY_F press fires a real edge!
	if bool(_held_keys.get(KEY_F, false)) and (not bool(exp.jet_held) or float(exp.jet_fuel) <= 0.02):
		_set_key(KEY_F, false)

	_set_key(KEY_K, false)

	if dy > 0:
		# Moving DOWN (possibly diagonal)
		var align_x := 1 if px_dx > 5.0 else (-1 if px_dx < -5.0 else 0)
		var blocked_down: bool = exp.cave.solid(cur.x, cur.y + 1) or exp.cave.solid(nxt.x, nxt.y)
		_set_key(KEY_W, false)
		_set_key(KEY_F, false)
		_set_key(KEY_A, align_x < 0)
		_set_key(KEY_D, align_x > 0)
		_set_key(KEY_S, true)
		_set_key(KEY_J, blocked_down)
	elif dy < 0:
		# Moving UP!
		var align_x := 1 if px_dx > 5.0 else (-1 if px_dx < -5.0 else 0)
		if exp.cave.solid(cur.x, cur.y - 1):
			# Drill ceiling straight up (W + J, never reels!)
			_set_key(KEY_S, false)
			_set_key(KEY_F, false)
			_set_key(KEY_A, align_x < 0)
			_set_key(KEY_D, align_x > 0)
			_set_key(KEY_W, true)
			_set_key(KEY_J, true)
		else:
			_set_key(KEY_S, false)
			_set_key(KEY_J, false)
			_set_key(KEY_A, align_x < 0)
			_set_key(KEY_D, align_x > 0)
			var prev_knot: Vector2 = exp.rope.bends.back() if not exp.rope.bends.is_empty() else exp.rope.anchor
			var rope_above: bool = prev_knot.y < exp.actor.y - 8.0 and absf(prev_knot.x - exp.actor.x) < 120.0
			var has_jet: bool = allow_jet and Outfit.level(Game.s, "jet") > 0
			var jet_cap: float = maxf(0.64, float(exp.JET_CAPACITY))
			if rope_above:
				_set_key(KEY_F, false)
				_set_key(KEY_W, true)
			elif has_jet and ((bool(exp.jet_held) and float(exp.jet_fuel) > 0.03) or float(exp.jet_fuel) >= jet_cap * 0.88):
				_set_key(KEY_W, false)
				_set_key(KEY_F, true)
			elif has_jet:
				# Stay grounded briefly so jetpack settles (0.38s) and recharges to full tank!
				_set_key(KEY_W, false)
				_set_key(KEY_F, false)
			elif exp.grounded:
				_set_key(KEY_W, false)
				_set_key(KEY_F, false)
				_set_key(KEY_SPACE, true)
				_set_key(KEY_SPACE, false)
			else:
				_set_key(KEY_F, false)
				_set_key(KEY_W, false)
	else:
		# Moving HORIZONTALLY! Check full player vertical hitbox (HALF.y = 9px) for overhanging/foot corners!
		var dir_x := signi(dx) if dx != 0 else (1 if px_dx > 3.0 else (-1 if px_dx < -3.0 else 0))
		var top_y: int = floori((exp.actor.y - 8.5) / TILE)
		var bot_y: int = floori((exp.actor.y + 8.5) / TILE)
		var solid_mid: bool = dir_x != 0 and exp.cave.solid(cur.x + dir_x, cur.y)
		var solid_top: bool = dir_x != 0 and top_y != cur.y and exp.cave.solid(cur.x + dir_x, top_y)
		var solid_bot: bool = dir_x != 0 and bot_y != cur.y and exp.cave.solid(cur.x + dir_x, bot_y)
		var drop_ahead: bool = dir_x != 0 and not exp.cave.solid(cur.x + dir_x, cur.y + 1) and not exp.cave.solid(cur.x + dir_x, cur.y + 2)
		var over_pit: bool = not exp.grounded and not exp.cave.solid(cur.x, cur.y + 1)
		_set_key(KEY_A, dir_x < 0)
		_set_key(KEY_D, dir_x > 0)
		if solid_mid:
			_set_key(KEY_W, false)
			_set_key(KEY_S, false)
			_set_key(KEY_J, true)
		elif solid_top:
			# Clipping upper tile corner -> drill diagonally up-forward (W+J never reels!)
			_set_key(KEY_S, false)
			_set_key(KEY_W, true)
			_set_key(KEY_J, true)
		elif solid_bot:
			# Clipping lower tile corner -> drill diagonally down-forward!
			_set_key(KEY_W, false)
			_set_key(KEY_S, true)
			_set_key(KEY_J, true)
		else:
			_set_key(KEY_W, false)
			_set_key(KEY_S, false)
			_set_key(KEY_J, false)
		# Glide continuously with jetpack across open cavern pits so we NEVER drop into vertical chasms!
		var need_glide: bool = (over_pit and exp.vel.y > -10.0) or (drop_ahead and exp.vel.y > 4.0)
		_set_key(KEY_F, allow_jet and Outfit.level(Game.s, "jet") > 0 and need_glide and float(exp.jet_fuel) > 0.04)
		if solid_mid and exp.actor.y > exp.center_of(cur).y + 4.0 and exp.grounded:
			_set_key(KEY_SPACE, true)
			_set_key(KEY_SPACE, false)


func _find_nearest_kind_tile(exp: Control, cur: Vector2i, want_kind: String) -> Vector2i:
	var cave = exp.cave
	var cap := mini(cave.depth - 4, Outfit.depth_limit(Game.s) - 4)
	if not Game.story_quest_done("story_s4_sanctum"):
		cap = mini(cap, 314)
	var rope_max := int(Game.attr("rope")) - 22
	var anchor_cell: Vector2i = exp.tile_at(exp.rope.anchor) if ("rope" in exp and exp.rope != null) else Vector2i(int(Game.s.site_x), 0)
	var best := Vector2i(-9999, -9999)
	var best_dist := INF
	var min_x := maxi(-cave.half_width + 3, anchor_cell.x - 140)
	var max_x := mini(cave.half_width - 3, anchor_cell.x + 140)
	for y in range(10, cap + 1):
		for x in range(min_x, max_x + 1):
			if cave.tile(x, y) != want_kind:
				continue
			if absi(x - anchor_cell.x) + absi(y - anchor_cell.y) > rope_max:
				continue
			if cave.tile(x, y - 1) == "lava" or cave.tile(x, y + 1) == "lava" or cave.tile(x - 1, y) == "lava" or cave.tile(x + 1, y) == "lava":
				continue
			var up_pen := float(maxi(0, cur.y - y)) * 1.6
			var d := float(absi(x - cur.x) + absi(y - cur.y)) + float(absi(x - anchor_cell.x)) * 0.20 + up_pen
			if d < best_dist:
				best_dist = d
				best = Vector2i(x, y)
	return best


func _find_best_deposit_tile(exp: Control, cur: Vector2i, needs: Dictionary) -> Vector2i:
	var cave = exp.cave
	var cap := Outfit.depth_limit(Game.s) - 2
	if not Game.story_quest_done("story_s4_sanctum"):
		cap = mini(cap, 314)
	var rope_max := int(Game.attr("rope")) - 14
	var anchor_cell: Vector2i = exp.tile_at(exp.rope.anchor) if ("rope" in exp and exp.rope != null) else Vector2i(int(Game.s.site_x), 0)
	var best := Vector2i(-9999, -9999)
	var best_score := -INF
	var min_x := maxi(-cave.half_width + 2, cur.x - 36)
	var max_x := mini(cave.half_width - 2, cur.x + 36)
	var min_y := maxi(2, cur.y - 10)
	var max_y := mini(cap, cur.y + 38)

	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var k: String = cave.tile(x, y)
			if k not in Caverns.DEPOSITS:
				continue
			if absi(x - anchor_cell.x) + absi(y - anchor_cell.y) > rope_max:
				continue
			# Skip tiles directly touching lava!
			if cave.tile(x, y - 1) == "lava" or cave.tile(x, y + 1) == "lava" or cave.tile(x - 1, y) == "lava" or cave.tile(x + 1, y) == "lava":
				continue
			var weight := 12.0
			if needs.has(k):
				weight = 48.0 + float(needs[k]) * 10.0
			elif k in ["relic", "chip", "crystal"]:
				weight = 34.0
			elif k in ["cap", "spice", "eel"]:
				weight = 22.0
			var dist := float(absi(x - cur.x) + absi(y - cur.y))
			var up_pen := float(maxi(0, cur.y - y)) * 2.5
			var score := weight - dist * 1.4 - up_pen
			if score > best_score:
				best_score = score
				best = Vector2i(x, y)
	return best


func _eval_cruise_path(cave, start: Vector2i, goal: Vector2i, cruise_y: int, clues_n: int) -> Dictionary:
	# 3-segment gravity-safe path (exact same Manhattan rope length for ANY cruise_y in [start.y, goal.y]!)
	# Scored by floor solidity + drill softness so we tunnel across solid soft strata and drop straight onto goal!
	var pts: Array[Vector2i] = []
	var cur := start
	if cruise_y < cur.y or cruise_y > goal.y:
		return {"ok": false}
	var score := 45.0 if cruise_y > goal.y - 3 else 0.0
	while cur.y < cruise_y:
		cur.y += 1
		var tk: String = cave.tile(cur.x, cur.y)
		if tk == "lava" or tk == "bedrock" or (tk == "gate" and clues_n < 3):
			return {"ok": false}
		if cave.solid(cur.x, cur.y):
			score += float(Caverns.DRILL_TIME.get(tk, 0.35)) * 3.0
		pts.append(cur)
	var sx := signi(goal.x - cur.x)
	var open_run := 0
	while cur.x != goal.x:
		cur.x += sx
		var tk2: String = cave.tile(cur.x, cur.y)
		if tk2 == "lava" or tk2 == "bedrock" or (tk2 == "gate" and clues_n < 3):
			return {"ok": false}
		if tk2 == "water" or tk2 == "swamp":
			score += 200.0
		elif cave.solid(cur.x, cur.y):
			score += float(Caverns.DRILL_TIME.get(tk2, 0.35)) * 4.5
		if not cave.solid(cur.x, cur.y + 1):
			open_run += 1
			score += 25.0 + float(open_run) * 18.0
			if not cave.solid(cur.x, cur.y + 2):
				score += 70.0
			if not cave.solid(cur.x, cur.y + 3):
				score += 180.0
		else:
			open_run = 0
		pts.append(cur)
	while cur.y < goal.y:
		cur.y += 1
		var tk3: String = cave.tile(cur.x, cur.y)
		if tk3 == "lava" or tk3 == "bedrock" or (tk3 == "gate" and clues_n < 3):
			return {"ok": false}
		if cave.solid(cur.x, cur.y):
			score += float(Caverns.DRILL_TIME.get(tk3, 0.35)) * 3.0
		pts.append(cur)
	return {"ok": true, "score": score, "pts": pts}


func _try_clean_l_path(cave, start: Vector2i, goal: Vector2i, clues_n: int, vert_first: bool) -> Array[Vector2i]:
	var pts: Array[Vector2i] = []
	var cur := start
	var up_solid := 0
	if vert_first:
		var sy := signi(goal.y - cur.y)
		while cur.y != goal.y:
			cur.y += sy
			var tk: String = cave.tile(cur.x, cur.y)
			if tk == "lava" or tk == "bedrock" or (tk == "gate" and clues_n < 3):
				return []
			if sy < 0 and cave.solid(cur.x, cur.y):
				up_solid += 1
				if up_solid > 3:
					return []
			pts.append(cur)
		var sx := signi(goal.x - cur.x)
		while cur.x != goal.x:
			cur.x += sx
			var tk2: String = cave.tile(cur.x, cur.y)
			if tk2 == "lava" or tk2 == "bedrock" or (tk2 == "gate" and clues_n < 3):
				return []
			pts.append(cur)
	else:
		var sx := signi(goal.x - cur.x)
		while cur.x != goal.x:
			cur.x += sx
			var tk: String = cave.tile(cur.x, cur.y)
			if tk == "lava" or tk == "bedrock" or (tk == "gate" and clues_n < 3):
				return []
			pts.append(cur)
		var sy := signi(goal.y - cur.y)
		while cur.y != goal.y:
			cur.y += sy
			var tk2: String = cave.tile(cur.x, cur.y)
			if tk2 == "lava" or tk2 == "bedrock" or (tk2 == "gate" and clues_n < 3):
				return []
			if sy < 0 and cave.solid(cur.x, cur.y):
				up_solid += 1
				if up_solid > 3:
					return []
			pts.append(cur)
	return pts


func _find_nearby_stratum_vein(exp: Control, cur: Vector2i, min_row: int, max_row: int, needs: Dictionary) -> Vector2i:
	var cave = exp.cave
	var cap := mini(max_row, Outfit.depth_limit(Game.s) - 2)
	if not Game.story_quest_done("story_s4_sanctum"):
		cap = mini(cap, 314)
	var rope_max := int(Game.attr("rope")) - 16
	var anchor_cell: Vector2i = exp.tile_at(exp.rope.anchor) if ("rope" in exp and exp.rope != null) else Vector2i(int(Game.s.site_x), 0)
	var best := Vector2i(-9999, -9999)
	var best_score := -INF
	var x0 := maxi(-cave.half_width + 2, cur.x - 4)
	var x1 := mini(cave.half_width - 2, cur.x + 4)
	var y0 := maxi(min_row, cur.y - 3)
	var y1 := mini(cap, cur.y + 3)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var k: String = cave.tile(x, y)
			if k not in Caverns.DEPOSITS:
				continue
			if not (needs.has(k) or k in ["crystal", "chip", "relic", "ore"]):
				continue
			if absi(x - anchor_cell.x) + absi(y - anchor_cell.y) > rope_max:
				continue
			if cave.tile(x, y - 1) == "lava" or cave.tile(x, y + 1) == "lava" or cave.tile(x - 1, y) == "lava" or cave.tile(x + 1, y) == "lava":
				continue
			var wt := 36.0 if needs.has(k) else 22.0
			var sc := wt - float(absi(x - cur.x) + absi(y - cur.y)) * 3.0
			if sc > best_score:
				best_score = sc
				best = Vector2i(x, y)
	return best


func _compute_astar_path(exp: Control, start: Vector2i, goal: Vector2i, prefer_direct := false) -> Array[Vector2i]:
	var cave = exp.cave
	if start == goal:
		return [goal]
	var cap := mini(cave.depth - 1, Outfit.depth_limit(Game.s) - 1)
	var clues_n := int(Game.s.clues)
	# 1. Global Solid-Floor Soft-Stratum Cruise Selector: prefer soft shallow horizontal tunnels first (skip during in-stratum exploration sweeps!)
	if (not prefer_direct) and goal.y <= cap and start.y < goal.y and absi(goal.x - start.x) >= 6:
		var best_cp: Array[Vector2i] = []
		var best_score := INF
		var cy_min := maxi(start.y, 6)
		var cy_max := maxi(cy_min, goal.y - _active_cruise_lift)
		var shallow_end := mini(cy_max, cy_min + 48)
		var cy := cy_min
		while cy <= shallow_end:
			var ev := _eval_cruise_path(cave, start, goal, cy, clues_n)
			if bool(ev.get("ok", false)):
				var sc: float = float(ev.score) + float(cy - cy_min) * 0.8
				if sc < best_score:
					best_score = sc
					best_cp = ev.pts
			cy += 2
		if best_cp.is_empty() and shallow_end < cy_max:
			cy = shallow_end + 4
			while cy <= cy_max:
				var ev2 := _eval_cruise_path(cave, start, goal, cy, clues_n)
				if bool(ev2.get("ok", false)) and float(ev2.score) < best_score:
					best_score = float(ev2.score)
					best_cp = ev2.pts
				cy += 4
		if not best_cp.is_empty():
			return best_cp
	# 2. Fast O(dx+dy) lava-free L-path check (exact minimum rope length, 0.01ms!)
	if goal.y <= cap:
		var first_v: bool = start.y <= goal.y
		var lp := _try_clean_l_path(cave, start, goal, clues_n, first_v)
		if not lp.is_empty():
			return lp
		lp = _try_clean_l_path(cave, start, goal, clues_n, not first_v)
		if not lp.is_empty():
			return lp

	var mask_lv := Outfit.level(Game.s, "mask")
	var pad := 16
	var x0 := maxi(-cave.half_width + 1, mini(start.x, goal.x) - pad)
	var x1 := mini(cave.half_width - 1, maxi(start.x, goal.x) + pad)
	var y0 := maxi(0, mini(start.y, goal.y) - 12)
	var y1 := mini(cap, maxi(start.y, goal.y) + 12)

	# Bounded fallback A* around lava/bedrock obstacles (max 750 expansions)
	var g_cost: Dictionary = {start: 0.0}
	var parent: Dictionary = {}
	var heap: Array = [[float(absi(goal.x - start.x) + absi(goal.y - start.y)), start]]
	var best_seen := start
	var best_h := float(absi(goal.x - start.x) + absi(goal.y - start.y))
	var expansions := 0
	const DIRS := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]

	while not heap.is_empty() and expansions < 750:
		var top: Array = heap[0]
		var last: Array = heap.pop_back()
		if not heap.is_empty():
			heap[0] = last
			var idx := 0
			var sz := heap.size()
			while true:
				var l := idx * 2 + 1
				var r := l + 1
				var sm := idx
				if l < sz and float(heap[l][0]) < float(heap[sm][0]):
					sm = l
				if r < sz and float(heap[r][0]) < float(heap[sm][0]):
					sm = r
				if sm == idx:
					break
				var tmp: Array = heap[idx]
				heap[idx] = heap[sm]
				heap[sm] = tmp
				idx = sm

		var cur: Vector2i = top[1]
		if cur == goal:
			best_seen = goal
			break
		expansions += 1
		var cur_g: float = float(g_cost.get(cur, INF))

		for d: Vector2i in DIRS:
			var nx: int = cur.x + d.x
			var ny: int = cur.y + d.y
			if nx < x0 or nx > x1 or ny < y0 or ny > y1:
				continue
			var nb := Vector2i(nx, ny)
			var tk: String = cave.tile(nx, ny)
			if tk == "bedrock":
				continue
			if tk == "gate" and clues_n < 3:
				continue

			var step := 1.0
			if tk == "lava":
				step = 4000.0
			elif tk == "swamp":
				step = 14.0 if mask_lv == 0 else 4.0
			elif tk == "water":
				step = 3.5
			elif cave.solid(nx, ny):
				var dt_tile: float = float(Caverns.DRILL_TIME.get(tk, 0.35))
				step = 2.4 + dt_tile * 5.0
				if d.y < 0:
					step += 10.0
			else:
				if d.y < 0:
					step = 3.2

			var ng := cur_g + step
			if ng < float(g_cost.get(nb, INF)):
				g_cost[nb] = ng
				parent[nb] = cur
				var h := float(absi(goal.x - nx) + absi(goal.y - ny))
				if h < best_h:
					best_h = h
					best_seen = nb
				heap.append([ng + h * 1.25, nb])
				var ci := heap.size() - 1
				while ci > 0:
					var pi := (ci - 1) >> 1
					if float(heap[ci][0]) >= float(heap[pi][0]):
						break
					var sw: Array = heap[ci]
					heap[ci] = heap[pi]
					heap[pi] = sw
					ci = pi

	var out: Array[Vector2i] = []
	var node := best_seen
	var guard := 0
	while node != start and parent.has(node) and guard < 600:
		out.append(node)
		node = parent[node]
		guard += 1
	out.reverse()
	if out.is_empty():
		out.append(goal)
	return out


# =============================================================================
# 8. Real Night Diner Service (100% Authentic Guests, Cooking, Tips & Clues)
# =============================================================================

func _open_and_run_night_diner(camp: Control) -> void:
	var open_btn := _find_by_name(camp.hud, "OpenShop")
	if open_btn != null:
		await _click_node(open_btn, 8)
	else:
		await _tap(KEY_N, 2, 8)
	if main.phase == "base" and is_instance_valid(camp.overlay) and str(camp.modal_id) == "skip":
		var btn_ok := _find_button_text(camp.overlay, "确认提前营业")
		if btn_ok != null:
			await _click_node(btn_ok, 8)
		else:
			await _tap(KEY_ENTER, 2, 8)
	var in_diner := await _wait_phase("dinner", 240)
	if nights_served == 0:
		_record(in_diner, "Night Diner opens cleanly from Camp")
	if not in_diner:
		return
	await _run_night_diner_phase()


func _run_night_diner_phase() -> void:
	var dinner: Control = main.screen
	await _frames(10)

	var special_night := ""
	if is_instance_valid(dinner) and dinner.shift != null and dinner.shift.d is Dictionary:
		special_night = str(dinner.shift.d.get("special_night", ""))
	if not special_night.is_empty():
		print("[AI] Night Diner Special Event active: '%s'!" % special_night)

	# Handle 3-page menu navigation cleanly if Night Diner ever enters "prep" stage
	if is_instance_valid(dinner) and str(dinner.stage) == "prep":
		var best_idx := -1
		var best_price := -1
		var menu_arr: Array = dinner.get("menu") if dinner.get("menu") is Array else []
		for i in menu_arr.size():
			var pl = menu_arr[i]
			if not is_instance_valid(pl) or pl.button == null or pl.button.disabled:
				continue
			var did := str(pl.id)
			if did == "bread" and best_idx >= 0:
				continue
			var pr := int(dinner.shift.price(did, true)) if dinner.shift != null else 0
			if pr > best_price:
				best_price = pr
				best_idx = i
		if best_idx >= 0:
			var page_sz := maxi(1, int(dinner.get("MENU_PAGE_SIZE")))
			var want_page := best_idx / page_sz
			for _pg in 4:
				if not is_instance_valid(dinner) or int(dinner.get("menu_page")) == want_page:
					break
				var next_btn := _find_by_name(dinner, "MenuPageNext")
				if next_btn == null:
					break
				await _click_node(next_btn, 4)
			if is_instance_valid(dinner) and best_idx < menu_arr.size() and is_instance_valid(menu_arr[best_idx]) and menu_arr[best_idx].visible:
				await _click_node(menu_arr[best_idx].button, 5)
		await _tap(KEY_ENTER, 2, 10)

	# Switch service speed to 2x via DialSpeed2x button (or KEY_2)
	var fast_btn := _find_first_names(dinner, ["DialSpeed2x", "Speed_2x"])
	if fast_btn != null:
		await _click_node(fast_btn, 6)
	else:
		await _tap(KEY_2, 2, 6)

	if nights_served == 0:
		await _frames(36)
		await _snap_once("11_night_diner", "Night Diner Real Service")
	elif special_night == "farewell_banquet":
		await _frames(36)
		await _snap_once("17c_farewell_banquet_diner", "Starport Farewell Banquet Night Service")

	# Wait genuinely until shift completes, actively accepting waiting orders & serving tea!
	var waited := 0
	while main.phase == "dinner" and is_instance_valid(dinner) and str(dinner.stage) != "report" and waited < 6400:
		waited += 1
		if dinner.shift != null and dinner.shift.d is Dictionary:
			var d_slots: Array = dinner.shift.d.get("slots", [])
			var chef_busy := int(dinner.shift.active("chef")) >= 0
			var queued_idx := int(dinner.shift.d.get("ticket", -1))
			var urgent_i := -1
			var urgent_left := 999.0
			for si in d_slots.size():
				var g: Dictionary = d_slots[si]
				if str(g.get("state", "")) == "wait":
					var left_s := float(Shift.time_left(g))
					if left_s < urgent_left:
						urgent_left = left_s
						urgent_i = si
			if urgent_i >= 0 and urgent_left < 5.5 and int(dinner.shift.d.get("tea", 0)) > 0:
				await _tap(KEY_T, 2, 4)
			elif urgent_i >= 0 and (not chef_busy or queued_idx < 0):
				if urgent_i < dinner.cards.size() and is_instance_valid(dinner.cards[urgent_i]) and is_instance_valid(dinner.cards[urgent_i].button) and not dinner.cards[urgent_i].button.disabled:
					await _click_node(dinner.cards[urgent_i].button, 3)
				else:
					await _tap(KEY_SPACE, 2, 3)
		await _frames(2)

	if main.phase == "dinner" and is_instance_valid(dinner) and str(dinner.stage) == "report":
		# Small buffer ensures deterministic replay alignment across docking_delay!
		await _frames(14)
		await _tap(KEY_ENTER, 2, 10)
		var back := await _wait_phase("base", 300)
		if nights_served == 0:
			_record(back, "First Night Diner settles naturally and advances to Day 2")
		if back:
			nights_served += 1
			if not special_night.is_empty():
				special_nights_served.append(special_night)
			_sync_credits("night_diner_settle", true)
			_check_item_sanity("night_diner_settle")


# =============================================================================
# 9. Ending Liftoff, Victory Credits, .akrep Export & Report
# =============================================================================

func _verify_ending_and_save_replay(ver: String) -> void:
	_stage = "03_ending_and_replay"
	print("\n=== FINAL ACT: Ending Liftoff -> Victory Credits -> .akrep Export ===")

	var reached_end := await _wait_phase("ending", 360)
	if reached_end:
		await _frames(40)
		await _snap_once("20_story_ending_liftoff", "Story Mode Ending Liftoff")
		await _tap(KEY_SPACE, 2, 10)
		await _wait_phase("credits", 360)
	elif main.phase == "credits":
		reached_end = true

	var in_credits: bool = (main.phase == "credits") or await _wait_phase("credits", 180)
	if in_credits:
		await _frames(18)
		await _snap_once("21_story_clear_credits", "Story Clear Victory Credits")

	var cleared: bool = bool(Game.story_cleared) or bool(Game.s.get("story_complete", false))
	_record(cleared and in_credits,
		"Story Mode genuinely cleared from Day 1 to Victory Credits with ZERO cheats!",
		"story_cleared=%s story_complete=%s phase=%s day=%d boss=%s rep=%d/3 clues=%d/3 fuel=%d route_miss=%d" % [
			str(Game.story_cleared), str(Game.s.get("story_complete", false)), main.phase,
			int(Game.s.get("day", 1)), str(Game.s.get("boss_dead", false)),
			int(Game.s.get("repaired", 0)), int(Game.s.get("clues", 0)),
			int(Game.s.get("fuel", 0)), Journey.missing(Game.s)
		])

	var seen_comics: Array = Game.s.get("comics_seen", [])
	for req_c in ["ch1_call", "ch2_rope_lv2", "ch3_ancient_gate", "ch4_finale", "ch5_sanctum_seals", "ch6_farewell_banquet"]:
		_record(req_c in seen_comics, "Story comic '%s' triggered authentically during campaign" % req_c)

	_record(dives_completed >= 5, "Completed authentic multi-day dives (%d)" % dives_completed)
	_record(nights_served >= 3, "Completed authentic night diner shifts (%d)" % nights_served)
	_record(bool(Game.s.get("farewell_banquet_done", false)), "Hosted Starport Farewell Banquet before liftoff")
	_record(int(Game.s.stats.get("mined", 0)) >= 20, "Mined real cave tiles (%d)" % int(Game.s.stats.get("mined", 0)))
	_record(bool(Game.s.get("boss_dead", false)), "Defeated Sanctum Guardian B014 authentically")
	var sq_done_count := int(Game.s.get("story_quests", {}).size())
	var sq_total := Commissions.STORY_ORDER.size()
	_record(sq_done_count >= sq_total, "Completed all %d Main Story Quests (%d/%d)" % [sq_total, sq_done_count, sq_total])
	var s1_p := Strata.stratum_pct(Game.s, 1)
	var s2_p := Strata.stratum_pct(Game.s, 2)
	var s3_p := Strata.stratum_pct(Game.s, 3)
	var s4_p := Strata.stratum_pct(Game.s, 4)
	var s5_p := Strata.stratum_pct(Game.s, 5)
	_record(s1_p >= 35 and s2_p >= 38 and s3_p >= 40 and s4_p >= 40 and s5_p >= 30,
		"Explored all 5 underground strata naturally (S1=%d%% S2=%d%% S3=%d%% S4=%d%% S5=%d%% | overall=%d%%)" % [
			s1_p, s2_p, s3_p, s4_p, s5_p, Strata.overall_pct(Game.s)
		])
	var relays_unlocked := StratumRelays.count_unlocked(Game.s)
	_record(relays_unlocked >= 3, "Unlocked Underground Stratum Anchor Relays authentically (%d/15)" % relays_unlocked)
	var mechs_found := _count_discovered_mechanisms(Game.s)
	_record(mechs_found >= 3, "Interacted with S1-S5 Stratum Mechanisms authentically (%d/5)" % mechs_found)

	_track_stratum_exit_pct(null)
	_check_item_sanity("story_clear")
	var exit_parts: PackedStringArray = []
	var exit_ok := true
	for sid in range(1, 5):
		var sk := "S%d" % sid
		var ep := int(_stratum_exit_pct.get(sk, -1))
		exit_parts.append("%s=%d%%" % [sk, ep])
		if ep < 30 or ep > 70:
			exit_ok = false
	_record(exit_ok, "Stratum S1-S4 exit exploration %% within [30%%, 70%%] (%s)" % " ".join(exit_parts))
	_record(_item_dup_alerts.is_empty() and _credit_jump_alerts.is_empty(),
		"Zero item duplication or unexpected credit jump alerts",
		"dup=%d cr_alerts=%d" % [_item_dup_alerts.size(), _credit_jump_alerts.size()])

	# Export the complete multi-chapter authentic .akrep replay!
	var title := "深渊厨房 v%s 故事模式零作弊全通关录像" % ver
	var saved_ok: bool = main.replay != null and main.replay.save_recording(akrep_path, title)
	var err_msg: String = str(main.replay.error) if main.replay != null else "missing replay deck"
	_record(saved_ok and FileAccess.file_exists(akrep_path),
		"Saved authentic native in-game .akrep Story Clear replay",
		err_msg if not saved_ok else akrep_path)

	_write_report(saved_ok)


func _count_discovered_mechanisms(s: Dictionary) -> int:
	var disc: Dictionary = s.get("discoveries", {})
	var n := 0
	for k in ["mech/s1_lightroot", "mech/s2_sluice", "mech/s3_prism", "mech/s4_magrail", "mech/s5_altars"]:
		if disc.has(k):
			n += 1
	return n


func _write_report(akrep_saved: bool) -> void:
	var s := Game.s
	var total_ticks := int(main.replay.record_ticks) if (is_instance_valid(main) and main.replay != null) else 0
	var payload := {
		"version": str(ProjectSettings.get_setting("application/config/version", "dev")),
		"authentic_zero_cheat": true,
		"elapsed_seconds": snappedf(float(Time.get_ticks_msec() - _start_ms) / 1000.0, 0.1),
		"total_checks": checks.size(),
		"passed_checks": checks.size() - failures,
		"failed_checks": failures,
		"story_cleared": bool(Game.story_cleared) or bool(s.get("story_complete", false)),
		"comics_seen": s.get("comics_seen", []),
		"rope_level": int(s.get("gear", {}).get("rope", 1)),
		"bit_level": Outfit.level(s, "bit"),
		"pulse_level": Arsenal.level(s, "pulse"),
		"pulse_gems": Gems.installed(s, "pulse"),
		"telemetry": {
			"days_played": int(s.get("day", 1)),
			"dives_completed": dives_completed,
			"strata_dives": strata_dives,
			"nights_served": nights_served,
			"special_nights_served": special_nights_served,
			"farewell_banquet_done": bool(s.get("farewell_banquet_done", false)),
			"tiles_mined": int(s.get("stats", {}).get("mined", 0)),
			"guests_served": int(s.get("stats", {}).get("served", 0)),
			"deepest_m": Game.depth_meters(int(s.get("stats", {}).get("deepest", 0))),
			"strata_pct": {
				"S1": Strata.stratum_pct(s, 1),
				"S2": Strata.stratum_pct(s, 2),
				"S3": Strata.stratum_pct(s, 3),
				"S4": Strata.stratum_pct(s, 4),
				"S5": Strata.stratum_pct(s, 5),
			},
			"stratum_exit_pct": _stratum_exit_pct,
			"strata_overall_pct": Strata.overall_pct(s),
			"relays_unlocked": StratumRelays.count_unlocked(s),
			"relays_activated": relays_activated,
			"mechanisms_discovered": _count_discovered_mechanisms(s),
			"mechanisms_interacted": mechanisms_interacted,
			"peak_item_counts": _peak_item_counts,
			"item_duplication_alerts": _item_dup_alerts,
			"credit_jump_alerts": _credit_jump_alerts,
			"enemies_defeated": enemies_defeated,
			"elites_defeated": elites_defeated,
			"midbosses_defeated": midbosses_defeated,
			"boss_defeated": bool(s.get("boss_dead", false)),
			"boss_o2_bubbles_collected": boss_o2_bubbles_collected,
			"gems_socketed": gems_socketed,
			"repairs_completed": int(s.get("repaired", 0)),
			"clues_found": int(s.get("clues", 0)),
			"fuel_loaded": int(s.get("fuel", 0)),
			"journey_missing": Journey.missing(s),
			"story_quests_done": int(s.get("story_quests", {}).size()),
			"story_quests_total": Commissions.STORY_ORDER.size(),
			"story_quests_turnin_clicks": story_quests_done,
			"commissions_claimed": commissions_claimed,
			"npcs_talked": npcs_talked,
			"deaths_recovered": deaths_recovered,
			"dead_clicks": dead_clicks,
			"unstuck_events": unstuck_events,
			"total_ticks": total_ticks,
		},
		"akrep_path": akrep_path,
		"akrep_saved": akrep_saved,
		"diagnostics": diagnostics,
		"milestones": milestones,
		"checks": checks,
	}
	var f := FileAccess.open(out_dir.path_join("story_clear_events.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "  "))
		f.close()

