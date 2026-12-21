extends RefCounted
## B002. The shell is a live rolling body. Movement, contacts and effects
## advance once at simulation time. The stored fields are JSON-safe so a
## save between impacts cannot pay out a second hit for the same pass.
const Rig=preload("res://game/world/warden_rig.gd")
const Voice=preload("res://game/world/warden_sound.gd")
const Travel=preload("res://game/world/warden_traversal.gd")
const Frames=preload("res://game/world/warden_shell_frames.gd")
const RADIUS:=39.
const RELEASE:=.95
const STEP:=1./120.
const ART=preload("res://game/art/keepers/B002.png")


static func active(m:Dictionary)->bool:
	return m.has("carapace") and m.state in ["charge","strike"]


static func prepare(b,f,m:Dictionary)->void:
	var d=f.dive
	var g:=Travel._state(m,2)
	g.scale=1.
	var dir:=signf(d.actor.x-m.p.x)
	if dir==0.:dir=b.face
	m.carapace={"face":b.face,"dir":dir,"scale":g.scale,"fold":0.,"angle":0.,
		"turn":dir,"speed":0.,"vy":0.,"floor":_bed(d,m.p),"time":0.,"pass_no":0,"limit":4 if m.phase2 else 3,
		"bounce":0,"distance":0.,"hits":0,"touch":false,"guard":0.,"thump":0.,
		"stop":-1.,"last_spark":-.1,"pieces":[],"launch_y":m.p.y}
	m.duration=maxf(m.duration,1.04 if m.phase2 else 1.24)
	m.timer=m.duration
	m.window=(3.82 if m.phase2 else 3.39)+RELEASE
	m.lanes=[]
	# Counter opportunity is earned by escaping the physical contacts.
	m.erase("tell")
	m.erase("combo")
	m.anchor_x=m.p.x
	m.anchor_y=m.p.y
	Voice.play(2,"windup",m.p,d.actor,-2.)


static func _bed(d,p:Vector2)->float:
	var cell:Vector2i=d.tile_at(p)
	for i in range(1,14):
		if d.cave.solid(cell.x,cell.y+i):return 20.*(cell.y+i)
	return p.y+280.


static func pose(b,d,m:Dictionary,dt:float)->void:
	var r:Dictionary=m.carapace
	b.face=r.face
	if m.state=="charge" and dt>0.:
		r.floor=_bed(d,m.p)
		var base:float=r.floor-RADIUS*r.scale
		m.p=Travel._sweep(d,m.p,Vector2(m.p.x,move_toward(m.p.y,base,dt*228.)))
		r.fold=clampf((b.fraction-.03)/.87,0.,1.)
		r.thump=.42*sin(PI*smoothstep(.63,.97,b.fraction))
	var g:=Travel._state(m,2)
	g.floor=r.floor
	g.angle=0.
	g.speed=0.
	g.vy=r.vy
	g.lift=0.
	g.action="windup" if m.state=="charge" else ("strike" if r.stop<0. else "recover")
	g.grounded=m.p.y>=r.floor-RADIUS*r.scale-.1
	g.feet=[r.floor,r.floor,r.floor,r.floor,r.floor]
	g.motion={}
	b.vents=PackedVector2Array([m.p,m.p,m.p])
	b.lash.clear()


static func targets(_b,m:Dictionary)->Array[Vector3]:
	var r:Dictionary=m.carapace
	var k:float=r.scale
	var p:Vector2=m.p
	var result:Array[Vector3]=[Vector3(p.x,p.y,36.*k)]
	if r.fold>=.999:
		var shape:=Frames.edges(r)
		for side:float in [1.,-1.]:
			var rim:=Frames.extent(shape,side,r.face)
			result.append(Vector3(p.x+(rim-18.)*side*k,p.y,17.*k))
		return result
	var reach:float=1.-smoothstep(.45,.93,r.fold)
	if reach>.05:
		for part in [Vector3(50,1,17),Vector3(-47,3,18),Vector3(-9,-38,14)]:
			var v:=Vector2(part.x*r.face,part.y)*reach*k
			result.append(Vector3(p.x+v.x,p.y+v.y,part.z*k*reach))
	return result


static func strike(_b,f,m:Dictionary)->void:
	var r:Dictionary=m.carapace
	m.state="strike"
	m.timer=m.window
	m.after=m.window
	m.fired=1
	r.fold=1.
	r.speed=129.
	r.thump=.71
	f.dive.view.quake(1.8)
	Voice.play(2,"attack",m.p,f.dive.actor)


## Sweep the actual depth silhouette, including the protruding rim. The
## bank and the pilot see the same twelve bands as the rendered frame.
static func _wall(d,from:Vector2,to_x:float,r:Dictionary,shape:Array)->Dictionary:
	var dir:float=r.dir
	var right:=dir>0.
	var pixel:float=Frames.PIXEL*r.scale
	var height:float=(shape[0]+shape[1])*pixel
	var top:float=from.y+RADIUS*r.scale-height
	var slot:=2 if dir*r.face>0. else 3
	var first:=floori(from.x/20.)+int(dir)
	var best:=to_x
	var tile:=Vector2i.ZERO
	var found:=false
	var contact:=Vector2.ZERO
	for j in Frames.BANDS:
		var rim:float=shape[2*j+slot]*pixel
		if rim<=0.:continue
		var last:=floori((to_x+dir*(rim+.001))/20.)
		var y0:=top+height*j/Frames.BANDS
		var y1:=top+height*(j+1)/Frames.BANDS
		for x in range(first,last+int(dir),int(dir)):
			var edge:float=20.*(x if right else x+1)
			var stop:=edge-dir*rim
			if (best-stop)*dir<-.001:continue
			for y in range(floori((y0+.005)/20.),floori((y1-.005)/20.)+1):
				if not d.cave.solid(x,y):continue
				best=stop
				tile=Vector2i(x,y)
				contact=Vector2(edge,clampf((y0+y1)*.5,20.*y,20.*y+20.))
				found=true
				break
	# The next view can present a wider facet immediately on contact. Never
	# teleport the body in reverse if it was already touching that corner.
	return {"x":maxf(from.x,best) if right else minf(from.x,best),"hit":found,"tile":tile,"at":contact}


static func _clearance(local:Vector2,r:Dictionary,shape:Array)->float:
	var pixel:float=Frames.PIXEL*r.scale
	var height:float=(shape[0]+shape[1])*pixel
	var low:float=RADIUS*r.scale-height
	var x:float=-r.face*local.x
	var nearest:=INF
	for j in Frames.BANDS:
		var high:=low+height/Frames.BANDS
		var dx:=x-clampf(x,-shape[2+2*j]*pixel,shape[3+2*j]*pixel)
		var dy:=local.y-clampf(local.y,low,high)
		nearest=minf(nearest,dx*dx+dy*dy)
		low=high
	return sqrt(nearest)


static func _contact(b,f,m:Dictionary,from:Vector2,shape:Array)->void:
	var r:Dictionary=m.carapace
	var d=f.dive
	var p:Vector2=d.actor
	var nearest:=from if from.is_equal_approx(m.p) else Geometry2D.get_closest_point_to_segment(p,from,m.p)
	var distance:=_clearance(p-nearest,r,shape)
	if distance>13.:r.touch=false
	var mask:=1<<int(r.pass_no)
	if distance>3. or m.brace or r.touch or int(r.hits)&mask:return
	if r.guard>0. or not f._visible(nearest,p):return
	r.touch=true
	var amount:=clampf(10.+float(b.profile.dmg)*.26,15.,28.)*float(f._difficulty)*float(m.get("damage_scale",1.))
	var before:float=d.hp
	d.hurt(roundf(amount),nearest,"遭遇"+b.title())
	if d.hp>=before:return
	Voice.play(2,"impact",nearest,p)
	m.grazed=true
	r.hits=int(r.hits)|mask
	r.guard=.48
	d.vel=Vector2(r.dir*(234. if m.phase2 else 207.),-164.)
	if "grounded" in d:d.grounded=false
	if "impact_lock" in d:d.impact_lock=.16


static func _chips(r:Dictionary,at:Vector2,side:float,count:int)->void:
	if not Game.settings.get("motion",true):return
	for j in count:
		var h:=fposmod(19.1*r.time+1.719*j,1.)
		r.pieces.append([at.x,at.y,r.time,side*(27.+93.*h),-(31.+fmod(j*33.+57.*h,91.)),j%3])


static func _stop(r:Dictionary)->void:
	r.stop=r.time
	r.last_angle=r.angle
	var spin:float=r.get("turn",r.dir)
	var remaining:=fposmod(-r.angle*spin,TAU)
	if remaining>TAU-.4:remaining-=TAU
	r.end_angle=r.angle+spin*remaining


static func _step(b,f,m:Dictionary,dt:float)->void:
	var r:Dictionary=m.carapace
	var d=f.dive
	var k:float=r.scale
	var radius:=RADIUS*k
	var from:Vector2=m.p
	r.thump=move_toward(r.thump,0.,dt*6.)
	r.guard=maxf(0.,r.guard-dt)
	r.time+=dt
	var resting:bool=r.stop>=0.
	var u:=clampf((r.time-r.stop)/RELEASE,0.,1.) if resting else 0.
	if resting:
		r.speed=move_toward(r.speed,0.,dt*370.)
		r.angle=lerpf(r.last_angle,r.end_angle,smoothstep(0.,.40,u))
		r.fold=1.-clampf((u-.41)/.55,0.,1.)
	else:
		r.speed=move_toward(r.speed,317. if m.phase2 else 266.,dt*961.)
	var expected:float=from.x+r.speed*dt*r.dir
	# Wall impulses reverse the linear velocity. The heavy crystal crown
	# keeps its angular momentum across impacts and only brakes at rest.
	if not resting:r.angle+=r.speed*dt*float(r.get("turn",r.dir))/(radius*.84)
	var shape:=Frames.edges(r)
	var wall:=_wall(d,from,expected,r,shape)
	m.p.x=wall.x
	var travel:float=m.p.x-from.x
	r.distance+=absf(travel)
	r.floor=_bed(d,m.p)
	r.vy=minf(332.,r.vy+dt*666.)
	if r.vy<0.:
		var ceiling:=Travel._bound(d,m.p,true)
		if m.p.y+r.vy*dt<ceiling+radius:r.vy=0.
	m.p.y+=r.vy*dt
	if m.p.y>=r.floor-radius:
		if r.vy>55.:
			r.thump=.82
			_chips(r,Vector2(m.p.x,r.floor),-r.dir,8)
			d.view.quake(1.1)
			Voice.play(2,"impact",m.p,d.actor,clampf(r.vy*.02-8.,-6.,-1.))
		m.p.y=r.floor-radius
		r.vy=0.
		if absf(travel)>.01 and r.time-r.last_spark>.045:
			_chips(r,Vector2(m.p.x,r.floor),-r.dir,2)
			r.last_spark=r.time
	if resting:return
	_contact(b,f,m,from,shape)
	if wall.hit:
		var at:Vector2=wall.at
		_chips(r,at,-r.dir,17)
		d.view.quake(2.4)
		d.view.burst(at,Color("ffb345"),9,71)
		if Travel.break_wall(d,m,wall.tile):Voice.rock(2,at,d.actor)
		else:Voice.play(2,"impact",at,d.actor)
		r.bounce+=1
		r.thump=1.
		r.dir=-r.dir
		r.speed=182.
		r.vy=-113.*k
		if r.pass_no+1>=r.limit:
			_stop(r)
		else:
			r.pass_no+=1
			m.fired=int(m.fired)|(1<<int(r.pass_no))
			Voice.play(2,"dash",at,d.actor,-5.)
	if r.stop<0. and r.time>=m.window-RELEASE:_stop(r)


static func resolve(b,f,m:Dictionary)->void:
	var r:Dictionary=m.carapace
	var elapsed:=clampf(m.window-m.timer,0.,m.window)
	# No new time on a duplicate callback or a restored draw tick.
	while elapsed-r.time>.000001:
		_step(b,f,m,minf(STEP,elapsed-r.time))
		if r.stop>=0. and r.time>=r.stop+RELEASE:
			m.timer=0.
			r.fold=0.
			break
	while not r.pieces.is_empty() and r.time-r.pieces[0][2]>.36:r.pieces.pop_front()


static func finish(_b,_f,m:Dictionary)->void:
	var free:bool=not m.grazed or m.brace
	m.counter=1.24 if free else .57
	if free:
		m.opening=m.counter
		m.opening_span=m.counter
	m.cool=maxf(m.counter,1.07)
	m.track_span=m.cool
	m.hunt_phase="track"
	m.hunt_move=""
	m.hunt_side=-m.get("hunt_side",1.)
	m.gait.speed=0.
	m.gait.vx=0.
	m.gait.vy=0.
	m.gait.action="idle"
	m.lanes=[]
	m.after=0.
	m.erase("carapace")


static func draw(c:CanvasItem,b,m:Dictionary,center:Vector2,t:float,s:Dictionary,ink:Color)->void:
	var r:Dictionary=m.carapace
	var base:Vector2=center+Vector2.DOWN*(r.floor-m.p.y)
	var shade:=1.-smoothstep(0.,41.,r.floor-m.p.y-RADIUS*r.scale)
	if shade>.001 and preload("res://game/world/cavern_atlas.gd").halo!=null:
		c.draw_set_transform(base,0.,Vector2(1.,.11))
		var profile:=Frames.edges(r)
		var half:float=(Frames.extent(profile,1.,r.face)+Frames.extent(profile,-1.,r.face))*.5
		var w:float=lerpf(65.,half,r.fold)*r.scale
		c.draw_texture_rect(preload("res://game/world/cavern_atlas.gd").halo,Rect2(-w,-w,2.*w,2.*w),false,Color("080621",.72*shade))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	Rig.paint(c,b,center,t,s,ink)
	if not Game.settings.get("motion",true):return
	for chip in r.pieces:
		var u:float=r.time-chip[2]
		var drift:=Vector2(chip[3],chip[4]+183.*u)
		var pos:Vector2=Vector2(chip[0],chip[1])+drift*u+center-m.p
		var size:=1.-smoothstep(.06,.35,u)
		if chip[5]==0:
			c.draw_line(pos,pos-drift.normalized()*6.*size,Color("ff943b",size),1.4)
			c.draw_circle(pos,.87*size,Color("ffeda7",size))
		else:
			var rect:=Rect2(239,375,24,23) if chip[5]==1 else Rect2(309,171,24,23)
			c.draw_set_transform(pos,u*(chip[3]*.27),Vector2.ONE*size)
			c.draw_texture_rect_region(ART,Rect2(-1.6,-1.2,3.2,2.4),rect,Color("d4b984",size))
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
