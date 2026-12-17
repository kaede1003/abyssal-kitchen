extends Node
## Cable invariants, fixed-rate tests and real in-game steering checks.
const Tether = preload("res://game/world/dive_tether.gd")
const DT := 1.0 / 60.0
const Dive = preload("res://game/world/expedition.gd")
var failed := 0
var checks := 0


class Basin:
	var walls := {}
	var liquid := "air"

	func solid(x: int, y: int) -> bool:
		return walls.has(Vector2i(x,y))

	func fluid_at(_p: Vector2) -> String:
		return liquid


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0,0,0)
	_slack()
	_swing()
	_water()
	_contact()
	_winch()
	_cave()
	await Sound.shutdown()
	print("TETHER · %d checks | %d failed" % [checks,failed])
	get_tree().quit(1 if failed else 0)


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(note)


func line(length := 100.0, headroom := 200.0, liquid := "air"):
	var rope = Tether.new()
	var mine := Basin.new()
	mine.liquid = liquid
	rope.setup(mine, Vector2(10, 100), (length + headroom) / 20.0, [])
	rope._move_to(Vector2(10 + length, 100))
	return rope


func tick(rope, frames: int, winding := false, holding := false) -> void:
	for i in frames:
		rope.hose.advance(rope, DT, 1, winding, holding)


func arc(rope) -> float:
	var total := 0.0
	for i in range(1, rope.hose.points.size()):
		total += rope.hose.points[i - 1].distance_to(rope.hose.points[i])
	return total


func chord(rope) -> float:
	var total := 0.0
	for i in range(1, rope.hose.pins.size()):
		total += rope.hose.pins[i - 1].distance_to(rope.hose.pins[i])
	return total


func sag(rope) -> float:
	var line_points: PackedVector2Array = rope.hose.points
	var mid := floori(line_points.size() * 0.5)
	var ideal := line_points[0].lerp(line_points[-1], float(mid) / (line_points.size() - 1))
	return line_points[mid].y - ideal.y


func legal(rope) -> bool:
	var nodes: PackedVector2Array = rope.hose.points
	for i in nodes.size():
		if not nodes[i].is_finite() or not rope.hose.free_at(rope.cave, nodes[i]):
			return false
		if i > 0 and not rope.clear(nodes[i-1], nodes[i], rope.hose.HALF):
			return false
	for pin in rope.bends:
		if pin != rope.anchor and not nodes.has(pin):
			return false
	return nodes[-1].is_equal_approx(rope.hose.mount)


func _slack() -> void:
	var a = line()
	var b = line()
	tick(a, 128)
	for i in 64:
		b.hose.advance(b, DT * 2, 1, false, false)
	print("Sag ", sag(a), " arc ", arc(a), " chord ",chord(a)," extra ",a.hose.slack)
	check(sag(a) > 8.0 and arc(a) > chord(a) + 1.0, "Gravity makes a measurable service loop")
	check(a.hose.points == b.hose.points, "Fixed steps reproduce the same pose in grouped time")
	check(a.hose.paid_out <= a.max_length and a.hose.paid_out >= a.length, "Spool stays within the real cable budget")
	var settled := sag(a)
	tick(a, 100)
	check(absf(sag(a) - settled) < 0.6, "A stationary strand settles without perpetual waves")
	check(legal(a), "Cable is continuous and attached")
	tick(a, 12, false, true)
	check(absf(sag(a)) < 0.2 and a.hose.tension > 0.99, "Brake straightens a loaded hose")
	tick(a, 100)
	check(sag(a) > 7.0, "Releasing the brake permits sag to return")


func _swing() -> void:
	var rope = line(120)
	tick(rope, 97)
	var before := sag(rope)
	rope.move_axis(1, -3.0)
	tick(rope, 1)
	var first := sag(rope)
	for i in 13:
		rope.move_axis(1, -1.9)
		tick(rope, 1)
	var stop := sag(rope)
	tick(rope, 12)
	var drift := sag(rope)
	print("Impulse ",before," ",first," ",stop," drift ",drift)
	check(absf(stop - drift) > 0.65, "Links keep moving after the pack stops")
	check(legal(rope), "Transient jump never disconnects the collar")
	var a = line(115)
	var b = line(115)
	tick(a, 130)
	tick(b, 130)
	a.move_axis(1, -3.0)
	tick(a, 1)
	tick(b, 1)
	var near: float = a.hose.points[-2].distance_to(b.hose.points[-2])
	var far: float = a.hose.points[2].distance_to(b.hose.points[2])
	tick(a, 12)
	tick(b, 12)
	var delayed: float = a.hose.points[2].distance_to(b.hose.points[2])
	print("Wave near ",near," far ",far," delayed ",delayed)
	check(near > far and delayed > far + 0.02, "A launch starts at the harness and propagates down the strand")


func _water() -> void:
	var air = line()
	var wet = line(100, 200, "water")
	tick(air, 155)
	tick(wet, 155)
	print("Water sag ",sag(wet)," air ",sag(air))
	check(wet.hose.wet_nodes > 0 and sag(wet) < 0, "An immersed hose rises gently")
	check(sag(wet) < sag(air), "The same cable has different water and air equilibrium")
	air.move_axis(1,-3.0)
	wet.move_axis(1,-3.0)
	tick(air,1)
	tick(wet,1)
	var da := 0.0
	var dw := 0.0
	for i in 35:
		var prior_a := sag(air)
		var prior_w := sag(wet)
		tick(air, 1)
		tick(wet, 1)
		da += absf(sag(air) - prior_a)
		dw += absf(sag(wet) - prior_w)
	print("Oscillation water ",dw," air ",da)
	check(dw < da, "Water dissipates the same impulse faster")


func _contact() -> void:
	var rope = line(160)
	for i in range(-2, 15):
		rope.cave.walls[Vector2i(i, 6)] = true
	var clear := true
	var contacts := 0
	for i in 180:
		tick(rope,1)
		clear = clear and legal(rope)
		contacts += rope.hose.contact_count
	check(clear and contacts > 0, "Sag slides on the floor without entering the rock")
	var tunnel = Tether.new()
	var mine := Basin.new()
	for x in range(1,4):
		for y in range(0,3):
			mine.walls[Vector2i(x,y)] = true
	tunnel.setup(mine, Vector2(10,-9), 30, [])
	tunnel._move_to(Vector2(10,75))
	tunnel._move_to(Vector2(92,75))
	tick(tunnel,60)
	check(tunnel.bends.size() == 2 and legal(tunnel), "Each real corner is a fixed guide, with capsule-safe links")
	check(tunnel.hose.mount.distance_to(tunnel.center) < 8.0, "Socket stays on the robot")
	clear = true
	for i in 89:
		tunnel.reel(2.0)
		tick(tunnel,1,true)
		clear = clear and legal(tunnel)
	check(clear and tunnel.center == tunnel.anchor, "Winch clears each bend and reaches the surface without wall clipping")


func _winch() -> void:
	var rope = line(98, 2)
	rope.move_axis(0, 5)
	tick(rope, 10)
	check(rope.taut and is_equal_approx(rope.length, rope.max_length), "Hard length constraint carries the load")
	var result: Vector2 = rope.limit_velocity(Vector2(61, 19))
	check(result.is_equal_approx(Vector2(0,19)), "Cable takes radial load but preserves pendulum velocity")
	check(absf(arc(rope) - chord(rope)) < 0.05, "At maximum extension all slack is taken up")
	check(rope.limit_velocity(Vector2(-10, 8)).is_equal_approx(Vector2(-10,8)), "An inward impulse remains legal")


func _cave() -> void:
	Game.new_scenario("story", 43)
	Game.go("base")
	Game.start_dive()
	var d = Dive.new()
	d.size = Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	var clear := true
	var bends := false
	for i in 426:
		if i < 80:
			d.advance(DT, 0, true, false, Vector2.DOWN)
		elif i < 116:
			d.advance(DT, 1, false, false, Vector2.RIGHT)
		elif i < 192:
			d.advance(DT, 0, true, false, Vector2.DOWN)
		else:
			d.advance(DT, 0, false, true)
		if not legal(d.rope):
			if clear:
				print("Collision at ",i," ",d.actor," pins ",d.rope.hose.pins," points ",d.rope.hose.points)
			clear = false
		bends = bends or d.rope.bends.size() > 1
	check(clear, "Every physical edge fits the actual generated terrain for 426 gameplay ticks")
	check(bends and d.rope.center.is_equal_approx(d.rope.anchor), "Actual controls go around a corner and reel home")
	d.free()
