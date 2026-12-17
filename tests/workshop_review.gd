extends SceneTree
## Native screens over the real, running camp. Optional user arguments:
## -- out=/path hull=3 climate=4
var folder := "user://workshop-review"
var camp
var game


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = root.get_node("Game")
	game.test_mode = true
	game.settings.autopause = false
	game.settings.motion = false
	game.settings.hints = false
	game.s = game._initial("story",47961)
	var s: Dictionary = game.s
	s.phase = "base"
	s.hull = 0
	s.climate = 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			folder = arg.trim_prefix("out=")
		elif arg.begins_with("hull="):
			s.hull = clampi(arg.trim_prefix("hull=").to_int(),0,4)
		elif arg.begins_with("climate="):
			s.climate = clampi(arg.trim_prefix("climate=").to_int(),0,7)
	game.Records.hull_info(s,s.hull)
	DirAccess.make_dir_recursive_absolute(folder)
	camp = load("res://game/screen/camp.gd").new()
	camp.size = Vector2(1440,810)
	camp.theme = load("res://game/ui/ui.gd").make_theme()
	root.add_child(camp)
	camp.open_book(0)
	await _frame("start")
	s.credits = 379
	for id in s.stock:
		s.stock[id] = 5
	s.gear.drill = 3
	s.gear.armor = 2
	s.gear.pack = 3
	s.gear.rope = 2
	s.shop.cook = 1
	s.shop.seats = 1
	s.shop.stove = 1
	s.shop.hangar = 1
	s.market = true
	s.market_left = 2
	s.achievements = {"first_dive":1,"first_meal":1,"clone":2,"deep":3}
	s.repaired = 1
	s.fuel = 3
	s.clues = 2
	s.quest = {"item":"crystal","qty":2,"reward":90,"client":"星港领航员"}
	for i in 9:
		game.log_line(["完成星港领航员的委托，收到 90 星币。","餐厅收市，服务了 6 位食客。","情报 1  ·  地心焰在地下 44 米的古门之后。地图上标好了入口。"][i%3])
	camp.overlay.select(0,"pack")
	await _frame("gear")
	camp.overlay.select(1,"hangar")
	await _frame("facilities")
	camp.overlay.select(2,"cap")
	await _frame("warehouse")
	camp.overlay._supplies()
	await _frame("supplies")
	camp.overlay.handle_back()
	camp.overlay.select(3)
	await _frame("dock")
	camp.overlay.select(4,"quest")
	await _frame("quest")
	camp.overlay._pick("log")
	await _frame("logs")
	camp.overlay._pick("trophies")
	await _frame("awards")
	s.repaired = 3
	s.boss_dead = true
	s.clues = 3
	camp.overlay.select(3)
	await _frame("ready")
	s.world.lost = [{}]
	camp.overlay._leave()
	await _frame("leave")
	await root.get_node("Sound").shutdown()
	quit()


func _frame(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var output := folder.path_join("workshop-"+name+".png")
	assert(image.save_png(output)==OK)
	print("Captured ",output)
