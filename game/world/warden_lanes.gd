extends RefCounted
## Target shapes are public commitments. A hollow coral trace is a warning,
## a bright solid core an impact. Locks go quiet when the cast is parried.
const DANGER := Color("ff7755")
const LIGHT := Color("fff6bb")
const INK := Color("160d27")
const SAFE := Color("86ffeb")
const Plumes = preload("res://game/world/warden_plumes.gd")
const FLOOD := ["poison","magma","surf","spore","sand","roll"]
const DROP := ["drip","cap","rock","shard","bone","cinder"]


func _band(c: CanvasItem, a: Vector2, b: Vector2, width: float, color: Color, edge: Color) -> void:
	if a.distance_squared_to(b)<0.01:
		c.draw_circle(a,width,color)
		c.draw_arc(a,width,0,TAU,42,edge,1.1)
		return
	var n := a.direction_to(b).orthogonal()*width
	c.draw_colored_polygon(PackedVector2Array([a+n,b+n,b-n,a-n]),color)
	c.draw_line(a+n,b+n,edge,0.8)
	c.draw_line(a-n,b-n,edge,0.8)
	var axis := (b-a).angle()
	for i in 2:
		var p := a if i==1 else b
		var start := axis + PI*i - PI/2
		# Hurt tests include both round caps. A player beyond the flat end
		# of the rectangle should still see that their feet are in danger.
		var cap := PackedVector2Array()
		for j in 15:
			cap.append(p + Vector2.from_angle(start + PI*j/14.)*width)
		c.draw_colored_polygon(cap, color)
		c.draw_arc(p,width,start,start+PI,15,edge,0.9)


func _arrow(c: CanvasItem, p: Vector2, heading: Vector2, scale: float, tone: Color) -> void:
	var n := heading.orthogonal()
	var turn := PackedVector2Array([p-(heading+n)*scale,p,p-(heading-n)*scale])
	c.draw_polyline(turn,INK,2.7)
	c.draw_polyline(turn,tone,1.15)


func _prop(c: CanvasItem, no: int, p: Vector2, angle: float, scale: float, alpha: float) -> void:
	var sprite := Plumes.texture(no)
	c.draw_set_transform(p, angle, Vector2.ONE * scale)
	c.draw_texture(sprite, -sprite.get_size()*.5, Color(Color.WHITE, alpha))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func _clock(art, c: CanvasItem, p: Vector2, r: float, t: float, q: float, shade: Color, clock: bool) -> void:
	if clock:
		for j in 12:
			var axis := Vector2.from_angle(j*TAU/12)
			c.draw_line(p+axis*(r-3.4),p+axis*(r-0.5),shade,0.8)
		var hand := Vector2.from_angle((2*q-0.5)*PI)
		c.draw_line(p,p+hand*r*0.75,INK,2.6)
		c.draw_line(p,p+hand*r*0.75,LIGHT,1.2)
		c.draw_line(p,p+Vector2.from_angle(t*0.44)*7,LIGHT,1.5)
	else:
		for side in [-1,1]:
			var orb := p + Vector2((1.0-q)*side*r*2.3,0)
			art.halo(c,orb,17,shade,0.54)
			c.draw_circle(orb,r*0.39,INK)
			c.draw_arc(orb,r*0.39,0,TAU,21,shade,1.2)
			_prop(c,11,orb,PI if side > 0 else 0.,.95,shade.a)
	c.draw_arc(p,r*0.73,-PI/2,-PI/2+TAU*maxf(0.01,q),36,LIGHT,1.1)


func _flow(art, c: CanvasItem, a: Vector2, b: Vector2, r: float, t: float, color: Color,
		shape: String, casting: bool, fade: float) -> void:
	# Keep the outer trace steady. Foam, dust and cinders rise from its
	# active side, with the crest travelling in the direction of the wave.
	var d := a.distance_to(b)
	if d<0.01: return
	var span := maxi(2,ceili(d / 3.0))
	var sign_x := signf(b.x-a.x)
	var edge := PackedVector2Array()
	var flame := shape=="magma"
	var sand := shape=="sand"
	var grain := shape in ["roll","spore"]
	if sand and absf(a.y-b.y)>4:
		var clock := maxf(0.01,1.0-fade)
		for j in 4:
			var point := a.lerp(b,minf(1., clock+j*0.18) if casting else j*0.23)
			art.gem(c,point,3.6,Color(color,fade),0.2*sin(t*9+j))
		return
	for i in range(span+1):
		var along := float(i)/span
		var p := a.lerp(b,along)
		var wave := sin(t*7-i*0.43)+0.53*cos(i*0.35-t*5)
		var crest := p-Vector2(0,r-1+wave*1.8)
		if casting:
			var swirl := sin(i*0.34-t*9.0)
			var rise := absf(sin(i*0.39+t*3))*8.0 if flame else 0.0
			crest.y += r*0.42 + swirl*3.6 - rise
			if sand: crest.y += along*8 - sin(along*PI)*9
		edge.append(crest.round())
		if i%3 == 0:
			var age := fposmod(t*1.4+i*0.312,1.0)
			var drop := crest+Vector2(sign_x*age*9,-sin(PI*age)*(17 if casting else 6))
			art.dot(c,drop,0.58+1.25*(1-age),Color(LIGHT if casting else color,0.83*fade*(1-age)))
		if casting and not grain:
			var lip := crest+Vector2(0,4.5+3*absf(wave))
			var rim := p+Vector2(0,r*0.47 + floor(sin(i*0.65-t*7)*3))
			c.draw_line(crest,rim,Color(color,0.39*fade),3.35)
			c.draw_line(crest,lip,Color(color,0.81*fade),3.5)
			if i%2==0: art.dot(c,crest,1.22,Color(LIGHT,fade))
			if i%7==0:
				art.halo(c,crest,16,color,0.36*fade)
				if flame or sand:
					art.gem(c,crest-Vector2(sign_x*2,4),2.6,Color(color,fade),-sign_x*0.43)
				else:
					c.draw_arc(crest+Vector2(sign_x*2,1),4.6,PI,TAU+0.4,9,Color(LIGHT,fade),1.7)
	if not grain:
		c.draw_polyline(edge,Color(LIGHT if casting else color,0.92*fade),1.2)
	elif shape=="roll":
		var rim := a.lerp(b,1.0-fade if casting else 0.50)
		for k in 7:
			var angle := t*4+TAU*k/7
			c.draw_arc(rim,r*0.72,angle,angle+0.62,4,Color(color,fade),1.6)
			if casting:
				var shard := rim+Vector2.from_angle(angle)*r*(1.25-fade*0.25)
				art.gem(c,shard,3.5,Color(color,fade),angle)
	else:
		for i in 13:
			var at := a.lerp(b,fposmod(i/13.0+t*0.27,1))
			var spot := at+Vector2(0,sin(i*2+t*6)*r*0.51)
			if casting:
				art.halo(c,spot,13,color,0.64*fade)
				art.dot(c,spot,1.7,Color(LIGHT,fade))
			c.draw_arc(spot,3.0+i%3,0,TAU,10,Color(color,fade),0.84)


func _glyph(art, c: CanvasItem, a: Vector2, b: Vector2, key: String, q: float, index: int, tint: Color, active: bool, t: float) -> void:
	var ray := a.direction_to(b)
	if key in DROP or key=="bolt":
		var head := a.lerp(b,1.0 if active else 0.04+q*0.22)
		match key:
			"cap": _prop(c,1,head,.23*sin(t*5),.84,tint.a)
			"drip": _prop(c,5,head,ray.angle()+PI*.5,.91,tint.a)
			"bone": _prop(c,12,head,.27*sin(t*4),.94,tint.a)
			"cinder": _prop(c,15,head,.31*sin(t*4),.73,tint.a)
			"bolt":
				if active: art.spark(c,a,b,t,tint)
				else: _prop(c,13,head,-.12,.94,tint.a)
			_: art.gem(c,head,5.0,tint,0.22*sin(3*t))
		var ledge := ray.orthogonal()*8.
		c.draw_line(b-ledge,b+ledge,Color(LIGHT,tint.a),1.2)
	elif key in ["chord","frost","shell"]:
		art.gem(c,a,5.3,tint,0.18*sin(t*4+index))
		art.gem(c,b,3.5,LIGHT,t)
	elif key=="vine":
		var bulge := a.lerp(b,0.25+q*0.65)
		if active:
			c.draw_line(a,b,Color("22533f",tint.a),4.1)
			c.draw_line(a,b,Color("c5db5f",tint.a),1.4)
		_prop(c,4,bulge,ray.angle()-PI*.5,.83,tint.a)
	elif key=="tongue":
		var end := a.lerp(b,1.0 if active else q*0.4)
		c.draw_line(a,end,Color("922950"),5.1)
		c.draw_line(a,end,Color("ff9db3"),2.6)
		c.draw_circle(end,3.7,Color("f07b9e"))
	elif key in ["spray","suction","shadow"]:
		for i in 11:
			var along := fposmod(t*1.23+i*0.091,1)
			var pos := a.lerp(b,along)+ray.orthogonal()*sin(i*3+t*11)*6
			art.dot(c,pos,1.25,tint)


func paint(art, beast, f, c: CanvasItem, m: Dictionary, cam: Vector2, t: float) -> void:
	var is_cast: bool = m.state == "strike"
	var time := float(m.window) - float(m.timer) if is_cast else -float(m.timer)
	var hue := Color(art.tint(beast.no))
	var warn := SAFE if m.brace else DANGER
	if beast.no==13: hue = Color("fd635e") if m.flow<0 else Color("6fdcff")
	if m.brace: hue = SAFE
	for i in m.lanes.size():
		var lane: Dictionary = m.lanes[i]
		if lane.has("cut") or lane.has("sweep") or lane.has("step"): continue
		var issued: bool = (m.fired & (1 << i)) != 0
		# Each line owns its countdown, including reverse-order clock
		# strikes. The last half-second always looks the same to the player.
		var remaining := maxf(0., float(lane.delay) - time)
		var q := clampf(1. - remaining / maxf(.01, m.duration), 0., 1.)
		var soon := 1. - smoothstep(0., .52, remaining)
		var fade := 1.0-clampf((time-lane.delay)/0.32,0.0,1.0) if issued else 1.0
		if fade<0.01: continue
		var tone := Color(hue, fade if issued else .58 + .42*q)
		var points: Array[Vector2] = beast.capsule(f,lane)
		var a := points[0]-cam
		var b := points[1]-cam
		var r: float = lane.r
		var key: String = lane.shape
		# Clip a suction line from the mouth, then animate the pull inward.
		if key == "suction":
			var swap := a
			a = b
			b = swap
		var light := tone if issued else warn.lerp(LIGHT, .36*soon if not m.brace else 0.)
		var axis := a.direction_to(b)
		var amount := (0.06 if key in FLOOD else 0.20)*fade if issued else (.025 + .046*q + .06*soon)
		var border: float = (0.17 if key in FLOOD else 0.74)*fade if issued else .29 + .24*q + .44*soon
		_band(c,a,b,r,Color(light,amount),Color(light,border))
		if key == "berry":
			for j in 7:
				var petal := a + Vector2.from_angle(t*0.31+j*TAU/7)*(r-3)
				c.draw_circle(petal,3.5,Color(INK,fade))
				c.draw_circle(petal,2.7,Color(tone,fade))
				art.dot(c,petal-Vector2.ONE,0.85,LIGHT)
		elif key in ["clock","eclipse"]:
			_clock(art,c,a,r,t,q,tone,key=="clock")
		elif key in FLOOD:
			_flow(art,c,a,b,r,t,light,key,issued,fade)
		if issued:
			if a.distance_squared_to(b)>0.01 and key not in FLOOD:
				if key in DROP:
					for k in 7:
						var chip := a.lerp(b,0.24+k*0.12)
						art.gem(c,chip,1.7+k*0.33,Color(tone,fade),0.13*sin(t*13+k))
					c.draw_line(a,b,Color(tone,0.45*fade),1.3)
				elif key=="shell":
					var shell := a.lerp(b,1.0-fade)
					c.draw_circle(shell,8,INK)
					for k in 3:
						c.draw_arc(shell,6-k*1.7,t*10,t*10+TAU-0.4,12,Color(LIGHT,fade),1.1)
				else:
					c.draw_line(a,b,Color(tone,0.44*fade),6.8)
					c.draw_line(a,b,Color(LIGHT,fade),2.3)
			art.halo(c,b,40,tone,0.55*fade)
			c.draw_arc(b,6+19*(1-fade),0,TAU,21,Color(tone,fade),1.45)
			art.glint(c,b,10*fade,LIGHT)
		else:
			if not axis.is_zero_approx():
				c.draw_dashed_line(a,b,Color(INK,.65 + .25*q),2.4,5.0)
				c.draw_dashed_line(a,b,Color(light,.58 + .4*q),1.05,5.0)
				var count := maxi(1,floori(a.distance_to(b)/47))
				for j in count:
					var along := (j+fposmod(t*1.24,1.0))/count
					_arrow(c,a.lerp(b,along),axis,2.6 + 1.2*soon,light)
			if key not in ["clock", "eclipse"]:
				var end := -PI/2 + TAU*maxf(q, .01)
				c.draw_arc(b,6,-PI/2,end,20,INK,2.5)
				c.draw_arc(b,6,-PI/2,end,20,LIGHT,1.2)
			if soon > 0. and not m.brace:
				# The closing ring touches the true danger radius on impact.
				c.draw_arc(b,r + 7.*(1. - soon),0,TAU,28,Color(light,.74*soon),1.2)
		if key not in ["clock","eclipse","berry"]:
			_glyph(art,c,a,b,key,q,i,tone,issued,t)
	if beast.no == 12 and not m.has("fury") and not m.has("tactic") and m.get("hunt_move","")=="":
		var p := Vector2(m.safe_x, beast.origin.y-5)-cam
		if m.get("tell","") != "":
			c.draw_rect(Rect2(p - Vector2(23,47),Vector2(46,47)),Color(SAFE,.08))
			for side in [-1,1]:
				var lip := p + Vector2(23*side,-47)
				c.draw_line(lip,lip + Vector2(-6*side,0),SAFE,1.6)
				c.draw_line(lip,lip + Vector2(0,7),SAFE,1.6)
		c.draw_line(p-Vector2(22,0),p+Vector2(22,0),INK,6.3)
		for j in 7:
			var bone := p+Vector2((j-3)*5.6,0)
			c.draw_rect(Rect2(bone-Vector2(2.4,1.5),Vector2(4.8,3.3)),Color("c9986c"))
			c.draw_rect(Rect2(bone-Vector2(2.4,1.9),Vector2(4.8,1.1)),LIGHT)
		c.draw_line(p-Vector2(20,3),p+Vector2(20,-3),SAFE,1.3)
		for side in [-1,1]:
			art.gem(c,p+Vector2(18*side,-5),3,SAFE)
