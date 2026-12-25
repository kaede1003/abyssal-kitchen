extends RefCounted
## Native field textures supply the characters and objects. The overlay uses
## a separate, thin foreground pass so the hose cannot hide a moving cue.
const Field=preload("res://game/field/artwork.gd")
const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")
const TEX_DIAL_FACE := "res://game/art/v23/mechanisms/event_star_dial_face.png"
const TEX_DIAL_NEEDLE := "res://game/art/v23/mechanisms/event_star_dial_needle.png"
const TEX_DIAL_ZONE := "res://game/art/v23/mechanisms/event_star_dial_zone.png"
const TEX_GAUGE_FRAME := "res://game/art/v23/mechanisms/event_gauge_frame.png"
const TEX_PEDESTAL := "res://game/art/v23/mechanisms/event_pedestal_stand.png"
const TEX_SHOCK_RING := "res://game/art/v23/vfx/vfx_shockwave_ring.png"
const TEX_ORB_GLOW := "res://game/art/v23/vfx/vfx_loot_orb_glow.png"
const TEX_BEAM_SEG := "res://game/art/v23/mechanisms/s3_beam_seg.png"
const INK:=Color("0c1325")
const HONEY:=Color("ffcf74")
const WHITE:=Color("fff7df")
const LIME:=Color("71f7c5")
const TINT:=[Color("fada77"),Color("75ead5"),Color("eca264"),Color("ff95bb"),Color("ff7551"),Color("7ef6d6"),Color("8bdaff"),Color("c7b2ff")]
const MARKS:=["C002","A015","P012","C031","P147","D065","O022","A018"]
const WINDOW:=Rect2(-38,-38,556,346)
static var _tex_cache:Dictionary={}


static func _tex(path:String)->Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var loaded:Texture2D=null
	if ResourceLoader.exists(path,"Texture2D") and (OS.has_feature("standalone") or FileAccess.file_exists(path+".import")):
		var res=load(path)
		if res is Texture2D:
			loaded=res
	if loaded==null:
		var abs_path:=ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img:=Image.load_from_file(abs_path)
			if img!=null and not img.is_empty():
				loaded=ImageTexture.create_from_image(img)
	_tex_cache[path]=loaded
	return loaded


static func _draw_centered(c:CanvasItem,path:String,center:Vector2,height:float,tint:=Color.WHITE,rot:=0.0,scale_xy:=Vector2.ONE)->void:
	var tex:=_tex(path)
	if tex==null or height<=0.1 or tint.a<=0.005:return
	var w:=height*float(tex.get_width())/maxf(1.0,float(tex.get_height()))
	c.draw_set_transform(center,rot,scale_xy)
	c.draw_texture_rect(tex,Rect2(-w*0.5,-height*0.5,w,height),false,tint)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _draw_strip(c:CanvasItem,path:String,a:Vector2,b:Vector2,thickness:float,tint:=Color.WHITE)->void:
	var delta:=b-a
	var dist:=delta.length()
	if dist<1.0 or thickness<=0.1 or tint.a<=0.005:return
	var tex:=_tex(path)
	if tex==null:return
	var tw:=float(tex.get_width())
	var th:=float(tex.get_height())
	if tw<=1.0 or th<=1.0:return
	var seg_len:=thickness*tw/th
	if seg_len<=1.0:return
	c.draw_set_transform(a,delta.angle(),Vector2.ONE)
	var pos:=0.0
	var guard:=0
	var max_segs:=clampi(ceili(dist/seg_len)+8,64,256)
	while pos<dist-0.05 and guard<max_segs:
		guard+=1
		var step:=minf(dist-pos,seg_len)
		var overlap:=1.5 if pos+step<dist-0.05 else 0.0
		var draw_step:=step+overlap
		var src_w:=clampf((draw_step/seg_len)*tw,0.5,tw)
		c.draw_texture_rect_region(tex,Rect2(pos,-thickness*0.5,draw_step,thickness),Rect2(0.0,0.0,src_w,th),tint)
		pos+=step
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _halo(c:CanvasItem,p:Vector2,color:Color,span:=18.)->void:
	var r := span * 1.15
	c.draw_texture_rect(SOFT_GLOW, Rect2(p - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, Color(color.r, color.g, color.b, 0.42))


static func _dot(c:CanvasItem,p:Vector2,size:Vector2,col:Color)->void:
	var tex:=_tex(TEX_ORB_GLOW)
	if tex==null:return
	var pad:=Vector2(maxf(size.x,2.0),maxf(size.y,2.0))
	c.draw_texture_rect(tex,Rect2((p-pad*0.5).round(),pad),false,col)


static func _spark(c:CanvasItem,p:Vector2,tint:Color)->void:
	_draw_centered(c,TEX_ORB_GLOW,p,9.0,tint.lerp(WHITE,0.45),0.0)


static func _icon(c:CanvasItem,id:String,p:Vector2,w:float,angle:=0.,scale_x:=1.)->void:
	var tex:=Field.texture(id)
	if tex==null:return
	var span:=Vector2(w,w*tex.get_height()/tex.get_width())
	c.draw_set_transform(p,angle,Vector2(scale_x,1.))
	c.draw_texture_rect(tex,Rect2(-span*.5,span),false)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _stand(c:CanvasItem,p:Vector2,kind:int,color:Color)->void:
	# event_pedestal_stand.png stone plinth sits across y=0.45..0.98 of its 128x128 canvas.
	var plant:=kind in [0,3,5]
	var tint:=Color(0.86,0.98,0.86) if plant else Color(1.0,0.95,0.90)
	var h:=26.0
	var tex:=_tex(TEX_PEDESTAL)
	if tex!=null:
		var w:=h*float(tex.get_width())/maxf(1.0,float(tex.get_height()))
		var top_y:=p.y+5.0-h*0.45
		c.draw_texture_rect(tex,Rect2(p.x-w*0.5,top_y,w,h),false,tint)
	_draw_centered(c,TEX_ORB_GLOW,p+Vector2(0,9.0),6.5,Color(color.r,color.g,color.b,0.58),0.0)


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
			_draw_centered(c,TEX_ORB_GLOW,pos+Vector2(0,7),6.0,Color(tint.r,tint.g,tint.b,0.46),0.0)
			if sin(i-t*4.)>.4:_spark(c,pos+Vector2(direction*3,7),tint)
			continue
		# Textured energy-stone bridge lip + traveling luminous orb cue.
		var edge:=pos+Vector2(0,10.5)
		_draw_strip(c,TEX_BEAM_SEG,edge-Vector2(10.0,0.0),edge+Vector2(10.0,0.0),4.6,Color(tint.r,tint.g,tint.b,0.80))
		var drift:=direction*(-1 if carrying else 1)
		var glint_x:=(fposmod(t*42.0+float(i)*7.0,20.0)-10.0)*float(drift)
		_draw_centered(c,TEX_ORB_GLOW,edge+Vector2(glint_x,-0.5),6.5,WHITE,0.0)
		if i not in [0,absi(reach)]:continue
		if not egg and i==0:continue
		_stand(c,pos,events.current.kind,tint)
		_halo(c,pos,tint,16.+sin(t*4.))
		_draw_centered(c,TEX_SHOCK_RING,pos,24.0+sin(t*4.0)*2.0,Color(tint.r,tint.g,tint.b,0.62),t*1.2)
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
			# Exposed ore-like glowing pinpoints, never an object painted over stone.
			var phase:=sin(t*3+kind)
			_halo(c,p,tint,9.)
			_draw_centered(c,TEX_ORB_GLOW,p,8.0,Color(tint.r,tint.g,tint.b,0.68),t*0.8+float(kind))
			if phase>.42:_spark(c,p-Vector2(3,1),tint)
			continue
		if active and kind in [0,6]:continue
		_halo(c,p,tint,19.+2*sin(t*2.7+kind))
		if kind!=5 or d.cave.solid(spot.x,spot.y+1):
			_stand(c,p,kind,tint)
		if not d.cave.solid(spot.x,spot.y+1) and kind in [1,2,4,7]:
			# Suspended relic hovers inside a soft rotating shockwave aura when cut loose.
			_draw_centered(c,TEX_SHOCK_RING,p,28.0+sin(t*2.4+float(kind))*2.0,Color(tint.r,tint.g,tint.b,0.58),t*0.95+float(kind))
		var drift:=sin(t*2.+kind)
		_icon(c,MARKS[kind],p-Vector2(0,1.6+drift),23 if kind in [0,3] else 18,.09*drift if kind in [0,5,6] else .025*drift)
		for i in 4:
			var f:=fposmod(t*.48+i*.25+kind,1.)
			var pos:=p+Vector2(sin(4.0*i+f*3)*10,8-21*f)
			_draw_centered(c,TEX_ORB_GLOW,pos,4.8,Color(tint.r,tint.g,tint.b,sin(PI*f)*0.85),0.0)
		if not active:
			var mark:=p-Vector2(0,16+1.5*drift)
			_spark(c,mark,tint)


static func _dial(c:CanvasItem,p:Vector2,needle:float,goal:float,span:float)->void:
	# Formal brass star watch: dial face + rotated emerald target arc + rotated needle + hub glow.
	_draw_centered(c,TEX_DIAL_FACE,p,30.0,Color.WHITE,0.0)
	var zone_tex:=_tex(TEX_DIAL_ZONE)
	if zone_tex!=null:
		# event_star_dial_zone.png (256x128) is an upper semicircle centered at (128, 128), pointing UP (-PI/2).
		var zw:=23.0
		var zh:=zw*float(zone_tex.get_height())/maxf(1.0,float(zone_tex.get_width()))
		var sx:=clampf(span*2.15,0.58,1.0)
		c.draw_set_transform(p,goal+PI*0.5,Vector2(sx,1.0))
		c.draw_texture_rect(zone_tex,Rect2(-zw*0.5,-zh,zw,zh),false,Color(1.0,1.0,1.0,0.92))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	var needle_tex:=_tex(TEX_DIAL_NEEDLE)
	if needle_tex!=null:
		# event_star_dial_needle.png (64x256) points UP (-PI/2) with pivot jewel at y = 0.848 * height.
		var nh:=15.5
		var nw:=nh*float(needle_tex.get_width())/maxf(1.0,float(needle_tex.get_height()))
		c.draw_set_transform(p,needle+PI*0.5,Vector2.ONE)
		c.draw_texture_rect(needle_tex,Rect2(-nw*0.5,-nh*0.848,nw,nh),false,Color.WHITE)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_centered(c,TEX_ORB_GLOW,p,6.8,Color(1.0,0.95,0.78,0.88),0.0)


static func _meter(c:CanvasItem,p:Vector2,fill:float,tint:Color,forge:bool)->void:
	# Formal round copper porthole gauge frame + needle + optional sweet-spot arc & glow (zero draw_rect).
	var f:=clampf(fill,0.0,1.0)
	_draw_centered(c,TEX_GAUGE_FRAME,p,23.0,Color.WHITE,0.0)
	var inner_col:=tint.lerp(HONEY,0.35 if forge else 0.1)
	_draw_centered(c,TEX_SHOCK_RING,p,14.5+f*2.5,Color(inner_col.r,inner_col.g,inner_col.b,0.28+0.50*f),f*PI*1.5)
	if forge:
		var zone_tex:=_tex(TEX_DIAL_ZONE)
		if zone_tex!=null:
			# Forge sweet spot [0.58..0.88] mapped onto [-3PI/4 .. +3PI/4] sweep around dial center.
			var mid_ang:=lerpf(-PI*1.25,PI*0.25,0.73)
			var zw:=17.0
			var zh:=zw*float(zone_tex.get_height())/maxf(1.0,float(zone_tex.get_width()))
			c.draw_set_transform(p,mid_ang+PI*0.5,Vector2(0.55,1.0))
			c.draw_texture_rect(zone_tex,Rect2(-zw*0.5,-zh,zw,zh),false,Color(HONEY.r,HONEY.g,HONEY.b,0.92))
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
	var needle_tex:=_tex(TEX_DIAL_NEEDLE)
	if needle_tex!=null:
		var angle:=lerpf(-PI*1.25,PI*0.25,f)
		var nh:=12.0
		var nw:=nh*float(needle_tex.get_width())/maxf(1.0,float(needle_tex.get_height()))
		c.draw_set_transform(p,angle+PI*0.5,Vector2.ONE)
		c.draw_texture_rect(needle_tex,Rect2(-nw*0.5,-nh*0.848,nw,nh),false,Color.WHITE)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_centered(c,TEX_ORB_GLOW,p,5.6,Color(tint.r,tint.g,tint.b,0.72),0.0)
	if forge and f>=0.58 and f<=0.88:
		_spark(c,p+Vector2(7,-7),WHITE)


static func _follower(d,c:CanvasItem,p:Vector2,t:float,bird:bool,tint:Color)->void:
	# Keep the companion delicately above and slightly behind the pilot, never crowding the head.
	var trail:=p-Vector2(clampf(d.vel.x*.04,-5.,5.)+float(d.facing)*5.5+2.2*sin(t*2.7),18.5+1.6*cos(t*3.4))
	var warm:=tint.lerp(HONEY,0.42)
	_draw_strip(c,TEX_BEAM_SEG,p-Vector2(0,6),trail,2.6,Color(warm.r,warm.g,warm.b,0.28))
	var pulse:=0.5+0.5*sin(t*3.2)
	var outer_r:=10.5+1.0*pulse
	var inner_r:=5.8+0.4*pulse
	c.draw_texture_rect(SOFT_GLOW,Rect2(trail-Vector2(outer_r,outer_r),Vector2(outer_r*2.0,outer_r*2.0)),false,Color(warm.r,warm.g,warm.b,0.28))
	c.draw_texture_rect(SOFT_GLOW,Rect2(trail-Vector2(inner_r,inner_r),Vector2(inner_r*2.0,inner_r*2.0)),false,Color(HONEY.r,HONEY.g,HONEY.b,0.24))
	_icon(c,"C002" if bird else "O022",trail,13.0 if bird else 10.0,.06*sin(t*3.6),d.facing if bird else 1)
	if bird:
		var glint:=trail+Vector2(5.5*d.facing,-0.5)
		_draw_centered(c,TEX_ORB_GLOW,glint,5.2+pulse*1.2,Color(HONEY.r,HONEY.g,HONEY.b,0.78),0.0)
	else:
		for k in 2:
			var ang:=t*1.9+float(k)*PI
			var mp:=trail+Vector2(cos(ang)*6.2,sin(ang)*4.4)
			var tw:=0.5+0.5*sin(t*4.0+float(k)*2.3)
			_draw_centered(c,TEX_ORB_GLOW,mp,4.8,Color(warm.r,warm.g,warm.b,0.75*tw),0.0)


static func _shell_pips(c:CanvasItem,center:Vector2,left:int,total:int,grace:float,t:float,tint:Color)->void:
	if total<=0:return
	var step:=9.0
	var x0:=center.x-(float(total-1)*step)*0.5
	var pulse:=0.65+0.35*sin(t*22.0) if grace>0.0 else 1.0
	for i in total:
		var pt:=Vector2(x0+float(i)*step,center.y)
		_draw_centered(c,TEX_GAUGE_FRAME,pt,8.2,Color(0.75,0.75,0.82,0.92 if i<left else 0.45),0.0)
		if i<left:
			var col:=tint.lightened(0.28) if grace>0.0 else tint
			_draw_centered(c,TEX_ORB_GLOW,pt,8.5+(1.4 if grace>0.0 else 0.0),Color(col.r,col.g,col.b,pulse),t*1.5+float(i))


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
				if side==panel.aim.x:_spark(c,center-Vector2(0,18),tint)
			return
	if item.id in ["rescue","cargo"]:
		_follower(d,c,here,t,item.id=="rescue",tint)
		if item.id=="cargo":
			if task.has("shell"):
				_shell_pips(c,here-Vector2(0,44),int(task.get("shell",0)),int(task.get("shell_max",3)),float(task.get("grace",0.0)),t,tint)
			_meter(c,here-Vector2(0,30),clampf((p.y-here.y)/160.,0.,1.),tint,false)
		return
	if not WINDOW.has_point(p):return
	if item.id=="fossil":
		var at:Vector2i=events.fossil()
		if not events._visible(d,at):return
		var chip:Vector2=d.center_of(at)-cam
		_halo(c,chip,tint,12.)
		if d.cave.solid(at.x,at.y):
			_draw_centered(c,TEX_SHOCK_RING,chip,18.0+sin(t*3.2)*1.5,Color(tint.r,tint.g,tint.b,0.62),t*0.9)
			for j in 3:
				var offset:=chip+Vector2(4*j-4,cos(j*PI)*1.8)
				_draw_centered(c,TEX_ORB_GLOW,offset,5.8,Color(tint.r,tint.g,tint.b,0.88),0.0)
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
		_draw_centered(c,TEX_SHOCK_RING,target,26.0+sin(t*3.5)*2.0,Color(col.r,col.g,col.b,0.72),t*2.0)
		_icon(c,"D065",target,14.,sin(t*4)*.16)
		return
	if not events._visible(d,spot):return
	# Dials live just clear of the tether and always in front of its shadow.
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
				# Formal tiled energy conduit linking each obelisk pedestal to the central Tide Bell
				if active_seal:
					_draw_strip(c,TEX_BEAM_SEG,p,sp,9.5,Color(HONEY.r,HONEY.g,HONEY.b,0.34))
					_draw_strip(c,TEX_BEAM_SEG,p,sp,5.0,Color(LIME.r,LIME.g,LIME.b,0.92))
				else:
					_draw_strip(c,TEX_BEAM_SEG,p,sp,3.8,Color(tint.r,tint.g,tint.b,0.36))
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
				# Harmonic pip indicators (1..3 luminous orbs) above each pedestal
				for pip in range(i+1):
					var px:=sp.x+(float(pip)-float(i)*0.5)*4.2
					var pip_col:=HONEY if active_seal else (WHITE if is_next else Color("7aa0b8"))
					_draw_centered(c,TEX_ORB_GLOW,Vector2(px,sp.y-ob_h*0.80),5.2,pip_col,0.0)
				if is_next:
					_draw_centered(c,TEX_SHOCK_RING,sp-Vector2(0,4.0),24.0+pulse*3.0,Color(HONEY.r,HONEY.g,HONEY.b,0.58+0.32*pulse),t*1.6)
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
				var pip_at:=p+Vector2(8*i-8,-24)
				_draw_centered(c,TEX_GAUGE_FRAME,pip_at,7.0,Color(1.0,0.95,0.85,0.92 if ok else 0.45),0.0)
				if ok:
					_draw_centered(c,TEX_ORB_GLOW,pip_at,7.2,LIME,t*1.4+float(i))
		"lens":
			var goal:=0. if item.native else -PI*.5
			for side in [-1,1]:
				var at:=here+Vector2(side*23,-21)
				var dial:int=task.a if side<0 else task.b
				_dial(c,at,(dial-1)*PI*.5,goal,.29)
				if d.facing==side:_spark(c,at-Vector2(0,18),tint)
		"forge":
			_meter(c,here-Vector2(0,26),task.heat,tint,true)
			if task.heat>.7:_halo(c,p,tint,24.)
		"pollinate":
			var width:=maxf(.12,absf(sin(t*13)))*.54+.25
			var wing:=p+Vector2(cos(t*2)*14*(1-task.heat),-10-3*sin(4*t))
			_icon(c,"C075",wing,18,.15*sin(t*4),width)
			_meter(c,here-Vector2(0,28),task.heat,tint,false)

