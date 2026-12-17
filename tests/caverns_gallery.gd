extends SceneTree
## Capture actual terrain without HUD, winch or actors. Needs a graphics driver.
## godot --audio-driver Dummy --script tests/caverns_gallery.gd -- /absolute/output/folder
const Cave = preload("res://game/world/caverns.gd")
const PLATES := [
	# tag, seed, biome, x column, depth in metres
	["01_mine", 6, 0, 0, 6],
	["02_aqueduct", 5, 2, -4, 15],
	["03_swamp", 10, 1, 0, 24],
	["04_smelter", 2, 2, 7, 36],
	["05_vault", 3, 0, 0, 49],
	["06_rift", 5, 2, -2, 63],
]


class Landscape extends Node2D:
	var cave := Cave.new()
	var focus: Vector2

	func frame(plate: Array) -> void:
		cave.setup(plate[1], plate[2], 1, {})
		focus = Vector2(plate[3] * Cave.TILE + 10, plate[4] * Cave.TILE)
		if plate[0] == "01_mine":
			for y in range(3):
				cave.dig(0, y)
		if plate[0] == "05_vault":
			focus.x = cave.gate.x * Cave.TILE + 10
		queue_redraw()

	func _draw() -> void:
		var camera := focus - Vector2(240, 135)
		cave.render(self, camera, focus, 1.23)
		cave.foreground(self, camera, focus, 1.23)


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Cavern captures require a graphics display.")
		quit(1)
		return
	var argv := OS.get_cmdline_user_args()
	if "--check" in argv:
		await _resolution_check()
		return
	var folder := argv[0] if not argv.is_empty() else "user://caverns_gallery"
	DirAccess.make_dir_recursive_absolute(folder)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1440, 810)
	var stage := Landscape.new()
	stage.scale = Vector2(3, 3)
	root.add_child(stage)
	for plate in PLATES:
		stage.frame(plate)
		for frame in range(2):
			await RenderingServer.frame_post_draw
		var capture := root.get_texture().get_image()
		var path: String = folder.path_join(plate[0] + ".png")
		if capture.save_png(path) != OK:
			push_error("Cannot write " + path)
			quit(1)
			return
		print(path, "  ", capture.get_size())
	quit()

func _resolution_check() -> void:
	# Render a real cut at six sizes. This also catches stale cache entries
	# when the player drills without moving the camera out of its current tile.
	var surface := SubViewport.new()
	surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	surface.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	var stage := Landscape.new()
	root.add_child(surface)
	surface.add_child(stage)
	for width in [960, 1280, 1440, 1920, 2560, 3840]:
		var factor := float(width) / 480.0
		var target := Vector2i(width, width * 9 / 16)
		surface.size = target
		stage.scale = Vector2.ONE * factor
		stage.frame(["before", 6, 0, 0, 0])
		for frame in range(2):
			await RenderingServer.frame_post_draw
		var image := surface.get_texture().get_image()
		var p := Vector2i(240 * factor, 165 * factor)
		var cap := image.get_pixelv(p)
		for y in range(3):
			stage.cave.dig(0, y)
		stage.queue_redraw()
		for frame in range(2):
			await RenderingServer.frame_post_draw
		var after := surface.get_texture().get_image()
		if image.get_size() != target or after.get_size() != target or cap.is_equal_approx(after.get_pixelv(p)):
			push_error("Drill projection failed at %s" % target)
			quit(1)
			return
		print("Cavern redraw verified at ", target)
	quit()
