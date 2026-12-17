extends RefCounted
## Seven deployable appliances. Drawn in the 576-pixel hull's native units
## and anchored to its feet. No transform changes, including in dinner mode.
const INK=Color("0b142a")
const RAIL=Color("334e6a")
const STEEL=Color("91abc2")
const BRASS=Color("e79b52")
const FROST=Color("fff5cc")
const HOT=Color("fe644c")
const COLD=Color("6cffff")
const TINT=[FROST,Color("ffbd53"),Color("93ffbe"),Color("ffd281"),
	Color("64f6fd"),Color("c6a3ff"),Color("cdff66"),Color("ff9444")]
var c:CanvasItem
var p:Vector2
var t:float
var scale:float
var id:int
var fx:Texture2D
var ext:float
var dye:Color
var a:int
var b:int
var high:int
var online:bool


func paint(canvas:CanvasItem,base:Vector2,at:float,unit:float,opening:float,weather:int,
		active:bool,texture:Texture2D,preview_hull:int=-1) -> void:
	c=canvas;p=base;t=at;scale=unit;id=weather;fx=texture;online=active
	ext=smoothstep(.65,.99,opening)
	dye=TINT[id]
	var state=canvas.get_node_or_null("/root/Game")
	var hull:=clampi(int(state.s.get("hull",0)),0,4) if state!=null else 0
	if preview_hull>=0:hull=clampi(preview_hull,0,4)
	a=[-331,-338,-346,-353,-349][hull]
	b=[216,245,241,237,250][hull]
	high=[313,367,371,368,378][hull]
	if preview_hull<0 and hull != 4 and state != null and int(state.s.get("shop",{}).get("hangar",0))==0:
		a=-253 if hull==0 else -303
	if active and ext>.7:
		_field()
	for side in [-1,1]:
		var x:=a if side<0 else b
		_platform(x)
		if not active:
			_stowed(x)
			continue
		_pillar(x,side)
	if not active:
		_drift()


func _at(x:float,y:float) -> Vector2:
	return p+Vector2(x,y)*scale


func _box(x:float,y:float,w:float,h:float,col:Color) -> void:
	c.draw_rect(Rect2(_at(x,y),Vector2(w,h)*scale),col)


func _line(x:float,y:float,u:float,v:float,col:Color,width:=1.0) -> void:
	c.draw_line(_at(x,y),_at(u,v),col,maxf(.38,width*scale))


func _halo(x:float,y:float,r:float,col:Color) -> void:
	c.draw_texture_rect_region(fx,Rect2(_at(x-r,y-r),Vector2.ONE*2*r*scale),Rect2(4,380,128,128),col)


func _lamp(x:int,y:int,w:int,color:Color,r:=14) -> void:
	_box(x-w/2-1,y-2,w+2,5,INK)
	_box(x-w/2,y-1,w,3,color)
	_box(x-w/2+2,y-1,w-4,1,FROST)
	_halo(x,y,r,Color(color,.54+.23*sin(t*3+x*.08)))


func _body(x:int,y:int,w:int,h:int,col:Color) -> void:
	if h<4:return
	_box(x-w/2,y+1,w,h-2,INK)
	_box(x-w/2+2,y,w-4,h,INK)
	_box(x-w/2+2,y+2,w-4,h-5,col)
	_box(x-w/2+3,y+1,w-7,2,STEEL)
	_box(x-w/2+2,y+3,2,h-6,RAIL)
	_box(x+w/2-4,y+3,2,h-5,INK)


func _platform(x:int) -> void:
	_body(x,-9,29,10,RAIL)
	_body(x,-14,22,8,BRASS)
	_box(x-7,-12,14,2,INK)
	for i in [-10,6]:
		_box(x+i,-5,4,2,dye if online else HOT)
		_box(x+i,-4,2,1,FROST)


func _stowed(x:int) -> void:
	_body(x,-23,16,12,RAIL)
	var power:=sin(t*3.2+x*.24)
	_lamp(x,-19,8,HOT if power>-.3 else Color("a75149"),16)
	_box(x-2,-28,4,5,INK)
	_box(x-1,-27,2,3,HOT)


func _field_point(q:float) -> Vector2:
	var level:float=[0,82,102,76,80,107,95,106][id]
	var cx:=float(a)+float(b-a)*(.048*q*(1-q)*(1-2*q)+q*q*(3-2*q))
	var crest:=246.0 if high>345 else 224.0
	if scale<.85:crest+=30.0
	var extent:=absf(2.0*(cx-a)/(b-a)-1.0)
	var cy:float=-level-(crest-level)*pow(maxf(0,1.0-pow(extent,3.35)),.29)
	return Vector2(cx,cy)


func _field() -> void:
	var strength:=smoothstep(.72,.98,ext)
	var last:=_field_point(0)
	# A narrow perimeter and translucent top edge leave diners readable.
	for j in range(1,65):
		var q:=j/64.0
		var v:=_field_point(q)
		var arc:=.55+.20*sin(t*2.9+q*11)
		_line(last.x,last.y,v.x,v.y,Color(dye,.16*strength),4)
		_line(last.x,last.y,v.x,v.y,Color(dye,arc*strength),1.34)
		if j%8==0:
			_box(v.x-1,v.y-1,3,3,Color(FROST,.91*strength))
		if id==2:
			_line(last.x,last.y+4,v.x,v.y+4,Color(COLD,.61*strength),1.1)
			if j%4==0:_line(v.x,v.y,v.x,v.y+5,Color(FROST,.83*strength),1.3)
		if id==7:
			var heat:=.5+.5*sin(4*q*TAU+t*2.1)
			var tone:=COLD.lerp(HOT,heat)
			_line(last.x,last.y-6,v.x+1,v.y-3,INK,8)
			_line(last.x,last.y-7,v.x+1,v.y-4,RAIL,5)
			_line(last.x,last.y-9,v.x,v.y-6,tone,2)
		last=v
	# Under rain, droplets collect on the panes and run to both gutters.
	for i in range(14 if id==2 else 6):
		var f:=fposmod(t*(.31 if id==2 else .18)+i*.283,1)
		var q:float=.5+(.48*f if i%2 else -.48*f)
		var v:=_field_point(q)
		if id==2:
			_box(v.x-1,v.y-4,2,4,COLD)
			_box(v.x,v.y-4,1,2,FROST)
		else:
			_halo(v.x,v.y,10,Color(dye,.59*strength))
			_box(v.x-2,v.y,5,1,FROST)
			_box(v.x,v.y-2,1,5,FROST)


func _pillar(x:int,side:int) -> void:
	var h:=roundi(ext*float([0,82,102,76,80,107,95,106][id]))
	if h<16:return
	_body(x,-h,11,h-7,RAIL)
	_box(x-2,-h+3,3,h-16,dye)
	for y in range(-h+10,-17,19):
		_box(x-6,y,12,4,INK)
		_box(x-5,y,9,1,BRASS)
		_box(x-1,y,3,2,dye)
	_body(x,-h-8,20,17,RAIL)
	_lamp(x,-h,11,dye,24)
	if ext<.83:return
	match id:
		1:_cyclone(x,side)
		2:_greenhouse(x,side)
		3:_deicer(x,side)
		4:_ballast(x,side)
		5:_conductor(x,side)
		6:_purifier(x,side)
		7:_radiator(x,side)


func _cyclone(x:int,side:int) -> void:
	_body(x,-72,22,43,Color("5a3e3d"))
	_box(x-7,-68,14,34,Color("271d30"))
	for j in range(7):
		var y:=fposmod(t*26+j*5.0,33.0)
		_line(x-7,-68+y-2,x+7,-68+y+2,dye,2)
		_box(x-6+roundi(fposmod(t*37+j*5.0,11)),y-69,3,2,FROST)
	_body(x,-28,20,13,BRASS)
	for j in range(15):
		var f:=fposmod(t*.91+j*.071,1.0)
		var a0:=f*11+t*4
		var pos:=x+side*(8+(1-f)*19)+8*sin(a0)
		_box(pos,-18-58*f,3,1.8,Color(FROST,.85))


func _greenhouse(x:int,side:int) -> void:
	_body(x,-35,25,23,Color("1c6170"))
	_box(x-8,-31,15,12,Color("0f3643"))
	var fill:=5+roundi(2.2*sin(t*2))
	_box(x-7,-19-fill,13,fill,dye)
	_box(x-7,-20-fill,13,1,FROST)
	_line(x,-96,x+side*10,-85,COLD,3)
	_line(x+side*10,-85,x+side*10,-34,INK,5)
	_line(x+side*10,-85,x+side*10,-34,STEEL,2)
	for j in range(4):
		_box(x+side*10-1,-86+fposmod(t*44+j*13,50),2,5,FROST)
	for j in [-1,1]:
		_line(x,-42,x+10*j,-49,dye,4)
		_line(x,-44,x+6*j,-49,FROST,1)


func _deicer(x:int,side:int) -> void:
	for i in range(5):
		var y:=-62+i*9
		_body(x,y,21,8,Color("6d473b"))
		_lamp(x,y+3,14,FROST if sin(i+t*4.6)>.5 else dye,13)
		_box(x+side*8,y+5,3,3,BRASS)
	for i in range(8):
		var u:=x-side*(11+6*i)
		var warm:=.5+.5*sin(t*4-i*.79)
		_box(u,-3,5,2,dye.lerp(HOT,warm))
		_halo(u,-4,12,Color(HOT,warm*.62))
		_box(u,-5-fposmod(t*14+i*5,13),1,2,Color(FROST,warm*.71))


func _ballast(x:int,side:int) -> void:
	# Twin compressed-air floats with staggered pressure jets.
	var lift:=roundi(1.5*sin(t*2+side))
	_body(x,-44+lift,26,29,Color("186479"))
	_body(x,-40+lift,30,19,Color("34949a"))
	for j in [-8,6]:
		_box(x+j,-42+lift,4,24,INK)
		_box(x+j+1,-41+lift,2,21,STEEL)
	_lamp(x,-31+lift,9,COLD)
	for i in range(6):
		var y:=fposmod(29*t+11*i,72)
		var u:=x+side*(17+4*sin(y*.16))
		c.draw_arc(_at(u,-16-y),scale*(1.2+i%3),0,TAU,11,Color(COLD,.86),.78*scale)
		_box(u-1,-18-y,1,1,FROST)


func _conductor(x:int,side:int) -> void:
	_body(x,-182,10,76,RAIL)
	_box(x-1,-177,3,68,BRASS)
	for i in range(5):
		var y:=-152+i*8
		_body(x,y,24,7,STEEL)
		_box(x-9,y+2,17,2,COLD)
		_box(x-8,y+2,5,1,FROST)
	_lamp(x,-180,9,COLD,32)
	for direction in [-1,1]:
		_line(x,-32,x+direction*15,-4,INK,6)
		_line(x,-31,x+direction*15,-5,BRASS,3)
		_box(x+direction*15-4,-4,9,5,INK)
		_box(x+direction*15-3,-3,7,2,COLD)
	var phase:=fposmod(t+(0 if side<0 else 2.9),7.4)
	if absf(phase-1.5)>.32:return
	var power:=1-absf(phase-1.5)/.32
	var old:=Vector2(x,-180)
	for j in range(1,11):
		var u:=x+side*(8*j+roundi(15*sin(j*18+floorf(t*13))))
		var v:=-180-j*23
		_line(old.x,old.y,u,v,Color(dye,.38*power),7)
		_line(old.x,old.y,u,v,Color(COLD,.96*power),3)
		_line(old.x,old.y,u,v,Color(FROST,power),1)
		old=Vector2(u,v)
	_halo(x,-178,62,Color(COLD,.82*power))
	_line(x,-170,x,-6,Color(COLD,power),2)
	_halo(x,-5,40,Color(dye,.64*power))


func _purifier(x:int,side:int) -> void:
	var u:=x-side*14
	_body(x,-86,19,62,Color("225e51"))
	_body(u,-81,8,66,Color("516678"))
	_line(u,-79,x,-79,BRASS,3)
	for i in range(9):
		_box(x-6,-80+i*6,12,4,INK)
		_box(x-6,-79+i*6,10,1,dye)
	var wave:=fposmod(t*41,48.0)
	_box(mini(x,u),-78+wave,14,3,dye)
	_halo(x,-78+wave,22,Color(dye,.6))
	for i in range(11):
		var f:=fposmod(t*.71+i/11.0,1)
		var v:=x+side*(11+f*19)+4*sin(i*6.3+t)
		_box(v,-28-31*f,2,3,Color(.84,.43,1,1-f*.62))


func _radiator(x:int,side:int) -> void:
	for j in range(8):
		var y:=-95+10*j
		var warmth:=.5+.5*sin(t*2.33-j*.6)
		var u:=x+side*(17+roundi(3*warmth))
		var col:=COLD.lerp(HOT,warmth)
		_line(x,y+5,u,y-3,INK,9)
		_line(x,y+4,u,y-4,RAIL,6)
		_line(x+side*4,y+1,u,y-5,col,2.5)
		_box(u-1,y-5,3,3,FROST)
		_halo(u,y-3,11,Color(col,.47))


func _drift() -> void:
	# No canopy: limited foreground streaks pass in front of the shell.
	# Spare the dining strip so requests stay legible.
	for j in range(33):
		var x:=a+fposmod(j*149.9-t*(66 if id==1 else 20),b-a)
		var y:=-240+fposmod(j*43+t*(126 if id in [2,5] else 34),231)
		if -170<x and x<112 and -146<y and y< -51:continue
		if id in [2,5]:
			_line(x,y,x-3,y+12,Color(.73,.87,1,.59))
		else:
			_box(x,y,4 if id==1 else 2,2,Color(dye,.64))
