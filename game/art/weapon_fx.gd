extends RefCounted
## Recorded from the very same world-space rays used to damage the targets.
## No retargeting a moving enemy after a shot. Cosmetic sparks never fire hits.
const Light=preload("res://game/art/salvo_light.gd")
const Stage=preload("res://game/world/warden_stage.gd")
const Arsenal=preload("res://game/world/arsenal.gd")
const Fire=preload("res://game/world/weapon_fire.gd")
const LIFE:={"blade":.20,"pulse":.17,"scatter":.22,"lance":.26,"arc":.24}
const IVORY:=Color("fffae4")
const ARC_SPARK_PATH:="res://game/art/v23/vfx/lightning_orb_spark.png"
const ARC_IMPACT_PATH:="res://game/art/v23/vfx/lightning_impact_burst.png"
const MUZZLE_FLASH_PATH:="res://game/art/v38/vfx/muzzle_flash.png"
const ENERGY_BOLT_PATH:="res://game/art/v38/vfx/vfx_energy_bolt.png"
const SHOCK_RING_PATH:="res://game/art/v38/vfx/shockwave_ring.png"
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


static func fire(view, gun:Dictionary, direction:Vector2, rays:PackedVector2Array) -> void:
	var d=view.dive
	var id:String=gun.id
	var tone:Color=Arsenal.TINT[id]
	var fx:={"kind":"salvo","id":id,"age":0.0,"ttl":LIFE[id],"color":tone,
		"a":d.actor,"direction":direction,"rays":rays,"walls":PackedInt32Array(),"fan":PackedVector2Array()}
	if id=="blade":
		var n:=28
		var side:=1.0 if d.facing>0 else -1.0
		for i in n+1:
			var phi:float=side*Fire.BLADE_HALF*(2.0*i/n-1.0)
			var end:Vector2=d.fauna._trace(d.actor,direction.rotated(phi),gun.reach)
			fx.fan.append(end)
	else:
		for i in range(1,rays.size(),2):
			var probe:=rays[i]+rays[i-1].direction_to(rays[i])*2.1
			var wall:Vector2i=d.tile_at(probe)
			if d.cave.solid(wall.x,wall.y):
				fx.walls.append(i)
		if id=="lance":view.quake(.70)
	fx.banks=Light.reflectors(d,fx)
	view._effects.append(fx)


static func draw(c:CanvasItem, cam:Vector2, e:Dictionary) -> void:
	var u:float=clampf(e.age/e.ttl,0,1)
	var width:=clampf(float(e.get("width",1.0)),.15,8.0)
	var color:=Color(e.color,1.0-smoothstep(.21,1.0,u))
	var quiet:bool=not Game.settings.motion
	if e.id=="blade":
		_edge(c,cam,e,u,color,width,quiet)
		return
	var rays:PackedVector2Array=e.rays
	if not quiet and not rays.is_empty():
		var middle:=rays.size()/4*2 if e.id=="scatter" else 0
		var reach:=rays[middle].distance_to(rays[middle+1])
		var tip:Vector2=e.a+e.direction*minf(16.0 if e.id=="lance" else 12.0,reach*.53)-cam
		_muzzle(c,tip,e.direction,e.id,color,u,reach,width)
	for i in range(0,rays.size(),2):
		var a:Vector2=rays[i]-cam
		var b:Vector2=rays[i+1]-cam
		var length:=a.distance_to(b)
		if length<.5:continue
		var direction:=a.direction_to(b)
		if i==0 or e.id=="scatter":
			a+=direction*minf(12.0,length*.53)
		if quiet:
			c.draw_line(a,b,Color(color,color.a*.72),1.1*width)
			Stage.dot(c,b,1.0*width,Color(IVORY,color.a))
			continue
		match e.id:
			"pulse":_pulse(c,a,b,color,u,width)
			"scatter":_pellet(c,a,b,color,u,i,width)
			"lance":_rail(c,a,b,color,u,width)
			"arc":_bolt(c,a,b,color,u,i,width)
		if e.walls.has(i+1):
			_wall(c,b,direction,color,u,e.id=="scatter")


static func _muzzle(c:CanvasItem,p:Vector2,d:Vector2,id:String,tint:Color,u:float,reach:float,width:float)->void:
	var heat:=1.0-smoothstep(.02,.62,u)
	if heat<=0.01:return
	var span:=minf(reach*.44,(15 if id=="scatter" else 18 if id=="lance" else 11.5)*heat)
	if span<.5:return
	var normal:=d.orthogonal()
	Stage.halo(c,p,span*1.45,tint,.52*heat)
	var mtex:=_tex(MUZZLE_FLASH_PATH)
	if mtex!=null:
		var mw:=maxf(8.0,span*1.45)
		var mh:=maxf(7.0,span*1.15*clampf(width,.65,1.65))
		c.draw_set_transform(p,d.angle(),Vector2.ONE)
		c.draw_texture_rect(mtex,Rect2(-mw*0.14,-mh*0.5,mw,mh),false,Color(tint.lerp(IVORY,.45),heat))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	var r:=clampf(span*.30*width,.36,10.5)
	for k in [-1,1]:
		var side:Vector2=normal*k
		var flank:=p+side*r
		if id=="scatter":
			var jet:=p+d*(span*.74)+side*r*1.82
			c.draw_line(p,jet,tint,1.85)
			c.draw_line(p,jet,Color(IVORY,heat),.82)
		elif id=="lance":
			var vent:=flank+side*(r*1.85)-d*3.4
			c.draw_line(flank,vent,tint,1.95)
			c.draw_line(flank,vent,Color(IVORY,heat),.98)
		elif id=="arc":
			Stage.spark(c,p,flank+side*r*1.52,u,tint)
	Stage.glint(c,p,2.6*heat,Color(IVORY,heat))


static func _stroke(c:CanvasItem, line:PackedVector2Array, color:Color, r:float) -> void:
	c.draw_polyline(line,Color(color,color.a*.26),r*3.4)
	c.draw_polyline(line,color,r*1.68)
	c.draw_polyline(line,Color(IVORY,color.a),r*.74)


## The fan is the sampled cutting sector, including every corner stopped
## by the cave. Broad cyan-aqua-gold Hi-Bit crescent smear with ivory razor edge.
static func _edge(c:CanvasItem,cam:Vector2,e:Dictionary,u:float,color:Color,width:float,quiet:bool) -> void:
	var fan:PackedVector2Array=e.fan
	var origin:Vector2=e.a-cam
	var front:=1.0-(1.0-u)*(1.0-u)
	var outer_cyan:=Color("46ecff",color.a)
	var mid_gold:=Color("ffd75a",color.a)
	for i in fan.size()-1:
		var a:=fan[i]-cam
		var b:=fan[i+1]-cam
		var q:float=(i+.5)/(fan.size()-1)
		# Always show the outer reach, even on a paused or quiet frame.
		c.draw_line(a,b,Color(outer_cyan,color.a*(.85 if quiet else .38)),1.15*width)
		if quiet:continue
		var weight:=clampf(1-(front-q)*1.70,0,1)*(1-smoothstep(.01,.13,q-front))
		if weight<.01 or absf((a-origin).cross(b-origin))<.1:continue
		var inner:=1.0-.44*weight
		var mid:=1.0-.20*weight
		c.draw_colored_polygon(PackedVector2Array([origin.lerp(a,inner),origin.lerp(a,mid),origin.lerp(b,mid),origin.lerp(b,inner)]),
			Color(outer_cyan,color.a*.46*weight))
		c.draw_colored_polygon(PackedVector2Array([origin.lerp(a,mid),a,b,origin.lerp(b,mid)]),
			Color(mid_gold,color.a*.58*weight))
		c.draw_line(a,b,outer_cyan,(.95+weight*2.4)*width)
		c.draw_line(origin.lerp(a,.965),origin.lerp(b,.965),Color(IVORY,color.a*weight),1.25*width)
		if i%5<3:
			var t:=inner-.06
			c.draw_line(origin.lerp(a,t),origin.lerp(b,t),Color(outer_cyan,color.a*weight*.85),width*.95)
		if i%3==1:
			var sp:=origin.lerp(a,lerpf(inner,0.96,fposmod(i*0.37+u,1.0)))
			Stage.dot(c,sp,(.85+weight*.65)*weight,Color(IVORY,color.a) if i%2==0 else mid_gold)
	if quiet:return
	var tip:=fan[roundi(front*(fan.size()-1))]-cam
	Stage.halo(c,tip,15.5,outer_cyan,color.a*.52)
	Stage.glint(c,tip,3.8*color.a,Color(IVORY,color.a))


## A discharge always leaves the resolved path on the first frame. The
## moving packet rides this path for a few frames without delaying damage.
static func _pulse(c:CanvasItem,a:Vector2,b:Vector2,color:Color,u:float,factor:float) -> void:
	var d:=a.direction_to(b)
	var q:=minf(1.0,.08+u*1.95)
	var head:=a.lerp(b,q)
	var fade:=color.a*(1-smoothstep(.43,.74,u))
	var tail:=a.lerp(head,clampf(2.05*u-.29,0,1))
	c.draw_line(a,b,Color(color,color.a*.40),.90*factor)
	var span:=minf(19.0,tail.distance_to(head))
	if span<.5 or fade<=.01:return
	Light.ribbon(c,tail,head,6.4*factor,Color("248bff",fade*.74),true)
	c.draw_line(tail.lerp(head,.42),head,Color(IVORY,fade),.88*factor)
	Stage.halo(c,head-d*span*.39,11.0,color,.58*fade)
	var btex:=_tex(ENERGY_BOLT_PATH)
	if btex!=null:
		var bw:=maxf(12.0,span*1.55)
		var bh:=maxf(6.5,span*0.62)*clampf(factor,.7,1.6)
		c.draw_set_transform(head,d.angle(),Vector2.ONE)
		c.draw_texture_rect(btex,Rect2(-bw*0.86,-bh*0.5,bw,bh),false,Color(color.lerp(IVORY,.35),fade))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	Stage.dot(c,head-d*span*.30,1.15*factor,Color(IVORY,fade))


static func _pellet(c:CanvasItem,a:Vector2,b:Vector2,color:Color,u:float,idx:int,factor:float) -> void:
	# Slightly staggered copper flechettes retain their own clipped ray.
	var q:=minf(1.0,u*(2.62+.27*(idx%3)))
	var tip:=a.lerp(b,q)
	var trail:=a.lerp(b,maxf(0.0,q-.36*(1-u)))
	var d:=a.direction_to(b)
	var fade:=color.a*(1-smoothstep(.42,.70,u))
	c.draw_line(a,b,Color(color,color.a*.32),.82*factor)
	var span:=minf(6.2,trail.distance_to(tip))
	if span<.5 or fade<=.01:return
	var mid:=tip-d*span*.43
	Light.ribbon(c,trail,tip,3.8*factor,Color("ff523b",fade*.68))
	c.draw_line(trail,mid,Color(color,.90*fade),1.2*factor)
	var btex:=_tex(ENERGY_BOLT_PATH)
	if btex!=null:
		var bw:=maxf(8.5,span*2.1)
		var bh:=maxf(4.5,span*0.92)*clampf(factor,.7,1.5)
		c.draw_set_transform(tip,d.angle(),Vector2.ONE)
		c.draw_texture_rect(btex,Rect2(-bw*0.86,-bh*0.5,bw,bh),false,Color(Color("ffca56").lerp(IVORY,.35),fade))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	c.draw_line(mid,tip,Color(IVORY,fade),1.05*factor)


static func _rail(c:CanvasItem,a:Vector2,b:Vector2,color:Color,u:float,factor:float) -> void:
	# A pierced shaft stays straight, with paired bow waves peeling
	# backwards as the distant end cools. Short stops have no extra rings.
	var d:=a.direction_to(b)
	var width:=(1.28*(1-u)*(1-u)+.64)*factor
	var length:=a.distance_to(b)
	_stroke(c,PackedVector2Array([a,b]),color,width)
	var rtex:=_tex(SHOCK_RING_PATH)
	var n:=mini(5,floori(length/26.0))
	for i in n:
		var q:=(i+.19+u*.47)/n
		var at:=a.lerp(b,q)
		var r:=(3.5+u*6.8)*factor
		var fade:=color.a*(1-u)
		if rtex!=null:
			c.draw_set_transform(at,d.angle(),Vector2.ONE)
			c.draw_texture_rect(rtex,Rect2(-r*0.42,-r*1.15,r*0.84,r*2.3),false,Color(Color("54ffdb").lerp(IVORY,.25),fade*.85))
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
	var head:=a.lerp(b,minf(1.,u*3.3))
	var span:=minf(24.,head.distance_to(a))
	if span<1.0:return
	var btex:=_tex(ENERGY_BOLT_PATH)
	if btex!=null:
		var bw:=maxf(14.0,span*1.25)
		var bh:=maxf(8.0,span*0.48)*clampf(factor,.7,1.5)
		c.draw_set_transform(head,d.angle(),Vector2.ONE)
		c.draw_texture_rect(btex,Rect2(-bw*0.88,-bh*0.5,bw,bh),false,Color(color.lerp(IVORY,.45),color.a))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _bolt(c:CanvasItem,a:Vector2,b:Vector2,color:Color,u:float,idx:int,factor:float) -> void:
	# A short blue return stroke moves along each violet branch. Its
	# start and end stay anchored to the actual chain contacts.
	var normal:=a.direction_to(b).orthogonal()
	var length:=a.distance_to(b)
	var span:=maxi(2,roundi(length/4.5))
	var phase:=floorf(u*4.0)
	var path:=PackedVector2Array([a])
	for i in range(1,span):
		var q:=float(i)/span
		var jitter:=sin(i*11.53+idx+phase*.93)*3.0+sin(i*8.33+phase*2)*1.8
		var p:=a.lerp(b,q)+normal*jitter*sin(PI*q)*minf(1,length*.08)
		path.append(p.round())
		if i%7==2 and length>22:
			var spur:=p+normal*signf(jitter)*3.6
			c.draw_polyline(PackedVector2Array([p,spur,spur+normal.rotated(.6)*jitter]),Color(color,color.a*.82),.86)
	path.append(b)
	_stroke(c,path,color,(1.42 if idx==0 else .96)*factor)
	var q:=clampf(u*1.86-idx*.05,0,1)
	var start:=roundi((1-q)*(path.size()-1))
	var end:=mini(start+2,path.size()-1)
	if end>start:
		c.draw_polyline(path.slice(start,end+1),Color("80faff",color.a),1.45*factor)
		Stage.dot(c,path[start],1.18*factor,Color(IVORY,color.a))
	# Multi-layered formal lightning orb sparks & impact bursts at contact/chain nodes
	var fade:=color.a*(1.0-u*0.55)
	var spark_tex:=_tex(ARC_SPARK_PATH)
	var impact_tex:=_tex(ARC_IMPACT_PATH)
	if spark_tex!=null and fade>0.02:
		var node_sz:=(9.5+3.0*(1.0-u))*factor
		var mid_pt:Vector2=path[start]
		c.draw_set_transform(mid_pt,u*9.0+float(idx),Vector2.ONE)
		c.draw_texture_rect(spark_tex,Rect2(-node_sz*0.5,-node_sz*0.5,node_sz,node_sz),false,Color(1.0,1.0,1.0,fade*0.88))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		if idx==0:
			var muzzle_sz:=node_sz*0.85
			c.draw_set_transform(a,-u*7.0,Vector2.ONE)
			c.draw_texture_rect(spark_tex,Rect2(-muzzle_sz*0.5,-muzzle_sz*0.5,muzzle_sz,muzzle_sz),false,Color(1.0,1.0,1.0,fade*0.76))
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
	if impact_tex!=null and fade>0.02:
		var imp_sz:=(16.5 if idx==0 else 13.5)*(0.85+0.3*(1.0-u))*factor
		c.draw_set_transform(b,-u*5.5+float(idx)*1.1,Vector2.ONE)
		c.draw_texture_rect(impact_tex,Rect2(-imp_sz*0.5,-imp_sz*0.5,imp_sz,imp_sz),false,Color(1.0,1.0,1.0,fade*0.92))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _wall(c:CanvasItem,p:Vector2,d:Vector2,tone:Color,u:float,small:bool)->void:
	# Only a stopped ray can throw these chips back toward the muzzle.
	var count:=3 if small else 9
	var span:=9.0 if small else 21.0
	for i in count:
		var q:=fposmod(.39+i*.618,1)
		var dir:Vector2=-d.rotated((q-.5)*2.85)
		var kick:=dir*span*(.6+.51*cos(1.3*i))
		var at:=p+kick*(1-(1-u)*(1-u))+Vector2.DOWN*7*u*u
		var tail:=at-kick*.38*(1-u)
		c.draw_line(tail,at,Color("ffbc57",tone.a),1.1)
		Stage.dot(c,at,.5+.42*q,Color(IVORY,tone.a))
	var hot:float=1-smoothstep(.06,.68,u)
	if hot>0:
		var rtex:=_tex(SHOCK_RING_PATH)
		if rtex!=null:
			var rd:=span*(0.65+0.85*u)
			c.draw_texture_rect(rtex,Rect2(p-Vector2(rd*0.5,rd*0.5),Vector2(rd,rd)),false,Color(tone.lerp(IVORY,.4),hot*0.78))
		var v:=d.orthogonal()*hot*span*.55
		c.draw_line(p-v,p+v,Color(IVORY,hot),1)
		Stage.halo(c,p,span,tone,.64*hot)
