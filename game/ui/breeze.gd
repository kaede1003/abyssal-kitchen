extends RefCounted
## Unified Hand-Drawn Aged Parchment Field-Journal UI Toolkit.
## Warm aged vellum sheets, sepia double-ink borders, botanical corner filigree,
## honey-ochre primary controls, and WCAG AAA deep espresso ink typography.
const UI = preload("res://game/ui/ui.gd")
const Ins = preload("res://game/ui/instruments.gd")
const Ink := Color("2b1b0e")
const White := Color("2b1b0e")
const Gold := Color("9a520d")
const Brass := Color("7d562d")
const Copper := Color("9b4f26")
const Aqua := Color("16695e")
const Pink := Color("b42c22")
const Fog := Color("61482f")
const Ivory := Color("fff6e2")


static func label(at: Control, value: String, r: Rect2, fs := 24, col := White, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := UI.label(at, value, r, fs, col, align)
	if col.get_luminance() >= 0.45:
		l.add_theme_color_override("font_shadow_color", Color("160d05cc"))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_color_override("font_outline_color", Color("1d1208b8"))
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


static func _draw_jewel(c: CanvasItem, center: Vector2, col: Color = Color("c83a2b")) -> void:
	# Wax-seal & brass-bezel notification diamond
	var outer := PackedVector2Array([
		center + Vector2(0, -7.0), center + Vector2(6.5, 0),
		center + Vector2(0, 7.0), center + Vector2(-6.5, 0)
	])
	var inner := PackedVector2Array([
		center + Vector2(0, -4.8), center + Vector2(4.4, 0),
		center + Vector2(0, 4.8), center + Vector2(-4.4, 0)
	])
	c.draw_colored_polygon(outer, Color("4a2a12"))
	c.draw_polyline(PackedVector2Array([outer[0], outer[1], outer[2], outer[3], outer[0]]), Color("d8a452e8"), 1.3, true)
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
			draw_colored_polygon(outer, Color("4a2a12"))
			draw_polyline(PackedVector2Array([outer[0], outer[1], outer[2], outer[3], outer[0]]), Color("d8a452e8"), 1.3, true)
			draw_colored_polygon(inner, Color("c83a2b"))
			draw_circle(center + Vector2(-1.2, -1.6), 1.4, Color("fff7e8d8"))


static func text(c: CanvasItem, pos: Vector2, words: String, sz: int, col: Color, width: float, align: int = HORIZONTAL_ALIGNMENT_LEFT, outline: bool = true) -> void:
	words = L10n.t(words)
	sz = L10n.fit(UI.FONT, words, width, sz)
	if outline and col.get_luminance() >= 0.45:
		c.draw_string_outline(UI.FONT, pos.round() + Vector2(0, 1), words, align, width, sz, 4, Color("1d1208b8"))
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
		var delta := 1.5 if b.button_pressed else (-2.0 if hot else 0.0)
		var y: float = cy(b.size.y, legend) + delta
		var pad := Rect2(2, 2, b.size.x - 4, b.size.y - 4)
		var bg := Color("efe0ba") if hot else Color("f7edd6")
		var rim := Color("9a520d") if hot else Color("7d583088")
		var st := UI.box(bg, rim, 9, 2 if hot else 1)
		b.draw_style_box(st, pad)
		if hot:
			b.draw_circle(Vector2(cx, y + 1.0), 25.0, Color("d8932a28"))
			b.draw_rect(Rect2(16, b.size.y - 5.5, b.size.x - 32.0, 2.5), Color("b06012"))
		UI.Cast.item(b, Vector2(cx, y + 1.0), symbol, 3.65 if hot else 3.35)
		if not legend.is_empty():
			text(b, Vector2(0, b.size.y - 12.0), legend, sz, Gold if hot else White, b.size.x, UI.CENTER)
	)


static func cy(height: float, legend: String) -> float:
	return (height if legend.is_empty() else height - 30.0) * 0.5


static func link(host: Control, r: Rect2, symbol: String, legend: String, click: Callable, tip: String, col := White, sz := 22) -> BreezeButton:
	return key(host, r, click, tip, func(b: Button):
		var hot: bool = b.is_hovered() and not b.disabled
		var mid := Vector2(20.0, b.size.y * 0.5 + float(b.button_pressed))
		if hot:
			var st := UI.box(Color("efe0bae0"), Color("9a520d99"), 8, 1)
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
		var bg := Color("d8cab0d8") if b.disabled else (Color("c98d30") if pressed else (Color("f0b958") if hot else Color("e3a545")))
		var rim := Color("9c856688") if b.disabled else (Color("5c350c") if hot else Color("7d4d15"))
		var st := UI.box(bg, rim, 10, 2, 1 if pressed else 3)
		b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
		if not b.disabled and not pressed:
			b.draw_line(Vector2(12, 3), Vector2(b.size.x - 12, 3), Color("fff6d999"), 1.2)
		var h: float = b.size.y
		var w: float = b.size.x
		var y_off := 2.0 if pressed else 0.0
		if not symbol.is_empty():
			UI.Cast.item(b, Vector2(44.0, h * 0.5 + y_off), symbol, 3.15 if hot else 3.0)
		var tx := 72.0 if not symbol.is_empty() else 14.0
		var tw := w - tx - 18.0
		text(b, Vector2(tx, h * 0.5 + 8.5 + y_off), word, 25, Color("7d684f") if b.disabled else Color("241307"), tw, UI.CENTER, false)
	)


class ConsolePlate extends Panel:
	var accent := Color("16695e")
	var brass := Color("7d562d")
	var alpha := 0.96
	var corner_trim := true
	static func draw_plate(c: CanvasItem, r: Rect2, a: float = 0.94, _acc: Color = Color("16695e"), _br: Color = Color("7d562d"), _trim: bool = true) -> void:
		if r.size.x < 16.0 or r.size.y < 16.0:
			return
		var op := clampf(a, 0.88, 1.0)
		# Soft warm sepia drop shadow beneath parchment sheet
		var sh := UI.box(Color(0.14, 0.08, 0.03, 0.22 * op), Color.TRANSPARENT, 12, 0)
		sh.shadow_size = 10
		sh.shadow_color = Color(0.10, 0.055, 0.02, 0.42 * op)
		sh.shadow_offset = Vector2(0, 3)
		c.draw_style_box(sh, r.grow(-3.0))
		if r.size.x >= 340.0 and r.size.y >= 280.0:
			var st := UI.nine_slice(UI.TEX_PARCHMENT_PANEL, 108.0, Color(1.0, 1.0, 1.0, op))
			c.draw_style_box(st, r)
			# Soft vellum wash over interior so corner botanical vines read as gentle watermarks behind text
			c.draw_style_box(UI.box(Color("f4e7ca", 0.72 * op), Color.TRANSPARENT, 8, 0), r.grow(-22.0))
		elif r.size.x >= 48.0 and r.size.y >= 30.0:
			var st := UI.nine_slice(UI.TEX_PARCHMENT_CARD, 14.0, Color(1.0, 1.0, 1.0, op))
			c.draw_style_box(st, r)
		else:
			var st := UI.box(Color("f3e5c7", op), Color("6e4e2d", op), 8, 2)
			c.draw_style_box(st, r)
	func _draw() -> void:
		ConsolePlate.draw_plate(self, Rect2(Vector2.ZERO, size), alpha, accent, brass, corner_trim)


static func console_frame(c: CanvasItem, r: Rect2, alpha: float = 0.96, accent := Color("16695e"), brass := Color("7d562d")) -> void:
	ConsolePlate.draw_plate(c, r, alpha, accent, brass, true)


static func pill(c: CanvasItem, r: Rect2, caption: String, tint_col: Color = Aqua, fs: int = 16) -> void:
	var ink_col := tint_col if tint_col.get_luminance() < 0.45 else tint_col.darkened(0.42)
	var st := UI.box(Color("f8efd9").lerp(ink_col, 0.12), Color(ink_col, 0.68), 8, 1)
	c.draw_style_box(st, r)
	text(c, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + fs * 0.34), caption, fs, ink_col, r.size.x, UI.CENTER, false)


static func backplate(parent: Control, r: Rect2, alpha: float = 0.96, trim: bool = true) -> Panel:
	var panel := ConsolePlate.new()
	panel.alpha = alpha
	panel.corner_trim = trim
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	UI.place(parent, panel, r)
	return panel
