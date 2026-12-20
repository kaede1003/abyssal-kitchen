extends RefCounted
## Brass guide wheels, spine lights and a slack rope in world units.
## Clips against visibility at each bridge segment and rope sample.
const Ink=preload("res://game/world/depth_event_art.gd")
const INK:=Color("10172a")
const STEEL:=Color("415070")
const LIGHT:=Color("95adc1")
const WHITE:=Color("fff8db")
const BRASS:=Color("c18550")
const WOOD:=Color("754942")
const AQUA:=Color("77edff")
const GOLD:=Color("ffcb69")
const MINT:=Color("89ffd0")
const HOT:=Color("ff7368")


static func _rivets(c:CanvasItem,p:Vector2,s:int)->void:
	Ink._dot(c,p,Vector2(3,6),INK)
	Ink._dot(c,p+Vector2(0,-.5),Vector2(2,4),BRASS)
	Ink._dot(c,p+Vector2(-.35*s,-2.),Vector2(1,1),GOLD)


static func _drum(c:CanvasItem,p:Vector2,a:float,tint:Color)->void:
	c.draw_circle(p,7.4,INK)
	c.draw_circle(p,6.3,WOOD)
	c.draw_arc(p,5.9,PI*.92,PI*1.93,17,BRASS,1.4)
	c.draw_circle(p,4.7,STEEL)
	for j in 6:
		var axis:=Vector2.from_angle(a+j*TAU/6)
		c.draw_line(p+axis*1.5,p+axis*5,INK,.9)
	c.draw_circle(p,2.8,INK)
	c.draw_circle(p,1.9,tint)
	Ink._dot(c,p-Vector2(.7,.7),Vector2.ONE,WHITE)


static func _deck(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var task:Dictionary=rig.task
	for i in range(-task.west,task.east+1):
		var point:Vector2=rig.pulley()+Vector2.RIGHT*(i*20)
		var p:Vector2=(point-cam).round()
		if not Ink.WINDOW.has_point(p) or not rig.visible(d,point):continue
		var tint:=MINT if task.phase==rig.RECEIPT else (AQUA if i>0 else GOLD)
		var foot:=p+Vector2.DOWN*10.
		Ink._dot(c,foot,Vector2(20,3.7),INK)
		Ink._dot(c,foot,Vector2(19,1.8),STEEL)
		Ink._dot(c,foot-Vector2.DOWN,Vector2(18,.72),LIGHT)
		Ink._dot(c,foot+Vector2(0,2.),Vector2(12,.92),WOOD)
		var flow:=absf(i)-t*4
		if task.phase==rig.RECEIPT:flow=absf(i)+t*4
		var lamp:=Color(tint,.47+.42*cos(flow))
		for s:int in [-1,1]:
			Ink._dot(c,foot+Vector2(s*3,1),Vector2(4,1),lamp)
		if i%3==0:_rivets(c,foot+Vector2(8,1),1)
		if i==0:
			c.draw_line(foot-Vector2(7,1),p-Vector2(3,1),INK,2.4)
			c.draw_line(foot+Vector2(7,-1),p+Vector2(3,-1),INK,2.4)
			_drum(c,p,task.x*.08,AQUA)


static func _landing(rig,d,c:CanvasItem,cam:Vector2,t:float,s:int)->void:
	var point:Vector2=rig.dock(s)
	var p:Vector2=(point-cam).round()
	if not Ink.WINDOW.has_point(p):return
	var tint:=AQUA if s>0 else GOLD
	if not rig.visible(d,point):
		var cell:Vector2i=d.tile_at(point)
		if d.surveyed(cell) and d.cave.solid(cell.x,cell.y):
			for k in 3:Ink._dot(c,p+Vector2(s*(2-k),-2+2*k),Vector2(1.5,1.),tint)
		return
	var lit:bool=rig.moored(s)
	if lit:tint=MINT
	Ink._halo(c,p,tint,19.+2.*sin(t*3.))
	var left:=p+Vector2(s*8,1)
	Ink._dot(c,left,Vector2(4,18),INK)
	Ink._dot(c,left,Vector2(2,15),BRASS)
	Ink._dot(c,p+Vector2(0,7),Vector2(16,5),INK)
	Ink._dot(c,p+Vector2(0,6),Vector2(14,2),WOOD)
	for j in 3:
		var tip:=p+Vector2((j-1)*4,6)
		c.draw_line(tip,tip-Vector2(s*2,-2),GOLD,1.35)
	var lamp:=left-Vector2(0,9)
	Ink._halo(c,lamp,tint,8.+2.*sin(t*4))
	Ink._dot(c,lamp,Vector2(8,7),INK)
	Ink._dot(c,lamp,Vector2(5,5),tint)
	Ink._dot(c,lamp-Vector2(.3,1),Vector2(4,1),WHITE)
	if lit:Ink._spark(c,p-Vector2(0,13+sin(t*3.)),MINT)


static func _pod(c:CanvasItem,p:Vector2,speed:float,t:float)->void:
	c.draw_set_transform(p,clampf(-speed*.00092,-.13,.13),Vector2.ONE)
	Ink._dot(c,Vector2.ZERO,Vector2(18,15),INK)
	Ink._dot(c,Vector2.ZERO,Vector2(22,11),INK)
	Ink._dot(c,Vector2.ZERO,Vector2(19,10),WOOD)
	Ink._dot(c,Vector2(0,-2),Vector2(15,8),BRASS)
	Ink._dot(c,Vector2(0,-5),Vector2(14,1.6),GOLD)
	Ink._dot(c,Vector2(0,-6.5),Vector2(8,3),INK)
	Ink._dot(c,Vector2(0,-6.5),Vector2(6,1),LIGHT)
	Ink._dot(c,Vector2(0,0),Vector2(13,9),INK)
	Ink._dot(c,Vector2(0,-.5),Vector2(10,6),Color("2b555f"))
	Ink._dot(c,Vector2(0,-1.5),Vector2(9,3),Color("479997"))
	Ink._dot(c,Vector2(-2,-2.4),Vector2(4,1),WHITE)
	for s:int in [-1,1]:
		_rivets(c,Vector2(s*8,0),s)
		Ink._dot(c,Vector2(s*5,5),Vector2(3,2),GOLD)
	Ink._dot(c,Vector2(1,1),Vector2(5,1),AQUA)
	Ink._dot(c,Vector2(0,1),Vector2(1,3),AQUA)
	if sin(t*5)>.44:Ink._dot(c,Vector2(0,5),Vector2(2,1),MINT)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _calf(c:CanvasItem,p:Vector2,t:float,rig)->void:
	var drift:=sin(t*4.8)
	var s:=1. if rig.task.get("call",0)>0 or rig.task.get("dock",0)>0 else -1.
	var at:=p+Vector2(0,-1.6+drift*1.15)
	Ink._icon(c,"C070",at,27.,-.1*drift,-s)
	for j in 5:
		var u:=fposmod(t*.53+j*.21,1.)
		var bubble:=at-Vector2(s*(7+u*10),1+u*11+sin(j*2+t))
		c.draw_circle(bubble,.45+u,Color(AQUA,.72*(1-u)))
		if j==1:Ink._dot(c,bubble-Vector2(.2,.5),Vector2.ONE,WHITE)
	var a:=at+Vector2(s*3,-5)
	Ink._dot(c,a,Vector2(3,1.4),GOLD)
	if rig.task.get("call",0):
		for j in 3:
			var angle:=fposmod(t*2.+j*.333,1.)
			c.draw_arc(at,6.+angle*13.,-.51+(PI if s<0 else 0.),.51+(PI if s<0 else 0.),9,Color(AQUA,1.-angle),.75)


static func _sling(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var a:Vector2=d.actor
	var b:Vector2=rig.load_at()
	var count:=clampi(ceili(a.distance_to(b)/3.),2,54)
	var tension:float=rig.task.stress
	var hue:=GOLD.lerp(HOT,minf(1.,tension*2.2))
	var bend:=Vector2(sin(t*4.)*1.75,clampf(18.-a.distance_to(b)*.34,0.,6.))
	if rig.task.phase==rig.HOIST:bend.y=0.
	var start:=a
	for j in range(1,count+1):
		var q:=float(j)/count
		var end:=a.lerp(b,q)+bend*sin(PI*q)
		if rig.visible(d,start) and rig.visible(d,end):
			c.draw_line(start-cam,end-cam,INK,2.25)
			c.draw_line(start-cam,end-cam,hue if j%3 else BRASS,1.2)
		start=end


static func paint(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var task:Dictionary=rig.task
	if not task.is_empty():
		if task.phase!=rig.HOIST:
			_deck(rig,d,c,cam,t)
			for side:int in [-1,1]:_landing(rig,d,c,cam,t,side)
		elif rig.visible(d,rig.pulley()):
			_drum(c,rig.pulley()-cam,-task.lift*.12,GOLD)
		if not rig.whale() and task.phase!=rig.RECEIPT and not task.hold:_sling(rig,d,c,cam,t)
	if rig.visible(d,rig.anchor):
		var base:Vector2=rig.anchor-cam
		for s:int in [-1,1]:
			_rivets(c,base+Vector2(s*7,5),s)
			Ink._dot(c,base+Vector2(4*s,7),Vector2(8,2),STEEL)
		if not task.is_empty() and task.phase==rig.RECEIPT:
			Ink._halo(c,base,MINT,18.)
			_drum(c,base,t,MINT)
	var position:Vector2=rig.load_at()
	var p:=position-cam
	if not Ink.WINDOW.has_point(p) or not rig.visible(d,position):return
	var tint:=AQUA if rig.whale() else GOLD
	Ink._halo(c,p,tint,18.+1.5*sin(t*3.))
	if rig.whale():_calf(c,p,t,rig)
	else:_pod(c,p,task.get("speed",0.),t)
	if task.is_empty() or task.hold:Ink._spark(c,p-Vector2(0,13+sin(t*3.)),tint)


static func _arrow(c:CanvasItem,p:Vector2,axis:Vector2,t:float,tint:Color)->void:
	var tip:=p+axis*(20.+1.6*sin(t*5.))
	for s:int in [-1,1]:
		var rear:=tip-axis*4.8+axis.orthogonal()*2.6*s
		c.draw_line(tip,rear,INK,3.)
		c.draw_line(tip,rear,tint,1.4)
	Ink._dot(c,tip,Vector2.ONE,WHITE)


static func foreground(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var p:Vector2=d.actor-cam
	var task:Dictionary=rig.task
	if task.stress>.015:
		var vent:=p+Vector2(0,-17)
		Ink._dot(c,vent,Vector2(26,5),INK)
		var w:=roundf(23.*task.stress)
		Ink._dot(c,vent+Vector2((w-23)*.5,0),Vector2(w,2.),HOT)
		Ink._spark(c,vent+Vector2(12,0),HOT)
	var target:Vector2=rig.anchor
	var tint:=AQUA if rig.whale() else GOLD
	if task.phase==rig.RECEIPT:
		tint=MINT
		if absf(d.actor.x-rig.anchor.x)>9:target=rig.pulley()
	elif task.hold and (not rig.whale() or task.phase==rig.HOIST):
		target=rig.load_at()
		if not rig.whale():tint=HOT
	elif task.phase==rig.HOIST:
		target=rig.pulley()
	else:
		if absf(d.actor.x-rig.anchor.x)<14.:
			_arrow(c,p,Vector2.LEFT,t,GOLD)
			_arrow(c,p,Vector2.RIGHT,t,AQUA)
			return
		var side:int=rig.lane(d)
		var wall:Vector2=rig.blocked(d,side)
		target=wall if wall.is_finite() else rig.dock(side)
		if wall.is_finite() and d.surveyed(d.tile_at(wall)):
			var impact:=wall-Vector2.RIGHT*(9*side)-cam
			Ink._spark(c,impact,WHITE if sin(7*t)>.14 else GOLD)
	if d.actor.distance_to(target)>24.:_arrow(c,p,d.actor.direction_to(target),t,tint)
