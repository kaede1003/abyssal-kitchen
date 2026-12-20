extends RefCounted
## Native hermit crab chitin, articulated walking legs, an ammonite shell
## and a lantern-lit city on its back. Coordinates are world pixels.
const Frames=preload("res://game/art/side/siege/siege_frames.gd")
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


static func _leg(c:CanvasItem,root:Vector2,toe:Vector2,i:int)->void:
	var way:=1. if i>=3 else -1.
	var hip:=root+Vector2(-7.+i*4.6,2.1)
	var reach:=hip.distance_to(toe)
	var knee:=hip.lerp(toe,.47)+Vector2(way*maxf(5.,9.-reach*.18),-maxf(1.4,6.7-.26*reach))
	var ankle:=toe+Vector2(way*2.4,-3.4)
	var hot:=PRAWN if i%2==1 else RUST
	_arm(c,hip,knee,3.8,EMBER)
	_arm(c,knee,ankle,2.95,hot)
	_joint(c,knee,1.78,BRASS)
	_ivory(c,knee,knee+Vector2(way*3.5,-2.6),1.45,hot)
	_ivory(c,ankle,toe,1.82,GOLD)


static func _claw(c:CanvasItem,base:Vector2,q:Vector2,t:float,wind:float,drive:float,broken:bool)->void:
	var elbow:=base.lerp(q,.46)+Vector2(1.8+wind*4.,5.+sin(t*5.)+2.7*wind-drive*3.1)
	_arm(c,base,elbow,5.4,PRAWN)
	_joint(c,elbow,3.15,EMBER)
	if broken:
		for i in 3:
			var v:=elbow+Vector2(-4.,-3.+i*3)
			_ivory(c,elbow,v,1.5,BRASS)
		return
	_arm(c,elbow,q,5.,PRAWN)
	var close:=3.*drive-3.5*wind+sin(6.*t)
	var axis:=Vector2.LEFT.rotated(.6*wind-.21*drive)
	var jaw:=axis.orthogonal()
	_joint(c,q,7.,PRAWN)
	for side:float in [-1.,1.]:
		var first:=q+axis*5.+jaw*side*4.
		var end:=q+axis*12.+jaw*side*(6.-close*.87)
		_arm(c,first,end,5.,EMBER if side>0 else PRAWN)
		_ivory(c,end,end+axis*6.+jaw*side*(-2.5+close*.1),2.8,IVORY)
		_ivory(c,first,first+axis*3.+jaw*side*4.,1.5,BRASS)
	_joint(c,q,3.,GOLD)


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


static func _wheel(c: CanvasItem, p: Vector2, t: float, broken: bool) -> void:
	var angle := t*1.45 if not broken else -.64 + .09*sin(t*4.)
	c.draw_circle(p, 8., D)
	c.draw_arc(p, 6.8, angle, angle + (4.7 if broken else TAU), 16, BRASS, 1.35)
	for i in (6 if broken else 8):
		var v := Vector2.from_angle(angle + i*PI*.25)
		var paddle := p + v*8.4
		c.draw_line(p, paddle, RUST, 1.7)
		c.draw_line(paddle - v.orthogonal()*2., paddle + v.orthogonal()*2., D, 3.)
		c.draw_line(paddle - v.orthogonal()*2., paddle + v.orthogonal()*2., TEAL, 1.6)
		c.draw_line(p + v*3., p + v*6., GOLD, .72)
	_joint(c, p, 2.4, MINT if broken else SKY)


static func _parapet(c: CanvasItem, x: float, t: float, sunk: bool) -> void:
	rect(c, x-6, -26, 12, 6, D)
	for i in 3:
		var at := Vector2(x-5+i*4, -30.+(i%2)*4. + (3. if sunk else 0.))
		rect(c, at.x, at.y, 3, -20.-at.y, D)
		rect(c, at.x, at.y, 2, -21.-at.y, RUST if sunk else WET)
		rect(c, at.x, at.y, 3, 1, BRASS)
		if sunk:
			var smoke := fposmod(t*1.5 + i*.45 + x*.27, 1.)
			var ash := at + Vector2(2.*sin(5.*smoke+x), -9.*smoke)
			rect(c, ash.x, ash.y, 1.7, 1.7, Color(GOLD, 1.-smoke))


static func _ballista(c: CanvasItem, foot: Vector2, side: float, t: float,
		fire: bool, cut: bool, hue: Color) -> void:
	if cut:
		# The bowstring is gone and the two limbs hang on the pivot for the
		# rest of this volley. No firing glint survives the interception.
		for i in 2:
			var splinter := foot + Vector2(side*(4.+i*3.), 4.-i*5.+sin(t*5.+side)*.9)
			_arm(c, foot, splinter, 1.6, RUST)
			_ivory(c, splinter, splinter+Vector2(side*2.6, 1.5), 1.25, MINT)
		_joint(c, foot, 2.2, MINT)
		return
	var ray := Vector2(side, -.48 + .1*sin(t*3.+side)).normalized()
	var n := ray.orthogonal()
	var bow := foot + ray*(10. if fire else 6.)
	_arm(c, foot, bow, 2.2, BRASS)
	if fire:
		for dir: float in [-1., 1.]:
			var hook := bow + n*dir*6. - ray*3.2
			_arm(c, bow, hook, 1.6, TEAL)
			c.draw_line(hook, foot, IVORY, .83)
		_ivory(c, bow+ray, bow+ray*7., 2.6, hue)
		Life.glow(c, bow+ray*6., 11., hue, .54)
		Mark._spark(c, bow+ray*6., 2.25, hue)
	_joint(c, foot, 2.16, GOLD)


static func _citadel(c:CanvasItem,t:float,m:Dictionary,hue:Color)->void:
	var war: bool = m.phase == "siege"
	var pattern: Dictionary = m.get("pattern", {})
	var band: int = 4 if m.phase == "split" else pattern.get("band", 0)
	var cut: bool = pattern.get("cut", false)
	var armed: bool = war and pattern.get("form", "") in ["lance", "storm"]
	rect(c,-10,-21,39,5,D)
	rect(c,-9,-20,37,2,BRASS)
	for i in 8:
		rect(c,-8+i*5,-18,3,2,WET)
		if i%2==0:_joint(c,Vector2(-6+i*5,-16),1.16,GOLD if war else MINT)
	Life.glow(c,Vector2(7,-26.),29.,MINT if cut else hue,.24+.035*sin(t*2.))
	match band:
		0: # Open port. Three intact roofs and the pennant of the high keep.
			_pagoda(c,-3,-20,1,t,TEAL)
			_pagoda(c,20,-20,1,t+.8,TEAL)
			_pagoda(c,8,-21,3 if war else 2,t+.4,EMBER if war else TEAL)
		1: # The forward mast has snapped. Its severed cable swings loose.
			_parapet(c,-4,t,false)
			_pagoda(c,20,-20,2,t+.8,TEAL)
			_pagoda(c,8,-21,2,t+.4,EMBER)
			var mast := Vector2(-14,-35)
			_arm(c,Vector2(-2,-24),mast,2.,BRASS)
			var hook := mast + Vector2(2.*sin(t*4.),9.)
			c.draw_line(mast,hook,D,2.)
			c.draw_line(mast,hook,GOLD,.85)
			_joint(c,hook,1.6,PRAWN)
		2: # The water wheel lifts above the shattered quay.
			_pagoda(c,20,-20,1,t+.8,TEAL)
			_pagoda(c,9,-21,2,t+.4,EMBER)
			_wheel(c,Vector2(-4,-29),t,false)
		3: # Siege towers extend paired iron stakes over the low centre roof.
			_pagoda(c,8,-21,1,t+.4,EMBER)
			for side: float in [-1.,1.]:
				var x := 9.+side*13.
				_parapet(c,x,t,false)
				var base := Vector2(x,-28.)
				var tip := base + Vector2(side*5.,-10.+1.4*sin(t*4.))
				_arm(c,base,tip,4.,EMBER)
				_ivory(c,tip,tip+Vector2(side*4.,-6.),3.,GOLD)
				_joint(c,base,2.6,BRASS)
		4: # Sinking. Only the split wheel and the smoking deck remain.
			_wheel(c,Vector2(8,-25),t,true)
			_parapet(c,-4,t,true)
			_parapet(c,21,t+.4,true)
			for side: float in [-1.,1.]:
				_ivory(c,Vector2(8+side*7.,-22),Vector2(8+side*12.,-34),2.3,BRASS)
	for side:float in [-1.,1.]:
		var foot:=Vector2(9+20.*side,-21.)
		if not war and band==0:
			var lantern:=foot+Vector2(2.2*side+sin(t*2.+side),7.8)
			c.draw_line(foot,lantern,BRASS,.8)
			_joint(c,lantern,1.72,PRAWN)
			Life.glow(c,lantern,8.,GOLD,.6)
		_ballista(c,foot,side,t,armed,cut or m.phase=="split",hue)


static func _steps(m:Dictionary)->float:
	if m.has("pace") and m.phase!="split":return m.pace
	if m.phase=="pin":return smoothstep(0.,6.,m.span-19.-m.x)
	if m.phase=="split":return smoothstep(0.,8.,absf(m.span*.62-m.x))
	var k:float=m.clock/m.duration
	if m.phase=="charge":return smoothstep(.54,.62,k)*(1.-smoothstep(.92,.99,k))
	if m.phase!="siege":return 0.
	var start:=.02
	var stop:=.96
	match m.pattern.form:
		"march":start=.24;stop=.98
		"clasp":start=.07;stop=.72
		"pursuit":start=.49;stop=.97
		"surge":start=.55;stop=.98
	var stride:=smoothstep(0.,18.,absf(m.pattern.start-m.pattern.end))
	return stride*smoothstep(start,start+.09,k)*(1.-smoothstep(stop-.08,stop,k))


static func _beast(h,c:CanvasItem,p:Vector2,t:float)->void:
	var m:Dictionary=h.task
	var index:=Frames.crab(h)
	var sockets:Array=Frames.Sockets.CITADEL[index]
	# Keep the heavy underside above the bridge while the leg motors
	# absorb most of the vertical motion at the vulnerable breastplate.
	var steps:=_steps(m)
	var stride:float=TAU*m.x/19.
	var chassis:=Vector2(0.,-7.6-sin(m.age*3.)+steps*.94*cos(2.*stride-.8))
	var hip:=Vector2(sockets[0],sockets[1])+chassis
	var shell:=Vector2(sockets[2],sockets[3])+chassis
	var tilt:float=sockets[8]
	var axis:=Vector2(m.side,1.)
	var floor_y:float=8.-sin(m.age*3.)*2.
	var profile:=floori(index/24.)
	var beat:=index%24
	var hue:Color=Patterns.color(h) if m.phase=="siege" else GOLD
	Life.glow(c,p,42.,MINT if m.phase=="split" else PRAWN,.27)
	c.draw_set_transform(p,0.,axis)
	for i in [0,2,4]:_leg(c,hip,Frames.foot(m.x,i,floor_y,steps),i)
	if Game.settings.motion and profile>0 and beat>=13 and beat<19:
		var tip:=Vector2(sockets[6],sockets[7])+chassis
		for j in range(1,4):
			var before:Array=Frames.Sockets.CITADEL[index-j]
			var last:=Vector2(before[6],before[7])+chassis
			c.draw_line(last,tip,Color(hue,.66-.16*j),2.7-.54*j)
			tip=last
	Frames.draw(c,chassis,1,index)
	if m.get("pattern",{}).get("band",0)>=3 or m.phase=="split":
		for i in 4:
			var ray:=Vector2.from_angle(i*1.4+.8+tilt)
			c.draw_polyline(PackedVector2Array([shell+ray*3,shell+ray*9+ray.orthogonal()*2,shell+ray*13,shell+ray*17]),RED,1.+sin(t*9.+i)*.34)
	for i in [1,3,5]:_leg(c,hip,Frames.foot(m.x,i,floor_y,steps),i)
	# The dock is hinged to the shell. Its tower, flags and rigging retain
	# their current district damage state and individual recoil.
	var origin:=p+axis*(shell-Vector2(9,-6).rotated(tilt))
	c.draw_set_transform(origin,tilt*m.side,axis)
	_citadel(c,t,m,hue)
	if m.phase=="siege" and not m.pattern.cut:
		var power:=sin(PI*clampf(h.progress(),0.,1.))
		Life.glow(c,Vector2(10,-25),20.,hue,.18+.2*power)
	c.draw_set_transform(p,0.,axis)
	var wind:=0.
	var drive:=0.
	var pivot:=Vector2(-18.,-3.)
	if m.phase=="pin":
		# The shootable pivot remains over its true segment, even when
		# the tower is pitching back after a lunge.
		pivot=(h.weak()-h.king())*axis
	elif m.phase=="charge":
		var k:float=h.progress()
		wind=smoothstep(.12,.54,k)*(1.-smoothstep(.54,.76,k))
		drive=smoothstep(.56,.83,k)
		pivot+=Vector2(6.*wind-12.*drive,-10.*wind+4.*drive)
	_claw(c,hip+Vector2(-5.,2.),pivot,t,wind,drive,m.claw==0)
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


static func _payload(h,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var m:Dictionary=h.task
	var k:float=h.progress()
	if m.phase in ["charge","ebb"]:
		var claw:Vector2=h.king()-cam+Vector2(11.*m.side,-9.)
		Life.glow(c,claw,18.+7.*k,RED if m.phase=="charge" else SKY,.25+.43*k)
	elif m.phase=="siege":
		Patterns.paint(h,d,c,cam,t)
	elif m.phase in ["orb","bell","escort"] and m.clock>m.duration-1.24:
		if not h.clear(d,h.target()):return
		var point:Vector2=h.target()-cam
		k=1.-(m.duration-m.clock)/1.24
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
	_payload(h,d,c,cam,t)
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
