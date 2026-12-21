extends RefCounted
## The drawing code and combat resolve from the same coordinates. Only
## simple numbers and the four standard actor vectors enter the save.
const WARM:=Color("ffb861")
const SAFE:=Color("66ffe0")
const VIOLET:=Color("e299ff")
const INNER:=55.
const OUTER:=45.
const CRACK:=15.
const Voice=preload("res://game/audio/side_audio.gd")


static func shelter(m:Dictionary)->float:
	if not m.has("tide_end"):return OUTER
	return lerpf(54.,35.,smoothstep(.16,.96,1.-float(m.timer)/m.duration))


static func crystal(m:Dictionary,i:int)->Vector2:
	var a:float=m.elapsed*2.12+PI*i
	# The upper satellite always occupies the lit upper arc. Opening a
	# firing lane from an elevated position is part of the encounter.
	return m.p+Vector2(15.0*cos(a),5.0*sin(a)+(12.0 if i==0 else -12.0))


static func can_hurt(d,m:Dictionary,i:int)->bool:
	match m.hunt:
		"ram":return m.phase=="dazed"
		"bell":return m.weak and m.p.distance_to(d.actor)<=shelter(m)
		"moth":
			if i<0:return m.weak and m.phase=="exposed"
			return i==0 or (i==1 and d.actor.y<m.floor_y-18)
	return false


static func _begin(m:Dictionary,state:String,seconds:float)->void:
	m.phase=state
	m.duration=seconds
	m.timer=seconds
	m.erase("hoof_start")
	if state in ["rush","retreat"]:m.hoof_start=m.p.x
	if state=="flutter":
		# Bank once into the next arc. Re-evaluating the sign every
		# draw would flip all four wings at the top of the turn.
		m.bank=1 if m.home.x+sin((m.elapsed+.31)*1.72)*19>=m.p.x else -1


# A first knockdown cannot skip the second set of attacks. A slot saved
# mid-cast on an older build finishes that exact cast before changing.
static func awaken(f,m:Dictionary)->void:
	m.feral=true
	var d=f.dive
	d.view.ring(m.p,WARM,36,.38)
	d.view.quake(1.8)
	Voice.play(Voice.DENS[m.hunt],"break",m.p,d.actor,-2.)
	match m.hunt:
		"ram":_shock(f,m)
		"bell":
			m.weak=false
			_begin(m,"lull",.74)
		"moth":
			_begin(m,"flutter",.69)


static func _shock(f,m:Dictionary)->void:
	# Falling debris stops at the first intact wall in the return lane.
	m.weak=false
	m.target=f._trace(m.p,Vector2(-m.facing,0),167.)
	_begin(m,"recoil",.71)
	Voice.play(Voice.RAM,"slash",m.p,f.dive.actor,-3.)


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
		m.erase("tide_end")
		m.erase("echo_ray")
		_begin(m,"notice",.42)
		return
	match m.hunt:
		"ram":_ram(f,m,d,dt)
		"bell":_bell(f,m,d,dt)
		"moth":_moth(f,m,d,dt)


static func _ram(f,m:Dictionary,d,dt:float)->void:
	if m.phase=="recoil":
		if m.timer>0:return
		var end:Vector2=f._trace(m.p,m.target-m.p,m.p.distance_to(m.target))
		var clipped:bool=absf(d.actor.y-m.p.y)<CRACK and (d.actor.x-m.p.x)*(d.actor.x-end.x)<=0
		if clipped:
			d.hurt(m.force*.75,m.p,m.hunt_title)
		d.view.beam(m.p+Vector2.DOWN*7,end+Vector2.DOWN*7,WARM,3.,.23)
		d.view.burst(end,WARM,13,63)
		d.view.quake(2.4)
		Voice.play(Voice.RAM,"attack",m.p,d.actor)
		# Counter only after clearing the return wave. Tanking it gives
		# the ram time to recover its stance, just like a body hit.
		m.weak=not clipped
		if clipped:_begin(m,"retreat",.73)
		else:_begin(m,"dazed",1.26)
		return
	if m.phase=="rush":
		var delta:float=m.facing*dt*(236. if m.variant==0 else 194.)*(1.19 if m.get("feral",false) else 1.)
		var next:Vector2=m.p+Vector2(delta,0)
		# Colliding with the pilot stops the rush before it ever reaches a
		# wall. The stagger only happens if the player avoids the blow.
		if absf(next.x-d.actor.x)<16.0 and absf(next.y-d.actor.y)<18.0:
			d.hurt(m.force,m.p,m.hunt_title)
			d.view.ring(m.p,WARM,30,.21)
			Voice.play(Voice.RAM,"impact",m.p,d.actor)
			_begin(m,"retreat",.73)
			return
		# The luminous pillars are fallbacks when a wall has been drilled out.
		if not f._free(next) or absf(next.x-m.den_x)>=129. or m.timer<=0:
			d.view.burst(m.p+Vector2(m.facing*6,0),WARM,23,95)
			d.view.ring(m.p,SAFE,35,.32)
			d.view.quake(3.4)
			Voice.play(Voice.RAM,"break",m.p,d.actor)
			if m.get("feral",false):
				_shock(f,m)
				return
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
		Voice.play(Voice.RAM,"dash",m.p,d.actor)
		return
	m.weak=false
	m.feral=m.hp*2<=m.total
	m.round+=1
	m.facing=1 if d.actor.x>=m.p.x else -1
	var axis:=Vector2(m.facing,0)
	var end:Vector2=f._trace(m.p,axis,absf((m.den_x+129.*m.facing)-m.p.x))
	m.target=end
	_begin(m,"wind",.64 if m.variant==1 and m.round%2==0 else .88)
	Voice.play(Voice.RAM,"windup",m.p,d.actor,-2.)


static func _bell(f,m:Dictionary,d,dt:float)->void:
	if m.phase=="flow" and m.has("tide_end"):
		var progress:=smoothstep(.06,.91,1.-float(m.timer)/m.duration)
		var drift:=Vector2(lerpf(m.tide_start,m.tide_end,progress),m.p.y)
		if f._free(drift) and f._visible(m.p,drift):m.p=drift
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
		if m.get("feral",false):
			# The moon pulls the protective umbrella back across the den.
			# Lock a real clear landing once. Cover can only shorten it.
			var side:=1. if m.p.x<=m.home.x else -1.
			var target:Vector2=m.home+Vector2(side*26.,0)
			m.tide_start=m.p.x
			m.tide_end=f._trace(m.p,target-m.p,m.p.distance_to(target)).x
			_begin(m,"flow",1.71)
		else:_begin(m,"flow",1.50 if m.variant==0 else 1.26)
		Voice.play(Voice.BELL,"attack",m.p,d.actor)
	elif m.phase=="flow":
		if gap>shelter(m):d.hurt(m.force,m.p,m.hunt_title)
		m.erase("tide_end")
		d.view.ring(m.p,WARM,87.,.33)
		m.weak=false
		_begin(m,"lull",.62)
		Voice.play(Voice.BELL,"slash" if m.get("feral",false) else "impact",m.p,d.actor)
	else:
		m.round+=1
		m.feral=m.hp*2<=m.total
		_begin(m,"ebb",.72 if m.variant==1 and m.round%2==0 else 1.04)
		Voice.play(Voice.BELL,"windup",m.p,d.actor,-2.)


static func beams(f,m:Dictionary)->Array[Vector2]:
	var result:Array[Vector2]=[f._trace(m.p,m.target-m.p,m.p.distance_to(m.target))]
	if m.variant==1 and not m.has("echo_ray"):
		for side in [-1,1]:
			result.append(f._trace(m.p,m.p.direction_to(m.target).rotated(.34*side),144))
	return result


static func echo(f,m:Dictionary)->Array[Vector2]:
	if not m.has("echo_ray"):return []
	var ray:Array=m.echo_ray
	var a:=Vector2(ray[0],ray[1])
	var b:=Vector2(ray[2],ray[3])
	if not f._visible(m.p,a):return []
	return [a,f._trace(a,b-a,a.distance_to(b))]


static func _moth(f,m:Dictionary,d,dt:float)->void:
	if m.phase!="cast":
		var next:Vector2=m.home+Vector2(sin(m.elapsed*1.72)*19,cos(m.elapsed*3.1)*4)
		var p:Vector2=m.p.move_toward(next,dt*44)
		if f._free(p):m.p=p
	if m.timer>0:return
	if m.phase=="cast":
		var strike:=false
		var twin:=echo(f,m)
		if not twin.is_empty():
			var near:=Geometry2D.get_closest_point_to_segment(d.actor,twin[0],twin[1])
			strike=near.distance_to(d.actor)<9.
			d.view.beam(twin[0],twin[1],WARM,1.8,.28)
			d.view.burst(twin[1],WARM,6,44)
		m.erase("echo_ray")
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
			_begin(m,"exposed",.92 if m.get("feral",false) else .59)
			d.view.ring(m.p,SAFE,24,.36)
			Voice.play(Voice.MOTH,"impact",m.p,d.actor,-6.)
		else:_begin(m,"flutter",.72)
		Voice.play(Voice.MOTH,"slash" if not twin.is_empty() else "attack",m.p,d.actor)
	else:
		m.round+=1
		if m.hp*2<=m.total and m.weak:
			m.feral=true
			# Each broken crystal has a different clock. The second ray
			# remembers the previous cast instead of following the player.
			m.variant=0
			var offset:=Vector2(23.*(-1 if m.round%2 else 1),18.)
			var shard:Vector2=f._trace(m.p,offset,offset.length()).move_toward(m.p,2.)
			var old:=Vector2(m.get("beat_x",d.actor.x),m.get("beat_y",d.actor.y))
			var tip:Vector2=f._trace(shard,old-shard,151.)
			if tip.distance_squared_to(shard)>1.:m.echo_ray=[shard.x,shard.y,tip.x,tip.y]
		m.beat_x=d.actor.x
		m.beat_y=d.actor.y
		if m.variant==2:
			m.target=d.actor
		else:
			var axis:Vector2=m.p.direction_to(d.actor)
			m.target=f._trace(m.p,axis,159)
		_begin(m,"cast",1.07 if m.get("feral",false) else (.92 if m.variant!=0 else .68))
		Voice.play(Voice.MOTH,"windup",m.p,d.actor,-2.)
