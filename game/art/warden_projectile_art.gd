extends RefCounted
## Full silhouettes at their swept radii. A common dark rim separates
## overlapping shots without a lane, placement ring or future path.
const Stage=preload("res://game/world/warden_stage.gd")
const COLOR:={"cap":Color("bbec65"),"drip":Color("7ce9ff"),"shell":Color("50f9d1"),"rock":Color("ffc26f"),
	"shard":Color("abebff"),"bone":Color("bafc85"),"cinder":Color("ff702d"),"spray":Color("75dfff")}
const INK:=Color("191932")
const PEARL:=Color("fff8dc")
const GOLD:=Color("ffcf57")
const TEAL:=Color("62ffe4")


static func _facet(c:CanvasItem,a:Vector2,b:Vector2,w:float,hue:Color)->void:
	var mid:=a.lerp(b,.43)
	var side:=a.direction_to(b).orthogonal()*w
	var body:=PackedVector2Array([a,mid-side,b,mid+side])
	c.draw_colored_polygon(body,hue.darkened(.46))
	c.draw_colored_polygon(PackedVector2Array([a,mid-side,b]),hue)
	body.append(a)
	c.draw_polyline(body,INK,.87)
	c.draw_line(mid-side*.71,mid.lerp(b,.76),PEARL,.81)


static func _spore(c:CanvasItem,p:Vector2,t:float,hue:Color,scale:float)->void:
	for i in 6:
		var ray:=Vector2.from_angle(i*TAU/6.+t*3.7)
		var v:=p+ray*4.3*scale
		c.draw_circle(v,3.46*scale,INK)
		c.draw_circle(v,2.77*scale,hue.darkened(.37))
		c.draw_circle(v-ray.orthogonal()*.7,1.92*scale,hue)
		Stage.dot(c,v+ray*1.54,.74,PEARL if i%2 else TEAL)
	c.draw_circle(p,4.*scale,INK)
	c.draw_circle(p,3.*scale,hue.lightened(.28))
	Stage.glint(c,p,3.,PEARL)


static func _wing(c:CanvasItem,p:Vector2,dir:Vector2,t:float,hue:Color)->void:
	var span:=7.7+2.4*sin(t*19.)
	for side:float in [-1.,1.]:
		var n:=dir.orthogonal()*side
		var crown:=p+n*span+dir*4.3
		var lower:=p+n*(span*.75)-dir*6.5
		var tip:=crown-dir*4.
		var shape:=PackedVector2Array([p+dir*2.6,crown,tip,lower,lower-n*3.,p-dir*2.])
		c.draw_colored_polygon(shape,hue.darkened(.4))
		c.draw_colored_polygon(PackedVector2Array([p,crown,tip]),hue)
		shape.append(shape[0])
		c.draw_polyline(shape,INK,1.14)
		c.draw_line(p,crown,PEARL,.93)
		c.draw_line(p,lower,hue,1.25)
		Stage.dot(c,p.lerp(lower,.75),.95,PEARL)
	_facet(c,p-dir*7.,p+dir*6.6,2.76,hue)
	Stage.glint(c,p+dir*3.,3.,PEARL)


static func _clock(c:CanvasItem,p:Vector2,t:float,hue:Color)->void:
	var body:=PackedVector2Array()
	for k in 24:
		var r:=9.35 if k%4==1 or k%4==2 else 6.4
		body.append(p+Vector2.from_angle(k*TAU/24.+t*3.)*r)
	c.draw_colored_polygon(body,hue.darkened(.27))
	body.append(body[0])
	c.draw_polyline(body,INK,1.18)
	c.draw_circle(p,6.26,hue)
	c.draw_circle(p,5.1,INK)
	for k in 4:Stage.dot(c,p+Vector2.from_angle(k*PI*.5)*4.,.69,PEARL)
	c.draw_line(p,p+Vector2.from_angle(t*9.)*4.7,hue,1.4)
	c.draw_line(p,p+Vector2.from_angle(t*1.6)*3.5,hue,1.25)
	c.draw_circle(p,1.43,PEARL)


static func _shell(c:CanvasItem,p:Vector2,t:float,r:float,hue:Color)->void:
	for k in 6:
		var ray:=Vector2.from_angle(t*5.+TAU*k/6.)
		_facet(c,p+ray*r*.55,p+ray*r*1.19,2.,hue)
	c.draw_circle(p,r,INK)
	c.draw_circle(p,r-1.,hue.darkened(.54))
	var spiral:=PackedVector2Array()
	for i in 22:
		spiral.append(p+Vector2.from_angle(t*6.+i*.53)*(r*(.08+.035*i)))
	c.draw_polyline(spiral,hue,1.91)
	c.draw_polyline(spiral,PEARL,.74)
	c.draw_circle(p,1.73,PEARL)


static func _stone(c:CanvasItem,p:Vector2,t:float,r:float,hue:Color)->void:
	var points:=PackedVector2Array()
	for i in 8:points.append(p+Vector2.from_angle(t*4.+i*PI*.25)*(r*(.91+.14*sin(i*4.1))))
	c.draw_colored_polygon(points,hue.darkened(.68))
	points.append(points[0])
	c.draw_polyline(points,INK,2.56)
	c.draw_polyline(points,hue,1.26)
	for j in range(0,8,2):
		var a:=points[j]
		var b:=a.lerp(p,.69)
		c.draw_colored_polygon(PackedVector2Array([a,points[j+1],b]),hue.darkened(.38))
		c.draw_line(a,b,hue,1.06)
		c.draw_line(b,b.lerp(points[j+2],.32),PEARL,.8)


static func head(c:CanvasItem,no:int,l:Dictionary,p:Vector2,dir:Vector2,t:float,hue:Color,motion:bool)->void:
	var r:=clampf(l.r*.8,5.,9.)
	Stage.halo(c,p,r*2.93+4.,hue,.63 if motion else .4)
	var clock:=t if motion else 0.
	if l.shape=="storm":
		match no:
			7:_spore(c,p,clock,hue,1.)
			10:_wing(c,p,dir,clock,hue)
			16:_clock(c,p,clock,hue)
		return
	match l.shape:
		"cap":_spore(c,p,clock,hue,1.19)
		"rock","cinder":_stone(c,p,clock,r,hue)
		"shell":
			if no==15:_stone(c,p,clock,r,hue)
			else:_shell(c,p,clock,r,hue)
		"bone":
			var ray:=dir.rotated(clock*6.)*r
			c.draw_line(p-ray,p+ray,INK,5.2)
			c.draw_line(p-ray,p+ray,hue,3.25)
			for s:float in [-1.,1.]:
				for k:float in [-1.,1.]:
					var at:=p+ray*s+ray.orthogonal()*k*.29
					c.draw_circle(at,2.71,INK)
					c.draw_circle(at,1.95,PEARL)
		_:
			# Prismatic liquid with folded flukes.
			var n:=dir.orthogonal()
			for s:float in [-1.,1.]:
				_facet(c,p+n*r*.38*s,p+n*r*.94*s-dir*r*1.21,r*.43,hue)
			_facet(c,p-dir*r*1.62,p+dir*r*.95,r*.87,hue)
			c.draw_circle(p,r*.52,hue.lightened(.16))
			c.draw_arc(p,r*.45,-PI,-1.,6,PEARL,1.34)
			Stage.dot(c,p+dir*3.,1.15,PEARL)
