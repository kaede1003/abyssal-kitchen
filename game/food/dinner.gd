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
const CHECKOUT:=Rect2(1121,665,303,130)
const TOOL_AREA:=Rect2(1141,679,250,99)
const Tool = preload("res://game/food/utensil.gd")
const Sign = preload("res://game/food/style_sign.gd")
const Suppers = preload("res://game/core/shore_suppers.gd")
const SERVICE_CARD_TEX: Texture2D = preload("res://game/art/v23/ui/diner_service_card.png")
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
var guidance:Hint
var checkout: Tool
var serve: Tool
var tea: Tool
var speed: Tool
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
	celestial_dial = null
	room.focus_index = -1
	speech = null
	speech_left = 0.0
	payments.clear()
	UI.clear(layer)
	earned = null
	offer = null
	offer_state = null
	bonus_line = null
	signboard = null
	boat_slip = null
	tray = null
	style_warning = null
	# Single surfaces per group keep distant climate effects clear of the HUD.
	Breeze.tint(layer, Rect2(0, 508, 1440, 302), Color("100f23cb"), true)
	if stage == "prep":
		Breeze.backplate(layer, Rect2(16, 580, 1090, 215))
	var report_banner := stage == "report" and (bool(shift.d.report.market) or not _m5_receipt(shift.d.report).is_empty())
	if stage == "report" and not report_banner:
		Breeze.backplate(layer, CHECKOUT)
	elif stage != "service":
		Breeze.backplate(layer, Rect2(1121, 580, 303, 215))
	layer.add_child(Art.new(stage, shift.d.slots.size()))
	_header()
	# Top-center stylized semi-circular Day/Night Celestial Dial with Pause / > / >> controls
	celestial_dial = CelestialDial.new()
	celestial_dial.setup("dinner", true, dinner_paused, int(shift.d.speed))
	celestial_dial.pause_toggled.connect(_set_dinner_paused)
	celestial_dial.speed_changed.connect(_set_speed)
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


func _stat(x: int, icon: String, w: int, color: Color, detail: String) -> Label:
	var group := UI.layer(layer, Rect2(x, 15, w, 52))
	UI.icon(group, icon, Vector2(20,26), 3.1)
	UI.tip(group,detail)
	return Art.soft(UI.label(group, "", Rect2(46,0,w-46,52), 26, color))


static func _figure(label: Label, text: String, maximum: int) -> void:
	if text == label.text:
		return
	label.text = text
	var px := maximum
	while px > 13 and UI.FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > label.size.x:
		px -= 1
	label.add_theme_font_size_override("font_size", px)


func _brew_note() -> String:
	if not Game.s.world.has("continent"):return "每招待 3 位食客，可得一份星酵。"
	var fresh:int=shift.d.report.get("local_meals",0)
	var detail:="每 3 位满意食客配 1 单当日鲜味，可得 1 份星酵。"
	if stage=="prep":
		if Game.local_food_count()==0:
			detail+="\n今晚没有当日鲜味。带回野生食材或试制当天采到的小吃。"
		else:
			detail+="\n今日带回的食材和小吃共 %d 份。"%Game.local_food_count()
	else:
		detail+="\n当日鲜味已上桌 %d 单。"%fresh
	if Game.local_haul():
		var offer:=Shift.Forage.offer(Game.s.world.landing_catch)
		if not offer.is_empty():detail+="\n"+offer
	var cost:=int(shift.d.report.get("style_cost",0))
	if cost>0:
		detail+="\n%s营业消耗 %d 星酵，今晚酿得 %d。"%[Shift.Style.LABEL[shift.style_id()],cost,shift.d.report.yeast]
	if shift.d.report.get("deep_brew",0)>0:
		detail+="\n深层特餐额外获得 1 份星酵。"
	return detail


func _header() -> void:
	var width := 353 if stage == "report" else 470
	title_back = Breeze.backplate(layer, Rect2(16, 10, width, 62))
	cash_back = Breeze.backplate(layer, Rect2(980, 10, 444, 62))
	var ship := str(Game.s.get("ship_name","胡椒号"))
	var sky:=int(Game.s.get("climate",0))
	var terms:=Shift.Weather.caption(sky,shift.d.weather==Shift.Weather.CLEAR,Game.s.get("world",{}).has("continent"))
	var night := _stat(30,"moon",162,Art.PRINT,ship + "    ·    " + Game.s.planet+"\n"+terms)
	_figure(night,"第 %d 夜" % Game.s.day,26)
	count = _stat(201,"dinner",156,Art.PRINT,"满意食客 / 今晚预约\n"+_brew_note())
	if stage == "prep":
		var clue_note:="地心情报\n最后一条来自星际旅客。"
		if Game.s.world.has("continent"):
			clue_note="每晚招待 3 位满意食客。\n第二、三条情报还需上桌 1 单当日鲜味。\n最后一条来自星际旅客。"
		if shift.d.weather!=Shift.Weather.CLEAR:
			clue_note+="\n今晚机库停运。回船后可在舰队加装防护。"
		var clues := _stat(363,"signal",134,Art.LEAF,clue_note)
		clues.text = "%d / 3" % Game.s.clues
	elif stage == "service":
		yeast = _stat(363,"yeast",117,Art.LEAF,"星酵可提炼为燃料。\n"+_brew_note())
	prestige = _stat(997,"star",108,Art.PRINT,"餐厅口碑")
	credits = _stat(1115,"coin",183,Breeze.Gold,"星币余额")
	if stage == "service":
		earned = Art.soft(UI.label(layer,"",Rect2(1150,15,140,52),25,Art.LEAF))
		UI.tip(earned,"今晚营业额，已计入星币。")
	help_key = Tool.new().make(layer,"help","",Rect2(1304,17,48,48),_menu.bind("help"),"手册   ·   F1")
	pause_key = Tool.new().make(layer,"pause","",Rect2(1363,17,48,48),_menu.bind("pause"),"暂停   ·   Esc")
	var sn := str(shift.d.get("special_night", Shift.special_night_type(Game.s)))
	if not sn.is_empty() and Shift.SPECIAL_NIGHTS.has(sn):
		var meta: Dictionary = Shift.SPECIAL_NIGHTS[sn]
		var badge := UI.layer(layer, Rect2(1148, 78, 276, 36))
		badge.name = "SpecialNightBadge"
		badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		badge.mouse_filter = Control.MOUSE_FILTER_PASS
		UI.tip(badge, str(meta.title) + "\n" + str(meta.tip))
		var tint: Color = meta.tint
		var txt := L10n.t(str(meta.badge))
		badge.draw.connect(func():
			var r := Rect2(Vector2.ZERO, badge.size)
			var sh := UI.box(Color("1a100748"), Color.TRANSPARENT, 10, 0)
			badge.draw_style_box(sh, Rect2(r.position + Vector2(0, 2), r.size))
			var st := UI.box(Color("f8efd9f2"), tint, 10, 2)
			st.anti_aliasing = true
			badge.draw_style_box(st, r)
			badge.draw_line(Vector2(10, 2.5), Vector2(r.size.x - 10, 2.5), Color("fffaf0aa"), 1.0)
			UI.Cast.item(badge, Vector2(20, r.size.y * 0.5), "star", 2.0)
			var fs := L10n.fit(UI.FONT, txt, r.size.x - 42.0, 15, 11)
			badge.draw_string(UI.FONT, Vector2(34, r.size.y * 0.5 + float(fs) * 0.35).round(), txt, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 42.0, fs, tint)
		)


func _snack() -> void:
	var item := Game.field_offer()
	if not item.has("name"):
		return
	title_back.size.y = 110
	var group := UI.layer(layer,Rect2(29,67,440,49))
	var dish := TextureRect.new()
	dish.texture = Artwork.texture(item.id)
	dish.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dish.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	UI.place(group,dish,Rect2(0,0,44,44))
	offer = Art.soft(UI.label(group,"",Rect2(48,0,298,44),24,Art.PRINT))
	_figure(offer,"%s  ×%d" % [item.name,Game.count(item.id)],24)
	offer_state = Art.soft(UI.label(group,"",Rect2(349,0,87,44),21,Art.LEAF,UI.RIGHT))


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
		menu_prev_btn = Breeze.key(layer, Rect2(918, 540, 40, 34), func(): _set_menu_page(menu_page - 1), "上一页菜单（滚轮翻页）", func(b: Button):
			var hot := b.is_hovered()
			var st := UI.box(Color("fbf2dc") if hot else Color("f1e2c2"), Color("9a520d") if hot else Color("6e4e2d"), 7, 2 if hot else 1)
			st.anti_aliasing = true
			b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
			Breeze.text(b, Vector2(0, 23), "<", 19, Color("9a520d") if hot else Color("2b1b0e"), b.size.x, UI.CENTER, false)
		)
		menu_prev_btn.name = "MenuPagePrev"
		menu_page_lbl = UI.layer(layer, Rect2(962, 540, 100, 34))
		menu_page_lbl.name = "MenuPageLabel"
		menu_page_lbl.draw.connect(func():
			var st := UI.box(Color("f8efd9ee"), Color("6e4e2d"), 7, 1)
			st.anti_aliasing = true
			menu_page_lbl.draw_style_box(st, Rect2(Vector2.ZERO, menu_page_lbl.size))
			var tag := "%d / %d" % [menu_page + 1, _menu_page_count()]
			Breeze.text(menu_page_lbl, Vector2(0, 22), tag, 16, Color("2b1b0e"), menu_page_lbl.size.x, UI.CENTER, false)
		)
		menu_next_btn = Breeze.key(layer, Rect2(1066, 540, 40, 34), func(): _set_menu_page(menu_page + 1), "下一页菜单（滚轮翻页）", func(b: Button):
			var hot := b.is_hovered()
			var st := UI.box(Color("fbf2dc") if hot else Color("f1e2c2"), Color("9a520d") if hot else Color("6e4e2d"), 7, 2 if hot else 1)
			st.anti_aliasing = true
			b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
			Breeze.text(b, Vector2(0, 23), ">", 19, Color("9a520d") if hot else Color("2b1b0e"), b.size.x, UI.CENTER, false)
		)
		menu_next_btn.name = "MenuPageNext"
	_sync_menu_page()
	reserve = Tool.new().make(layer, "policy", "", Rect2(1142, 609, 248, 56), _reserve)
	var caption:="开张" if shift.d.weather==Shift.Weather.CLEAR else "舱内营业"
	var help:="敲铃营业   ·   Enter 或空格\n接单后自动烹饪、上菜、收款。"
	if shift.d.weather!=Shift.Weather.CLEAR:
		help="机库停运   ·   Enter 或空格\n"+Shift.Weather.caption(shift.d.weather,false)
	open = Tool.new().make(layer, "open", caption, TOOL_AREA, _begin, help)
	_expand_action(open)
	if shift.d.weather!=Shift.Weather.CLEAR:open.caption.add_theme_font_size_override("font_size",24)
	if Game.s.world.has("continent"):
		open_help = help
		signboard = Sign.new()
		signboard.setup(layer,shift,_select_style)
		style_warning = Art.soft(UI.label(layer,"",Rect2(1134,578,273,33),20,Art.OXIDE,UI.CENTER))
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
	# Vintage mahogany-brass & parchment Night Diner order register card with live status & tray switches
	var status_layer := UI.layer(layer, Rect2(1136, 594, 274, 180))
	status_layer.name = "ServiceProgress"
	status_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	status_layer.draw.connect(func():
		var sh := UI.box(Color(0.08, 0.04, 0.015, 0.34), Color.TRANSPARENT, 12, 0)
		sh.shadow_size = 10
		sh.shadow_color = Color(0.05, 0.025, 0.01, 0.48)
		sh.shadow_offset = Vector2(0, 4)
		status_layer.draw_style_box(sh, Rect2(6, 10, 262, 166))
		status_layer.draw_texture_rect(SERVICE_CARD_TEX, Rect2(0, 0, 274, 180), false)

		var rep: Dictionary = shift.d.report
		var served_n: int = int(rep.get("served", 0))
		var lost_n: int = int(rep.get("lost", 0))
		var earned_amt: int = int(rep.get("earned", 0))
		var done: int = served_n + lost_n
		var tot: int = maxi(1, int(rep.get("total", 1)))
		var pct := clampf(float(done) / float(tot), 0.0, 1.0)
		var dots := ".".repeat(1 + (posmod(floori(room.t * 2.2), 3) if Game.settings.motion else 2))
		var base_word := L10n.t("已暂停") if dinner_paused else L10n.t("营业中")
		var shown_title := base_word if dinner_paused else (base_word + dots)
		var anchor_title := base_word if dinner_paused else (base_word + "...")
		var title_fs := L10n.fit(UI.FONT, anchor_title, 152.0, 20)
		var anchor_w := UI.FONT.get_string_size(anchor_title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_fs).x
		var group_x := 137.0 - (21.0 + anchor_w) * 0.5
		var glyph_c := Vector2(group_x + 7.5, 42.5)
		var title_col := Breeze.Pink if dinner_paused else Breeze.Gold

		# Top header ribbon: glowing miniature golden kitchen cloche + animated status text
		if not dinner_paused:
			status_layer.draw_circle(glyph_c, 10.5, Color("f2b84b36"))
			status_layer.draw_circle(glyph_c, 7.0, Color("ffdc7d48"))
		status_layer.draw_arc(glyph_c + Vector2(0, 2.2), 6.2, PI, TAU, 18, title_col, 2.0, true)
		status_layer.draw_colored_polygon(PackedVector2Array([
			glyph_c + Vector2(-5.5, 2.2), glyph_c + Vector2(-4.4, -1.6), glyph_c + Vector2(-1.4, -3.5),
			glyph_c + Vector2(1.4, -3.5), glyph_c + Vector2(4.4, -1.6), glyph_c + Vector2(5.5, 2.2)
		]), Color("c96a48") if dinner_paused else Color("e09d32"))
		status_layer.draw_arc(glyph_c + Vector2(0, 2.0), 4.0, PI * 1.12, PI * 1.58, 8, Color("fff4c4cc"), 1.2, true)
		status_layer.draw_circle(glyph_c + Vector2(0, -4.6), 1.6, title_col)
		status_layer.draw_line(glyph_c + Vector2(-7.8, 2.9), glyph_c + Vector2(7.8, 2.9), Color("613c18"), 2.0, true)
		status_layer.draw_string(UI.FONT, Vector2(roundf(group_x + 21.0), 49.0), shown_title, HORIZONTAL_ALIGNMENT_LEFT, 160.0, title_fs, title_col)

		# Middle section: vintage brass-rimmed service gauge bar
		var bar := Rect2(34, 60, 206, 11)
		var track_st := UI.box(Color("3b2616"), Color("8a5d2a"), 4, 1)
		track_st.anti_aliasing = true
		status_layer.draw_style_box(track_st, bar)
		status_layer.draw_line(bar.position + Vector2(4, 1.5), Vector2(bar.end.x - 4, bar.position.y + 1.5), Color("180d06b0"), 1.2)
		var inner_w := (bar.size.x - 4.0) * pct
		if inner_w > 1.0:
			var fill_r := Rect2(bar.position.x + 2.0, bar.position.y + 2.0, inner_w, bar.size.y - 4.0)
			var fill_col := Color("c98628") if dinner_paused else Color("1d8070")
			var sheen_col := Color("f6c86c") if dinner_paused else Color("49bba8")
			status_layer.draw_style_box(UI.box(fill_col, Color.TRANSPARENT, 3, 0), fill_r)
			status_layer.draw_line(fill_r.position + Vector2(1.5, 1.2), Vector2(fill_r.end.x - 1.5, fill_r.position.y + 1.2), sheen_col, 1.5)
			if pct < 0.995:
				var hx := fill_r.end.x
				status_layer.draw_line(Vector2(hx, bar.position.y - 1.0), Vector2(hx, bar.end.y + 1.0), Color("ffe398"), 1.8)

		# Individual golden dish/cloche pips (capped at 12 so large parties never overflow)
		var pip_count := mini(tot, 12)
		var lit := mini(done, pip_count) if tot <= 12 else roundi(pct * float(pip_count))
		var step_x := minf(16.0, 184.0 / maxf(1.0, float(pip_count)))
		var px0 := 137.0 - step_x * float(pip_count - 1) * 0.5
		for i in pip_count:
			var pc := Vector2(px0 + float(i) * step_x, 87.5)
			if i < lit:
				status_layer.draw_circle(pc, 7.2, Color("f0b44330"))
				status_layer.draw_colored_polygon(PackedVector2Array([
					pc + Vector2(-4.4, 2.2), pc + Vector2(-3.5, -1.2), pc + Vector2(-1.1, -2.7),
					pc + Vector2(1.1, -2.7), pc + Vector2(3.5, -1.2), pc + Vector2(4.4, 2.2)
				]), Color("dfa032"))
				status_layer.draw_arc(pc + Vector2(0, 2.2), 4.4, PI, TAU, 12, Color("8c5210"), 1.1, true)
				status_layer.draw_circle(pc + Vector2(-1.4, -0.7), 1.0, Color("fff3c4e0"))
				status_layer.draw_circle(pc + Vector2(0, -3.5), 1.1, Color("b86e14"))
				status_layer.draw_line(pc + Vector2(-5.5, 2.7), pc + Vector2(5.5, 2.7), Color("6e3f10"), 1.5, true)
			else:
				status_layer.draw_arc(pc + Vector2(0, 2.2), 4.1, PI, TAU, 10, Color("b8a178"), 1.1, true)
				status_layer.draw_line(pc + Vector2(-5.0, 2.7), pc + Vector2(5.0, 2.7), Color("b8a178"), 1.2, true)

		# Compact live footer row below the card's engraved horizontal rule
		var served_txt := L10n.t("已招待 %d / %d") % [served_n, tot]
		var earn_txt := L10n.t("本晚 +%d") % earned_amt
		var s_fs := L10n.fit(UI.FONT, served_txt, 88.0, 12)
		var e_fs := L10n.fit(UI.FONT, earn_txt, 82.0, 12)
		status_layer.draw_string(UI.FONT, Vector2(52, 118), served_txt, HORIZONTAL_ALIGNMENT_LEFT, 88.0, s_fs, Color("4f3620"))
		status_layer.draw_string(UI.FONT, Vector2(140, 118), earn_txt, HORIZONTAL_ALIGNMENT_RIGHT, 82.0, e_fs, Breeze.Gold)
	)
	for k in SPEEDS.size():
		var rate: int = SPEEDS[k]
		var bx := 1159 + k * 120
		var b := Breeze.key(layer, Rect2(bx, 729, 108, 25), _set_speed.bind(rate), ("快进  >" if rate == 1 else "快快进  >>") + "  (%d / X)" % (k + 1), func(btn: Button):
			var active := (not dinner_paused) and int(shift.d.speed) == rate
			var hot := btn.is_hovered()
			var r := Rect2(Vector2.ZERO, btn.size)
			if active:
				var glow := UI.box(Color("f5b94738"), Color.TRANSPARENT, 7, 0)
				btn.draw_style_box(glow, r.grow(2.0))
				var st := UI.box(Color("543319"), Color("e2ac4d"), 6, 2)
				st.anti_aliasing = true
				btn.draw_style_box(st, r)
				btn.draw_line(Vector2(8, 2.5), Vector2(btn.size.x - 8, 2.5), Color("ffebc066"), 1.0)
				CelestialDial.draw_play_glyph(btn, btn.size * 0.5 + Vector2(0.0, 0.8), rate, Color("201005cc"), 0.95)
				CelestialDial.draw_play_glyph(btn, btn.size * 0.5, rate, Color("ffe99e"), 0.95)
			else:
				var bg := Color("f8ecd0") if hot else Color("ead8b4")
				var rim := Color("9a6220") if hot else Color("987444b8")
				var st := UI.box(bg, rim, 6, 1)
				st.anti_aliasing = true
				btn.draw_style_box(st, r)
				btn.draw_line(Vector2(7, 1.5), Vector2(btn.size.x - 7, 1.5), Color("7a58322e" if not hot else "fff9e899"), 1.0)
				CelestialDial.draw_play_glyph(btn, btn.size * 0.5, rate, Color("4f3014") if hot else Color("6e4d2c"), 0.95)
		)
		b.name = "Speed_%dx" % rate
		speed_buttons.append(b)
	for i in range(shift.d.slots.size()):
		var card := Ticket.new()
		card.setup(layer, i, shift.d.slots.size(), Callable())
		card.button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cards.append(card)
		var pos := room.seat(i).round()
		var tag := UI.label(layer, str(i + 1), Rect2(pos - Vector2(13, 14), Vector2(26, 28)), 17, UI.CREAM, UI.CENTER)
		tag.visible = false
		seat_tags.append(Art.soft(tag))
		var pay_pos: Vector2 = room._stage_pt(room._seat_x1120(i), 330.0)
		var amount := UI.label(layer, "", Rect2(pay_pos - Vector2(36, 17), Vector2(72, 34)), 24, Art.BRIGHT, UI.CENTER)
		payments.append(Art.soft(amount, .9))


func _menu(page: String) -> void:
	Game.menu_requested.emit(page)


func _leaving() -> bool:
	return stage == "service" and shift.d.report.served + shift.d.report.lost >= shift.d.report.total


func _choose(_index := -1) -> void:
	pass


func _tea() -> void:
	pass


func _set_dinner_paused(paused: bool) -> void:
	dinner_paused = paused
	if is_instance_valid(celestial_dial):
		celestial_dial.set_state(dinner_paused, int(shift.d.speed))
	var pb := layer.get_node_or_null("ServiceProgress")
	if pb:
		pb.queue_redraw()
	for b in speed_buttons:
		b.queue_redraw()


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
	room.focus_index = -1
	for i in range(cards.size()):
		var guest: Dictionary = shift.d.slots[i]
		var waiting: bool = guest.get("state") == "wait"
		var brawling: bool = guest.get("state") == "brawl"
		cards[i].refresh(guest, false, guest.get("dish", "") == shift.d.special, false)
		seat_tags[i].modulate = UI.RED if brawling else (UI.AMBER if waiting else UI.DIM)
		payments[i].visible = guest.get("state") == "eat"
		if payments[i].visible:
			_figure(payments[i], "+%d" % guest.paid, 24)
			payments[i].position.y = room.seat(i).y - 114 - roundf(minf(1.0, guest.time) * 17)
			if guest.get("courier", false): payments[i].position.y = maxf(264, payments[i].position.y - 41)
	for b in speed_buttons:
		b.queue_redraw()


func _report() -> void:
	var r: Dictionary = shift.d.report
	var route:=Shift.Letter.today(Game.s)
	if route.has("note"):Post.new().hang(layer,route)
	var perfect: bool = r.served == r.total and int(r.get("riots", 0)) == 0
	var snacks := int(r.get("bonus_dishes",0))
	var extra := int(r.get("rare_sales",0))+int(r.get("course_surcharge",0))
	var kit:=int(r.get("kit_bonus",0))
	var craft:=int(r.get("research_tips",0))
	var tasting:=int(r.get("table_bonus",0))
	UI.label(layer,"今晚入账",Rect2(92,608,148,40),22,Art.BROWN)
	Marks.stamp(layer,"满堂彩" if perfect else "已结账",Rect2(267,609,109,37))
	UI.icon(layer,"coin",Vector2(113,678),4.0)
	var sum := UI.label(layer,"",Rect2(150,640,235,71),42,Art.PRINT)
	_figure(sum,"+%d" % r.earned,42)
	var summary := UI.label(layer,"",Rect2(92,698 if snacks or extra or kit or craft or tasting else 717,298,41),24,Art.BROWN)
	_figure(summary,"菜金 %d    小费 %d" % [r.base,r.tips],24)
	if snacks>0 or extra>0 or kit>0 or craft>0 or tasting>0:
		bonus_line = UI.label(layer,"",Rect2(92,735,298,36),24,Art.LEAF)
		var snack_total := int(r.get("bonus_sales",0))
		var caption := "含小吃 %d 份    +%d" % [snacks,snack_total]
		if extra>0:
			caption = "小吃 +%d    特制 +%d" % [snack_total,extra] if snacks else "含特制加价    +%d" % extra
		var sold := PackedStringArray()
		if r.has("course"):
			sold.append(Shift.Chef.title(Game.s,Shift.Chef.IDS.find(r.course))+"  私房菜金 +"+str(r.course_surcharge))
		if kit>0:
			caption="%s +%d"%[r.kit_name,kit]
			if snacks or extra:caption+="   菜品加价 +%d"%(snack_total+extra)
			sold.append("%s  +%d  已计入小费"%[r.kit_name,kit])
		if craft>0:
			caption="%s +%d"%[r.research_name,craft]
			if kit:caption+="   %s +%d"%[r.kit_name,kit]
			elif snacks or extra:caption+="   菜品加价 +%d"%(snack_total+extra)
			sold.append("%s   %d 单  +%d  已计入小费"%[r.research_name,r.research_orders,craft])
			if snacks or extra:sold.append("小吃 +%d    特制 +%d"%[snack_total,extra])
		if tasting>0:
			sold.append("风味小费合计 +%d"%tasting)
			sold.append(Shift.Market.receipt(r))
			if not craft and not kit:
				caption="风味小费 +%d"%tasting
				if snacks or extra:caption+="   菜品加价 +%d"%(snack_total+extra)
		_figure(bonus_line,caption,24)
		for id in r.get("specialties",{}):
			var rare:=Shift.specialty(id)
			if not rare.is_empty():
				sold.append("%s  ×%d" % [rare.name,r.specialties[id]])
		for id in r.get("garnishes",{}):
			sold.append("%s  ×%d" % [Game.item_name(id),r.garnishes[id]])
		if not sold.is_empty():
			UI.tip(bonus_line,"\n".join(sold))
	var numbers := ["%d / %d" % [r.served,r.total],"%+d" % r.rep_delta,"+%d" % r.yeast]
	if Game.s.world.has("continent") and r.get("style","normal") in ["chef","rush"]:
		numbers[2]="%+d"%(int(r.yeast)-int(r.get("style_cost",0)))
		signboard=Sign.new()
		signboard.setup(layer,shift,Callable())
	var notes := ["满意食客 %d 位，流失 %d 位。" % [r.served,r.lost],"口碑变化",_brew_note()]
	for i in 3:
		var group := UI.layer(layer, Rect2(418,617 + 49*i,168,46))
		UI.icon(group,["heart","star","yeast"][i],Vector2(22,23),2.8)
		UI.label(group,numbers[i],Rect2(49,0,118,46),24,Art.PRINT)
		UI.tip(group,notes[i])
	_notes(r)
	var m5 := _m5_receipt(r)
	if r.market and not m5.is_empty():
		var trade := UI.layer(layer, Rect2(1134, 586, 276, 40))
		UI.icon(trade, "fuel", Vector2(26, 20), 2.3)
		Art.soft(UI.label(trade, "明早黑市", Rect2(56, 3, 214, 34), 20, Breeze.Gold))
		UI.tip(trade, "灰帽商人将在西侧神秘商人处限量出售燃料。")
		var banner := UI.layer(layer, Rect2(1134, 625, 276, 40))
		banner.name = "ShoreReceipt"
		UI.icon(banner, m5.icon, Vector2(26, 20), 2.3)
		var heading := Art.soft(UI.label(banner, "", Rect2(56, 3, 214, 34), 19, m5.color))
		_figure(heading, m5.title, 19)
		UI.tip(banner, m5.tip)
	elif r.market:
		var trade := UI.layer(layer,Rect2(1140,610,252,56))
		UI.icon(trade,"fuel",Vector2(56,30),3.0)
		Art.soft(UI.label(trade,"明早黑市",Rect2(85,6,150,46),23,Breeze.Gold))
		UI.tip(trade,"灰帽商人将在西侧神秘商人处限量出售燃料。")
	elif not m5.is_empty():
		var banner := UI.layer(layer, Rect2(1134, 608, 276, 56))
		banner.name = "ShoreReceipt"
		UI.icon(banner, m5.icon, Vector2(28, 28), 3.0)
		var heading := Art.soft(UI.label(banner, "", Rect2(58, 6, 214, 46), 21, m5.color))
		_figure(heading, m5.title, 21)
		UI.tip(banner, m5.tip)
	checkout=Tool.new().make(layer,"close","收摊",TOOL_AREA,_finish,"进入第 %d 天  Enter" % (int(Game.s.day)+1))
	_expand_action(checkout)


func _expand_action(tool:Tool)->void:
	# Keep the little sun and title anchored to the artwork, but let
	# the whole visible plate accept clicks, including its right rim.
	var area:=CHECKOUT
	if stage!="report":
		area.position.y=669
		area.size.y=CHECKOUT.end.y-area.position.y
	tool.button.position=area.position-tool.position
	tool.button.size=area.size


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
	var preview:Dictionary=D.supper_preview(s,r,Game.local_haul())
	if preview.upgraded:
		var tier:int=preview.scan.tier
		var label:String=["","信标点亮","工坊复苏","全境修复"][tier]
		var place:String=D.NAMES[w.district]+"  "+label
		if title.is_empty():
			title=place
			short=label
			icon="signal" if tier==1 else ("chip" if tier==2 else "carapace")
			color=Art.LEAF if tier==1 else Breeze.Gold
		for id in preview.rewards:
			place+="  %s ×%d"%[Game.item_name(id),preview.rewards[id]]
		notes.append(place+"（收摊后结算）")
	if notes.is_empty():
		return {}
	return {"title": title, "short": short, "icon": icon, "color": color, "tip": "\n".join(notes)}


func _notes(r: Dictionary) -> void:
	var note := UI.layer(layer, Rect2(619, 602, 448, 74))
	if r.clue > 0:
		var who: String = Shift.GUESTS[shift.d.informant][0]
		var clue := Game.clue_text(int(r.clue))
		var message := clue
		if int(r.clue) == 2 and "·" in clue:
			who += "  " + clue.get_slice("·", 0).strip_edges()
			message = clue.get_slice("·", 1).strip_edges()
		UI.icon(note, "signal", Vector2(18, 18), 2.4)
		var speaker := UI.label(note, "", Rect2(42, 0, 265, 32), 19, Art.OXIDE)
		_figure(speaker, who, 19)
		UI.label(note, "%d / 3" % r.clue, Rect2(310, 0, 118, 32), 21, Art.OXIDE, UI.RIGHT)
		var detail := UI.label(note, "", Rect2(2, 32, 446, 40), 18, Art.PRINT)
		_figure(detail, message.get_slice("。", 0) + "。", 18)
		UI.tip(note, clue)
	else:
		var best := ""
		for id in r.dishes:
			if best.is_empty() or r.dishes[id] > r.dishes[best]:
				best = id
		if best.is_empty():
			UI.label(note, "今夜无客用餐", Rect2(8, 20, 320, 36), 21, Art.BROWN)
		else:
			UI.icon(note, best, Vector2(36, 36), 4.5)
			UI.label(note, "本夜最畅销", Rect2(84, 4, 290, 28), 16, Art.BROWN)
			UI.label(note, "%s  ×%d" % [Game.item_name(best), r.dishes[best]], Rect2(84, 32, 335, 34), 22, Art.PRINT)
		UI.tip(note, "每晚至少招待三位客人可获得一条情报。\n最后一条需要招待星际客人。")
	# Consumed ingredients summary placed cleanly above the dashed separator
	var consumed: Dictionary = r.get("consumed", {})
	var spent_parts := PackedStringArray()
	for cid in consumed:
		spent_parts.append("%s×%d" % [Game.item_name(str(cid)), int(consumed[cid])])
	var spent_line := "消耗食材：" + ("  ".join(spent_parts) if not spent_parts.is_empty() else "无（应急烤饼）")
	var spent_lbl := UI.label(layer, "", Rect2(621, 676, 446, 26), 15, Art.OXIDE)
	_figure(spent_lbl, spent_line, 15)
	UI.tip(spent_lbl, "本场经营实际消耗的仓库与野生食材：\n" + ("\n".join(spent_parts) if not spent_parts.is_empty() else "无"))

	# Security / brawl outcome OR active quest strip cleanly below dashed separator
	var task := UI.layer(layer, Rect2(619, 718, 447, 44))
	var riots := int(r.get("riots", 0))
	var saves := int(r.get("interventions", 0))
	var brawl_loss := int(r.get("brawl_loss", 0))
	var stolen: Dictionary = r.get("stolen", {})
	if riots > 0 and (brawl_loss > 0 or not stolen.is_empty()):
		UI.icon(task, "guard", Vector2(20, 22), 2.4)
		var loss_txt := "闹事损失 -%d 星币" % brawl_loss
		if not stolen.is_empty():
			var lost_names := PackedStringArray()
			for sid in stolen:
				lost_names.append("%s×%d" % [Game.item_name(str(sid)), int(stolen[sid])])
			loss_txt += "  遗失 " + " ".join(lost_names)
		var warn := UI.label(task, "", Rect2(44, 3, 400, 38), 18, Art.OXIDE)
		_figure(warn, loss_txt, 18)
		UI.tip(task, "后期餐馆常有闹事者。在「餐厅」雇佣或升级保安可平息骚乱，保护营收与仓库物资。")
	elif saves > 0:
		UI.icon(task, "guard", Vector2(20, 22), 2.4)
		var ok_lbl := UI.label(task, "保安平息闹事 ×%d（零损失）" % saves, Rect2(44, 3, 400, 38), 18, Art.LEAF)
		UI.tip(ok_lbl, "保安成功拦下闹事客人，保住了营业额与仓库道具。")
	elif not Game.s.quest.is_empty():
		var q: Dictionary = Game.s.quest
		UI.icon(task, q.item, Vector2(20, 22), 2.5)
		var title := "新委托" if r.quest else "委托"
		var task_name := UI.label(task, "", Rect2(46, 0, 280, 40), 19, Art.PRINT)
		_figure(task_name, "%s  %s ×%d" % [title, Game.item_name(q.item), q.qty], 19)
		UI.icon(task, "coin", Vector2(348, 22), 2.0)
		var reward := UI.label(task, "", Rect2(368, 0, 78, 40), 21, Art.BROWN)
		_figure(reward, "+%d" % q.reward, 21)
		UI.tip(task, q.client + "  " + Game.quest_text())
	else:
		UI.label(task, "流失 %d 位" % r.lost, Rect2(8, 3, 315, 38), 18, Art.BROWN)


func _finish() -> void:
	if closing or stage != "report":
		return
	closing = true
	Game.finish_dinner(shift.d.report)


func _cue(event: String, seat: int, line: String) -> void:
	if CUES.has(event):
		var pan := 0.0
		if seat >= 0:
			pan = (room.seat(seat).x - 720) / 720.0
		elif event in ["hatch","latch","lift"]:
			pan = -0.65
		Sound.fx(CUES[event], pan)
	if line.is_empty() or seat < 0 or stage != "service":
		return
	if speech_left > -0.8 and not event in ["angry", "guard", "clue"] and not shift.d.slots[seat].get("courier",false):
		return
	if is_instance_valid(speech):
		speech.queue_free()
	speech = Marks.bubble(layer, line, room.seat(seat).x)
	speech_left = 1.85


func _till(report: Dictionary) -> void:
	# Align sales beside the balance. One plate grows leftward as the numbers grow.
	var total := str(Game.s.credits)
	var sales := "+%d" % report.earned if earned and report.earned > 0 else ""
	if credits.text == total and (not earned or earned.text == sales):
		return
	var right := 1286.0
	if earned:
		earned.visible = not sales.is_empty()
		earned.text = sales
		if earned.visible:
			earned.size.x = UI.FONT.get_string_size(sales, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 1
			earned.position.x = right - earned.size.x
			right = earned.position.x - 14
	credits.size.x = 137
	_figure(credits,total,26)
	var px := credits.get_theme_font_size("font_size")
	var w := UI.FONT.get_string_size(total, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 47.0
	var money := credits.get_parent() as Control
	money.size.x = w
	credits.size.x = w - 46
	money.position.x = right - maxf(59.0,w)
	var star := prestige.get_parent() as Control
	star.position.x = money.position.x - 121
	cash_back.position.x = star.position.x - 17
	cash_back.size.x = 1424 - cash_back.position.x


func _refresh() -> void:
	prestige.text = str(Game.s.rep)
	var r: Dictionary = shift.d.report
	_till(r)
	var tally := "%d / %d" % [r.served, shift.guest_total()]
	if stage=="service" and count.text!=tally and Game.s.world.has("continent"):
		UI.tip(count.get_parent(),"满意食客 / 今晚预约\n"+_brew_note())
		UI.tip(yeast.get_parent(),"星酵可提炼为燃料。\n"+_brew_note())
	count.text=tally
	if stage == "service":
		yeast.text = "+%d" % r.yeast
		_orders()
		var pb := layer.get_node_or_null("ServiceProgress")
		if pb:
			pb.queue_redraw()
	if stage != "service":
		guidance.update(stage,shift,_leaving())


func _process(delta: float) -> void:
	if closing or is_queued_for_deletion():
		return
	if Game.settings.hints != hints:
		# Replacing a pressed Button loses its matching release.
		hints=Game.settings.hints
		UI.refresh_hints(layer)
		_refresh()
	if stage != "service":
		guidance.advance(delta,stage,shift,_leaving())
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
	if is_instance_valid(guestbook):return
	if is_instance_valid(chef_menu):
		get_viewport().set_input_as_handled()
		chef_menu.key_pressed(key)
		return
	if is_instance_valid(tray) and key in Shift.Tasting.KEYS:
		var taste:=Shift.Tasting.KEYS.find(key)
		if not tray.menu.has(taste):return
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
			elif key==KEY_B and is_instance_valid(boat_slip):_toggle_boat()
			elif key in [KEY_LEFT, KEY_A]: _cycle(-1)
			elif key in [KEY_RIGHT, KEY_D]: _cycle(1)
			elif key == KEY_PAGEUP: _set_menu_page(menu_page - 1)
			elif key == KEY_PAGEDOWN: _set_menu_page(menu_page + 1)
			elif key == KEY_R: _reserve()
			elif signboard and key in [KEY_Q,KEY_E]: _cycle_style(-1 if key==KEY_Q else 1)
			elif key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]: _begin()
			else: return
		"service":
			if num >= 0 and num < SPEEDS.size(): _set_speed(SPEEDS[num])
			elif key == KEY_X: _speed()
			elif key == KEY_SPACE: _set_dinner_paused(not dinner_paused)
			else: return
		"report":
			if key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]: _finish()
			else: return
	get_viewport().set_input_as_handled()
