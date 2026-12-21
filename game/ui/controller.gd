extends Control
## One local gamepad. Keyboard actions stay with the existing scene; only
## continuous movement and aim feed the expedition physics step directly.
const UI = preload("res://game/ui/ui.gd")
const MIN_AXIS := .22
const ARROWS := {
	JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,
	JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN
}
const FIELD := {
	JOY_BUTTON_A:KEY_SPACE,JOY_BUTTON_B:KEY_R,JOY_BUTTON_X:KEY_E,JOY_BUTTON_Y:KEY_Q,
	JOY_BUTTON_BACK:KEY_TAB,JOY_BUTTON_RIGHT_SHOULDER:KEY_T,
	JOY_BUTTON_LEFT_STICK:KEY_C,JOY_BUTTON_RIGHT_STICK:KEY_V,
	JOY_BUTTON_DPAD_LEFT:KEY_1,JOY_BUTTON_DPAD_RIGHT:KEY_2,
	JOY_BUTTON_DPAD_DOWN:KEY_3,JOY_BUTTON_DPAD_UP:KEY_L
}
var move:=Vector2.ZERO
var aim:=Vector2.ZERO
var drill:=false
var shoot:=false
var jet:=false
var device:=-1
var active:=false
var pointer:=Vector2(720,405)
var pointing:=false
var _host
var _zone:=""
var _sending:=false
var _focused:=true
var _scroll:=0.0


func _ready()->void:
	_host=get_parent()
	process_mode=Node.PROCESS_MODE_ALWAYS
	z_index=95
	mouse_filter=MOUSE_FILTER_IGNORE
	Input.joy_connection_changed.connect(_connection)
	get_window().focus_entered.connect(_resume_input)


func _resume_input()->void:
	_focused=true


func _context()->String:
	if _host.changing or not _host.running:return "change"
	if is_instance_valid(_host.menu):return "pause"
	var scene=_host.screen
	match _host.phase:
		"dive":
			if scene.finished or scene.recovering:return "change"
			return "field" if scene.card.is_empty() else "card"
		"base":
			if is_instance_valid(scene.overlay):return "camp-"+scene.modal_id
		"dinner":
			if is_instance_valid(scene.guestbook):return "guestbook"
			return scene.stage
	return _host.phase


func clear()->void:
	move=Vector2.ZERO
	aim=Vector2.ZERO
	jet=false
	drill=false
	shoot=false
	_scroll=0
	_hide_pointer()


func _hide_pointer()->void:
	if pointing:
		pointing=false
		queue_redraw()


func _sync()->void:
	var context:=_context()
	if context!=_zone:
		clear()
		_zone=context


func _notification(what:int)->void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused=false
		clear()
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused=true


func _connection(id:int,connected:bool)->void:
	if connected or id!=device:return
	clear()
	active=false
	device=-1
	if _context() in ["field","service"]:_host.show_menu()


func _input(event:InputEvent)->void:
	if _sending:return
	if event is InputEventMouse or (event is InputEventKey and event.pressed):
		active=false
		if pointing:clear()
		return
	if not (event is InputEventJoypadMotion or event is InputEventJoypadButton):return
	if not _focused or _host.changing or (device>=0 and event.device!=device):
		get_viewport().set_input_as_handled()
		return
	_sync()
	if _zone!="change":
		if event is InputEventJoypadMotion:
			if absf(event.axis_value)>MIN_AXIS:
				device=event.device
				active=true
			if device>=0:_axis(event.axis,event.axis_value)
		elif event.pressed:
			active=true
			device=event.device
			_press(event.button_index)
		elif event.button_index==JOY_BUTTON_LEFT_SHOULDER:
			jet=false
	get_viewport().set_input_as_handled()


func _axis(axis:int,value:float)->void:
	if absf(value)<MIN_AXIS:value=0
	match axis:
		JOY_AXIS_LEFT_X:move.x=value
		JOY_AXIS_LEFT_Y:move.y=value
		JOY_AXIS_RIGHT_X:aim.x=value
		JOY_AXIS_RIGHT_Y:aim.y=value
		JOY_AXIS_TRIGGER_LEFT:drill=_zone=="field" and value>.45
		JOY_AXIS_TRIGGER_RIGHT:shoot=_zone=="field" and value>.45


func _key(button:int)->int:
	if button==JOY_BUTTON_START:return KEY_ESCAPE
	if _zone=="field":
		if button==JOY_BUTTON_X and jet:return KEY_Y
		if button==JOY_BUTTON_Y and jet:return KEY_Z
		if button==JOY_BUTTON_RIGHT_SHOULDER and jet:return KEY_N
		return FIELD.get(button,KEY_NONE)
	if _zone=="prep" and button==JOY_BUTTON_RIGHT_STICK:return KEY_B
	if _zone=="camp-protection" and button==JOY_BUTTON_LEFT_STICK:return KEY_F
	if _zone=="camp-protection" and button==JOY_BUTTON_Y:return KEY_6
	if _zone=="camp-life_support" and button==JOY_BUTTON_Y:return KEY_U
	if _zone=="camp-chapters" and button==JOY_BUTTON_RIGHT_STICK:return KEY_0
	if _zone=="camp-wilds" and button==JOY_BUTTON_LEFT_STICK:return KEY_7
	if _zone=="camp-reef" and button==JOY_BUTTON_LEFT_STICK:return KEY_8
	if _zone=="camp-reef" and button==JOY_BUTTON_BACK:return KEY_T
	if _zone=="camp-wilds" and button==JOY_BUTTON_RIGHT_STICK:return KEY_F
	if _zone in ["camp-chapters","camp-convoy"] and button==JOY_BUTTON_BACK:return KEY_T
	if _zone in ["camp-chapters","camp-convoy"] and button==JOY_BUTTON_LEFT_STICK:return KEY_9
	if _zone=="camp-district" and Game.s.world.has("journey") and button==JOY_BUTTON_X:return KEY_F
	if _zone=="camp-district" and Game.s.world.has("journey") and button==JOY_BUTTON_Y:return KEY_P
	if _zone=="camp-district" and button==JOY_BUTTON_A and _host.screen.overlay.chapter==0:return KEY_SPACE
	if _zone=="camp-journey" and button==JOY_BUTTON_Y:return KEY_R if _host.screen.overlay.page==4 else KEY_Z
	if _zone=="base" and Game.s.world.has("atlas"):
		match button:
			JOY_BUTTON_DPAD_UP:return KEY_Q
			JOY_BUTTON_DPAD_DOWN:return KEY_E
			JOY_BUTTON_LEFT_STICK:return KEY_M
			JOY_BUTTON_RIGHT_STICK:return KEY_T
	if _zone=="card" and button==JOY_BUTTON_BACK and _host.screen.card=="map":return KEY_ESCAPE
	if button in ARROWS:return ARROWS[button]
	match button:
		JOY_BUTTON_A:return KEY_SPACE if _zone=="service" else KEY_ENTER
		JOY_BUTTON_B:return KEY_ESCAPE
		JOY_BUTTON_BACK:return KEY_F1
		JOY_BUTTON_X:
			return {"base":KEY_B,"prep":KEY_R,"service":KEY_T,"space":KEY_L,
				"guestbook":KEY_R,"camp-guestbook":KEY_R,"title":KEY_SPACE}.get(_zone,KEY_X)
		JOY_BUTTON_Y:
			return {"base":KEY_C,"prep":KEY_J,"report":KEY_J,"service":KEY_X,
				"space":KEY_SPACE,"camp-workshop":KEY_F}.get(_zone,KEY_R)
		JOY_BUTTON_LEFT_SHOULDER:return KEY_U if _zone=="base" else KEY_Q
		JOY_BUTTON_RIGHT_SHOULDER:return KEY_TAB if _zone=="base" else KEY_E
	return KEY_NONE


func _press(button:int)->void:
	if button==JOY_BUTTON_START and not is_instance_valid(_host.menu):
		_host.show_menu("help" if _host.phase=="title" else "pause")
		return
	if _zone=="field" and button==JOY_BUTTON_LEFT_SHOULDER:
		jet=true
		return
	if pointing and button==JOY_BUTTON_A:
		_click(MOUSE_BUTTON_LEFT)
		return
	_hide_pointer()
	var key:=_key(button)
	if key==KEY_NONE:return
	for state in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=state
		e.keycode=key
		_send(e)


func _send(e:InputEvent)->void:
	# In-viewport events respect dialog stacking, UI scaling and existing
	# hover regions without moving the desktop pointer or faking OS keys.
	_sending=true
	get_viewport().push_input(e,true)
	_sending=false


func _click(which:MouseButton)->void:
	for state in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=which
		e.position=pointer
		e.global_position=pointer
		e.pressed=state
		_send(e)


func _process(dt:float)->void:
	if device<0 or not _focused:return
	_sync()
	if _zone in ["field","change"]:return
	if not move.is_zero_approx():
		var before:=pointer
		var strength:=clampf((move.length()-MIN_AXIS)/(1-MIN_AXIS),0,1)
		pointer+=move.normalized()*lerpf(55,1040,strength*strength)*minf(dt,.05)
		pointer=pointer.clamp(Vector2.ONE,UI.RECT.size-Vector2.ONE)
		var e:=InputEventMouseMotion.new()
		e.position=pointer
		e.global_position=pointer
		e.relative=pointer-before
		pointing=true
		_send(e)
		queue_redraw()
	_scroll=maxf(_scroll-dt,0)
	if absf(aim.y)>.55 and _scroll==0:
		_scroll=.14
		_click(MOUSE_BUTTON_WHEEL_UP if aim.y<0 else MOUSE_BUTTON_WHEEL_DOWN)


func _draw()->void:
	if not pointing:return
	var p:=pointer.round()
	var points:=PackedVector2Array([p,p+Vector2(7,25),p+Vector2(12,14),p+Vector2(24,11),p])
	draw_polyline(points,Color("101023"),6,true)
	draw_colored_polygon(points.slice(0,4),Color("fff2d4"))
	draw_line(p+Vector2(3,4),p+Vector2(12,12),Color("ff9442"),4)
