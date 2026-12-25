extends Control
## Focused Live2D Visiting NPC Dialogue & Commission Console.
## - Single top-right X close button (Esc / E also close — zero duplicate exit buttons).
## - Reactive contextual banter in the dialogue box (no static character bio).
## - Strictly scoped to THIS visitor: Starport Quest and Visitor Micro-Order.
signal closed
signal open_commissions

const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const Dial = preload("res://game/ui/instruments.gd")
const Cast = preload("res://game/art/cast.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const VisitorLive2D = preload("res://game/art/visitor_live2d.gd")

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


func _ink_accent(c: Color) -> Color:
	return c.darkened(0.38) if c.get_luminance() > 0.40 else c


func _rebuild_actions() -> void:
	UI.clear(content_layer)
	var s := Game.s
	var vid := str(spec.get("id", "quest_courier"))

	# 1. Main Starport Quest Card (634, 148, 734, 286)
	var q_card := UI.layer(content_layer, Rect2(634, 148, 734, 286))
	q_card.draw.connect(func():
		var st := UI.box(Color("faf1dcfa"), Color("16695e77"), 10, 1)
		q_card.draw_style_box(st, Rect2(Vector2.ZERO, q_card.size))
		Ink.text(q_card, Vector2(22, 38), "星港物资委托", 23, Ink.Aqua, 280, HORIZONTAL_ALIGNMENT_LEFT, false)
		q_card.draw_line(Vector2(22, 54), Vector2(712, 54), Color("16695e3a"), 1.5)
	)
	if s.quest.is_empty():
		Ink.label(q_card, "暂无进行中的委托", Rect2(22, 76, 420, 40), 20, Ink.White)
		Ink.label(q_card, "筹集深井食材与矿石，交付委托换取星币与餐厅口碑。", Rect2(22, 118, 660, 36), 16, Ink.Fog)
		var btn_accept := Ink.main(q_card, Rect2(22, 182, 268, 70), "journal", "接取新委托", _accept_quest, "接取一份星港物资委托")
		btn_accept.name = "AcceptQuest"
		btn_accept.mouse_entered.connect(_say.bind("要接这批新单子吗？报酬相当丰厚呢！"))
	else:
		var q: Dictionary = s.quest
		var item_id := str(q.item)
		var have := Game.count(item_id)
		var need := int(q.qty)
		var ready := have >= need
		var q_body := UI.layer(q_card, Rect2(22, 70, 420, 188))
		q_body.draw.connect(func():
			q_body.draw_style_box(UI.box(Color("f2e4c6"), Color("7d583066"), 8, 1), Rect2(0, 18, 72, 72))
			Cast.item(q_body, Vector2(36, 54), item_id, 3.8)
			Ink.text(q_body, Vector2(88, 44), "交付 %d 份%s" % [need, Game.item_name(item_id)], 23, Ink.White, 324, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(q_body, Vector2(88, 76), "委托人  %s" % str(q.client), 17, Ink.Fog, 324, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(q_body, Vector2(88, 108), "赏金 %d 星币   口碑 +3" % int(q.reward), 18, Ink.Gold, 324, HORIZONTAL_ALIGNMENT_LEFT, false)
			var pct := clampf(float(have) / maxf(1.0, float(need)), 0.0, 1.0)
			q_body.draw_rect(Rect2(0, 144, 356, 14), Color("e0cca4"))
			q_body.draw_rect(Rect2(1, 145, 354.0 * pct, 12), Color("1f7a6d") if ready else Color("c98224"))
			Ink.text(q_body, Vector2(366, 157), "%d/%d" % [have, need], 16, Ink.Aqua if ready else Ink.Fog, 54, HORIZONTAL_ALIGNMENT_LEFT, false)
		)
		if ready:
			var btn_del := Ink.main(q_card, Rect2(452, 166, 258, 70), item_id, "立即交付", _deliver_quest, "交付物资并领取赏金")
			btn_del.name = "DeliverQuest"
			btn_del.mouse_entered.connect(_say.bind("货都齐啦！快交给我结账吧！"))
		else:
			var status_pill := UI.layer(q_card, Rect2(552, 182, 156, 40))
			status_pill.draw.connect(func():
				Ink.pill(status_pill, Rect2(Vector2.ZERO, status_pill.size), "采集中", Ink.Fog, 17)
			)

	# 2. Visitor Personal Daily Micro-Order Card (634, 458, 734, 274)
	var micro := SurfaceWorld.micro_order_available(s, vid)
	var m_card := UI.layer(content_layer, Rect2(634, 458, 734, 274))
	m_card.draw.connect(func():
		var st := UI.box(Color("faf1dcfa"), Color("9a520d77"), 10, 1)
		m_card.draw_style_box(st, Rect2(Vector2.ZERO, m_card.size))
		Ink.text(m_card, Vector2(22, 38), "来访随手小委托", 23, Ink.Gold, 280, HORIZONTAL_ALIGNMENT_LEFT, false)
		m_card.draw_line(Vector2(22, 54), Vector2(712, 54), Color("9a520d3a"), 1.5)
	)
	if micro.is_empty():
		Ink.label(m_card, "今日委托已完成 ✓", Rect2(22, 112, 440, 44), 22, Ink.Aqua)
		Ink.label(m_card, "谢啦主厨，明日再来顺路捎带新需求。", Rect2(22, 160, 560, 36), 17, Ink.Fog)
	else:
		var m_item := str(micro.item)
		var m_qty := int(micro.qty)
		var m_have := Game.count(m_item)
		var m_ready := m_have >= m_qty
		var m_body := UI.layer(m_card, Rect2(22, 72, 420, 168))
		m_body.draw.connect(func():
			m_body.draw_style_box(UI.box(Color("f2e4c6"), Color("9a520d66"), 8, 1), Rect2(0, 18, 72, 72))
			Cast.item(m_body, Vector2(36, 54), m_item, 3.8)
			Ink.text(m_body, Vector2(88, 44), str(micro.label), 21, Ink.White, 324, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(m_body, Vector2(88, 78), "赏金 %d 星币   口碑 +%d" % [int(micro.reward), int(micro.rep)], 18, Ink.Gold, 324, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(m_body, Vector2(88, 112), "仓库持有  %d / %d" % [m_have, m_qty], 17, Ink.Aqua if m_ready else Ink.Fog, 300, HORIZONTAL_ALIGNMENT_LEFT, false)
		)
		var btn_m := Ink.main(m_card, Rect2(452, 156, 258, 70), m_item, "提交样品", _complete_micro, "提交需求样品")
		btn_m.disabled = not m_ready
		btn_m.name = "CompleteMicro"
		btn_m.mouse_entered.connect(_say.bind("要是有多余的%s，顺手分我一点吧！" % Game.item_name(m_item)))

	queue_redraw()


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
