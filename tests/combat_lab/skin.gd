extends RefCounted
const UI = preload("res://game/ui/ui.gd")
const Breeze = preload("res://game/ui/breeze.gd")
const Cast = preload("res://game/art/cast.gd")
const Dial = preload("res://game/world/dive_instruments.gd")
const Bosses = preload("res://game/field/images/bosses.png")
const Records = preload("res://game/field/records.gd")
const Rules = preload("res://tests/combat_lab/config.gd")
const Fauna = preload("res://game/world/dive_fauna.gd")
const DIM := Color("9ebac9")
const BRIGHT := Color("edf7ff")
const INK := Color("102435")
const BLUE := Color("163247")
const LINE := Color("8cbcd12c")
const GOLD := Breeze.Gold
const MINT := Breeze.Aqua
const RED := Breeze.Pink
const WHITE := Breeze.White
const PILOT_NAMES := ["手控", "定点", "追击", "闪避", "背射", "待机"]
const PILOT_HINTS := [
	"WASD 移动与收绳，空格跳跃，按住 F 喷气\n右键瞄准射击，按住 K 自动瞄准\n左键钻探，1 / 2 / 3 使用道具",
	"原地自动瞄准，保留击退和真实射程",
	"追向最近的可伤部位，离开共鸣印记",
	"追击时尝试跳过蓄力攻击，离开共鸣印记",
	"向初始目标的反方向攻击，用于检查空挥",
	"不移动、不攻击，只执行预定道具动作"
]
const HINT := {
	"power": "每枚弹丸或每次挥击的基础伤害", "cooldown": "两次攻击的最短间隔，单位为秒",
	"reach": "世界像素，20 像素等于一格", "pierce": "穿过首个敌人后，还能穿过几名目标",
	"count": "霰弹枚数或包含首跳在内的连锁目标数", "spread": "散射半角，单位为弧度",
	"chain_distance": "每次连锁可跳至多远，单位为世界像素", "chain_scale": "每次跳跃保留的伤害比例",
	"heal": "每次触发汲能时实际修复的生命值", "guard": "受击减伤率，0.2 表示减伤 20%",
	"distance": "初始横向间距，以格计。首领按出生锚点计算", "health": "每只目标的总生命。0 沿用游戏数值",
	"level": "同时应用于武器和已装配配件", "armor": "使用实际护甲等级调整生命上限",
	"speed_scale": "目标自身的移动倍率，部分首领固定在攻击位置", "damage_scale": "目标对机体造成的伤害倍率",
	"attack_speed": "调整敌人的蓄力速度", "seconds": "达到时长上限时冻结本轮指标",
	"seed": "比较装配时使用相同的场地种子", "hp_pct": "出生生命，占上限的百分比",
	"air_pct": "出生氧气，占上限的百分比", "med_threshold": "生命低于或等于此百分比时自动修复，0 关闭",
	"air_threshold": "氧量低于或等于此百分比时自动补氧，0 关闭",
	"shake": "镜头震动倍率，0 关闭", "sparks": "喷溅粒子数量倍率，0 关闭",
	"beam_width": "光束宽度倍率，不改变碰撞体", "duration": "闪光和粒子寿命倍率"
}

static func target_name(id: String) -> String:
	if id in Rules.ELITES: return Fauna.Elites.HOMES[Rules.ELITES[id]][2]
	return Fauna.STATS[id][0] if id in Rules.FOES else Records.row(id).name

static func round_box(bg: Color, edge := Color.TRANSPARENT, radius := 9) -> StyleBoxFlat:
	var s := UI.box(bg, edge, radius, 1 if edge.a > 0 else 0)
	s.anti_aliasing = true
	s.corner_detail = 5
	return s

static func text(c: CanvasItem, x: float, y: float, value: String, sz: int, color: Color,
		width: float = -1, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	c.draw_string(UI.FONT, Vector2(roundf(x), roundf(y)), value, align, width, sz, color)

static func word(host: Control, area: Rect2, value: String, call: Callable, tip := "",
		selected := false, fs := 19, solid := false) -> Button:
	var b := Button.new()
	b.text = value
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", UI.FONT)
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", INK if solid else (GOLD if selected else BRIGHT))
	b.add_theme_color_override("font_pressed_color", INK if solid else MINT)
	b.add_theme_color_override("font_hover_color", INK if solid else GOLD)
	b.add_theme_color_override("font_hover_pressed_color", INK if solid else GOLD)
	b.add_theme_stylebox_override("normal", round_box(MINT if solid else (Color("ffcc711e") if selected else Color.TRANSPARENT)))
	b.add_theme_stylebox_override("hover", round_box(Color("b8ffef") if solid else Color("7093b135")))
	b.add_theme_stylebox_override("pressed", round_box(GOLD if solid else Color("74acbf4a")))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(call)
	UI.place(host, b, area, Control.MOUSE_FILTER_STOP)
	if not tip.is_empty(): UI.tip(b, tip)
	return b

static func divider(host: Control, y: int) -> void:
	UI.swatch(host, Rect2(0, y, host.size.x, 1), LINE)

static func _digits(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else String.num(value, 4)

static func number(host: Control, area: Rect2, title: String, value: float, bounds: Array,
		on_change: Callable, tip: String, edited := false, auto_zero := false) -> LineEdit:
	var input_width := 146 if bounds[1] > 1000000 else 109
	var label_width := 0 if title.is_empty() else int(area.size.x - input_width)
	if label_width > 0:
		var label := UI.label(host, title, Rect2(area.position, Vector2(label_width, area.size.y)), 18, DIM)
		UI.tip(label, tip)
	var box := UI.layer(host, Rect2(area.position + Vector2(label_width, 0), area.size - Vector2(label_width, 0)))
	var w := box.size.x
	var h := box.size.y
	var bg := Panel.new()
	bg.add_theme_stylebox_override("panel", round_box(Color("142f42"), Color("bce3ee17")))
	UI.place(box, bg, Rect2(Vector2.ZERO, box.size))
	var field := LineEdit.new()
	var side := 22 if w > 138 else 20
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.flat = true
	field.max_length = 12
	field.placeholder_text = "原生" if auto_zero else ""
	field.text = "" if auto_zero and value == 0 else _digits(value)
	field.select_all_on_focus = true
	field.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	field.add_theme_stylebox_override("focus", round_box(Color("284854"), MINT, 5))
	field.add_theme_constant_override("minimum_character_width", 1)
	field.add_theme_font_override("font", UI.FONT)
	field.add_theme_font_size_override("font_size", 18 if w > 119 or field.text.length() < 6 else 15)
	field.add_theme_color_override("font_color", GOLD if edited else WHITE)
	UI.place(box, field, Rect2(side, 0, w - 2 * side, h), Control.MOUSE_FILTER_STOP)
	UI.tip(field, tip + "\n可直接输入数值，范围 %s – %s" % [String.num(bounds[0], 3), String.num(bounds[1], 3)])
	var state := {"value": value}
	var commit := func(raw: float):
		var v := clampf(raw, bounds[0], bounds[1])
		v = roundf(v) if bounds[2] is int else snappedf(v, .000001)
		field.text = "" if auto_zero and v == 0 else _digits(v)
		if is_equal_approx(v, state.value): return
		state.value = v
		on_change.call(int(v) if bounds[2] is int else v)
	field.text_submitted.connect(func(_s): field.release_focus())
	field.focus_exited.connect(func():
		var s := field.text.strip_edges()
		if auto_zero and s.is_empty(): s = "0"
		commit.call(s.to_float() if s.is_valid_float() and is_finite(s.to_float()) else state.value))
	for signum in [-1, 1]:
		var inc := func():
			field.release_focus()
			commit.call(state.value + signum * bounds[2] * (10 if Input.is_key_pressed(KEY_SHIFT) else 1))
		var x := 0.0 if signum == -1 else w - side
		var btn := word(box, Rect2(x, 0, side, h), "−" if signum == -1 else "+", inc,
			"按住 Shift 调整十倍步长", false, 18)
		btn.add_theme_color_override("font_color", MINT)
	return field

static func pick(host: Control, area: Rect2, id: String, selected: bool, call: Callable,
		legend: String, hint: String, kind: String) -> Button:
	return Breeze.key(host, area, call, hint, func(b):
		var hot: bool = b.is_hovered()
		var w: float = b.size.x
		var h: float = b.size.y
		if selected or hot:
			b.draw_style_box(round_box(Color("f7c87820") if selected else Color("8dddee1c"),
				Color("ffcf7770") if selected else Color.TRANSPARENT), Rect2(0, 0, w, h))
		var mid := Vector2(w / 2, h / 2 - (2 if hot else 0))
		var ink := GOLD if selected or hot else BRIGHT
		match kind:
			"tool":
				Cast.item(b, mid - Vector2(0, 12), id, 3.7)
				text(b, 0, h - 8, legend, 17, ink, w, UI.CENTER)
			"module":
				Cast.item(b, Vector2(23, mid.y), id, 2.55)
				text(b, 46, h / 2 + 6, legend, 18, ink, w - 61)
				b.draw_circle(Vector2(w - 17, h / 2), 5, GOLD if selected else DIM, selected, -1 if selected else 1.5, true)
			"beast":
				Cast.beast(b, mid + Vector2(0, 10), .1, id, -1, "idle", 1.8)
				text(b, 0, h - 6, legend, 15, ink, w, UI.CENTER)
			"boss":
				var index := int(id.substr(1)) - 1
				var uv := Rect2((index % 4) * 128, (index / 4) * 112, 128, 112)
				var span := Vector2(62, 54) * (1.08 if hot else 1.0)
				b.draw_texture_rect_region(Bosses, Rect2((mid - span * .5).round(), span), uv)
	)
