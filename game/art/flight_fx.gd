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
const BOMB_CORE_PATH:="res://game/art/v38/vfx/vfx_bomb_core.png"
const ORB_SPARK_PATH:="res://game/art/v38/vfx/vfx_orb_spark.png"
const ENERGY_BOLT_PATH:="res://game/art/v38/vfx/vfx_energy_bolt.png"
const SHOCK_RING_PATH:="res://game/art/v38/vfx/shockwave_ring.png"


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
			Light.ribbon(c,a,end,2+progress*4,Color(heat,progress*.5))
			c.draw_line(a,end,Color(dye,progress*.75),.55+1.64*w)
			c.draw_line(a,end,Color(GOLD if lob else WHITE,w),.37+.61*progress)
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
	var clock:=t if Game.settings.motion else 0.0
	Stage.halo(c,p,17,heat,.43)
	Stage.halo(c,p,8,dye,.65)
	if lob:
		# Commercial riveted brass-and-plasma explosive depth-charge warhead.
		var burn:=1.0-clampf(b.left/maxf(1.0,b.gun.reach),0.0,1.0)
		var core_sz:=13.5+burn*2.0
		Stage.draw_sprite(c,BOMB_CORE_PATH,p,Vector2(core_sz,core_sz),clock*7.5,Color.WHITE.lerp(GOLD,burn*.35))
		Stage.dot(c,p,1.6+burn*1.2,WHITE)
	else:
		# Commercial luminous arcane plasma orb core with orbital energy rings.
		var orb_sz:=16.5+1.4*sin(clock*12.0)
		Stage.draw_sprite(c,ORB_SPARK_PATH,p,Vector2(orb_sz,orb_sz),clock*4.8,COLD.lerp(WHITE,.36))
		Stage.glint(c,p,2.6,WHITE)


static func whip(c:CanvasItem,path:PackedVector2Array,cam:Vector2,t:float,available:int,remaining:float)->void:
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
		if i>start and available>0:
			Light.ribbon(c,path[i-1]-cam,p,6.0,Color(INDIGO,.52))
		if Game.settings.motion and i%3==0:
			Stage.dot(c,p+offset*1.7,.67,COLD)
	# The bright spine is the contact path. Coloured fringes stay faint.
	var head:=points[-1]
	if available==0:
		c.draw_polyline(points,Color(INDIGO,.58),1.35)
		Stage.dot(c,head,1.5,MAGENTA)
		return
	if Game.settings.motion:
		c.draw_polyline(side_a,Color(COLD,.60),.84)
		c.draw_polyline(side_b,Color(MAGENTA,.73),.95)
	c.draw_polyline(points,Color(MAGENTA,.76),2.6)
	c.draw_polyline(points,WHITE,1.14)
	# One bead per remaining contact. Consuming a charge removes a bead.
	# The spine cools completely after the third hit until the next pulse.
	if points.size()>5:
		for j in available:
			var q:=(.25+j+.42*(1.0-remaining))/3.0*(points.size()-1)
			var k:=mini(points.size()-2,floori(q))
			var center:=points[k].lerp(points[k+1],q-k)
			var angle:=points[k].angle_to_point(points[k+1])
			Stage.halo(c,center,7,COLD,.35)
			Stage.draw_sprite(c,ORB_SPARK_PATH,center,Vector2(9.0,9.0),angle+phase*.4,COLD.lerp(WHITE,.35))
	var tip_dir:=points[maxi(0,points.size()-2)].angle_to_point(head)
	Stage.halo(c,head,10,MAGENTA,.60)
	Stage.draw_sprite(c,ENERGY_BOLT_PATH,head,Vector2(15.0,8.5),tip_dir,MAGENTA.lerp(COLD,.45))
	Stage.draw_sprite(c,ORB_SPARK_PATH,head,Vector2(12.0,12.0),phase*.5,COLD.lerp(WHITE,.4))


static func burst(c:CanvasItem,e:Dictionary,cam:Vector2)->void:
	var p:Vector2=e.p-cam
	var u:float=e.age/e.ttl
	var fade:=1.0-smoothstep(.18,1.0,u)
	var radius:=1.0-(1.0-u)*(1.0-u)
	var lob:bool=e.lob
	var dye:=HOT if lob else COLD
	var secondary:=GOLD if lob else INDIGO
	Stage.halo(c,p,24,dye,.36*fade)
	if not Game.settings.motion:radius=1.0
	var ring_d:=16.0+radius*34.0
	Stage.draw_sprite(c,SHOCK_RING_PATH,p,Vector2(ring_d,ring_d),u*3.2,Color(dye.lerp(WHITE,.35),fade*.82))
	if not lob:
		for target:Vector2 in e.ends:
			var at:=target-cam
			Light.ribbon(c,p,at,6,Color(INDIGO,fade*.62))
			c.draw_line(p,at,Color(COLD,.85*fade),2.0*fade)
			c.draw_line(p,at,Color(WHITE,fade),.89*fade)
			Stage.glint(c,at,2.9*fade,COLD)
		if not Game.settings.motion:return
	if lob:
		var rim:PackedVector2Array=e.rim
		for i in rim.size():
			var a:=p+rim[i]*radius
			var b:=p+rim[(i+1)%rim.size()]*radius
			if a.distance_squared_to(b)>130 or a.distance_squared_to(b)<.2:continue
			c.draw_line(a,b,Color(HOT,.42*fade),2.15*fade+.2)
			c.draw_line(a,b,Color(GOLD,fade),.81*fade+.2)
			if i%3==1:Stage.dot(c,a,.92*fade,Color(WHITE,fade))
		if not Game.settings.motion:return
	else:
		Stage.draw_sprite(c,ORB_SPARK_PATH,p,Vector2(22.0+radius*16.0,22.0+radius*16.0),-u*4.0,Color(COLD.lerp(WHITE,.3),fade*.78))
	var count:=int(e.rim.size())/2 if lob else 7
	for i in count:
		var ray:Vector2=e.rim[2*i] if lob else Vector2.from_angle(i*TAU/count+.4+u*.44)*19
		if ray.length_squared()<16:continue
		var tip:=p+ray*radius*(.89+.1*sin(i*7.1))
		if lob:
			var at:=p.lerp(tip,.69)
			var r:=maxf(.1,(2.2+cos(i*5.4)*.75)*fade)
			Stage.dot(c,at,r,Color(HOT,fade*.86))
			Stage.dot(c,at,r*.55,Color(GOLD,fade))
		c.draw_line(tip.lerp(p,.24*fade),tip,Color(secondary,fade),1.07)
		Stage.dot(c,tip,.85,Color(WHITE,fade))
	Stage.dot(c,p,3.65*fade,Color(secondary,.58*fade))
	Stage.dot(c,p,1.84*fade,Color(WHITE,fade))
