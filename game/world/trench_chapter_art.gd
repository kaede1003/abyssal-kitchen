extends RefCounted
## The kitchen and its articulated bird are a projection from the plate.
## Mechanisms use the same coordinates as input, behind the player and hose.
const Ink=preload("res://game/world/depth_event_art.gd")
const Cast=preload("res://game/art/cast.gd")
const MINT:=Color("63ffdf")
const BRASS:=Color("f8bd62")
const PAPER:=Color("fff4cb")
const OXIDE:=Color("a45232")
const EDGE:=Color("17182b")
const BLUE:=Color("527ab0")
const OIL:=Color("2a415b")
const JADE:=Color("1a8a87")
const CORAL:=Color("fe744f")
const HONEY:=Color("ffe19c")


static func _line(c:CanvasItem,a:Vector2,b:Vector2,tone:Color,width:=1.)->void:
	c.draw_line(a.round(),b.round(),tone,width)


static func _star(c:CanvasItem,p:Vector2,col:Color,r:float)->void:
	var points:=PackedVector2Array()
	for i in 8:
		points.append(p+Vector2.from_angle(i*PI*.25)*r*(1. if i%2==0 else .39))
	c.draw_colored_polygon(points,col)
	Ink._dot(c,p,Vector2(1,1),PAPER)


static func _cog(c:CanvasItem,p:Vector2,r:float,t:float,live:bool)->void:
	var rim:=MINT if live else BRASS
	var metal:=JADE if live else OXIDE
	var n:=8 if r<7. else 12
	var angle:=t*(.46 if live else .24)
	for tooth in n:
		var dir:=Vector2.from_angle(angle+tooth*TAU/n)
		var end:=p+dir*r
		_line(c,end-dir*3,end+dir*1.6,EDGE,3.8)
		_line(c,end-dir*3,end+dir*.5,rim if dir.y<0 else metal,2.3)
	c.draw_circle(p,r,EDGE)
	c.draw_circle(p,r-.75,metal)
	c.draw_arc(p,r-1.31,-PI+.16,-.44,13,rim,1.)
	c.draw_circle(p,r-2.1,EDGE)
	for j in 4:
		var u:=Vector2.from_angle(angle+j*PI*.5)
		_line(c,p,p+u*(r-2),metal,1.45)
	c.draw_circle(p,r*.44,OIL)
	if live:
		Ink._halo(c,p,MINT,11.)
		_star(c,p,MINT,r*.57)
	else:
		c.draw_circle(p,r*.29,EDGE)
		c.draw_arc(p,r*.36,3.4,5.35,6,BRASS,1.)


static func _arm(c:CanvasItem,at:Vector2,tip:Vector2,side:int)->void:
	var knee:Vector2=(at+tip)*.5+Vector2(side*3,4)
	for j in 2:
		var a:=at if j==0 else knee
		var b:=knee if j==0 else tip
		_line(c,a,b,EDGE,5.)
		_line(c,a,b,OXIDE,3.)
		_line(c,a+Vector2.UP,b+Vector2.UP,BRASS)
	for joint:Vector2 in [tip,knee]:
		c.draw_circle(joint,2.6,EDGE)
		c.draw_circle(joint,1.6,BRASS)
		Ink._dot(c,joint,Vector2.ONE,OXIDE)


static func _bird(c:CanvasItem,p:Vector2,t:float,active:bool)->void:
	# Clockwork owl attendant: fan of quills, iris blink, plunger and ladle.
	var face:=p+Vector2(0,sin(t*2.2)*1.65)
	var spoon:=p+Vector2(15.+1.8*cos(t*2.6),5.+sin(t*2.6)*3.)
	var lever:=p+Vector2(-15.,2.+2.8*cos(t*2.2))
	_arm(c,p+Vector2(5,11),spoon,1)
	_arm(c,p+Vector2(-5,11),lever,-1)
	_line(c,spoon-Vector2(3,4),spoon+Vector2(4,7),EDGE,2.4)
	_line(c,spoon-Vector2(3,4),spoon+Vector2(4,7),BRASS)
	c.draw_circle(spoon+Vector2(4.,7.),2.6,OXIDE)
	Ink._dot(c,spoon+Vector2(4.,6.),Vector2(5,1),PAPER)
	_line(c,lever,p+Vector2(-13,14),BRASS,1.4)
	Ink._dot(c,p+Vector2(0,9),Vector2(16,12),EDGE)
	for j in 3:
		Ink._dot(c,p+Vector2(0,9.+j*2),Vector2(11-j,2),[OXIDE,BRASS,HONEY][j])
	Ink._dot(c,face,Vector2(22,12),EDGE)
	Ink._dot(c,face+Vector2.UP,Vector2(20,10),OXIDE)
	for side:int in [-1,1]:
		var eye:=face+Vector2(side*4.5,0)
		for j in 3:
			var feather:=face+Vector2(10*side,1+j*2)
			_line(c,feather,feather+Vector2((4.-j)*side,-4.+j+sin(t*3.)*.94),EDGE,3.2)
			_line(c,feather,feather+Vector2((4.-j)*side,-4.+j+sin(t*3.)*.94),BRASS if j==0 else OXIDE,1.65)
		c.draw_circle(eye,5.5,EDGE)
		c.draw_circle(eye,4.6,HONEY if active else BRASS)
		c.draw_circle(eye,3.6,OIL)
		c.draw_circle(eye+Vector2(.4,.65),2.9,EDGE)
		var blinking:=sin(t*2.6)>.962
		Ink._dot(c,eye,Vector2(3 if blinking else 2,1 if blinking else 3.5),MINT if active else BRASS)
		Ink._dot(c,eye-Vector2(1.6,1.6),Vector2.ONE,PAPER)
	for j in 3:
		Ink._dot(c,face+Vector2(0,3+j),Vector2(5-j*2,1),BRASS if j else HONEY)
	for side in [-1,0,1]:
		var plume:=face+Vector2(4*side,-10+abs(side))
		c.draw_circle(plume,4.65,EDGE)
		c.draw_circle(plume,3.74,HONEY)
		c.draw_circle(plume-Vector2(1,1),2.55,PAPER)
	Ink._dot(c,face-Vector2(0,6),Vector2(13,3),OXIDE)
	Ink._dot(c,face-Vector2(0,7),Vector2(13,1),BRASS)
	Ink._dot(c,face-Vector2(0,6),Vector2(3,2),MINT)


static func _gallery(c:CanvasItem,center:Vector2,t:float,active:bool)->void:
	Ink._halo(c,center,JADE if active else BLUE,42.)
	var hue:=MINT if active else BRASS
	# Toothed half-arch and circular astronomical dial behind the galley.
	for r in [27.,24.,22.]:
		c.draw_arc(center,r,PI*.94,TAU+.19,54,EDGE,3.2)
		c.draw_arc(center,r,PI*.94,TAU+.19,54,BRASS if r==24 else OXIDE,1.2)
	for i in 17:
		var u:=Vector2.from_angle(PI+i*PI/16.)
		var v:=center+u*25.75
		_line(c,v-u,v+u*(4.5 if i%4==0 else 1.7),EDGE,3.1)
		_line(c,v-u,v+u*(3. if i%4==0 else 1.),hue if i%4==0 else HONEY,1.25)
		if i%4==0:_star(c,v+u*3.,hue,2.6)
	for side in [-1,1]:
		var col:=center+Vector2(side*24,10)
		Ink._dot(c,col,Vector2(8,21),EDGE)
		Ink._dot(c,col,Vector2(6,21),OXIDE)
		Ink._dot(c,col+Vector2(-1,0),Vector2(2,21),BRASS)
		for k in [0,-8,8]:
			Ink._dot(c,col+Vector2(0,k),Vector2(9,3),EDGE)
			Ink._dot(c,col+Vector2(0,k-1),Vector2(9,1),BRASS)
		_cog(c,center+Vector2(side*22,-4),6.5,side*t*2.,active)
		_cog(c,center+Vector2(side*15,-13),4.,-side*t*2.,false)
	_bird(c,center,t,active)
	var floor_:=center+Vector2(0,18)
	for k in 5:
		Ink._dot(c,floor_+Vector2(0,2*k-3),Vector2([58,60,57,54,52][k],2),[EDGE,BRASS,OXIDE,OIL,EDGE][k])
	for j in range(-2,3):
		var v:=floor_+Vector2(j*9,3)
		Ink._dot(c,v,Vector2(6.7,4.),OXIDE)
		Ink._dot(c,v,Vector2(5,3),EDGE)
		Ink._dot(c,v,Vector2(2,2),hue)
	for n in 3:
		var age:=fposmod(t*.54+n/3.,1.)
		var pos:=center+Vector2(15.+sin(age*5.)*3.,12.-age*12.)
		c.draw_arc(pos,2.+age,2.,5.7,8,Color(PAPER,.68*(1.-age)),1.)


static func _pointer(c:CanvasItem,point:Vector2,aim:Vector2,col:Color)->void:
	var u:=aim.orthogonal()*3
	for side:int in [-1,1]:
		_line(c,point-aim*3+u*side,point,EDGE,3)
		_line(c,point-aim*3+u*side,point,col,1.5)


static func _lens(c:CanvasItem,p:Vector2,t:float)->void:
	for side in [-1,1]:
		var q:=p+Vector2(side*8.5,0)
		Ink._halo(c,q,MINT,11.)
		Ink._dot(c,q,Vector2(4,12),EDGE)
		Ink._dot(c,q,Vector2(2,9),MINT)
		for j in 2:
			_pointer(c,q+Vector2(0,-7-5*j-sin(t*7)),Vector2.UP,MINT)
	c.draw_arc(p,11.5,0,TAU,22,Color(MINT,.8),.9)
	_pointer(c,p+Vector2(0,5+2*sin(t*5)),Vector2.DOWN,PAPER)


static func _moor(d,c:CanvasItem,p:Vector2,cam:Vector2,t:float)->void:
	# Telescopic struts find a real ledge. Over deep water the assembly
	# floats on two copper pontoons instead of ending in mid-air pipes.
	for side:int in [-1,1]:
		var foot:=p+Vector2(side*18,20)
		var here:Vector2i=d.tile_at(cam+foot)
		var depth:=0.
		for j in range(1,5):
			if d.cave.solid(here.x,here.y+j):
				depth=d.center_of(here+Vector2i(0,j)).y-10-cam.y-foot.y
				break
		if depth<=0.:
			Ink._dot(c,foot+Vector2(0,4),Vector2(15,6),EDGE)
			Ink._dot(c,foot+Vector2(0,4),Vector2(13,4),OXIDE)
			Ink._dot(c,foot+Vector2(0,5),Vector2(11,1),BRASS)
			Ink._dot(c,foot+Vector2(sin(t*4.)*3,7),Vector2(6,1),MINT)
			continue
		var end:=foot+Vector2(0,depth)
		_line(c,foot,end,EDGE,5.)
		_line(c,foot,end,OIL,3.)
		_line(c,foot-Vector2.RIGHT,end-Vector2.RIGHT,OXIDE)
		for j in range(3,int(depth),12):
			Ink._dot(c,foot+Vector2(0,j),Vector2(7,3),EDGE)
			Ink._dot(c,foot+Vector2(0,j-1),Vector2(5,1),OXIDE)
		Ink._dot(c,end,Vector2(10,3),EDGE)
		Ink._dot(c,end+Vector2.UP,Vector2(8,1),OXIDE)


static func paint(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var p:Vector2=(rig.anchor-cam).round()
	var task:Dictionary=rig.task
	var online:bool=task.get("stars",0)==rig.FULL
	if Ink.WINDOW.has_point(p):
		if rig.visible(d,rig.anchor):
			var booth:Vector2=(rig.booth()-cam).round()
			var tone:=MINT if online else BRASS
			# A projected memory can extend beyond the original wall.
			# The anchors remain physical and disappear behind intact tiles.
			_line(c,p,booth+Vector2(0,19),EDGE,5.)
			_line(c,p,booth+Vector2(0,19),OXIDE,3.)
			_line(c,p+Vector2.UP,booth+Vector2(0,18),tone)
			_moor(d,c,booth,cam,t)
			_gallery(c,booth,t,online)
			Ink._halo(c,p,tone,18.)
			Ink._dot(c,p+Vector2(0,6),Vector2(20,10),EDGE)
			Ink._dot(c,p+Vector2(0,5),Vector2(18,7),OXIDE)
			Ink._dot(c,p+Vector2(0,4),Vector2(18,3),BRASS)
			Ink._dot(c,p+Vector2(0,7),Vector2(12,2),CORAL)
			Cast.item(c,p+Vector2(0,-4.),"stove",1.46)
		elif d.surveyed(d.tile_at(rig.anchor)):
			Ink._spark(c,p,BRASS)
			Ink._dot(c,p+Vector2(-5,2),Vector2(2,1),OXIDE)
	if task.is_empty() or task.returning:return
	if online:
		var target:Vector2=rig.anchor-Vector2(0,rig.HEIGHT)
		if rig.visible(d,target):_lens(c,target-cam,t)
		var seed_at:Vector2=rig.anchor-Vector2(0,rig.SEED_HEIGHT)
		if not task.caught and rig.visible(d,seed_at):
			Ink._halo(c,seed_at-cam,BRASS,19.)
			Cast.item(c,seed_at-cam+Vector2(0,1.8*sin(t*3)),"yeast",1.4)
			_pointer(c,seed_at-cam+Vector2(0,15+2.5*sin(t*3)),Vector2.DOWN,BRASS)
		return
	for i in 4:
		var w:Vector2=rig.wheel(i)
		if not rig.visible(d,w):continue
		var q:Vector2=w-cam
		var live:bool=bool(task.stars&(1<<i))
		_cog(c,q,9.,t*(1. if i%2==0 else -1.),live)
		if not rig.loom and i<3 and rig.visible(d,rig.wheel(i+1)) and d.fauna._visible(w,rig.wheel(i+1)):
			for sign_ in [-1,1]:
				var a:=q+Vector2(sign_*8,-8)
				_line(c,a,a+Vector2(0,-44),EDGE,2.)
				c.draw_dashed_line(a,a+Vector2(0,-44),BRASS if live else BLUE,1.,3.)
		if rig.glint>0. and absi(i-rig.last_gear)<=1:
			c.draw_circle(q,12.,Color(MINT if live else BRASS,rig.glint*.6))


static func foreground(rig,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var p:Vector2=rig.anchor-cam
	var body:Vector2=d.actor-cam
	var task:Dictionary=rig.task
	var seen:bool=rig.visible(d,rig.anchor)
	if task.is_empty():
		if seen:Ink._spark(c,p+Vector2(0,-19+1.8*sin(t*4)),PAPER)
		return
	if task.returning:
		var f:float=1.-(rig.sending-t)/1.35
		if f<0 or f>1 or not seen:return
		var col:=BRASS if task.choice else MINT
		var target:=p+Vector2(24.*sin(f*PI),-94.*f)
		Ink._halo(c,target,col,24.*(1.-f*.8))
		Cast.item(c,target,rig.DISH[rig.flavour] if task.choice else "signal",1.8*(1.-f*.8))
		for k in 8:
			var at:Vector2=target+Vector2.from_angle(TAU*k/8.+t*2.)*f*32.
			Ink._spark(c,at,Color(col,1.-f))
		return
	if rig.loom:
		var signs:Dictionary=rig.signal_view(d)
		rig.loom.pointer(c,body,t,signs,MINT if signs.phase=="line" else BRASS)
		if task.stars!=rig.FULL:
			for i in 4:
				var at:=body+Vector2((i-1.5)*8,-34)
				c.draw_circle(at,4.3,EDGE)
				if signs.stars&(1<<i):_star(c,at,MINT,3.5)
				else:c.draw_arc(at,2.4,0,TAU,9,BRASS,1.)
				if signs.gear>=0 and absi(i-signs.gear)<=1:
					Ink._dot(c,at+Vector2(0,5),Vector2(8,1),HONEY)
					if i==signs.gear:_pointer(c,at-Vector2(0,5),Vector2.DOWN,HONEY)
			return
	if task.stars!=rig.FULL:
		if body.distance_to(p)>300:return
		# A worn linear repeater at the pilot's shoulder mirrors all four
		# states. The highlighted bracket predicts which neighbours move.
		var near:=-1
		for i in 4:
			if d.actor.distance_to(rig.wheel(i))<=18.:near=i
		var row:=body+Vector2(-24*rig.side,12)
		for i in 4:
			var at:=row+Vector2(0,-i*8)
			c.draw_circle(at,3.9,EDGE)
			if task.stars&(1<<i):_star(c,at,MINT,3.5)
			else:c.draw_arc(at,2.4,0,TAU,9,BRASS,1.)
		if near>=0:
			var a:=row+Vector2(6,-8*mini(3,near+1)-3)
			var b:=row+Vector2(6,-8*maxi(0,near-1)+3)
			_line(c,a,b,HONEY)
			_line(c,a,a+Vector2(3,0),HONEY)
			_line(c,b,b+Vector2(3,0),HONEY)
		return
	if not seen:return
	if task.packet>=0:
		var q:=p+Vector2(-21*rig.side,-9.+sin(4*t)*1.5)
		Ink._halo(c,q,BRASS if task.packet else MINT,17.)
		Cast.item(c,q,rig.DISH[rig.flavour] if task.packet else "signal",1.45)
		_pointer(c,q+Vector2(11.*rig.side,2),Vector2.RIGHT*rig.side,PAPER)
	elif task.caught:
		var at:=p+Vector2(-25.*rig.side,-12.)
		c.draw_circle(at,13,Color(EDGE,.86))
		for i in 4:
			var a:float=i*PI*.5
			c.draw_arc(at,9.,a+.14,a+1.41,10,MINT if task.stir>i else OXIDE,1.6)
		_pointer(c,at+rig.SPOON[task.stir]*10.,rig.SPOON[task.stir],HONEY)
		Cast.item(c,at,"yeast",.78)
