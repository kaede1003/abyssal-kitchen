extends RefCounted
## A flight is a world-space path with one persistent head. Only material
## already crossed by that head can hurt or leave a trail, even on reload.
const PEARL:=Color("fffadd")
const Voice=preload("res://game/world/warden_sound.gd")
const Surface=preload("res://game/world/warden_ordnance.gd")
const Art=preload("res://game/art/warden_projectile_art.gd")
const MOVING:=["cap","drip","rock","shard","bone","cinder","shell","spray"]
const GLOW:=[Color("ff86c8"),Color("afa0ff"),Color("7ffcff")]


static func prepare(b,f,m:Dictionary)->bool:
	if b.no not in [7,10,16] or int(m.round)%4!=3:return false
	if not m.has("field_boss") and not m.has("gate_pool"):return false
	var focus:Vector2=m.target
	var body:Vector2=m.p
	var heading:=body.direction_to(focus)
	if heading.is_zero_approx():heading=Vector2(b.face,0.)
	var count:=11 if b.no==16 else 15
	for j in count:
		var n:=float(j)-(count-1.)*.5
		var start:=body
		var end:=focus
		var delay:=0.
		var span:=1.
		match b.no:
			7:
				# Spore ring with a slower second wave between the first petals.
				var dir:=heading.rotated(n*TAU/count)
				start+=dir*9.
				end=start+dir*235.
				span=1.35
				delay=.065*absf(n)+(.27 if j%2 else 0.)
			10:
				# Two wings release overlapping fans on separate beats.
				var dir:=heading.rotated(n*.188)
				start+=dir.orthogonal()*clampf(n*7.,-32.,32.)
				end=start+dir*323.
				span=1.27
				delay=.038*absf(n)+(.22 if n<0. else 0.)
			16:
				# Offset chimes cascade outwards from the captured column.
				var center:=focus+Vector2(n*38.,0.)
				var axis:=Vector2(.19*m.flow,1.).normalized()
				start=f._trace(center,-axis,188.)
				end=center+axis*137.
				span=clampf(start.distance_to(end)/248.,.68,1.48)
				delay=.098*absf(n)+(.31 if j%2==0 else .04)
		b._cap(m,start,end,8. if b.no==16 else 6.4,delay,"storm")
		var lane:Dictionary=m.lanes.back()
		lane.span=span
		lane.step=0.
		m.window=maxf(m.window,span+delay+.12)
	m.storm=true
	m.duration=maxf(m.duration,1.25)
	m.timer=m.duration
	return true


static func _point(no:int,l:Dictionary,u:float,i:int)->Vector2:
	var a:=Vector2(l.x,l.y)
	var b:=Vector2(l.u,l.v)
	if l.shape!="storm":
		return a.lerp(b,u*(.51+.49*u) if l.shape in ["cap","rock","cinder","drip","bone"] else u)
	var offset:=0.
	if no==7 and i!=7:offset=sin(u*PI)*u*69.
	if no==10:offset=sin(u*TAU*1.6)*7.*(1. if i%2 else -1.)
	return a.lerp(b,u)+a.direction_to(b).orthogonal()*offset


static func _tint(no:int,lane:Dictionary,i:int,guard:bool)->Color:
	if guard:return Color("82ffe3")
	if no==10:return GLOW[i%3]
	if no==7:return Color("ef83ff")
	if no==16:return Color("ffb849")
	if no==15 and lane.shape=="shell":return Art.COLOR.cinder
	return Art.COLOR.get(lane.shape,PEARL)


static func moving(m:Dictionary,lane:Dictionary)->bool:
	# Keep chained ground sweeps, cuttable anchors and their exact
	# simultaneous timings separate from independent flying ammunition.
	if m.has("tactic") or lane.has("sweep") or lane.shape not in MOVING:return false
	return Vector2(lane.u-lane.x,lane.v-lane.y).length_squared()>100.


static func _finish(b,f,m:Dictionary,i:int,hit:Dictionary,point:Vector2,ray:Vector2,pending:Array[Vector2i])->void:
	m.fired|=1<<i
	var lane:Dictionary=m.lanes[i]
	lane.erase("airborne")
	var d=f.dive
	var hue:=_tint(b.no,lane,i,m.brace)
	var at:Vector2=hit.get("at",point)
	var normal:Vector2=hit.get("normal",-ray)
	if not hit.is_empty():
		Surface.shake(d,hit,ray)
		Voice.play(b.no,"impact",at,d.actor,-3. if i==0 else -5.,"impact")
		# Only supports the original gate casts could already reach may
		# break. A storm, field cast, plant or structure never digs a hole.
		if not m.has("storm") and not m.has("field_boss") and hit.kind=="stone":
			var cell:Vector2i=f._support_at(at-normal*.2,-normal)
			if cell==hit.cell and cell!=d.NONE and not pending.has(cell):pending.append(cell)
	if d.view.has_method("ordnance"):
		d.view.ordnance(at,normal,hue,hit.get("kind","air"),m.brace)
	elif not hit.is_empty():
		d.view.burst(at,hue,8,59.)


static func fly(b,f,m:Dictionary,i:int,age:float,pending:Array[Vector2i])->void:
	var d=f.dive
	var lane:Dictionary=m.lanes[i]
	if not lane.has("step"):
		# The old fired bit still records release. An extra marker owns
		# just this moving head until contact, including a frame-zero save.
		m.fired|=1<<i
		lane.airborne=true
		lane.step=0.
		# Fit flight and recoil into the same reserved beat. In particular
		# the second leg of a lava shell starts only after the first ends.
		lane.span=.20 if lane.shape=="shell" and b.no==15 else .31
		Voice.lane(b.no,m,i,Vector2(lane.x,lane.y),d.actor)
	var until:=clampf((age-lane.delay)/lane.span,0.,1.)
	if m.has("storm") and lane.step==0. and until>0.:
		Voice.play(b.no,"attack",Vector2(lane.x,lane.y),d.actor,-1. if lane.delay<.1 else -4.,"volley")
	var radius:=clampf(float(lane.r)*.79,4.,9.)
	# Subdivide a curved flight independently of the simulation rate.
	# Each subsegment sweeps the full body and resolves at most one face.
	while lane.step<until:
		var a:=_point(b.no,lane,lane.step,i)
		var next:=minf(until,lane.step+.024)
		var end:=_point(b.no,lane,next,i)
		var hit:=Surface.trace(d,a,end,radius)
		var p:Vector2=hit.get("center",end)
		var near:=a if a.is_equal_approx(p) else Geometry2D.get_closest_point_to_segment(d.actor,a,p)
		lane.step=next
		if not m.grazed and not m.brace and d.actor.distance_to(near)<=lane.r:
			if (hit.is_empty() or (d.actor-hit.at).dot(hit.normal)>=0.) and f._visible(near,d.actor):
				b.contact(f,m,a)
		if not hit.is_empty() or next>=1.:
			_finish(b,f,m,i,hit,p,a.direction_to(end),pending)
			break


static func advance(b,f,m:Dictionary,age:float)->void:
	var pending:Array[Vector2i]=[]
	for i in m.lanes.size():
		if m.fired&(1<<i) or age<m.lanes[i].delay:continue
		fly(b,f,m,i,age,pending)


static func paint(stage,c:CanvasItem,b,m:Dictionary,cam:Vector2,t:float)->void:
	if m.state!="strike" or m.get("lanes",[]).is_empty():return
	for i in m.lanes.size():
		var l:Dictionary=m.lanes[i]
		if not l.has("step") or l.step<=0. or (m.fired&(1<<i) and not l.has("airborne")):continue
		var hue:=_tint(b.no,l,i,m.brace)
		var p:=_point(b.no,l,l.step,i)-cam
		if not Rect2(-99,-103,678,476).has_point(p):continue
		var dir:=(_point(b.no,l,l.step+.01,i)-cam-p).normalized()
		var tail:=p
		var motion:bool=Game.settings.get("motion",true)
		for j in range(1,10 if motion else 4):
			var u:=maxf(0.,l.step-j*.017)
			var at:=_point(b.no,l,u,i)-cam
			var fade:=1.-j*(.1 if motion else .25)
			c.draw_line(tail,at,Color(hue,fade*.24),9.*fade)
			c.draw_line(tail,at,Color(hue.lerp(PEARL,.44),fade),2.7*fade)
			tail=at
			if u<=0.:break
		Art.head(c,b.no,l,p,dir,t+i,hue,motion)
