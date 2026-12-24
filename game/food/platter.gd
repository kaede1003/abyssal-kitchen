extends Control
## The dishes share a single counter. Name, coin and serving count use the
## same alignment whether the player has one ingredient or an entire pantry.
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
	UI.place(parent,self,Rect2(43 + index * 174,589,166,198))
	button = UI.button(self,"",Rect2(Vector2.ZERO,size),choose,"bare")
	button.disabled = locked or sold
	button.mouse_default_cursor_shape = CURSOR_ARROW if button.disabled else CURSOR_POINTING_HAND
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)
	figure = UI.icon(self,dish,Vector2(83,45),6.3)
	nameplate = UI.label(self,Game.item_name(id),Rect2(3,96,160,38),24,Art.PRINT,UI.CENTER)
	if button.disabled:
		figure.modulate = Color(.74,.72,.78,.75)
		nameplate.add_theme_color_override("font_color",Art.BROWN)
		if sold:
			UI.label(self,"缺货",Rect2(3,139,160,35),21,Art.OXIDE,UI.CENTER)
		return
	UI.icon(self,"coin",Vector2(28,157),2.25)
	price = UI.label(self,"",Rect2(46,136,57,42),24,Art.PRINT)
	regular_count = "不限" if id == "bread" else "99+" if portions > 99 else "%d份" % portions
	quantity = UI.label(self,regular_count,Rect2(96,136,63,42),24,Art.BROWN,UI.RIGHT)


func select(mark: bool, value: int, premium: Dictionary = {}, portions := 0, letter := false, fresh_letter := false, paired := false) -> void:
	special = mark
	companion = paired
	supper = letter
	supper_fresh = letter and fresh_letter
	ingredient = premium.item if not premium.is_empty() and portions>0 and not button.disabled else ""
	if not button.disabled:
		nameplate.text = Game.item_name(id) if ingredient.is_empty() else premium.name
		quantity.text = regular_count if ingredient.is_empty() else "99+" if portions>99 else "%d份" % portions
		quantity.add_theme_color_override("font_color",Art.BROWN if ingredient.is_empty() else Art.LEAF)
		price.text = str(value)
		price.add_theme_color_override("font_color", Color("9a520d") if special else Art.PRINT)
		nameplate.add_theme_color_override("font_color", Color("9a520d") if special else (Art.LEAF if companion else Art.PRINT))
	queue_redraw()


func _draw() -> void:
	var hover := button.is_hovered() and not button.disabled
	var y := 40.0 if hover and Game.settings.motion else 45.0
	figure.position.y = y - figure.size.y * .5
	if special or hover or companion:
		Art.glow(self,Vector2(83,y),Vector2(91,65),Color("d4923850") if special else Color("d4923828"))
		Art.rounded(self,Rect2(42,80,82,5),Color("b06012") if special else Art.LEAF,3)
	if special:
		UI.Cast.item(self,Vector2(123,y-27),"star",2.3)
		Art.dot(self,Vector2(40,y-10),Color("b06012"),3)
	elif companion:
		var knot:=Vector2(125,y-22)
		Art.glow(self,knot,Vector2(25,22),Color("16695e44"))
		for side in [-1,1]:
			var link:=knot+Vector2(side*5,side*-3)
			draw_arc(link,7,0,TAU,16,Art.BLACK,5,true)
			draw_arc(link,7,0,TAU,16,Art.LEAF,2.5,true)
		Art.dot(self,knot+Vector2(9,-12),Art.MILK,2)
	if supper:
		var badge := Vector2(39, y - 24)
		var ring := Color("ffae52") if supper_fresh else Color("a89c94")
		var fill := Color("3b1e28ee") if supper_fresh else Color("232533d8")
		if supper_fresh:
			Art.glow(self, badge, Vector2(24, 20), Color("ff9d4a66"))
		draw_circle(badge, 14.5, Art.BLACK, true, -1, true)
		draw_circle(badge, 13.0, ring, true, -1, true)
		draw_circle(badge, 11.0, fill, true, -1, true)
		# Tiny hand-drawn envelope glyph for the Shore Suppers letter request.
		var env := Rect2(badge - Vector2(7, 4.5), Vector2(14, 9))
		draw_rect(env, Color("fff0d4") if supper_fresh else Color("c7c0ba"))
		draw_rect(env, Art.BLACK, false, 1.0)
		draw_polyline(PackedVector2Array([env.position + Vector2(0.5, 0.5), badge + Vector2(0, 1.5), Vector2(env.end.x - 0.5, env.position.y + 0.5)]), Color("b84c35") if supper_fresh else Color("5c5a63"), 1.5, true)
		if supper_fresh:
			Art.dot(self, badge + Vector2(9, -9), Art.BRIGHT, 2)
	if not ingredient.is_empty():
		Art.glow(self,Vector2(34,y+17),Vector2(29,23),Color("16695e3a"))
		if ingredient.begins_with("D"):
			var icon:=preload("res://game/field/artwork.gd").texture(ingredient)
			draw_texture_rect(icon,Rect2(10,y-6,46,46),false)
		else:
			UI.Cast.item(self,Vector2(33,y+17),ingredient,2.8)
		Art.dot(self,Vector2(20,y+2),Art.LEAF,2)
	if locked:
		Art.rounded(self,Rect2(76,145,14,16),Color("7d5830"),7)
		Art.rounded(self,Rect2(79,148,8,10),Color("f4e6c7"),4)
		Art.rounded(self,Rect2(72,154,22,16),Color("7d5830"),4)
		Art.tile(self,82,159,3,6,Color("f4e6c7"))
