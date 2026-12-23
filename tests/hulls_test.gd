extends Node
## godot --headless --audio-driver Dummy --path . res://tests/hulls_test.tscn
## Exercise the real ordering buttons for every legal hull and seating upgrade.
const Hulls = preload("res://game/art/hulls.gd")
const Interior = preload("res://game/food/interior.gd")
const Dinner = preload("res://game/food/dinner.gd")
const NAMES := ["胡椒号", "潮汐鲸号", "铸炉号", "蜜巢号", "极昼号"]
var initial: Dictionary
var checks := 0
var failures := 0
var label := ""


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		push_error("Fleet %s / %s" % [label, message])
		failures += 1


func _press(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	get_viewport().push_input(motion, true)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		get_viewport().push_input(click, true)


func _mount() -> Dinner:
	var screen := Dinner.new()
	screen.theme = Dinner.UI.make_theme()
	add_child(screen)
	screen.set_process(false)
	return screen


func _drop(screen: Dinner) -> void:
	remove_child(screen)
	screen.queue_free()


func _run_night(style: int, rank: int) -> void:
	label = "%s / %d" % [NAMES[style], rank]
	Game.s = initial.duplicate(true)
	Game.s.phase = "dinner"
	Game.s.day = 1
	Game.s.clues = 0
	Game.s.credits = 0
	Game.s.hull = style
	Game.s.ship_name = NAMES[style]
	Game.s.protected_sky = true
	Game.s.dinner = {}
	Game.s.stock = {}
	Game.s.shop = {"seats": rank, "hangar": rank, "cook": 0, "guard": 0, "stove": 0}
	var expected: int = [3, 3, 2, 3, 4][style] + rank
	var screen := _mount()
	var room := screen.room
	var decor := room.decor
	_check(Hulls.selected() == style and decor.hull == style, "Correct hull selected")
	_check(decor.amount == expected and screen.shift.d.slots.size() == expected, "Capacity")
	_check(decor.area == Hulls.cabin(style), "Counter and hull share coordinates")
	_check(decor.pivot + decor.area.position == Hulls.ANCHOR, "Ship anchor")
	_check(is_equal_approx(room._step_height(-decor.ramp_width, false), decor.pivot.y), "Stairs reach ground")
	_check(is_equal_approx(room._step_height(decor.pad.x, true), decor.area.size.y), "Visitor walkway")
	if style == 4:
		_check(screen.shift.level("hangar") >= 1, "Polar Dawn passenger service")
	if screen.stage == "prep" and screen.open and is_instance_valid(screen.open.button):
		_press(screen.open.button.get_global_rect().get_center())
	_check(screen.stage == "service" and screen.cards.size() == expected, "Open by mouse")
	if screen.stage != "service" or screen.cards.size() != expected:
		_drop(screen)
		return
	# Wait until every diner has sat down, without using private arrival APIs.
	var all_waiting := false
	for step in 330:
		screen._process(.05)
		all_waiting = true
		for order in screen.shift.d.slots:
			if order.get("state") != "wait":
				all_waiting = false
		if all_waiting:
			break
	_check(all_waiting, "Every counter position can be filled")
	if not all_waiting:
		_drop(screen)
		return
	screen._refresh()
	var snapshot: Dictionary = screen.shift.d.duplicate(true)
	var previous := Rect2()
	var last_card := Rect2()
	for i in expected:
		var point := room.seat(i)
		var hit := room.hit_area(i)
		var face := room.position + Vector2(decor.seat(i), decor.floor_y - 15) * room.scale
		var order := room.position + Vector2(decor.seat(i), decor.order_y) * room.scale
		var ticket := screen.cards[i].button.get_global_rect()
		_check(hit.has_point(point) and hit.has_point(face) and hit.has_point(order), "Seat %d targets" % i)
		_check(hit == screen.seat_buttons[i].get_global_rect(), "Rendered hit area %d" % i)
		_check(not hit.intersects(previous), "Nonoverlapping guests")
		_check(ticket.position.x > 0 and ticket.end.x <= 1135 and not ticket.intersects(last_card), "Separate tickets")
		previous = hit
		last_card = ticket
		# Restore the pending order list after each input to verify all three
		# available mouse routes for every seat, without adding game time.
		for spot in [face, order, ticket.get_center()]:
			_press(spot)
			_check(screen.shift.active("chef") == i, "Mouse routes to seat %d at %s" % [i, spot])
			Game.s.dinner = snapshot.duplicate(true)
			screen.shift.d = Game.s.dinner
			screen._refresh()
	_press(screen.tea.button.get_global_rect().get_center())
	_press(screen.cards.back().button.get_global_rect().get_center())
	_check(screen.shift.active("chef") == expected - 1, "Last seat cooks")
	_drop(screen)
	Game.s.dinner = JSON.parse_string(JSON.stringify(Game.s.dinner))
	screen = _mount()
	_check(screen.room.decor.hull == style and screen.cards.size() == expected, "Resume layout")
	_check(screen.shift.active("chef") == expected - 1, "Resume pending meal")
	for step in 480:
		if screen.stage == "report":
			break
		screen.shift.choose()
		screen._process(.2)
	var r: Dictionary = screen.shift.d.report
	_check(screen.stage == "report", "Close on every hull")
	_check(r.served + r.lost == r.total and r.served > 0, "All reservations resolved")
	_check(r.earned == Game.s.credits, "Sales recorded once")
	if screen.stage == "report":
		screen._finish()
	_check(Game.s.day == 2 and Game.s.phase == "base" and Game.s.hull == style, "Resume the same ship next day")
	_drop(screen)


func _ready() -> void:
	Game.test_mode = true
	Game.settings.motion = true
	initial = Game.s.duplicate(true)
	Game.s.erase("hull")
	_check(Hulls.selected() == 0, "Legacy saves select the original hull")
	for style in 5:
		label = NAMES[style]
		_check(Hulls.GALLERY[style].get_size() == Vector2(2304,512), "Eight approved poses")
		_check(Hulls._texture(style).get_size() == Vector2(3456,1536), "Two gameplay aprons")
		for rank in 3:
			_run_night(style, rank)
			await get_tree().process_frame
	print("Fleet • %d checks • %d errors" % [checks, failures])
	await Sound.shutdown()
	get_tree().quit(1 if failures else 0)
