extends Control
## Stylized Live2D Quest / Task NPC dialogue & commission console.
## Displays a large real-time Live2D animated alien visitor on the left and
## interactive quest acceptance, instant delivery, and daily visitor micro-orders on the right.
signal closed
signal open_commissions

const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const Dial = preload("res://game/ui/instruments.gd")
const Cast = preload("res://game/art/cast.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const VisitorLive2D = preload("res://game/art/visitor_live2d.gd")

var visitor: Dictionary = {}
var spec: Dictionary = {}
var clock := 0.0
var happy_t := 0.0
var line_idx := 0
var banner_msg := ""
var banner_t := 0.0
var content_layer: Control


func setup(v: Dictionary) -> void:
	visitor = v
	spec = SurfaceWorld.visitor_spec(str(v.get("id", "quest_courier")))
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	line_idx = int(surf.talked.get(str(spec.id), 0))
	surf.talked[str(spec.id)] = line_idx + 1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var back := Ink.link(self, Rect2(56, 28, 280, 58), "", "‹  返回飞船旁", closed.emit, "返回  Esc", Ink.Fog, 23)
	back.name = "Back"
	Dial.key(self, "close", Rect2(1332, 26, 64, 64), closed.emit, "关闭  Esc", "", "plain", 1.25)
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


func _rebuild_actions() -> void:
	UI.clear(content_layer)
	var s := Game.s
	var vid := str(spec.get("id", "quest_courier"))

	# 1. Main Quest Card (Game.s.quest) — Right Top Panel (634, 188, 734, 212)
	var q_card := UI.layer(content_layer, Rect2(634, 188, 734, 212))
	q_card.draw.connect(func():
		q_card.draw_rect(Rect2(Vector2.ZERO, q_card.size), Color("0e1c2ee0"))
		q_card.draw_rect(Rect2(Vector2.ZERO, q_card.size), Color("68c8d888"), false, 1.5)
		Ink.text(q_card, Vector2(22, 34), "星港物资委托", 22, Ink.Aqua, 260, HORIZONTAL_ALIGNMENT_LEFT, false)
	)
	if s.quest.is_empty():
		Ink.label(q_card, "当前暂无进行中的星港委托，可立即接取新订单。", Rect2(22, 52, 690, 38), 18, Ink.Fog)
		var btn_accept := Ink.main(q_card, Rect2(22, 118, 286, 66), "journal", "接取新委托", _accept_quest, "接取一份星港物资委托")
		btn_accept.name = "AcceptQuest"
	else:
		var q: Dictionary = s.quest
		var item_id := str(q.item)
		var have := Game.count(item_id)
		var need := int(q.qty)
		var ready := have >= need
		var q_body := UI.layer(q_card, Rect2(22, 50, 420, 146))
		q_body.draw.connect(func():
			q_body.draw_rect(Rect2(0, 14, 68, 68), Color("09131fd8"))
			q_body.draw_rect(Rect2(0, 14, 68, 68), Color("68c8d866"), false, 1.4)
			Cast.item(q_body, Vector2(34, 48), item_id, 3.6)
			Ink.text(q_body, Vector2(84, 38), "交付 %d 份%s" % [need, Game.item_name(item_id)], 22, Ink.White, 320, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(q_body, Vector2(84, 68), "委托人  %s" % str(q.client), 16, Ink.Fog, 320, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(q_body, Vector2(84, 98), "赏金 %d 星币   口碑 +3" % int(q.reward), 17, Ink.Gold, 320, HORIZONTAL_ALIGNMENT_LEFT, false)
			var pct := clampf(float(have) / maxf(1.0, float(need)), 0.0, 1.0)
			q_body.draw_rect(Rect2(0, 116, 360, 14), Color("091220e0"))
			q_body.draw_rect(Rect2(1, 117, 358.0 * pct, 12), Color("5fe3a8") if ready else Color("58b4e6"))
			Ink.text(q_body, Vector2(370, 129), "%d/%d" % [have, need], 15, Ink.Aqua if ready else Ink.Fog, 50, HORIZONTAL_ALIGNMENT_LEFT, false)
		)
		if ready:
			var btn_del := Ink.main(q_card, Rect2(452, 112, 260, 68), item_id, "立即交付", _deliver_quest, "从仓库交付物资并领取赏金")
			btn_del.name = "DeliverQuest"
		else:
			Ink.label(q_card, "在飞船周围下井采集后即可交付", Rect2(448, 126, 266, 46), 16, Ink.Fog, UI.RIGHT)

	# 2. Visitor Daily Micro-Order Card — Right Middle Panel (634, 420, 734, 198)
	var micro := SurfaceWorld.micro_order_available(s, vid)
	var m_card := UI.layer(content_layer, Rect2(634, 420, 734, 198))
	m_card.draw.connect(func():
		m_card.draw_rect(Rect2(Vector2.ZERO, m_card.size), Color("101b2de0"))
		m_card.draw_rect(Rect2(Vector2.ZERO, m_card.size), Color("f0b75e77"), false, 1.5)
		Ink.text(m_card, Vector2(22, 34), "来访随手小委托", 22, Ink.Gold, 260, HORIZONTAL_ALIGNMENT_LEFT, false)
	)
	if micro.is_empty():
		Ink.label(m_card, "今日的来访小委托已完成 ✓   明天来访时再见！", Rect2(22, 86, 690, 44), 19, Ink.Aqua)
	else:
		var m_item := str(micro.item)
		var m_qty := int(micro.qty)
		var m_have := Game.count(m_item)
		var m_ready := m_have >= m_qty
		var m_body := UI.layer(m_card, Rect2(22, 50, 420, 134))
		m_body.draw.connect(func():
			m_body.draw_rect(Rect2(0, 12, 64, 64), Color("09131fd8"))
			m_body.draw_rect(Rect2(0, 12, 64, 64), Color("f0b75e66"), false, 1.4)
			Cast.item(m_body, Vector2(32, 44), m_item, 3.4)
			Ink.text(m_body, Vector2(80, 36), str(micro.label), 20, Ink.White, 330, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(m_body, Vector2(80, 66), "赏金 %d 星币   口碑 +%d" % [int(micro.reward), int(micro.rep)], 17, Ink.Gold, 330, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(m_body, Vector2(80, 96), "仓库持有：%d / %d" % [m_have, m_qty], 16, Ink.Aqua if m_ready else Ink.Fog, 300, HORIZONTAL_ALIGNMENT_LEFT, false)
		)
		var btn_m := Ink.main(m_card, Rect2(452, 102, 260, 64), m_item, "提交样品", _complete_micro, "提交需求物品并领取奖励")
		btn_m.disabled = not m_ready
		btn_m.name = "CompleteMicro"

	# 3. Exploration Commissions shortcut bar if unlocked & ready
	var ready_comm := 0
	if s.world.has("journey"):
		for item: Dictionary in Game.Commissions.offers(s):
			if item.ready:
				ready_comm += 1
	if ready_comm > 0:
		var btn_c := Ink.link(content_layer, Rect2(634, 634, 340, 56), "journal", "有 %d 项探索委托可领取 ›" % ready_comm,
			func():
				closed.emit()
				open_commissions.emit(),
			"前往探索档案领取委托赏金", Ink.Aqua, 20)
		btn_c.name = "OpenCommissions"

	var btn_bye := Ink.link(content_layer, Rect2(1148, 634, 220, 56), "", "暂别  [Esc]", closed.emit, "结束对话", Ink.Fog, 20)
	btn_bye.name = "ByeBtn"
	queue_redraw()


func _accept_quest() -> void:
	if Game.offer_quest():
		happy_t = 2.0
		var q: Dictionary = Game.s.quest
		banner_msg = "%s  %s ×%d" % [L10n.t("已接取新委托"), Game.item_name(str(q.item)), int(q.qty)]
		banner_t = 2.6
		Sound.fx("select")
		Game.save_game()
		_rebuild_actions()


func _deliver_quest() -> void:
	if Game.deliver():
		happy_t = 2.4
		banner_msg = "委托交付完成！"
		banner_t = 2.6
		_rebuild_actions()


func _complete_micro() -> void:
	if SurfaceWorld.complete_micro_order(Game, str(spec.id)):
		happy_t = 2.4
		banner_msg = "来访小委托完成！"
		banner_t = 2.6
		_rebuild_actions()


func _draw() -> void:
	draw_rect(UI.RECT, Color("050e1de8"))
	var accent: Color = spec.get("accent", Ink.Aqua)
	# Subtle maritime diamond backdrop grid
	for i in range(0, 1440, 64):
		for j in range(96, 790, 64):
			var p := Vector2(i + 32 * ((j / 64) % 2), j)
			draw_polyline(PackedVector2Array([p + Vector2(-28, 0), p + Vector2(0, -28), p + Vector2(28, 0), p + Vector2(0, 28), p + Vector2(-28, 0)]), Color("48719010"), 1.5)

	# Header bar
	Ink.console_frame(self, Rect2(44, 18, 1352, 78), 0.92, accent)
	Cast.item(self, Vector2(1118, 57), "coin", 3.1)
	Ink.text(self, Vector2(1152, 66), str(Game.s.credits), 26, Ink.Gold, 160)
	Ink.text(self, Vector2(420, 54), str(spec.get("name", "来访专员")), 28, Ink.White, 540, UI.CENTER)
	Ink.text(self, Vector2(420, 82), str(spec.get("title", "任务来访")), 16, accent, 540, UI.CENTER)

	# Left Live2D Animated Visitor Bust Console
	Ink.console_frame(self, Rect2(44, 114, 542, 650), 0.90, accent)
	var portrait_rect := Rect2(74, 144, 482, 412)
	var act := "greet" if happy_t > 0.0 else "talk"
	VisitorLive2D.draw_portrait(self, str(spec.get("id", "quest_courier")), portrait_rect, act, clock)
	# Live dialogue speech card under the Live2D portrait
	var lines: Array = spec.get("lines", ["主厨你好！"])
	var speech := L10n.t(str(lines[line_idx % lines.size()]))
	draw_rect(Rect2(74, 576, 482, 158), Color("0a1524e6"))
	draw_rect(Rect2(74, 576, 482, 158), Color(accent, 0.55), false, 1.5)
	Ink.text(self, Vector2(92, 608), "「" + L10n.t(str(spec.get("name", ""))) + "」", 18, accent, 446, HORIZONTAL_ALIGNMENT_LEFT, false)
	draw_multiline_string(UI.FONT, Vector2(92, 642), speech, HORIZONTAL_ALIGNMENT_LEFT, 446.0, 18, 4, Ink.White)

	if not banner_msg.is_empty() and banner_t > 0.0:
		Ink.pill(self, Rect2(114, 524, 402, 40), banner_msg, Ink.Gold, 18)

	# Right Task Board Console Frame
	Ink.console_frame(self, Rect2(606, 114, 790, 650), 0.92, Ink.Gold)
	Ink.text(self, Vector2(634, 156), "来访委托清单", 24, Ink.Gold, 280, HORIZONTAL_ALIGNMENT_LEFT, false)
	Ink.pill(self, Rect2(1182, 134, 184, 30), "对话期间暂停离场", Ink.Aqua, 14)
	draw_line(Vector2(634, 174), Vector2(1366, 174), Color("5f89a344"), 1.5)
	draw_line(Vector2(634, 706), Vector2(1366, 706), Color("5f89a338"), 1.5)
	Ink.text(self, Vector2(634, 740), "商队与任务专员会定时途经飞船旁，结束停留后将启程离开", 16, Ink.Fog, 732, UI.RIGHT, false)
