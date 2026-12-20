extends "res://game/world/gate_finale_ink.gd"
## A cascade down the broken auger and a pressure vessel that throws a
## second charge skyward. Both react to the sampled ledges of this shaft.
const Stone=preload("res://game/world/gate_finale_stone.gd")
const IRON=Color("543853")
const COPPER=Color("ff8e36")
const FLAME=Color("ff4628")


static func draw(c:CanvasItem,e:Dictionary,p:Vector2,g:Vector2,u:float,a:float,front:bool)->void:
	var t:=clampf(u/.58,0.,1.)
	var s:=smoothstep(.58,.97,u)
	if e.code==14:
		_auger(c,e,p,g,u,a,front)
	else:
		if u<.71:Stone.furnace(c,p,g,t,s,a*(1.-smoothstep(.53,.71,u)),front)
		_rupture(c,e,p,g,u,a,front)


static func _land(e:Dictionary,g:Vector2,x:float)->Vector2:
	var i:=clampi(12+roundi(x*.05),0,24)
	return g+Vector2(x,e.rock[i])


static func _auger(c:CanvasItem,e:Dictionary,p:Vector2,g:Vector2,u:float,a:float,front:bool)->void:
	var pressure:=smoothstep(.06,.48,u)*(1.-smoothstep(.54,.74,u))
	if not front:
		# Joints discharge in their physical order from tail to shoulder.
		var trail:PackedVector2Array=e.trace
		var prior:=Vector2.INF
		for j in range(trail.size()-1,-1,-1):
			var point:Vector2=e.origin+trail[j]
			var dt:=clampf(1.-float(j)/trail.size(),0.,1.)
			var k:=smoothstep(.04+.36*dt,.25+.36*dt,u)
			var spark:=a*sin(k*PI)
			if prior.distance_squared_to(point)<530.:
				c.draw_line(prior,point,Color("db4723",spark),8.)
				c.draw_line(prior,point,Color(IVORY,spark),1.6)
			if j%3==0:
				halo(c,point,33.,COPPER,spark)
				for i in 5:
					var v:=Vector2.from_angle(i*1.256+j)
					shard(c,point+v*35.*k,v*(4.-3.*k),2.,COPPER,spark)
			prior=point
		halo(c,p,104.,COPPER,pressure*.8)
		for side:float in [-1.,1.]:
			var contact:=_land(e,g,side*118.)
			var seed:=int(u*22.)+int(side)*31
			bolt(c,p,contact,seed,SKY,a*pressure)
			bolt(c,p,p+Vector2(side*53.,-65.),seed+19,SKY,a*pressure*.75)
		return
	for side:float in [-1.,1.]:
		var vein:=PackedVector2Array()
		for i in 12:
			var x:=side*(i*15.+5.)
			var foot:=_land(e,g,x)
			var alpha:=smoothstep(.24+.014*i,.41+.014*i,u)
			vein.append(foot+Vector2.UP*(2.+noise(i)*5.)*alpha)
			var delay:=.50+.023*i
			var k:=smoothstep(delay,delay+.21,u)
			var h:=sin(k*PI)*(32.+noise(i+int(side)*18)*62.)
			if h<.1:continue
			var v:=Vector2(side*(9.+noise(i)*17.),-h)
			var tip:=foot+v
			var broad:=Vector2(8.,0.)
			c.draw_colored_polygon(PackedVector2Array([foot-broad,tip-broad,tip+broad,foot+broad]),Color(IRON,a))
			c.draw_colored_polygon(PackedVector2Array([foot,tip,tip+broad,foot+broad]),Color("2a243b",a))
			c.draw_line(tip-broad,tip+broad,Color(COPPER,a),3.)
			c.draw_line(tip-broad,foot-broad,Color(GOLD,a),1.4)
			cloud(c,foot,12.*sin(k*PI),Color("8a4735"),a*.67)
			shard(c,tip+Vector2(side*8.,-11.),Vector2.from_angle(i+k*6.)*7.,5.,IRON.lerp(COPPER,k),a)
			flare(c,tip,5.,SKY,a)
		wave(c,vein,3.4,GOLD,a*pressure)
	# A resolving metal screech as the screw strikes the opposite shelf.
	var impact:=smoothstep(.74,.95,u)
	var screw:=_land(e,g,e.face*71.)+Vector2.UP*9.
	var burst:=smoothstep(.54,.77,u)
	var flash:=a*sin(burst*PI)
	var hinge:=p+Vector2.UP*13.
	beam(c,hinge,Vector2(119.,-17.),4.3,SKY,flash)
	halo(c,hinge,53.,COPPER,flash)
	for i in 25:
		var ray:=Vector2.from_angle(i*2.39996+burst*2.6)
		var tip:=hinge+ray*burst*(58.+54.*noise(i))+Vector2.DOWN*53.*burst*burst
		if tip.y>g.y:continue
		var tint:=COPPER if i%3 else SKY
		shard(c,tip,ray*7.,4.,tint,flash)
		blade(c,tip,ray.orthogonal()*18.,1.8,tint,flash)
	for i in 17:
		var v:=Vector2.from_angle(-noise(i)*PI)
		var pos:=screw+v*impact*(24.+noise(i+1)*96.)
		blade(c,pos,v*-18.,2.,SKY if i%2 else COPPER,a*sin(impact*PI))
	halo(c,screw,56.,SKY,a*sin(impact*PI))


static func _fireball(c:CanvasItem,p:Vector2,r:float,age:float,seed:int,a:float)->void:
	if r<.5 or a<.01:return
	# Ash billows at the edge roll up into a luminous split inner rim.
	var dark:=Color("32213e")
	var shade:=FLAME.lerp(dark,smoothstep(.1,.7,age))
	for i in 10:
		var n:=i+seed
		var dir:=Vector2.from_angle(i*TAU*.1+age*.9)
		var point:=p+dir*r*(.55+noise(n)*.3)
		var w:=r*(.34+.32*noise(n+3))
		cloud(c,point,w,shade.lerp(dark,noise(n+2)*.7),a)
		cloud(c,point-dir*w*.32,w*.69,COPPER.lerp(shade,age),a)
	cloud(c,p,r*.81,GOLD.lerp(shade,age),a)
	cloud(c,p+Vector2.DOWN*.13*r,r*.5,IVORY.lerp(FLAME,age),a)
	halo(c,p,r*2.1,COPPER,a*.54*(1.-age))


static func _rupture(c:CanvasItem,e:Dictionary,p:Vector2,g:Vector2,u:float,a:float,front:bool)->void:
	var pop:=smoothstep(.51,.82,u)
	var explosion:=smoothstep(.74,.99,u)
	var core:=p+Vector2(0.,-28.-77.*pop)
	if not front:
		for i in 8:
			var k:=smoothstep(.50+.021*i,.95,u)
			var tip:=p+Vector2(cos(i*3.6)*k*63.,-k*(70.+noise(i)*53.))
			_fireball(c,tip,(14.+noise(i+12)*19.)*sin(k*PI),k,i,a)
		for i in 12:
			var angle:=-PI*i/11.
			var axis:=Vector2.from_angle(angle)
			blade(c,core,axis*(91.+noise(i)*117.),8.,GOLD,a*sin(explosion*PI)*.8)
		return
	# The boiled-out heart first rises intact, then ignites a second time.
	var hot:=a*smoothstep(.43,.57,u)*(1.-smoothstep(.76,.83,u))
	halo(c,core,52.,FLAME,hot)
	shard(c,core,Vector2.from_angle(pop*13.)*13.,10.,GOLD,hot)
	beam(c,core,Vector2(127.,-6.),3.1,IVORY,hot*pop)
	_fireball(c,core,47.*sin(explosion*PI),explosion,56,a)
	for i in 33:
		var x:=(noise(i)*2.-1.)*171.
		var floor_pos:=_land(e,g,x)
		var k:=clampf((u-.53-.13*noise(i+7))/.31,0.,1.)
		var launch:=g+Vector2.UP*52.
		var pos:=launch.lerp(floor_pos,k)+Vector2.UP*(4.*k*(1.-k)*(39.+88.*noise(i-5)))
		var dir:=(floor_pos-launch+Vector2.UP*4.*(1.-2.*k)*(39.+88.*noise(i-5))).normalized()
		var glow:=a*smoothstep(0.,.12,k)
		if k<1.:
			blade(c,pos,-dir*(13.+noise(i)*23.),2.,FLAME,glow)
			halo(c,pos,9.,COPPER,glow)
			dot(c,pos,1.6,IVORY,glow)
		else:
			cloud(c,pos,5.,FLAME,glow)
			flare(c,pos+Vector2.UP*3.,4.,GOLD,glow)
