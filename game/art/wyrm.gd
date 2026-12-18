extends RefCounted
## B014, 断层吞掘者. The simulation and the drawing share a joint chain in
## world space. The attack phase, anchor and guard live in the normal enemy
## save. This cache can be completely reconstructed after a checkpoint.

const Sheet = preload("res://game/art/wyrm_sheet.gd")
const Borer = preload("res://game/world/dive_borer.gd")
const Chain = preload("res://game/art/wyrm_chain.gd")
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
var owners := PackedInt32Array()
var hits: Array[Vector3] = []
var sections := PackedInt32Array()
var armed := 0
var _disabled := PackedByteArray()
var _current: Dictionary = {}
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


func floor_y(d) -> float:
	return d.center_of(d.cave.vault).y + 10.0


func pose(d, m: Dictionary, dt: float) -> void:
	var t: float = d.elapsed
	m.after = maxf(0.0, float(m.after) - dt)
	origin = d.center_of(d.cave.vault) + Vector2(0, 10)
	face = -1.0 if d.cave.vault.x > 0 else 1.0
	var firing: bool = m.state == "strike"
	var charging: bool = m.state == "charge"
	fraction = 1.0 if firing else (clampf(1.0 - m.timer / maxf(0.01, m.duration), 0.0, 1.0) if charging else 0.0)
	blow = clampf(m.timer / GUARD_TIME, 0.0, 1.0) if firing else 0.0
	heat = _smooth(0.02,0.76,fraction) if not firing else 0.37 + 0.63 * blow
	if not charging and not firing:
		heat = 0.37 * _smooth(0.91,1.36,m.cool)
	if not m.has("plates"):
		Chain.setup(m)
	Chain.advance(m,dt)
	Chain.place(self,m,t,dt)
	_current = m
	_disabled.resize(spine.size())
	for i in spine.size():
		var cell: Vector2i = d.tile_at(spine[i].origin)
		_disabled[i] = int(d.cave.solid(cell.x,cell.y))
	jaw = 0.038 + 0.048 * sin(t * 4.7) + heat * 0.24 - 0.17 * blow
	spin = posmod(floori(t * 31 + 26 * fraction), 16)


func section(center: Vector2) -> int:
	# Weapon contact supplies the *selected* collider centre. A nearby
	# empty point must never be upgraded into a hit on an unseen segment.
	for i in hits.size():
		var c := hits[i]
		if center.distance_squared_to(Vector2(c.x,c.y)) < 0.0001:
			return sections[i]
	return Chain.OFF


func targets(m: Dictionary, _attacker: Vector2, _ranged: bool) -> Array[Vector3]:
	var visible: Array[Vector3] = []
	for i in hits.size():
		if sections[i]>=0 and m.plates[sections[i]]<=0:
			continue
		visible.append(hits[i])
	return visible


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
		if _disabled[j] or _current.plates[owners[j]]<=0: continue
		var leg := _local(8, 11, 0.44 + 0.13 * sin(t * 4.6 - j * 0.84), 0.72, 0.92)
		_part(c, "farLeg", camera * spine[j] * leg)
	for j in range(spine.size() - 1, -1, -1):
		if _disabled[j] or _current.plates[owners[j]]<=0: continue
		var joint := camera * spine[j]
		_part(c, "trunk", joint)
		_part(c, "heatrib", joint, heat)
	for j in range(spine.size() - 1, -1, -1):
		if _disabled[j] or _current.plates[owners[j]]<=0: continue
		var joint := camera * spine[j]
		var ripple := t * 4.6 - j * 0.84
		var femur := joint * _local(-7, 12, 0.025 + 0.28 * sin(ripple), 1.0, 1.03 + 0.095 * cos(ripple))
		_part(c, "femur", femur)
		_part(c, "fang", femur * _local(-12, 34, 0.17 + 0.29 * cos(ripple + 0.3), 0.93, 1.04))
		var lift := heat * (0.88 + 0.1 * cos(ripple))
		var shield := joint * _local(-3 * lift, -2 - 13 * lift, 0.04 * sin(ripple) - 0.06 * lift)
		var key := owners[j]
		var old_ink := _ink
		var condition := float(_current.plates[key])/maxf(1.0,_current.plate_hp)
		_ink = _ink.lerp(Color("da7552"),0.65*(1.0-condition))
		if _current.flares[key]>0.0: _ink=Color(1.75,1.44,1.21)
		_part(c, "cap" + ("1" if j % 5 == 0 else ("2" if j % 2 == 1 else "0")), shield)
		_part(c, "liner", shield, maxf(heat,1.0-condition))
		_ink = old_ink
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
	if m.pattern=="bore":
		pass
	elif m.pattern == "laser":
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
		if section(point)<0 or not squad._target_visible(m,point): continue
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
	_joints(squad,c,m,cam,t)
	_ink = head_tint
	_skull(c, camera, t)
	if m.after > 0:
		_impact(squad, c, m, cam)
	if m.state == "charge":
		_warning(squad, c, m, cam, t)
	if m.get("roving",false):
		Borer.draw(c,self,m,cam,t)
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


func _joints(squad, c: CanvasItem, m: Dictionary, cam: Vector2, t: float) -> void:
	for j in range(1,spine.size(),Chain.BONES):
		var key := owners[j]
		if _disabled[j] or m.plates[key]<=0: continue
		var point := spine[j]*Vector2(-7,13)
		var p := point-cam
		if section(point)!=key: continue
		var available: bool = squad._target_visible(m,point)
		var condition := float(m.plates[key])/maxf(1.0,m.plate_hp)
		var lit := ICE if available else Color("827072")
		var flash := clampf(m.flares[key]*5.5,0.0,1.0)
		var color := TEMPER.lerp(lit,0.45+0.55*heat) if available else lit
		c.draw_circle(p,5.1,INK)
		c.draw_circle(p,3.5,color.darkened(0.36))
		c.draw_arc(p,5.1,-PI/2,-PI/2+TAU*maxf(0.01,condition),19,color,1.5)
		c.draw_rect(Rect2(p.round()-Vector2.ONE*1.5,Vector2.ONE*3),LIGHT if available else INK)
		if flash>0.0:
			_flare(c,p,9+12*flash,FLAME)
			c.draw_arc(p,8+7*(1-flash),0,TAU,20,Color(LIGHT,flash),1.4)
		if condition<0.65:
			for k in 3:
				var angle := 2.1*k+0.36*sin(t*12+key)
				var q := p+Vector2.from_angle(angle)*10
				c.draw_line(p.lerp(q,0.42),q,INK,1.8)
				c.draw_line(q,q+Vector2.UP*2.1,FLAME,1.1)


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
