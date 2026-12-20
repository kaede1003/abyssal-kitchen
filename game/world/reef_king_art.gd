extends RefCounted
## Native hermit crab chitin, articulated walking legs, an ammonite shell
## and a lantern-lit city on its back. Coordinates are world pixels.
const Life=preload("res://game/field/life_art.gd")
const Atlas=preload("res://game/field/life_shapes.gd")
const Patterns=preload("res://game/world/reef_king_patterns.gd")
const Mark=preload("res://game/world/deep_hunt_art.gd")
const D:=Color("100f28")
const PLUM:=Color("39234c")
const EMBER:=Color("ad3745")
const PRAWN:=Color("ef6144")
const RUST:=Color("813f38")
const BRASS:=Color("d68344")
const GOLD:=Color("ffd071")
const IVORY:=Color("fff7d9")
const WET:=Color("215068")
const TEAL:=Color("318691")
const MINT:=Color("66ffc7")
const SKY:=Color("77dfff")
const RED:=Color("ff5247")


static func rect(c:CanvasItem,x:float,y:float,w:float,h:float,tint:Color)->void:
	c.draw_rect(Rect2(Vector2(x,y).round(),Vector2(w,h)),tint)


static func _ivory(c:CanvasItem,p:Vector2,to:Vector2,r:float,color:Color)->void:
	var n:=p.direction_to(to).orthogonal()*r
	var points:=PackedVector2Array([p+n,p-n,to])
	c.draw_colored_polygon(points,color)
	points.append(p+n)
	c.draw_polyline(points,D,.86)
	c.draw_line(p+n*.6,p.lerp(to,.74),IVORY,.8)


static func _joint(c:CanvasItem,p:Vector2,r:float,tint:Color)->void:
	c.draw_circle(p,r+1.,D)
	c.draw_circle(p,r,tint.darkened(.48))
	c.draw_circle(p+Vector2(-.42,-.54),r*.78,tint)
	c.draw_circle(p+Vector2(-r*.28,-r*.46),maxf(.61,r*.27),IVORY)


static func _arm(c:CanvasItem,a:Vector2,b:Vector2,r:float,col:Color)->void:
	c.draw_line(a,b,D,r+2.)
	c.draw_line(a,b,col,r)
	var offset:=a.direction_to(b).orthogonal()*(r*.26)
	c.draw_line(a-offset,b.lerp(a,.18)-offset,BRASS,1.)
	c.draw_line(a.lerp(b,.27)-offset,a.lerp(b,.49)-offset,GOLD,.78)


static func _leg(c:CanvasItem,t:float,i:int,pace:float)->void:
	var foot:=t*pace+i*1.84
	var a:=Vector2(-9.+i*5,4.)
	var knee:=a+Vector2((i-2.5)*3.5+3.*sin(foot),-1.8+cos(foot)*1.7)
	var b:=a+Vector2((i-2.5)*5.2+4.5*sin(foot),8.-maxf(0.,cos(foot))*4.)
	_arm(c,a,knee,3.8,EMBER)
	_arm(c,knee,b,2.95,PRAWN)
	_joint(c,knee,1.78,BRASS)
	_ivory(c,b,b+Vector2(-3,3),1.48,GOLD)


static func _claw(c:CanvasItem,q:Vector2,t:float,pinch:float,broken:bool)->void:
	var base:=Vector2(-6.,4.)
	var elbow:=base+Vector2(-7+sin(t*5.)*2.,4.)
	_arm(c,base,elbow,5.,PRAWN)
	_joint(c,elbow,3.5,EMBER)
	if broken:
		for i in 3:
			var v:=elbow+Vector2(-4.,-3.+i*3)
			_ivory(c,elbow,v,1.5,BRASS)
		return
	_arm(c,elbow,q,5.,PRAWN)
	var close:=3.*pinch+sin(6.*t)
	_joint(c,q,7.,PRAWN)
	for side:float in [-1.,1.]:
		var first:=q+Vector2(-5.,side*4.)
		var end:=q+Vector2(-12.,side*(6.-close*.65))
		_arm(c,first,end,5.,EMBER if side>0 else PRAWN)
		_ivory(c,end,end+Vector2(-6.,side*(-2.5+close*.22)),2.8,IVORY)
		_ivory(c,first,first+Vector2(-3.,4.*side),1.5,BRASS)
	_joint(c,q,3.,GOLD)


static func _shell(c:CanvasItem,p:Vector2,t:float,cracked:bool)->void:
	c.draw_circle(p,18.,D)
	c.draw_circle(p,16.8,PLUM)
	c.draw_circle(p-Vector2(0,1.),15.5,WET)
	for j in 17:
		var a:=j*TAU/17.
		var ray:=Vector2.from_angle(a)
		var next:=Vector2.from_angle(a+TAU/17.)
		var root:=p+ray*10.
		var tip:=p+ray*(17.5+1.*sin(j*5.5))
		c.draw_colored_polygon(PackedVector2Array([root,tip,p+next*15.]),TEAL if j%2 else WET)
		c.draw_line(root,tip,D,.9)
		c.draw_line(tip,p+next*15.,BRASS if j%3 else GOLD,1.27)
	var spiral:=PackedVector2Array()
	for i in 44:
		spiral.append(p+Vector2.from_angle(i*.28)*(2.+i*.23))
	c.draw_polyline(spiral,D,3.2)
	c.draw_polyline(spiral,GOLD if cracked else BRASS,1.4)
	_joint(c,p,2.3,MINT)
	if cracked:
		for i in 4:
			var ray:=Vector2.from_angle(i*1.4+.8)
			c.draw_polyline(PackedVector2Array([p+ray*3,p+ray*9+ray.orthogonal()*2,p+ray*13,p+ray*17]),RED,1.+sin(t*9.+i)*.44)


static func _pagoda(c:CanvasItem,x:float,y:float,stairs:int,t:float,roof:Color)->void:
	for j in stairs:
		var w:=6-j
		var v:=y-7*j
		rect(c,x-w,v-7,w*2,8,D)
		rect(c,x-w+1,v-6,w*2-2,6,RUST)
		for column:int in [-1,1]:
			rect(c,x+column*2-1,v-5,2,4,GOLD if sin(t*3.+x+column)>.2 else BRASS)
			rect(c,x+column*(w-1),v-6,1,6,BRASS)
		var peak:=Vector2(x,v-11.)
		var a:=Vector2(x-w-2.,v-6.)
		var b:=Vector2(x+w+2.,v-6.)
		c.draw_colored_polygon(PackedVector2Array([a,peak,b]),roof)
		c.draw_polyline(PackedVector2Array([a,peak,b]),D,1.25)
		c.draw_line(a,b,D,2.6)
		c.draw_line(a+Vector2.UP,b+Vector2.UP,BRASS,1.)
		for dir:float in [-1.,1.]:
			var end:=Vector2(x+dir*(w+2.),v-6.)
			c.draw_line(end,end+Vector2(dir*1.6,-2.),GOLD,1.)
	if stairs>1:
		var pole:=Vector2(x,y-7*stairs-2)
		c.draw_line(pole,pole+Vector2.UP*7.,GOLD,1.15)
		for j in 8:
			rect(c,x+j,pole.y-7+sin(t*5.-j*.7),1.,3 if j<6 else 2,PRAWN if j%4 else GOLD)


static func _citadel(c:CanvasItem,t:float,war:bool)->void:
	rect(c,-10,-21,39,5,D)
	rect(c,-9,-20,37,2,BRASS)
	for i in 8:
		rect(c,-8+i*5,-18,3,2,WET)
		if i%2==0:_joint(c,Vector2(-6+i*5,-16),1.16,GOLD if war else MINT)
	Life.glow(c,Vector2(7,-26.),29.,GOLD,.24+.035*sin(t*2.))
	_pagoda(c,-3,-20,1,t,TEAL)
	_pagoda(c,20,-20,1,t+.8,TEAL)
	_pagoda(c,8,-21,2,t+.4,EMBER if war else TEAL)
	# Two copper ballistas hinged to the parapet.
	for side:float in [-1.,1.]:
		var foot:=Vector2(9+20.*side,-21.)
		var end:=foot+Vector2(side*7.,-4.+sin(t*3.+side))
		if not war:
			var lantern:=foot+Vector2(2.2*side+sin(t*2.+side),7.8)
			c.draw_line(foot,lantern,BRASS,.8)
			_joint(c,lantern,1.72,PRAWN)
			Life.glow(c,lantern,8.,GOLD,.6)
		_arm(c,foot,end,2.,BRASS)
		_joint(c,foot,2.16,GOLD)
		if war:Mark._spark(c,end,2.+sin(t*17.),RED)


static func _beast(h,c:CanvasItem,p:Vector2,t:float)->void:
	var m:Dictionary=h.task
	var fast:bool=m.phase in ["charge","siege"]
	var pace:=12. if fast else 5.
	var tilt:=.046*sin(t*pace*.5)
	Life.glow(c,p,42.,MINT if m.phase=="split" else PRAWN,.27)
	c.draw_set_transform(p.round(),0.,Vector2(m.side,1))
	for i in 6:_leg(c,t,i,pace)
	_shell(c,Vector2(9,-6),t,m.wall<=66)
	var reef:Rect2=Atlas.AREAS[7]
	# The upper 27 atlas rows contain the juvenile's flat stone. Give
	# this adult its own spiral shell while keeping the native face.
	reef.position.y+=27.
	reef.size.y-=27.
	c.draw_texture_rect_region(Life.ATLAS,Rect2(-18.,-5.,44.,16.),reef,Color.WHITE)
	c.draw_set_transform(p.round(),tilt,Vector2(m.side,1))
	_citadel(c,t,m.phase=="siege")
	if m.phase=="siege":
		var lantern_hue:Color=Patterns.color(h)
		var power:=sin(PI*clampf(h.progress(),0.,1.))
		Life.glow(c,Vector2(10,-30),20.,lantern_hue,.24+.23*power)
		for j in 3:
			var pylon:=Vector2(-4+j*12,-30-6*int(j==1))
			_joint(c,pylon,1.5+power*.54,lantern_hue)
		for s:int in [-1,1]:
			var bow:=Vector2(9+s*27,-25+sin(t*3.+s))
			Life.glow(c,bow,10.,lantern_hue,.48)
			Mark._spark(c,bow,2.6,lantern_hue)
	c.draw_set_transform(p.round(),0.,Vector2(m.side,1))
	# Flexible feelers on either side of the rostrum, clear of the eyes.
	for j in 2:
		var last:=Vector2(-4.-2.*j,-1.)
		for i in range(1,7):
			var q:=Vector2(-4.-2.*j-2.1*i,-1.-(1.+j*.44)*i+sin(t*4.-i*.55)*i*.28)
			c.draw_line(last,q,BRASS if i<5 else GOLD,1.14-i*.07)
			last=q
	var pivot:=Vector2(-18.,0.)
	if m.phase=="pin":pivot=(h.weak()-h.king())*Vector2(m.side,1)
	_claw(c,pivot,t,h.progress() if m.phase=="charge" else 0.,m.claw==0)
	c.draw_set_transform(Vector2.ZERO)
	if h.flash>0.:
		Life.glow(c,p,27.,IVORY,h.flash*3.4)
		Mark._spark(c,p,h.flash*42.,GOLD)


static func _bridge(h,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var prev:=Vector2.INF
	for i in range(0,h.task.span+1,8):
		var point:Vector2=h.pos(i)
		if not h.clear(d,point):prev=Vector2.INF;continue
		var q:=point-cam+Vector2(0,8.)
		if prev.is_finite():
			var root:=prev.min(q)
			rect(c,root.x,root.y,8.,4,D)
			rect(c,root.x,root.y,7.,2,WET)
			rect(c,root.x,root.y,7.,1,TEAL)
			if i%24==0:
				_arm(c,q,q+Vector2(0,5),2.,WET)
				_joint(c,q+Vector2(0,4.),1.5,GOLD)
			else:
				var drop:=sin(t*2.+i)*1.1
				c.draw_line(q,q+Vector2(drop,4.+drop),RUST,.8)
		prev=q
	for x:float in [0.,float(h.task.span)]:
		if not h.clear(d,h.pos(x)):continue
		var p:Vector2=h.pos(x)-cam
		_arm(c,p+Vector2(0,9.),p-Vector2(0,5.),3.,BRASS)
		_joint(c,p-Vector2(0,6.),3.,SKY)
		Life.glow(c,p-Vector2(0,6.),14.,SKY,.51)


static func _orb(c:CanvasItem,p:Vector2,t:float)->void:
	Life.glow(c,p,24.,SKY,.71)
	var prev:=p
	for i in 9:
		var q:=p+Vector2(sin(t*6.-i*.62)*i*.53,i*1.5)
		c.draw_line(prev,q,Color(SKY,.91-i*.08),5.-i*.5)
		c.draw_line(prev,q,Color(IVORY,.86-i*.09),1.5-i*.14)
		prev=q
	_joint(c,p,5.7,SKY)
	for side:float in [-1.,1.]:
		_ivory(c,p+Vector2(side*3.,0.),p+Vector2(side*8.,-5.+sin(6.*t)),1.96,MINT)
		_joint(c,p+Vector2(side*2.,0.),.96,D)
	Mark._diamond(c,p+Vector2(0,-5.),MINT,3.2)


static func _bell(c:CanvasItem,p:Vector2,t:float)->void:
	Life.glow(c,p,20.,GOLD,.62)
	c.draw_circle(p+Vector2.UP*6.,2.8,GOLD,false,1.)
	_joint(c,p+Vector2(1.7*sin(t*6.),5.),2.15,GOLD)
	c.draw_circle(p,6.,D)
	c.draw_circle(p,5.,BRASS)
	c.draw_arc(p,5.,PI,TAU,12,GOLD,1.25)
	c.draw_line(p+Vector2(-6.,3.),p+Vector2(6.,3.),D,4.)
	c.draw_line(p+Vector2(-6.,3.),p+Vector2(6.,3.),GOLD,2.)
	Mark._diamond(c,p,RED,3.7)


static func _warnings(h,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var m:Dictionary=h.task
	var k:float=h.progress()
	if m.phase=="charge":
		var a:Vector2=h.pos(m.span)-cam
		var b:Vector2=h.root_pos()-cam
		c.draw_line(a,b,Color(RED,.11+.13*k),26.)
		for side:float in [-1.,1.]:
			c.draw_line(a+Vector2(0,side*13.),b+Vector2(0,side*13.),Color(RED,.75),1.)
		Mark._lane(c,a,b,t,k,RED)
		for j in 3:
			var q:=b+Vector2(0,-14.-fposmod(22.*t+j*9.,27.))
			c.draw_polyline(PackedVector2Array([q+Vector2(-3.,3.),q,q+Vector2(3.,3.)]),SKY,1.4)
	elif m.phase=="ebb":
		var bottom:Vector2=h.root_pos()-cam-Vector2(0,19.)
		var upper:=bottom-Vector2(0,92.)
		c.draw_line(bottom,upper,Color(RED,.17),33.)
		for j in 4:
			var q:=bottom-Vector2(0,fposmod(j*23.+t*55.,92.))
			c.draw_arc(q,12.,PI,TAU,20,SKY,1.54)
		Mark._lane(c,upper,bottom,t,k,GOLD)
	elif m.phase=="siege":
		Patterns.paint(h,d,c,cam,t)
	elif m.phase in ["orb","bell","escort"] and m.clock>m.duration-1.24:
		if not h.clear(d,h.target()):return
		var point:Vector2=h.target()-cam
		k=1.-(m.duration-m.clock)/1.24
		var radius:=19.
		c.draw_circle(point,radius,Color(RED,.12))
		Mark._ring(c,point,radius,t,k,RED)
		c.draw_arc(point,radius*(1.-.97*k),0.,TAU,48,Color(GOLD,.66),1.2)
		for i in 4:
			var ray:=Vector2.from_angle(TAU*i/4.)
			c.draw_line(point+ray*(radius+3.),point+ray*(radius-3.),IVORY,1.12)
		# A broad arc makes the flight legible even in a dark one-tile cut.
		var origin:Vector2=h.king()-cam+Vector2(14.,-26.)
		var stone:=origin.lerp(point,k)+Vector2.UP*(sin(k*PI)*32.)
		Life.glow(c,stone,18.,RED,.57)
		_joint(c,stone,5.5,PRAWN)
		Mark._diamond(c,stone,GOLD,4.)


static func _shield(c:CanvasItem,p:Vector2,t:float,open:bool)->void:
	if open:Life.glow(c,p,19.,MINT,.67)
	for side:float in [-1.,1.]:
		var offset:=side*(8. if open else 2.6)
		var a:=p+Vector2(offset,-7.)
		var b:=p+Vector2(offset+side*1.,5.)
		_arm(c,a,b,4.,WET)
		c.draw_line(a,b,MINT if open else BRASS,1.2)
		_joint(c,a,1.6,MINT if open else GOLD)
	if open:
		Mark._diamond(c,p,MINT,6.4)
		Mark._ring(c,p,9.4,t,.92,MINT)
	else:
		_joint(c,p,3.8,GOLD)
		c.draw_line(p+Vector2(-2.,0.),p+Vector2(2.,0.),D,1.9)


static func draw(h,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var m:Dictionary=h.task
	_bridge(h,d,c,cam,t)
	_warnings(h,d,c,cam,t)
	if h.clear(d,h.king()):
		_beast(h,c,h.king()-cam,t)
	if m.phase in ["orb","escort","bell"] and h.clear(d,h.beacon()):
		var p:Vector2=h.beacon()-cam
		if m.phase=="orb":_orb(c,p,t)
		if m.phase=="bell":_bell(c,p,t)
		Mark._ring(c,p,13.,t,1.-h.progress(),GOLD if m.phase=="bell" else MINT)


static func front(h,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if h.task.phase=="siege":Patterns.front(h,d,c,cam,t)
	var m:Dictionary=h.task
	if m.bubble or h.absorbed>0.:
		var b:Vector2=d.actor-cam
		var r:float=15.+sin(t*4.)+h.absorbed*22.
		c.draw_circle(b,r,Color(SKY,.08))
		c.draw_arc(b,r,.23,TAU-.2,56,Color(SKY,.78),1.)
		c.draw_arc(b,r-.9,PI*1.14,PI*1.51,17,IVORY,1.2)
		if m.phase=="escort":_orb(c,b+Vector2(-11.,-10.),t)
	if m.phase in ["pin","siege","split"] and h.clear(d,h.weak()):
		var p:Vector2=h.weak()-cam
		match m.phase:
			"pin":
				Mark._ring(c,p,9.4,t,1.-h.progress(),GOLD)
				Mark._diamond(c,p,GOLD,5.5)
			"siege":
				_shield(c,p,t,h.exposed())
				if h.clang>.36:Mark._spark(c,p,6.,IVORY)
			"split":
				if m.clock<.48:return
				Mark._ring(c,p,10.,t,1.,RED)
				Mark._diamond(c,p,RED,6.2)
				if h.clear(d,h.latch()):
					var q:Vector2=h.latch()-cam
					Mark._ring(c,q,10.,t,m.cut/.43,MINT)
					c.draw_arc(q+Vector2.UP*2.,3.4,PI,TAU,11,IVORY,1.6)
					_joint(c,q,4.,MINT)


static func after(c:CanvasItem,p:Vector2,side:int,k:float,alive:bool)->void:
	if k>=1.:return
	var tint:=MINT if alive else RED
	Life.glow(c,p,63.,tint,.55*(1.-k))
	if alive:
		c.draw_set_transform(p+Vector2(-side*58.*k,3.*sin(k*22.)),0.,Vector2(side,1.)*(1.-k*.58))
		c.draw_texture_rect_region(Life.ATLAS,Rect2(-15.,-8.,30.,18.),Atlas.AREAS[7],Color(1,1,1,1.-k*k))
		c.draw_set_transform(Vector2.ZERO)
	for i in 19:
		var ray:=Vector2.from_angle(i*TAU/19.)
		var q:=p+ray*(9.+(2.*k-k*k)*(25.+20.*sin(i*7.2)))+Vector2.DOWN*(44.*k*k)
		var edge:=Vector2.from_angle(i*3.1+7.*k)*(4.3-3.*k)
		c.draw_line(q-edge,q+edge,Color(D,1.-k),2.5)
		c.draw_line(q-edge,q+edge,Color(GOLD if i%3==1 else tint,1.-k),1.5)
