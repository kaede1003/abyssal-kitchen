extends RefCounted
## Decorative only. Thin trails sit behind the body so a lock and its
## already-spent lanes remain readable. All offsets are in chamber space.
const Stage=preload("res://game/world/warden_stage.gd")


static func _velocity(m:Dictionary)->Vector2:
	if m.state=="idle":return Vector2(m.hunt_vx,m.hunt_vy)
	if m.state!="strike" or m.hunt_move=="" or m.hunt_path.is_empty():return Vector2.ZERO
	var clock:=float(m.window)-float(m.timer)
	var previous:Array=m.hunt_path[0]
	for i in range(1,m.hunt_path.size()):
		var next:Array=m.hunt_path[i]
		var u:=inverse_lerp(previous[2],next[2],clock)
		if u<1:
			var displacement:=Vector2(next[0]-previous[0],next[1]-previous[1])
			return displacement*6.*u*(1.-u)/(next[2]-previous[2])
		previous=next
	return Vector2.ZERO


static func _line(c:CanvasItem,p:Vector2,dir:Vector2,strength:float,t:float,tint:Color)->void:
	var n:=dir.orthogonal()
	for i in 9:
		var phase:=fposmod(t*(1.43+i*.1)+i*.393,1)
		var drift:=n*((i-4)*6+2*sin(t*7+i))
		var tip:=(p+drift-dir*(19+phase*48*strength)).round()
		var tail:=(tip-dir*(7+12*strength)*sin(phase*PI)).round()
		var alpha:=sin(phase*PI)*strength
		c.draw_line(tip,tail,Color(tint,.36*alpha),1.1)
		Stage.dot(c,tip,.8,Color(Stage.LIGHT,.85*alpha))


static func _spray(c:CanvasItem,p:Vector2,t:float,tint:Color,strength:float,foam:bool)->void:
	for i in 13:
		var q:=fposmod(t*(2.1+i*.071)+.43*i,1)
		var point:=p+Vector2((i%2*2-1)*(18+q*(18+2*i)),q*5-sin(PI*q)*(5+i))
		var scale:=.7+(1.-q)*1.6
		var shade:=Color(tint,(1.-q)*.8*strength)
		if foam:
			c.draw_arc(point,scale,0,TAU,6,shade,.9)
		else:
			Stage.dot(c,point,scale,shade)
		if i%3==0:Stage.dot(c,point-Vector2.ONE,.64,Color(Stage.LIGHT,.55*strength))


static func draw(b,f,c:CanvasItem,t:float,m:Dictionary)->void:
	if not m.has("hunt_form") or not m.wake:return
	var cam:Vector2=f.dive.view.cam
	var p:Vector2=m.p-cam
	var tint:=Stage.tint(b.no)
	if m.hunt_form=="perch" and m.state in ["idle","charge","strike"]:
		var hook:Vector2=f._trace(m.p,Vector2.UP,86)
		if hook.y>b.origin.y-164 and hook.y<m.p.y-19:
			var a:=hook-cam
			var strip:=PackedVector2Array([a,a.lerp(p,.55)+Vector2(sin(4*t)*2,0),p])
			c.draw_polyline(strip,Color(Stage.INK,.78),2.5)
			c.draw_polyline(strip,Color(tint,.78),1.)
			Stage.gem(c,a+Vector2.DOWN*3,2.3,tint)
	var v:=_velocity(m)
	if v.length_squared()<1600:return
	var strength:=minf(1.,v.length()*.006)
	_line(c,p,v.normalized(),strength,t,tint)
	if m.hunt_form=="tide" and m.hunt_ground!="dry":
		var level:float=b.origin.y-19
		if not m.lanes.is_empty() and m.hunt_move!="":level=m.lanes[0].y+4
		if absf(m.p.y-level)<35 and f.dive.cave.fluid_at(Vector2(m.p.x,level+3))!="air":
			_spray(c,Vector2(p.x,level-cam.y),t,tint,strength,true)
	elif m.hunt_form in ["rush","burrow"]:
		var ground:Vector2=f._trace(m.p,Vector2.DOWN,52)
		if ground.y-m.p.y<51:_spray(c,ground-cam,t,tint,strength,false)
