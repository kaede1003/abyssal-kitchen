extends Control
## Local preview. The owner decides whether the accepted look starts a new
## voyage or updates the crew of a ship already on the ground.

signal accepted(look: int)
signal cancelled

const UI = preload("res://game/ui/ui.gd")
const Instruments = preload("res://game/ui/instruments.gd")
const Robot = preload("res://game/art/robot.gd")
const PORTRAITS: Texture2D = preload("res://game/art/robot/wardrobe.png")
const BAY: Texture2D = preload("res://game/art/robot/bay.png")
const COATS := ["日落橘", "潮汐蓝", "树莓粉", "薄雾紫", "苔叶绿", "蜂蜜黄"]
const COLORS := ["ff762b", "1bb4b2", "fa6f99", "967cec", "72be52", "ffb421"]
const HATS := ["折叠厨帽", "飞行员帽", "星徽贝雷", "矿灯帽"]
const EYES := ["微笑", "眯眼笑", "专注", "眨眼"]
const ORDERS := ["coat", "eye", "hat"]
const PAPER := Color("ffedca")
const TEXT := Color("3e2630")
const BRASS := Color("945331")
const RUST := Color("ae3b1c")
const STAGE := Rect2(30, 31, 952, 535)
const COUNTER := Rect2(1003, 28, 408, 754)
const FEET := Vector2(506,447)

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
	look = clampi(initial,0,Robot.LOOKS-1)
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
	UI.place(self,image,STAGE)
	_display = _switch("display",0,STAGE,"试看勘探与料理动作",_preview)
	for i in HATS.size():
		_switch("hat",i,Rect2(30+241*i,584,229,195),"试戴"+HATS[i],_choose.bind("hat",i))
	_label("造型工坊",Rect2(1035,53,190,44),24,RUST)
	_switch("shuffle",0,Rect2(1237,49,147,52),"随机搭配机壳、帽子和表情",_shuffle)
	_label("主厨机器人",Rect2(1034,116,352,75),48,TEXT)
	_label("机壳",Rect2(1035,220,142,39),24,TEXT)
	_captions.coat = _label("",Rect2(1190,220,189,39),24,BRASS,UI.RIGHT)
	for i in COATS.size():
		_switch("coat",i,Rect2(1035+58*i,271,53,58),COATS[i],_choose.bind("coat",i))
	_label("表情",Rect2(1035,383,142,39),24,TEXT)
	_captions.eye = _label("",Rect2(1190,383,189,39),24,BRASS,UI.RIGHT)
	for i in EYES.size():
		_switch("eye",i,Rect2(1035+88*i,436,79,85),EYES[i],_choose.bind("eye",i))
	UI.icon(self,"repair",Vector2(1047,615),2.45)
	_captions.hat = _label("",Rect2(1068,594,142,42),24,TEXT)
	_captions.number = _label("",Rect2(1200,594,180,42),21,BRASS,UI.RIGHT)
	_switch("back",0,Rect2(1035,669,103,75),"放弃这次修改  ·  Esc",handle_back)
	_switch("confirm",0,Rect2(1150,669,229,75),"保留当前造型  ·  Enter",_confirm)
	_refresh()


func _label(txt: String, rect: Rect2, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return Instruments.label(self,txt,rect,font_size,color,align,0)


func _switch(kind: String, choice: int, rect: Rect2, tip: String, callback: Callable) -> Switch:
	var button := Switch.new()
	button.name = "%s_%d" % [kind,choice]
	button.paint = _paint.bind(kind,choice)
	button.pressed.connect(callback)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.focus_mode = Control.FOCUS_NONE
	if kind in ["display", "hat", "eye"]:
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://game/art/pixel_crisp.gdshader")
		button.material = mat
	else:
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for mode in ["normal","hover","pressed","focus","disabled"]:
		button.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
	UI.tip(button,tip)
	UI.place(self,button,rect,Control.MOUSE_FILTER_STOP)
	_choices.append(button)
	return button


func _refresh() -> void:
	_captions.coat.text = COATS[look / 16]
	_captions.hat.text = HATS[look / 4 % 4]
	_captions.eye.text = EYES[look % 4]
	_captions.number.text = "造型 %02d / %d" % [look+1,Robot.LOOKS]
	for button in _choices:
		button.queue_redraw()


func _variant(kind: String, choice: int) -> int:
	match kind:
		"coat": return choice*16 + look%16
		"hat": return (look/16)*16 + choice*4 + look%4
		"eye": return (look/4)*4 + choice
	return look


func _choose(kind: String, choice: int) -> void:
	look = _variant(kind,choice)
	_showcase = -1.0
	_refresh()
	Sound.fx("select")


func _shuffle() -> void:
	look = (look + _rng.randi_range(1,Robot.LOOKS-1)) % Robot.LOOKS
	_showcase = -1.0
	_refresh()
	Sound.fx("select")


func _preview() -> void:
	_showcase = 0.0 if _showcase < 0.0 else -1.0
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
			_keyboard_group = posmod(_keyboard_group+step,3) if _keyboard_group >= 0 else (2 if step < 0 else 0)
			_refresh()
		KEY_LEFT, KEY_RIGHT:
			_keyboard_group = maxi(_keyboard_group,0)
			var index: int = [look/16,look%4,look/4%4][_keyboard_group]
			var step := -1 if event.keycode == KEY_LEFT else 1
			_choose(ORDERS[_keyboard_group],posmod(index+step,6 if _keyboard_group == 0 else 4))
		_:
			return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _showcase >= 0:
		_showcase += delta
		if _showcase >= 4.2:
			_showcase = -1
		_display.queue_redraw()
	if Game.settings.motion:
		_clock += delta
		_display.queue_redraw()


func _draw() -> void:
	draw_rect(UI.RECT,Color("0c1424"))
	for i in 130:
		var p := Vector2(posmod(773*i,1439),posmod(97*i*i+31*i,809))
		draw_rect(Rect2(p,Vector2.ONE*(1+i%2)),Color("91b5ef4c"))
	draw_rect(STAGE.grow(5),Color("060b17"))
	draw_rect(STAGE.grow(3),Color("4c657a"))
	for x in [STAGE.position.x,STAGE.end.x-38]:
		for y in [STAGE.position.y,STAGE.end.y]:
			draw_rect(Rect2(x,y-2,38,5),Color("ecae65"))
	draw_rect(COUNTER.grow(5),Color("1f1422"))
	draw_rect(Rect2(COUNTER.position+Vector2(0,5),COUNTER.size),Color("7f4231"))
	draw_rect(COUNTER,Color("e5a267"))
	draw_rect(COUNTER.grow(-3),PAPER)
	draw_rect(COUNTER.grow(-7),Color("c78d5d"),false,2)
	for i in range(42,765,5):
		draw_rect(Rect2(1012,i,390,1),Color("b8683609"))
	draw_rect(Rect2(1035,107,344,2),Color("d39962"))
	for i in 43:
		draw_rect(Rect2(1035+i*8,571,5,2),Color("bd8052"))


static func _frame(b: Button, rect: Rect2, bg: Color, border: Color, width := 3) -> void:
	b.draw_rect(rect,border)
	b.draw_rect(rect.grow(-width),bg)


static func _portrait(b: Button, variant: int, target: Rect2, crop: Rect2) -> void:
	crop.position += Vector2(variant%16*128,variant/16*112)
	b.draw_texture_rect_region(PORTRAITS,target,crop)


static func _gem(b: Button, pos: Vector2, color: Color) -> void:
	for i in range(-6,7):
		b.draw_rect(Rect2(pos+Vector2(abs(i)-6,i),Vector2(13-2*abs(i),1)),color)
	b.draw_rect(Rect2(pos-Vector2(2,3),Vector2(3,2)),Color("fff8d6"))


func _paint(b: Button, kind: String, choice: int) -> void:
	var rect := Rect2(Vector2(0,2 if b.button_pressed else 0),b.size)
	var hot := b.is_hovered()
	var variant := _variant(kind,choice)
	var active := variant == look
	var selected: bool = active and _keyboard_group >= 0 and ORDERS[_keyboard_group] == kind
	var rim := Color("5c271b") if active else (Color("d46028") if hot else Color("ba8050"))
	match kind:
		"display":
			_actor(b)
		"shuffle":
			Instruments.print_at(b,Vector2(0,34),"换一组",24,TEXT if hot else RUST,140,UI.RIGHT,0)
			if hot:
				b.draw_rect(Rect2(69,41,71,2),RUST)
		"coat":
			_frame(b,rect,PAPER,rim,4 if active else 2)
			var well := rect.grow(-6 if active else -4)
			var color := Color(COLORS[choice])
			b.draw_rect(well,color.lightened(0.12) if hot else color)
			b.draw_rect(Rect2(well.end-Vector2(well.size.x,5),Vector2(well.size.x,5)),color.darkened(0.24))
			b.draw_rect(Rect2(well.position,Vector2(well.size.x,3)),color.lightened(0.3))
			if active: _gem(b,rect.position+Vector2(15,15),Color.WHITE)
		"hat":
			_frame(b,rect,Color("4f3932") if active else (Color("273f57") if hot else Color("17283c")),UI.AMBER if active or hot else Color("435970"))
			if active:
				b.draw_rect(Rect2(0,b.size.y-6,b.size.x,6),UI.AMBER)
				_gem(b,rect.position+Vector2(18,18),UI.AMBER)
			_portrait(b,variant,Rect2(rect.position+Vector2(43,8),Vector2(144,134)),Rect2(6,0,108,101))
			Instruments.print_at(b,rect.position+Vector2(0,172),HATS[choice],24,UI.GOLD if active else UI.CREAM,b.size.x,UI.CENTER,0)
		"eye":
			_frame(b,rect,Color("ffe8c0") if active or hot else Color("edc69b"),rim,4 if active else 2)
			_portrait(b,variant,Rect2(rect.position+Vector2(4,7),Vector2(72,72)),Rect2(31,10,60,60))
			if active: _gem(b,rect.position+Vector2(12,11),RUST)
		"back", "confirm":
			var primary := kind == "confirm"
			var fill := (Color("cf4c23") if hot else Color("ba401f")) if primary else (Color("ffd592") if hot else Color("f5dbb2"))
			var shade := Color("662817") if primary else Color("9d633a")
			_frame(b,rect,fill,shade,3)
			b.draw_rect(Rect2(rect.position+Vector2(4,4),Vector2(b.size.x-8,3)),fill.lightened(0.25))
			b.draw_rect(Rect2(rect.position+Vector2(3,b.size.y-9),Vector2(b.size.x-6,6)),fill.darkened(0.24))
			Instruments.print_at(b,rect.position+Vector2(0,45),"确认造型" if primary else "返回",24,Color("fff9df") if primary else TEXT,b.size.x,UI.CENTER,0)
	if selected:
		b.draw_rect(rect.grow(3),Color("5bcbcf"),false,3)


func _actor(b: Button) -> void:
	var feet := FEET-STAGE.position
	for i in 16:
		var angle := i*1.537
		var dot := Vector2(462,214)+Vector2(cos(angle)*161,sin(angle)*137)
		var a := 0.16+0.24*(1+sin(_clock*2.7+i))
		b.draw_rect(Rect2(dot.round(),Vector2(2,2)),Color(0.71,0.94,1.0,a))
	for j in 11:
		var w := 82-roundi(1.4*j*j/3)
		b.draw_rect(Rect2(feet+Vector2(-w,j-6),Vector2(w*2,2)),Color("28162765"))
	if _showcase < 0.0:
		_portrait(b,look,Rect2(feet-Vector2(61,101)*3,Vector2(384,336)),Rect2(0,0,128,112))
		return
	var index := mini(3,floori(_showcase/1.05))
	var action: String = ["walk","dig","cook","serve"][index]
	Robot.draw(b,feet,_showcase,1,action,"drill",12.0,0.0,look)
