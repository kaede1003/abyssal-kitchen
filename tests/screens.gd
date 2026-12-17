extends Node
## Deterministic gallery of real control trees, never loaded from the game.
const Main = preload("res://game/main.tscn")
var app: Control
var out_dir := "user://captures"
var screens: Array[String]

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	Game.test_mode = true
	Game.settings.autopause = false
	Game.last_slot = 0
	Game.storage.folder = "user://test-galleries"
	app = Main.instantiate()
	add_child(app)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out_dir = arg.trim_prefix("out=")
		else:
			screens.append(arg)
	DirAccess.make_dir_recursive_absolute(out_dir)
	await run()
	await Sound.shutdown()
	get_tree().quit()

func frame(tag: String) -> void:
	if not tag in screens and not screens.is_empty():
		return
	for i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	assert(img.save_png(out_dir.path_join(tag+".png"))==OK)
	print(tag, "  ",img.get_size())

func run() -> void:
	await frame("title")
	for page in ["settings","help","quit"]:
		if page in screens or screens.is_empty():
			app.show_menu(page)
			await frame(page)
			app.close_menu()
	if "title_only" in screens:
		return
	Game.playing = true
	Game.s=Game._initial("story",47961)
	if "space" in screens or screens.is_empty():
		Game.s.fuel=5
		Game.prepare_routes()
		Game.s.phase="space"
		app._mount("space")
		await frame("space")
	if "space_only" in screens:
		return
	if "dinner" in screens or "service" in screens or screens.is_empty():
		Game.s=Game._initial("endless",58913)
		Game.s.shop={"seats":2,"hangar":2,"guard":1,"cook":1,"stove":2}
		Game.s.stock={"cap":3,"meat":5,"spice":2,"eel":3,"yeast":3}
		Game.s.day=5
		Game.s.rep=43
		Game.s.evening=true
		Game.s.phase="dinner"
		app._mount("dinner")
		await frame("dinner")
		if "service" in screens or screens.is_empty():
			app.screen._begin()
			for i in range(156):
				app.screen._process(1./30)
			await frame("service")
		Game.s=Game._initial("story",47961)
	if "dive" in screens or screens.is_empty():
		Game.s.phase="dive"
		app._mount("dive")
		var diver=app.screen
		diver.set_physics_process(false)
		for i in range(95):
			diver.advance(1.0/60,0,true,false,Vector2.DOWN)
			if diver.depth>=6 and diver.grounded: break
		for i in 38: diver.advance(1.0/60)
		await frame("dive")
		Game.s=Game._initial("story",47961)
	if not screens.is_empty() and "camp_only" in screens:
		Game.s.phase="base"
		app._mount("base")
		await frame("base")
		for i in range(5):
			app.screen.open_book(i)
			await frame(["gear","shop","warehouse","dock","quest"][i])
			if i==2:
				app.screen.overlay._supplies()
				await frame("supplies")
				app.screen.overlay.handle_back()
			if i==4:
				for key in ["log","trophies"]:
					app.screen.overlay._pick(key)
					await frame(key)
			app.screen.close_modal()
		return
	if "story" in screens or screens.is_empty():
		Game.s.phase="intro"
		app._mount("intro")
		app.screen.set_process(false)
		app.screen.page.seek(5.8)
		await frame("intro")
		app.screen.page.seek(15.5)
		await frame("landing")
		Game.s.shop.hangar=2
		Game.s.phase="ending"
		app._mount("ending")
		app.screen.flight.at=1.05
		await frame("ending")
		Game.s.phase="credits"
		app._mount("credits")
		app.screen.t=3
		await frame("credits")
