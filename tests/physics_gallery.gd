extends Node
## Optional native screenshots from an ordinary first-day dive. No seeded
## inventory or position overrides. Off-screen capture needs an actual display.
const Dive = preload("res://game/world/expedition.gd")
const DT := 1.0 / 60.0
var d
var shots: String
var frame_count := 0
var film := false


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0, 0, 0)
	shots = ProjectSettings.globalize_path("res://.runtime/shots")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
		if arg == "--film":
			film = true
	DirAccess.make_dir_recursive_absolute(shots)
	Game.new_scenario("story", 42)
	Game.go("base")
	Game.start_dive()
	d = Dive.new()
	d.size = Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	await take("01-entry")
	for i in 140:
		d.advance(DT,0,true,false,Vector2.DOWN)
		if d.grounded and d.depth >= 6:
			break
		await movie_tick()
	for i in 105:
		d.advance(DT,0,false,false,Vector2.ZERO,d.fauna.assist(Vector2.LEFT),true)
		await movie_tick()
	await take("02-pool")
	for i in 36:
		d.advance(DT,1)
		await movie_tick()
		if d.actor.x >= 47:
			break
	for i in 25:
		d.advance(DT)
		await movie_tick()
	await take("03-bank")
	for i in 50:
		d.advance(DT,0,false,false,Vector2.RIGHT)
		await movie_tick()
		if d.cave.tile(3,6) == "air":
			break
	for i in range(170):
		d.advance(DT)
		await movie_tick()
		if i in [3,21,30,39,57,98,165]:
			await take("04-release-%03d"%i)
	print("DIVE demo at ",d.actor," tile ",d.tile_at(d.actor)," HP ",d.hp," dense ",d.cave.tile(6,9))
	d.free()
	await Sound.shutdown()
	get_tree().quit()


func movie_tick() -> void:
	if film and frame_count % 2 == 0:
		await take("frame_%04d"%(frame_count/2))
	frame_count += 1


func take(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var code := img.save_png(shots.path_join(file+".png"))
	if code != OK:
		push_error(error_string(code))
	print(file, " ",img.get_size()," actor ",d.actor, " depth ",d.depth)
