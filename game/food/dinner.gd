extends Control
## One shift from the printed menu to the final paper receipt. The live
## model persists under Game.s.dinner, including orders already in flight.
const UI = preload("res://game/ui/ui.gd")
const Shift = preload("res://game/food/shift.gd")
const Room = preload("res://game/food/dining_room.gd")
const Ticket = preload("res://game/food/ticket.gd")
const Art = preload("res://game/food/counter.gd")
const Marks = preload("res://game/food/marks.gd")
const Platter = preload("res://game/food/platter.gd")
const Tool = preload("res://game/food/utensil.gd")
const NUMBERS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]
const CUES := {
	"open": "bell", "sit": "bell", "cook": "cook", "serve": "serve",
	"cash": "cash", "clue": "clue", "angry": "angry", "guard": "select",
	"late": "back", "tea": "tea", "queue": "select", "close": "win"
}

var shift: Shift
var room: Room
var layer: Control
var stage := ""
var closing := false
var hints := true
var stage_time := 0.0
var redraw_time := 0.0
var prestige: Label
var credits: Label
var count: Label
var yeast: Label
var help_key: Tool
var pause_key: Tool

var menu: Array[Platter] = []
var reserve: Tool
var open: Tool
var cards: Array[Ticket] = []
var seat_tags: Array[Label] = []
var seat_buttons: Array[Button] = []
var payments: Array[Label] = []
var serve: Tool
var tea: Tool
var speed: Tool
var speech: Control
var speech_left := 0.0


func _ready() -> void:
	size = Vector2(1440, 810)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	shift = Shift.new()
	shift.cue.connect(_cue)
	room = Room.new(shift)
	add_child(room)
	layer = UI.layer(self)
	_build()


func _build() -> void:
	stage = shift.d.stage
	hints = Game.settings.hints
	stage_time = 0.0
	menu.clear()
	cards.clear()
	seat_tags.clear()
	seat_buttons.clear()
	room.focus_index = -1
	speech = null
	speech_left = 0.0
	payments.clear()
	UI.clear(layer)
	layer.add_child(Art.new(stage))
	_header()
	match stage:
		"prep": _prep()
		"service": _service()
		"report": _report()
	_refresh()


func _stat(x: int, icon: String, w: int, color: Color, detail: String) -> Label:
	var group := UI.layer(layer, Rect2(x, 14, w, 52))
	UI.icon(group, icon, Vector2(21, 26), 3.2)
	UI.tip(group, detail)
	return UI.outline(UI.label(group, "", Rect2(47, 1, w - 44, 50), 23, color), 6, Art.BLACK)


func _header() -> void:
	var night := _stat(24, "moon", 159, Art.MILK, "胡椒号    ·    " + Game.s.planet)
	night.text = "第 %d 夜" % Game.s.day
	count = _stat(194, "dinner", 148, Art.MILK, "满意食客 / 今晚预约\n每招待 3 位食客，可得一份星酵。")
	if stage == "prep":
		var clues := _stat(351, "signal", 126, UI.MINT, "地心情报\n最后一条来自星际旅客。")
		clues.text = "%d / 3" % Game.s.clues
	elif stage == "service":
		yeast = _stat(351, "yeast", 117, UI.MINT, "今晚获得的星酵，可提炼为燃料。")
	prestige = _stat(1043, "star", 99, Art.MILK, "餐厅口碑")
	credits = _stat(1155, "coin", 148, UI.GOLD, "星币")
	help_key = Tool.new().make(layer, "help", "", Rect2(1310, 16, 48, 48), _menu.bind("help"), "手册   ·   F1")
	pause_key = Tool.new().make(layer, "pause", "", Rect2(1368, 16, 48, 48), _menu.bind("pause"), "暂停   ·   Esc")


func _prep() -> void:
	UI.icon(layer, "dinner", Vector2(102, 645), 3.0)
	for i in 2:
		UI.label(layer, "菜单"[i], Rect2(76, 667 + i * 36, 53, 36), 26, Art.MILK, UI.CENTER)
	for i in range(Shift.DISHES.size()):
		var id: String = Shift.DISHES[i]
		var entry := Platter.new()
		entry.setup(layer, id, i, shift.servings(id), shift.recipes[id].level > shift.level("stove"), _select.bind(i))
		menu.append(entry)
	reserve = Tool.new().make(layer, "policy", "", Rect2(1142, 609, 248, 56), _reserve)
	open = Tool.new().make(layer, "open", "开张", Rect2(1141, 679, 250, 99), _begin, "敲铃营业   ·   Enter 或空格\n接单后自动烹饪、上菜、收款。")
	_show_selection()


func _description(id: String, index: int) -> String:
	var recipe: Dictionary = shift.recipes[id]
	if recipe.level > shift.level("stove"):
		return "%s   ·   炉灶 %d 级解锁" % [recipe.name, recipe.level]
	var needs := PackedStringArray()
	for item in recipe.cost:
		needs.append("%s ×%d（余 %d）" % [Game.item_name(item), recipe.cost[item], Game.count(item)])
	var action := "选为招牌   ·   %d 或左右键" % (index + 1)
	if id == "bread":
		return "只做烤饼   ·   %d\n常备面团，不消耗仓库食材。" % (index + 1)
	if not shift.servings(id):
		action = "食材不足"
	return "%s\n%s\n招牌优先供应，售价提高 25%%。" % [action, "  ".join(needs)]


func _show_selection() -> void:
	for i in range(menu.size()):
		var entry := menu[i]
		var selected: bool = entry.id == shift.d.special
		entry.select(selected, shift.price(entry.id, selected))
		UI.tip(entry.button, _description(entry.id, i))
	var plain: bool = shift.d.special == "bread"
	var keep: bool = shift.d.reserve or plain
	reserve.update("只卖烤饼" if plain else "改卖烤饼" if keep else "自动换菜", plain, not keep)
	var mode := "招牌售罄后只卖烤饼，保留食材。" if keep else "招牌售罄后供应其他菜品。"
	UI.tip(reserve.button, "保留全部食材。" if plain else "切换备选菜单   ·   R\n" + mode)


func _select(index: int) -> void:
	if stage != "prep":
		return
	if shift.select(Shift.DISHES[index]):
		_show_selection()
		Sound.fx("select")
	else:
		Sound.fx("deny")


func _cycle(step: int) -> void:
	var index := Shift.DISHES.find(shift.d.special)
	for i in range(Shift.DISHES.size()):
		index = posmod(index + step, Shift.DISHES.size())
		if shift.servings(Shift.DISHES[index]) > 0:
			_select(index)
			return


func _reserve() -> void:
	if not reserve.button.disabled:
		shift.d.reserve = not shift.d.reserve
		_show_selection()


func _begin() -> void:
	if stage != "prep":
		return
	shift.begin(room.docking_delay())
	_build()
	Game.save_game()


func _service() -> void:
	serve = Tool.new().make(layer, "serve", "接单", Rect2(1141, 679, 250, 99), _choose, "优先招待最着急的客人   ·   空格\n正在烹饪时可预排下一份。")
	tea = Tool.new().make(layer, "tea", "", Rect2(1143, 611, 118, 57), _tea, "敬茶   ·   T\n等餐的客人耐心增加 8 秒，每晚一次。")
	speed = Tool.new().make(layer, "speed", "", Rect2(1273, 611, 118, 57), _speed, "切换营业速度   ·   X")
	for i in range(shift.d.slots.size()):
		var card := Ticket.new()
		card.setup(layer, i, shift.d.slots.size(), _choose.bind(i))
		cards.append(card)
		var pos := room.seat(i).round()
		var tag := UI.label(layer, str(i + 1), Rect2(pos - Vector2(13, 14), Vector2(26, 28)), 17, UI.CREAM, UI.CENTER)
		seat_tags.append(UI.outline(tag, 3))
		var half: float = 171.0 / shift.d.slots.size()
		var area := Rect2(pos - Vector2(half, 150), Vector2(half * 2, 165))
		var target := UI.button(layer, "", area, _choose.bind(i), "bare")
		seat_buttons.append(target)
		var amount := UI.label(layer, "", Rect2(pos - Vector2(34, 126), Vector2(68, 32)), 20, UI.GOLD, UI.CENTER)
		payments.append(UI.outline(amount, 5))


func _menu(page: String) -> void:
	Game.menu_requested.emit(page)


func _choose(index := -1) -> void:
	if stage != "service":
		return
	if shift.choose(index):
		_refresh()
	elif index >= 0:
		Sound.fx("deny")


func _tea() -> void:
	if not shift.tea():
		Sound.fx("deny")
	_refresh()


func _speed() -> void:
	shift.d.speed = 1 if shift.d.speed == 2 else 2
	_refresh()


func _orders() -> void:
	room.focus_index = -1
	for i in range(cards.size()):
		var guest: Dictionary = shift.d.slots[i]
		var waiting: bool = guest.get("state") == "wait"
		seat_buttons[i].visible = waiting
		var focus := waiting and (seat_buttons[i].is_hovered() or cards[i].button.is_hovered())
		if focus:
			room.focus_index = i
		var queued: bool = i == shift.d.ticket
		cards[i].refresh(guest, queued, guest.get("dish", "") == shift.d.special, focus)
		if waiting and seat_buttons[i].tooltip_text != cards[i].button.tooltip_text:
			seat_buttons[i].tooltip_text = cards[i].button.tooltip_text
		seat_tags[i].modulate = UI.MINT if queued else UI.AMBER if waiting else UI.DIM
		payments[i].visible = guest.get("state") == "eat"
		if payments[i].visible:
			payments[i].text = "+%d" % guest.paid
			payments[i].position.y = room.seat(i).y - 114 - roundf(minf(1.0, guest.time) * 17)
	var next := shift.urgent()
	var booked: bool = shift.d.ticket >= 0
	serve.update("已接" if booked else "接单", next < 0 or booked)
	tea.update("×%d" % shift.d.tea, next < 0 or shift.d.tea < 1)
	speed.update("%d 倍" % shift.d.speed, false, shift.d.speed == 2)


func _report() -> void:
	var r: Dictionary = shift.d.report
	var perfect: bool = r.served == r.total
	UI.label(layer, "今晚入账", Rect2(95, 617, 160, 35), 22, Art.BROWN)
	Marks.stamp(layer, "满堂彩" if perfect else "已结账", Rect2(278, 622, 96, 38))
	UI.icon(layer, "coin", Vector2(120, 692), 4.2)
	UI.label(layer, "+%d" % r.earned, Rect2(158, 650, 209, 73), 44, Art.PRINT)
	UI.label(layer, "菜金 %d     小费 %d" % [r.base, r.tips], Rect2(94, 722, 286, 37), 20, Art.BROWN)
	var numbers := ["%d / %d" % [r.served, r.total], "%+d" % r.rep_delta, "+%d" % r.yeast]
	var notes := ["满意食客 %d 位，流失 %d 位。" % [r.served, r.lost], "口碑变化", "星酵可在船坞提炼为燃料。"]
	for i in 3:
		var group := UI.layer(layer, Rect2(422, 618 + 48 * i, 155, 41))
		UI.icon(group, ["heart", "star", "yeast"][i], Vector2(24, 21), 2.7)
		UI.label(group, numbers[i], Rect2(52, 0, 104, 41), 22, Art.PRINT)
		UI.tip(group, notes[i])
	_notes(r)
	if r.market:
		var trade := UI.layer(layer, Rect2(1140, 610, 252, 56))
		UI.icon(trade, "fuel", Vector2(56, 30), 3.4)
		UI.outline(UI.label(trade, "明早黑市", Rect2(85, 6, 150, 46), 23, Art.BRIGHT), 4, Art.BLACK)
		UI.tip(trade, "灰帽商人将在营地出售少量燃料。")
	Tool.new().make(layer, "close", "收摊", Rect2(1141, 679, 250, 99), _finish, "进入第 %d 天   ·   Enter" % (int(Game.s.day) + 1))


func _notes(r: Dictionary) -> void:
	var note := UI.layer(layer, Rect2(619, 610, 448, 95))
	if r.clue > 0:
		var who: String = Shift.GUESTS[shift.d.informant][0]
		UI.icon(note, "signal", Vector2(19, 22), 2.65)
		UI.label(note, who, Rect2(44, 0, 227, 41), 21, Art.OXIDE)
		UI.label(note, "%d / 3" % r.clue, Rect2(310, 0, 118, 41), 20, Art.OXIDE, UI.RIGHT)
		var clue := Game.clue_text(int(r.clue))
		UI.label(note, clue.get_slice("。", 0) + "。", Rect2(2, 34, 446, 58), 20, Art.PRINT)
		UI.tip(note, clue)
	else:
		var best := ""
		for id in r.dishes:
			if best.is_empty() or r.dishes[id] > r.dishes[best]:
				best = id
		if best.is_empty():
			UI.label(note, "今夜无客用餐", Rect2(8, 24, 320, 44), 22, Art.BROWN)
		else:
			UI.icon(note, best, Vector2(42, 48), 5.3)
			UI.label(note, "本夜最畅销", Rect2(96, 9, 290, 35), 18, Art.BROWN)
			UI.label(note, "%s    ×%d" % [Game.item_name(best), r.dishes[best]], Rect2(96, 42, 335, 40), 24, Art.PRINT)
		UI.tip(note, "每晚至少招待三位客人可获得一条情报。\n最后一条需要招待星际客人。")
	var task := UI.layer(layer, Rect2(619, 711, 447, 51))
	if not Game.s.quest.is_empty():
		var q: Dictionary = Game.s.quest
		UI.icon(task, q.item, Vector2(24, 26), 2.8)
		var title := "新委托" if r.quest else "委托"
		UI.label(task, "%s   %s ×%d" % [title, Game.item_name(q.item), q.qty], Rect2(51, 0, 276, 50), 20, Art.PRINT)
		UI.icon(task, "coin", Vector2(350, 25), 2.1)
		UI.label(task, "+%d" % q.reward, Rect2(370, 0, 78, 50), 19, Art.BROWN)
		UI.tip(task, q.client + "   ·   " + Game.quest_text())
	else:
		UI.label(task, "流失 %d 位" % r.lost, Rect2(8, 0, 315, 49), 20, Art.BROWN)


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
		Sound.fx(CUES[event], pan)
	if line.is_empty() or seat < 0 or stage != "service":
		return
	if speech_left > -0.8 and not event in ["angry", "guard", "clue"]:
		return
	if is_instance_valid(speech):
		speech.queue_free()
	speech = Marks.bubble(layer, line, room.seat(seat).x)
	speech_left = 1.85


func _refresh() -> void:
	prestige.text = str(Game.s.rep)
	credits.text = str(Game.s.credits)
	var r: Dictionary = shift.d.report
	count.text = "%d / %d" % [r.served, r.total]
	if stage == "service":
		yeast.text = "+%d" % r.yeast
		_orders()


func _process(delta: float) -> void:
	if closing or is_queued_for_deletion():
		return
	if Game.settings.hints != hints:
		_build()
	var elapsed := minf(delta, 0.25) * (float(shift.d.speed) if stage == "service" else 1.0)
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
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key: int = event.keycode
	var num := NUMBERS.find(key)
	match stage:
		"prep":
			if num >= 0: _select(num)
			elif key in [KEY_LEFT, KEY_A]: _cycle(-1)
			elif key in [KEY_RIGHT, KEY_D]: _cycle(1)
			elif key == KEY_R: _reserve()
			elif key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]: _begin()
			else: return
		"service":
			if num >= 0 and num < cards.size(): _choose(num)
			elif key == KEY_SPACE: _choose()
			elif key == KEY_T: _tea()
			elif key == KEY_X: _speed()
			else: return
		"report":
			if key in [KEY_ENTER, KEY_KP_ENTER] and stage_time > 0.2: _finish()
			else: return
	get_viewport().set_input_as_handled()
