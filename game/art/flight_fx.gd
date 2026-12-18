extends RefCounted
## Flight, contact and discharge are drawn from the simulation snapshots.
## Pellet glints and heat filaments do not run a second collision model.
const Stage=preload("res://game/world/warden_stage.gd")
const Light=preload("res://game/art/salvo_light.gd")
const HOT:=Color("ff7039")
const COLD:=Color("43ebff")
const WHITE:=Color("fffde9")
const MAGENTA:=Color("f24bff")
const INDIGO:=Color("5c55fa")
const GOLD:=Color("ffd766")


static func ball(c:CanvasItem,b:Dictionary,cam:Vector2,t:float)->void:
	var p:Vector2=b.p-cam
	var lob:bool=b.gun.id=="scatter"
	var dye:=HOT if lob else COLD
	var heat:=Color("e72b36") if lob else INDIGO
	var trail:PackedVector2Array=b.trail
	var n:=trail.size()
	if Game.settings.motion:
		for i in range(1,n):
			var progress:=float(i)/n
			var a:=trail[i-1]-cam
			var end:=trail[i]-cam
			var w:=progress*progress
			var normal:=a.direction_to(end).orthogonal()
			Light.ribbon(c,a,end,4+progress*7,Color(heat,progress*.7))
			c.draw_line(a,end,Color(dye,progress*.75),1+3*w)
			c.draw_line(a,end,Color(GOLD if lob else WHITE,w),.55+progress)
			var off:=normal*(2+sin(i*1.3-t*12)*4)
			if i%3==0:
				Stage.dot(c,a+off,.72,Color(GOLD if lob else COLD,progress))
			if lob:
				# Hot cinders peel upwards away from the ballistic arc.
				var ash:=a+off*1.4-Vector2(0,14*(1-progress))
				Stage.dot(c,ash,1.4-progress*.56,Color(heat,progress*.62))
				Stage.dot(c,ash+Vector2.UP,.57,Color(GOLD,progress))
			else:
				var wave:=sin(i*.79-t*19.0)
				var wake:=a+normal*wave*progress*6
				var tip:=end+normal*sin((i+1)*.79-t*19.0)*progress*6
				c.draw_line(wake,tip,Color(MAGENTA,progress*.8),1.05)
				c.draw_line(2*a-wake,2*end-tip,Color(COLD,progress*.85),1.15)
	Stage.halo(c,p,26,heat,.50)
	Stage.halo(c,p,12,dye,.67)
	if lob:
		# Brass seams rotate with the warhead. Embers expose the fuse
		# even when the projectile is crossing an orange rock face.
		c.draw_circle(p,5.1,Color("682343"))
		c.draw_circle(p,4.1,HOT)
		c.draw_circle(p,3.25,GOLD)
		for i in 3:
			var axis:=Vector2.from_angle(t*9.0+i*TAU/3)
			var side:=axis.orthogonal()
			c.draw_line(p+axis*2+side*2,p+axis*3.5,Color("842946"),1.7)
			c.draw_line(p+axis*3.5,p+axis*3-side*2,GOLD,1.5)
			Stage.dot(c,p+axis*5,.82,WHITE)
		Stage.dot(c,p,1.55,WHITE)
	else:
		# Two thin orbital rings alternately cross in front of the core.
		for side in [-1,1]:
			var theta:float=float(side)*(.72+sin(t*10)*.38)
			var ray:=Vector2.from_angle(theta)
			for i in 17:
				var a:float=i*TAU/17+t*side*7
				var pt:=p+ray*cos(a)*9.4+ray.orthogonal()*sin(a)*3.9
				var ink:=Color("a97cff") if side<0 else COLD
				Stage.dot(c,pt,.65,Color(ink,.7+.3*cos(a)))
				if i==0:Stage.dot(c,pt,1.0,WHITE)
		c.draw_circle(p,6.9,Color("3445da"))
		c.draw_circle(p,5.8,COLD)
		c.draw_circle(p,4.3,Color("daf8ff"))
		c.draw_circle(p+Vector2(-.65,-.85),2.55,WHITE)


static func whip(c:CanvasItem,path:PackedVector2Array,cam:Vector2,t:float)->void:
	if path.size()<2:return
	var points:=PackedVector2Array()
	var side_a:=PackedVector2Array()
	var side_b:=PackedVector2Array()
	# Start on the actual hand. A cable shortened by nearby terrain
	# always shows the hot end, even if it is shorter than the barrel.
	var start:=0 if path.size()<4 else 2
	var phase:=t*17 if Game.settings.motion else 0.0
	for i in range(start,path.size()):
		var p:=path[i]-cam
		var normal:=path[maxi(0,i-1)].direction_to(path[mini(i+1,path.size()-1)]).orthogonal()
		var scale:=float(i-start)/maxi(1,path.size()-1-start)
		var offset:=normal*sin(i*.85-phase)*sin(PI*scale)*4.3
		points.append(p)
		side_a.append(p+offset)
		side_b.append(p-offset)
		if i>start:
			Light.ribbon(c,path[i-1]-cam,p,12.0,Color(INDIGO,.65))
			if i%5==0:Stage.halo(c,p,18,MAGENTA,.20)
		if Game.settings.motion and i%3==0:
			Stage.dot(c,p+offset*1.7,.67,COLD)
	# The bright spine is the contact path. Coloured fringes stay faint.
	c.draw_polyline(side_a,Color(COLD,.67),1.15)
	c.draw_polyline(side_b,Color(MAGENTA,.75),1.3)
	c.draw_polyline(points,Color(MAGENTA,.63),4.6)
	c.draw_polyline(points,Color("ffaeff"),2.8)
	c.draw_polyline(points,WHITE,1.35)
	# The moving knots expose the delay from wrist to tip during reversal.
	if Game.settings.motion and points.size()>5:
		for j in 2:
			var q:=fposmod(phase*.13+j*.5,1.0)*(points.size()-1)
			var k:=mini(points.size()-2,floori(q))
			var center:=points[k].lerp(points[k+1],q-k)
			var angle:=points[k].angle_to_point(points[k+1])
			var tone:=COLD if j==0 else MAGENTA
			Stage.halo(c,center,9,tone,.44)
			Stage.gem(c,center,3.15,tone,angle)
	var head:=points[-1]
	Stage.halo(c,head,16,MAGENTA,.71)
	Stage.halo(c,points[0],14,INDIGO,.46)
	Stage.glint(c,head,5.0,COLD)
	for i in 4:
		var axis:=Vector2.from_angle(i*PI/2+phase*.42)
		var point:=head+axis*(4.2+sin(phase)*1.2)
		c.draw_line(point,point+axis.orthogonal()*1.6,COLD,1.2)


static func burst(c:CanvasItem,e:Dictionary,cam:Vector2)->void:
	var p:Vector2=e.p-cam
	var u:float=e.age/e.ttl
	var fade:=1.0-smoothstep(.18,1.0,u)
	var radius:=1.0-(1.0-u)*(1.0-u)
	var lob:bool=e.lob
	var dye:=HOT if lob else COLD
	var secondary:=GOLD if lob else INDIGO
	Stage.halo(c,p,38,dye,.47*fade)
	if not lob:
		for target:Vector2 in e.ends:
			var at:=target-cam
			Light.ribbon(c,p,at,11,Color(INDIGO,fade*.80))
			c.draw_line(p,at,Color(COLD,.85*fade),3.6*fade)
			c.draw_line(p,at,Color(WHITE,fade),1.25*fade)
			Stage.glint(c,at,4.5*fade,COLD)
	if not Game.settings.motion:return
	if lob and e.has("rim") and not e.rim.is_empty():
		var rim:PackedVector2Array=e.rim
		for i in rim.size():
			var a:=p+rim[i]*radius
			var b:=p+rim[(i+1)%rim.size()]*radius
			if a.distance_squared_to(b)>130 or a.distance_squared_to(b)<.2:continue
			c.draw_line(a,b,Color(HOT,.48*fade),3.8*fade+.2)
			c.draw_line(a,b,Color(GOLD,fade),1.1*fade+.2)
			if i%3==1:Stage.dot(c,a,1.05*fade,Color(WHITE,fade))
	elif not lob:
		# The split lasers leave the two orbits expanding from the core.
		for side in [-1,1]:
			var axis:=Vector2.from_angle(side*(.71+u*.52))
			var path:=PackedVector2Array()
			for j in 19:
				var phi:=TAU*j/18
				var r:=9+radius*16
				path.append(p+axis*cos(phi)*r+axis.orthogonal()*sin(phi)*r*.29)
			c.draw_polyline(path,Color(INDIGO if side<0 else COLD,fade),1.3)
	var count:=12 if lob else 7
	for i in count:
		var axis:=Vector2.from_angle(i*TAU/count+.4+u*.44)
		var offset:=radius*(1+sin(i*7.1)*.13)
		if lob:
			var at:=p+axis*offset*21
			var r:=maxf(.1,(7+cos(i*5.4)*2)*fade)
			c.draw_circle(at,r,Color("ff473a",fade*.68))
			c.draw_circle(at,r*.7,Color(HOT,fade))
			Stage.dot(c,at,1.45*fade,Color(GOLD,fade))
		var tip:=p+axis*offset*(36 if lob else 19)
		c.draw_line(tip-axis*fade*7,tip,Color(secondary,fade),1.4)
		Stage.dot(c,tip,.85,Color(WHITE,fade))
	c.draw_circle(p,9.0*fade,Color(secondary,.63*fade))
	c.draw_circle(p,5.2*fade,Color(WHITE,fade))
