extends SceneTree
## Native notebook plates with the specimen, ingredient and finished dessert.
## godot --script res://tests/guide_review.gd -- out=/path
var game
var camp
var guide
var folder:="user://guide-review"
var brief:=false

func _initialize()->void:
	_run.call_deferred()

func _run()->void:
	game=root.get_node("Game")
	game.test_mode=true
	game.settings.autopause=false
	game.settings.motion=false
	game.settings.hints=false
	game.s=game._initial("story",42)
	game.s.phase="base"
	for param in OS.get_cmdline_user_args():
		if param.begins_with("out="):folder=param.trim_prefix("out=")
		if param=="brief":brief=true
	DirAccess.make_dir_recursive_absolute(folder)
	camp=load("res://game/screen/camp.gd").new()
	camp.size=Vector2(1440,810)
	camp.theme=load("res://game/ui/ui.gd").make_theme()
	root.add_child(camp)
	camp.open_device("book")
	guide=camp.overlay.panel
	for id in ["C001","C011","C015","C022","C024","C026","C033","C034","C039","C041","C055"]:
		game.observe(id)
	guide._mark("C024")
	guide._open("C031")
	await _capture("unknown")
	game.observe("C031")
	game.give("D031",2)
	guide._mark("C031")
	await _capture("honey")
	guide._open("D031")
	await _capture("fruit")
	guide._cook("C031")
	guide._open("P031")
	await _capture("pudding")
	if not brief:
		guide._select_tab(0)
		await _capture("first")
		for id in ["T040","R002","B014","Q003","Q004","K001","C055","C068","W002"]:
			guide._open(id)
			await _capture(id)
		guide._select_tab(0)
		guide.query.text="C031"
		guide._search("C031")
		await _capture("search")
		guide._reset()
		guide._filter(2)
		await _capture("stars")
	await root.get_node("Sound").shutdown()
	quit()

func _capture(name:String)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	var picture:=root.get_texture().get_image()
	var dest:=folder.path_join("notes-"+name+".png")
	assert(picture.save_png(dest)==OK)
	print("Captured ",dest)
