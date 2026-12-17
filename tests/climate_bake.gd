extends SceneTree
## Native-resolution 2D layers for eight surface climates. The approved
## panorama sheets are drawn as-is; the plants, particles and flowing sheets
## below are original, separately animated pixel artwork.
## godot --headless --script tests/climate_bake.gd
const Ink=preload("res://tests/vista_paint.gd")
const TARGET="res://game/art/climate/"
const W=168
const H=96
const SHADE=[0x41223a,0x563034,0x0c2e38,0x172549,0x07314a,0x1b1240,0x2a1232,0x21132b]
const RIDGE=[0xb44e43,0xce6435,0x176257,0x337fc1,0x135362,0x4c3f9d,0x7b3e85,0x703143]
const GLINT=[0xffb661,0xffdd70,0x89ef89,0xc1ffff,0x68e8ce,0x989eff,0xdea3eb,0xff6532]
var p:=Ink.new()
var id:int
var low:int
var mid:int
var high:int

func tube(x:int,y:int,u:int,v:int,r:int,c) -> void:
	var n:=maxi(absi(x-u),absi(y-v))
	for j in range(n+1):
		var t:=j/float(maxi(1,n))
		p.disc(roundi(lerpf(x,u,t)),roundi(lerpf(y,v,t)),r,c)


func stone(x:int,y:int,w:int,h:int) -> void:
	var a:=x-w/2
	var b:=x+w/2
	var f:=y-h
	p.poly([a,y,a+1,f+h/3,x-2,f,b-3,f+1,b,f+h/2,b-1,y],low)
	if h>6:
		p.poly([a+1,f+h/2,x-2,f+1,b-4,f+2,x+2,f+h/2,x-3,y-1,a+3,y-1],mid)
		p.poly([a+2,f+h/2,x-2,f+1,x+w/4,f+1,x-1,f+h/4],high)
		p.line(x+2,f+h/2,x-1,y-2,p.mix(low,mid,.51))
		for i in range(h/3):
			p.rect(p.r(a+2,b-3),p.r(f+3,y-1),p.r(1,3),1,p.mix(low,mid,p.rng.randf()))


func spike(x:int,y:int,h:int,dx:int,body:int,lit:int) -> void:
	var w:=maxi(3,h/7)
	var u:=x+dx
	var v:=y-h
	p.poly([x-w,y,u-w,v+h/4,u,v,u+w,v+h/5,x+w,y],low)
	p.poly([x-w+2,y-2,u-w+1,v+h/4,u,v+2,u+2,v+h/3,x+1,y-2],body)
	p.poly([u-w+1,v+h/4,u,v+2,u+2,v+h/5,x-1,y-6],lit)
	p.line(u,v+2,x+1,y-7,p.rgb(0xfff9ea,.75))
	p.line(u+1,v+5,u+w-1,v+h/5,body)
	p.line(x+w-2,y-7,u+w-2,v+h/4,body)
	p.glow(u,v+3,10,10,lit,.38)


func cactus(x:int,y:int,h:int) -> void:
	var a:=y-h
	for k in range(3):
		var w:=6-2*k
		var c:int=[low,0x296470,0x438483][k]
		tube(x,y-3,x,a,w,c)
		for j in [-1,1]:
			var px:int=x+j*15
			var py:int=a+15+(8 if j<0 else 0)
			tube(x,py,px,py-2,w-1,c)
			tube(px,py-2,px,py-12,w-1,c)
	p.line(x-3,a+2,x-3,y-8,0x8bb095)
	for pt in [[x,a-5],[x+15,a-5],[x-15,a+3]]:
		bloom(pt[0],pt[1],0xff6359,0xffcc52)
	for i in range(12):
		var xx:=p.r(-4,4)
		var yy:=p.r(a+3,y-5)
		p.rect(x+xx,yy,2,1,0xd4cb78)


func bloom(x:int,y:int,col:int,center:int) -> void:
	for i in range(5):
		var a:=TAU*i/5.0
		var xx:=x+roundi(4*cos(a))
		var yy:=y+roundi(4*sin(a))
		p.disc(xx,yy,3,low)
		p.disc(xx,yy-1,2,col)
		p.rect(xx-1,yy-2,2,1,p.mix(col,0xfffee7,.45))
	p.disc(x,y,3,mid)
	p.disc(x,y-1,2,center)
	p.pixel(x-1,y-2,0xffffcd)


func palm(x:int,y:int,h:int,dx:int,fern:bool) -> void:
	var leaf:=0x399047 if fern else 0x319991
	var sun:=0x95de4c if fern else 0x85ebce
	var u:=x+dx
	var v:=y-h
	var side:=signi(dx)
	tube(x,y-3,u,v,2,low)
	p.line(x-1,y-2,u-1,v,sun)
	var sx:=u+side*19
	p.poly([u-22,v+7,u-18,v-4,u-3,v-10,u+11,v-8,u+22,v+4,u+24,v+12,u+9,v+5,u+2,v+7,u-5,v+3,u-14,v+7,u-19,v+12],low)
	p.poly([u-21,v+6,u-16,v-4,u-3,v-9,u+12,v-6,u+21,v+3,u+9,v,u,v+4,u-6,v+1,u-16,v+4],leaf)
	p.line(u-17,v-3,u-3,v-9,sun)
	p.line(u-3,v-9,u+9,v-6,sun)
	for j in range(-3,4):
		var ex:=u+j*6
		var ey:=v+absi(j)*2
		p.line(u-2,v-7,ex,ey-1,sun)
		p.line(u-1,v-6,ex+1,ey,low)
		if p.chance(.72):p.rect(ex,ey+4,1,2,0xc8fff5)
	p.rect(sx,v+10,2,3,0x6adbfb)


func antler(x:int,y:int,h:int,s:int,coral:bool) -> void:
	var base:=0xc22e73 if coral else 0x9a4837
	var edge:=0xff8870 if coral else 0xffbc63
	var u:=x+s*8
	var v:=y-h
	for layer in range(2):
		var c:=base if layer else low
		var r:=4-2*layer
		tube(x,y-6,x-3*s,y-h/3,r,c)
		tube(x-3*s,y-h/3,u,v+h/3,r-1,c)
		tube(u,v+h/3,u-s*3,v,r-1,c)
		for j in range(3):
			var tx:=x+s*j*3
			var ty:=y-(j+1)*h/5
			var side: int=s*(1 if j%2==0 else -1)
			tube(tx,ty,tx+14*side,ty-8,r-1,c)
			tube(tx+14*side,ty-8,tx+13*side,ty-17,r-1,c)
			tube(tx+10*side,ty-7,tx+19*side,ty-12,r-1,c)
			if layer:
				p.line(tx+12*side,ty-11,tx+13*side,ty-17,edge)
				p.disc(tx+19*side,ty-12,1,edge)
	p.line(u-s*3,v,u-1,v+h/3-3,edge)
	if coral:
		for j in range(6):
			var xx:=x+p.r(-29,29)
			var yy:=p.r(v,y-24)
			p.disc(xx,yy,2,0x82dfeb)
			p.disc(xx+1,yy+1,1,0x0c4557)


func trap(x:int,y:int,h:int,s:int) -> void:
	var u:=x+s*13
	var v:=y-h
	tube(x,y-4,u,v+14,4,low)
	tube(x,y-4,u,v+14,2,0x897541)
	p.oval(u,v+2,15,12,low)
	p.oval(u,v,14,11,0x839632)
	p.oval(u,v,12,9,0xe7cf45)
	p.oval(u,v,11,7,0x532738)
	p.oval(u,v-2,10,5,0x2a1431)
	for j in range(-4,5):
		var tooth:=p.r(2,4)
		p.line(u+2*j,v-7+absi(j),u+2*j,v-7+absi(j)+tooth,0xf8ef89)
		p.rect(u+2*j,v+5-absi(j),1,3,0xfad476)
	tube(u,v-11,u-s*9,v-22,1,low)
	p.disc(u-s*9,v-22,3,0xe569ff)
	p.glow(u-s*9,v-22,9,9,0xfa80ff,.64)


func pose(k:int) -> void:
	p.blank(W,H)
	p.randomize_from(4261+k*419+id*5483)
	low=SHADE[id];mid=RIDGE[id];high=GLINT[id]
	var x:=84
	var y:=91
	var s:=1 if k%2==0 else -1
	for j in range(7):
		stone(x+p.r(-41,41),y-p.r(0,3),p.r(9,26),p.r(7,21))
	match id:
		0:
			cactus(x-15*s,y,p.r(44,64))
			for j in range(6):
				var u:=x+24*s+p.r(-8,8)
				spike(u,y,p.r(14,36),p.r(-23,23),0x1c7a71,0x95d887)
			bloom(x+19*s,y-19,0xff7763,0xffed86)
		1:
			antler(x-11*s,y,p.r(37,56),s,false)
			for j in range(5):
				spike(x+25*s,y,p.r(17,28),p.r(-18,25),0x974321,0xff9137)
			for j in range(3):
				var u:=x+20*s+j*7
				tube(u,y-3,u+s*7,y-31-j*6,1,low)
				p.oval(u+s*7,y-32-j*6,3,7,0xbe4126)
				p.rect(u+s*7-1,y-38-j*6,2,5,0xffc65c)
		2:
			for side in [-1,1]:
				palm(x,y,p.r(33,60),side*p.r(13,30),side==s)
			for j in range(3):
				var u:=x+12*s+j*8
				tube(u,y-6,u+s*8,y-16-j*7,1,low)
				bloom(u+s*8,y-16-j*7,0xad55ff,0xffdc73)
		3,5:
			for j in range(8):
				var q:=j-4
				var body:int=[0x255fbe,0x535bd5,0x6634b7][p.r(0,2)] if id==3 else [0x37218c,0x5535a9,0x422fa3][p.r(0,2)]
				var lit:int=[0x79eaff,0xafbbff,0xeb8cff][p.r(0,2)] if id==3 else [0x6f8cff,0xbb72ff,0xec7dff][p.r(0,2)]
				spike(x+q*9,y,p.r(42,74)-absi(q)*7,q*5+p.r(-7,7),body,lit)
		4:
			antler(x+17*s,y,p.r(38,59),s,true)
			antler(x-20*s,y,33,-s,true)
			for j in range(6):
				spike(x,y,p.r(11,25),p.r(-18,18),0x1b9184,0x76e7f4)
		6:
			for j in range(5):
				spike(x-12*s,y,p.r(15,39),p.r(-26,25),0x421d4f,0xc257b2)
			trap(x+6*s,y,p.r(37,54),s)
			trap(x-23*s,y,p.r(22,34),-s)
		7:
			for j in range(7):
				var q:=j-3
				var u:=x+q*9
				spike(u,y,p.r(29,56)-absi(q)*5,q*5+p.r(-5,5),0x512135,0xc13b25)
			stone(x+22,y,32,28)
			p.path([x+13,y-23,x+25,y-18,x+21,y-11,x+31,y-6],0xff7731)
			p.glow(x+23,y-13,12,14,0xfc4d13,.67)
	for j in range(16):
		stone(x+p.r(-53,53),y+p.r(-1,3),p.r(7,19),p.r(5,15))
		if id==3:
			p.rect(x+p.r(-43,43),y-p.r(4,10),p.r(3,7),1,0xd7ecfe)


func _initialize() -> void:
	var mural:=Image.create(4*W,8*H,false,Image.FORMAT_RGBA8)
	for i in range(8):
		id=i
		for k in range(4):
			pose(k)
			mural.blit_rect(p.image,Rect2i(0,0,W,H),Vector2i(k*W,i*H))
	var code:=mural.save_png(ProjectSettings.globalize_path(TARGET+"coasts.png"))
	p.blank(768,512)
	p.randomize_from(41899)
	# Translucent mist and weather sheets. Wrap and horizontal translation
	# preserve their silhouettes independently from the cliffs and scenery.
	var n:=FastNoiseLite.new()
	n.seed=24
	n.fractal_octaves=4
	n.frequency=.016
	for x in range(768):
		var a:=x/768.0*TAU
		var u:=sin(a)*127
		var v:=cos(a)*127
		var curve:=19*sin(a*2)+6*cos(a*5)+2*sin(a*24)
		for y in range(92):
			var f:=n.get_noise_3d(u,y*3.9,v)
			var span:=absf(y-47+curve*.43)/51.0
			var air:=clampf((1-span+f*.95-.17)*.57,0,1)
			if air>.05:p.pixel(x,y,p.rgb(0xffffff,air))
			var grain:=n.get_noise_3d(u*5,y*1.2,v*5)
			var height:=1-absf(y-49+curve)/46.0
			if grain+.1>0 and height>0:
				p.pixel(x,y+96,p.rgb(0xffffff,(grain+.1)*height*.76))
		# Aurora, then a crest of broken foam.
		var edge:=roundi(261+curve*.72+sin(a*3.0)*11)
		var k:float=p.rng.randf_range(.45,.82)
		for j in range(45):
			var q:=j/45.0
			p.pixel(x,edge-j,p.rgb(p.mix(0x72ffdf,0xc86aff,q*1.5),k*pow(1-q,1.4)))
		edge=roundi(329+6*sin(a*10)+4*sin(a*21)+p.r(-1,1))
		for j in range(35):
			var q:=j/35.0
			var color:=p.gradient([0,0xffffff,.12,0x52f4f1,.4,0x169bbc,.9,0x155e91],q)
			p.pixel(x,edge+j,p.rgb(color,maxf(0,1-q+p.rng.randf_range(-.12,.13))))
		if p.chance(.24):p.rect(x,edge-p.r(1,15),p.r(1,2),1,p.rgb(0xffffff,.86))
	p.glow(68,444,63,63,0xffffff,1.0,2.5)
	if p.image.save_png(ProjectSettings.globalize_path(TARGET+"currents.png"))!=OK:code=1
	print("Climate layers baked")
	quit(code)
