extends Node
## Graphical regression for the live expedition HUD. Local glyphs, item
## counts, interactions, warnings and pointer highlights come from gameplay.
const Dive = preload("res://game/world/expedition.gd")
const DT := 1.0 / 60.0
var d
var path := ""


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0, 0, 0)
	path = ProjectSettings.globalize_path("user://hud")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			path = arg.trim_prefix("--shots=")
	DirAccess.make_dir_recursive_absolute(path)
	Game.new_scenario("story", 43)
	Game.go("base")
	Game.start_dive()
	d = Dive.new()
	d.size = Vector2(1440, 810)
	add_child(d)
	d.set_physics_process(false)
	await _capture("surface")
	for i in 80:
		d.advance(DT, 0, true, false, Vector2.DOWN)
	await _capture("cave")
	d.swap_weapon()
	for i in 16:
		d.advance(DT)
	d.hp = 74.0
	d.oxygen = 107.0
	Game.s.look = 81
	d.hud.tick(0.2)
	await _capture("variant")
	d.toggle_card("map")
	await _capture("overview")
	d.handle_back()
	d.hud._over("pack")
	d.hp = 12.0
	d.oxygen = 19.0
	Game.s.look = 38
	d.hud.tick(0.2)
	await _capture("danger")
	d.free()
	await Sound.shutdown()
	get_tree().quit()


func _capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	assert(image.save_png(path.path_join(label + ".png")) == OK)
	print(label, " ",image.get_size())
