extends RefCounted
## Recorded from the very same world-space rays used to damage the targets.
## No retargeting a moving enemy after a shot. Cosmetic sparks never fire hits.
const Light=preload("res://game/art/salvo_light.gd")
const Stage=preload("res://game/world/warden_stage.gd")
const Arsenal=preload("res://game/world/arsenal.gd")
const Fire=preload("res://game/world/weapon_fire.gd")
const LIFE:={"blade":.20,"pulse":.205,"scatter":.21,"lance":.29,"arc":.32}
const IVORY:=Color("fffae4")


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
				view.burst(rays[i],tone,2 if id=="scatter" else 4,28.0)
		if id=="lance":view.quake(1.15)
	fx.banks=Light.reflectors(d,fx)
	view._effects.append(fx)


static func draw(c:CanvasItem, cam:Vector2, e:Dictionary) -> void:
	var u:float=e.age/e.ttl
	var width:=clampf(float(e.get("width",1.0)),.15,8.0)
	var color:=Color(e.color,1.0-smoothstep(.21,1.0,u))
	if e.id=="blade":
		_edge(c,cam,e,u,color,width)
		return
	var rays:PackedVector2Array=e.rays
	if not rays.is_empty():
		var middle:=rays.size()/4*2 if e.id=="scatter" else 0
		var reach:=rays[middle].distance_to(rays[middle+1])
		var tip:Vector2=e.a+e.direction*minf(12.0,reach*.53)-cam
		_muzzle(c,tip,e.direction,e.id,color,u,reach,width)
	for i in range(0,rays.size(),2):
		var a:Vector2=rays[i]-cam
		var b:Vector2=rays[i+1]-cam
		var length:=a.distance_to(b)
		if length<.5:continue
		var direction:=a.direction_to(b)
		if i==0 or e.id=="scatter":
			a+=direction*minf(12.0,length*.53)
		match e.id:
			"pulse":_pulse(c,a,b,color,u,width)
			"scatter":_pellet(c,a,b,color,u,i,width)
			"lance":_rail(c,a,b,color,u,width)
			"arc":_bolt(c,a,b,color,u,i,width)
		if e.walls.has(i+1) and Game.settings.motion:
			_wall(c,b,direction,color,u,e.id=="scatter")


static func _muzzle(c:CanvasItem,p:Vector2,d:Vector2,id:String,tint:Color,u:float,reach:float,width:float)->void:
	var heat:=1.0-smoothstep(.02,.59,u)
	if heat<=0.01:return
	var span:=minf(reach*.4,(17 if id=="scatter" else 20 if id=="lance" else 11)*heat)
	if span<.5:return
	var normal:=d.orthogonal()
	var outer:=Color(tint,heat*.58)
	Stage.halo(c,p,span*1.72,tint,.56*heat)
	var r:=clampf(span*.26*width,.33,9)
	var tip:=p+d*span
	for k in [-1,1]:
		var side:Vector2=normal*k
		var flank:=p+side*r
		c.draw_colored_polygon(PackedVector2Array([p,flank,tip]),outer)
		Stage.dot(c,flank,r*.36,Color(IVORY,heat))
		if id=="scatter":
			var jet:=p+d*(span*.71)+side*r*1.68
			c.draw_line(p,jet,tint,1.55)
			c.draw_line(p,jet,Color(IVORY,heat),.67)
		elif id=="lance":
			var vent:=flank+side*(r*1.65)-d*3
			c.draw_line(flank,vent,tint,1.66)
			c.draw_line(flank,vent,Color(IVORY,heat),.85)
		elif id=="arc":
			Stage.spark(c,p,flank+side*r*1.37,u,tint)
	c.draw_line(p,tip,Color(IVORY,heat),1.4)


static func _stroke(c:CanvasItem, line:PackedVector2Array, color:Color, r:float) -> void:
	c.draw_polyline(line,Color(color,color.a*.17),r*5.2)
	c.draw_polyline(line,Color(color,color.a*.49),r*2.6)
	c.draw_polyline(line,Color(color,color.a*.99),r*1.6)
	c.draw_polyline(line,Color(IVORY,color.a),r*.75)


static func _point(c:CanvasItem,p:Vector2,color:Color,s:float) -> void:
	var v:=p.round()
	Stage.halo(c,v,s*2.35,color,color.a*.52)
	c.draw_line(v-Vector2(s*1.15,0),v+Vector2(s*1.15,0),color,1.4)
	c.draw_line(v-Vector2(0,s*1.15),v+Vector2(0,s*1.15),color,1.4)
	c.draw_line(v-Vector2(s*0.65,s*0.65),v+Vector2(s*0.65,s*0.65),Color(IVORY,color.a*.68),0.9)
	c.draw_line(v-Vector2(s*0.65,-s*0.65),v+Vector2(s*0.65,-s*0.65),Color(IVORY,color.a*.68),0.9)
	c.draw_circle(v,maxf(1.1,s*0.36),Color(IVORY,color.a))


static func _edge(c:CanvasItem,cam:Vector2,e:Dictionary,u:float,color:Color,width:float) -> void:
	var fan:PackedVector2Array=e.fan
	var origin:Vector2=e.a-cam
	var front:=1-pow(1-u,2)
	var hot:=PackedVector2Array()
	for i in fan.size()-1:
		var a:=fan[i]-cam
		var b:=fan[i+1]-cam
		var q:float=(i+.5)/(fan.size()-1)
		var glow:=maxf(0.0,1.0-absf(front-q)*2.9)
		var weight:float=color.a*(.1+.6*glow)
		if absf((a-origin).cross(b-origin))>.1:
			c.draw_colored_polygon(PackedVector2Array([origin.lerp(a,.35),a,b,origin.lerp(b,.35)]),Color(color,weight*.33))
			c.draw_colored_polygon(PackedVector2Array([origin.lerp(a,.83-.14*glow),a,b,origin.lerp(b,.83-.14*glow)]),Color(color,weight))
		c.draw_line(a,b,Color(color,weight+.13*color.a),1.7)
		if glow>.47:
			hot.append(a)
			if i==fan.size()-2:hot.append(b)
	if hot.size()>1:
		_stroke(c,hot,color,1.48*width)
		# Curved inner striations share the same occluded endpoints as the
		# cutting edge, including irregular tunnel corners.
		for scale in [.57,.74]:
			var band:=PackedVector2Array()
			for tip in hot:
				band.append(origin.lerp(tip,scale))
			c.draw_polyline(band,Color(color,color.a*.74),1.08*width)
		Stage.halo(c,origin.lerp(hot[hot.size()/2],.69),21,color,color.a*.32)
		for j in range(1,hot.size()):
			var taper:=sin(PI*(j-.5)/(hot.size()-1))
			var a:=origin.lerp(hot[j-1],.96)
			var b:=origin.lerp(hot[j],.96)
			c.draw_line(a,b,Color("fffad6",color.a),.7+2.1*taper)
			if j%3==0:
				Stage.dot(c,origin.lerp(a,.63-.14*taper),1,Color("ffdf64",color.a))
	_point(c,fan[roundi(front*(fan.size()-1))]-cam,color,3.5)


static func _pulse(c:CanvasItem,a:Vector2,b:Vector2,color:Color,u:float,factor:float) -> void:
	var d:=a.direction_to(b)
	var n:=d.orthogonal()
	var head:=a.lerp(b,minf(1.0,u*5.9))
	var fade:=1.0-u
	var tail:=a.lerp(head,u*u)
	Light.ribbon(c,tail,head,10.0*factor,Color("387bff",color.a*.75))
	_stroke(c,PackedVector2Array([tail,head]),color,(.65+1.66*fade)*factor)
	# A pair of tapered fins trails the main discharge. Their tips
	# cannot reach beyond the recorded contact.
	for signum in [-1,1]:
		var span:=minf(24.0,tail.distance_to(head))
		var wing:Vector2=n*signum*minf(3.8,span*.24)*fade
		c.draw_line(head-d*span+wing,head,Color("baffff",color.a*.86),1.0)
	_point(c,head,color,4.2*(1-u*.5))


static func _pellet(c:CanvasItem,a:Vector2,b:Vector2,color:Color,u:float,idx:int,factor:float) -> void:
	var q:=minf(1,u*5.9+.06*(idx%3))
	var tip:=a.lerp(b,q)
	var trail:=a.lerp(b,maxf(0.0,q-.37*(1-u)))
	c.draw_line(a,b,Color(color,color.a*.36),factor)
	var d:=a.direction_to(b)
	var flank:=d.orthogonal()*minf(1.8,trail.distance_to(tip)*.17)*(1-u)
	if flank.length()>.12:
		c.draw_colored_polygon(PackedVector2Array([trail,tip-d*2+flank,tip,tip-d*2-flank]),Color("ffb243",color.a))
	_stroke(c,PackedVector2Array([trail,tip]),color,1.18*factor)
	_point(c,tip,Color("ffce59",color.a),2.55)


static func _rail(c:CanvasItem,a:Vector2,b:Vector2,color:Color,u:float,factor:float) -> void:
	var normal:=a.direction_to(b).orthogonal()
	var width:=(3.65*(1-u)*(1-u)+.80)*factor
	var steps:=maxi(4,ceili(a.distance_to(b)/3.2))
	for signum in [-1,1]:
		var strand:=PackedVector2Array([a])
		for j in range(1,steps):
			var q:=float(j)/steps
			var wave:=sin(q*PI*4.0-u*7.8)*sin(q*PI)
			strand.append(a.lerp(b,q)+normal*wave*signum*(3.8+u*7))
		strand.append(b)
		c.draw_polyline(strand,Color("33ffbe",color.a*.52),2.8)
		c.draw_polyline(strand,Color(IVORY,color.a*.85),1.0)
	_stroke(c,PackedVector2Array([a,b]),color,width)
	for s in [-1,1]:
		var side:Vector2=normal*(2.3+u*5.0)*s
		c.draw_line(a+side,b+side,Color(color,color.a*(1-u)*.78),.68)
	for i in 4:
		var at:=a.lerp(b,(i+.15+u*.65)*.25)
		var p:=PackedVector2Array()
		for k in 17:
			var phi:=k*TAU/16
			p.append(at+normal*(sin(phi)*(4.4+u*6))+normal.orthogonal()*cos(phi)*1.9)
		c.draw_polyline(p,Color(color,color.a*(1-u)*.87),.88)
	_point(c,b,color,6.1)


static func _bolt(c:CanvasItem,a:Vector2,b:Vector2,color:Color,u:float,idx:int,factor:float) -> void:
	var normal:=a.direction_to(b).orthogonal()
	var span:=maxi(2,roundi(a.distance_to(b)/5.0))
	var path:=PackedVector2Array([a])
	for i in range(1,span):
		var phase:=floorf(u*4.0) if Game.settings.motion else 0.0
		var jitter:=sin(i*15.7+idx+phase*.93)*2.7+sin(i*8.33+phase*2)*1.8
		var p:=a.lerp(b,float(i)/span)+normal*jitter
		path.append(p.round())
		if i%6==2:
			var spur:=p+normal*signf(jitter)*4
			c.draw_polyline(PackedVector2Array([p,spur,spur+normal.rotated(.6)*jitter]),color,.67)
	path.append(b)
	_stroke(c,path,color,1.83*factor)
	_point(c,b,color,4.1)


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
		var v:=d.orthogonal()*hot*span*.55
		c.draw_line(p-v,p+v,Color(IVORY,hot),1)
		Stage.halo(c,p,span,tone,.64*hot)
