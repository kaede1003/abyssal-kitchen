extends SceneTree
## Headless: line-of-sight checks. Display: sample the final on-screen
## pixels across all three visibility states with a late light overlay.
const Sight = preload("res://game/world/undersky_sight.gd")
const Cave = preload("res://game/world/caverns.gd")
const COLOR := Color(1.0, 0.21, 0.08, 1.0)
const CURRENT := Vector2i(-4, 18)
const MEMORY := Vector2i(6, 18)
const HIDDEN := Vector2i(9, 18)
const CAM := Vector2(-230, 245)
var failures := 0
var checks := 0


class Run:
	var seen := PackedByteArray()
	var sight := Sight.new()
	var cave := Cave.new()

	func _init() -> void:
		seen.resize(Cave.WIDTH * (Cave.DEPTH + 1))
		cave.setup(42, 0, 1, {})
		cave.sites = null
		# A sealed vertical basalt rib separates a lit trench from the
		# previous run's survey and from a completely unknown alcove.
		for y in range(6, 32):
			for x in range(-16, 17):
				cave._put(x, y, "rock" if x == 3 else "air")
		cave._put(4, 18, "crystal")
		for y in range(17, 20):
			for x in range(5, 8):
				seen[y * Cave.WIDTH + Cave.HALF_WIDTH + x] = 1
		sight.scan(cave, Vector2i(0, 18), seen, false, 1.0)


class Flash extends Node2D:
	var hot := false

	func _draw() -> void:
		if not hot:
			return
		# This child is installed *after* the scanner, like a ruin light.
		for cell in [CURRENT, MEMORY, HIDDEN]:
			var origin: Vector2 = Vector2(cell) * 20 - CAM
			draw_rect(Rect2(origin + Vector2(5, 5), Vector2(10, 10)), COLOR)


class Stage extends Node2D:
	var dive := Run.new()
	var glow:=Vector3.ZERO

	func guardian_light()->Vector3:
		return glow

	func _draw() -> void:
		var feet := Vector2(10, 379)
		dive.cave.render(self, CAM, feet, 1.25)
		dive.cave.foreground(self, CAM, feet, 1.25)
		# A combat tell drawn after the ordinary foreground pass.
		for cell in [CURRENT, MEMORY, HIDDEN]:
			draw_rect(Rect2(Vector2(cell) * 20 - CAM + Vector2(7, 15), Vector2(6, 3)), Color("14fdfd"))


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	_run.call_deferred()


func _index(cell: Vector2i) -> int:
	return cell.y * Cave.WIDTH + cell.x + Cave.HALF_WIDTH


func _logic() -> void:
	var run := Run.new()
	var mine := run.cave
	var state := run.sight
	check(state.visible[_index(CURRENT)] == 1, "Open trench in view")
	check(state.visible[_index(Vector2i(3, 18))] == 1, "First wall visible")
	check(run.seen[_index(Vector2i(4, 18))] == 0, "No remote crystal through wall")
	check(run.seen[_index(HIDDEN)] == 0, "Hidden alcove")
	check(run.seen[_index(MEMORY)] == 1 and state.visible[_index(MEMORY)] == 0, "Return memory")
	mine._put(3, 18, "air")
	state.scan(mine, Vector2i(0, 18), run.seen, false, 2)
	check(state.visible[_index(Vector2i(4, 18))] == 1, "Opening reveals next face")
	mine._put(3, 18, "dense")
	state.scan(mine, Vector2i(0, 18), run.seen, false, 3)
	check(run.seen[_index(Vector2i(4, 18))] and not state.visible[_index(Vector2i(4, 18))],
			"Fallen rock obscures mineral, chart retained")
	mine._put(1, 18, "rock")
	mine._put(0, 19, "rock")
	check(not Sight.ray(mine, Vector2i(0, 18), Vector2i(1, 19)), "Diagonal pinhole sealed")
	state.scan(mine, mine.vault, run.seen, true, 4)
	for y in range(mine.gate.y, mine.gate.y + 10):
		for x in range(mine.gate.x - 9, mine.gate.x + 10):
			check(state.visible[_index(Vector2i(x, y))] == 1, "Arena telegraph legible")
	var saved := Marshalls.raw_to_base64(run.seen)
	var loaded := Marshalls.base64_to_raw(saved)
	check(loaded == run.seen, "Existing survey save format")


func _sample(frame: Image, cell: Vector2i, k: float, offset := Vector2(10, 10)) -> Color:
	return frame.get_pixelv(Vector2i((Vector2(cell) * 20 - CAM + offset) * k))


func _pixels() -> void:
	var window := SubViewport.new()
	window.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	window.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	window.size = Vector2i(960, 540)
	root.add_child(window)
	var stage := Stage.new()
	window.add_child(stage)
	stage.dive.sight.install(stage)
	var actor := Flash.new()
	stage.add_child(actor)
	for width: int in [960, 1440, 1920]:
		var factor := width / 480.0
		window.size = Vector2i(width, width * 9 / 16)
		stage.scale = Vector2.ONE * factor
		actor.hot = false
		actor.queue_redraw()
		stage.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var dark := window.get_texture().get_image()
		actor.hot = true
		actor.queue_redraw()
		stage.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var frame := window.get_texture().get_image()
		var current := _sample(frame, CURRENT, factor)
		var previous := _sample(frame, MEMORY, factor)
		var unseen := _sample(frame, HIDDEN, factor)
		var attack := _sample(frame, CURRENT, factor, Vector2(10, 16))
		var shadow := _sample(frame, HIDDEN, factor, Vector2(10, 16))
		var grey := _sample(frame, MEMORY, factor, Vector2(10, 16))
		print("Sight ", width, " live ", current, " remembered ", previous, " unknown ", unseen)
		check(current.r > 0.91 and current.b < 0.19, "Active color lost")
		check(previous.r == previous.g and previous.b == previous.g and
				previous.r > 0.08 and previous.r < 0.40, "Memory must be darker neutral grey")
		check(unseen == _sample(dark, HIDDEN, factor) and unseen.v < 0.12, "Light leaked through unmapped wall")
		check(attack.g > 0.88 and attack.b > 0.88 and attack.r < 0.24, "Live combat telegraph missing")
		check(shadow.v < 0.12, "Late effect escaped fog")
		check(grey.r == grey.g and grey.b == grey.g and grey.g < 0.67, "Late effect escaped greyscale")
		var size := Vector2i(20 * factor, 20 * factor)
		var box := Rect2i(Vector2i((Vector2(HIDDEN) * 20 - CAM) * factor), size)
		check(dark.get_region(box).get_data() == frame.get_region(box).get_data(), "Unseen pixels changed with late light")
		# The strike light may illuminate a previously visited passage, but
		# neither its glow nor the weapon can expose unknown terrain.
		stage.glow=Vector3(MEMORY.x*20+10,MEMORY.y*20+10,.89)
		stage.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var flare:=window.get_texture().get_image()
		check(_sample(flare,MEMORY,factor).r>.8,"Mapped windup remains readable")
		check(flare.get_region(box).get_data()==frame.get_region(box).get_data(),"Guard light exposed unexplored terrain")
		check(not stage.dive.sight.visible[_index(MEMORY)],"Glow cannot enable shooting through walls")
		stage.glow=Vector3.ZERO
	window.free()


func _run() -> void:
	_logic()
	if DisplayServer.get_name() != "headless":
		await _pixels()
	print("Visibility: ", checks, " checks, ", failures, " failures")
	quit(int(failures > 0))
