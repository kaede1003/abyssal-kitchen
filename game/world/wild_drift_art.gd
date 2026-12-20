extends RefCounted
## A beached leviathan whose vertebrae act as a bearing. Draw only the
## pieces currently visible in the mine. Existing water and fog remain
## in front of the body. The pearl and its moving catch have a separate
## pass above the tether so the fulcrum remains legible.
const Ink=preload("res://game/world/depth_event_art.gd")
const Signs=preload("res://game/world/abyss_trials_art.gd")
const DARK:=Color("161834")
const DEEP:=Color("1d3854")
const OXIDE:=Color("3f747f")
const MINT:=Color("73d5c1")
const GLOW:=Color("96fff1")
const WINE:=Color("644569")
const BURNT:=Color("ab674e")
const BROWN:=Color("796570")
const DENTIN:=Color("bd9d83")
const BONE:=Color("eacb9a")
const IVORY:=Color("fff4d4")
const ORANGE:=Color("ff9953")
const GOLD:=Color("ffd273")
const LILAC:=Color("cdacff")


static func _rect(c:CanvasItem,x:int,y:int,w:int,h:int,col:Color)->void:
	c.draw_rect(Rect2(x,y,w,h),col)


static func _edge(c:CanvasItem,a:Vector2,b:Vector2,w:float,col:=BONE)->void:
	c.draw_line(a,b,DARK,w+2.)
	c.draw_line(a,b,BROWN,w+.5)
	c.draw_line(a-Vector2(0,.4),b-Vector2(0,.4),col,w-.4)
	c.draw_line(a-Vector2(0,1.),a.lerp(b,.73)-Vector2(0,1.),IVORY,.76)


static func _glint(c:CanvasItem,p:Vector2,hue:Color,r:=2.3)->void:
	c.draw_circle(p,r+.9,DARK)
	c.draw_circle(p,r,hue.darkened(.49))
	c.draw_circle(p-Vector2(.3,.4),r*.79,hue)
	c.draw_circle(p-Vector2(r*.32,r*.42),.72,IVORY)


static func _poly(c:CanvasItem,verts:PackedVector2Array,col:Color,edge:=DARK)->void:
	c.draw_colored_polygon(verts,col)
	verts.append(verts[0])
	c.draw_polyline(verts,edge,1.25)


static func _skull(c:CanvasItem,t:float,free:bool,ready:bool)->void:
	# Split mandible, baleen comb and hollow nasal crest. Local x faces
	# the nose, whose copper clamp sits directly on the drill contact.
	var jaw:=2.4*sin(t*2.6) if free else 0.
	var lid:=Vector2(11,0)
	var chin:=Vector2(50,11.+jaw)
	_poly(c,PackedVector2Array([Vector2(-5,1),Vector2(4,-9),Vector2(19,-9),Vector2(38,-4),
		Vector2(54,-2),Vector2(56,6),chin,Vector2(33,17),Vector2(9,13)]),DEEP)
	for i in 12:
		var root:=Vector2(21+i*2.55,-1.+i*.27)
		var tip:=root+Vector2(-1.7,9.-i*.44+sin(i*1.91))
		c.draw_line(root,tip,BROWN,1.9)
		c.draw_line(root,tip-Vector2(0,2),BONE,.86)
	var cheek:=Vector2(15,14.+jaw*.4)
	_edge(c,lid,cheek,5.2)
	_edge(c,cheek,Vector2(34,16.+jaw*.8),4.7)
	_edge(c,Vector2(33,16.+jaw*.8),chin,4.4)
	_edge(c,chin,Vector2(56,4.+jaw),3.5)
	_poly(c,PackedVector2Array([Vector2(-5,-7),Vector2(3,-15),Vector2(15,-18),Vector2(26,-14),
		Vector2(33,-9),Vector2(52,-5),Vector2(57,-2),Vector2(56,3),Vector2(30,3),
		Vector2(20,2),Vector2(14,8),Vector2(5,7),Vector2(-4,3)]),DENTIN)
	_poly(c,PackedVector2Array([Vector2(-3,-8),Vector2(5,-14),Vector2(15,-16),Vector2(24,-12),
		Vector2(32,-7),Vector2(53,-4),Vector2(54,-1),Vector2(29,0),Vector2(20,-5),
		Vector2(10,-8),Vector2(4,-3)]),BONE,BONE)
	_edge(c,Vector2(4,-14),Vector2(15,-17),2.2,IVORY)
	_rect(c,32,-6,9,1,IVORY)
	_rect(c,43,-4,7,1,IVORY)
	_rect(c,23,-3,5,1,DENTIN)
	_rect(c,48,0,4,1,BROWN)
	_rect(c,36,-1,1,3,BROWN)
	_rect(c,37,-3,1,2,BROWN)
	_rect(c,21,-11,2,1,BROWN)
	_rect(c,22,-10,3,1,BROWN)
	_rect(c,5,3,5,1,BROWN)
	_rect(c,1,1,2,2,BROWN)
	_rect(c,40,-4,5,2,BROWN)
	_rect(c,42,-4,3,1,DARK)
	# A thin crescent of warm reflected light in the eye socket.
	var socket:=Vector2(13,-4)
	c.draw_circle(socket,8.3,BROWN)
	c.draw_circle(socket,7.3,DARK)
	c.draw_circle(socket+Vector2(.3,1),5.8,DEEP)
	c.draw_arc(socket,7.7,PI*.93,PI*1.92,12,IVORY,1.6)
	c.draw_arc(socket,5.4,.4,2.75,9,OXIDE,1.2)
	_glint(c,socket+Vector2(1,sin(t*1.5)),GOLD if ready else GLOW,3.)
	for n in 3:
		var a:=Vector2(8*n+3,-13 if n!=1 else -17)
		var b:=a+Vector2(-3+sin(t*2.+n),-6-n)
		c.draw_line(a,b,OXIDE,1.4)
		Ink._dot(c,b+Vector2(2,2),Vector2(4,2),MINT)
		Ink._dot(c,b,Vector2(2,2),GLOW)
	if not free:
		_rect(c,45,-7,5,23,DARK)
		_rect(c,46,-6,3,21,BURNT)
		_rect(c,46,-6,1,19,ORANGE)
		_glint(c,Vector2(47,3),GOLD,3.6)
	else:
		_glint(c,Vector2(9,10),GLOW)
	if ready:
		for i in 3:_glint(c,Vector2(26+i*6,8+sin(i+t*2.)),ORANGE)


static func _tail(c:CanvasItem,t:float,free:bool)->void:
	for side:int in [-1,1]:
		var swing:float=(2.8 if free else 1.)*sin(t*2.7+side*.9)
		var root:=Vector2(4,0)
		var edge:=Vector2(41.,side*22.+swing)
		_poly(c,PackedVector2Array([root,Vector2(10,side*8.),Vector2(23,side*18.),edge,
			Vector2(31,side*9.+swing),Vector2(20,side*4.),Vector2(10,2.*side)]),DEEP,OXIDE)
		for i in 4:
			var k:=float(i)/4.
			var tip:=edge.lerp(Vector2(20.,2.*side),k)
			_edge(c,root+Vector2(i*3,0),tip,2.1,DENTIN)
			Ink._dot(c,tip,Vector2(2,2),MINT)
		_edge(c,root,Vector2(20.,16.*side+swing),3.2)
		_edge(c,Vector2(20.,16.*side+swing),edge,2.8)
		_glint(c,Vector2(17.,11.*side+swing),GLOW)
	_edge(c,Vector2(-8,0),Vector2(19,0),6.)
	if not free:
		_rect(c,16,-9,6,20,DARK)
		_rect(c,17,-8,4,19,BURNT)
		_rect(c,18,-8,1,19,GOLD)
		_glint(c,Vector2(19,0),GOLD,4.)
	else:_glint(c,Vector2(15,0),MINT,3.5)


# Shoulder ribs wrap forward; smaller caudal ribs fade into jointed fans.
# Each ivory arc is paired with a darker arc on the far side of the spine.
static func _rib(c:CanvasItem,p:Vector2,length:float,k:int,dir:int,t:float)->void:
	var forward:=k*dir
	var bend:=float(dir)*(7.+sin(k*1.9)*3.)
	var sway:=sin(t*1.7+k*.78)*2.
	var end_x:=float(dir)*clampf(2.*forward-5.,-13.,6.)+sway
	var far:=PackedVector2Array()
	var near:=PackedVector2Array()
	var detail:=PackedVector2Array()
	var h:=length*(.9+.1*sin(2.3*k))
	for i in 11:
		var f:=float(i)*.1
		var x:=end_x*f*f+bend*sin(PI*f)
		var y:=h*f
		far.append(p+Vector2(end_x*f-bend*sin(PI*f)*.76,y*.92))
		near.append(p+Vector2(x,y))
		detail.append(p+Vector2(x-1.,y-.5))
	c.draw_polyline(far,Color(DARK,.92),3.9)
	c.draw_polyline(far,OXIDE,1.7)
	for i in [4,7]:Ink._dot(c,far[i],Vector2(1,2),MINT)
	c.draw_polyline(near,DARK,5.)
	c.draw_polyline(near,BROWN,3.7)
	c.draw_polyline(near,DENTIN,2.3)
	c.draw_polyline(detail,BONE,.95)
	for i in [1,5,8]:
		Ink._dot(c,near[i]-Vector2(1,0),Vector2(1,2),IVORY)
	_glint(c,near[2],BONE,1.7)
	Ink._dot(c,near[-1],Vector2(3,2),MINT)
	if forward in [2,-1,5,-4]:
		for n in 3:
			var a:=near[4+n]
			var b:=a+Vector2(-4.-sway,4.+n*2)
			c.draw_line(a,b,DEEP,2.1)
			c.draw_line(a,b,OXIDE,1.)
			Ink._dot(c,b,Vector2(3,2),MINT)
			Ink._dot(c,b-Vector2(0,1),Vector2(1,1),GLOW)
		Ink._halo(c,near[7],GLOW,9.)


static func _plate(c:CanvasItem,p:Vector2,k:int,angle:float,open:bool)->void:
	var shrink:=1.-.035*absi(k)
	var raised:=sin(k*1.72)*1.6
	c.draw_set_transform(p+Vector2(0,raised),angle+.14*sin(1.4*k),Vector2(1.,shrink))
	# Hourglass-shaped centra and overlapped seams, with no square sockets.
	_edge(c,Vector2(-11,-raised),Vector2(11,-raised),4.8,BROWN)
	_poly(c,PackedVector2Array([Vector2(-9,-4),Vector2(-6,-7),Vector2(1,-6),Vector2(6,-8),
		Vector2(9,-5),Vector2(7,2),Vector2(9,5),Vector2(6,7),Vector2(1,5),
		Vector2(-5,6),Vector2(-9,3),Vector2(-7,0)]),BROWN)
	_poly(c,PackedVector2Array([Vector2(-8,-4),Vector2(-5,-6),Vector2(0,-4),Vector2(5,-6),
		Vector2(7,-4),Vector2(5,1),Vector2(7,4),Vector2(4,5),Vector2(1,2),
		Vector2(-5,4),Vector2(-7,2),Vector2(-6,-1)]),DENTIN,DENTIN)
	_rect(c,-6,-4,11,2,BONE)
	_rect(c,-7,-5,3,1,IVORY)
	_rect(c,3,-6,3,1,IVORY)
	_rect(c,-7,-2,2,4,BONE)
	_rect(c,-6,3,2,1,BONE)
	_rect(c,5,-3,1,3,BONE)
	_rect(c,3,0,2,1,BROWN)
	_rect(c,-3,-1,1,2,WINE)
	_rect(c,1,-3,1,2,BROWN)
	var hue:=MINT if open else OXIDE
	if k%3==0:
		_edge(c,Vector2(0,2),Vector2(-4,-10),3.8,DENTIN)
		_glint(c,Vector2(-2,-3),hue,2.2)
	else:
		_rect(c,-4,1,4,1,BROWN)
		Ink._dot(c,Vector2(float(k%3),-.5),Vector2(2,2),hue)
		Ink._dot(c,Vector2(2,2),Vector2(1,1),DEEP)
	if k%2==1:
		_rect(c,3,-6,2,3,OXIDE)
		_rect(c,4,-7,2,2,MINT)
		_rect(c,2,-8,1,1,GLOW)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _coral(c:CanvasItem,p:Vector2,n:int,t:float)->void:
	var tint:=MINT if n%2 else LILAC
	for k in 4:
		var a:=p+Vector2(k*2-4,0)
		var b:=a+Vector2((k-2)*2+sin(t+n),-4.-posmod(k+n,3)*3)
		var tip:=b+Vector2(1.9*sin(t*1.6+n+k),-4)
		c.draw_line(a,b,DEEP,3.)
		c.draw_line(a,b,OXIDE,1.5)
		c.draw_line(b,tip,tint,1.)
		Ink._dot(c,b+Vector2(2,1),Vector2(3,2),OXIDE)
		Ink._dot(c,tip,Vector2(2,3),tint)
		Ink._dot(c,tip-Vector2(0,1),Vector2(1,1),IVORY)
	Ink._halo(c,p-Vector2(0,9),tint,12.)


static func _room(m,d,world:Vector2,dir:int)->float:
	for j in range(1,4):
		if not m.visible(d,world+Vector2(0,20*dir*j)):return 8.+(j-1)*20
	return 65.


static func _limb(m,d,c:CanvasItem,cam:Vector2,t:float,side:int)->void:
	var jaw:bool=side==m.task.head
	var end:Vector2=m.end(side)
	if not m.visible(d,end):return
	var count:int=mini(3,m.task.east if side>0 else m.task.west)
	var above:=40.
	var below:=40.
	for i in count:
		var world:=end-Vector2(side*20*i,0)
		if not m.visible(d,world):return
		above=minf(above,_room(m,d,world,-1))
		below=minf(below,_room(m,d,world,1))
	var fixed:bool=(m.task.seal&(2 if jaw else 1))==0
	var h:=clampf((above+below)/41.,.68,1.15)
	var shift:=clampf((minf(23.,below)-minf(23.,above))*.5,-7.,7.)
	var x:float=end.x-m.anchor.x-side*(count*20-11)
	var y:float=clampf(shift+x*m.task.grade*.039,-above+9.,below-9.) if above+below>18 else 0.
	var p:Vector2=(m.anchor+Vector2(x,y)-cam).round()
	var slope:=atan(float(m.task.grade)*.039)*side
	var scale_x:float=(count*20.-6.)/(57. if jaw else 43.)
	Ink._halo(c,p+Vector2(22*side,0),GLOW if not fixed else GOLD,21.)
	c.draw_set_transform(p,slope,Vector2(side*scale_x,h))
	if jaw:_skull(c,t,not fixed,m.task.heart)
	else:_tail(c,t,not fixed)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _seam(c:CanvasItem,p:Vector2,n:int,t:float)->void:
	# Mineralised vertebrae in a wall have a small fossil face instead of
	# fully drawn bones on top of solid terrain.
	for k in 4:
		var a:=p+Vector2(4*k-7,(k*5+n)%4-2)
		Ink._dot(c,a,Vector2(4,4),BROWN)
		Ink._dot(c,a-Vector2(0,1),Vector2(3,2),DENTIN)
		if sin(t*2.7+n+k)>.83:Ink._spark(c,a,IVORY)


static func _nursery(c:CanvasItem,p:Vector2,t:float)->void:
	Ink._halo(c,p,MINT,17.+sin(t*3.))
	c.draw_circle(p,9.,DARK)
	c.draw_arc(p,8.,0.,TAU,17,MINT,1.2)
	Ink._icon(c,"O010",p,17.,.14*sin(2.2*t))
	for k in 3:
		var a:=t*1.6+k*TAU/3.
		Ink._spark(c,p+Vector2.from_angle(a)*10.,GLOW)


static func _heart(m,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if m.task.locks!=3 or m.task.heart:return
	var tail:Vector2=m.core()
	for n in range(1,m.task.well+1):
		var world:Vector2=m.anchor+Vector2.DOWN*20*n
		var p:Vector2=(world-cam).round()
		if not m.visible(d,world,true):continue
		if not m.visible(d,world):
			Ink._spark(c,p-Vector2(0,5),GOLD)
			break
		var k:=float(int(t*34.)%20)
		c.draw_dashed_line(p-Vector2(0,10),p+Vector2(0,10),Color(MINT,.78),1.,2.)
		Ink._dot(c,p+Vector2(2*sin(t*5.+n),k-10),Vector2(2,2),IVORY)
	if m.visible(d,tail):
		var p:Vector2=tail-cam
		_nursery(c,p-Vector2(0,1.7*sin(t*2.)),t)


static func paint(m,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if m.task.is_empty():
		if m.visible(d,m.anchor,true):_seam(c,(m.anchor-cam).round(),2,t)
		return
	var kmax:int=maxi(m.task.west,m.task.east)
	for k in range(-m.task.west,m.task.east+1):
		var x:=k*20.
		var world:Vector2=m.anchor+Vector2(x,0)
		var p:Vector2=(m.spine(x)-cam).round()
		if not Ink.WINDOW.has_point(p) or not m.visible(d,world,true):continue
		if not m.visible(d,world):
			_seam(c,p,k,t)
			continue
		# A level pressure plate rests just under the moving joints.
		var foot:Vector2=world-cam+Vector2(0,10)
		c.draw_line(foot-Vector2(10,0),foot+Vector2(10,0),DARK,2.1)
		c.draw_line(foot-Vector2(10,0),foot+Vector2(10,0),OXIDE,1.)
		Ink._dot(c,foot,Vector2(6,1),GLOW)
		if k>m.task.east-3 or k< -m.task.west+3:continue
		var room:=_room(m,d,world,1)
		var under:=minf(room-6.,11.+35.*(1.-absf(k-1.8*m.task.head)/kmax))
		if under>12. and k!=0:
			_rib(c,p+Vector2(0,4),under,k,m.task.head,t)
		if _room(m,d,world,-1)>24. and k%2==0 and k!=0:
			_coral(c,p-Vector2(0,4),k,t)
		elif _room(m,d,world,-1)>24. and k%2:
			var tip:=p+Vector2(6*sin(k*1.7+t*1.5),-13.-4.*sin(t+k))
			_edge(c,p-Vector2(0,5),tip,2.6,DENTIN)
			Ink._dot(c,tip,Vector2(2,2),MINT)
		_plate(c,p,k,atan(float(m.task.grade)*.039),m.task.seal==3)
	for side:int in [-1,1]:_limb(m,d,c,cam,t,side)
	if m.visible(d,m.anchor):
		var hinge:Vector2=(m.anchor-cam).round()
		c.draw_circle(hinge,10.,DARK)
		c.draw_arc(hinge,9.,0.,TAU,16,BONE,1.3)
		Ink._icon(c,"O047",hinge,16.,t*.23)
		if m.shimmer>0.:
			Ink._halo(c,hinge,GLOW,20.+m.shimmer*16.)
			Signs._arrow(c,hinge+Vector2.DOWN*17.,Vector2.DOWN,GLOW)
	_heart(m,d,c,cam,t)


static func _catch(c:CanvasItem,p:Vector2,hue:Color,full:bool,active:bool,t:float)->void:
	var ink:=GLOW if full else hue
	if full:
		Ink._halo(c,p,ink,12.)
		_glint(c,p,ink,4.4)
		Ink._spark(c,p,IVORY)
		return
	Ink._halo(c,p,ink,15.)
	Signs._rim(c,p,t*.63,ink,10. if active else 8.)
	c.draw_circle(p,4.,Color(ink,.24))
	for side:int in [-1,1]:
		var x:=p+Vector2(side*11,0)
		Ink._dot(c,x,Vector2(2,5),DARK)
		Ink._dot(c,x,Vector2(1,4),ink)


static func _amber(c:CanvasItem,p:Vector2,hue:Color,speed:float,rising:bool,t:float)->void:
	Ink._halo(c,p,hue,12.)
	for i in range(1,5):
		var at:=p+Vector2(-speed*.031*i,sin(t*4.+i)*1.4)
		Ink._dot(c,at,Vector2(3,2),Color(hue,.58-i*.10))
	_glint(c,p,hue,5.)
	var off:=Vector2.from_angle(t*.9+p.x*.14)
	c.draw_arc(p,3.8,off.angle(),off.angle()+1.75,8,IVORY,.9)
	for side:int in [-1,1]:
		var tip:=p+Vector2(side*3,(-1 if rising else 1)*6)
		c.draw_line(p+Vector2(side*4,0),tip,hue,.9)


static func _select(m,d,c:CanvasItem,cam:Vector2,t:float)->void:
	for pick in 2:
		var side:int=m.task.head if pick else -m.task.head
		var p:Vector2=m.end(side)
		if not m.visible(d,p):continue
		var at:Vector2=p-cam+Vector2(0,-24.+1.3*sin(t*3.4))
		if m.task.heart:
			c.draw_circle(at,10.,DARK)
			Ink._icon(c,"A002" if pick else "C070",at,18.)
			Signs._rim(c,at,t*.91,GOLD if pick else GLOW,11.)
		elif not (m.task.seal&(1<<pick)):
			var tip:Vector2=m.spine(p.x-m.anchor.x)-cam
			Signs._rim(c,tip,t,GOLD if pick else GLOW,10.)
			if pick:
				Signs._arrow(c,tip+Vector2(side*(16.+sin(t*4)),0),Vector2.RIGHT*side,GOLD)
				if m.task.cut>0:
					c.draw_arc(tip,12.,-PI*.5,-PI*.5+TAU*m.task.cut,28,IVORY,1.7)
			else:Ink._spark(c,at,GLOW)


static func foreground(m,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if m.task.seal!=3 or m.task.heart:
		_select(m,d,c,cam,t)
		return
	if m.task.locks==3:
		if m.visible(d,m.anchor):
			Signs._arrow(c,m.anchor-cam+Vector2.DOWN*(18.+sin(t*4.)),Vector2.DOWN,GLOW)
		return
	var dual:bool=m.site.variant==2
	for k in 2:
		var active:bool=k==m.target_id()
		if not dual and not active and not (m.task.locks&(1<<k)):continue
		var world:Vector2=m.spine(m.target(k))
		if not m.visible(d,world):continue
		var full:bool=(m.task.locks&(1<<k))!=0
		var p:Vector2=world-cam+Vector2.UP*18
		var hue:=GLOW if active and m.ready(d) else (LILAC if dual and k else GOLD)
		c.draw_line(world-cam,p,Color(hue,.52),.8)
		_catch(c,p,hue,full,active,t)
		if active and m.ready(d):Ink._spark(c,p+Vector2.UP*12.,IVORY)
	var bead:Vector2=m.bead(m.task.focus)
	if m.visible(d,bead):
		var p:Vector2=bead-cam+Vector2.UP*18
		var hue:=LILAC if dual and m.task.focus else (GLOW if m.lifted() else ORANGE)
		c.draw_line(bead-cam,p,hue,.85)
		_amber(c,p,hue,m.speed(m.task.focus),m.lifted(),t)
	if m.visible(d,m.anchor):
		var center:Vector2=m.anchor-cam+Vector2(0,20)
		var v:=Vector2(17.,m.task.grade*6.)
		c.draw_line(center-v,center+v,DARK,4.)
		c.draw_line(center-v,center+v,BONE,1.5)
		_glint(c,center+v,ORANGE,2.5)
		_glint(c,center-v,GLOW,2.5)
		_glint(c,center,IVORY,2.)
