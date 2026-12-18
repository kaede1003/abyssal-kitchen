extends Control
const S = preload("res://tests/combat_lab/skin.gd")
const UI = S.UI
const Rules = S.Rules
const Trial = preload("res://tests/combat_lab/trial.gd")
const Batch = preload("res://tests/combat_lab/batch.gd")
const Instrument = preload("res://tests/combat_lab/readout.gd")
const Inspector = preload("res://tests/combat_lab/inspector.gd")
const STAGE := Instrument.STAGE
const SPEEDS := [.25, .5, 1., 2., 4.]
var draft: Dictionary
var trial: Trial
var paused := true
var dirty := false
var pin := {}
var outlines := false
var message := ""
var _notice_time := 0.0
var _pace := 2
var _clock := 0.0
var _jump := false
var _left := false
var _right := false
var _pointer := Vector2.ZERO
var _tail := 0.0
var _viewport: SubViewport
var _start: Button
var _pin: Button
var _pace_btn: Button
var _panel: Inspector
var _hud: Instrument
var _file: FileDialog
var _mode := ""
var _last_result: Dictionary


static func initial(spec: Dictionary) -> Dictionary:
	if spec.is_empty(): return {"cfg": Rules.resolve({})}
	if spec.keys().size() == 1 and spec.has("base") and spec.base is Dictionary:
		var error := Rules.validate(spec.base)
		if error: return {"error": error}
		return {"cfg": Rules.resolve(spec.base)}
	var plan := Rules.plan(spec)
	if plan.has("error"): return plan
	return {"cfg": plan.runs[0].config, "matrix": true}


func build(cfg: Dictionary) -> void:
	draft = cfg.duplicate(true)
	theme = UI.make_theme()
	mouse_filter = MOUSE_FILTER_IGNORE
	S.Breeze.tint(self, Rect2(0, 0, 1440, 810), Color("113549a1"))
	S.Breeze.tint(self, Rect2(0, 0, 1440, 810), Color("25213c80"), true, true)
	_header()
	_stage()
	S.Breeze.backplate(self, Rect2(23, 647, 962, 142), .87)
	_rebuild()
	_hud = Instrument.new()
	_hud.desk = self
	UI.place(self, _hud, UI.RECT)
	_panel = Inspector.new()
	UI.place(self, _panel, Rect2(1001, 88, 417, 701))
	_panel.attach(self)
	_pin = S.word(self, Rect2(837, 676, 119, 43), "固定对照", _toggle_pin,
		"固定本轮指标。更换装配后，保留同一场地与驾驶策略对照", true, 18)
	_item_keys()
	_file = FileDialog.new()
	_file.access = FileDialog.ACCESS_FILESYSTEM
	_file.filters = PackedStringArray(["*.json ; JSON"])
	_file.current_dir = OS.get_user_data_dir()
	_file.file_selected.connect(_selected)
	add_child(_file)
	redraw()


func _header() -> void:
	var logo := UI.layer(self, Rect2(28, 17, 54, 54))
	logo.draw.connect(func():
		var p := Vector2(27, 27)
		logo.draw_circle(p, 18, Color("1e4d5b"))
		logo.draw_circle(p, 17, S.MINT, false, 2, true)
		for i in 4:
			var axis := Vector2.from_angle(i * PI / 2)
			logo.draw_line(p + axis * 12, p + axis * 23, S.MINT, 3)
		logo.draw_rect(Rect2(22, 22, 10, 10), S.GOLD))
	UI.label(self, "战斗实验室", Rect2(91, 10, 198, 63), 30, S.WHITE)
	_start = S.word(self, Rect2(290, 18, 120, 48), "开始", _toggle, "开始或暂停    P", false, 22, true)
	S.word(self, Rect2(423, 18, 84, 48), "单帧", _step_once, "暂停并推进一帧    .", false, 19)
	S.word(self, Rect2(509, 18, 84, 48), "重开", restart, "从相同种子重新开始    R", false, 19)
	_pace_btn = S.word(self, Rect2(599, 18, 94, 48), "1×", _speed, "切换观察速度。逻辑固定每秒 60 帧", true, 21)
	var controls := UI.label(self, "操作", Rect2(720, 18, 105, 48), 18, S.DIM, UI.CENTER)
	UI.tip(controls, S.PILOT_HINTS[0] + "\nP 暂停，R 重开，句点单帧，V 切换攻击模式")
	S.word(self, Rect2(1004, 18, 119, 48), "载入配置", _dialog.bind("load"),
		"打开配置文件。批测矩阵会取第一轮", false, 18)
	S.word(self, Rect2(1133, 18, 119, 48), "保存配置", _dialog.bind("save"), "保存右侧设置", false, 18)
	S.word(self, Rect2(1260, 18, 150, 48), "导出 JSON", _dialog.bind("report"),
		"导出当前配置、测量结果、事件和固定对照", true, 18)


func _stage() -> void:
	var rim := Panel.new()
	rim.add_theme_stylebox_override("panel", S.round_box(S.INK, Color("93c2d793"), 4))
	UI.place(self, rim, STAGE.grow(2))
	var surface := SubViewportContainer.new()
	surface.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	surface.scale = Vector2.ONE * (2.0 / 3.0)
	UI.place(self, surface, Rect2(STAGE.position, UI.RECT.size))
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1440, 810)
	_viewport.disable_3d = true
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_viewport.handle_input_locally = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	surface.add_child(_viewport)


func _item_keys() -> void:
	for i in Rules.ITEMS.size():
		var id: String = Rules.ITEMS[i]
		var b := S.Breeze.key(self, Rect2(109 + i * 75, 555, 75, 54), consume.bind(id),
			["修复机体    1", "补充氧气    2", "使用爆破弹    3"][i],
			func(btn):
				if btn.is_hovered(): btn.draw_line(Vector2(13, 49), Vector2(62, 49), S.GOLD, 2.0))
		b.name = "Use_" + id


func _rebuild() -> bool:
	var failure := Rules.validate(draft)
	if failure:
		notify(failure)
		return false
	if is_instance_valid(trial):
		_viewport.remove_child(trial)
		trial.free()
	trial = Trial.new()
	trial.configure(draft, true)
	_viewport.add_child(trial)
	_clock = 0
	_release()
	_tail = 0
	_last_result = {}
	dirty = false
	paused = true
	redraw()
	return true


func _release() -> void:
	_left = false
	_right = false
	_jump = false


func restart() -> void:
	if _rebuild():
		paused = false
		redraw()


func _toggle() -> void:
	if dirty or trial.outcome:
		restart()
		return
	paused = not paused
	_release()
	redraw()


func _speed() -> void:
	_pace = (_pace + 1) % SPEEDS.size()
	_pace_btn.text = String.num(SPEEDS[_pace], 2) + "×"


func _step_once() -> void:
	if dirty or trial.outcome:
		if not _rebuild(): return
	paused = true
	_tick()
	redraw()


func same_arena() -> bool:
	if pin.is_empty(): return false
	for key in Rules.ARENA + ["seed"]:
		if key != "name" and pin.config[key] != trial.cfg[key]: return false
	return true


func _toggle_pin() -> void:
	if pin.is_empty():
		if trial.frame == 0:
			notify("还没有可固定的测量结果")
			return
		pin = {"config": trial.cfg.duplicate(true), "metrics": _result()}
		_pin.text = "取消对照"
	else:
		pin = {}
		_pin.text = "固定对照"
	redraw()


func edited() -> void:
	dirty = draft != trial.cfg
	if dirty:
		paused = true
		_release()
	redraw()


func notify(value: String) -> void:
	message = value
	_notice_time = 3.0
	redraw()


func redraw() -> void:
	if not is_instance_valid(_hud): return
	_start.text = "应用" if dirty else ("再来" if trial.outcome else ("开始" if paused else "暂停"))
	_hud.queue_redraw()
	_panel.refresh_counts()


func consume(id: String) -> void:
	if dirty and not _rebuild(): return
	if trial.outcome: return
	trial.queue_supply(id)
	if paused: _step_once()


func _controls() -> Dictionary:
	var keys := Input.is_key_pressed
	var mouse := _pointer
	var direction: Vector2 = ((mouse - STAGE.position) * .5 + trial.view.cam - trial.actor).normalized()
	var steer := int(keys.call(KEY_D) or keys.call(KEY_RIGHT)) - int(keys.call(KEY_A) or keys.call(KEY_LEFT))
	var up: bool = keys.call(KEY_W) or keys.call(KEY_UP)
	var down: bool = keys.call(KEY_S) or keys.call(KEY_DOWN)
	var aim := Vector2.ZERO
	var drill := Vector2.ZERO
	var assist: bool = keys.call(KEY_K)
	if _right and STAGE.has_point(mouse): aim = direction
	elif assist: aim = trial.fauna.assist(Vector2(trial.facing, 0))
	elif _left and STAGE.has_point(mouse): drill = direction
	elif keys.call(KEY_J):
		drill = Vector2(steer, int(down) - int(up)).normalized()
		if drill.is_zero_approx(): drill = Vector2(trial.facing, 0)
	elif down: drill = Vector2.DOWN
	var controls := {"steer": steer, "winch": up and drill.is_zero_approx(), "down": down, "mine": drill,
		"shot": aim, "assist": assist, "jump": _jump, "jet": Input.is_key_pressed(KEY_F)}
	_jump = false
	return controls


func _tick() -> void:
	var before := trial.rejected
	trial.step(_controls() if trial.cfg.pilot == "manual" else {})
	if trial.rejected > before and trial.cfg.pilot == "manual":
		notify("道具正在冷却" if trial._supply_cooldown > 0 else trial.hint_text)
	if trial.outcome and _last_result.is_empty():
		_last_result = trial.result()
		paused = true
		if trial.outcome == "clear": _tail = 1.8
		_release()


func _physics_process(dt: float) -> void:
	if not is_instance_valid(trial): return
	if paused:
		if _tail > 0 and not _file.visible:
			var slice: float = dt * SPEEDS[_pace]
			_tail -= slice
			trial.fauna.aftermath.advance(trial.fauna, slice)
			trial.view.tick(slice)
			trial.hud.tick(slice)
		return
	_clock += dt * 60 * SPEEDS[_pace]
	while _clock >= 1 and not paused:
		_clock -= 1
		_tick()
	redraw()


func _process(dt: float) -> void:
	if _notice_time > 0:
		_notice_time -= dt
		if _notice_time <= 0:
			message = ""
			redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		paused = true
		_release()
		redraw()


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_file) or _file.visible: return
	if event is InputEventMouse: _pointer = event.position
	if event is InputEventMouseButton:
		if not event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT: _left = false
			if event.button_index == MOUSE_BUTTON_RIGHT: _right = false
		var focus := get_viewport().gui_get_focus_owner()
		if event.pressed and focus is LineEdit and not focus.get_global_rect().has_point(event.position):
			focus.release_focus()
		# The SubViewportContainer owns the world texture. Capture arena
		# presses before it can consume a mouse event, leaving belt buttons
		# and the rest of the inspector to Godot's GUI dispatch.
		if (event.pressed and STAGE.has_point(event.position)
				and not Rect2(41, 551, 304, 62).has_point(event.position)
				and not dirty and not trial.outcome and trial.cfg.pilot == "manual"):
			if event.button_index == MOUSE_BUTTON_LEFT: _left = true
			if event.button_index == MOUSE_BUTTON_RIGHT: _right = true
			if _left or _right:
				paused = false
				get_viewport().set_input_as_handled()
				redraw()
				return
	if get_viewport().gui_get_focus_owner() is LineEdit: return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_P, KEY_ESCAPE: _toggle()
			KEY_R: restart()
			KEY_V:
				if draft.weapon in Game.Arsenal.MODES:
					_panel.change("alternate",not draft.alternate)
					if trial.frame==0:_rebuild()
			KEY_T:
				if not paused and trial.cfg.pilot=="manual":trial.reload_weapon()
			KEY_PERIOD: _step_once()
			KEY_1, KEY_2, KEY_3: consume(Rules.ITEMS[event.keycode - KEY_1])
			KEY_SPACE: _jump = true
		if event.keycode in [KEY_SPACE, KEY_F, KEY_W, KEY_A, KEY_S, KEY_D, KEY_J, KEY_K, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]:
			if trial.cfg.pilot == "manual" and not dirty and not trial.outcome:
				paused = false
				redraw()


func _dialog(mode: String) -> void:
	paused = true
	_release()
	redraw()
	_mode = mode
	_file.title = {"load": "载入配置", "save": "保存配置", "report": "导出本轮数据"}[mode]
	_file.file_mode = FileDialog.FILE_MODE_OPEN_FILE if mode == "load" else FileDialog.FILE_MODE_SAVE_FILE
	_file.current_file = "" if mode == "load" else ("combat-report.json" if mode == "report" else "combat-config.json")
	_file.popup_centered_ratio(.75)


func _result() -> Dictionary:
	return trial.result() if _last_result.is_empty() else _last_result


func _selected(path: String) -> void:
	if _mode == "load":
		var loaded := Batch.read_spec({"--config": path})
		if loaded.has("error"):
			notify(loaded.error)
			return
		var start := initial(loaded.data)
		if start.has("error"):
			notify(start.error)
			return
		draft = start.cfg
		_rebuild()
		_panel.refresh()
		if start.get("matrix", false): notify("已载入矩阵首轮")
		return
	if _mode == "save":
		var invalid := Rules.validate(draft)
		if invalid:
			notify(invalid)
			return
	var data := {"base": draft} if _mode == "save" else {
		"schema": Batch.VERSION, "hz": 60, "config": trial.cfg, "metrics": _result(), "pin": pin}
	var err := Batch.save(path, data)
	notify(err if err else "已保存  " + path.get_file())
