extends Control
## First-Time Story Mode Spotlight Mask Tutorial.
## Renders a 4-quad dark backdrop (Color(0.03, 0.05, 0.09, 0.72)) with a clean
## rectangular cutout around the highlighted UI/control area, pulsing golden frame,
## step card ("新手引导 X/N"), and explicit TutorialNextBtn / TutorialSkipBtn buttons.

signal completed(skipped: bool)

const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")

const BACKDROP := Color(0.08, 0.05, 0.02, 0.72)
const CARD_SIZE := Vector2(468, 214)

var steps: Array = []
var step_index := 0
var _target_root: Node = null
var _clock := 0.0
var _done := false
var _hole := Rect2(440, 260, 560, 260)
var _card_rect := Rect2(486, 488, 468, 214)

var _card_layer: Control
var _step_badge: Label
var _title_lbl: Label
var _body_lbl: Label
var _skip_btn: Button
var _next_btn: Button


func setup(step_list: Array, target_root: Node = null) -> void:
	steps = step_list.duplicate(true)
	_target_root = target_root
	step_index = 0
	_done = false


func _ready() -> void:
	name = "TutorialMask"
	size = UI.RECT.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = 60

	_card_layer = UI.layer(self, _card_rect, true)
	_card_layer.name = "TutorialCard"

	_step_badge = UI.label(_card_layer, "", Rect2(20, 14, 240, 28), 16, Ink.Aqua)
	_step_badge.name = "TutorialStepLabel"
	_title_lbl = UI.label(_card_layer, "", Rect2(20, 42, CARD_SIZE.x - 40, 34), 22, Ink.Gold)
	_title_lbl.name = "TutorialTitle"
	_body_lbl = UI.paragraph(_card_layer, "", Rect2(20, 78, CARD_SIZE.x - 40, 76), 16, Ink.White)
	_body_lbl.name = "TutorialBody"
	_body_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_body_lbl.add_theme_constant_override("line_spacing", 3)

	_skip_btn = UI.button(_card_layer, "跳过教学", Rect2(20, 156, 156, 44), skip, "quiet", 18)
	_skip_btn.name = "TutorialSkipBtn"
	UI.tip(_skip_btn, "跳过教学  Esc")

	_next_btn = UI.button(_card_layer, "下一步", Rect2(CARD_SIZE.x - 208, 156, 188, 44), advance, "primary", 19)
	_next_btn.name = "TutorialNextBtn"
	UI.tip(_next_btn, "Space / Enter")

	if steps.is_empty():
		call_deferred("skip")
		return
	_apply_step()


func _process(dt: float) -> void:
	_clock += dt
	if Game.settings.motion:
		queue_redraw()


func _find_node_rect(node_name: String) -> Rect2:
	if node_name.is_empty() or not is_instance_valid(_target_root):
		return Rect2()
	var found := _target_root.find_child(node_name, true, false)
	if found is Control and (found as Control).is_visible_in_tree():
		var c := found as Control
		var r := Rect2(c.global_position, c.size)
		if r.size.x > 4.0 and r.size.y > 4.0:
			return r.grow(8.0)
	return Rect2()


func _compute_card_rect(hole: Rect2) -> Rect2:
	var cw := CARD_SIZE.x
	var ch := CARD_SIZE.y
	var cx := clampf(hole.get_center().x - cw * 0.5, 24.0, 1416.0 - cw)
	var cy := 0.0
	if hole.position.y >= ch + 36.0:
		# Place above the highlighted element (great for bottom dock buttons!)
		cy = hole.position.y - ch - 22.0
	elif hole.end.y + ch + 36.0 <= 810.0:
		# Place below the highlighted element (great for top HUD or center apron!)
		cy = hole.end.y + 22.0
	else:
		# Fallback to left or right of hole
		cy = clampf(hole.get_center().y - ch * 0.5, 28.0, 782.0 - ch)
		if hole.end.x + cw + 30.0 <= 1416.0:
			cx = hole.end.x + 22.0
		else:
			cx = maxf(24.0, hole.position.x - cw - 22.0)
	cy = clampf(cy, 24.0, 786.0 - ch)
	return Rect2(cx, cy, cw, ch)


func _apply_step() -> void:
	if steps.is_empty():
		return
	var idx := clampi(step_index, 0, steps.size() - 1)
	var st: Dictionary = steps[idx]

	var resolved := _find_node_rect(str(st.get("target_node", "")))
	if resolved.size.x > 4.0:
		_hole = resolved
	else:
		_hole = st.get("target_rect", Rect2(440, 260, 560, 260))
	_hole = _hole.intersection(UI.RECT)

	_card_rect = _compute_card_rect(_hole)
	if is_instance_valid(_card_layer):
		_card_layer.position = _card_rect.position
		_card_layer.size = _card_rect.size
	if is_instance_valid(_step_badge):
		_step_badge.text = L10n.t("新手引导") + " %d/%d" % [idx + 1, steps.size()]
	if is_instance_valid(_title_lbl):
		_title_lbl.text = str(st.get("title", ""))
	if is_instance_valid(_body_lbl):
		_body_lbl.text = str(st.get("body", ""))
	if is_instance_valid(_next_btn):
		_next_btn.text = "开始冒险" if idx >= steps.size() - 1 else "下一步"
	queue_redraw()


func advance() -> void:
	if _done:
		return
	if step_index + 1 < steps.size():
		step_index += 1
		Sound.fx("select")
		_apply_step()
	else:
		_finish(false)


func skip() -> void:
	if _done:
		return
	Sound.fx("back")
	_finish(true)


func handle_back() -> bool:
	skip()
	return true


func _finish(was_skipped: bool) -> void:
	if _done:
		return
	_done = true
	completed.emit(was_skipped)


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


func _draw() -> void:
	var w := UI.RECT.size.x
	var h := UI.RECT.size.y
	var x0 := clampf(_hole.position.x, 0.0, w)
	var y0 := clampf(_hole.position.y, 0.0, h)
	var x1 := clampf(_hole.end.x, x0, w)
	var y1 := clampf(_hole.end.y, y0, h)

	# 4-quad rectangular cutout mask around highlighted region
	if y0 > 0.0:
		draw_rect(Rect2(0.0, 0.0, w, y0), BACKDROP)
	if y1 < h:
		draw_rect(Rect2(0.0, y1, w, h - y1), BACKDROP)
	if x0 > 0.0 and y1 > y0:
		draw_rect(Rect2(0.0, y0, x0, y1 - y0), BACKDROP)
	if x1 < w and y1 > y0:
		draw_rect(Rect2(x1, y0, w - x1, y1 - y0), BACKDROP)

	# Pulsing golden spotlight frame around cutout
	var pulse := 0.5 + 0.5 * sin(_clock * 4.4) if Game.settings.motion else 0.7
	var glow_rect := Rect2(x0, y0, x1 - x0, y1 - y0)
	if glow_rect.size.x > 4.0 and glow_rect.size.y > 4.0:
		draw_rect(glow_rect.grow(5.0), Color("ffd470", 0.16 + 0.14 * pulse), false, 6.0)
		draw_rect(glow_rect, Color("ffdc7d", 0.80 + 0.20 * pulse), false, 3.0)
		# Brass corner accents
		var arm := minf(18.0, minf(glow_rect.size.x, glow_rect.size.y) * 0.25)
		var cc := Color("fff2b8")
		for corner in [
			[Vector2(x0, y0), Vector2(1, 0), Vector2(0, 1)],
			[Vector2(x1, y0), Vector2(-1, 0), Vector2(0, 1)],
			[Vector2(x0, y1), Vector2(1, 0), Vector2(0, -1)],
			[Vector2(x1, y1), Vector2(-1, 0), Vector2(0, -1)],
		]:
			var p: Vector2 = corner[0]
			draw_line(p, p + corner[1] * arm, cc, 3.0)
			draw_line(p, p + corner[2] * arm, cc, 3.0)

	# Step card console frame
	Ink.console_frame(self, _card_rect, 0.96, Ink.Gold, Ink.Brass)
	# Subtle connector line from card to highlighted cutout
	var from_pt := _card_rect.get_center()
	var to_pt := glow_rect.get_center()
	if _card_rect.end.y <= y0:
		from_pt = Vector2(clampf(to_pt.x, _card_rect.position.x + 28.0, _card_rect.end.x - 28.0), _card_rect.end.y)
		to_pt = Vector2(from_pt.x, y0)
	elif _card_rect.position.y >= y1:
		from_pt = Vector2(clampf(to_pt.x, _card_rect.position.x + 28.0, _card_rect.end.x - 28.0), _card_rect.position.y)
		to_pt = Vector2(from_pt.x, y1)
	if from_pt.distance_to(to_pt) >= 6.0 and from_pt.distance_to(to_pt) <= 140.0:
		draw_line(from_pt, to_pt, Color("ffd470cc"), 2.2, true)
		draw_circle(to_pt, 4.5, Color("fff0b8"))
