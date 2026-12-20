extends RefCounted
## The wide shot uses the live bridge and the actual endpoints. The curtain
## wipes to a side view at the tide line, mirrored with the breached wall.
## All poses, debris and sounds derive from the same local clock. Redrawing
## or skipping the performance cannot advance combat or grant any loot.
const Art=preload("res://game/world/reef_king_art.gd")
const B=preload("res://game/world/reef_king_body_stage.gd")
const Bay=preload("res://game/world/reef_king_bay_stage.gd")
const L=preload("res://game/field/life_art.gd")
const Voice=preload("res://game/audio/side_audio.gd")
# Editorial marks stay on the same frames as the moving body. Only
# physical actions spend a voice. The death sample already spans the
# first two seconds of the collapse and its engraved plates ringing.
const FOLEY:={"splash":"dash","landing":"impact","roar":"windup","swing":"slash",
	"lash_crack":"attack","break":"break","blast":"attack","bell":"impact","whoosh":"dash"}
const MARKS:=[
	[[.04,"bubble"],[.28,"splash"],[.85,"step"],[1.11,"servo"],[1.35,"landing"],[1.82,"splash"],
		[2.01,"bell"],[2.42,"rope"],[2.7,"roar"],[3.14,"swing"],[3.29,"lash_crack"],[3.33,"landing"],[3.94,"clue"],[4.36,"splash"]],
	[[.25,"bubble"],[.83,"rope"],[1.26,"servo"],[1.6,"seal"],[1.99,"riposte"],[2.24,"bubble"],
		[2.82,"splash"],[3.36,"clue"],[3.97,"jump"],[4.18,"whoosh"],[4.72,"bubble"],[5.26,"bell"]],
	[[.32,"servo"],[.72,"roar"],[1.08,"break"],[1.46,"charge"],[1.89,"bomb"],[2.11,"break"],
		[2.44,"landing"],[2.83,"blast"],[3.14,"splash"],[3.41,"fuse_pop"],[3.83,"hiss"],[4.69,"pickup"],[5.31,"splash"]]
]


static func duration(kind:int)->float:
	return 4.8 if kind<0 else 5.8


static func cue(h,d,kind:int,previous:float,age:float)->void:
	for beat:Array in MARKS[kind+1]:
		if beat[0]<=previous or beat[0]>age:continue
		if FOLEY.has(beat[1]) and (kind!=1 or beat[0]>=2.):
			Voice.play(Voice.CITADEL,FOLEY[beat[1]],h.king(),d.actor,-4. if beat[1]=="landing" else -7.)
		if beat[0]<.45 or beat[0]>duration(kind)-.55:
			var p:Vector2=h.king()
			if not h.clear(d,p):continue
			var tint:=B.LIGHT if kind!=1 else B.HOT
			d.view.ring(p,tint,35.,.41)
			d.view.burst(p,tint,12 if Game.settings.motion else 4,61.)
			if Game.settings.motion and beat[1]=="splash":d.view.quake(1.4)


static func _edge(kind:int,age:float)->float:
	return minf(age,duration(kind)-age)


static func draw(h,d,c:CanvasItem,cam:Vector2,kind:int,age:float)->void:
	if _edge(kind,age)>=.4:return
	Art._bridge(h,d,c,cam,d.elapsed)
	var col:=B.LIGHT if kind!=1 else B.HOT
	var rise:=smoothstep(0.,.4,_edge(kind,age))
	for x in range(0,h.task.span+1,10):
		var p:Vector2=h.pos(x)
		if not h.clear(d,p):continue
		var q:=p-cam+Vector2(0,6.)
		var k:=.5+.5*cos(age*13.-x*.057)
		L.glow(c,q,5.+k*12.,col,.6*k)
		B.box(c,q.x,q.y,2.,1.5,col)
		B.box(c,q.x,q.y-3.-k*12.*rise,1.,2.,B.PEARL)
	if not h.clear(d,h.king()):return
	var king:Vector2=h.king()-cam
	if age<.4 and kind<0:
		L.glow(c,king,31.,B.HOT,.67*rise)
		for j in 2:B.gem(c,king+Vector2(h.task.side*(j*7-14),-5),2.1,B.GOLD)
	elif age<.4 or kind<0:Art._beast(h,c,king,d.elapsed)
	else:Art.after(c,king,h.task.side,1.-_edge(kind,age)/.4,kind==0)


# This close-up is drawn by the cockpit, above visibility and shaft
# lighting. Restoring the transform after each group keeps the 480×270
# theatrical grid independent of the selected output resolution.
static func _place(c:CanvasItem,p:Vector2,angle:=0.,axis:=Vector2.ONE)->void:
	c.draw_set_transform(p*3.,angle,axis*3.)


static func _crest(c:CanvasItem,at:Vector2,dt:float,r:float,col:Color,quiet:bool)->void:
	if dt<0. or dt>1.:return
	var progress:=1.-(1.-dt)*(1.-dt)
	var rad:=progress*r
	for s in [-1,1]:
		var p:=at+Vector2(s*rad,0.)
		c.draw_line(p,p-Vector2(s*(1.+dt*21.),0.),Color(col,1.-dt),2.)
	for i in (9 if quiet else 32):
		var u:=dt*1.55
		var ray:=Vector2(sin(i*31.42+i*.29),-.31-.53*absf(cos(i*2.92)))
		var p:=at+ray*r*u+Vector2.DOWN*1.09*r*u*u
		if p.y>208:continue
		var trail:=ray+Vector2(0.,2.18*u)
		c.draw_line(p,p-trail*5.,Color(col,1.-dt),1.5)
		B.box(c,p.x,p.y,1.5,1.3,B.PEARL)


static func _wash(c:CanvasItem,degree:float,hot:bool,quiet:bool)->void:
	if degree<=0.:return
	var tint:=B.PRAWN if hot else B.SEA
	if quiet:
		B.box(c,0,0,480,270,Color(Bay.INK,degree))
		return
	for j in 60:
		var x:=float(j*8)
		var y:=293.-335.*degree+10.*sin(j*.31+degree*7.)+4.*cos(j*2.01)
		B.box(c,x,y,8,340.,Bay.INK)
		B.box(c,x,y,8,12.,B.WINE if hot else B.REEF)
		B.box(c,x,y,8,5.,tint)
		B.box(c,x,y,8,1.,B.PEARL)
		if j%3:B.box(c,x+1,y-4.-j%9,2,2,tint)


# Tower feet detach at different times. Roof tiles follow the same fall as
# their parent before the second impact releases them into the tide.
static func _citadel(c:CanvasItem,p:Vector2,axis:Vector2,t:float,kind:int,shake:float)->void:
	var death:=kind==1
	var fall:=smoothstep(1.74,2.67,t) if death else 0.
	var seam:=smoothstep(.66,1.89,t) if kind>=0 else .0
	var hue:=B.HOT if death else B.LIGHT
	var bank:=.08*sin(t*3.)*seam+.33*fall
	if fall<1.:
		_place(c,p,axis.x*bank,axis)
		B.shell(c,t,hue,seam,shake)
		var base:=p+Vector2(0,-33).rotated(axis.x*bank)
		_place(c,base,axis.x*bank,axis)
		B.parapet(c,t,smoothstep(1.15,1.6,t))
	for j in range(-1,2):
		var span:=maxf(0.,t-1.74-.16*(j+1)) if death else 0.
		var lit:=smoothstep(1.08+.33*j,1.59+.33*j,t) if kind<0 else 1.
		var q:=p+Vector2(39.*j*axis.x,-40.).rotated(axis.x*bank)
		var spin:=bank
		if span>0.:
			lit=1.-smoothstep(0.,.56,span)
			var vel:=1. if j==0 else float(j)
			q+=Vector2(vel*axis.x*(23.+absf(j)*55.)*span,-56.*span+180.*span*span)
			spin+=vel*2.3*span
		if q.y>219.:continue
		_place(c,q,spin*axis.x,axis)
		B.tower(c,3 if j==0 else 1,t,lit,j!=1)
	_place(c,Vector2.ZERO)


static func _animal(c:CanvasItem,p:Vector2,axis:Vector2,t:float,kind:int,bob:Vector2,tilt:float)->void:
	var alive:=kind==0 and t>=1.99
	var dying:=kind==1
	var walk:=1.-smoothstep(1.7,2.46,t) if kind<0 else .12
	var raised:=.69+.13*sin(t*2.)
	var blink:=maxf(0.,1.-absf(t-1.83)*10.)
	var palm:=Vector2(-64.+sin(t*5.)*3.,-3.+cos(t*5.)*4.)
	var open:=.23+.14*sin(t*3.)
	var bend:=0.
	if kind<0:
		var brace:=smoothstep(2.25,2.99,t)
		var stop:=smoothstep(3.1,3.31,t)
		var release:=smoothstep(3.5,4.36,t)
		raised+=.44*brace-.42*stop
		palm=palm.lerp(Vector2(-63,-42),brace).lerp(Vector2(-98,9),stop).lerp(Vector2(-75,-6),release)
		open=lerpf(open,.99,brace)-stop*.96+release*.41
	elif dying:
		bend=smoothstep(1.66,2.46,t)
		raised=1.-bend
		palm=palm.lerp(Vector2(-65,-24),smoothstep(.51,1.36,t)).lerp(Vector2(-73,3),bend)
		open=.6*(1.-bend)
	else:
		var bow:=sin(PI*smoothstep(2.76,3.68,t))
		var swim:=smoothstep(3.63,4.49,t)
		blink=maxf(blink,smoothstep(.29,.79,bow))
		raised=.72+.23*sin(t*3.)-.47*bow
		bend=bow*.4+.73*swim
		walk=.86*sin(PI*smoothstep(1.78,2.99,t))+.73*swim
		palm=Vector2(-65.+sin(7.*t)*7.,-8.+bow*10.-sin(t*5.)*7.)
	_place(c,p,tilt*axis.x,axis)
	for i in [1,3,5]:B.leg(c,bob,t,i,walk,bend,alive)
	_place(c,p+Vector2(-12.,-9.)*axis,tilt*axis.x,axis*.69)
	B.arm(c,Vector2(-84.,-22.+11.*sin(3.9*t)),.15+open*.63,true,alive)
	_place(c,p,tilt*axis.x,axis)
	for i in [0,2,4]:B.leg(c,bob,t,i,walk,bend,alive)
	B.face(c,t,blink,raised,alive,dying and t>1.91)
	B.arm(c,palm,open,false,alive,kind>=0 and not alive)
	if kind<0 and t>3.27 and t<3.65:
		var k:=1.-(t-3.27)/.38
		L.glow(c,palm-Vector2(23,0),42.,B.GOLD,k*.82)
		Art.Mark._spark(c,palm-Vector2(37,0),k*12.,B.PEARL)
	_place(c,Vector2.ZERO)


static func _release(c:CanvasItem,base:Vector2,axis:Vector2,t:float,quiet:bool)->void:
	var open:=smoothstep(1.53,2.33,t)
	var wash:=sin(PI*smoothstep(1.59,2.48,t))
	var at:=base+Vector2(5.,-15.)*axis
	L.glow(c,at,74.,B.LIGHT,wash*(.25 if quiet else .89))
	if wash>0.:
		for i in 3:
			var r:=16.+open*(35.+i*21.)
			c.draw_arc(at,r,1.2*i+.47,1.2*i+2.5,36,Color(B.LIGHT,wash),1.75)
	for i in (19 if quiet else 53):
		var dt:=t-1.58-.041*i
		if dt<0. or dt>2.43:continue
		var s:=sin(11.74*i)
		var stem:=at+Vector2(63.*s-51.*smoothstep(.2,2.,t-1.6),30.*sin(i*6.71))*axis
		var p:=stem+Vector2(17.*sin(dt*3.+i),-67.*dt)
		var alpha:=sin(PI*dt/2.43)
		if i%3:
			c.draw_circle(p,1.3+2.*s*s,Color(B.LIGHT,alpha*.71),false,1.)
			B.box(c,p.x-1,p.y-1,1,1,Color(B.PEARL,alpha))
		else:
			Art.Mark._spark(c,p,3.5*alpha,B.GOLD)
			L.glow(c,p,11.,B.GOLD,alpha*.54)


static func _embers(c:CanvasItem,base:Vector2,axis:Vector2,t:float,quiet:bool)->void:
	# Fragments retain the hue, joint and launch direction of their layer.
	# A gust breaks the exposed torso into bands of carapace. Each band
	# lifts from its old position, rolls in the current and turns to ash.
	for i in (40 if quiet else 76):
		var u:=i%13
		var v:=int(i/13)
		var dt:=t-2.74-u*.014-v*.019
		if dt<=0. or dt>=1.52:continue
		var height:=sin(PI*minf(1.,dt/1.36))
		var q:=Vector2(-78.+u*7.8,16.-v*5.7)
		q+=Vector2(dt*dt*75.+sin(i*1.75)*dt*24.,-height*(34.+u*4.+20.*cos(i*4.7)))
		var p:=base+q*axis
		var ash:=smoothstep(.1,1.29,dt)
		var tint:Color=[B.HOT,B.RED,B.BRONZE,B.PRAWN][i%4]
		var line:=Vector2.from_angle(dt*(4.+i%3)+i*.46)*(4.7-4.*ash)
		c.draw_line(p-line,p+line,Color(B.D,1.-ash),5.-ash*4.)
		c.draw_line(p-line,p+line,Color(tint.lerp(B.GOLD,ash),1.-ash),3.2-2.7*ash)
		if i%3==0:B.box(c,p.x,p.y-1.,1.6,1.5,Color(B.PEARL,1.-ash))
	for i in (54 if quiet else 131):
		var tier:=i%3
		var launch:float=[1.86,2.47,2.81][tier]
		var dt:=t-launch-.33*absf(sin(i*4.8))
		if dt<=0. or dt>2.17:continue
		var a:=i*1.33
		var x:=sin(a)
		var height:float=[-77.,-19.,12.][tier]
		var p:=base+Vector2(29.+43.*x-tier*tier*12.,height+11.*cos(i*8.6))*axis
		var v:=Vector2(x*88.,-44.-56.*absf(cos(i*4.33)))
		var k:=smoothstep(.16,1.72,dt)
		if i%4==0 or dt>1.:
			if i%4!=0:continue
			p+=v*dt*.71+Vector2(sin(t*4.+a)*4.,26.*dt)
			Art.Mark._spark(c,p,3.4*(1.-k),B.HOT)
			L.glow(c,p,12.,B.RED,.4*(1.-k))
			continue
		p+=v*dt+Vector2.DOWN*184.*dt*dt
		if p.y>=207.:continue
		var dir:=Vector2.from_angle(dt*6.+a)*(2.+2.*absf(x))
		var hue:Color=[B.GOLD,B.SEA,B.PRAWN][tier]
		c.draw_line(p-dir,p+dir,B.D,4.)
		c.draw_line(p-dir,p+dir,hue,2.)
		B.box(c,p.x,p.y-1.,2.,1.,B.PEARL)
	for j in 3:
		var p:=base+Vector2(24.-j*25.,-30.+j*20.)*axis
		var burst:=sin(PI*smoothstep(1.77+.43*j,2.72+.47*j,t))
		L.glow(c,p,78.,B.HOT,burst*(.26 if quiet else .91))
		if burst>.03:Art.Mark._spark(c,p,burst*16.,B.GOLD)
		var born:=smoothstep(3.37,4.6,t)
		if born>0.:
			var q:=base+Vector2((j-1.)*24.,20.-born*(20.+sin(4.*t+j)*7.+9.*(j%2)))*axis
			L.glow(c,q,16.,B.GOLD,born*.83)
			Art.Mark._diamond(c,q,B.GOLD,2.5+(2.5+2.*(j%2))*born)


static func front(h,_d,c:CanvasItem,_cam:Vector2,kind:int,age:float)->void:
	_place(c,Vector2.ZERO)
	var quiet:bool=not Game.settings.motion
	var edge:=_edge(kind,age)
	if edge<.4:
		_wash(c,smoothstep(0.,.4,edge),kind==1,quiet)
		c.draw_set_transform(Vector2.ZERO)
		return
	var speed:=.51 if quiet else 1.
	var axis:=Vector2(h.task.side,1.)
	var origin:=Vector2(249.,171.)
	var t:=age
	var warm:=.1
	var pan:=0.
	var pulse:=.39
	var bob:=Vector2(0.,2.*sin(t*5.)*speed)
	var lift:=Vector2.ZERO
	var shell:=Vector2.ZERO
	var size:=1.
	var tilt:=0.
	var quake:=0.
	if kind<0:
		var walk:=1.-smoothstep(.45,2.4,t)
		var slam:=sin(PI*smoothstep(3.16,3.67,t))
		pan=-13.*walk*speed
		origin.x+=axis.x*walk*129.
		bob.y+=(sin(t*11.)*walk*4.+slam*6.-7.*sin(PI*smoothstep(2.05,3.31,t)))*speed
		bob.x-=6.*slam
		pulse=.18+.56*smoothstep(1.27,2.68,t)
		warm=.13+.25*slam
		quake=slam
	elif kind==0:
		var slip:=smoothstep(1.51,2.93,t)
		var dive:=smoothstep(3.59,5.17,t)
		pan=15.*slip*speed
		var bow:=sin(PI*smoothstep(2.79,3.66,t))
		bob.y+=bow*6.
		lift=Vector2(-81.*slip-249.*dive,4.*slip-108.*dive-23.*sin(PI*dive))
		shell=Vector2(46.*slip,7.*slip-15.*sin(PI*slip))
		size=1.-.23*slip-.41*dive
		tilt=-.12*bow+.44*sin(PI*dive)
		pulse=.31+.53*slip
		warm=.17*(1.-slip)
	else:
		var drop:=smoothstep(1.94,2.46,t)
		quake=sin(PI*smoothstep(.63,2.92,t))
		bob.y+=drop*9.
		bob.x-=drop*21.
		shell=Vector2(6.*drop,13.*drop)
		tilt=-.28*drop
		warm=.12+.88*sin(PI*smoothstep(.69,5.27,t))
		pulse=warm
	if not quiet:
		origin+=Vector2(sin(57.*t),cos(43.*t))*quake*2.
		pan+=quake*2.*sin(t*41.)
	Bay.bay(c,t*speed,warm,pan*axis.x,pulse,quake)
	var body:=origin+(bob+lift)*axis
	var bed:=origin+(Vector2(27,-22)+shell+bob*(1.-smoothstep(.95,2.,t) if kind>=0 else 1.))*axis
	_citadel(c,bed,axis,t,kind,quake)
	if kind!=1 or t<3.02:
		_animal(c,body,axis*size,t,kind,bob,tilt)
		if kind!=1:
			L.glow(c,body+Vector2(-20,-32)*axis*size,36.*size,B.LIGHT if kind==0 else B.HOT,.16)
			L.glow(c,bed+Vector2(0,-59),54.,B.HOT,.19+.07*sin(t*2.6))
	Bay.foam(c,t*speed,warm,quake)
	if kind<0:
		for j in 3:
			var step:=.85+.49*j
			_crest(c,origin+axis*Vector2(30*j-34,33),t-step,46.,B.LIGHT,quiet)
		_crest(c,origin+axis*Vector2(-117,33),t-3.29,98.,B.LIGHT,quiet)
	elif kind==0:
		_crest(c,origin+axis*Vector2(64,32),t-2.75,73.,B.LIGHT,quiet)
		_crest(c,origin+axis*Vector2(-77,32),t-3.96,65.,B.LIGHT,quiet)
		_release(c,origin,axis,t,quiet)
	else:
		_embers(c,origin,axis,t,quiet)
		_crest(c,origin+axis*Vector2(22,33),t-2.44,97.,B.HOT,quiet)
		_crest(c,origin+axis*Vector2(-52,33),t-3.04,102.,B.GOLD,quiet)
	B.box(c,0,0,480,12,Bay.INK)
	B.box(c,0,253,480,17,Bay.INK)
	B.box(c,0,0,480,270,Color(Bay.INK,1.-smoothstep(.4,.75,edge)))
	c.draw_set_transform(Vector2.ZERO)
