extends RefCounted
## Draw at the actual extremity of the posed creature. Only ejected debris
## crosses the foreground. Seams propagate from cells already struck.
const Stage=preload("res://game/world/warden_stage.gd")
const Rig=preload("res://game/world/warden_rig.gd")
const Pose=preload("res://game/world/warden_fracture_pose.gd")
const BONE:=["","tongue","neck","blade_l","toe_arm","jaw","jaw","whip_l","antler",
	"chin","wing_l","muzzle","oar","talon","","hammer","ruby"]
const TINT:=["ffffff","dbff61","ff985b","ffc448","ffa03e","9cfaff","63f1e3","dd97ff",
	"9df4ff","78caff","ff92e6","f8beff","9cf6ae","42dcff","ffd664","ff6630","ffd563"]


static func _edge(b,m:Dictionary,r:Dictionary,t:float,second:bool)->Vector2:
	if r.no==14:return b.tip
	var no:int=111 if r.no==11 and second else r.no
	var s:=Rig.cues(b,m)
	s.crush=r
	# Trail samples use the historical exposure, not the current blade.
	if s.has("take"):s.take.tick=1000.*(r.clock-r.hit)
	var sk:=Rig.skeleton(no,s)
	var bones:=Rig.solve(no,s,t,m.p,r.face)
	var name:String=BONE[r.no]
	if second:
		if no==3:name="blade_r"
		if no==15:name="anvil"
	var id:=sk.bones.find(name)
	var end:Vector2=sk.tip[id]
	if no in [3,8]:end=Pose.tip(sk,no,second,r.lift>.68)
	return bones[id]*end


static func _sweep(c:CanvasItem,b,m:Dictionary,r:Dictionary,cam:Vector2,t:float,
		tone:Color,far:bool,age:float,tip:Vector2)->void:
	if not Game.settings.get("motion",true) or age<-.13 or age>.19:return
	var past:=r.duplicate()
	var last:=tip
	var falloff:=1.-smoothstep(.033,.19,age)
	for j in range(1,8):
		var w:float=(1.-j/8.)*falloff
		past.clock=r.clock-j*.014
		var p:=_edge(b,m,past,t-j*.014,far)-cam
		if last.distance_squared_to(p)>.35:
			c.draw_line(last,p,Color(tone,.29*w),8.*w)
			c.draw_line(last,p,Color(tone,.91*w),3.7*w)
			c.draw_line(last,p,Color(Stage.LIGHT,w),1.43*w)
		last=p


static func _discharge(c:CanvasItem,n:int,a:Vector2,end:Vector2,t:float,age:float,tone:Color)->void:
	# These attacks send a physical wave out from jaw, prism or tentacle.
	# No endpoints or untravelled trajectory appear during anticipation.
	var fade:=1.-smoothstep(.014,.162,age)
	var u:=smoothstep(-.117,.0,age)
	var stop:=a.lerp(end,u)
	var start:=a.lerp(stop,smoothstep(.0,.144,age))
	if start.distance_squared_to(stop)<1.:return
	var dir:=start.direction_to(stop)
	var side:=dir.orthogonal()
	match n:
		7:
			Stage.spark(c,start,stop,t,Color(tone,fade))
			Stage.spark(c,start+side*3.,stop,t+.21,Color("a296ff",fade))
		1,6,9:
			for j in 3:
				var last:=start
				for k in range(1,11):
					var v:=k*.1
					var p:=start.lerp(stop,v)+side*float(j-1)*sin(9.*v+t*24.)*4.*sin(v*PI)
					c.draw_line(last,p,Color(tone,fade*.55),4.7)
					c.draw_line(last,p,Color(Stage.LIGHT,fade*.76),1.35)
					last=p
		5,10:
			for j in range(5):
				var point:=start.lerp(stop,1.-j*.19)+side*sin(j*2.+t*13.)*3.
				Stage.gem(c,point,3.6-j*.32,tone,t*5.+j)
				c.draw_line(point-dir*11.,point,Color(tone,.75*fade),1.56)
		15:
			for j in range(7):
				var u0:=float(j)/7.
				var chip:=start.lerp(stop,u0)+side*5.*sin(11.*u0+t*19.)*sin(u0*PI)
				c.draw_line(chip,chip+dir*7.,Color(tone,.74*fade),6.*fade)
				c.draw_line(chip,chip+dir*7.,Color("ffdf6d",fade),2.*fade)
		16:
			for j in 3:
				var p:=start.lerp(stop,1.-j*.28)
				c.draw_arc(p,6.+j*3.,dir.angle()-1.,dir.angle()+1.,14,Color(tone,fade),1.45)
		_:
			if age>=0.:
				c.draw_line(start,stop,Color(tone,.46*fade),5.8)
				c.draw_line(start,stop,Color(Stage.LIGHT,fade),1.24)
	Stage.halo(c,stop,11.,tone,.54*fade)


static func _chips(c:CanvasItem,r:Dictionary,cam:Vector2,tone:Color)->void:
	var outward:=Vector2(-r.dx,-r.dy)
	for piece in r.tiles:
		if piece[4]!=1:continue
		var age:float=r.clock-r.hit-piece[3]
		if age<0. or age>.255:continue
		var p:=Vector2(piece[0]*20+10,piece[1]*20+10)-cam
		var u:=age/.255
		var seed:float=piece[0]*6.174+piece[1]*11.73
		var tint:=Color("a6744f") if piece[2] not in ["crystal","ore","stone","icicle"] else Color("6796af")
		var dir:Vector2=outward.rotated(sin(seed)*1.25)
		var at:=p+dir*(14.+sin(seed*3.)*11.)*u+Vector2(0.,-28.*u+36.*u*u)
		var arm:=Vector2.from_angle(seed+u*signf(dir.x)*5.)*(4.4+sin(seed))*(1.-u*u)
		# At expiry the rotating chip contracts to a point. Use a fading
		# pixel below raster size, before the four vertices coincide.
		if arm.length_squared()<.36:
			Stage.dot(c,at,.53,Color(tint,arm.length()/.6))
			continue
		var h:=arm.orthogonal()
		var rock:=PackedVector2Array([at-arm,at+h*.88-arm*.43,at+arm,at-h*.6])
		c.draw_colored_polygon(rock,tint.darkened(.35))
		c.draw_colored_polygon(PackedVector2Array([rock[0],rock[1],rock[2]]),tint.lerp(tone,.24))
		c.draw_line(rock[1],rock[2],Color(Stage.LIGHT,1.-u),.84)
		if age<.088:Stage.halo(c,p,15.,tone,.41*(1.-age/.088))


static func _flash(c:CanvasItem,p:Vector2,tone:Color,age:float,angle:float)->void:
	var fade:=1.-smoothstep(.012,.181,age)
	if fade<.012:return
	Stage.halo(c,p,35.,tone,.88*fade)
	if not Game.settings.get("motion",true):return
	for j in 11:
		var dir:=Vector2.from_angle(j*TAU/11.+.16*sin(j*7.)+angle)
		var length:float=(17.+8.*cos(j*2.3))*(1.+age*3.)
		var tip:=p+dir*length
		var edge:=dir.orthogonal()*(1.+j%3*.5)*fade
		var origin:=p+dir*(length*.85*(1.-fade))
		c.draw_colored_polygon(PackedVector2Array([origin,origin+edge+dir*2.,tip,origin-edge+dir*2.]),Color(tone,fade))
		c.draw_line(origin,origin.lerp(tip,.63),Color(Stage.LIGHT,fade),1.18)
	Stage.glint(c,p,8.*fade,Stage.LIGHT)


static func draw(f,c:CanvasItem,cam:Vector2,t:float)->void:
	var field:bool=not f.free_guard.active.is_empty()
	var m:Dictionary=f.free_guard.active if field else f.guardian
	if not m.has("crush") or not Rect2(cam-Vector2(110.,100.),Vector2(700.,470.)).has_point(m.p):return
	var b=f.free_guard.body if field else f.wyrm
	var r:Dictionary=m.crush
	var tone:=Color(TINT[r.no])
	if Game.settings.get("motion",true):_chips(c,r,cam,tone)
	for i in (2 if r.follow>0. else 1):
		var age:float=r.clock-r.hit-r.follow*i
		if age<-.145 or age>.19:continue
		var tip:=_edge(b,m,r,t,i==1)-cam
		var at:=Pose.impact(r,i==1)-cam
		if r.no in [2,3,4,8,11,12,13,15]:_sweep(c,b,m,r,cam,t,tone,i==1,age,tip)
		if r.no not in [3,8] and (age<0. or r.spent&(1<<i)):
			_discharge(c,r.no,tip,at,t,age,tone)
		if age>=0. and age<.175 and r.spent&(1<<i):_flash(c,at,tone,age,Vector2(r.dx,r.dy).angle()+i)
