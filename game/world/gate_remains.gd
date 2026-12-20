extends RefCounted
## A terminal animation is a read-only snapshot. The encounter has already
## removed the target. Neither a delayed cue nor a draw can pay out again.
const Rig=preload("res://game/world/warden_rig.gd")
const Stage=preload("res://game/world/warden_stage.gd")
const Pose=preload("res://game/world/gate_fall.gd")
const Fx=preload("res://game/world/gate_finale_fx.gd")
const Sheet=preload("res://game/art/wyrm_sheet.gd")
const GOLD=Color("fff0b5")
const COPPER=Color("ff8d44")
const SPAN:=[0.,2.38,2.42,2.16,2.44,2.65,2.55,2.69,2.6,3.34,2.37,2.88,2.57,2.36,3.25,3.43,3.60]
const GIANTS:=[9,14,15,16]
# One pickup, the release, the impact and a receding sound. The initial
# victory fanfare is still played by the encounter on the lethal frame.
const SCORE:=[
	[],["bubble","fuse_pop","bell","bubble"],["servo","break","landing","dig"],
	["hiss","lash_crack","break","hiss"],["rope","lash_crack","bomb","fuse_pop"],
	["bubble","splash","break","trinity"],["splash","servo","whoosh","splash"],
	["bubble","whoosh","fuse_pop","bubble"],["charge","ion_snap","break","bell"],
	["bubble","whoosh","splash","bell"],["trinity","whoosh","ion_snap","trinity"],
	["ion_snap","seal","trinity","whoosh"],["splash","rope","break","bubble"],
	["charge","ion_snap","blast","ion_snap"],["servo","dig","blast","break"],
	["hiss","thruster","blast","fuse_pop"],["bell","servo","bell","trinity"]]
const SHAKE:=[0.,1.1,3.4,2.1,2.45,2.3,1.4,.6,2.1,4.4,1.,1.5,1.8,3.25,5.,5.3,3.7]
const FIELD:=Rect2(-164,-180,808,632)


static func snapshot(f,m:Dictionary,e:Dictionary)->void:
	var b=f.wyrm
	var n:int=14 if e.variant==0 else e.variant
	e.code=n
	e.quiet=not Game.settings.get("motion",true)
	e.life=1.48 if e.quiet else SPAN[n]
	e.burst=.58 if n in GIANTS else .48
	e.tint=Stage.tint(n)
	e.face=b.face if b.face!=0 else 1.
	e.clock=f.dive.elapsed
	e.floor=b.floor_y(f.dive)
	e.roll=0.
	e.power=0.
	e.hit=0.
	if n==14:
		e.spin=b.spin
		e.jaw=b.jaw
		e.heat=b.heat
		# A roaming head may be several tunnels from the old vault.
		var cell:Vector2i=f.dive.tile_at(m.p)
		e.floor=m.p.y+79.
		for j in 5:
			if f.dive.cave.solid(cell.x,cell.y+j):
				e.floor=maxf(m.p.y+22.,(cell.y+j)*20.)
				break
		if absf(b.head.x.x)>.03:e.face=signf(b.head.x.x)
	else:
		e.power=b.fraction if m.state=="charge" else 0.
		e.hit=clampf(1.-(m.window-m.timer)/.30,0,1) if m.state=="strike" else 0.
		if n==2 and m.state=="strike":
			e.roll=e.face*TAU*sin(PI*clampf(1.-m.timer/maxf(m.window,.01),0,1))
	e.drop=clampf(e.floor-e.p.y-(22. if n==14 else 37.),0.,68.)


static func center(e:Dictionary,u:float)->Vector2:
	return e.p if e.quiet else Pose.path(e,u)


static func advance(f,e:Dictionary)->void:
	if e.quiet:return
	var u:float=e.age/e.life
	var n:int=e.code
	while e.phase<4:
		var k:int=e.phase
		var trigger:float=[.16,e.burst-.155,e.burst,.76][k]
		if u<trigger:return
		e.phase+=1
		if not Game.settings.get("motion",true):continue
		var d=f.dive
		var p:=center(e,trigger)
		if not FIELD.has_point(p-d.view.cam):continue
		Sound.fx(SCORE[n][k],clampf((p.x-d.actor.x)/224.,-1.,1.))
		if k==2:
			d.view.quake(SHAKE[n])
			if n==9:Sound.fx("landing")
			if n==16:Sound.fx("ion_snap")
		elif n in GIANTS:
			d.view.quake(SHAKE[n]*[.23,.34,0.,.20][k])


static func paint(c:CanvasItem,e:Dictionary,cam:Vector2,u:float)->void:
	var moving:bool=not e.quiet and Game.settings.get("motion",true)
	var origin:Vector2=e.p-cam
	var p:=center(e,u)-cam if moving else origin
	# The effects pass gets a frame-local view, never a pointer to the foe.
	var layer:Dictionary=e.duplicate()
	layer.origin=origin
	layer.ground=e.floor-cam.y
	var n:int=e.code
	if moving:Fx.paint(c,n,p,u,layer,false)
	else:Stage.halo(c,p,66.,e.tint,.22*(1.-u))
	if n==14:_skull(c,layer,p,u,moving)
	else:_resident(c,layer,p,u,moving)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	if moving:Fx.paint(c,n,p,u,layer,true)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _resident(c:CanvasItem,e:Dictionary,p:Vector2,u:float,moving:bool)->void:
	var n:int=e.code
	var t:=u if moving else 0.
	var root:=Pose.body(e,p,t)
	var shade:=Color.WHITE
	if moving:
		var flash:=Pose.arc(e.burst-.055,e.burst+.095,u)
		shade=Color(1.40,1.19,1.11).lerp(Color.WHITE,smoothstep(.0,.11,u))
		shade=shade.lerp(Color(e.tint).lerp(GOLD,.49),.68*flash)
		shade=shade.lerp(Color(e.tint).lerp(Color("675674"),.47),.52*smoothstep(e.burst,.83,u))
	# Socketed legs, trailing tendrils and the watch's six arms withdraw
	# around the same centre as the rig. No cut to a headless silhouette.
	var strength:=1.-smoothstep(.08 if n!=16 else .22,e.burst+.04,u)
	if moving and strength>.02:
		var anchor:=Transform2D(0.,Vector2.ONE*strength,0.,p)
		c.draw_set_transform_matrix(anchor)
		var clock:float=e.clock+e.age*(1. if n!=16 else -2.4)
		Rig.Anatomy.back(c,n,Vector2.ZERO,(e.ground-p.y)/strength,clock,
			e.power*strength+1.-strength,e.hit*strength,e.roll)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	var layers:=Rig._bake(n,e.id)
	for part in layers:
		var key:String=part[2]
		var anchor:Vector2=part[1]
		var tr:=root*Pose.joint(e,key,anchor,t)
		var a:=_opacity(n,key,u) if moving else 1.-smoothstep(.13,.93,u)
		if a<.005:continue
		var image:Texture2D=part[0]
		var tint:=Color(shade,a)
		var local:=-Rig.CENTER-anchor
		var wall:float=e.ground
		if n in [3,6,9,12]:
			# Animated shoreline hides the retreating body. A loose shell
			# or the ferry's raft survives above it a beat longer.
			if key not in ["raft","shell"]:
				wall-=smoothstep(e.burst,.86,t)*(42. if n==9 else 31.)
		var shatter:=smoothstep(e.burst,.93,t)
		if key=="body" and n in [5,8,13,15,16] and shatter>.001:
			_split(c,image,tr,tint,shatter,n,wall)
		else:
			_tile(c,image,tr,local,tint,wall)
		if key=="iris" and u<.59:
			var iris:=tr.scaled_local(Vector2.ONE*(1.-smoothstep(.35,.59,u)))
			Rig.Anatomy.front(c,n,iris,e.clock+t*7.,e.power,e.hit)
	if n in [1,7] and strength>.02:
		Rig.Anatomy.front(c,n,root.scaled_local(Vector2.ONE*strength),e.clock+t*3.,e.power,e.hit)


static func _opacity(n:int,key:String,u:float)->float:
	if n==16 and key=="iris":return 1.-smoothstep(.72,.89,u)
	if n==15 and key=="furnace":return 1.-smoothstep(.70,.87,u)
	if n==14 or n in [9,15,16]:return 1.-smoothstep(.69,.88,u)
	if n==1 and key=="crown":return 1.-smoothstep(.56,.79,u)
	if n in [3,6,10,12,13] and key=="body":return 1.-smoothstep(.50,.68,u)
	if n==7:return 1.-smoothstep(.43,.79,u)
	return 1.-smoothstep(.57,.83,u)


# Clip the true transformed rectangle against the vault floor in screen
# space. This works for a rolling shell, the wrecking crane and a level tide.
static func _tile(c:CanvasItem,tex:Texture2D,xf:Transform2D,at:Vector2,col:Color,ground:float)->void:
	var box:=tex.get_size()
	var points:=PackedVector2Array([Vector2.ZERO,Vector2(box.x,0),box,Vector2(0,box.y)])
	_clipped(c,tex,xf*Transform2D(0.,at),points,col,ground)


static func _clipped(c:CanvasItem,tex:Texture2D,xf:Transform2D,local:PackedVector2Array,col:Color,ground:float)->void:
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	var poly:=PackedVector2Array()
	var uv:=PackedVector2Array()
	var size:=tex.get_size()
	var a:=xf*local[-1]
	for i in local.size():
		var b:=xf*local[i]
		if (a.y<ground)!=(b.y<ground):
			var mix:float=(ground-a.y)/(b.y-a.y)
			poly.append(a.lerp(b,mix))
			uv.append(local[i-1].lerp(local[i],mix)/size)
		if b.y<ground:
			poly.append(b)
			uv.append(local[i]/size)
		a=b
	if poly.size()>=3 and absf((poly[1]-poly[0]).cross(poly[-1]-poly[0]))>.003:
		c.draw_colored_polygon(poly,col,uv,tex)


# Disjoint wedges share the exact atlas texels at the instant of rupture.
# The clock opens in twelve radial leaves. Furnace debris is ballistic.
static func _split(c:CanvasItem,tex:Texture2D,root:Transform2D,col:Color,k:float,n:int,ground:float)->void:
	var corners:=[Vector2.ZERO,Vector2(128,0),Vector2(128,112),Vector2(0,112),Vector2.ZERO]
	var sections:=3 if n==16 else 2
	for j in 4:
		var a:Vector2=corners[j]
		var b:Vector2=corners[j+1]
		for i in sections:
			var lo:=a.lerp(b,i/float(sections))
			var hi:=a.lerp(b,(i+1.)/sections)
			var outward:=Rig.CENTER.direction_to((lo+hi)*.5)
			var sign_:=1. if (i+j)%2 else -1.
			var push:=outward*k*(31.+i*8.)+Vector2.DOWN*(43.*k*k)
			var rotation:=sign_*.76*k
			if n==16:
				push=outward.rotated(k*.79)*k*86.
				rotation=k*1.5
			elif n==15:push+=Vector2.UP*sin(PI*k)*43.
			elif n==13:push.x*=1.9
			elif n==8:push=Vector2(push.x*.74,push.y*1.6)
			var xf:=root*Transform2D(rotation,push)*Transform2D(0.,-Rig.CENTER)
			_clipped(c,tex,xf,PackedVector2Array([Rig.CENTER,lo,hi]),col,ground)


static func _part(c:CanvasItem,key:String,xf:Transform2D,ink:Color,ground:float)->void:
	var src:Rect2=Sheet.PARTS[key][0]
	var dst:Rect2=Sheet.PARTS[key][1]
	var points:=PackedVector2Array([src.position,Vector2(src.end.x,src.position.y),src.end,Vector2(src.position.x,src.end.y)])
	_clipped(c,Sheet.TEXTURE,xf*Transform2D(0.,dst.position-src.position),points,ink,ground)


static func _skull(c:CanvasItem,e:Dictionary,p:Vector2,u:float,moving:bool)->void:
	var root:Transform2D=e.bits[0]
	root.origin=p
	var t:=u if moving else 0.
	var jam:=Pose.arc(.04,.54,t)
	var jolt:=sin(107.*t)*jam
	var crack:=smoothstep(.26,.52,t)
	var split:=smoothstep(.55,.86,t)
	var fall:=clampf((t-.58)/.30,0.,1.)
	var wind:=sin(fall*PI)
	root=root.rotated_local(jolt*.068-.38*jam+.63*split)
	var alpha:=_opacity(14,"",u) if moving else 1.-smoothstep(.13,.93,u)
	var cool:=Color.WHITE.lerp(Color("97a5c6"),split)
	var ink:=Color(cool,alpha)
	_part(c,"feelerFar",root*Transform2D(-.17+.84*crack,Vector2(.82,.82),0.,Vector2(-27,-68)),ink,e.ground)
	_part(c,"crags",root*Transform2D(-.65*split,Vector2(-64*split,-38*wind)),ink,e.ground)
	var jaw:Transform2D=root*Transform2D(e.jaw+.86*crack+.61*split,Vector2(1,42))
	jaw.origin+=Vector2(-e.face*31*split,12*fall-24*wind)
	_part(c,"jaw",jaw,ink,e.ground)
	_part(c,"skull",root,ink,e.ground)
	_part(c,"vents",root,ink,e.ground)
	_part(c,"heat",root,Color(1,1,1,alpha*(.16+.84*maxf(e.heat,jam))*(1.-split)),e.ground)
	for side:float in [-1.,1.]:
		var cheek:=root*Transform2D(-side*(.11+.53*split),Vector2(-3-54*split,side*(7+21*crack)))
		cheek.origin+=Vector2(-e.face*26.*split,-23*wind+side*14*split)
		_part(c,"cheek" if side<0 else "cheekLow",cheek,ink,e.ground)
	_part(c,"barrel",root*Transform2D(.12*crack+.39*split,Vector2(112+18*crack,-18)),ink,e.ground)
	var rotor:=root*Transform2D(0.,Vector2(135,-18))
	var thrown:=smoothstep(.38,.77,t)
	var arc:=Pose.arc(.38,.78,t)
	# Once sheared off, the drill follows its own arc, rolls onto its
	# side and sheds its last sparks just above the nearest local ledge.
	var stop:=Vector2(p.x+e.face*81.,e.ground-9.)
	rotor.origin=rotor.origin.lerp(stop,thrown)+Vector2.UP*24.*arc
	var roll:=rotor.x.angle_to(Vector2(e.face,-.035))*thrown
	rotor.x=rotor.x.rotated(roll)
	rotor.y=rotor.y.rotated(roll)
	var frame:=posmod(int(e.spin)+floori(42*t*(1.-t*.51)),16)
	_part(c,"bit"+str(frame),rotor,ink,e.ground)
	_part(c,"feeler",root*Transform2D(.11-1.34*crack,Vector2(8,-74)),ink,e.ground)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	if t>.37 and t<.60:Stage.spark(c,root*Vector2(103,-18),rotor.origin,t,Color("6adaff"))
	if moving and u<.65:Stage.halo(c,root*Vector2(41,-11),21+jam*29,COPPER,1.-split)
