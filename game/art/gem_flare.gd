extends RefCounted
## Six signatures in native cave pixels. Geometry is cosmetic and seeded
## exclusively from the confirmed hit, never from the gameplay RNG.
const Gems=preload("res://game/world/gems.gd")
const WHITE:=Color("fffdec")
const ICE:=Color("bcfbff")
const LIME:=Color("d8ff84")
const GOLD:=Color("ffe285")
const ROSE:=Color("ffbbde")
const LILAC:=Color("ead8ff")
static var mist:Texture2D

var c:CanvasItem
var d
var cam:Vector2
var p:Vector2
var axis:Vector2
var n:Vector2
var color:Color
var u:float
var fade:float
var pulse:float
var salt:float

static func _soft()->Texture2D:
	if mist==null:
		var img:=Image.create(128,128,false,Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var r:=Vector2(x-63.5,y-63.5).length()/63.5
				img.set_pixel(x,y,Color(1,1,1,pow(maxf(0,1-r*r),3.4)))
		mist=ImageTexture.create_from_image(img)
	return mist

func _light(q:Vector2,r:float,t:Color,alpha:float)->void:
	c.draw_texture_rect(_soft(),Rect2(q-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(t,alpha*fade))

func _pixel(q:Vector2,t:Color,width:=1.0,h:=1.0,alpha:=1.0)->void:
	c.draw_rect(Rect2(q.floor(),Vector2(width,h)),Color(t,alpha*fade))

func _empty(at:Vector2)->bool:
	if not d:return true
	var cell:Vector2i=d.tile_at(at+cam)
	return not d.cave.solid(cell.x,cell.y)

func _open(a:Vector2,b:Vector2)->bool:
	# The swept edge test skips its starting cell. Check the destination
	# too, since the tether orders the sweep by world X, independent of fire.
	return not d or (_empty(b) and d.rope.clear(a+cam,b+cam,Vector2(.22,.22)))

func _clip(a:Vector2,b:Vector2)->Vector2:
	if _open(a,b):return b
	var lo:=0.0
	var hi:=1.0
	for j in 6:
		var mid:=(lo+hi)*.5
		if _open(a,a.lerp(b,mid)):lo=mid
		else:hi=mid
	return a.lerp(b,lo)

func _streak(a:Vector2,b:Vector2,t:Color,w:=1.0,opacity:=1.0)->void:
	if a.distance_squared_to(b)<.5:return
	var f:=opacity*fade
	for i in 3:
		c.draw_line(a.round(),b.round(),Color(t,f*[.055,.12,.34][i]),w+[6,3,1][i])
	c.draw_line(a.round(),b.round(),Color(WHITE,f),w)

func _glint(q:Vector2,size:float,t:Color)->void:
	_light(q,size*2.35,t,.72)
	for v in [Vector2.RIGHT,Vector2.UP]:
		var arm:Vector2=v*size
		c.draw_line(_clip(q,q-arm).round(),_clip(q,q+arm).round(),Color(t,fade*.86),1.15)
	for v in [Vector2(0.7,0.7),Vector2(0.7,-0.7)]:
		var arm:Vector2=v*(size*0.56)
		c.draw_line(_clip(q,q-arm).round(),_clip(q,q+arm).round(),Color(WHITE,fade*.62),0.85)
	c.draw_circle(q,1.35,Color(WHITE,fade))

func _coals(origin:Vector2,scale:float)->void:
	# Three offset, rotating cellular lobes reveal hot cores as the
	# outside cools to clinker and fragments into upward-trailing embers.
	var radius:=(3.0+8.0*sin(PI*minf(1,u*1.22)))*scale
	_light(origin,28*scale,Color("ff4521"),.65)
	for y in range(-12,13,2):
		for x in range(-12,13,2):
			var at:=Vector2(x,y)*scale
			var radius_at:=at.length()
			var phase:=at.angle()+salt
			var k:=.83+.16*sin(phase*3+u*11)+.09*cos(phase*5-u*9)
			if radius_at>radius*k:continue
			var q:=origin+at-Vector2(0,u*5*scale)
			if not _open(origin,q):continue
			var heat:=1.0-radius_at/maxf(.1,radius*k)+sin(.45*x+u*13)*.17+cos(.63*y-u*10)*.14
			var tint:=Color("d42928")
			if heat>.12:tint=Color("ff601c")
			if heat>.42:tint=Color("ffc239")
			if heat>.64:tint=Color("fff18d")
			if heat>.84:tint=WHITE
			_pixel(q,tint,2,2,.87)
	for k in 10:
		var dir:=Vector2.from_angle(k*TAU/10+salt)
		var span:=sqrt(u)*(13+10*absf(sin(k*8.1)))*scale
		var q:=origin+dir*span-Vector2(0,9*u*u)
		if not _open(origin,q):continue
		_pixel(q,Color("fc5220"),2,3)
		_pixel(q-Vector2(0,2),GOLD,1,2)
		if k%3==0:_light(q,6,color,.63)

func _ice()->void:
	# Bevelled, splintering lance heads. The darker second side keeps
	# them distinct from the blue pulse weapon and from the frozen cave.
	_light(p,25,Color("289bff"),.52)
	for j in 7:
		var v:=axis.rotated(j*TAU/7+.19)
		var length:=(12+8*absf(sin(j*1.6)))*(1-pow(1-u,5))
		var q:=_clip(p,p+v*length)
		var base:=p.lerp(q,.72*u)
		var normal:=v.orthogonal()*(1.9+1.2*pulse)
		if q.distance_to(base)<3:continue
		for side in [-1,1]:
			var edge:Vector2=base.lerp(q,.3)+normal*side
			var tint:=ICE if side<0 else Color("369ecb")
			c.draw_colored_polygon(PackedVector2Array([base,q,edge]),Color(tint,fade))
		c.draw_line(base,q,Color(WHITE,fade),1)
		if j%2==1:_glint(q,2.5,ICE)
		var shard:=q+normal*1.5+Vector2(0,u*u*7)
		if _open(q,shard):_pixel(shard,ICE,2,2)

func _bolt(a:Vector2,b:Vector2,span:float)->void:
	var side:=a.direction_to(b).orthogonal()
	var last:=a
	var phase:=floorf(u*11)+salt
	for j in range(1,8):
		var point:=a.lerp(b,j/7.0)
		var q:=point+side*(sin(phase+2.43*j)*span*sin(j*PI/7.0))
		if not _open(last,q) or not _open(q,b):q=point
		if not _open(last,q):q=b
		_streak(last,q,color,1.4 if u<.4 else 1.0)
		if j in [2,5]:
			var tip:=_clip(q,q+side*span*signf(sin(phase+j))*1.5)
			_streak(q,tip,GOLD,1,.62)
		last=q
		if q.is_equal_approx(b):break

func _leaves()->void:
	for j in 5:
		var v:=Vector2.from_angle(j*TAU/5-.6-u*2.2)
		var q:=_clip(p,p+v*(9+10*u))
		var tang:=v.orthogonal()
		var tip:=_clip(q,q-tang*8+v*2)
		if tip.distance_squared_to(q)<4:continue
		var leaf:=PackedVector2Array([q,q+v*3-tang*3,tip,q-v*2-tang*5])
		c.draw_colored_polygon(leaf,Color("2cce91",.9*fade))
		c.draw_line(q,tip,Color(LIME,fade),1.0)
		_pixel(q+v*3,LIME,2,2)
	_light(p,20,Color("58f392"),.49)

func _ripples()->void:
	# Elliptical interference fronts with white beating crests.
	for j in 3:
		var phase:=clampf(u*1.3-.19*j,0,1)
		if phase<=0:continue
		var r:=5+22*(1-pow(1-phase,2))
		var last:=p
		for i in 37:
			var a:=TAU*i/36
			var q:=p+(axis*cos(a)*.57+n*sin(a))*r+axis*(j-1)*3
			if i>0 and _open(p,q) and _open(p,last):
				var blink:=maxf(0,cos(a*3+u*12+j))
				c.draw_line(last.round(),q.round(),Color(color,.18*fade),3)
				c.draw_line(last.round(),q.round(),Color(color.lerp(WHITE,blink),(.59+.4*blink)*fade),1)
			last=q
	_light(p,19,LILAC,.48)

func _rift()->void:
	# The cut stays transversal unless a second victim was truly pierced.
	var v:=n.rotated(.39)
	var side:=v.orthogonal()*(2.0+2.2*pulse)
	var a:=_clip(p,p-v*(9+14*sqrt(u)))
	var b:=_clip(p,p+v*(9+14*sqrt(u)))
	for sign_ in [-1,1]:
		var q:=_clip(p,p+side*sign_)
		_streak(a,q,color,1.2)
		_streak(q,b,color,1.2)
		var dot:Vector2=q+side*sign_*u*3
		if _open(p,dot):_pixel(dot,ROSE,2,2)
	if a.distance_to(b)>5 and _open(p,p+side) and _open(p,p-side):
		c.draw_colored_polygon(PackedVector2Array([a,p+side,b,p-side]),Color("250f44",fade))
		_streak(_clip(p,p-axis*5),_clip(p,p+axis*5),ROSE,.9)
	_light(p,19,color,.46)

func _links(id:String,rays:PackedVector2Array)->void:
	for i in range(0,rays.size(),2):
		var a:=rays[i]-cam
		var b:=rays[i+1]-cam
		# Re-test the line each frame. Falling terrain can close it after
		# the hit. No tapers or ribbons appear at an occluded target.
		if not _empty(a) or not _open(a,b):continue
		var dir:=a.direction_to(b)
		match id:
			"ember":
				_streak(a,b,color,.9,.62)
				_coals(b,.51)
			"storm":
				_bolt(a,b,4.7)
				_glint(b,4,GOLD)
			"vine":
				var last:=a
				for k in range(1,16):
					var v:=k/15.0
					var q:=a.lerp(b,v)
					var point:=q+dir.orthogonal()*sin(v*TAU*2+u*8)*sin(v*PI)*3
					if not _open(last,point) or not _open(point,b):point=q
					if not _open(last,point):break
					_streak(last,point,color,.7,.66)
					last=point
				var bead:=a.lerp(b,minf(1,u*1.34))
				_glint(bead,4,LIME)
				if u>.46:_glint(b,6,LIME)
			"rift":
				_streak(a,b,color,1.65)
				for k in [-1,1]:
					var side:Vector2=dir.orthogonal()*(1.5+u*3)*k
					if _open(a,a+side) and _open(a+side,b+side):_streak(a+side,b+side,ROSE,.65,.6)
				_glint(b,4,ROSE)

func paint(canvas:CanvasItem,camera:Vector2,e:Dictionary)->void:
	c=canvas
	d=c.dive if "dive" in c else null
	cam=camera
	u=clampf(e.age/e.ttl,0,1)
	p=e.a-cam
	if not _empty(p):return
	axis=e.axis
	n=axis.orthogonal()
	color=e.color
	salt=sin(e.a.x*.29+e.a.y*.57)*3.1
	fade=1.0-smoothstep(.42,1,u)
	pulse=1-smoothstep(0,.36,u)
	var trigger:Color=Gems.tint(str(e.get("first","ember")))
	_light(p,24+8*pulse,color,.42)
	_links(e.id,e.rays)
	match e.id:
		"ember","lava_core","oil_amber","meteor_garnet","blast_dynamite":
			_coals(p,1.15 if e.id=="meteor_garnet" else 1.0)
		"frost","shatter_ice","aqua_pearl","chrono_glass":
			_ice()
		"storm","static_cage","plasma_core","drone_core","dual_bar","triad_core":
			for j in 3:
				var v:=axis.rotated(TAU*j/3+u*2.4)
				_bolt(p,_clip(p,p+v*(12+6*pulse)),2.2)
			_glint(p,7,GOLD if e.id=="storm" else color)
		"vine","venom_beryl","spore_jade","heal_spore","chef_truffle":
			_leaves()
		"echo","gravity_onyx","quake_topaz","bounce_ring","expire_nova","solar_flare","sun_flare","aegis_shield":
			_ripples()
		"rift","abyss_curse","crystal_rose","kill_bloom","beam_prism","chaos_prism","hit_spark","crit_surge":
			_rift()
		_:
			# Crisp prismatic burst + glowing rays for any trajectory/summon/utility gem
			_ripples()
			for j in 6:
				var v:=axis.rotated(TAU*float(j)/6.0+u*1.8)
				_streak(p,_clip(p,p+v*(11.0+7.0*pulse)),color,1.1,0.85)
			_glint(p,6.5,WHITE)
	for k in 4:
		var q:=p+axis.rotated(k*PI*.5+.5+u*.7)*(8+u*13)
		if _open(p,q):_pixel(q,trigger,1,2)
	if pulse>.01:
		_light(p,12,trigger,pulse*.7)
		_glint(p,3+4*pulse,WHITE)
