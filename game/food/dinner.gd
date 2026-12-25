extends Control
## One shift from the printed menu to the final paper receipt. The live
## model persists under Game.s.dinner, including orders already in flight.
const CelestialDial = preload("res://game/ui/celestial_dial.gd")
const Guestbook=preload("res://game/food/regular_book.gd")
var guestbook:Control
const PrivateMenu=preload("res://game/food/chef_menu.gd")
var chef_menu:Control
const Artwork = preload("res://game/field/artwork.gd")
const UI = preload("res://game/ui/ui.gd")
const Breeze = preload("res://game/ui/breeze.gd")
const Shift = preload("res://game/food/shift.gd")
const Room = preload("res://game/food/dining_room.gd")
const Ticket = preload("res://game/food/ticket.gd")
const Art = preload("res://game/food/counter.gd")
const Marks = preload("res://game/food/marks.gd")
const Post = preload("res://game/food/convoy_post.gd")
const BentoArt = preload("res://game/food/bento_art.gd")
const WildTray = preload("res://game/food/wild_tray.gd")
const Platter = preload("res://game/food/platter.gd")
const Hint=preload("res://game/food/shift_hint.gd")
const CHECKOUT:=Rect2(1124,646,288,140)
const TOOL_AREA:=Rect2(1136,704,264,72)
const Tool = preload("res://game/food/utensil.gd")
const Sign = preload("res://game/food/style_sign.gd")
const Suppers = preload("res://game/core/shore_suppers.gd")
const NUMBERS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]
const CUES := {
	"open": "bell", "sit": "bell", "cook": "cook", "serve": "serve",
	"cash": "cash", "clue": "clue", "angry": "angry", "guard": "select",
	"late": "back", "tea": "tea", "queue": "select", "close": "win",
	"hatch": "servo", "latch": "hiss", "lift": "thruster"
}

var shift: Shift
var room: Room
var layer: Control
var celestial_dial: Control
var dinner_paused := false
var stage := ""
var closing := false
var hints := true
var stage_time := 0.0
var redraw_time := 0.0
var title_back: Panel
var cash_back: Panel
var prestige: Label
var credits: Label
var earned: Label
var offer: Label
var offer_state: Label
var bonus_line: Label
var signboard: Sign
var boat_slip: Button
var tray: WildTray
var style_warning: Label
var open_help := ""
var count: Label
var yeast: Label
var help_key: Tool
var pause_key: Tool

var menu: Array[Platter] = []
var menu_page := 0
var menu_prev_btn: Button
var menu_next_btn: Button
var menu_page_lbl: Control
const MENU_PAGE_SIZE := 6
var reserve: Tool
var open: Tool
var cards: Array[Ticket] = []
var seat_tags: Array[Label] = []
var seat_buttons: Array[Button] = []
var payments: Array[Label] = []
var pay_bases: Array[float] = []
var guidance:Hint
var checkout: Tool
var serve: Tool
var tea: Tool
var speed: Tool
var tea_btn: Button
var rush_btn: Button
var speed_buttons: Array[Button] = []
var speech: Control
var speech_left := 0.0
const SPEEDS := [1, 2]


func _ready() -> void:
	size = Vector2(1440, 810)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shift = Shift.new()
	shift.cue.connect(_cue)
	room = Room.new(shift)
	add_child(room)
	layer = UI.layer(self)
	if shift.d.stage == "prep":
		# DEV_REPLAY_BEGIN
		shift.begin(0.0 if Game.replay_playing else room.docking_delay())
		if not Game.replay_playing:
			Game.save_game()
		# DEV_REPLAY_ELSE
		# shift.begin(room.docking_delay())
		# Game.save_game()
		# DEV_REPLAY_END
	_build()


func _build() -> void:
	stage = shift.d.stage
	hints = Game.settings.hints
	stage_time = 0.0
	menu.clear()
	menu_prev_btn = null
	menu_next_btn = null
	menu_page_lbl = null
	cards.clear()
	seat_tags.clear()
	seat_buttons.clear()
	speed_buttons.clear()
	serve = null
	tea = null
	speed = null
	tea_btn = null
	rush_btn = null
	celestial_dial = null
	room.focus_index = -1
	speech = null
	speech_left = 0.0
	payments.clear()
	pay_bases.clear()
	UI.clear(layer)
	earned = null
	offer = null
	offer_state = null
	bonus_line = null
	signboard = null
	boat_slip = null
	tray = null
	style_warning = null
	# Subtle warm top edge vignette matching Camp HUD; ZERO dark dead band below the diner stage!
	Breeze.tint(layer, Rect2(0, 0, 1440, 88), Color("1a120a56"))
	# Single unified parchment-and-brass Bottom Kitchen Dock matching Camp & Workshop across all stages.
	Breeze.backplate(layer, Art.DOCK_RECT, 0.96)
	layer.add_child(Art.new(stage, shift.d.slots.size()))
	_header()
	# Top-center stylized semi-circular Day/Night Celestial Dial with Pause / > / >> controls (sole speed control)
	celestial_dial = CelestialDial.new()
	celestial_dial.setup("dinner", true, dinner_paused, int(shift.d.speed))
	celestial_dial.pause_toggled.connect(_set_dinner_paused)
	celestial_dial.speed_changed.connect(_set_speed)
	celestial_dial.visible = (stage == "service")
	layer.add_child(celestial_dial)
	match stage:
		"prep": _prep()
		"service": _service()
		"report": _report()
	if stage != "service": boat_slip = BentoArt.tag(layer, shift, _toggle_boat)
	if stage != "service" and Shift.Tasting.available(Game.s):
		var y := 132
		if stage == "report": y = 260 if layer.has_node("ConvoyPost") else 96
		if is_instance_valid(boat_slip): y = int(boat_slip.position.y) + 113
		tray = WildTray.new()
		tray.attach(layer, shift, y, _taste)
	guidance = Hint.new()
	var action := _begin if stage == "prep" else _finish if stage == "report" else Callable()
	guidance.attach(layer, is_instance_valid(signboard), action)
	if stage == "service":
		guidance.visible = false
	_refresh()


func _taste(i:int)->void:
	if not shift.taste(i):
		Sound.fx("deny")
		return
	tray.refresh()
	room.queue_redraw()
	Game.save_game()
	Sound.fx("select")


func _toggle_boat()->void:
	if Shift.Bento.toggle(shift):
		_show_selection()
		room.queue_redraw()
		Sound.fx("select")
		Game.save_game()
	else:Sound.fx("deny")


func _private_menu()->void:
	if is_instance_valid(guestbook) or is_instance_valid(chef_menu) or not Shift.Chef.available(Game.s) or stage=="service":return
	chef_menu=PrivateMenu.new()
	chef_menu.shift=shift
	chef_menu.closed.connect(_close_private)
	UI.place(self,chef_menu,UI.RECT,Control.MOUSE_FILTER_STOP)


func _close_private()->void:
	remove_child(chef_menu)
	chef_menu.queue_free()
	chef_menu=null
	_build()
	Game.save_game()


func _book()->void:
	if is_instance_valid(guestbook) or not Guestbook.Guests.available() or stage=="service":return
	guestbook=Guestbook.new()
	guestbook.closed.connect(_close_book)
	UI.place(self,guestbook,UI.RECT,Control.MOUSE_FILTER_STOP)


func _close_book()->void:
	remove_child(guestbook)
	guestbook.queue_free()
	guestbook=null
	_build()


func handle_back()->bool:
	if is_instance_valid(chef_menu):
		_close_private()
		return true
	if not is_instance_valid(guestbook):return false
	if not guestbook.handle_back():_close_book()
	return true


func _stat(x: int, icon: String, w: int, color: Color, detail: String, fs := 18) -> Label:
	var group := UI.layer(layer, Rect2(x, 12, w, 54))
	UI.icon(group, icon, Vector2(18, 27), 2.35)
	UI.tip(group, detail)
	return UI.label(group, "", Rect2(36, 0, w - 36, 54), fs, color)


static func _figure(label: Label, text: String, maximum: int) -> void:
	if text == label.text:
		return
	label.text = text
	var px := maximum
	while px > 12 and UI.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > label.size.x:
		px -= 1
	label.add_theme_font_size_override("font_size", px)


func _brew_note() -> String:
	if not Game.s.world.has("continent"): return "每招待 3 位食客，可得一份星酵。"
	var fresh: int = shift.d.report.get("local_meals", 0)
	var detail := "每 3 位满意食客配 1 单当日鲜味，可得 1 份星酵。"
	if stage == "prep":
		if Game.local_food_count() == 0:
			detail += "\n今晚没有当日鲜味。带回野生食材或试制当天采到的小吃。"
		else:
			detail += "\n今日带回的食材和小吃共 %d 份。" % Game.local_food_count()
	else:
		detail += "\n当日鲜味已上桌 %d 单。" % fresh
	if Game.local_haul():
		var offer_line := Shift.Forage.offer(Game.s.world.landing_catch)
		if not offer_line.is_empty(): detail += "\n" + offer_line
	var cost := int(shift.d.report.get("style_cost", 0))
	if cost > 0:
		detail += "\n%s营业消耗 %d 星酵，今晚酿得 %d。" % [Shift.Style.LABEL[shift.style_id()], cost, shift.d.report.yeast]
	if shift.d.report.get("deep_brew", 0) > 0:
		detail += "\n深层特餐额外获得 1 份星酵。"
	return detail


func _header() -> void:
	title_back = Breeze.backplate(layer, Rect2(16, 12, 430, 54), 0.94)
	cash_back = Breeze.backplate(layer, Rect2(994, 12, 430, 54), 0.94)
	# Subtle vertical brass hairline dividers matching Camp HUD
	UI.swatch(layer, Rect2(172, 24, 1, 30), Color("8a66424c"))
	UI.swatch(layer, Rect2(314, 24, 1, 30), Color("8a66424c"))
	UI.swatch(layer, Rect2(1084, 24, 1, 30), Color("8a66424c"))
	UI.swatch(layer, Rect2(1318, 24, 1, 30), Color("8a66424c"))

	var ship := str(Game.s.get("ship_name", "胡椒号"))
	var sky := int(Game.s.get("climate", 0))
	var terms := Shift.Weather.caption(sky, shift.d.weather == Shift.Weather.CLEAR, Game.s.get("world", {}).has("continent"))
	var night := _stat(28, "moon", 136, Art.PRINT, ship + "    ·    " + Game.s.planet + "\n" + terms, 18)
	_figure(night, "第 %d 夜" % Game.s.day, 18)
	count = _stat(182, "dinner", 124, Art.PRINT, "满意食客 / 今晚预约\n" + _brew_note(), 18)
	if stage == "service":
		yeast = _stat(324, "yeast", 110, Art.LEAF, "星酵可提炼为燃料。\n" + _brew_note(), 17)
	else:
		var clue_note := "地心情报\n最后一条来自星际旅客。"
		if Game.s.world.has("continent"):
			clue_note = "每晚招待 3 位满意食客。\n第二、三条情报还需上桌 1 单当日鲜味。\n最后一条来自星际旅客。"
		if shift.d.weather != Shift.Weather.CLEAR:
			clue_note += "\n今晚机库停运。回船后可在舰队加装防护。"
		var clues := _stat(324, "signal", 110, Art.LEAF, clue_note, 17)
		clues.text = "%d / 3" % Game.s.clues

	prestige = _stat(1004, "star", 74, Art.PRINT, "餐厅口碑", 18)
	credits = _stat(1094, "coin", 126 if stage == "service" else 214, Breeze.Gold, "星币余额", 18)
	if stage == "service":
		earned = UI.label(layer, "", Rect2(1222, 12, 88, 54), 15, Art.LEAF, UI.RIGHT)
		earned.visible = false
		UI.tip(earned, "今晚营业额，已计入星币。")

	help_key = Tool.new().make(layer, "help", "", Rect2(1328, 20, 38, 38), _menu.bind("help"), "手册   ·   F1")
	pause_key = Tool.new().make(layer, "pause", "", Rect2(1374, 20, 38, 38), _menu.bind("pause"), "暂停   ·   Esc")

	var sn := str(shift.d.get("special_night", Shift.special_night_type(Game.s)))
	if not sn.is_empty() and Shift.SPECIAL_NIGHTS.has(sn):
		var meta: Dictionary = Shift.SPECIAL_NIGHTS[sn]
		var badge := UI.layer(layer, Rect2(1148, 72, 276, 32))
		badge.name = "SpecialNightBadge"
		badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		badge.mouse_filter = Control.MOUSE_FILTER_PASS
		UI.tip(badge, str(meta.title) + "\n" + str(meta.tip))
		var tint: Color = meta.tint
		var txt := L10n.t(str(meta.badge))
		badge.draw.connect(func():
			var r := Rect2(Vector2.ZERO, badge.size)
			var sh := UI.box(Color("1a100748"), Color.TRANSPARENT, 9, 0)
			badge.draw_style_box(sh, Rect2(r.position + Vector2(0, 2), r.size))
			var st := UI.box(Color("f8efd9f2"), tint, 9, 2)
			st.anti_aliasing = true
			badge.draw_style_box(st, r)
			badge.draw_line(Vector2(10, 2.0), Vector2(r.size.x - 10, 2.0), Color("fffaf0aa"), 1.0)
			UI.Cast.item(badge, Vector2(18, r.size.y * 0.5), "star", 1.8)
			var fs := L10n.fit(UI.FONT, txt, r.size.x - 38.0, 14, 11)
			badge.draw_string(UI.FONT, Vector2(31, r.size.y * 0.5 + float(fs) * 0.35).round(), txt, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 38.0, fs, tint)
		)


func _snack() -> void:
	var item := Game.field_offer()
	if not item.has("name"):
		return
	Breeze.backplate(layer, Rect2(16, 72, 348, 42), 0.92, false)
	var group := UI.layer(layer, Rect2(24, 73, 332, 40))
	var dish := TextureRect.new()
	dish.texture = Artwork.texture(item.id)
	dish.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dish.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	UI.place(group, dish, Rect2(2, 3, 34, 34))
	offer = UI.label(group, "", Rect2(42, 0, 214, 40), 16, Art.PRINT)
	_figure(offer, "%s  ×%d" % [item.name, Game.count(item.id)], 16)
	offer_state = UI.label(group, "", Rect2(258, 0, 68, 40), 14, Art.LEAF, UI.RIGHT)


func _menu_page_count() -> int:
	return maxi(1, ceili(float(Shift.DISHES.size()) / float(MENU_PAGE_SIZE)))


func _set_menu_page(next_page: int, play_fx := true) -> void:
	var pages := _menu_page_count()
	var clamped := posmod(next_page, pages)
	if clamped == menu_page and not menu.is_empty():
		_sync_menu_page()
		return
	menu_page = clamped
	_sync_menu_page()
	if play_fx:
		Sound.fx("select")


func _sync_menu_page() -> void:
	var start := menu_page * MENU_PAGE_SIZE
	var end := start + MENU_PAGE_SIZE
	for i in menu.size():
		menu[i].visible = (i >= start and i < end)
	if is_instance_valid(menu_page_lbl):
		menu_page_lbl.queue_redraw()
	if is_instance_valid(menu_prev_btn):
		menu_prev_btn.queue_redraw()
	if is_instance_valid(menu_next_btn):
		menu_next_btn.queue_redraw()


func _prep() -> void:
	_snack()
	var active_idx := maxi(0, Shift.DISHES.find(shift.d.special))
	menu_page = clampi(active_idx / MENU_PAGE_SIZE, 0, _menu_page_count() - 1)
	for i in range(Shift.DISHES.size()):
		var id: String = Shift.DISHES[i]
		var entry := Platter.new()
		entry.setup(layer, id, i % MENU_PAGE_SIZE, shift.servings(id), shift.recipes[id].level > shift.level("stove"), _select.bind(i))
		menu.append(entry)
	if _menu_page_count() > 1:
		menu_prev_btn = Breeze.key(layer, Rect2(944, 598, 36, 30), func(): _set_menu_page(menu_page - 1), "上一页菜单（滚轮翻页）", func(b: Button):
			var hot := b.is_hovered()
			var st := UI.box(Color("fbf2dc") if hot else Color("f1e2c2"), Color("9a520d") if hot else Color("6e4e2d"), 7, 2 if hot else 1)
			st.anti_aliasing = true
			b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
			Breeze.text(b, Vector2(0, 21), "<", 17, Color("9a520d") if hot else Color("2b1b0e"), b.size.x, UI.CENTER, false)
		)
		menu_prev_btn.name = "MenuPagePrev"
		menu_page_lbl = UI.layer(layer, Rect2(984, 598, 86, 30))
		menu_page_lbl.name = "MenuPageLabel"
		menu_page_lbl.draw.connect(func():
			var st := UI.box(Color("f8efd9f2"), Color("6e4e2d"), 7, 1)
			st.anti_aliasing = true
			menu_page_lbl.draw_style_box(st, Rect2(Vector2.ZERO, menu_page_lbl.size))
			var tag := "%d / %d" % [menu_page + 1, _menu_page_count()]
			Breeze.text(menu_page_lbl, Vector2(0, 20), tag, 14, Color("2b1b0e"), menu_page_lbl.size.x, UI.CENTER, false)
		)
		menu_next_btn = Breeze.key(layer, Rect2(1074, 598, 36, 30), func(): _set_menu_page(menu_page + 1), "下一页菜单（滚轮翻页）", func(b: Button):
			var hot := b.is_hovered()
			var st := UI.box(Color("fbf2dc") if hot else Color("f1e2c2"), Color("9a520d") if hot else Color("6e4e2d"), 7, 2 if hot else 1)
			st.anti_aliasing = true
			b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
			Breeze.text(b, Vector2(0, 21), ">", 17, Color("9a520d") if hot else Color("2b1b0e"), b.size.x, UI.CENTER, false)
		)
		menu_next_btn.name = "MenuPageNext"
	_sync_menu_page()
	reserve = Tool.new().make(layer, "policy", "", Rect2(1136, 654, 264, 42), _reserve)
	var caption := "开张" if shift.d.weather == Shift.Weather.CLEAR else "舱内营业"
	var help := "敲铃营业   ·   Enter 或空格\n点击餐单或食客接单，及时奉茶安抚。"
	if shift.d.weather != Shift.Weather.CLEAR:
		help = "机库停运   ·   Enter 或空格\n" + Shift.Weather.caption(shift.d.weather, false)
	open = Tool.new().make(layer, "open", caption, TOOL_AREA, _begin, help)
	_expand_action(open)
	if shift.d.weather != Shift.Weather.CLEAR:
		open.caption.add_theme_font_size_override("font_size", 19)
	if Game.s.world.has("continent"):
		open_help = help
		signboard = Sign.new()
		signboard.setup(layer, shift, _select_style)
		style_warning = UI.label(layer, "", Rect2(1126, 598, 284, 30), 15, Art.OXIDE, UI.CENTER)
	_show_selection()


func _supper_order() -> Dictionary:
	if not Game.s.world.has("atlas"):
		return {}
	var order := Suppers.request(Game.s)
	return order if not order.is_empty() and int(order.get("left", 1)) == 0 else {}


func _description(id: String, index: int) -> String:
	var recipe: Dictionary = shift.recipes[id]
	var source := ""
	var rare:=Shift.specialty(id)
	if not rare.is_empty() and (Game.s.world.has("continent") or shift.specialty_count(id)>0):
		var where: String = Game.item_tip(rare.item).get_slice("。",0) if Shift.SPECIALTIES.has(id) else "当天采回或解谜开箱"
		var n := mini(shift.servings(id),shift.specialty_count(id))
		var selected: bool = shift.d.special == id
		source = "\n%s   ·   %s   ·   %s" % [rare.name,Game.item_name(rare.item),where]
		if not Shift.SPECIALTIES.has(id):
			source+="\n地方菜加价 %d 星币，仅当晚供应。"%rare.extra
		if n>0:
			var regular := shift.servings(id)-n
			source += "\n特制 %d 份" % n
			if regular>0:
				source += "   ·   %s %d 份，每份 %d 星币" % [recipe.name,regular,shift.price(id,selected)]
	var supper := _supper_order()
	if not supper.is_empty() and supper.dish == id:
		var story: Array = Suppers.TALES.LETTERS[int(Game.s.world.district)]
		var gift: Array = Suppers.REWARDS[int(supper.stage)]
		if shift.local_recipe(id):
			source += "\n深井饭盒 · %s正在等这道当日鲜味（回礼：%s ×%d）" % [story[1], Game.item_name(gift[0]), gift[1]]
		else:
			source += "\n深井饭盒 · %s在等这道菜（需当日鲜料才能寄出回信）" % story[1]
	if recipe.level > shift.level("stove"):
		return "%s   ·   炉灶 %d 级解锁" % [recipe.name, recipe.level] + source
	if shift.local_recipe(id):
		source+="\n当日鲜味 · 可换星酵和情报"
		if Shift.SPECIALTIES.has(id) and Game.local_food_count(Shift.SPECIALTIES[id].item)>0:
			source+="\n深层特餐另送 1 份星酵，每晚限一次。"
	if Shift.Chef.available(Game.s) and recipe.level>0:
		if Shift.Market.repeated(Game.s,id) or Shift.Research.discount(Game.s)>0:
			source+="\n库存主菜的服务与远客小费仅收 %d%%。"%roundi(100*Shift.Market.RATE)
		if shift.local_recipe(id):
			source+="\n现采高阶主菜每份小费 +%d，限前三份。"%Shift.Market.PICK
			source+="\n同盘两种鲜料再加 %d，限两份。"%Shift.Market.BLEND
			if Game.s.report.has("signature") and not Shift.Market.repeated(Game.s,id):
				source+=" 换招牌再加 %d。"%Shift.Market.ROTATE
			if Shift.SPECIALTIES.has(id) and Game.local_food_count(Shift.SPECIALTIES[id].item)>0:
				source+="\n首份深层特餐小费 +%d。"%Shift.Market.RARE
	if id==shift.d.get("duo",""):source+="\n双味席第二道，售价按普通份。"
	var needs := PackedStringArray()
	for item in recipe.cost:
		needs.append("%s ×%d（余 %d）" % [Game.item_name(item), recipe.cost[item], Game.count(item)])
	var slot_num := (index % MENU_PAGE_SIZE) + 1
	var action := "选为招牌   ·   %d 或左右键" % slot_num
	if id == "bread":
		return "选择只卖烤饼   ·   %d\n保留仓库食材和全部特色小吃。" % slot_num
	if not shift.servings(id):
		action = "食材不足"
	if recipe.level>0 and Shift.Research.discount(Game.s)>0:
		var terms:="久未采鲜，普通份降价。特制份照常。"
		var posted:="每份 %d 星币   ·   招牌 %d 星币"%[shift.price(id,false),shift.price(id,true)]
		return "\n".join([action,"  ".join(needs),terms,posted,"下潜 %d 米或带回鲜食，返航后恢复原价。"%Game.depth_meters(14)])+source
	return "%s\n%s\n招牌优先供应，售价提高 25%%。" % [action, "  ".join(needs)] + source


func _select_style(id:String)->void:
	if stage!="prep" or not signboard or not shift.select_style(id):return
	_show_selection()
	Sound.fx("select")


func _cycle_style(step:int)->void:
	var ids:=Shift.Style.IDS
	_select_style(ids[posmod(ids.find(shift.style_id())+step,ids.size())])


func _show_selection() -> void:
	BentoArt.refresh(boat_slip,shift)
	if signboard:
		signboard.refresh(shift)
		var issue:=shift.style_issue()
		style_warning.text=issue
		style_warning.visible=not issue.is_empty()
		open.update(open.caption.text,not issue.is_empty())
		UI.tip(open.button,open_help if issue.is_empty() else issue+"\n可切回常规营业。")
		count.text="0 / %d"%shift.guest_total()
	var supper := _supper_order()
	for i in range(menu.size()):
		var entry := menu[i]
		var selected: bool = entry.id == shift.d.special
		var portions := mini(shift.servings(entry.id),shift.specialty_count(entry.id))
		var is_supper: bool = not supper.is_empty() and supper.dish == entry.id
		entry.select(selected, shift.price(entry.id,selected,portions>0), Shift.specialty(entry.id), portions, is_supper, is_supper and shift.local_recipe(entry.id), shift.d.get("duo","")==entry.id)
		UI.tip(entry.button, _description(entry.id, i))
	var plain: bool = shift.d.special == "bread"
	var keep := shift.keep_snacks_on_bread()
	if plain:
		var paired := offer != null and not keep
		reserve.update("搭配小吃" if paired else "只卖烤饼", offer == null, paired)
		var mode := "每份烤饼搭配一份小吃，售完为止。" if paired else "保留全部食材和小吃。"
		UI.tip(reserve.button, "切换小吃   ·   R\n" + mode if offer else "保留全部食材。")
	else:
		var second:=shift.companion()
		var pair:bool=shift.d.has("duo")
		var policy:="改卖烤饼" if keep else "自动换菜"
		var mode := "招牌售罄后只卖烤饼，保留剩余食材和小吃。" if keep else "招牌售罄后仍供应其他菜和小吃。"
		if not second.is_empty():
			if pair:
				policy="双味席"
				mode="首客吃招牌，次客吃"+Game.item_name(second)+"。随后照常供应。"
			else:mode+="\n可切换双味席，次客点"+Game.item_name(second)+"。"
			mode+="\n两道主菜都用上今日鲜料，另赏 %d 星币。"%Shift.Market.PAIR
		elif Shift.Chef.available(Game.s):
			mode+="\n一级炉灶可开双味席。需两道主料互不冲突的当日鲜菜。"
		reserve.update(policy,false,not keep)
		UI.tip(reserve.button, "切换备选菜单   ·   R\n" + mode)
	if offer:
		var caption := "供应"
		var tip := "每位食客搭配一份小吃，优先供应售价最高的一款。"
		if Game.s.world.has("continent"):
			tip="优先供应今天采收并试制的小吃，同类按售价排序。"
		if keep:
			caption = "保留" if plain else "仅招牌"
			tip = "今晚保留全部小吃。" if plain else "仅为招牌菜搭配小吃，改卖烤饼时保留剩余小吃。"
		offer_state.text = caption
		offer_state.add_theme_color_override("font_color", Breeze.Gold if keep else Art.LEAF)
		offer.modulate = Color(1, 1, 1, 0.55) if plain and keep else Color.WHITE
		UI.tip(offer.get_parent(), tip)


func _select(index: int) -> void:
	if stage != "prep" or index < 0 or index >= Shift.DISHES.size():
		return
	var booked:=shift.d.has("private_order")
	if shift.select(Shift.DISHES[index]):
		menu_page = clampi(index / MENU_PAGE_SIZE, 0, _menu_page_count() - 1)
		if booked and not shift.d.has("private_order"):_build()
		else:
			_sync_menu_page()
			_show_selection()
		Sound.fx("select")
	else:
		Sound.fx("deny")


func _cycle(step: int) -> void:
	var index := Shift.DISHES.find(shift.d.special)
	# Wrapping onto the same fallback is not a manual bread-only choice.
	for i in range(Shift.DISHES.size() - 1):
		index = posmod(index + step, Shift.DISHES.size())
		if shift.servings(Shift.DISHES[index]) > 0:
			_select(index)
			return


func _reserve() -> void:
	if not reserve.button.disabled:
		shift.toggle_policy()
		_show_selection()


func _begin() -> void:
	if stage != "prep":
		return
	if not shift.begin(room.docking_delay()):
		_show_selection()
		Sound.fx("deny")
		return
	_build()
	Game.save_game()


func _service() -> void:
	# Unified parchment-and-brass Right Kitchen Console (Rect2(1124, 646, 288, 140))
	var status_layer := UI.layer(layer, Art.CONSOLE_RECT)
	status_layer.name = "ServiceProgress"
	status_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	status_layer.draw.connect(func():
		var r := Rect2(Vector2.ZERO, status_layer.size)
		var card_st := UI.box(Color("f6ebd2cc"), Color("9d774788"), 9, 1)
		card_st.anti_aliasing = true
		status_layer.draw_style_box(card_st, r)
		status_layer.draw_line(Vector2(10, 2.0), Vector2(r.size.x - 10.0, 2.0), Color("fffaf0aa"), 1.0)

		var rep: Dictionary = shift.d.report
		var served_n: int = int(rep.get("served", 0))
		var lost_n: int = int(rep.get("lost", 0))
		var earned_amt: int = int(rep.get("earned", 0))
		var done: int = served_n + lost_n
		var tot: int = maxi(1, shift.guest_total())
		var pct := clampf(float(done) / float(tot), 0.0, 1.0)

		# Row 1: status dot + "营业中 · 3 / 6" (or "已暂停 · 3 / 6") + clean brass-rimmed gauge
		var dot_col := Art.OXIDE if dinner_paused else Art.LEAF
		status_layer.draw_circle(Vector2(20, 21), 5.0, dot_col)
		if not dinner_paused:
			var pulse := 0.5 + 0.5 * sin(room.t * 4.5) if Game.settings.motion else 0.7
			status_layer.draw_circle(Vector2(20, 21), 7.5, Color(dot_col, 0.22 * pulse))
		var status_word := L10n.t("已暂停") if dinner_paused else L10n.t("营业中")
		var row1 := "%s · %d / %d" % [status_word, served_n, tot]
		var r1_fs := L10n.fit(UI.FONT, row1, 180.0, 16, 13)
		status_layer.draw_string(UI.FONT, Vector2(32, 27), row1, HORIZONTAL_ALIGNMENT_LEFT, 180.0, r1_fs, Art.OXIDE if dinner_paused else Art.PRINT)
		var right_tag := (L10n.t("流失 %d") % lost_n) if lost_n > 0 else ("%d%%" % roundi(pct * 100.0))
		status_layer.draw_string(UI.FONT, Vector2(204, 26), right_tag, UI.RIGHT, 72.0, 13, Art.OXIDE if lost_n > 0 else Art.BROWN)

		var bar := Rect2(12, 37, 264, 10)
		var track_st := UI.box(Color("e2d2b4"), Color("8a6234aa"), 5, 1)
		track_st.anti_aliasing = true
		status_layer.draw_style_box(track_st, bar)
		var inner_w := (bar.size.x - 2.0) * pct
		if inner_w > 2.0:
			var fill_col := Color("c98628") if dinner_paused else Color("1d7f70")
			status_layer.draw_style_box(UI.box(fill_col, Color.TRANSPARENT, 4, 0), Rect2(bar.position.x + 1.0, bar.position.y + 1.0, inner_w, bar.size.y - 2.0))

		# Row 2: Coin icon + "本晚 +128" + live chef state badge
		UI.Cast.item(status_layer, Vector2(21, 69), "coin", 1.85)
		var earn_txt := L10n.t("本晚 +%d") % earned_amt
		var e_fs := L10n.fit(UI.FONT, earn_txt, 104.0, 15, 12)
		status_layer.draw_string(UI.FONT, Vector2(34, 74), earn_txt, HORIZONTAL_ALIGNMENT_LEFT, 104.0, e_fs, Breeze.Gold)

		var chef_busy := shift.active("chef") != -1
		var has_wait := shift.urgent() != -1
		var badge_txt := L10n.t("烹制中...") if chef_busy else (L10n.t("主厨待命 · 点击接单") if has_wait else L10n.t("等待食客入座"))
		var b_bg := Color("f6e0cc") if chef_busy else (Color("f8dfa2") if has_wait else Color("ece0c6"))
		var b_rim := Color("b85a2c") if chef_busy else (Color("b5731a") if has_wait else Color("9e815c"))
		var b_fg := Color("8a3816") if chef_busy else (Color("5a3208") if has_wait else Color("6b5036"))
		if has_wait and not chef_busy and Game.settings.motion:
			var bp := 0.5 + 0.5 * sin(room.t * 5.0)
			b_bg = b_bg.lerp(Color("ffefb8"), bp * 0.45)
		var badge_r := Rect2(138, 56, 138, 25)
		var b_st := UI.box(b_bg, b_rim, 6, 1)
		b_st.anti_aliasing = true
		status_layer.draw_style_box(b_st, badge_r)
		var b_fs := L10n.fit(UI.FONT, badge_txt, badge_r.size.x - 10.0, 12, 10)
		status_layer.draw_string(UI.FONT, Vector2(badge_r.position.x + 5.0, badge_r.position.y + 17.0), badge_txt, UI.CENTER, badge_r.size.x - 10.0, b_fs, b_fg)
	)

	# Row 3: Two equal-width brass-rimmed parchment buttons (奉茶 [T] ×N and 急单 [Space])
	tea_btn = Breeze.key(layer, Rect2(1136, 738, 128, 38), _tea, "奉茶安抚等待中的食客   ·   T", func(b: Button):
		var hot := b.is_hovered() and not b.disabled
		var pressed := b.button_pressed and not b.disabled
		var bg := Color("e6dcc8") if b.disabled else (Color("c4ddd5") if pressed else (Color("dcefe9") if hot else Color("e8f3ee")))
		var rim := Color("a69578") if b.disabled else (Color("16695e") if hot else Color("2a7a6d"))
		var st := UI.box(bg, rim, 8, 2 if hot else 1, 1 if pressed else 2)
		st.anti_aliasing = true
		b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
		if not b.disabled and not pressed:
			b.draw_line(Vector2(8, 2.0), Vector2(b.size.x - 8.0, 2.0), Color("ffffff99"), 1.0)
		var fg := Color("8b7860") if b.disabled else Color("14544c")
		var label_t := L10n.t("奉茶 [T] ×%d") % int(shift.d.tea)
		var dy := 1.0 if pressed else 0.0
		Breeze.text(b, Vector2(4, 24 + dy), label_t, 14, fg, b.size.x - 8.0, UI.CENTER, false)
	)
	tea_btn.name = "TeaButton"

	rush_btn = Breeze.key(layer, Rect2(1272, 738, 128, 38), _choose.bind(-1), "立即接取最急的订单   ·   Space", func(b: Button):
		var hot := b.is_hovered() and not b.disabled
		var pressed := b.button_pressed and not b.disabled
		var bg := Color("e6dcc8") if b.disabled else (Color("d29738") if pressed else (Color("f8cc70") if hot else Color("ecc062")))
		var rim := Color("a69578") if b.disabled else (Color("7a440c") if hot else Color("9e5f16"))
		var st := UI.box(bg, rim, 8, 2 if hot else 1, 1 if pressed else 2)
		st.anti_aliasing = true
		b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
		if not b.disabled and not pressed:
			b.draw_line(Vector2(8, 2.0), Vector2(b.size.x - 8.0, 2.0), Color("fff7dca8"), 1.0)
		var fg := Color("8b7860") if b.disabled else Color("2b1606")
		var label_r := L10n.t("急单 [Space]")
		var dy := 1.0 if pressed else 0.0
		Breeze.text(b, Vector2(4, 24 + dy), label_r, 14, fg, b.size.x - 8.0, UI.CENTER, false)
	)
	rush_btn.name = "RushButton"

	# Clickable order tickets + clickable seated guests
	for i in range(shift.d.slots.size()):
		var card := Ticket.new()
		card.setup(layer, i, shift.d.slots.size(), _choose.bind(i))
		card.button.mouse_entered.connect(_on_seat_hover.bind(i, true))
		card.button.mouse_exited.connect(_on_seat_hover.bind(i, false))
		cards.append(card)
		var seat_rect := room.guest_hit_rect(i)
		var sb := UI.button(layer, "", seat_rect, _choose.bind(i), "bare")
		sb.name = "GuestSeat_%d" % (i + 1)
		sb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sb.disabled = true
		sb.mouse_entered.connect(_on_seat_hover.bind(i, true))
		sb.mouse_exited.connect(_on_seat_hover.bind(i, false))
		seat_buttons.append(sb)
		var tag_pos := room._stage_pt(room._seat_x1120(i), 516.0).round()
		var tag := UI.label(layer, str(i + 1), Rect2(tag_pos - Vector2(11, 10), Vector2(22, 20)), 13, Color("fff3d6"), UI.CENTER)
		seat_tags.append(Art.soft(tag, 0.9))
		var pay_pos: Vector2 = room._stage_pt(room._seat_x1120(i), 330.0)
		pay_bases.append(pay_pos.y)
		var amount := UI.label(layer, "", Rect2(pay_pos - Vector2(36, 15), Vector2(72, 30)), 20, Art.BRIGHT, UI.CENTER)
		payments.append(Art.soft(amount, 0.92))


func _on_seat_hover(i: int, inside: bool) -> void:
	if inside:
		room.focus_index = i
	elif room.focus_index == i:
		room.focus_index = -1
	if i >= 0 and i < cards.size():
		var guest: Dictionary = shift.d.slots[i]
		cards[i].refresh(guest, shift.d.ticket == i, guest.get("dish", "") == shift.d.special, room.focus_index == i, room.t)
	room.queue_redraw()


func _menu(page: String) -> void:
	Game.menu_requested.emit(page)


func _leaving() -> bool:
	return stage == "service" and shift.d.report.served + shift.d.report.lost >= shift.d.report.total


func _choose(index := -1) -> void:
	if stage != "service":
		return
	if shift.choose(index):
		Sound.fx("select")
		_refresh()
	else:
		Sound.fx("deny")


func _tea() -> void:
	if stage != "service":
		return
	if shift.tea():
		_refresh()
	else:
		Sound.fx("deny")


func _set_dinner_paused(paused: bool) -> void:
	dinner_paused = paused
	if is_instance_valid(celestial_dial):
		celestial_dial.set_state(dinner_paused, int(shift.d.speed))
	var pb := layer.get_node_or_null("ServiceProgress")
	if pb:
		pb.queue_redraw()


func _set_speed(rate: int) -> void:
	var clamped := 2 if rate >= 2 else 1
	shift.d.speed = clamped
	dinner_paused = false
	if is_instance_valid(celestial_dial):
		celestial_dial.set_state(false, clamped)
	Sound.fx("select")
	_refresh()


func _speed() -> void:
	_set_speed(2 if int(shift.d.speed) == 1 else 1)


func _orders() -> void:
	var hovered := -1
	for i in range(cards.size()):
		if (i < seat_buttons.size() and seat_buttons[i].is_hovered() and not seat_buttons[i].disabled) or (cards[i].button.is_hovered() and not cards[i].button.disabled):
			hovered = i
			break
	room.focus_index = hovered
	for i in range(cards.size()):
		var guest: Dictionary = shift.d.slots[i]
		var waiting: bool = guest.get("state") == "wait"
		var brawling: bool = guest.get("state") in ["brawl", "mad"]
		cards[i].refresh(guest, shift.d.ticket == i, guest.get("dish", "") == shift.d.special, hovered == i, room.t)
		if i < seat_buttons.size():
			var sb := seat_buttons[i]
			sb.disabled = not waiting
			sb.mouse_filter = Control.MOUSE_FILTER_STOP if waiting else Control.MOUSE_FILTER_IGNORE
			sb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if waiting else Control.CURSOR_ARROW
			if waiting:
				var tip := "%02d 桌 %s · %s（点击接单）" % [i + 1, Shift.GUESTS[guest.kind][0], Shift.dish_name(str(guest.dish), str(guest.get("ingredient", "")))]
				if Game.settings.hints and sb.tooltip_text != tip:
					sb.tooltip_text = tip
			elif not sb.tooltip_text.is_empty():
				sb.tooltip_text = ""
		seat_tags[i].visible = not guest.is_empty()
		seat_tags[i].modulate = Color("ff6752") if brawling else (Color("ffcf68") if waiting else Color("d8c39b99"))
		payments[i].visible = guest.get("state") == "eat"
		if payments[i].visible:
			_figure(payments[i], "+%d" % guest.paid, 20)
			var base_y: float = pay_bases[i] if i < pay_bases.size() else room._stage_pt(room._seat_x1120(i), 330.0).y
			payments[i].position.y = base_y - roundf(minf(1.0, float(guest.time)) * 20.0)
			if guest.get("courier", false):
				payments[i].position.y = maxf(240.0, payments[i].position.y - 34.0)
	if is_instance_valid(tea_btn):
		var can_tea: bool = int(shift.d.tea) > 0 and shift.urgent() != -1
		tea_btn.disabled = not can_tea
		tea_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_tea else Control.CURSOR_ARROW
		tea_btn.queue_redraw()
	if is_instance_valid(rush_btn):
		var can_rush: bool = shift.urgent() != -1 and (shift.active("chef") == -1 or int(shift.d.ticket) < 0)
		rush_btn.disabled = not can_rush
		rush_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_rush else Control.CURSOR_ARROW
		rush_btn.queue_redraw()


func _report() -> void:
	var r: Dictionary = shift.d.report
	var route := Shift.Letter.today(Game.s)
	if route.has("note"): Post.new().hang(layer, route)
	var perfect: bool = r.served == r.total and int(r.get("riots", 0)) == 0
	var snacks := int(r.get("bonus_dishes", 0))
	var extra := int(r.get("rare_sales", 0)) + int(r.get("course_surcharge", 0))
	var kit := int(r.get("kit_bonus", 0))
	var craft := int(r.get("research_tips", 0))
	var tasting := int(r.get("table_bonus", 0))
	var has_bonus := snacks > 0 or extra > 0 or kit > 0 or craft > 0 or tasting > 0

	# Column 1: Revenue (x=54..366, y=650..780)
	UI.label(layer, "今晚入账", Rect2(54, 654, 140, 28), 16, Art.BROWN)
	Marks.stamp(layer, "满堂彩" if perfect else "已结账", Rect2(256, 652, 102, 32))
	UI.icon(layer, "coin", Vector2(72, 706), 3.0)
	var sum := UI.label(layer, "", Rect2(98, 680, 258, 50), 28, Art.PRINT)
	_figure(sum, "+%d" % r.earned, 28)
	var summary := UI.label(layer, "", Rect2(54, 728 if has_bonus else 740, 310, 26), 15, Art.BROWN)
	_figure(summary, "菜金 %d   ·   小费 %d" % [r.base, r.tips], 15)
	if has_bonus:
		bonus_line = UI.label(layer, "", Rect2(54, 754, 310, 24), 13, Art.LEAF)
		var snack_total := int(r.get("bonus_sales", 0))
		var caption := "含小吃 %d 份  +%d" % [snacks, snack_total]
		if extra > 0:
			caption = "小吃 +%d  特制 +%d" % [snack_total, extra] if snacks else "含特制加价 +%d" % extra
		var sold := PackedStringArray()
		if r.has("course"):
			sold.append(Shift.Chef.title(Game.s, Shift.Chef.IDS.find(r.course)) + "  私房菜金 +" + str(r.course_surcharge))
		if kit > 0:
			caption = "%s +%d" % [r.kit_name, kit]
			if snacks or extra: caption += "  菜品加价 +%d" % (snack_total + extra)
			sold.append("%s  +%d  已计入小费" % [r.kit_name, kit])
		if craft > 0:
			caption = "%s +%d" % [r.research_name, craft]
			if kit: caption += "  %s +%d" % [r.kit_name, kit]
			elif snacks or extra: caption += "  菜品加价 +%d" % (snack_total + extra)
			sold.append("%s   %d 单  +%d  已计入小费" % [r.research_name, r.research_orders, craft])
			if snacks or extra: sold.append("小吃 +%d    特制 +%d" % [snack_total, extra])
		if tasting > 0:
			sold.append("风味小费合计 +%d" % tasting)
			sold.append(Shift.Market.receipt(r))
			if not craft and not kit:
				caption = "风味小费 +%d" % tasting
				if snacks or extra: caption += "  菜品加价 +%d" % (snack_total + extra)
		_figure(bonus_line, caption, 13)
		for id in r.get("specialties", {}):
			var rare := Shift.specialty(id)
			if not rare.is_empty():
				sold.append("%s  ×%d" % [rare.name, r.specialties[id]])
		for id in r.get("garnishes", {}):
			sold.append("%s  ×%d" % [Game.item_name(id), r.garnishes[id]])
		if not sold.is_empty():
			UI.tip(bonus_line, "\n".join(sold))

	# Column 2: Key night metrics (x=392..546, y=654..774)
	var numbers := ["%d / %d" % [r.served, r.total], "%+d" % r.rep_delta, "%+d" % r.yeast]
	if Game.s.world.has("continent") and r.get("style", "normal") in ["chef", "rush"]:
		numbers[2] = "%+d" % (int(r.yeast) - int(r.get("style_cost", 0)))
		signboard = Sign.new()
		signboard.setup(layer, shift, Callable())
	var notes := ["满意食客 %d 位，流失 %d 位。" % [r.served, r.lost], "口碑变化", _brew_note()]
	for i in 3:
		var group := UI.layer(layer, Rect2(392, 656 + 40 * i, 154, 34))
		UI.icon(group, ["heart", "star", "yeast"][i], Vector2(18, 17), 2.2)
		UI.label(group, numbers[i], Rect2(38, 0, 112, 34), 18, Art.PRINT)
		UI.tip(group, notes[i])

	# Column 3: Highlights, consumed stock, security/quest outcome (x=576..1098)
	_notes(r)

	# Right Checkout Console (Rect2(1124, 646, 288, 140))
	var m5 := _m5_receipt(r)
	var has_banners := bool(r.market) or not m5.is_empty()
	if r.market and not m5.is_empty():
		var trade := UI.layer(layer, Rect2(1136, 650, 264, 24))
		UI.icon(trade, "fuel", Vector2(14, 12), 1.65)
		UI.label(trade, "明早黑市", Rect2(30, 0, 232, 24), 14, Breeze.Gold)
		UI.tip(trade, "灰帽商人将在西侧神秘商人处限量出售燃料。")
		var banner := UI.layer(layer, Rect2(1136, 676, 264, 24))
		banner.name = "ShoreReceipt"
		UI.icon(banner, m5.icon, Vector2(14, 12), 1.65)
		var heading := UI.label(banner, "", Rect2(30, 0, 232, 24), 14, m5.color)
		_figure(heading, m5.title, 14)
		UI.tip(banner, m5.tip)
	elif r.market:
		var trade := UI.layer(layer, Rect2(1136, 658, 264, 34))
		UI.icon(trade, "fuel", Vector2(20, 17), 2.0)
		UI.label(trade, "明早黑市", Rect2(40, 0, 220, 34), 16, Breeze.Gold)
		UI.tip(trade, "灰帽商人将在西侧神秘商人处限量出售燃料。")
	elif not m5.is_empty():
		var banner := UI.layer(layer, Rect2(1136, 658, 264, 34))
		banner.name = "ShoreReceipt"
		UI.icon(banner, m5.icon, Vector2(20, 17), 2.0)
		var heading := UI.label(banner, "", Rect2(40, 0, 220, 34), 15, m5.color)
		_figure(heading, m5.title, 15)
		UI.tip(banner, m5.tip)

	var close_rect := TOOL_AREA if has_banners else Rect2(1136, 670, 264, 92)
	checkout = Tool.new().make(layer, "close", "收摊", close_rect, _finish, "进入第 %d 天  Enter" % (int(Game.s.day) + 1))
	_expand_action(checkout)


func _expand_action(tool: Tool) -> void:
	tool.button.position = Vector2.ZERO
	tool.button.size = tool.size


func _m5_receipt(r: Dictionary) -> Dictionary:
	var s := Game.s
	var w: Dictionary = s.world
	if not w.has("atlas"):
		return {}
	var D = Game.Districts
	var notes := PackedStringArray()
	var title := ""
	var short := ""
	var icon := "signal"
	var color := Art.LEAF
	# Check if tonight delivers a Shore Suppers family letter.
	if w.atlas.has("kitchen") and Game.local_haul():
		var order := Suppers.request(s)
		if not order.is_empty() and int(order.left) == 0 and int(r.get("local_dishes", {}).get(order.dish, 0)) >= 1:
			var j := int(order.stage)
			var story: Array = Suppers.TALES.LETTERS[int(w.district)]
			var gift: Array = Suppers.REWARDS[j]
			title = "深井来信  %s" % story[0]
			short = "深井来信"
			icon = gift[0]
			color = Breeze.Gold
			notes.append("%s来信（第 %d / 4 封）回礼 %s ×%d" % [story[1], j + 1, Game.item_name(gift[0]), gift[1]])
	var preview: Dictionary = D.supper_preview(s, r, Game.local_haul())
	if preview.upgraded:
		var tier: int = preview.scan.tier
		var label: String = ["", "信标点亮", "工坊复苏", "全境修复"][tier]
		var place: String = D.NAMES[w.district] + "  " + label
		if title.is_empty():
			title = place
			short = label
			icon = "signal" if tier == 1 else ("chip" if tier == 2 else "carapace")
			color = Art.LEAF if tier == 1 else Breeze.Gold
		for id in preview.rewards:
			place += "  %s ×%d" % [Game.item_name(id), preview.rewards[id]]
		notes.append(place + "（收摊后结算）")
	if notes.is_empty():
		return {}
	return {"title": title, "short": short, "icon": icon, "color": color, "tip": "\n".join(notes)}


func _notes(r: Dictionary) -> void:
	var note := UI.layer(layer, Rect2(576, 650, 520, 46))
	if r.clue > 0:
		var who: String = Shift.GUESTS[shift.d.informant][0]
		var clue := Game.clue_text(int(r.clue))
		var message := clue
		if int(r.clue) == 2 and "·" in clue:
			who += "  " + clue.get_slice("·", 0).strip_edges()
			message = clue.get_slice("·", 1).strip_edges()
		UI.icon(note, "signal", Vector2(14, 14), 1.9)
		var speaker := UI.label(note, "", Rect2(32, 0, 340, 22), 15, Art.OXIDE)
		_figure(speaker, who, 15)
		UI.label(note, "%d / 3" % r.clue, Rect2(390, 0, 120, 22), 15, Art.OXIDE, UI.RIGHT)
		var detail := UI.label(note, "", Rect2(2, 22, 514, 24), 14, Art.PRINT)
		_figure(detail, message.get_slice("。", 0) + "。", 14)
		UI.tip(note, clue)
	else:
		var best := ""
		for id in r.dishes:
			if best.is_empty() or r.dishes[id] > r.dishes[best]:
				best = id
		if best.is_empty():
			UI.label(note, "今夜无客用餐", Rect2(6, 10, 320, 26), 16, Art.BROWN)
		else:
			UI.icon(note, best, Vector2(24, 23), 3.1)
			UI.label(note, "本夜最畅销", Rect2(56, 2, 290, 18), 13, Art.BROWN)
			UI.label(note, "%s  ×%d" % [Game.item_name(best), r.dishes[best]], Rect2(56, 20, 420, 24), 16, Art.PRINT)
		UI.tip(note, "每晚至少招待三位客人可获得一条情报。\n最后一条需要招待星际客人。")

	# Consumed ingredients summary cleanly above the dashed separator
	var consumed: Dictionary = r.get("consumed", {})
	var spent_parts := PackedStringArray()
	for cid in consumed:
		spent_parts.append("%s×%d" % [Game.item_name(str(cid)), int(consumed[cid])])
	var spent_line := "消耗食材：" + ("  ".join(spent_parts) if not spent_parts.is_empty() else "无（应急烤饼）")
	var spent_lbl := UI.label(layer, "", Rect2(576, 696, 520, 20), 13, Art.OXIDE)
	_figure(spent_lbl, spent_line, 13)
	UI.tip(spent_lbl, "本场经营实际消耗的仓库与野生食材：\n" + ("\n".join(spent_parts) if not spent_parts.is_empty() else "无"))

	# Security / brawl outcome OR active quest strip cleanly below dashed separator
	var task := UI.layer(layer, Rect2(576, 728, 520, 44))
	var riots := int(r.get("riots", 0))
	var saves := int(r.get("interventions", 0))
	var brawl_loss := int(r.get("brawl_loss", 0))
	var stolen: Dictionary = r.get("stolen", {})
	if riots > 0:
		UI.icon(task, "guard", Vector2(16, 22), 2.1)
		var loss_txt := "闹事 %d 次" % riots
		if brawl_loss > 0:
			loss_txt += " · 损失 -%d 星币" % brawl_loss
		if not stolen.is_empty():
			var lost_names := PackedStringArray()
			for sid in stolen:
				lost_names.append("%s×%d" % [Game.item_name(str(sid)), int(stolen[sid])])
			loss_txt += " · 遗失 " + " ".join(lost_names)
		if saves > 0:
			loss_txt += " · 保安平息 ×%d" % saves
		var warn := UI.label(task, "", Rect2(38, 4, 476, 36), 15, Art.OXIDE)
		_figure(warn, loss_txt, 15)
		UI.tip(task, "超时未接单或醉汉闹事会导致口碑下降与营收损失。在「餐厅」雇佣或升级保安可平息骚乱。")
	elif saves > 0:
		UI.icon(task, "guard", Vector2(16, 22), 2.1)
		var ok_lbl := UI.label(task, "保安平息闹事 ×%d（零损失）" % saves, Rect2(38, 4, 476, 36), 15, Art.LEAF)
		UI.tip(ok_lbl, "保安成功拦下闹事客人，保住了营业额与仓库道具。")
	elif not Game.s.quest.is_empty():
		var q: Dictionary = Game.s.quest
		UI.icon(task, q.item, Vector2(16, 22), 2.1)
		var title := "新委托" if r.quest else "委托"
		var task_name := UI.label(task, "", Rect2(38, 4, 340, 36), 15, Art.PRINT)
		_figure(task_name, "%s  %s ×%d" % [title, Game.item_name(q.item), q.qty], 15)
		UI.icon(task, "coin", Vector2(400, 22), 1.8)
		var reward := UI.label(task, "", Rect2(418, 4, 92, 36), 16, Art.BROWN)
		_figure(reward, "+%d" % q.reward, 16)
		UI.tip(task, q.client + "  " + Game.quest_text())
	else:
		UI.label(task, "流失 %d 位" % r.lost, Rect2(6, 4, 360, 36), 15, Art.BROWN)


func _finish() -> void:
	if closing or stage != "report":
		return
	closing = true
	Game.finish_dinner(shift.d.report)


func _cue(event: String, seat: int, line: String) -> void:
	if event == "guard" and seat >= 0:
		room.trigger_guard(seat)
	if CUES.has(event):
		var pan := 0.0
		if seat >= 0:
			pan = (room.seat(seat).x - 720) / 720.0
		elif event in ["hatch", "latch", "lift"]:
			pan = -0.65
		Sound.fx(CUES[event], pan)
	if line.is_empty() or seat < 0 or stage != "service":
		return
	if speech_left > -0.8 and not event in ["angry", "guard", "clue"] and not shift.d.slots[seat].get("courier", false):
		return
	if is_instance_valid(speech):
		speech.queue_free()
	speech = Marks.bubble(layer, line, room.seat(seat).x)
	speech_left = 1.85


func _till(report: Dictionary) -> void:
	var total := str(Game.s.credits)
	var sales := "(+%d)" % report.earned if earned and report.earned > 0 else ""
	if credits.text == total and (not earned or earned.text == sales):
		return
	if earned:
		earned.visible = not sales.is_empty()
		_figure(earned, sales, 15)
		var sw := UI.FONT.get_string_size(sales, HORIZONTAL_ALIGNMENT_LEFT, -1, earned.get_theme_font_size("font_size")).x if earned.visible else 0.0
		earned.position.x = 1308.0 - maxf(36.0, sw + 4.0)
		earned.size.x = maxf(36.0, sw + 4.0)
	var money := credits.get_parent() as Control
	var max_w := (earned.position.x - 1098.0) if (earned and earned.visible) else 214.0
	money.size.x = maxf(96.0, max_w)
	credits.size.x = maxf(54.0, money.size.x - 36.0)
	_figure(credits, total, 18)


func _refresh() -> void:
	prestige.text = str(Game.s.rep)
	var r: Dictionary = shift.d.report
	_till(r)
	var tally := "%d / %d" % [r.served, shift.guest_total()]
	if stage == "service" and count.text != tally and Game.s.world.has("continent"):
		UI.tip(count.get_parent(), "满意食客 / 今晚预约\n" + _brew_note())
		UI.tip(yeast.get_parent(), "星酵可提炼为燃料。\n" + _brew_note())
	count.text = tally
	if stage == "service":
		yeast.text = "+%d" % r.yeast
		_orders()
		var pb := layer.get_node_or_null("ServiceProgress")
		if pb:
			pb.queue_redraw()
	if stage != "service":
		guidance.update(stage, shift, _leaving())


func _process(delta: float) -> void:
	if closing or is_queued_for_deletion():
		return
	if Game.settings.hints != hints:
		# Replacing a pressed Button loses its matching release.
		hints = Game.settings.hints
		UI.refresh_hints(layer)
		_refresh()
	if stage != "service":
		guidance.advance(delta, stage, shift, _leaving())
	if dinner_paused:
		return
	var elapsed := minf(delta, 0.12) * (float(shift.d.speed) if stage == "service" else 1.0)
	stage_time += elapsed
	room.animate(elapsed)
	if stage != "service":
		return
	speech_left -= elapsed
	if is_instance_valid(speech):
		if speech_left <= 0:
			speech.queue_free()
			speech = null
		elif Game.settings.motion:
			speech.modulate.a = minf(1.0, speech_left * 5.0)
	shift.advance(elapsed)
	if shift.d.stage != stage:
		_build()
		Game.save_game()
	else:
		redraw_time += elapsed
		if redraw_time > 0.05:
			redraw_time = 0.0
			_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if closing or is_queued_for_deletion():
		return
	if stage == "prep" and event is InputEventMouseButton and event.pressed and not is_instance_valid(guestbook) and not is_instance_valid(chef_menu):
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_menu_page(menu_page - 1)
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_menu_page(menu_page + 1)
			get_viewport().set_input_as_handled()
			return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key: int = event.keycode
	if is_instance_valid(guestbook): return
	if is_instance_valid(chef_menu):
		get_viewport().set_input_as_handled()
		chef_menu.key_pressed(key)
		return
	if is_instance_valid(tray) and key in Shift.Tasting.KEYS:
		var taste := Shift.Tasting.KEYS.find(key)
		if not tray.menu.has(taste): return
		_taste(taste)
		get_viewport().set_input_as_handled()
		return
	var num := NUMBERS.find(key)
	match stage:
		"prep":
			if num >= 0:
				var idx := menu_page * MENU_PAGE_SIZE + num
				if idx < Shift.DISHES.size():
					_select(idx)
			elif key == KEY_B and is_instance_valid(boat_slip): _toggle_boat()
			elif key in [KEY_LEFT, KEY_A]: _cycle(-1)
			elif key in [KEY_RIGHT, KEY_D]: _cycle(1)
			elif key == KEY_PAGEUP: _set_menu_page(menu_page - 1)
			elif key == KEY_PAGEDOWN: _set_menu_page(menu_page + 1)
			elif key == KEY_R: _reserve()
			elif signboard and key in [KEY_Q, KEY_E]: _cycle_style(-1 if key == KEY_Q else 1)
			elif key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]: _begin()
			else: return
		"service":
			if num >= 0 and num < shift.d.slots.size(): _choose(num)
			elif key == KEY_SPACE: _choose(-1)
			elif key == KEY_T: _tea()
			elif key == KEY_P: _set_dinner_paused(not dinner_paused)
			elif key == KEY_X: _speed()
			else: return
		"report":
			if key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]: _finish()
			else: return
	get_viewport().set_input_as_handled()
