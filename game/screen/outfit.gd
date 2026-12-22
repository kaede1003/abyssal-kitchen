extends Control
## Local preview. The owner decides whether the accepted look starts a new
## voyage or updates the crew of a ship already on the ground.

signal accepted(look: int)
signal cancelled

const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const Instruments = preload("res://game/ui/instruments.gd")
const Robot = preload("res://game/art/robot.gd")
const ChefLive2D = preload("res://game/art/chef_live2d.gd")
const PORTRAITS: Texture2D = preload("res://game/art/robot/wardrobe.png")
const BAY: Texture2D = preload("res://game/art/robot/bay.png")
const COATS := ["日落橘", "潮汐蓝", "树莓粉", "薄雾紫", "苔叶绿", "蜂蜜黄"]
const COLORS := ["ff762b", "1bb4b2", "fa6f99", "967cec", "72be52", "ffb421"]
const HATS := ["主厨高帽", "深潜铜盔", "维京角巾", "星舰船长帽"]
const EYES := ["微笑", "眯眼笑", "专注", "星眸"]
const ORDERS := ["coat", "eye", "hat"]
const STAGE := Rect2(30, 31, 952, 535)
const COUNTER := Rect2(1003, 28, 408, 754)
const FEET := Vector2(506, 466)

class Switch extends Button:
	var paint: Callable

	func _draw() -> void:
		paint.call(self)

var look := 0
var _choices: Array[Button] = []
var _captions := {}
var _keyboard_group := -1
var _display: Button
var _clock := 0.0
var _showcase := -1.0
var _resolved := false
var _rng := RandomNumberGenerator.new()


func setup(initial: int) -> void:
	look = clampi(initial, 0, Robot.LOOKS - 1)
	if is_node_ready():
		_refresh()


func _ready() -> void:
	size = UI.RECT.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.randomize()
	var image := TextureRect.new()
	image.texture = BAY
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var crisp := ShaderMaterial.new()
	crisp.shader = preload("res://game/art/pixel_crisp.gdshader")
	image.material = crisp
	UI.place(self, image, STAGE)
	_display = _switch("display", 0, STAGE, "试看勘探与料理动作", _preview)
	for i in HATS.size():
		_switch("hat", i, Rect2(30 + 241 * i, 584, 229, 195), "试戴" + HATS[i], _choose.bind("hat", i))
	_label("造型工坊", Rect2(1035, 53, 190, 44), 24, Ink.Aqua)
	_switch("shuffle", 0, Rect2(1237, 49, 147, 52), "随机搭配机壳、帽子和表情", _shuffle)
	_label("主厨机器人", Rect2(1034, 116, 352, 75), 44, Ink.White)
	_label("机壳", Rect2(1035, 220, 142, 39), 24, Ink.White)
	_captions.coat = _label("", Rect2(1190, 220, 189, 39), 24, Ink.Gold, UI.RIGHT)
	for i in COATS.size():
		_switch("coat", i, Rect2(1035 + 58 * i, 271, 53, 58), COATS[i], _choose.bind("coat", i))
	_label("表情", Rect2(1035, 383, 142, 39), 24, Ink.White)
	_captions.eye = _label("", Rect2(1190, 383, 189, 39), 24, Ink.Gold, UI.RIGHT)
	for i in EYES.size():
		_switch("eye", i, Rect2(1035 + 88 * i, 436, 79, 85), EYES[i], _choose.bind("eye", i))
	UI.icon(self, "repair", Vector2(1047, 615), 2.45)
	_captions.hat = _label("", Rect2(1068, 594, 152, 42), 24, Ink.White)
	_captions.number = _label("", Rect2(1210, 594, 170, 42), 21, Ink.Fog, UI.RIGHT)
	_switch("back", 0, Rect2(1035, 669, 103, 75), "放弃这次修改    Esc", handle_back)
	_switch("confirm", 0, Rect2(1150, 669, 229, 75), "保留当前造型    Enter", _confirm)
	_refresh()


func _label(txt: String, rect: Rect2, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return Instruments.label(self, txt, rect, font_size, color, align, 0)


func _switch(kind: String, choice: int, rect: Rect2, tip: String, callback: Callable) -> Switch:
	var button := Switch.new()
	button.name = "%s_%d" % [kind, choice]
	button.paint = _paint.bind(kind, choice)
	button.pressed.connect(callback)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.focus_mode = Control.FOCUS_NONE
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if kind in ["display", "hat", "eye"]:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://game/art/pixel_crisp.gdshader")
		button.material = mat
	for mode in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(mode, StyleBoxEmpty.new())
	UI.tip(button, tip)
	UI.place(self, button, rect, Control.MOUSE_FILTER_STOP)
	_choices.append(button)
	return button


func _refresh() -> void:
	_captions.coat.text = COATS[look / 16]
	_captions.hat.text = HATS[look / 4 % 4]
	_captions.eye.text = EYES[look % 4]
	_captions.number.text = "造型 %02d / %d" % [look + 1, Robot.LOOKS]
	for button in _choices:
		button.queue_redraw()


func _variant(kind: String, choice: int) -> int:
	match kind:
		"coat": return choice * 16 + look % 16
		"hat": return (look / 16) * 16 + choice * 4 + look % 4
		"eye": return (look / 4) * 4 + choice
	return look


func _choose(kind: String, choice: int) -> void:
	look = _variant(kind, choice)
	_showcase = -1.0
	_refresh()
	Sound.fx("select")


func _shuffle() -> void:
	look = (look + _rng.randi_range(1, Robot.LOOKS - 1)) % Robot.LOOKS
	_showcase = -1.0
	_refresh()
	Sound.fx("select")


const SHOW_ACTIONS := [
	["dig", "drill", 2.4],
	["cook", "none", 3.2],
	["shoot", "blade", 1.7],
	["shoot", "pulse", 1.9],
	["wave", "none", 2.2],
]
var _show_idx := -1
var _idle_wait := 10.0


func _preview() -> void:
	var next := _rng.randi_range(0, SHOW_ACTIONS.size() - 1)
	if next == _show_idx:
		next = (next + 1) % SHOW_ACTIONS.size()
	_show_idx = next
	_showcase = 0.0
	_idle_wait = 10.0
	Sound.fx("click")
	_display.queue_redraw()


func _confirm() -> void:
	if not _resolved:
		_resolved = true
		Sound.fx("click")
		accepted.emit(look)


func handle_back() -> bool:
	if not _resolved:
		_resolved = true
		Sound.fx("back")
		cancelled.emit()
	return true


func _input(event: InputEvent) -> void:
	if _resolved or not is_visible_in_tree() or is_queued_for_deletion():
		return
	if event is InputEventMouseMotion and _keyboard_group >= 0:
		_keyboard_group = -1
		_refresh()
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE, KEY_BACKSPACE:
			get_viewport().set_input_as_handled()
			handle_back()
			return
		KEY_ENTER, KEY_KP_ENTER:
			get_viewport().set_input_as_handled()
			_confirm()
			return
		KEY_SPACE:
			_preview()
		KEY_R:
			_shuffle()
		KEY_TAB, KEY_UP, KEY_DOWN:
			var step := -1 if event.keycode == KEY_UP or event.shift_pressed else 1
			_keyboard_group = posmod(_keyboard_group + step, 3) if _keyboard_group >= 0 else (2 if step < 0 else 0)
			_refresh()
		KEY_LEFT, KEY_RIGHT:
			_keyboard_group = maxi(_keyboard_group, 0)
			var index: int = [look / 16, look % 4, look / 4 % 4][_keyboard_group]
			var step := -1 if event.keycode == KEY_LEFT else 1
			_choose(ORDERS[_keyboard_group], posmod(index + step, 6 if _keyboard_group == 0 else 4))
		_:
			return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _showcase >= 0.0 and _show_idx >= 0:
		_showcase += delta
		var dur: float = float(SHOW_ACTIONS[_show_idx][2])
		if _showcase >= dur:
			_showcase = -1.0
			_show_idx = -1
			_idle_wait = 10.0
		_display.queue_redraw()
	elif Game.settings.motion:
		_idle_wait -= delta
		if _idle_wait <= 0.0:
			var next := _rng.randi_range(0, SHOW_ACTIONS.size() - 1)
			_show_idx = next
			_showcase = 0.0
			_idle_wait = 10.0
	if Game.settings.motion:
		_clock += delta
		_display.queue_redraw()


func _draw() -> void:
	draw_rect(UI.RECT, Color("091222"))
	for i in 120:
		var p := Vector2(posmod(773 * i, 1439), posmod(97 * i * i + 31 * i, 809))
		draw_rect(Rect2(p, Vector2.ONE * (1 + i % 2)), Color("91b5ef42"))
	# Clean single-rim matte framing for stage and right customization console
	draw_style_box(UI.box(Color("0a1426"), Color("4d6d88"), 10, 2), STAGE.grow(3))
	draw_style_box(UI.box(Color("0d192bf0"), Color("4f6f8a"), 14, 1), COUNTER)
	draw_rect(Rect2(1035, 107, 344, 1), Color("3c5973"))
	draw_rect(Rect2(1035, 571, 344, 1), Color("3c5973"))


static func _gem(b: Button, pos: Vector2, color: Color) -> void:
	for i in range(-5, 6):
		b.draw_rect(Rect2(pos + Vector2(abs(i) - 5, i), Vector2(11 - 2 * abs(i), 1)), color)
	b.draw_rect(Rect2(pos - Vector2(2, 2), Vector2(2, 2)), Color("fff8d6"))


func _paint(b: Button, kind: String, choice: int) -> void:
	var rect := Rect2(Vector2(0, 2 if b.button_pressed else 0), b.size)
	var hot := b.is_hovered()
	var variant := _variant(kind, choice)
	var active := variant == look
	var selected: bool = active and _keyboard_group >= 0 and ORDERS[_keyboard_group] == kind
	var coat := variant / 16
	var hat := (variant / 4) % 4
	var eye := variant % 4
	match kind:
		"display":
			_actor(b)
		"shuffle":
			var st_sh := UI.box(Color("1a3048d8") if hot else Color("112236b8"), Ink.Gold if hot else Color("4a6b84"), 10, 1)
			b.draw_style_box(st_sh, Rect2(2, 6, b.size.x - 4, b.size.y - 12))
			Instruments.print_at(b, Vector2(0, 34), "换一组", 21, Ink.Gold if hot else Ink.Aqua, b.size.x, UI.CENTER, 0)
		"coat":
			var rim := Ink.Gold if active else (Ink.Aqua if hot else Color("46647d"))
			b.draw_style_box(UI.box(Color("102033"), rim, 8, 2 if active or hot else 1), rect)
			var well := rect.grow(-6 if active else -5)
			var color := Color(COLORS[choice])
			b.draw_rect(well, color.lightened(0.10) if hot else color)
			b.draw_rect(Rect2(well.position, Vector2(well.size.x, 3)), color.lightened(0.28))
			b.draw_rect(Rect2(well.end - Vector2(well.size.x, 4), Vector2(well.size.x, 4)), color.darkened(0.26))
			if active:
				_gem(b, rect.position + Vector2(14, 14), Color.WHITE)
		"hat":
			var bg := Color("1f344be8") if active else (Color("172b42e0") if hot else Color("0d1c2fd8"))
			var rim := Ink.Gold if active else (Ink.Aqua if hot else Color("3e5d78"))
			b.draw_style_box(UI.box(bg, rim, 12, 2 if active else 1), rect)
			if active:
				b.draw_rect(Rect2(12, b.size.y - 4, b.size.x - 24, 3), Ink.Gold)
				_gem(b, rect.position + Vector2(18, 18), Ink.Gold)
			# Crisp live Chef head + selected hat centered cleanly in card (zero cropped bitmap!)
			var head_sc := 1.72 if hat == 1 else 1.58
			var anchor := Vector2(b.size.x * 0.5, 114.0 if hat == 1 else 118.0)
			var sp := Transform2D(0.0, Vector2(head_sc, head_sc), 0.0, anchor)
			ChefLive2D.draw_head_and_hat(b, sp, Transform2D.IDENTITY, coat, hat, eye, _clock, Vector2(0.18, 0.0), "normal", 0.0, Color.WHITE)
			b.draw_set_transform_matrix(Transform2D.IDENTITY)
			Instruments.print_at(b, rect.position + Vector2(0, 174), HATS[choice], 22, Ink.Gold if active else Ink.White, b.size.x, UI.CENTER, 0)
		"eye":
			var bg := Color("1d344de8") if active else (Color("15283fe0") if hot else Color("0c1a2cd8"))
			var rim := Ink.Gold if active else (Ink.Aqua if hot else Color("41617c"))
			b.draw_style_box(UI.box(bg, rim, 10, 2 if active else 1), rect)
			# Complete centered Chef helmet & full face visor so all 4 expressions read 100% clearly!
			var sp := Transform2D(0.0, Vector2(1.26, 1.26), 0.0, Vector2(b.size.x * 0.5 - 3.0, 62.0))
			var h_tex := ChefLive2D.coat_tex(ChefLive2D.TEX_HEAD, coat, "head")
			var hsz := h_tex.get_size() * ChefLive2D.HEAD_S
			var hpiv := Vector2(64.0, 96.0) * ChefLive2D.HEAD_S
			b.draw_set_transform_matrix(sp)
			b.draw_texture_rect(h_tex, Rect2(-hpiv, hsz), false, Color.WHITE)
			ChefLive2D._draw_visor_eyes(b, Vector2(6.2, -13.2), 1.0, eye, "normal", 0.0, _clock, Color.WHITE)
			b.draw_set_transform_matrix(Transform2D.IDENTITY)
			if active:
				_gem(b, rect.position + Vector2(11, 11), Ink.Gold)
		"back", "confirm":
			var primary := kind == "confirm"
			var fill := (Color("d46b38") if hot else Color("b95628")) if primary else (Color("1e354d") if hot else Color("122437"))
			var rim := Ink.Gold if primary else (Ink.Aqua if hot else Color("4a6b84"))
			b.draw_style_box(UI.box(fill, rim, 10, 2 if primary or hot else 1), rect)
			Instruments.print_at(b, rect.position + Vector2(0, 45), "确认造型" if primary else "返回", 24, Color("fff9df") if primary else Ink.White, b.size.x, UI.CENTER, 0)
	if selected:
		b.draw_rect(rect.grow(3), Color("5bcbcf"), false, 2)


func _actor(b: Button) -> void:
	var feet := FEET - STAGE.position
	for i in 16:
		var angle := i * 1.537
		var dot := Vector2(462, 214) + Vector2(cos(angle) * 161, sin(angle) * 137)
		var a := 0.16 + 0.24 * (1 + sin(_clock * 2.7 + i))
		b.draw_rect(Rect2(dot.round(), Vector2(2, 2)), Color(0.71, 0.94, 1.0, a))
	b.draw_set_transform(feet + Vector2(0.0, 3.0), 0.0, Vector2(1.0, 0.24))
	b.draw_circle(Vector2.ZERO, 66.0, Color("140d2088"), true, -1, true)
	b.draw_set_transform_matrix(Transform2D.IDENTITY)
	if _showcase < 0.0 or _show_idx < 0:
		Robot.draw(b, feet, _clock, 1, "idle", "none", 11.4, 0.0, look)
		return
	var spec: Array = SHOW_ACTIONS[_show_idx]
	var act: String = spec[0]
	var prop: String = spec[1]
	var sw := fposmod(_showcase * 1.35, 1.0) if act == "shoot" else -1.0
	if act == "cook":
		ChefLive2D.draw_kitchen_chef(b, feet, _showcase + 0.6, look, true, ChefLive2D.RIG_TO_LOGICAL * 11.4, true)
	else:
		Robot.draw(b, feet, _showcase, 1, act, prop, 11.4, 0.0, look, sw)
