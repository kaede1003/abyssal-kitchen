## Capture the live surface renderer for review, also exercising clipping,
## mirroring, upgrade combinations and atlas seams at nonzero camera offsets.
## godot --audio-driver Dummy -s tests/vista_review.gd -- /path/to/output
extends SceneTree

const Vista = preload("res://game/art/vista.gd")

class Stage extends Node2D:
	var biome := 0
	var variation := 0
	var dusk := 0.0
	var t := 2.3
	var cabin_rect := Rect2()
	var cabin_calls := 0

	func _sample_cabin(area: Rect2) -> void:
		cabin_rect = area
		cabin_calls += 1
		draw_rect(area, Color("28ef6b"))

	func _draw() -> void:
		if variation == 6:
			draw_rect(Rect2(0,0,480,270), Color("141b35"))
			Vista.venue(self, Vector2(285,212), 4.0, 2, 1, _sample_cabin)
			return
		if variation >= 4:
			var f := 1 if variation == 4 else -1
			for y in range(270):
				var k := float(y) / 270.0
				draw_rect(Rect2(0, y, 480, 1), Color("10162c").lerp(Color("22354b"), k))
			for i in range(2):
				var line_y := 118 + 132 * i
				for x in range(17, 470, 7):
					draw_rect(Rect2(x, line_y, 4, 1), Color("425470"))
			Vista.lander(self, Vector2(139 if f == 1 else 102, 113), 4.5, f, 2, 1, 0, .88)
			Vista.lander(self, Vector2(359, 103), 2.8, f, 2, 1, .19, .4)
			Vista.lander(self, Vector2(117, 250), 2.6, f, 2, 1, .57)
			Vista.lander(self, Vector2(374 if f == 1 else 318, 250), 6.02, f, 2, 1, 1.0)
			return
		if variation == 3:
			draw_rect(Rect2(0,0,480,270), Color("141b35"))
			Vista.ship(self, Vector2(246, 76), 2.31, 1, 1.0, 3.0)
			Vista.ship(self, Vector2(117, 166), 1.6, 1, .87, 2, true)
			Vista.ship(self, Vector2(260, 166), 1.6, 1, 0.0, 2)
			Vista.ship(self, Vector2(408, 166), 1.6, 1, .35, 2)
			for i in range(4):
				Vista.ship(self, Vector2(63 + i * 115, 239), t, -1 if i == 1 else 1, i * .33, 1.0, i == 3)
			return
		var pan := (-523.0 if biome == 1 else 703.0) if variation == 2 else 0.0
		Vista.land(self, t, biome, pan, dusk, 42)
		var x := 330 if variation == 1 else 240
		var grade := 2 if dusk == 1.0 else 0
		if variation == 2:
			Vista.lander(self, Vector2(135, 188), t, -1, 2, 1, 0.0, .5)
			Vista.lander(self, Vector2(351, 206), t, 1, 1, 2, .43, 0.0)
		else:
			Vista.lander(self, Vector2(x, 206), t, 1, 1 + grade / 2, grade, 1.0, 0.0, false, biome, 3 + grade)

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):
		printerr("Choose an existing directory for the captured frames.")
		quit(1)
		return
	var canvas := SubViewport.new()
	canvas.size = Vector2i(1440, 810)
	canvas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	canvas.disable_3d = true
	canvas.transparent_bg = true
	canvas.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(canvas)
	var stage := Stage.new()
	stage.scale = Vector2(3, 3)
	canvas.add_child(stage)
	var errors := 0
	var signatures := {}
	if Vista.Craft.ATLAS.get_size() != Vector2(768,352):
		printerr("The craft atlas has changed. Check its sprite regions.")
		errors += 1
	for atlas in Vista.PANORAMAS:
		if atlas.get_size() != Vector2(Vista.PERIOD,2 * Vista.ROW):
			printerr("Panorama dimensions do not match the parallax strips.")
			errors += 1
	for zone in range(3):
		stage.biome = zone
		for variation in range(3):
			stage.variation = variation
			for light in range(2 if variation == 0 else 1):
				stage.dusk = .52 if variation == 2 else float(light)
				stage.t = 5.91 if variation == 1 else 2.3 + variation + zone + float(light) * 4.7
				stage.queue_redraw()
				await RenderingServer.frame_post_draw
				var screen := canvas.get_texture().get_image()
				var name := ["hero", "title", "travel"][variation] as String
				var path := args[0].path_join("%s%d_%d.png" % [name, zone, light])
				var sample := screen.get_region(Rect2i(12, 25, 280, 506)).get_data()
				var key := hash(sample)
				if signatures.has(key):
					printerr("Identical parallax regions in ", path, " and ", signatures[key])
					errors += 1
				signatures[key] = path
				if screen.save_png(path) != OK:
					printerr("Capture failed: ", path)
					errors += 1
				for x in range(0, 1440, 3):
					for y in range(0, 810, 3):
						if screen.get_pixel(x, y).a < .999:
							errors += 1
	for variation in range(3,6):
		stage.variation = variation
		stage.queue_redraw()
		await RenderingServer.frame_post_draw
		var filename: String = ["ship.png","poses.png","mirrors.png"][variation - 3]
		if canvas.get_texture().get_image().save_png(args[0].path_join(filename)) != OK:
			errors += 1
	# The restaurant draws on a double-density canvas at a fixed local origin.
	# Its art must overlay the shell and the retractable boarding equipment.
	stage.variation = 6
	stage.queue_redraw()
	await RenderingServer.frame_post_draw
	if stage.cabin_calls != 1 or stage.cabin_rect != Rect2(147,80,224,74):
		printerr("Mismatched cabin area or call count ", stage.cabin_rect, " / ", stage.cabin_calls)
		errors += 1
	var preview := canvas.get_texture().get_image()
	for x in [147,258,370]:
		for y in [80,115,153]:
			var marker := preview.get_pixel(3 * x + 1, 3 * y + 1)
			if marker.g < .89 or marker.r > .20:
				printerr("A foreground element covers the cabin at ", x, " / ", y)
				errors += 1
	print("Surface review: 15 captures and 1 callback test, %d errors" % errors)
	quit(1 if errors != 0 else 0)
