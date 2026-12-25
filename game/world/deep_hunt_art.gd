extends RefCounted
## Den effects and weak spots use the same coordinates as the combat simulation.
const Art=preload("res://game/field/life_art.gd")
const Frames=preload("res://game/world/den_frames.gd")
const Fight=preload("res://game/world/deep_hunt_combat.gd")
const COL:=[Color("ff9550"),Color("76efff"),Color("df90ff")]
const GOLD:=Color("ffd789")
const MINT:=Color("84ffce")
const WHITE:=Color("fff8dc")
const DARK:=Color("150e29")


const Stage=preload("res://game/world/warden_stage.gd")


static func _spark(c:CanvasItem,p:Vector2,r:float,tint:Color)->void:
	Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_impact_starburst.png",p,Vector2.ONE*maxf(6.0,r*4.2),0.0,tint)


static func _diamond(c:CanvasItem,p:Vector2,tint:Color,r:float,dim:=false)->void:
	var path:=Stage.VFX_DIR+("boss_reactor_node_dim.png" if dim else "boss_reactor_node_lit.png")
	Stage.halo(c,p,r*2.4,tint,0.46)
	Stage.draw_sprite(c,path,p,Vector2.ONE*maxf(8.0,r*2.8),0.0,tint.lerp(Color.WHITE,0.35))


static func seal(c:CanvasItem,p:Vector2,t:float,i:int)->void:
	var tint:Color=COL[i]
	p.y+=sin(t*2.5)
	Art.glow(c,p,20,tint,.56)
	Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_shockwave_ring.png",p,Vector2.ONE*(24.0+3.0*sin(t*3.2)),t*0.8,Color(GOLD,0.68))
	_diamond(c,p,tint,6.2,false)
	Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_impact_starburst.png",p,Vector2.ONE*(14.0+3.0*sin(t*6.0)),t*1.2,Color(WHITE,0.52))


static func _ring(c:CanvasItem,p:Vector2,r:float,t:float,k:float,base:Color)->void:
	Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_shockwave_ring.png",p,Vector2.ONE*r*2.2,t*0.65,Color(base,0.38+0.42*k))
	Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_shockwave_ring.png",p,Vector2.ONE*r*(1.6+0.4*k),-t*1.1,Color(WHITE,0.28*k))


static func _ram(c:CanvasItem,m:Dictionary,p:Vector2,t:float,k:float)->void:
	if m.phase=="recoil":
		var crown:=p+Vector2(m.facing*11.,-7.)
		Art.glow(c,crown,12.+k*10.,GOLD,.34+k*.48)
		for i in 4:
			var tip:=crown+Vector2(m.facing*(3.+i),5.-fposmod(13.*t+i*4.,11.))
			_spark(c,tip,1.7*k,GOLD)
	elif m.phase=="rush":
		for i in 3:
			var y_off:float=(float(i)-1.0)*7.0
			var tail:=p+Vector2(-m.facing*(32.0+8.0*sin(t*24.0+i)),y_off)
			Stage.draw_seg(c,tail,p+Vector2(-m.facing*4.0,y_off),Stage.MECH_DIR+"s3_beam_seg.png",9.0,Color(COL[0],0.68))
		for i in 5:
			var age:=fposmod(i*.39+t*4,1.)
			Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_smoke_cloud_%d.png"%(i%3),p+Vector2(-32*m.facing*age,8-age*10),Vector2.ONE*(10.0+age*10.0),t*2.0+i,Color(GOLD.lerp(Color("45312d"),age),0.65*(1.-age)))
	elif m.phase=="dazed":
		for j in 3:
			var angle:=j*TAU/3.+t*5
			_spark(c,p+Vector2(cos(angle)*13,-24+sin(angle)*3),2.2,MINT)


static func _bell(c:CanvasItem,m:Dictionary,p:Vector2,_t:float,k:float)->void:
	var inside:bool=m.phase=="flow"
	if inside or m.phase=="ebb":
		# Soft radial shimmer on the bell's own body; no geometric circle arrays or landing rings.
		var tint:=MINT if inside and m.weak else COL[1]
		Art.glow(c,p,24.+10.*k,tint,.26+.40*k)


static func _moth(d,c:CanvasItem,m:Dictionary,p:Vector2,cam:Vector2)->void:
	# Vulnerable plate positions are gameplay coordinates, not wing tips.
	for i in 2:
		if m.plates_den[i]<=0:continue
		var q:=Fight.crystal(m,i)-cam
		var open:bool=Fight.can_hurt(d,m,i)
		var shade:=MINT if open else GOLD
		Stage.draw_seg(c,q,p,Stage.MECH_DIR+"s3_beam_seg.png",7.0,Color(COL[2],0.65))
		Art.glow(c,q,16,shade,.58)
		_diamond(c,q,shade,7.0,not open)
		if i==1 and not open:
			Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_impact_starburst.png",q+Vector2(0,-10),Vector2.ONE*11.0,0.0,WHITE)


static func paint(d,m:Dictionary,c:CanvasItem,p:Vector2,t:float)->void:
	var i:int=m.hunt_type
	var k:=Frames.progress(m)
	var weak:bool=m.weak and (i==0 or Fight.can_hurt(d,m,-1))
	var tone:Color=MINT if weak else COL[i]
	Art.glow(c,p,36,tone,.36+.11*sin(t*6))
	match i:
		0:_ram(c,m,p,t,k)
		1:_bell(c,m,p,t,k)
		2:
			if m.phase=="cast":Art.glow(c,p,20.+k*14.,COL[2],.36+k*.46)
	for j in 5:
		var age:=fposmod(t*.63+.234*j,1.)
		var q:=p+Vector2(sin(4.7*j+t)*25.,9.-age*34.)
		Stage.halo(c,q,3.2*(1.0-age*0.5),tone,0.72*(1.-age))
	# Physical anticipation coil/tremble during windup phases (`recoil`, `cast`, `ebb`)
	var draw_p:=p
	var windup_phase:bool=m.phase in ["recoil","cast","ebb"]
	var wind_tilt:=0.0
	var wind_scl:=Vector2(1.16,1.16)
	if windup_phase:
		var facing_f:=float(m.get("facing",1))
		draw_p+=Vector2(-facing_f*4.5*k+sin(t*42.)*1.4*k,-3.0*k)
		wind_tilt=-facing_f*0.18*k
		wind_scl=Vector2(1.16*(1.0-0.07*k),1.16*(1.0+0.10*k))
	c.draw_set_transform(draw_p,wind_tilt,wind_scl)
	Frames.draw(c,m,Vector2.ZERO,Color("ff9f87") if m.hurt>0 else Color.WHITE)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	if i==2 and not m.weak:_moth(d,c,m,p,m.p-p)


static func scatter(c:CanvasItem,event:Dictionary,cam:Vector2)->void:
	var m:Dictionary=event.m
	var i:int=m.hunt_type
	var p:Vector2=m.p-cam
	var age:=clampf(event.age/.72,0.,1.)
	var tone:Color=COL[i]
	Art.glow(c,p,42+age*15,tone,(1.-age)*.6)
	var foot:float=[10.,16.,19.][i]
	var sink:=clampf(m.floor_y-m.p.y+10.-foot,0,54)
	var moving:bool=Game.settings.get("motion",true)
	var drop:=smoothstep(.05,.67,age) if moving else 0.
	var pos:=p+Vector2(0,sink*drop)
	var fade:=1.-smoothstep(.42,.94,age)
	var ink:=Color(Color.WHITE.lerp(Color("745d80"),drop),fade)
	c.draw_set_transform(pos,0.0,Vector2(1.16,1.16))
	Frames.draw(c,m,Vector2.ZERO,ink,age/.69 if moving else -1.)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	if not moving:return
	Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_shockwave_ring.png",pos,Vector2.ONE*(24.0+58.0*age),age*1.5,Color(tone,0.65*(1.-age)))
	for j in 10:
		var unit:=Vector2.from_angle(j*2.4)
		var v:=smoothstep(.02*j,.84,age)
		var at:=pos+unit*v*(14+j%5*6)
		at.y+=v*(v*37-34) if i==0 else -v*25
		if v>0 and v<1:
			Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_rock_shard_%d.png"%(j%3),at,Vector2.ONE*(10.0-v*5.0),j+v*6.0,Color(tone.lerp(Color.WHITE,0.3),1-v))
			if j%3==0:_spark(c,at,2.2*(1.-v),tone)
