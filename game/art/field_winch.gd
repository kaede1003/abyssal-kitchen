extends RefCounted
## A fixed camera frames the wreck. The two dispatch aprons represent
## east/west shafts, not a second world coordinate system for the ship.
const Cast=preload("res://game/art/cast.gd")
const Mooring=preload("res://game/art/mooring.gd")
const INK:=Color("13182d")
const METAL:=Color("546480")
const STEEL:=Color("bbd2cc")
const COPPER:=Color("b54e33")
const AMBER:=Color("ffad44")
const SIGNAL:=Color("57f2dd")
const LIGHT:=Color("fff8ce")
const HOME:=134.
const FLOOR_Y:=206.


static func station(field:int,x:int)->float:
	if field==Game.s.seed_id and x==0:return HOME
	var remote:bool=field!=Game.s.seed_id
	if x==0:return 340.+posmod(field,7)*8.
	var distance:=clampi(absi(x),10,180)
	var step:=sqrt(float(distance-10))
	var offset:=float(posmod(field,7)) if remote else 0.
	if x<0:return roundf(81.-step*3.-offset)
	return roundf(343.+step*5.+offset)


static func _beacon(c:CanvasItem,x:float,t:float,ready:float)->void:
	var pos:=Vector2(x,FLOOR_Y)
	c.draw_set_transform(pos)
	c.draw_rect(Rect2(-11,-1,22,4),INK)
	for i in 5:
		c.draw_rect(Rect2(-10+i*4,0,2,1),AMBER if i%2 else STEEL)
	var mast:=Color("409593").lerp(SIGNAL,ready)
	c.draw_rect(Rect2(13,-17,3,19),INK)
	c.draw_rect(Rect2(14,-15,1,15),STEEL)
	c.draw_rect(Rect2(11,-19,7,6),INK)
	c.draw_rect(Rect2(12,-18,5,3),mast)
	c.draw_rect(Rect2(12,-18,3,1),LIGHT)
	c.draw_rect(Rect2(10,-2,9,4),INK)
	c.draw_rect(Rect2(11,-1,7,1),METAL)
	c.draw_rect(Rect2(10,-20,9,7),Color(mast,(.08+.10*sin(t*6.))*ready))
	# An illuminated chevron stays outside the robot's silhouette.
	var y:=-26.+roundf(sin(t*5.))
	for i in 5:
		var j:=y-absf(i-2)
		c.draw_rect(Rect2(9+i*2,j,3,3),INK)
		c.draw_rect(Rect2(9+i*2,j,2,2),AMBER if ready<.8 else SIGNAL)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _wheel(c:CanvasItem,p:Vector2,turn:float)->void:
	c.draw_rect(Rect2(p-Vector2(3,2),Vector2(6,4)),INK)
	c.draw_rect(Rect2(p-Vector2(2,3),Vector2(4,6)),INK)
	c.draw_circle(p,2.,METAL)
	c.draw_circle(p,1.3,STEEL)
	c.draw_rect(Rect2(p+Vector2.from_angle(turn)*1.5-Vector2.ONE*.5,Vector2.ONE),LIGHT)


static func _reel(c:CanvasItem,p:Vector2,turn:float,deck:float,t:float)->void:
	c.draw_set_transform(p)
	# Fold-out personal trolley. The reel winds as the wheels turn.
	var span:=roundf(22.*deck)
	c.draw_rect(Rect2(-7,-7,15+span,5),INK)
	c.draw_rect(Rect2(-6,-6,13+span,2),COPPER)
	c.draw_rect(Rect2(-6,-6,13+span,1),AMBER)
	c.draw_rect(Rect2(4+span,-5,3,1),SIGNAL)
	for side in [-1.,1.]:
		_wheel(c,Vector2(side*4.+(span if side>0 else 0.),-2.),turn)
	var hub:=Vector2(0,-10)
	c.draw_circle(hub,6.5,INK)
	c.draw_circle(hub,5.4,METAL)
	c.draw_circle(hub,4.7,COPPER)
	c.draw_circle(hub,4.,AMBER)
	c.draw_circle(hub,3.,INK)
	c.draw_circle(hub,1.7,SIGNAL)
	for n in 3:
		var tip:=hub+Vector2.from_angle(turn*.42+n*TAU/3.)*4.
		c.draw_rect(Rect2(tip-Vector2.ONE*.5,Vector2.ONE),LIGHT)
	c.draw_rect(Rect2(-8,-17,2,9),INK)
	c.draw_rect(Rect2(-8,-17,1,7),STEEL)
	c.draw_rect(Rect2(-9,-19,4,3),INK)
	c.draw_rect(Rect2(-8,-18,2,1),SIGNAL if sin(t*7.)>.05 else LIGHT)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func draw(c:CanvasItem,route:Mooring,x:float,goal:float,t:float,homebound:bool)->void:
	var riding:=route!=null and route.long_route()
	var rise:=0.
	var speed:=0.
	var facing:=1
	if route:
		speed=route.moving
		facing=signi(roundi(goal-station(route.source,route.origin))) if speed>0. else 1
		if facing==0:facing=route.direction
		if riding:rise=smoothstep(.09,.46,route.time)-smoothstep(2.48,2.91,route.time)
	var pos:=Vector2(x,FLOOR_Y).snapped(Vector2.ONE/3.)
	var winch:=pos+Vector2(-18.,0.)
	if route!=null or absf(x-HOME)>=1.0:
		_beacon(c,goal,t,1.-smoothstep(0.,25.,absf(x-goal)))
	else:
		c.draw_set_transform(Vector2(goal,FLOOR_Y))
		c.draw_rect(Rect2(-11,-1,22,4),INK)
		for i in 5:
			c.draw_rect(Rect2(-10+i*4,0,2,1),AMBER if i%2 else STEEL)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	c.draw_rect(Rect2(winch-Vector2(8,0),Vector2(32,2)),Color("1c133975"))
	var feet:=pos-Vector2(0,rise*7.)
	# Give the tether slack when stopped. Keep it outside the crawl deck.
	var start:=winch+Vector2(3,-11)
	var stop:=feet+Vector2(-3,-9)
	var cord:=PackedVector2Array()
	for i in 10:
		var u:=i/9.
		cord.append(start.lerp(stop,u)+Vector2(0,(4.-2.*speed)*4*u*(1.-u)))
	c.draw_polyline(cord,INK,2.5)
	c.draw_polyline(cord,AMBER,1.)
	_reel(c,winch,x/3.,rise,t)
	if speed>0.:
		for i in 10:
			var u:=fposmod(t*2.+i*.31,1.)
			var wind:=Vector2(-facing*(6.+u*(13+i%5)),-u*(3.+i%5))
			c.draw_rect(Rect2((winch if facing>0 else pos)+wind,Vector2(1+i%3,1)),Color(1.,.85,.58,speed*(1.-u)*.83))
	var walking:=not riding and speed>.08
	var action:="walk" if walking else "idle"
	var clock:=x*.014 if walking else t
	if facing<0 and walking:clock=-clock
	Cast.chef(c,feet,clock,facing,action,"none" if homebound or riding else "drill",1.15)
