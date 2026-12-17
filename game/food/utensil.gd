extends Control
## Small controls drawn at the same cadence as the ship's instruments.
const UI = preload("res://game/ui/ui.gd")
const Art = preload("res://game/food/counter.gd")
const GOLD := Color("ffc35c")
const MINT := Color("75e7c1")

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
	match kind:
		"open", "serve", "close":
			caption = UI.outline(UI.label(self, title, Rect2(101, 7, 130, 73), 31, Art.MILK, UI.CENTER), 4, Color("7d2d25"))
			var icon_id: String = {"open":"bell", "serve":"dinner", "close":"sun"}[id]
			figure = UI.icon(self, icon_id, Vector2(75, 43), 4.4)
		"policy":
			caption = UI.outline(UI.label(self, title, Rect2(87, 2, 136, 49), 22, Art.MILK, UI.CENTER), 4, Art.BLACK)
		"tea", "speed":
			caption = UI.outline(UI.label(self, title, Rect2(53, 0, 57, 55), 22, Art.MILK, UI.CENTER), 4, Art.BLACK)
		"help":
			figure = UI.icon(self, "journal", Vector2(24, 24), 3.0)
	return self


func update(title: String, inactive: bool, lit: bool = false) -> void:
	var changed := button.disabled != inactive or on != lit
	button.disabled = inactive
	button.mouse_default_cursor_shape = CURSOR_ARROW if inactive else CURSOR_POINTING_HAND
	on = lit
	if caption:
		caption.text = title
		caption.modulate = Color("ceb5a2") if inactive else Color.WHITE
	if figure:
		figure.modulate = Color("907f73") if inactive else Color.WHITE
	if changed:
		queue_redraw()


func _p(x: int, y: int, w: int, h: int, color: Color) -> void:
	Art.tile(self, x, y, w, h, color)


func _draw() -> void:
	var hover := button.is_hovered() and not button.disabled
	var down := button.button_pressed
	var bright := Color("fff8ca") if hover else GOLD
	match kind:
		"open", "serve", "close":
			var offset := 5 if down else 0
			var surface := Color("ac342b") if down else Color("e15131") if hover else Color("c23c29")
			var edge := Color("ff9250") if hover else Color("e67036")
			if button.disabled:
				surface = Color("70403b")
				edge = Color("975345")
			Art.cut(self, Rect2(0, 6, size.x, 92), Art.BLACK, 12)
			Art.cut(self, Rect2(3, 5, size.x - 6, 86), Color("6d2629"), 10)
			Art.cut(self, Rect2(2, offset, size.x - 4, 86), Art.BLACK, 12)
			Art.cut(self, Rect2(5, offset + 3, size.x - 10, 80), Art.COPPER, 10)
			Art.cut(self, Rect2(7, offset + 5, size.x - 14, 75), edge, 8)
			Art.cut(self, Rect2(12, offset + 10, size.x - 24, 65), surface, 6)
			_p(15, offset + 4, int(size.x) - 30, 3, bright if not button.disabled else Art.FADED)
			_p(28, offset + 4, 36, 3, Art.MILK if not button.disabled else Art.FADED)
			_p(18, offset + 75, int(size.x) - 34, 4, Color("82252a"))
			for x in [23, int(size.x) - 23]:
				Art.screw(self, x, offset + 43)
			figure.position.y = 43 + offset - figure.size.y / 2 + (-3 if hover else 0)
			caption.position.y = offset + 6
		"policy":
			var ink := MINT if on else bright
			Art.cut(self, Rect2(19, 12, 64, 30), Art.BLACK, 6)
			Art.cut(self, Rect2(23, 16, 56, 22), Color("743530"), 4)
			Art.cut(self, Rect2(25, 18, 52, 16), Color("351d24"), 4)
			var px := 52 if on else 24
			Art.cut(self, Rect2(px, 11, 26, 30), Color("864432"), 4)
			Art.cut(self, Rect2(px, 11, 26, 25), ink, 4)
			for k in range(3):
				_p(px + 7 + k * 5, 17, 2, 12, Color("783c2d80"))
			caption.self_modulate = bright if hover else Color.WHITE
		"tea":
			var shade := Color("976756") if button.disabled else MINT
			var y := 1 if not hover else -2
			Art.cut(self, Rect2(41, y + 19, 15, 16), Art.BLACK, 4)
			Art.cut(self, Rect2(41, y + 21, 12, 11), shade, 4)
			_p(45, y + 24, 5, 5, Art.BLACK)
			Art.cut(self, Rect2(10, y + 14, 37, 29), Art.BLACK, 6)
			Art.cut(self, Rect2(13, y + 16, 31, 23), shade, 4)
			_p(17, y + 18, 23, 5, Color("9d4c2a"))
			_p(17, y + 18, 15, 2, bright)
			_p(17, y + 25, 4, 8, Art.MILK)
			_p(8, y + 42, 40, 4, Art.BLACK)
			_p(10, y + 41, 36, 2, Art.MILK)
			if not button.disabled:
				for x in [23, 32]:
					_p(x, y + 9, 3, 4, Art.MILK)
					_p(x + 2, y + 4, 3, 5, Art.MILK)
			caption.self_modulate = bright if hover else Color.WHITE
		"speed":
			for px in [12, 30]:
				for k in range(7):
					var span := 14 - k * 2
					_p(px + k * 2, 26 - span, 6, 2 * span + 6, Art.BLACK)
					_p(px + k * 2, 28 - span, 3, 2 * span, MINT if on else bright)
			caption.self_modulate = bright if hover else Color.WHITE
		"help":
			figure.modulate = Color.WHITE if hover else Color("ffe6b3")
			figure.position.y = 3 if hover else 6
		"pause":
			for x in [12, 27]:
				_p(x - 3, 9, 15, 33, Art.BLACK)
				_p(x, 12, 9, 25, GOLD if hover else Art.MILK)
				_p(x, 36, 9, 2, Art.COPPER)
