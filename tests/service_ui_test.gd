extends Node
## godot --headless --audio-driver Dummy --path . res://tests/service_ui_test.tscn
## Check the visible offer, receipts and one-payment rule through a full reload.
const Dinner = preload("res://game/food/dinner.gd")
const UI = preload("res://game/ui/ui.gd")
const Records = preload("res://game/field/records.gd")
var initial: Dictionary
var checks := 0
var failures := 0


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		push_error("Service HUD / " + detail)
		failures += 1


func _new(hull: int, level: int, stock: Dictionary) -> void:
	Game.s = initial.duplicate(true)
	Game.s.phase = "dinner"
	Game.s.hull = hull
	Game.s.day = 6
	Game.s.dinner = {}
	Game.s.shop = {"seats":level, "hangar":level, "cook":0, "guard":0, "stove":level}
	Game.s.quest = {}
	Game.s.clues = 1
	Game.s.rep = 92
	Game.s.credits = 999998
	Game.s.protected_sky = true
	Game.s.stock = {}
	Game.s.field_stock = stock.duplicate(true)
	Game.s.backup_meal = false


func _mount() -> Dinner:
	var screen := Dinner.new()
	screen.theme = UI.make_theme()
	add_child(screen)
	screen.set_process(false)
	return screen


func _drop(screen: Dinner) -> void:
	remove_child(screen)
	screen.queue_free()


func _restore(screen: Dinner) -> Dinner:
	_drop(screen)
	Game.s = Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s)))
	return _mount()


func _fits(c: Control) -> bool:
	if not c.visible:
		return true
	if c is Label and not c.text.is_empty():
		var w := UI.FONT.get_string_size(c.text,HORIZONTAL_ALIGNMENT_LEFT,-1,c.get_theme_font_size("font_size")).x
		if w > c.size.x + 1 or not UI.RECT.encloses(c.get_global_rect()):
			push_error("Service HUD overflow: " + c.text)
			return false
		for key in ["空格", "点击", "按下", "Enter", "F1", "Esc", "快捷键"]:
			if key in c.text:
				return false
	for child in c.get_children():
		if child is Control and not _fits(child):
			return false
	return true


func _layout(screen: Dinner) -> void:
	_check(_fits(screen), "Labels fit in " + screen.stage)
	var left := screen.title_back.get_global_rect()
	var right := screen.cash_back.get_global_rect()
	_check(not left.intersects(right), "Top groups clear the ship and each other")
	_check(left.encloses(screen.count.get_global_rect()), "Reservation count on the left")
	_check(right.encloses(screen.credits.get_global_rect()), "Balance on the right")
	_check(right.encloses(screen.prestige.get_global_rect()), "Reputation on the right")
	if screen.offer:
		_check(left.encloses(screen.offer.get_global_rect()), "Offer within the title plate")
	if screen.earned and screen.earned.visible:
		var income := screen.earned.get_global_rect()
		_check(right.encloses(income), "Earnings shown after payment")
		_check(income.position.x > screen.credits.get_global_rect().end.x, "Earnings separate from balance")
		_check(income.end.x < screen.help_key.get_global_rect().position.x, "Earnings do not overlap journal")


func _complete(screen: Dinner, accept := true) -> void:
	for tick in 780:
		if screen.stage == "report":
			break
		if accept:
			screen._choose()
		screen._process(.2)
	_check(screen.stage == "report", "Receipt reached")


func _with_offer() -> void:
	_new(0,2,{"P001":1,"P015":1,"P031":3,"D031":2})
	var opening := int(Game.s.credits)
	var chosen := Game.field_offer()
	var screen := _mount()
	_layout(screen)
	_check(chosen.id == "P031" and screen.offer and "琥珀布丁" in screen.offer.text and "×3" in screen.offer.text, "Most valuable prepared snack and its count")
	_check(screen.menu.size() == 6 and screen.shift.d.special == "bread", "Snacks do not add a seventh action")
	_check("Enter" in screen.open.button.tooltip_text, "Opening instructions on hover")
	screen._begin()
	_layout(screen)
	_check(not screen.earned.visible, "No zero-income caption")
	_check("空格" in screen.serve.button.tooltip_text and "T" in screen.tea.button.tooltip_text and "X" in screen.speed.button.tooltip_text,"Service instructions on hover")
	for tick in 300:
		if screen.shift.d.report.served == 1:
			break
		screen._choose()
		screen._process(.12)
	_layout(screen)
	var first := int(screen.shift.d.report.earned)
	_check(first > 0 and Game.count("P031") == 2, "Charge one garnish at service")
	_check(screen.earned.text == "+%d" % first and screen.credits.text == str(opening + first), "Earnings match balance")
	screen = _restore(screen)
	_check(screen.stage == "service" and Game.count("P031") == 2, "In-progress order restored")
	_layout(screen)
	screen._speed()
	_complete(screen)
	_layout(screen)
	var r: Dictionary = screen.shift.d.report
	var extra := 3 * int(Records.row("P031").sell) + int(Records.row("P001").sell)
	_check(r.served == r.total and r.bonus_dishes == 4 and r.bonus_sales == extra, "Exact snack revenue")
	_check(r.base == r.served * screen.shift.price("bread",true) + extra, "Base includes garnish once")
	_check(r.earned == r.base + r.tips and Game.s.credits == opening + r.earned, "No duplicate payment after resume")
	_check(Game.count("P015") == 1 and Game.count("D031") == 2, "No equipment or ingredients sold")
	_check(Game.count("P031") == 0 and Game.count("P001") == 0, "Supply exhausted in price order")
	_check(screen.bonus_line and "+%d" % extra in screen.bonus_line.text, "Receipt discloses extras")
	_check(screen.bonus_line and "琥珀布丁" in screen.bonus_line.tooltip_text and "奶油灯菇汤" in screen.bonus_line.tooltip_text, "Itemized receipt on hover")
	screen = _restore(screen)
	_layout(screen)
	_check(screen.stage == "report" and screen.bonus_line and Game.s.credits == opening + r.earned, "Restoring receipt is idempotent")
	_check(r.clue == 2, "Exercise guardian clues on a receipt with snacks")
	for boss in Records.db().bosses:
		Game.s.warden = boss.id
		screen._build()
		_check(_fits(screen), "Receipt fits with the complete hint for " + boss.id)
	_drop(screen)


func _other_shifts() -> void:
	for i in 5:
		_new([2,0,1,3,4][i],[0,0,1,2,2][i],{"P015":1})
		Game.s.day = 1
		var screen := _mount()
		_check(screen.offer == null, "No snack label for equipment")
		_layout(screen)
		screen._begin()
		_check(screen.cards.size() == i+2, "Two to six seats")
		for tick in 120:
			screen._process(.1)
		_layout(screen)
		for card in screen.cards:
			_check(card.get_global_rect().end.x < screen.tea.get_global_rect().position.x, "Room for tea and speed")
			_check(card.fill >= 0 and card.fill <= card.size.x - 48, "Patience bar stays on the check")
		_complete(screen)
		_layout(screen)
		_check(screen.bonus_line == null, "No empty receipt row")
		_drop(screen)
	_new(0,0,{"P031":3})
	var empty := _mount()
	empty._begin()
	_complete(empty,false)
	_layout(empty)
	_check(empty.bonus_line == null and Game.count("P031") == 3, "Unsold garnish returned intact")
	_drop(empty)


func _special_cases() -> void:
	_new(0,0,{"P028":12345})
	Game.s.day = 9999
	Game.s.credits = 99999999
	var screen := _mount()
	_layout(screen)
	_check(screen.offer and "海市蜃楼慕斯" in screen.offer.text and "×12345" in screen.offer.text, "Long names and stock remain legible")
	_drop(screen)
	_new(1,0,{"P018":1})
	Game.settings.hints = false
	screen = _mount()
	_check(screen.offer and screen.offer.get_parent().tooltip_text.is_empty(), "Offer respects disabled hints")
	_check(screen.open.button.tooltip_text.is_empty(), "Opening respects disabled hints")
	screen._begin()
	for frame in 30:
		screen._process(.1)
	_check(screen.cards[0].button.tooltip_text.is_empty() and screen.serve.button.tooltip_text.is_empty(), "No ticket instructions with hints off")
	var served := int(screen.shift.d.report.served)
	Game.settings.hints = true
	screen._process(.1)
	_check(screen.serve.button.tooltip_text.contains("空格") and screen.shift.d.report.served == served, "Changing hints preserves active service")
	_complete(screen)
	var expected := roundi(int(Records.row("P018").sell)*1.12)
	_check(screen.shift.d.report.bonus_sales == expected and screen.bonus_line and "+%d" % expected in screen.bonus_line.text, "Whale hull seafood bonus matches receipt")
	# A pre-garnish save still opens its receipt without a misleading zero line.
	for key in ["bonus_dishes","bonus_sales","garnishes"]:
		screen.shift.d.report.erase(key)
	screen = _restore(screen)
	_check(screen.stage == "report" and screen.bonus_line == null, "Legacy receipt")
	_drop(screen)


func _key(keycode: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = down
		get_viewport().push_input(event,true)


func _bread_policy() -> void:
	_new(0,0,{"P031":3,"P001":2})
	var screen := _mount()
	_check(screen.offer_state.text == "供应" and screen.reserve.caption.text == "搭配小吃", "Empty pantry defaults to pairing")
	_key(KEY_RIGHT)
	_check(screen.offer_state.text == "供应", "Cycling with no alternative preserves the automatic menu")
	_key(KEY_6)
	_check(screen.offer_state.text == "保留" and screen.reserve.caption.text == "只卖烤饼", "An explicit bread selection protects snacks")
	_check("保留" in screen.offer.get_parent().tooltip_text and "R" in screen.reserve.button.tooltip_text, "Bread policy explained on hover")
	_key(KEY_R)
	_check(screen.offer_state.text == "供应", "Pairing can be restored even with an empty pantry")
	screen.menu.back().button.pressed.emit()
	_check(screen.shift.keep_snacks_on_bread(), "Clicking the bread platter deliberately reserves")
	screen = _restore(screen)
	_layout(screen)
	_check(screen.offer_state.text == "保留" and screen.shift.keep_snacks_on_bread(), "Retain policy saved in preparation")
	screen._begin()
	for tick in 60:
		screen._choose()
		screen._process(.1)
		if screen.shift.d.slots[0].get("state") == "fly":
			break
	_check(screen.shift.d.slots[0].get("state") == "fly", "Bread ready for delivery")
	screen = _restore(screen)
	_check(screen.shift.keep_snacks_on_bread(), "Bread policy persists through serving and reload")
	_complete(screen)
	var report: Dictionary = screen.shift.d.report
	_check(report.served == report.total and report.dishes.get("bread") == report.total, "Full night of bread")
	_check(report.bonus_sales == 0 and report.bonus_dishes == 0 and not report.has("garnishes"), "No snack income under protection")
	_check(report.base == report.served * screen.shift.price("bread",false) and screen.bonus_line == null, "Only bread appears on the receipt")
	_check(Game.count("P031") == 3 and Game.count("P001") == 2, "Reserved snack inventory unchanged")
	_drop(screen)


func _sold_out_policy() -> void:
	_new(0,0,{"P031":3,"P001":1})
	Game.s.stock = {"cap":1,"meat":2}
	var screen := _mount()
	_key(KEY_1)
	screen.reserve.button.pressed.emit()
	_check(screen.shift.d.reserve and screen.offer_state.text == "仅招牌", "Reserve mode only pairs with the special")
	_check("烤饼" in screen.offer.get_parent().tooltip_text, "Snack label explains what happens after sellout")
	_layout(screen)
	screen = _restore(screen)
	_check(screen.offer_state.text == "仅招牌", "Reserve mode survives preparation reload")
	screen._begin()
	# Serve the bread BEFORE the pending soup. Consumption depends on the
	# plate actually delivered, never the order the diners arrived in.
	for tick in 60:
		screen._process(.1)
		if screen.shift.d.slots[1].get("state") == "wait":
			break
	_check(screen.shift.d.slots[0].get("dish") == "soup" and screen.shift.d.slots[1].get("dish") == "bread", "Waiting soup holds the only mushroom")
	screen._choose(1)
	screen._choose(0)
	for tick in 40:
		screen._process(.1)
		if screen.shift.d.report.served == 1:
			break
	_check(screen.shift.d.report.dishes.get("bread") == 1 and Game.count("P031") == 3, "Bread cannot take the pending soup's snack")
	screen = _restore(screen)
	_complete(screen)
	var report: Dictionary = screen.shift.d.report
	_check(report.bonus_dishes == 1 and report.bonus_sales == int(Records.row("P031").sell), "Exactly one garnish paired with the special")
	_check(report.dishes.get("soup") == 1 and report.dishes.get("bread") == report.total-1, "Only bread after special sells out")
	_check(Game.count("P031") == 2 and Game.count("P001") == 1, "Lower-priced snack also protected")
	_check(Game.count("cap") == 0 and Game.count("meat") == 2, "No spare ingredients spent after sellout")
	_drop(screen)


func _menu_recovery() -> void:
	_new(0,0,{"P031":3})
	Game.s.stock = {"cap":1}
	var screen := _mount()
	screen._select(5)
	screen.shift.d.erase("bread_only")
	screen = _restore(screen)
	_check(screen.offer_state.text == "保留", "Old saves with another available dish imply manual bread")
	screen._select(0)
	_check(screen.offer_state.text == "供应" and not screen.shift.d.bread_only, "Returning to an ordinary menu restores pairing")
	screen._reserve()
	screen._reserve()
	_check(screen.offer_state.text == "供应" and not screen.shift.d.reserve, "Automatic substitutions restored")
	screen._begin()
	_complete(screen)
	_check(Game.count("P031") == 0 and screen.shift.d.report.bonus_dishes == 3, "Automatic fallbacks still include snacks")
	_drop(screen)
	_new(0,0,{"P031":2})
	screen = _mount()
	screen._begin()
	screen.shift.d.erase("bread_only")
	screen = _restore(screen)
	_check(not screen.shift.keep_snacks_on_bread(), "Old empty-pantry save keeps auto-pairing")
	_complete(screen)
	_check(Game.count("P031") == 0 and screen.shift.d.report.bonus_dishes == 2, "Old automatic shift consumes snacks once")
	_drop(screen)


func _ready() -> void:
	Game.test_mode = true
	Game.settings.hints = true
	initial = Game.s.duplicate(true)
	_with_offer()
	await get_tree().process_frame
	_other_shifts()
	await get_tree().process_frame
	_special_cases()
	await get_tree().process_frame
	_bread_policy()
	await get_tree().process_frame
	_sold_out_policy()
	await get_tree().process_frame
	_menu_recovery()
	print("Service HUD • %d checks • %d errors" % [checks,failures])
	await Sound.shutdown()
	get_tree().quit(1 if failures else 0)
