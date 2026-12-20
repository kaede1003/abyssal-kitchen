extends RefCounted
## A downward-facing orchard mantis shrimp. The fans, eye stalks, paddles
## and two spring clubs each have their own pivot in cavern pixels.
const Light=preload("res://game/field/life_art.gd")
const Marks=preload("res://game/world/deep_hunt_art.gd")
const DARK:=Color("161329")
const PLUM:=Color("442047")
const WINE:=Color("91284b")
const RUST:=Color("aa4e39")
const FIRE:=Color("ed5647")
const APRICOT:=Color("ffa04a")
const GOLD:=Color("ffd481")
const PEARL:=Color("fff5d6")
const GREEN:=Color("216b74")
const MINT:=Color("60ffdf")
const BLUE:=Color("56bcff")
const MAUVE:=Color("9d73e4")


static func _taper(c:CanvasItem,a:Vector2,b:Vector2,width:float,tint:Color,ink:=DARK)->void:
	var stroke:=a.direction_to(b).orthogonal()
	if stroke.is_zero_approx():return
	var edge:=PackedVector2Array([a-stroke*width,a+stroke*width,b])
	c.draw_colored_polygon(edge,tint)
	edge.append(edge[0])
	c.draw_polyline(edge,ink,.91)
	c.draw_line(a-stroke*(width-.6),a.lerp(b,.76),Color(PEARL,.68),.72)


static func _rib(c:CanvasItem,a:Vector2,b:Vector2,width:float,tint:Color)->void:
	c.draw_line(a,b,DARK,width+1.85)
	c.draw_line(a,b,tint,width)
	c.draw_line(a+Vector2.UP*(width*.28),a.lerp(b,.8)+Vector2.UP*(width*.28),Color(GOLD,.8),.8)


static func _lens(c:CanvasItem,p:Vector2,r:float,tint:Color)->void:
	c.draw_circle(p,r+1.,DARK)
	c.draw_circle(p,r,tint.darkened(.42))
	c.draw_circle(p+Vector2.UP*.6,r*.76,tint)
	c.draw_circle(p+Vector2(-r*.21,-r*.29),maxf(.66,r*.3),PEARL)


static func _fin(c:CanvasItem,p:Vector2,side:float,t:float,angry:bool)->void:
	var sweep:=sin(t*5.+side*.42)
	var tip:=p+Vector2((17.+sweep*3.)*side,-13.+sweep*2.)
	for j in 5:
		var root:=p+Vector2(side*(5+j*.24),-j*2.)
		var ray:=tip+Vector2(side*(4.-j*1.92),9.-j*3.+sin(t*6.+j*.8))
		_taper(c,root,ray,2.36,APRICOT if angry else GREEN)
		c.draw_line(root.lerp(ray,.45),root.lerp(ray,.84),PEARL if angry else MINT,.84)
	_rib(c,p+Vector2(side*3,-1),tip,2.,WINE)
	c.draw_circle(tip,1.4,GOLD)


static func _claw(c:CanvasItem,p:Vector2,side:float,t:float,k:float,loose:bool)->void:
	var delay:=sin(t*5.+side*.7)
	var spring:=smoothstep(.44,.73,k)-smoothstep(.83,1.,k)*.4
	var shoulder:=p+Vector2(side*6,0)
	var elbow:=shoulder+Vector2(side*12.,-4.+delay*2.+spring*9.)
	var wrist:=elbow+Vector2(side*(4.+delay*1.5-spring*11.),11.+spring*7.)
	if loose:wrist+=Vector2(4.*side,-4.+sin(t*11.))
	var dir:=Vector2(-side*(.54+spring*.23),1.).normalized()
	var palm:=wrist+dir*7.
	var knuckle:=dir.orthogonal()*side
	_rib(c,shoulder,elbow,4.,RUST)
	_rib(c,elbow,wrist,3.4,WINE)
	_lens(c,elbow,2.5,GOLD)
	_taper(c,elbow.lerp(wrist,.45),elbow+Vector2(5*side,-5),2.,FIRE)
	_taper(c,wrist+knuckle*1.5,palm+dir*7.+knuckle*2.,3.6,APRICOT)
	_taper(c,wrist-knuckle*2.,palm+dir*5.-knuckle*3.,3.,FIRE)
	_rib(c,wrist,palm,5.,FIRE)
	for j in 3:
		var a:=wrist.lerp(palm,j*.34)
		c.draw_line(a-knuckle*2.5,a+knuckle*1.7,APRICOT if j==0 else WINE,1.)
	_lens(c,palm,3.1,GOLD if k>.37 else FIRE)
	if k>.3:
		Light.glow(c,palm,13.,APRICOT,.4+.3*spring)
		Marks._spark(c,palm,2.+2.8*spring,GOLD)


static func _shrimp(c:CanvasItem,p:Vector2,t:float,wind:float,open:bool,angry:bool,flash:float)->void:
	var wave:=sin(t*5.)
	var shimmer:=MINT if not angry else APRICOT
	Light.glow(c,p,36.,FIRE if not open else MINT,.32)
	for side:float in [-1.,1.]:
		_fin(c,p,side,t,angry)
		for j in 4:
			var step:=sin(t*9.-j*1.2+side*1.6)
			var a:=p+Vector2(side*5.,-6.+j*3.)
			var b:=a+Vector2(side*(8.+step*1.5),-4.+step*1.6)
			var foot:=b+Vector2(side*3,6.+step*2.)
			_rib(c,a,b,1.84,RUST)
			_rib(c,b,foot,1.,GOLD)
			c.draw_line(foot,foot+Vector2(-side*1.7,1.5),PEARL,.8)
		_claw(c,p,side,t,wind,open)
	for j in range(-2,3):
		var fan:=p+Vector2(j*(5.+wave),-30.+absf(j)*2.7)
		var start:=p+Vector2(j*2.,-14.)
		_taper(c,start,fan,3.6,MAUVE if j%2 else GREEN)
		c.draw_line(start.lerp(fan,.42),start.lerp(fan,.83),shimmer,1.3)
	# Articulated overlapping plates. The actual tail socket is p - 14.
	for j in 5:
		var v:=p+Vector2(sin(t*5.+j*.62)*(4-j)*.35,-17.+j*3.2)
		var w:=4.7+j*.56
		var a:=v+Vector2(-w,-2)
		var b:=v+Vector2(w,-2)
		var tip:=v+Vector2(0,3)
		c.draw_colored_polygon(PackedVector2Array([a,v+Vector2(0,-4),b,tip]),PLUM)
		c.draw_polyline(PackedVector2Array([a,tip,b]),DARK,2.4)
		c.draw_polyline(PackedVector2Array([a,tip,b]),FIRE if j%2 else APRICOT,1.28)
		c.draw_rect(Rect2((v-Vector2(.76,1.2)).round(),Vector2(1.6,1.8)),shimmer)
	var nose:=p+Vector2(0,12)
	for side:float in [-1.,1.]:
		var cheek:=p+Vector2(side*8.,2.)
		_taper(c,p+Vector2(side*3.,-2),nose,5.,WINE)
		_taper(c,cheek,p+Vector2(side*4,-10),3.25,FIRE)
		_taper(c,cheek,nose+Vector2(side*2.,2.),3.9,APRICOT)
		var prev:=cheek
		for j in 8:
			var q:=prev+Vector2(side*(1.+.55*sin(t*4.+j)),2.5-j*.11)
			c.draw_line(prev,q,Color(GOLD,.9-j*.057),1.)
			prev=q
		var eye:=cheek+Vector2(side*(2.+sin(t*6.+side)),6.+wave)
		_rib(c,cheek,eye,2.,GOLD)
		_lens(c,eye,3.35,shimmer)
		c.draw_line(eye+Vector2(0,-1.7),eye+Vector2(-side*.5,1.7),DARK,1.25)
		c.draw_circle(eye-Vector2.ONE,.85,PEARL)
		_taper(c,nose+Vector2(3.*side,-2),nose+Vector2(side,4.+wave),1.8,PEARL)
	Marks._diamond(c,p+Vector2(0,-1),FIRE if not open else GOLD,5.4)
	if open:
		_lens(c,p+Vector2.UP*14,5.8,MINT)
		_lens(c,p+Vector2.DOWN*8,4.5,GOLD)
	if flash>0.:
		Light.glow(c,p,25.,PEARL,.54*flash/.13)
		Marks._spark(c,p,3.+flash*36.,PEARL)


static func _pod(c:CanvasItem,p:Vector2,whale:bool,t:float)->void:
	if whale:
		var fin:=p+Vector2(9,-1+sin(t*4.))
		_taper(c,fin,fin+Vector2(5,-6),3.1,BLUE)
		_taper(c,fin,fin+Vector2(6,2),2.5,MAUVE)
		_rib(c,p+Vector2(-6,0),p+Vector2(7,-1),8.,BLUE)
		_lens(c,p+Vector2(-5,-1),5.,BLUE)
		c.draw_line(p+Vector2(-8,2),p+Vector2(4,2),PEARL,2.)
		_lens(c,p+Vector2(-6,-1),1.22,DARK)
		_taper(c,p+Vector2(1,0),p+Vector2(4,6+sin(t*6.)),2.,MAUVE)
	else:
		c.draw_rect(Rect2(p-Vector2(10,6),Vector2(20,12)),DARK)
		c.draw_rect(Rect2(p-Vector2(9,5),Vector2(18,10)),RUST)
		c.draw_line(p+Vector2(-9,-4),p+Vector2(9,-4),GOLD,1.5)
		for j in [-1,1]:
			var a:=p+Vector2(float(j)*6.,-5.)
			_rib(c,a,a+Vector2(0,10),2.2,APRICOT)
		_lens(c,p,3.66,MINT)


static func _dock(c:CanvasItem,p:Vector2,leg,t:float)->void:
	var whale:bool=leg.site.cargo==1
	var color:=MINT if whale else GOLD
	Light.glow(c,p,24.,color,.41)
	_rib(c,p+Vector2(-17,7),p+Vector2(17,7),3.3,GREEN)
	_pod(c,p+Vector2(0,13),whale,t)
	for side:float in [-1.,1.]:
		var q:=p+Vector2(side*14,7)
		_rib(c,q,q+Vector2(-side*3,10),1.9,RUST)
		_lens(c,q,2.,color)
	if leg.active():
		for i in leg._shell():
			var a:=p+Vector2((i-(leg._shell()-1.)*.5)*5.,19.)
			_lens(c,a,1.55,color if i<leg.task.plating else PLUM)
	else:
		Marks._diamond(c,p+Vector2(0,-3.+sin(t*4.)),color,6.)


static func _spike(c:CanvasItem,p:Vector2,t:float,color:Color)->void:
	Light.glow(c,p,17.,color,.76)
	var a:=p
	for i in 6:
		var b:=p+Vector2(2.4*sin(i*3.8+t*18.),-i*3.)
		c.draw_line(a,b,Color(color,1.-i*.14),2.)
		c.draw_line(a,b,Color(PEARL,.9-i*.14),.9)
		a=b
	_taper(c,p-Vector2(0,4),p+Vector2(0,8),4.,color)
	c.draw_line(p+Vector2(0,4),p+Vector2(0,-5),PEARL,1.25)
	for side:float in [-1.,1.]:
		_taper(c,p,p+Vector2(side*6.,-5),1.8,GOLD)


static func draw(leg,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if leg.visible(d,leg.anchor):_dock(c,leg.anchor-cam,leg,t)
	if not leg.active():return
	var m:Dictionary=leg.task
	var p:Vector2=leg.head()-cam
	var k:float=leg.fraction()
	if m.phase=="dive" and leg.visible(d,leg.target()):
		var at:Vector2=leg.target()-cam
		c.draw_circle(at,leg.RANGE,Color(FIRE,.16))
		Marks._ring(c,at,leg.RANGE,t,k,FIRE)
		if p.distance_to(at)>4.:Marks._lane(c,p,at,t,k,FIRE)
		for i in 8:
			var axis:=Vector2.from_angle(i*TAU/8.)
			var q:Vector2=at+axis*(leg.RANGE+4.-k*4.)
			c.draw_line(q,q+axis*3.,GOLD,1.25)
	if leg.visible(d,leg.head()):
		_shrimp(c,p.round(),t,k if m.phase=="dive" else 0.,m.phase=="roll",m.hp<=leg.HP/2,leg.flash)
	if m.phase=="watch" and leg.visible(d,leg.spike()):
		var dart:Vector2=leg.spike()-cam
		var good:bool=(dart.y>=leg.anchor.y-cam.y-36)==(leg.site.cargo==0)
		var tone:=MINT if leg.site.cargo==1 else GOLD
		_spike(c,dart,t,tone if good else MAUVE)
		if m.left>1 and leg.visible(d,leg.head()):
			# The opposite claw holds a second spine, already lit before
			# the first one breaks. It springs from this side of the lane.
			var barb:=p+Vector2(-17.*leg.facing(),7.+sin(9.*t))
			Light.glow(c,barb,13.,MAUVE,.67)
			_taper(c,barb-Vector2.UP*3.,barb+Vector2.UP*6.,3.,MAUVE)
			Marks._spark(c,barb,2.7+sin(8.*t),MAUVE)
		elif leg.second():
			for side:float in [-1.,1.]:
				var point:=dart+Vector2(4.*side,-8.-sin(t*13.))
				c.draw_line(point,point+Vector2(side*2.,-4.),MAUVE,1.5)


static func foreground(leg,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if not leg.active():return
	var m:Dictionary=leg.task
	if m.phase=="watch" and leg.visible(d,leg.spike()):
		var p:Vector2=leg.spike()-cam
		Marks._ring(c,p,9.1,t,1.-leg.fraction(),FIRE)
	elif m.phase=="dive" and leg.visible(d,leg.target()) and Game.s.weapon=="blade":
		# The gold notch tracks the exact manual parry interval. Bright
		# hooks only close on an incoming claw within the pilot's reach.
		var point:Vector2=leg.target()-cam
		var begin:float=(1.-leg.PARRY_EARLY/m.duration)*TAU-PI*.5
		var end:float=(1.-leg.PARRY_LATE/m.duration)*TAU-PI*.5
		c.draw_arc(point,leg.RANGE+3.,begin,end,20,DARK,3.8)
		c.draw_arc(point,leg.RANGE+3.,begin,end,20,GOLD,2.)
		var axis:=Vector2.from_angle(leg.fraction()*TAU-PI*.5)
		Marks._diamond(c,point+axis*(leg.RANGE+3.),PEARL,3.)
		if not leg.parry_window() or not leg.visible(d,leg.head()):return
		if d.actor.distance_to(leg.target())>leg.RANGE or d.actor.distance_to(leg.head())>d.weapon_stats().reach+7.:return
		for side:float in [-1.,1.]:
			var tip:Vector2=leg.head()-cam+Vector2(side*(12.+2.*sin(23.*t)),5.)
			Marks._spark(c,tip,4.8,GOLD)
			c.draw_polyline(PackedVector2Array([tip+Vector2(4.*side,-4.),tip,tip+Vector2(4.*side,4.)]),GOLD,1.3)
	elif m.phase=="roll" and m.clock>=.30:
		for i in 2:
			var point:Vector2=leg.spot(i)
			if not leg.visible(d,point):continue
			var q:=point-cam
			var color:=MINT if i==0 else GOLD
			var sign_y:=1. if i==1 else -1.
			var r:float=leg.TAIL_RADIUS if i==0 else leg.HEART_RADIUS
			Marks._ring(c,q,r,t,1.-leg.fraction(),color)
			if (d.actor.y-point.y)*sign_y>0:
				for side:float in [-1.,1.]:
					var tip:=q+Vector2((r+3.)*side,0)
					c.draw_polyline(PackedVector2Array([tip+Vector2(3.*side,-2.),tip,tip+Vector2(3.*side,2.)]),PEARL,1.)
			var a:=q+Vector2(0,sign_y*(r+5.+sin(8.*t)))
			c.draw_polyline(PackedVector2Array([a+Vector2(-3,sign_y*3.),a,a+Vector2(3,sign_y*3.)]),color,1.3)
