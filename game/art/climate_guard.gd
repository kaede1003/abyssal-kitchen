extends RefCounted
## Seven deployable climate shield pylons. Drawn in the 576-pixel hull's native
## units and anchored to its feet. No transform changes, including dinner mode.
## v0.34.0: Rigid 5-stage mechanical unfolding animation (hatches -> lower hydraulic
## mast -> upper telescoping mast -> articulated brass stabilizer fins -> plasma
## ignition + formal VFX) with ZERO vertical image stretching.
const INK=Color("0b142a")
const STEEL=Color("91abc2")
const BRASS=Color("e79b52")
const FROST=Color("fff5cc")
const HOT=Color("fe644c")
const COLD=Color("6cffff")
const AMBER=Color("ffae48")
const TINT=[FROST,Color("ffbd53"),Color("93ffbe"),Color("ffd281"),
	Color("64f6fd"),Color("c6a3ff"),Color("cdff66"),Color("ff9444")]
const PYLON_H=[0.0,96.0,108.0,94.0,96.0,114.0,102.0,112.0]
const STOWED_W:=41.0
const BASE_W:=43.0
const BASE_FRONT_LIP_UV_Y:=0.306
const BASE_LENS_UV_Y:=0.438
const LANTERN_UV_Y:=0.217
const LANTERN_GLASS_UV_Y:=0.562
const STOWED_LENS_UV_Y:=0.483

# Formal hand-painted mechanical pylon deployment parts (rigid, never stretched!)
const TEX_BASE_HOUSING:Texture2D=preload("res://game/art/v23/props/pylon_base_housing.png")
const TEX_HATCH_L:Texture2D=preload("res://game/art/v23/props/pylon_hatch_left.png")
const TEX_HATCH_R:Texture2D=preload("res://game/art/v23/props/pylon_hatch_right.png")
const TEX_MAST_LOWER:Texture2D=preload("res://game/art/v23/props/pylon_mast_lower.png")
const TEX_MAST_UPPER:Texture2D=preload("res://game/art/v23/props/pylon_mast_upper.png")
const TEX_LANTERN:Texture2D=preload("res://game/art/v23/props/pylon_lantern_head.png")
const TEX_FIN_L:Texture2D=preload("res://game/art/v23/props/pylon_fin_left.png")
const TEX_FIN_R:Texture2D=preload("res://game/art/v23/props/pylon_fin_right.png")
const TEX_DEPLOYED:Texture2D=preload("res://game/art/v23/props/camp_pylon_deployed.png")
const TEX_STOWED:Texture2D=preload("res://game/art/v23/props/camp_pylon_stowed.png")

# Formal VFX textures
const TEX_SOFT_GLOW:Texture2D=preload("res://game/art/v23/vfx/soft_glow.png")
const TEX_STARBURST:Texture2D=preload("res://game/art/v23/vfx/vfx_impact_starburst.png")
const TEX_LIGHTNING_BURST:Texture2D=preload("res://game/art/v23/vfx/lightning_impact_burst.png")
const TEX_LIGHTNING_SPARK:Texture2D=preload("res://game/art/v23/vfx/lightning_orb_spark.png")
const TEX_LIGHTNING_BOLTS:Array[Texture2D]=[
	preload("res://game/art/v23/vfx/lightning_strike_bolt_0.png"),
	preload("res://game/art/v23/vfx/lightning_strike_bolt_1.png"),
	preload("res://game/art/v23/vfx/lightning_strike_bolt_2.png"),
]
const TEX_SMOKE_PUFFS:Array[Texture2D]=[
	preload("res://game/art/v23/vfx/vfx_smoke_cloud_0.png"),
	preload("res://game/art/v23/vfx/vfx_smoke_cloud_1.png"),
	preload("res://game/art/v23/vfx/vfx_smoke_cloud_2.png"),
]

var c:CanvasItem
var p:Vector2
var t:float
var scale:float
var id:int
var fx:Texture2D
var ext:float
var dye:Color
var a:int
var b:int
var high:int
var online:bool


func paint(canvas:CanvasItem,base:Vector2,at:float,unit:float,opening:float,weather:int,
		active:bool,texture:Texture2D,preview_hull:int=-1) -> void:
	c=canvas;p=base;t=at;scale=unit;id=weather;fx=texture;online=active
	ext=smoothstep(.65,.99,opening) if active else 0.0
	dye=TINT[clampi(id,0,TINT.size()-1)]
	var state=canvas.get_node_or_null("/root/Game")
	var hull:=clampi(int(state.s.get("hull",0)),0,4) if state!=null else 0
	if preview_hull>=0:hull=clampi(preview_hull,0,4)
	a=[-331,-338,-346,-353,-349][hull]
	b=[216,245,241,237,250][hull]
	high=[313,367,371,368,378][hull]
	if preview_hull<0 and hull != 4 and state != null and int(state.s.get("shop",{}).get("hangar",0))==0:
		a=-253 if hull==0 else -303
	if active and ext>.72:
		_field()
	for side in [-1,1]:
		var x:=a if side<0 else b
		_shadow(x,21.0 if not active else lerpf(21.0,23.5,ext))
		_pillar(x,side)
	if not active:
		_drift()


func _at(x:float,y:float) -> Vector2:
	return p+Vector2(x,y)*scale


func _line(x:float,y:float,u:float,v:float,col:Color,width:=1.0) -> void:
	c.draw_line(_at(x,y),_at(u,v),col,maxf(.42,width*scale),true)


func _dot(x:float,y:float,r:float,col:Color) -> void:
	c.draw_circle(_at(x,y),maxf(.45,r*scale),col)


func _halo(x:float,y:float,r:float,col:Color) -> void:
	var rect:=Rect2(_at(x-r,y-r),Vector2.ONE*2.0*r*scale)
	if TEX_SOFT_GLOW!=null:
		c.draw_texture_rect(TEX_SOFT_GLOW,rect,false,col)
	elif fx!=null:
		c.draw_texture_rect_region(fx,rect,Rect2(4,380,128,128),col)


func _shadow(x:float,half_w:float) -> void:
	c.draw_set_transform(_at(x,0.6),0.0,Vector2(1.0,0.22))
	c.draw_circle(Vector2.ZERO,half_w*scale,Color(0.03,0.04,0.09,0.34),true,-1,true)
	c.draw_circle(Vector2.ZERO,half_w*0.66*scale,Color(0.02,0.03,0.07,0.42),true,-1,true)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _ease_out_cubic(u:float) -> float:
	var x:=clampf(u,0.0,1.0)
	var inv:=1.0-x
	return 1.0-inv*inv*inv


static func _ease_out_back(u:float,overshoot:=1.25) -> float:
	var x:=clampf(u,0.0,1.0)
	var xm1:=x-1.0
	return 1.0+xm1*xm1*((overshoot+1.0)*xm1+overshoot)


## Draws a rigid vertical sprite emerging upward through a horizontal clip plane `clip_y`.
## Keeps exact 1:1 native pixel aspect ratio (ZERO vertical stretching or squashing!).
func _draw_clipped_vertical(tex:Texture2D,cx:float,top_y:float,full_w:float,full_h:float,clip_y:float,tint:Color) -> void:
	var vis_h:=minf(full_h,clip_y-top_y)
	if vis_h<=0.25:return
	var frac:=clampf(vis_h/maxf(0.001,full_h),0.0,1.0)
	var tw:=float(tex.get_width())
	var th:=float(tex.get_height())
	var src:=Rect2(0.0,0.0,tw,th*frac)
	var dst:=Rect2(_at(cx-full_w*0.5,top_y),Vector2(full_w,vis_h)*scale)
	c.draw_texture_rect_region(tex,dst,src,tint)


## Draws a rigid rotated sprite anchored at normalized pivot `piv_uv` in logical coordinates.
func _draw_pivoted(tex:Texture2D,anchor:Vector2,ang:float,w:float,h:float,piv_uv:Vector2,tint:Color) -> void:
	var sz:=Vector2(w,h)*scale
	var off:=Vector2(-piv_uv.x*sz.x,-piv_uv.y*sz.y)
	c.draw_set_transform(_at(anchor.x,anchor.y),ang,Vector2.ONE)
	c.draw_texture_rect(tex,Rect2(off,sz),false,tint)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func _stowed(x:int,alpha:float) -> void:
	if alpha<=0.01:return
	var tex:=TEX_STOWED
	var h:=STOWED_W*(float(tex.get_height())/maxf(1.0,float(tex.get_width())))
	var rect:=Rect2(_at(x-STOWED_W*0.5,-h+0.8),Vector2(STOWED_W,h)*scale)
	c.draw_texture_rect(tex,rect,false,Color(1.0,1.0,1.0,alpha))
	var pulse:=0.58+0.34*sin(t*3.1+x*0.24)
	var lens_y:=-h*(1.0-STOWED_LENS_UV_Y)+0.8
	_halo(x,lens_y,12.0+2.5*pulse,Color(AMBER,0.38*pulse*alpha))
	_halo(x,lens_y,5.5,Color(FROST,0.32*pulse*alpha))


func _field_point(q:float) -> Vector2:
	var level:float=float(PYLON_H[clampi(id,0,PYLON_H.size()-1)])*0.955
	var cx:=float(a)+float(b-a)*(.048*q*(1-q)*(1-2*q)+q*q*(3-2*q))
	var crest:=246.0 if high>345 else 224.0
	if scale<.85:crest+=30.0
	var extent:=absf(2.0*(cx-a)/(b-a)-1.0)
	var cy:float=-level-(crest-level)*pow(maxf(0,1.0-pow(extent,3.35)),.29)
	return Vector2(cx,cy)


func _field() -> void:
	var strength:=smoothstep(.74,.98,ext)
	if strength<=0.01:return
	var gilded:=FROST.lerp(dye,0.48)
	var pts:=PackedVector2Array()
	var inner_pts:=PackedVector2Array()
	for j in range(65):
		var q:=j/64.0
		var v:=_field_point(q)
		pts.append(_at(v.x,v.y))
		inner_pts.append(_at(v.x,v.y+2.6))
	# Multi-layered translucent gossamer energy barrier (zero blocky square dots)
	c.draw_polyline(pts,Color(dye,0.08*strength),maxf(1.2,9.5*scale),true)
	c.draw_polyline(pts,Color(dye,0.19*strength),maxf(0.8,3.6*scale),true)
	for j in range(1,65):
		var q:=j/64.0
		var shimmer:=0.56+0.24*sin(t*2.9+q*11.0)
		if id==7:
			var heat:=0.5+0.5*sin(4.0*q*TAU+t*2.1)
			var tone:=COLD.lerp(HOT,heat)
			c.draw_line(pts[j-1],pts[j],Color(tone,0.18*strength),maxf(1.0,6.0*scale),true)
			c.draw_line(pts[j-1],pts[j],Color(FROST.lerp(tone,0.55),shimmer*strength),maxf(0.55,1.4*scale),true)
		else:
			c.draw_line(pts[j-1],pts[j],Color(gilded,shimmer*strength),maxf(0.5,1.15*scale),true)
	c.draw_polyline(inner_pts,Color(COLD if id==2 else FROST,0.24*strength),maxf(0.4,0.75*scale),true)
	if id==2:
		for j in range(2,64,4):
			var v:=_field_point(j/64.0)
			_line(v.x,v.y+0.5,v.x,v.y+5.0,Color(COLD,0.34*strength),0.85)
	# Subtle luminous emitter anchors where the dome springs from both pylon spires
	for end_q in [0.0,1.0]:
		var anchor:=_field_point(end_q)
		var pulse:=0.72+0.28*sin(t*3.8+end_q*PI)
		_halo(anchor.x,anchor.y,15.0,Color(dye,0.42*pulse*strength))
		_halo(anchor.x,anchor.y,6.0,Color(FROST,0.56*pulse*strength))
	# Smooth soft_glow traveling motes gliding from dome crest toward both gutters
	var mote_count:=14 if id==2 else 7
	for i in range(mote_count):
		var f:=fposmod(t*(.28 if id==2 else .16)+i*.283,1.0)
		var q:float=.5+(.49*f if i%2 else -.49*f)
		var v:=_field_point(q)
		var fade:=sin(f*PI)
		if id==2:
			_line(v.x,v.y-2.5,v.x,v.y+2.5,Color(COLD,0.68*fade*strength),1.15)
			_halo(v.x,v.y,5.5,Color(COLD,0.28*fade*strength))
		else:
			_halo(v.x,v.y,9.5,Color(dye,0.42*fade*strength))
			_halo(v.x,v.y,4.0,Color(FROST,0.75*fade*strength))
			_dot(v.x,v.y,1.05,Color(FROST,0.92*fade*strength))


func _draw_steam_vent(x:float,lip_y:float,u:float,tint:Color) -> void:
	# Bright pressurized white steam puffs venting cleanly when hatches unlatch or lower mast locks
	if u<=0.01 or u>=0.99:return
	var fade:=sin(u*PI)*0.56
	for sgn:float in [-1.0,1.0]:
		var idx:=0 if sgn<0.0 else 1
		var puff:=TEX_SMOKE_PUFFS[idx]
		var px:=x+sgn*(9.0+u*15.5)
		var py:=lip_y-2.5-u*11.5
		var sz:=lerpf(10.0,18.5,u)
		_halo(px,py,sz*0.58,Color(tint.r,tint.g,tint.b,fade*0.62))
		var rect:=Rect2(_at(px-sz*0.5,py-sz*0.5),Vector2(sz,sz)*scale)
		c.draw_texture_rect(puff,rect,false,Color(minf(2.2,tint.r*2.1),minf(2.2,tint.g*2.1),minf(2.2,tint.b*2.1),fade*0.58))


func _pillar(x:int,side:int) -> void:
	var target_h:float=float(PYLON_H[clampi(id,0,PYLON_H.size()-1)])
	if target_h<=1.0:target_h=102.0
	var body_tint:=Color.WHITE.lerp(dye,0.07*ext)

	# --- Rigid Base Housing Dimensions (NEVER stretches!) ---
	var bw:=BASE_W
	var bh:=bw*(float(TEX_BASE_HOUSING.get_height())/maxf(1.0,float(TEX_BASE_HOUSING.get_width())))
	var base_top_y:=-bh+0.8
	var bay_lip_y:=base_top_y+bh*BASE_FRONT_LIP_UV_Y
	var b_tw:=float(TEX_BASE_HOUSING.get_width())
	var b_th:=float(TEX_BASE_HOUSING.get_height())
	var split_px:=b_th*BASE_FRONT_LIP_UV_Y

	# --- 5 Mechanical Deployment Stages ---
	# Stage 1 (ext 0.02..0.28): Hinged armored hatches rotate open 0 -> +-116 deg
	var s1:=_ease_out_cubic(clampf((ext-0.02)/0.26,0.0,1.0))
	# Stage 2 (ext 0.16..0.58): Lower hydraulic mast + nested lantern rise rigidly from bay
	var s2:=_ease_out_cubic(clampf((ext-0.16)/0.42,0.0,1.0))
	# Stage 3 (ext 0.46..0.78): Upper telescoping mast extends rigidly out of lower mast collar
	var s3:=_ease_out_cubic(clampf((ext-0.46)/0.32,0.0,1.0))
	# Stage 4 (ext 0.68..0.92): Articulated brass stabilizer fins swing open around lantern
	var s4_raw:=clampf((ext-0.68)/0.24,0.0,1.0)
	var s4:=_ease_out_back(s4_raw,1.18) if s4_raw>0.0 else 0.0
	# Stage 5 (ext 0.80..1.00): Plasma lantern ignition + dome barrier energization
	var s5:=smoothstep(0.80,1.0,ext)

	# --- Rigid Vertical Component Geometry (100% constant native pixel aspect ratios!) ---
	var lantern_h:=clampf(target_h*0.40,38.0,45.0)
	var lantern_w:=lantern_h*(float(TEX_LANTERN.get_width())/maxf(1.0,float(TEX_LANTERN.get_height())))
	var mast_travel_total:=maxf(24.0,target_h-(-bay_lip_y)-(lantern_h-2.5))
	var lower_travel:=mast_travel_total*0.58
	var upper_travel:=mast_travel_total*0.42

	var lower_w:=17.8
	var lower_h:=lower_w*(float(TEX_MAST_LOWER.get_height())/maxf(1.0,float(TEX_MAST_LOWER.get_width())))
	var upper_w:=9.4
	var upper_h:=upper_w*(float(TEX_MAST_UPPER.get_height())/maxf(1.0,float(TEX_MAST_UPPER.get_width())))

	# Carriage kinematics:
	# At s2=0: lantern top sits tucked cleanly at bay_lip_y (hidden inside bay!)
	# As s2 goes 0->1: nested stack rises by (lantern_h - 2.5 + lower_travel) so lower mast locks at bay_lip_y - lower_travel
	var stage2_rise:=(lantern_h-2.5)+lower_travel
	var lower_top_y:=(bay_lip_y+lantern_h-2.5)-s2*stage2_rise
	var upper_ext:=s3*upper_travel
	var upper_top_y:=lower_top_y-upper_ext
	var lantern_bottom_y:=upper_top_y+2.5
	var lantern_top_y:=lantern_bottom_y-lantern_h

	# Hinged armored hatches geometry (tight seam when closed at 0 deg; swings wide open to +-116 deg!)
	var hatch_w:=19.6
	var hatch_h:=hatch_w*(float(TEX_HATCH_L.get_height())/maxf(1.0,float(TEX_HATCH_L.get_width())))
	var hinge_x_off:=lerpf(15.2,16.4,s1)
	var hinge_y:=base_top_y+bh*lerpf(0.28,0.34,s1)
	var hatch_ang:=s1*2.02 # 0 deg -> 116 deg wide open resting along flanks!

	# === LAYER 1: Rear wall & dark recessed launch bay of Base Housing ===
	var back_src:=Rect2(0.0,0.0,b_tw,split_px)
	var back_dst:=Rect2(_at(x-bw*0.5,base_top_y),Vector2(bw,bh*BASE_FRONT_LIP_UV_Y)*scale)
	c.draw_texture_rect_region(TEX_BASE_HOUSING,back_dst,back_src,body_tint)

	# When hatches are swung wide open (>55%), draw them neatly behind the front side pipes
	if s1>=0.55:
		_draw_pivoted(TEX_HATCH_L,Vector2(x-hinge_x_off,hinge_y),-hatch_ang,hatch_w,hatch_h,Vector2(0.08,0.52),body_tint)
		_draw_pivoted(TEX_HATCH_R,Vector2(x+hinge_x_off,hinge_y),hatch_ang,hatch_w,hatch_h,Vector2(0.92,0.52),body_tint)

	# === LAYER 2: Rigid Telescoping Masts + Articulated Fins + Lantern Head ===
	if s2>0.005:
		# Lower hydraulic mast (emerges rigidly from bay_lip_y, zero stretching!)
		if lower_top_y<bay_lip_y:
			_draw_clipped_vertical(TEX_MAST_LOWER,x,lower_top_y,lower_w,lower_h,bay_lip_y+1.2,body_tint)
		# Upper telescoping hydraulic shaft (emerges rigidly from lower mast top collar!)
		if upper_ext>0.25:
			var u_clip_y:=minf(bay_lip_y+1.0,lower_top_y+2.6)
			_draw_clipped_vertical(TEX_MAST_UPPER,x,upper_top_y,upper_w,upper_h,u_clip_y,body_tint)
		# Stage 4: Articulated brass stabilizer wing fins (mount at lantern collar, emerge tucked, unfold in Stage 4!)
		if lantern_bottom_y<bay_lip_y+3.5:
			var fin_vis:=clampf((bay_lip_y+3.5-lantern_bottom_y)/6.0,0.0,1.0)
			var fin_h:=lantern_h*0.64
			var fin_w:=fin_h*(float(TEX_FIN_L.get_width())/maxf(1.0,float(TEX_FIN_L.get_height())))
			var fin_y:=lantern_bottom_y-lantern_h*0.16
			var fin_spread:=lerpf(0.56,-0.34,s4) # +32 deg tucked tight -> -19.5 deg wide fanned wing!
			var fin_tint:=body_tint*Color(1.0,1.0,1.0,fin_vis)
			_draw_pivoted(TEX_FIN_L,Vector2(x-lantern_w*0.24,fin_y),fin_spread,fin_w,fin_h,Vector2(0.81,0.87),fin_tint)
			_draw_pivoted(TEX_FIN_R,Vector2(x+lantern_w*0.24,fin_y),-fin_spread,fin_w,fin_h,Vector2(0.19,0.87),fin_tint)
			if s5>0.2:
				var coil_pulse:=(0.65+0.35*sin(t*4.5+x*0.1))*s5
				_halo(x-lantern_w*0.62,fin_y-fin_h*0.36,7.5,Color(COLD.lerp(dye,0.4),0.32*coil_pulse))
				_halo(x+lantern_w*0.62,fin_y-fin_h*0.36,7.5,Color(COLD.lerp(dye,0.4),0.32*coil_pulse))
		# Ornate Victorian brass filigree plasma lantern head (emerges rigidly from bay_lip_y!)
		_draw_clipped_vertical(TEX_LANTERN,x,lantern_top_y,lantern_w,lantern_h,bay_lip_y+1.2,body_tint)

	# === LAYER 3: Front armored wall of Base Housing (masks emerging mast cleanly inside bay!) ===
	var front_src:=Rect2(0.0,split_px,b_tw,b_th-split_px)
	var front_dst:=Rect2(_at(x-bw*0.5,bay_lip_y),Vector2(bw,bh*(1.0-BASE_FRONT_LIP_UV_Y))*scale)
	c.draw_texture_rect_region(TEX_BASE_HOUSING,front_dst,front_src,body_tint)

	# Pulsing amber standby / active status indicator lens on front housing plate
	var lens_y:=base_top_y+bh*BASE_LENS_UV_Y
	var lens_pulse:=0.62+0.34*sin(t*3.1+x*0.24)
	var lens_col:=AMBER.lerp(dye,0.55*s5)
	_halo(x,lens_y,10.5+2.2*lens_pulse,Color(lens_col,0.34*lens_pulse))
	_halo(x,lens_y,4.6,Color(FROST,0.36*lens_pulse))

	# When hatches are closed or cracking open (<55%), draw cleanly ON TOP of bay rim!
	if s1<0.55:
		_draw_pivoted(TEX_HATCH_L,Vector2(x-hinge_x_off,hinge_y),-hatch_ang,hatch_w,hatch_h,Vector2(0.08,0.52),body_tint)
		_draw_pivoted(TEX_HATCH_R,Vector2(x+hinge_x_off,hinge_y),hatch_ang,hatch_w,hatch_h,Vector2(0.92,0.52),body_tint)

	# Mechanical deployment steam vents (Stage 1 hatch unlatch + Stage 2 hydraulic lock)
	if ext>0.04 and ext<0.36:
		_draw_steam_vent(x,bay_lip_y,clampf((ext-0.04)/0.32,0.0,1.0),Color(0.92,0.94,0.98))
	if ext>0.52 and ext<0.78:
		_draw_steam_vent(x,lower_top_y,clampf((ext-0.52)/0.26,0.0,1.0),FROST.lerp(dye,0.35))

	# === STAGE 5: Plasma Core Ignition, Ignition Starburst & Biome Weather VFX ===
	var lantern_y:=lantern_top_y+lantern_h*LANTERN_GLASS_UV_Y
	var pre_glow:=smoothstep(0.55,0.88,ext)*0.35
	var glow_str:=maxf(pre_glow,s5)
	if glow_str>0.02 and lantern_y<bay_lip_y:
		var pulse:=0.76+0.24*sin(t*3.2+x*0.08)
		_halo(x,lantern_y,28.0*lerpf(0.55,1.0,s5),Color(dye,0.38*pulse*glow_str))
		_halo(x,lantern_y,13.5*lerpf(0.60,1.0,s5),Color(FROST,0.48*pulse*glow_str))
		# Crisp ignition flash starburst peaking right as Stage 5 locks in (ext 0.80..0.98)
		if ext>0.79 and ext<0.98:
			var flash_u:=sin(clampf((ext-0.79)/0.19,0.0,1.0)*PI)
			var fsz:=lerpf(18.0,42.0,flash_u)
			c.draw_texture_rect(TEX_STARBURST,Rect2(_at(x-fsz*0.5,lantern_y-fsz*0.5),Vector2(fsz,fsz)*scale),false,Color(FROST.lerp(dye,0.35),0.85*flash_u))
		# Subtle energized finial tip spark once fully deployed
		if s5>0.5:
			var sp_sz:=(11.0+3.0*sin(t*7.5+side))*s5
			c.draw_texture_rect(TEX_LIGHTNING_SPARK,Rect2(_at(x-sp_sz*0.5,lantern_top_y-sp_sz*0.5),Vector2(sp_sz,sp_sz)*scale),false,Color(FROST.lerp(dye,0.45),0.65*s5))

	if ext<.83:return
	var active_h:=-lantern_top_y
	match id:
		1:_fx_cyclone(x,side,active_h)
		2:_fx_greenhouse(x,side,active_h)
		3:_fx_deicer(x,side,active_h)
		4:_fx_ballast(x,side,active_h)
		5:_fx_conductor(x,side,active_h)
		6:_fx_purifier(x,side,active_h)
		7:_fx_radiator(x,side,active_h)


func _fx_cyclone(x:int,side:int,h:float) -> void:
	for j in range(10):
		var f:=fposmod(t*0.72+j*0.10,1.0)
		var swirl:=sin(f*10.0+t*4.0+j)*9.0
		var px:=x+side*(6.0+(1.0-f)*16.0)+swirl
		var py:=-10.0-h*0.86*f
		var a0:=sin(f*PI)*0.75
		_line(px,py,px-side*3.2,py+2.4,Color(FROST.lerp(dye,0.5),a0),0.95)
		if j%3==0:_halo(px,py,4.5,Color(dye,0.28*a0))


func _fx_greenhouse(x:int,side:int,h:float) -> void:
	var lantern_y:=-h*(1.0-LANTERN_UV_Y)
	for j in range(6):
		var f:=fposmod(t*0.42+j*0.167,1.0)
		var px:=x+side*(10.0+sin(t*2.4+j)*4.0)
		var py:=lantern_y+f*(h*0.62)
		var a0:=sin(f*PI)*0.78
		_line(px,py-2.4,px,py+1.8,Color(COLD,a0),0.95)
		_dot(px,py+1.8,0.85,Color(FROST,a0))


func _fx_deicer(x:int,side:int,h:float) -> void:
	for i in range(6):
		var f:=fposmod(t*0.55+i*0.167,1.0)
		var u:=x-side*(12.0+6.0*i)
		var warm:=0.45+0.55*sin(t*3.6-i*0.8)
		_halo(u,-4.0,11.0,Color(HOT,warm*0.26))
		_halo(u,-5.0-f*16.0,4.5,Color(dye,warm*sin(f*PI)*0.42))
	_halo(x,-h*0.46,16.0,Color(HOT,0.18+0.08*sin(t*4.0)))


func _fx_ballast(x:int,side:int,h:float) -> void:
	for i in range(7):
		var f:=fposmod(t*0.36+i*0.143,1.0)
		var y:=-10.0-f*h*0.82
		var u:=x+side*(15.0+4.5*sin(f*TAU+i))
		var r:=1.1+float(i%3)*0.65
		var a0:=sin(f*PI)*0.78
		c.draw_arc(_at(u,y),maxf(0.7,r*scale),0.0,TAU,12,Color(COLD,a0),maxf(0.45,0.72*scale),true)
		_dot(u-r*0.35,y-r*0.35,0.38,Color(FROST,a0))


func _fx_conductor(x:int,side:int,h:float) -> void:
	# Formal hand-painted lightning VFX sprites (zero procedural zigzag line segments!)
	var tip_y:=-h*0.98
	var pulse:=0.6+0.4*sin(t*6.0+side)
	_halo(x,tip_y,16.0,Color(COLD,0.34*pulse))
	var orb_sz:=16.0+4.0*pulse
	c.draw_texture_rect(TEX_LIGHTNING_SPARK,Rect2(_at(x-orb_sz*0.5,tip_y-orb_sz*0.5),Vector2(orb_sz,orb_sz)*scale),false,Color(COLD.lerp(FROST,0.5),0.75*pulse))
	var phase:=fposmod(t+(0.0 if side<0 else 2.9),7.4)
	if absf(phase-1.5)>.32:return
	var power:=1.0-absf(phase-1.5)/.32
	var b_idx:=posmod(floori(t*18.0)+(0 if side<0 else 1),TEX_LIGHTNING_BOLTS.size())
	var bolt_tex:=TEX_LIGHTNING_BOLTS[b_idx]
	var bolt_h:=168.0
	var bolt_w:=bolt_h*(float(bolt_tex.get_width())/maxf(1.0,float(bolt_tex.get_height())))
	var tilt:=float(side)*0.24
	_draw_pivoted(bolt_tex,Vector2(x,tip_y),tilt,bolt_w,bolt_h,Vector2(0.5,0.96),Color(COLD.lerp(FROST,0.55),0.94*power))
	var burst_sz:=48.0*(0.72+0.38*power)
	c.draw_texture_rect(TEX_LIGHTNING_BURST,Rect2(_at(x-burst_sz*0.5,tip_y-burst_sz*0.5),Vector2(burst_sz,burst_sz)*scale),false,Color(dye.lerp(FROST,0.45),0.88*power))
	_halo(x,tip_y,44.0,Color(COLD,0.56*power))
	_halo(x,-4.0,28.0,Color(dye,0.34*power))


func _fx_purifier(x:int,side:int,h:float) -> void:
	for i in range(9):
		var f:=fposmod(t*0.52+i/9.0,1.0)
		var v:=x+side*(9.0+f*18.0)+4.0*sin(i*6.3+t*1.8)
		var y:=-18.0-f*h*0.74
		var a0:=sin(f*PI)*0.82
		_halo(v,y,5.2,Color(dye,0.36*a0))
		_dot(v,y,0.95,Color(Color("e6b0ff").lerp(FROST,0.4),a0))


func _fx_radiator(x:int,side:int,h:float) -> void:
	for j in range(7):
		var f:=fposmod(t*0.48+j/7.0,1.0)
		var warmth:=0.5+0.5*sin(t*2.4-j*0.7)
		var col:=COLD.lerp(HOT,warmth)
		var px:=x+side*(10.0+6.0*sin(f*PI+j))
		var py:=-12.0-f*h*0.78
		var a0:=sin(f*PI)*0.75
		_halo(px,py,6.5,Color(col,0.34*a0))
		_dot(px,py,0.9,Color(FROST,0.85*a0))


func _drift() -> void:
	# No shield active: subtle weather streaks pass across the apron while
	# sparing the central diner counter strip so guest requests stay crisp.
	for j in range(28):
		var x:=a+fposmod(j*149.9-t*(66.0 if id==1 else 20.0),b-a)
		var y:=-240.0+fposmod(j*43.0+t*(126.0 if id in [2,5] else 34.0),231.0)
		if -170.0<x and x<112.0 and -146.0<y and y<-51.0:continue
		if id in [2,5]:
			_line(x,y,x-2.8,y+11.0,Color(.73,.87,1,.48),0.85)
		elif id==1:
			_line(x,y,x-4.5,y+0.8,Color(dye,.50),0.9)
		else:
			_dot(x,y,1.0,Color(dye,.56))
