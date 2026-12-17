extends Control
## Inspect the fitting bay, poses and tools at the current window resolution.
## godot --resolution 1440x810 res://tests/robot_review.tscn -- out=/path

const Outfit = preload("res://game/screen/outfit.gd")
const UI = preload("res://game/ui/ui.gd")
const Cast = preload("res://game/art/cast.gd")
const Robot = preload("res://game/art/robot.gd")
const ACTIONS := ["idle","idle","walk","jump","climb","dig","shoot","shoot","hurt","cook","serve"]
const TOOLS := ["none","drill","drill","drill","drill","drill","blade","pulse","drill","none","none"]

var sheet: Control
var folder := ""
var page := 0


func _ready() -> void:
	theme = UI.make_theme()
	Game.test_mode = true
	Game.settings.motion = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			folder = arg.trim_prefix("out=")
	if folder.is_empty():
		folder = "user://robot-gallery"
	DirAccess.make_dir_recursive_absolute(folder)
	sheet = Outfit.new()
	sheet.setup(0)
	add_child(sheet)
	await _capture("robot-outfit")
	sheet.setup(25)
	await _capture("robot-flight")
	sheet.setup(78)
	await _capture("robot-miner")
	sheet.setup(43)
	await _capture("robot-beret")
	sheet.get_node("display_0").pressed.emit()
	sheet._showcase=2.58
	sheet.set_process(false)
	sheet._display.queue_redraw()
	await _capture("robot-outfit-cook")
	sheet.queue_free()
	page = 1
	queue_redraw()
	await _capture("robot-turns")
	page = 2
	queue_redraw()
	await _capture("robot-aim")
	page = 3
	queue_redraw()
	await _capture("robot-heads")
	await Sound.shutdown()
	get_tree().quit()


func _capture(id: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var output := folder.path_join(id+".png")
	assert(image.save_png(output)==OK)
	print("Captured ",output)


func _draw() -> void:
	draw_rect(UI.RECT, Color("18253b"))
	if page == 1:
		for row in 5:
			var y := 134+row*159
			draw_rect(Rect2(0,y,1440,3),Color("34465b"))
			Game.s.look = [0,25,42,59,92][row]
			for i in ACTIONS.size():
				Cast.chef(self, Vector2(54+i*130,y),0.31,-1 if row%2 else 1,ACTIONS[i],TOOLS[i],4.4)
	elif page == 2:
		for row in 5:
			var y := 131 + row*158
			draw_rect(Rect2(0,y,1440,3),Color("34465b"))
			for i in 9:
				var aim := (i-4)*PI/8
				var gear: String = ["drill","pulse","blade","drill","pulse"][row]
				Robot.draw(self,Vector2(70+i*160,y),0.31+0.11*i,1 if row<3 else -1,"dig" if gear=="drill" else "shoot",gear,4.2,aim,row*19)
	elif page == 3:
		for look in 96:
			Robot.draw(self,Vector2(44+look%12*121,92+look/12*100),0.18,1,"idle","drill",3,0.0,look)
