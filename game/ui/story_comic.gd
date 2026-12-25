extends Control
## Story Mode Graphic-Novel Comic Cutscene Reader.
## Displays 1280x720 3-panel comic plates with dramatic sequential panel reveal,
## speaker badge, 9-language L10n captions, and clean Skip / Next controls.

signal finished(comic_id: String)

const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")

const PLATE_RECT := Rect2(220, 72, 1000, 562.5)

# Exact normalized 3-panel coordinates measured from the 1280x720 artwork plates.
const CHAPTERS := {
	"ch1_call": {
		"image": "res://game/art/v23/comics/ch1_call.png",
		"title": "序幕 · 老友的深渊来电",
		"panels": [
			{
				"rect": Rect2(22.0 / 1280.0, 22.0 / 720.0, 402.0 / 1280.0, 676.0 / 720.0),
				"speaker": "老友机械师",
				"caption": "“喂，胡椒号主厨！听说你迫降在这颗星了？地底藏着古代信号晶核，帮我采一块上来！”",
			},
			{
				"rect": Rect2(439.0 / 1280.0, 22.0 / 720.0, 401.0 / 1280.0, 676.0 / 720.0),
				"speaker": "全息图纸",
				"caption": "“只要带回 260 米深处的蓝晶样本，我就把牵引绳 2 级改造蓝图传给你！”",
			},
			{
				"rect": Rect2(855.0 / 1280.0, 22.0 / 720.0, 402.0 / 1280.0, 676.0 / 720.0),
				"speaker": "胡椒号主厨",
				"caption": "“钻头就绪、炉灶升温——白天深入深渊寻晶采料，夜晚开张招待星际食客！”",
			},
		],
	},
	"ch2_rope_lv2": {
		"image": "res://game/art/v23/comics/ch2_rope_lv2.png",
		"title": "第二章 · 深渊绞盘升级",
		"panels": [
			{
				"rect": Rect2(34.0 / 1280.0, 32.0 / 720.0, 393.0 / 1280.0, 655.0 / 720.0),
				"speaker": "胡椒号主厨",
				"caption": "“你要的深渊蓝晶样本带回来了！成色纯净得还在泛蓝光呢。”",
			},
			{
				"rect": Rect2(443.0 / 1280.0, 32.0 / 720.0, 393.0 / 1280.0, 655.0 / 720.0),
				"speaker": "老友机械师",
				"caption": "“漂亮！看我把高强蓝钢索装上绞盘——牵引绳 2 级蓝图现在彻底解封！”",
			},
			{
				"rect": Rect2(851.0 / 1280.0, 32.0 / 720.0, 394.0 / 1280.0, 655.0 / 720.0),
				"speaker": "旁白",
				"caption": "沿着崭新的强化缆绳垂降，更深处的晶簇与荧光菌谷在头灯下徐徐展开……",
			},
		],
	},
	"ch3_ancient_gate": {
		"image": "res://game/art/v23/comics/ch3_ancient_gate.png",
		"title": "第三章 · 古门壁画与宝石武装",
		"panels": [
			{
				"rect": Rect2(23.0 / 1280.0, 24.0 / 720.0, 399.0 / 1280.0, 671.0 / 720.0),
				"speaker": "胡椒号主厨",
				"caption": "“不可思议……古代壁画上刻着星海盛宴，青铜古门后一定藏着地心焰！”",
			},
			{
				"rect": Rect2(438.0 / 1280.0, 24.0 / 720.0, 403.0 / 1280.0, 671.0 / 720.0),
				"speaker": "深渊警报",
				"caption": "沉睡千年的熔岩古门守卫轰然苏醒，灼热的威压震颤着整座地底圣殿！",
			},
			{
				"rect": Rect2(856.0 / 1280.0, 24.0 / 720.0, 400.0 / 1280.0, 671.0 / 720.0),
				"speaker": "整备心得",
				"caption": "“单凭基础武器还不够——回工坊为武器镶嵌元素宝石，以最强姿态迎战！”",
			},
		],
	},
	"ch4_finale": {
		"image": "res://game/art/v23/comics/ch4_finale.png",
		"title": "终章 · 星海盛宴与重燃启航",
		"panels": [
			{
				"rect": Rect2(23.0 / 1280.0, 24.0 / 720.0, 400.0 / 1280.0, 671.0 / 720.0),
				"speaker": "旁白",
				"caption": "古门缓缓洞开，守卫归于宁静，温润璀璨的地心焰在石台上静静流转。",
			},
			{
				"rect": Rect2(439.0 / 1280.0, 24.0 / 720.0, 401.0 / 1280.0, 671.0 / 720.0),
				"speaker": "星际食客们",
				"caption": "“为了重燃的胡椒号，干杯！这顿地心盛宴值得跨越半个星系！”",
			},
			{
				"rect": Rect2(855.0 / 1280.0, 24.0 / 720.0, 401.0 / 1280.0, 671.0 / 720.0),
				"speaker": "胡椒号主厨",
				"caption": "“双引擎满载点火——下一站，把深渊厨房的香味带向整片星海！”",
			},
		],
	},
	"ch5_sanctum_seals": {
		"image": "res://game/art/v23/comics/ch5_sanctum_seals.png",
		"title": "第五章 · 圣殿星锁与深渊觉醒",
		"panels": [
			{
				"rect": Rect2(34.0 / 1280.0, 32.0 / 720.0, 393.0 / 1280.0, 654.0 / 720.0),
				"speaker": "老友机械师",
				"caption": "“古械圣殿密匙组装完成了！深层抗压罩 7–8 级与牵引绳 5 级蓝图全面解封，足以直抵两千米地底！”",
			},
			{
				"rect": Rect2(443.0 / 1280.0, 32.0 / 720.0, 392.0 / 1280.0, 654.0 / 720.0),
				"speaker": "圣殿裂隙",
				"caption": "深渊四象星锁依次亮起苍蓝共鸣，沉睡千年的青铜圣殿封印在震颤中缓缓开启……",
			},
			{
				"rect": Rect2(852.0 / 1280.0, 32.0 / 720.0, 393.0 / 1280.0, 654.0 / 720.0),
				"speaker": "胡椒号主厨",
				"caption": "“武器满阶、宝石齐鸣——下一潜，直闯圣殿核心迎战古门守卫，夺回地心焰！”",
			},
		],
	},
	"ch6_farewell_banquet": {
		"image": "res://game/art/v23/comics/ch6_farewell_banquet.png",
		"title": "第六章 · 星港告别盛宴",
		"panels": [
			{
				"rect": Rect2(22.0 / 1280.0, 22.0 / 720.0, 401.0 / 1280.0, 675.0 / 720.0),
				"speaker": "星港老客们",
				"caption": "“听说胡椒号修好要启航了？今晚整个停机坪的老熟客都来践行，一定要把深渊招牌菜端满长桌！”",
			},
			{
				"rect": Rect2(439.0 / 1280.0, 22.0 / 720.0, 401.0 / 1280.0, 675.0 / 720.0),
				"speaker": "老友机械师",
				"caption": "“从表层灯菇汤到深渊星海满汉全席——这趟冒险值回千杯！星海彼端再相逢，老伙计！”",
			},
			{
				"rect": Rect2(855.0 / 1280.0, 22.0 / 720.0, 402.0 / 1280.0, 675.0 / 720.0),
				"speaker": "胡椒号主厨",
				"caption": "“举杯辞别、燃料满格——胡椒号全舰点火，把深渊厨房的烟火气带往无尽群星！”",
			},
		],
	},
}

var comic_id := "ch1_call"
var panel_index := 0
var _chapter: Dictionary = {}
var _tex: Texture2D
var _clock := 0.0
var _reveal_t := 0.0
var _done := false

var _skip_btn: Button
var _next_btn: Button
var _caption_lbl: Label


func setup(id: String) -> void:
	comic_id = id if CHAPTERS.has(id) else "ch1_call"
	_chapter = CHAPTERS[comic_id]
	panel_index = 0
	_reveal_t = 0.0
	_done = false
	var path := str(_chapter.get("image", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		_tex = load(path)


func panel_count() -> int:
	return _chapter.get("panels", []).size()


func _ready() -> void:
	name = "StoryComic"
	size = UI.RECT.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = 55
	if _chapter.is_empty():
		setup(comic_id)

	# Click anywhere on the comic plate to advance to the next panel
	var hit := Button.new()
	hit.name = "ComicPlateClick"
	hit.focus_mode = Control.FOCUS_NONE
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st_name in ["normal", "hover", "pressed", "focus", "disabled"]:
		hit.add_theme_stylebox_override(st_name, StyleBoxEmpty.new())
	hit.pressed.connect(advance)
	UI.place(self, hit, PLATE_RECT, Control.MOUSE_FILTER_STOP)

	_skip_btn = UI.button(self, "跳过漫画", Rect2(1244, 16, 168, 46), skip, "quiet", 19)
	_skip_btn.name = "ComicSkipBtn"
	UI.tip(_skip_btn, "跳过漫画  Esc")

	_caption_lbl = UI.paragraph(self, "", Rect2(166, 694, 876, 86), 21, Ink.White, HORIZONTAL_ALIGNMENT_LEFT)
	_caption_lbl.name = "ComicCaption"
	_caption_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP

	_next_btn = UI.button(self, "下一格", Rect2(1072, 718, 206, 56), advance, "primary", 21)
	_next_btn.name = "ComicNextBtn"
	UI.tip(_next_btn, "Space / Enter")

	_sync_panel_ui()


func _process(dt: float) -> void:
	_clock += dt
	if _reveal_t < 1.0:
		_reveal_t = minf(1.0, _reveal_t + (dt / 0.34 if Game.settings.motion else 1.0))
	queue_redraw()


func _sync_panel_ui() -> void:
	var panels: Array = _chapter.get("panels", [])
	if panels.is_empty():
		return
	var idx := clampi(panel_index, 0, panels.size() - 1)
	var cur: Dictionary = panels[idx]
	if is_instance_valid(_caption_lbl):
		_caption_lbl.text = str(cur.get("caption", ""))
	if is_instance_valid(_next_btn):
		_next_btn.text = "继续旅程" if idx >= panels.size() - 1 else "下一格"
	queue_redraw()


func advance() -> void:
	if _done:
		return
	var total := panel_count()
	if panel_index + 1 < total:
		panel_index += 1
		_reveal_t = 0.0
		Sound.fx("select")
		_sync_panel_ui()
	else:
		_complete()


func skip() -> void:
	if _done:
		return
	Sound.fx("back")
	_complete()


func handle_back() -> bool:
	skip()
	return true


func _complete() -> void:
	if _done:
		return
	_done = true
	var seen: Array = Game.s.get_or_add("comics_seen", [])
	if comic_id not in seen:
		seen.append(comic_id)
		Game.save_game()
	finished.emit(comic_id)


func _unhandled_input(e: InputEvent) -> void:
	if _done or not e is InputEventKey or not e.pressed or e.echo:
		return
	var code: Key = e.keycode if e.keycode != KEY_NONE else e.physical_keycode
	if code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_RIGHT]:
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		advance()
	elif code == KEY_ESCAPE:
		var vp := get_viewport()
		if vp:
			vp.set_input_as_handled()
		skip()


func _panel_screen_rect(norm: Rect2) -> Rect2:
	return Rect2(
		PLATE_RECT.position.x + norm.position.x * PLATE_RECT.size.x,
		PLATE_RECT.position.y + norm.position.y * PLATE_RECT.size.y,
		norm.size.x * PLATE_RECT.size.x,
		norm.size.y * PLATE_RECT.size.y
	)


func _draw() -> void:
	# Warm sepia cinema backdrop
	draw_rect(UI.RECT, Color(0.09, 0.06, 0.03, 0.92))

	# Top chapter bar
	Ink.console_frame(self, Rect2(140, 12, 1084, 52), 0.94, Ink.Aqua, Ink.Brass)
	Ink.text(self, Vector2(166, 46), str(_chapter.get("title", "")), 22, Ink.Gold, 660, HORIZONTAL_ALIGNMENT_LEFT)

	var panels: Array = _chapter.get("panels", [])
	var total := panels.size()
	# Progress dots & step readout
	for i in total:
		var cx := 1096.0 + float(i) * 28.0
		var cy := 38.0
		var col := Ink.Gold if i == panel_index else (Ink.Aqua if i < panel_index else Color("bda37b"))
		draw_circle(Vector2(cx, cy), 6.5 if i == panel_index else 4.5, col)
	Ink.text(self, Vector2(960, 45), "%d / %d" % [panel_index + 1, maxi(1, total)], 18, Ink.Fog, 110, UI.RIGHT)

	# Outer parchment & brass border around comic page
	var frame_r := PLATE_RECT.grow(8.0)
	Ink.console_frame(self, frame_r, 0.96, Ink.Gold, Ink.Brass)

	if _tex:
		draw_texture_rect(_tex, PLATE_RECT, false)
	else:
		draw_rect(PLATE_RECT, Color("23170d"))

	# Sequential panel reveal shading & active panel golden spotlight
	var ease_in := 1.0 - pow(1.0 - _reveal_t, 3.0)
	for i in total:
		var p_rect := _panel_screen_rect(panels[i].rect)
		if i > panel_index:
			draw_rect(p_rect, Color(0.09, 0.06, 0.03, 0.90))
			draw_rect(p_rect, Color(0.62, 0.48, 0.30, 0.30), false, 1.5)
		elif i < panel_index:
			draw_rect(p_rect, Color(0.09, 0.06, 0.03, 0.30))
		else:
			if ease_in < 1.0:
				draw_rect(p_rect, Color(0.09, 0.06, 0.03, (1.0 - ease_in) * 0.82))
			var pulse := 0.5 + 0.5 * sin(_clock * 4.2) if Game.settings.motion else 0.65
			var rim_col := Color("ffd97d", 0.78 + 0.22 * pulse)
			draw_rect(p_rect.grow(3.0), Color("ffd470", 0.18 * pulse), false, 6.0)
			draw_rect(p_rect, rim_col, false, 3.0)

	# Bottom dialogue & narration plate
	Ink.console_frame(self, Rect2(140, 648, 1160, 146), 0.95, Ink.Aqua, Ink.Brass)
	if panel_index < total:
		var spk := str(panels[panel_index].get("speaker", ""))
		if not spk.is_empty():
			var spk_t := L10n.t(spk)
			var pw := clampf(UI.FONT.get_string_size(spk_t, 0, -1, 17).x + 36.0, 128.0, 320.0)
			Ink.pill(self, Rect2(164, 658, pw, 30), spk, Ink.Gold, 16)
	Ink.text(self, Vector2(1062, 690), "点击画面 / Space 继续", 15, Ink.Fog, 224, UI.CENTER, false)
