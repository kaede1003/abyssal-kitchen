extends Node
## Capture the real expedition and inputs. No artificial terrain, actor
## coordinates or camera keyframes. Two simulation steps per film frame.
const Dive = preload("res://game/world/expedition.gd")
const DT := 1.0 / 60.0
const KEYS := [7, 75, 107, 135, 175, 216, 272, 315, 359, 402, 442, 477, 521, 570, 639]
var d
var path := ""
var frames: FileAccess
var movie := false


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0, 0, 0)
	path = ProjectSettings.globalize_path("user://tether")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			path = arg.trim_prefix("--shots=")
		if arg == "--movie":
			movie = true
	DirAccess.make_dir_recursive_absolute(path)
	if movie:
		frames = FileAccess.open(path.path_join("tether.rgba"), FileAccess.WRITE)
		if frames == null:
			push_error("Could not open film destination")
			get_tree().quit(1)
			return
	Game.new_scenario("story", 43)
	Game.go("base")
	Game.start_dive()
	d = Dive.new()
	d.size = Vector2(1440, 810)
	add_child(d)
	d.set_physics_process(false)
	var bends := 0
	var water := 0
	var max_slack := 0.0
	var collisions := 0
	for i in 648:
		_steer(i)
		bends = maxi(d.rope.bends.size(), bends)
		water = maxi(water, d.rope.hose.wet_nodes)
		max_slack = maxf(d.rope.hose.slack, max_slack)
		collisions += d.rope.hose.contact_count
		if i in KEYS:
			print("%03d | p %s bends %d load %.1f loose %.1f wet %d HP %d" % [i, d.actor, d.rope.bends.size(),
				d.rope.hose.tension, d.rope.hose.slack, d.rope.hose.wet_nodes, d.hp])
		if (movie and i % 2 == 0) or (i in KEYS and not movie):
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if movie:
				if img.get_format() != Image.FORMAT_RGBA8:
					img.convert(Image.FORMAT_RGBA8)
				frames.store_buffer(img.get_data())
			else:
				var code := img.save_png(path.path_join("cable-%03d.png" % i))
				if code != OK:
					push_error(error_string(code))
	if movie:
		frames.close()
	var ok: bool = bends > 1 and max_slack > 5.0 and d.actor.is_equal_approx(d.rope.anchor)
	print("TETHER CAPTURE | bends %d, slack %.2f, submerged %d, contacts %d, returned %s" % [bends,max_slack,water,collisions,ok])
	d.free()
	await Sound.shutdown()
	get_tree().quit(0 if ok else 1)


func _steer(i: int) -> void:
	if i == 89:
		var key := InputEventKey.new()
		key.keycode = KEY_SPACE
		key.pressed = true
		d._unhandled_input(key)
	if i >= 11 and i < 70:
		d.advance(DT, -1)
	elif i >= 142 and i < 201:
		d.advance(DT, 1)
	elif i >= 216 and i < 296:
		d.advance(DT, 0, true, false, Vector2.DOWN)
	elif i >= 296 and i < 332:
		d.advance(DT, 1, false, false, Vector2.RIGHT)
	elif i >= 332 and i < 408:
		d.advance(DT, 0, true, false, Vector2.DOWN)
	elif i >= 408 and i < 448:
		d.advance(DT, 1, false, false, Vector2.RIGHT)
	elif i >= 470 and i < 625:
		d.advance(DT, 0, false, true)
	else:
		d.advance(DT)
