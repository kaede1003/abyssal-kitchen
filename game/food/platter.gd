extends Control
## Single dish in a printed menu, sharing the page with all other dishes.
const UI = preload("res://game/ui/ui.gd")
const Art = preload("res://game/food/counter.gd")
const Cast = preload("res://game/art/cast.gd")
var id: String
var button: Button
var price: Label
var nameplate: Label
var quantity: Label
var special := false
var locked := false
var sold := false


func setup(parent: Control, dish: String, index: int, portions: int, sealed: bool, choose: Callable) -> void:
	id = dish
	locked = sealed
	sold = not locked and portions == 0
	UI.place(parent, self, Rect2(140 + index * 156, 617, 156, 152))
	button = UI.button(self, "", Rect2(Vector2.ZERO, size), choose, "bare")
	button.disabled = locked or sold
	button.mouse_default_cursor_shape = CURSOR_ARROW if button.disabled else CURSOR_POINTING_HAND
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)
	nameplate = UI.label(self, Game.item_name(id), Rect2(3, 76, 150, 38), 23, Art.PRINT, UI.CENTER)
	if locked or sold:
		nameplate.add_theme_color_override("font_color", Art.BROWN)
		if sold:
			UI.label(self, "缺货", Rect2(3, 113, 150, 32), 18, Art.OXIDE, UI.CENTER)
		return
	UI.icon(self, "coin", Vector2(31, 129), 1.95)
	price = UI.label(self, "", Rect2(46, 110, 49, 36), 20, Art.PRINT)
	var portions_text := "不限" if id == "bread" else "99+" if portions > 99 else "%d 份" % portions
	quantity = UI.label(self, portions_text, Rect2(88, 110, 55, 36), 18, Art.BROWN, UI.RIGHT)


func select(mark: bool, value: int) -> void:
	special = mark
	if not button.disabled:
		price.text = str(value)
		price.add_theme_color_override("font_color", Art.OXIDE if special else Art.PRINT)
		nameplate.add_theme_color_override("font_color", Art.OXIDE if special else Art.PRINT)
	queue_redraw()


func _draw() -> void:
	var hover := button.is_hovered() and not button.disabled
	var y := 40 if not hover else 35
	if special:
		# An uneven red brush stroke singles out the house special.
		for angle in range(-115, 217, 2):
			var a := deg_to_rad(angle)
			var pos := Vector2(cos(a) * 50, sin(a) * 34 + cos(a) * -4)
			var width := 3 if angle < 155 else 2
			Art.tile(self, 78 + pos.x, 39 + pos.y, width, width, Color("bd4330"))
		Art.tile(self, 29, 111, 96, 2, Color("bd4330"))
		Cast.item(self, Vector2(123, 10), "star", 2.25)
	if hover:
		Art.tile(self, 42, 74, 72, 2, Art.COPPER)
	if locked or sold:
		self.draw_rect(Rect2(48, 63, 61, 4), Color("9a633038"))
	else:
		self.draw_rect(Rect2(41, 66, 74, 4), Color("a760313d"))
		self.draw_rect(Rect2(53, 70, 50, 2), Color("a760311c"))
	Cast.item(self, Vector2(78, y), id, 5.85 if not locked else 5.2)
	if locked or sold:
		Art.tile(self, 31, 1, 94, 74, Color(Art.PAPER, 0.53 if locked else 0.36))
	if locked:
		Art.cut(self, Rect2(69, 115, 18, 18), Art.BROWN, 4)
		Art.tile(self, 73, 119, 10, 10, Art.PAPER)
		Art.cut(self, Rect2(66, 124, 24, 17), Art.BROWN, 2)
		Art.tile(self, 76, 128, 4, 8, Art.PAPER)
