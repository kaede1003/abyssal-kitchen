extends RefCounted
## World-space rigs. Pixels come from the native bestiary atlas, but poses
## pivot on feet, rock faces, fins and thoraces, never on a framed portrait.
const ATLAS=preload("res://game/field/images/creatures.png")
const DARK=Color("10152b")
const SUN=Color("ffdc8d")
const LIGHT=Color("caffed")
const MINT=Color("66edf1")
const WINGS=[3,13,23,38,45,69,75,93,152]
const FIN=[18,41,46,50,55,57,72,82,83,86,89,90,98,109,115,134,145,156]
const VINES=[1,7,11,21,31,38,42,48,53,61,65,73,84,91,96,104,107,116,121,125,147,151,157]
static var _lamp:GradientTexture2D


static func glow(c:CanvasItem,p:Vector2,r:float,col:Color,intensity:float) -> void:
	if _lamp==null:
		_lamp=GradientTexture2D.new()
		var g:=Gradient.new()
		g.offsets=PackedFloat32Array([0,.19,.5,1])
		g.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.67),Color(1,1,1,.21),Color(1,1,1,0)])
		_lamp.gradient=g
		_lamp.fill=GradientTexture2D.FILL_RADIAL
		_lamp.fill_from=Vector2(.5,.5)
		_lamp.fill_to=Vector2(1,.5)
		_lamp.width=96
		_lamp.height=96
	c.draw_texture_rect(_lamp,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2.0),false,Color(col,intensity))


static func _dots(c:CanvasItem,p:Vector2,n:int,phase:float,col:Color) -> void:
	for j in range(n):
		var age:=fposmod(phase*.46+j*.371,1)
		var shift:=Vector2(6.2*sin(j*3.7+age*2.4),-1-8*age)
		var at:=((p+shift)*2).round()*.5
		c.draw_rect(Rect2(at,Vector2(.6,.7)),Color(col,.8-.68*age))


static func _dust(c:CanvasItem,root:Vector2,phase:float,w:float,tint:Color,solid:bool) -> void:
	var lip:=Color("ad7962") if solid else tint.darkened(.34)
	if solid:
		c.draw_rect(Rect2(root-Vector2(w*.55,1.7),Vector2(w*1.1,1.9)),DARK)
	for j in range(7):
		var x:=w*(j-3)*.17
		var y:=1+sin(j*7.1)*.5
		if solid:y+=.7+sin(phase*6+j)*.55
		c.draw_rect(Rect2(root+Vector2(x,-y),Vector2(1.7,1.3)),lip)
		if j%2==0:
			c.draw_rect(Rect2(root+Vector2(x,-y),Vector2(.95,.53)),tint)


static func _span(c:CanvasItem,basis:Transform2D,src:Rect2,dst:Rect2,start:float,end:float,
		pivot:Vector2,angle:float,tint:Color) -> void:
	c.draw_set_transform_matrix(basis*Transform2D(angle,pivot))
	var x:=roundf(src.size.x*start)
	var w:=roundf(src.size.x*end)-x
	var area:=Rect2(src.position+Vector2(x,0),Vector2(w,src.size.y))
	var dest:=Rect2(dst.position+Vector2(dst.size.x*x/src.size.x,0)-pivot,Vector2(dst.size.x*w/src.size.x,dst.size.y))
	c.draw_texture_rect_region(ATLAS,dest,area,tint)


static func _pose(c:CanvasItem,m:Dictionary,root:Vector2,tint:Color) -> void:
	var phase:float=m.step
	var breath:=.022*sin(phase*2.8+float(m.no)*.73) if m.kind!=4 else 0.0
	var scale:=Vector2(m.face*(1.0+breath),1.0-breath)
	var basis:=Transform2D(m.angle,scale,0,root)
	var source:Rect2=m.src
	source.size.y=ceilf(source.size.y*m.clip)
	var w:float=m.size.x
	var h:float=m.size.y*m.clip
	var area:=Rect2(-w*.5,-h,w,h)
	if m.kind==2 and m.no in WINGS:
		# Left and right forewings oscillate on opposite shoulder joints with shoulder overlap.
		var flap:=.22*sin(phase*14.5)
		_span(c,basis,source,area,0,.385,Vector2(-w*.14,-h*.56),flap,tint)
		_span(c,basis,source,area,.615,1,Vector2(w*.14,-h*.56),-flap,tint)
		_span(c,basis,source,area,.325,.675,Vector2.ZERO,0,tint)
	elif m.kind==5 and m.no in FIN:
		var kick:=.17*sin(phase*7.2)
		_span(c,basis,source,area,.715,1,Vector2(w*.22,-h*.5),kick,tint)
		_span(c,basis,source,area,0,.768,Vector2.ZERO,0,tint)
	elif m.kind==0 and m.no in VINES:
		# Flexible crown above a fixed stem.
		var y:=roundf(source.size.y*.73)
		var low:=h*(source.size.y-y)/source.size.y
		c.draw_set_transform_matrix(basis)
		c.draw_texture_rect_region(ATLAS,Rect2(-w*.5,-low,w,low),Rect2(source.position+Vector2(0,y),Vector2(source.size.x,source.size.y-y)),tint)
		c.draw_set_transform_matrix(basis*Transform2D(.048*sin(phase*2.1),Vector2(0,-low)))
		c.draw_texture_rect_region(ATLAS,Rect2(-w*.5,-h+low,w,h-low+.25),Rect2(source.position,Vector2(source.size.x,y+1)),tint)
	else:
		c.draw_set_transform_matrix(basis)
		c.draw_texture_rect_region(ATLAS,area,source,tint)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func draw(c:CanvasItem,m:Dictionary,cam:Vector2,player:Vector2) -> void:
	if not m.awake:return
	var p:Vector2=((m.p-cam)*2).round()*.5
	if not Rect2(-23,-26,526,322).has_point(p):return
	var root:Vector2=((m.root-cam)*2).round()*.5
	var phase:float=m.step
	var light:Color=m.light
	var far:=smoothstep(62,218,player.distance_to(m.p))
	var dim:=Color.WHITE.lerp(Color("8295bd"),.55*far)
	var w:float=m.size.x
	var h:float=m.size.y
	var flutter:=.52+.48*sin(phase*3.37)
	var id:int=m.no
	var k:int=m.kind
	var center:=root-Vector2(w*.43,1.1)
	if k in [0,1,4]:
		c.draw_rect(Rect2(root-Vector2(w*.45,.9),Vector2(w*.90,1.4)),Color("0a0e2498"))
		c.draw_rect(Rect2(root-Vector2(w*.34,1.35),Vector2(w*.68,2.2)),Color("0c1029bc"))
		c.draw_rect(Rect2(root-Vector2(w*.22,1.65),Vector2(w*.44,2.6)),Color("080b1c80"))
	if k==5:
		light=Color("ff9b53") if id==145 else Color("79f5ff")
	if k in [0,2,5,6]:
		glow(c,p,w*.94,light,(.18+.09*flutter)*(1-.65*far))
	match k:
		0:
			for j in [-1,1]:
				c.draw_line(root-Vector2(0,2),root+Vector2(j*w*.42,-1),Color("14473a"),1.32)
				c.draw_line(root-Vector2(0,2),root+Vector2(j*w*.23,-3),Color("7ab86e"),1.08)
			_dots(c,root-Vector2(0,h*.83),3,phase,SUN if id in [1,31] else light)
		1:
			var ground:=Vector2(root.x,(m.home.y+1)*20-cam.y)
			c.draw_rect(Rect2(ground-Vector2(w*.38,.64),Vector2(w*.76,1.19)),Color("11172ba0"))
			if flutter>.67:
				c.draw_rect(Rect2(ground+Vector2(w*.41*m.face,-1),Vector2(1.25,.71)),Color("dcbd9a8c"))
		2:
			if id in [9,29,33,103,122,129,160]:
				for kx in range(3):
					var x:float=p.x+(w*.46+kx)*m.face
					c.draw_line(Vector2(x,p.y),Vector2(x+m.face*(1.9+kx),p.y-2.0*sin(phase*6+kx)),Color(light,.54),.65)
			_dots(c,p+Vector2(w*.35*m.face,4),2,phase,light)
		3:
			for direction in [-1,1]:
				var leg:=Vector2(direction*w*.26,-2).rotated(m.angle)
				var pad:=Vector2(direction*w*.39+sin(7*phase+direction),-.39).rotated(m.angle)
				c.draw_line(root+leg,root+pad,DARK,1.55)
				c.draw_line(root+leg,root+pad,light,.71)
		4:
			c.draw_rect(Rect2(center-Vector2(.5,1.7),Vector2(w+1,3)),DARK)
		5:
			dim=dim.lerp(light,.13)
			for j in range(3):
				var f:=fposmod(phase*.7+.374*j,1)
				var at:=p+Vector2(m.face*(w*.32+4*f),-f*8+1)
				c.draw_arc(at,.33+.82*f,0,TAU,8,Color(light,.83*(1-f*.8)),.42)
		6:
			var end:=root+Vector2(sin(phase*3)*4,2)
			c.draw_line(p,end,Color(light,.59),1.42)
			c.draw_rect(Rect2(end-Vector2(1,.7),Vector2(2,.72)),LIGHT)
	_pose(c,m,root,dim)
	match k:
		0:
			_dust(c,root,phase,w*.8,Color("66a064"),false)
			if id in [1,31]:
				for j in range(3):
					var pos:=root+Vector2((j-1)*w*.25,-h*(.43-.08*cos(phase*2+j)))
					var v:=maxf(0.0,(.65+.35*sin(phase*3-j*1.1))*(1.0-m.noise))
					glow(c,pos,3.3,SUN,v*.83)
					c.draw_rect(Rect2(pos,Vector2(.8,1.18)),Color(SUN,v))
		4:_dust(c,root,phase,w,Color("e4bf88"),true)
		5:
			var gleam:=Vector2(p.x-3,p.y-h*.29)
			c.draw_rect(Rect2(gleam,Vector2(3,.46)),Color(light,.42))
		6:
			glow(c,p+Vector2(0,-1),3,MINT,.55)
			c.draw_rect(Rect2(p.x-1,p.y-1,2,.64),Color(LIGHT,flutter))
