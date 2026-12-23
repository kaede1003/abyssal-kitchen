extends Node
## Player-driven smoke run. Boots the real main scene and plays it through
## synthetic keyboard/mouse events (Input.parse_input_event), exactly the way a
## player would: camp walk/jump → modals → focus loss → dive move/drill →
## return → diner speed buttons → camp again. It asserts visible outcomes
## (positions, depth, phase changes, pause state) instead of poking internal
## functions, so it catches "the chef can't move" style regressions.
##
## Run: godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/smoke_play.tscn
## Prints "SMOKE <n> checks, <k> failed".

var failures := 0
var checks := 0
var main: Control

func _ok(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", label)
	else:
		failures += 1
		print("  FAIL ", label)

func _frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame

func _key(code: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)

func _tap(code: Key, hold_frames := 2) -> void:
	_key(code, true)
	await _frames(hold_frames)
	_key(code, false)
	await _frames(3)

func _hold(code: Key, frames: int) -> void:
	_key(code, true)
	await _frames(frames)
	_key(code, false)
	await _frames(3)

func _hold2(a: Key, b: Key, frames: int) -> void:
	_key(a, true)
	_key(b, true)
	await _frames(frames)
	_key(a, false)
	_key(b, false)
	await _frames(3)

func _click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await _frames(2)

func _find(root: Node, pred: Callable) -> Control:
	if root is Control and (root as Control).is_visible_in_tree() and pred.call(root):
		return root
	for c in root.get_children():
		var hit := _find(c, pred)
		if hit:
			return hit
	return null

func _wait_phase(p: String, max_frames := 600) -> bool:
	for _i in max_frames:
		if Game.s and Game.s.phase == p and is_instance_valid(main.screen) and main.phase == p and not main.changing:
			return true
		await get_tree().process_frame
	return false

func _ready() -> void:
	Game.storage.folder = "user://smoke_play_" + str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Game.test_mode = true
	main = load("res://game/main.tscn").instantiate()
	add_child(main)
	await _frames(30)
	Game.new_game("story")
	Game.go("base")
	await _camp_phase("fresh camp")
	await _camp_hazards()
	await _dive_phase()
	Game.go("base")
	await _camp_phase("after dive")
	await _diner_phase()
	await _camp_phase("after diner")
	print("SMOKE %d checks, %d failed" % [checks, failures])
	get_tree().quit(1 if failures else 0)

func _surf() -> Dictionary:
	return Game.s.surface

func _clear_overlays() -> void:
	for _i in 6:
		if is_instance_valid(main.menu):
			main.close_menu()
		if is_instance_valid(main.screen) and is_instance_valid(main.screen.get("overlay")):
			await _tap(KEY_ESCAPE)
		await _frames(2)

func _walk_both_ways(tag: String) -> void:
	_surf().player_x = 0.0
	await _frames(2)
	var x0 := float(_surf().player_x)
	await _hold(KEY_D, 40)
	var x1 := float(_surf().player_x)
	_ok(x1 > x0 + 2.0, "%s: D walks right (%.2f -> %.2f m)" % [tag, x0, x1])
	await _hold(KEY_A, 40)
	var x2 := float(_surf().player_x)
	_ok(x2 < x1 - 2.0, "%s: A walks left (%.2f -> %.2f m)" % [tag, x1, x2])

func _camp_phase(tag: String) -> void:
	print("[camp: %s]" % tag)
	var ok := await _wait_phase("base")
	_ok(ok, "%s: camp loads" % tag)
	if not ok:
		return
	await _frames(20)
	await _clear_overlays()
	_ok(not get_tree().paused, "%s: tree is not paused" % tag)
	await _walk_both_ways(tag)
	await _hold(KEY_RIGHT, 20)
	await _hold(KEY_LEFT, 20)
	_surf().player_x = 0.0
	await _tap(KEY_SPACE)
	await _frames(6)
	var jy := float(main.screen.view.get("jump_y")) if main.screen.view.get("jump_y") != null else 0.0
	_ok(jy > 0.5, "%s: Space jumps (jump_y %.1f)" % [tag, jy])
	await _frames(60)

# Situations that used to strand the chef: key-up eaten by a modal, a focused
# button grabbing arrow keys, edge of the apron, ownerless pause.
func _camp_hazards() -> void:
	print("[camp hazards]")
	var camp: Node = main.screen
	# 1. A held, B pressed while a modal is open, released while modal is open.
	_key(KEY_A, true)
	await _frames(5)
	camp.open_device("journey") if camp.has_method("open_device") else null
	await _frames(5)
	_key(KEY_A, false)
	await _frames(3)
	await _clear_overlays()
	await _walk_both_ways("after key-up eaten by modal")
	# 2. A stray focused Button on top of the camp.
	var b := Button.new()
	b.text = "focus thief"
	b.position = Vector2(10, 10)
	main.add_child(b)
	b.grab_focus()
	await _frames(2)
	await _walk_both_ways("with a focused button")
	b.queue_free()
	# 3. Pushing into the apron edge must stand still, not freeze a stride.
	_surf().player_x = 13.9
	_key(KEY_D, true)
	await _frames(30)
	_ok(not camp.view.moving, "Edge of apron: not stuck in walk pose")
	_key(KEY_D, false)
	await _frames(3)
	await _walk_both_ways("after the apron edge")
	# 4. Ownerless pause (left over from a closed overlay / phase switch).
	get_tree().paused = true
	await _frames(50)
	_ok(not get_tree().paused, "Ownerless pause recovers by itself")
	await _walk_both_ways("after ownerless pause")
	# 5. Escape menu opens and closes, walking resumes.
	await _tap(KEY_ESCAPE)
	_ok(is_instance_valid(main.menu), "Esc opens the pause menu")
	await _tap(KEY_ESCAPE)
	await _frames(5)
	_ok(not is_instance_valid(main.menu) and not get_tree().paused, "Esc closes the pause menu")
	await _walk_both_ways("after pause menu")

func _dive_phase() -> void:
	print("[dive]")
	Game.go("dive")
	var ok := await _wait_phase("dive")
	_ok(ok, "Dive loads")
	if not ok:
		return
	await _frames(90)
	var exp: Node = main.screen
	var p0: Vector2 = exp.actor
	await _hold(KEY_D, 50)
	var p1: Vector2 = exp.actor
	_ok(absf(p1.x - p0.x) > 6.0, "D moves the diver (%s -> %s)" % [p0, p1])
	await _hold(KEY_A, 50)
	var p2: Vector2 = exp.actor
	_ok(absf(p2.x - p1.x) > 6.0, "A moves the diver (%s -> %s)" % [p1, p2])
	await _frames(40)
	var mined0 := int(exp.get("cells_mined")) if exp.get("cells_mined") != null else -1
	var y0: float = exp.actor.y
	await _hold(KEY_S, 120)
	var y1: float = exp.actor.y
	_ok(absf(y1 - y0) < 3.0, "Holding S alone never digs (y %.1f -> %.1f)" % [y0, y1])
	await _hold2(KEY_J, KEY_S, 240)
	var y2: float = exp.actor.y
	_ok(y2 > y1 + 8.0, "J + S drills downward (y %.1f -> %.1f)" % [y1, y2])
	# Focus loss with autopause pauses immediately; returning focus resumes cleanly.
	Game.settings.autopause = true
	var was_playing: bool = Game.playing
	Game.playing = true
	main._focus_lost()
	_ok(get_tree().paused, "Focus loss pauses the dive")
	main._focus_returned()
	Game.playing = was_playing
	await _frames(3)
	_ok(not get_tree().paused, "Focus return resumes the dive")
	var p3: Vector2 = exp.actor
	await _hold(KEY_D, 50)
	await _hold(KEY_A, 50)
	_ok(exp.actor.distance_to(p3) > 0.5 or absf(exp.actor.x - p3.x) > 0.0, "Diver still steers after focus return")
	# Lateral reach check: carve a horizontal gallery at y=10 and walk right;
	# as long as rope has slack, the diver must never get yanked backward.
	var cave = exp.cave
	for y in range(0, 12):
		for x in range(-1, 2):
			cave._put(x, y, "air")
			if cave.physics: cave.physics.liquid.erase(y * cave.width + cave.half_width + x)
	for x in range(-1, 95):
		for y in range(8, 11):
			cave._put(x, y, "air")
			if cave.physics: cave.physics.liquid.erase(y * cave.width + cave.half_width + x)
		cave._put(x, 11, "bedrock")
	if cave.physics:
		cave.physics.falling.clear()
		cave.physics._awake.clear()
	exp.fauna.mobs.clear()
	exp.rope.setup(cave, Vector2(10.0, -9.0), Game.attr("rope"), [[10.0, 10.0 * 20.0 - 9.0]], true)
	exp._update_position()
	var pullbacks := 0
	var last_x: float = exp.actor.x
	var max_x: float = last_x
	_key(KEY_D, true)
	for _k in 240:
		await get_tree().process_frame
		if exp.actor.x < last_x - 1.0:
			pullbacks += 1
		last_x = exp.actor.x
		max_x = maxf(max_x, last_x)
	_key(KEY_D, false)
	await _frames(3)
	_ok(pullbacks == 0 and max_x > 250.0, "Lateral walk has zero pullbacks (pullbacks=%d, max_x=%.1f)" % [pullbacks, max_x])
	print("  mined before S test: %d" % mined0)

func _diner_phase() -> void:
	print("[diner]")
	var started := Game.start_dinner(true)
	_ok(started, "Diner opens from camp")
	var ok := await _wait_phase("dinner")
	_ok(ok, "Diner loads")
	if not ok:
		return
	await _frames(60)
	var fast := _find(main.screen, func(c): return c is BaseButton and "快进" in str(c.tooltip_text) and not "快快进" in str(c.tooltip_text))
	var faster := _find(main.screen, func(c): return c is BaseButton and "快快进" in str(c.tooltip_text))
	_ok(fast != null and faster != null, "Diner shows > and >> buttons")
	if faster:
		await _click(faster.get_global_rect().get_center())
		await _frames(5)
	if fast:
		await _click(fast.get_global_rect().get_center())
		await _frames(5)
	var numeric := _find(main.screen, func(c): return c is Button and str(c.text) in ["1x", "2x", "×1", "×2", "1×", "2×"])
	_ok(numeric == null, "No numeric speed labels in the diner")
	await _frames(30)
	Game.finish_dinner({"served": 0, "earned": 0})
	await _frames(10)
	if Game.s.phase != "base":
		Game.go("base")
