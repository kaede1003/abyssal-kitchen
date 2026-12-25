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
	const Stage = preload("res://game/world/warden_stage.gd")
	Stage.halo(c, p, radius * 1.15, color, 0.56)
	Stage.halo(c, p, radius * 0.48, LIGHT, 0.36)


func _plates(c: CanvasItem, camera:Transform2D, t: float) -> void:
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
	const Stage = preload("res://game/world/warden_stage.gd")
	var r := Rig.rig(14)
	var rotor := turn * TAU / 16.
	var bones := cranium_bones(at, gap, pressure, turn)
	c.draw_set_transform(Vector2.ZERO)
	Rig.paint_layers(c,14,r,bones,{"turn":turn},t,ink)
	_flare(c, at * Vector2(86,-53), 6. + 3.*pressure, ICE)
	_flare(c, at * Vector2(101,-3), 9. + 8.*pressure, FLAME)
	# Specular glints follow each helix using formal starburst sprites.
	for k in 5:
		var phi := rotor + 1.32*k
		if cos(phi) <= 0.: continue
		var x := 163. + 29.*k
		var y := -19. + (32. - 6.*k)*sin(phi)
		var p := at * Vector2(x,y)
		Stage.draw_sprite(c, Stage.VFX_DIR + "vfx_impact_starburst.png", p, Vector2.ONE * (6.0 + 4.0 * cos(phi)), t * 3.0 + k, Color(LIGHT, cos(phi) * 0.78))
	if pressure > .14:
		for k in 5:
			var u := fposmod(t*2.8 + k*.2,1.)
			var off := Vector2(-26.-10.*k, -59.-u*76.)
			var p := at * (off + Vector2(sin(k+t*6.)*9.,0))
			Stage.halo(c, p, 3.2 * (1.0 - u * 0.4), TEMPER, pressure * (1.0 - u))


func _rev(c: CanvasItem, cam: Vector2, t: float) -> void:
	const Stage = preload("res://game/world/warden_stage.gd")
	var axis:=head.x.normalized()
	var q:=smoothstep(.06,.94,fraction)
	_flare(c,tip-cam,8.+q*12.,FLAME)
	Stage.draw_sprite(c, Stage.VFX_DIR + "boss_drill_shockcone.png", tip - cam - axis * 20.0, Vector2(56.0, 44.0) * (0.65 + 0.35 * q), axis.angle(), Color(TEMPER.lerp(LIGHT, 0.3), 0.55 * q))
	for j in 6:
		var age:=fposmod(t*2.9+.37*j,1.)
		var side:=1. if j%2==0 else -1.
		var p:=tip-cam-axis*(18.+age*34.)+axis.orthogonal()*side*(8.+age*(j%3+1.)*6.)
		Stage.draw_sprite(c, Stage.VFX_DIR + "vfx_smoke_cloud_%d.png" % (j % 3), p, Vector2.ONE * (14.0 + age * 18.0), t + j, Color(FLAME.lerp(Color("452822"), age), 0.48 * (1.0 - age) * q))
	for vent in vents:
		if section(vent)>=0:_flare(c,vent-cam,5.0+q*(2.5+sin(t*19.)),ICE)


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


static func _salt(i: int) -> float:
	return float(absi(hash(Vector2i(1987, i))) % 1024) / 1024.0


func _joints(squad, c: CanvasItem, m: Dictionary, cam: Vector2, t: float) -> void:
	const Stage = preload("res://game/world/warden_stage.gd")
	for j in range(1,spine.size(),Chain.BONES):
		var key := owners[j]
		if _disabled[j] or m.plates[key]<=0: continue
		var point := spine[j]*Vector2(-7,13)
		var p := point-cam
		if section(point)!=key: continue
		var available: bool = squad._target_visible(m,point)
		var condition:=float(m.plates[key])/maxf(1.0,m.plate_hp)
		var flash := clampf(m.flares[key]*5.5,0.0,1.0)
		var node_name := "boss_reactor_node_cracked.png" if condition < 0.65 else ("boss_reactor_node_lit.png" if available else "boss_reactor_node_dim.png")
		var pulse := 1.0 + 0.08 * sin(t * 4.5 + key)
		var sz := Vector2.ONE * (15.5 - 0.35 * key) * pulse
		var rot := spine[j].x.angle()
		if available:
			Stage.halo(c, p, sz.x * 0.92, ICE.lerp(TEMPER, 0.45 * heat), 0.38 + 0.25 * heat)
		Stage.draw_sprite(c, Stage.VFX_DIR + node_name, p, sz, rot, Color(1.0, 1.0, 1.0, 0.98 if available else 0.78))
		if flash > 0.0:
			_flare(c, p, 10.0 + 14.0 * flash, FLAME)
			Stage.draw_sprite(c, Stage.VFX_DIR + "vfx_impact_starburst.png", p, Vector2.ONE * (18.0 + 16.0 * flash), t * 5.0 + key, Color(LIGHT, flash))
			Stage.draw_sprite(c, Stage.VFX_DIR + "vfx_shockwave_ring.png", p, Vector2.ONE * (16.0 + 18.0 * (1.0 - flash)), rot, Color(LIGHT, flash * 0.85))


func _spike(c: CanvasItem, base: Vector2, u: float, seed_id: int) -> void:
	const Stage = preload("res://game/world/warden_stage.gd")
	var strength := (1.0 - _smooth(0.45, 1.0, u)) * _smooth(-0.085, 0.14, u)
	if strength < 0.01:
		return
	var col_idx := posmod(floori(u * 9.0) + seed_id, 3)
	_flare(c, base + Vector2(0.0, -4.0), 26.0 * strength, FLAME)
	# Layered ground fissure crater anchored at base.
	Stage.draw_sprite(c, Stage.VFX_DIR + "boss_fissure_vent.png", base + Vector2(0.0, 4.0), Vector2(68.0, 26.0) * (0.7 + 0.3 * strength), 0.0, Color(1.0, 0.95, 0.88, clampf(strength * 1.15, 0.0, 1.0)))
	# Rising billowing smoke clouds behind magma plume.
	for i in 3:
		var su := clampf(u * 1.25 - float(i) * 0.12, 0.0, 1.0)
		var sp := base + Vector2((float(i) - 1.0) * (12.0 + su * 10.0), -10.0 - su * (36.0 + float(i) * 8.0))
		Stage.draw_sprite(c, Stage.VFX_DIR + "vfx_smoke_cloud_%d.png" % ((i + seed_id) % 3), sp, Vector2.ONE * (22.0 + su * 24.0), su * 2.0 + i, Color(Color("5d352d").lerp(FLAME, 0.45 * (1.0 - su)), 0.56 * strength * (1.0 - su * 0.45)))
	# Animated magma eruption column anchored bottom-center at base.
	var col_h := (62.0 + 18.0 * _salt(seed_id + 7)) * strength
	var col_w := (46.0 + 10.0 * _salt(seed_id + 13)) * (0.8 + 0.25 * strength)
	Stage.draw_sprite(c, Stage.VFX_DIR + "boss_magma_eruption_%d.png" % col_idx, base + Vector2(0.0, 4.0), Vector2(col_w, col_h), 0.0, Color(1.0, 0.96, 0.90, clampf(strength * 1.1, 0.0, 1.0)), Vector2(0.5, 0.96))
	# Flying rock shards and sparks.
	for i in 6:
		var angle := -0.22 - _salt(i + seed_id * 23) * 2.7
		var dist := (14.0 + _salt(i + 111) * 44.0) * _smooth(-0.04, 0.72, u)
		var sp := base + Vector2.from_angle(angle) * dist + Vector2(0.0, u * u * 24.0)
		Stage.draw_sprite(c, Stage.VFX_DIR + "vfx_rock_shard_%d.png" % ((i + seed_id) % 3), sp, Vector2.ONE * (11.0 * strength + 3.0), angle + u * 6.0, Color(TEMPER.lerp(Color.WHITE, 0.35), strength))


func _impact(squad, c: CanvasItem, m: Dictionary, cam: Vector2) -> void:
	const Stage = preload("res://game/world/warden_stage.gd")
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
		var k := clampf(m.after / 0.29, 0.0, 1.0)
		var muzzle := start.lerp(finish, minf(0.52, 30.0 / maxf(1, start.distance_to(finish))))
		# Layered beam using existing formal beam segment sprite (s3_beam_seg.png, tinted magma-gold).
		Stage.draw_seg(c, muzzle, finish + dir * 6.0, Stage.MECH_DIR + "s3_beam_seg.png", 34.0 * k, Color(FLAME, 0.45 * k))
		Stage.draw_seg(c, muzzle, finish + dir * 4.0, Stage.MECH_DIR + "s3_beam_seg.png", 20.0 * k, Color(TEMPER, 0.90 * k))
		Stage.draw_seg(c, muzzle, finish, Stage.MECH_DIR + "s3_beam_seg.png", 9.0 * k, Color(LIGHT, 0.96 * k))
		Stage.draw_sprite(c, Stage.VFX_DIR + "vfx_impact_starburst.png", muzzle, Vector2.ONE * (30.0 * k), m.after * 9.0, Color(LIGHT, k))
		Stage.draw_sprite(c, Stage.VFX_DIR + "vfx_impact_starburst.png", finish, Vector2.ONE * (44.0 * k), -m.after * 11.0, Color(TEMPER.lerp(LIGHT, 0.45), k))
		Stage.draw_sprite(c, Stage.VFX_DIR + "vfx_shockwave_ring.png", finish, Vector2.ONE * (28.0 + 36.0 * (1.0 - k)), dir.angle(), Color(TEMPER, k * 0.8))
		_flare(c, finish, 26 * k, TEMPER)
