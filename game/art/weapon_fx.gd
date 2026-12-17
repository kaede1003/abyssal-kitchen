extends RefCounted
## Recorded from the very same world-space rays used to damage the targets.
## No retargeting a moving enemy after a shot. Cosmetic sparks never fire hits.
const Arsenal=preload("res://game/world/arsenal.gd")
const Fire=preload("res://game/world/weapon_fire.gd")
const LIFE:={"blade":.20,"pulse":.145,"scatter":.21,"lance":.29,"arc":.29}
const IVORY:=Color("fffae4")


static func fire(view, gun:Dictionary, direction:Vector2, rays:PackedVector2Array) -> void:
	var d=view.dive
	var id:String=gun.id
	var tone:Color=Arsenal.TINT[id]
	var fx:={"kind":"salvo","id":id,"age":0.0,"ttl":LIFE[id],"color":tone,
		"a":d.actor,"rays":rays,"fan":PackedVector2Array()}
	if id=="blade":
		var n:=28
		var side:=1.0 if d.facing>0 else -1.0
		for i in n+1:
			var phi:float=side*Fire.BLADE_HALF*(2.0*i/n-1.0)
			var end:Vector2=d.fauna._trace(d.actor,direction.rotated(phi),gun.reach)
			fx.fan.append(end)
	else:
		for i in range(1,rays.size(),2):
			view.burst(rays[i],tone,2 if id=="scatter" else 4,28.0)
		if id=="lance":view.quake(1.15)
	view._effects.append(fx)


static func draw(c:CanvasItem, cam:Vector2, e:Dictionary) -> void:
	var u:float=e.age/e.ttl
	var width:=clampf(float(e.get("width",1.0)),.15,8.0)
	var color:=Color(e.color,1.0-u*u)
	if e.id=="blade":
		_edge(c,cam,e,u,color,width)
		return
	var rays:PackedVector2Array=e.rays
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


static func _stroke(c:CanvasItem, line:PackedVector2Array, color:Color, r:float) -> void:
	c.draw_polyline(line,Color(color,color.a*.17),r*5.2)
	c.draw_polyline(line,Color(color,color.a*.49),r*2.6)
	c.draw_polyline(line,Color(color,color.a*.99),r*1.6)
	c.draw_polyline(line,Color(IVORY,color.a),r*.75)


static func _point(c:CanvasItem,p:Vector2,color:Color,s:float) -> void:
	var v:=p.round()
	c.draw_circle(v,s*1.36,Color(color,color.a*.19))
	c.draw_line(v-Vector2(s,0),v+Vector2(s,0),color,1.4)
	c.draw_line(v-Vector2(0,s),v+Vector2(0,s),color,1.4)
	c.draw_rect(Rect2(v-Vector2.ONE,Vector2(2,2)),Color(IVORY,color.a))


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
	if hot.size()>1:_stroke(c,hot,color,1.48*width)
	_point(c,fan[roundi(front*(fan.size()-1))]-cam,color,3.5)


static func _pulse(c:CanvasItem,a:Vector2,b:Vector2,color:Color,u:float,factor:float) -> void:
	var head:=a.lerp(b,minf(1.0,u*4.2))
	c.draw_line(a,b,Color(color,color.a*.65),1.1*factor)
	_stroke(c,PackedVector2Array([a.lerp(head,u),head]),color,1.43*factor)
	_point(c,head,color,4.2*(1-u*.5))


static func _pellet(c:CanvasItem,a:Vector2,b:Vector2,color:Color,u:float,idx:int,factor:float) -> void:
	var q:=minf(1,u*2.3+.06*(idx%3))
	var tip:=a.lerp(b,q)
	var trail:=a.lerp(b,maxf(0.0,q-.37*(1-u)))
	c.draw_line(a,b,Color(color,color.a*.36),factor)
	_stroke(c,PackedVector2Array([trail,tip]),color,.93*factor)
	_point(c,tip,color,2.3)


static func _rail(c:CanvasItem,a:Vector2,b:Vector2,color:Color,u:float,factor:float) -> void:
	var normal:=a.direction_to(b).orthogonal()
	var width:=(1.85*(1-u)+.56)*factor
	_stroke(c,PackedVector2Array([a,b]),color,width)
	for s in [-1,1]:
		var side:Vector2=normal*(2.3+u*6.0)*s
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
	_stroke(c,path,color,1.05*factor)
	_point(c,b,color,4.1)
