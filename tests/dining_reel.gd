extends Node
## --output=/absolute/path/night.akrep
## Five independent pre-stocked dinner demonstrations. Once each initial
## state is saved, drive only real buttons at 1x, including the last rider.
const Dinner = preload("res://game/food/dinner.gd")
const Tape = preload("res://game/replay/tape.gd")
const Actions = preload("res://game/replay/actions.gd")
const STARS := [12, 10, 21, 13, 20]
const SPECIALS := [KEY_5, KEY_4, KEY_2, KEY_1, KEY_3]
var tape := Tape.new()
var main := {}
var errors := 0
var guests := 0
var passengers := 0


func check(ok: bool, reason: String) -> bool:
	if not ok:
		errors += 1
		push_error(reason)
	return ok


func _ready() -> void:
	Game.test_mode = true
	Game.replay_playing = true
	Game.settings.motion = true
	Game.fleet = Game.fleet.duplicate()
	Sound.set_levels(0, 0, 0)
	var output := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):output = arg.trim_prefix("--output=")
	if check(tape.create(output, "五舰晚市 · 从开席到送客", STARS[0]), tape.error):
		for i in STARS.size():
			await _night(i)
			if errors:break
		if not errors:
			check(tape.finish(), tape.error)
			print("DINING REEL · ", tape.info.total, " ticks · ", guests, " guests · ", passengers, " visitors")
		tape.close()
	await Sound.shutdown()
	get_tree().quit(int(errors > 0))


func _night(hull: int) -> void:
	Game.fleet["F%02d" % (hull + 1)] = true
	Game.new_game("endless", STARS[hull], 1, hull * 17, hull)
	Game.s.day = 5 + hull
	Game.s.total_days = Game.s.day
	Game.s.rep = 92
	Game.s.credits = 1069
	Game.s.guards[str(Game.s.climate)] = true
	Game.s.protected_sky = true
	Game.s.shop = {"seats":1 if not hull else 2, "hangar":2, "cook":2, "guard":1, "stove":2}
	for ingredient in ["cap", "meat", "spice", "eel"]:
		Game.s.stock[ingredient] = 30
	if not check(Game.start_dinner(), "Could not open restaurant"):return
	var initial: Dictionary = Game.s.duplicate(true)
	var screen := Dinner.new()
	screen.theme = Dinner.UI.make_theme()
	add_child(screen)
	screen.set_process(false)
	main = {"screen":screen, "phase":"dinner"}
	var shift := screen.shift
	var events := []
	var ticks := 0
	var took_off := false
	for i in 6000:
		if screen.stage == "report":break
		var key := 0
		if i == 49:key = SPECIALS[hull]
		elif i == 145:key = KEY_ENTER
		elif screen.stage == "service" and i % 37 == 0:
			if shift.d.tea and shift.d.index >= 3:key = KEY_T
			elif shift.urgent() >= 0 and shift.d.ticket == -1:key = KEY_SPACE
		if key:
			events.append([i, "key", [key]])
			check(Actions.valid("dinner", "key", [key]) and Actions.apply(self, "key", [key]), "Dinner action")
		screen._process(1.0 / 60.0)
		if shift.d.shuttle.phase == "lift":took_off = true
		ticks += 1
		if i % 120 == 0:await get_tree().process_frame
	var report: Dictionary = shift.d.report
	check(screen.stage == "report" and report.served == report.total, "Guests left hungry")
	check(report.aliens > 0 and took_off and shift.d.shuttle.aboard == report.aliens, "Passenger transfer failed")
	var title: String = Game.s.ship_name + " · " + Game.Catalog.RECIPES[shift.d.special].name
	var part := {"phase":"dinner", "title":title, "ticks":ticks + 211, "events":events,
			"state":initial, "extra":{"motion":true}}
	check(tape.append(part), tape.error)
	print(title, " · ", report.served, " served · ", report.aliens, " aboard · ", ticks, " ticks")
	guests += int(report.served)
	passengers += int(report.aliens)
	screen.free()
