extends "res://game/world/gate_finale_ink.gd"
## The hart becomes winter branches. The wolves meet inside an eclipse.
## The last clock turns backwards and throws its hours into the sky.
const Stars=preload("res://game/world/gate_finale_sky.gd")
const INDIGO=Color("6551f2")
const AURORA=Color("78ffeb")


static func draw(c:CanvasItem,e:Dictionary,p:Vector2,g:Vector2,u:float,a:float,front:bool)->void:
	match e.code:
		8:_winter(c,e,p,g,u,a,front)
		11:_eclipse(c,p,u,a,front)
		16:_midnight(c,p,u,a,front)


static func _winter(c:CanvasItem,e:Dictionary,p:Vector2,g:Vector2,u:float,a:float,front:bool)->void:
	var k:=smoothstep(.06,.60,u)
	var fall:=smoothstep(.64,.97,u)
	if not front:
		halo(c,p,152.,INDIGO,.72*a)
		for side:float in [-1.,1.]:
			var base:=g+Vector2(side*33.,e.rock[12+int(side)*2])
			for j in 9:
				var dist:=smoothstep(j*.052,j*.052+.19,u)
				var v:=Vector2(side*(18.-j*1.4),-10.-j*1.3)*dist
				var tip:=base+v
				shard(c,base+v*.27,v*.88,6.-j*.52,SKY,a*(1.-fall))
				var t:=smoothstep(j*.046+.14,j*.046+.23,u)
				var twig:=Vector2(side*(-9 if j%2 else 27),-31.+j*1.3)*t
				shard(c,tip+twig*.34,twig*.71,2.9,AURORA,a*(1.-fall))
				var spark:=tip+twig+Vector2(side*fall*24.,fall*fall*95.)
				flare(c,spark,2.8+4.*sin(fall*PI),SKY,t*a)
				base=tip
		return
	Stars.antlers(c,p,g,k,smoothstep(.48,.88,u),a*.81,true)
	for i in 55:
		var h:=fposmod(u*1.42+noise(i),1.)
		var pt:=g+Vector2((noise(i+11)-.5)*339.+cos(i+h*9.)*9.,-187.+190.*h)
		var snow:=a*sin(h*PI)*smoothstep(.35,.7,u)
		if i%6:dot(c,pt,1.,AURORA,snow)
		else:flare(c,pt,3.6,IVORY,snow)


static func _eclipse(c:CanvasItem,p:Vector2,u:float,a:float,front:bool)->void:
	var k:=smoothstep(.0,.38,u)
	var release:=smoothstep(.55,.92,u)
	var r:=53.*k*(1.-smoothstep(.39,.58,u))
	if not front:
		halo(c,p,180.,NAVY,a*.92)
		if r>1.:
			halo(c,p,r*2.12,ROSE,a*.81)
			c.draw_circle(p,r,Color("ffccd0",a))
			c.draw_circle(p+Vector2(-r*.87*(1.-k),0.),r*.95,Color(NAVY,a))
			for i in 48:
				var v:=Vector2.from_angle(TAU*i/48.+u*2.)
				blade(c,p+v*r,v*(5.+noise(i)*19.),1.5,GOLD,a)
		# The spiralling pair leave opposite aurora trails. Their light
		# reorganizes into a pair of running constellations.
		for side:float in [-1.,1.]:
			var tint:=ROSE if side<0 else AURORA
			var line:=PackedVector2Array()
			for j in 43:
				var h:=clampf(u-j*.004,0.,1.)
				var v:=Vector2.from_angle(PI*smoothstep(.14,.60,h))*side
				line.append(p+v*Vector2(94.,52.)*(1.-smoothstep(.36,.58,h)))
			if u<.62:wave(c,line,3.*k,tint,a*k)
			var star:=p+Vector2(side*99.*release,-release*38.)
			var wolf:=PackedVector2Array([Vector2(-40.,9.),Vector2(-24.,4.),Vector2(-5.,-5.),Vector2(8.,-4.),Vector2(16.,-17.),Vector2(20.,-8.),Vector2(34.,-3.),Vector2(20.,3.),Vector2(16.,16.),Vector2(4.,3.),Vector2(-9.,4.),Vector2(-19.,18.),Vector2(-20.,5.),Vector2(-40.,9.)])
			var points:=PackedVector2Array()
			for point in wolf:
				var pos:=star+point*Vector2(side,1.)*release*1.36
				points.append(pos)
				flare(c,pos,3.,tint,a*release)
			if release>.02:wave(c,points,1.4,tint,a*release*.82)
		return
	var nova:=sin(release*PI)
	beam(c,p,Vector2(185.,-4.),5.,ROSE,nova*a)
	halo(c,p,53.,IVORY,nova*a)
	for i in 52:
		var angle:=i*2.39996
		var v:=Vector2.from_angle(angle)
		var q:=p+v*Vector2(178.,104.)*release*(.54+noise(i)*.55)
		flare(c,q,1.+noise(i)*4.,AURORA if i%2 else ROSE,a*nova)


static func _midnight(c:CanvasItem,p:Vector2,u:float,a:float,front:bool)->void:
	var wind:=smoothstep(.01,.36,u)
	var gather:=smoothstep(.36,.58,u)
	var nova:=smoothstep(.57,.88,u)
	var rebound:=smoothstep(.76,.96,u)
	var turn:=wind*PI*.33-gather*PI*1.5
	var r:=87.*wind*(1.-gather)+131.*nova
	if not front:
		halo(c,p,209.,NAVY,a*.89)
		for i in 69:
			var v:=Vector2.from_angle(i*2.39996+turn*.08)
			var pos:=p+v*Vector2(213.,123.)*(.43+.60*noise(i))
			flare(c,pos,1.+noise(i+13)*1.9,GOLD,a*(.47+.43*sin(i+u*24.)))
		if r<.8:return
		for radius:float in [.75,.79,1.,1.05]:
			c.draw_arc(p,r*radius,0.,TAU,128,Color(GOLD,a*(.76-.5*nova)),1.)
		# Etched minute track; every fifth index is a flying hour stone.
		for i in 60:
			var dir:=Vector2.from_angle(i*TAU/60.+turn)
			var point:=p+dir*r
			var gold:=AURORA if i%15==0 else GOLD
			var length:=11. if i%5==0 else 3.
			c.draw_line(point,point-dir*length,Color(gold,a),1.3)
			if i%5:continue
			var node:=point+dir*(10.+32.*nova*noise(i))
			shard(c,node,dir*7.,4.,gold,a)
			c.draw_line(p+dir*r*.75,p+dir.rotated(TAU*5./12.)*r*.75,Color(gold,a*.38),.8)
			flare(c,node,3.+4.*sin(nova*PI),gold,a)
			if i%15==0:stamp(c,BELL,point-dir*22.,.81,.24*cos(i+u*18.),a)
		for side:float in [-1.,1.]:
			var hand:=Vector2.from_angle(-PI*.5+side*wind*TAU*2.)*r*(.55+side*.18)
			shard(c,p+hand*.32,hand*.77,3.,GOLD,a*(1.-nova))
		return
	var peal:=sin(nova*PI)
	var strike:=a*(sin(gather*PI)*.23+peal)
	var singularity:=a*smoothstep(.44,.56,u)*(1.-smoothstep(.58,.68,u))
	halo(c,p,44.,GOLD,singularity)
	beam(c,p,Vector2(96.,0),2.9,IVORY,singularity)
	flare(c,p,11.,MINT,singularity)
	var point:=p+Vector2.UP*(22.*nova)
	for i in 12:
		var v:=Vector2.from_angle(i*TAU/12.)
		blade(c,p,v*(148.+noise(i)*68.)*nova,7.,GOLD if i%2 else SKY,strike)
	halo(c,p,70.,IVORY,strike)
	beam(c,p,Vector2(214.,0.),6.,IVORY,strike)
	for i in 3:
		var rip:=smoothstep(.71+.045*i,.94+.025*i,u)
		if rip>.001:c.draw_arc(point,rip*86.,0.,TAU,72,Color(MINT,a*sin(rip*PI)*.72),1.3)
	for j in 3:
		var q:=point+Vector2((j-1)*43.,-cos(j*PI)*9.)*rebound
		var opacity:=smoothstep(.64,.84,u)*a
		halo(c,q,28.,GOLD,opacity*.7)
		stamp(c,BELL,q,(2.43 if j==1 else 1.43),sin(j+u*35.)*.4,opacity)
