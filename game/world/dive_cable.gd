extends RefCounted
## Fixed-step flexible service hose. The winch solver owns the body-sized,
## reversible contact route. Each consecutive pair of its eyelets pins a
## Verlet strand. Extra hose can only be paid out from real unused cable.

const STEP := 1.0 / 60.0
const R := 1.72
const HALF := Vector2(R, R)
const PITCH := 8.4
const GRAVITY := 517.0
const RELAX := 5
const LEAD := Vector2(4, -30)
const TILE := 20.0
const SOFT_MAX := 24.0

var points := PackedVector2Array()
var pins := PackedVector2Array()
var tension := 0.0
var slack := 0.0
var paid_out := 0.0
var mount := Vector2.ZERO
var contact_count := 0
var wet_nodes := 0
var _runs: Array[Strand] = []
var _ready := false
var _partial := 0.0
var _previous := Vector2.ZERO
var _last_motion := Vector2.ZERO
var _last_lateral := 6.75
var _travel := 0.0


class Strand:
	var p: Array[Vector2] = []
	var old: Array[Vector2] = []
	var start := Vector2.ZERO
	var end := Vector2.ZERO
	var weight := 0.0
	var count := 0
	var straight := 0.0
	var extra := 0.0

	func remesh(a: Vector2, b: Vector2, segments: int, retain: bool) -> void:
		# Transfer displacement and momentum, never old absolute coordinates,
		# when the drum adds or takes a link through an existing eyelet.
		var fresh: Array[Vector2] = []
		var history: Array[Vector2] = []
		for i in range(segments + 1):
			var u := float(i) / segments
			var pose := a.lerp(b, u)
			var v := Vector2.ZERO
			if retain and count > 1 and i != 0 and i != segments:
				var j := mini(int(u * count), count - 1)
				var f := u * count - j
				var before := p[j].lerp(p[j + 1], f)
				v = (before - old[j].lerp(old[j + 1], f)) * 0.5
				pose += before - start.lerp(end, u)
			fresh.append(pose)
			history.append(pose - v)
		p = fresh
		old = history
		count = segments

	func attach(a: Vector2, b: Vector2) -> void:
		straight = a.distance_to(b)
		var n := clampi(roundi(straight / PITCH), 1 if straight < 8.0 else 2, 96)
		var same := count > 0 and start.distance_squared_to(a) < 25.0 and end.distance_squared_to(b) < 576.0
		if not same or (n != count and (straight / count > 11.4 or straight / count < 5.6)):
			remesh(a, b, n, same)
		start = a
		end = b
		p[0] = a
		p[count] = b
		old[0] = a
		old[count] = b
		# Preserve a small service loop beside the pack. A horizontal run
		# can use more slack than a long, nearly vertical mine shaft.
		weight = minf(18.0, absf(b.x - a.x) * 0.136 + minf(1.1, straight * 0.007))
		if count < 2:
			weight = 0.0

	func straighten() -> void:
		for i in range(1, count):
			p[i] = start.lerp(end, float(i) / count)
			old[i] = p[i]

	func constrain(pass_id: int) -> void:
		# Alternate sweep direction to remove the bias of one fixed end.
		var length := (straight + extra) / count
		var forwards := pass_id % 2 == 0
		for j in count:
			var i := j if forwards else count - 1 - j
			var delta := p[i + 1] - p[i]
			var d := delta.length()
			if d <= 0.001:
				continue
			var correction := delta * ((d - length) / d)
			# A hose can compress a little but cannot accordion indefinitely.
			if d < length:
				correction *= 0.37
			if i == 0:
				p[i + 1] -= correction
			elif i == count - 1:
				p[i] += correction
			else:
				p[i] += correction * 0.5
				p[i + 1] -= correction * 0.5
		if pass_id == 1 or pass_id == 3:
			# Small bending stiffness keeps the heavy jacket off sharp kinks.
			for i in range(1, count):
				p[i] = p[i].lerp((p[i - 1] + p[i + 1]) * 0.5, 0.11)


func reset() -> void:
	_runs.clear()
	pins.clear()
	points.clear()
	_ready = false
	_partial = 0.0
	tension = 0.0
	slack = 0.0
	paid_out = 0.0
	_last_motion = Vector2.ZERO
	_last_lateral = 6.75


static func free_at(cave, p: Vector2) -> bool:
	var a := Vector2i(((p - HALF) / TILE).floor())
	var b := Vector2i(((p + HALF) / TILE).floor())
	if cave.solid(a.x, a.y):
		return false
	if a.x == b.x:
		return a.y == b.y or not cave.solid(a.x, b.y)
	if a.y == b.y:
		return not cave.solid(b.x, a.y)
	return not (cave.solid(b.x, a.y) or cave.solid(a.x, b.y) or cave.solid(b.x, b.y))


func _guides(cable, facing: int) -> void:
	var outlet: Vector2 = cable.anchor + LEAD
	var joint: Vector2 = cable.bends[-1]
	# Prefer the last valid lateral offset to avoid edge-flipping jitter.
	mount = cable.center
	var trials: Array[float] = [6.75, 5.0, 3.0]
	if _last_lateral in trials:
		trials.erase(_last_lateral)
		trials.push_front(_last_lateral)
	for lateral in trials:
		var socket: Vector2 = cable.center + Vector2(-facing * lateral, -1.5)
		if free_at(cable.cave, socket) and cable.clear(joint, socket, HALF):
			mount = socket
			_last_lateral = lateral
			break
	pins.clear()
	pins.append(outlet)
	# Keep the surface fairlead only when the diagonal to the first guide
	# would touch the lip. A surface walk can therefore form a free catenary.
	var first: Vector2 = cable.bends[1] if cable.bends.size() > 1 else mount
	if not cable.clear(outlet, first, HALF):
		pins.append(cable.anchor)
	for i in range(1, cable.bends.size()):
		var p: Vector2 = cable.bends[i]
		if p.distance_squared_to(pins[-1]) > 0.00001:
			pins.append(p)
	if pins[-1].distance_squared_to(mount) > 0.00001:
		pins.append(mount)
	if pins.size() == 1:
		pins.append(mount)
	var n := pins.size() - 1
	while _runs.size() < n:
		_runs.append(Strand.new())
	_runs.resize(n)
	_travel = 0.0
	for i in n:
		var run := _runs[i]
		run.attach(pins[i], pins[i + 1])
		if i == n - 1 and run.count > 1:
			run.weight += minf(1.35, run.straight * 0.025)
		_travel += run.weight


func _feed(cable, winding: bool, brake: bool) -> void:
	var room := maxf(0.0, cable.max_length - cable.length)
	var load := 1.0 - clampf(room / 15.0, 0.0, 1.0)
	if winding or brake or cable.taut:
		load = 1.0
	tension = move_toward(tension, load, (10.0 if load > tension else 4.0) * STEP)
	var wanted := minf(_travel, minf(room, 20.0)) * (1.0 - load)
	var target: float = cable.length + wanted
	if not _ready:
		paid_out = target
	else:
		var take_up := 610.0 if winding or brake else 41.0
		paid_out = move_toward(paid_out, target, STEP * (take_up if target < paid_out else 153.0))
	paid_out = clampf(paid_out, cable.length, minf(cable.max_length, cable.length + SOFT_MAX))
	slack = maxf(0.0, paid_out - cable.length)
	for run in _runs:
		run.extra = minf(run.straight * 0.32, slack * run.weight / maxf(0.001, _travel))


func _pull_clear(cable, guide: Vector2, q: Vector2) -> Vector2:
	# Binary-search the closest valid pose toward the safe centerline instead
	# of teleport-snapping all the way to the chord and causing 60 Hz jitter.
	if free_at(cable.cave, q):
		return q
	var lo := 0.0
	var hi := 1.0
	for _step in 6:
		var mid := (lo + hi) * 0.5
		if free_at(cable.cave, guide.lerp(q, mid)):
			lo = mid
		else:
			hi = mid
	return guide.lerp(q, lo)


func _resolve(cable, run: Strand) -> void:
	var p := run.p
	var history := run.old
	var n := run.count
	for i in range(1, n):
		var q := p[i]
		if free_at(cable.cave, q):
			continue
		contact_count += 1
		# Slide parallel to the contacting face. Friction removes most of the
		# impact's tangential speed instead of bouncing at every solver pass.
		var prior := history[i]
		var horizontal := Vector2(q.x, prior.y)
		var vertical := Vector2(prior.x, q.y)
		if free_at(cable.cave, horizontal):
			p[i] = horizontal
			history[i] = horizontal.lerp(prior, 0.22)
		elif free_at(cable.cave, vertical):
			p[i] = vertical
			history[i] = vertical.lerp(prior, 0.22)
		else:
			var guide := run.start.lerp(run.end, float(i) / n)
			p[i] = _pull_clear(cable, guide, q)
			history[i] = p[i]
	# Checking points alone can miss a diagonal clipping a tile corner.
	# Ease only the offending chain back toward the clear centerline.
	for i in range(1, n + 1):
		if cable.clear(p[i - 1], p[i], HALF):
			continue
		contact_count += 1
		if i < n:
			var g_i := run.start.lerp(run.end, float(i) / n)
			var pulled := g_i
			var lo := 0.0
			var hi := 1.0
			for _k in 5:
				var mid := (lo + hi) * 0.5
				var cand := g_i.lerp(p[i], mid)
				if cable.clear(p[i - 1], cand, HALF) and free_at(cable.cave, cand):
					pulled = cand
					lo = mid
				else:
					hi = mid
			p[i] = pulled
			history[i] = p[i]
		var j := i - 1
		while j > 0 and not cable.clear(p[j], p[j + 1], HALF):
			p[j] = run.start.lerp(run.end, float(j) / n)
			history[j] = p[j]
			j -= 1


func _simulate(cable, run: Strand, impulse: Vector2, facing: int) -> void:
	var n := run.count
	if n <= 1:
		return
	if tension > 0.999 or run.straight < 0.1:
		run.straighten()
		return
	var p := run.p
	var history := run.old
	var axis := (run.end - run.start).normalized()
	var transverse := Vector2(-axis.y, axis.x)
	var bend := minf(30.0, sqrt(maxf(0.0, run.extra * (2.0 * run.straight + run.extra))) * 0.50 + 1.0)
	var tug := tension * tension * 0.77
	var pool_fn: bool = cable.cave.has_method("standing_fluid_at")
	for i in range(1, n):
		var x := p[i]
		var in_liquid: String = (cable.cave.standing_fluid_at(x) if pool_fn else cable.cave.fluid_at(x)) if x.y >= 0 else "air"
		var drag := 0.932
		var gravity := GRAVITY
		match in_liquid:
			"water":
				gravity = -78.0
				drag = 0.78
			"swamp":
				gravity = -32.0
				drag = 0.58
			"lava":
				gravity = -47.0
				drag = 0.66
		if in_liquid != "air":
			wet_nodes += 1
		var v := (x - history[i]) * drag
		if v.length_squared() < 0.0025:
			v = Vector2.ZERO
		history[i] = x
		if n - i < 5:
			# Launch and landing send a transverse impulse from the shoulder
			# down the links. It is sourced from acceleration, not a time sine.
			var kick := impulse.dot(transverse) - impulse.y * facing * 0.41
			v += transverse * clampf(kick, -2.5, 2.5) * (5 - n + i) * 0.18
		var q := x + v + Vector2(0, gravity * STEP * STEP)
		var guide := run.start.lerp(run.end, float(i) / n)
		q = q.lerp(guide, tug)
		var relative := q - guide
		var across := clampf(relative.dot(transverse), -bend, bend)
		var longitudinal := clampf(relative.dot(axis), -run.extra * 0.72, run.extra * 0.72)
		p[i] = guide + axis * longitudinal + transverse * across
	for pass_id in RELAX:
		run.constrain(pass_id)
	_resolve(cable, run)


func _advance(cable, facing: int, winding: bool, brake: bool) -> void:
	_guides(cable, facing)
	_feed(cable, winding, brake)
	var motion: Vector2 = cable.center - _previous if _ready else Vector2.ZERO
	var impulse := (motion - _last_motion).limit_length(4.2)
	_previous = cable.center
	_last_motion = motion
	contact_count = 0
	wet_nodes = 0
	points.clear()
	points.append(pins[0])
	for i in _runs.size():
		var run := _runs[i]
		_simulate(cable, run, impulse if i == _runs.size() - 1 else Vector2.ZERO, facing)
		for j in range(1, run.count + 1):
			points.append(run.p[j])
	_ready = true


func advance(cable, dt: float, facing: int, winding: bool, brake: bool) -> void:
	if not _ready:
		_advance(cable, facing, winding, brake)
	_partial += minf(dt, 0.10)
	while _partial + 0.0000001 >= STEP:
		_partial = maxf(0.0, _partial - STEP)
		_advance(cable, facing, winding, brake)
