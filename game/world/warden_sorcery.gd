extends RefCounted
## A flight is a world-space path with one persistent head. Only material
## already crossed by that head can hurt or leave a trail, even on reload.
const PEARL:=Color("fffadd")
const Voice=preload("res://game/world/warden_sound.gd")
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
	var offset:=0.
	if no==7 and i!=7:offset=sin(u*PI)*u*69.
	if no==10:offset=sin(u*TAU*1.6)*7.*(1. if i%2 else -1.)
	return a.lerp(b,u)+a.direction_to(b).orthogonal()*offset


static func advance(b,f,m:Dictionary,age:float)->void:
	var d=f.dive
	for i in m.lanes.size():
		var l:Dictionary=m.lanes[i]
		if m.fired&(1<<i) or age<l.delay:continue
		var until:=clampf((age-l.delay)/l.span,0.,1.)
		if l.step==0. and until>0.:
			Voice.play(b.no,"attack",Vector2(l.x,l.y),d.actor,-1. if l.delay<.1 else -4.,"volley")
		# Bound segment length independently of frame rate or catch-up.
		while l.step<until:
			var a:=_point(b.no,l,l.step,i)
			l.step=minf(until,l.step+.024)
			var end:=_point(b.no,l,l.step,i)
			var p:Vector2=f._trace(a,end-a,a.distance_to(end))
			var cell:Vector2i=d.tile_at(p)
			var blocked:bool=d.cave.solid(cell.x,cell.y) or p.distance_squared_to(end)>.01
			var near:=a if p==a else Geometry2D.get_closest_point_to_segment(d.actor,a,p)
			if not m.grazed and not m.brace and d.actor.distance_to(near)<l.r and f._visible(near,d.actor):
				b.contact(f,m,a)
			if blocked or l.step>=1.:
				m.fired|=1<<i
				if blocked:d.view.burst(p,PEARL,5,41.)
				break


static func _wings(stage,c:CanvasItem,p:Vector2,dir:Vector2,t:float,tone:Color)->void:
	var span:=3.4+2.2*sin(t*23.)
	for side in [-1.,1.]:
		var n:Vector2=dir.orthogonal()*side
		var tip:=p+n*span+dir*3.
		var lower:=p+n*(span*.79)-dir*4.
		c.draw_colored_polygon(PackedVector2Array([p,tip,tip-dir*3.,p+n*1.6-dir*.7,lower,lower-n*2.]),tone)
		c.draw_line(p,tip,Color(PEARL,.87),.84)
	stage.glint(c,p,2.,PEARL)


static func paint(stage,c:CanvasItem,b,m:Dictionary,cam:Vector2,t:float)->void:
	if m.state!="strike" or not m.has("storm"):return
	for i in m.lanes.size():
		var l:Dictionary=m.lanes[i]
		if l.step<=0. or m.fired&(1<<i):continue
		var hue:Color=GLOW[i%3] if b.no==10 else (Color("ffb849") if b.no==16 else Color("ef83ff"))
		if m.brace:hue=Color("82ffe3")
		var p:=_point(b.no,l,l.step,i)-cam
		var dir:=(_point(b.no,l,l.step+.01,i)-cam-p).normalized()
		var tail:=p
		for j in range(1,10):
			var u:=maxf(0.,l.step-j*.016)
			var at:=_point(b.no,l,u,i)-cam
			var fade:=1.-j*.1
			c.draw_line(tail,at,Color(hue,fade*.29),7.*fade)
			c.draw_line(tail,at,Color(hue.lerp(PEARL,.49),fade),2.2*fade)
			tail=at
			if u<=0.:break
		stage.halo(c,p,16.,hue,.68)
		match b.no:
			10:_wings(stage,c,p,dir,t+i,hue)
			7:
				for k in 4:
					var ray:=Vector2.from_angle(t*5.+k*PI*.5+i)
					c.draw_circle(p+ray*3.,1.9,hue)
				c.draw_circle(p,2.,PEARL)
			16:
				var star:=PackedVector2Array()
				for k in 12:
					star.append(p+Vector2.from_angle(k*TAU/12.+t*4.)*(7. if k%2 else 3.))
				c.draw_colored_polygon(star,hue)
				stage.glint(c,p,5.,PEARL)
