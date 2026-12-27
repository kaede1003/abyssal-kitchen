extends Control

const Instruments=preload("res://game/ui/instruments.gd")
const UI = preload("res://game/ui/ui.gd")
const Surface = preload("res://game/art/surface.gd")
const Mark = preload("res://game/art/wordmark.gd")
const Demo = preload("res://game/core/demo.gd")
const DEMO_BADGE: Texture2D = preload("res://game/art/v42/demo_badge_ribbon.png")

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
var _picker_choice := 0
var _picker_cards: Array[Button] = []
var _delete_confirm_slot := 0

func _reload_slots() -> void:
	slots.clear()
	most_recent = 0
	var last_time := -1
	for i in range(1, 4):
		slots[i] = Game.storage.load_slot(i)
		if not slots[i].is_empty() and (slots[i].saved_at > last_time or (slots[i].saved_at == last_time and Game.last_slot == i)):
			last_time = slots[i].saved_at
			most_recent = i

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_reload_slots()
	var view := Surface.new()
	view.title = true
	if most_recent > 0 and not slots[most_recent].is_empty():
		var rec: Dictionary = slots[most_recent]
		view.title_biome = clampi(int(rec.get("biome", 0)), 0, 2)
		view.title_hull = clampi(int(rec.get("hull", 0)), 0, 4)
		view.title_look = clampi(int(rec.get("look", 0)), 0, 95)
	add_child(view)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color("0a1122cc"),Color("121a3258"),Color("12182d00")])
	grad.offsets = PackedFloat32Array([0,0.52,1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	var shade := TextureRect.new()
	shade.texture = tex
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	UI.place(self,shade,Rect2(0,0,760,810))
	var mark := Mark.new()
	UI.place(self,mark,Rect2(69,106,556,160))
	if Demo.is_demo() and DEMO_BADGE != null:
		var badge_rect := TextureRect.new()
		badge_rect.name = "DemoTitleBadge"
		badge_rect.texture = DEMO_BADGE
		badge_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.place(self, badge_rect, Rect2(564, 72, 178, 100))
	Instruments.label(self,"地 心 美 食",Rect2(150,258,386,60),36,UI.IVORY,UI.CENTER,9)
	for x in [58,548]:
		UI.swatch(self,Rect2(x-3,286,88,7),Color("2c273d"))
		UI.swatch(self,Rect2(x,288,82,3),Color("ffe092"))
	layer = UI.layer(self)
	_menu()
	var ver_str := "v" + str(ProjectSettings.get_setting("application/config/version")) + (" DEMO" if Demo.is_demo() else "")
	Instruments.label(self, ver_str, Rect2(1184, 751, 226, 40), 18, Color("dfd0b8"), UI.RIGHT)

func _menu() -> void:
	UI.clear(layer)
	buttons = []
	var items := []
	if most_recent>0:
		items.append(["继续旅程",_continue])
	var unlocked := Game.endless_unlocked()
	items.append(["新的旅程" if (most_recent>0 or unlocked) else "故事模式",_new_journey])
	if most_recent>0:
		items.append(["航行存档",_slots])
	items.append(["录像舱",Game.menu_requested.emit.bind("replays")]) # DEV_REPLAY
	if Demo.is_demo():
		items.append(["加入愿望单",Game.menu_requested.emit.bind("demo_finale")])
	items.append(["游戏设置",_settings])
	items.append(["制作名单",_credits])
	if not OS.has_feature("web"):
		items.append(["退出游戏",_quit])
	var compact := most_recent > 0 or items.size() >= 6
	var y0 := 326 if compact else 352
	var step := 48 if compact else 58
	var h := 43 if compact else 50
	var fsize := 30 if compact else 35
	for i in range(items.size()):
		var b:=UI.button(layer,items[i][0],Rect2(169,y0+i*step,287,h),items[i][1],"bare",fsize)
		b.add_theme_font_override("font",Instruments.TYPE)
		b.add_theme_constant_override("outline_size",9)
		# DEV_REPLAY_BEGIN
		UI.tip(b,{"录像舱":"录制与回放    F8","加入愿望单":"查看试玩版亮点并加入 Steam 愿望单","故事模式":"从迫降开始","新的旅程":"选择模式" if unlocked else "从迫降开始","航行存档":"读取存档","游戏设置":"画面与声音","制作名单":"查看制作团队与开源致谢","退出游戏":"退出","继续旅程":"读取最近的存档"}.get(items[i][0],""))
		# DEV_REPLAY_ELSE
		# UI.tip(b,{"加入愿望单":"查看试玩版亮点并加入 Steam 愿望单","故事模式":"从迫降开始","新的旅程":"选择模式" if unlocked else "从迫降开始","航行存档":"读取存档","游戏设置":"画面与声音","制作名单":"查看制作团队与开源致谢","退出游戏":"退出","继续旅程":"读取最近的存档"}.get(items[i][0],""))
		# DEV_REPLAY_END
		b.mouse_entered.connect(_select.bind(i))
		buttons.append(b)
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
		buttons[i].add_theme_color_override("font_color",UI.BRIGHT_GOLD if i==selection else UI.IVORY)
	queue_redraw()

func _process(dt: float) -> void:
	clock+=dt if Game.settings.motion else 0.0
	if is_instance_valid(cursor) and not buttons.is_empty():
		cursor.position=Vector2(203+round(sin(clock*4)*4.0),buttons[selection].get_rect().get_center().y-21)

func _continue() -> void:
	if not Game.read_slot(most_recent):
		Game.notice("找不到可恢复的记录，请选择其他存档")

func _new_journey() -> void:
	if Game.endless_unlocked():
		_mode_picker()
	else:
		_start_mode("story")

func _mode_picker() -> void:
	_discard_modal()
	_picker_choice = 0
	_picker_cards = []
	modal = UI.layer(self,UI.RECT,true)
	modal.set_meta("mode_picker",true)
	UI.swatch(modal,UI.RECT,Color("160e07cc"))
	var card := UI.panel(modal,Rect2(340,210,760,390))
	UI.label(card,"新的旅程",Rect2(44,28,500,52),32)
	UI.button(card,"返回",Rect2(614,32,106,46),handle_back,"quiet",19)
	var specs := [
		["story","ship","故事模式","从迫降开始",UI.AMBER],
		["endless","compass","无尽航行","自由探索星系",UI.MINT],
	]
	for i in 2:
		var sp:Array = specs[i]
		var box := UI.button(card,"",Rect2(44+i*348,112,324,228),_start_mode.bind(sp[0]),"quiet")
		box.name = "Mode_" + str(sp[0])
		UI.icon(box,sp[1],Vector2(162,74),6.2)
		UI.label(box,sp[2],Rect2(16,130,292,46),28,sp[4],UI.CENTER)
		UI.label(box,sp[3],Rect2(16,176,292,36),18,UI.DIM,UI.CENTER)
		box.mouse_entered.connect(_focus_mode.bind(i))
		_picker_cards.append(box)
	_focus_mode(0,false)
	Sound.fx("open")

func _focus_mode(index:int, sound:bool=true) -> void:
	if _picker_cards.is_empty():return
	if index != _picker_choice and sound:
		Sound.fx("select")
	_picker_choice = posmod(index,_picker_cards.size())
	for i in _picker_cards.size():
		var on := i == _picker_choice
		var rim := (UI.AMBER if i==0 else UI.MINT) if on else Color("8a663d")
		var bg := Color("fff6e3") if on else Color("eddcb9")
		_picker_cards[i].add_theme_stylebox_override("normal",UI.box(bg,rim,10,3 if on else 2))

func _start_mode(mode: String) -> void:
	requested_mode = mode
	for i in range(1,4):
		if not Game.storage.exists(i):
			pending_slot = i
			_outfit()
			return
	_slots(true)

func _slots(overwrite: bool=false, keep_confirm: bool=false) -> void:
	var prev_confirm := _delete_confirm_slot if keep_confirm else 0
	handle_back()
	_delete_confirm_slot = prev_confirm
	_reload_slots()
	modal = UI.layer(self,UI.RECT,true)
	modal.name = "SlotsModal"
	UI.swatch(modal,UI.RECT,Color("160e07cc"))
	var card := UI.panel(modal,Rect2(289,121,862,568))
	UI.label(card,"为新旅程选择存档" if overwrite else "航行存档",Rect2(44,29,595,56),34)
	UI.label(card,"存档已满。" if overwrite else "自动保存",Rect2(44,82,681,39),19,UI.DIM)
	UI.button(card,"返回",Rect2(715,38,106,46),handle_back,"quiet",19)
	for j in range(3):
		var s_idx := j + 1
		var entry: Dictionary = slots[s_idx]
		var occupied := not entry.is_empty() or Game.storage.exists(s_idx)
		var y := 143+132*j
		var row := UI.panel(card,Rect2(42,y,778,116),UI.VELLUM,UI.BORDER,10)
		row.name = "SlotRow_%d" % s_idx
		UI.chip(row, Rect2(20,32,52,47),"%02d" % s_idx,UI.BLUE,20)
		if not entry.is_empty():
			var l1 := UI.label(row,"%s    第 %d 天    %s" % [entry.planet,entry.day,Game.PHASE_NAMES[entry.phase]],Rect2(94,14,422,43),23)
			l1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			var l2 := UI.label(row,"%s   /   第 %d 站   /   已游玩 %d 分钟" % ["故事模式" if entry.mode=="story" else "无尽航行",entry.visited,int(entry.get("play_seconds",0)/60)],Rect2(94,58,422,40),17,UI.DIM)
			l2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		else:
			UI.label(row,"存档损坏" if Game.storage.exists(s_idx) else "尚未启航",Rect2(94,0,422,116),21,UI.DIM)
		if overwrite or not entry.is_empty():
			var btn := UI.button(row,"选择" if overwrite else "读取",Rect2(526,32,112,52),_choose_slot.bind(s_idx,overwrite),"default" if overwrite else "mint",19)
			btn.name = "LoadSlot_%d" % s_idx
		if occupied:
			var confirming := _delete_confirm_slot == s_idx
			var del := UI.button(row,"确认删除" if confirming else "删除",Rect2(648,32,112,52),_request_delete_slot.bind(s_idx,overwrite),"danger" if confirming else "quiet",18)
			del.name = "DeleteSlot_%d" % s_idx
			if not confirming:
				del.add_theme_color_override("font_color", Color("a83024"))
				del.add_theme_color_override("font_hover_color", Color("8f1e14"))
				del.add_theme_color_override("font_pressed_color", Color("73160e"))
				del.add_theme_stylebox_override("normal", UI.box(Color("f7e9d8"), Color("a83024aa"), 8, 1, 2))
				del.add_theme_stylebox_override("hover", UI.box(Color("f9ded6"), Color("b42c22"), 8, 2, 2))
				del.add_theme_stylebox_override("pressed", UI.box(Color("ecc5bc"), Color("7d1f18"), 8, 2, 1))

func _request_delete_slot(which: int, overwrite: bool) -> void:
	if _delete_confirm_slot != which:
		_delete_confirm_slot = which
		Sound.fx("select")
		_slots(overwrite, true)
		return
	_delete_confirm_slot = 0
	if Game.delete_slot(which):
		Sound.fx("back")
		_discard_modal()
		_reload_slots()
		_menu()
		_slots(overwrite, false)
	else:
		Sound.fx("deny")
		_slots(overwrite, false)

func _choose_slot(which: int, overwrite: bool) -> void:
	_delete_confirm_slot = 0
	if not overwrite:
		if not Game.read_slot(which):
			Game.notice("无法读取这个存档")
		return
	pending_slot = which
	if slots.get(which, {}).is_empty() and not Game.storage.exists(which):
		_outfit()
		return
	UI.clear(modal)
	UI.swatch(modal,UI.RECT,Color("160e07cc"))
	var dialog := UI.panel(modal,Rect2(405,256,630,298))
	UI.label(dialog,"覆盖存档 %02d ？" % which,Rect2(43,36,510,50),30)
	UI.label(dialog,"原有旅程和备份将被替换，此操作无法撤销。",Rect2(43,96,550,62),21,UI.DIM)
	UI.button(dialog,"保留旧档",Rect2(43,196,257,58),_slots.bind(true),"default")
	UI.button(dialog,"确认覆盖",Rect2(325,196,257,58),_overwrite,"danger")

func _overwrite() -> void:
	_outfit()

func _discard_modal()->void:
	_picker_cards = []
	_delete_confirm_slot = 0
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

func _credits() -> void:
	Game.menu_requested.emit("credits")

func _quit() -> void:
	Game.menu_requested.emit("quit")

func handle_back() -> bool:
	if is_instance_valid(modal):
		if modal.has_method("handle_back") and modal.handle_back():return true
		_discard_modal()
		return true
	return false

func _unhandled_input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo:
		return
	if is_instance_valid(modal):
		if modal.has_meta("mode_picker") and not _picker_cards.is_empty():
			match e.keycode:
				KEY_LEFT, KEY_A:
					_focus_mode(_picker_choice-1)
				KEY_RIGHT, KEY_D:
					_focus_mode(_picker_choice+1)
				KEY_ENTER, KEY_SPACE:
					get_viewport().set_input_as_handled()
					_picker_cards[_picker_choice].pressed.emit()
					return
				KEY_ESCAPE:
					get_viewport().set_input_as_handled()
					handle_back()
					return
				_:
					return
			get_viewport().set_input_as_handled()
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
