extends SceneTree
## Requires a real display. Run with --script tests/undersky_motion.gd.
## Tests the actual world renderer after the wall cache moves to a new tile.
const Cave = preload("res://game/world/caverns.gd")
const Sight = preload("res://game/world/undersky_sight.gd")
const Atlas = preload("res://game/world/cavern_atlas.gd")


class Chart:
	var seen := PackedByteArray()
	var sight := Sight.new()
	var fauna := RefCounted.new()
	func _init() -> void:
		seen.resize(Cave.WIDTH * (Cave.DEPTH + 1))
		seen.fill(1)
		sight.visible = seen.duplicate()
		fauna = null


class WindowProbe extends Node2D:
	var cave := Cave.new()
	var dive := Chart.new()
	var cam := Vector2(-240, 465)
	var eye := Vector2(10, 600)
	var probe := false

	func _draw() -> void:
		cave.render(self, cam, eye, 1.47)
		# A white calibration beacon is as bright as a mineral or a mob.
		if probe:
			for point in [Vector2(-190, 610), Vector2(10, 610)]:
				draw_rect(Rect2(point - cam - Vector2(3, 3), Vector2(7, 7)), Color.WHITE)
		cave.foreground(self, cam, eye, 1.47)


func _initialize() -> void:
	_capture.call_deferred()


func _frame(stage: WindowProbe) -> Image:
	stage.queue_redraw()
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("A graphics driver is required for the motion test.")
		quit(1)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1440, 810)
	var stage := WindowProbe.new()
	stage.scale = Vector2(3, 3)
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.cave.setup(42, 0, 1, {})
	stage.cave.sites = null
	for y in range(20, 41):
		for x in range(-18, 19):
			stage.cave._put(x, y, "rock")
	# Fixed veins and a basalt inlay deliberately cross multiple UV seams.
	for x in range(-5, 5):
		stage.cave._put(x, 29, "crystal")
		stage.cave._put(x, 31, "ore" if x < 1 else "cap")
	stage.cave._put(3, 30, "dense")
	root.add_child(stage)
	await RenderingServer.frame_post_draw
	var origin := stage.cam
	var previous := await _frame(stage)
	var base := Rect2i(361, 246, 642, 304)
	var reference := previous.get_region(base)
	var worst := 0
	for delta in [Vector2(1, 0), Vector2(7, -3), Vector2(19, 4), Vector2(27, 21),
			Vector2(-23, -22), Vector2(-21, 3), Vector2(0, 0)]:
		stage.cam = origin + delta
		var snap := await _frame(stage)
		var bounds := Rect2i(base.position - Vector2i(delta * 3), base.size)
		var observed := snap.get_region(bounds)
		var a := observed.get_data()
		var b := reference.get_data()
		var wrong := 0
		for i in a.size():
			if absi(a[i] - b[i]) > 3:
				wrong += 1
		worst = maxi(worst, wrong)
		print("Pan ", delta, ": ", wrong, " wall channels changed > 3/255.")
	if worst > 12:
		printerr("Texture seam or lighting leak detected.")
		quit(1)
		return
	# A marker in unseen territory must stay hidden. The player's own marker
	# must remain visible through both the lantern falloff and the veil.
	stage.dive.seen.fill(0)
	for y in range(24, 37):
		for x in range(-7, 8):
			stage.dive.seen[y * Cave.WIDTH + Cave.HALF_WIDTH + x] = 1
	stage.dive.sight.visible = stage.dive.seen.duplicate()
	stage.probe = true
	stage.cam = origin - Vector2(21, 0)
	var covered := await _frame(stage)
	var secret := Vector2i((Vector2(-190, 610) - stage.cam) * 3)
	var center := Vector2i((Vector2(10, 610) - stage.cam) * 3)
	var alpha := covered.get_pixelv(secret).v
	var lamp := covered.get_pixelv(center).v
	print("Beacon brightness hidden ", alpha, " vs. visible ", lamp)
	if alpha > 0.16 or lamp < 0.92:
		printerr("Fog does not preserve the chart boundary.")
		quit(1)
		return
	# Eight different hidden deposits must draw precisely the same image
	# as hidden host rock, even when identical ore is visible beside them.
	stage.probe = false
	stage.cave._put(7, 29, "ore")
	stage.cave._art.invalidate(7, 29)
	var host := await _frame(stage)
	for kind in Atlas.ORES:
		stage.cave._put(8, 29, kind)
		stage.cave._art.invalidate(8, 29)
		var hidden := await _frame(stage)
		if hidden.get_data() != host.get_data():
			printerr("Hidden ", kind, " changed the visible edge or its glow")
			quit(1)
			return
	print("Eight hidden mineral samples left exactly zero differing channels.")
	stage.free()
	print("Movement, rock occlusion and foreground checked on native pixels.")
	quit()
