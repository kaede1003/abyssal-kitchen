extends RefCounted
## B014. A distance-parametrized track fills the open vault. Front, rear,
## every armoured vertebra and every muzzle share one canonical world pose.
## The resting coil stores a distance, the travelling worm stores an arc
## history. A restored pose never advances the head or regrows a plate.
const COUNT := 6
const BONES := 4
const GAP := 16.5
const HEAD := 0.211
const PLATE := 0.32
const MAX_JOINT_BEND := 0.38
const SPLIT_TIME := 0.39
const OFF := -2
const SKULL := -1
static var _path := PackedVector2Array()
static var _arc := PackedFloat32Array()


static func _build() -> void:
	if not _path.is_empty(): return
	for j in 401:
		var u := -0.90 + TAU*j/400
		# An undulating lower run lets a blade reach the joints. The high
		# return run forces the hunter to switch heights or change sides.
		var q := Vector2(116*sin(u), -79+39.5*cos(u)+5*cos(u*3.0+0.1))
		var k := _path.size()
		_arc.append(_arc[k-1]+_path[k-1].distance_to(q) if k>0 else 0.0)
		_path.append(q)


static func sample(distance: float) -> Vector2:
	_build()
	var s := fposmod(distance,_arc[-1])
	var j := clampi(_arc.bsearch(s),1,_arc.size()-1)
	return _path[j-1].lerp(_path[j],(s-_arc[j-1])/maxf(0.001,_arc[j]-_arc[j-1]))


static func setup(m: Dictionary, prior: Dictionary = {}) -> void:
	_build()
	var budget := maxi(1,roundi(float(m.total)*0.117))
	var full: int = m.total - COUNT*budget
	var plates: Array = []
	var have := int(m.hp)
	for i in COUNT:
		plates.append(clampi(have-full-i*budget,0,budget))
	# An older slot with a partially damaged guardian has the same total
	# remaining health on load. Lost health maps to the missing tail plates.
	m.merge({"plate_hp":budget,"plates":plates,"skull_hp":mini(full,have),
		"roam":-109.0, "course":1, "aim_turn":0.0, "cast_angle":0.0,
		"shed":[0.0,0.0,0.0,0.0,0.0,0.0],"flares":[0.0,0.0,0.0,0.0,0.0,0.0]})
	if prior.has("plates") and prior.plates is Array and prior.plates.size()==COUNT:
		m.plates = prior.plates.duplicate()
		m.skull_hp = int(prior.get("skull_hp",m.skull_hp))
		m.plate_hp = int(prior.get("plate_hp",budget))
		m.hp = int(m.skull_hp)
		for amt in m.plates: m.hp += int(amt)
		m.roam = float(prior.get("roam",0.0))
	if not m.has("ward") and int(m.hp)*2<=m.total:
		m.ward = 2 if m.plates.count(0)==COUNT else 0


static func world_state(m: Dictionary) -> Dictionary:
	return {"plates":m.plates.duplicate(),"skull_hp":m.skull_hp,"plate_hp":m.plate_hp,"roam":m.roam}


static func advance(m: Dictionary,dt: float) -> void:
	if dt<=0: return
	for i in COUNT:
		m.flares[i]=maxf(0.0,m.flares[i]-dt)
		m.shed[i]=maxf(0.0,m.shed[i]-dt)
	var speed: float = 90.0+7.0*m.plates.count(0)
	if m.state=="charge":
		# Only the committed cannon stays still. The body continues
		# coiling, and strikes pull the skull over the designated ground.
		speed = 0.0 if m.pattern=="laser" else 34.0
	elif m.state=="strike": speed=24.0 if m.pattern=="quake" else 11.0
	elif m.state=="rebound": speed=238.0
	elif m.state=="resonance": speed=76.0
	m.roam=fposmod(float(m.roam)+dt*speed*float(m.speed_scale),_arc[-1])


static func _trail(m:Dictionary)->PackedVector2Array:
	var result:=PackedVector2Array([m.p])
	if m.has("track") and m.track is Array:
		for i in range(m.track.size()-1,-1,-1):
			var pair:Array=m.track[i]
			var q:=Vector2(pair[0],pair[1])
			if result[-1].distance_squared_to(q)>0.01:result.append(q)
	return result


static func _sample_trail(trail:PackedVector2Array,cum_len:PackedFloat32Array,dist:float,fallback_back:Vector2)->Vector2:
	if trail.is_empty():
		return fallback_back * dist
	var total := cum_len[-1]
	if dist <= total:
		var idx := clampi(cum_len.bsearch(dist), 1, trail.size() - 1)
		var span := maxf(0.0001, cum_len[idx] - cum_len[idx - 1])
		var u := clampf((dist - cum_len[idx - 1]) / span, 0.0, 1.0)
		return trail[idx - 1].lerp(trail[idx], u)
	var tail_back := fallback_back
	if trail.size() >= 2:
		var seg := trail[-1] - trail[-2]
		if seg.length_squared() > 0.01:
			tail_back = seg.normalized()
	return trail[-1] + tail_back * (dist - total)


static func place(w, m: Dictionary, t: float,dt:float) -> void:
	var dist := float(m.roam)
	var root := Transform2D(0.0,Vector2(w.face,1.0),0,w.origin)
	var world: Vector2 = root*sample(dist)
	var tangent: Vector2 = (root*sample(dist+4.0) - root*sample(dist-4.0)).normalized()
	var theta := tangent.angle()
	var roaming:bool=m.get("roving",false)
	if roaming:
		world=m.p
		theta=m.tilt
	elif m.state=="charge" or m.state=="strike":
		if m.pattern=="laser":
			world=Vector2(m.anchor_x,m.anchor_y)
			var line: Vector2=world.direction_to(m.target)
			if not line.is_zero_approx():
				theta=lerp_angle(theta,line.angle(),smoothstep(0.0,0.68,w.fraction))
		else:
			var reach:=smoothstep(0.02,1.0,w.fraction)
			var aim := Vector2(clampf(m.target.x,w.origin.x-95,w.origin.x+95),w.origin.y-64)
			world=world.lerp(aim,reach)
			world.y-=14*sin(reach*PI)
			theta=lerp_angle(theta,PI*0.5,reach)
	if m.get("posed",false):
		if dt<=0:
			world=m.p
			theta=m.tilt
		elif m.state not in ["charge","strike"]:
			world=Vector2(m.p).move_toward(world,dt*maxf(218,290*m.speed_scale))
			theta=lerp_angle(m.tilt,theta,clampf(dt*16.0,0,1))
	m.posed=true
	# Face changes around a curved track, with no invisible reach extension.
	m.p=world
	m.tilt=theta
	var up:=float(m.roll_sign) if roaming and m.has("roll_sign") else (1.0 if cos(theta)>=0 else -1.0)
	w.head=Transform2D(theta,Vector2(HEAD,HEAD*up),0.0,world)
	w.tip=w.head*Vector2(317,-17)
	w.spine.clear()
	w.vents.clear()
	w.owners.clear()
	w.hits.clear()
	w.sections.clear()
	w.armed=0
	var behind:=28.0
	var previous: Vector2=world
	var prev_axis: Vector2=Vector2.from_angle(theta)
	var displaced:Vector2=world-root*sample(dist)
	var points:=PackedVector2Array()
	var trail:=_trail(m) if roaming else PackedVector2Array()
	var cum_len:=PackedFloat32Array()
	if roaming:
		cum_len.append(0.0)
		for k in range(1, trail.size()):
			cum_len.append(cum_len[-1] + trail[k - 1].distance_to(trail[k]))
	var fallback_back := -Vector2.from_angle(theta)
	var first_joint := true
	for plate in COUNT:
		var alive: bool = int(m.plates[plate])>0
		if not alive:
			# A severed group leaves a brief physical opening. Its two
			# neighbours pull together, and it is no longer targetable.
			behind+=GAP*BONES*float(m.shed[plate])/SPLIT_TIME
			continue
		w.armed+=1
		var center:=Vector2.ZERO
		for j in BONES:
			var s:=dist-behind
			var bend := clampf(1.0-(behind-24.0)/99.0,0,1)
			var q:Vector2=root*sample(s)+displaced*bend
			if roaming:
				q = _sample_trail(trail, cum_len, behind, fallback_back)
			var back_dir := q - previous
			var axis: Vector2 = (-back_dir).normalized() if back_dir.length_squared() >= 0.01 else prev_axis
			if not roaming and axis.length_squared() < 0.1:
				axis = (root*sample(s+3)-root*sample(s-3)).normalized()
			var wave:=sin(3.6*t+behind*0.061)*1.1
			q+=axis.orthogonal()*wave
			if not roaming:
				q.x=clampf(q.x,w.origin.x-141,w.origin.x+141)
				q.y=clampf(q.y,w.origin.y-134,w.origin.y-19)
			var scale:=PLATE*(0.98+0.025*cos(t*3.0+behind*0.043))
			var joint:=Transform2D(axis.angle(),Vector2(scale,-scale),0,q)
			w.spine.append(joint)
			w.owners.append(plate)
			points.append(q)
			if j==1:
				center=joint*Vector2(-7,13)
				w.vents.append(center)
			previous=q
			prev_axis=axis
			first_joint=false
			behind+=GAP
	# Core, jaw, metal barrel and the taper of the actual drill share a
	# chain of small inscribed circles. Nothing between their tips is hit.
	for circle in [Vector3(-49,-28,78),Vector3(47,-39,67),Vector3(71,45,40),
			Vector3(135,-17,34),Vector3(186,-17,31),Vector3(234,-17,22),Vector3(276,-17,12),Vector3(302,-17,6)]:
		var at: Vector2=w.head*Vector2(circle.x,circle.y)
		w.hits.append(Vector3(at.x,at.y,circle.z*HEAD))
		w.sections.append(SKULL)
	for j in points.size():
		var q:=points[j]
		# Keep the hot rivet on the hittable part of the material, even
		# when a plate has been lifted to telegraph a strike.
		if j%BONES==1: q=w.spine[j]*Vector2(-7,13)
		var hidden:=false
		for k in 8:
			var head:Vector3=w.hits[k]
			if q.distance_squared_to(Vector2(head.x,head.y)) < (head.z+4.5)*(head.z+4.5):
				hidden=true
				break
		if hidden: continue
		w.hits.append(Vector3(q.x,q.y,8.65))
		w.sections.append(w.owners[j])
