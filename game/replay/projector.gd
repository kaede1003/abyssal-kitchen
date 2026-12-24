extends RefCounted
## The same enamel transport symbols on the catalogue and the player.
const Ink=preload("res://game/ui/breeze.gd")
const L=preload("res://game/ui/ledger.gd")
const Dial=preload("res://game/ui/instruments.gd")
const Cast=preload("res://game/art/cast.gd")
const DARK:=Color("241307")
const BRASS:=Color("b8803c")
const STEEL:=Color("8b6b49")


static func gear(c:CanvasItem,p:Vector2,r:float,angle:float,col:Color)->void:
	c.draw_circle(p,r+2,DARK,true,-1,true)
	c.draw_circle(p,r,col.darkened(.47),true,-1,true)
	c.draw_circle(p+Vector2.UP*1.2,r-1,col,true,-1,true)
	for j in 5:
		c.draw_circle(p+Vector2.from_angle(angle+j*TAU/5.)*r*.60,r*.22,DARK,true,-1,true)
	c.draw_circle(p,r*.16,Ink.Ivory,true,-1,true)


static func glyph(c:CanvasItem,key:String,p:Vector2,col:Color,scale:=1.)->void:
	var dir:=-1 if key=="previous" else 1
	c.draw_set_transform(p,0,Vector2(dir,1)*scale)
	match key:
		"previous","next","play":
			var x:=-3 if key!="play" else 1
			c.draw_colored_polygon(PackedVector2Array([Vector2(x-8,-11),Vector2(x+9,0),Vector2(x-8,11)]),col)
			if key!="play":c.draw_rect(Rect2(8,-11,4,22),col)
		"pause":
			for x in [-9,3]:c.draw_rect(Rect2(x,-11,6,22),col)
		"replay":
			c.draw_arc(Vector2.ZERO,10,-2.9,1.32,24,col,3.,true)
			c.draw_colored_polygon(PackedVector2Array([Vector2(-16,-7),Vector2(-10,3),Vector2(-4,-6)]),col)
		"record":
			c.draw_circle(Vector2.ZERO,10,col,true,-1,true)
			c.draw_circle(Vector2(-3,-3),3,Color("fff5ec99"))
		"leave":
			for s in [-1,1]:
				c.draw_line(Vector2(9,9*s),Vector2(-9,-9*s),col,4.,true)
		"import","save":
			var sign_y:=1 if key=="import" else -1
			c.draw_line(Vector2(0,2-12*sign_y),Vector2(0,2+5*sign_y),col,3.)
			c.draw_polyline(PackedVector2Array([Vector2(-7,0),Vector2(0,6*sign_y),Vector2(7,0)]),col,3.)
			c.draw_polyline(PackedVector2Array([Vector2(-12,5),Vector2(-12,12),Vector2(12,12),Vector2(12,5)]),col,2.6)
		"folder":
			Dial.badge(c,Rect2(-14,-7,28,17),col.darkened(.4),3.)
			c.draw_rect(Rect2(-12,-11,10,6),col.darkened(.4))
			Dial.badge(c,Rect2(-13,-3,29,15),col,3.)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func lens(c:CanvasItem,p:Vector2,t:float)->void:
	L._glow(c,p,48,Color(Ink.Aqua,.23))
	c.draw_colored_polygon(PackedVector2Array([p+Vector2(14,0),p+Vector2(29,-6),p+Vector2(29,17),p+Vector2(14,11)]),Ink.Gold)
	Dial.badge(c,Rect2(p+Vector2(-25,-7),Vector2(46,31)),DARK,5.)
	Dial.badge(c,Rect2(p+Vector2(-22,-4),Vector2(40,25)),STEEL,4.)
	gear(c,p+Vector2(-12,-11),13,-t*.57,Ink.Gold)
	gear(c,p+Vector2(11,-10),10,-t*.63,Ink.Aqua)
	for i in 3:c.draw_rect(Rect2(p+Vector2(-16+i*5,9),Vector2(2,7)),Ink.Ivory)
	c.draw_circle(p+Vector2(10,10),3,Ink.Pink)


static func _horizon(c:CanvasItem,at:Vector2,w:int,depth:int,t:float,seed_id:int,phase:String)->void:
	var water:=Color("318497") if phase!="dive" else Color("137e8b")
	var gold:=Color("ffcd86") if phase!="dive" else Color("77ffee")
	var twilight:=Color("c67064") if phase!="dive" else Color("2d5668")
	for i in 24:
		var start:=floorf(depth*i/24.)
		c.draw_rect(Rect2(at+Vector2(0,start),Vector2(w,ceilf(depth/24.))),Color("162849").lerp(twilight,i/24.))
	for i in 33:
		var pin:=at+Vector2((i*97+seed_id)%w,5+(i*i*91+seed_id)%96)
		c.draw_rect(Rect2(pin,Vector2.ONE*(1+i%2)),Color(Ink.Ivory,.62+.32*sin(i+t)))
		if i%8==0:c.draw_rect(Rect2(pin-Vector2(2,-1),Vector2(6,1)),Color(gold,.6))
	var sun:=at+Vector2(339,65)
	L._glow(c,sun,104,Color(gold,.58))
	for j in range(-11,12):
		var length:=3*roundi(sqrt(122.-j*j))
		c.draw_rect(Rect2(sun+Vector2(-length,3*j),Vector2(2*length,3)),gold.lerp(twilight,(11+j)/33.))
	for i in 2:
		for j in w/4:
			var lip:=roundf((sin(j*.11+i*2.8)*12+sin(j*.33+i*.65)*5+95+i*12)/4.)*4.
			c.draw_rect(Rect2(at+Vector2(j*4,lip),Vector2(4,depth-lip)),Color("31405e") if not i else Color("122742"))
	c.draw_rect(Rect2(at+Vector2(0,117),Vector2(w,depth-117)),water.darkened(.44))
	for i in 61:
		var pos:=at+Vector2(2+fposmod(i*i*13.+t*4.,w-23),120+i*13%28)
		c.draw_rect(Rect2(pos.round(),Vector2(3+i%16,2)),Color(gold if i%6==0 else water,.62))
	c.draw_rect(Rect2(at+Vector2(0,128),Vector2(187,depth-128)),DARK)
	c.draw_rect(Rect2(at+Vector2(0,128),Vector2(190,4)),Color("ce8959"))
	for x in [34,106,174]:
		c.draw_rect(Rect2(at+Vector2(x,132),Vector2(5,depth-132)),STEEL)
	Cast.chef(c,at+Vector2(83,129),t,1,"idle","drill",3.85)
	if phase=="dive":Cast.beast(c,at+Vector2(232,62+sin(t*3.)*4.),t,"bat",-1,"walk",2.4)
	elif phase=="dinner":Cast.guest(c,at+Vector2(154,128),t,"mole",-1,"idle",2.4)
	else:Cast.item(c,at+Vector2(236,106+sin(t*2.)*2.),"ship",5.7)


static func strip(c:Control,t:float,seed_id:int,phase:String)->void:
	# Illustrated leader, generated only from the recording's public metadata.
	var w:=roundi(c.size.x)
	var h:=roundi(c.size.y)
	Dial.badge(c,Rect2(0,0,w,h),Color("24170e"))
	_horizon(c,Vector2(8,18),w-16,h-36,t,seed_id,phase)
	for i in range(8,w-14,18):
		for y in [6,h-12]:c.draw_rect(Rect2(i,y,10,5),Color("7a5b3e"))
