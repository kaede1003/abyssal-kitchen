extends RefCounted
## The moving lights come from the actual school. Small lateral swimming
## offsets are clipped against shelter, as are the ripples on the fronds.
const Ink=preload("res://game/world/depth_event_art.gd")
const INK:=Color("0e202b")
const LEAF:=Color("33827d")
const PALE:=Color("c0ffcb")
const MINT:=Color("79ffd9")
const GOLD:=Color("ffbc62")
const ICE:=Color("77cafa")
const WHITE:=Color("fff8d8")
const RED:=Color("ff806b")


static func _pearl(c:CanvasItem,p:Vector2,hue:Color,span:=1.65)->void:
	c.draw_circle(p,span+.77,INK)
	c.draw_circle(p,span,hue.darkened(.22))
	c.draw_circle(p-Vector2(0,.3),span*.74,hue)
	Ink._dot(c,p-Vector2(.36,.64),Vector2.ONE,WHITE)


static func _plume(c:CanvasItem,p:Vector2,t:float,hue:Color)->void:
	for s:int in [-1,1]:
		var a:=p+Vector2(s*3,8)
		for j in 6:
			var edge:=a+Vector2((1.5-.15*j+sin(t*3+j)*.84)*s,.9-j*.64)
			c.draw_line(a,edge,INK,2.2)
			c.draw_line(a.round(),edge.round(),LEAF,.9)
			if j in [1,3,4]:
				var tip:=edge+Vector2(s*3,-1.2-j*.7)
				c.draw_line(edge,tip,INK,3.)
				c.draw_line(edge,tip,hue.lerp(LEAF,.65),1.8)
				Ink._dot(c,tip,Vector2(1.7,1.),PALE)
			a=edge
		_pearl(c,a,hue,1.4)
	for i in 5:
		var cycle:=fposmod(t*.58+i*.21,1.)
		var at:=p+Vector2(sin(4*i+cycle*3)*11,9-cycle*21)
		c.draw_circle(at,1.4*cycle,Color(hue,.6*sin(cycle*PI)))
		Ink._dot(c,at,Vector2.ONE,Color(WHITE,.64*sin(cycle*PI)))


static func _bed(rig,d,c:CanvasItem,cam:Vector2,t:float,s:int)->void:
	var pos:Vector2=rig.nest(s)
	var p:Vector2=pos-cam
	if not Ink.WINDOW.has_point(p):return
	var hue:=GOLD if s<0 else ICE
	if not rig.visible(d,pos):
		var cell:Vector2i=d.tile_at(pos)
		if d.surveyed(cell) and d.cave.solid(cell.x,cell.y):
			for k in 4:Ink._dot(c,p+Vector2((-2+k)*2,k%2-k),Vector2(2,1),hue.darkened(.07*k))
		return
	var occupied:bool=not rig.home(s) and rig.task.side!=s
	Ink._halo(c,p,hue,19.+sin(3*t) if occupied else 10.)
	_plume(c,p,t+s,hue)
	Ink._icon(c,"C011" if s<0 else "C084",p+Vector2(0,1.3),21.,sin(t*2.1)*.067)
	if occupied:
		for k in 4:
			_pearl(c,p+Vector2(-5+k*3.1,-2+2*(k%2)+sin(3*t+k)*.74),hue)
		Ink._spark(c,p-Vector2(0,12+sin(t*3)),hue)


static func _fronds(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if rig.task.phase>=rig.DIVE:return
	for i in range(-rig.task.west,rig.task.east+1):
		var pos:Vector2=rig.fork()+Vector2.RIGHT*i*20
		var at:Vector2=(pos-cam).round()
		if not Ink.WINDOW.has_point(at) or not rig.visible(d,pos):continue
		var color:=GOLD if i<0 else ICE
		for k in 4:
			var pulse:=t*2.4+i*4.3+k*1.8
			var a:=at+Vector2(k*5-7.5,10+sin(pulse)*.6)
			Ink._dot(c,a+Vector2(0,1),Vector2(5,2.5),INK)
			Ink._dot(c,a,Vector2(5.5,2.),LEAF.darkened(.2+.14*cos(pulse)))
			Ink._dot(c,a-Vector2(0,1),Vector2(4,.9),MINT.lerp(color,.36))
			if k==posmod(i,4):
				var b:=a-Vector2(sin(pulse)*1.6,2.+cos(i)*1.3)
				c.draw_line(a,b,LEAF,1.3)
				Ink._dot(c,b,Vector2(2,1),color)
		if i%2==0:
			var root:=at+Vector2(5,11)
			for k in 4:
				var edge:=root+Vector2(sin(t*2+i+k*.35),1.5)
				c.draw_line(root,edge,Color(LEAF,.62),.78)
				root=edge


static func _fish(c:CanvasItem,p:Vector2,t:float,hue:Color,axis:Vector2,body:float)->void:
	var fin:=sin(t*17.)
	var turn:=axis.angle()+fin*.072
	var dir:=Vector2.from_angle(turn)
	var tail:=p-dir*(body*.43)
	var tip:=tail-dir*3.+dir.orthogonal()*fin*1.2
	Ink._halo(c,p,hue,5.4)
	# Fan tails and a single iridescent scale keep the two families legible
	# at native size, even when they bank together at the bottom of the well.
	for side:int in [-1,1]:
		var b:=tip+dir.orthogonal()*(side*1.4)
		c.draw_line(tail,b,INK,1.8)
		c.draw_line(tail,b,hue,1.)
	Ink._icon(c,"C018" if hue==GOLD else "C072",p,body,turn,-1.)
	Ink._dot(c,p-dir.orthogonal()*1.45,Vector2(2,1),hue)
	Ink._dot(c,p+dir*1.7,Vector2.ONE,WHITE)


static func _moving(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var fish:Array=rig.task.swimmers
	if fish.is_empty():return
	var dir:Vector2=rig.axis()
	var start:Vector2=rig.source()
	for k in fish.size():
		var base:Vector2=start+dir*fish[k][0]
		var shade:=GOLD if (k<4 if rig.task.phase==rig.DIVE else rig.task.side<0) else ICE
		var phase:=t*4+k*3.97
		var lane:float=[-5.,2.,-1.,5.][k%4]
		# Bank away from the helmet near the lure. Last in line fans
		# furthest out. Keep the whole formation in the opened channel.
		var along:float=fish[k][0]
		var pilot:Vector2=d.actor-base
		if absf(pilot.dot(dir))<36. and absf(pilot.cross(dir))<14.:
			var gap:=18.+(fish.size()-k-1)*4.7
			var wake:=pilot.dot(dir)+(gap if rig.site.variant==rig.SURF else -gap)
			along+=wake*(1.-smoothstep(13.,36.,absf(pilot.dot(dir))))
		var center:=start+dir*clampf(along,0.,rig.length_px())
		var pos:=center+dir.orthogonal()*(lane+sin(phase)*1.2)
		if not rig.visible(d,pos) or not d.rope.clear(base,pos,Vector2(2,2)):pos=base
		if not Ink.WINDOW.has_point(pos-cam) or not rig.visible(d,pos):continue
		var facing:=dir if fish[k][1]>=-7. else -dir
		c.draw_line(pos-cam-facing*4,pos-cam-facing*10,Color(shade,.24),.7)
		_fish(c,pos-cam,t+k,shade,facing,10.4+.6*(k%2))
	if rig.task.hunter<=0.:return
	var at:Vector2=rig.hunter_at()
	if not rig.visible(d,at):return
	var p:=at-cam
	Ink._halo(c,p,RED,19.+2.*sin(t*8))
	Ink._icon(c,"C086",p,27.,sin(t*7)*.06,-rig.task.side)
	c.draw_arc(p,14.,-PI*.5,-PI*.5+TAU*rig.task.hunter/1.86,25,RED,1.1)
	for j in 5:
		var q:Vector2=at.lerp(start,.1+j*.17)
		if rig.visible(d,q):Ink._dot(c,q-cam,Vector2(3,.9),RED)


static func _ring(d,rig,c:CanvasItem,cam:Vector2,t:float,at:Vector2,side:int)->void:
	var hue:=GOLD if side<0 else ICE
	for i in 4:
		var phase:=t*1.8+TAU*(i*.25+.12*side)
		var pos:=at+Vector2(side*(14.+6*cos(phase)),6.5*sin(phase))
		if rig.visible(d,pos):
			_fish(c,pos-cam,t+i,hue,Vector2(-side*sin(phase),cos(phase)),9.)


static func paint(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var anchor:Vector2=rig.anchor-cam
	if Ink.WINDOW.has_point(anchor) and rig.visible(d,rig.anchor):
		Ink._halo(c,anchor,MINT,20.+sin(t*4)*2.)
		_plume(c,anchor,t,MINT)
		Ink._icon(c,"C051",anchor,23.+sin(t*3)*.55)
		if rig.task.is_empty():Ink._spark(c,anchor-Vector2(0,14+sin(t*2)),MINT)
	if rig.task.is_empty():return
	var task:Dictionary=rig.task
	var point:Vector2=rig.fork()
	_fronds(rig,d,c,cam,t)
	if rig.visible(d,point):
		var p:=point-cam
		Ink._halo(c,p,MINT,15.+sin(t*2)*1.7)
		Ink._icon(c,"C114",p,19.,sin(2.*t)*.04)
		for s:int in [-1,1]:
			_pearl(c,p+Vector2(4*s,-5),MINT if rig.home(s) else LEAF)
		if task.phase==rig.MERGE:
			c.draw_arc(p,14.+sin(t*3),.2,TAU-.2,30,MINT,1.)
			Ink._spark(c,p-Vector2(0,15+sin(t*4)),MINT)
	for side:int in [-1,1]:
		_bed(rig,d,c,cam,t,side)
		if task.phase==rig.HARBOUR:_ring(d,rig,c,cam,t,rig.anchor,side)
		elif rig.home(side) and task.phase!=rig.DIVE:_ring(d,rig,c,cam,t,point,side)
	_moving(rig,d,c,cam,t)


static func _arrow(c:CanvasItem,p:Vector2,dir:Vector2,t:float,hue:Color)->void:
	var a:=p+dir*(20.+sin(t*5.)*1.7)
	for side:int in [-1,1]:
		var tip:=a-dir*4.+dir.orthogonal()*(side*2.4)
		c.draw_line(a,tip,INK,2.3)
		c.draw_line(a,tip,hue,1.15)
	Ink._dot(c,a,Vector2.ONE*1.5,WHITE)


static func foreground(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var task:Dictionary=rig.task
	var p:Vector2=d.actor-cam
	if task.phase==rig.HARBOUR:
		var s:int=d.facing
		var q:Vector2=rig.anchor-cam+Vector2(s*18,-11)
		if d.actor.distance_to(rig.anchor)<35.:
			Ink._halo(c,q,MINT if s<0 else GOLD,10.)
			Ink._icon(c,"C053" if s<0 else "D018",q,14.)
		else:_arrow(c,p,d.actor.direction_to(rig.anchor),t,MINT)
		return
	if not task.swimmers.is_empty():
		var axis:Vector2=rig.axis()
		var ahead:float=(d.actor-rig.source()).dot(axis)-rig.head()
		var surf:bool=task.variant==rig.SURF
		var behind:bool=(ahead>5. if surf else ahead< -19.)
		var tint:=RED if behind else (GOLD if surf else MINT)
		var bulb:=p+axis*(-8. if not surf else 8.)+axis.orthogonal()*8.
		Ink._halo(c,bulb,tint,8.+sin(t*4))
		_pearl(c,bulb,tint,2.3)
		if task.hunter>0.:
			_arrow(c,p,d.actor.direction_to(rig.hunter_at()),t,RED)
		elif behind or absf(ahead)>61.:
			_arrow(c,p,axis*signf((-15. if surf else 20.)-ahead),t,tint)
		else:_arrow(c,p,axis,t,tint)
		return
	if task.phase==rig.MERGE or absf(d.actor.y-rig.fork().y)>20.:
		if d.actor.distance_to(rig.fork())>18.:_arrow(c,p,d.actor.direction_to(rig.fork()),t,MINT)
		return
	for s:int in [-1,1]:
		if rig.home(s):continue
		var goal:Vector2=rig.nest(s)
		var rock:Vector2=rig.blocked(d,s)
		if rock.is_finite():goal=rock
		if goal.distance_to(d.actor)>11.:_arrow(c,p,d.actor.direction_to(goal),t,GOLD if s<0 else ICE)
