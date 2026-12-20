extends "res://game/world/gate_finale_ink.gd"
## Living crowns. The first lights are fixed to the animal. The second
## generation of sprouts, seeds or wings gets its own flight path.


static func lamps(c:CanvasItem,p:Vector2,g:Vector2,t:float,s:float,a:float,front:bool)->void:
	var lime:=Color("baff70")
	var vine:=Color("39ac7b")
	if not front:
		halo(c,p+Vector2.UP*14.,97.,lime,a*(.14+.23*t*(1.-s)))
		for side:float in [-1.,1.]:
			for j in 3:
				var v:=smoothstep(.06*j,.68+.06*j,t)*(1.-smoothstep(.08,.48,s))
				if v<.01:continue
				var start:=g+Vector2(side*(14+j*9),-2)
				var stem:=PackedVector2Array([start])
				for h in range(1,14):
					var u:=v*h/13.
					var q:=start+Vector2(side*((31.+j*12)*sin(u*2.35)+4*sin(8*u)),(-55.-12*j)*u)
					stem.append(q)
					if h%4==0:shard(c,q,Vector2(side*7,-4)*v,2.3*v,lime,a*v)
				wave(c,stem,2.,vine,a*.7)
				var bulb:=stem[-1]
				halo(c,bulb,12.,lime,.72*a*v)
				dot(c,bulb,2.8,lime,a*v)
				dot(c,bulb+Vector2.UP,1.7,IVORY,a*v)
	for i in 19:
		if front!=(i%5==2):continue
		var v:=clampf(t-1.+s*1.15+.18-.28*noise(i),0.,1.)
		var lit:=a*smoothstep(0.,.15,v)*(1.-smoothstep(.8,1.,v))
		if lit<.01:continue
		var x:float=(i%2*2-1)*(15.+noise(i+33)*89.)
		var q:=p+Vector2(x*(.42+.83*v)+sin(v*7.+i)*6.,-15.+10*cos(i*3.1)-v*(42.+86*noise(i+5)))
		var r:=.72+noise(5*i)*.44+float(front)*.29
		var k:=GOLD if i%3 else lime
		var drift:=sin(6*v+i)*.23
		halo(c,q,18*r,k,.8*lit)
		stamp(c,LAMP,q,r,drift,lit)
		c.draw_line(q+Vector2.DOWN*5*r,q+Vector2(-drift*12,10*r),Color(k,lit),1.)
		flare(c,q+Vector2(0,15+5*sin(12*v+i)),1.+r,k,lit*.8)
	if front:
		var flash:=a*smoothstep(.77,1.,t)*(1.-smoothstep(0.,.23,s))
		beam(c,p+Vector2(0,-14),Vector2(52,0),2.1,lime,flash)


static func _flower(c:CanvasItem,p:Vector2,r:float,phase:float,a:float)->void:
	for k in 5:
		var v:=Vector2.from_angle(k*TAU*.2+phase)
		shard(c,p+v*r*.44,v*r*.62,r*.37,ROSE if k%2 else Color("ff845e"),a)
	dot(c,p,r*.32,GOLD,a)
	dot(c,p+Vector2.UP*.8,r*.16,IVORY,a)


static func orchard(c:CanvasItem,p:Vector2,g:Vector2,t:float,s:float,a:float,front:bool)->void:
	var leaf:=Color("8cdd74")
	if not front:
		halo(c,p,104.,Color("ff5639"),.21*a)
		for side:float in [-1.,1.]:
			var x:=smoothstep(.04,.94,t)
			var stem:=PackedVector2Array([g])
			for j in range(1,25):
				var h:=x*j/24.
				var q:=g+Vector2(side*(h*122.+9*sin(h*5.)+6.*sin(h*17.+side)*h),sin(PI*h*.74)*(-91.+s*s*26.)+cos(h*17.+side)*8.-7.)
				stem.append(q)
			c.draw_polyline(stem,Color("281828",a),6.)
			c.draw_polyline(stem,Color("a06047",a),3.7)
			c.draw_polyline(stem,Color("fec37a",.68*a),1.)
			for j in range(5,25,2):
				var q:=stem[j]
				var v:=Vector2(side*(j%4-2)*17,-8.-16*noise(j))
				var b:=q+v*x
				c.draw_line(q,b,Color("bb6f4a",a),2.)
				var fork:=v.rotated(side*1.41)*.62*x
				c.draw_line(b-v*.4*x,b+fork,Color("774337",a),2.)
				shard(c,q+v*.5*x,Vector2(side*12,-4)*x,3.8*x,leaf,a)
				shard(c,b+fork,Vector2(side*6,3)*x,3.*x,leaf,a)
				shard(c,b+fork*.8,Vector2(side*4,-6)*x,3.*x,Color("4ba960"),a)
				var ripe:=a*smoothstep(.03*j,.21+.03*j,t)*(1.-smoothstep(.05,.39,s))
				if j%4==1:stamp(c,FRUIT,b+fork+Vector2.DOWN*6.,1.04,side*.21,ripe)
				var bud:=smoothstep(.03*j,.25+.03*j,t)
				_flower(c,b,(6.+(j%4))*bud,side*.66+s,a*(1.-.6*s))
	for i in 42:
		if front!=(i%3==1):continue
		var v:=smoothstep(.53+.37*noise(i),1.,t)*.20+s*.8
		var side:=1. if i%2 else -1.
		var q:=p+Vector2(side*(11.+v*(45.+91.*noise(i+6))),v*(v*113.-(83.+108.*noise(i+4)))-9.)
		var dir:=Vector2.from_angle(i*4.71+v*6.5)
		var fade:=a*smoothstep(.0,.17,v)
		if i%9==1:
			stamp(c,FRUIT,q,1.36 if front else .93,dir.x*.75,fade)
		else:shard(c,q,dir*(3.+2.*noise(i+5)),1.+noise(i+4)*1.5,leaf if i%5==0 else ROSE if i%2 else GOLD,fade)
	if front:_flower(c,p,13.*smoothstep(.89,1.,t),2.*s,a*(1.-smoothstep(.05,.28,s)))


static func sails(c:CanvasItem,p:Vector2,g:Vector2,t:float,s:float,a:float,front:bool)->void:
	var plum:=Color("ed94fb")
	if not front:
		halo(c,p,90.,plum,a*.24)
		for k in 5:
			var v:=smoothstep(.12*k,.46+.12*k,t)
			var q:=g+Vector2(0,2.)
			var chain:=PackedVector2Array([q])
			for j in range(1,29):
				var h:=v*j/28.
				var dir:=k*1.25664+4.*h+3.*s
				var loc:=q+Vector2(cos(dir)*(18.+h*72.),-h*128.+sin(dir)*8.)
				chain.append(loc)
				if j%5==0:dot(c,loc,1.0,MINT,v*a)
			wave(c,chain,2.3,plum if k%2 else MINT,a*v*(1.-s)*.55)
	for i in 15:
		if front!=(i%4==0):continue
		var v:=clampf((t-1.)*.65+.24+s*.86-.25*noise(i),0.,1.)
		var scale:float=(1.33 if front else .86)+.29*sin(i+v*10.)
		var side:=float(1-i%2*2)
		var q:=p+Vector2((34.+noise(i+30)*93.)*side*(.36+v*.75)+sin(6*v+i)*13.,27.-v*(68.+99.*noise(i+6)))
		var opacity:=a*smoothstep(0.,.16,v)
		var tint:=plum if i%3 else MINT
		for j in 3:
			var root:=q+Vector2((j-1)*2,3)*scale
			var curl:=PackedVector2Array([root])
			for k in range(1,9):
				var f:=k/8.
				curl.append(root+Vector2(sin(i+v*11.+4*f+j)*f*5.,f*(13+j*4))*scale)
			c.draw_polyline(curl,Color(tint,.7*opacity),.79)
		halo(c,q,18.*scale,tint,.6*opacity)
		stamp(c,SPORE,q,scale,sin(v*8+i)*.14,opacity)
		if front:flare(c,q+Vector2(3,-3)*scale,3.,IVORY,opacity)


static func chorus(c:CanvasItem,p:Vector2,t:float,s:float,a:float,front:bool)->void:
	var lilac:=Color("c484fe")
	if not front:
		halo(c,p,115.,lilac,a*.35)
		for side:float in [-1.,1.]:
			for j in 11:
				var v:=smoothstep(j*.035,.42+j*.035,t)
				var dir:=Vector2.from_angle(-1.28+j*.215+sin(t*12.+j)*.045)*Vector2(side,1.)
				var radius:float=(107. if j<6 else 62.)*(.76+.26*sin(j*.59+.22))*v
				var r:=radius*(1.+s*.77)
				var k:=lilac.lerp(SKY,noise(j))
				var root:=p+dir*(19.+r*.30)
				var tip:=p+dir*r
				var fade:=a*(1.-smoothstep(.12,.58,s))
				if radius<4.:continue
				shard(c,root.lerp(tip,.47),dir*radius*.45,(5.+noise(j)*6.)*v,k,fade)
				c.draw_line(p+Vector2(side*7,0),tip,Color(IVORY,.62*fade),.71)
				flare(c,tip,2.+3.*absf(cos(t*10.-j*.6)),k,fade)
	else:
		for i in 3:
			var strike:=smoothstep(.18+i*.19,.37+i*.19,t)*(1.-smoothstep(.18,.65,s))
			var pts:=PackedVector2Array()
			for j in 38:
				var phase:=j/37.
				pts.append(p+Vector2(phase*218.-109.,(i-1)*6.+sin(phase*TAU*3.+s*13.)*sin(phase*PI)*11.))
			wave(c,pts,1.7,SKY,.57*a*strike)
	for j in 14:
		if front!=(j%3==1):continue
		var v:=clampf(s*1.2-.16*noise(j),0.,1.)
		if v<=.005:continue
		var side:=1. if j%2 else -1.
		var q:=p+Vector2(side*(24.+v*(70.+42.*noise(j)))+cos(v*11+j)*8.,-v*(21.+92.*noise(j+23))+sin(j*2+v*6)*24.)
		var flap:=.55+.59*absf(cos(v*17.+j))
		halo(c,q,14.,lilac,a*.54)
		stamp(c,MOTH,q,flap*(1.31 if front else .83),side*(.72-v),a*smoothstep(0.,.12,v))
