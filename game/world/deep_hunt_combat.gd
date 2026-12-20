extends RefCounted
## The drawing code and combat resolve from the same coordinates. Only
## simple numbers and the four standard actor vectors enter the save.
const WARM:=Color("ffb861")
const SAFE:=Color("66ffe0")
const VIOLET:=Color("e299ff")
const INNER:=55.
const OUTER:=45.


static func crystal(m:Dictionary,i:int)->Vector2:
	var a:float=m.elapsed*2.12+PI*i
	# The upper satellite always occupies the lit upper arc. Opening a
	# firing lane from an elevated position is part of the encounter.
	return m.p+Vector2(15.0*cos(a),5.0*sin(a)+(12.0 if i==0 else -12.0))


static func can_hurt(d,m:Dictionary,i:int)->bool:
	match m.hunt:
		"ram":return m.phase=="dazed"
		"bell":return m.weak and m.p.distance_to(d.actor)<=OUTER
		"moth":
			if i<0:return m.weak and m.phase=="exposed"
			return i==0 or (i==1 and d.actor.y<m.floor_y-18)
	return false


static func _begin(m:Dictionary,state:String,seconds:float)->void:
	m.phase=state
	m.duration=seconds
	m.timer=seconds


static func tick(f,m:Dictionary,dt:float)->void:
	m.elapsed+=dt
	m.hurt=maxf(0,m.hurt-dt)
	m.timer=maxf(0,m.timer-dt)
	m.guard_time=maxf(0,m.guard_time-dt)
	var d=f.dive
	if m.has("sand_air") or not f._target_visible(m,m.p):
		# Losing the actor behind a drilled wall cancels the tell. There must
		# never be a hidden, pre-charged attack waiting behind the doorway.
		m.weak=m.hunt=="moth" and m.plates_den.count(0)==2
		_begin(m,"notice",.42)
		return
	match m.hunt:
		"ram":_ram(f,m,d,dt)
		"bell":_bell(m,d,dt)
		"moth":_moth(f,m,d,dt)


static func _ram(f,m:Dictionary,d,dt:float)->void:
	if m.phase=="rush":
		var delta:float=m.facing*dt*(236. if m.variant==0 else 194.)
		var next:Vector2=m.p+Vector2(delta,0)
		# Colliding with the pilot stops the rush before it ever reaches a
		# wall. The stagger only happens if the player avoids the blow.
		if absf(next.x-d.actor.x)<16.0 and absf(next.y-d.actor.y)<18.0:
			d.hurt(m.force,m.p,m.hunt_title)
			d.view.ring(m.p,WARM,30,.21)
			_begin(m,"retreat",.73)
			return
		# The luminous pillars are fallbacks when a wall has been drilled out.
		if not f._free(next) or absf(next.x-m.den_x)>=129. or m.timer<=0:
			d.view.burst(m.p+Vector2(m.facing*6,0),WARM,23,95)
			d.view.ring(m.p,SAFE,35,.32)
			d.view.quake(3.4)
			Sound.fx("break")
			if m.variant==2 and d.actor.distance_to(m.p)<29.:
				d.hurt(m.force*.62,m.p,m.hunt_title)
			m.weak=true
			_begin(m,"dazed",1.65 if m.variant!=1 else 1.10)
			return
		m.p=next
		return
	if m.phase=="retreat" and m.timer>0:
		var back:Vector2=m.p.move_toward(m.home,dt*105)
		if f._free(back):m.p=back
	if m.timer>0:return
	if m.phase=="wind":
		_begin(m,"rush",1.55)
		Sound.fx("swing")
		return
	m.weak=false
	m.round+=1
	m.facing=1 if d.actor.x>=m.p.x else -1
	var axis:=Vector2(m.facing,0)
	var end:Vector2=f._trace(m.p,axis,absf((m.den_x+129.*m.facing)-m.p.x))
	m.target=end
	_begin(m,"wind",.64 if m.variant==1 and m.round%2==0 else .88)
	Sound.fx("charge")


static func _bell(m:Dictionary,d,dt:float)->void:
	if m.variant==2 and m.phase=="ebb":
		var delta:Vector2=m.p-d.actor
		if delta.length()<125 and delta.length()>30:
			d.vel+=delta.normalized()*dt*88
	if m.timer>0:return
	var gap:float=m.p.distance_to(d.actor)
	if m.phase=="ebb":
		if gap<=INNER:d.hurt(m.force,m.p,m.hunt_title)
		m.weak=gap>INNER
		d.view.ring(m.p,SAFE if m.weak else WARM,INNER,.24)
		_begin(m,"flow",1.50 if m.variant==0 else 1.26)
		Sound.fx("seal")
	elif m.phase=="flow":
		if gap>OUTER:d.hurt(m.force,m.p,m.hunt_title)
		d.view.ring(m.p,WARM,87.,.33)
		m.weak=false
		_begin(m,"lull",.62)
		Sound.fx("blast")
	else:
		m.round+=1
		_begin(m,"ebb",.72 if m.variant==1 and m.round%2==0 else 1.04)
		Sound.fx("charge")


static func beams(f,m:Dictionary)->Array[Vector2]:
	var result:Array[Vector2]=[m.target]
	if m.variant==1:
		for side in [-1,1]:
			result.append(f._trace(m.p,m.p.direction_to(m.target).rotated(.34*side),144))
	return result


static func _moth(f,m:Dictionary,d,dt:float)->void:
	if m.phase!="cast":
		var next:Vector2=m.home+Vector2(sin(m.elapsed*1.72)*19,cos(m.elapsed*3.1)*4)
		var p:Vector2=m.p.move_toward(next,dt*44)
		if f._free(p):m.p=p
	if m.timer>0:return
	if m.phase=="cast":
		var strike:=false
		for point:Vector2 in beams(f,m):
			var at:=Geometry2D.get_closest_point_to_segment(d.actor,m.p,point)
			if at.distance_to(d.actor)<10.0 or (m.variant==2 and point.distance_to(d.actor)<31):strike=true
			d.view.beam(m.p,point,VIOLET,2.1,.28)
			d.view.burst(point,VIOLET,7,48)
			if m.variant==2:d.view.ring(point,WARM,31,.28)
		if strike:d.hurt(m.force,m.p,m.hunt_title)
		# With both wing crystals down, dodging the locked beam burns out
		# the shield. Taking the hit leaves the shield intact for this pass.
		if m.weak and not strike:
			_begin(m,"exposed",.59)
			d.view.ring(m.p,SAFE,24,.36)
			Sound.fx("seal")
		else:_begin(m,"flutter",.72)
		Sound.fx("shoot")
	else:
		m.round+=1
		if m.hp*2<m.total and m.weak:
			# Alternate a delayed impact and a fan at low health. The
			# selected tell is stored on the actor for mid-cast reloads.
			m.variant=2 if m.variant==1 else 1
		if m.variant==2:
			m.target=d.actor
		else:
			var axis:Vector2=m.p.direction_to(d.actor)
			m.target=f._trace(m.p,axis,159)
		_begin(m,"cast",.92 if m.variant!=0 else .68)
		Sound.fx("charge")
