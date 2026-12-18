extends RefCounted
## Once a gate has been opened, the worm breaks the mortar in its lateral
## doors and tunnels in the surrounding natural formation. The dash is
## committed before launch. Its hit, dust, and warning use the same line.
const FIRE := Color("fe652b")
const CORE := Color("ffe9ab")
const ICE := Color("69fff7")
const SHALE := Color("986f66")
const PITCH := 5.0
const HISTORY := 88


static func awake(f) -> bool:
	var m:Dictionary = f.guardian
	if m.is_empty() or not m.get("roving",false):return false
	# Once awake the chamber ceases to be a combat boundary. A full retreat
	# above the deep biome leaves the guardian dormant and keeps its injuries.
	return f.dive.actor.y >= (f.dive.cave.ceiling-15)*20.0


static func _turn(f,m:Dictionary)->void:
	var d=f.dive
	var point:Vector2=d.actor
	var roof:float=(d.cave.gate.y+1)*d.TILE
	var floor_y:float=f.wyrm.floor_y(d)
	var entry:=Vector2(m.p)
	var col:=int(d.tile_at(point).x)
	var side:=1 if entry.x>point.x else -1
	if absf(entry.x-point.x)<21:side=1 if m.round%2 else -1
	var xlimit:float=(d.cave.half_width-2)*20.0
	if absf(point.x+side*240.0)>xlimit:side=-side
	var aim_y:=clampf(point.y,30.0,d.cave.depth*20.0-38.0)
	var offset:float=[0.0,0.0,-40.0,32.0][int(m.round)%4]
	if absi(col-d.cave.gate.x)<19 and point.y>=roof-20 and point.y<floor_y+20:
		aim_y=clampf(aim_y,roof+23.0,floor_y-17.0)
		offset=clampf(offset,roof+18.0-aim_y,floor_y-14.0-aim_y)
	var launch:Vector2=Vector2(point.x+side*229.0,aim_y+offset)
	var landing:Vector2=Vector2(clampf(point.x-side*239.0,-xlimit,xlimit),aim_y-offset)
	if absi(col-d.cave.gate.x)<19 and point.y>=roof-20 and point.y<floor_y+20:
		landing.y=clampf(landing.y,roof+18.0,floor_y-14.0)
	m.round+=1
	m.pattern="bore"
	m.state="charge"
	m.brace=false
	m.bore_hit=false
	m.anchor_x=launch.x
	m.anchor_y=launch.y
	m.turn_x=entry.x
	m.turn_y=entry.y
	m.target=landing
	m.duration=clampf(1.34-0.064*m.plates.count(0),0.91,1.34)
	m.timer=m.duration
	m.bore_impact=0.0
	m.bore_sparks=0.0
	Sound.fx("charge")
	d.view.quake(1.6)


static func start(f,m:Dictionary)->void:
	var d=f.dive
	d.cave.fracture_doors()
	m.roving=true
	m.track=[]
	# Store only distance knots, not the sprite transforms. The first tail
	# follows its existing coil before unwinding into the newly drilled path.
	for i in range(f.wyrm.spine.size()-1,-1,-1):
		var q:Vector2=f.wyrm.spine[i].origin
		m.track.append([q.x,q.y])
	m.track.append([m.p.x,m.p.y])
	_turn(f,m)


static func _feed(m:Dictionary,q:Vector2)->void:
	var xy:Array=m.track.back()
	var p:=Vector2(xy[0],xy[1])
	while p.distance_squared_to(q)>=PITCH*PITCH:
		p=p.move_toward(q,PITCH)
		m.track.append([p.x,p.y])
		if m.track.size()>HISTORY:m.track.pop_front()


static func _quarry(f,m:Dictionary,position:Vector2)->bool:
	var d=f.dive
	var world=d.cave
	var cell:Vector2i=d.tile_at(position)
	# Keep the seal, permanent stone, special sites, and treasure intact.
	# The cut goes through the exact same volume and support solver as a drill.
	for y in range(cell.y-1,cell.y+2):
		for x in range(cell.x-1,cell.x+2):
			var p:=Vector2(x*20+10,y*20+10)
			if p.distance_squared_to(position)>24.0*24.0:continue
			if x<=-world.half_width or x>=world.half_width or y<=1 or y>=world.depth:continue
			if world.tile(x,y) not in ["dense","rock","stone"]:continue
			world.dig(x,y)
			if absf(d.actor.x-p.x)<280 and absf(d.actor.y-p.y)<186:
				d.view.burst(p,SHALE,7,86.0)
				d.view.burst(p,CORE,3,66.0)
				if m.bore_sparks<=0:
					m.bore_sparks=0.11
					Sound.fx("break",clampf((p.x-d.actor.x)/194,-1,1))
					d.view.quake(1.6)
					d.view.ring(p,FIRE,21,.18)
					m.bore_impact=.13
	return not world.solid(cell.x,cell.y)


static func _advance(f,m:Dictionary,q:Vector2,theta:float,dt:float)->void:
	var origin:Vector2=m.p
	var span:=q-origin
	var steps:=maxi(1,ceili(span.length()/7.0))
	for i in steps:
		var p:=origin+span*((i+1.0)/steps)
		if not _quarry(f,m,p):
			# An unbreakable relic, the roof, or bedrock stops this pass.
			if m.state=="strike":
				m.timer=0.0
				f.dive.view.burst(p,FIRE,19,92)
				f.dive.view.quake(3.0)
			break
		_feed(m,p)
		m.p=p
	if span.length_squared()>0.01:
		m.tilt=lerp_angle(m.tilt,theta,clampf(dt*19.0,0,1))


static func _attack(f,m:Dictionary,dt:float)->void:
	var d=f.dive
	var start:=Vector2(m.anchor_x,m.anchor_y)
	var u:=clampf(1.0-float(m.timer)/m.duration,0.0,1.0)
	var dir:=start.direction_to(m.target)
	var before:Vector2=m.p
	var q:=start.lerp(m.target,u)
	_advance(f,m,q,dir.angle(),dt)
	var end:Vector2=m.p
	var tip:=end+dir*57
	if not f._visible(end,tip):
		tip=f._trace(end,dir,57)
	var near:=Geometry2D.get_closest_point_to_segment(d.actor,before,tip)
	var r:=20.0 if near.distance_to(end)<24 else 12.0
	if not m.bore_hit and d.actor.distance_squared_to(near)<r*r and f._visible(end,d.actor):
		m.bore_hit=true
		if not m.brace:
			d.hurt(roundf(28*f._difficulty*m.damage_scale),end,"吞掘突袭")
			d.view.quake(5.7)
			d.view.burst(d.actor,CORE,23,123)
		else:
			d.view.ring(d.actor,ICE,36,.32)
	if m.timer<=0:
		m.state="turn"
		m.timer=1.45
		m.turn_x=end.x
		m.turn_y=end.y
		var side:=1 if end.x>d.actor.x else -1
		var floor_y:float=f.wyrm.floor_y(d)
		m.target=Vector2(d.actor.x+side*38.0,minf(d.actor.y,floor_y-28))
		m.target.y=maxf(m.target.y,d.actor.y-90.0)
		m.duration=m.timer
		m.after=.19
		d.view.quake(2.8)
		d.view.ring(end,FIRE,43,.29)
		Sound.fx("blast",clampf((end.x-d.actor.x)/227,-1,1))


static func tick(f,m:Dictionary,dt:float)->void:
	var d=f.dive
	m.bore_impact=maxf(0,m.bore_impact-dt)
	m.bore_sparks=maxf(0,m.bore_sparks-dt)
	m.timer=maxf(0.0,m.timer-dt)
	var start:=Vector2(m.anchor_x,m.anchor_y)
	var u:=clampf(1.0-float(m.timer)/m.duration,0.0,1.0)
	if m.pattern=="laser" and m.state in ["charge","strike"]:
		if m.timer<=0:
			if m.state=="charge":f._strike(m)
			else:_turn(f,m)
	elif m.state=="charge":
		var origin:=Vector2(m.turn_x,m.turn_y)
		var p:=origin.lerp(start,smoothstep(0,.68,u))
		if u<.68:
			var rise:=minf(46.0,maxf(0,origin.y-(d.cave.gate.y+2)*20.0))
			p.y-=sin(PI*u/.68)*rise
			_advance(f,m,p,Vector2(m.p).direction_to(p).angle(),dt)
		else:
			m.tilt=lerp_angle(m.tilt,Vector2(m.p).direction_to(m.target).angle(),minf(1,dt*15.0))
		if m.timer<=0:
			m.anchor_x=m.p.x
			m.anchor_y=m.p.y
			m.state="strike"
			m.duration=maxf(.26,m.p.distance_to(m.target)/(413+17*m.plates.count(0)))
			m.timer=m.duration
			m.tilt=m.p.direction_to(m.target).angle()
			d.view.quake(4.4)
			d.view.ring(m.p,FIRE,59,.28)
			d.view.burst(m.p,CORE,24,117)
			Sound.fx("roar")
	elif m.state=="strike":
		_attack(f,m,dt)
	elif m.state=="turn":
		var entry:=Vector2(m.turn_x,m.turn_y)
		var pos:=entry.lerp(m.target,smoothstep(.12,.76,u))
		pos.y-=sin(PI*smoothstep(.06,.88,u))*40.0
		# The return sweeps below the curved ceiling. A buried corner must
		# never snap the head across an obstruction on the next tick.
		var roof:float=(d.cave.gate.y+1)*d.TILE
		if entry.y>roof and m.target.y>roof:
			pos.y=maxf(roof+17.0,pos.y)
		pos=Vector2(m.p).move_toward(pos,dt*495)
		_advance(f,m,pos,Vector2(m.p).direction_to(pos).angle(),dt)
		if m.timer<=0:
			if m.round%2==0 and f._visible(m.p,d.actor):
				m.state="charge"
				m.brace=false
				m.pattern="laser"
				m.duration=1.05
				m.timer=m.duration
				m.anchor_x=m.p.x
				m.anchor_y=m.p.y
				m.tilt=m.p.direction_to(d.actor).angle()
				m.target=f._trace(m.p,d.actor-m.p,316)
				Sound.fx("charge")
			else:_turn(f,m)
	else:_turn(f,m)
	f.wyrm.pose(d,m,dt)


static func draw(c:CanvasItem,w,m:Dictionary,cam:Vector2,t:float)->void:
	if m.pattern!="bore":return
	var head:Vector2=m.p-cam
	var axis:=Vector2.from_angle(m.tilt)
	var tip:Vector2=w.tip-cam
	var normal:=axis.orthogonal()
	var v:=float(w.fraction)
	if m.state=="charge":
		var entry:=Vector2(m.anchor_x,m.anchor_y)
		if v>.68:entry=m.p
		var a:=entry-cam
		var dir:=entry.direction_to(m.target)
		var n:=dir.orthogonal()
		var b:Vector2=m.target-cam
		var hot:=ICE if m.brace else FIRE
		# Two rails separate the impact corridor from the dimmer warning.
		c.draw_line(a,b,Color(hot,.08+v*.08),34.0)
		for side in [-1,1]:
			var edge:Vector2=n*(20.0+4.0*(1.0-v))*side
			c.draw_dashed_line(a+edge,b+edge,Color(hot,.45+v*.52),1.0,8.0)
		var reach:=a.distance_to(b)
		for i in range(ceili(reach/34)):
			var distance:=fposmod(i*34.0+t*74.0,maxf(1.0,reach))
			var p:=a+dir*distance
			var color:=Color(CORE if distance<reach*v else hot,.37+.56*v)
			c.draw_polyline(PackedVector2Array([p-dir*5-n*5,p,p-dir*5+n*5]),color,1.5)
		for j in 3:
			var radius:=9.0+fposmod(28*(1.0-v)*2+j*9,28)
			c.draw_arc(tip,radius,-t*4.0+j,TAU*.59-t*4.0+j,20,Color(hot,.78),1.35)
		for j in 17:
			var angle:=TAU*j/17.0+t*3.6
			var dist:=6.0+fmod((1.0-v)*102+j*13,28)
			var p:=tip+Vector2.from_angle(angle)*dist
			c.draw_rect(Rect2(p.round(),Vector2(2,2)),Color(CORE,.88))
	elif m.state=="strike":
		var impact:=clampf(float(m.bore_impact)/.13,0.0,1.0)
		for j in 19:
			var side:int=1 if j%2 else -1
			var u:=fposmod(t*4.0+0.1471*j,1.0)
			var p:=tip-axis*(11+u*93)+normal*side*(5+u*(8+j*.9))
			var skew:=axis*(6+21*(1.0-u))
			c.draw_line(p-skew,p,Color(FIRE,.65*(1.0-u)),2.5)
			c.draw_line(p-skew*.68,p,Color(CORE,.93*(1.0-u)),1.0)
		for k in 3:
			var p:=head+axis*(28-k*19)
			var radius:=24.0+fposmod(t*82.0+k*7,19)
			var left:=axis.angle()-.95
			c.draw_arc(p,radius,left,left+1.9,23,Color(FIRE,.53),2.1)
			c.draw_arc(p,radius,left+.3,left+1.6,23,Color(CORE,.92),1.0)
		c.draw_circle(tip,16+impact*9,Color(FIRE,.09+impact*.11))
		c.draw_circle(tip,8+impact*5,Color(CORE,.32))
		c.draw_circle(tip,2.5+impact*3,CORE)
