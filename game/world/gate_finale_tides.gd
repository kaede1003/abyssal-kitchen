extends "res://game/world/gate_finale_ink.gd"
## Waves follow the ledge, not the moving skeleton. Water kicked off the
## crest travels along a ballistic arc before the next ripple catches up.


static func _pool(c:CanvasItem,g:Vector2,r:float,k:Color,a:float)->void:
	if r<=.3 or a<.01:return
	for j in 3:
		var h:=Vector2(.22*j+1.,.041+.022*j)*r
		var pts:=PackedVector2Array()
		for i in 31:
			var phase:float=i*PI/30.
			pts.append(g+Vector2.from_angle(phase)*h)
		c.draw_polyline(pts,Color(k,a*(1.-j*.23)),1.4-j*.25)
		dot(c,g+Vector2(h.x,0),1.,IVORY,a)


static func _spray(c:CanvasItem,p:Vector2,i:int,s:float,k:Color,a:float,amount:=1.,floor_y:=INF)->void:
	var dt:=clampf(s*1.32-noise(i+11)*.31,0.,1.)
	if dt<=.001 or dt>=1.:return
	var vel:=Vector2((noise(i*9)-.5)*83.,-38.-noise(i)*84.)*amount
	var q:=p+vel*dt+Vector2.DOWN*(128.*dt*dt*amount)
	if q.y>floor_y:return
	var delta:=vel+Vector2.DOWN*256.*dt*amount
	var tone:=k if i%3 else IVORY
	var r:=(.54+noise(i+7)*1.35)*sin(PI*pow(dt,.64))
	c.draw_line(q,q-delta*.038,Color(tone,a*.62),r+.1)
	dot(c,q,r,tone,a)


static func grotto(c:CanvasItem,p:Vector2,g:Vector2,t:float,s:float,a:float,front:bool)->void:
	var cyan:=Color("52cfff")
	if not front:halo(c,p,93.,cyan,.2*a)
	for i in 9:
		if front!=(i==1 or i==7):continue
		var start:=g+Vector2((i-4)*24,0.)
		var h:=83.+noise(i+40)*53.
		var f:=clampf((t-1.)+.05*absi(i-4)+s*2.4,0.,1.)
		var height:=smoothstep(.0,.77,t)
		var top:=start+Vector2.UP*h
		var q:=top.lerp(start,f*f)
		if f<1.:
			var v:=smoothstep(.05,.43,t)
			c.draw_line(top,q,Color(cyan,.52*a*v),1.55)
			for j in 5:
				var pendant:=top+Vector2((j-2)*5.,(j%2)*8.)
				shard(c,pendant,Vector2(0.,(9.+noise(j+i)*18.)*height),3.4,cyan,a*height*(1.-f))
			halo(c,q,15.,cyan,a*.54*v)
			shard(c,q,Vector2(0.,9.+7*f),4.8,IVORY,a*v)
		if s>0.:
			var plume:=clampf((s-.09+absi(i-4)*.02)*1.47,0.,1.)
			var z:=sin(plume*PI)
			if z>.02:
				var high:=start+Vector2((i-4)*z*2.,-h*.66*z)
				blade(c,start,high-start,6.,cyan,a*z)
				flare(c,high,5.,SKY,a*z)
				_pool(c,start,19*plume,SKY,a*z)
				for j in 6:_spray(c,start,i*13+j,plume,cyan,a,1.45,g.y)


static func breakers(c:CanvasItem,p:Vector2,g:Vector2,t:float,s:float,a:float,front:bool)->void:
	var sea:=Color("24c5ba")
	var push:=smoothstep(0.,1.,t)*.52+.48*(1.-pow(1.-s,2.))
	if not front:
		halo(c,p,106.,MINT,.23*a)
		for i in 7:
			var turn:float=(i-3)*.41
			var v:=Vector2(sin(turn),-cos(turn))
			var r:=t*(.71+.28*sin(PI*i*.5))*(1.-smoothstep(.04,.47,s))
			var root:=g+v*(20.+s*70.)
			if r<.02:continue
			var tip:=root+v*(83.*r)
			var wing:=root+v.rotated(.35)*(53.*r)
			c.draw_colored_polygon(PackedVector2Array([root,tip,wing]),Color(sea,r*a*.6))
			c.draw_line(root,tip,Color(MINT,a*r),1.5)
			c.draw_line(tip,wing,Color(IVORY,a*r),1.15)
	for side:float in [-1.,1.]:
		for j in 2:
			if front!=(j==1):continue
			var rise:=smoothstep(.04,.84,t)*(1.-smoothstep(.28,1.,s))
			if rise<.04:continue
			var r:=(36.-17*j+3.*side)*rise
			var rim:=PackedVector2Array([g+Vector2(0,-7.)])
			var inside:=PackedVector2Array()
			for i in range(1,36):
				var h:=i/35.
				var angle:=h*5.09
				var v:=Vector2(sin(angle)*side,cos(angle)-1.)*r*(1.-h*.21)
				var q:=g+v+Vector2(side*(110.*push+7.+j*13.)*smoothstep(.0,.39,h),-8.)
				q.y+=sin(12*h+s*12.+j)*2.*rise
				var lip:=q+Vector2.UP*(noise(i+3)*3.)
				var deep:=q+(g-q).normalized()*r*.27
				rim.append(lip)
				inside.append(deep)
				if i>11:
					dot(c,lip,1.8+noise(i)*2.,MINT,a*rise)
					dot(c,lip+Vector2(1,-2),1.38,IVORY,a*rise)
					_spray(c,lip,i*8+j,s,SKY,a*.95,1.,g.y)
			c.draw_polyline(rim,Color("15598d",a*.68),r*.55)
			wave(c,inside,2.,SKY,.57*a*rise)
			wave(c,rim,3.,MINT,a*rise)
	if front:
		_pool(c,g,117.*push,SKY,a)
		flare(c,p,9.,IVORY,a*smoothstep(.78,1.,t)*(1.-smoothstep(.0,.3,s)))


static func harbour(c:CanvasItem,p:Vector2,g:Vector2,t:float,s:float,a:float,front:bool)->void:
	var dusk:=Color("527bd5")
	var sky:=Color("4db7ff")
	if not front:
		halo(c,p,127.,dusk,.43*a)
		for i in 23:
			# Windows light in order, then the harbour dissolves into fog.
			var x:=float(i-11)*9.
			var h:=7.+noise(3*i)*30.+maxf(0.,17.-absf(x)*.34)
			var v:=smoothstep(.033*i,.33+.026*i,t)*(1.-smoothstep(.24,.85,s))
			if v<=.01:continue
			var q:=g+Vector2(x,-h*v-7.)
			c.draw_rect(Rect2(q,Vector2(8.,h*v)),Color("1c2549",.78*a*v))
			c.draw_line(q,q+Vector2.RIGHT*7,Color(SKY,.76*a*v),1.)
			if i%4==1:
				c.draw_line(q+Vector2.RIGHT*3,q+Vector2(3,-13),Color(sky,.76*a*v),1.1)
				flare(c,q+Vector2(3,-13),3.8,GOLD,a*v)
			for j in floori(h*v/5.):
				if (i+j)%4:dot(c,q+Vector2(2+j%2*3,3+j*5),1.,GOLD if i%3 else MINT,a*v)
		for i in 60:
			var q:=g+Vector2((noise(9*i)-.5)*253.,-31.-noise(i)*97.-14.*s)
			flare(c,q,1.+noise(i-8)*2.5,SKY,a*(.5+.35*sin(i+13*s+3*t)))
		for side:float in [-1.,1.]:
			var trail:=PackedVector2Array()
			for j in 27:
				var f:=j/26.
				trail.append(p+Vector2(side*(4.+95.*f*f),-t*(15.+61*sin(f*PI*.75))-30.*s))
			wave(c,trail,2.7,sky,a*t*.66)
			if s>0.:
				for j in 19:_spray(c,trail[j+7],j+18,s,SKY,a*.95,.65)
	for i in 12:
		if front!=(i%3==1):continue
		var f:=clampf(.11+t-1.+1.1*s-.22*noise(i),0.,1.)
		var opacity:=a*smoothstep(0.,.18,f)
		var q:=p+Vector2((f-.42)*228.+noise(i)*37.,31.-f*(59.+noise(i+6)*66.)+sin(i+7*f)*12.)
		var k:=GOLD if i%4==0 else SKY
		c.draw_line(q-Vector2(18,-6),q,Color(k,opacity*.43),1.)
		halo(c,q,16.,k,opacity*.54)
		stamp(c,FISH,q,(1.12 if front else .67),-.51+.18*cos(i+9*f),opacity)
	if front:
		_pool(c,g,105.*t,sky,a*.82)
		beam(c,p,Vector2(93,-6),2.9,SKY,a*smoothstep(.8,1.,t)*(1.-smoothstep(.08,.35,s)))


static func passage(c:CanvasItem,p:Vector2,g:Vector2,t:float,s:float,a:float,front:bool)->void:
	var fog:=Color("52d69f")
	if not front:halo(c,p,108.,fog,.21*a)
	for k in 3:
		if front!=(k==2):continue
		var way:=PackedVector2Array()
		for i in 65:
			var h:=i/64.
			var x:=(h-.5)*241.
			var stem:=g+Vector2(x,-12.+k*6.-sin(h*13.+s*8.+k*.4)*4.-absf(x)*.093)
			way.append(stem)
			if i%4==1:dot(c,stem+Vector2(3.,3.),1.2,fog,.64*a)
		wave(c,way,2.+k,fog,a*t*.68)
	for i in 11:
		if front!=(i%3==1):continue
		var phase:=i*2.7+5.*s
		var v:=clampf(s+.54*(t-.72),0.,1.)
		var x:=(i-5)*21.+v*32.+sin(phase)*4.
		var q:=g+Vector2(x,-16.-absf(x)*.18-6.*sin(phase)-noise(i)*8.)
		var bright:=a*smoothstep(.17,.85,t)
		var scale:=(1.49 if front else .75)+.36*noise(i)
		if front:
			var sail:=q+Vector2(sin(phase)*3.,-21.*scale)
			c.draw_line(q,sail,Color("734839",bright),1.65)
			var tip:=sail+Vector2(-6.*scale,3.*scale)
			c.draw_line(q-Vector2(0,10.),tip,Color("cfa567",bright),1.15)
			halo(c,tip,16.,GOLD,.71*bright)
			stamp(c,LAMP,tip,.8,sin(phase)*.21,bright)
			flare(c,sail,3.4,GOLD,bright)
			halo(c,q,22.,GOLD,.41*bright)
		stamp(c,BOAT,q,scale,.13*sin(phase),bright)
		for j in 4:dot(c,q+Vector2(cos(phase+j)*4.,scale*6.+j*3.),1.5-j*.24,GOLD,bright*.53)
		var rising:=q+Vector2(sin(phase)*11.,-8.-v*(38.+65.*noise(i+3)))
		halo(c,rising,18.*scale,MINT,bright*.67)
		stamp(c,SPIRIT,rising,scale,.18*cos(phase),bright)
		if i%3==1:
			var trail:=PackedVector2Array([rising])
			for j in range(1,14):trail.append(rising+Vector2(sin(phase+j*.38)*4.,j*1.5))
			wave(c,trail,2.4,MINT,bright*.32)
