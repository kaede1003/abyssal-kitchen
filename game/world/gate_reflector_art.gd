extends RefCounted
## The mirrors share a pedestal shape and colors with the ancient gate.
## Gold is the warning, turquoise the interaction. No game RNG is used.
const Ink=preload("res://game/world/depth_event_art.gd")
const EDGE:=Color("101629")
const BRONZE:=Color("a56146")
const DUCK:=Color("477279")
const GOLD:=Color("ffbf54")
const LIGHT:=Color("71ffec")
const WHITE:=Color("fff7e0")


static func _gem(c:CanvasItem,p:Vector2,hue:Color,w:float)->void:
	var vertices:=PackedVector2Array([p-Vector2(0,6),p+Vector2(w,0),p+Vector2(0,6),p-Vector2(w,0),p-Vector2(0,6)])
	c.draw_colored_polygon(vertices,hue.darkened(.36))
	c.draw_polyline(vertices,EDGE,1.8)
	c.draw_colored_polygon(PackedVector2Array([p-Vector2(0,5),p+Vector2(w-.4,0),p+Vector2(0,1),p-Vector2(w-.5,0)]),hue)
	c.draw_line(p-Vector2(0,4.6),p+Vector2(0,3.2),hue.lightened(.45),1.)
	Ink._dot(c,p-Vector2(.8,1.6),Vector2.ONE*1.45,WHITE)


static func _mirror(rig,d,c:CanvasItem,p:Vector2,t:float,side:int,light:int)->void:
	var warning:=side==light
	var held:bool=rig.shield>0 and rig.arm==side
	var on:bool=warning and rig.ready(d)
	var ink:=LIGHT if on or held else (GOLD if warning else DUCK)
	var pulse:=.5+.5*sin(t*9.)
	if warning or held:Ink._halo(c,p,ink,15.+4.*pulse)
	c.draw_circle(p,8.45,Color(EDGE,.88))
	c.draw_arc(p,7.4,0,TAU,20,BRONZE,1.5)
	c.draw_arc(p,7.3,3.4,5.3,9,ink,1.)
	for s:int in [-1,1]:
		var at:=p+Vector2(s*7,1)
		Ink._dot(c,at,Vector2(3,6),EDGE)
		Ink._dot(c,at-Vector2(0,.5),Vector2(1.6,4.),BRONZE)
		Ink._dot(c,at-Vector2(0,1),Vector2.ONE*1.3,ink)
		var toe:=p+Vector2(3*s,7)
		c.draw_line(toe,toe+Vector2(3*s,2),EDGE,2.2)
		c.draw_line(toe,toe+Vector2(3*s,2),BRONZE,1.)
	_gem(c,p,ink,3.4+pulse*.9)
	if warning:
		var m:Dictionary=d.fauna.guardian
		var span:=TAU*clampf(float(m.timer)/m.duration,0.,1.)
		c.draw_arc(p,10.,-PI*.5,span-PI*.5,32,EDGE,1.8)
		c.draw_arc(p,10.,-PI*.5,span-PI*.5,32,ink,1.)
		for j in 4:
			var a:=Vector2.from_angle(j*PI*.5)
			var tip:=p+a*(11.+(0. if on else 1.6+pulse))
			c.draw_line(tip,tip+a*2.6,ink,1.4)
		if on:
			for j in 3:
				var q:=p+Vector2.from_angle(j*TAU/3.+t*2.)*13.
				Ink._spark(c,q,LIGHT)
	elif rig.cooldown>0:
		c.draw_arc(p,9.,-PI*.5,TAU*(1.-rig.cooldown/rig.COOL)-PI*.5,28,Color(LIGHT,.72),.75)


static func _field(rig,c:CanvasItem,p:Vector2,t:float)->void:
	var alive:bool=rig.shield>0.
	if alive:
		for j in 3:
			var a:=t*2.6+TAU/3.*j
			var span:=TAU/3.-.29
			c.draw_arc(p,17.,a,a+span,14,Color(LIGHT,.19),4.)
			c.draw_arc(p,17.,a,a+span,14,LIGHT,1.1)
			Ink._dot(c,p+Vector2.from_angle(a)*17.,Vector2.ONE*2.,WHITE)
	if rig.burst<=0:return
	var progress:float=1.-rig.burst/.38
	var angle:float=rig.impact.angle()
	var r:=15.+progress*21.
	c.draw_arc(p,r,angle-1.18,angle+1.18,24,Color(LIGHT,1.-progress),2.4)
	for j in 9:
		var direction:=Vector2.from_angle(angle+(j-4)*.33)
		var spark:=p+direction*(r+progress*(16.+j%3*8))
		c.draw_line(spark,spark-direction*(4.-progress*2.),Color(GOLD if j%2 else LIGHT,1.-progress),1.2)


static func paint(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var side:int=rig.charging(d)
	for s:int in [-1,1]:
		var p:Vector2=(rig.point(d,s)-cam).round()
		if Ink.WINDOW.has_point(p) and rig.visible(d,s):_mirror(rig,d,c,p,t,s,side)
	if rig.shield>0 or rig.burst>0:_field(rig,c,d.actor-cam,t)
