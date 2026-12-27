extends Control
## Hand-painted parchment Demo Finale & Steam Wishlist CTA ceremony modal.
## Triggered when completing the S2 capstone quest, defeating S2 Mid-Boss + S2 quests,
## reaching the 700m Demo Abyssal Seal, or opened manually from Title / Pause menus.
## Closing allows players to continue freely exploring S1–S2, farming gems & running the diner.

signal continue_requested
signal title_requested

const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const Demo = preload("res://game/core/demo.gd")

const KEYART: Texture2D = preload("res://game/art/v42/demo_finale_keyart.png")
const BADGE: Texture2D = preload("res://game/art/v42/demo_badge_ribbon.png")
const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")

const INK_DARK := Color("2b1b0e")
const INK_WALNUT := Color("5e3e22")
const INK_TEAL := Color("16695e")
const INK_OCHRE := Color("9a520d")
const PARCH_LIGHT := Color("faf1dc")
const PARCH_DARK := Color("ead7b0")
const SEPIA_RIM := Color("8b663b")

var _from_title := false
var _clock := 0.0
var _summary: Dictionary = {}
var _wishlist_status := ""
var _status_lbl: Label
var _canvas: Control


func setup(from_title: bool = false) -> void:
	_from_title = from_title
	if Game.playing and not from_title:
		Demo.mark_finale_seen(Game.s)
		_summary = Demo.collect_summary(Game.s)
	else:
		_summary = {}


func _ready() -> void:
	name = "DemoFinaleModal"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = UI.RECT.size
	_build()


func _process(dt: float) -> void:
	_clock += dt
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _build() -> void:
	UI.clear(self)
	UI.swatch(self, UI.RECT, Color("120b06d6"))
	var plate := Ink.backplate(self, Rect2(106, 46, 1228, 718), 0.99)
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UI.place(plate, _canvas, Rect2(Vector2.ZERO, plate.size))
	_canvas.draw.connect(_draw_content)

	# Bottom CTA bar (Wishlist primary, Continue Freeplay / Close, Return to Title)
	var by := 634.0
	if _from_title:
		var wish_btn := UI.button(plate, "加入 Steam 愿望单", Rect2(314, by, 310, 56), _on_wishlist, "primary", 22)
		wish_btn.name = "DemoWishlistBtn"
		var back_btn := UI.button(plate, "返回标题", Rect2(648, by, 266, 56), _on_continue, "default", 21)
		back_btn.name = "DemoContinueBtn"
	else:
		var wish_btn := UI.button(plate, "加入 Steam 愿望单", Rect2(146, by, 300, 56), _on_wishlist, "primary", 22)
		wish_btn.name = "DemoWishlistBtn"
		var cont_btn := UI.button(plate, "继续自由试玩", Rect2(474, by, 280, 56), _on_continue, "mint", 22)
		cont_btn.name = "DemoContinueBtn"
		var title_btn := UI.button(plate, "保存并返回标题", Rect2(782, by, 298, 56), _on_return_title, "default", 21)
		title_btn.name = "DemoTitleBtn"

	_status_lbl = UI.label(plate, "", Rect2(48, 594, 1132, 30), 16, INK_TEAL, UI.CENTER)
	_status_lbl.name = "DemoWishlistStatus"


func _draw_content() -> void:
	var c := _canvas
	var pulse := 0.5 + 0.5 * sin(_clock * 2.6)

	# Title Header + Ornate Commercial DEMO Badge
	var hdr := "《深渊厨房：地心美食》试玩版" if _from_title else "试玩版终章 · 深渊之旅未完待续"
	Ink.text(c, Vector2(46, 52), hdr, 30, INK_OCHRE, 920.0, HORIZONTAL_ALIGNMENT_LEFT, false)
	var sub := "开放 S1 荧苔浅层与 S2 暗河潮窟（0–700m）· 存档 100% 无缝继承至正式版" if _from_title else "你已踏破 0–700m 荧苔浅层与暗河潮窟！关闭此页后仍可在已开放区域继续自由探索与经营。"
	Ink.text(c, Vector2(46, 82), sub, 16, INK_WALNUT, 940.0, HORIZONTAL_ALIGNMENT_LEFT, false)

	if BADGE != null:
		var bw := 162.0
		var bh := bw * float(BADGE.get_height()) / maxf(1.0, float(BADGE.get_width()))
		c.draw_texture_rect(BADGE, Rect2(1022.0, 16.0, bw, bh), false, Color.WHITE)

	c.draw_rect(Rect2(44, 98, 1140, 1.5), Color(SEPIA_RIM, 0.55))

	# Left Column: Commercial 700m Abyssal Gate Panoramic Key Art + Save Transfer Seal
	var art_frame := Rect2(44, 114, 596, 356)
	c.draw_style_box(UI.box(Color("22160c"), Color("b27b32"), 10, 2), art_frame)
	var inner_art := art_frame.grow(-6.0)
	if KEYART != null:
		c.draw_texture_rect(KEYART, inner_art, false, Color.WHITE)
	# Soft warm golden lantern corner sheen
	c.draw_texture_rect(SOFT_GLOW, Rect2(inner_art.position + Vector2(-24, -24), Vector2(180, 180)), false, Color("ffd980", 0.12 + 0.05 * pulse))

	# Save Transfer Guarantee Strip directly beneath Key Art
	var save_box := Rect2(44, 484, 596, 94)
	c.draw_style_box(UI.box(PARCH_LIGHT, INK_TEAL, 10, 2), save_box)
	var seal_pill := Rect2(save_box.position.x + 16.0, save_box.position.y + 14.0, 152.0, 26.0)
	c.draw_style_box(UI.box(Color("d9efe8"), INK_TEAL, 8, 1), seal_pill)
	Ink.text(c, Vector2(seal_pill.position.x, seal_pill.position.y + 18.0), "存档无缝继承", 14, INK_TEAL, seal_pill.size.x, UI.CENTER, false)
	Ink.text(c, Vector2(save_box.position.x + 182.0, save_box.position.y + 32.0), "与正式版完全共用存档目录与格式", 16, INK_DARK, 396.0, HORIZONTAL_ALIGNMENT_LEFT, false)
	Ink.text(c, Vector2(save_box.position.x + 18.0, save_box.position.y + 68.0), "当前试玩版的装备、宝石构筑、菜谱熟练度与探索度将在正式版自动延续。", 15, INK_WALNUT, 560.0, HORIZONTAL_ALIGNMENT_LEFT, false)

	# Right Column Top: Live Demo Telemetry (in-game) OR Playable Scope Summary (from Title)
	var top_r := Rect2(660, 114, 524, 214)
	c.draw_style_box(UI.box(PARCH_LIGHT, SEPIA_RIM, 10, 1), top_r)
	if not _from_title and not _summary.is_empty():
		Ink.text(c, Vector2(top_r.position.x + 18.0, top_r.position.y + 32.0), "本次试玩航程记录", 19, INK_OCHRE, 480.0, HORIZONTAL_ALIGNMENT_LEFT, false)
		c.draw_rect(Rect2(top_r.position.x + 16.0, top_r.position.y + 44.0, top_r.size.x - 32.0, 1.2), Color(SEPIA_RIM, 0.45))
		var stats_rows := [
			["存活天数", "第 %d 天" % int(_summary.get("day", 1)), "最深下潜", "%d m / 700 m" % int(_summary.get("deepest_m", 0))],
			["S1 荧苔浅层", "%d%%" % int(_summary.get("s1_pct", 0)), "S2 暗河潮窟", "%d%%" % int(_summary.get("s2_pct", 0))],
			["招待料理", "%d 份" % int(_summary.get("served", 0)), "收集宝石", "%d 颗" % int(_summary.get("gems", 0))],
			["主线委托", "%d / %d" % [int(_summary.get("quests_done", 0)), int(_summary.get("quests_total", 6))], "中级首领", "%s / %s" % ["已破" if bool(_summary.get("s1_boss", false)) else "未战", "已破" if bool(_summary.get("s2_boss", false)) else "未战"]],
		]
		for ri in stats_rows.size():
			var row: Array = stats_rows[ri]
			var ry := top_r.position.y + 76.0 + float(ri) * 34.0
			Ink.text(c, Vector2(top_r.position.x + 20.0, ry), str(row[0]), 15, INK_WALNUT, 112.0, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(c, Vector2(top_r.position.x + 132.0, ry), str(row[1]), 16, INK_DARK, 118.0, UI.RIGHT, false)
			Ink.text(c, Vector2(top_r.position.x + 272.0, ry), str(row[2]), 15, INK_WALNUT, 112.0, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(c, Vector2(top_r.position.x + 384.0, ry), str(row[3]), 16, INK_TEAL if ri == 1 else INK_DARK, 122.0, UI.RIGHT, false)
	else:
		Ink.text(c, Vector2(top_r.position.x + 18.0, top_r.position.y + 32.0), "试玩版开放内容（约 45–90 分钟精华体验）", 18, INK_OCHRE, 488.0, HORIZONTAL_ALIGNMENT_LEFT, false)
		c.draw_rect(Rect2(top_r.position.x + 16.0, top_r.position.y + 44.0, top_r.size.x - 32.0, 1.2), Color(SEPIA_RIM, 0.45))
		var scope_lines := [
			"· 完整开放 S1 荧苔浅层与 S2 暗河潮窟（0–700m 深渊探索）",
			"· 挑战双地层中级首领：荧苔甲王与月潮伞母（水闸/潮汐机制）",
			"· 全 64 种宝石自由构筑武器组合，营地练习假人即时测伤",
			"· 完整星舰餐馆夜场经营、帮厨/安保升级与 96 种造型工坊",
		]
		for si in scope_lines.size():
			Ink.text(c, Vector2(top_r.position.x + 18.0, top_r.position.y + 76.0 + float(si) * 34.0), scope_lines[si], 15, INK_DARK, 488.0, HORIZONTAL_ALIGNMENT_LEFT, false)

	# Right Column Bottom: Full Game Deep Abyss Preview Highlights
	var bot_r := Rect2(660, 344, 524, 234)
	c.draw_style_box(UI.box(PARCH_DARK, Color("b27b32"), 10, 2), bot_r)
	Ink.text(c, Vector2(bot_r.position.x + 18.0, bot_r.position.y + 32.0), "正式版更多精彩内容预告", 19, INK_OCHRE, 488.0, HORIZONTAL_ALIGNMENT_LEFT, false)
	c.draw_rect(Rect2(bot_r.position.x + 16.0, bot_r.position.y + 44.0, bot_r.size.x - 32.0, 1.2), Color(SEPIA_RIM, 0.50))
	var full_items := [
		["700m → 2000m 三大深层", "毒沼晶窟、熔脊古械、圣殿裂隙与古门守卫最终战"],
		["星海多舰队与 24 矿区", "解锁银鳍、炉心、星帆、深渊巨鲸号与多气候航行"],
		["星海告别盛宴 & 无尽航行", "完整主线漫画终幕、多结局宴席与无限跨星探索"],
		["96 枚勋章 & 完整图鉴", "深度遗物工坊、舰载工艺与全生态图鉴收集"],
	]
	for fi in full_items.size():
		var item: Array = full_items[fi]
		var fy := bot_r.position.y + 72.0 + float(fi) * 42.0
		var dot := Vector2(bot_r.position.x + 24.0, fy - 4.0)
		c.draw_circle(dot, 4.0, INK_OCHRE)
		Ink.text(c, Vector2(bot_r.position.x + 38.0, fy), str(item[0]), 15, INK_DARK, 470.0, HORIZONTAL_ALIGNMENT_LEFT, false)
		Ink.text(c, Vector2(bot_r.position.x + 38.0, fy + 18.0), str(item[1]), 13, INK_WALNUT, 470.0, HORIZONTAL_ALIGNMENT_LEFT, false)


func _on_wishlist() -> void:
	Sound.fx("select")
	var res := Demo.open_wishlist()
	_wishlist_status = L10n.t(str(res.get("message", "")))
	if is_instance_valid(_status_lbl):
		_status_lbl.text = _wishlist_status
	Game.notice(_wishlist_status)


func _on_continue() -> void:
	Sound.fx("back")
	if Game.playing and not _from_title:
		Game.save_game()
	continue_requested.emit()


func _on_return_title() -> void:
	Sound.fx("back")
	title_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_on_continue()
