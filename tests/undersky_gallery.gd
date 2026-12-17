extends Node2D
## Same-camera comparison of live terrain rendering before and after a dig.
## Pass a writable folder with -- --shots=/absolute/folder
const Cave = preload("res://game/world/caverns.gd")
const Cast = preload("res://game/art/cast.gd")
var mine := Cave.new()
var cam := Vector2(-240, 162)
var feet := Vector2(10, 340)
var clock := 1.35
var step := 0


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0, 0, 0)
	scale = Vector2(3, 3)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mine.setup(42, 0, 3, {})
	mine.sites = null
	# Slope and galleries are fixed in this fixture. No substitute rendering.
	for x in range(-17, 18):
		for y in range(5, 26):
			var edges := absi(x) > 9
			var roof := 11 if x < -4 else (9 if x < 5 else 12)
			var floor_y := 17
			if x < -5: floor_y += 1
			if x > 4: floor_y -= 2
			var empty := (y > roof and y < floor_y and not edges) or x == -1 and y < 14
			empty = empty or (x >= 8 and y in [13, 14]) or (x < -8 and y in [15, 16])
			mine._put(x, y, "air" if empty else "rock")
	for q in [Vector2i(-10,10), Vector2i(-9,10), Vector2i(-9,11), Vector2i(-8,11), Vector2i(-7,11),
			Vector2i(-6,11), Vector2i(-5,10), Vector2i(7,19), Vector2i(8,19), Vector2i(8,18), Vector2i(9,18),
			Vector2i(9,17), Vector2i(10,17)]:
		mine._put(q.x, q.y, "ore")
	for q in [Vector2i(-4,19),Vector2i(-4,18),Vector2i(-3,18),Vector2i(-2,17),
			Vector2i(-1,17),Vector2i(0,17),Vector2i(1,17),Vector2i(2,17),Vector2i(3,17),
			Vector2i(3,18),Vector2i(4,18),Vector2i(5,19),Vector2i(8,9),Vector2i(9,10)]:
		mine._put(q.x, q.y, "crystal")
	for x in range(5,10):
		mine._put(x, 12, "cap")
	mine._put(8, 11, "cap")
	mine._put(6, 11, "cap")
	for x in range(-10,-6):
		mine._put(x, 18, "stone")
	for x in range(-8,-4):
		mine._put(x, 20, "cap")
	for x in range(6,9):
		mine._put(x, 15, "water")
	for q in [Vector2i(-10,12),Vector2i(-11,13),Vector2i(0,20),Vector2i(-1,20)]:
		mine._put(q.x, q.y, "spice")
	mine._put(7, 16, "eel")
	mine._put(8, 16, "eel")
	mine._put(6, 17, "relic")
	mine.volume = mine.Relief.new(mine._grid, mine.WIDTH, mine.gate, 42)
	mine.physics = mine.Strata.new()
	mine.physics.native_roots(mine)
	mine.physics.setup(mine, {})
	var shots := ProjectSettings.globalize_path("res://.runtime/shots")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
	DirAccess.make_dir_recursive_absolute(shots)
	await capture(shots, "01-seam")
	mine.dig(1, 17)
	step = 1
	await capture(shots, "02-broken")
	mine.dig(7, 12)
	mine.dig(-7, 11)
	step = 2
	await capture(shots, "03-severed")
	await Sound.shutdown()
	get_tree().quit()


func capture(shots: String, tag: String) -> void:
	queue_redraw()
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	if frame.save_png(shots.path_join(tag + ".png")) != OK:
		push_error("Unable to save " + tag)
		get_tree().quit(1)
	print(tag, " ", frame.get_size())


func _draw() -> void:
	mine.render(self, cam, feet, clock)
	var foot := feet - cam
	var rope := PackedVector2Array([Vector2(230, 0), Vector2(230, 55), foot - Vector2(7, 11)])
	draw_polyline(rope, Color("140e22"), 3.0)
	draw_polyline(rope, Color("ffd485"), 1.0)
	Cast.chef(self, foot, clock, 1, "idle", "drill", 1.0)
	mine.foreground(self, cam, feet, clock)
