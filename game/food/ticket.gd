extends Control
## Order slips hang from a fixed rail. An empty seat leaves its clip in place.
const UI = preload("res://game/ui/ui.gd")
const Art = preload("res://game/food/counter.gd")
const Shift = preload("res://game/food/shift.gd")
const Cast = preload("res://game/art/cast.gd")
var index: int
var button: Button
var number: Label
var meal: Label
var condition: Label
var badge: Label
var dish := ""
var garnish := ""
var state := ""
var queued_now := false
var alien := false
var courier := false
var bento := false
var whale := false
var tasting := -1
var ink := Art.BROWN
var focused := false
var fill := 0
var display: Control
var last_stamp := 0


func setup(parent: Control, i: int, amount: int, callback: Callable) -> void:
	index = i
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var center := Art.center(i,amount)
	var width := mini(202,Art.spacing(amount)-18)
	UI.place(parent,self,Rect2(roundf(center-width*.5),589,width,210))
	button = UI.button(self,"",Rect2(0,26,width,176),callback,"bare")
	display = UI.layer(self,Rect2(Vector2.ZERO,size))
	number = UI.label(display,"%02d" % (i+1),Rect2(11,39,39,33),24,Art.BROWN)
	badge = UI.label(display,"",Rect2(width-56,39,46,33),19,Art.OXIDE,UI.RIGHT)
	meal = UI.label(display,"",Rect2(5,94,width-10,36),24,Art.PRINT,UI.CENTER)
	condition = UI.label(display,"",Rect2(6,129,width-12,35),24,Art.BROWN,UI.CENTER)


func refresh(guest: Dictionary, queued: bool, special: bool, hover: bool) -> void:
	state = guest.get("state", "")
	queued_now = queued
	var waiting := state == "wait"
	button.disabled = not waiting
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND if waiting else CURSOR_ARROW
	focused = hover and waiting
	display.position.y = -5 if focused and Game.settings.motion else 0
	dish = guest.get("dish", "")
	alien = not guest.is_empty() and Shift.TRAVELLERS.has(guest.kind)
	courier = guest.get("courier",false)
	bento = guest.has("bento")
	whale = bento and guest.ingredient=="pearls"
	tasting=guest.get("tasting",-1)
	var heading := Shift.GUESTS[guest.kind][0] as String if not guest.is_empty() else "空座"
	var description := "%02d 桌   %s" % [index + 1, heading]
	if alien:
		description += "   ·   星际旅客"
	if courier:
		description += "\n夜航专列  ·  捎来泊位的消息"
	if tasting>=0:
		description+="\n%s　·　小碟另付 %d 星币"%[Shift.Tasting.TITLE[tasting],Shift.Tasting.EXTRA[tasting]]
	var note := ""
	var mark := ""
	var ratio := 0.0
	ink = Art.LEAF
	match state:
		"arrive":
			note = "入座"
			ratio = float(guest.time) / guest.duration
			ink = Art.BROWN
		"wait":
			var remaining := Shift.time_left(guest)
			ink = Art.OXIDE if remaining < 5 else Art.LEAF
			var limit := float(guest.limit) - (Shift.COOLING_MARGIN if Shift.wants_hot(guest) else 0.0)
			ratio = minf(1.0, remaining / limit)
			note = "%d 秒" % ceili(remaining)
			mark = "急" if guest.impatient else ""
			if Shift.wants_hot(guest):
				description += "\n只吃热饼，耐心少 3 秒。"
			if guest.saved:
				mark = "安抚"
			if queued:
				note = "下一份"
				ink = Art.LEAF
			else:
				description += "\n点击接单   ·   %d" % (index + 1)
		"cook":
			note = "帮厨" if guest.lane == "cook" else "烹饪中"
			ink = Art.OXIDE
			ratio = float(guest.time) / guest.duration
		"fly":
			note = "上菜"
			ink = Art.COPPER
			ratio = 1.0
		"eat":
			note = "+%d" % guest.paid
			mark = "已付"
			description += "\n含小费 %d 星币" % guest.bonus
			ratio = 1.0
		"mad":
			note = "生气"
			ink = Art.OXIDE
		"leave":
			if guest.paid == 0:
				note = "离席"
				ink = Art.OXIDE
	var ingredient: String = guest.get("ingredient","")
	garnish=ingredient if ingredient.begins_with("D") else ""
	if guest.has("chef_order"):
		var recipe:=Shift.Chef.IDS.find(guest.chef_order.id)
		if mark.is_empty():mark="私房"
		description+="\n"+Shift.Chef.title(Game.s,recipe)+"  ·  另付 %d 星币"%Shift.Chef.EXTRA[recipe]
	if bento:
		if mark.is_empty():mark="首席"
		description+="\n夜航船饭    另付 %d 星币"%Shift.Bento.EXTRA
	if not ingredient.is_empty():
		description += "\n特制   ·   "+Game.item_name(ingredient)
	if special and dish != "bread":
		description += "\n招牌菜   ·   售价 +25%"
	if not Game.settings.hints:
		description = ""
	if button.tooltip_text != description:
		button.tooltip_text = description
	badge.text = mark
	badge.add_theme_color_override("font_color", Art.LEAF if state == "eat" else Art.OXIDE)
	meal.text = Shift.dish_name(dish,ingredient) if not dish.is_empty() else ""
	if bento:meal.text=Shift.Bento.TITLE
	if guest.has("chef_order") and dish!="bread":meal.text=Shift.Chef.title(Game.s,Shift.Chef.IDS.find(guest.chef_order.id))
	condition.add_theme_color_override("font_color", ink)
	condition.text = note
	fill = roundi((size.x - 48) * clampf(ratio, 0, 1))
	display.visible = not state.is_empty() and state != "leave"
	var stamp := hash([state, dish, garnish, mark, alien, courier, bento, whale, tasting, fill, focused, ink, queued_now])
	if stamp != last_stamp:
		last_stamp = stamp
		queue_redraw()


func _draw() -> void:
	var w := int(size.x)
	var x := roundi(size.x * .5)
	var lift := int(display.position.y)
	if display.visible:
		if focused:
			Art.glow(self,Vector2(x,96),Vector2(x+31,141),Color("ffb65c66"))
		Art.paper(self, Rect2(0, 27+lift, w, 168), 619+index, focused)
		if bento:preload("res://game/food/bento_art.gd").boat(self,Vector2(x,68+lift),whale,3)
		else:Cast.item(self,Vector2(x,69+lift),dish,4.55)
		if courier:preload("res://game/food/convoy_post.gd").envelope(self,Vector2(27,81+lift),2)
		if not garnish.is_empty():
			var icon:=preload("res://game/field/artwork.gd").texture(garnish)
			draw_texture_rect(icon,Rect2(x+10,63+lift,31,31),false)
		if alien and badge.text.is_empty():
			Cast.item(self,Vector2(w-25,55+lift),"shuttle",2.3)
		if tasting>=0:preload("res://game/food/wild_tray.gd").dish(self,Vector2(w-24,85+lift),tasting,2)
		var bar_tint := Color("48bda6")
		if state == "arrive":
			bar_tint = Color("bc997c")
		elif state == "cook" or state == "fly":
			bar_tint = Color("ed9650")
		elif ink == Art.OXIDE:
			bar_tint = Color("ef7273")
		if state != "eat":
			Art.rounded(self,Rect2(24,170+lift,w-48,8),Color("dcc6ae"),4)
			if fill > 1:
				Art.rounded(self,Rect2(24,170+lift,fill,8),bar_tint,4)
		else:
			Cast.item(self,Vector2(x-46,146+lift),"coin",1.9)
			Art.dashed(self,25,175+lift,w-50)
	elif state == "leave" and not condition.text.is_empty():
		Art.paper(self,Rect2(x-44,28,88,54),127+index)
		var translated:=L10n.t(condition.text)
		draw_string(UI.FONT,Vector2(x-42,66),translated,UI.CENTER,84,L10n.fit(UI.FONT,translated,84,19),ink)
	# A thin polished clip remains on the rail after the check is collected.
	var color := Art.GLASS if queued_now and state == "wait" else Art.HONEY
	Art.rounded(self,Rect2(x-18,8,36,27),Color("542d37"),5)
	Art.rounded(self,Rect2(x-16,9,32,21),Art.COPPER,4)
	Art.rounded(self,Rect2(x-15,9,30,15),color,4)
	Art.tile(self,x-10,10,19,2,Art.MILK)
	Art.rounded(self,Rect2(x-20,26,40,7),Color("8d4735"),3)
	Art.tile(self,x-17,26,34,2,color)
	draw_circle(Vector2(x,18),4,Art.WOOD,true,-1,true)
	draw_circle(Vector2(x,17),2.5,Art.MILK,true,-1,true)
