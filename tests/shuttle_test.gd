extends Node
## godot --headless --audio-driver Dummy res://tests/shuttle_test.tscn
## With a display, append -- --shots=/absolute/directory for checkpoints
## or -- --frames=/absolute/directory for uninterrupted 24 fps gameplay.
const Dinner = preload("res://game/food/dinner.gd")
const Shuttle = preload("res://game/food/shuttle.gd")
const UI = preload("res://game/ui/ui.gd")
var initial: Dictionary
var screen: Dinner
var checks := 0
var errors := 0
var shots := ""
var cues: Array[String] = []
var snapshots := 0


func _check(ok: bool, detail: String) -> bool:
	checks += 1
	if not ok:
		errors += 1
		push_error("Shuttle: " + detail)
	return ok


func _listen(key: String, _seat: int, _line: String) -> void:
	if key in ["hatch","latch","lift","close"]:
		cues.append(key)


func _drop() -> void:
	remove_child(screen)
	screen.free()


func _mount() -> void:
	screen = Dinner.new()
	screen.theme = UI.make_theme()
	add_child(screen)
	screen.set_process(false)
	screen.shift.cue.connect(_listen)


func _open(hull: int, hangar: int, names: Array = [], motion := true) -> void:
	Game.s = initial.duplicate(true)
	Game.settings.motion = motion
	Game.s.phase = "dinner"
	Game.s.clues = 2
	Game.s.credits = 0
	Game.s.hull = hull
	Game.s.day = 2
	Game.s.dinner = {}
	Game.s.protected_sky = true
	Game.s.shop = {"seats":0,"guard":0,"hangar":hangar,"cook":0,"stove":0}
	Game.s.stock = {"cap":16}
	Game.s.field_stock = {}
	cues.clear()
	_mount()
	if not names.is_empty():
		# Intentionally cluster bookings to test the shared hatch. Keep all
		# order, timer, revenue and settlement paths on the live shift.
		var ledger := screen.shift.d
		ledger.queue = []
		for actor in names:
			ledger.queue.append({"kind":actor,"limit":20.0,"impatient":false})
		ledger.report.total = names.size()
	for i in 8:
		screen._process(.2)
	screen._begin()


func _resume(label: String, old := false) -> void:
	var d := screen.shift.d
	var expected: Dictionary = d.shuttle.duplicate(true)
	var paid := int(Game.s.credits)
	var time := float(d.clock)
	if old:
		d.erase("shuttle")
	if not _check(Game.storage.write(1,Game.s,true), "Write " + label):
		return
	_drop()
	_check(Game.read_slot(1), "Read " + label)
	_mount()
	snapshots += 1
	_check(Game.s.credits == paid and is_equal_approx(screen.shift.d.clock,time), "No replay " + label)
	if not old:
		var actual: Dictionary = screen.shift.d.shuttle
		_check(actual.phase == expected.phase and actual.aboard == expected.aboard, "Same flight " + label)
		_check(is_equal_approx(actual.age,expected.age) and actual.walkers.size() == expected.walkers.size(), "Same hatch and pier " + label)
		for i in expected.walkers.size():
			var one: Dictionary = actual.walkers[i]
			var two: Dictionary = expected.walkers[i]
			_check(one.kind == two.kind and is_equal_approx(one.time,two.time), "Same passenger position " + label)


func _photo(id: String) -> void:
	if shots.is_empty():
		return
	await get_tree().process_frame
	screen.room.queue_redraw()
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_check(image.save_png(shots.path_join(id+".png")) == OK, "Capture " + id)


func _conserved() -> bool:
	var d := screen.shift.d
	var count: int = int(d.shuttle.aboard) + d.shuttle.walkers.size()
	for i in range(int(d.index), d.queue.size()):
		if d.queue[i].kind in Shuttle.TRAVELLERS:
			count += 1
	for guest in d.slots:
		if guest.get("kind") in Shuttle.TRAVELLERS:
			count += 1
	return count == d.shuttle.total


func _trip() -> void:
	_open(0,1,["pilot","lamp","jelly"])
	var seen := {}
	var intact := true
	var locked := false
	var phase_names: Array[String] = []
	for tick in 1000:
		if screen.stage == "report":
			break
		screen.shift.choose()
		screen._process(.05)
		var dock: Dictionary = screen.shift.d.shuttle
		var phase: String = dock.phase
		intact = intact and _conserved()
		if phase_names.is_empty() or phase_names.back() != phase:
			phase_names.append(phase)
		if phase != "docked":
			intact = intact and dock.aboard == 3 and dock.walkers.is_empty()
		if phase == "lift":
			intact = intact and locked and is_zero_approx(Shuttle.opening(dock))
		elif phase == "locked":
			locked = is_zero_approx(Shuttle.opening(dock))
		var key := ""
		if not dock.walkers.is_empty():
			var actor: Dictionary = dock.walkers.front()
			var age := float(actor.time)
			var x := screen.room.passenger_x(actor,dock.aboard == 2)
			intact = intact and is_equal_approx(Shuttle.opening(dock),1.0)
			if dock.aboard == 0 and age >= .65 and age < .8:
				key = "01-pier"
				_check(x < 0 and x > screen.room.decor.pad.x, "Walk along the pier")
			if dock.aboard == 2 and age > 1.56 and age < 1.7:
				key = "03-climb"
			elif dock.aboard == 2 and age >= 1.90:
				key = "04-inside"
		if phase == "docked" and dock.aboard == 1:
			key = "02-wait"
		elif phase == "closing" and dock.age > .26:
			key = "05-closing"
		elif phase == "locked" and dock.age > .12:
			key = "06-locked"
		elif phase == "lift" and dock.age > .67:
			key = "07-lift"
		if key.is_empty() or seen.has(key):
			continue
		seen[key] = true
		await _photo(key)
		_resume(key)
		if screen.shift.all_seats_clear():
			screen._finish()
			_check(Game.s.phase == "dinner", "Settlement cannot cut short " + key)
	_check(intact, "Each passenger boards once, including across reloads")
	_check(seen.size()==7, "Checkpoints include a docked wait, closure, lock and launch")
	_check(phase_names == ["docked","closing","locked","lift","away"], "Lock before lift")
	_check(cues == ["hatch","latch","lift","close"], "Exactly one cycle and celebration")
	_check(screen.stage=="report" and screen.shift.d.report.aliens==3, "Settlement after departure")
	_check(screen.shift.d.report.clue==3 and screen.shift.d.informant in Shuttle.TRAVELLERS, "Traveller's message preserved")
	for i in screen.room.decor.amount:
		_check(not screen.room._speaker(i) in Shuttle.TRAVELLERS,"No ghost passenger at checkout")
	await _photo("08-receipt")
	_resume("receipt")
	_check(screen.shift.d.shuttle.phase == "away" and screen.shift.d.report.earned == Game.s.credits,"Restore receipt without a second launch")
	screen._finish()
	_check(Game.s.phase == "base" and Game.s.day == 3,"Continue tomorrow")
	_drop()


func _finish(accept: bool) -> void:
	for i in 1100:
		if screen.stage == "report":
			return
		if accept:
			screen.shift.choose()
		screen._process(.15)
	_check(false,"Service failed to settle")


func _stragglers() -> void:
	_open(1,2,["robot","pilot","jelly"])
	# Two disappointed diners get up at exactly the same moment.
	for i in 110:
		screen._process(.05)
	for guest in screen.shift.d.slots:
		guest.wait = .01
	screen.shift.d.slots[2].impatient = true
	var together := false
	var spaced := true
	for i in 280:
		screen._process(.05)
		var walkers: Array = screen.shift.d.shuttle.walkers
		if walkers.size() >= 2:
			spaced = spaced and walkers[0].time-walkers[1].time >= Shuttle.GAP-.055
			if not together:
				together = true
				await _photo("09-group")
				_resume("two guests on pier")
		if screen.stage=="report":
			break
	_check(together and spaced, "Separate time at the hatch for simultaneous departures")
	_check(screen.stage=="report" and screen.shift.d.shuttle.aboard==3, "Unserved and angry travellers also return")
	_check(screen.shift.d.report.lost==3 and Game.s.credits==0 and screen.shift.d.report.aliens==0, "Boarding itself never grants earnings")
	_drop()
	_open(0,1,["robot","moss","slug","mole"])
	for i in 450:
		if screen.shift.d.report.served==0:
			screen.shift.choose()
		screen._process(.05)
		if screen.shift.d.shuttle.phase=="away":
			break
	_check(screen.stage=="service" and screen.shift.urgent()>=0, "Local diners stay active while the shuttle leaves")
	_resume("old service",true)
	_check(screen.shift.d.shuttle.phase=="away", "Old service cannot respawn departed travellers")
	_finish(true)
	_check(cues.count("lift")==1,"A restored old service cannot launch twice")
	_resume("old receipt",true)
	_check(screen.shift.d.shuttle.phase=="away","Old receipt is complete")
	_drop()


func _fleet() -> void:
	for style in 5:
		for motion in [true,false]:
			_open(style,2,[],motion)
			screen._speed()
			_finish(true)
			var d := screen.shift.d
			_check(d.shuttle.total>0 and d.shuttle.aboard==d.shuttle.total,"All departures on hull %d" % style)
			_check(d.report.aliens==d.shuttle.aboard and d.report.earned==Game.s.credits, "No duplicate payout")
			_check(cues==["hatch","latch","lift","close"],"Full launch order at double speed")
			_drop()
	_open(0,0)
	_finish(true)
	_check(cues==["close"] and screen.shift.d.shuttle.total==0,"No phantom launch without a hangar")
	_drop()


func _film(folder: String) -> void:
	if DisplayServer.get_name()=="headless" or not folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder)!=OK or not DirAccess.get_files_at(folder).is_empty():
		push_error("Use a display and an empty absolute frame directory")
		get_tree().quit(1)
		return
	get_window().size=Vector2i(960,540)
	await get_tree().process_frame
	await get_tree().process_frame
	_open(0,1,["pilot","lamp","jelly"])
	var frame := 0
	const DT := 1.0/24.0
	for tick in 600:
		if screen.stage=="service":
			screen.shift.choose()
		screen._process(DT)
		if screen.shift.d.clock < 4.2:
			continue
		screen.room.queue_redraw()
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if not _check(img.save_png(folder.path_join("%04d.png"%frame))==OK,"Capture frame"):
			break
		frame += 1
		if screen.stage=="report" and screen.stage_time>=1.0:
			break
		await get_tree().process_frame
	_check(screen.stage=="report" and screen.shift.d.shuttle.aboard==3,"Film completes after all three travellers board")
	print("Boarding film · %d frames at 24 fps" % frame)
	_drop()
	await Sound.shutdown()
	get_tree().quit(1 if errors else 0)


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0,0,0)
	initial = Game.s.duplicate(true)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			await _film(arg.trim_prefix("--frames="))
			return
		if arg.begins_with("--shots="):
			shots=arg.trim_prefix("--shots=")
	if not shots.is_empty():
		if DisplayServer.get_name()=="headless" or not shots.is_absolute_path() or DirAccess.make_dir_recursive_absolute(shots)!=OK:
			get_tree().quit(1)
			return
		get_window().size=Vector2i(1440,810)
		await get_tree().process_frame
	var folder := "user://shuttle-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		get_tree().quit(1)
		return
	var old:=Game.storage.folder
	Game.storage.folder=folder
	await _trip()
	await _stragglers()
	_fleet()
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	Game.storage.folder=old
	print("Shuttle • %d saves • %d checks • %d errors" % [snapshots,checks,errors])
	await Sound.shutdown()
	get_tree().quit(1 if errors else 0)
