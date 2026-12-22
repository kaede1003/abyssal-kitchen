extends RefCounted
## Unified Abyssal-Starliner Brass & Enamel stylized UI toolkit.
## All HUD consoles, panels, medallions, and buttons share one cohesive maritime-sci-fi
## craft language: warm brushed brass trim, chamfered dark-sapphire enamel plates,
## machined corner rivets, inner aqua filigree hairlines, and faceted jewel alerts.
const UI = preload("res://game/ui/ui.gd")
const Ins = preload("res://game/ui/instruments.gd")
const Ink := Color("09101e")
const White := Color("fff8e9")
const Gold := Color("ffd488")
const Brass := Color("dfaa5c")
const Copper := Color("b46b3e")
const Aqua := Color("8ae8df")
const Pink := Color("ff8582")
const Fog := Color("c0d4df")


static func label(at: Control, value: String, r: Rect2, fs := 24, col := White, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := UI.label(at, value, r, fs, col, align)
	l.add_theme_color_override("font_shadow_color", Color("090d20ed"))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_color_override("font_outline_color", Color("070b1a77"))
	l.add_theme_constant_override("outline_size", 3)
	return l


static func tint(host: Control, r: Rect2, start: Color, flip: bool = false, horizontal: bool = false) -> TextureRect:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.29, 0.64, 1.0])
	grad.colors = PackedColorArray([start, Color(start, start.a * 0.79), Color(start, start.a * 0.29), Color(start, 0.0)])
	var tex := GradientTexture2D.new()
	tex.width = 64
	tex.height = 64
	tex.gradient = grad
	var axis := Vector2.RIGHT if horizontal else Vector2.DOWN
	tex.fill_from = axis if flip else Vector2.ZERO
	tex.fill_to = Vector2.ZERO if flip else axis
	var node := TextureRect.new()
	node.texture = tex
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	UI.place(host, node, r)
	return node


static func _draw_jewel(c: CanvasItem, center: Vector2, col: Color = Color("ff8278")) -> void:
	# Faceted diamond notification gem with brass bezel (replaces flat round dot)
	var outer := PackedVector2Array([
		center + Vector2(0, -7.0), center + Vector2(6.5, 0),
		center + Vector2(0, 7.0), center + Vector2(-6.5, 0)
	])
	var inner := PackedVector2Array([
		center + Vector2(0, -4.8), center + Vector2(4.4, 0),
		center + Vector2(0, 4.8), center + Vector2(-4.4, 0)
	])
	c.draw_colored_polygon(outer, Color("091524"))
	c.draw_polyline(PackedVector2Array([outer[0], outer[1], outer[2], outer[3], outer[0]]), Color("e8b96de0"), 1.3, true)
	c.draw_colored_polygon(inner, col)
	c.draw_circle(center + Vector2(-1.2, -1.6), 1.4, Color("fff7e8d8"))


class BreezeButton extends Button:
	var enabled := false
	var draw_hot: Callable
	var mark := false
	func _draw() -> void:
		draw_hot.call(self)
		if mark:
			var center := Vector2(size.x - 12.0, 12.0)
			var outer := PackedVector2Array([
				center + Vector2(0, -7.0), center + Vector2(6.5, 0),
				center + Vector2(0, 7.0), center + Vector2(-6.5, 0)
			])
			var inner := PackedVector2Array([
				center + Vector2(0, -4.8), center + Vector2(4.4, 0),
				center + Vector2(0, 4.8), center + Vector2(-4.4, 0)
			])
			draw_colored_polygon(outer, Color("091524"))
			draw_polyline(PackedVector2Array([outer[0], outer[1], outer[2], outer[3], outer[0]]), Color("e8b96de0"), 1.3, true)
			draw_colored_polygon(inner, Color("ff8278"))
			draw_circle(center + Vector2(-1.2, -1.6), 1.4, Color("fff7e8d8"))


static func text(c: CanvasItem, pos: Vector2, words: String, sz: int, col: Color, width: float, align: int = HORIZONTAL_ALIGNMENT_LEFT, outline: bool = true) -> void:
	words = L10n.t(words)
	sz = L10n.fit(UI.FONT, words, width, sz)
	if outline:
		c.draw_string_outline(UI.FONT, pos.round() + Vector2(0, 1), words, align, width, sz, 4, Color("080d1fa8"))
	c.draw_string(UI.FONT, pos.round(), words, align, width, sz, col)


static func key(host: Control, r: Rect2, click: Callable, tip: String, draw_button: Callable) -> BreezeButton:
	var b := BreezeButton.new()
	b.draw_hot = draw_button
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	b.accessibility_name = tip.get_slice("\n", 0)
	for id in ["normal", "hover", "focus", "pressed", "disabled"]:
		b.add_theme_stylebox_override(id, StyleBoxEmpty.new())
	if click.is_valid():
		b.pressed.connect(UI._click.bind(click))
	UI.place(host, b, r, Control.MOUSE_FILTER_STOP)
	if not tip.is_empty():
		UI.tip(b, tip)
	return b


static func tile(host: Control, r: Rect2, symbol: String, legend: String, click: Callable, tip: String, sz := 21) -> BreezeButton:
	return key(host, r, click, tip, func(b: Button):
		var hot: bool = b.is_hovered() and not b.disabled
		var cx: float = b.size.x * 0.5
		var delta := 1.5 if b.button_pressed else (-2.5 if hot else 0.0)
		var y: float = cy(b.size.y, legend) + delta
		var pad := Rect2(2, 2, b.size.x - 4, b.size.y - 4)
		var st := UI.nine_slice(UI.TEX_SLOT_SEL if hot else UI.TEX_SLOT_BRASS, 14.0)
		b.draw_style_box(st, pad)
		if hot:
			b.draw_circle(Vector2(cx, y + 2.0), 26.0, Color("ffcf7426"))
		UI.Cast.item(b, Vector2(cx, y + 1.0), symbol, 3.65 if hot else 3.35)
		if not legend.is_empty():
			var plate_y := b.size.y - 29.0
			b.draw_rect(Rect2(10, plate_y, b.size.x - 20, 20.0), Color("08121fc8"))
			text(b, Vector2(0, b.size.y - 11.5), legend, sz, Gold if hot else White, b.size.x, UI.CENTER)
	)


static func cy(height: float, legend: String) -> float:
	return (height if legend.is_empty() else height - 30.0) * 0.5


static func link(host: Control, r: Rect2, symbol: String, legend: String, click: Callable, tip: String, col := White, sz := 22) -> BreezeButton:
	return key(host, r, click, tip, func(b: Button):
		var hot: bool = b.is_hovered() and not b.disabled
		var mid := Vector2(20.0, b.size.y * 0.5 + float(b.button_pressed))
		if hot:
			var st := UI.nine_slice(UI.TEX_BTN_HOVER, 10.0, Color(1, 1, 1, 0.85))
			b.draw_style_box(st, Rect2(2, 4, b.size.x - 4, b.size.y - 8))
		if not symbol.is_empty():
			UI.Cast.item(b, mid + Vector2(4.0, 0.0), symbol, 2.75 if hot else 2.65)
		var start := 0.0 if symbol.is_empty() else 46.0
		text(b, Vector2(start, mid.y + sz * 0.35), legend, sz, Gold if hot else col, b.size.x - start - 6.0)
	)


static func main(host: Control, r: Rect2, symbol: String, word: String, click: Callable, tip: String) -> BreezeButton:
	return key(host, r, click, tip, func(b: Button):
		var pressed: bool = b.button_pressed
		var hot: bool = b.is_hovered() and not b.disabled
		var tex := UI.TEX_BTN_GOLD_PRESSED if pressed else (UI.TEX_BTN_GOLD_HOVER if hot else UI.TEX_BTN_GOLD_IDLE)
		var mod := Color(0.55, 0.58, 0.65, 0.72) if b.disabled else Color.WHITE
		b.draw_style_box(UI.nine_slice(tex, 14.0, mod), Rect2(Vector2.ZERO, b.size))
		var h: float = b.size.y
		var w: float = b.size.x
		var y_off := 2.0 if pressed else 0.0
		if not symbol.is_empty():
			UI.Cast.item(b, Vector2(44.0, h * 0.5 + y_off), symbol, 3.15 if hot else 3.0)
		var tx := 72.0 if not symbol.is_empty() else 14.0
		var tw := w - tx - 18.0
		text(b, Vector2(tx, h * 0.5 + 8.5 + y_off), word, 25, Color("241418"), tw, UI.CENTER, false)
	)


class ConsolePlate extends Panel:
	var accent := Color("74b8c8")
	var brass := Color("e8b96d")
	var alpha := 0.90
	var corner_trim := true
	static func draw_plate(c: CanvasItem, r: Rect2, a: float, _acc: Color, _br: Color, trim: bool) -> void:
		if r.size.x < 24.0 or r.size.y < 24.0:
			return
		var use_ornate := trim and r.size.x >= 320.0 and r.size.y >= 72.0
		var tex := UI.TEX_FRAME_ORNATE if use_ornate else UI.TEX_FRAME_BRASS
		var m := 22.0 if use_ornate else minf(20.0, minf(r.size.x, r.size.y) * 0.34)
		c.draw_style_box(UI.nine_slice(tex, m, Color(1.0, 1.0, 1.0, clampf(a, 0.70, 1.0))), r)
	func _draw() -> void:
		ConsolePlate.draw_plate(self, Rect2(Vector2.ZERO, size), alpha, accent, brass, corner_trim)


static func console_frame(c: CanvasItem, r: Rect2, alpha: float = 0.95, accent := Color("6eb2c2"), brass := Color("e8b96d")) -> void:
	ConsolePlate.draw_plate(c, r, alpha, accent, brass, true)


static func pill(c: CanvasItem, r: Rect2, caption: String, tint_col: Color = Aqua, fs: int = 16) -> void:
	var st := UI.box(Color(tint_col, 0.16), Color(tint_col, 0.76), 9, 1)
	st.anti_aliasing = true
	st.corner_detail = 6
	c.draw_style_box(st, r)
	text(c, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + fs * 0.34), caption, fs, tint_col, r.size.x, UI.CENTER, false)


static func backplate(parent: Control, r: Rect2, alpha: float = 0.88, trim: bool = true) -> Panel:
	var panel := ConsolePlate.new()
	panel.alpha = alpha
	panel.corner_trim = trim
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	UI.place(parent, panel, r)
	return panel
