extends RefCounted
## A downward-facing orchard mantis shrimp. The fans, eye stalks, paddles
## and two spring clubs each have their own pivot in cavern pixels.
const Frames=preload("res://game/art/side/siege/siege_frames.gd")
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


# The almanac and the smuggler's route supply their own canvas transform.
static func _shrimp(c:CanvasItem,p:Vector2,t:float,wind:float,open:bool,angry:bool,flash:float)->void:
	var offset:=84 if angry else 0
	var index:=floori(fposmod(t*18.,24.))
	if wind>.15:index=24+roundi(clampf(wind,0.,1.)*27.)
	if open:index=66+floori(fposmod(t*17.,18.))
	_body(c,p,index+offset,open,flash)


static func _body(c:CanvasItem,p:Vector2,frame:int,open:bool,flash:float)->void:
	Light.glow(c,p,36.,FIRE if not open else MINT,.32)
	Frames.draw(c,p,0,frame)
	if open:
		_lens(c,p+Vector2.UP*14,5.8,MINT)
		_lens(c,p+Vector2.DOWN*8,4.5,GOLD)
	if flash>0.:
		Light.glow(c,p,25.,PEARL,.54*flash/.13)
		Marks._spark(c,p,3.+flash*36.,PEARL)


static func _facing(leg)->int:
	return leg.facing()*(-1 if leg.task.phase=="watch" and leg.second() else 1)


static func _fight(c:CanvasItem,p:Vector2,leg,t:float,frame:int)->void:
	var m:Dictionary=leg.task
	var k:float=leg.fraction()
	var shaft:Array=Frames.Sockets.PRAWN[frame]
	c.draw_set_transform(p,0.,Vector2(_facing(leg),1.))
	if m.hp<=leg.HP/2:
		_sails(c,Vector2(shaft[4],shaft[5])+Vector2.DOWN*8.,t,m.get("grounded",false),m.phase=="dive",k)
	if Game.settings.motion and m.phase=="dive" and k>.53:
		# A short glint follows the actual hammer heads around their fold.
		for side in [-1,1]:
			var now:=Frames.hand(frame,side)
			for n in range(1,4):
				var last:=Frames.hand(frame-n,side)
				c.draw_line(last,now,Color(GOLD,.64-n*.14),2.45-.52*n)
				c.draw_line(last,now,Color(PEARL,.71-n*.19),.71)
				now=last
	_body(c,Vector2.ZERO,frame,m.phase=="roll" and m.clock>=.30,leg.flash)
	if m.phase=="dive":
		for side in [-1,1]:
			var tip:=Frames.hand(frame,side)
			var charge:=smoothstep(.22,.6,k)
			Light.glow(c,tip,8.+5.*charge,GOLD,.57*charge)
			if k>.88:Marks._spark(c,tip,3.1+1.5*sin(t*31.),PEARL)
	c.draw_set_transform(Vector2.ZERO)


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


## A forked, conducting sail grows around the original paddle joints.
## Grounding the spine collapses both spars and cools the live threads.
static func _sails(c:CanvasItem,p:Vector2,t:float,grounded:bool,dive:bool,k:float)->void:
	var beat:=sin(t*6.) if Game.settings.motion else 0.
	var tint:=MINT if grounded else GOLD
	var width:=.56 if grounded else 1.
	var fold:=smoothstep(.35,.82,k) if dive else 0.
	width*=1.-.46*fold
	for side:float in [-1.,1.]:
		var root:=p+Vector2(side*7.,-9.)
		var crest:=root+Vector2(side*13.*width,-22.+beat*2.+fold*6.)
		var vane:=root+Vector2(side*(22.+beat)*width,-5.+beat-fold*4.)
		var notch:=root+Vector2(side*14.*width,-11.+beat)
		c.draw_colored_polygon(PackedVector2Array([root,crest,notch,vane]),Color(GREEN if grounded else WINE,.83))
		for tip in [crest,vane]:
			_rib(c,root,tip,1.75,PLUM)
			_taper(c,root.lerp(tip,.54),tip,1.85,tint)
			_lens(c,tip,1.19,tint)
		var arc:=PackedVector2Array([crest,notch+Vector2(-side*2.,-4.),notch+Vector2(side*2.,-3.),notch,vane])
		c.draw_polyline(arc,DARK,2.52)
		c.draw_polyline(arc,tint,1.12)
		if not grounded:Marks._spark(c,crest,2.6+beat,PEARL)


static func _coil(leg,c:CanvasItem,q:Vector2)->void:
	var live:bool=leg.coil_window()
	var tone:=PEARL if live else GOLD
	var half:float=leg.COIL_HALF
	if live:Light.glow(c,q,18.,GOLD,.46)
	for side:float in [-1.,1.]:
		var arm:=q+Vector2(side*13.,0)
		var rail:=PackedVector2Array([arm+Vector2(-4.*side,-half),arm+Vector2(0,-half),arm+Vector2(0,half),arm+Vector2(-4.*side,half)])
		c.draw_polyline(rail,DARK,3.15)
		c.draw_polyline(rail,tone,1.42)
		_lens(c,arm,1.75,GOLD if live else MAUVE)
		if live:
			var tip:=q+Vector2(side*8.,0)
			c.draw_polyline(PackedVector2Array([tip+Vector2(side*2.,-2.),tip,tip+Vector2(side*2.,2.)]),PEARL,1.25)


static func draw(leg,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if leg.visible(d,leg.anchor):_dock(c,leg.anchor-cam,leg,t)
	if not leg.active():return
	var m:Dictionary=leg.task
	var p:Vector2=leg.head()-cam
	var frame:=Frames.prawn(m,m.hp<=leg.HP/2)
	if leg.visible(d,leg.head()):_fight(c,p,leg,t,frame)
	if m.phase=="watch" and leg.visible(d,leg.spike()):
		var dart:Vector2=leg.spike()-cam
		var good:bool=(dart.y>=leg.anchor.y-cam.y-leg.COIL_HEIGHT)==(leg.site.cargo==0)
		var tone:=MINT if leg.site.cargo==1 else GOLD
		_spike(c,dart,t,tone if good else MAUVE)
		if m.left>1 and leg.visible(d,leg.head()):
			# The opposite claw holds a second spine, already lit before
			# the first one breaks. It springs from this side of the lane.
			var barb:=p+Frames.hand(frame,-1)*Vector2(_facing(leg),1.)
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
		var q:Vector2=leg.anchor+Vector2.UP*leg.COIL_HEIGHT
		if leg.coil_armed() and leg.visible(d,q):_coil(leg,c,q-cam)
	elif m.phase=="dive" and leg.visible(d,leg.target()) and Game.s.weapon=="blade":
		# The claw itself flashes gold only inside the real parry window.
		if not leg.parry_window() or not leg.visible(d,leg.head()):return
		if d.actor.distance_to(leg.target())>leg.RANGE or d.actor.distance_to(leg.head())>d.weapon_stats().reach+7.:return
		var frame:=Frames.prawn(m,m.hp<=leg.HP/2)
		for side in [-1,1]:
			var tip:Vector2=leg.head()-cam+Frames.hand(frame,side)*Vector2(_facing(leg),1.)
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
			if d.actor.distance_squared_to(point)<18.*18.:
				for angle in [0.,PI]:
					c.draw_arc(q,r,angle-.73,angle+.73,10,color,1.33)
			else:Marks._ring(c,q,r,t,1.-leg.fraction(),color)
			if (d.actor.y-point.y)*sign_y>0:
				for side:float in [-1.,1.]:
					var tip:=q+Vector2((r+3.)*side,0)
					c.draw_polyline(PackedVector2Array([tip+Vector2(3.*side,-2.),tip,tip+Vector2(3.*side,2.)]),PEARL,1.)
			var a:=q+Vector2(0,sign_y*(r+5.+sin(8.*t)))
			c.draw_polyline(PackedVector2Array([a+Vector2(-3,sign_y*3.),a,a+Vector2(3,sign_y*3.)]),color,1.3)
