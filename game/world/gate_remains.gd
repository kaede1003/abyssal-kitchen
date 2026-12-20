extends RefCounted
## Only the last body is copied. Detached plates have independent, shorter
## lives. A death never animates a surviving creature or its collision data.
const Rig=preload("res://game/world/warden_rig.gd")
const Stage=preload("res://game/world/warden_stage.gd")
const Stroke=preload("res://game/world/gate_ceremony.gd")
const Sheet=preload("res://game/art/wyrm_sheet.gd")
const GOLD=Color("fff0b5")
const COPPER=Color("ff8d44")


static func snapshot(f,m:Dictionary,e:Dictionary)->void:
	var b=f.wyrm
	var no:int=e.variant
	e.face=b.face
	e.clock=f.dive.elapsed
	var resting:float=b.floor_y(f.dive)-m.p.y-37.0
	if no==0:
		e.spin=b.spin
		e.jaw=b.jaw
		# A roaming skull can be several tunnels away from the vault.
		# Find the local ledge without displacing a single block of rock.
		var cell:Vector2i=f.dive.tile_at(m.p)
		resting=64.0
		for j in 5:
			if f.dive.cave.solid(cell.x,cell.y+j):
				resting=(cell.y+j)*20.0-m.p.y-15
				break
	else:
		e.power=b.fraction if m.state=="charge" else 0.0
		e.hit=clampf(1.0-(m.window-m.timer)/.30,0,1) if m.state=="strike" else 0.0
		e.roll=0.0
		if no==2 and m.state=="strike":
			e.roll=b.face*TAU*sin(PI*clampf(1-m.timer/maxf(m.window,.01),0,1))
	e.drop=clampf(resting,0.0,68.0)


static func paint(c:CanvasItem,e:Dictionary,cam:Vector2,u:float)->void:
	var p:Vector2=e.p-cam
	var n:int=e.variant
	var moving:bool=Game.settings.get("motion",true)
	var a:=minf(1.0,u/.406)
	var offset:float=e.drop*a*a
	if moving:
		# First recoil, then one bounded rebound; timed to the second blast.
		offset-=sin(PI*a)*10
		offset-=7*sin(PI*clampf((u-.406)/.135,0,1))
		p.x-=e.face*9*smoothstep(0,.46,u)
	p.y+=offset
	Stroke.motif(c,14 if n==0 else n,p,u,true)
	if n==0:_skull(c,e,p,u,moving)
	else:_slump(c,e,p,u,moving)
	if u>.33 and moving:_release(c,p,n,e.tint,(u-.33)/.67)


static func _slump(c:CanvasItem,e:Dictionary,p:Vector2,u:float,moving:bool)->void:
	var n:int=e.variant
	var parts:=Rig._bake(n,e.id)
	var color:Color=e.tint
	var relax:=smoothstep(.05,.43,u)
	var tilt:=0.0
	if moving:
		tilt=e.face*(.06*sin(u*38)*(1-relax)-.23*relax)
		tilt+=e.roll*(1-relax)
	var scale:=1.19 if n in [7,8,10,13,16] else 1.12
	var collapse:=.21 if n in [1,4,7,12,15] else .115
	var root:=Transform2D(tilt,Vector2(-e.face*scale,scale*(1-relax*collapse)),0,p)
	var ember:=Color("695779").lerp(color,.31)
	var shade:=Color(1.6,1.29,1.1).lerp(Color.WHITE,smoothstep(0,.12,u)).lerp(ember,smoothstep(.15,.64,u))
	for entry in parts:
		var joint:Vector2=entry[1]
		var side:=1.0 if joint.x>=0 else -1.0
		var action:String=entry[2]
		var turn:=Rig._angle(action,side,e.clock,e.power,e.hit)*(1.0-relax)
		var shift:=Vector2.ZERO
		var fall:=relax if moving else 0.0
		match action:
			"jaw": turn+=.28*fall
			"neck","tail","raft": turn+=side*.46*fall
			"paw","claw","sickle": turn+=side*.65*fall
			"ear","antler","horn": turn+=side*.83*fall
			"wing","fin": turn+=side*(.82*fall+.26*sin(38*u)*(1.0-fall))*int(moving)
			"crown","canopy","furnace": shift.y=8*fall-6*sin(PI*fall)
			"twin": shift.x-=16*fall
			"iris": turn+=3*fall
		var xf:=root*Transform2D(turn,joint+shift)
		c.draw_set_transform_matrix(xf)
		var fade:=smoothstep(.38+.001*joint.y,.91,u)
		var origin:Vector2=-Rig.CENTER-joint
		if not moving or fade<.003:
			c.draw_texture(entry[0],origin,Color(shade,1-fade))
		else:
			# Erode strips from the toes upward. Offset and tint only the two
			# strips at the leading edge. Unburnt parts keep their joint pose.
			var cut:=int(ceil(112*(1-fade)))
			var top:=maxi(0,cut-12)
			if top>0:
				c.draw_texture_rect_region(entry[0],Rect2(origin,Vector2(128,top)),Rect2(0,0,128,top),shade)
			for y in range(top,cut,3):
				var glow:float=1-(cut-y)/12.0
				var dx:=roundf(cos(y*2.4+u*28)*glow*7)
				var l:=Color(shade.lerp(color,glow),1-glow*.84)
				c.draw_texture_rect_region(entry[0],Rect2(origin+Vector2(dx,y),Vector2(128,3)),Rect2(0,y,128,3),l)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _part(c:CanvasItem,key:String,xf:Transform2D,ink:Color)->void:
	var region:Array=Sheet.PARTS[key]
	c.draw_set_transform_matrix(xf)
	c.draw_texture_rect_region(Sheet.TEXTURE,region[1],region[0],ink)


static func _skull(c:CanvasItem,e:Dictionary,p:Vector2,u:float,moving:bool)->void:
	var root:Transform2D=e.bits[0]
	root.origin=p
	var fall:=smoothstep(.04,.51,u) if moving else 0.0
	root=root.rotated_local(.41*fall)
	var fade:=1-smoothstep(.46,.86,u)
	var ink:=Color(Color("514359").lerp(Color.WHITE,1-fall*.81),fade)
	_part(c,"feelerFar",root*Transform2D(.82*fall,Vector2(-27,-68)),ink)
	_part(c,"crags",root,ink)
	_part(c,"jaw",root*Transform2D(e.jaw+.62*fall,Vector2(1,42)),ink)
	_part(c,"skull",root,ink)
	_part(c,"vents",root,ink)
	_part(c,"heat",root,Color(1,1,1,1-smoothstep(.08,.51,u)))
	_part(c,"cheek",root*Transform2D(-.23*fall,Vector2(-3,2)),ink)
	_part(c,"cheekLow",root*Transform2D(.36*fall,Vector2(-2,-1)),ink)
	_part(c,"barrel",root*Transform2D(.17*fall,Vector2(112,-18)),ink)
	_part(c,"feeler",root*Transform2D(-1.04*fall,Vector2(8,-74)),ink)
	# The cutting head briefly freewheels. Its motor arc snaps before
	# the rest of the skull goes dark.
	var split:=smoothstep(.07,.67,u) if moving else 0.0
	var rotor:=root*Transform2D(split*2.33,Vector2(135+71*split,-18))
	rotor.origin.y-=sin(PI*split)*27
	var frame:=posmod(int(e.spin)+floori(19*fall),16)
	_part(c,"bit"+str(frame),rotor,ink)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	if u>.14 and u<.42 and moving:
		Stage.spark(c,root*Vector2(103,-18),rotor.origin,u,Color("6adaff"))
	if u<.58:
		Stage.halo(c,root*Vector2(41,-11),23,COPPER,1-u/.58)


static func _release(c:CanvasItem,p:Vector2,n:int,k:Color,u:float)->void:
	# Ash follows the erosion front. Sediment falls, spores rise and the
	# last sparks of each mechanical guardian peel away tangentially.
	var alpha:=smoothstep(0,.15,u)*(1-smoothstep(.57,1.0,u))
	if alpha<.01:return
	for j in 38:
		var v:=clampf(1.5*u-fposmod(j*.59,.61),0,1)
		if v<=0 or v>=1:continue
		var x:=cos(4.71*j+j*j*.15)
		var pos:=p+Vector2(x*(29+v*43),35-j%6*12)
		if n in [2,3,5,6,12]:pos.y+=42*v*v-49*v*(1-v)
		else:pos+=Vector2(sin(j+v*4)*15,-v*(42+j%9*7))
		var r:float=sin(PI*v)*(1.3+j%3)
		var ink:=Color(k if j%4 else GOLD,alpha)
		if n in [0,13,15,16]:
			c.draw_line(pos,pos+Vector2(r*2*x,r*3),ink,1)
		elif n in [8,10,11]:Stroke._facet(c,pos,pos+Vector2(3,-3)*r,r,ink)
		else:Stage.dot(c,pos,r*.71,ink)
