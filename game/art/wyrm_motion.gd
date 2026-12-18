extends RefCounted
## The six organs keep the simulation's bone positions, even mid-breach.
## The large plates, paired running claws and tail blades are a second rig
## resting on those bones. Their sockets never become extra hit targets.
const Sheet = preload("res://game/art/wyrm_sheet.gd")
const INK:=Color("140f25")
const METAL:=Color("3d4565")
const SPARK:=Color("ffeab5")
const BLUE:=Color("82f0f2")
const COPPER:=Color("e8793f")
const PALETTES:=[Color("ffe0b2"),Color("f6a077"),Color("ffd0ae"),Color("a3bcff"),Color("bea7ec"),Color("a8ddea")]
# Angular offset, crest height and side fin length change along the body.
const MANTLE:=[1.06,1.0,.95,.91,.83,.71]
const CREST:=[1.17,.72,.92,.45,.66,.34]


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


static func _claw(c:CanvasItem,base:Transform2D,plate:int,index:int,t:float,near:bool,sprint:float,col:Color)->void:
	var span:=1.08-index*.16-.1*plate/5
	var socket:=Vector2(0,5)
	var toe:=socket+stride(plate,index,t,near,sprint)*span
	var knee:=joint(socket,toe,14.7*span,14.8*span,1.0)
	var coating:=col if near else col*Color("958caf")
	var w:float=(.27 if near else .21)*span
	_hinge(c,"femur",base,socket,knee,Vector2(-12,34),w,coating)
	_hinge(c,"fang",base,knee,toe,Vector2(39,34),w,coating)
	c.draw_set_transform_matrix(base)
	c.draw_circle(knee,1.9,INK)
	c.draw_circle(knee,1.3,COPPER*coating)
	c.draw_rect(Rect2(knee-Vector2(.6,.6),Vector2.ONE),SPARK*coating)
	c.draw_line(knee.lerp(toe,.45),toe,SPARK*coating,.62)


static func _bone(w,j:int,camera:Transform2D)->Transform2D:
	var here:Vector2=w.spine[j].origin
	var axis:Vector2=w.spine[j].x.normalized()
	# Use a centred tangent except at a severed link. Do not bridge the
	# temporary physical gap left by a broken group.
	if j+1<w.spine.size():
		var step:Vector2=here-w.spine[j+1].origin
		if step.length_squared()<324 and step.dot(axis)>0.0:
			axis=axis.slerp(step.normalized(),.5)
	return camera*Transform2D(axis,Vector2(-axis.y,axis.x),here)


static func _plate_scale(owner:int,i:int,n:int)->float:
	var taper:=1.0-smoothstep(0.0,1.0,clampf((i-n+4.0)/4,0.0,1.0))*.31
	return MANTLE[owner]*taper


static func _viable(w,j:int)->bool:
	return w._disabled[j]==0 and w._current.plates[w.owners[j]]>0


static func _tail(c:CanvasItem,base:Transform2D,t:float,col:Color)->void:
	# A forked tail opens behind the last remaining shield.
	for side in [-1,1]:
		var pivot:=base*Transform2D(PI+side*(.32+.13*sin(t*5.2)),Vector2(.36,.31*side),0,Vector2(-1,0))
		_part(c,"fang",pivot,col)
	_part(c,"cheekLow",base*Transform2D(-.16,Vector2(.16,.135),0,Vector2.ZERO),col)


static func paint(w,c:CanvasItem,camera:Transform2D,t:float)->void:
	var m:Dictionary=w._current
	var thrust:=1.0 if m.state=="strike" else .48*float(w.heat)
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
		if j%4!=1:
			# Flexion only on the soft parts between targetable sockets.
			frame.origin+=frame.y*(1.65*sin(t*4.8-j*.62)*(1.0-thrust*.7))
		pose.append(frame)
		shades.append(color)
	for j in range(count-1,-1,-1):
		if not _viable(w,j):continue
		var owner:int=w.owners[j]
		var axis:=pose[j]
		if j%2==0:
			_claw(c,axis,owner,j%4,t,false,thrust,shades[j])
		if j==count-1:_tail(c,axis,t,shades[j])
		if j%4==1 and owner in [0,2,5]:
			# The shell starts with short crown spurs, opens into a fan of
			# copper sail fins at the thorax and ends in a cool tail fin.
			c.draw_set_transform_matrix(axis)
			for f:int in [0,1,2]:
				var length:float=[18.0,0.0,27.0,0.0,0.0,22.0][owner]
				var fish:=Vector2(-7-f*4.0,-length+f*5).rotated(.13*sin(t*3.7-j*.26-f*.48)+.26*thrust)
				var root:=Vector2(3.0-f*5,-4)
				var base:=root+Vector2(-10,-2)
				var peak:=root+fish
				var edge:=root.lerp(peak,.58)+Vector2(-1.5,1)
				var pigment:=COPPER if owner<5 else BLUE
				c.draw_colored_polygon(PackedVector2Array([base,root,peak]),METAL)
				c.draw_colored_polygon(PackedVector2Array([base,edge,peak]),pigment.darkened(.52))
				var lines:=PackedVector2Array([root,peak,base])
				c.draw_polyline(lines,INK,2.25)
				c.draw_line(edge,peak,pigment,1.1)
				c.draw_line(peak,peak.lerp(base,.24),SPARK,.7)
		c.draw_set_transform_matrix(camera)
		# The soft inner wall bends continuously through the sample points.
		if j>0 and _viable(w,j-1):
			var a:Vector2=w.spine[j].origin
			var b:Vector2=w.spine[j-1].origin
			if a.distance_squared_to(b)<324.0:
				c.draw_line(a,b,INK,18)
				c.draw_line(a,b,METAL,14)
	for j in range(count-1,-1,-1):
		if not _viable(w,j):continue
		var k:int=w.owners[j]
		var axis:=pose[j]
		var scale:=_plate_scale(k,j,count)
		var ripple:=sin(t*5.7-1.66*k-.42*(j%4))
		var depth:=maxf(.196,.277*scale+.017*ripple)
		var ring:=axis*Transform2D(.035*ripple,Vector2(.27,depth),0,Vector2.ZERO)
		_part(c,"trunk",ring,shades[j].darkened(.19))
		if j%4==3 or j%4==0:
			_part(c,"heatrib",ring,Color(shades[j],.3+.5*w.heat+.16*ripple))
		if j%2==0:
			_claw(c,axis,k,j%4,t,true,thrust,shades[j])
	for j in range(count-1,-1,-1):
		if not _viable(w,j):continue
		var k:int=w.owners[j]
		var slot:=j%4
		var axis:=pose[j]
		var scale:=_plate_scale(k,j,count)
		var phase:=t*5.7-k*1.66-slot*.42
		var wave:=sin(phase)
		var lift:float=w.heat*(.8+.2*cos(phase))
		var tint:=shades[j]
		match slot:
			0:
				# Large shoulder plates stagger with short abdominal scales.
				var collar:=axis*Transform2D(.09*wave, Vector2(.29,.18*scale),0,Vector2(0,-1.5*lift))
				_part(c,"cap2",collar,tint.darkened(.14))
			1:
				var angle:=.06*wave-.12*lift
				var rise:float=.232*scale+.05*CREST[k]
				var shield:=axis*Transform2D(angle,Vector2(.38,rise),0,Vector2(0,-3*lift))
				_part(c,"cap1" if k in [0,2,4] else "cap0",shield,tint)
				_part(c,"liner",shield,Color(tint,.32+.68*lift))
				# This socket remains exactly on the collision joint.
				_part(c,"pivot",Transform2D(.25*wave,Vector2(.31,.31),0,camera*w.vents[j/4]),tint)
			2:
				var fin:=axis*Transform2D(.04*wave+.13*lift,Vector2(.165,.155*scale),0,Vector2(1,-4*scale))
				_part(c,"cheekLow",fin,tint)
			3:
				c.draw_set_transform_matrix(axis)
				for n in 3:
					var y:float=-6.0+n*3.6*scale+wave
					var a:=Vector2(-4,y-1)
					var b:=Vector2(3.5,y+1)
					c.draw_line(a,b,INK,2.2)
					c.draw_line(a,b,COPPER.lerp(BLUE,w.heat),1)
				if k==0 or k==3:
					var plume:=axis*Transform2D(-.4+.17*wave,Vector2(-.17,.16),0,Vector2(1,-8))
					_part(c,"feeler",plume,tint)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
