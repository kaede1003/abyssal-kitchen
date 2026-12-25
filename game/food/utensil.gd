extends Control
## Unified parchment-and-brass controls for the Night Diner top bar and dock consoles.
const UI = preload("res://game/ui/ui.gd")
const Art = preload("res://game/food/counter.gd")

var kind: String
var button: Button
var caption: Label
var figure: Control
var on := false


func make(parent: Control, id: String, title: String, area: Rect2, callback: Callable, description: String = "") -> Control:
	kind = id
	UI.place(parent, self, area)
	button = UI.button(self, "", Rect2(Vector2.ZERO, size), callback, "bare")
	if not description.is_empty():
		UI.tip(button, description)
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)
	button.button_down.connect(queue_redraw)
	button.button_up.connect(queue_redraw)
	button.accessibility_name = title if not title.is_empty() else description.get_slice(" ", 0)
	match kind:
		"open", "serve", "close":
			var symbol: String = {"open": "bell", "serve": "dinner", "close": "sun"}[id]
			figure = UI.icon(self, symbol, Vector2(54, area.size.y * 0.5), 3.1)
			caption = UI.label(self, title, Rect2(78, 0, area.size.x - 94, area.size.y), 22, Color("241307"), UI.CENTER)
		"policy":
			caption = UI.label(self, title, Rect2(68, 0, area.size.x - 80, area.size.y), 16, Color("2b1b0e"), UI.CENTER)
		"tea", "speed":
			caption = UI.label(self, title, Rect2(40, 0, area.size.x - 46, area.size.y), 15, Color("2b1b0e"), UI.CENTER)
		"help", "pause":
			pass
	return self


func update(title: String, inactive: bool, lit: bool = false) -> void:
	var changed := button.disabled != inactive or on != lit
	button.disabled = inactive
	button.mouse_default_cursor_shape = CURSOR_ARROW if inactive else CURSOR_POINTING_HAND
	on = lit
	if caption:
		caption.text = title
		caption.modulate = Color(1, 1, 1, 0.55) if inactive else Color.WHITE
	if figure:
		figure.modulate = Color(0.75, 0.72, 0.68, 0.6) if inactive else Color.WHITE
	if changed:
		queue_redraw()


func _draw_book_icon(col: Color) -> void:
	var c := size * 0.5
	draw_rect(Rect2(c.x - 9.0, c.y - 7.0, 8.0, 14.0), Color(col, 0.16))
	draw_rect(Rect2(c.x + 1.0, c.y - 7.0, 8.0, 14.0), Color(col, 0.16))
	draw_rect(Rect2(c.x - 9.0, c.y - 7.0, 8.0, 14.0), col, false, 1.7)
	draw_rect(Rect2(c.x + 1.0, c.y - 7.0, 8.0, 14.0), col, false, 1.7)
	draw_line(Vector2(c.x - 6.5, c.y - 3.0), Vector2(c.x - 3.0, c.y - 3.0), col, 1.2)
	draw_line(Vector2(c.x - 6.5, c.y + 1.0), Vector2(c.x - 3.0, c.y + 1.0), col, 1.2)
	draw_line(Vector2(c.x + 3.0, c.y - 3.0), Vector2(c.x + 6.5, c.y - 3.0), col, 1.2)
	draw_line(Vector2(c.x + 3.0, c.y + 1.0), Vector2(c.x + 6.5, c.y + 1.0), col, 1.2)


func _draw_gear_icon(col: Color, hole_bg: Color) -> void:
	var c := size * 0.5
	var r_out := 9.6
	var r_in := 7.0
	for i in 8:
		var a := float(i) * TAU / 8.0
		draw_line(c + Vector2(cos(a), sin(a)) * (r_in - 0.5), c + Vector2(cos(a), sin(a)) * r_out, col, 2.8, true)
	draw_arc(c, r_in, 0.0, TAU, 24, col, 2.4, true)
	draw_circle(c, 3.0, hole_bg)
	draw_arc(c, 3.0, 0.0, TAU, 16, col, 1.3, true)


func _draw() -> void:
	var hover := button.is_hovered() and not button.disabled
	var pressed := button.button_pressed and not button.disabled
	var bright := Color("9a520d") if hover else Color("2b1b0e")
	var r := Rect2(Vector2.ZERO, size)
	match kind:
		"open", "serve", "close":
			var inactive := button.disabled
			var bg := Color("d9cbb1") if inactive else (Color("cf9234") if pressed else (Color("f7c76d") if hover else Color("e8ae4f")))
			var rim := Color("9a8668") if inactive else (Color("5c350c") if hover else Color("7d4d15"))
			var st := UI.box(bg, rim, 10, 2, 1 if pressed else 3)
			st.anti_aliasing = true
			draw_style_box(st, r)
			if not inactive and not pressed:
				draw_line(Vector2(10, 2.5), Vector2(size.x - 10, 2.5), Color("fff7dca8"), 1.2)
			var y_off := 1.5 if pressed else 0.0
			if figure:
				figure.position.y = size.y * 0.5 + y_off - figure.size.y * 0.5
			if caption:
				caption.position.y = y_off
				caption.add_theme_color_override("font_color", Color("7a654b") if inactive else Color("241307"))
		"policy":
			var bg := Color("efe0ba") if hover else Color("f8efd9")
			var rim := Color("9a520d") if hover else Color("8a6642b8")
			var st := UI.box(bg, rim, 8, 2 if hover else 1, 1 if pressed else 2)
			st.anti_aliasing = true
			draw_style_box(st, r)
			var tone := Art.LEAF if on else Color("8f7356")
			var track_y := roundf((size.y - 22.0) * 0.5)
			Art.rounded(self, Rect2(12, track_y, 44, 22), Color(tone, 0.28), 11)
			Art.rounded(self, Rect2(36 if on else 14, track_y + 2, 18, 18), tone, 9)
			if caption:
				caption.add_theme_color_override("font_color", bright)
		"help", "pause":
			var bg := Color("d8be92") if pressed else (Color("faf0d6") if hover else Color("e9d7b3"))
			var rim := Color("b06b1cf0") if hover else Color("8a6642c8")
			var st := UI.box(bg, rim, 8, 2 if hover else 1, 1 if pressed else 2)
			st.anti_aliasing = true
			draw_style_box(st, r)
			if not pressed:
				draw_line(Vector2(6, 2), Vector2(size.x - 6, 2), Color("fffaf07a"), 1.0)
			var col := Color("9a520d") if hover else Color("3b2514")
			if kind == "help":
				_draw_book_icon(col)
			else:
				_draw_gear_icon(col, bg)
		"tea", "speed":
			var bg := Color("d8be92") if pressed else (Color("fbf1dc") if hover else Color("f1e2c2"))
			var rim := Color("9a520d") if hover else Color("8a6642b8")
			var st := UI.box(bg, rim, 8, 2 if hover else 1, 1 if pressed else 2)
			st.anti_aliasing = true
			draw_style_box(st, r)
			if caption:
				caption.add_theme_color_override("font_color", Art.LEAF if on else bright)
