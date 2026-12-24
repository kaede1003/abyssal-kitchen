extends RefCounted
## Seven deployable climate shield pylons. Drawn in the 576-pixel hull's native
## units and anchored to its feet. No transform changes, including dinner mode.
const INK=Color("0b142a")
const STEEL=Color("91abc2")
const BRASS=Color("e79b52")
const FROST=Color("fff5cc")
const HOT=Color("fe644c")
const COLD=Color("6cffff")
const AMBER=Color("ffae48")
const TINT=[FROST,Color("ffbd53"),Color("93ffbe"),Color("ffd281"),
	Color("64f6fd"),Color("c6a3ff"),Color("cdff66"),Color("ff9444")]
const PYLON_H=[0.0,96.0,108.0,94.0,96.0,114.0,102.0,112.0]
const STOWED_W:=41.0
const LANTERN_UV_Y:=0.217
const STOWED_LENS_UV_Y:=0.483
const TEX_DEPLOYED:Texture2D=preload("res://game/art/v23/props/camp_pylon_deployed.png")
const TEX_STOWED:Texture2D=preload("res://game/art/v23/props/camp_pylon_stowed.png")
const TEX_SOFT_GLOW:Texture2D=preload("res://game/art/v23/vfx/soft_glow.png")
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
	dye=TINT[clampi(id,0,TINT.size()-1)]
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
		_shadow(x,21.0 if not active else 23.0)
		if not active or ext<.08:
			_stowed(x,1.0)
			continue
		if ext<.35:
			_stowed(x,1.0-smoothstep(.08,.35,ext))
		_pillar(x,side)
	if not active:
		_drift()


func _at(x:float,y:float) -> Vector2:
	return p+Vector2(x,y)*scale


func _line(x:float,y:float,u:float,v:float,col:Color,width:=1.0) -> void:
	c.draw_line(_at(x,y),_at(u,v),col,maxf(.42,width*scale),true)


func _dot(x:float,y:float,r:float,col:Color) -> void:
	c.draw_circle(_at(x,y),maxf(.45,r*scale),col)


func _halo(x:float,y:float,r:float,col:Color) -> void:
	var rect:=Rect2(_at(x-r,y-r),Vector2.ONE*2.0*r*scale)
	if TEX_SOFT_GLOW!=null:
		c.draw_texture_rect(TEX_SOFT_GLOW,rect,false,col)
	elif fx!=null:
		c.draw_texture_rect_region(fx,rect,Rect2(4,380,128,128),col)


func _shadow(x:float,half_w:float) -> void:
	c.draw_set_transform(_at(x,0.6),0.0,Vector2(1.0,0.22))
	c.draw_circle(Vector2.ZERO,half_w*scale,Color(0.03,0.04,0.09,0.34),true,-1,true)
	c.draw_circle(Vector2.ZERO,half_w*0.66*scale,Color(0.02,0.03,0.07,0.42),true,-1,true)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func _stowed(x:int,alpha:float) -> void:
	if alpha<=0.01:return
	var tex:=TEX_STOWED
	var h:=STOWED_W*(float(tex.get_height())/maxf(1.0,float(tex.get_width())))
	var rect:=Rect2(_at(x-STOWED_W*0.5,-h+0.8),Vector2(STOWED_W,h)*scale)
	c.draw_texture_rect(tex,rect,false,Color(1.0,1.0,1.0,alpha))
	var pulse:=0.58+0.34*sin(t*3.1+x*0.24)
	var lens_y:=-h*(1.0-STOWED_LENS_UV_Y)+0.8
	_halo(x,lens_y,12.0+2.5*pulse,Color(AMBER,0.38*pulse*alpha))
	_halo(x,lens_y,5.5,Color(FROST,0.32*pulse*alpha))


func _field_point(q:float) -> Vector2:
	var level:float=float(PYLON_H[clampi(id,0,PYLON_H.size()-1)])*0.955
	var cx:=float(a)+float(b-a)*(.048*q*(1-q)*(1-2*q)+q*q*(3-2*q))
	var crest:=246.0 if high>345 else 224.0
	if scale<.85:crest+=30.0
	var extent:=absf(2.0*(cx-a)/(b-a)-1.0)
	var cy:float=-level-(crest-level)*pow(maxf(0,1.0-pow(extent,3.35)),.29)
	return Vector2(cx,cy)


func _field() -> void:
	var strength:=smoothstep(.72,.98,ext)
	var gilded:=FROST.lerp(dye,0.48)
	var pts:=PackedVector2Array()
	var inner_pts:=PackedVector2Array()
	for j in range(65):
		var q:=j/64.0
		var v:=_field_point(q)
		pts.append(_at(v.x,v.y))
		inner_pts.append(_at(v.x,v.y+2.6))
	# Multi-layered translucent gossamer energy barrier (zero blocky square dots)
	c.draw_polyline(pts,Color(dye,0.08*strength),maxf(1.2,9.5*scale),true)
	c.draw_polyline(pts,Color(dye,0.19*strength),maxf(0.8,3.6*scale),true)
	for j in range(1,65):
		var q:=j/64.0
		var shimmer:=0.56+0.24*sin(t*2.9+q*11.0)
		if id==7:
			var heat:=0.5+0.5*sin(4.0*q*TAU+t*2.1)
			var tone:=COLD.lerp(HOT,heat)
			c.draw_line(pts[j-1],pts[j],Color(tone,0.18*strength),maxf(1.0,6.0*scale),true)
			c.draw_line(pts[j-1],pts[j],Color(FROST.lerp(tone,0.55),shimmer*strength),maxf(0.55,1.4*scale),true)
		else:
			c.draw_line(pts[j-1],pts[j],Color(gilded,shimmer*strength),maxf(0.5,1.15*scale),true)
	c.draw_polyline(inner_pts,Color(COLD if id==2 else FROST,0.24*strength),maxf(0.4,0.75*scale),true)
	if id==2:
		for j in range(2,64,4):
			var v:=_field_point(j/64.0)
			_line(v.x,v.y+0.5,v.x,v.y+5.0,Color(COLD,0.34*strength),0.85)
	# Subtle luminous emitter anchors where the dome springs from both pylon spires
	for end_q in [0.0,1.0]:
		var anchor:=_field_point(end_q)
		var pulse:=0.72+0.28*sin(t*3.8+end_q*PI)
		_halo(anchor.x,anchor.y,15.0,Color(dye,0.42*pulse*strength))
		_halo(anchor.x,anchor.y,6.0,Color(FROST,0.56*pulse*strength))
	# Smooth soft_glow traveling motes gliding from dome crest toward both gutters
	var mote_count:=14 if id==2 else 7
	for i in range(mote_count):
		var f:=fposmod(t*(.28 if id==2 else .16)+i*.283,1.0)
		var q:float=.5+(.49*f if i%2 else -.49*f)
		var v:=_field_point(q)
		var fade:=sin(f*PI)
		if id==2:
			_line(v.x,v.y-2.5,v.x,v.y+2.5,Color(COLD,0.68*fade*strength),1.15)
			_halo(v.x,v.y,5.5,Color(COLD,0.28*fade*strength))
		else:
			_halo(v.x,v.y,9.5,Color(dye,0.42*fade*strength))
			_halo(v.x,v.y,4.0,Color(FROST,0.75*fade*strength))
			_dot(v.x,v.y,1.05,Color(FROST,0.92*fade*strength))


func _pillar(x:int,side:int) -> void:
	var target_h:float=float(PYLON_H[clampi(id,0,PYLON_H.size()-1)])
	if target_h<=1.0:return
	var rise_u:=smoothstep(0.08,1.0,ext)
	var draw_h:=maxf(target_h*0.26,target_h*rise_u)
	var tex:=TEX_DEPLOYED
	var full_w:=target_h*(float(tex.get_width())/maxf(1.0,float(tex.get_height())))
	var draw_w:=full_w*lerpf(1.07,1.0,rise_u)
	var alpha:=smoothstep(0.08,0.24,ext)
	var rect:=Rect2(_at(x-draw_w*0.5,-draw_h+0.8),Vector2(draw_w,draw_h)*scale)
	# Subtle warm ambient tint so the riveted brass blends naturally with each biome
	var body_tint:=Color.WHITE.lerp(dye,0.08)*Color(1.0,1.0,1.0,alpha)
	c.draw_texture_rect(tex,rect,false,body_tint)
	# Biome-tinted glass plasma lantern halo + gentle breathing inner filament glow
	var lantern_y:=-draw_h*(1.0-LANTERN_UV_Y)+0.8
	var pulse:=0.72+0.28*sin(t*3.0+x*0.08)
	_halo(x,lantern_y,26.0*lerpf(0.55,1.0,rise_u),Color(dye,0.34*pulse*alpha))
	_halo(x,lantern_y,12.0*lerpf(0.55,1.0,rise_u),Color(FROST,0.42*pulse*alpha))
	if ext<.83:return
	match id:
		1:_fx_cyclone(x,side,draw_h)
		2:_fx_greenhouse(x,side,draw_h)
		3:_fx_deicer(x,side,draw_h)
		4:_fx_ballast(x,side,draw_h)
		5:_fx_conductor(x,side,draw_h)
		6:_fx_purifier(x,side,draw_h)
		7:_fx_radiator(x,side,draw_h)


func _fx_cyclone(x:int,side:int,h:float) -> void:
	for j in range(10):
		var f:=fposmod(t*0.72+j*0.10,1.0)
		var swirl:=sin(f*10.0+t*4.0+j)*9.0
		var px:=x+side*(6.0+(1.0-f)*16.0)+swirl
		var py:=-10.0-h*0.86*f
		var a0:=sin(f*PI)*0.75
		_line(px,py,px-side*3.2,py+2.4,Color(FROST.lerp(dye,0.5),a0),0.95)
		if j%3==0:_halo(px,py,4.5,Color(dye,0.28*a0))


func _fx_greenhouse(x:int,side:int,h:float) -> void:
	var lantern_y:=-h*(1.0-LANTERN_UV_Y)
	for j in range(6):
		var f:=fposmod(t*0.42+j*0.167,1.0)
		var px:=x+side*(10.0+sin(t*2.4+j)*4.0)
		var py:=lantern_y+f*(h*0.62)
		var a0:=sin(f*PI)*0.78
		_line(px,py-2.4,px,py+1.8,Color(COLD,a0),0.95)
		_dot(px,py+1.8,0.85,Color(FROST,a0))


func _fx_deicer(x:int,side:int,h:float) -> void:
	for i in range(6):
		var f:=fposmod(t*0.55+i*0.167,1.0)
		var u:=x-side*(12.0+6.0*i)
		var warm:=0.45+0.55*sin(t*3.6-i*0.8)
		_halo(u,-4.0,11.0,Color(HOT,warm*0.26))
		_halo(u,-5.0-f*16.0,4.5,Color(dye,warm*sin(f*PI)*0.42))
	_halo(x,-h*0.46,16.0,Color(HOT,0.18+0.08*sin(t*4.0)))


func _fx_ballast(x:int,side:int,h:float) -> void:
	for i in range(7):
		var f:=fposmod(t*0.36+i*0.143,1.0)
		var y:=-10.0-f*h*0.82
		var u:=x+side*(15.0+4.5*sin(f*TAU+i))
		var r:=1.1+float(i%3)*0.65
		var a0:=sin(f*PI)*0.78
		c.draw_arc(_at(u,y),maxf(0.7,r*scale),0.0,TAU,12,Color(COLD,a0),maxf(0.45,0.72*scale),true)
		_dot(u-r*0.35,y-r*0.35,0.38,Color(FROST,a0))


func _fx_conductor(x:int,side:int,h:float) -> void:
	var tip_y:=-h*0.97
	var pulse:=0.6+0.4*sin(t*6.0+side)
	_halo(x,tip_y,14.0,Color(COLD,0.32*pulse))
	var phase:=fposmod(t+(0.0 if side<0 else 2.9),7.4)
	if absf(phase-1.5)>.32:return
	var power:=1.0-absf(phase-1.5)/.32
	var old:=Vector2(x,tip_y)
	for j in range(1,11):
		var u:=x+side*(7.0*j+roundf(14.0*sin(j*18.0+floorf(t*13.0))))
		var v:=tip_y-j*21.0
		_line(old.x,old.y,u,v,Color(dye,0.34*power),5.5)
		_line(old.x,old.y,u,v,Color(COLD,0.92*power),2.2)
		_line(old.x,old.y,u,v,Color(FROST,power),0.85)
		old=Vector2(u,v)
	_halo(x,tip_y,44.0,Color(COLD,0.62*power))
	_halo(x,-4.0,28.0,Color(dye,0.38*power))


func _fx_purifier(x:int,side:int,h:float) -> void:
	for i in range(9):
		var f:=fposmod(t*0.52+i/9.0,1.0)
		var v:=x+side*(9.0+f*18.0)+4.0*sin(i*6.3+t*1.8)
		var y:=-18.0-f*h*0.74
		var a0:=sin(f*PI)*0.82
		_halo(v,y,5.2,Color(dye,0.36*a0))
		_dot(v,y,0.95,Color(Color("e6b0ff").lerp(FROST,0.4),a0))


func _fx_radiator(x:int,side:int,h:float) -> void:
	for j in range(7):
		var f:=fposmod(t*0.48+j/7.0,1.0)
		var warmth:=0.5+0.5*sin(t*2.4-j*0.7)
		var col:=COLD.lerp(HOT,warmth)
		var px:=x+side*(10.0+6.0*sin(f*PI+j))
		var py:=-12.0-f*h*0.78
		var a0:=sin(f*PI)*0.75
		_halo(px,py,6.5,Color(col,0.34*a0))
		_dot(px,py,0.9,Color(FROST,0.85*a0))


func _drift() -> void:
	# No shield active: subtle weather streaks pass across the apron while
	# sparing the central diner counter strip so guest requests stay crisp.
	for j in range(28):
		var x:=a+fposmod(j*149.9-t*(66.0 if id==1 else 20.0),b-a)
		var y:=-240.0+fposmod(j*43.0+t*(126.0 if id in [2,5] else 34.0),231.0)
		if -170.0<x and x<112.0 and -146.0<y and y<-51.0:continue
		if id in [2,5]:
			_line(x,y,x-2.8,y+11.0,Color(.73,.87,1,.48),0.85)
		elif id==1:
			_line(x,y,x-4.5,y+0.8,Color(dye,.50),0.9)
		else:
			_dot(x,y,1.0,Color(dye,.56))

