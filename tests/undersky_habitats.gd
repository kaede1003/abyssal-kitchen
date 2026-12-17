extends Node2D
## Art integration test. Search a real seeded map for open vantage points,
## without digging or editing the chart. Does not imply progression unlocks.
const Cave = preload("res://game/world/caverns.gd")
const Habitat = preload("res://game/world/habitats.gd")
const Sight = preload("res://game/world/undersky_sight.gd")
const Cast = preload("res://game/art/cast.gd")
var cam := Vector2.ZERO
var feet := Vector2.ZERO
var dive
var ready_to_draw := false


class Survey:
	var cave := Cave.new()
	var seen := PackedByteArray()
	var sight := Sight.new()

	func _init() -> void:
		seen.resize(Cave.WIDTH * (Cave.DEPTH + 1))


func _draw() -> void:
	if not ready_to_draw:
		return
	var mine = dive.cave
	var pilot := feet - cam
	mine.render(self, cam, feet, 1.2)
	var anchor := Vector2i((feet / 20).floor())
	for i in 8:
		if mine.solid(anchor.x, anchor.y - 1):
			break
		anchor.y -= 1
	var rope := PackedVector2Array([Vector2(anchor * 20) + Vector2(10, 0) - cam, pilot - Vector2(6, 11)])
	draw_polyline(rope, Color("171529"), 3)
	draw_polyline(rope, Color("ffd070"), 1)
	Cast.chef(self, pilot, 1.2, 1, "idle", "drill", 1.0)
	mine.foreground(self, cam, feet, 1.2)


func _vantage(zone: int, sky: int) -> Vector2i:
	var mine = dive.cave
	var center := Habitat.anchor(zone, mine.seed_id, sky)
	var best := -INF
	var chosen := Vector2i(-999, -999)
	for y in range(maxi(2, center.y - 7), mini(79, center.y + 7) + 1):
		for x in range(-44, 45):
			if Habitat.zone_at(x, y, mine.seed_id, sky) != zone or mine.solid(x, y) or mine.solid(x, y - 1):
				continue
			if mine.tile(x, y) not in ["air", "water"]:
				continue
			var p := Vector2i(x, y)
			var score := -0.72 * p.distance_to(center)
			if mine.solid(x, y + 1):
				score += 13.5
			for dx in range(-8, 9):
				for dy in range(-5, 5):
					var q := p + Vector2i(dx, dy)
					if not Sight.ray(mine, p, q):
						continue
					if not mine.solid(q.x, q.y):
						score += 1.0
						if zone in [5, 6, 9] and mine.tile(q.x, q.y) == "water":
							score += 10.0 if zone == 9 else 2.4
						if zone in [9, 15] and mine.tile(q.x, q.y) == "lava":
							score += 6 if zone == 15 else -16
					elif dy < 0 and dx == 0:
						score -= 2
			if score > best:
				best = score
				chosen = p
	return chosen


func _ready() -> void:
	Game.test_mode = true
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().is_empty():
		push_error("Pass a writable destination after -- with a graphics driver")
		get_tree().quit(1)
		return
	Sound.set_levels(0, 0, 0)
	var output := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(output)
	Game.new_scenario("story", 42)
	var sky := int(Game.s.get("climate", 0))
	dive = Survey.new()
	dive.cave.setup(42, 0, 1, {})
	scale = Vector2(3, 3)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dive.sight.install(self)
	for z in range(1, 17):
		var p := _vantage(z, sky)
		if p.x < -48:
			push_error("No open tile for habitat " + str(z))
			get_tree().quit(1)
			return
		feet = Vector2(p * 20) + Vector2(10, 20)
		cam = feet - Vector2(240, 149)
		dive.sight.scan(dive.cave, p, dive.seen, false, 1.2)
		ready_to_draw = true
		queue_redraw()
		for i in 2:
			await RenderingServer.frame_post_draw
		var file := output.path_join("habitat-%02d.png" % z)
		var view := get_viewport().get_texture().get_image()
		if view.save_png(file) != OK:
			get_tree().quit(1)
			return
		print(z, "  ", Habitat.NAMES[z], "  ", p, "  ", view.get_size())
	await Sound.shutdown()
	get_tree().quit()
