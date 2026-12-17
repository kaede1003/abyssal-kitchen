extends Node
## Capture an ordinary expedition beside a debug cutaway of the exact
## same world. The survey is restored after the diagnostic exposure.
## Append --cut after the output path to remove one tile in that fixture.
const Dive = preload("res://game/world/expedition.gd")
var d
var dest: String
var errors := 0


func _ready() -> void:
	var sample:="--sample" in OS.get_cmdline_user_args()
	if (not sample and DisplayServer.get_name() == "headless") or OS.get_cmdline_user_args().is_empty():
		push_error("Use a display and pass -- /absolute/writable/directory")
		get_tree().quit(1)
		return
	Game.test_mode = true
	Sound.set_levels(0, 0, 0)
	dest = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dest)
	Game.new_scenario("story", 42)
	Game.go("base")
	Game.start_dive()
	d = Dive.new()
	d.size = Vector2(1440, 810)
	add_child(d)
	d.set_physics_process(false)
	print("Seed ", Game.s.seed_id, " geology ", Game.s.world.get("geology", 0))
	for i in 140:
		d.advance(1.0 / 60.0, 0, true, false, Vector2.DOWN)
		if d.grounded and d.depth >= 6:
			break
	for i in 105:
		d.advance(1.0 / 60.0, 0, false, false, Vector2.ZERO, d.fauna.assist(Vector2.LEFT), true)
	if sample:
		# The review checkpoint precedes the cutaway. It uses the same
		# discovery, health, rope and inventory as the first live frame.
		d.sync_save()
		var store:=Game.Storage.new()
		store.folder=dest
		var ok:=dest.is_absolute_path() and not store.exists(1) and store.write(1,Game.s)
		print("First well · ", d.depth," m · ",Game.s.bag," · saved ", ok)
		d.free()
		await Sound.shutdown()
		get_tree().quit(0 if ok else 1)
		return
	await shoot("01-live")
	var save: PackedByteArray = d.seen.duplicate()
	var visible: PackedByteArray = d.sight.visible.duplicate()
	var cam: Vector2 = d.view.cam
	d.hud.visible = false
	d.view.get_node("SurveyFilter").visible = false
	d.view.get_node("UndergroundFrame").visible = false
	d.seen.fill(1)
	d.sight.visible.fill(1)
	await shoot("02-open")
	for depth in [12, 22, 35]:
		d.view.cam = Vector2(cam.x, depth * 20 - 135)
		await shoot("open-%02dm" % depth)
	d.view.cam = cam
	d.seen = save
	d.sight.visible = visible
	d.view.get_node("SurveyFilter").visible = true
	d.view.get_node("UndergroundFrame").visible = true
	d.hud.visible = true
	await shoot("03-restored")
	if "--cut" in OS.get_cmdline_user_args():
		# Same world, time and camera as 02-open. Force the real terrain cut
		# after testing the restored survey, without mutating the save.
		d.hud.visible = false
		d.view.get_node("SurveyFilter").visible = false
		d.view.get_node("UndergroundFrame").visible = false
		d.seen.fill(1)
		d.sight.visible.fill(1)
		if d.cave.tile(-2, 2) != "ore":
			push_error("Expected the second copper pocket on seed 42")
			errors += 1
		d.cave.dig(-2, 2)
		if d.cave.tile(-2, 2) != "air":
			push_error("Copper drill left a solid centre")
			errors += 1
		await shoot("04-cut")

	d.free()
	await Sound.shutdown()
	get_tree().quit(int(errors > 0))


func shoot(tag: String) -> void:
	d.view.queue_redraw()
	d.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image.save_png(dest.path_join(tag + ".png")) != OK:
		errors += 1
	print(tag, "  ", image.get_size())
