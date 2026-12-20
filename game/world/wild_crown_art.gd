extends RefCounted
## World-space rig. The local hawk's folded plumage comes from the same
## native atlas as the fauna. Coverts, fan, primaries, claws and the live
## seed capsule move separately, with sockets at the collision points.
const Life=preload("res://game/field/life_art.gd")
const Shape=preload("res://game/field/life_shapes.gd")
const Mark=preload("res://game/world/deep_hunt_art.gd")
const INK:=Color("141531")
const WINE:=Color("542040")
const SPICE:=Color("ea6641")
const GOLD:=Color("ffcb6c")
const PEARL:=Color("fff9d7")
const MINT:=Color("83ffbb")
const TEAL:=Color("299998")
const MOSS:=Color("337458")
const LEAF:=Color("879f44")
const LIGHT:=Color("dcf685")
const HIGH:=Color("ff6c57")
const VIOLET:=Color("dd90ff")
const PLUME:=[SPICE,Color("ab7cfa"),Color("48cecf")]


static func _native(c:CanvasItem,no:int,p:Vector2,size:Vector2,t:float,face:=1.,tilt:=0.,shade:=Color.WHITE)->void:
	var motion:={"no":no,"face":face,"src":Shape.AREAS[no-1],"size":size,"step":t,
		"angle":tilt,"clip":1.,"kind":2 if no==3 else 0}
	Life._pose(c,motion,p,shade)


static func _feather(c:CanvasItem,a:Vector2,b:Vector2,w:float,col:Color,rim:Color)->void:
	var wing:=a.direction_to(b).orthogonal()*w
	var q:=PackedVector2Array([a,a.lerp(b,.32)-wing*.94,a.lerp(b,.72)-wing*.74,b,
		a.lerp(b,.62)+wing*.94,a.lerp(b,.24)+wing*.84])
	c.draw_colored_polygon(q,col)
	q.append(a)
	c.draw_polyline(q,INK,1.)
	c.draw_line(a.lerp(b,.36)-wing*.68,a.lerp(b,.76)-wing*.5,rim,.93)
	c.draw_line(a,b.lerp(a,.27),Color(INK,.6),.75)


static func _bee(c:CanvasItem,p:Vector2,t:float,scale:float)->void:
	var dy:=sin(t*30.)*1.1
	for side:float in [-1.,1.]:
		c.draw_line(p,p+Vector2(2.3*side,-2.5+dy)*scale,Color(PEARL,.88),1.22*scale)
	c.draw_circle(p,2.17*scale,INK)
	c.draw_circle(p,1.62*scale,GOLD)
	c.draw_line(p+Vector2.UP*scale,p+Vector2.DOWN*scale,WINE,.86*scale)
	c.draw_circle(p+Vector2(-1.,-.75)*scale,.65*scale,PEARL)


static func scouts(c:CanvasItem,p:Vector2,t:float)->void:
	Life.glow(c,p,15.,GOLD,.22)
	for j in 2:
		var angle:=t*3.1+PI*j
		_bee(c,p+Vector2(cos(angle)*8.,sin(angle*1.6)*4.),t+j,.89)
	_feather(c,p+Vector2(-4.,5.),p+Vector2(5.,-5.),2.4,SPICE,GOLD)


static func _runway(l,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var m:Dictionary=l.task
	var prev:=Vector2.INF
	for j in range(0,m.span+1,4):
		var place:Vector2=l.at(j)
		if not l.visible(d,place):
			prev=Vector2.INF
			continue
		var q:=place-cam+Vector2(0,8.+.8*sin(j*.3))
		if prev.is_finite():
			c.draw_line(prev,q,INK,4.5)
			c.draw_line(prev,q,MOSS,3.)
			c.draw_line(prev+Vector2.UP,q+Vector2.UP,LEAF,1.25)
		if j%12==4:
			var rot:=sin(j+t*1.82)
			_feather(c,q,q+Vector2(4.*m.side,5.+rot*1.6),2.,MOSS,LEAF)
			c.draw_circle(q-Vector2(0,1.4),1.25,LIGHT)
		if j%16==0:
			_feather(c,q,q+Vector2(-5.*m.side,-3.+sin(j+t*1.7)),2.,MOSS,LIGHT)
		prev=q
	if l.visible(d,l.base()):
		var root:Vector2=l.base()-cam
		Life.glow(c,root,19.,MINT,.55 if m.phase=="carry" else .17)
		_native(c,100,root+Vector2(0,9),Vector2(19,15),t,1.,.05*sin(t*3.))
		if m.phase=="carry":Mark._ring(c,root,13.,t,.92,MINT)
	if l.visible(d,l.nest()):
		var p:Vector2=l.nest()-cam
		var ripe:bool=m.phase in ["pod","carry"]
		var bright:=GOLD if ripe else MINT
		Life.glow(c,p,25.,bright,.44+.06*sin(t*5.))
		_native(c,31,p+Vector2(0,10),Vector2(29,24),t,m.side)
		if ripe:Mark._ring(c,p,13.,t,m.cut/.45,GOLD)
	if m.phase=="trail":
		for i in 3:
			var progress:=fposmod(t*.66+i*.32,1.)
			var where:Vector2=l.at(m.span*progress,-4.+sin(8.*progress+i)*2.5)
			if l.visible(d,where):_bee(c,where-cam,t+i,.86)


static func _wing(c:CanvasItem,p:Vector2,face:float,t:float,bank:float,color:Color)->void:
	# Five long primaries open to brake at the nest. A second row of
	# shorter coverts fans out beneath the leading edge.
	var hinge:=p+Vector2(2.*face,-2.)
	var sweep:=sin(t*7.4)*.34+bank
	for i in 6:
		var reach:=28.-i*1.24
		var angle:=-1.62+i*.226+sweep+.075*cos(t*6.+i*.5)
		var end:=hinge+Vector2(cos(angle)*face,sin(angle))*reach
		var root:=hinge+Vector2(i*.9*face,.3*i)
		_feather(c,root,end,3.34,WINE if i%2==0 else Color("602f51"),color)
		c.draw_line(end.lerp(root,.12),end.lerp(root,.27),GOLD,1.28)
	for i in 4:
		var ray:=Vector2.from_angle(-1.32+i*.33+sweep)*15.
		_feather(c,hinge,hinge+Vector2(ray.x*face,ray.y),2.44,color,GOLD)


static func _owl(l,c:CanvasItem,p:Vector2,t:float)->void:
	var m:Dictionary=l.task
	var face:float=-m.side if m.phase in ["pounce","lure","moth"] else m.side
	var active:bool=m.phase in ["pounce","return","feed"]
	var color:Color=PLUME[l.site.variant]
	var blink:=clampf(l.flash/.13,0.,1.)
	var tint:=Color.WHITE.lerp(Color("ffaf98"),blink)
	var flap:float=t*(1.55 if active else .75)
	var dive:float=sin(l.progress()*PI)*.52 if active else -.2
	Life.glow(c,p,34.,color,.27+blink*.36)
	# Tail ribbons follow the acceleration of the bird.
	for j in 3:
		var a:=p+Vector2(8.*face,2.+j*1.7)
		for k in 5:
			var b:=a+Vector2(5.*face,1.2*sin(t*6.+j*.42-k*.72)+(j-1)*1.1)
			c.draw_line(a,b,INK,2.45)
			c.draw_line(a,b,color if j!=1 else GOLD,1.27)
			a=b
		c.draw_circle(a,1.3,GOLD)
	_wing(c,p,face,flap,dive,color)
	_native(c,29,p+Vector2(0,11),Vector2(42.,28.),flap,face,.04*sin(t*5.)-face*dive*.15,tint)
	for j in 3:
		var root:=p+Vector2((2.+j*3.)*face,0.)
		_feather(c,root,root+Vector2((10.+j*1.6)*face,-8.+sin(flap*6.+j)),2.25,WINE,color)
	var eye:=p+Vector2(-12.*face,-5.)
	if m.crown>0:
		for i in 5:
			var tip:=eye+Vector2((-6.+4.*i)*face,-10.+2.*absf(2.-i)+sin(t*5.+i*.4)*1.1)
			_feather(c,eye,tip,2.16,color,GOLD)
			c.draw_circle(tip,1.05,PEARL)
	else:
		for i in 4:
			c.draw_line(eye+Vector2(face*i,-2.),eye+Vector2((i*2.-1.)*face,-5.+i%2),WINE,1.72)
	if m.phase in ["break","sac","feed"]:
		var spot:Vector2=p+l.weak()-l.hunter()
		var tone:=GOLD if m.crown>0 else MINT
		Life.glow(c,spot,16.,tone,.68)
		Mark._diamond(c,spot,tone,5.1)
		if blink>.3:Mark._spark(c,spot,7.5*blink,tone)


static func _cloud(l,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var m:Dictionary=l.task
	if m.phase=="beetles":
		for j in 2:
			if not (m.bugs&(1<<j)) or not l.visible(d,l.bug(j)):continue
			var q:Vector2=l.bug(j)-cam
			Life.glow(c,q,13.,HIGH,.34)
			_native(c,34,q+Vector2(0,6),Vector2(15,11),t+j,m.side,.12*sin(8.*t+j))
			c.draw_arc(q,8.,PI,TAU,12,HIGH,1.)
		return
	if m.phase=="moth" and l.visible(d,l.moth()):
		var q:Vector2=l.moth()-cam
		Life.glow(c,q,22.,VIOLET,.63)
		_native(c,3,q+Vector2(0,6),Vector2(20,13),t)
		Mark._ring(c,q,12.,t,l.progress(),VIOLET)
		for j in 4:
			var ray:=Vector2.from_angle(j*TAU/4.+t*.7)
			if fposmod(t*4+j*.24,1.)<.38:
				var jog:=ray.orthogonal()*2.
				c.draw_polyline(PackedVector2Array([q+ray*6.,q+ray*10.+jog,q+ray*13.-jog,q+ray*17.]),PEARL,1.)
		return
	if not l.combat():return
	var center:Vector2=l.base() if m.phase=="feed" else l.nest()
	if m.phase in ["break","sac"]:center=l.hunter()
	if not l.visible(d,center):return
	for i in 6:
		var phase:=t*4.5+i*1.1
		var q:=center-cam+Vector2(cos(phase)*15.,sin(phase*1.8)*8.-4.)
		_bee(c,q,t+i,.76)


static func _threat(l,c:CanvasItem,p:Vector2,t:float)->void:
	var m:Dictionary=l.task
	var k:float=l.progress()
	c.draw_circle(p,l.RADIUS,Color(HIGH,.09+.11*k))
	Mark._ring(c,p,l.RADIUS,t,k,HIGH)
	if m.phase=="quill":
		for i in 5:
			var a:=p+Vector2((i-2)*9.,-(1.-k*k)*(38.+9.*(i%2)))
			_feather(c,a-Vector2(1.,9.),a+Vector2(0,4.),2.55,SPICE,GOLD)
	else:
		for i in 3:
			var axis:=Vector2.from_angle(i*TAU/3.+t*1.7)
			var tip:=p+axis*(31.-k*13.)
			c.draw_polyline(PackedVector2Array([tip+axis*4.+axis.orthogonal()*2.,tip,tip+axis*4.-axis.orthogonal()*2.]),GOLD,1.)


static func draw(l,d,c:CanvasItem,cam:Vector2,t:float)->void:
	_runway(l,d,c,cam,t)
	var m:Dictionary=l.task
	if m.phase in ["pounce","return","quill"] and l.visible(d,l.target()):
		_threat(l,c,l.target()-cam,t)
	if l.combat() and l.visible(d,l.hunter()):
		_owl(l,c,l.hunter()-cam,t)
	_cloud(l,d,c,cam,t)
	if m.phase=="pod" and l.visible(d,l.pod()):
		var p:Vector2=l.pod()-cam
		Life.glow(c,p,22.,GOLD,.62)
		_native(c,107,p+Vector2(0,8),Vector2(16,16),t)
		Mark._ring(c,p,11.,t,1.,GOLD)


static func front(l,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var m:Dictionary=l.task
	if m.phase in ["break","sac","feed"] and l.visible(d,l.weak()):
		var p:Vector2=l.weak()-cam
		var tone:=GOLD if m.crown else MINT
		Mark._ring(c,p,9.2,t,1.-l.progress(),tone)
	elif m.phase=="carry":
		var p:Vector2=d.actor-cam+Vector2(-12.*d.facing,2.+sin(t*6.))
		Life.glow(c,p,10.,GOLD,.28)
		_native(c,107,p+Vector2(0,5),Vector2(8,9),t)
