extends Control
## Unified parchment-and-brass order ticket for the Night Diner order rail (height 132px).
## Clickable waiting tickets pulse warm amber, lift smoothly on hover, and glow gold.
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
var guest_name := ""
var dish := ""
var garnish := ""
var state := ""
var lane := ""
var queued_now := false
var urgent_now := false
var saved_now := false
var impatient_now := false
var alien := false
var courier := false
var bento := false
var whale := false
var tasting := -1
var special_now := false
var paid_amt := 0
var ink := Art.BROWN
var focused := false
var fill := 0
var ratio_f := 0.0
var note_text := ""
var pill_text := ""
var pill_fg := Color("2b1b0e")
var pill_bg := Color("f3e1b8")
var pill_rim := Color("a87434")
var anim_t := 0.0
var display: Control
var last_stamp := 0


func setup(parent: Control, i: int, amount: int, callback: Callable) -> void:
	index = i
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var rect := Art.ticket_rect(i, amount)
	UI.place(parent, self, rect)
	button = UI.button(self, "", Rect2(Vector2.ZERO, rect.size), callback, "bare")
	button.name = "OrderTicket_%d" % (i + 1)
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)
	display = UI.layer(self, Rect2(Vector2.ZERO, size))
	# Hidden compatibility labels kept for any external inspection, drawn crisply via _draw()
	number = UI.label(display, "%02d" % (i + 1), Rect2(0, 0, 1, 1), 13, Art.BROWN)
	number.visible = false
	badge = UI.label(display, "", Rect2(0, 0, 1, 1), 12, Art.OXIDE, UI.RIGHT)
	badge.visible = false
	meal = UI.label(display, "", Rect2(0, 0, 1, 1), 16, Art.PRINT, UI.CENTER)
	meal.visible = false
	condition = UI.label(display, "", Rect2(0, 0, 1, 1), 14, Art.BROWN, UI.CENTER)
	condition.visible = false


func refresh(guest: Dictionary, queued: bool, special: bool, hover: bool, time_sec := 0.0) -> void:
	state = guest.get("state", "")
	lane = str(guest.get("lane", ""))
	queued_now = queued
	special_now = special
	anim_t = time_sec
	var waiting := state == "wait"
	button.disabled = not waiting
	button.mouse_filter = Control.MOUSE_FILTER_STOP if waiting else Control.MOUSE_FILTER_PASS
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND if waiting else CURSOR_ARROW
	focused = (hover or button.is_hovered()) and waiting
	var lift := -4.0 if (focused and Game.settings.motion) else 0.0
	display.position.y = lift

	dish = guest.get("dish", "")
	alien = not guest.is_empty() and Shift.TRAVELLERS.has(guest.kind)
	courier = bool(guest.get("courier", false))
	bento = guest.has("bento")
	whale = bento and guest.get("ingredient", "") == "pearls"
	tasting = int(guest.get("tasting", -1))
	saved_now = bool(guest.get("saved", false))
	impatient_now = bool(guest.get("impatient", false))
	paid_amt = int(guest.get("paid", 0))
	var gspec: Array = Shift.GUESTS.get(str(guest.get("kind", "")), ["访客"]) if not guest.is_empty() else ["空座"]
	guest_name = L10n.t(str(gspec[0])) if not guest.is_empty() else ""

	var heading := str(gspec[0])
	var description := "%02d 桌   %s" % [index + 1, heading]
	if alien:
		description += "   ·   星际旅客"
	if courier:
		description += "\n夜航专列  ·  捎来泊位的消息"
	if tasting >= 0:
		description += "\n%s　·　小碟另付 %d 星币" % [Shift.Tasting.TITLE[tasting], Shift.Tasting.EXTRA[tasting]]

	var note := ""
	var mark := ""
	var ratio := 0.0
	urgent_now = false
	ink = Art.LEAF
	pill_text = ""
	pill_fg = Art.PRINT
	pill_bg = Color("efe0bd")
	pill_rim = Color("9c794c")

	match state:
		"arrive":
			note = "入座"
			mark = "入座中"
			ratio = float(guest.time) / maxf(0.01, float(guest.duration))
			ink = Art.BROWN
			pill_text = "入座中"
			pill_fg = Color("6b4a30")
			pill_bg = Color("eee2c9")
			pill_rim = Color("a6865e")
		"brawl":
			note = "闹事"
			mark = "闹事!"
			ratio = 1.0
			urgent_now = true
			ink = Art.OXIDE
			pill_text = "闹事!"
			pill_fg = Color("fff7ef")
			pill_bg = Color("b6362d")
			pill_rim = Color("751c16")
		"wait":
			var remaining := maxf(0.0, Shift.time_left(guest))
			var limit := maxf(1.0, float(guest.limit) - (Shift.COOLING_MARGIN if Shift.wants_hot(guest) else 0.0))
			ratio = clampf(remaining / limit, 0.0, 1.0)
			note = "%ds" % ceili(remaining)
			urgent_now = remaining < 5.0
			if Shift.wants_hot(guest):
				description += "\n只吃热饼，耐心少 3 秒。"
			if queued:
				mark = "下一单"
				ink = Color("13645b")
				pill_text = "下一单"
				pill_fg = Color("effcf9")
				pill_bg = Color("1e8378")
				pill_rim = Color("124e47")
			elif urgent_now or impatient_now:
				mark = "急"
				ink = Art.OXIDE
				pill_text = "急"
				pill_fg = Color("fff8f2")
				pill_bg = Color("c03b2e")
				pill_rim = Color("7a1e16")
				description += "\n点击接单   ·   %d" % (index + 1)
			elif saved_now:
				mark = "已安抚"
				ink = Art.LEAF
				pill_text = "点击接单"
				pill_fg = Color("2b1b0e")
				pill_bg = Color("f6cc78")
				pill_rim = Color("b06d1a")
				description += "\n保安已安抚   ·   点击接单 (%d)" % (index + 1)
			else:
				mark = "点击接单"
				ink = Color("8c4d0e")
				pill_text = "点击接单"
				pill_fg = Color("3b2109")
				pill_bg = Color("f6cb72")
				pill_rim = Color("b5731a")
				description += "\n点击接单   ·   %d" % (index + 1)
		"cook":
			ratio = clampf(float(guest.time) / maxf(0.01, float(guest.duration)), 0.0, 1.0)
			note = "%ds" % ceili(maxf(0.0, float(guest.duration) - float(guest.time)))
			if lane == "cook":
				mark = "帮厨"
				ink = Color("13645b")
				pill_text = "帮厨"
				pill_fg = Color("effcf9")
				pill_bg = Color("1f7a6d")
				pill_rim = Color("124d45")
			else:
				mark = "烹制中"
				ink = Color("9c431f")
				pill_text = "烹制中"
				pill_fg = Color("fff7ee")
				pill_bg = Color("c06233")
				pill_rim = Color("7a3514")
		"fly":
			note = "上菜"
			mark = "上菜中"
			ink = Art.COPPER
			ratio = 1.0
			pill_text = "上菜中"
			pill_fg = Color("fff6ec")
			pill_bg = Color("b5642e")
			pill_rim = Color("733b15")
		"eat":
			note = "+%d" % paid_amt
			mark = "已付"
			ink = Art.LEAF
			ratio = 1.0
			pill_text = "已付"
			pill_fg = Color("f2fffb")
			pill_bg = Color("1e7b66")
			pill_rim = Color("114d40")
			description += "\n含小费 %d 星币" % int(guest.get("bonus", 0))
		"mad":
			note = "闹事"
			mark = "闹事!"
			ink = Art.OXIDE
			urgent_now = true
			ratio = 1.0
			pill_text = "闹事!"
			pill_fg = Color("fff7ef")
			pill_bg = Color("b6362d")
			pill_rim = Color("751c16")
		"leave":
			if paid_amt == 0:
				note = "离席"
				ink = Art.OXIDE
				pill_text = "已离席"
				pill_fg = Color("6b3830")
				pill_bg = Color("f0ded6")
				pill_rim = Color("a66b62")

	var ingredient: String = guest.get("ingredient", "")
	garnish = ingredient if ingredient.begins_with("D") else ""
	if guest.has("chef_order"):
		var recipe := Shift.Chef.IDS.find(guest.chef_order.id)
		description += "\n" + Shift.Chef.title(Game.s, recipe) + "  ·  另付 %d 星币" % Shift.Chef.EXTRA[recipe]
	if bento:
		description += "\n夜航船饭    另付 %d 星币" % Shift.Bento.EXTRA
	if not ingredient.is_empty():
		description += "\n特制   ·   " + Game.item_name(ingredient)
	if special and dish != "bread":
		description += "\n招牌菜   ·   售价 +25%"
	if not Game.settings.hints:
		description = ""
	if button.tooltip_text != description:
		button.tooltip_text = description

	var dish_title := Shift.dish_name(dish, ingredient) if not dish.is_empty() else ""
	if bento:
		dish_title = Shift.Bento.TITLE
	if guest.has("chef_order") and dish != "bread":
		dish_title = Shift.Chef.title(Game.s, Shift.Chef.IDS.find(guest.chef_order.id))
	badge.text = mark
	meal.text = dish_title
	condition.text = note
	note_text = note
	ratio_f = ratio
	fill = roundi((size.x - 70.0) * clampf(ratio, 0.0, 1.0))
	display.visible = not state.is_empty() and state != "leave"

	var pulse_bucket := floori(anim_t * 6.0) if (Game.settings.motion and (state == "wait" or state in ["brawl", "mad"])) else 0
	var stamp := hash([state, lane, dish, dish_title, garnish, mark, alien, courier, bento, whale, tasting, fill, focused, ink, queued_now, note_text, pulse_bucket, special_now])
	if stamp != last_stamp:
		last_stamp = stamp
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var seat_txt := "%02d" % (index + 1)

	# Empty seat placeholder slot
	if state.is_empty() or (state == "leave" and paid_amt > 0):
		var slot_st := UI.box(Color("efe3c770"), Color("9c7c5258"), 9, 1)
		slot_st.anti_aliasing = true
		draw_style_box(slot_st, Rect2(0, 0, w, h))
		draw_rect(Rect2(10, 8, 30, 20), Color("8a6a4224"))
		draw_string(UI.FONT, Vector2(10, 23), seat_txt, UI.CENTER, 30.0, 12, Color("7d603f88"))
		draw_string(UI.FONT, Vector2(0, h * 0.5 + 8), L10n.t("空座"), UI.CENTER, w, 15, Color("8a6c4880"))
		return

	# Briefly show departure tag on leaving unpaid guest
	if state == "leave":
		var lv_st := UI.box(Color("f4e4db"), Color("a8635a"), 9, 1)
		lv_st.anti_aliasing = true
		draw_style_box(lv_st, Rect2(0, 0, w, h))
		draw_string(UI.FONT, Vector2(0, h * 0.5 + 6), L10n.t("先走了"), UI.CENTER, w, 16, Art.OXIDE)
		return

	var lift := display.position.y
	var card_r := Rect2(0, lift, w, h)
	var pulse := (0.5 + 0.5 * sin(anim_t * 5.2 + float(index) * 0.7)) if Game.settings.motion else 0.65

	# Soft elevation shadow & golden hover halo
	if focused:
		var halo := UI.box(Color("f6b84738"), Color.TRANSPARENT, 12, 0)
		draw_style_box(halo, card_r.grow(3.5))
	var sh := UI.box(Color("22130838" if not focused else "22130852"), Color.TRANSPARENT, 10, 0)
	draw_style_box(sh, Rect2(0, 3.0 + (0.0 if focused else 0.0), w, h - 1.0))

	# Unified warm parchment face + antique brass border tailored to ticket state
	var bg := Color("fbf1d8")
	var rim := Color("8a6234")
	var rim_w := 1
	match state:
		"arrive":
			bg = Color("f4e7cb")
			rim = Color("9c7a4f")
		"wait":
			if queued_now:
				bg = Color("edf8f5")
				rim = Color("1b7d72")
				rim_w = 2
			elif focused:
				bg = Color("fffaf0")
				rim = Color("d89226")
				rim_w = 2
			elif urgent_now or impatient_now:
				bg = Color("fdf0ea").lerp(Color("fae2d8"), pulse * 0.45)
				rim = Color("c0392b")
				rim_w = 2
			else:
				bg = Color("fcf3dc").lerp(Color("fff8e6"), pulse * 0.35)
				rim = Color("9c6a24").lerp(Color("df9c2c"), pulse * 0.75)
				rim_w = 2
		"cook":
			bg = Color("eff7f5") if lane == "cook" else Color("f9efe1")
			rim = Color("1d786b") if lane == "cook" else Color("b85a2c")
			rim_w = 2
		"fly":
			bg = Color("fbf0dc")
			rim = Color("c26d28")
			rim_w = 2
		"eat":
			bg = Color("edf6f1")
			rim = Color("1d7a64")
			rim_w = 2
		"brawl", "mad":
			bg = Color("fbe8e3").lerp(Color("f6d4cc"), pulse * 0.5)
			rim = Color("b42c22")
			rim_w = 2

	var st := UI.box(bg, rim, 9, rim_w, 2 if rim_w == 2 else 1)
	st.anti_aliasing = true
	st.corner_detail = 6
	draw_style_box(st, card_r)
	# Crisp parchment top inner bevel
	draw_line(Vector2(8, lift + 2.0), Vector2(w - 8.0, lift + 2.0), Color("fffdf5aa"), 1.0)

	# 1. TOP ROW: compact brass seat pill (01..06) + crisp status pill
	var seat_r := Rect2(9, lift + 8, 28, 21)
	var seat_st := UI.box(Color("7d5529") if not focused else Color("b87318"), Color("4a2e14"), 5, 1)
	seat_st.anti_aliasing = true
	draw_style_box(seat_st, seat_r)
	draw_string(UI.FONT, Vector2(seat_r.position.x, seat_r.position.y + 15.5), seat_txt, UI.CENTER, seat_r.size.x, 12, Color("fff6e0"))

	if not pill_text.is_empty():
		var shown_pill := L10n.t(pill_text)
		var p_bg := pill_bg
		if state == "wait" and not queued_now and not urgent_now and not impatient_now:
			p_bg = pill_bg.lerp(Color("ffe39c"), pulse * 0.55)
		elif state in ["wait", "brawl", "mad"] and (urgent_now or impatient_now):
			p_bg = pill_bg.lerp(Color("df4f3e"), pulse * 0.35)
		var p_fs := L10n.fit(UI.FONT, shown_pill, w - 58.0, 12, 10)
		var text_w := UI.FONT.get_string_size(shown_pill, HORIZONTAL_ALIGNMENT_LEFT, -1, p_fs).x
		var p_w := clampf(text_w + 14.0, 34.0, w - 50.0)
		var p_r := Rect2(w - p_w - 9.0, lift + 8.0, p_w, 21.0)
		var p_st := UI.box(p_bg, pill_rim, 6, 1)
		p_st.anti_aliasing = true
		draw_style_box(p_st, p_r)
		draw_string(UI.FONT, Vector2(p_r.position.x, p_r.position.y + 15.0), shown_pill, UI.CENTER, p_r.size.x, p_fs, pill_fg)

	# 2. MIDDLE ROW: crisp 44x44 dish icon + 16-17px auto-fit dish name & guest subline
	var icon_box := Rect2(9, lift + 39, 44, 44)
	var icon_bg := UI.box(Color("f0e2c3"), Color("b28d5d88"), 7, 1)
	icon_bg.anti_aliasing = true
	draw_style_box(icon_bg, icon_box)
	var icon_c := icon_box.get_center()
	if bento:
		preload("res://game/food/bento_art.gd").boat(self, icon_c, whale, 2)
	elif not dish.is_empty():
		Cast.item(self, icon_c, dish, 3.0)
	if courier:
		preload("res://game/food/convoy_post.gd").envelope(self, icon_box.position + Vector2(9, 9), 1)
	elif not garnish.is_empty():
		var g_tex := preload("res://game/field/artwork.gd").texture(garnish)
		draw_texture_rect(g_tex, Rect2(icon_box.end.x - 17, icon_box.end.y - 17, 18, 18), false)
	elif alien:
		Cast.item(self, icon_box.end - Vector2(7, 7), "shuttle", 1.3)
	if tasting >= 0:
		preload("res://game/food/wild_tray.gd").dish(self, Vector2(icon_box.end.x - 7, icon_box.position.y + 8), tasting, 1)

	var text_x := 60.0
	var text_w_avail := w - text_x - 9.0
	var dish_str := L10n.t(meal.text)
	var dish_fs := L10n.fit(UI.FONT, dish_str, text_w_avail, 16, 12)
	draw_string(UI.FONT, Vector2(text_x, lift + 58.0), dish_str, HORIZONTAL_ALIGNMENT_LEFT, text_w_avail, dish_fs, Art.PRINT)

	var sub_str := guest_name
	var sub_col := Art.BROWN
	if state == "eat":
		sub_str = L10n.t("星际旅客") if alien else guest_name
		sub_col = Art.LEAF
	elif special_now and dish != "bread":
		sub_str = L10n.t("招牌 +25%")
		sub_col = Color("9a520d")
	elif alien:
		sub_str = L10n.t("星际旅客")
		sub_col = Color("16695e")
	var sub_fs := L10n.fit(UI.FONT, sub_str, text_w_avail, 12, 10)
	draw_string(UI.FONT, Vector2(text_x, lift + 78.0), sub_str, HORIZONTAL_ALIGNMENT_LEFT, text_w_avail, sub_fs, sub_col)

	# Hairline divider above progress row
	draw_line(Vector2(10, lift + 92.0), Vector2(w - 10.0, lift + 92.0), Color("8a664230"), 1.0)

	# 3. BOTTOM ROW: smooth rounded patience/cook bar + crisp 14px countdown
	var bar_w := w - 70.0
	var bar_r := Rect2(10.0, lift + 105.0, bar_w, 10.0)
	var track_st := UI.box(Color("e2d2b4"), Color("9c7b5080"), 5, 1)
	track_st.anti_aliasing = true
	draw_style_box(track_st, bar_r)

	var bar_tint := Color("279c8c")
	if state == "arrive":
		bar_tint = Color("b28b63")
	elif state == "cook":
		bar_tint = Color("1f7a6d") if lane == "cook" else Color("d9763b")
	elif state == "fly":
		bar_tint = Color("d9842b")
	elif state == "eat":
		bar_tint = Color("1e8a6e")
	elif state in ["brawl", "mad"] or urgent_now:
		bar_tint = Color("c93f32")
	elif ratio_f < 0.45 and state == "wait":
		bar_tint = Color("dc8f2a")

	var inner_fill := (bar_w - 2.0) * clampf(ratio_f, 0.0, 1.0)
	if inner_fill > 2.0:
		var fill_r := Rect2(bar_r.position.x + 1.0, bar_r.position.y + 1.0, inner_fill, bar_r.size.y - 2.0)
		var f_st := UI.box(bar_tint, Color.TRANSPARENT, 4, 0)
		f_st.anti_aliasing = true
		draw_style_box(f_st, fill_r)

	var note_shown := L10n.t(note_text)
	var n_fs := L10n.fit(UI.FONT, note_shown, 46.0, 14, 11)
	var n_col := Art.LEAF if state == "eat" else (Art.OXIDE if (state in ["brawl", "mad"] or urgent_now) else Art.BROWN)
	draw_string(UI.FONT, Vector2(w - 53.0, lift + 115.0), note_shown, UI.RIGHT, 44.0, n_fs, n_col)
