extends Control
## Order slips hang from a fixed rail. An empty seat leaves its clip in place.
const UI = preload("res://game/ui/ui.gd")
const Art = preload("res://game/food/counter.gd")
const Shift = preload("res://game/food/shift.gd")
const Cast = preload("res://game/art/cast.gd")
const SPACING := [269, 252, 211]
var index: int
var button: Button
var number: Label
var meal: Label
var condition: Label
var badge: Label
var dish := ""
var state := ""
var alien := false
var ink := Art.BROWN
var focused := false
var fill := 0
var display: Control
var last_stamp := 0


func setup(parent: Control, i: int, amount: int, callback: Callable) -> void:
	index = i
	var spacing: int = SPACING[amount - 3]
	var center := 566 + (i - (amount - 1) * 0.5) * spacing
	var width := 194 if amount == 5 else 216
	UI.place(parent, self, Rect2(center - width * 0.5, 589, width, 210))
	button = UI.button(self, "", Rect2(0, 26, width, 180), callback, "bare")
	display = UI.layer(self, Rect2(Vector2.ZERO, size))
	number = UI.label(display, "%02d" % (i + 1), Rect2(13, 40, 45, 31), 21, Art.OXIDE)
	badge = UI.label(display, "", Rect2(width - 58, 41, 47, 29), 19, Art.OXIDE, UI.RIGHT)
	meal = UI.label(display, "", Rect2(6, 103, width - 12, 38), 24, Art.PRINT, UI.CENTER)
	condition = UI.label(display, "", Rect2(6, 139, width - 12, 30), 19, Art.BROWN, UI.CENTER)


func refresh(guest: Dictionary, queued: bool, special: bool, hover: bool) -> void:
	state = guest.get("state", "")
	var waiting := state == "wait"
	button.disabled = not waiting
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND if waiting else CURSOR_ARROW
	focused = hover and waiting
	display.position.y = -5 if focused else 0
	dish = guest.get("dish", "")
	alien = not guest.is_empty() and Shift.TRAVELLERS.has(guest.kind)
	var heading := Shift.GUESTS[guest.kind][0] as String if not guest.is_empty() else "空座"
	var description := "%02d 桌   %s" % [index + 1, heading]
	if alien:
		description += "   ·   星际旅客"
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
			ink = Art.OXIDE if remaining < 5 else Art.COPPER if guest.impatient else Art.LEAF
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
			note = "发火了"
			ink = Art.OXIDE
		"leave":
			if guest.paid == 0:
				note = "离席"
				ink = Art.OXIDE
	if special and dish != "bread":
		description += "\n招牌菜   ·   售价 +25%"
	if not Game.settings.hints:
		description = ""
	if button.tooltip_text != description:
		button.tooltip_text = description
	badge.text = mark
	badge.add_theme_color_override("font_color", Art.LEAF if state == "eat" else Art.OXIDE)
	meal.text = Game.item_name(dish) if not dish.is_empty() else ""
	condition.add_theme_color_override("font_color", ink)
	condition.text = note
	fill = roundi((size.x - 48) * clampf(ratio, 0, 1))
	display.visible = not state.is_empty() and state != "leave"
	var stamp := hash([state, dish, mark, alien, fill, focused, ink])
	if stamp != last_stamp:
		last_stamp = stamp
		queue_redraw()


func _draw() -> void:
	var w := int(size.x)
	var x := roundi(size.x / 2)
	var lift := -5 if focused else 0
	if display.visible:
		Art.paper(self, Rect2(0, 31 + lift, w, 168), 619 + index, focused)
		Art.tile(self, 9, 37 + lift, w - 18, 2, Color("bd6a4246"))
		Art.tile(self, 10, 191 + lift, w - 20, 2, Color("bd6a4246"))
		Cast.item(self, Vector2(x, 76 + lift), dish, 4.9)
		if alien and badge.text.is_empty():
			Cast.item(self, Vector2(w - 26, 57 + lift), "shuttle", 2.15)
		if fill > 0:
			Art.tile(self, 24, 175 + lift, w - 48, 6, Color("d1ab79"))
			Art.tile(self, 24, 175 + lift, fill, 6, ink)
		if state == "eat":
			Cast.item(self, Vector2(x - 39, 154 + lift), "coin", 1.8)
	elif not state.is_empty() and not condition.text.is_empty():
		Art.cut(self, Rect2(x - 46, 27, 92, 56), Art.PAPER, 4)
		draw_string(UI.FONT, Vector2(x - 42, 72), condition.text, UI.CENTER, 84, 18, ink)
	# Black steel bulldog clip, copper tang, single brass rivet.
	Art.cut(self, Rect2(x - 21, 12, 42, 32), Art.BLACK, 6)
	Art.cut(self, Rect2(x - 18, 15, 36, 23), Art.COPPER, 4)
	Art.tile(self, x - 14, 16, 28, 4, Art.BRIGHT)
	Art.tile(self, x - 14, 21, 5, 14, Art.HONEY)
	Art.tile(self, x - 21, 38, 42, 7, Art.BLACK)
	Art.tile(self, x - 19, 39, 38, 3, Art.HONEY)
	Art.screw(self, x, 28)
