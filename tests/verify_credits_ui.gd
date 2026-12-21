extends Node
## Verifies standalone Credits access from Title, Pause, and Settings without
## mutating saves, and optionally captures OpenGL3 screenshots via --shots=DIR.

const Root = preload("res://game/main.gd")

var host
var checks := 0
var failed := 0
var shots := ""


func check(ok: bool, msg: String) -> bool:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + msg)
	return ok


func _wait_frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _snap(name: String) -> void:
	if shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		check(img.save_png(shots.path_join(name + ".png")) == OK, "Saved " + name)


func _key(code: int) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = pressed
		get_viewport().push_input(e, true)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.test_mode = true
	Game.settings.motion = true
	Game.settings.autopause = false
	Sound.set_levels(0, 0, 0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)

	host = Root.new()
	host.size = Vector2(1440, 810)
	add_child(host)
	await _wait_frames(8)

	# 1) Title screen with Credits button.
	check(host.phase == "title", "Starts on title screen")
	var found_title_btn := false
	for b in host.screen.buttons:
		if b.text.contains("制作名单") or b.text.contains("Credits"):
			found_title_btn = true
	check(found_title_btn, "Title menu contains standalone Credits entry")
	await _snap("01_title_menu")

	# 2) Open Credits from Title -> verify standalone, zero buttons, & no save touched.
	var was_playing: bool = Game.playing
	Game.menu_requested.emit("credits")
	await _wait_frames(6)
	check(is_instance_valid(host.credits_view) and host.credits_view.standalone, "Credits opens in standalone mode from Title")
	check(host.credits_view.find_children("*", "Button", true, false).is_empty(), "No buttons rendered on standalone Credits")
	host.credits_view.t = 1.6
	host.credits_view.meadow.pose(1.6)
	await _snap("02_credits_title_slide")
	# Advance to Qwen3-TTS / Freesound attribution slides.
	host.credits_view.t = 29.6
	host.credits_view.meadow.pose(29.6)
	await _snap("03_credits_attribution_slide")
	# Left-click anywhere -> fades out cleanly back to Title.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(720, 405)
	click.global_position = Vector2(720, 405)
	click.pressed = true
	get_viewport().push_input(click, true)
	await _wait_frames(4)
	check(is_instance_valid(host.credits_view) and host.credits_view._exiting and host.credits_view.modulate.a < 1.0, "Mouse click starts fade-out")
	for i in 60:
		if not is_instance_valid(host.credits_view):
			break
		await _wait_frames(1)
	check(not is_instance_valid(host.credits_view) and host.phase == "title" and Game.playing == was_playing, "Mouse click fades out standalone Credits cleanly back to Title")
	check(not get_tree().paused, "Unpaused after closing Title-opened Credits")

	# 3) Start endless camp, open Pause menu -> check Credits link.
	Game.new_game("endless", 43)
	for i in 120:
		await _wait_frames(1)
		if host.phase == "base" and not host.changing:
			break
	check(host.phase == "base", "Entered base camp")
	host.show_menu("pause")
	await _wait_frames(5)
	await _snap("04_pause_menu")
	var saved_day: int = Game.s.day
	# Open Settings from Pause -> check Credits footer button.
	host.menu.draw_page("settings")
	await _wait_frames(5)
	await _snap("05_settings_menu")
	# Open Credits from Settings -> any key (e.g. KEY_SPACE) fades out to Settings (still paused!).
	Game.menu_requested.emit("credits")
	await _wait_frames(6)
	check(is_instance_valid(host.credits_view) and host.credits_view.standalone, "Credits opens over Settings")
	_key(KEY_SPACE)
	for i in 60:
		if not is_instance_valid(host.credits_view):
			break
		await _wait_frames(1)
	check(not is_instance_valid(host.credits_view) and is_instance_valid(host.menu) and host.menu.page == "settings" and get_tree().paused, "Any key fades out Credits back to paused Settings")
	check(Game.s.day == saved_day and Game.s.phase == "base", "Standalone Credits did not alter game state")
	host.close_menu()

	host.queue_free()
	await _wait_frames(2)
	await Sound.shutdown()
	print("CREDITS UI CHECK · ", checks, " checks | ", failed, " failed")
	get_tree().quit(int(failed > 0))
