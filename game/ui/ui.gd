extends RefCounted
## Helpers shared by the voyage screens. All controls use the same logical
## 1440 × 810 frame and never depend on the desktop's system fonts.
const Cast = preload("res://game/art/cast.gd")
const FONT = preload("res://game/assets/fonts/NotoSC-Bold.otf")
const INK := Color("101728")
const DEEP := Color("0b1324")
const PANEL := Color("172339")
const BORDER := Color("384d68")
const CREAM := Color("fff1d5")
const DIM := Color("afc3d6")
const AMBER := Color("ffc363")
const MINT := Color("6ee6c2")
const RED := Color("ff7766")
const BLUE := Color("79cffa")
const GOLD := Color("ffda80")
const SKY := Color("d6edfc")
const RECT := Rect2(0,0,1440,810)
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT

const Hover=preload("res://game/ui/hover.gd")
const TEX_FRAME_BRASS: Texture2D = preload("res://game/art/v23/ui/frame_brass.png")
const TEX_FRAME_ORNATE: Texture2D = preload("res://game/art/v23/ui/frame_ornate.png")
const TEX_BTN_IDLE: Texture2D = preload("res://game/art/v23/ui/btn_idle.png")
const TEX_BTN_HOVER: Texture2D = preload("res://game/art/v23/ui/btn_hover.png")
const TEX_BTN_PRESSED: Texture2D = preload("res://game/art/v23/ui/btn_pressed.png")
const TEX_BTN_GOLD_IDLE: Texture2D = preload("res://game/art/v23/ui/btn_gold_idle.png")
const TEX_BTN_GOLD_HOVER: Texture2D = preload("res://game/art/v23/ui/btn_gold_hover.png")
const TEX_BTN_GOLD_PRESSED: Texture2D = preload("res://game/art/v23/ui/btn_gold_pressed.png")
const TEX_BTN_MINT_IDLE: Texture2D = preload("res://game/art/v23/ui/btn_mint_idle.png")
const TEX_BTN_MINT_HOVER: Texture2D = preload("res://game/art/v23/ui/btn_mint_hover.png")
const TEX_BTN_MINT_PRESSED: Texture2D = preload("res://game/art/v23/ui/btn_mint_pressed.png")
const TEX_BTN_DANGER_IDLE: Texture2D = preload("res://game/art/v23/ui/btn_danger_idle.png")
const TEX_BTN_DANGER_HOVER: Texture2D = preload("res://game/art/v23/ui/btn_danger_hover.png")
const TEX_SLOT_BRASS: Texture2D = preload("res://game/art/v23/ui/slot_brass.png")
const TEX_SLOT_SEL: Texture2D = preload("res://game/art/v23/ui/slot_brass_selected.png")

static func nine_slice(tex: Texture2D, margin: float=18.0, modulate: Color=Color.WHITE) -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = tex
	st.texture_margin_left = margin
	st.texture_margin_right = margin
	st.texture_margin_top = margin
	st.texture_margin_bottom = margin
	st.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	st.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	st.modulate_color = modulate
	st.set_content_margin_all(0)
	return st

class HintButton extends Button:
	func _make_custom_tooltip(for_text: String) -> Object:
		if Game.s.phase=="dinner" and global_position.y>=570:
			return Hover.new(self,for_text)
		return null

class PixelIcon extends Control:
	var key: String
	var factor: float
	func _draw() -> void:
		Cast.item(self,size*0.5,key,factor)

static func make_theme() -> Theme:
	# Some rare characters on recipe and creature labels have no Ark glyph.
	# Use the shipped SC family before consulting host font services.
	var pixel:FontFile=preload("res://game/assets/fonts/ArkPixel12.ttf")
	if pixel.fallbacks.is_empty():
		var backup:Array[Font]=[FONT]
		pixel.fallbacks=backup
	var th := Theme.new()
	th.default_font = FONT
	th.default_font_size = 21
	th.set_color("font_color","Label",CREAM)
	var surface := box(Color("0e1828f5"), Color("c99b56aa"), 8, 1)
	surface.shadow_size = 6
	surface.shadow_color = Color("040914aa")
	surface.content_margin_left = 12.0
	surface.content_margin_right = 12.0
	surface.content_margin_top = 7.0
	surface.content_margin_bottom = 7.0
	th.set_stylebox("panel","TooltipPanel",surface)
	th.set_font_size("font_size","TooltipLabel",Hover.font_px())
	th.set_color("font_color","TooltipLabel",CREAM)
	return th

static func box(bg: Color, border: Color, radius: int=8, width: int=1, edge: int=0) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(width)
	st.set_corner_radius_all(radius)
	st.anti_aliasing = true
	st.corner_detail = 6
	st.shadow_color = Color(0.02,0.032,0.075,0.52)
	st.shadow_size = 0
	if edge>0:
		st.border_width_bottom = edge
	st.set_content_margin_all(0)
	return st

static func place(parent: Node, node: Control, rect: Rect2, input: int=Control.MOUSE_FILTER_IGNORE) -> void:
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = input
	parent.add_child(node)

static func layer(parent: Node, rect: Rect2=RECT, block: bool=false) -> Control:
	var control := Control.new()
	place(parent,control,rect,Control.MOUSE_FILTER_STOP if block else Control.MOUSE_FILTER_IGNORE)
	return control

static func panel(parent: Node, rect: Rect2, bg: Color=Color("0e1828f2"), border: Color=Color("c99b568c"), radius: int=10) -> Panel:
	var bg_panel := Panel.new()
	var st := box(bg, border, radius, 1 if border.a > 0.05 else 0)
	if rect.size.x >= 180.0 and rect.size.y >= 80.0:
		st.shadow_size = 8
		st.shadow_color = Color("03071280")
	bg_panel.add_theme_stylebox_override("panel", st)
	place(parent, bg_panel, rect)
	return bg_panel

static func swatch(parent: Node, rect: Rect2, color: Color) -> ColorRect:
	var node := ColorRect.new()
	node.color = color
	place(parent,node,rect)
	return node

static func label(parent: Node, txt: String, rect: Rect2, font_size: int=21, color: Color=CREAM, align: int=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font",FONT)
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	l.text = txt
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = align
	l.add_theme_constant_override("line_spacing",2)
	l.clip_text = true
	place(parent,l,rect)
	return l

static func paragraph(parent: Node, txt: String, rect: Rect2, font_size: int=21, color: Color=DIM, align: int=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := label(parent,txt,rect,font_size,color,align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing",5)
	return l

static func outline(l: Label, thickness: int=6, color: Color=INK) -> Label:
	l.add_theme_color_override("font_outline_color",color)
	l.add_theme_constant_override("outline_size",thickness)
	return l

static func button(parent: Node, txt: String, rect: Rect2, callback: Callable, style: String="default", font_size: int=21) -> Button:
	var b := HintButton.new()
	b.text = txt
	b.add_theme_font_override("font",FONT)
	b.add_theme_font_size_override("font_size",font_size)
	var fill := CREAM
	var vivid := style in ["primary","mint"]
	match style:
		"primary":
			fill = Color("1f1410")
			b.add_theme_stylebox_override("normal", box(Color("ebb14e"), Color("b87b26"), 8, 1, 3))
			b.add_theme_stylebox_override("hover", box(Color("f7c868"), Color("ffe5a0"), 8, 1, 3))
			b.add_theme_stylebox_override("pressed", box(Color("cf9334"), Color("9e641c"), 8, 1, 1))
		"mint":
			fill = Color("0a1f28")
			b.add_theme_stylebox_override("normal", box(Color("52d6bc"), Color("2b907d"), 8, 1, 3))
			b.add_theme_stylebox_override("hover", box(Color("72ebd2"), Color("b8fff0"), 8, 1, 3))
			b.add_theme_stylebox_override("pressed", box(Color("3bb59c"), Color("227364"), 8, 1, 1))
		"danger":
			b.add_theme_stylebox_override("normal", box(Color("b84440"), Color("7a2422"), 8, 1, 3))
			b.add_theme_stylebox_override("hover", box(Color("d65650"), Color("ff9e96"), 8, 1, 3))
			b.add_theme_stylebox_override("pressed", box(Color("943330"), Color("631d1b"), 8, 1, 1))
		"selected":
			fill = GOLD
			b.add_theme_stylebox_override("normal", box(Color("1e3852f2"), Color("e8b968"), 8, 2))
			b.add_theme_stylebox_override("hover", box(Color("254563f8"), Color("ffd484"), 8, 2))
			b.add_theme_stylebox_override("pressed", box(Color("162b40f0"), Color("c99848"), 8, 2))
		"link":
			fill = DIM
			b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
			b.add_theme_stylebox_override("hover", box(Color("1b3048cc"), Color("6fa8be77"), 8, 1))
			b.add_theme_stylebox_override("pressed", box(Color("132438d8"), Color("53829677"), 8, 1))
		"bare":
			fill = DIM
		_:
			var base_bg := Color("162436d4") if style == "quiet" else Color("192b40e8")
			b.add_theme_stylebox_override("normal", box(base_bg, Color("4b688488"), 8, 1, 2))
			b.add_theme_stylebox_override("hover", box(Color("223a54f2"), Color("e5b96ecc"), 8, 1, 2))
			b.add_theme_stylebox_override("pressed", box(Color("111e2ee8"), Color("b88e4acc"), 8, 1, 1))
	b.add_theme_stylebox_override("disabled", box(Color("111c2aa8"), Color("30435666"), 8, 1))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, Color("fffbdd"), 8, 2))
	b.add_theme_color_override("font_color",fill)
	b.add_theme_color_override("font_hover_color",fill if vivid else GOLD)
	b.add_theme_color_override("font_hover_pressed_color",fill)
	b.add_theme_color_override("font_pressed_color",fill)
	b.add_theme_color_override("font_focus_color",fill)
	b.add_theme_color_override("font_disabled_color",Color("6f8398"))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	if style=="bare":
		for mode in ["normal","hover","pressed","focus","disabled"]:
			b.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
		b.add_theme_color_override("font_color",CREAM)
		b.add_theme_color_override("font_outline_color",Color("0c1122"))
		b.add_theme_constant_override("outline_size",6)
	if callback.is_valid():
		b.pressed.connect(_click.bind(callback))
	place(parent,b,rect,Control.MOUSE_FILTER_STOP)
	return b

static func _click(callback: Callable) -> void:
	Sound.fx("click")
	if callback.is_valid():
		callback.call()

static func icon(parent: Node, id: String, center: Vector2, scale_factor: float=3.0) -> Control:
	var i := PixelIcon.new()
	i.key = id
	i.factor = scale_factor
	i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/art/pixel_crisp.gdshader")
	i.material = mat
	var half := Vector2.ONE * 6 * scale_factor
	place(parent,i,Rect2(center-half,half*2))
	return i

static func meter(parent: Node, rect: Rect2, ratio: float, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = clampf(ratio,0.0,1.0)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background",box(Color("0a1222"),Color("0a1222"),3,0))
	bar.add_theme_stylebox_override("fill",box(color,color,3,0))
	place(parent,bar,rect)
	return bar

static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

static func chip(parent: Node, rect: Rect2, text: String, tint: Color=AMBER, font_size: int=17) -> Panel:
	var badge := panel(parent,rect,INK.lerp(tint,0.13),INK.lerp(tint,0.31),5)
	label(badge,text,Rect2(Vector2.ZERO,rect.size),font_size,tint,CENTER)
	return badge

static func badge(parent: Node, center: Vector2, icon_id: String, width: int=66, factor: float=3.5) -> void:
	var half := Vector2.ONE*width*0.5
	panel(parent,Rect2(center-half,half*2),Color("0e192c"),Color("354865"),7)
	icon(parent,icon_id,center,factor)


static func tip(node: Control, text: String) -> Control:
	node.set_meta(&"hover_text",text)
	node.tooltip_text=text if Game.settings.hints else ""
	if node.mouse_filter==Control.MOUSE_FILTER_IGNORE:
		node.mouse_filter=Control.MOUSE_FILTER_PASS
	return node

## Settings can change while the screen underneath the pause menu is alive.
static func refresh_hints(node: Node) -> void:
	if node is Control and node.has_meta(&"hover_text"):
		node.tooltip_text=node.get_meta(&"hover_text") if Game.settings.hints else ""
	for child in node.get_children():
		refresh_hints(child)
