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
	nameplate = Art.soft(UI.label(self,Game.item_name(id),Rect2(3,96,160,38),24,Art.MILK,UI.CENTER))
	if button.disabled:
		figure.modulate = Color(.74,.72,.78,.75)
		nameplate.add_theme_color_override("font_color",Art.FOG)
		if sold:
			Art.soft(UI.label(self,"缺货",Rect2(3,139,160,35),21,Art.CORAL,UI.CENTER))
		return
	UI.icon(self,"coin",Vector2(28,157),2.25)
	price = Art.soft(UI.label(self,"",Rect2(46,136,57,42),24,Art.MILK))
	var available := "不限" if id == "bread" else "99+" if portions > 99 else "%d份" % portions
	quantity = Art.soft(UI.label(self,available,Rect2(96,136,63,42),24,Art.FOG,UI.RIGHT))


func select(mark: bool, value: int) -> void:
	special = mark
	if not button.disabled:
		price.text = str(value)
		price.add_theme_color_override("font_color", Art.BRIGHT if special else Art.MILK)
		nameplate.add_theme_color_override("font_color", Art.BRIGHT if special else Art.MILK)
	queue_redraw()


func _draw() -> void:
	var hover := button.is_hovered() and not button.disabled
	var y := 40.0 if hover and Game.settings.motion else 45.0
	figure.position.y = y - figure.size.y * .5
	if special or hover:
		Art.glow(self,Vector2(83,y),Vector2(91,65),Color("ffbc4a8a") if special else Color("f7c56b54"))
		Art.rounded(self,Rect2(42,80,82,5),Art.BRIGHT if special else Art.GLASS,3)
	if special:
		UI.Cast.item(self,Vector2(123,y-27),"star",2.3)
		Art.dot(self,Vector2(40,y-10),Art.BRIGHT,3)
	if locked:
		Art.rounded(self,Rect2(76,145,14,16),Art.DIM,7)
		Art.rounded(self,Rect2(79,148,8,10),Art.BLACK,4)
		Art.rounded(self,Rect2(72,154,22,16),Art.DIM,4)
		Art.tile(self,82,159,3,6,Art.BLACK)
