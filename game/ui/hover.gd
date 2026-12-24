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
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_theme_font_override("font",FONT)
	add_theme_font_size_override("font_size",font_px())
	add_theme_color_override("font_color",Color("2b1b0e"))
	add_theme_constant_override("line_spacing",3)
	pointer=source.get_global_mouse_position()
	subject=source.get_global_rect()
	screen_area=source.get_viewport().get_visible_rect()
	scene_to_display = source.get_viewport().get_screen_transform()
	scene_to_display.origin += Vector2(source.get_window().position)
	away=avoid
	in_cave=cave

func _ready() -> void:
	call_deferred("_place_popup")

func _place_popup() -> void:
	var popup:=get_window()
	if popup==null or not popup is PopupPanel:
		return
	var to_screen := Transform2D.IDENTITY if popup.is_embedded() else scene_to_display
	var bounds := Vector2(popup.size) / to_screen.get_scale()
	var pt:=Vector2(subject.get_center().x-bounds.x*.5,576-bounds.y)
	if in_cave:
		pt.x=pointer.x+54.0 if pointer.x>=away.x else pointer.x-bounds.x-54.0
		pt.y=pointer.y-bounds.y-46.0
		if pt.y<105: pt.y=pointer.y+55.0
		pt.x=clampf(pt.x,14,screen_area.size.x-bounds.x-14)
		if Rect2(pt,bounds).grow(45).has_point(away):
			pt.y=away.y-bounds.y-83 if away.y>252.0 else away.y+80.0
	popup.position=Vector2i(to_screen * pt.clamp(Vector2(12,12),screen_area.size-bounds-Vector2(12,12)))
