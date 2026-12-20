extends "res://game/world/gate_finale_ink.gd"
## Ice catches a moving highlight, the eclipse occludes its own light,
## and the two magnetic poles discharge into the floor separately.


static func antlers(c:CanvasItem,p:Vector2,g:Vector2,t:float,s:float,a:float,front:bool)->void:
	var frost:=Color("6bbcff")
	if not front:
		halo(c,p,102.,SKY,a*.3)
		for side:float in [-1.,1.]:
			var root:=p+Vector2(side*13.,-4.)
			var last:=root
			for i in 4:
				var u:=smoothstep(i*.12,.56+i*.12,t)
				var h:=smoothstep(.05+i*.06,.5+i*.06,s)
				var base:=root+Vector2(side*(14.+i*18.),-8.-i*8.)*u
				var branch:=base+Vector2(side*(3.+i*3.+h*26.),-u*(27.+11.*sin(i*3.96))+34.*h)
				var lift:=a*u*(1.-h*.85)
				c.draw_line(last,base,Color(frost,lift),4.1-i*.53)
				c.draw_line(last-Vector2(0,1),base-Vector2(0,1),Color(IVORY,lift),1.2)
				shard(c,base.lerp(branch,.5),branch-base,3.4,frost,lift)
				var mirror:=branch+Vector2(side*(10.+27*h),-7.+h*h*48.)
				var axis:=Vector2.from_angle(-1.21+side*(h+i*.2))
				shard(c,mirror,axis*15.*u,7.*u,SKY,lift)
				flare(c,mirror,3.+6.*pow(sin(t*6.+i),2.),IVORY,lift)
				last=base
	else:
		var flash:=a*smoothstep(.78,1.,t)*(1.-smoothstep(.04,.31,s))
		beam(c,p,Vector2(99,8),2.5,SKY,flash)
		beam(c,p,Vector2(6,-56),1.6,IVORY,flash)
		for j in 32:
			var u:=clampf(s*1.23-.23*noise(j),0.,1.)
			if u<=0.:continue
			var q:=p+Vector2((noise(j+8)-.5)*(121.+113.*u),-43.-u*57.*noise(j+1)+133.*u*u)
			if q.y>g.y-5.:continue
			var k:=MINT if j%3 else Color("daacff")
			if j%4:
				shard(c,q,Vector2.from_angle(j+u*6.)*(4.+5.*noise(j)),2.7,k,a*.93)
			else:
				for i in 3:beam(c,q,Vector2.from_angle(i*PI/3.+u)*5.,1.15,k,a*.85)


static func eclipse(c:CanvasItem,p:Vector2,t:float,s:float,a:float,front:bool)->void:
	var purple:=Color("a887ff")
	var ice:=Color("9cffff")
	if not front:
		var r:=48.*smoothstep(.0,.69,t)*(1.-smoothstep(.03,.8,s))
		if r<.2:return
		halo(c,p,r*2.55,ROSE,.46*a)
		c.draw_circle(p,r,Color("efb5da",a))
		c.draw_circle(p+Vector2(-r*.73*(1.-t),-r*.10),r*.96,Color("211039",a))
		# Edge beads flicker into the visible crescent.
		for i in 15:
			var dir:=Vector2.from_angle(i*.418879+t*.15)
			var tip:=p+dir*r
			flare(c,tip,1.+3.*absf(cos(i+9*t)),ROSE,a*.91)
			blade(c,tip,dir*r*.24,1.3,IVORY,a*t)
	else:
		var f:=smoothstep(.44,1.,t)
		var glow:=a*f*(1.-smoothstep(.03,.46,s))
		beam(c,p,Vector2(109,-26),2.3,ROSE,glow)
		for side:float in [-1.,1.]:
			var k:=ice if side>0 else Color("fd76cb")
			var turn:=side*PI*.5-1.0+1.05*t+s*2.8
			var tail:=PackedVector2Array()
			for j in 26:
				var v:=j/25.
				var angle:=turn-1.58+v*1.58
				var q:=p+Vector2.from_angle(angle)*Vector2(66.+s*66.,53.+s*24.)
				tail.append(q)
				if j%4==0:dot(c,q+Vector2.from_angle(angle)*(6.+6.*sin(v*5.)),1.1,k,a*f)
			wave(c,tail,4.,k,a*f*.74)
			var end:=tail[-1]
			halo(c,end,23.,k,.82*a*f)
			stamp(c,FISH,end,1.52,turn+.5*PI,a*f,false,k.lightened(.34))
			flare(c,end+Vector2.from_angle(turn+PI*.5)*12.,5.,k,a*f)
			for i in 9:
				var q:=p+Vector2.from_angle(turn-i*.47)*(33.+s*(36.+noise(i)*66.))
				if i%2:shard(c,q,Vector2.from_angle(i+s*6.)*6.,2.,purple,a*smoothstep(.0,.32,s))
				else:flare(c,q,2.7,IVORY,a*smoothstep(.0,.32,s))


static func thunder(c:CanvasItem,p:Vector2,g:Vector2,t:float,s:float,a:float,front:bool)->void:
	var pop:=smoothstep(.75,1.,t)*(1.-smoothstep(.13,.5,s))
	for side:float in [-1.,1.]:
		var k:=Color("ff6671") if side<0 else SKY
		var nexus:=p+Vector2(side*(24.+61.*t+33*s),-13.-18.*t+sin(6*t+side)*6.)
		var seed:=floori((t+s)*14.)*13+int(side)
		if not front:
			halo(c,nexus,65.,k,a*t*.54)
			for j in 9:
				var u:=smoothstep(.025*j,.39+.025*j,t)
				var h:=clampf(1.19*s-j*.029,0.,1.)
				var rad:=Vector2.from_angle(-.95+j*.19)*Vector2(side,1.)
				var q:=p+rad*(u*(48.+17.*sin(j*.51))+65.*h)+Vector2(0.,h*h*88.)
				if q.y>=g.y-2.:continue
				var spine:=rad.rotated(side*h*2.)*(16.+noise(j)*14.)*u
				spine.y=minf(g.y-q.y,spine.y)
				shard(c,q,spine,4.*u,k,a)
				for m in range(1,5):
					var v:=spine.orthogonal().normalized()*3.
					c.draw_line(q+spine*m*.18,q+spine*(m-1)*.18+v*side,Color(IVORY,a*u*.87),.7)
			bolt(c,nexus,p,seed,k,t*a)
			bolt(c,nexus,nexus+Vector2(side*22.,-58.),seed+6,k,pop*a)
		else:
			var b:=clampf((s-.04*side)*2.,0.,1.)
			var end:=g+Vector2(side*(36.+87.*b),0.)
			bolt(c,nexus,end,seed+73,k,pop*a)
			bolt(c,p,end,seed+7,k,pop*a*.84)
			for i in 14:
				var v:=1.-pow(1.-s,2.)
				var q:=end+Vector2(side*(noise(i)-.45)*v*69.,-sin(PI*v)*(13.+noise(i+1)*43.))
				blade(c,q,Vector2(-side*5.,cos(PI*v)*7.),1.,k,v*a)
	if front:blade(c,p,Vector2(-4,-90),4.8,SKY,a*pop)


static func clockwork(c:CanvasItem,p:Vector2,t:float,s:float,a:float,front:bool)->void:
	var expansion:=smoothstep(.05,.94,t)
	var strike:=smoothstep(.77,1.,t)*(1.-smoothstep(.08,.36,s))
	var after:=smoothstep(.10,.71,s)
	var track:=PackedVector2Array()
	if not front:
		halo(c,p,121.,GOLD,a*.27)
		for i in 12:
			var angle:float=i*TAU/12.-PI*.5+1.047*(1.-expansion)
			var dir:=Vector2.from_angle(angle)
			var radius:=expansion*73.+s*(35.+noise(i)*47.)
			var q:=p+dir*radius+Vector2(0.,-s*s*24.)
			track.append(q)
			var k:=GOLD if i%3 else MINT
			var w:=dir.orthogonal()
			var opacity:=a*expansion
			shard(c,q,dir*(10. if i%3==0 else 6.),3.,k,opacity)
			c.draw_line(q+w*5.-dir*6.,q-w*5.-dir*6.,Color(k,opacity),1.4)
			flare(c,q+dir*8.,3.+7.*strike,k,opacity)
			if i%3==0:stamp(c,BELL,q-dir*16.,.97,-angle*.08,opacity)
		for i in 12:
			var edge:=track[(i+5)%12]
			c.draw_line(track[i],edge,Color(GOLD,a*strike*.26),.8)
			for j in 3:
				dot(c,track[i].lerp(edge,noise(i*4+j)),.69,IVORY,a*after)
		for j in 2:
			var tilt:float=(4.1 if j else -5.6)*(1.-expansion)-PI*.5+s*(8.5 if j else -7.6)
			var v:=Vector2.from_angle(tilt)
			shard(c,p+v*18.,v*(42. if j else 30.),3.5,GOLD,a*expansion*(1.-after))
	else:
		var q:=p+Vector2.UP*(13.+61.*s)
		beam(c,q,Vector2(105,0),3.3,GOLD,a*strike)
		beam(c,q,Vector2(0,80),2.,MINT,a*strike)
		for i in 23:
			var v:=clampf(1.23*s-.22*noise(i),0.,1.)
			if v<=0.:continue
			var dir:=Vector2.from_angle(i*2.3999)
			var b:=p+dir*Vector2(135,81)*(1.-pow(1.-v,3.))*(.59+.41*noise(i+1))
			flare(c,b,2.+3.*noise(i+9),MINT if i%4 else GOLD,a)
			if i%3==1:c.draw_line(b,b-dir*17.*(1.-v),Color(IVORY,.68*a),.9)
		stamp(c,BELL,q,1.48,.42*sin(12*s)*s,a*after)
		halo(c,q,23.,GOLD,a*after*.68)
