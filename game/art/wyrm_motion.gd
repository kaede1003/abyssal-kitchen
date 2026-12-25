extends RefCounted
## The six organs keep the simulation's bone positions, even mid-breach.
## The large plates, paired running claws and tail blades are a second rig
## resting on those bones. Their sockets never become extra hit targets.
const COLLAR = preload("res://game/art/keepers/B014b.png")
const BARB = preload("res://game/art/keepers/B014c.png")
const Sheet = preload("res://game/art/wyrm_sheet.gd")
const INK:=Color("140f25")
const METAL:=Color("3d4565")
const SPARK:=Color("ffeab5")
const BLUE:=Color("82f0f2")
const COPPER:=Color("e8793f")
const PALETTES:=[Color("ffe0b2"),Color("f6a077"),Color("ffd0ae"),Color("a3bcff"),Color("bea7ec"),Color("a8ddea")]
# Angular offset, crest height and side fin length change along the body.
const MANTLE:=[1.06,1.0,.95,.91,.83,.71]


# One locomotion loop, measured in turns. Loaded stroke, free recovery,
# reach and catch are keyed separately on opposing limbs. Angular travel,
# dorsal lift and fore/aft slide are local to each vertebra, never to the
# vulnerable sockets that move along the actual excavated track.
const PAW:=[Vector2(14,22),Vector2(7,23),Vector2(0,23),Vector2(-7,23),
	Vector2(-14,22),Vector2(-16,16),Vector2(-3,9),Vector2(13,14)]
const FLEX:=[Vector3(-.12,1.1,1.6),Vector3(-.21,2.,.2),Vector3(-.14,1.5,-1.2),
	Vector3(.04,.35,-2.2),Vector3(.19,-1.2,-1.8),Vector3(.24,-2.7,-.8),
	Vector3(.06,-2.1,.9),Vector3(-.04,-.6,2.)]


static func paw(phase:float,plate:int,index:int,near:bool)->Vector2:
	var step:=8.*fposmod(phase-.214*plate-.06*index+(.0 if near else .5),1.)
	var k:=floori(step)
	return PAW[k].cubic_interpolate(PAW[(k+1)%8],PAW[(k+7)%8],PAW[(k+2)%8],step-k)


static func flexion(phase:float,cell:int)->Vector3:
	var step:=8.*fposmod(phase-.054*cell,1.)
	var k:=floori(step)
	return FLEX[k].cubic_interpolate(FLEX[(k+1)%8],FLEX[(k+7)%8],FLEX[(k+2)%8],step-k)


static func joint(a:Vector2,b:Vector2,l1:float,l2:float,side:float)->Vector2:
	var reach:=clampf(a.distance_to(b),absf(l1-l2)+.001,l1+l2-.001)
	var axis:=a.direction_to(b)
	var tangent:=(l1*l1+reach*reach-l2*l2)/(2.0*reach)
	return a+axis*tangent+axis.orthogonal()*sqrt(maxf(0.0,l1*l1-tangent*tangent))*side


static func stride(plate:int,index:int,clock:float,near:bool,sprint:float)->Vector2:
	# Each stroke plants, extends, folds under the belly, then reaches.
	# Opposing pairs differ by half a cycle, with a wave down the spine.
	var step:=clock*9.1-plate*1.54-index*.54+(0.0 if near else PI)
	var sway:=sin(step)
	var reach:=maxf(0,cos(step))
	var fold:=1.0-.48*sprint
	var x:=(-1.0+13*sway)*fold-10*sprint
	var y:=(22.0+cos(plate*1.6)*1.4-7.6*reach)*fold
	return Vector2(x,y)


static func _part(c:CanvasItem,name:String,tx:Transform2D,color:Color)->void:
	var v:Array=Sheet.PARTS[name]
	c.draw_set_transform_matrix(tx)
	c.draw_texture_rect_region(Sheet.TEXTURE,v[1],v[0],color)


static func _hinge(c:CanvasItem,name:String,base:Transform2D,a:Vector2,b:Vector2,ref:Vector2,width:float,col:Color)->void:
	var yaw:=(b-a).angle()-ref.angle()
	var scale:=a.distance_to(b)/ref.length()
	_part(c,name,base*Transform2D(yaw,Vector2(width,scale),0,a),col)


static func _claw(c:CanvasItem,base:Transform2D,plate:int,index:int,t:float,near:bool,sprint:float,col:Color,phase:float=-1.)->void:
	var span:=1.08-index*.16-.1*plate/5
	var socket:=Vector2(0,5)
	var reach:=paw(phase,plate,index,near) if phase>=0. else stride(plate,index,t,near,sprint)
	var toe:=socket+reach*span
	var knee:=joint(socket,toe,14.7*span,14.8*span,1.0)
	var coating:=col if near else col*Color("958caf")
	var w:float=(.27 if near else .21)*span
	_hinge(c,"femur",base,socket,knee,Vector2(-12,34),w,coating)
	_hinge(c,"fang",base,knee,toe,Vector2(39,34),w,coating)
	c.draw_set_transform_matrix(base)
	const Stage = preload("res://game/world/warden_stage.gd")
	Stage.draw_sprite(c, Stage.VFX_DIR + "boss_reactor_node_dim.png", knee, Vector2.ONE * 4.4, 0.0, COPPER * coating)
	Stage.halo(c, knee, 3.0, SPARK * coating, 0.45)


static func _bone(w,j:int,camera:Transform2D)->Transform2D:
	var here:Vector2=w.spine[j].origin
	var axis:Vector2=w.spine[j].x.normalized()
	# Use a centred tangent except at a severed link. Do not bridge the
	# temporary physical gap left by a broken group.
	if j+1<w.spine.size():
		var step:Vector2=here-w.spine[j+1].origin
		if step.length_squared()<784.0 and step.dot(axis)>0.0:
			axis=axis.slerp(step.normalized(),.5)
	return camera*Transform2D(axis,Vector2(-axis.y,axis.x),here)


static func _plate_scale(owner:int,i:int,n:int)->float:
	var taper:=1.0-smoothstep(0.0,1.0,clampf((i-n+4.0)/4,0.0,1.0))*.31
	return MANTLE[owner]*taper


static func _viable(w,j:int)->bool:
	return w._disabled[j]==0 and w._current.plates[w.owners[j]]>0


static func _tail(c:CanvasItem,base:Transform2D,t:float,col:Color,phase:float=-1.)->void:
	# The barbed tail follows the last intact vertebra, including after a break.
	var turn:=.15*sin(t*4.3) if phase<0. else flexion(phase,24).x*1.36
	var socket := base * Transform2D(turn,Vector2(-1,1),0.,Vector2(-1,0))
	c.draw_set_transform_matrix(socket)
	c.draw_texture_rect(BARB,Rect2(-6,-10,32,21),false,col)


## The pressure wave runs from the rear brace towards the drill. On
## release the recoil travels back down the collars. Keep the gameplay
## chain and weak points fixed and hinge the armour around each socket.
static func stroke(m:Dictionary,plate:int)->Vector2:
	var age:=0.
	if m.has("crush"):
		age=m.crush.clock-m.crush.hit
	elif m.state=="charge":age=-float(m.timer)
	elif m.state=="strike":
		var span:float=m.duration if m.get("pattern","") in ["bore","fault"] else (.3 if m.has("field_boss") else .26)
		age=maxf(0.,span-float(m.timer))
	else:return Vector2.ZERO
	var drag:=plate*.018
	var load:=smoothstep(-.51-drag,-.146-drag,age)*(1.-smoothstep(-.105+drag,.018+drag,age))
	var lift:=smoothstep(-.1+drag,.001+drag,age)*(1.-smoothstep(.028+drag,.169+drag,age))
	return Vector2(load,lift)


static func paint(w,c:CanvasItem,camera:Transform2D,t:float)->void:
	var m:Dictionary=w._current
	var cycle:float=m.get("glide_phase",-1.)
	var bends:=PackedVector3Array()
	var strokes:=PackedVector2Array()
	for k in MANTLE.size():strokes.append(stroke(m,k))
	var count:int=w.spine.size()
	var pose:Array[Transform2D]=[]
	var shades:Array[Color]=[]
	for j in count:
		var owner:int=w.owners[j]
		var frame:=_bone(w,j,camera)
		var condition:=float(m.plates[owner])/maxf(1.0,m.plate_hp)
		var wash:Color=PALETTES[owner]
		var color:Color=w._ink*Color.WHITE.lerp(wash,.42).lerp(Color("ff704c"),.65*(1-condition))
		if m.flares[owner]>.0:color=Color(1.66,1.38,1.21)
		var beat:=strokes[owner]
		var twist:=flexion(cycle,owner*4+j%4) if cycle>=0. else Vector3.ZERO
		bends.append(twist)
		if cycle>=0.:
			if j%4!=1:frame.origin+=frame.x*twist.z+frame.y*twist.y
			frame=frame.rotated_local(twist.x*.51)
		elif j%4!=1:
			# Flexion only on the soft parts between targetable sockets.
			frame.origin+=frame.y*(1.65*sin(t*4.8-j*.62)*(1.-beat.y*.7)+1.6*beat.x-2.5*beat.y)
		frame=frame.rotated_local(.095*beat.x-.116*beat.y)
		pose.append(frame)
		shades.append(color)
	for j in range(count-1,-1,-1):
		if not _viable(w,j):continue
		var owner:int=w.owners[j]
		var axis:=pose[j]
		if j%2==0:
			_claw(c,axis,owner,j%4,t,false,.27*strokes[owner].x+strokes[owner].y,shades[j],cycle)
		if j==count-1:_tail(c,axis,t,shades[j],cycle)
		c.draw_set_transform_matrix(camera)
		# Armored riveted collar overlap + faint molten core vent glow between consecutive segments.
		if j>0 and _viable(w,j-1):
			var a:Vector2=w.spine[j].origin
			var b:Vector2=w.spine[j-1].origin
			if a.distance_squared_to(b)<784.0:
				const Stage = preload("res://game/world/warden_stage.gd")
				var mid := (a + b) * 0.5
				var link_ang := (b - a).angle()
				var link_sz := maxf(18.0, a.distance_to(b) * 1.18)
				var glow_pulse: float = 0.28 + 0.16 * sin(t * 6.0 - j * 0.8) + 0.32 * float(w.heat)
				Stage.halo(c, mid, link_sz * 0.58, COPPER, clampf(glow_pulse, 0.12, 0.85))
				var collar_xf := camera * Transform2D(link_ang, Vector2(-1.0, 1.0), 0.0, mid)
				c.draw_set_transform_matrix(collar_xf)
				c.draw_texture_rect(COLLAR, Rect2(-link_sz * 0.5, -13.0, link_sz, 26.0), false, shades[j].darkened(0.28))
				c.draw_set_transform_matrix(Transform2D.IDENTITY)
	for j in range(count-1,-1,-1):
		if not _viable(w,j):continue
		var k:int=w.owners[j]
		var axis:=pose[j]
		var scale:=_plate_scale(k,j,count)
		var ripple:=sin(t*5.7-1.66*k-.42*(j%4)) if cycle<0. else bends[j].y*.36
		var depth:=maxf(.196,.277*scale+.017*ripple)
		var ring:=axis*Transform2D(.035*ripple,Vector2(.27,depth),0,Vector2.ZERO)
		_part(c,"trunk",ring,shades[j].darkened(.19))
		if j%4==3 or j%4==0:
			_part(c,"heatrib",ring,Color(shades[j],.3+.5*w.heat+.16*ripple))
		if j%2==0:
			_claw(c,axis,k,j%4,t,true,.34*strokes[k].x+.92*strokes[k].y,shades[j],cycle)
	for j in range(count-1,-1,-1):
		if not _viable(w,j):continue
		var k:int=w.owners[j]
		var slot:=j%4
		var axis:=pose[j]
		var scale:=_plate_scale(k,j,count)
		var phase:=t*5.7-k*1.66-slot*.42
		var wave:=sin(phase)
		var flex:=.19*strokes[k].x-.24*strokes[k].y
		var lift:float=w.heat*(.8+.2*cos(phase))+strokes[k].x+1.55*strokes[k].y
		if cycle>=0.:
			wave=bends[j].y*.38
			flex=bends[j].x
			lift=.86-wave*1.52
		var tint:=shades[j]
		if slot == 1 or slot == 3:
			var size := (35. if slot == 1 else 25.) * scale
			var pivot: Vector2 = camera*w.vents[j/4] if slot == 1 else axis.origin
			var shield := Transform2D(axis.x.angle()+.05*wave+flex,Vector2(-1.,1.),0.,pivot)
			c.draw_set_transform_matrix(shield)
			c.draw_texture_rect(COLLAR,Rect2(-size*.50,-size*.34-1.5*lift,size,size*.87),false,
				tint if slot == 1 else tint.darkened(.23))
		else:
			var collar:=axis*Transform2D(.065*wave,Vector2(.21,.14*scale),0,Vector2(0,-2.*lift))
			_part(c,"cap2",collar,tint.darkened(.24))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
