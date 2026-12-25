extends Label
## Keep Godot's hover delay, focus and automatic dismissal. Position only
## the resulting tooltip, leaving orders & the miner unobscured.
const FONT = preload("res://game/assets/fonts/NotoSC-Bold.otf")
var pointer: Vector2
var away := Vector2.ZERO
var screen_area := Rect2()
var subject := Rect2()
var in_cave := false
var scene_to_display := Transform2D.IDENTITY

static func font_px()->int:
	return 23 if Game.settings.get("large_text",false) else 18


func _init(source: Control, hint: String, cave: bool=false, avoid: Vector2=Vector2.ZERO) -> void:
	text=hint
	visible=false
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_theme_font_override("font",FONT)
	add_theme_font_size_override("font_size",font_px())
	add_theme_color_override("font_color",Color("2b1b0e"))
	add_theme_constant_override("line_spacing",3)
	if is_instance_valid(source) and source.is_inside_tree():
		pointer=source.get_global_mouse_position()
		subject=source.get_global_rect()
		screen_area=source.get_viewport().get_visible_rect()
		scene_to_display = source.get_viewport().get_screen_transform()
		scene_to_display.origin += Vector2(source.get_window().position)
	away=avoid
	in_cave=cave

func _ready() -> void:
	visible=false
	call_deferred("_place_popup")

func _place_popup() -> void:
	visible=false
	var popup:=get_window()
	if popup!=null and popup is PopupPanel:
		popup.hide()
