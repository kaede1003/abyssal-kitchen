extends RefCounted
## World coordinates, same scale as the pilot. Only moving resonators
## and the hammerhead itself light up as the pressure climbs.
const SkyFrames=preload("res://game/world/sky_frames.gd")
const Glow=preload("res://game/field/life_art.gd")
const Sigil=preload("res://game/world/deep_hunt_art.gd")
const INK:=Color("190f29")
const PATINA:=Color("3b2641")
const BRASS:=Color("ac4a33")
const COPPER:=Color("fc9444")
const GOLD:=Color("ffcf72")
const LIGHT:=Color("fff8df")
const HOT:=Color("ff5547")
const MINT:=Color("76ffdb")
const ECHO_WINDOW := .30


static func dial(c:CanvasItem,p:Vector2,t:float)->void:
	p=p.round()+Vector2(0,roundf(sin(t*3.)*1.4))
	Glow.glow(c,p,26,COPPER,.48)
	c.draw_arc(p,10.,PI*.79,PI*2.21,20,GOLD,1.)
	for side in [-1,1]:
		c.draw_line(p+Vector2(side*9,4),p+Vector2(side*11,0),INK,3.)
		c.draw_line(p+Vector2(side*9,4),p+Vector2(side*11,0),GOLD,1.)
	c.draw_circle(p+Vector2(0,-7),2.6,GOLD,false,1.)
	c.draw_circle(p+Vector2(0,5),2.,GOLD)
	c.draw_circle(p,7.,INK)
	c.draw_circle(p,5.,BRASS)
	c.draw_arc(p,5.,PI,TAU,10,GOLD,1.5)
	c.draw_line(p+Vector2(-7,4),p+Vector2(7,4),INK,4.)
	c.draw_line(p+Vector2(-7,4),p+Vector2(7,4),GOLD,1.4)
	Sigil._diamond(c,p,MINT,4.)
	Sigil._spark(c,p+Vector2(6,-8),2.2+sin(4*t),GOLD)


## The two forged halves swing apart when the lock opens.
## Reversing the escapement after the heart ruptures pulls them back in.
static func _escapement(c:CanvasItem,p:Vector2,k:float,tint:Color,falling:bool)->void:
	if k>=1 or not Game.settings.get("motion",true):return
	var a:=smoothstep(0,.17,k)*(1-smoothstep(.58,1.,k))
	if a<.01:return
	var v:=smoothstep(0,.83,k)
	var gap:=1.-v if falling else v
	for side:float in [-1.,1.]:
		var base:=p+Vector2(0,side*(5+gap*11))
		for j in 10:
			var axis:Vector2=Vector2.from_angle(PI*j/10+.16+side*k*.36)*side
			var at:=base+axis*23
			c.draw_line(at,at+axis*6.,Color(PATINA,a),4.)
			c.draw_line(at,at+axis*6.,Color(tint,a),1.5)
			c.draw_line(at,at+axis.orthogonal()*4.,Color(GOLD,a),.95)
		if not falling:continue
		var hinge:=p+Vector2(side*28*v,side*(4+16*v)-v*19+v*v*31)
		c.draw_set_transform(hinge,side*(v*2.3+.22),Vector2(1,side))
		var lip:=PackedVector2Array([Vector2(-15,0),Vector2(-6,-6),Vector2(7,-7),Vector2(17,-1),Vector2(7,1)])
		c.draw_colored_polygon(lip,Color(BRASS,a))
		c.draw_polyline(lip,Color(GOLD,a),1)
		for j in 4:
			c.draw_line(Vector2(-5+3*j,-6),Vector2(-4+3*j,-3),Color(INK,a),1.5)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func danger(_f,c:CanvasItem,m:Dictionary,cam:Vector2,t:float)->void:
	if m.elapsed<.53:_escapement(c,m.p-cam,m.elapsed/.53,COPPER,false)
	var k:=clampf(1.-m.timer/m.duration,0.,1.)
	if m.phase in ["wind","blast","echo"]:
		var flame:=Color("ff6385") if m.phase=="echo" else HOT
		var valve:Vector2=m.p-cam+Vector2(0.,-8.)
		Glow.glow(c,valve,22.+7.*k,flame,.15+.43*k)
		for side in [-1.,1.]:
			var jet:=valve+Vector2(side*7.,-5.-k*4.+sin(t*11.)*1.5)
			Sigil._spark(c,jet,2.+2.*k,GOLD)
	elif m.phase=="heart":
		var seam:Vector2=m.home-cam+Vector2.UP*19
		for side in [-1,1]:
			var q:=seam+Vector2(side*23,0)
			c.draw_line(q,q+Vector2(6*side,0),Color(LIGHT,.65),1.)
			Sigil._diamond(c,q+Vector2(0,-6),MINT,3.5)
			Sigil._diamond(c,q+Vector2(0,6),COPPER,3.5)


static func can_parry(m: Dictionary) -> bool:
	return m.phase == "echo" and m.fins == [0, 0] and m.timer > 0. and m.timer <= ECHO_WINDOW


## The meter supplies its own scale and origin. Keep its icon stable.
static func _shell(c:CanvasItem,m:Dictionary,_time:float,_k:float)->void:
	SkyFrames.forge_portrait(c,m)


static func paint(f,c:CanvasItem,m:Dictionary,t:float)->void:
	var cam:Vector2=f.dive.view.cam
	var p:Vector2=m.p-cam
	var k:=clampf(1.-m.timer/m.duration,0.,1.)
	var face:float=m.side if m.phase=="cross" else -m.side
	var open:bool=m.phase=="heart"
	var tone:=MINT if open else (GOLD if can_parry(m) else HOT)
	Glow.glow(c,p,32,tone,.31+.15*sin(t*6.))
	var motion:bool=Game.settings.get("motion",true)
	if motion and m.phase=="cross":
		for i in 7:
			var a:=p+Vector2(-12*face,(i-3)*2.4)
			c.draw_line(a,a+Vector2(-face*(17+11*sin(3.2*i+t*3)),0),Color(COPPER,.54),1.)
	# Draw the chains on the far side of the shell and the locks on top.
	# Their positions remain identical to auto-aim and manual weapon tests.
	for i in 2:
		if m.fins[i]==0:continue
		var q:Vector2=f.dens.socket(m,i)-cam
		var a:=p+Vector2(6*face,4 if i==0 else -4)
		c.draw_line(a,q,INK,3.)
		for j in 5:
			c.draw_circle(a.lerp(q,j*.2),1.14,GOLD)
	var tint:=Color.WHITE.lerp(Color("ffa781"),clampf(m.hit/.15,0.,1.))
	SkyFrames.paint_forge(c,m,p,face,tint)
	if m.hit>.055:Sigil._spark(c,p,8.,MINT)
	for i in 2:
		if m.fins[i]==0:continue
		var q:Vector2=f.dens.socket(m,i)-cam
		var exposed:bool=m.phase=="stagger" and m.lock==i
		var color:=MINT if exposed else COPPER
		Glow.glow(c,q,19,color,.83 if exposed else .26)
		if exposed:Sigil._ring(c,q,9.8,t,1.-k,MINT)
		c.draw_circle(q,6.,INK)
		c.draw_arc(q,5.,0.,TAU,8,color,1.)
		Sigil._diamond(c,q,color,4.8)
		if exposed and m.hit>.045:Sigil._spark(c,q,7.,MINT)
	if open:Sigil._ring(c,p,16.,t,1.-k,MINT)
	elif can_parry(m):
		Glow.glow(c,p,33.,GOLD,.52)
		# The jaws reach the core on the last frame of the parry window.
		var left:=clampf(m.timer/ECHO_WINDOW,0.,1.)
		for side:float in [-1.,1.]:
			var a:=p+Vector2(side*(15.+6.*left),0.)
			var v:=Vector2(4.*side,4.)
			var jaws:=PackedVector2Array([a+v,a,a+Vector2(v.x,-v.y)])
			c.draw_polyline(jaws,INK,4.)
			c.draw_polyline(jaws,GOLD,2.2)
		var end := -PI*.5 + TAU*maxf(.01,clampf(m.timer/ECHO_WINDOW,0.,1.))
		c.draw_arc(p,19.,-PI*.5,end,36,INK,3.6)
		c.draw_arc(p,19.,-PI*.5,end,36,LIGHT,1.5)
	if not motion:return
	for i in 8:
		var age:=fposmod(i*.73+t*1.4,1.)
		var a:=p+Vector2(-face*(10.+age*21.),sin(i*4.)*9.-age*11.)
		c.draw_rect(Rect2(a.round(),Vector2.ONE*(2.-age)),Color(tone,1.-age))


static func shatter(c:CanvasItem,p:Vector2,age:float,tint:Color)->void:
	var k:=clampf(age/.91,0.,1.)
	Glow.glow(c,p,56.+k*32.,tint,.68*(1.-k))
	if not Game.settings.get("motion",true):return
	_escapement(c,p,k,tint,true)
	if k<.57:
		var seed:=p+Vector2(0,20*k*k)
		Sigil._diamond(c,seed,tint,8.-k*8)
		Sigil._spark(c,seed,6.-k*8,LIGHT)
	for i in 16:
		var axis:=Vector2.from_angle(TAU*i/16.+sin(i*13)*.3)
		var at:=p+axis*(8.+(k*2.-k*k)*(43.+23.*sin(i*71.)))+Vector2.DOWN*k*k*39.
		var v:=Vector2.from_angle(i+tanh(k)*10.)*(4.-3.*k)
		c.draw_line(at-v,at+v,Color(INK,1.-k),3.)
		c.draw_line(at-v,at+v,Color(COPPER if i%2 else tint,1.-k),1.5)
		if i%4==0 and k<.65:Sigil._spark(c,at,2.7-k,tint)
	if k<.44:Sigil._spark(c,p,18.*(.44-k),LIGHT)
