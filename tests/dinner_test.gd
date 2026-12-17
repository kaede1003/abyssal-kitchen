extends Node
## godot --headless --path . res://tests/dinner_test.tscn
const Shift = preload("res://game/food/shift.gd")
const Dinner = preload("res://game/food/dinner.gd")
var failures := 0
var checks := 0
var start: Dictionary


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		push_error("Dinner: " + description)
		failures += 1


func _fresh() -> void:
	Game.s = start.duplicate(true)
	Game.s.phase = "dinner"
	Game.s.dinner = {}
	Game.s.rep = 40
	Game.s.credits = 0
	Game.s.stock = {}
	Game.s.quest = {}
	Game.s.market = false
	Game.s.day = 1
	Game.s.clues = 0
	Game.s.shop = {"seats": 0, "guard": 0, "hangar": 0, "cook": 0, "stove": 0}


func _finish(shift: RefCounted) -> void:
	for tick in range(600):
		if shift.d.stage == "report":
			return
		shift.choose()
		shift.advance(0.28)
	_check(false, "Service did not close")


func _empty_pantry() -> void:
	_fresh()
	var shift := Shift.new()
	_check(shift.d.special == "bread", "Fallback special")
	_check(not shift.select("grill"), "Unavailable grill")
	_check(not shift.select("feast"), "Locked feast")
	shift.advance(60)
	_check(shift.d.index == 0 and shift.d.clock == 0, "Preparation has no timer")
	shift.begin()
	_check(not shift.tea(), "Tea is not consumed in an empty room")
	shift.advance(1.2)
	var before := float(shift.d.slots[0].wait)
	_check(shift.tea() and not shift.tea(), "Tea can only be served once")
	_check(is_equal_approx(shift.d.slots[0].wait - before, Shift.TEA_SECONDS), "Tea restores patience")
	_finish(shift)
	var r: Dictionary = shift.d.report
	_check(r.served == 6 and r.dishes.get("bread") == 6, "No supplies required for six orders")
	_check(r.earned == Game.s.credits and r.base + r.tips == r.earned, "Income balance")
	_check(r.yeast == 2 and Game.count("yeast") == 2 and r.clue == 1, "Enough rewards to recover")
	_check(r.quest and not Game.s.quest.is_empty(), "Commission can be accepted")
	_check(not Game.s.market and r.aliens == 0, "Local visitors only")


func _memory_and_supply() -> void:
	_fresh()
	Game.s.stock = {"cap": 1, "meat": 2}
	var shift := Shift.new()
	_check(shift.select("soup"), "Manual special")
	shift.d.reserve = true
	shift.begin()
	shift.advance(4.2)
	_check(shift.d.slots[1].dish == "bread", "Only one dish promised for a single mushroom")
	_check(Game.count("cap") == 1, "Ingredients remain uncharged until cooking")
	_check(shift.choose(0) and shift.choose(1), "Queue second customer while first cooks")
	_check(Game.count("cap") == 0, "One charge on cook")
	shift.advance(2.3)
	_check(shift.d.slots[0].state == "fly", "Snapshot taken while dish airborne")
	var snapshot := JSON.stringify(Game.s.dinner)
	_finish(shift)
	var expected: Dictionary = shift.d.report.duplicate(true)
	_check(expected.dishes.get("soup") == 1 and expected.dishes.get("bread") == 5, "Reserve other ingredients")
	_check(Game.count("meat") == 2, "Reserved meat intact")
	_fresh()
	Game.s.stock = {"cap": 0, "meat": 2}
	Game.s.dinner = JSON.parse_string(snapshot)
	var loaded := Shift.new()
	_finish(loaded)
	_check(loaded.d.report.earned == expected.earned and Game.s.credits == expected.earned, "No duplicate or missed payments on reload")
	_check(loaded.d.report.yeast == expected.yeast and loaded.d.report.clue == expected.clue, "Rewards survive JSON number conversion")
	var late := Shift.new()
	late.begin()
	late.advance(30.0)
	_check(Game.s.credits == expected.earned, "Summary is idempotent")


func _upgrades_and_impatience() -> void:
	_fresh()
	Game.s.day = 2
	Game.s.stock = {"cap": 10}
	var shift := Shift.new()
	shift.begin()
	shift.advance(220)
	_check(shift.d.stage == "report" and shift.d.report.lost == 6, "A failed night still closes")
	_check(shift.d.report.rep_delta <= -8, "Impatient visitors disturb service")
	_check(Game.count("cap") == 10, "No ingredients spent if everyone leaves")
	_check(Game.s.clues == 0 and Game.s.credits == 0, "No income for missed orders")
	_check(Game.s.market and shift.d.report.market, "Merchant visits on even days")
	_fresh()
	Game.s.shop.guard = 1
	shift = Shift.new()
	shift.begin()
	shift.advance(220)
	_check(Game.s.achievements.has("security") and shift.d.stage == "report", "Guard intervenes without an infinite loop")
	_fresh()
	Game.s.shop.cook = 2
	shift = Shift.new()
	shift.begin()
	shift.advance(220)
	_check(shift.d.report.served >= 3, "A hired cook takes orders autonomously")
	_fresh()
	Game.s.clues = 2
	shift = Shift.new()
	shift.begin()
	_finish(shift)
	_check(Game.s.clues == 2, "Last clue cannot come from a local")
	_fresh()
	Game.s.clues = 2
	Game.s.shop.hangar = 1
	shift = Shift.new()
	shift.begin()
	_finish(shift)
	_check(Game.s.clues == 3 and shift.d.report.aliens >= 1, "Hangar brings the star key")


func _sweep() -> void:
	for index in range(60):
		_fresh()
		Game.s.seed_id = 147 + index * 2027
		Game.s.day = index + 1
		Game.s.shop.hangar = index % 3
		Game.s.shop.stove = floori(index / 3.0) % 3
		Game.s.shop.seats = floori(index / 9.0) % 3
		Game.s.shop.cook = floori(index / 13.0) % 3
		Game.s.shop.guard = floori(index / 5.0) % 3
		Game.s.stock = {"cap": index % 7, "meat": index % 5, "spice": index % 4, "eel": index % 6}
		var shift := Shift.new()
		shift.begin()
		_finish(shift)
		var report: Dictionary = shift.d.report
		_check(report.served == report.total and report.total == 6 + Game.s.shop.hangar + 2 * Game.s.shop.seats, "Balanced table count, seed %d" % index)
		_check(report.yeast == floori(report.served / 3.0), "Yeast count")
		_check(report.earned == Game.s.credits, "Ledger integrity")
		for count in Game.s.stock.values():
			_check(count >= 0, "No negative stock")


func _tap(keycode: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = down
		get_viewport().push_input(event, true)


func _click(x: int, y: int) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(x, y)
	get_viewport().push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(x, y)
		event.pressed = down
		get_viewport().push_input(event, true)


func _pick(control: Control) -> void:
	var p := control.get_global_rect().get_center().round()
	_click(int(p.x), int(p.y))


func _clean_labels(control: Control) -> bool:
	if not control.visible:
		return true
	if control is Label and not control.text.is_empty():
		var font: Font = control.get_theme_font("font")
		var width := font.get_string_size(control.text, HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size("font_size")).x
		if width > control.size.x + 1:
			push_error("Dinner label overflows: " + control.text)
			return false
	if control is Label or control is Button:
		for shortcut in ["空格", "点击", "Enter", "Esc", "F1", "按下", "按住", "数字键", "键盘", "操作说明", "鼠标"]:
			if shortcut in control.text:
				return false
	for node in control.get_children():
		if node is Control and not _clean_labels(node):
			return false
	return true


func _mount() -> Control:
	var screen := Dinner.new()
	screen.theme = Dinner.UI.make_theme()
	add_child(screen)
	screen.set_process(false)
	return screen


func _play_from_ui() -> void:
	_fresh()
	Game.s.stock = {"cap": 3, "meat": 5}
	var screen := _mount()
	_check(_clean_labels(screen) and "Enter" in screen.open.button.tooltip_text, "Preparation shortcuts stay on hover")
	_tap(KEY_1)
	_tap(KEY_R)
	_check(screen.shift.d.special == "soup" and screen.shift.d.reserve, "Select recipe and keep other ingredients")
	_pick(screen.menu[1].button)
	_check(screen.shift.d.special == "grill", "Select special by mouse")
	_pick(screen.menu[0].button)
	_pick(screen.open.button)
	_check(screen.stage == "service", "Open using button")
	if screen.stage != "service":
		return
	_check(_clean_labels(screen) and "空格" in screen.serve.button.tooltip_text, "Service shortcuts stay on hover")
	var pages := []
	var record := func(page: String) -> void: pages.append(page)
	Game.menu_requested.connect(record)
	_pick(screen.help_key.button)
	_pick(screen.pause_key.button)
	Game.menu_requested.disconnect(record)
	_check(pages == ["help", "pause"], "Mouse-only access to help and pause")
	for frame in range(6):
		screen._process(0.2)
	_click(roundi(screen.room.seat(0).x), roundi(screen.room.seat(0).y - 45))
	_check(screen.shift.active("chef") == 0, "Select by clicking character")
	for frame in range(10):
		screen._process(0.2)
	_tap(KEY_T)
	_tap(KEY_2)
	_check(screen.shift.d.tea == 0 and screen.shift.d.ticket == 1, "Tea and specific target")
	remove_child(screen)
	screen.queue_free()
	Game.s = Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s)))
	screen = _mount()
	_check(screen.stage == "service" and screen.shift.active("chef") == 0 and screen.shift.d.ticket == 1, "Resume at the stove")
	_tap(KEY_X)
	_check(screen.shift.d.speed == 2, "Speed control")
	for frame in range(300):
		_tap(KEY_SPACE)
		screen._process(0.2)
		if screen.stage == "report":
			break
	_check(screen.stage == "report" and screen.shift.d.report.served == 6, "Space serves the whole restaurant")
	_check(Game.count("meat") == 5 and Game.count("cap") == 0, "No lost ingredients")
	_check(_clean_labels(screen), "No shortcut labels on the receipt")
	screen._process(0.25)
	_tap(KEY_SPACE)
	_check(Game.s.phase == "dinner", "Held cooking key cannot dismiss the report")
	_tap(KEY_ENTER)
	_check(Game.s.phase == "base" and Game.s.day == 2 and Game.s.dinner.is_empty(), "Report starts a new morning")
	remove_child(screen)
	screen.queue_free()


func _docking() -> void:
	var motion: bool = Game.settings.motion
	for enabled in [true, false]:
		_fresh()
		Game.settings.motion = enabled
		Game.s.shop.hangar = 2
		var screen := _mount()
		_tap(KEY_ENTER)
		_check(screen.shift.d.index == (0 if enabled else 1), "Guests wait until the shuttle touches down")
		for tick in range(16):
			screen._process(0.2)
		_check(screen.shift.d.slots[0].get("state") == "wait", "First space guest can be served")
		_pick(screen.cards[0].button)
		_check(screen.shift.active("chef") == 0, "Order card click")
		remove_child(screen)
		screen.queue_free()
	Game.settings.motion = motion


func _security() -> void:
	for level in range(3):
		_fresh()
		Game.s.shop.guard = level
		var shift := Shift.new()
		shift.begin()
		shift.advance(5.6)
		var impatient: Dictionary = shift.d.slots[2]
		_check(Shift.wants_hot(impatient) and impatient.state == "wait", "Hot bread is time-sensitive")
		_check(is_equal_approx(Shift.time_left(impatient), impatient.wait - 3.0), "Visible deadline includes cooling")
		shift.advance(Shift.time_left(impatient) + 0.01)
		if level == 0:
			_check(impatient.state == "mad" and impatient.wait > 2.9, "Cold bread causes a complaint before ordinary timeout")
			_check(Game.s.stats.get("riots") == 1 and shift.d.report.riots == 1, "Riot accounted once")
		else:
			_check(impatient.saved and impatient.state == "wait", "Guard intercepts the complaint")
			_check(absf(impatient.wait - 5 * level) < 0.06, "Guard adds five or ten seconds")
			_check(shift.d.report.interventions == 1 and Game.s.stats.get("interventions") == 1, "One intervention")
			_check(Game.s.achievements.has("security") and Game.s.rep == 40, "No reputation loss after rescue")
		shift.advance(180)
		_check(shift.d.stage == "report" and Game.s.stats.get("lost_guests") == 6, "No infinite intervention")
		_check(Game.s.rep == 40 - 6 - 2 * shift.d.report.riots, "Exact reputation penalties")
		if level > 0:
			_check(shift.d.report.riots == 0, "A calmed diner leaves peacefully")


func _night() -> Dictionary:
	_check(Game.start_dinner(), "Dinner starts from a playable morning")
	var shift := Shift.new()
	shift.begin()
	_finish(shift)
	var report: Dictionary = shift.d.report
	Game.finish_dinner(report)
	_check(Game.s.phase == "base" and Game.s.dinner.is_empty(), "Shift closes")
	return report


func _story_to_endless() -> void:
	# Campaign progression is exercised through real dinners. Only the daytime
	# mining rewards and the boss victory are supplied by this fixture.
	Game.new_scenario("story", 202609)
	Game.go("base")
	var first := _night()
	var second := _night()
	_check(first.clue == 1 and second.clue == 2 and Game.s.clues == 2, "Local clues in order")
	_check(Game.s.market and Game.s.market_left == 2, "Trading opens next morning")
	Game.give("stone", 5)
	Game.give("ore", 7)
	Game.give("crystal", 3)
	Game.give("relic")
	_check(Game.upgrade("hangar"), "First two shifts pay for the hangar")
	var key := _night()
	_check(key.aliens >= 1 and key.clue == 3 and Game.s.clues == 3, "First successful space dinner opens the gate")
	var extra := _night()
	_check(extra.clue == 0 and Game.s.clues == 3 and extra.yeast >= 2, "Dinner stays playable after collecting the key")
	_check(Game.s.stats.aliens == key.aliens + extra.aliens, "Alien count")
	_check(Game.s.stats.earned == first.earned + second.earned + key.earned + extra.earned, "Earnings survive purchases and day changes")
	Game.s.boss_dead = true
	Game.give("core")
	_check(Game.repair() and Game.repair() and Game.repair(), "Diner materials support the final repair")
	_check(Game.make_fuel() and Game.make_fuel() and Game.launch(), "Dinner supplies sufficient fuel")
	Game.finish_takeoff()
	_check(Game.s.phase == "credits", "Story departure reaches the credits")
	Game.finish_credits()
	_check(Game.s.mode == "endless" and Game.s.phase == "space", "Credits connect to free flight")
	# Visit three neighboring planets and reopen restaurants on two of them.
	for index in [2, 3, 4, 3, 2]:
		var known: bool = Game.s.routes[index].seen
		_check(Game.fly_to(index) and Game.advance_flight(6.0) and Game.land(index), "Reach the neighboring orbit")
		_check(Game.s.phase == "landing" and Game.s.shop.hangar == 0, "Only the local restaurant is sold")
		var old_clues := 1 if known else 0
		_check(Game.s.clues == old_clues and Game.s.day == (3 if known else 1), "Visitors remember the last shift on their planet")
		Game.go("base")
		if Game.s.visited == 6:
			break
		var report := _night()
		# Weather now closes exposed seats. The three interior diners still
		# supply yeast and a clue even when the landing has no protection.
		var expected:=6 if Game.s.protected_sky else 3
		_check(report.served == expected and report.total==expected and report.aliens == 0 and report.clue == old_clues + 1, "Locals can be served at a new restaurant")
		_check(Game.make_fuel() and Game.make_fuel() and Game.launch(), "Nightly yeast funds continued free flight")
		Game.finish_takeoff()
		_check(Game.s.phase == "space", "No repeated credits in endless mode")
	_check(Game.s.visited == 6 and Game.s.stats.nights == 8, "Night statistics survive repeated planet sales")


func _ready() -> void:
	Game.test_mode = true
	Game.settings.hints = true
	var previous: Dictionary = Game.s
	Game.new_scenario("story", 87391)
	start = Game.s.duplicate(true)
	_empty_pantry()
	_memory_and_supply()
	_upgrades_and_impatience()
	_security()
	_sweep()
	_play_from_ui()
	_docking()
	_story_to_endless()
	Game.s = previous
	print("Dinner • %d checks • %d errors" % [checks, failures])
	await Sound.shutdown()
	get_tree().quit(1 if failures > 0 else 0)
