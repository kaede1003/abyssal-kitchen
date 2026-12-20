extends RefCounted
## Native atlas contact rectangles use the same joint pivots and cave-lighting
## pass as the small field animals. All extra effects are in world pixels.
const Art=preload("res://game/field/life_art.gd")
const Shapes=preload("res://game/field/life_shapes.gd")
const Fight=preload("res://game/world/deep_hunt_combat.gd")
const COL:=[Color("ff9550"),Color("76efff"),Color("df90ff")]
const GOLD:=Color("ffd789")
const MINT:=Color("84ffce")
const WHITE:=Color("fff8dc")
const RED:=Color("ff5a5a")
const DARK:=Color("150e29")
const SOURCE:=[79,68,152]
const SIZE:=[Vector2(37,29),Vector2(33,33),Vector2(38,27)]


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


static func _lane(c:CanvasItem,p:Vector2,to:Vector2,t:float,k:float,tone:Color)->void:
	var axis:=p.direction_to(to)
	var span:=p.distance_to(to)
	c.draw_line(p,to,Color(tone,.10+.13*k),5.8)
	c.draw_dashed_line(p,to,Color(tone,.91),1.1,3.4)
	for j in ceili(span/16.):
		var s:=j*16+fposmod(t*40.,16.)
		if s>span-3.:break
		var at:=p+axis*s
		c.draw_line(at,at-axis*3.2+axis.orthogonal()*1.9,Color(WHITE,.86),.85)
		c.draw_line(at,at-axis*3.2-axis.orthogonal()*1.9,Color(WHITE,.86),.85)


static func _ring(c:CanvasItem,p:Vector2,r:float,t:float,k:float,base:Color)->void:
	c.draw_arc(p,r,0,TAU,96,Color(base,.18),4.3)
	c.draw_arc(p,r,0,TAU,96,Color(base,.56),1.)
	c.draw_arc(p,r,-PI*.5,TAU*maxf(.001,k)-PI*.5,96,base,1.55)
	for j in 24:
		var ray:=Vector2.from_angle(j*TAU/24.+t*.32)
		c.draw_line(p+ray*(r-1.8),p+ray*(r+1.8),WHITE if j%6==0 else base,.91)


static func _ram(c:CanvasItem,m:Dictionary,p:Vector2,cam:Vector2,t:float,k:float)->void:
	if m.phase=="wind":
		_lane(c,p,m.target-cam,t,k,RED)
		c.draw_line(m.target-cam-Vector2(0,11),m.target-cam+Vector2(0,9),RED,2.2)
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
			_spark(c,p+Vector2(cos(angle)*11,-20+sin(angle)*3),2.2,MINT)
		_ring(c,p,21,t,k,MINT)


static func _bell(c:CanvasItem,m:Dictionary,p:Vector2,t:float,k:float)->void:
	var inside:bool=m.phase=="flow"
	if inside or m.phase=="ebb":
		var r:=Fight.OUTER if inside else Fight.INNER
		var base:=MINT if inside and m.weak else RED
		_ring(c,p,r,t,k,base)
		for j in 16:
			var axis:=Vector2.from_angle(TAU*j/16.)
			var end:=r+(17.*(1.-k) if inside else -17.*(1.-k))
			var a:=p+axis*end
			c.draw_line(a,a+axis*(4 if inside else -4),Color(WHITE,.84),1.)
			var bubble:=p+axis*(r+fposmod(t*29+j*7,20.)*(1 if inside else -1))
			c.draw_circle(bubble,1.7,Color(COL[1],.78),false,.8)
		if inside:
			c.draw_arc(p,r+14,0,TAU,88,Color(RED,.18),17.)
		else:
			c.draw_circle(p,r,Color(RED,.07))
	for i in 9:
		var a:=p+Vector2((i-4)*2.8,1)
		for j in 6:
			var b:=a+Vector2(sin(i*2+j*.6+t*5)*1.4,2.9)
			c.draw_line(a,b,Color(COL[1],1.-j*.13),1.5-j*.1)
			a=b


static func _moth(d,c:CanvasItem,m:Dictionary,p:Vector2,cam:Vector2,t:float,k:float)->void:
	if m.phase=="cast":
		for to in Fight.beams(d.fauna,m):
			_lane(c,p,to-cam,t,k,RED)
			if m.variant==2:_ring(c,to-cam,31,t,k,RED)
	if m.weak:
		var open:=Fight.can_hurt(d,m,-1)
		_ring(c,p,20 if open else 23,t,k,MINT if open else GOLD)
		return
	for i in 2:
		if m.plates_den[i]<=0:continue
		var q:=Fight.crystal(m,i)-cam
		var shade:=MINT if Fight.can_hurt(d,m,i) else GOLD
		c.draw_line(q,p,Color(COL[2],.65),1.2)
		Art.glow(c,q,15,shade,.58)
		_diamond(c,q,shade,7)
		if i==1 and shade==GOLD:
			c.draw_polyline(PackedVector2Array([q+Vector2(-3,-9),q+Vector2(0,-12),q+Vector2(3,-9)]),WHITE,1.15)


## The first half-second of the existing notice is physical stage dressing.
## Do not replay it when a broken line of sight resets the notice timer.
static func _omen(c:CanvasItem,p:Vector2,i:int,u:float,falling:bool)->void:
	if not Game.settings.get("motion",true) or u>=1.0:return
	var a:=smoothstep(0,.17,u)*(1-smoothstep(.54,.99,u))
	if a<.01:return
	var tone:=Color(COL[i],a)
	var travel:=u if falling else 1-u
	for side in [-1.0,1.0]:
		match i:
			0:
				# Iron ram. A pair of ridged horns rises out of the gravel.
				var prev:=p+Vector2(7*side,7)
				for j in 12:
					var v:=j/12.0
					var tip:=p+Vector2(side*(7+sin(v*2.67)*(19+travel*13)),7-32*v)
					tip.y+=14*travel*travel if falling else 19*travel
					c.draw_line(prev,tip,Color(DARK,a),6-5*v)
					c.draw_line(prev,tip,tone,3-2*v)
					if j%2==0:c.draw_line(tip,tip+Vector2(3*side,-1),Color(WHITE,a),.95)
					prev=tip
			1:
				# The bell throws an expanding pair of voiced sound waves.
				for j in 3:
					var r:=17+17*travel+j*6
					var angle:=PI if side<0 else 0.0
					c.draw_arc(p,r,angle-.84,angle+.84,14,Color(tone,a*.25),3.0)
					c.draw_arc(p,r,angle-.84,angle+.84,14,tone,1)
					var pos:=p+Vector2(side*r*cos(u*3+j),r*sin(u*3+j))
					c.draw_circle(pos,1.8,Color(WHITE,a))
			2:
				# A fan of iridescent wing scales unfurls, then moults.
				for j in 5:
					var v:=Vector2.from_angle(-.91+.33*j+.58*travel)*Vector2(side,1)
					var base:=p+v*(11+travel*32)
					var tip:=base+v*(22-j*2)
					var ridge:=base.lerp(tip,.61)
					var edge:=v.orthogonal()*2.8
					c.draw_colored_polygon(PackedVector2Array([base,ridge+edge,tip,ridge-edge]),Color(tone,a*.56))
					c.draw_line(ridge+edge,tip,Color(WHITE,a),1.0)
					c.draw_line(base,tip,tone,1.25)


static func paint(d,m:Dictionary,c:CanvasItem,p:Vector2,t:float)->void:
	var i:int=m.hunt_type
	var src:Rect2=Shapes.AREAS[SOURCE[i]-1]
	if m.elapsed<.54:_omen(c,p,i,m.elapsed/.54,false)
	var size:Vector2=SIZE[i]
	var angle:=0.
	var bob:=.75*sin(t*5)
	var k:=clampf(1.-m.timer/maxf(.01,m.duration),0.,1.)
	var weak:bool=m.weak and (i==0 or Fight.can_hurt(d,m,-1))
	var tone:Color=MINT if weak else COL[i]
	var face:float=-m.facing if not i else 1
	Art.glow(c,p,36,tone,.38+.11*sin(t*6))
	var cam:Vector2=m.p-p
	match i:
		0:
			_ram(c,m,p,cam,t,k)
			if m.phase=="wind":
				angle=-face*.19*k
				bob=1.6*k
			elif m.phase=="rush":
				bob=sin(t*38.)*1.5
				angle=.05*sin(t*32.)
			elif m.phase=="dazed":angle=face*.28
		1:
			_bell(c,m,p,t,k)
			size.x*=1.+.07*sin(t*6)
			size.y*=1.-.06*sin(t*6)
			bob=sin(t*4)*2.4
		2:
			angle=.07*sin(t*9)
	var base:=p+Vector2(0,bob+(10 if i==0 else size.y*.5))
	var motion:={"no":SOURCE[i],"face":face,"src":src,"size":size,"step":t,"angle":angle,"clip":1.,"kind":2 if i==2 else 1}
	Art._pose(c,motion,base,Color("ff9f87") if m.hurt>0 else Color.WHITE)
	if i==0:
		var horn:=p+Vector2(m.facing*10,-10+bob)
		Art.glow(c,horn,13,tone,.63)
		if m.phase=="wind":_spark(c,horn,2.+1.5*k,RED)
	elif i==2:
		_moth(d,c,m,p,cam,t,k)
	for j in 7:
		var age:=fposmod(t*.63+.234*j,1.)
		var drift:=Vector2(sin(4.7*j+t)*21.,9.-age*30.)
		var q:=p+drift
		c.draw_rect(Rect2(q,Vector2(1.4,1.4)),Color(tone,1.-age))


static func scatter(c:CanvasItem,event:Dictionary,cam:Vector2)->void:
	var m:Dictionary=event.m
	var i:int=m.hunt_type
	var source:Rect2=Shapes.AREAS[SOURCE[i]-1]
	var p:Vector2=m.p-cam
	var age:=clampf(event.age/.72,0.,1.)
	var tone:Color=COL[i]
	_omen(c,p,i,age,true)
	Art.glow(c,p,42+age*15,tone,(1.-age)*.6)
	var size:Vector2=SIZE[i]
	var face:float=-m.facing if i==0 else 1.0
	var sink:=clampf(m.floor_y-m.p.y+10.-size.y*.5,0,54)
	var drop:=smoothstep(.05,.67,age)
	var moving:bool=Game.settings.get("motion",true)
	var pos:=p+Vector2(0,sink*drop)
	if i==0:pos.y-=4
	var angle:=float([-.96*face,.41,.83*sin(age*10)][i])*drop if moving else 0.0
	var fade:=1.0-smoothstep(.3,.87,age)
	var ink:=Color(Color.WHITE.lerp(Color("745d80"),drop),fade)
	c.draw_set_transform(pos,angle,Vector2(face,1.0-.3*drop))
	if i==2 and moving:
		# Two forewings drift sideways while the thorax falls.
		for j in 3:
			var w:=source.size.x/3.0
			var x:float=(j-1)*drop*13+(j-1.5)*size.x/3.0
			var region:=Rect2(source.position+Vector2(j*w,0),Vector2(w,source.size.y))
			c.draw_texture_rect_region(Art.ATLAS,Rect2(x,-size.y*.5,size.x/3.,size.y),region,ink)
	else:
		c.draw_texture_rect_region(Art.ATLAS,Rect2(-size*.5,size),source,ink)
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
