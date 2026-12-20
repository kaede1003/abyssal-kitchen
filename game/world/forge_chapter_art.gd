extends RefCounted
## World coordinates, same scale as the pilot. The moving resonators and the
## two outlines of the travelling shock wave use the combat geometry itself.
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


## The two forged halves swing apart behind the live rail telegraph.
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


static func danger(f,c:CanvasItem,m:Dictionary,cam:Vector2,t:float)->void:
	if m.elapsed<.53:_escapement(c,m.p-cam,m.elapsed/.53,COPPER,false)
	var k:=clampf(1.-m.timer/m.duration,0.,1.)
	var at:Vector2=m.target-cam
	var tone:=HOT.lerp(GOLD,.26+.19*sin(t*20.))
	if m.phase=="wind":
		var band:float=f.dens.BAND
		for side in [-1,1]:
			var dir:Vector2=Vector2.RIGHT*side
			var end:Vector2=f._trace(m.target,dir,f.dens.HAMMER)-cam
			var axis:=Vector2(0,band)
			c.draw_line(at,end,Color(HOT,.08+.13*k),band*2.)
			for sign_y in [-1,1]:
				var offset:Vector2=axis*sign_y
				c.draw_line(at+offset,end+offset,Color(HOT,.8),1.)
				c.draw_line(at+offset,at.lerp(end,k)+offset,GOLD,1.)
			if at.distance_to(end)>3.:Sigil._lane(c,at,end,t,k,tone)
		Sigil._diamond(c,at,tone,4.+2.*k)
	elif m.phase in ["blast","echo"]:
		var r:float=f.dens.WIDE
		if m.phase=="echo":tone=Color("ff6385")
		c.draw_circle(at,r,Color(tone,.04+.08*k))
		Sigil._ring(c,at,r,t,k,tone)
		c.draw_arc(at,r*maxf(k,.03),0.,TAU,64,Color(tone,.55),1.6)
		for j in 8:
			var ray:=Vector2.from_angle(TAU*j/8.+t*.52)
			var a:=at+ray*(r-6.+k*5.)
			c.draw_polyline(PackedVector2Array([a-ray*4+ray.orthogonal()*2,a,a-ray*4-ray.orthogonal()*2]),LIGHT,1.)
		Sigil._spark(c,at,5.,tone)
	elif m.phase=="heart":
		var seam:Vector2=m.home-cam+Vector2.UP*19
		for side in [-1,1]:
			var q:=seam+Vector2(side*23,0)
			c.draw_line(q,q+Vector2(6*side,0),Color(LIGHT,.65),1.)
			Sigil._diamond(c,q+Vector2(0,-6),MINT,3.5)
			Sigil._diamond(c,q+Vector2(0,6),COPPER,3.5)


static func _plate(c:CanvasItem,outline:PackedVector2Array,tint:Color,border:=INK)->void:
	c.draw_colored_polygon(outline,tint)
	outline.append(outline[0])
	c.draw_polyline(outline,border,1.1)


static func _fin(c:CanvasItem,p:Vector2,side:float,flap:float,broken:bool,t:float)->void:
	# The wing follows the dorsal ridge, with progressively delayed tips.
	var joint:=p+Vector2(-8,side*8)
	var tip:=p+Vector2(-23+flap*3.,side*(20+flap*4.))
	var rim:=p+Vector2(5,side*6)
	var edge:=joint.lerp(tip,.52)+Vector2(-3,side*.5)
	if broken:
		# Broken edge vents the crucible. Each plume travels from the
		# exposed root to the sheared tip over several animation frames.
		for i in 3:
			var q:=p+Vector2(-7+i*4.,side*4.)
			for j in 7:
				var d:=float(j)/6.
				var flicker:=sin(14.*t+side*2.-j*1.2+i)*d
				var next:=q+Vector2(-1.2+flicker-.25*i,side*(1.4-.25*i+flicker))
				var alpha:=1.-.64*d
				c.draw_line(q,next,Color(HOT,alpha),4.-d*2.5)
				c.draw_line(q,next,Color(GOLD.lerp(COPPER,d),alpha),2.-d)
				q=next
			var age:=fposmod(t*2.3+i*.38,1.)
			c.draw_rect(Rect2(q+Vector2(-6.,side*6.)*age,Vector2(1.6,1.6)),Color(GOLD,1.-age))
		return
	_plate(c,[rim,rim.lerp(tip,.47)+Vector2(1.,-side*3.),tip,edge,p+Vector2(-12,side*2.)],Color("7a2541"))
	for i in 3:
		var base:=joint.lerp(rim,.24*i)
		var end:=tip.lerp(base,.19+i*.15)
		c.draw_line(base,end,Color("f36b40"),1.7)
		c.draw_line(base,end.lerp(base,.3),GOLD,.8)
	c.draw_line(joint,tip.lerp(joint,.15),COPPER,1.)
	c.draw_line(rim,tip.lerp(joint,.23),Color("e9523e"),1.)
	c.draw_line(tip,edge,COPPER,1.)
	_plate(c,[rim+Vector2(4,-side*3),rim+Vector2(-6,side*4),joint+Vector2(-5,side*4),joint,p+Vector2(-8,0)],BRASS)
	c.draw_polyline(PackedVector2Array([joint+Vector2(-4,side*3),rim+Vector2(-6,side*3),rim+Vector2(3,-side*2)]),GOLD,1.)
	c.draw_line(joint+Vector2(-2,side*2),rim,COPPER,1.6)
	for i in 3:
		c.draw_circle(joint+Vector2(i*3,side),.89,LIGHT)


static func _shell(c:CanvasItem,m:Dictionary,t:float,k:float)->void:
	var open:bool=m.phase=="heart"
	var molten:bool=m.fins==[0,0]
	var charge:float=k if m.phase in ["wind","blast","echo"] else 0.
	var wave:float=m.elapsed
	var eye:=MINT if open else Color("ff792f")
	var p:=Vector2(1.5*maxf(0.,m.hit/.15),0)
	# Two independent tail streamers, tapering brass vertebrae.
	for side in [-1,1]:
		var prev:=p+Vector2(-7,0)
		for j in range(1,12):
			var end:=p+Vector2(-8.-j*2.4,side*(1+j*.28)+sin(wave*6-j*.49)*j*.42)
			c.draw_line(prev,end,INK,3.-j*.15)
			c.draw_line(prev,end,BRASS if j%3 else GOLD,1.95-j*.1)
			prev=end
		Sigil._diamond(c,prev,HOT if molten else COPPER,3.6)
	for i in 2:
		_fin(c,p,1. if i==0 else -1.,sin(wave*5.+i*.43),m.fins[i]==0,t)
	# Cast bronze hood with dark vent slits and an ivory split beak.
	_plate(c,[Vector2(-18,0),Vector2(-10,-6),Vector2(1,-9),Vector2(9,-7),Vector2(17,-2),Vector2(15,3),Vector2(6,7),Vector2(-8,6)],PATINA)
	for side in [-1,1]:
		var lower:bool=side>0
		var bend:=1.4*sin(wave*4.+side)+charge*2
		var horn:=Vector2(18.+bend,side*(7.+bend))
		_plate(c,[Vector2(7,side),Vector2(11,side*5),horn,Vector2(15,side*2),Vector2(15,0)],BRASS)
		c.draw_line(horn,Vector2(12,side*4),GOLD,1.15)
		var a:=Vector2(-13,side)
		var b:=Vector2(-6,side*6)
		var d:=Vector2(3,side*8)
		var e:=Vector2(11,side*5)
		_plate(c,[a,b,d,e,Vector2(13,0),Vector2(-6,0)],BRASS if lower else COPPER)
		c.draw_polyline(PackedVector2Array([a,b,d,e]),COPPER if lower else LIGHT,1.1)
		for i in 3:
			var v:=a+Vector2(i*3.0+3,0.)
			c.draw_line(v,v+Vector2(2+i,side*(1.+i*.88)),PATINA,1.)
		var q:=Vector2(10,side*2.5)
		c.draw_line(q+Vector2(-2,side),q+Vector2(3,-side),INK,3.)
		c.draw_line(q+Vector2(-1,side),q+Vector2(2,-side*.4),LIGHT,1.1)
		c.draw_circle(q,1.4,HOT)
		c.draw_circle(q+Vector2(.3,-.3),.74,LIGHT)
	c.draw_line(Vector2(10,0),Vector2(16,0),GOLD,1.2)
	# Receding blades open a little iris over the beating crucible.
	var r:=5.5+1.4*charge+(1.7 if open else 0.)
	c.draw_circle(Vector2.ZERO,r+1.5,INK)
	c.draw_arc(Vector2.ZERO,r+.4,0,TAU,10,GOLD,1.)
	for i in 6:
		var angle:=i*TAU/6.+wave*(2.5 if molten else .52)
		c.draw_arc(Vector2.ZERO,r-.9,angle,angle+.8,4,eye if molten else BRASS,1.6)
	Sigil._diamond(c,Vector2.ZERO,eye,r-.65)
	if m.hit>.055:Sigil._spark(c,Vector2.ZERO,8.,MINT)


static func paint(f,c:CanvasItem,m:Dictionary,t:float)->void:
	var cam:Vector2=f.dive.view.cam
	var p:Vector2=m.p-cam
	var k:=clampf(1.-m.timer/m.duration,0.,1.)
	var face:float=m.side if m.phase=="cross" else -m.side
	var open:bool=m.phase=="heart"
	var tone:=MINT if open else HOT
	Glow.glow(c,p,32,tone,.31+.15*sin(t*6.))
	if m.phase=="cross":
		for i in 7:
			var a:=p+Vector2(-12*face,(i-3)*2.4)
			c.draw_line(a,a+Vector2(-face*(17+11*sin(3.2*i+t*3)),0),Color(COPPER,.54),1.)
	c.draw_set_transform(p.round(),sin(m.elapsed*3.8)*.072,Vector2(face,1.))
	_shell(c,m,t,k)
	c.draw_set_transform(Vector2.ZERO)
	for i in 2:
		if m.fins[i]==0:continue
		var q:Vector2=f.dens.socket(m,i)-cam
		var exposed:bool=m.phase=="stagger" and m.lock==i
		var color:=MINT if exposed else COPPER
		var a:=p+Vector2(6*face,4 if i==0 else -4)
		c.draw_line(a,q,INK,3.)
		c.draw_dashed_line(a,q,GOLD,1.5,2.)
		Glow.glow(c,q,19,color,.83 if exposed else .26)
		if exposed:Sigil._ring(c,q,9.8,t,1.-k,MINT)
		c.draw_circle(q,6.,INK)
		c.draw_arc(q,5.,0.,TAU,8,color,1.)
		Sigil._diamond(c,q,color,4.8)
		if exposed and m.hit>.045:Sigil._spark(c,q,7.,MINT)
	if open:Sigil._ring(c,p,11.,t,1.-k,MINT)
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
