extends RefCounted
## Den effects and weak spots use the same coordinates as the combat simulation.
const Art=preload("res://game/field/life_art.gd")
const Frames=preload("res://game/world/den_frames.gd")
const Fight=preload("res://game/world/deep_hunt_combat.gd")
const COL:=[Color("ff9550"),Color("76efff"),Color("df90ff")]
const GOLD:=Color("ffd789")
const MINT:=Color("84ffce")
const WHITE:=Color("fff8dc")
const DARK:=Color("150e29")


static func _spark(c:CanvasItem,p:Vector2,r:float,tint:Color)->void:
	c.draw_rect(Rect2((p-Vector2(r,.65)).round(),Vector2(2*r,1.3)),tint)
	c.draw_rect(Rect2((p-Vector2(.65,r)).round(),Vector2(1.3,2*r)),tint)
	c.draw_rect(Rect2(p-Vector2.ONE,Vector2(1.75,1.75)),WHITE)


static func _diamond(c:CanvasItem,p:Vector2,tint:Color,r:float)->void:
	for i in 2:
		var v:=(r-i*1.45)*Vector2(.82,1.)
		c.draw_colored_polygon(PackedVector2Array([p-Vector2(v.x,0),p-Vector2(0,v.y),p+Vector2(v.x,0),p+Vector2(0,v.y)]),DARK if not i else tint)
	c.draw_colored_polygon(PackedVector2Array([p-Vector2((r-2)*.82,0),p-Vector2(0,r-2),p+Vector2(0,r*.44)]),WHITE)
	c.draw_line(p+Vector2(0,r*.58),p+Vector2(r*.47,0),tint.darkened(.44),.9)


static func seal(c:CanvasItem,p:Vector2,t:float,i:int)->void:
	var tint:Color=COL[i]
	p.y+=sin(t*2.5)
	Art.glow(c,p,18,tint,.56)
	c.draw_circle(p,9,DARK)
	c.draw_arc(p,8.,0,TAU,12,GOLD,1.2)
	for side in [-1,1]:
		var cut:=Vector2(2.6*side,-3.7)
		c.draw_line(p+cut,p+Vector2(4*side,1.7),tint,1.6)
		c.draw_line(p+cut,p+Vector2(.3*side,-1),tint,1.6)
		c.draw_line(p+Vector2(3*side,2),p+Vector2(0,4),tint,1.4)
		c.draw_line(p+Vector2(9*side,1),p+Vector2(12*side,-2),GOLD,1.2)
	_diamond(c,p,tint,3.7)


static func _ring(c:CanvasItem,p:Vector2,r:float,t:float,k:float,base:Color)->void:
	c.draw_arc(p,r,0,TAU,96,Color(base,.18),4.3)
	c.draw_arc(p,r,0,TAU,96,Color(base,.56),1.)
	c.draw_arc(p,r,-PI*.5,TAU*maxf(.001,k)-PI*.5,96,base,1.55)
	for j in 24:
		var ray:=Vector2.from_angle(j*TAU/24.+t*.32)
		c.draw_line(p+ray*(r-1.8),p+ray*(r+1.8),WHITE if j%6==0 else base,.91)


static func _ram(c:CanvasItem,m:Dictionary,p:Vector2,t:float,k:float)->void:
	if m.phase=="recoil":
		var crown:=p+Vector2(m.facing*11.,-7.)
		Art.glow(c,crown,12.+k*10.,GOLD,.34+k*.48)
		for i in 4:
			var tip:=crown+Vector2(m.facing*(3.+i),5.-fposmod(13.*t+i*4.,11.))
			_spark(c,tip,1.7*k,GOLD)
	elif m.phase=="rush":
		for i in 8:
			var q:=p+Vector2((-5-i%3)*m.facing,(i-3.5)*2.5)
			c.draw_line(q,q+Vector2(-m.facing*(23+8*sin(t*30+i)),0),Color(COL[0],.69),1.15)
		for i in 9:
			var age:=fposmod(i*.39+t*4,1.)
			c.draw_rect(Rect2(p+Vector2(-29*m.facing*age,8-age*8),Vector2.ONE*(2.2-age)),Color(GOLD,1.-age))
	elif m.phase=="dazed":
		for j in 3:
			var angle:=j*TAU/3.+t*5
			_spark(c,p+Vector2(cos(angle)*13,-24+sin(angle)*3),2.2,MINT)


static func _bell(c:CanvasItem,m:Dictionary,p:Vector2,_t:float,k:float)->void:
	var inside:bool=m.phase=="flow"
	if inside or m.phase=="ebb":
		# Soft radial shimmer on the bell's own body; no geometric circle arrays or landing rings.
		var tint:=MINT if inside and m.weak else COL[1]
		Art.glow(c,p,24.+10.*k,tint,.26+.40*k)


static func _moth(d,c:CanvasItem,m:Dictionary,p:Vector2,cam:Vector2)->void:
	# Vulnerable plate positions are gameplay coordinates, not wing tips.
	for i in 2:
		if m.plates_den[i]<=0:continue
		var q:=Fight.crystal(m,i)-cam
		var shade:=MINT if Fight.can_hurt(d,m,i) else GOLD
		c.draw_line(q,p,Color(COL[2],.65),1.2)
		Art.glow(c,q,15,shade,.58)
		_diamond(c,q,shade,7)
		if i==1 and shade==GOLD:
			c.draw_polyline(PackedVector2Array([q+Vector2(-3,-9),q+Vector2(0,-12),q+Vector2(3,-9)]),WHITE,1.15)


static func paint(d,m:Dictionary,c:CanvasItem,p:Vector2,t:float)->void:
	var i:int=m.hunt_type
	var k:=Frames.progress(m)
	var weak:bool=m.weak and (i==0 or Fight.can_hurt(d,m,-1))
	var tone:Color=MINT if weak else COL[i]
	Art.glow(c,p,36,tone,.36+.11*sin(t*6))
	match i:
		0:_ram(c,m,p,t,k)
		1:_bell(c,m,p,t,k)
		2:
			if m.phase=="cast":Art.glow(c,p,20.+k*14.,COL[2],.36+k*.46)
	for j in 5:
		var age:=fposmod(t*.63+.234*j,1.)
		var q:=p+Vector2(sin(4.7*j+t)*25.,9.-age*34.)
		c.draw_rect(Rect2(q,Vector2(1.4,1.4)),Color(tone,1.-age))
	# Physical anticipation coil/tremble during windup phases (`recoil`, `cast`, `ebb`)
	var draw_p:=p
	var windup_phase:bool=m.phase in ["recoil","cast","ebb"]
	var wind_tilt:=0.0
	var wind_scl:=Vector2(1.16,1.16)
	if windup_phase:
		var facing_f:=float(m.get("facing",1))
		draw_p+=Vector2(-facing_f*4.5*k+sin(t*42.)*1.4*k,-3.0*k)
		wind_tilt=-facing_f*0.18*k
		wind_scl=Vector2(1.16*(1.0-0.07*k),1.16*(1.0+0.10*k))
	c.draw_set_transform(draw_p,wind_tilt,wind_scl)
	Frames.draw(c,m,Vector2.ZERO,Color("ff9f87") if m.hurt>0 else Color.WHITE)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	if i==2 and not m.weak:_moth(d,c,m,p,m.p-p)


static func scatter(c:CanvasItem,event:Dictionary,cam:Vector2)->void:
	var m:Dictionary=event.m
	var i:int=m.hunt_type
	var p:Vector2=m.p-cam
	var age:=clampf(event.age/.72,0.,1.)
	var tone:Color=COL[i]
	Art.glow(c,p,42+age*15,tone,(1.-age)*.6)
	var foot:float=[10.,16.,19.][i]
	var sink:=clampf(m.floor_y-m.p.y+10.-foot,0,54)
	var moving:bool=Game.settings.get("motion",true)
	var drop:=smoothstep(.05,.67,age) if moving else 0.
	var pos:=p+Vector2(0,sink*drop)
	var fade:=1.-smoothstep(.42,.94,age)
	var ink:=Color(Color.WHITE.lerp(Color("745d80"),drop),fade)
	c.draw_set_transform(pos,0.0,Vector2(1.16,1.16))
	Frames.draw(c,m,Vector2.ZERO,ink,age/.69 if moving else -1.)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	if not moving:return
	for j in 19:
		var unit:=Vector2.from_angle(j*2.4)
		var v:=smoothstep(.02*j,.84,age)
		var at:=pos+unit*v*(13+j%7*4)
		at.y+=v*(v*37-34) if i==0 else -v*25
		if v>0 and v<1:
			c.draw_rect(Rect2(at,Vector2.ONE*(2.4-v*1.6)),Color(tone,1-v))
			if j%4==0:_spark(c,at,1.73,tone)
