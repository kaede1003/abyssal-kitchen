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
		var delta := 1.0 if b.button_pressed else (-3.0 if hot else 0.0)
		var y: float = cy(b.size.y, legend) + delta
		# Sculpted brass-and-enamel instrument bay recess
		var pad := Rect2(3, 3, b.size.x - 6, b.size.y - 6)
		var bay_bg := Color("18344fe8") if hot else Color("0d1d31c8")
		var bay_rim := Color("f2c272ee") if hot else Color("689eb266")
		var st := UI.box(bay_bg, bay_rim, 11, 2 if hot else 1)
		st.anti_aliasing = true
		st.corner_detail = 6
		b.draw_style_box(st, pad)
		# Top glass highlight + warm hover glow halo
		b.draw_rect(Rect2(12, 4.5, b.size.x - 24, 1.5), Color("fff0c888") if hot else Color("9cdcf02e"))
		if hot:
			b.draw_circle(Vector2(cx, y + 2.0), 26.0, Color("ffcf7422"))
			b.draw_circle(Vector2(cx, y + 2.0), 17.0, Color("7ef2e41e"))
		UI.Cast.item(b, Vector2(cx, y + 2.0), symbol, 3.65 if hot else 3.35)
		if not legend.is_empty():
			# Engraved bottom brass nameplate underline
			var plate_y := b.size.y - 29.0
			b.draw_rect(Rect2(8, plate_y, b.size.x - 16, 21.0), Color("08121fc4"))
			b.draw_line(Vector2(14, plate_y), Vector2(b.size.x - 14, plate_y), Color("e8b96d66") if hot else Color("689eb238"), 1.0, true)
			text(b, Vector2(0, b.size.y - 11.0), legend, sz, Gold if hot else White, b.size.x, UI.CENTER)
		if hot:
			b.draw_line(Vector2(cx - 22.0, b.size.y - 3.5), Vector2(cx + 22.0, b.size.y - 3.5), Gold, 2.5, true)
	)


static func cy(height: float, legend: String) -> float:
	return (height if legend.is_empty() else height - 30.0) * 0.5


static func link(host: Control, r: Rect2, symbol: String, legend: String, click: Callable, tip: String, col := White, sz := 22) -> BreezeButton:
	return key(host, r, click, tip, func(b: Button):
		var hot: bool = b.is_hovered() and not b.disabled
		var mid := Vector2(20.0, b.size.y * 0.5 + float(b.button_pressed))
		if hot:
			var st := UI.box(Color("163049c8"), Color("e8b96d88"), 10, 1)
			st.anti_aliasing = true
			st.corner_detail = 6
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
		var y := 4.0 + float(pressed) * 2.0
		var w: float = b.size.x
		var h: float = maxf(52.0, b.size.y - 10.0)
		# Sculpted beveled brass-and-amber starliner launch plaque
		var cut := 14.0
		var pts := PackedVector2Array([
			Vector2(cut, y), Vector2(w - cut, y), Vector2(w, y + cut),
			Vector2(w, y + h - cut), Vector2(w - cut, y + h),
			Vector2(cut, y + h), Vector2(0, y + h - cut), Vector2(0, y + cut)
		])
		var shadow := Transform2D(0.0, Vector2(0.0, 4.0)) * pts
		b.draw_colored_polygon(shadow, Color("3e1a12e8"))
		var base_col := Color("ffe59c") if hot else Color("f6bf60")
		if b.disabled:
			base_col = Color("5f6978")
		b.draw_colored_polygon(pts, base_col)
		# Lower warm copper shading band for tactile metallic depth
		var low := PackedVector2Array([
			Vector2(3, y + h * 0.56), Vector2(w - 3, y + h * 0.56),
			Vector2(w - cut, y + h - 2), Vector2(cut, y + h - 2)
		])
		b.draw_colored_polygon(low, Color("d98c3648") if not b.disabled else Color("2a323e44"))
		# Top specular highlight + inner engraved filigree hairline
		b.draw_line(Vector2(cut + 4.0, y + 3.0), Vector2(w - cut - 4.0, y + 3.0), Color("fffbe0e6"), 2.2, true)
		var border := pts.duplicate()
		border.append(pts[0])
		b.draw_polyline(border, Color("5a2c16c8"), 2.0, true)
		var ins := 5.0
		var inner := PackedVector2Array([
			Vector2(cut + 2, y + ins), Vector2(w - cut - 2, y + ins),
			Vector2(w - ins, y + cut + 2), Vector2(w - ins, y + h - cut - 2),
			Vector2(w - cut - 2, y + h - ins), Vector2(cut + 2, y + h - ins),
			Vector2(ins, y + h - cut - 2), Vector2(ins, y + cut + 2), Vector2(cut + 2, y + ins)
		])
		b.draw_polyline(inner, Color("8a4d2255"), 1.2, true)
		# Brass rivets on left & right chamfers
		for rx in [12.0, w - 12.0]:
			b.draw_circle(Vector2(rx, y + h * 0.5), 2.4, Color("7a411a"))
			b.draw_circle(Vector2(rx - 0.5, y + h * 0.5 - 0.6), 1.0, Color("fff6d4"))
		var icon_x := 46.0 if not symbol.is_empty() else 0.0
		if not symbol.is_empty():
			b.draw_circle(Vector2(icon_x, y + h * 0.5), 20.0, Color("24151e28"))
			UI.Cast.item(b, Vector2(icon_x, y + h * 0.5), symbol, 3.15 if hot else 3.0)
		var tx := 74.0 if not symbol.is_empty() else 16.0
		var tw := w - tx - 22.0
		text(b, Vector2(tx, y + h * 0.5 + 9.0), word, 25, Color("23151d"), tw, UI.CENTER, false)
	)


class ConsolePlate extends Panel:
	var accent := Color("74b8c8")
	var brass := Color("e8b96d")
	var alpha := 0.90
	var corner_trim := true
	static func draw_plate(c: CanvasItem, r: Rect2, a: float, acc: Color, br: Color, trim: bool) -> void:
		if r.size.x < 24.0 or r.size.y < 24.0:
			return
		var st := UI.box(Color(Color("091627"), a), Color(br, 0.78), 15, 2)
		st.anti_aliasing = true
		st.corner_detail = 8
		st.shadow_color = Color("02071299")
		st.shadow_offset = Vector2(0, 6)
		st.shadow_size = 10
		c.draw_style_box(st, r)
		c.draw_rect(Rect2(r.position.x + 16.0, r.position.y + 2.5, r.size.x - 32.0, 2.0), Color("ffe9be55"))
		c.draw_rect(Rect2(r.position.x + 14.0, r.position.y + 5.0, r.size.x - 28.0, 12.0), Color("88d6e80e"))
		c.draw_rect(Rect2(r.position.x + 12.0, r.end.y - 4.0, r.size.x - 24.0, 2.0), Color("02060f99"))
		var inner := r.grow(-6.0)
		if inner.size.x > 8.0 and inner.size.y > 8.0:
			c.draw_rect(inner, Color(acc, 0.24), false, 1.1)
		if not trim or r.size.x < 90.0 or r.size.y < 52.0:
			return
		var arm := minf(20.0, minf(r.size.x, r.size.y) * 0.24)
		var ins := 7.0
		var x0 := r.position.x + ins
		var y0 := r.position.y + ins
		var x1 := r.end.x - ins
		var y1 := r.end.y - ins
		var bcol := Color(br, 0.90)
		c.draw_line(Vector2(x0, y0 + arm), Vector2(x0, y0), bcol, 2.2, true)
		c.draw_line(Vector2(x0, y0), Vector2(x0 + arm, y0), bcol, 2.2, true)
		c.draw_line(Vector2(x1 - arm, y0), Vector2(x1, y0), bcol, 2.2, true)
		c.draw_line(Vector2(x1, y0), Vector2(x1, y0 + arm), bcol, 2.2, true)
		c.draw_line(Vector2(x0, y1 - arm), Vector2(x0, y1), bcol, 2.2, true)
		c.draw_line(Vector2(x0, y1), Vector2(x0 + arm, y1), bcol, 2.2, true)
		c.draw_line(Vector2(x1 - arm, y1), Vector2(x1, y1), bcol, 2.2, true)
		c.draw_line(Vector2(x1, y1), Vector2(x1, y1 - arm), bcol, 2.2, true)
		for pt in [Vector2(x0 + 5.5, y0 + 5.5), Vector2(x1 - 5.5, y0 + 5.5), Vector2(x0 + 5.5, y1 - 5.5), Vector2(x1 - 5.5, y1 - 5.5)]:
			c.draw_circle(pt, 2.3, Color("2e1b10"))
			c.draw_circle(pt, 1.7, bcol)
			c.draw_circle(pt + Vector2(-0.5, -0.5), 0.7, Color("fff7db"))
		if r.size.x >= 320.0:
			var mx := r.position.x + r.size.x * 0.5
			for py in [r.position.y + 1.0, r.end.y - 1.0]:
				var dia := PackedVector2Array([Vector2(mx, py - 4.0), Vector2(mx + 7.0, py), Vector2(mx, py + 4.0), Vector2(mx - 7.0, py)])
				c.draw_colored_polygon(dia, bcol)
				c.draw_circle(Vector2(mx, py), 1.5, Color("fff8dc"))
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
