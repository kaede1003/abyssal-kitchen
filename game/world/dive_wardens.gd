extends RefCounted
## B001…B013, B015 and B016. Every volley consists of locked world-space
## capsules. Preview, breakable cover, animation and hurt tests all use
## these same capsules. One impact per volley, even across a save.
const Records = preload("res://game/field/records.gd")
const Shell = preload("res://game/world/dive_resonance.gd")
const Wake = preload("res://game/world/warden_wake.gd")
const Pursuit = preload("res://game/world/warden_pursuit.gd")
const District = preload("res://game/world/district_ward.gd")
const Stage = preload("res://game/world/warden_stage.gd")
const PATTERNS := ["", "tongue", "roll", "dunes", "vine", "drip", "surf", "spores", "prism",
	"undertow", "chord", "eclipse", "ferry", "pole", "", "smelter", "chime"]
const ADVICE := [
	"",
	"收绳避开长舌，灯灭前射击灯囊。后半场还有落菇。",
	"收绳越过滚甲。半血后的第一发普通脉冲会被弹开，等它蓄力。",
	"两股沙幕依次合拢。攀绳躲出沙面，留意反向的第二道。",
	"离开果锤的扇面，向上收绳。藤条落空会暂时缠住。",
	"观察石角的滴水顺序，在落点间横移。后半场从另一边开始。",
	"收绳躲过浪尖。退潮后的幼螺会倒游回来。",
	"上喷躲过孢子层。伞脊第三次鼓起后气流反转。",
	"留意真身的白气。霜线从两面冰镜交叉，扭开第一道后继续移动。",
	"吸水时收绳离开鳃口。避开吐息后立刻反击。",
	"晶翼亮起三次。穿过折射线之间的空隙，别追着反射点跑。",
	"两条影子的交点会引发月蚀。离开暗月，留意半血后的背袭。",
	"毒潮漫过地板，发光的骨筏中间安全。也能收绳攀高。",
	"红极排斥，蓝极吸引。上喷抵消磁力，横移躲开雷柱。",
	"",
	"炉闸开启前收绳离开地板。熔浪逐次抬高，白热阀门容易击穿。",
	"钟环依次标出旧落点，钟响前离开光圈。半血后按逆序引爆。",
]
const PIVOT := [0, 0, 1, 1, 0, -1, 0, 0, 2, 1, 2, 1, 1, 1, 0, 1, 2]
var id: String
var no: int
var profile: Dictionary
var origin := Vector2.ZERO
var face := 1.0
var fraction := 0.0
var lash := PackedVector2Array()
var vents := PackedVector2Array()
var _stage = Stage.new()


static func supported(key: String) -> bool:
	if key.length() != 4 or key[0] != "B":
		return false
	var number := int(key.substr(1))
	return number >= 1 and number <= 16 and number != 14 and "B%03d" % number == key


func _init(key: String) -> void:
	id = key
	no = int(key.substr(1))
	profile = Records.row(id)


func title() -> String:
	return profile.name


func advice() -> String:
	return ADVICE[no] + District.advice() + "\n蓄力时脉冲三倍，热能刃双倍。临击挥刃可格挡。"


func health(multiplier: float) -> int:
	# Keep a whole fight possible with both starting weapons. Atlas health
	# is expressed in collection design units, not actual weapon damage.
	return roundi((350.0 + float(profile.tier) * 22 + sqrt(float(profile.hp)) * 0.75) * multiplier)


func configure(m: Dictionary) -> void:
	m.merge({"warden": id, "lanes": [], "fired": 0, "grazed": false, "window": 0.0,
		"counter": 0.0, "rebound": false, "echoes": [], "phase2": false,
		"flow": 1, "safe_x": 0.0, "anchor_x": m.p.x, "anchor_y": m.p.y,
		"brace": false, "after": 0.0})


func floor_y(d) -> float:
	return d.center_of(d.cave.vault).y + 10.0


func pose(d, m: Dictionary, dt: float) -> void:
	origin = d.center_of(d.cave.vault) + Vector2(0, 10)
	face = -1.0 if d.cave.vault.x > 0 else 1.0
	if m.get("ward_flip",false): face*=-1.0
	m.counter = maxf(0, float(m.counter) - dt)
	m.after = maxf(0, float(m.after) - dt)
	var active: bool = m.state == "charge" or m.state == "strike"
	fraction = (clampf(1.0 - m.timer / maxf(0.01, m.duration), 0.0, 1.0)
		if m.state == "charge" else (1.0 if m.state == "strike" else 0.0))
	if active:
		m.p = Vector2(m.anchor_x, m.anchor_y)
		if no == 11: face = signf(origin.x - m.anchor_x)
		if no == 2 and m.has("hunt_form"): face = m.hunt_face
		if m.state == "strike":
			var s := clampf(1.0 - m.timer / maxf(m.window, 0.01), 0.0, 1.0)
			var swing := sin(s * PI)
			match no:
				2: m.p += Vector2(84 * face, 2) * swing
				4: m.p += Vector2(23 * face, -7) * swing
				5, 7: m.p.y -= swing * 15
				6, 8: m.p += Vector2(-14 * face, -11) * swing
				9: m.p += Vector2(-face * sin(s * TAU) * 14, -swing * 3)
				10: m.p.y -= swing * 17
				12: m.p.x += 21 * swing * m.flow
				13: m.p += Vector2(17 * face * m.flow, -9) * swing
				15: m.p.y += 4 * swing
			if m.has("fury"):
				m.p=Vector2(m.anchor_x,m.anchor_y)+District.recoil(m,face,s)
		Pursuit.action(self,d,m)
	elif m.has("gate_pool") and m.wake:
		Pursuit.idle(self,d,m,dt)
	else:
		if no == 11 and m.hp * 2 <= m.total and int(m.round) % 2 == 1:
			face *= -1
		var t: float = d.elapsed
		var hover := int(PIVOT[no])
		var reach := 66 + (15+4*hover) * cos(2.7 * t + no)
		var y := 53.0 + hover * 8 + (3 + 5 * hover) * sin(t * 2.8 + 0.13 * no)
		if m.counter > 0.0:
			y -= 7 * minf(1.0, m.counter * 4)
		m.p = origin + Vector2(-face * reach, -y)
	if m.state=="rebound":
		m.p=Shell.rebounding(m,origin)
	var core := Vector2(m.p) + Vector2(face * 13, 3)
	var claw := Vector2(m.p) + Vector2(face * 33, 23)
	vents = PackedVector2Array([core, claw, Vector2(m.p) + Vector2(0, -27)])
	lash.clear()
	if active:
		var part: float = 1.0 if m.state=="charge" else clampf(m.timer/maxf(0.01,m.window),0,1)
		var end := claw.lerp(origin+Vector2(-face*26,-24),part)
		if m.get("hunt_move","")!="":
			end = claw + claw.direction_to(m.target) * minf(25,claw.distance_to(m.target))*part
		for i in 6:
			var u:=i/5.0
			lash.append(claw.lerp(end,u)+Vector2(0,4.0*sin(u*PI)*sin(d.elapsed*6)))


func targets(m: Dictionary, _attacker: Vector2, _ranged: bool) -> Array[Vector3]:
	var list: Array[Vector3] = [Vector3(m.p.x,m.p.y,25.0)]
	if vents.is_empty(): return list
	list.append(Vector3(vents[1].x,vents[1].y,10.0))
	if m.state in ["charge","strike"]:
		# The forward weapon is a five-link chain. Follow the exact painted
		# links, including its withdrawal, with no invisible melee extension.
		for i in range(1,lash.size()):
			list.append(Vector3(lash[i].x,lash[i].y,5 if i==5 else 3))
	if m.state == "charge" or m.counter > 0:
		list.append(Vector3(vents[2].x,vents[2].y,11.0))
	return list


func reflect(f, m: Dictionary, pulse: bool) -> bool:
	if no != 2 or not pulse or m.hp * 2 > m.total or m.rebound:
		return false
	if m.state == "charge" or m.counter > 0.0:
		return false
	m.rebound = true
	var at: Vector2 = m.p + Vector2(0, -26)
	f.dive.view.beam(at, at + Vector2(face * 60, -34), Color("c9f8ff"), 1.3, 0.22)
	f.dive.hud.float_text(at, "弹开", Color("90e6ff"))
	Sound.fx("hit")
	return true


func _cap(m: Dictionary, a: Vector2, b: Vector2, radius: float, delay: float, shape: String) -> void:
	# JSON-friendly coordinates, with seconds measured from the first hit.
	m.lanes.append({"x": a.x, "y": a.y, "u": b.x, "v": b.y, "r": radius, "delay": delay, "shape": shape})
	m.window = maxf(m.window, delay + 0.36)


func _drop(m: Dictionary, x: float, end_y: float, r: float, delay: float, shape: String) -> void:
	var b := Vector2(clampf(x, origin.x - 163, origin.x + 163), end_y)
	_cap(m, Vector2(b.x, origin.y - 151), b, r, delay, shape)


func prepare(f, m: Dictionary) -> void:
	var d = f.dive
	m.pattern = PATTERNS[no]
	m.lanes = []
	m.fired = 0
	m.grazed = false
	m.counter = 0.0
	m.window = 0.0
	m.phase2 = m.hp * 2 <= m.total
	m.flow = 1 if int(m.round) % 2 == 0 else -1
	m.round = int(m.round) + 1
	m.duration = maxf(0.68, float(profile.warn) * (0.89 if m.phase2 else 1.0) / float(m.get("attack_speed",1.0)))
	m.timer = m.duration
	Pursuit.lock(self,m)
	if District.prepare(self,f,m) or Pursuit.prepare(self,f,m):
		Sound.fx("charge")
		return
	var dir := float(m.flow) * face
	var a: Vector2 = m.p
	var p: Vector2 = d.actor
	var x := clampf(p.x, origin.x - 143, origin.x + 143)
	var y := clampf(p.y, origin.y - 126, origin.y - 14)
	var floor_line := origin.y - 9
	var high := origin.y - 139
	var side := 1.0 if x > a.x else -1.0
	var far := origin.x + side * 162
	var near := origin.x - side * 162
	var reverse := -1.0 if m.phase2 else 1.0
	match no:
		1: # A hooked tongue, then the lights release spores.
			var mouth := a + Vector2(face * 13, 28)
			var ray := mouth.direction_to(p)
			if ray.is_zero_approx(): ray = Vector2(face, 0)
			_cap(m, mouth, p + ray * 33, 13, 0, "tongue")
			if m.phase2:
				for i in [-1, 1]: _drop(m, x + i * 51, floor_line, 12, 0.32, "cap")
		2: # The shell rolls through the low corridor in three passes.
			for i in 3:
				var edge := lerpf(a.x, far, i / 3.0)
				_cap(m, Vector2(edge, floor_line - 12), Vector2(lerpf(a.x, far, (i + 1) / 3.0), floor_line - 12), 22, i * 0.12, "roll")
			if m.phase2:
				_cap(m, Vector2(far, floor_line - 3), Vector2(a.x, floor_line - 3), 15, 0.53, "rock")
		3: # Twin sand fronts. The opening reverses below half health.
			for i in 2:
				var sign_dir := reverse * dir * (1 - 2 * i)
				var start := Vector2(x + 82 * sign_dir, floor_line - 21)
				_cap(m, start, Vector2(x - 5 * sign_dir, floor_line - 21), 24, 0.29 * i, "sand")
			if m.phase2: _cap(m, Vector2(x, floor_line), Vector2(x, floor_line - 61), 14, 0.54, "sand")
		4: # The flowering vines unfurl around one committed bearing.
			var root := a + Vector2(0, -15)
			var axis := (p - root).angle()
			for j in [0, -1, 1]:
				var tip := root + Vector2.from_angle(axis + j * 0.37 * dir) * minf(186, root.distance_to(p) + 48)
				_cap(m, root, tip, 11, 0 if j == 0 else (0.16 if j < 0 else 0.29), "vine")
			if m.phase2: _cap(m, p, p, 28, 0.55, "berry")
		5: # Drops resolve in the same order as the dragon's horns.
			var offsets := [0, 42, -42, 82] if m.phase2 else [0, 48, -48]
			for i in offsets.size():
				_drop(m, x + offsets[i] * reverse * dir, floor_line, 12, 0.19 * i, "drip")
		6: # Low surf and a delayed returning shell.
			_cap(m, Vector2(a.x, floor_line - 13), Vector2(far, floor_line - 13), 19, 0, "surf")
			_cap(m, Vector2(far, floor_line - 44), Vector2(x - side * 26, floor_line - 44), 12, 0.37, "shell")
			if m.phase2: _cap(m, Vector2(far, floor_line - 8), Vector2(near, floor_line - 8), 15, 0.58, "shell")
		7: # Dragging or locking the winch resists the spore updraft.
			_cap(m, Vector2(a.x, floor_line - 9), Vector2(far, floor_line - 9), 18, 0, "spore")
			if m.phase2 or m.flow < 0:
				_cap(m, Vector2(far, floor_line - 51), Vector2(near, floor_line - 51), 11, 0.43, "spore")
		8: # The second reflection is fixed before the first ray fires.
			for i in 2:
				var mirror := Vector2(origin.x + dir * 137 * (1 - 2 * i), high + 17 * i)
				_cap(m, mirror, p + mirror.direction_to(p) * 22, 10, i * 0.28, "frost")
			if m.phase2: _cap(m, Vector2(x - 42, floor_line), Vector2(x + 42, floor_line), 13, 0.48, "shard")
		9: # Inhale followed by a narrow exhalation.
			var mouth := a + Vector2(face * 14, 11)
			_cap(m, mouth, p + mouth.direction_to(p) * 26, 18, 0, "suction")
			_cap(m, mouth, Vector2(far, y - 14 * dir), 12, 0.33, "spray")
			if m.phase2: _drop(m, x - dir * 35, floor_line, 15, 0.6, "rock")
		10: # Three linked, ordered reflections.
			var jewel := Vector2(far, high + 32)
			var apex := Vector2(near, high + 11)
			var joint := Vector2(x, y)
			_cap(m, a, joint, 10, 0, "chord")
			_cap(m, joint, jewel, 10, 0.17, "chord")
			_cap(m, jewel, apex, 9, 0.34, "chord")
			if m.phase2: _cap(m, apex, Vector2(x, floor_line), 10, 0.53, "chord")
		11: # The two shadows meet, and later swap sides.
			_cap(m, Vector2(x, y), Vector2(x, y), 29, 0, "eclipse")
			_cap(m, Vector2(x + 77 * dir, floor_line), Vector2(x, y), 10, 0.24, "shadow")
			if m.phase2: _cap(m, Vector2(x - 77 * dir, floor_line), Vector2(x, y), 10, 0.45, "shadow")
		12: # Two low toxin fields, with a physical gap around an empty raft.
			m.safe_x = clampf(x + dir * 70, origin.x - 98, origin.x + 98)
			if absf(m.safe_x - x) < 50: m.safe_x = x - dir * 70
			var middle := floor_line - (21 if m.phase2 else 15)
			_cap(m, Vector2(m.safe_x - 49, middle), Vector2(origin.x - 163, middle), 23, 0, "poison")
			_cap(m, Vector2(m.safe_x + 49, middle), Vector2(origin.x + 163, middle), 23, 0, "poison")
			if m.phase2: _drop(m, x, floor_line, 9, 0.44, "bone")
		13: # The polarity flips each cast, reversing knockback.
			_drop(m, x, floor_line, 15, 0, "bolt")
			_drop(m, x + dir * 53, floor_line, 10, 0.31, "bolt")
			if m.phase2: _drop(m, x - dir * 53, floor_line, 10, 0.57, "bolt")
		15: # The melt line advances by steps, then vents and resets.
			var level := (int(m.round) - 1) % 3 + (1 if m.phase2 else 0)
			var middle := floor_line - (11 + level * 6)
			_cap(m, Vector2(origin.x, middle), Vector2(near, middle), 17 + level * 6, 0, "magma")
			_cap(m, Vector2(origin.x, middle), Vector2(far, middle), 17 + level * 6, 0, "magma")
			if m.phase2: _drop(m, x, floor_line, 11, 0.52, "cinder")
		16: # Delayed clock strikes remain at historical positions after a save.
			m.echoes.push_front([p.x, p.y])
			if m.echoes.size() > 3: m.echoes.pop_back()
			var trail: Array = m.echoes.duplicate()
			if m.phase2: trail.reverse()
			for i in trail.size():
				var mark := Vector2(trail[i][0], trail[i][1])
				_cap(m, mark, mark, 24, i * 0.27, "clock")
			if trail.size() < 2: _cap(m, p + Vector2(dir * 55, -36), p + Vector2(dir * 55, -36), 18, 0.42, "clock")
	Sound.fx("charge")


func capsule(f, lane: Dictionary) -> Array[Vector2]:
	var a := Vector2(lane.x, lane.y)
	var b := Vector2(lane.u, lane.v)
	if a.distance_squared_to(b) > 0.01:
		b = f._trace(a, b - a, a.distance_to(b))
	return [a, b]


func _support(f, lane: Dictionary, segment: Array[Vector2]) -> Vector2i:
	var axis := Vector2(lane.u - lane.x, lane.v - lane.y).normalized()
	return f._support_at(segment[1], axis)


func supports(f, m: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for lane in m.lanes:
		var cell := _support(f, lane, capsule(f, lane))
		if cell != f.dive.NONE and not result.has(cell):
			result.append(cell)
	return result


func strike(f, m: Dictionary) -> void:
	m.state = "strike"
	m.timer = float(m.window)
	m.after = m.window
	f.dive.view.quake(2.8 if no in [2, 3, 15] else 1.6)
	Sound.fx("blast")
	resolve(f, m)


func _knock(d, m: Dictionary, source: Vector2) -> void:
	var toward := signf(m.p.x - d.actor.x)
	match no:
		1:
			d.vel = Vector2(toward * 186, -61)
		2, 3:
			d.vel = Vector2(-toward * 166, -91)
		6, 12, 15:
			d.vel = Vector2(signf(d.actor.x - source.x) * 147, -118)
		7:
			d.vel.y = -188 if m.flow == 1 else 156
		9:
			d.vel = Vector2(toward * 190, -96)
		13:
			d.vel = Vector2(toward * m.flow * 211, -91)


func resolve(f, m: Dictionary) -> void:
	var d = f.dive
	var time := float(m.window) - float(m.timer)
	var pending: Array[Vector2i] = []
	for i in m.lanes.size():
		var lane: Dictionary = m.lanes[i]
		if m.fired & (1 << i) or time + 0.0001 < float(lane.delay):
			continue
		m.fired |= 1 << i
		var points := capsule(f, lane)
		var a := points[0]
		var b := points[1]
		# Retain the absorbed end of a cast even if its cover now breaks.
		lane.u = b.x
		lane.v = b.y
		var nearest := a if a.distance_squared_to(b) < 0.01 else Geometry2D.get_closest_point_to_segment(d.actor, a, b)
		var hits: bool = d.actor.distance_to(nearest) <= lane.r and f._visible(nearest, d.actor)
		if no in [7, 13] and d.suspended and d.actor.y < origin.y - 45:
			hits = false
		if hits and not m.grazed and not m.brace:
			m.grazed = true
			var damage: float = clampf(16.0 + float(profile.dmg) * 0.34, 20, 38) * f._difficulty * m.get("damage_scale",1.0)
			var before: float = d.hp
			d.hurt(roundf(damage), a, "遭遇" + title())
			if d.hp < before:
				_knock(d, m, a)
		preload("res://game/art/impact_art.gd").slam(d.view,no,a,b,m.phase2,i>0)
		d.view.burst(b, _stage.tint(no), 11, 56)
		var cell := _support(f, lane, points)
		if cell != d.NONE and not pending.has(cell):
			pending.append(cell)
	# All simultaneously marked rays test the same intact cover.
	for next in pending:
		d.break_support(next)


func finish(f, m: Dictionary) -> void:
	if not m.grazed:
		m.counter = 1.2 if no in [4, 5, 9, 16] else 0.88
		if m.has("fury"):
			m.counter = 1.38
			f.dive.view.burst(m.p,Color("82ffe3"),11,61)
		f.dive.view.ring(m.p, Color("82ffe3"), 34, 0.34)
		if no == 16 and m.phase2:
			# Evading all marked echoes returns a pulse to the clock.
			f.dive.view.beam(m.target, m.p, Color("ffc668"), 1.4, 0.22)
	Pursuit.finish(f,m)
	m.lanes = []


func draw(f, c: CanvasItem, t: float, m: Dictionary) -> void:
	Wake.draw(self,f,c,t,m)
	_stage.draw(self, f, c, t, m)
	District.draw(c,m,m.p-f.dive.view.cam,t)
