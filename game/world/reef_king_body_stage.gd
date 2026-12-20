extends RefCounted
## Local coordinates for the close-up. The animal faces left. The walking
## legs, two crushers, eye stalks, shell and each roof have separate pivots.
const L=preload("res://game/field/life_art.gd")
const D:=Color("100d26")
const INK:=Color("24152b")
const PLUM:=Color("3d2242")
const WINE:=Color("812841")
const RUST:=Color("a0393f")
const RED:=Color("df3c3c")
const PRAWN:=Color("fa6242")
const HOT:=Color("ff9851")
const OCHRE:=Color("a3633a")
const BRONZE:=Color("df9544")
const GOLD:=Color("ffd065")
const PEARL:=Color("fff4cb")
const WET:=Color("163356")
const REEF:=Color("1b606b")
const MOSS:=Color("249287")
const SEA:=Color("43d7ad")
const LIGHT:=Color("8cffdf")


static func box(c:CanvasItem,x:float,y:float,w:float,h:float,col:Color)->void:
	c.draw_rect(Rect2(roundf(x),roundf(y),w,h),col)


static func panel(c:CanvasItem,points:PackedVector2Array,fill:Color,rim:=D,n:=1.4)->void:
	c.draw_colored_polygon(points,fill)
	points.append(points[0])
	c.draw_polyline(points,rim,n)


static func gem(c:CanvasItem,p:Vector2,r:float,col:Color)->void:
	c.draw_circle(p,r+1.7,D)
	c.draw_circle(p,r,col.darkened(.49))
	c.draw_circle(p-Vector2(.4,r*.18),r*.79,col)
	c.draw_line(p-Vector2(.69*r,.27*r),p-Vector2(.3*r,.66*r),PEARL,maxf(1.,r*.19))
	box(c,p.x+.26*r,p.y+.38*r,1.6,1.25,PEARL)


static func tube(c:CanvasItem,a:Vector2,b:Vector2,r:float,col:Color,light:Color)->void:
	var n:=a.direction_to(b).orthogonal()
	c.draw_line(a,b,D,r+2.6)
	c.draw_line(a,b,col.darkened(.4),r)
	c.draw_line(a+n*r*.16,b+n*r*.16,col,r*.62)
	c.draw_line(a.lerp(b,.1)+n*r*.32,a.lerp(b,.64)+n*r*.32,light,1.4)
	c.draw_line(a.lerp(b,.71)-n*r*.4,a.lerp(b,.71)+n*r*.26,D,1.3)


static func thorn(c:CanvasItem,a:Vector2,b:Vector2,w:float,col:Color)->void:
	var n:=a.direction_to(b).orthogonal()*w
	panel(c,[a+n,a-n,b],col,D,1.1)
	c.draw_line(a+n*.62,b.lerp(a,.25),PEARL,1.1)


static func leg(c:CanvasItem,origin:Vector2,t:float,i:int,stride:float,bend:float,free:bool)->void:
	var phase:=t*(5.2 if free else 4.6)+i*1.65
	var far:=i%2==1
	var dim:=.36 if far else .0
	var tone:Color=(SEA if free else PRAWN).darkened(dim)
	var cold:Color=(REEF if free else RUST).darkened(dim)
	var light:Color=LIGHT if free else HOT
	var foot:=Vector2((i-2.2)*23.-17.*stride*sin(phase),32.-stride*maxf(0.,cos(phase))*16.)
	var hip:=Vector2((i-2.8)*9.8,3.)
	var s:=1. if i>=3 else -1.
	var knee:=hip+Vector2(s*22.+6.*sin(phase),-12.+bend*10.+3.*cos(phase))
	foot.y=32.-origin.y+(foot.y-32.)
	foot.x-=origin.x
	foot=foot.lerp(hip+Vector2(s*11.,21.),bend*.77)
	var heel:=knee.lerp(foot,.66)+Vector2(6.*s,4.)
	tube(c,hip,knee,9.,cold,light)
	tube(c,knee,heel,7.,tone,light)
	tube(c,heel,foot,4.,cold,light)
	thorn(c,foot,foot+Vector2(-8.,3.),2.8,GOLD)
	gem(c,knee,4.,tone)
	gem(c,heel,2.,BRONZE)
	if not far:thorn(c,knee+Vector2(0,-2),knee+Vector2(s*6.,-12),3.,tone)


static func _hook(c:CanvasItem,p:Vector2,up:float,opening:float,small:bool,free:bool)->void:
	var tone:=SEA if free else PRAWN
	var belly:=REEF if free else RED
	var point:=p+Vector2(-38+opening*5,up*(9.+17.*opening))
	var base:=p+Vector2(0,up*8)
	var outer:=p+Vector2(-20,up*(16.+11.*opening))
	panel(c,[base+Vector2(4,up*3),outer,point,point+Vector2(8,-up*6),p+Vector2(-14,up*(2.+8.*opening)),base-Vector2(0,up*8)],belly)
	tube(c,base,outer,10.,tone,GOLD)
	thorn(c,outer,point,5.,tone)
	thorn(c,point+Vector2(3,0),point+Vector2(-6,-up*9),3.8,PEARL)
	for j in 3:
		var tooth:=p.lerp(point,.45+.14*j)+Vector2(0,up)
		thorn(c,tooth,tooth+Vector2(1.,-up*(4 if small else 6)),2.4,GOLD)
	var edge:=Vector2(0,up*3)
	c.draw_line(base+edge,outer+edge,PEARL,1.4)
	c.draw_line(outer+edge,point,PEARL,1.3)
	for k in 3:
		var grip:=base.lerp(outer,.46+.18*k)
		c.draw_line(grip-edge,grip+edge*.71,belly.darkened(.35),1.32)
		box(c,grip.x-1,grip.y+edge.y,2.,1.3,GOLD)
	c.draw_line(outer-edge*.91,outer.lerp(point,.48)-edge*.65,belly.darkened(.37),1.42)


static func arm(c:CanvasItem,palm:Vector2,opening:float,far:bool,free:bool,broken:=false)->void:
	var shoulder:=Vector2(-18 if far else -22,6)
	var side:=1 if far else -1
	var elbow:=Vector2(shoulder.x+side*23.-palm.y*.24,16.+palm.y*.48)
	var tone:=SEA if free else PRAWN
	var dark:=REEF if free else WINE
	tube(c,shoulder,elbow,13.,dark,tone)
	if broken:
		gem(c,elbow,8.,RED)
		for k in range(-1,2):
			var splinter:=elbow+Vector2(-13.+k*k*4.,k*7.)
			thorn(c,elbow+Vector2(0.,k*3.),splinter,2.8,BRONZE)
		gem(c,elbow,4.,dark)
		gem(c,elbow,2.,HOT)
		return
	tube(c,elbow,palm,10.,tone,GOLD)
	gem(c,elbow,6.2,BRONZE)
	var n:=elbow.direction_to(palm).orthogonal()
	for j in 3:
		var at:=elbow.lerp(palm,.36+j*.19)
		c.draw_line(at-n*5,at+n*4,dark,1.8)
	if not far:thorn(c,elbow+Vector2(-2,-2),elbow+Vector2(-13.,-13.),4.,tone)
	_hook(c,palm,1.,opening,far,free)
	_hook(c,palm,-1.,opening,far,free)
	gem(c,palm,13.,tone)
	c.draw_arc(palm,11.,-PI*.9,-.29,10,GOLD,1.25)
	for k in 7:
		var a:=.23+k*.39
		var perimeter:=Vector2.from_angle(a)
		c.draw_line(palm+perimeter*8.9,palm+perimeter*11.2,BRONZE,1.4)
		if k%2==0:box(c,palm.x+perimeter.x*10,palm.y+perimeter.y*10,1.6,1.3,PEARL)
	c.draw_arc(palm,10.,3.75,4.72,11,PEARL,1.4)
	gem(c,palm,7.,dark)
	gem(c,palm,4.3,LIGHT if free else GOLD)


static func face(c:CanvasItem,t:float,blink:float,raised:float,free:bool,dead:bool)->void:
	var tone:=SEA if free else PRAWN
	var dark:=REEF if free else WINE
	var tip:=LIGHT if free else GOLD
	# Rounded, layered plates instead of a scaled-up juvenile sprite.
	panel(c,[Vector2(-36,-14),Vector2(-9,-21),Vector2(24,-16),Vector2(43,-3),Vector2(41,15),Vector2(30,21),Vector2(-20,22),Vector2(-42,10),Vector2(-47,-5)],dark)
	panel(c,[Vector2(-43,-8),Vector2(-33,-16),Vector2(-10,-18),Vector2(15,-11),Vector2(21,2),Vector2(14,10),Vector2(-11,14),Vector2(-40,9)],tone,dark)
	for i in 5:
		var x:float=3+i*7
		var off:=sin(i*.8+t*1.8)*1.8
		panel(c,[Vector2(x,-9+off),Vector2(x+8,-4+off),Vector2(x+5,13),Vector2(x-3,17),Vector2(x-4,10)],tone.darkened(.06*i),dark,1.)
		box(c,x,-5+off,3,2,tip)
		var rib:=Vector2(x,-4.+off)
		c.draw_line(rib+Vector2(2,3),rib-Vector2(0,-13),tone.lerp(dark,.4),2.)
		c.draw_line(rib+Vector2(5,3),rib+Vector2(3,11),tip,1.)
		box(c,x-1,10,2.,1.4,tip)
	panel(c,[Vector2(-43,4),Vector2(-13,6),Vector2(1,13),Vector2(-6,20),Vector2(-25,19),Vector2(-39,12)],BRONZE if not free else MOSS,dark)
	# An ornamental eye spot follows the exposed gill plates.
	var spot:=Vector2(-12.,-4.)
	c.draw_arc(spot,8.3,-2.28,1.45,20,dark,2.4)
	c.draw_arc(spot,8.3,-2.25,.1,12,tip,1.4)
	c.draw_arc(spot,6.,-1.51,3.8,20,dark,2.)
	c.draw_arc(spot,3.3,-.31,3.11,9,tip,1.4)
	box(c,-14,-6,3,3,dark)
	box(c,-13,-6,1,1,PEARL)
	for i in 5:
		box(c,-35+i*5,9+sin(i*.7+t*4.)*1.4,3,2,PEARL)
	for j in 8:
		var v:=j*1.87
		var x:=-32.+j*5.
		var y:=-14.+absf(4.-j)*.94
		box(c,x,y,4.,1.2,tip)
		if j%3==0:box(c,x+2.,y+2.2,1.5,1.5,PEARL)
		if j<3:box(c,x+sin(v)*2.,-1.+sin(j*.92)*3.,2.2,1.7,dark)
	for j in 2:
		var root:=Vector2(-30.-j*9.,-6.)
		var prev:=root
		for i in range(1,17):
			var v:=i/16.
			var q:=root+Vector2(-(52.+j*15)*v,
				-(25.+j*8.)*sin(v*2.5)*raised+v*(10.+10.*j)+sin(t*3.-i*.43+j)*v*5.)
			c.draw_line(prev,q,D,2.65)
			c.draw_line(prev,q,tip if i>9 else tone,1.3)
			prev=q
		gem(c,prev,1.8,tip)
	for j in 2:
		var base:=Vector2(-35.+j*17.,-8.)
		var swivel:=sin(t*2.6+j*.7)
		var tip_x:=-9.+3.5*j+swivel*3.5
		var eye:=base+Vector2(tip_x,-7.-raised*(14.+4.*j)+sin(t*3.8+j)*1.8)
		var hinge:=base.lerp(eye,.38)+Vector2(-2.,.8)
		var strength:=.92+.08*j
		tube(c,base,hinge,8.8,dark,tip)
		gem(c,base,4.,tone)
		tube(c,hinge,eye,5.8,tone,tip)
		gem(c,hinge,3.6,BRONZE)
		c.draw_circle(eye,10.*strength,D)
		c.draw_circle(eye,8.6*strength,dark)
		c.draw_arc(eye,8.1*strength,.07,2.72,15,tone,1.5)
		var gaze:=eye+Vector2(-2.3+.8*swivel,1.)
		if dead:
			c.draw_arc(eye+Vector2(0,-3),6.,.42,2.71,9,BRONZE,1.5)
			continue
		var squeeze:=1.-blink*.92
		var iris:=LIGHT if free else GOLD
		c.draw_circle(eye,7.2*strength,INK)
		if squeeze>.23:
			c.draw_circle(gaze,5.8*strength*squeeze,HOT if not free else MOSS)
			c.draw_circle(gaze,4.7*strength*squeeze,iris)
			c.draw_arc(gaze,4.1*strength*squeeze,.14,2.9,11,PEARL,1.45)
			var depth:=3.96*squeeze
			var pupil:=gaze+Vector2(-.68,.81)
			c.draw_line(pupil-Vector2(.6,depth),pupil+Vector2(.3,depth-.7),INK,2.7)
			box(c,pupil.x-2.7,pupil.y-.96,2.,1.65,Color.WHITE)
			box(c,pupil.x+1.65,pupil.y+1.39,1.,1.,PEARL)
		# The armored brow narrows towards the diver. The unarmored
		# juvenile has a softer, rounded lid after it leaves the shell.
		var edge:=eye+Vector2(-9.,1.55+blink*2.1-3.2*float(free))
		var top:=eye+Vector2(7.,-6.+blink*3.7)
		panel(c,[edge,eye+Vector2(-4.,-8.),eye+Vector2(3.,-9.),top+Vector2(5.,-3.),top],tone,D,1.3)
		c.draw_line(edge.lerp(top,.19),top,tip,1.5)
		c.draw_line(edge.lerp(top,.24),edge.lerp(top,.52),PEARL,1.)
		if free:L.glow(c,gaze,11.,LIGHT,.23*squeeze)
	for j in 3:
		box(c,-44.+j*4.,1.+j%2,2,1.5,PEARL)


# A glazed, spiral fortress with gold inlaid growth lines. Cracks split
# along the radial sutures and expose either the living pearl or the core.
static func shell(c:CanvasItem,t:float,hue:Color,split:float,quake:float)->void:
	c.draw_circle(Vector2.ZERO,48.,D)
	c.draw_circle(Vector2.ZERO,45.,PLUM)
	for i in 21:
		var a:=i*TAU/21.-.31
		var ray:=Vector2.from_angle(a)
		var next:=Vector2.from_angle(a+TAU/21.)
		var shoulder:=ray*(44.+sin(i*2.93)*1.9)
		var ridge:=Vector2.from_angle(a+.14)*(47.+2.8*sin(i*1.41))
		var root:=ray*(26.+3.*cos(i*.9))
		var sea:=MOSS if i%3 else REEF
		panel(c,[root,shoulder,ridge,next*43.,next*23.],sea,D,1.15)
		var foot:=next*42.
		c.draw_colored_polygon(PackedVector2Array([root.lerp(shoulder,.13),ridge,foot,next*26.]),sea.darkened(.37))
		c.draw_line(ridge,foot,BRONZE,1.5)
		c.draw_line(shoulder,ridge,GOLD,1.8)
		c.draw_line(shoulder.lerp(root,.22),ridge.lerp(root,.22),SEA,1.6)
		c.draw_line(ridge.lerp(root,.72),foot.lerp(root,.65),BRONZE,1.25)
		c.draw_line(root,shoulder,BRONZE,1.)
		c.draw_line(root+ray.orthogonal()*3.,ridge.lerp(root,.24),LIGHT,1.)
		if i%3==1:
			gem(c,ray*37.+ray.orthogonal()*4.3,2.1,hue)
	c.draw_circle(Vector2.ZERO,29.,D)
	c.draw_circle(Vector2.ZERO,27.,WET)
	var spiral:=PackedVector2Array()
	for i in 109:
		var k:=float(i)*.136
		var dir:=Vector2.from_angle(k+1.7)
		var r:=5.+k*1.58
		spiral.append(dir*r)
		if i%4==0:c.draw_line(dir*r,Vector2.from_angle(k+1.6)*(r-5.),REEF,2.)
	c.draw_polyline(spiral,D,6.)
	c.draw_polyline(spiral,BRONZE,3.3)
	c.draw_polyline(spiral,GOLD,1.2)
	for i in 8:
		var dir:=Vector2.from_angle(i*TAU/8.+.12)
		var ray:=PackedVector2Array([dir*8.,dir*14.+dir.orthogonal()*4.,dir*25.-dir.orthogonal()*3.,dir*34.+dir.orthogonal()*2.,dir*46.])
		var dist:=clampf(split*5.-float(i%4)*.26,0.,3.99)
		for k in 4:
			if dist<=k:break
			var tip:=ray[k].lerp(ray[k+1],minf(1.,dist-k))
			c.draw_line(ray[k],tip,D,2.8+quake)
			c.draw_line(ray[k],tip,hue,1.+quake)
	gem(c,Vector2.ZERO,8.,D)
	gem(c,Vector2.ZERO,5.5,hue)
	L.glow(c,Vector2.ZERO,27.+26.*maxf(0.,split-.15),hue,.43+.17*quake+.12*sin(5.*t))


static func tower(c:CanvasItem,levels:int,t:float,light:float,red:bool)->void:
	var roof:=WINE if red else REEF
	var edge:=PRAWN if red else SEA
	for k in levels:
		var y:=-14.*k
		var w:=maxi(7,15-2*k)
		box(c,-w-1,y-12,w*2+2,13,D)
		box(c,-w,y-11,w*2,9,RUST)
		box(c,-w+1,y-9,w*2-2,7,PLUM)
		for n in range(-w+2,w-1,4):
			var shine:=light-.14*cos(t*3.4+n*4.+k)
			box(c,n,y-8,2,5,GOLD if shine>.27 else BRONZE.darkened(.58))
			if shine>.6:box(c,n,y-7,1,3,PEARL)
			box(c,n-1,y-9,1,7,RUST)
		box(c,-w-2,y-2,w*2+4,2,BRONZE)
		for side:int in [-1,1]:
			box(c,side*w-1,y-10,2,9,OCHRE)
			box(c,side*w,y-10,1,9,GOLD)
		var top:=Vector2(0,y-21)
		var left:=Vector2(-w-6,y-13)
		var right:=Vector2(w+6,y-13)
		panel(c,[left,Vector2(-w*.55,y-15),top,Vector2(w*.55,y-15),right,Vector2(w,y-10),Vector2(-w,y-10)],roof)
		for j in range(2,w+4,4):
			var high:=y-19.+6.*j/(w+2.)
			c.draw_line(Vector2(j*.68,high),Vector2(j,y-12),edge,1.25)
			c.draw_line(Vector2(-j*.68,high),Vector2(-j,y-12),edge,1.25)
		c.draw_line(left,Vector2(-w,y-11),GOLD,1.35)
		c.draw_line(right,Vector2(w,y-11),GOLD,1.35)
		c.draw_line(Vector2(-w,y-11),Vector2(w,y-11),BRONZE,1.35)
		for side:int in [-1,1]:
			var root:=Vector2(side*(w+6),y-13)
			c.draw_line(root,root+Vector2(side*1.5,-4),GOLD,1.4)
			if k==0:
				var lamp:=root+Vector2(2.*sin(t*4.+side),7)
				c.draw_line(root,lamp,OCHRE,1.)
				gem(c,lamp,2.6,PRAWN if light>.39 else WINE)
				if light>.35:L.glow(c,lamp,11.,HOT,light*.57)
		if light>.38:L.glow(c,Vector2(0,y-6),22.,GOLD,light*.31)
	var pole:=-14.*levels-4.
	c.draw_line(Vector2(0,pole),Vector2(0,pole-16),D,3.)
	c.draw_line(Vector2(0,pole),Vector2(0,pole-16),GOLD,1.25)
	gem(c,Vector2(0,pole-16),1.55,GOLD)
	for k in 19:
		var y:=pole-14.+sin(t*5.-k*.5)*k*.16
		box(c,k+1,y,1.,7 if k<13 else 5,WINE if red else REEF)
		box(c,k+1,y+1,1.,5 if k<13 else 3,RED if red else MOSS)
		box(c,k+1,y,1.,1.,GOLD)


static func parapet(c:CanvasItem,t:float,lit:float)->void:
	box(c,-62,-8,124,14,D)
	box(c,-60,-7,120,10,RUST)
	box(c,-61,-7,122,2,GOLD)
	box(c,-59,-4,118,7,WET)
	for i in range(-5,6):
		box(c,i*11-3,-3,6,7,REEF)
		box(c,i*11-1,-3,2,6,BRONZE)
		box(c,i*11-4,4,8,2,OCHRE)
		if i%2==0:gem(c,Vector2(i*11,4),1.9,LIGHT if lit>.42 else REEF)
	for side:int in [-1,1]:
		var joint:=Vector2(side*55,-8)
		var tip:=joint+Vector2(side*14,-7.+sin(t*2.7)*3.)
		tube(c,joint,tip,4.4,BRONZE,GOLD)
		gem(c,joint,3.2,HOT)
		thorn(c,tip,tip+Vector2(side*8,-2),2.8,PEARL)
