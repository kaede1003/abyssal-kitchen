extends RefCounted
## Wake effects live behind the creature and every warning lane. Their clock
## never drives threat, collision, targeting, loot or the persistent mob.
const S=preload("res://game/world/warden_stage.gd")
const Elites=preload("res://game/world/dive_elites.gd")
const CREAM=Color("fff3be")
const INK=Color("241a39")
var cues:Array[Dictionary]=[]


func arrive(m:Dictionary)->void:
	var code:=int(m.get("elite",0))
	if m.kind=="boss":
		code=int(str(m.get("warden","B014")).substr(1))
	elif not Elites.HOMES.has(code):
		return
	for cue in cues:
		if is_same(cue.who,m):return
	var life:=.5 if code>16 else (.88 if code==14 else 1.33)
	cues.append({"code":code,"age":0.0,"life":life,"who":m,"p":m.p})


func fallen(m:Dictionary)->void:
	for i in range(cues.size()-1,-1,-1):
		if is_same(cues[i].who,m):cues.remove_at(i)
	var elite:=int(m.get("elite",0))
	if Elites.HOMES.has(elite):
		# The body and crown are in dive_remains. Only the den reacts here.
		cues.append({"code":elite,"age":0.0,"life":.76,"who":null,"p":m.p})


func advance(dt:float)->void:
	for i in range(cues.size()-1,-1,-1):
		var e:=cues[i]
		e.age+=dt
		if e.age>=e.life or (e.who!=null and not e.who.wake):
			cues.remove_at(i)


func paint(c:CanvasItem,cam:Vector2)->void:
	for e in cues:
		var p:Vector2=(e.who.p if e.who!=null else e.p)-cam
		if not Rect2(-135,-135,750,540).has_point(p):continue
		var u:float=e.age/e.life
		motif(c,e.code,p,u,e.who==null)


## One cut gemstone, leaf, tooth or blade. The contrasting shaded facet
## follows its axis instead of stretching a stock particle sprite.
static func _facet(c:CanvasItem,a:Vector2,b:Vector2,r:float,col:Color)->void:
	if r<.28 or a.distance_squared_to(b)<1.0:return
	var mid:=a.lerp(b,.37)
	var v:=(b-a).normalized().orthogonal()*r
	c.draw_colored_polygon(PackedVector2Array([a,mid+v,b,mid-v]),col.darkened(.51))
	c.draw_colored_polygon(PackedVector2Array([a,mid+v,b]),col)
	c.draw_line(mid+v,b,Color(CREAM,col.a),.86)


static func motif(c:CanvasItem,n:int,p:Vector2,u:float,breaking:bool)->void:
	var a:=smoothstep(0,.14,u)*(1-smoothstep(.57,1.0,u))
	if a<.006:return
	var small:=n>16
	var tone:=Color(Elites.HOMES[n][3]) if small else S.tint(n)
	var size:=36.0 if small else 98.0
	if not Game.settings.get("motion",true):
		S.halo(c,p,size,tone,.20*a)
		return
	S.halo(c,p,size*1.35,tone,.32*a)
	var ink:=Color(tone,a)
	var forward:=1.0-pow(1-u,3.0)
	match n:
		1,4,7:
			# Mycelial threads, a thorn bloom, or the luminescent tongue fan.
			_bloom(c,p,n,u,ink,breaking)
		5,6,9,12:
			_water(c,p,n,u,ink,breaking)
		8,10,26:
			_mirrors(c,p,n,u,ink,breaking)
		11,13,16:
			_orbit(c,p,n,u,ink,breaking)
		2,3,14,15,58,92:
			_breach(c,p,n,u,ink,breaking)
	# A few receding mote trails connect the airborne shapes to the hide.
	for i in (8 if small else 19):
		var v:=Vector2.from_angle(i*2.4+n)
		var l:=size*(.54+.4*fposmod(i*.73,1))
		var tip:=p+v*l*(forward if breaking else 1.38-u*.99)
		var start:=tip+v*(1.0-2*int(breaking))*a*(2+i%5)
		c.draw_line(start,tip,Color(tone,a*.65),1.0)
		S.dot(c,tip,.79,Color(CREAM,a))


static func _bloom(c:CanvasItem,p:Vector2,n:int,u:float,k:Color,dying:bool)->void:
	for side in [-1.0,1.0]:
		var tip:=p+Vector2(side*22,35)
		var growth:=smoothstep(0,.58,u) if not dying else (1-u)
		for j in 14:
			var v:=clampf(growth*14-j,0,1)
			if v<=.01:break
			var h:float=(j+1)/14.0
			var b:=p+Vector2(side*(22+54*sin(PI*.83*h)+5*sin(h*13)),35-h*104)
			var to:=tip.lerp(b,v)
			var shade:=Color(INK.lerp(k,.44),k.a)
			c.draw_line(tip,to,shade,3.3)
			c.draw_line(tip,to,k,1)
			var end:=to+Vector2(side*(10+sin(j)*7),-10)*v
			if n==4:_facet(c,tip,end,4*v,k)
			elif j%3==1:
				c.draw_line(tip,end,k,1.0)
				var bulb:float=3.6*v
				if n==7:
					c.draw_circle(end,bulb,shade)
					c.draw_arc(end,bulb,PI,TAU,8,k,2)
				else:
					S.halo(c,end,10,k,k.a*.77)
					S.dot(c,end,bulb*.72,Color(CREAM,k.a))
			tip=to
	for j in 13:
		var bud:=p+Vector2(cos(j*4.2+u)*76,25-(j%7)*12-u*39)
		var drift:=Vector2.from_angle(j+u*4)*7
		if n==4:_facet(c,bud-drift,bud+drift,3,k)
		else:c.draw_circle(bud,1.3+j%3,k,false,.8)


static func _water(c:CanvasItem,p:Vector2,n:int,u:float,k:Color,dying:bool)->void:
	for side in [-1.0,1.0]:
		var prev:=p+Vector2(side*12,32)
		for j in 22:
			var v:=clampf(u*2-j/22.0,0,1.0)
			if v<=0:break
			var h:float=(j+1)/22.0
			var q:=Vector2(14+96*h,33-11*sin(h*6+u*5))
			match n:
				5:q=Vector2(30+49*h+8*sin(h*9),44-h*122)
				6:q=Vector2(12+80*sin(h*2.35),37-77*h*h)
				9:q=Vector2.from_angle(1.42-h*3.2-u*.65)*Vector2(98,74)
				12:q.y+=13*sin(h*PI)
			q.x*=side
			if dying:q+=Vector2(side*35*u,56*u*u)
			var next:=prev.lerp(p+q,v)
			c.draw_line(prev,next,Color(k,k.a*.24),6)
			c.draw_line(prev,next,k,1.3)
			if j%3==1:
				var b:=next+Vector2(side*(j%7),-6-u*(11+j%9))
				if n==5:_facet(c,b,b+Vector2(0,7),1.7,k)
				elif n==12:
					c.draw_line(b,next,k,2.3)
					c.draw_circle(b,2.1,Color(CREAM,k.a))
				else:
					c.draw_circle(b,1.5+j%4,k,false,.95)
					S.dot(c,b+Vector2(-1,-1),.8,Color(CREAM,k.a))
			prev=next


static func _mirrors(c:CanvasItem,p:Vector2,n:int,u:float,k:Color,dying:bool)->void:
	var r:=.38 if n==26 else 1.0
	for side in [-1.0,1.0]:
		var root:=p+Vector2(side*28,36)*r
		for j in 6:
			var v:=smoothstep(.04*j,.27+.05*j,u)
			if v<=.01:continue
			var base:=root+Vector2(side*5*j,-j*6)*r
			var tilt:=(-1.71+.28*j+.13*sin(4*u)) if n!=10 else (-1.31+.28*j)
			var reach:=49+32*sin(j*.97)
			if n==26:
				tilt=-2.18+.34*j+.72*(1-v)
				reach=61+10*cos(2.51*j)
			var out:=Vector2.from_angle(tilt)*Vector2(side,1)*r
			if dying:
				base+=out*(67*u)+Vector2.DOWN*(u*u*62*r)
				out=out.rotated(side*u*(j-3))
			var edge:=base+out*reach*v
			_facet(c,base,edge,(6+j%3)*r*v,k)
			if n==10:
				c.draw_line(edge,p+Vector2(side*66,-8)*r,Color(CREAM,k.a*.62),.9)
			if absf(u-(j*.08+.33))<.12:S.glint(c,edge,4*r,k)


static func _orbit(c:CanvasItem,p:Vector2,n:int,u:float,k:Color,dying:bool)->void:
	var signum:=1 if dying else -1
	for side in [-1,1]:
		var center:=p+Vector2(side*27*(1-u*1.5),-12)
		if n==11:
			c.draw_circle(center,61,Color("271538",k.a*.74))
			c.draw_arc(center,63,side*PI*.5-1.6,side*PI*.5+1.6,38,k,3.6)
			c.draw_arc(center,66,side*PI*.5-1,side*PI*.5+1,23,Color(CREAM,k.a),1)
		for j in 9:
			var ang:float=PI*j/9.0+side*PI*.5+signum*u*.97
			var v:=Vector2.from_angle(ang)
			var at:=center+v*(77+signum*19*u)
			var off:=v.orthogonal()
			if n==13:
				var pole:=Color("ff8071",k.a) if side==1 else k
				if j%3==1 and k.a>.38:S.spark(c,at,at-v*27,u+j,pole)
				_facet(c,at-v*6,at+v*6,2.5,pole)
			elif n==16:
				c.draw_line(at-v*4,at+v*4,k,2)
				c.draw_line(at-off*10-v*4,at+off*10-v*4,k,1)
				if j%3==0:_facet(c,at-v*7,at-v*23,4,k)
			else:
				_facet(c,at-v*8,at+v*13,3.1,k)


static func _breach(c:CanvasItem,p:Vector2,n:int,u:float,k:Color,dying:bool)->void:
	var r:=.38 if n>16 else (.63 if n==14 else 1.0)
	var base:=p+Vector2.DOWN*35*r
	var fire:=n in [15,92]
	for side in [-1.0,1.0]:
		for j in 10:
			var v:=clampf((u-.04*(j%5))*1.32,0,1)
			if v<=0:continue
			var lift:=47+68*fposmod(j*.61,1)
			var loc:=Vector2(side*(18+j*4+v*64),-lift*4*v*(1-v))
			if n in [2,14]:
				loc=Vector2.from_angle(PI*.33-v*PI*1.18)*Vector2(side*(68+j*4),44+j*4)
				loc.y-=36
			elif fire:loc.y=-lift*v
			elif n==3:loc.x+=side*sin(v*7)*20
			if dying:loc.y+=36*v*v
			var t:=base+loc*r
			var unit:=Vector2.from_angle(v*5+j)
			var h:=r*(5+3*cos(j))
			if fire:
				var peak:=t+Vector2(side*4,-29+9*cos(j))*r
				_facet(c,t,peak,h,k)
				c.draw_line(t,t.lerp(peak,.48),Color(CREAM,k.a),1.2)
			elif n==58 or n==14:
				_facet(c,t-unit*9*r,t+unit*9*r,h,k)
				if n==14 and j%3==1 and k.a>.32:S.spark(c,t,t-(t-p)*.27,u,Color("83dcff"))
			else:
				var cross:=unit.orthogonal()
				c.draw_colored_polygon(PackedVector2Array([t+unit*h,t+cross*h,t-unit*h*1.5,t-cross*h]),Color(INK,k.a))
				c.draw_line(t+unit*h,t+cross*h,k,1.75)
				c.draw_line(t+cross*h,t-unit*h*1.5,k,1)
