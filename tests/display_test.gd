extends Node
## Verifies the actual render texture after changing window size in a live game.
## Fullscreen requires a window manager. Run with -- --fullscreen to test it.
const Main=preload("res://game/main.tscn")
var checks:=0
var errors:=0
var app

func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name()=="headless":
		push_error("This test requires a graphical display")
		get_tree().quit(1)
		return
	Game.test_mode=true
	Game.storage.folder="user://display-%d"%OS.get_process_id()
	Game.settings.fullscreen=false
	Game.settings.autopause=false
	Game.settings.window_width=0
	app=Main.instantiate()
	add_child(app)
	await settle()
	Game.apply_display()
	await settle()
	check_view(get_window().size,"Auto")
	var choices:=Game.window_choices()
	var previous:=Vector2i.ZERO
	app.show_menu("settings")
	for i in range(choices.size()):
		app.menu._cycle_size(i-1,1)
		await settle()
		previous=choices[i]
		check_view(previous,"Settings")
	if "--fullscreen" in OS.get_cmdline_user_args():
		app.menu._toggle("fullscreen")
		await get_tree().create_timer(.6).timeout
		await settle()
		check_view(DisplayServer.screen_get_size(get_window().current_screen),"Fullscreen")
		app.menu._toggle("fullscreen")
		await get_tree().create_timer(.6).timeout
		await settle()
		check_view(previous,"Restore window")
	if not choices.is_empty():
		app.menu._cycle_size(0,1 if choices.size()>1 else 0)
		await settle()
		check_view(choices[mini(1,choices.size()-1)],"Downscale")
	app.close_menu()
	await Sound.shutdown()
	print("DISPLAY · %d checks, %d failed" % [checks,errors])
	get_tree().quit(1 if errors else 0)

func settle() -> void:
	for i in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw

func check_view(expected:Vector2i, tag:String) -> void:
	var view:=get_viewport()
	# ViewportTexture.get_size() includes the stretch transform. Read the
	# image itself, not the nominal dimensions of the wrapper.
	var texture:=view.get_texture().get_image().get_size()
	var real:=DisplayServer.window_get_size()
	var ui:=view.get_visible_rect().size
	print(tag," | native ",real," window ",get_window().size," rendered ",texture," canvas ",ui)
	checks+=1
	var canvas:=Vector2(1440,810)
	var fit:=canvas*minf(expected.x/canvas.x,expected.y/canvas.y)
	if real!=expected or get_window().size!=expected or Vector2(texture).distance_to(fit)>1.5 or not ui.is_equal_approx(canvas):
		push_error("Window, rendered image and UI out of sync for %s %s" % [tag,expected])
		errors+=1
