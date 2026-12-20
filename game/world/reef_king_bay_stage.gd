extends RefCounted
## The backdrop is a hand-built continuation of the submerged city. It
## slides in three planes. The broken gate and the arch never cross the
## animal's eyes, and a tidal lip occludes the planted feet.
const Life=preload("res://game/field/life_art.gd")
const INK:=Color("080b1a")
const BLUE:=Color("123351")
const CYAN:=Color("58ffe2")
const GREEN:=Color("207d87")
const COPPER:=Color("e49059")
const GOLD:=Color("ffcf73")
const WHITE:=Color("fff7df")


static func _box(c:CanvasItem,x:float,y:float,w:float,h:float,col:Color)->void:
	c.draw_rect(Rect2(roundf(x),roundf(y),w,h),col)


static func _glow(c:CanvasItem,p:Vector2,size:float,col:Color)->void:
	_box(c,p.x-size,p.y-.5,2*size,1.,col)
	_box(c,p.x-.5,p.y-size,1.,2*size,col)
	_box(c,p.x-.8,p.y-.8,1.6,1.6,WHITE)


static func _old(c:CanvasItem,x:float,y:float,color:Color,haze:Color,n:int)->void:
	var floors:=1+posmod(n*31,3)
	_box(c,x-14,y,28.,170.,color)
	for i in floors:
		var w:=16.-3*i
		var at:=y-17.*i
		_box(c,x-w,at-12,w*2,17,color)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x-w-8.,at-8.),Vector2(x,at-24.),Vector2(x+w+8.,at-8.)]),color)
		_box(c,x-w-7.,at-9.,2*w+14.,1.,haze)
		for side:int in [-1,1]:
			var eave:=Vector2(x+side*(w+5.),at-9.)
			c.draw_line(eave,eave+Vector2(side*3.,-5.),color,2.)
			c.draw_line(eave,eave+Vector2(side*1.,-2.),haze,1.)
			_box(c,x+side*(w-2.),at-8.,2.,6.,haze)
			_box(c,x+side*(w+1.),at-13.,3.,3.,color)
			if i==0 and side==1:
				_box(c,eave.x-1.,eave.y+1.,1.,9.,color)
				_box(c,eave.x-2.,eave.y+7.,3.,3.,haze.lerp(GOLD,.33))
		_box(c,x-w,at-1.,w*2.,1.,haze)
		for k in range(-2,3):
			if posmod(n*5+i*3+k,4)>1:continue
			_box(c,x+k*4.,at-6.,2.,4.,haze)
	var top:=y-floors*17.-19.
	_box(c,x-1,top,2.,14.,color)
	_box(c,x-2.,top+2.,4.,1.,color)
	for k in 7:
		_box(c,x+k+1,top+1.+sin(.7*k+n)*1.6,1.,3.+k%2,color)
	for k in 3:
		_box(c,x-10.+k*8.,y+5,2,23.,color.lerp(haze,.42))


static func _arch(c:CanvasItem,x:float,y:float,t:float,tint:Color,s:int)->void:
	var col:=INK.lerp(tint,.13)
	var edge:=INK.lerp(tint,.34)
	for k in range(1,12):
		var width:=12.+2.*(k%3)
		var v:=y+k*17.
		_box(c,x-width,v,width*2,18.,INK)
		_box(c,x-width+2.,v,width*2-4.,16.,col)
		_box(c,x+width*s*.8-1,v,2.,15.,edge)
		_box(c,x-width+2.,v,2.*width-4.,1.,INK.lerp(tint,.24))
		_box(c,x+s*4.-5.,v+11.,7.,1.1,INK)
		_box(c,x+s*4.-2.,v+9.,4.,1.1,INK)
		_box(c,x-s*width*.71,v+1.,1.,11.,INK)
		if k%4==2:
			_box(c,x-width-2.,v-2.,2.*width+4.,4.,INK)
			_box(c,x-width-2.,v-2.,2.*width+4.,1.,edge)
			_box(c,x-width*.57,v,2.,6.,GREEN)
		if k%3:
			_box(c,x-4.,v+3.,8.,9.,INK)
			_box(c,x-2.,v+4.,4.,6.,edge)
	var a:=Vector2(x-s*6,y)
	var b:=Vector2(x+s*47,y-14)
	c.draw_line(a,b,INK,16.)
	c.draw_line(a,b,col,9.)
	c.draw_line(a+Vector2(0,4),b+Vector2(0,4),edge,2.)
	for j in 5:
		var p:=a.lerp(b,j*.22)
		var size:=12.+j%2*4
		_box(c,p.x-4,p.y,8,size,INK)
		_box(c,p.x-3,p.y+1.,4.,size-3.,col)
	var ring:=b+Vector2(0,28.+3.*sin(t*1.7))
	c.draw_line(b,ring,COPPER,1.)
	c.draw_circle(ring,5.0,INK)
	c.draw_circle(ring,3.8,COPPER)
	c.draw_circle(ring,2.1,GOLD)
	Life.glow(c,ring,21.,GOLD,.37)
	for k in 4:
		var last:=a+Vector2(s*k*5,-3)
		for i in 8:
			var q:=last+Vector2(2.1*sin(t*1.6-k+i*.66),3.+k*.8)
			c.draw_line(last,q,col,3.)
			if i%2==0:_box(c,q.x,q.y,4.,2.,edge)
			last=q


static func bay(c:CanvasItem,t:float,warm:float,slide:float,bright:float,crest:float)->void:
	var hue:=Color("41bfca").lerp(Color("fe753f"),warm)
	var mid:=INK.lerp(hue,.32+.15*bright)
	var deep:=INK.lerp(hue,.11)
	_box(c,0,0,480,270,INK)
	for j in range(1,44):
		var y:=6.*j
		_box(c,0,y,480,6,deep.lerp(mid,sin(PI*y/266.)))
	Life.glow(c,Vector2(264.+slide,96),185.,hue,.35+bright*.23)
	for k in 8:
		var x:=35.+57*k+17.*sin(k*8.+t*.35)+slide
		var dx:=sin(k*1.6)*44.-38.
		var span:=8.+22.*cos(k*1.53)*cos(k*1.53)
		var poly:=PackedVector2Array([Vector2(x,2),Vector2(x+span,2),Vector2(x+span*1.3+dx,176),Vector2(x+dx,176)])
		c.draw_colored_polygon(poly,Color(hue,.035+.03*bright))
		c.draw_line(Vector2(x+2,0),Vector2(x+dx+2,152),Color(WHITE,.055),1.)
	# Flooded aqueduct and silhouettes of the lower city.
	var far:=INK.lerp(hue,.22)
	for j in 9:
		var base:=Vector2(60.*j+slide*.52,139.)
		var y:=15.+13.*sin(j*.78)+19.*cos(j*1.3)
		var tint:=INK.lerp(hue,.28)
		_box(c,base.x-7,base.y-y-10.,14.,y+47.,tint)
		_box(c,base.x-4,base.y-y-19.,8.,12.,tint)
		_box(c,base.x-1,base.y-y-28.,2.,17.,tint)
		_box(c,base.x-8,base.y-y-9.,16.,1.,mid)
	for k in range(-1,9):
		var x:=k*65.+slide-5.
		_box(c,x,145,8,90,far)
		c.draw_arc(Vector2(x+36,166),29.,PI,TAU,16,far,7.)
		_box(c,x,137,65.,6.,far)
		_box(c,x,137,65.,1.,mid)
		for j in 7:_box(c,x+j*9.,133.+j%2,4.,4.,far)
		_box(c,x+6,148,1.,28.,mid)
		c.draw_arc(Vector2(x+36,166),25.,PI,TAU,22,INK.lerp(hue,.29),1.)
	for j in range(-1,11):
		var p:=j*53.+slide*1.26
		var y:=151.+23.*sin(j*4.8)
		_old(c,p,y,far,INK.lerp(hue,.35),j)
	for k in 19:
		var x:=28.*k+slide*1.36+10.*sin(k*5.)
		var rise:=sin(k*1.24)*9.
		var y:=178.+rise+sin(t*.9+k)*4.
		var lit:=GOLD.lerp(hue,.22)
		Life.glow(c,Vector2(x,y),17.,lit,.19+.13*sin(k+2.*t))
		_box(c,x,y,2.,2.,lit)
		_box(c,x+2,y-2,1.,1.,WHITE)
	for j in 9:
		var p:=Vector2(fposmod(j*31-t*15,550)-22,67+17*sin(t*1.3+j*1.6)+j*5)
		var fin:=sin(t*4.+j)*2.3
		_box(c,p.x-4,p.y-1,7.,2.,far)
		c.draw_line(p+Vector2(2,0),p+Vector2(6,fin),far,1.4)
		_box(c,p.x-3,p.y-1,1.,1.,Color(GOLD,.44))
	for s:int in [-1,1]:
		var x:=240.-s*194.+slide*1.9
		_arch(c,x,61.-s*10.+sin(t*.5)*2,hue.r+t,hue,s)
		for k in 4:
			var p:=Vector2(x+s*float(k*16-22),165.+13.*sin(k*1.8))
			_box(c,p.x,p.y,22,45,INK.lerp(hue,.11))
			_box(c,p.x,p.y,22,2,far)
	for k in 52:
		var p:=Vector2(fposmod(k*151.55+t*5.+slide,490.),198.-fposmod(k*32.1+t*(7.+k%11),180.))
		var gem:=Color(hue.lerp(GOLD,float(k%4)/3.),.39+.32*sin(t*2.+k*3.))
		_box(c,p.x,p.y,1.+k%2,1.,gem)
	# Broken granite stage, overlapping tide and reflected lamps.
	_box(c,0,201,480,69,INK)
	for i in range(-1,14):
		var x:=40.*i+slide*2.
		var y:=197+int(2.5*sin(i*3.3))
		_box(c,x,y,39,16,far)
		_box(c,x+1,y,37,2,mid)
		_box(c,x+5,y,14,1,hue)
		_box(c,x+4,y+10,29,3,deep)
		_box(c,x+17,y+6,5,4,INK)
	for j in 39:
		var y:=211+j
		var color:=INK.lerp(hue,.26*(39.-j)/39.)
		_box(c,0,y,480,1,color)
		for k in 4:
			var x:=240.+110.*(k-1.6)+sin(t*3.+j*.41)*6.+12.*sin(32.*j+k)
			var col:=hue if k%2 else GOLD
			_box(c,x,y,1.+posmod(k*13+j,17),1.,Color(col,(.28+crest*.13)*(39.-j)/39.))


static func foam(c:CanvasItem,t:float,warm:float,crest:float)->void:
	var hue:=CYAN.lerp(COPPER,warm)
	for j in 60:
		var x:=j*8
		var y:=207.+sin(j*.64+t*2.3)*(1.5+crest*2.)+sin(j*1.44+t*1.9)
		_box(c,x,y,8,5,INK.lerp(hue,.15))
		_box(c,x,y,8.,1.,Color(hue,.63))
		if j%3==0:_box(c,x,y-1.,4.,1.,WHITE)
	for i in 23:
		var x:=i*23-6
		var y:=220.+11.*sin(i*1.5+t*.4)
		_box(c,x,y,19.,1.,Color(hue,.27))
	for i in 18:
		var x:=i*30-23
		var h:=6.+14.*sin(i*14.21)+24.*absf(float(x)-240.)/240.
		_box(c,x,251-h,31,h+19.,INK)
		for k in 3:
			var y:=251.-h-sin(k*1.47+i)*9.
			_box(c,x+k*9,y,10,h+30.,INK)
			var a:=Vector2(x+k*9,y)
			var tip:=a+Vector2(4.*sin(t*2.+k*3.),-15.-k*4)
			if h>19:
				c.draw_line(a,tip,INK,3.)
				for j in 3:
					var side:float=1. if (j+i)%2 else -1.
					var leaf:=a.lerp(tip,.3+j*.24)
					c.draw_line(leaf,leaf+Vector2(side*5.,-5.),INK,3.)
					_box(c,leaf.x+side*4.-1.,leaf.y-7.,2.,4.,INK)
					_box(c,leaf.x+side*4.-1.,leaf.y-8.,1.,1.,Color(hue,.21))
				_box(c,tip.x,tip.y,2,3,Color(hue,.29))
