extends Control
## Render the actual overlay over a landing site. Use -- out=/path for PNGs.
const UI = preload("res://game/ui/ui.gd")
const Overlay = preload("res://game/field/overlay.gd")
const Vista = preload("res://game/art/vista.gd")

var folder := "user://equipment-review"
var card: Overlay


func _ready() -> void:
	Game.test_mode = true
	Game.settings.motion = false
	Game.settings.hints = false
	Game.s = Game._initial("story",31415)
	Game.s.phase = "base"
	theme = UI.make_theme()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			folder = arg.trim_prefix("out=")
	DirAccess.make_dir_recursive_absolute(folder)
	for id in Game.s.gear:
		Game.s.gear[id] = 3 if id=="rope" else 2
	Game.s.weapon = "pulse"
	_open(true)
	await _capture("equipment")
	card.panel.get_node("lever").pressed.emit()
	await _capture("equipment-blade")
	card.panel.get_node("weapon").pressed.emit()
	await _capture("equipment-pulse")
	_open(false)
	Game.s.look = 41
	Game.s.gear.pack = 4
	Game.s.gear.armor = 3
	Game.s.gear.pulse = 1
	Game.s.hull = 4
	card.panel.get_node("pack").pressed.emit()
	card.panel.refresh()
	await _capture("equipment-surface")
	card.panel.get_node("drill").pressed.emit()
	card.panel._aim = Vector2(420,438)
	await _capture("equipment-drill")
	await Sound.shutdown()
	get_tree().quit()


func _open(depth: bool) -> void:
	if is_instance_valid(card):
		card.free()
	card = Overlay.new()
	card.setup(self if depth else null,"chef")
	UI.place(self,card,UI.RECT,Control.MOUSE_FILTER_STOP)


func show_card(_section: String) -> void:
	pass


func _capture(id: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var output := folder.path_join(id+".png")
	assert(image.save_png(output)==OK)
	print("Captured ",output)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0,Vector2(3,3))
	Vista.land(self,.34,0,0,.78,31415)
	draw_set_transform(Vector2.ZERO)
