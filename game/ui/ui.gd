extends RefCounted
## Helpers shared by the voyage screens. All controls use the same logical
## 1440 × 810 frame and never depend on the desktop's system fonts.
const Cast = preload("res://game/art/cast.gd")
const FONT = preload("res://game/assets/fonts/NotoSC-Bold.otf")
const INK := Color("2b1b0e")
const DEEP := Color("1f140b")
const PANEL := Color("f2e4c6")
const VELLUM := Color("f8efd9")
const BORDER := Color("6e4e2d")
const CREAM := Color("2b1b0e")
const DIM := Color("61482f")
const AMBER := Color("9a520d")
const MINT := Color("16695e")
const RED := Color("b42c22")
const BLUE := Color("255a7e")
const GOLD := Color("9a520d")
const SKY := Color("2d5f78")
const IVORY := Color("fff6e2")
const BRIGHT_GOLD := Color("ffda80")
const RECT := Rect2(0,0,1440,810)
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT

const Hover=preload("res://game/ui/hover.gd")
const TEX_PARCHMENT_PANEL: Texture2D = preload("res://game/art/v23/ui/parchment_panel.png")
const TEX_PARCHMENT_CARD: Texture2D = preload("res://game/art/v23/ui/parchment_card.png")
const TEX_PARCHMENT_TILE: Texture2D = preload("res://game/art/v23/ui/parchment_paper_tile.png")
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

static func parchment_box(r: Rect2=Rect2(0,0,300,200), modulate: Color=Color.WHITE) -> StyleBox:
	if r.size.x >= 340.0 and r.size.y >= 280.0:
		return nine_slice(TEX_PARCHMENT_PANEL, 108.0, modulate)
	if r.size.x >= 56.0 and r.size.y >= 36.0:
		return nine_slice(TEX_PARCHMENT_CARD, 14.0, modulate)
	return box(Color("f3e5c7", modulate.a), Color("6e4e2d", modulate.a), 10, 2)

static func parchment_card_box(modulate: Color=Color.WHITE) -> StyleBoxTexture:
	return nine_slice(TEX_PARCHMENT_CARD, 14.0, modulate)

class ParchmentFrame extends Panel:
	static func _slice(tex: Texture2D, m: float) -> StyleBoxTexture:
		var st := StyleBoxTexture.new()
		st.texture = tex
		st.texture_margin_left = m
		st.texture_margin_right = m
		st.texture_margin_top = m
		st.texture_margin_bottom = m
		st.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		st.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		st.set_content_margin_all(0)
		return st
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 16.0 or r.size.y < 16.0:
			return
		var sh := StyleBoxFlat.new()
		sh.bg_color = Color(0.14, 0.08, 0.03, 0.22)
		sh.set_corner_radius_all(12)
		sh.shadow_size = 10
		sh.shadow_color = Color(0.10, 0.055, 0.02, 0.42)
		sh.shadow_offset = Vector2(0, 3)
		draw_style_box(sh, r.grow(-3.0))
		if r.size.x >= 340.0 and r.size.y >= 280.0:
			draw_style_box(_slice(TEX_PARCHMENT_PANEL, 108.0), r)
			var wash := StyleBoxFlat.new()
			wash.bg_color = Color("f4e7ca", 0.72)
			wash.set_corner_radius_all(8)
			draw_style_box(wash, r.grow(-22.0))
		elif r.size.x >= 56.0 and r.size.y >= 36.0:
			draw_style_box(_slice(TEX_PARCHMENT_CARD, 14.0), r)
		else:
			var fb := StyleBoxFlat.new()
			fb.bg_color = Color("f3e5c7")
			fb.border_color = Color("6e4e2d")
			fb.set_border_width_all(2)
			fb.set_corner_radius_all(10)
			draw_style_box(fb, r)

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
	var surface := box(Color("faf1dcfa"), Color("6e4e2d"), 8, 2)
	surface.shadow_size = 6
	surface.shadow_color = Color("1a100755")
	surface.shadow_offset = Vector2(0, 2)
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
	st.shadow_color = Color(0.14,0.08,0.03,0.34)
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

static func panel(parent: Node, rect: Rect2, bg: Color=PANEL, border: Color=BORDER, radius: int=10) -> Panel:
	if bg == PANEL and border == BORDER and rect.size.x >= 56.0 and rect.size.y >= 36.0:
		var frame := ParchmentFrame.new()
		frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		place(parent, frame, rect)
		return frame
	var bg_panel := Panel.new()
	var st := box(bg, border, radius, 2 if (border == BORDER and border.a > 0.05) else (1 if border.a > 0.05 else 0))
	if rect.size.x >= 180.0 and rect.size.y >= 80.0:
		st.shadow_size = 8
		st.shadow_color = Color("1a100750")
		st.shadow_offset = Vector2(0, 3)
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

static func outline(l: Label, thickness: int=6, color: Color=Color("1d1208")) -> Label:
	l.add_theme_color_override("font_outline_color",color)
	l.add_theme_constant_override("outline_size",thickness)
	return l

static func button(parent: Node, txt: String, rect: Rect2, callback: Callable, style: String="default", font_size: int=21) -> Button:
	var b := HintButton.new()
	b.text = txt
	b.add_theme_font_override("font",FONT)
	b.add_theme_font_size_override("font_size",font_size)
	var fill := CREAM
	var vivid := style in ["primary","mint","danger"]
	match style:
		"primary":
			fill = Color("241307")
			b.add_theme_stylebox_override("normal", box(Color("e3a545"), Color("7d4d15"), 8, 2, 3))
			b.add_theme_stylebox_override("hover", box(Color("f0b958"), Color("5c350c"), 8, 2, 3))
			b.add_theme_stylebox_override("pressed", box(Color("c98d30"), Color("6e4210"), 8, 2, 1))
		"mint":
			fill = Color("fff8e8")
			b.add_theme_stylebox_override("normal", box(Color("1f7a6d"), Color("124740"), 8, 2, 3))
			b.add_theme_stylebox_override("hover", box(Color("289484"), Color("0f3b35"), 8, 2, 3))
			b.add_theme_stylebox_override("pressed", box(Color("175e54"), Color("0e3832"), 8, 2, 1))
		"danger":
			fill = Color("fff6e6")
			b.add_theme_stylebox_override("normal", box(Color("b63a2e"), Color("6b1e17"), 8, 2, 3))
			b.add_theme_stylebox_override("hover", box(Color("cc473a"), Color("571610"), 8, 2, 3))
			b.add_theme_stylebox_override("pressed", box(Color("912b21"), Color("52150f"), 8, 2, 1))
		"selected":
			fill = Color("241307")
			b.add_theme_stylebox_override("normal", box(Color("ecd39e"), Color("9a520d"), 8, 2, 2))
			b.add_theme_stylebox_override("hover", box(Color("f4dfb0"), Color("7d4109"), 8, 2, 2))
			b.add_theme_stylebox_override("pressed", box(Color("dec286"), Color("6e3908"), 8, 2, 1))
		"link":
			fill = DIM
			b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
			b.add_theme_stylebox_override("hover", box(Color("e9d8b4cc"), Color("8f683d88"), 8, 1))
			b.add_theme_stylebox_override("pressed", box(Color("dec99ed8"), Color("7d562d99"), 8, 1))
		"bare":
			fill = IVORY
		_:
			var base_bg := VELLUM if style == "quiet" else Color("f1e1be")
			b.add_theme_stylebox_override("normal", box(base_bg, Color("7d5830"), 8, 1, 2))
			b.add_theme_stylebox_override("hover", box(Color("ebd5a7"), Color("9a520d"), 8, 2, 2))
			b.add_theme_stylebox_override("pressed", box(Color("dec28c"), Color("6e4e2d"), 8, 1, 1))
	b.add_theme_stylebox_override("disabled", box(Color("dfd2b5b8"), Color("9c856680"), 8, 1))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, Color("9a520d"), 8, 2))
	b.add_theme_color_override("font_color",fill)
	b.add_theme_color_override("font_hover_color",fill if vivid else Color("7d3f07"))
	b.add_theme_color_override("font_hover_pressed_color",fill)
	b.add_theme_color_override("font_pressed_color",fill)
	b.add_theme_color_override("font_focus_color",fill)
	b.add_theme_color_override("font_disabled_color",Color("8c765a"))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	if style=="bare":
		for mode in ["normal","hover","pressed","focus","disabled"]:
			b.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
		b.add_theme_color_override("font_color",IVORY)
		b.add_theme_color_override("font_hover_color",BRIGHT_GOLD)
		b.add_theme_color_override("font_outline_color",Color("1b1008"))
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
	bar.add_theme_stylebox_override("background",box(Color("d8c5a0"),Color("7d583088"),3,1))
	bar.add_theme_stylebox_override("fill",box(color,color,3,0))
	place(parent,bar,rect)
	return bar

static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

static func chip(parent: Node, rect: Rect2, text: String, tint: Color=AMBER, font_size: int=17) -> Panel:
	var ink_col := tint if tint.get_luminance() < 0.45 else tint.darkened(0.42)
	var badge := panel(parent,rect,VELLUM.lerp(ink_col,0.12),ink_col.lerp(BORDER,0.45),6)
	label(badge,text,Rect2(Vector2.ZERO,rect.size),font_size,ink_col,CENTER)
	return badge

static func badge(parent: Node, center: Vector2, icon_id: String, width: int=66, factor: float=3.5) -> void:
	var half := Vector2.ONE*width*0.5
	panel(parent,Rect2(center-half,half*2),Color("f7ecd4"),Color("7d5830"),7)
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
