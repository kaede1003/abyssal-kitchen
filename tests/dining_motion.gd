extends Node
## Compare the replay driver's displayed frames with the original service
## ledger. On a display also count real render invalidations at 60 Hz.
const Dinner = preload("res://game/food/dinner.gd")
const Story = preload("res://game/replay/story_track.gd")
const Motion = preload("res://game/food/service_motion.gd")
const DT := 1.0 / 60.0
var initial: Dictionary
var draws := 0
var checks := 0
var failures := 0


func check(value: bool, why: String) -> void:
	checks += 1
	if not value:
		failures += 1
		if failures < 6:push_error(why)


func _mount() -> Dinner:
	Game.s = initial.duplicate(true)
	var screen := Dinner.new()
	screen.theme = Dinner.UI.make_theme()
	add_child(screen)
	screen.set_process(false)
	# Prepare the room long enough for the shuttle to land.
	for i in 95:screen._process(DT)
	screen._begin()
	return screen


func _service(slow: bool) -> Array:
	var screen := _mount()
	var shift := screen.shift
	var room := screen.room
	var steps := 0
	var walkers := 0
	var prev_time := 0.0
	var last_seat := -1
	var flies := 0
	var moving := 0
	for packet in 450:
		if screen.stage != "service":break
		steps += 1
		if slow:
			check(Story.command(screen, "dinner", ["serve"]), "Replay declined a valid order")
			var paid := int(Game.s.credits)
			var stamp := shift.d.hash()
			for frame in 12:
				Story.tick(screen)
				var pose := room.motion.frame(shift.d, room.t)
				for i in pose.slots.size():
					var guest: Dictionary = pose.slots[i]
					if guest.get("state") == "arrive":
						moving += 1
						if i == last_seat and guest.time > prev_time:
							check(guest.time - prev_time < .017, "Arrival moved a whole packet at once")
						last_seat = i
						prev_time = guest.time
					if guest.get("state") == "fly":flies += 1
				walkers += pose.shuttle.walkers.size()
			check(Game.s.credits == paid and stamp == shift.d.hash(), "Visual sampling modified the shift")
		else:
			screen._choose()
			shift.advance(.2)
			if shift.d.stage != screen.stage:screen._build()
			else:screen._refresh()
	check(screen.stage == "report", "Shift did not end")
	if slow:
		check(walkers > 30 and flies > 100 and moving > 120, "Missing boarding, plate or arrival")
		print("DINING samples · ", moving, " arrivals · ", walkers, " pier · ", flies, " plates")
	var result := [steps, shift.d.duplicate(true), Game.s.credits, Game.s.stock.duplicate(true)]
	screen.free()
	return result


func _frames() -> void:
	var screen := _mount()
	screen.room.draw.connect(func(): draws += 1)
	await RenderingServer.frame_post_draw
	draws = 0
	for i in 60:
		screen._process(DT)
		await RenderingServer.frame_post_draw
	check(draws == 60, "Actor canvas lost frames")
	print("DINING drawn ", draws, " / 60")
	screen.free()


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0, 0, 0)
	Game.new_scenario("story", 42)
	Game.settings.motion = true
	Game.s.phase = "dinner"
	Game.s.day = 5
	Game.s.dinner = {}
	Game.s.shop = {"seats":1, "cook":2, "stove":2, "guard":1, "hangar":2}
	Game.s.stock = {"meat":18, "cap":16, "spice":12, "eel":8}
	Game.s.protected_sky = true
	initial = Game.s.duplicate(true)
	for fleet in 5:
		var slots: int = Dinner.Room.Interior.BASE_SEATS[fleet] + 2
		var decor := Dinner.Room.Interior.new(fleet, slots, 2, true)
		check(decor.guest_size > 1.5, "Diner too small for this cabin")
		check(decor.order_y + 12 <= decor.floor_y - 22 * decor.guest_size, "Order covers a face")
		var last := -1000.0
		for i in 181:
			var x := Motion.approach(i / 180.0, -90, decor.seat(slots - 1), decor.ramp_width, decor.pivot.y - decor.area.size.y)
			check(x > last, "Walk reversed on the ramp")
			last = x
	var normal := _service(false)
	check(normal == _service(true), "Interpolated service diverged from the ordinary ledger")
	if DisplayServer.get_name() != "headless":await _frames()
	await Sound.shutdown()
	print("DINING MOTION · ", checks, " checks · ", failures, " errors")
	get_tree().quit(int(failures > 0))
