extends RefCounted
## B014, 断层吞掘者. The simulation and the drawing share a joint chain in
## world space. The attack phase, anchor and guard live in the normal enemy
## save. This cache can be completely reconstructed after a checkpoint.

const Rig = preload("res://game/world/warden_rig.gd")
const Borer = preload("res://game/world/dive_borer.gd")
const Motion=preload("res://game/art/wyrm_motion.gd")
const Breach=preload("res://game/art/wyrm_reel.gd")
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
	blow = clampf(1.0 - Breach.clock(m) / GUARD_TIME, 0.0, 1.0) if firing and not m.has("crush") else 0.0
	heat = _smooth(0.02,0.76,fraction) if not firing else 0.37 + 0.63 * blow
	if not charging and not firing:
		heat = 0.37 * _smooth(0.91,1.36,m.cool)
	if m.has("crush"):
		var load:=smoothstep(0.,m.crush.hit,m.crush.clock)
		heat=.23+.77*load
		fraction=load
		blow=load*(1.-smoothstep(m.crush.hit,m.crush.hit+.29,m.crush.clock))
	if not m.has("plates"):
		Chain.setup(m)
	Chain.advance(m,dt)
	Chain.place(self,m,t,dt)
	Breach.advance(m,dt)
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


static func _flare(c: CanvasItem, p: Vector2, radius: float, color: Color) -> void:
	c.draw_circle(p, radius, Color(color, 0.09))
	c.draw_circle(p, radius * 0.62, Color(color, 0.17))
	c.draw_circle(p, radius * 0.27, Color(color, 0.26))


func _plates(c: CanvasItem, camera: Transform2D, t: float) -> void:
	Motion.paint(self,c,camera,t)


func _skull(c: CanvasItem, camera: Transform2D, t: float) -> void:
	draw_cranium(c, camera * head, t, jaw, heat, spin, _ink)


## Match the tip of the screw to the final inscribed collision circle.
## The mandible, hydraulic hinge and heat vents ride the skull independently.
static func cranium_bones(at: Transform2D, gap: float, pressure: float, turn: float) -> Array[Transform2D]:
	var r := Rig.rig(14)
	var rotor := turn * TAU / 16.
	var root := at.scaled_local(Vector2(-1, 1) / Chain.HEAD)
	return Rig.transforms(r, {
		"drill":[.004*sin(rotor),.34*cos(rotor),0.,1.,1.+.04*cos(rotor)],
		"hinge":-.52*gap, "jaw":-.56*gap, "brow":.063*pressure,
		"vent":[0.,1.5*pressure,.74*pressure], "cowl":[-.03*pressure,0.,-2.3*pressure]
	}, root)


static func draw_cranium(c: CanvasItem, at: Transform2D, t: float, gap: float,
		pressure: float, turn: float, ink: Color) -> void:
	var r := Rig.rig(14)
	var rotor := turn * TAU / 16.
	var bones := cranium_bones(at, gap, pressure, turn)
	c.draw_set_transform(Vector2.ZERO)
	Rig.paint_layers(c,14,r,bones,{"turn":turn},t,ink)
	_flare(c, at * Vector2(86,-53), 5. + 3.*pressure, ICE)
	_flare(c, at * Vector2(101,-3), 8. + 8.*pressure, FLAME)
	# Speculars follow each helix. Only the front half-turn is visible.
	for k in 5:
		var phi := rotor + 1.32*k
		if cos(phi) <= 0.: continue
		var x := 163. + 29.*k
		var y := -19. + (32. - 6.*k)*sin(phi)
		var p := at * Vector2(x,y)
		c.draw_line(p, at * Vector2(x+9.,y+4.), Color(LIGHT,cos(phi)),1.)
	if pressure > .14:
		for k in 5:
			var u := fposmod(t*2.8 + k*.2,1.)
			var off := Vector2(-26.-10.*k, -59.-u*76.)
			var p := at * (off + Vector2(sin(k+t*6.)*9.,0))
			c.draw_rect(Rect2(p,Vector2(1.2,1.7)),Color(TEMPER,pressure*(1.-u)))


func _rev(c: CanvasItem, cam: Vector2, t: float) -> void:
	var axis:=head.x.normalized()
	var q:=smoothstep(.06,.94,fraction)
	_flare(c,tip-cam,7.+q*11.,FLAME)
	for j in 16:
		var age:=fposmod(t*3.7+.618*j,1.)
		var side:=1. if j%2==0 else -1.
		var p:=tip-cam-axis*(21.+age*26.)+axis.orthogonal()*side*(8.+age*(j%4+1.)*4.)
		var fume:=axis*age*9.-axis.orthogonal()*side*3.
		c.draw_line(p,p+fume,Color(FLAME,(1.-age)*q),2.)
	for vent in vents:
		if section(vent)>=0:_flare(c,vent-cam,4.5+q*(2.+sin(t*19.)),ICE)


func draw(squad, c: CanvasItem, t: float, m: Dictionary) -> void:
	if not squad.boss_active and not m.has("field_boss"):
		return
	if spine.is_empty():
		pose(squad.dive, m, 0.0)
	var cam: Vector2 = squad.dive.view.cam
	var camera := Transform2D(0.0, -cam)
	_ink = Color("ffb2a4") if m.hurt > 0.09 else Color.WHITE
	var head_tint := _ink
	_ink *= Color("d9deee")
	var shot:=Breach.take(m)
	if not shot.is_empty():Breach.body(self,c,camera,shot,t)
	else:_plates(c, camera, t)
	c.draw_set_transform(Vector2.ZERO)
	_joints(squad,c,m,cam,t)
	_ink = head_tint
	if not shot.is_empty():Breach.head(self,c,camera,shot,head_tint)
	else:_skull(c, camera, t)
	if m.after > 0:
		_impact(squad, c, m, cam)
	if m.state == "charge":
		_rev(c, cam, t)
	if m.get("roving",false):
		if m.pattern=="fault":Borer.Fault.draw(squad,c,self,m,cam,t)
		else:Borer.draw(c,self,m,cam,t)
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
		var condition:=float(m.plates[key])/maxf(1.0,m.plate_hp)
		var lit := ICE if available else Color("827072")
		var flash := clampf(m.flares[key]*5.5,0.0,1.0)
		var color := TEMPER.lerp(lit,0.45+0.55*heat) if available else lit
		var radius:=4.8-.18*key+.3*sin(t*4.0+key)
		var sides:=4+key%3
		var ring:=PackedVector2Array()
		for s in sides+1:ring.append(p+Vector2.from_angle(-PI/2+TAU*s/sides)*radius)
		c.draw_colored_polygon(ring.slice(0,sides),color.darkened(.57))
		c.draw_polyline(ring,INK,2.2)
		c.draw_polyline(ring,color,1.14)
		c.draw_rect(Rect2(p.round()-Vector2(1,2),Vector2(2,4)),LIGHT if available else INK)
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
