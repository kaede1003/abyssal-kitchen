extends Control
## Unified parchment-and-brass dish card for the Night Diner prep dock (171x132px).
const UI = preload("res://game/ui/ui.gd")
const Art = preload("res://game/food/counter.gd")

var id: String
var button: Button
var price: Label
var nameplate: Label
var quantity: Label
var figure: Control
var special := false
var locked := false
var sold := false
var ingredient := ""
var regular_count := ""
var supper := false
var supper_fresh := false
var companion := false


func setup(parent: Control, dish: String, index: int, portions: int, sealed: bool, choose: Callable) -> void:
	id = dish
	locked = sealed
	sold = not locked and portions == 0
	var rect := Art.prep_card_rect(index, 6)
	UI.place(parent, self, rect)
	button = UI.button(self, "", Rect2(Vector2.ZERO, size), choose, "bare")
	button.disabled = locked or sold
	button.mouse_default_cursor_shape = CURSOR_ARROW if button.disabled else CURSOR_POINTING_HAND
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)

	figure = UI.icon(self, dish, Vector2(rect.size.x * 0.5, 39), 4.6)
	nameplate = UI.label(self, Game.item_name(id), Rect2(6, 70, rect.size.x - 12, 26), 16, Art.PRINT, UI.CENTER)
	if button.disabled:
		figure.modulate = Color(0.74, 0.70, 0.66, 0.68)
		nameplate.add_theme_color_override("font_color", Art.BROWN)
		if sold:
			UI.label(self, "缺货", Rect2(6, 98, rect.size.x - 12, 24), 14, Art.OXIDE, UI.CENTER)
		return
	UI.icon(self, "coin", Vector2(22, 110), 1.65)
	price = UI.label(self, "", Rect2(35, 97, 56, 26), 15, Art.PRINT)
	regular_count = "不限" if id == "bread" else ("99+" if portions > 99 else "%d份" % portions)
	quantity = UI.label(self, regular_count, Rect2(88, 97, rect.size.x - 98, 26), 14, Art.BROWN, UI.RIGHT)


func select(mark: bool, value: int, premium: Dictionary = {}, portions := 0, letter := false, fresh_letter := false, paired := false) -> void:
	special = mark
	companion = paired
	supper = letter
	supper_fresh = letter and fresh_letter
	ingredient = premium.item if not premium.is_empty() and portions > 0 and not button.disabled else ""
	if not button.disabled:
		var title := Game.item_name(id) if ingredient.is_empty() else str(premium.name)
		nameplate.text = title
		nameplate.add_theme_font_size_override("font_size", L10n.fit(UI.FONT, L10n.t(title), size.x - 12, 16, 12))
		quantity.text = regular_count if ingredient.is_empty() else ("99+" if portions > 99 else "%d份" % portions)
		quantity.add_theme_color_override("font_color", Art.BROWN if ingredient.is_empty() else Art.LEAF)
		price.text = str(value)
		price.add_theme_color_override("font_color", Color("9a520d") if special else Art.PRINT)
		nameplate.add_theme_color_override("font_color", Color("9a520d") if special else (Art.LEAF if companion else Art.PRINT))
	queue_redraw()


func _draw() -> void:
	var hover := button.is_hovered() and not button.disabled
	var lift := -3.0 if (hover and Game.settings.motion) else 0.0
	var card_r := Rect2(0, lift, size.x, size.y)

	var bg := Color("ede0c4") if button.disabled else (Color("fff8e8") if (special or hover) else Color("fbf1d8"))
	var rim := Color("a8937380") if button.disabled else (Color("c98422") if special else (Color("16695e") if companion else (Color("d49238") if hover else Color("8a6234"))))
	var rim_w := 2 if (special or hover or companion) else 1
	var st := UI.box(bg, rim, 9, rim_w, 2 if rim_w == 2 else 1)
	st.anti_aliasing = true
	st.corner_detail = 6
	draw_style_box(st, card_r)
	draw_line(Vector2(8, lift + 2), Vector2(size.x - 8, lift + 2), Color("fffdf5aa"), 1.0)

	var y := 39.0 + lift
	figure.position.y = y - figure.size.y * 0.5
	nameplate.position.y = 70.0 + lift
	if price:
		price.position.y = 97.0 + lift
	if quantity:
		quantity.position.y = 97.0 + lift

	if special:
		UI.Cast.item(self, Vector2(size.x - 20, lift + 18), "star", 1.75)
		Art.rounded(self, Rect2(26, lift + 93, size.x - 52, 2), Color("c98422"), 1)
	elif companion:
		var knot := Vector2(size.x - 20, lift + 18)
		draw_circle(knot, 8.0, Color("16695e22"))
		draw_arc(knot + Vector2(-2, 0), 4.2, 0, TAU, 12, Art.LEAF, 1.8, true)
		draw_arc(knot + Vector2(2, 0), 4.2, 0, TAU, 12, Art.LEAF, 1.8, true)
		Art.rounded(self, Rect2(26, lift + 93, size.x - 52, 2), Art.LEAF, 1)
	else:
		draw_line(Vector2(14, lift + 94), Vector2(size.x - 14, lift + 94), Color("8a664230"), 1.0)

	if supper:
		var badge := Vector2(22, lift + 20)
		var ring := Color("d98a22") if supper_fresh else Color("a89c94")
		var fill_c := Color("fff5dc") if supper_fresh else Color("eae1d2")
		draw_circle(badge, 11.0, ring, true, -1, true)
		draw_circle(badge, 9.2, fill_c, true, -1, true)
		var env := Rect2(badge - Vector2(5.5, 3.5), Vector2(11, 7))
		draw_rect(env, Color("b84c35") if supper_fresh else Color("777068"), false, 1.2)
		draw_polyline(PackedVector2Array([env.position, badge + Vector2(0, 1.0), Vector2(env.end.x, env.position.y)]), Color("b84c35") if supper_fresh else Color("777068"), 1.2, true)

	if not ingredient.is_empty():
		if ingredient.begins_with("D"):
			var icon := preload("res://game/field/artwork.gd").texture(ingredient)
			draw_texture_rect(icon, Rect2(8, lift + 36, 28, 28), false)
		else:
			UI.Cast.item(self, Vector2(22, lift + 50), ingredient, 1.9)

	if locked:
		Art.rounded(self, Rect2(size.x * 0.5 - 6, lift + 97, 12, 12), Color("7d5830"), 6)
		Art.rounded(self, Rect2(size.x * 0.5 - 3.5, lift + 99.5, 7, 8), Color("f4e6c7"), 3)
		Art.rounded(self, Rect2(size.x * 0.5 - 9, lift + 104, 18, 13), Color("7d5830"), 3)
		Art.tile(self, size.x * 0.5 - 1, lift + 108, 2, 5, Color("f4e6c7"))
