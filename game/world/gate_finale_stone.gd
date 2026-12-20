extends "res://game/world/gate_finale_ink.gd"
## The floor is a visual anchor only. Nothing here excavates cells or
## draws collidable objects. Fragments use a point on the ground to land.


static func _rock(c:CanvasItem,p:Vector2,r:float,angle:float,k:Color,a:float)->void:
	if a<.02 or r<.44:return
	var dir:=Vector2.from_angle(angle)*r
	var pts:=PackedVector2Array([p-dir,p+dir.rotated(-1.4)*.81,p+dir*.72,p+dir.rotated(1.32)*.65,p+dir.rotated(2.2)*.91])
	c.draw_colored_polygon(pts,Color(NAVY.lerp(k,.23),a))
	c.draw_colored_polygon(PackedVector2Array([pts[0],pts[1],pts[2],p]),Color(k.darkened(.27),a))
	c.draw_line(pts[0],pts[1],Color(k.lerp(IVORY,.43),a),1.)
	c.draw_line(pts[2],p,Color(k,a*.8),.82)


static func _rubble(c:CanvasItem,p:Vector2,g:Vector2,k:Color,s:float,a:float)->void:
	for i in 36:
		var v:=clampf(1.42*s-noise(i+3)*.34,0.,1.)
		if v<.01:continue
		var dir:=1. if i%2 else -1.
		var speed:=28.+noise(i*2+7)*108.
		var x:=p.x+dir*(15.+speed*v)
		var q:=Vector2(x,lerpf(p.y,g.y-6.,v)-v*(1.-v)*(65.+noise(i)*260.))
		if i%3==0:
			_rock(c,q,3.+6.*noise(i+6),i+dir*6.*v,k,a)
		else:
			blade(c,q,Vector2(-dir*5.,(1.-2.*v)*14.),1.4,k,a*(1.-v))
		if v>.78:cloud(c,Vector2(x,g.y-3.),(v-.78)*23.,k.darkened(.31),a*.51)


static func strata(c:CanvasItem,p:Vector2,g:Vector2,t:float,s:float,a:float,front:bool)->void:
	var layers:=[Color("e27152"),GOLD,Color("87c8a6"),MINT,SKY,Color("a384ff"),ROSE]
	if not front:
		for j in 7:
			var k:Color=layers[j]
			var v:=smoothstep(.043*j,.34+.053*j,t)
			var snap:=clampf(s*1.6-.067*j,0.,1.)
			for side:float in [-1.,1.]:
				var idx:=j+int(side)*15
				var q:=p+Vector2(side*(9.+52.*snap),21.-7.*j+snap*(snap*68.-61.))
				q.y=minf(q.y,g.y-12.)
				var reach:=(49.+44.*noise(idx))*v
				if reach<2.:continue
				var last:=q
				for i in range(1,7):
					var f:=i/6.
					var height:=(.77-j*.23+noise(idx*2)*.30)*28.*v
					var b:=q+Vector2(side*f*reach,f*height-17.*sin(f*PI)-3.*noise(i+idx))
					b.y=minf(b.y,g.y-10.)
					var down:=Vector2(0,5.+6.*noise(i+idx))
					c.draw_colored_polygon(PackedVector2Array([last,b,b+down*.57,last+down]),Color(k.lerp(NAVY,.43),a))
					c.draw_line(last,b,Color(k,a),1.5)
					if i%2==1:c.draw_line(last,b.lerp(last,.42),Color(IVORY,a*.82),.8)
					dot(c,b+down*.45,.8,k,a)
					last=b
				var angle:=side*(-.84+j*.10-snap*1.69)
				var tip:=Vector2(side*8.,-6.).rotated(angle)
				shard(c,last,tip,5.,k,a)
				_rock(c,last+tip*1.65,3.+noise(idx)*2.,t+j*side,k,a)
				halo(c,last,13.,k,a*.53)
	else:
		var v:=smoothstep(.74,1.,t)*(1.-smoothstep(.1,.39,s))
		beam(c,p,Vector2(87,-22),2.,IVORY,a*v)
		beam(c,p,Vector2(16,50),1.8,MINT,a*v)
		_rubble(c,p,g,Color("ff9365"),s,a)


static func sandglass(c:CanvasItem,p:Vector2,g:Vector2,t:float,s:float,a:float,front:bool)->void:
	var ochre:=Color("da6c37")
	if not front:
		halo(c,p,105.,GOLD,a*.25)
		for side:float in [-1.,1.]:
			for mirror:float in [-1.,1.]:
				var line:=PackedVector2Array()
				for i in 24:
					var v:=i/23.
					var x:=pow(v,.69)*(60.+14.*s)+sin(v*7.+5.*s)*v*6.
					var y:=v*(minf(g.y-p.y-5.,52.) if mirror>0 else 66.)
					line.append(p+Vector2(x*side,y*mirror)*smoothstep(.0,.69,t))
				wave(c,line,3.,GOLD,a*(1.-s)*t)
				shard(c,line[-1],Vector2(side*14.,-6.)*t,5.,GOLD,a*(1.-s))
		for i in 106:
			var phase:=fposmod(i*.618+(.51*t+.63*s),1.)
			var v:=(phase-.5)*2.
			var x:=(noise(i)-.5)*120.*pow(absf(v),.77)
			var h:=v*61.
			var q:=p+Vector2(x*(1.+s)+sin(i+v*10)*4.,h+s*s*39.)
			if q.y>=g.y:continue
			dot(c,q,.47+.84*noise(i+23),GOLD if i%2 else IVORY,a*t)
	else:
		for side:float in [-1.,1.]:
			var crest:=PackedVector2Array()
			for i in 25:
				var f:=i/24.
				var lift:=pow(sin(f*PI),2.)*(14.+26.*t)*(1.-s)
				var q:=g+Vector2(side*(18.+86.*f+58.*s),-lift-8.-noise(i)*5.)
				crest.append(q)
				if i%2==0:cloud(c,q,4.+9.*noise(i+12),ochre,a*t*.64)
			wave(c,crest,2.4,GOLD,a*t)
		blade(c,p,Vector2.UP*63.,3.1,GOLD,a*smoothstep(.73,1.,t)*(1.-smoothstep(.09,.36,s)))
		_rubble(c,p,g,GOLD,s,a*.91)


static func fault(c:CanvasItem,p:Vector2,g:Vector2,t:float,s:float,a:float,front:bool)->void:
	var copper:=Color("ff8937")
	var charge:=smoothstep(.60,1.,t)*(1.-smoothstep(.05,.47,s))
	if not front:
		halo(c,p,97.,copper,a*(.12+.62*charge))
		for side:float in [-1.,1.]:
			var edge:=g+Vector2(10.*side,0)
			var crack:=PackedVector2Array([edge])
			for i in 17:
				var x:=(i+1.)*8.*smoothstep(.13,.9,t)
				var q:=edge+Vector2(x*side,-noise(i)*8.)
				crack.append(q)
				if x>8. and i%2==0:
					var root:=q
					var dt:=smoothstep(i*.021,.35+i*.021,t)*(1.-smoothstep(.14,.73,s))
					var seed:=i+int(side)*21
					var size:=dt*(13.+noise(seed)*62.)
					var axis:=Vector2(side*(noise(seed+1)-.33)*27.*dt,-size)
					cloud(c,Vector2(root.x,g.y-6.),dt*(6.+noise(seed+4)*5.),Color("9a4a31"),a*.71)
					shard(c,root+axis*.4,axis*.62,(6.+noise(seed+3)*7.)*dt,copper,a)
					blade(c,root,axis*1.18,3.*dt,GOLD,a)
					flare(c,root+axis,4.*dt,SKY,a*charge)
			wave(c,crack,4.,copper,a*t*(1.-s))
			var seed:=floori((t+s)*14.)*16+int(side)
			bolt(c,p,g+Vector2(side*102,-6),seed,SKY,a*charge)
			bolt(c,p,p+Vector2(side*49.,-67.),seed+24,SKY,a*charge*.8)
	else:
		# The broken flywheel throws teeth tangentially along the tunnel.
		for i in 15:
			var angle:=i*2.39996+t*2.4+s*1.9
			var v:=Vector2.from_angle(angle)
			var radius:=smoothstep(.24,.76,t)*(36.+6.*cos(i*.86)+103.*s)
			var q:=p+v*radius+Vector2.DOWN*s*s*63.
			var metal:=SKY if i%4==1 else copper
			if radius>4. and q.y<g.y-5.:
				_rock(c,q,4.+noise(i)*4.,angle*1.3,metal,a)
				var tangent:=v.orthogonal()
				blade(c,q,tangent*(13.+noise(i)*17.)*charge,2.,metal,a)
		beam(c,p,Vector2(-118.,6.),4.,GOLD,a*charge)
		blade(c,p,Vector2(-8.,-64.),3.9,SKY,a*charge)
		_rubble(c,p,g,copper,s,a)


static func _plume(c:CanvasItem,base:Vector2,v:Vector2,r:float,phase:float,a:float)->void:
	if r<.55 or v.length()<1. or a<.018:return
	var side:=v.normalized().orthogonal()
	var edge:=base
	var prev:=side*r
	# Rush of gas: an orange envelope splits off the bright, short core.
	for j in range(1,10):
		var h:=j/9.
		var q:=base+h*v+side*(r*h*(sin(phase-5.*h)+.33*sin(phase*1.7+9.*h)))
		var w:=side*r*(1.-h*h)*(.86+.18*cos(phase+4.*h)) if j<9 else side*.16
		var flame:=GOLD.lerp(Color("ff4530"),h)
		c.draw_colored_polygon(PackedVector2Array([edge-prev,edge+prev,q+w,q-w]),Color(flame,a))
		if j<7:
			var light:=Color("fff9cb").lerp(GOLD,h)
			c.draw_colored_polygon(PackedVector2Array([edge-prev*.53,edge+prev*.53,q+w*.43,q-w*.43]),Color(light,a))
		edge=q
		prev=w
	halo(c,base,r*2.6,Color("ff5521"),a*.61)


static func furnace(c:CanvasItem,p:Vector2,g:Vector2,t:float,s:float,a:float,front:bool)->void:
	var ruby:=Color("ff3f2b")
	var pop:=smoothstep(.76,1.,t)*(1.-smoothstep(.11,.60,s))
	var beat:=t*13.+s*16.
	if not front:
		halo(c,p,124.,ruby,a*(.20+pop*.51))
		for j in 3:
			var base:=p+Vector2((j-1)*22,11.)
			var erupt:=smoothstep(.20*j,.49+.23*j,t)*(1.-smoothstep(.1,.95,s))
			var tip:=base+Vector2((j-1)*31.,-erupt*(108. if j==1 else (79.+j*6.)))
			for i in 9:
				var d:=i/8.
				var q:=base.lerp(tip,d)+Vector2(cos(i+8*s)*d*4.,0)
				cloud(c,q,(9.+d*14.)*erupt,Color("a13733").lerp(NAVY,d*.7),a*.84)
			for i in 8:
				var q:=tip+Vector2((i-3.5)*8.,-sin(i/7.*PI)*14.+7.*cos(beat*.42+i))*erupt
				var tint:=Color("652741").lerp(Color("d95136"),noise(i*5+j)*pop)
				cloud(c,q,(9.+noise(i*7+j)*16.)*erupt,tint,a*.91)
			_plume(c,base,tip-base,14.*erupt,beat+j,a)
			for i in 4:
				var q:=tip.lerp(base,noise(i+j)*.58)+Vector2((i-1.5)*11.,-27.*erupt)
				flare(c,q,erupt*(1.5+noise(i)*4.),GOLD,a*erupt)
			flare(c,base,6.+4*pop,GOLD,a*erupt)
	else:
		for side:float in [-1.,1.]:
			for i in 13:
				var seed:=i+int(side)*53
				var v:=clampf(1.56*s-.34*noise(seed),0.,1.)
				var root:=g+Vector2(side*(10.+i*9.),-5.)
				var r:=smoothstep(i*.048,.3+i*.048,t)*a
				var u:=(1.-v)*r
				var jet:=Vector2(side*(8.+noise(seed+5)*12.),-9.-noise(seed+4)*31.)
				_plume(c,root,jet*u,(4.+noise(seed+9)*4.)*u,beat+seed,u)
				var ember:=root+jet*(.62+.38*sin(seed+beat))+Vector2(side*12.*cos(seed+s*9.),-s*(63.+95.*noise(seed)))
				dot(c,ember,1.32,GOLD,r)
				halo(c,ember,5.,ruby,.65*r)
				if i%2==0 and v>.1:
					var ash:=root+Vector2(side*v*17.,-v*19.)
					cloud(c,ash,10.*v,Color("83414a"),.57*a)
		beam(c,p,Vector2(104.,3.),3.7,GOLD,pop*a)
		_rubble(c,p,g,ruby,s,a)
