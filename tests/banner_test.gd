extends Node
## Run headless, or append -- /path/to/dir to capture the live component.
const Banner = preload("res://game/field/banner.gd")
const Artwork = preload("res://game/field/artwork.gd")
const FIRST := [0, 1, 2, 3, 8, 13, 20, 25, 32, 64, 69, 83]
var checks := 0
var failures := 0
var out := ""
var exits := 0


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Banner / " + message)


func _hover(p: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = p
	get_viewport().push_input(motion, true)


func _frame(tag: String) -> void:
	if out.is_empty():
		return
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	_check(frame.save_png(out.path_join("banner-" + tag + ".png")) == OK, tag)


func _ready() -> void:
	Game.test_mode = true
	Game.settings.motion = true
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		out = args[0]
		get_window().size = Vector2i(1920,1080) if "large" in args else Vector2i(1440,810)
		await get_tree().process_frame
		await get_tree().process_frame
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/field/atlas.json"))
	var entries: Array = book.medals
	var progress := {}
	var unlocked := {}
	var names := {}
	_check(entries.size() == 96, "Complete collection")
	for i in entries.size():
		var m: Dictionary = entries[i]
		_check(not names.has(m.icon) and Artwork.texture(m.icon) != null, str(m.icon))
		names[m.icon] = true
		unlocked[m.id] = int(m.count)
		progress[m.id] = int(m.count) + 1 if i in FIRST else maxi(0, int(m.count) - 1)
	var wall := Banner.new()
	wall.setup(entries, progress)
	add_child(wall)
	wall.closed.connect(func(): exits += 1)
	_check(wall.size == Vector2(1440,810), "Logical view")
	_check(wall.total == FIRST.size() and wall.hovered == -1, "Partial badges stay dark")
	_hover(Vector2(80,80))
	await _frame("twelve")
	for i in entries.size():
		var center := Banner.center(i)
		_check(Banner.GRID.has_point(center), "Cloth boundaries")
		_hover(center)
		_check(wall.hovered == i, "Pointer identifies pin %d" % i)
		_check(bool(wall.complete[i]) == (i in FIRST), "Threshold %d" % i)
		if i in [0, 84, 95]:
			await _frame("hover-%02d" % (i + 1))
	_hover(Vector2(720,660))
	_check(wall.hovered == -1, "Hover caption clears on cloth")
	wall.setup(entries,{})
	_check(wall.total == 0, "Empty board")
	await _frame("new")
	wall.setup(entries,unlocked)
	_check(wall.total == 96, "Completed board")
	await _frame("complete")
	var p := wall.close_button.get_global_rect().get_center()
	_hover(p)
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = p
		click.pressed = down
		get_viewport().push_input(click,true)
	_check(exits == 1, "Close on outer edge")
	wall.handle_back()
	_check(exits == 1, "No duplicate close")
	print("Medal banner • %d checks • %d errors" % [checks,failures])
	await Sound.shutdown()
	get_tree().quit(1 if failures else 0)
