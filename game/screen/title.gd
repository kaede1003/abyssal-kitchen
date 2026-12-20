extends Control

const Instruments=preload("res://game/ui/instruments.gd")
const UI = preload("res://game/ui/ui.gd")
const Surface = preload("res://game/art/surface.gd")
const Mark = preload("res://game/art/wordmark.gd")

var selection := 0
var buttons: Array[Button] = []
var layer: Control
var modal: Control
var slots := {}
var most_recent := 0
var pending_slot := 0
var pending_look:=0
var requested_mode := "story"
var clock := 0.0
var cursor: Control

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var view := Surface.new()
	view.title = true
	add_child(view)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color("0c1429bb"),Color("141d3733"),Color("12182d00")])
	grad.offsets = PackedFloat32Array([0,0.58,1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	var shade := TextureRect.new()
	shade.texture = tex
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	UI.place(self,shade,Rect2(0,0,852,810))
	var mark := Mark.new()
	UI.place(self,mark,Rect2(69,106,556,160))
	Instruments.label(self,"地 心 美 食",Rect2(172,258,341,60),36,UI.CREAM,UI.CENTER,9)
	for x in [121,467]:
		UI.swatch(self,Rect2(x-3,286,106,7),Color("2c273d"))
		UI.swatch(self,Rect2(x,288,100,3),Color("ffe092"))
	var last_time := -1
	for i in range(1,4):
		slots[i] = Game.storage.load_slot(i)
		if not slots[i].is_empty() and (slots[i].saved_at>last_time or (slots[i].saved_at==last_time and Game.last_slot==i)):
			last_time = slots[i].saved_at
			most_recent = i
	layer = UI.layer(self)
	_menu()
	Instruments.label(self,"v"+str(ProjectSettings.get_setting("application/config/version")),Rect2(1284,751,126,40),18,UI.DIM,UI.RIGHT)

func _menu() -> void:
	UI.clear(layer)
	buttons = []
	var items := []
	if most_recent>0:
		items.append(["继续旅程",_continue])
	items.append(["故事模式" if not most_recent else "新的旅程",_story])
	items.append(["无尽航行",_free])
	if most_recent>0:
		items.append(["航行存档",_slots])
	items.append(["录像舱",Game.menu_requested.emit.bind("replays")])
	items.append(["游戏设置",_settings])
	if not OS.has_feature("web"):
		items.append(["退出游戏",_quit])
	var y0 := 337 if most_recent else 354
	var step := 52 if most_recent else 65
	var h := 49 if most_recent else 57
	for i in range(items.size()):
		var b:=UI.button(layer,items[i][0],Rect2(169,y0+i*step,287,h),items[i][1],"bare",36)
		b.add_theme_font_override("font",Instruments.TYPE)
		b.add_theme_constant_override("outline_size",9)
		UI.tip(b,{"录像舱":"录制与回放    F8","故事模式":"从迫降开始","新的旅程":"从迫降开始","航行存档":"读取存档","无尽航行":"自由探索星系","游戏设置":"画面与声音","退出游戏":"退出","继续旅程":"读取最近的存档"}.get(items[i][0],""))
		b.mouse_entered.connect(_select.bind(i))
		buttons.append(b)
	if most_recent:
		var entry: Dictionary = slots[most_recent]
		UI.outline(UI.label(layer,"%s    第 %d 天    ·    %s" % [entry.planet,entry.day,Game.PHASE_NAMES[entry.phase]],Rect2(84,706,495,35),18,UI.CREAM,UI.CENTER),6)
	cursor=UI.icon(layer,"arrow",Vector2(-60,0),3.5)
	_select(0,false)

func _select(index: int, sound: bool=true) -> void:
	if is_instance_valid(modal):
		return
	if index != selection and sound:
		Sound.fx("select")
	selection = posmod(index,buttons.size())
	for i in range(buttons.size()):
		buttons[i].position.x = 201 if i==selection else 184
		buttons[i].add_theme_color_override("font_color",UI.GOLD if i==selection else UI.CREAM)
	queue_redraw()

func _process(dt: float) -> void:
	clock+=dt if Game.settings.motion else 0.0
	if is_instance_valid(cursor) and not buttons.is_empty():
		cursor.position=Vector2(203+round(sin(clock*4)*4.0),buttons[selection].get_rect().get_center().y-21)

func _continue() -> void:
	if not Game.read_slot(most_recent):
		Game.notice("找不到可恢复的记录，请选择其他存档")

func _story() -> void:
	_start_mode("story")

func _free() -> void:
	_start_mode("endless")

func _start_mode(mode: String) -> void:
	requested_mode = mode
	for i in range(1,4):
		if not Game.storage.exists(i):
			pending_slot = i
			_outfit()
			return
	_slots(true)

func _slots(overwrite: bool=false) -> void:
	handle_back()
	modal = UI.layer(self,UI.RECT,true)
	UI.swatch(modal,UI.RECT,Color("040918c9"))
	var card := UI.panel(modal,Rect2(309,121,822,568))
	UI.label(card,"为新旅程选择存档" if overwrite else "航行存档",Rect2(44,29,565,56),34)
	UI.label(card,"存档已满。" if overwrite else "自动保存",Rect2(44,82,681,39),19,UI.DIM)
	UI.button(card,"返回",Rect2(675,38,106,46),handle_back,"quiet",19)
	for j in range(3):
		var entry: Dictionary = slots[j+1]
		var y := 143+132*j
		var row := UI.panel(card,Rect2(42,y,738,116),UI.PANEL,UI.BORDER)
		UI.chip(row, Rect2(20,32,52,47),"%02d" % (j+1),UI.BLUE,20)
		if not entry.is_empty():
			UI.label(row,"%s   ·   第 %d 天    %s" % [entry.planet,entry.day,Game.PHASE_NAMES[entry.phase]],Rect2(94,14,470,43),24)
			UI.label(row,"%s   /   第 %d 站   /   已游玩 %d 分钟" % ["故事模式" if entry.mode=="story" else "无尽航行",entry.visited,int(entry.get("play_seconds",0)/60)],Rect2(94,58,476,40),18,UI.DIM)
		else:
			UI.label(row,"存档损坏" if Game.storage.exists(j+1) else "尚未启航",Rect2(94,0,455,116),21,UI.DIM)
		var btn := UI.button(row,"选择" if overwrite else "读取",Rect2(560,32,151,52),_choose_slot.bind(j+1,overwrite),"default" if overwrite else "mint")
		btn.disabled = not overwrite and entry.is_empty()

func _choose_slot(which: int, overwrite: bool) -> void:
	if not overwrite:
		if not Game.read_slot(which):
			Game.notice("无法读取这个存档")
		return
	pending_slot = which
	UI.clear(modal)
	UI.swatch(modal,UI.RECT,Color("040918c9"))
	var dialog := UI.panel(modal,Rect2(405,256,630,298))
	UI.label(dialog,"覆盖存档 %02d ？" % which,Rect2(43,36,510,50),30)
	UI.label(dialog,"原有旅程和备份将被替换，此操作无法撤销。",Rect2(43,96,550,62),21,UI.DIM)
	UI.button(dialog,"保留旧档",Rect2(43,196,257,58),_slots.bind(true),"default")
	UI.button(dialog,"确认覆盖",Rect2(325,196,257,58),_overwrite,"danger")

func _overwrite() -> void:
	_outfit()

func _discard_modal()->void:
	if is_instance_valid(modal):
		remove_child(modal)
		modal.queue_free()
		modal=null

func _outfit()->void:
	_discard_modal()
	modal=preload("res://game/screen/outfit.gd").new()
	modal.setup(pending_look)
	modal.accepted.connect(_look_ok)
	modal.cancelled.connect(_discard_modal)
	UI.place(self,modal,UI.RECT,Control.MOUSE_FILTER_STOP)
	Sound.fx("open")

func _look_ok(chosen:int)->void:
	pending_look=chosen
	_discard_modal()
	modal=load("res://game/field/hangar.gd").new()
	modal.setup(true,requested_mode=="endless")
	modal.closed.connect(_outfit)
	modal.chosen.connect(_embark)
	UI.place(self,modal,UI.RECT,Control.MOUSE_FILTER_STOP)

func _embark(hull:int)->void:
	if not Game.owned(hull):return
	Game.new_game(requested_mode,modal.departure_seed if requested_mode=="endless" else 0,pending_slot,pending_look,hull)

func _settings() -> void:
	Game.menu_requested.emit("settings")

func _quit() -> void:
	Game.menu_requested.emit("quit")

func handle_back() -> bool:
	if is_instance_valid(modal):
		if modal.has_method("handle_back") and modal.handle_back():return true
		modal.queue_free()
		modal = null
		return true
	return false

func _unhandled_input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo or is_instance_valid(modal):
		return
	match e.keycode:
		KEY_W, KEY_UP:
			_select(selection-1)
		KEY_S, KEY_DOWN:
			_select(selection+1)
		KEY_ENTER, KEY_SPACE:
			buttons[selection].pressed.emit()
		_:
			return
	get_viewport().set_input_as_handled()
