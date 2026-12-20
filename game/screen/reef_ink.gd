extends RefCounted
## Cutaway of the reef. The four markers share a single water column.
const Ink=preload("res://game/ui/breeze.gd")
const Cast=preload("res://game/art/cast.gd")
const Reef=preload("res://game/world/reef.gd")
const L=preload("res://game/ui/ledger.gd")
const ATLAS=preload("res://game/art/horizons/biomes-2.png")
const DEEP:=Color("091827")
const COPPER:=Color("c28158")
const PEARL:=Color("ffdfa2")
const PINS:=[Vector2(276,272),Vector2(656,272),Vector2(465,428),Vector2(465,606)]
const COLORS:=[Color("85e1a1"),Color("ff9989"),Color("89d9ff"),Color("f4c079")]
const ICONS:=["cap","spice","crystal","gyro"]


static func _dot(c:CanvasItem,p:Vector2,w:float,h:float,col:Color)->void:
	c.draw_rect(Rect2(p.round(),Vector2(w,h)),col)


static func bay(c:CanvasItem,t:float)->void:
	var rect:=Rect2(111,151,714,543)
	var tile:=ATLAS.get_size()*.5
	c.draw_texture_rect_region(ATLAS,rect,Rect2(Vector2(tile.x*.17,tile.y),Vector2(tile.y*714./543.,tile.y)),Color(.53,.66,.83))
	for i in 91:
		var pos:=Vector2(111,151+6*i)
		_dot(c,pos,714,6,Color("041125",minf(.92,.25+pow(i/90.,1.5)*.63)))
	for x in [194,278,305,538,653,774]:
		var width:float=10+x%49
		var end:=Vector2(x-72+sin(t*.24+x)*15,468+x%130)
		var start:=Vector2(x,152)
		var beam:=PackedVector2Array([start,start+Vector2(width,0),end+Vector2(width*1.5,0),end])
		c.draw_polygon(beam,PackedColorArray([Color("9ffce518"),Color("9ffce510"),Color.TRANSPARENT,Color.TRANSPARENT]))
	for i in 40:
		var h:=i*.025
		_dot(c,Vector2(111+i*3,151),3,543,Color(DEEP,.75*(1.-h)))
		_dot(c,Vector2(822-i*3,151),3,543,Color(DEEP,.75*(1.-h)))
	for i in 108:
		var p:=Vector2(126.+fposmod(43.9*i+t*4.,680.),168.+fposmod(193.7*i-(3+i%10)*t,487.))
		_dot(c,p,2+i%3,2+i%3,Color("93ffe1",.21+.2*sin(t+i)))
	for side in [-1,1]:
		for i in 19:
			var x:float=(123 if side==1 else 803)+i*12*side
			var h:=roundi(6+pow((19-i)*.055,1.4)*122*(.76+.25*cos(i*2.51)))
			var center:=Vector2(x,690)
			c.draw_line(center,center-Vector2(0,h),Color("0b2837"),7)
			for j in range(0,h,10):
				var q:=center+Vector2(0,-j)
				var a:=Vector2((9+3*sin(i+j+t))*(1 if (j/10)%2 else -1),-8)
				c.draw_line(q,q+a,Color("184451"),3.)
		for i in 10:
			var origin:=Vector2(140+i*19 if side==1 else 798-i*19,693)
			for j in range(0,25+i%5*5,4):
				_dot(c,origin+Vector2(6*sin(j*.11+t+i),-j-3),7,4,Color("205360") if j>17 else Color("112837"))


static func _brick(c:CanvasItem,p:Vector2,n:int,col:Color)->void:
	_dot(c,p,n,7,col.darkened(.38))
	_dot(c,p,n,4,col)
	_dot(c,p,n-3,1,col.lightened(.46))


static func _building(c:CanvasItem,p:Vector2,h:int,qty:int,col:Color)->void:
	_dot(c,p-Vector2(7,h),16,h,Color("132735"))
	for j in range(0,h-2,7):_dot(c,p-Vector2(5,j+4),10,3,Color("274357"))
	for j in qty:
		_dot(c,p-Vector2(3,h-j*8-2),5,5,col)
		_dot(c,p-Vector2(2,h-j*8-2),2,4,PEARL)
	for i in 4:_brick(c,p-Vector2(11-i*2,h+i*4),23-i*4,col.darkened(.28))
	_dot(c,p-Vector2(1,h+16),3,6,PEARL)


static func marker(c:CanvasItem,i:int,p:Vector2,t:float)->void:
	var color:Color=Reef.COLORS[i]
	if i==0:
		for j in 9:
			var h:int=23+int(sin(j*.78)*12.)+j
			var root:=p+Vector2(j*9-37,23)
			for k in range(0,h,3):
				var q:=root+Vector2(sin(t*1.4+k*.132+j)*5,-k)
				_dot(c,q,5,4,Color("20705a"))
				if k%9==0:
					_dot(c,q+Vector2(-4,-2),6,4,Color("59c782"))
					_dot(c,q+Vector2(4,-5),5,5,Color("b6ee82"))
		Cast.item(c,p+Vector2(1,-9), "eel",4.5)
	elif i==1:
		for j in 3:
			var at:=p+Vector2(24*j-24,25)
			_building(c,at,37 if j==1 else 22,2,COPPER)
			_dot(c,at-Vector2(7,11),16,11,Color("ee5438"))
			_dot(c,at-Vector2(4,8),10,8,Color("ffcf61"))
			for k in 4:_dot(c,at-Vector2(6*cos(t+j+k),39+fposmod(k*8.+t*12,27)),3,3,Ink.Gold)
	elif i==2:
		for j in 5:_building(c,p+Vector2(j*20-40,16),50-absi(2-j)*13,2,color)
		for j in 2:_brick(c,p+Vector2(-47-j*6,16+j*6),98+j*12,Color("518c95"))
		Cast.item(c,p+Vector2(0,9),"relic",3.25)
	else:
		for side in [-1,1]:
			for leg in 3:
				var q:=p+Vector2(side*22,7+leg*5)
				var elbow:=q+Vector2(side*(33-leg*7),-10+leg*7)
				var tip:=elbow+Vector2(side*8,14+4*sin(t*2.+leg))
				for a in [[q,elbow],[elbow,tip]]:
					c.draw_line(a[0],a[1],Color("471e2a"),11)
					c.draw_line(a[0],a[1],COPPER,6)
					c.draw_line(a[0],a[1],PEARL,1)
			_building(c,p+Vector2(side*13,-7),19,2,COPPER)
		Cast.item(c,p+Vector2(0,5),"carapace",5.8)
		for side in [-1,1]:_dot(c,p+Vector2(side*9-2,16),6,4,Color("ffdd81"))
	if i<2:
		for j in 6:_brick(c,p+Vector2(-46+16*j,25),16,color.darkened(.45))


static func routes(c:CanvasItem,rows:Array,sel:int,t:float)->void:
	for i in 3:
		var sink:Vector2=PINS[2 if i<2 else 3]
		var start:Vector2=PINS[i]
		var col:Color=Reef.COLORS[i]
		if not rows[i].done:col=Color("799ca8")
		for j in range(5,18):
			var f:float=j/22.
			var q:=start.lerp(sink,f)
			if i<2:q.y-=31*sin(f*PI)
			var energy:=4. if posmod(j-floori(t*9),13)==0 else 2.
			c.draw_circle(q,energy,col)
	for i in 4:
		var p:Vector2=PINS[i]
		var color:Color=Reef.COLORS[i]
		c.draw_circle(p,52,Color("071620de"))
		L._glow(c,p,55,Color(color,.29 if sel==i else .09))
		c.draw_circle(p,53,Color(color,.69 if sel==i else .28),false,2)
		if sel==i:
			for j in 3:
				var a:=TAU*j/3.+.5*t
				c.draw_arc(p,61,a,a+1.44,24,color,3,true)
		marker(c,i,p,t)


static func preview(c:CanvasItem,p:Vector2,kit:Vector2i,t:float)->void:
	var hue:Color=COLORS[2+kit.y] if kit.y>=0 else Ink.Aqua
	L._glow(c,p,119,Color(hue,.18))
	for i in 40:
		var a:=Vector2.from_angle(TAU*i/40.)
		c.draw_line(p+a*102.,p+a*(112 if i%5==0 else 106),Color(hue,.62 if i%5==0 else .26),2.)
	var gun:=p+Vector2(-15,2*sin(t*2.))
	Cast.item(c,gun,"pulse",8.)
	for i in 2:
		if kit[i]<0:continue
		var tone:Color=COLORS[2*i+kit[i]]
		var at:=gun+Vector2(-61,29) if i==0 else gun+Vector2(57,-29)
		c.draw_line(gun,at,Color(tone,.5),2.)
		c.draw_circle(at,18,DEEP)
		c.draw_arc(at,19,0,TAU,24,tone,1.6)
		Cast.item(c,at,ICONS[2*i+kit[i]],2.4)
