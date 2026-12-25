extends SceneTree
## Multi-process cold-restart persistence verification for Game settings,
## screen resolution (including 1080p taskbar edge case and live X11 resizing),
## locale persistence, W/Space/No-F dive controls, and guest seat-reservation removal.
##
## Usage:
##   Headless full multi-process suite:
##     Godot --headless --path . --script res://tests/settings_persistence_test.gd
##   Live X11 window resize cold-restart stage (run under xvfb-run -s "-screen 0 1920x1080x24"):
##     XDG_DATA_HOME=/tmp/dir Godot --path . --script res://tests/settings_persistence_test.gd -- --stage=x11_save_1440
##     XDG_DATA_HOME=/tmp/dir Godot --path . --script res://tests/settings_persistence_test.gd -- --stage=x11_verify_1440_save_1600
##     XDG_DATA_HOME=/tmp/dir Godot --path . --script res://tests/settings_persistence_test.gd -- --stage=x11_verify_1600_and_1080

var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if ok:
		print("  PASS: ", msg)
	else:
		failures += 1
		push_error("[FAIL] " + msg)
		print("  FAIL: ", msg)


func _stage_arg() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stage="):
			return a.substr(8)
	return ""


func _run() -> void:
	var stage := _stage_arg()
	match stage:
		"":
			await _run_orchestrator()
		"p1":
			await _stage_p1()
		"p2":
			await _stage_p2()
		"p3":
			await _stage_p3()
		"controls_and_guests":
			await _stage_controls_and_guests()
		"x11_save_1440":
			await _stage_x11_save_1440()
		"x11_verify_1440_save_1600":
			await _stage_x11_verify_1440_save_1600()
		"x11_verify_1600_and_1080":
			await _stage_x11_verify_1600_and_1080()
		_:
			_check(false, "Unknown stage: " + stage)
	var sound := root.get_node_or_null("Sound")
	if sound and sound.has_method("shutdown"):
		await sound.shutdown()
	if checks == 0:
		failures += 1
		push_error("[FAIL] Stage executed 0 checks!")
	print("SETTINGS_PERSISTENCE[%s] · %d checks | %d failed" % [stage if not stage.is_empty() else "suite", checks, failures])
	quit(1 if failures > 0 else 0)


func _run_child(xdg_dir: String, stage: String) -> bool:
	var godot_bin := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	var output := []
	var args := PackedStringArray([
		"XDG_DATA_HOME=" + xdg_dir,
		godot_bin, "--headless", "--path", proj,
		"--script", "res://tests/settings_persistence_test.gd",
		"--", "--stage=" + stage,
	])
	var code := OS.execute("/usr/bin/env", args, output, true)
	for line in output:
		for sub in str(line).split("\n"):
			if not sub.is_empty():
				print("    [" + stage + "] " + sub)
	_check(code == 0, "Child process stage '%s' exited with code 0 (got %d)" % [stage, code])
	return code == 0


func _cleanup_dir(path: String) -> void:
	var d := DirAccess.open(path)
	if not d:
		return
	d.list_dir_begin()
	var name := d.get_next()
	while not name.is_empty():
		if name != "." and name != "..":
			var full := path.path_join(name)
			if d.current_is_dir():
				_cleanup_dir(full)
			else:
				DirAccess.remove_absolute(full)
		name = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(path)


func _run_orchestrator() -> void:
	var tmp_xdg := "/tmp/abyssal_settings_test_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(tmp_xdg)
	print("Running isolated multi-process persistence suite in ", tmp_xdg)
	_run_child(tmp_xdg, "p1")
	_run_child(tmp_xdg, "p2")
	_run_child(tmp_xdg, "p3")
	_run_child(tmp_xdg, "controls_and_guests")
	_cleanup_dir(tmp_xdg)
	await process_frame


func _stage_p1() -> void:
	var game := root.get_node("Game")
	var l10n := root.get_node("L10n")
	game.test_mode = false
	game.settings.master = 0.55
	game.settings.music = 0.35
	game.settings.fx = 0.75
	game.settings.fullscreen = true
	game.settings.window_width = 1600
	game.settings.window_height = 900
	game.settings.motion = false
	game.settings.hints = false
	game.settings.large_text = true
	game.settings.autopause = false

	_check(l10n.choose("en"), "P1: L10n.choose('en') succeeds")
	_check(l10n.current == "en", "P1: L10n.current is 'en'")
	_check(game.save_settings(), "P1: Game.save_settings() returns true")

	_check(FileAccess.file_exists(game.SETTINGS_PATH), "P1: user://settings.cfg exists on disk")
	_check(FileAccess.file_exists(l10n.PATH), "P1: user://locale.cfg exists on disk")
	var cfg_txt := FileAccess.get_file_as_string(game.SETTINGS_PATH)
	_check(cfg_txt.contains("window_width=1600"), "P1: settings.cfg persists window_width=1600")
	_check(cfg_txt.contains("fullscreen=true"), "P1: settings.cfg persists fullscreen=true")
	var loc_txt := FileAccess.get_file_as_string(l10n.PATH).strip_edges()
	_check(loc_txt == "en", "P1: locale.cfg persists 'en'")
	await process_frame


func _stage_p2() -> void:
	var game := root.get_node("Game")
	var l10n := root.get_node("L10n")
	game.test_mode = false

	# Verify EVERY setting reloaded on cold restart from Process 1!
	_check(int(game.settings.window_width) == 1600, "P2: window_width reloaded == 1600 (got %s)" % str(game.settings.window_width))
	_check(int(game.settings.window_height) == 900, "P2: window_height reloaded == 900 (got %s)" % str(game.settings.window_height))
	_check(bool(game.settings.fullscreen) == true, "P2: fullscreen reloaded == true")
	_check(is_equal_approx(float(game.settings.master), 0.55), "P2: master reloaded ~= 0.55 (got %s)" % str(game.settings.master))
	_check(is_equal_approx(float(game.settings.music), 0.35), "P2: music reloaded ~= 0.35 (got %s)" % str(game.settings.music))
	_check(is_equal_approx(float(game.settings.fx), 0.75), "P2: fx reloaded ~= 0.75 (got %s)" % str(game.settings.fx))
	_check(bool(game.settings.motion) == false, "P2: motion reloaded == false")
	_check(bool(game.settings.hints) == false, "P2: hints reloaded == false")
	_check(bool(game.settings.large_text) == true, "P2: large_text reloaded == true")
	_check(bool(game.settings.autopause) == false, "P2: autopause reloaded == false")
	_check(l10n.current == "en", "P2: L10n.current reloaded == 'en' (got %s)" % l10n.current)

	# Verify 1080p Windows taskbar resolution resolution logic (usable height 1032 < 1080)
	var choices_1080: Array[Vector2i] = game.window_choices_for_screen(Vector2i(1920, 1080))
	_check(Vector2i(1920, 1080) in choices_1080, "P2: 1920x1080 included in choices on 1920x1080 screen")
	_check(Vector2i(1600, 900) in choices_1080, "P2: 1600x900 included in choices on 1920x1080 screen")

	var screen_1080 := Vector2i(1920, 1080)
	var usable_1080 := Rect2i(0, 0, 1920, 1032)
	game.settings.window_width = 1600
	game.settings.window_height = 900
	var r1600: Vector2i = game.resolve_window_size(screen_1080, usable_1080)
	_check(r1600 == Vector2i(1600, 900) and int(game.settings.window_width) == 1600,
		"P2: resolve_window_size honors 1600x900 without resetting (got %s)" % str(r1600))

	game.settings.window_width = 1920
	game.settings.window_height = 0
	var r1920_legacy: Vector2i = game.resolve_window_size(screen_1080, usable_1080)
	_check(r1920_legacy == Vector2i(1920, 1080) and int(game.settings.window_width) == 1920,
		"P2: resolve_window_size honors 1920x1080 even with 1032px usable rect & legacy height=0 (got %s)" % str(r1920_legacy))

	game.settings.window_width = 1920
	game.settings.window_height = 1080
	var r1920: Vector2i = game.resolve_window_size(screen_1080, usable_1080)
	_check(r1920 == Vector2i(1920, 1080) and int(game.settings.window_width) == 1920,
		"P2: resolve_window_size honors exact 1920x1080 without resetting (got %s)" % str(r1920))

	var pos_1920: Vector2i = game._centered_window_pos(usable_1080, Vector2i(1920, 1080))
	_check(pos_1920.x >= 0 and pos_1920.y >= 0, "P2: centered 1920x1080 titlebar clamped inside usable rect (%s)" % str(pos_1920))

	game.settings.window_width = 0
	game.settings.window_height = 0
	var r_auto: Vector2i = game.resolve_window_size(screen_1080, usable_1080)
	_check(r_auto == Vector2i(1600, 900), "P2: Auto window_width=0 picks 1600x900 on 1080p usable rect (got %s)" % str(r_auto))

	# Verify int/float numeric coercion in ConfigFile
	var coerce_cfg := ConfigFile.new()
	coerce_cfg.set_value("options", "master", 1) # TYPE_INT for float setting
	coerce_cfg.set_value("options", "music", 0)  # TYPE_INT for float setting
	coerce_cfg.set_value("options", "fx", 0.65)
	coerce_cfg.set_value("options", "window_width", 1440.0) # TYPE_FLOAT for int setting
	coerce_cfg.set_value("options", "fullscreen", false)
	_check(coerce_cfg.save(game.SETTINGS_PATH) == OK, "P2: wrote numeric coercion test cfg")
	_check(game.load_settings(), "P2: load_settings() reloaded coercion cfg")
	_check(is_equal_approx(float(game.settings.master), 1.0), "P2: int 1 coerced to float 1.0 for master")
	_check(is_equal_approx(float(game.settings.music), 0.0), "P2: int 0 coerced to float 0.0 for music")
	_check(int(game.settings.window_width) == 1440, "P2: float 1440.0 coerced to int 1440 for window_width")

	# Switch back to windowed 1440 + zh_CN + fullscreen=false for Process 3 verification
	game.settings.fullscreen = false
	game.settings.window_width = 1440
	game.settings.window_height = 810
	game.settings.master = 0.85
	game.settings.music = 0.70
	game.settings.fx = 0.90
	game.settings.motion = true
	game.settings.hints = true
	game.settings.large_text = false
	game.settings.autopause = true
	_check(l10n.choose("zh_CN"), "P2: L10n.choose('zh_CN') succeeds")
	_check(game.save_settings(), "P2: Game.save_settings() saves windowed 1440 + zh_CN")
	await process_frame


func _stage_p3() -> void:
	var game := root.get_node("Game")
	var l10n := root.get_node("L10n")
	game.test_mode = false

	_check(int(game.settings.window_width) == 1440, "P3: window_width reloaded == 1440 (got %s)" % str(game.settings.window_width))
	_check(int(game.settings.window_height) == 810, "P3: window_height reloaded == 810 (got %s)" % str(game.settings.window_height))
	_check(bool(game.settings.fullscreen) == false, "P3: fullscreen reloaded == false")
	_check(is_equal_approx(float(game.settings.master), 0.85), "P3: master reloaded ~= 0.85")
	_check(is_equal_approx(float(game.settings.music), 0.70), "P3: music reloaded ~= 0.70")
	_check(is_equal_approx(float(game.settings.fx), 0.90), "P3: fx reloaded ~= 0.90")
	_check(bool(game.settings.motion) == true, "P3: motion reloaded == true")
	_check(bool(game.settings.hints) == true, "P3: hints reloaded == true")
	_check(bool(game.settings.large_text) == false, "P3: large_text reloaded == false")
	_check(bool(game.settings.autopause) == true, "P3: autopause reloaded == true")
	_check(l10n.current == "zh_CN", "P3: L10n.current reloaded == 'zh_CN' (got %s)" % l10n.current)
	await process_frame


func _stage_x11_save_1440() -> void:
	var game := root.get_node("Game")
	game.test_mode = false
	game.settings.fullscreen = false
	game.settings.window_width = 1440
	game.settings.window_height = 810
	game.apply_display()
	_check(game.save_settings(), "X11-1: save_settings(1440x810) succeeds")
	for _i in 6:
		await process_frame
	_check(root.size == Vector2i(1440, 810), "X11-1: live window resized to 1440x810 (got %s)" % str(root.size))


func _stage_x11_verify_1440_save_1600() -> void:
	var game := root.get_node("Game")
	game.test_mode = false
	_check(int(game.settings.window_width) == 1440 and not bool(game.settings.fullscreen),
		"X11-2: cold restart loaded 1440 windowed")
	game.apply_display()
	for _i in 6:
		await process_frame
	_check(root.size == Vector2i(1440, 810),
		"X11-2: cold restart live OS window resized to 1440x810 (got %s)" % str(root.size))

	# Now switch to 1600x900 and save
	game.settings.window_width = 1600
	game.settings.window_height = 900
	game.apply_display()
	_check(game.save_settings(), "X11-2: save_settings(1600x900) succeeds")
	for _i in 6:
		await process_frame
	_check(root.size == Vector2i(1600, 900),
		"X11-2: live OS window switched to 1600x900 (got %s)" % str(root.size))


func _stage_x11_verify_1600_and_1080() -> void:
	var game := root.get_node("Game")
	game.test_mode = false
	_check(int(game.settings.window_width) == 1600 and not bool(game.settings.fullscreen),
		"X11-3: cold restart loaded 1600 windowed")
	game.apply_display()
	for _i in 6:
		await process_frame
	_check(root.size == Vector2i(1600, 900),
		"X11-3: cold restart live OS window resized to 1600x900 (got %s)" % str(root.size))

	var choices: Array[Vector2i] = game.window_choices()
	_check(Vector2i(1920, 1080) in choices, "X11-3: live X11 1920x1080 screen includes 1920x1080 in window_choices()")
	game.settings.window_width = 1920
	game.settings.window_height = 1080
	game.apply_display()
	for _i in 6:
		await process_frame
	_check(root.size == Vector2i(1920, 1080),
		"X11-3: live OS window resized to 1920x1080 (got %s)" % str(root.size))
	_check(root.position.y >= 0, "X11-3: 1920x1080 window position.y >= 0 (got %s)" % str(root.position))


func _make_key(code: Key, pressed: bool) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	ev.echo = false
	return ev


func _stage_controls_and_guests() -> void:
	var game := root.get_node("Game")
	game.test_mode = true
	game.storage.folder = "user://ctrl_guest_test_" + str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.storage.folder)
	game.new_game("story", 42)
	game.go("base")
	game.start_dive()

	# 1. Expedition W = Jetpack (even grounded), Space = Jump, F = Nothing
	var Dive: Script = load("res://game/world/expedition.gd")
	var d = Dive.new()
	root.add_child(d)
	d.set_physics_process(false)
	await process_frame

	# Carve a flat test room with solid floor at y=4 and empty air at y=1..3 so actor stands grounded
	for y in range(0, 6):
		for x in range(-2, 3):
			var idx: int = y * d.cave.width + x + d.cave.half_width
			d.cave.physics.liquid.erase(idx)
			d.cave._grid[idx] = "rock" if y >= 4 else "air"
	d.rope.setup(d.cave, Vector2(10.0, -9.0), 80.0, [])
	d.rope.move_axis(1, 60.0)
	d._braked = false
	d.vel = Vector2.ZERO
	d.jet_fuel = d.JET_CAPACITY
	for _i in 40:
		d.advance(1.0 / 60.0)
	_check(d.grounded, "Controls: diver stands grounded on cavern floor before input tests")
	var floor_y: float = d.actor.y

	# Press F -> MUST do nothing!
	d._dispatch(_make_key(KEY_F, true))
	var fuel_before_f: float = d.jet_fuel
	for _i in 10:
		var k: Dictionary = d._controls()
		d.advance(1.0 / 60.0, k.steer, k.down, k.winch, k.mine, k.shot, k.assist)
	_check(not d.jet_held and not d._up_jet_held and not d.suspended,
		"Controls: pressing F does NOT activate jetpack")
	_check(is_equal_approx(d.jet_fuel, fuel_before_f) and absf(d.actor.y - floor_y) < 0.5,
		"Controls: pressing F does NOT consume fuel or lift diver")
	d._input(_make_key(KEY_F, false))

	# Press & hold W while grounded -> MUST ignite jetpack immediately without _jump_buffer or winching!
	d._dispatch(_make_key(KEY_W, true))
	_check(d._jump_buffer <= 0.0, "Controls: pressing W does NOT trigger _jump_buffer")
	var fuel_before_w: float = d.jet_fuel
	var never_winched := true
	for _i in 18:
		var k: Dictionary = d._controls()
		if k.winch:
			never_winched = false
		d.advance(1.0 / 60.0, k.steer, k.down, k.winch, k.mine, k.shot, k.assist)
	_check(never_winched, "Controls: holding W never engages rope winch")
	_check(d.suspended and not d.grounded and not d.climbing,
		"Controls: holding W on floor lifts off with jetpack (grounded=%s suspended=%s climbing=%s)" % [str(d.grounded), str(d.suspended), str(d.climbing)])
	_check(d.actor.y < floor_y - 10.0 and d.jet_fuel < fuel_before_w - 0.1,
		"Controls: W jetpack gained height (dy=%.1f) and consumed fuel (df=%.2f)" % [d.actor.y - floor_y, fuel_before_w - d.jet_fuel])
	d._input(_make_key(KEY_W, false))

	# Land back on floor, then test Space = Jump cleanly
	for _i in 90:
		var k: Dictionary = d._controls()
		d.advance(1.0 / 60.0, k.steer, k.down, k.winch, k.mine, k.shot, k.assist)
	_check(d.grounded, "Controls: diver landed back on floor after releasing W")
	var pre_jump_y: float = d.actor.y
	d._dispatch(_make_key(KEY_SPACE, true))
	_check(d._jump_buffer > 0.0, "Controls: Space sets _jump_buffer")
	d.advance(1.0 / 60.0)
	_check(d.vel.y < -120.0 and not d.suspended and not d.grounded,
		"Controls: Space jumps cleanly without jetpack (vel.y=%.1f)" % d.vel.y)
	for _i in 8:
		d.advance(1.0 / 60.0)
	_check(d.actor.y < pre_jump_y - 12.0, "Controls: Space jump rises cleanly")
	d.queue_free()
	await process_frame

	# 2. Guest Seat Reservation completely removed
	var Regulars: Script = load("res://game/food/regulars.gd")
	var RegularBook: Script = load("res://game/food/regular_book.gd")
	var VisitorDialog: Script = load("res://game/screen/visitor_dialog.gd")
	var Dinner: Script = load("res://game/food/dinner.gd")

	game.s.invited = "moss"
	_check(Regulars.pinned() == "", "Guests: Regulars.pinned() always returns empty string")
	_check(not Regulars.invite("mole"), "Guests: Regulars.invite() always returns false")

	var fake_d := {"queue": [{"kind": "slug"}, {"kind": "moss"}], "tea": 1}
	Regulars.seat(fake_d)
	_check(not fake_d.has("invited") and fake_d.queue[0].kind == "slug" and fake_d.tea == 1,
		"Guests: Regulars.seat() is a no-op (no queue reorder, no invited flag, no bonus tea)")

	var stub_host := Control.new()
	root.add_child(stub_host)
	RegularBook.tag(stub_host, Rect2(0, 0, 200, 64), Callable())
	_check(stub_host.get_child_count() == 0, "Guests: RegularBook.tag() spawns zero UI controls")
	var closed_flag := [false]
	var stub_book: Control = RegularBook.new()
	stub_book.closed.connect(func(): closed_flag[0] = true)
	stub_host.add_child(stub_book)
	await process_frame
	_check(not stub_book.visible and closed_flag[0], "Guests: RegularBook stub stays hidden and auto-closes")
	stub_host.queue_free()

	# VisitorDialog for former regulars must have ZERO Regular_* button
	for vid in ["quest_scholar", "quest_critic", "caravan_jelly"]:
		var vd: Control = VisitorDialog.new()
		vd.setup({"id": vid})
		root.add_child(vd)
		await process_frame
		var found_reg := false
		for child in vd.find_children("Regular_*", "", true, false):
			found_reg = true
		_check(not found_reg, "Guests: VisitorDialog('%s') has zero seat-reservation button" % vid)
		vd.queue_free()
		await process_frame

	# Dinner screen has no guestbook member and runs service -> report cleanly
	game.go("dinner")
	var din: Control = Dinner.new()
	root.add_child(din)
	await process_frame
	_check(not ("guestbook" in din), "Guests: Dinner has no guestbook member")
	_check(din.stage == "service" and din.shift.d.stage == "service", "Guests: Dinner enters service cleanly without Regulars.seat()")
	_check(not din.shift.d.has("invited"), "Guests: Dinner shift ledger has no invited reservation")
	din.shift.fast_finish()
	_check(din.shift.d.stage == "report" and not din.shift.d.has("invited"), "Guests: Dinner shift finishes to report cleanly")
	din.queue_free()
	await process_frame

	# Cleanup temp storage folder
	_cleanup_dir(ProjectSettings.globalize_path(game.storage.folder))
