extends RefCounted
## B014, 断层吞掘者. The simulation and the drawing share a joint chain in
## world space. The attack phase, anchor and guard live in the normal enemy
## save. This cache can be completely reconstructed after a checkpoint.

const Sheet = preload("res://game/art/wyrm_sheet.gd")
const HEAD_SCALE := 0.264
const PLATE_SCALE := 0.292
const TEMPER := Color("ff932d")
const FLAME := Color("ff5e37")
const ICE := Color("7cf7fc")
const LIGHT := Color("fff5c9")
const INK := Color("110f27")
const DANGER := Color("ff6247")
const GUARD_TIME := 0.26
var spine: Array[Transform2D] = []
var vents := PackedVector2Array()
var head := Transform2D.IDENTITY
var origin := Vector2.ZERO
var tip := Vector2.ZERO
var face := 1.0
var heat := 0.0
var blow := 0.0
var fraction := 0.0
var spin := 0
var jaw := 0.0
var _path := PackedVector2Array()
var _distance := PackedFloat32Array()
var _ink := Color.WHITE


static func initialize(m: Dictionary) -> void:
	m.merge({"brace": false, "after": 0.0, "anchor_x": m.p.x, "anchor_y": m.p.y, "tilt": 0.22})


static func lock(m: Dictionary) -> void:
	m.brace = false
	m.anchor_x = m.p.x
	m.anchor_y = m.p.y


static func _smooth(a: float, b: float, v: float) -> float:
	var q := clampf((v - a) / (b - a), 0.0, 1.0)
	return q * q * (3.0 - 2.0 * q)


static func _local(x: float, y: float, angle := 0.0, sx := 1.0, sy := 1.0) -> Transform2D:
	return Transform2D(angle, Vector2(sx, sy), 0, Vector2(x, y))


func _point(p: Vector2) -> void:
	var n := _path.size()
	_distance.append(_distance[n - 1] + _path[n - 1].distance_to(p) if n else 0.0)
	_path.append(p)


func _bend(u: Vector2, v: Vector2, end: Vector2) -> void:
	var start := _path[_path.size() - 1]
	for i in range(1, 23):
		_point(start.bezier_interpolate(u, v, end, i / 22.0))


func _backbone(root: Transform2D, neck: Vector2, t: float) -> void:
	# Arc-length sampling prevents expanding vertebrae. Extra plates emerge
	# from the rear bore as the head reaches out over a fracture.
	spine.clear()
	vents.clear()
	_path.clear()
	_distance.clear()
	var a := sin(1.9 * t)
	var b := cos(2.7 * t)
	_point(Vector2(86 + 5 * b, -11))
	_bend(Vector2(90, -43), Vector2(147 + 10 * a, -65), Vector2(105 + 12 * b, -88 + 9 * a))
	_bend(Vector2(88, -105 + b * 13), Vector2(54, -94 + a * 10), Vector2(7 + a * 11, -114 + b * 6))
	_bend(Vector2(-35, -125 - a * 5), Vector2(-99, -125 + b * 7), Vector2(-119, -97 + a * 7))
	_bend(Vector2(-145, -62 + b * 9), Vector2(-118, -54 + b * 7), neck)
	var cursor := _path.size() - 1
	var remaining := _distance[cursor] - 20.0
	var i := 0
	while remaining > 0.0:
		while cursor > 1 and _distance[cursor - 1] > remaining:
			cursor -= 1
		var weight := (remaining - _distance[cursor - 1]) / maxf(0.001, _distance[cursor] - _distance[cursor - 1])
		var p := _path[cursor - 1].lerp(_path[cursor], weight)
		var axis := _path[mini(cursor + 1, _path.size() - 1)] - _path[maxi(0, cursor - 2)]
		var s := PLATE_SCALE * (1.0 + 0.033 * sin(t * 3.0 - i * 0.73)) * (0.72 + 0.28 * _smooth(0, 70, remaining))
		var joint := root * _local(p.x, p.y, axis.angle(), s, -s)
		spine.append(joint)
		if i % 5 == 3 and remaining > 20.0:
			vents.append(joint * Vector2(-7, 13))
		remaining -= 51.0 * s
		i += 1


func floor_y(d) -> float:
	return d.center_of(d.cave.vault).y + 10.0


func pose(d, m: Dictionary, dt: float) -> void:
	var t: float = d.elapsed
	m.after = maxf(0.0, float(m.after) - dt)
	origin = d.center_of(d.cave.vault) + Vector2(0, 10)
	face = -1.0 if d.cave.vault.x > 0 else 1.0
	var root := _local(origin.x, origin.y, 0.0, face, 1)
	var inverse := root.affine_inverse()
	var firing: bool = m.state == "strike"
	var charging: bool = m.state == "charge"
	var locked := firing or charging
	var slam: bool = locked and m.pattern == "quake"
	fraction = 1.0 if firing else (clampf(1.0 - m.timer / maxf(0.01, m.duration), 0.0, 1.0) if charging else 0.0)
	blow = clampf(m.timer / GUARD_TIME, 0.0, 1.0) if firing else 0.0
	heat = _smooth(0.02, 0.76, fraction) if not firing else 0.37 + 0.63 * blow
	if not locked:
		heat = 0.37 * _smooth(0.91, 1.36, m.cool)
	var facing := 0.22 + 0.07 * sin(t * 2.8)
	if locked:
		# The warning is frozen in world space, independently of the player.
		var anchor := Vector2(m.anchor_x, m.anchor_y)
		var local: Vector2 = inverse * anchor
		if slam:
			var x := clampf((m.target.x - origin.x) * face - 46, -79, 79)
			var reach := _smooth(0.08, 1.0, fraction)
			local = local.lerp(Vector2(x, -68), reach)
			local.y -= 15.0 * sin(PI * reach)
			m.p = root * local
			facing = lerpf(0.11, 1.055, _smooth(0.47, 0.995, fraction))
		else:
			m.p = anchor
			var aim: Vector2 = m.target - anchor
			facing = lerpf(0.11, clampf(atan2(aim.y, absf(aim.x)), -0.38, 0.67), _smooth(0.1, 0.85, fraction))
		m.tilt = facing
	elif dt > 0:
		var rest := root * Vector2(-75 + 5 * sin(t * 2), -56 + 4 * sin(3.28 * t))
		m.p = m.p.lerp(rest, 1.0 - exp(-dt * 10.5))
		m.tilt = lerpf(m.tilt, facing, 1.0 - exp(-dt * 10.0))
	var p: Vector2 = inverse * m.p
	if not slam:
		p.x += (9.0 * blow - 3.0 * heat)
	head = root * _local(p.x, p.y, m.tilt, HEAD_SCALE, HEAD_SCALE)
	tip = head * Vector2(317, -17)
	jaw = 0.038 + 0.048 * sin(t * 4.7) + heat * 0.24 - 0.17 * blow
	spin = posmod(floori(t * 31 + 26 * fraction), 16)
	_backbone(root, p, t)


func targets(m: Dictionary, attacker: Vector2, ranged: bool) -> Array[Vector3]:
	# A swing across multiple plates is still a single attack. In close
	# quarters the drill and lower jaw are reachable from the vault floor.
	var result: Array[Vector3] = [Vector3(m.p.x, m.p.y, 25)]
	if spine.is_empty():
		return result
	if not ranged:
		var edge := Geometry2D.get_closest_point_to_segment(attacker, head.origin, tip)
		var jaw_tip := head * Vector2(106, 78)
		result.append(Vector3(edge.x, edge.y, 11))
		result.append(Vector3(jaw_tip.x, jaw_tip.y, 12))
	if m.state == "charge":
		for point in vents:
			result.append(Vector3(point.x, point.y, 11))
	return result


func _part(c: CanvasItem, key: String, pose_xf: Transform2D, amount := 1.0) -> void:
	if amount < 0.005:
		return
	var entry: Array = Sheet.PARTS[key]
	c.draw_set_transform_matrix(pose_xf)
	c.draw_texture_rect_region(Sheet.TEXTURE, entry[1], entry[0], Color(_ink, amount))


static func _flare(c: CanvasItem, p: Vector2, radius: float, color: Color) -> void:
	c.draw_circle(p, radius, Color(color, 0.09))
	c.draw_circle(p, radius * 0.62, Color(color, 0.17))
	c.draw_circle(p, radius * 0.27, Color(color, 0.26))


func _plates(c: CanvasItem, camera: Transform2D, t: float) -> void:
	for j in range(spine.size() - 1, -1, -1):
		var leg := _local(8, 11, 0.44 + 0.13 * sin(t * 4.6 - j * 0.84), 0.72, 0.92)
		_part(c, "farLeg", camera * spine[j] * leg)
	for j in range(spine.size() - 1, -1, -1):
		var joint := camera * spine[j]
		_part(c, "trunk", joint)
		_part(c, "heatrib", joint, heat)
	for j in range(spine.size() - 1, -1, -1):
		var joint := camera * spine[j]
		var ripple := t * 4.6 - j * 0.84
		var femur := joint * _local(-7, 12, 0.025 + 0.28 * sin(ripple), 1.0, 1.03 + 0.095 * cos(ripple))
		_part(c, "femur", femur)
		_part(c, "fang", femur * _local(-12, 34, 0.17 + 0.29 * cos(ripple + 0.3), 0.93, 1.04))
		var lift := heat * (0.88 + 0.1 * cos(ripple))
		var shield := joint * _local(-3 * lift, -2 - 13 * lift, 0.04 * sin(ripple) - 0.06 * lift)
		_part(c, "cap" + ("1" if j % 5 == 0 else ("2" if j % 2 == 1 else "0")), shield)
		_part(c, "liner", shield, heat)
		_part(c, "pivot", joint * _local(-7, 13, 0.08 * sin(ripple), 0.71, 0.71))


func _skull(c: CanvasItem, camera: Transform2D, t: float) -> void:
	var at := camera * head
	var tilt := -0.17 + 0.071 * sin(t * 2.3 + 0.91) - 0.086 * heat
	var antenna := 0.105 + 0.051 * sin(t * 2.8 - 0.33) - 0.088 * heat
	_part(c, "feelerFar", at * _local(-27, -68, tilt, 0.82, 0.82))
	_part(c, "crags", at)
	_part(c, "jaw", at * _local(1, 42, jaw))
	_part(c, "skull", at)
	_part(c, "vents", at)
	_part(c, "heat", at, 0.16 + 0.84 * heat)
	_part(c, "cheek", at * _local(-3 - 5 * heat, 2 - 12 * heat, 0.012 + 0.109 * heat))
	_part(c, "cheekLow", at * _local(-2 - 3 * heat, -1 + 14 * heat, -0.01 - 0.078 * heat))
	_part(c, "barrel", at * _local(112, -18, 0.01))
	_part(c, "bit" + str(spin), at * _local(135, -18, 0.013))
	_part(c, "feeler", at * _local(8, -74, antenna))
	c.draw_set_transform(Vector2.ZERO)
	_flare(c, at * Vector2(51, -14), 11.0 + 6 * heat, ICE)
	_flare(c, at * Vector2(-27, 12), 15.0 + 6 * heat, TEMPER)


func _signal(c: CanvasItem, where: Vector2, radius: float, t: float, tint: Color) -> void:
	for i in 4:
		var start := i * PI * 0.5 + t * 1.6
		c.draw_arc(where, radius, start, start + 0.83, 6, Color(INK, 0.78), 2.6)
		c.draw_arc(where, radius, start, start + 0.83, 6, tint, 1.25)


func _warning(squad, c: CanvasItem, m: Dictionary, cam: Vector2, t: float) -> void:
	var target: Vector2 = (m.target - cam).round()
	var alpha := 0.52 + 0.47 * fraction
	var warning := ICE if m.brace else DANGER
	if m.pattern == "laser":
		target = (squad.beam_end(m) - cam).round()
		var start: Vector2 = m.p - cam
		start = start.move_toward(target, minf(26.0, start.distance_to(target) * 0.33))
		c.draw_line(start, target, Color(INK, 0.48), 4.0)
		c.draw_line(start, target, Color(warning, 0.09 + fraction * 0.08), 17.5)
		c.draw_dashed_line(start, target, Color(warning, alpha), 2.5, 5.5)
		c.draw_line(start, start.lerp(target, fraction), LIGHT, 0.8)
		_signal(c, target, 6.0, -t, warning)
	else:
		var ground := origin.y - cam.y - 1
		for offset in squad.QUAKES:
			if absf(m.target.x + offset - origin.x) > 168:
				continue
			var base := Vector2(target.x + offset, ground)
			c.draw_rect(Rect2(base + Vector2(-12, -57), Vector2(24, 57)), Color(warning, 0.12 + 0.25 * fraction))
			c.draw_rect(Rect2(base + Vector2(-12, -3), Vector2(24, 3)), warning)
			c.draw_rect(Rect2(base + Vector2(-12, -4), Vector2(24 * fraction, 1.0)), LIGHT)
			for i in 3:
				var y := -fposmod(t * 48 + 17 * i, 52)
				var peak := base + Vector2(0, y - 5)
				c.draw_polyline(PackedVector2Array([peak + Vector2(-4, 3), peak, peak + Vector2(4, 3)]),
					Color(LIGHT, alpha), 1.25)
	# The bright pinion in each marked plate is a real attackable point.
	for point in vents:
		var p := point - cam
		_flare(c, p, 8.2 + sin(t * 7), ICE)
		_signal(c, p, 5.6, t, ICE)
		c.draw_rect(Rect2(p.round() - Vector2.ONE, Vector2(2, 2)), Color.WHITE)
	_signal(c, head * Vector2(-26, 12) - cam, 8.0, t, ICE)
	if m.brace:
		_signal(c, squad.dive.actor - cam, 17, -t * 2.0, ICE)


func draw(squad, c: CanvasItem, t: float, m: Dictionary) -> void:
	if not squad.boss_active:
		return
	if spine.is_empty():
		pose(squad.dive, m, 0.0)
	var cam: Vector2 = squad.dive.view.cam
	var camera := Transform2D(0.0, -cam)
	_ink = Color("ffb2a4") if m.hurt > 0.09 else Color.WHITE
	var head_tint := _ink
	_ink *= Color("d9deee")
	_plates(c, camera, t)
	c.draw_set_transform(Vector2.ZERO)
	_bore(c, cam, t)
	_ink = head_tint
	_skull(c, camera, t)
	if m.after > 0:
		_impact(squad, c, m, cam)
	if m.state == "charge":
		_warning(squad, c, m, cam, t)
	if blow > 0.0:
		_flare(c, tip - cam, 19 * blow, FLAME)


static func _lance(c: CanvasItem, a: Vector2, b: Vector2, width: float, color: Color, mid := 0.25) -> void:
	if a.distance_squared_to(b) < 1 or width <= 0.01:
		return
	var center := a.lerp(b, mid)
	var normal := (b - a).normalized().orthogonal() * width
	c.draw_colored_polygon(PackedVector2Array([a, center + normal, b, center - normal]), color)


static func _salt(i: int) -> float:
	return float(absi(hash(Vector2i(1987, i))) % 1024) / 1024.0


func _bore(c: CanvasItem, cam: Vector2, t: float) -> void:
	# A dark socket and displaced flakes make the buried tail read as a
	# contact with the floor, without damaging the solid foundation.
	var at := origin - cam + Vector2(face * (86.0 + 5.0 * cos(t * 2.7)), 0)
	for i in 12:
		var dx := (i - 5.5) * 3.6
		var h := (3 + 7 * _salt(i * 7)) * (1.0 - absf(dx) / 26.0)
		var peak := at + Vector2(dx * 1.13, -h)
		var base := at + Vector2(dx, 0)
		c.draw_colored_polygon(PackedVector2Array([base + Vector2(-5, 1), peak, base + Vector2(5, 1)]), INK)
		c.draw_line(base + Vector2(-3, -0.5), peak, TEMPER if i % 4 == 0 else Color("837884"), 1.1)
	for i in 8:
		var f := fposmod(t * (1.1 + 0.3 * _salt(i)) + _salt(31 + i), 1.0)
		var v := at + Vector2((-1 if i % 2 == 0 else 1) * (7 + 13 * f), -4 * f * (1.0 - f) * (8 + _salt(9 + i) * 11))
		c.draw_rect(Rect2(v.round(), Vector2(2, 2)), Color(TEMPER if i % 3 == 0 else Color("92879b"), 1.0 - f))


func _spike(c: CanvasItem, base: Vector2, u: float, seed_id: int) -> void:
	var strength := (1.0 - _smooth(0.39, 1, u)) * _smooth(-0.085, 0.14, u)
	if strength < 0.01:
		return
	var width := 12.0 * strength
	_flare(c, base, 23.0 * strength, FLAME)
	for i in [-1, 1, 0]:
		var n := int(i) + 1 + seed_id * 5
		var rise := (56.0 if i == 0 else 24.0 + 13.0 * _salt(n)) * strength
		var foot := base + Vector2(i * width * 0.52, 0)
		var peak := foot + Vector2(i * 7, -rise)
		var right := foot + Vector2(width * 0.61, 0)
		var left := foot - Vector2(width * 0.63, 0)
		var shoulder := peak.lerp(right, 0.66)
		shoulder.x += 2 * strength
		var ridge := peak.lerp(foot, 0.83)
		ridge.x -= 1.7
		c.draw_colored_polygon(PackedVector2Array([left, peak, shoulder, right]), Color("401332"))
		c.draw_colored_polygon(PackedVector2Array([left, peak, ridge]), Color("cd342d"))
		c.draw_colored_polygon(PackedVector2Array([ridge, peak, shoulder, right]), Color("79203a"))
		c.draw_line(peak, left, TEMPER, 1.3)
		c.draw_line(peak, shoulder, FLAME, 1.5)
		_lance(c, peak, foot, 2.35 * strength, Color("ffd46c"), 0.74)
		_lance(c, peak.lerp(foot, 0.2), foot, 0.85 * strength, Color("fffcdc"), 0.71)
	for i in 13:
		var angle := -0.16 - _salt(i + seed_id * 23) * 2.8
		var end := Vector2.from_angle(angle) * (12 + _salt(i + 111) * 41)
		var scale := _smooth(-0.08, 0.35, u)
		_lance(c, base + end * scale * u, base + end * scale, (2.7 - 2.6 * u) * strength,
			Color(TEMPER if i % 3 == 0 else FLAME, strength))
		_lance(c, base + end * scale * u, base + end * scale * 0.83, 0.75 * strength, Color(LIGHT, strength))
	_lance(c, base - Vector2(47, 0), base + Vector2(43, 0), 2.3 * strength, Color(TEMPER, strength), 0.5)
	_lance(c, base - Vector2(29, 0), base + Vector2(28, 0), 1.1 * strength, Color(LIGHT, strength), 0.5)


func _impact(squad, c: CanvasItem, m: Dictionary, cam: Vector2) -> void:
	if m.pattern == "quake":
		var u := 1.0 - float(m.after) / 0.56
		for i in squad.QUAKES.size():
			var x: float = m.target.x + squad.QUAKES[i]
			if absf(x - origin.x) <= 168.0:
				_spike(c, Vector2(x, origin.y) - cam, u, i)
	elif m.pattern == "laser":
		var start := Vector2(m.anchor_x, m.anchor_y) - cam
		var finish: Vector2 = m.target - cam
		var dir := (finish - start).normalized()
		var edge := dir.orthogonal()
		var k := clampf(m.after / 0.29, 0.0, 1.0)
		var muzzle := start.lerp(finish, minf(0.52, 30.0 / maxf(1, start.distance_to(finish))))
		_lance(c, muzzle, finish + dir * 5, 5.8 * k, Color(FLAME, k), 0.58)
		_lance(c, muzzle, finish + dir * 3, 3.6 * k, Color(TEMPER, k), 0.62)
		_lance(c, muzzle, finish, 1.5 * k, Color(LIGHT, k), 0.61)
		for side in [-1, 1]:
			var at: Vector2 = muzzle + edge * (side * 10 * k)
			_lance(c, at, finish, k, Color(LIGHT, k), 0.4)
			_lance(c, at - dir * (19 + 32 * k), at, 1.3 * k, Color(TEMPER, k), 0.88)
		for i in 12:
			var v := Vector2.from_angle(i * TAU / 12 + 0.18) * (12 + 17 * _salt(i))
			_lance(c, finish + v * (1 - k), finish + v, 1.85 * k, Color(LIGHT if i % 3 == 1 else TEMPER, k))
		_flare(c, finish, 26 * k, TEMPER)
