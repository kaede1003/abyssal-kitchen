extends Control
## Focused Live2D Visiting NPC Dialogue & Commission Console.
## - Single top-right X close button (Esc / E also close — zero duplicate exit buttons).
## - Reactive contextual banter in the dialogue box (no static character bio).
## - Strictly scoped to THIS visitor: Starport Quest, Visitor Micro-Order, and
##   a single dedicated seat-reservation button ONLY if this NPC is a Regular.
signal closed
signal open_commissions

const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const Dial = preload("res://game/ui/instruments.gd")
const Cast = preload("res://game/art/cast.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const VisitorLive2D = preload("res://game/art/visitor_live2d.gd")
const Regulars = preload("res://game/food/regulars.gd")

# Visitors who are actual diner regulars get a dedicated personal seat-reservation toggle.
const VISITOR_REGULAR := {
	"quest_scholar": "moss",
	"quest_critic": "mole",
	"caravan_jelly": "slug",
}

const GREET_BANTER := [
	"主厨，刚下井回来吗？今天收成怎么样？",
	"闻到飞船里的香味了，顺路来打个招呼！",
	"正好停靠在甲板边，有份新单子想请你看看。",
	"外头风势不错，今天适合开炉！",
]
const TAP_BANTER := [
	"哈哈，别光看我啦，看看右边的委托单吧！",
	"今晚要是开店，我可不会错过的！",
	"深井下面的食材，越深越鲜嫩呢。",
	"听说最近飞船装潢越来越讲究了！",
]

var visitor: Dictionary = {}
var spec: Dictionary = {}
var clock := 0.0
var happy_t := 0.0
var speech_line := ""
var banner_msg := ""
var banner_t := 0.0
var content_layer: Control
var _banter_idx := 0


func setup(v: Dictionary, _start_tab := 0) -> void:
	visitor = v
	spec = SurfaceWorld.visitor_spec(str(v.get("id", "quest_courier")))
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var seen := int(surf.talked.get(str(spec.id), 0))
	surf.talked[str(spec.id)] = seen + 1
	_banter_idx = seen
	speech_line = GREET_BANTER[seen % GREET_BANTER.size()]


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Single clean close control at top-right (Esc / E also close — zero redundant exit buttons!)
	Dial.key(self, "close", Rect2(1332, 26, 64, 64), closed.emit, "关闭  Esc", "", "plain", 1.25)
	# Clicking the Live2D portrait triggers playful reactive banter
	var tap := Ink.key(self, Rect2(74, 144, 482, 412), _on_portrait_tap, "", func(_b): pass)
	tap.name = "PortraitTap"
	content_layer = UI.layer(self, UI.RECT)
	_rebuild_actions()


func _process(dt: float) -> void:
	if Game.settings.motion:
		clock += dt
		queue_redraw()
	if happy_t > 0.0:
		happy_t = maxf(0.0, happy_t - dt)
	if banner_t > 0.0:
		banner_t = maxf(0.0, banner_t - dt)
		if banner_t <= 0.0:
			banner_msg = ""
		queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo:
		return
	if e.keycode == KEY_E:
		get_viewport().set_input_as_handled()
		closed.emit()


func _say(line: String, cheer := false) -> void:
	speech_line = line
	if cheer:
		happy_t = 1.8
	queue_redraw()


func _on_portrait_tap() -> void:
	_banter_idx += 1
	_say(TAP_BANTER[_banter_idx % TAP_BANTER.size()], true)
	Sound.fx("select")


func _regular_kind() -> String:
	var vid := str(spec.get("id", ""))
	if VISITOR_REGULAR.has(vid) and Regulars.available():
		return str(VISITOR_REGULAR[vid])
	return ""


func _ink_accent(c: Color) -> Color:
	return c.darkened(0.38) if c.get_luminance() > 0.40 else c


func _rebuild_actions() -> void:
	UI.clear(content_layer)
	var s := Game.s
	var vid := str(spec.get("id", "quest_courier"))
	var reg_kind := _regular_kind()

	# 1. Main Starport Quest Card (634, 148, 734, 232)
	var q_card := UI.layer(content_layer, Rect2(634, 148, 734, 232))
	q_card.draw.connect(func():
		var st := UI.box(Color("faf1dcfa"), Color("16695e77"), 10, 1)
		q_card.draw_style_box(st, Rect2(Vector2.ZERO, q_card.size))
		Ink.text(q_card, Vector2(22, 34), "星港物资委托", 22, Ink.Aqua, 260, HORIZONTAL_ALIGNMENT_LEFT, false)
	)
	if s.quest.is_empty():
		Ink.label(q_card, "暂无进行中的委托", Rect2(22, 62, 400, 38), 18, Ink.Fog)
		var btn_accept := Ink.main(q_card, Rect2(22, 132, 264, 68), "journal", "接取新委托", _accept_quest, "接取一份星港物资委托")
		btn_accept.name = "AcceptQuest"
		btn_accept.mouse_entered.connect(_say.bind("要接这批新单子吗？报酬相当丰厚呢！"))
	else:
		var q: Dictionary = s.quest
		var item_id := str(q.item)
		var have := Game.count(item_id)
		var need := int(q.qty)
		var ready := have >= need
		var q_body := UI.layer(q_card, Rect2(22, 54, 420, 156))
		q_body.draw.connect(func():
			q_body.draw_style_box(UI.box(Color("f2e4c6"), Color("7d583066"), 8, 1), Rect2(0, 16, 68, 68))
			Cast.item(q_body, Vector2(34, 50), item_id, 3.6)
			Ink.text(q_body, Vector2(84, 40), "交付 %d 份%s" % [need, Game.item_name(item_id)], 22, Ink.White, 320, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(q_body, Vector2(84, 70), "委托人  %s" % str(q.client), 16, Ink.Fog, 320, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(q_body, Vector2(84, 100), "赏金 %d 星币   口碑 +3" % int(q.reward), 17, Ink.Gold, 320, HORIZONTAL_ALIGNMENT_LEFT, false)
			var pct := clampf(float(have) / maxf(1.0, float(need)), 0.0, 1.0)
			q_body.draw_rect(Rect2(0, 124, 356, 12), Color("e0cca4"))
			q_body.draw_rect(Rect2(1, 125, 354.0 * pct, 10), Color("1f7a6d") if ready else Color("c98224"))
			Ink.text(q_body, Vector2(366, 136), "%d/%d" % [have, need], 15, Ink.Aqua if ready else Ink.Fog, 54, HORIZONTAL_ALIGNMENT_LEFT, false)
		)
		if ready:
			var btn_del := Ink.main(q_card, Rect2(452, 124, 258, 68), item_id, "立即交付", _deliver_quest, "交付物资并领取赏金")
			btn_del.name = "DeliverQuest"
			btn_del.mouse_entered.connect(_say.bind("货都齐啦！快交给我结账吧！"))
		else:
			var status_pill := UI.layer(q_card, Rect2(560, 138, 146, 36))
			status_pill.draw.connect(func():
				Ink.pill(status_pill, Rect2(Vector2.ZERO, status_pill.size), "采集中", Ink.Fog, 16)
			)

	# 2. Visitor Personal Daily Micro-Order Card (634, 400, 734, 212)
	var micro := SurfaceWorld.micro_order_available(s, vid)
	var m_card := UI.layer(content_layer, Rect2(634, 400, 734, 212))
	m_card.draw.connect(func():
		var st := UI.box(Color("faf1dcfa"), Color("9a520d77"), 10, 1)
		m_card.draw_style_box(st, Rect2(Vector2.ZERO, m_card.size))
		Ink.text(m_card, Vector2(22, 34), "来访随手小委托", 22, Ink.Gold, 260, HORIZONTAL_ALIGNMENT_LEFT, false)
	)
	if micro.is_empty():
		Ink.label(m_card, "今日委托已完成 ✓", Rect2(22, 92, 420, 44), 20, Ink.Aqua)
	else:
		var m_item := str(micro.item)
		var m_qty := int(micro.qty)
		var m_have := Game.count(m_item)
		var m_ready := m_have >= m_qty
		var m_body := UI.layer(m_card, Rect2(22, 54, 420, 138))
		m_body.draw.connect(func():
			m_body.draw_style_box(UI.box(Color("f2e4c6"), Color("9a520d66"), 8, 1), Rect2(0, 14, 64, 64))
			Cast.item(m_body, Vector2(32, 46), m_item, 3.4)
			Ink.text(m_body, Vector2(80, 38), str(micro.label), 20, Ink.White, 330, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(m_body, Vector2(80, 68), "赏金 %d 星币   口碑 +%d" % [int(micro.reward), int(micro.rep)], 17, Ink.Gold, 330, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(m_body, Vector2(80, 98), "仓库持有  %d / %d" % [m_have, m_qty], 16, Ink.Aqua if m_ready else Ink.Fog, 300, HORIZONTAL_ALIGNMENT_LEFT, false)
		)
		var btn_m := Ink.main(m_card, Rect2(452, 110, 258, 66), m_item, "提交样品", _complete_micro, "提交需求样品")
		btn_m.disabled = not m_ready
		btn_m.name = "CompleteMicro"
		btn_m.mouse_entered.connect(_say.bind("要是有多余的%s，顺手分我一点吧！" % Game.item_name(m_item)))

	# 3. Single Personal Seat-Reservation Button — ONLY shown if THIS specific NPC is a Regular!
	if not reg_kind.is_empty():
		var is_pin := (Regulars.pinned() == reg_kind)
		var wish_dish := Regulars.dish(reg_kind)
		var btn_reg := Ink.key(content_layer, Rect2(634, 636, 734, 96), _toggle_regular.bind(reg_kind), "", func(b: Button):
			var hot := b.is_hovered()
			var bg := Color("f3dfad") if is_pin else (Color("fff6e3") if hot else Color("f6e8c8"))
			var rim := Ink.Gold if is_pin else (Ink.Aqua if hot else Color("7d583088"))
			b.draw_style_box(UI.box(bg, rim, 10, 2 if is_pin else 1), Rect2(Vector2.ZERO, b.size))
			Cast.item(b, Vector2(44, 48), "dinner", 3.3)
			Ink.text(b, Vector2(84, 40), "今晚留席 · %s" % wish_dish, 20, Ink.Gold if is_pin else Ink.White, 420, HORIZONTAL_ALIGNMENT_LEFT, false)
			var stars := "★".repeat(Regulars.rank(reg_kind)) + "☆".repeat(3 - Regulars.rank(reg_kind))
			Ink.text(b, Vector2(84, 70), "常客熟度  %s" % stars, 16, Ink.Gold if Regulars.rank(reg_kind) > 0 else Ink.Fog, 320, HORIZONTAL_ALIGNMENT_LEFT, false)
			var tag_txt := "已留席" if is_pin else "为 TA 留席"
			Ink.pill(b, Rect2(560, 28, 150, 40), tag_txt, Ink.Gold if is_pin else Ink.Aqua, 17)
		)
		btn_reg.name = "Regular_" + reg_kind
		btn_reg.mouse_entered.connect(_say.bind("今晚能帮我留个位子吗？最惦记%s了！" % wish_dish if not is_pin else "座位已经留好啦，今晚见！"))

	queue_redraw()


func _toggle_regular(kind: String) -> void:
	if Regulars.invite(kind):
		var pin := Regulars.pinned()
		if pin == kind:
			_say("太好了！今晚一定准时来捧场！", true)
			banner_msg = "已为 TA 预留今晚首席"
		else:
			_say("没关系，下次有空再来蹭饭！", false)
			banner_msg = "已取消今晚留席"
		banner_t = 2.2
		Sound.fx("select")
		_rebuild_actions()
	else:
		Sound.fx("deny")


func _accept_quest() -> void:
	if Game.offer_quest():
		var q: Dictionary = Game.s.quest
		_say("拜托你啦！凑齐 %d 份%s 再来找我！" % [int(q.qty), Game.item_name(str(q.item))], true)
		banner_msg = "已接取  %s ×%d" % [Game.item_name(str(q.item)), int(q.qty)]
		banner_t = 2.4
		Sound.fx("select")
		Game.save_game()
		_rebuild_actions()


func _deliver_quest() -> void:
	if Game.deliver():
		_say("品质一流！这是赏金，合作愉快！", true)
		banner_msg = "委托交付完成"
		banner_t = 2.4
		_rebuild_actions()


func _complete_micro() -> void:
	if SurfaceWorld.complete_micro_order(Game, str(spec.id)):
		_say("谢啦主厨，正好派上大用场！", true)
		banner_msg = "小委托完成"
		banner_t = 2.4
		_rebuild_actions()


func _draw() -> void:
	draw_rect(UI.RECT, Color("160e07dc"))
	var accent := _ink_accent(spec.get("accent", Ink.Aqua))

	# Header bar (clean single-rim plate, ONLY one X close button at top-right)
	Ink.console_frame(self, Rect2(44, 18, 1352, 78), 0.96, accent)
	Cast.item(self, Vector2(1118, 57), "coin", 3.1)
	Ink.text(self, Vector2(1152, 66), str(Game.s.credits), 26, Ink.Gold, 160)
	Ink.text(self, Vector2(420, 54), str(spec.get("name", "来访专员")), 28, Ink.White, 540, UI.CENTER)
	Ink.text(self, Vector2(420, 82), str(spec.get("title", "来访")), 16, accent, 540, UI.CENTER)

	# Left Live2D Animated Visitor Portrait & Reactive Banter Box
	Ink.console_frame(self, Rect2(44, 114, 542, 650), 0.95, accent)
	var portrait_rect := Rect2(74, 144, 482, 412)
	var act := "greet" if happy_t > 0.0 else "talk"
	VisitorLive2D.draw_portrait(self, str(spec.get("id", "quest_courier")), portrait_rect, act, clock)

	var box_r := Rect2(74, 576, 482, 158)
	draw_style_box(UI.box(Color("faf1dcfa"), Color(accent, 0.60), 10, 1), box_r)
	Ink.text(self, Vector2(96, 610), L10n.t(str(spec.get("name", ""))), 19, accent, 440, HORIZONTAL_ALIGNMENT_LEFT, false)
	draw_multiline_string(UI.FONT, Vector2(96, 646), L10n.t(speech_line), HORIZONTAL_ALIGNMENT_LEFT, 438.0, 19, 4, Ink.White)

	if not banner_msg.is_empty() and banner_t > 0.0:
		Ink.pill(self, Rect2(114, 524, 402, 38), banner_msg, Ink.Gold, 18)

	# Right Task Console Frame (clean, zero clutter!)
	Ink.console_frame(self, Rect2(606, 114, 790, 650), 0.96, Ink.Gold)
