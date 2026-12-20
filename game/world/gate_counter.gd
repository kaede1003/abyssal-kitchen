extends RefCounted
## A tell belongs to one native attack. Hit counters are sampled only on a
## confirmed weapon contact. Footwork is judged when the attack commits, so
## passing through a safe point early cannot silently cancel a later hazard.
const TELL := [
	"", "连击两次灭灯", "跃过滚甲", "横穿沙幕", "近身截藤",
	"钻入落石间隙", "逆浪迎击", "在孢子上方悬停", "避开霜线再打",
	"远离鲸口", "尾音命中", "向左躲月蚀", "登上骨筏",
	"向左挣脱磁场", "错开冲锋线反击", "跃起击炉", "躲开全部钟印",
]
const OPEN := Color("77ffdf")


static func begin(m: Dictionary, no: int, center_x := 0.) -> void:
	if (not m.has("gate_pool") and not m.has("field_boss")) or m.ward == 1:
		return
	m.tell = TELL[no]
	if no == 14:
		return
	# Leave time for two deliberate attacks even in the last phase.
	m.duration = maxf(m.duration, 1.18 if m.phase2 else 1.43)
	m.timer = m.duration
	if no == 1:
		m.lamp_hits = 0
	if no == 11 or no == 13:
		# Cross away from the first shadow / second lightning column.
		# If that side is against a wall, the inward route stays viable.
		m.escape = -1 if m.lanes[1].x > m.target.x else 1
		if absf(m.target.x - center_x) > 111:
			m.escape = -1 if m.target.x > center_x else 1
		if m.escape > 0:
			m.tell = "向右躲月蚀" if no == 11 else "向右挣脱磁场"


static func _open(f, m: Dictionary, seconds: float) -> void:
	m.tell = ""
	m.opening = seconds
	m.opening_span = seconds
	f.dive.view.ring(m.p, OPEN, 39, .29)
	f.dive.view.burst(m.p, OPEN, 9, 68)
	f.dive.hud.float_text(m.p + Vector2.UP * 26, "破绽", OPEN)
	Sound.fx("riposte")


static func _clear(f, m: Dictionary) -> bool:
	var p: Vector2 = f.dive.actor
	var body = f.free_guard.body if m.has("field_boss") else f.wyrm
	for lane in m.lanes:
		var segment: Array[Vector2] = body.capsule(f, lane)
		var near := segment[0]
		if segment[0].distance_squared_to(segment[1]) > .01:
			near = Geometry2D.get_closest_point_to_segment(p, segment[0], segment[1])
		if p.distance_to(near) <= lane.r and f._visible(near, p):
			return false
	return true


static func hit(f, m: Dictionary) -> void:
	if m.get("tell", "") == "" or m.state != "charge" or m.ward == 1:
		return
	var p: Vector2 = f.dive.actor
	if m.has("plates"):
		# The worm must finish its booked path to preserve spine spacing.
		# A lateral counter converts that pass into a slower, harmless one.
		if m.pattern != "bore":
			return
		# Sample exactly the polyline shown by the warning. The early
		# part of an S-curve can be higher than its final target.
		var a: Vector2 = f.Borer.route(m, 0.)
		for i in range(1, 47):
			var b: Vector2 = f.Borer.route(m, i / 46.)
			var near := a if a.is_equal_approx(b) else Geometry2D.get_closest_point_to_segment(p, a, b)
			if p.distance_squared_to(near) < 24. * 24.:
				return
			a = b
		m.brace = true
		_open(f, m, m.timer + 1.65)
		return
	var body = f.free_guard.body if m.has("field_boss") else f.wyrm
	match body.no:
		1:
			m.lamp_hits += 1
			if m.lamp_hits < 2:
				m.tell = "再击一次"
				return
		4:
			if p.distance_to(m.p) > 61:
				return
		6:
			# Lean into the incoming wave and strike, or use a blade
			# already within reach of the sail.
			if p.distance_to(m.p) > 46 and (p.x - m.target.x) * signf(m.p.x - m.target.x) < 18:
				return
		8:
			if not _clear(f, m):
				return
		10:
			if m.timer > .42:
				return
		15:
			if body.origin.y - p.y < 54:
				return
		_:
			return
	# A successful attack snaps the weapon before it can hit the pilot
	# or break a support. The next cast still advances to the pursuit.
	m.state = "idle"
	m.timer = 0.
	m.lanes = []
	m.cool = 1.95
	m.track_span = m.cool
	m.counter = m.cool
	m.hunt_stun = true
	_open(f, m, m.cool)


static func commit(f, m: Dictionary) -> void:
	if m.get("tell", "") == "":
		return
	m.tell = ""
	if m.ward == 1:
		return
	var p: Vector2 = f.dive.actor
	var body = f.free_guard.body if m.has("field_boss") else f.wyrm
	var height: float = body.origin.y - p.y
	var dx: float = p.x - m.target.x
	var success := false
	match body.no:
		2:
			success = height >= 51
		3:
			success = absf(dx) >= 45
		5:
			# The gaps, not the two empty sides of the arena.
			var left := false
			var right := false
			for lane in m.lanes:
				left = left or lane.x < p.x
				right = right or lane.x > p.x
			success = left and right and _clear(f, m)
		7:
			success = height >= 76 and (f.dive.suspended or absf(f.dive.vel.y) <= 36)
		9:
			success = p.distance_to(m.p) >= minf(136, m.p.distance_to(m.target) + 32)
		11:
			success = dx * m.escape > 32
		12:
			success = absf(p.x - m.safe_x) < 23 and height <= 52
		13:
			success = dx * m.escape > 21 and _clear(f, m)
		16:
			success = _clear(f, m)
			if success:
				m.echoes.clear()
	if success:
		# The committed charge still carries the body past the player.
		# Cyan lanes and the same parry bit cover every delayed follow-up.
		m.brace = true
		_open(f, m, m.window + 1.26)
