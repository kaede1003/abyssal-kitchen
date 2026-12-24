extends RefCounted
## Native field textures supply the characters and objects. The overlay uses
## a separate, thin foreground pass so the hose cannot hide a moving cue.
const Field=preload("res://game/field/artwork.gd")
const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")
const INK:=Color("0c1325")
const HONEY:=Color("ffcf74")
const WHITE:=Color("fff7df")
const LIME:=Color("71f7c5")
const TINT:=[Color("fada77"),Color("75ead5"),Color("eca264"),Color("ff95bb"),Color("ff7551"),Color("7ef6d6"),Color("8bdaff"),Color("c7b2ff")]
const MARKS:=["C002","A015","P012","C031","P147","D065","O022","A018"]
const WINDOW:=Rect2(-38,-38,556,346)


static func _halo(c:CanvasItem,p:Vector2,color:Color,span:=18.)->void:
	var r := span * 1.15
	c.draw_texture_rect(SOFT_GLOW, Rect2(p - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, Color(color.r, color.g, color.b, 0.42))


static func _dot(c:CanvasItem,p:Vector2,size:Vector2,col:Color)->void:
	c.draw_rect(Rect2((p-size*.5).round(),size),col)


static func _spark(c:CanvasItem,p:Vector2,tint:Color)->void:
	_dot(c,p,Vector2(4,1),tint)
	_dot(c,p,Vector2(1,5),tint)
	_dot(c,p,Vector2(1,1),WHITE)


static func _icon(c:CanvasItem,id:String,p:Vector2,w:float,angle:=0.,scale_x:=1.)->void:
	var tex:=Field.texture(id)
	if tex==null:return
	var span:=Vector2(w,w*tex.get_height()/tex.get_width())
	c.draw_set_transform(p,angle,Vector2(scale_x,1.))
	c.draw_texture_rect(tex,Rect2(-span*.5,span),false)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _stand(c:CanvasItem,p:Vector2,kind:int,color:Color)->void:
	var at:=p+Vector2(0,8)
	var plant:=kind in [0,3,5]
	var lower:=Color("32564d") if plant else Color("644047")
	var bark:=Color("73af73") if plant else Color("ac6750")
	for side:int in [-1,1]:
		var left:=at+Vector2(5*side,-1)
		_dot(c,left,Vector2(8,5),INK)
		_dot(c,left-Vector2(0,1),Vector2(6,3),lower)
		_dot(c,left+Vector2(side,-2),Vector2(4,1),bark)
		if plant:
			for k in 3:
				var pos:=at+Vector2(side*(4+k*2),-1-((k+kind)%3)*2)
				c.draw_line(at,pos,lower,2)
				c.draw_line(pos,pos+Vector2(side*3,-k),bark,1.5)
		else:
			_dot(c,left+Vector2(0,1),Vector2(1,1),color)
	_dot(c,at,Vector2(7,4),INK)
	_dot(c,at-Vector2(0,1),Vector2(5,1),color)


static func _crossing(events,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var at:Vector2i=events.cell(events.current)
	var reach:int=events.task.reach
	var direction:=signi(reach)
	var tint:Color=TINT[events.current.kind]
	var egg:bool=events.current.id=="cargo"
	var carrying:bool=egg and events.task.stage>0
	for i in range(absi(reach)+1):
		var cell:=at+Vector2i(i*direction,0)
		if not events._visible(d,cell):continue
		var pos:Vector2=(d.center_of(cell)-cam).round()
		if not WINDOW.has_point(pos):continue
		if d.cave.solid(cell.x,cell.y):
			_dot(c,pos+Vector2(0,7),Vector2(7,1),tint.darkened(.36))
			if sin(i-t*4.)>.4:_spark(c,pos+Vector2(direction*3,7),tint)
			continue
		# Transparent crystal over a dark lip. A glint races along the
		# unbroken ledge, reversing once the cargo has been retrieved.
		var edge:=pos+Vector2(0,11)
		_dot(c,edge,Vector2(20,3),INK)
		_dot(c,edge-Vector2.DOWN,Vector2(20,1),tint)
		_dot(c,edge+Vector2(0,1),Vector2(20,1),Color(tint,.43))
		for k in [-7,3]:
			var x:Vector2=edge+Vector2(k,0)
			if egg:
				var size:float=2.+posmod(i*7+k,4)
				_dot(c,x+Vector2(0,size*.5),Vector2(2,size),tint.darkened(.41))
				_dot(c,x+Vector2(0,1),Vector2(1,2),WHITE)
			else:
				_dot(c,x,Vector2(4,4),Color("8d5440"))
				_dot(c,x-Vector2(0,1),Vector2(4,1),HONEY)
		var drift:=direction*(-1 if carrying else 1)
		_dot(c,edge+Vector2((int(t*47)%20-10)*drift,-1),Vector2(4,1),WHITE)
		if i not in [0,absi(reach)]:continue
		if not egg and i==0:continue
		_stand(c,pos,events.current.kind,tint)
		_halo(c,pos,tint,16.+sin(t*4.))
		c.draw_arc(pos,9.,PI*.08,PI*.92,14,tint,1.3)
		if i>0 and not carrying:
			_icon(c,MARKS[events.current.kind],pos-Vector2(0,1.+sin(t*2)),16)
			_spark(c,pos-Vector2(0,13+sin(t*3.)),HONEY)
		elif i==0:_spark(c,pos-Vector2(0,4),tint)


static func paint(events,d,c:CanvasItem,cam:Vector2,t:float)->void:
	if events.task.has("reach"):_crossing(events,d,c,cam,t)
	for item:Dictionary in events.nodes:
		if item.done:continue
		var spot:=Vector2i(item.x,item.y)
		var p:Vector2=(d.center_of(spot)-cam).round()
		if not WINDOW.has_point(p) or not events._visible(d,spot):continue
		var kind:int=item.kind
		var tint:Color=TINT[kind]
		var active:bool=events.task.get("id","")==item.id
		if d.cave.solid(spot.x,spot.y):
			# Exposed ore-like pinpoints, never an object painted over stone.
			var phase:=sin(t*3+kind)
			_halo(c,p,tint,9.)
			for i in 4:
				var pos:=p+Vector2(2*i-3,2*(i%2)-1)
				_dot(c,pos,Vector2(2,1),tint.darkened(.27*i))
			if phase>.42:_spark(c,p-Vector2(3,1),tint)
			continue
		if active and kind in [0,6]:continue
		_halo(c,p,tint,19.+2*sin(t*2.7+kind))
		if d.cave.solid(spot.x,spot.y+1):
			_stand(c,p,kind,tint)
		elif kind in [1,2,4,7]:
			# A suspended relic hangs on its own orbit when the floor is cut.
			for side:int in [-1,1]:
				c.draw_arc(p,11.,(.61 if side>0 else 1.61)*PI,(1.37 if side>0 else 2.37)*PI,8,Color(tint,.68),.8)
		var drift:=sin(t*2.+kind)
		_icon(c,MARKS[kind],p-Vector2(0,1.6+drift),23 if kind in [0,3] else 18,.09*drift if kind in [0,5,6] else .025*drift)
		for i in 4:
			var f:=fposmod(t*.48+i*.25+kind,1.)
			var pos:=p+Vector2(sin(4.0*i+f*3)*10,8-21*f)
			_dot(c,pos,Vector2(1,1),Color(tint,sin(PI*f)))
		if not active:
			var mark:=p-Vector2(0,16+1.5*drift)
			_spark(c,mark,tint)


static func _dial(c:CanvasItem,p:Vector2,needle:float,goal:float,span:float)->void:
	# A brass survey watch with a raised bezel and a cool enamel face.
	c.draw_circle(p,13.6,INK)
	c.draw_circle(p,12.6,Color("7a4546"))
	c.draw_arc(p,12.1,3.1,5.85,20,HONEY,1.1)
	c.draw_arc(p,12.1,.13,2.65,20,Color("c88351"),.9)
	c.draw_circle(p,10.9,Color("11233c"))
	c.draw_circle(p,7.1,Color("20324b"))
	c.draw_arc(p,10.0,goal-span,goal+span,16,LIME,2.8)
	for i in 12:
		var radial:=Vector2.from_angle(i*TAU/12.)
		if i%3==0:
			c.draw_line(p+radial*6.1,p+radial*7.8,HONEY,.85)
		else:
			_dot(c,p+radial*7.5,Vector2.ONE,Color("b09975"))
	var aim:=Vector2.from_angle(needle)
	c.draw_line(p-aim*3,p+aim*10.3,INK,2.8)
	c.draw_line(p-aim*3,p+aim*10.3,HONEY,1.4)
	c.draw_circle(p,2.75,INK)
	c.draw_circle(p,1.95,HONEY)
	c.draw_circle(p,.84,WHITE)
	_dot(c,p-Vector2(7,10),Vector2(2,1),WHITE)


static func _meter(c:CanvasItem,p:Vector2,fill:float,tint:Color,forge:bool)->void:
	var left:=p-Vector2(16,2)
	var length:=roundf(32*fill)
	_dot(c,p,Vector2(36,8),INK)
	_dot(c,p,Vector2(41,5),INK)
	_dot(c,p,Vector2(34,6),Color("86503c"))
	_dot(c,p,Vector2(33,5),Color("281f34"))
	if length>0:
		c.draw_rect(Rect2(left,Vector2(length,4)),tint.darkened(.24))
		c.draw_rect(Rect2(left,Vector2(length,2)),tint)
		c.draw_rect(Rect2(left,Vector2(length,.8)),tint.lightened(.45))
	for side:int in [-1,1]:
		var knob:=p+Vector2(side*18.5,0)
		_dot(c,knob,Vector2(2,6),Color("9e5640"))
		_dot(c,knob,Vector2(3,3),HONEY)
		_dot(c,knob-Vector2(0,1),Vector2.ONE,WHITE)
	if forge:
		for mark:float in [.58,.88]:
			var edge:=left+Vector2(roundf(32*mark),2)
			_dot(c,edge,Vector2(2,8),INK)
			_dot(c,edge,Vector2(1,7),HONEY)
			_dot(c,edge-Vector2(0,3),Vector2(3,1),WHITE)
		if fill>=.58 and fill<=.88:_spark(c,p+Vector2(7,-6),WHITE)


static func _follower(d,c:CanvasItem,p:Vector2,t:float,bird:bool,tint:Color)->void:
	# Keep the companion delicately above and slightly behind the pilot, never crowding the head.
	var trail:=p-Vector2(clampf(d.vel.x*.04,-5.,5.)+float(d.facing)*5.5+2.2*sin(t*2.7),18.5+1.6*cos(t*3.4))
	var warm:=tint.lerp(HONEY,0.42)
	c.draw_dashed_line(p-Vector2(0,6),trail,Color(warm,0.34),.65,2.0)
	var pulse:=0.5+0.5*sin(t*3.2)
	var outer_r:=10.5+1.0*pulse
	var inner_r:=5.8+0.4*pulse
	c.draw_texture_rect(SOFT_GLOW,Rect2(trail-Vector2(outer_r,outer_r),Vector2(outer_r*2.0,outer_r*2.0)),false,Color(warm.r,warm.g,warm.b,0.28))
	c.draw_texture_rect(SOFT_GLOW,Rect2(trail-Vector2(inner_r,inner_r),Vector2(inner_r*2.0,inner_r*2.0)),false,Color(HONEY.r,HONEY.g,HONEY.b,0.24))
	_icon(c,"C002" if bird else "O022",trail,13.0 if bird else 10.0,.06*sin(t*3.6),d.facing if bird else 1)
	if bird:
		var glint:=trail+Vector2(5.5*d.facing,-0.5)
		c.draw_circle(glint,1.1,Color(HONEY,0.34+0.28*pulse))
		c.draw_circle(glint,0.55,Color(WHITE,0.88))
	else:
		for k in 2:
			var ang:=t*1.9+float(k)*PI
			var mp:=trail+Vector2(cos(ang)*6.2,sin(ang)*4.4)
			var tw:=0.5+0.5*sin(t*4.0+float(k)*2.3)
			c.draw_circle(mp,1.0,Color(warm,0.30*tw))
			c.draw_circle(mp,0.52,Color(WHITE,0.85*tw))


static func _shell_pips(c:CanvasItem,center:Vector2,left:int,total:int,grace:float,t:float,tint:Color)->void:
	if total<=0:return
	var step:=7.5
	var x0:=center.x-(float(total-1)*step)*0.5
	var pulse:=0.65+0.35*sin(t*22.0) if grace>0.0 else 1.0
	for i in total:
		var pt:=Vector2(x0+float(i)*step,center.y)
		var outer:=PackedVector2Array([pt+Vector2(0,-3.2),pt+Vector2(2.6,0),pt+Vector2(0,3.2),pt+Vector2(-2.6,0)])
		c.draw_colored_polygon(outer,INK)
		if i<left:
			var inner:=PackedVector2Array([pt+Vector2(0,-2.1),pt+Vector2(1.7,0),pt+Vector2(0,2.1),pt+Vector2(-1.7,0)])
			var col:=Color(tint.lightened(0.25),pulse) if grace>0.0 else tint
			c.draw_colored_polygon(inner,col)
			_dot(c,pt+Vector2(0,-0.6),Vector2(1,1),WHITE)
		else:
			var empty:=PackedVector2Array([pt+Vector2(0,-2.0),pt+Vector2(1.6,0),pt+Vector2(0,2.0),pt+Vector2(-1.6,0)])
			c.draw_colored_polygon(empty,Color("1e2738"))
			c.draw_polyline(PackedVector2Array([empty[0],empty[1],empty[2],empty[3],empty[0]]),Color(tint,0.35),0.7)


static func foreground(events,d,c:CanvasItem,cam:Vector2,t:float)->void:
	var task:Dictionary=events.task
	var item:Dictionary=events.current
	var tint:Color=TINT[item.kind]
	var here:Vector2=d.actor-cam
	var spot:=Vector2i(item.x,item.y)
	var p:Vector2=d.center_of(spot)-cam
	if task.has("reach"):
		var panel:Dictionary=events.signal_view(d,107 if item.id=="cargo" else 118)
		events.Paths.display(c,here,panel,t,tint)
		if item.id=="cargo" and not task.stage:return
		if item.id=="lens":
			for side in [-1,1]:
				var center:Vector2=here+Vector2(side*23,-30)
				var dial:int=task.a if side<0 else task.b
				_dial(c,center,(dial-1)*PI*.5,0. if item.native else -PI*.5,.29)
				if side==panel.aim.x:_spark(c,center-Vector2(0,16),tint)
			return
	if item.id in ["rescue","cargo"]:
		_follower(d,c,here,t,item.id=="rescue",tint)
		if item.id=="cargo":
			if task.has("shell"):
				_shell_pips(c,here-Vector2(0,39),int(task.get("shell",0)),int(task.get("shell_max",3)),float(task.get("grace",0.0)),t,tint)
			_meter(c,here-Vector2(0,32),clampf((p.y-here.y)/160.,0.,1.),tint,false)
		return
	if not WINDOW.has_point(p):return
	if item.id=="fossil":
		var at:Vector2i=events.fossil()
		if not events._visible(d,at):return
		var chip:Vector2=d.center_of(at)-cam
		_halo(c,chip,tint,12.)
		if d.cave.solid(at.x,at.y):
			for j in 3:
				var offset:=chip+Vector2(4*j-4,cos(j*PI)*1.8)
				c.draw_arc(offset,2.,PI*.8,PI*2,6,tint,1.35)
			_spark(c,chip+Vector2(-6,-3),WHITE)
		else:_icon(c,"P012",chip,15.)
		return
	if item.id=="jet":
		var coming_down:bool=item.native and task.stage==1
		var y:int=1 if coming_down else 2*(task.stage+1)
		var seed:=spot-Vector2i(0,y)
		if d.cave.solid(seed.x,seed.y) or not events._visible(d,seed):return
		var target:Vector2=d.center_of(seed)-cam
		var col:=HONEY if coming_down else LIME
		_halo(c,target,col,17.)
		_icon(c,"D065",target,14.,sin(t*4)*.16)
		for side:int in [-1,1]:
			c.draw_arc(target,10.,t*2+PI*.5*side,t*2+PI*.5*side+1.9,10,col,1.3)
		return
	if not events._visible(d,spot):return
	# Dials live just clear of the tether and always in front of its shadow.
	var gauge:=here+Vector2(26 if here.x<400 else -26,-23)
	match item.id:
		"tune":
			var seals:Array[Vector2i]=events.tune_seals(item)
			var lit:Array=task.get("seals",[0,0,0])
			var next_idx:=0
			for k in 3:
				if k>=lit.size() or int(lit[k])==0:
					next_idx=k
					break
			for i in seals.size():
				var sc:Vector2i=seals[i]
				var sp:Vector2=(d.center_of(sc)-cam).round()
				var active_seal:bool=(i<lit.size() and int(lit[i])!=0)
				# Glowing energy conduit linking each mechanism pedestal to the central Tide Bell
				if active_seal:
					c.draw_line(p,sp,Color(HONEY,.40),3.2,true)
					c.draw_line(p,sp,Color(LIME,.92),1.4,true)
				else:
					c.draw_dashed_line(p,sp,Color(tint,.52),1.2,3.0)
				if not WINDOW.has_point(sp):continue
				var pulse:=0.5+0.5*sin(t*4.2+float(i)*1.7)
				var is_next:bool=(not active_seal) and (not item.native or i==next_idx)
				_halo(c,sp,HONEY if active_seal else tint,17.0 if active_seal else (14.0 if is_next else 10.0))
				# Formal Hi-Bit Runed Stone Obelisk pedestal (dormant vs floating crystal activated)
				var ob_tex:Texture2D = preload("res://game/art/v23/props/obelisk_lit.png") if active_seal else preload("res://game/art/v23/props/obelisk_dim.png")
				var ob_h:=24.0 if active_seal else 18.0
				var ob_w:=ob_h*(float(ob_tex.get_width())/maxf(1.0,float(ob_tex.get_height())))
				var bob_y:=-1.0*pulse if active_seal else 0.0
				c.draw_texture_rect(ob_tex,Rect2(sp.x-ob_w*0.5,sp.y-ob_h*0.72+bob_y,ob_w,ob_h),false)
				# Harmonic pip indicators (1..3 dots) above each pedestal
				for pip in range(i+1):
					var px:=sp.x+(float(pip)-float(i)*0.5)*3.4
					c.draw_circle(Vector2(px,sp.y-ob_h*0.80),1.15,HONEY if active_seal else (WHITE if is_next else Color("7aa0b8")))
				if is_next:
					c.draw_arc(sp-Vector2(0,4.0),10.0+pulse*1.5,0.0,TAU,20,Color(HONEY,.55+.35*pulse),1.0,true)
					_spark(c,sp-Vector2(0,ob_h*0.92+pulse*1.5),HONEY)
			# 3 resonant progress pips & v2.3 Hi-Bit Tide Bell (strip_tide_bell_3seal.png)
			var lit_count := 0
			for i in 3:
				if i < lit.size() and int(lit[i]) != 0:
					lit_count += 1
			var bell_tex: Texture2D = preload("res://game/art/v23/props/strip_tide_bell_3seal.png")
			var bell_fr := clampi(lit_count * 2 - (0 if lit_count == 0 else 1), 0, 5)
			if lit_count == 3:
				bell_fr = 4 + posmod(floori(t * 4.0), 2)
			c.draw_texture_rect_region(bell_tex, Rect2(p - Vector2(18.0, 26.0), Vector2(36.0, 36.0)), Rect2(float(bell_fr) * 280.0, 0.0, 280.0, 280.0))
			for i in 3:
				var ok:bool=(i<lit.size() and int(lit[i])!=0)
				c.draw_circle(p+Vector2(6*i-6,-22),2.0,LIME if ok else Color("3a5268"))
				c.draw_arc(p+Vector2(6*i-6,-22),2.0,0.0,TAU,10,HONEY if ok else Color("7e9fb5"),.8,true)
		"lens":
			var goal:=0. if item.native else -PI*.5
			for side in [-1,1]:
				var at:=here+Vector2(side*23,-21)
				var dial:int=task.a if side<0 else task.b
				_dial(c,at,(dial-1)*PI*.5,goal,.29)
				if d.facing==side:_spark(c,at-Vector2(0,16),tint)
		"forge":
			_meter(c,here-Vector2(0,20),task.heat,tint,true)
			if task.heat>.7:_halo(c,p,tint,24.)
		"pollinate":
			var width:=maxf(.12,absf(sin(t*13)))*.54+.25
			var wing:=p+Vector2(cos(t*2)*14*(1-task.heat),-10-3*sin(4*t))
			_icon(c,"C075",wing,18,.15*sin(t*4),width)
			_meter(c,here-Vector2(0,28),task.heat,tint,false)
