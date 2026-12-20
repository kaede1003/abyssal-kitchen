extends Node2D
## Reuse the original layered anatomy at the original 4x atlas density.
## All transforms and particles depend only on the simulation snapshot.
const Beast=preload("res://game/art/cast_beasts.gd")
const Mole=preload("res://game/world/dive_mole.png")
const Native=preload("res://game/world/planet_fauna.gd")
const Hound=preload("res://game/world/shadow_hound.gd")
const EDGE:=Color("13172b")
const WARM:=Color("ffe09b")
const WATER:=Color("91e0ff")
var event:Dictionary={}
var erosion:=0.
var ink:=Color.WHITE
var glow:=Color.WHITE
var motion:=true


func _init()->void:
	texture_filter=TEXTURE_FILTER_LINEAR
	var finish:=ShaderMaterial.new()
	finish.shader=preload("res://game/world/remains.gdshader")
	material=finish


func place(body:Dictionary,point:Vector2)->void:
	event=body
	position=(point*3.).round()/3.
	motion=Game.settings.motion
	var ratio:float=body.age/body.life
	erosion=smoothstep(.52,.93,ratio)
	glow=body.tint
	var stain:=Color("928398")
	match body.soak:
		"water":
			stain=Color("639fcc")
			glow=WATER
		"swamp":
			stain=Color("82a65b")
			glow=Color("c2fa67")
		"lava":
			stain=Color("ff6329")
			glow=Color("ffdf68")
	ink=Color.WHITE.lerp(stain,.82*smoothstep(.06,.68,ratio))
	ink.a=1.-smoothstep(.72,.94,ratio)
	var finish:=material as ShaderMaterial
	finish.set_shader_parameter("wear",erosion)
	finish.set_shader_parameter("rim",glow)
	finish.set_shader_parameter("flash",.6*(1.-smoothstep(.018,.093,body.age)) if motion else 0.)
	show()
	queue_redraw()


func _body(xf:Transform2D,fold:float,twitch:float)->void:
	var kind:String=event.kind
	var piv:Dictionary=Beast.Layout.BEAST_PIVOTS[kind]
	var scale4:=xf.scaled_local(Vector2.ONE*.25)
	match kind:
		"crab":
			for sign_ in [-1,1]:
				var arm:="claw_l" if sign_==-1 else "claw_r"
				var angle:float=sign_*(.66*fold-.34*twitch)
				var pose:=Beast._pivot(Transform2D.IDENTITY,piv[arm],angle,Vector2.ONE,Vector2(0,6.*fold))
				Beast._part(self,scale4,"crab_"+arm,pose,ink)
			Beast._part(self,scale4,"crab_body",Transform2D.IDENTITY,ink)
		"bat":
			for sign_ in [-1,1]:
				var key:="wing_l" if sign_==-1 else "wing_r"
				var angle:float=sign_*(-.42*fold+.43*twitch)
				var pose:=Beast._pivot(Transform2D.IDENTITY,piv[key],angle,Vector2(1.-fold*.60,1.-fold*.34),Vector2(-sign_*6.,3.)*fold)
				Beast._part(self,scale4,"bat_"+key,pose,ink)
			Beast._part(self,scale4,"bat_body",Transform2D.IDENTITY,ink)
		"slime":
			var pose:=Beast._pivot(Transform2D.IDENTITY,piv.drop,fold*.77+.26*twitch,Vector2.ONE,Vector2(0,10)*fold)
			Beast._part(self,scale4,"slime_drop",pose,ink)
			Beast._part(self,scale4,"slime_body",Transform2D.IDENTITY,ink)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _golem(root:Vector2,stretch:Vector2,fold:float)->void:
	# Settle as separate stone masses. Each fist rolls to its own stop,
	# the chest topples between them, then the head drops onto the rubble.
	var lean:=signf(event.turn*event.side)
	var base:=Transform2D(0.,Vector2(event.side,1)*event.scale*stretch*.25,0.,root)
	for side:float in [-1.,1.]:
		var key:="golem_arm_l" if side<0 else "golem_arm_r"
		var pivot:=Vector2(-33,-49) if side<0 else Vector2(34,-46)
		var roll:=smoothstep(.04,.83 if lean==side else 1.,fold)
		var dx:float=side*(4.+7.*sin(PI*roll))
		var arc:=Vector2(dx,-18.6-pivot.y)*roll
		var arm:=Beast._pivot(Transform2D.IDENTITY,pivot,-side*1.53*roll,Vector2.ONE,arc)
		Beast._part(self,base,key,arm,ink)
	var torso:=Beast._pivot(Transform2D.IDENTITY,Vector2(2,-29),event.turn*event.side*fold,
		Vector2(1.-fold*.17,1.),Vector2(-4.*lean,3.)*fold+Vector2.UP*sin(PI*fold)*9.)
	Beast._part(self,base,"golem_body",torso,ink)
	var drop:=smoothstep(.12,.60,event.age) if motion else 1.
	var shift:=Vector2(26.*lean,22.)*drop+Vector2.UP*sin(PI*drop)*8.
	var skull:=Beast._pivot(Transform2D.IDENTITY,Vector2(2,-74),lean*.67*drop,Vector2.ONE,shift)
	Beast._part(self,base,"golem_head",skull,ink)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _mole(xf:Transform2D,twitch:float)->void:
	draw_set_transform_matrix(xf.scaled_local(Vector2(-.246,.246)))
	draw_texture(Mole,Vector2(-58,-96),ink)
	if motion and event.age<.46:
		for j in 2:
			var root:=Vector2(-28,-30) if j==0 else Vector2(15,-27)
			var tip:=Vector2(-48,-9) if j==0 else Vector2(1,-3)
			var at:=root.lerp(tip,.5+.4*twitch)
			draw_line(at-Vector2(4,2),at+Vector2(4,2),Color(WARM,1.-event.age/.46),3.)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _hound(feet:Vector2,angle:float,stretch:Vector2,recoil:float,fold:float)->void:
	# Jaw opens on recoil. Tuck the paws beneath the rotating trunk.
	var src:Rect2=Hound.Shapes.AREAS[107]
	var top:=Vector2(-12,-17)
	draw_set_transform(feet,angle,Vector2(-event.side,1)*stretch*event.scale)
	for i in 4:
		var tuck:=Vector2((1.5-i)*.8,-3.)*fold
		Hound._slice(self,src,top,Rect2(15+i*15,48,15,20),ink,tuck)
	Hound._slice(self,src,top,Rect2(0,0,96,37),ink)
	Hound._slice(self,src,top,Rect2(0,37,33,11),ink,Vector2(0,2.1*recoil))
	Hound._slice(self,src,top,Rect2(33,37,63,11),ink)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _pose()->void:
	var s:float=event.scale
	var t:float=event.age
	var kind:String=event.kind
	var thud:float=0. if event.touch<0 else (1.-smoothstep(.0,.13,t-event.touch))
	var fold:=smoothstep(.035,.51,t)
	var twitch:=sin(27.*t)*(1.-smoothstep(.03,.55,t))
	twitch+=.20*sin(34.*t)*smoothstep(.53,.62,t)*(1.-smoothstep(.62,.91,t))
	var recoil:=sin(PI*clampf(t/.15,0.,1.))
	var angle:float=event.turn*(smoothstep(.045,.42 if event.heavy else .53,t)-.055*recoil)
	var squash:=.09*recoil+.15*thud
	if event.crush:squash+=.24*(1.-fold)
	if not motion:
		angle=event.turn
		twitch=0.
		squash=0.
		fold=1.
		recoil=0.
	var stretch:=Vector2(1.+squash,1.-squash)
	var root:=Vector2(0.,event.radius)
	if kind=="golem":
		_golem(root,stretch,fold)
		return
	if kind=="slime":stretch*=Vector2(1.+fold*.36,1.-fold*.5)
	if kind=="mole":stretch.x*=1.-fold*.2
	var offset:=root-Vector2(0.,(lerpf(8.,event.pivot,fold)+1.45*sin(PI*fold))*s)
	var feet:=offset+Vector2(0.,8.*s*stretch.y).rotated(angle)
	if kind=="slime":feet=root
	if kind in Native.KINDS:
		Native.body(self,feet,kind,event.side,angle,s,ink)
	elif kind=="hound":
		_hound(feet,angle,stretch,recoil,fold)
	else:
		var xf:=Transform2D(angle,Vector2(s*event.side,s)*stretch,0.,feet)
		if kind=="mole":_mole(xf,twitch)
		else:_body(xf,fold,twitch)


func _dust(at:Vector2,age:float,r:float,col:Color,underwater:bool)->void:
	if age<0. or age>=.4:return
	var u:=age/.4
	for k in 8:
		var dx:=(-1. if k%2 else 1.)*(.24+.16*(k%5))
		var dy:float=-(u*4.*(1.-u)*(2.+k%4) if not underwater else u*(12.+k))
		var point:=at+Vector2(dx*(.4+u)*r,dy)
		var c:=Color(col,.74*(1.-u))
		if underwater and event.soak=="lava":
			draw_line(point,point+Vector2(-dx*2.,2.+k%3),c,1.1)
		elif underwater:draw_arc(point,1.+k%3*.5,.19,5.75,9,c,1.)
		else:draw_rect(Rect2(point.round(),Vector2(2.+k%3,1.+k%2)),c)


func _weather()->void:
	var ratio:float=event.age/event.life
	var wet:bool=event.soak in ["water","swamp"]
	if ratio<.48:return
	var count:=28 if event.elite else 15
	for k in count:
		var progress:=clampf((ratio-.48-.245*fposmod(float(k)*.61,1.))/.275,0.,1.)
		if progress<=0. or progress>=1.:continue
		var phi:float=k*2.401+event.seed
		var start:Vector2=Vector2.from_angle(phi)*event.radius*(.21+(k%5)*.16)
		var drift:=Vector2(sin(phi)*6.+progress*7.,-10.-k%6*3.)*progress
		var p:=start+drift
		var tone:=Color(glow if k%3 else WARM,sin(progress*PI)*.9)
		if wet and k%3==0:
			draw_arc(p,1.2+progress,.0,5.4,8,tone,.8)
		else:
			var span:=1.+(1.-progress)*float(k%3)
			draw_rect(Rect2(p.round(),Vector2(span,span)),tone)
			if k%4==0:draw_line(p-Vector2(0,2),p+Vector2(0,2),tone,1.)


func _crown()->void:
	var u:=smoothstep(.02,.52,event.age) if motion else 1.
	var sign_x:=signf(event.turn)
	var p:=Vector2(sign_x*event.radius*1.69*u,lerpf(-29.,event.radius-5.65,u)-sin(u*PI)*10.)
	var xf:=Transform2D(sign_x*(.08+u*1.06),p)
	var alpha:=1.-smoothstep(.36,.93,erosion)
	if alpha<=0.:return
	draw_set_transform_matrix(xf)
	var points:=PackedVector2Array([Vector2(-6,2),Vector2(-7,-4),Vector2(-3,-2),Vector2(0,-7),Vector2(3,-2),Vector2(7,-4),Vector2(6,2)])
	draw_polyline(points,Color(EDGE,alpha),2.)
	draw_colored_polygon(points,Color("ffb642",alpha))
	draw_line(Vector2(-5,2),Vector2(5,2),Color(WARM,alpha),1.)
	draw_circle(Vector2.ZERO,1.85,Color(glow,alpha))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw()->void:
	if event.is_empty():return
	var t:float=event.age
	var r:float=event.radius
	if event.ground and event.wet=="air":
		draw_set_transform(Vector2(0,r),0,Vector2(1,.25))
		draw_circle(Vector2.ZERO,1.16*r,Color(EDGE,.39*(1.-erosion)))
		draw_set_transform_matrix(Transform2D.IDENTITY)
	if motion:
		if event.touch>=0:
			var wet:bool=event.wet!="air"
			_dust(event.rest-event.p,t-event.touch,r*1.8,glow if wet else Color("b9a08b"),wet)
		if event.splash>=0:_dust(event.foam-event.p,t-event.splash,r,glow,true)
	if erosion<1.:_pose()
	if event.elite:_crown()
	if motion:_weather()
