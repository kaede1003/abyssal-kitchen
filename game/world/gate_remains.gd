extends RefCounted
## A terminal animation is a read-only snapshot. The encounter has already
## removed the target. Neither a delayed cue nor a draw can pay out again.
const Rig=preload("res://game/world/warden_rig.gd")
const Stage=preload("res://game/world/warden_stage.gd")
const Pose=preload("res://game/world/gate_fall.gd")
const Fx=preload("res://game/world/gate_finale_fx.gd")
const Coda=preload("res://game/world/gate_coda.gd")
const Voice=preload("res://game/world/warden_sound.gd")
const Wyrm=preload("res://game/art/wyrm.gd")
const GOLD=Color("fff0b5")
const COPPER=Color("ff8d44")
const SPAN:=[0.,2.38,2.42,2.16,2.44,2.65,2.55,2.69,2.6,3.34,2.37,2.88,2.57,2.36,3.25,3.43,3.60]
const GIANTS:=[9,14,15,16]
# The older offline film exporter looks these four Foley markers up by
# frame. Live play has one continuous death recording and a body impact.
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
	var b=f.free_guard.body if e.get("field",false) else f.wyrm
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
		e.lift=0. if m.has("gait") else Rig.ground_offset(n,b.origin.y-m.p.y)
		e.cues=Rig.cues(b,m).duplicate(true)
		e.power=e.cues.q
		e.hit=e.cues.hit
		e.roll=e.cues.spin
	var support:float=22. if n==14 else (61.+e.lift if n==15 else 37.)
	if n!=14 and m.has("gait"):
		e.floor=m.gait.floor
		support=preload("res://game/world/warden_traversal.gd").SOLE[n]*m.gait.scale
		e.last_pose={}
		for id in Rig.group(n): e.last_pose[id]=Pose.capture(id,e)
	e.drop=clampf(e.floor-e.p.y-support,0.,68.)
	if n in Coda.BEATS and not e.quiet:Coda.bind(f.dive,b,e)


static func center(e:Dictionary,u:float)->Vector2:
	return e.p if e.quiet else Pose.path(e,u)


static func advance(f,e:Dictionary)->void:
	if e.quiet:return
	var u:float=e.age/e.life
	var n:int=e.code
	if n in Coda.BEATS and e.has("echo"):Coda.advance(f.dive,e,u)
	while e.phase<4:
		var k:int=e.phase
		var trigger:float=[.16,e.burst-.155,e.burst,.76][k]
		if u<trigger:return
		e.phase+=1
		if not Game.settings.get("motion",true):continue
		var d=f.dive
		var p:=center(e,trigger)
		if not FIELD.has_point(p-d.view.cam):continue
		if k==2:
			Voice.play(n,"impact",p,d.actor,-2. if n in GIANTS else -5.)
			d.view.quake(SHAKE[n])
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
	var special:bool=moving and n in Coda.BEATS and e.has("echo")
	if special:Coda.paint(c,p,u,layer,false)
	elif moving:Fx.paint(c,n,p,u,layer,false)
	else:Stage.halo(c,p,66.,e.tint,.22*(1.-u))
	if n==14:_skull(c,layer,p,u,moving)
	else:_resident(c,layer,p,u,moving)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	if special:Coda.paint(c,p,u,layer,true)
	elif moving:Fx.paint(c,n,p,u,layer,true)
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
	for no in Rig.group(n):
		var r:=Rig.skeleton(no,e.cues)
		var bones:=Rig.transforms(r,Pose.terminal(no,e,t),root)
		for skin in r.skins:
			var key:String=r.bones[skin.root].get_slice("_",0)
			var a:=_opacity(n,key,u) if moving else 1.-smoothstep(.13,.93,u)
			if a<.005:continue
			var wall:float=e.ground
			if n in [3,6,9,12] and key not in ["raft","shell"]:
				wall-=smoothstep(e.burst,.86,t)*(42. if n==9 else 31.)
			var shatter:=smoothstep(e.burst,.93,t) if n in [5,8,13,15] else 0.
			if n==16:shatter=smoothstep(.38,.73,t)
			if n==15 and key=="arm":shatter=0.
			var points:=Rig.deform(skin,bones)
			_sink(c,skin,points,Color(shade,a)*skin.tint,wall,n,p,shatter)


# Share the actual articulated surface with live play. Any triangle crossing
# the tide is cut in screen space, including its interpolated texture edge.
static func _sink(c:CanvasItem,skin:Rig.SurfaceMesh,points:PackedVector2Array,tint:Color,
		ground:float,n:int,center:Vector2,k:float)->void:
	var count:=12 if n==16 else 8
	var split:Array[Transform2D]=[]
	if k>.001:
		for i in count:
			var angle:=TAU*(i+.5)/count
			var push:=Vector2.from_angle(angle)*k*(31.+(i%3)*8.)+Vector2.DOWN*(43.*k*k)
			var rotation:=(1. if i%2 else -1.)*.76*k
			if n==16:
				# The dial folds inward before the hour stones scatter.
				var pull:=smoothstep(.0,.57,k)
				var spread:=smoothstep(.55,1.,k)
				rotation=-pull*2.7-spread*.8
				push=Vector2.from_angle(angle+rotation)*(sin(pull*PI)*11.+spread*105.)
				var size:=1.-.86*pull+.37*spread
				split.append(Transform2D(rotation,Vector2.ONE*size,0.,center+push).translated_local(-center))
				continue
			elif n==15:push+=Vector2.UP*sin(PI*k)*43.
			elif n==13:push.x*=1.9
			elif n==8:push*=Vector2(.74,1.6)
			split.append(Transform2D(rotation,center+push).translated_local(-center))
	var triangles:=PackedInt32Array()
	var xy:=PackedVector2Array()
	var uvs:=PackedVector2Array()
	var ids:=skin.indices
	var uv:=skin.uv
	# Unbroken surfaces can share their original vertex buffer.
	if split.is_empty():
		xy=points.duplicate()
		uvs=uv.duplicate()
	for i in range(0,ids.size(),3):
		var a:=points[ids[i]]
		var b:=points[ids[i+1]]
		var d:=points[ids[i+2]]
		var xf:=Transform2D.IDENTITY
		if not split.is_empty():
			var radial:=skin.rest[ids[i]]+skin.rest[ids[i+1]]+skin.rest[ids[i+2]]
			xf=split[posmod(floori(radial.angle()*count/TAU),count)]
			a=xf*a
			b=xf*b
			d=xf*d
		if minf(minf(a.y,b.y),d.y)>=ground:continue
		if maxf(maxf(a.y,b.y),d.y)<ground and split.is_empty():
			triangles.append(ids[i])
			triangles.append(ids[i+1])
			triangles.append(ids[i+2])
			continue
		var base:=xy.size()
		var prev:=d
		var before:=uv[ids[i+2]]
		for j in range(i,i+3):
			var p:=xf*points[ids[j]]
			var tex:=uv[ids[j]]
			if (prev.y<ground)!=(p.y<ground):
				var f:=(ground-prev.y)/(p.y-prev.y)
				xy.append(prev.lerp(p,f))
				uvs.append(before.lerp(tex,f))
			if p.y<ground:
				xy.append(p)
				uvs.append(tex)
			prev=p
			before=tex
		for j in range(base+2,xy.size()):
			triangles.append(base)
			triangles.append(j-1)
			triangles.append(j)
	Rig.submit(c,skin.texture,triangles,xy,uvs,tint)


static func _opacity(n:int,key:String,u:float)->float:
	if n==16:return 1.-smoothstep(.59,.78,u)
	if n==15 and key=="arm":return 1.-smoothstep(.68,.83,u)
	if n==11:return 1.-smoothstep(.51,.65,u)
	if n==14 or n in [9,15,16]:return 1.-smoothstep(.69,.88,u)
	if n==1 and key=="crown":return 1.-smoothstep(.56,.79,u)
	if n in [3,6,10,12,13] and key=="body":return 1.-smoothstep(.50,.68,u)
	if n==7:return 1.-smoothstep(.43,.79,u)
	return 1.-smoothstep(.57,.83,u)


static func _skull(c:CanvasItem,e:Dictionary,p:Vector2,u:float,moving:bool)->void:
	var root:Transform2D=e.bits[0]
	root.origin=p
	var t:=u if moving else 0.
	var jam:=Pose.arc(.04,.54,t)
	var crack:=smoothstep(.26,.52,t)
	var split:=smoothstep(.55,.86,t)
	root=root.rotated_local(.032*sin(77.*t)*jam-.38*jam+.63*split)
	var alpha:=_opacity(14,"",u) if moving else 1.-smoothstep(.13,.93,u)
	if alpha<=.005:return
	var ink:=Color(Color.WHITE.lerp(Color("97a5c6"),split),alpha)
	var r:=Rig.rig(14)
	var frame:float=e.spin+42*t*(1.-t*.51)
	var gap:float=e.jaw+.27*crack-.24*split
	var pressure:float=maxf(e.heat,jam)*(1.-split)
	var bones:=Wyrm.cranium_bones(root,gap,pressure,frame)
	# The detached screw follows its own arc and comes to rest against
	# the first rock below the head, retaining the exact impact angle.
	var drill:=r.bones.find("drill")
	var from:=bones[drill]*r.pivot[drill]
	var thrown:=smoothstep(.38,.77,t)
	var stop:=Vector2(p.x+e.face*71.,e.ground-9.)
	var end:=from.lerp(stop,thrown)+Vector2.UP*29.*Pose.arc(.38,.78,t)
	var roll:=root.x.angle_to(Vector2(e.face,-.035))*thrown
	bones[drill]=Transform2D(roll,end).translated_local(-from)*bones[drill]
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	for skin in r.skins:
		_sink(c,skin,Rig.deform(skin,bones),ink,e.ground,14,p,0.)
	if t>.37 and t<.60:Stage.spark(c,root*Vector2(103,-18),end,t,Color("6adaff"))
	if moving and u<.65:Stage.halo(c,root*Vector2(41,-11),21+jam*29,COPPER,1.-split)
