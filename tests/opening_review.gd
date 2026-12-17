extends Control
## Native frame captures for inspection of panel seams, dialogue and timing.
## godot --resolution 1440x810 res://tests/opening_review.tscn -- out=/path
## For a real-time audiovisual render add --fixed-fps 24 --write-movie
## /path/intro.avi to the engine options and pass movie after --.
const Comic = preload("res://game/screen/comic.gd")
const UI = preload("res://game/ui/ui.gd")
const SHOTS := [0.43,1.84,3.80,4.37,5.81,7.71,8.55,10.98,12.91,13.92,15.65]
var folder := "user://opening-review"


func _ready() -> void:
	Game.test_mode = true
	Game.settings.autopause = false
	Game.settings.motion = true
	Game.s = Game._initial("story",14682)
	Game.s.hull = 0
	Game.s.look = 0
	Game.s.climate = 0
	theme = UI.make_theme()
	var times: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			folder = arg.trim_prefix("out=")
		elif arg.begins_with("hull="):
			Game.s.hull = clampi(arg.trim_prefix("hull=").to_int(),0,4)
		elif arg.begins_with("look="):
			Game.s.look = clampi(arg.trim_prefix("look=").to_int(),0,95)
		elif arg.begins_with("climate="):
			Game.s.climate = clampi(arg.trim_prefix("climate=").to_int(),0,7)
		elif arg=="calm":
			Game.settings.motion = false
		elif arg.is_valid_float():
			times.append(arg.to_float())
	if times.is_empty():
		times = SHOTS
	DirAccess.make_dir_recursive_absolute(folder)
	var scene := Comic.new()
	add_child(scene)
	if "movie" in OS.get_cmdline_user_args():
		Game.apply_levels()
		Sound.music("intro")
		await Game.phase_changed
		await Sound.shutdown()
		get_tree().quit()
		return
	scene.set_process(false)
	for at in times:
		scene.page.seek(at)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var output := folder.path_join("comic-%04d.png" % roundi(at*100))
		assert(image.save_png(output)==OK)
		print("Captured ",output)
	await Sound.shutdown()
	get_tree().quit()
