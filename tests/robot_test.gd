extends Control
## Headless checks for the baked rig and the fitting room's input contract.
## godot --headless res://tests/robot_test.tscn

const UI = preload("res://game/ui/ui.gd")
const Robot = preload("res://game/art/robot.gd")
const Outfit = preload("res://game/screen/outfit.gd")
const Atlas = Robot.Atlas

var errors := 0
var checks := 0
var decisions := []
var sheet: Outfit


func _ready() -> void:
	Game.test_mode = true
	Game.settings.hints = true
	Game.settings.autopause = false
	Game.s = {"look":27}
	Sound.set_levels(0,0,0)
	theme = UI.make_theme()
	_check_atlas()
	await _test_outfit()
	await Sound.shutdown()
	print("ROBOT · %d checks | %d failed" % [checks,errors])
	get_tree().quit(1 if errors else 0)


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(note)


func _check_atlas() -> void:
	_check(Outfit.PORTRAITS.get_size() == Vector2(128*16,112*6),"Wardrobe grid")
	_check(Vector2i(Robot.SHEET.get_size())==Atlas.SIZE,"Texture import and motion table are from the same bake")
	_check(Robot.resolve_sheet(Robot.SHEET)==Robot.SHEET,"Use the packed sheet in normal play")
	var bounds := Rect2(Vector2.ZERO,Robot.SHEET.get_size())
	for i in range(1,Atlas.PARTS.size()):
		var v: Array = Atlas.PARTS[i]
		var box := Rect2(v[0],v[1],v[2],v[3])
		_check(bounds.encloses(box) and box.has_area(),"Packed image %d" % i)
	_check(Atlas.FRAMES.size() == 6*Robot.CLIPS.size(),"Motion rows")
	_check(Atlas.HEADS.size() == 10,"Front, profile and blink eyes")
	_check(Atlas.TOOLS.size() == 6,"Tools per coat")
	var used := {}
	for row in Atlas.HEADS:
		_check(row.size() == 24,"Hat and coat combinations")
		for index in row:
			_check(0 < index and index < Atlas.PARTS.size() and not used.has(index),"Distinct head %d" % index)
			used[index] = true
	for row in Atlas.TOOLS:
		_check(row.size() == 8,"Drill bit phases, ranged, blade, shoulder and hand")
		for index in row:
			_check(0 < index and index < Atlas.PARTS.size(),"Tool %d" % index)
	for sequence in Atlas.FRAMES:
		_check(sequence.size() == Atlas.STEPS and Atlas.STEPS >= 24,"Animation length")
		for pose in sequence:
			_check(pose.size() == 6 and pose[5] in [0,1],"Pose layout")
			for part in [pose[0],pose[1]]:
				_check(0 <= part and part < Atlas.PARTS.size(),"Pose reference %d" % part)
	for action in ["aim","dig","shoot","jump","walk","climb","cook","serve","hurt","wave","idle","jet","fall","swim","land"]:
		for gear in ["none","drill","pulse","blade"]:
			_check(Robot._pose(action,gear) in Robot.CLIPS,"Supported pose "+action+" "+gear)


func _open(initial: int) -> void:
	if is_instance_valid(sheet):
		sheet.free()
	sheet = Outfit.new()
	sheet.setup(initial)
	sheet.accepted.connect(func(value: int): decisions.append(value))
	sheet.cancelled.connect(func(): decisions.append(-1))
	add_child(sheet)
	await get_tree().process_frame


func _key(key: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = key
	get_viewport().push_input(event,true)


func _click(button: String) -> void:
	var node := sheet.get_node(button) as Button
	var point := node.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	get_viewport().push_input(motion,true)
	for pressed in [true,false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = pressed
		mouse.position = point
		mouse.global_position = point
		get_viewport().push_input(mouse,true)


func _test_outfit() -> void:
	await _open(-40)
	_check(sheet.look == 0,"Minimum look")
	for coat in 6:
		sheet.get_node("coat_%d" % coat).pressed.emit()
		for hat in 4:
			sheet.get_node("hat_%d" % hat).pressed.emit()
			for eye in 4:
				sheet.get_node("eye_%d" % eye).pressed.emit()
				_check(sheet.look == coat*16 + hat*4 + eye,"Selection %d/%d/%d" % [coat,hat,eye])
				_check(Robot.current_look(sheet) == 27,"Preview leaked into save")
	for i in 50:
		var before := sheet.look
		sheet.get_node("shuffle_0").pressed.emit()
		_check(sheet.look != before and sheet.look >= 0 and sheet.look < 96,"Shuffle")
	_check(decisions.is_empty(),"No implicit save")
	for hints in [true,false,true]:
		Game.settings.hints = hints
		UI.refresh_hints(sheet)
		_check(sheet.get_node("hat_2").tooltip_text.is_empty() != hints,"Hover setting")
	_click("coat_4")
	_click("eye_3")
	_click("hat_1")
	_check(sheet.look == 71,"Pointer selections")
	_click("display_0")
	_check(sheet._showcase >= 0,"Preview starts")
	sheet._process(4.3)
	_check(sheet._showcase < 0,"Preview returns to posed portrait")
	_click("confirm_0")
	_key(KEY_ESCAPE)
	sheet.handle_back()
	_check(decisions == [71],"Confirm only once")
	await _open(125)
	_check(sheet.look == 95,"Maximum look")
	_key(KEY_ESCAPE)
	_key(KEY_ENTER)
	_check(decisions == [71,-1],"Cancel only once")
	await _open(0)
	_key(KEY_LEFT)
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	_key(KEY_TAB)
	_key(KEY_LEFT)
	_check(sheet.look == 93,"Keyboard wrap and group order")
	_key(KEY_ENTER)
	_check(decisions == [71,-1,93],"Keyboard accept")
	await _open(41)
	_click("back_0")
	_check(decisions == [71,-1,93,-1],"Pointer return")
	_check(Game.s.look == 27,"Owner decides whether to apply")
