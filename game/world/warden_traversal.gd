extends RefCounted
## Tile contacts and travel are simulation state, not offsets applied by
## the renderer. The same sole line drives the root, foot IK and shadows.
const Footfalls = preload("res://game/world/warden_footfalls.gd")
const Motion = preload("res://game/world/warden_motion.gd")
const KIND := ["","leap","walk","dig","knuckle","cling","slide","float","bound",
	"swim","fly","pack","raft","fly","dig","heavy","hang"]
const SOLE := [0.,37.,39.,61.,54.,47.,37.,75.,49.,53.,56.,20.,41.,53.,18.,61.,56.]
const SPAN := [0.,42.,61.,43.,53.,68.,60.,38.,55.,77.,51.,64.,46.,50.,36.,43.,33.]
const STRIDE := [0.,42.,38.,44.,57.,66.,46.,70.,64.,115.,80.,54.,65.,92.,60.,45.,66.]
const SPEED := [0.,145.,72.,118.,115.,139.,77.,74.,184.,89.,158.,168.,89.,198.,143.,68.,104.]
const GAP := [0.,68.,80.,38.,53.,65.,74.,51.,78.,96.,81.,53.,78.,72.,45.,67.,66.]
const HIGH := [0.,62.,55.,67.,69.,62.,64.,67.,82.,63.,65.,37.,68.,66.,18.,82.,42.]
const STEP := Vector2(6.1,7.)
const AIR := [5,7,10,13,16]
const AQUATIC := [6,9,12]
const G := 620.


static func _state(m:Dictionary,no:int) -> Dictionary:
	if m.has("gait"):return m.gait
	var scale:=1.
	m.gait={"kind":KIND[no],"phase":0.,"speed":0.,"vy":0.,"vx":0.,"grounded":false,
		"floor":m.p.y+SOLE[no]*scale,"angle":0.,"lift":0.,"scale":scale,
		"action":"idle","progress":0.,"span":SPAN[no]*scale,"stride":STRIDE[no]*scale,
		"feet":[],"jump_wait":.12,"motion":{},"aim_x":m.p.x,"aim_y":m.p.y,
		"direction":1.,"wall":0,"wet":false,"ceiling":m.p.y-120.,"t":0.}
	return m.gait


# All measurements are in the same 20-pixel cells used by the expedition.
# Probe from the trunk rather than a fixed vault marker, including when
# material is mined during a cast or refills after a sluice breaks.
static func _bound(d,p:Vector2,up:bool) -> float:
	var cell:Vector2i=d.tile_at(p)
	var dir:=-1 if up else 1
	for j in range(1,14):
		var y:=cell.y+dir*j
		if d.cave.solid(cell.x,y):return 20.*(y+1 if up else y)
	return p.y+dir*280.


static func _surface(d,p:Vector2,bed:float) -> float:
	if not d.cave.has_method("fluid_level"):return bed
	var x:=floori(p.x/20.)
	for row in range(floori(p.y/20.)-3,mini(floori(p.y/20.)+9,roundi(bed/20.))):
		if d.cave.tile(x,row) in ["swamp","water","lava"]:
			var level:float=d.cave.fluid_level(x,row)
			if level>.08:return (row+1.-level)*20.
	return bed


static func _wall(d,p:Vector2,dir:int) -> float:
	var cell:Vector2i=d.tile_at(p)
	for i in range(1,8):
		if d.cave.solid(cell.x+dir*i,cell.y):
			return (cell.x+dir*i+(1 if dir<0 else 0))*20.
	return p.x+dir*160.


static func _floor(d,x:float,p:Vector2) -> float:
	var a:=Vector2(x,p.y)
	var cell:Vector2i=d.tile_at(a)
	if d.cave.solid(cell.x,cell.y):return INF
	return _bound(d,a,false)


static func _free(d,at:Vector2) -> bool:
	var a:Vector2i=d.tile_at(at-STEP+Vector2.ONE*.01)
	var b:Vector2i=d.tile_at(at+STEP-Vector2.ONE*.01)
	return not (d.cave.solid(a.x,a.y) or d.cave.solid(b.x,b.y) or
		d.cave.solid(a.x,b.y) or d.cave.solid(b.x,a.y))


static func _sweep(d,a:Vector2,end:Vector2) -> Vector2:
	if a.is_equal_approx(end):return a
	if _free(d,end) and d.rope.clear(a,end,STEP):return end
	var lo:=0.
	var hi:=1.
	for i in 6:
		var pos:=a.lerp(end,(lo+hi)*.5)
		if _free(d,pos) and d.rope.clear(a,pos,STEP):lo=(lo+hi)*.5
		else:hi=(lo+hi)*.5
	return a.lerp(end,lo)


# Maximum lateral reach of hard parts, in the same space as SOLE/HIGH.
# Wing tips, flowing tails and trailing veils don't cut a rectangular room.
const REACH := [0.,50.,68.,45.,62.,74.,66.,41.,60.,92.,55.,71.,48.,62.,19.,78.,38.]
const Fracture = preload("res://game/world/warden_fracture.gd")


# A rolling shell already has a physical impact point and a rebound.
static func break_wall(d,_m:Dictionary,hit_cell:Vector2i) -> bool:
	return Fracture.cut(d,hit_cell)


static func breach(d,m:Dictionary,n:int,dt:float) -> bool:
	if not d.cave.has_method("dig"):return false
	return Fracture.tick(d,m,n,dt,REACH[n],HIGH[n],SOLE[n],_bound(d,m.p,false))


static func _measure(d,m:Dictionary,g:Dictionary,no:int,dt:float) -> void:
	var p:Vector2=m.p
	var bed:=_bound(d,p,false)
	var roof:=_bound(d,p,true)
	var water:=_surface(d,p,bed) if no in AQUATIC else bed
	g.wet=water<bed-2.
	g.ceiling=roof
	g.hook_x=p.x
	if no in [5,16] and roof<p.y-140.:
		# A vertical bore can open directly to the sky. Grip a real
		# overhang to either side instead of climbing out of view.
		for i in [1,-1,2,-2,3,-3,4,-4]:
			var edge:=p+Vector2(i*20.,0.)
			var shelf:=_bound(d,edge,true)
			if shelf>p.y-140. and d.rope.clear(p,Vector2(edge.x,shelf+2.),Vector2(.5,.5)):
				g.hook_x=edge.x
				g.ceiling=shelf
				break
	var left:=_wall(d,p,-1)
	var right:=_wall(d,p,1)
	g.wall=0
	if no==5:
		g.wall=1 if right-p.x < p.x-left else -1
		g.grip=right if g.wall==1 else left
	g.scale=1.
	g.stride=STRIDE[no]
	g.span=SPAN[no]
	var soles:float=SOLE[no]*g.scale
	# Keep the exposed hull on the meniscus. A dry bed is a real landing.
	if g.wet:
		bed=minf(bed,water+soles*(.61 if no==9 else .19))
	var feet:=[]
	for i in range(-2,3):
		var y:=_floor(d,p.x+g.span*i*.5,p)
		feet.append(bed if g.wet or not is_finite(y) else y)
	g.feet=feet
	if not g.wet and g.wall==0:
		# A narrow hole under the belly is supported by the two flanks.
		if absf(feet[1]-feet[3])<12. and feet[1]>p.y+7.:bed=minf(bed,feet[1])
	g.floor=bed
	# Probe absolute columns for foot placement. Interpolating five
	# body-relative samples turns a tile edge into a moving ramp.
	if Footfalls.Stride.supports(no) and not g.wet:
		var first:=floori((p.x-g.span-38.)/20.)
		var last:=floori((p.x+g.span+38.)/20.)
		g.treads=[]
		g.edge_x=20.*first-p.x
		for cell in range(first,last+1):
			var surface:=_floor(d,cell*20.+10.,p)
			g.treads.append(surface if absf(surface-bed)<21. else bed)
	else:
		g.erase("treads")
	var angle:=0.
	if absf(feet[1]-feet[3])<=21. and not g.wet and (g.grounded or no==3):
		angle=clampf(atan2(feet[3]-feet[1],g.span),-.24,.24)
	g.angle=move_toward(g.angle,angle,dt*2.75)


# Idle and pursuit use the same integrator. No origin-radius clipping in
# the open world. Waypoints are provided by the route through mined tiles.
static func idle(b,d,m:Dictionary,dt:float,waypoint:Vector2) -> void:
	var n:int=b.no
	var g:=_state(m,n)
	var chase:bool=m.get("field_chasing",false)
	# A one-cell gallery is initially visible at foot height. Continue
	# along its floor while the shoulders open it, instead of steering
	# the root back down to the pathfinder's last corner on every tick.
	var low_gallery:=false
	if chase and n not in AIR and absf(g.floor-_bound(d,d.actor,false))<2. and g.floor-m.p.y<=SOLE[n]+10.:
		var toe:=Vector2(m.p.x,g.floor-10.)
		if _free(d,toe) and d.rope.clear(toe,d.actor,STEP):
			low_gallery=true
			waypoint=d.actor
	var side:=signf(m.p.x-waypoint.x)
	if side==0.:side=-b.face
	var aim:=waypoint
	if not chase:
		var flank:float=m.get("hunt_side",side)
		var field:=m.has("field_boss")
		var pace:=smoothstep(.02,1.,1.-m.cool/maxf(.1,m.get("track_span",1.32)))
		var cross:=n in [3,8,10,11,13] and int(m.round)%2==1
		if field:flank=side
		if cross:flank=-float(m.get("charge_side",side))
		var gap:float=GAP[n]*g.scale
		# A gunner who stands still can still be crowded or flanked.
		aim.x+=flank*gap*(1.32-.67*pace if n in [1,3,4,11,15] else .64+.68*pace)
		if n in [2,6,9,12,15] and not field:aim.x=lerpf(aim.x,b.origin.x+flank*109.,.38)
		match n:
			5:aim.y-=54.
			7:aim.y-=43.+23.*cos(g.t*1.94)
			10:aim.y-=63.+31.*cos(g.t*4.2)
			13:aim.y-=84.*(1.-pace)+24.
			16:aim.y-=60.
		if not field:aim.x=clampf(aim.x,b.origin.x-130.,b.origin.x+130.)
		else:
			# Do not back into a wall when the gunner is already close.
			var dir:=signf(aim.x-m.p.x)
			if dir!=0.:
				var edge:float=_wall(d,m.p,int(dir))-dir*(7.+g.span*.37)
				if (aim.x-edge)*dir>0.:aim.x=m.p.x+dir*maxf(0.,(edge-m.p.x)*dir)
	g.aim_x=aim.x
	g.aim_y=aim.y
	if absf(d.actor.x-m.p.x)>14.:
		b.face=signf(d.actor.x-m.p.x)
		if m.has("hunt_face"):m.hunt_face=b.face
	if dt<=0.:return
	var accel:=380. if n in [2,6,9,12,15] else 990.
	var top:float=SPEED[n]*(1.19 if m.hp*2<=m.total else 1.)
	if chase:top=maxf(top,139.)
	var desired:=clampf((aim.x-m.p.x)*5.,-top,top)
	if n==1 and not chase:
		if g.grounded and g.jump_wait>0.:desired=0.
		elif not g.grounded:desired=lerpf(desired,g.vx,.74)
	if n in [5,16] and m.counter>.17 and not chase:desired=clampf((d.actor.x-b.face*35.-m.p.x)*3.8,-top,top)
	if n==15 and not chase:desired*=.8+.31*absf(sin(g.phase))
	g.vx=move_toward(g.vx,desired,dt*accel)
	var p:Vector2=m.p
	if m.has("field_boss"):
		g.start_x=p.x
		g.start_y=p.y
	# In a visible long gallery, grounded bodies pursue under gravity.
	# Only the narrow corners in the planned path need a climbing grip.
	var portal:bool=chase and (not m.get("field_path",[]).is_empty() or n in AIR or absf(aim.y-p.y)>83.)
	if chase and not portal:
		# A direct ray through the bottom of a shaft can clear the core
		# a few frames before a standing pose fits the new corridor.
		var lead:=p+Vector2(signf(aim.x-p.x)*20.,0.)
		portal=not d.rope.clear(p,lead+Vector2.UP*maxf(12.,g.scale*SOLE[n]),STEP)
	if low_gallery:portal=false
	g.portal=portal
	if portal:
		# Follow each portal, even a vertical section of a one-cell tunnel.
		# A low ceiling changes to clamber instead of thrusting into a rock.
		var target:=p.move_toward(aim,top*dt)
		m.p=_sweep(d,p,target)
		if p.distance_to(m.p)<.08:
			m.p=_sweep(d,p,Vector2(p.x,target.y))
			m.p=_sweep(d,m.p,Vector2(target.x,m.p.y))
	else:
		m.p=_sweep(d,p,p+Vector2(g.vx*dt,0))
	if m.has("hunt_vx"):m.hunt_vx=g.vx

static func _drop(d,m:Dictionary,g:Dictionary,no:int,dt:float,locked:bool) -> void:
	var p:Vector2=m.p
	var height:float=SOLE[no]*g.scale
	var base:=maxf(g.ceiling+7.2,g.floor-height)
	if m.has("field_boss"):base=maxf(9.,base)
	if g.floor-g.ceiling<height+7.:base=clampf((g.floor+g.ceiling)*.5,g.ceiling+7.,g.floor-7.)
	var old:bool=g.grounded
	var under:=base-p.y
	var direction:=signf(g.aim_x-p.x)
	var approaching:=direction!=0. and absf(g.aim_x-p.x)>11.
	var can_jump:bool=old and not locked and g.jump_wait<=0. and not g.wet
	if old and under>1.8:g.grounded=false
	if can_jump and approaching:
		var ahead:=_floor(d,p.x+direction*maxf(18.,g.span*.63),p)
		var hurdle:bool=absf(ahead-g.floor)>14. or absf(g.vx)>28. and g.speed<2.
		var jump:bool=no==1 or (hurdle and no in [2,3,4,8,11,15])
		if no in [4,8,11] and absf(g.aim_x-p.x)>50. and (no==8 or int(m.round)%2==1):jump=true
		var room:float=p.y-g.ceiling-9.
		if m.has("field_boss"):room=minf(room,p.y-9.)
		if jump and room>9.:
			var apex:=minf(room,43. if no in [1,8] else 25.)
			g.vy=-sqrt(2.*G*apex)
			g.jump_wait=.84 if no in [1,8,11] else 1.2
			g.grounded=false
			g.vx=direction*minf(SPEED[no],maxf(62.,absf(g.aim_x-p.x)*1.52))
			if no==1:g.vx*=.89
			_dust(d,p,g,no,false)
	if not g.grounded:
		g.vy=minf(g.vy+dt*G,280.)
		var next:float=p.y+g.vy*dt
		if next>=base and g.vy>=0.:
			if g.vy>74.:
				g.lift=clampf(g.vy/226.,.32,1.)
				_dust(d,Vector2(p.x,base),g,no,true)
			g.grounded=true
			g.vy=0.
		else:
			m.p=_sweep(d,p,Vector2(p.x,next))
			if absf(m.p.y-next)>.12:g.vy=0.
	if g.grounded:
		g.vy=0.
		var y:=move_toward(p.y,base,dt*(315. if base<p.y else 217.))
		m.p=_sweep(d,p,Vector2(p.x,y))
		if absf(m.p.y-base)>1.:g.grounded=false
	if not g.grounded:g.action="leap" if g.vy<0. else "fall"
	elif g.lift>.28:g.action="land"
	elif g.wet:g.action="swim"
	elif no==3:g.action="dig"
	else:g.action="walk" if g.speed>1. else "idle"


static func _dust(d,p:Vector2,g:Dictionary,no:int,land:bool)->void:
	if not Game.settings.get("motion",true):return
	var contact:=Vector2(p.x,g.floor-1.)
	var tint:=Color("79f4eb") if g.wet else (Color("ffac54") if no==15 else Color("deb47e"))
	d.view.burst(contact,tint,9 if land else 4,41 if land else 25)
	if land and no in [2,4,15]:d.view.quake(.88)


static func _attached(d,m:Dictionary,g:Dictionary,n:int,dt:float,locked:bool) -> void:
	var p:Vector2=m.p
	var y:float=g.aim_y
	var x:=p.x
	var min_y:float=g.ceiling+maxf(8.,minf(HIGH[n]*g.scale,(g.floor-g.ceiling)*.49))
	if m.has("field_boss"):min_y=maxf(9.,min_y)
	var max_y:=maxf(min_y,g.floor-minf(SOLE[n]*g.scale,(g.floor-g.ceiling)*.49))
	match n:
		5:
			# The stone dragon catches a wall with its claws or traverses
			# the ceiling, rotating its entire spine as the grip changes.
			var reach:float=absf(g.grip-p.x)
			if reach<69.*g.scale:
				x=move_toward(p.x,g.grip-g.wall*32.*g.scale,dt*94.)
				y=lerpf(min_y,max_y,.52+.47*sin(g.t*2.6))
				g.angle=move_toward(g.angle,-float(g.wall)*1.06,dt*6.)
				g.action="climb"
			else:
				y=min_y
				g.action="perch"
		16:
			# The escapement follows a pendulum from an actual ceiling.
			y=min_y+12.+21.*cos(sin(g.t*2.)*1.1)
			g.angle=sin(g.t*2.)*.21
			g.action="perch"
		_:
			g.action="fly"
			if n==13 and m.counter>.24:
				y=max_y
				g.action="perch"
	if n in [5,16]:
		# Pay the suspension line out during the counter window. This
		# leaves a melee opening even when the ceiling is very high.
		min_y=maxf(min_y,d.actor.y-111.)
		max_y=maxf(max_y,min_y)
		if m.counter>.17:y=d.actor.y-29.
		if not m.has("field_boss"):
			min_y=maxf(min_y,d.center_of(d.cave.vault).y-112.)
			max_y=maxf(max_y,min_y)
	g.grounded=false
	if not locked:
		g.vy=move_toward(g.vy,clampf((clampf(y,min_y,max_y)-p.y)*6.,-160.,160.),dt*760.)
		m.p=_sweep(d,p,Vector2(x,p.y+g.vy*dt))
	else:g.vy=0.


static func pose(b,d,m:Dictionary,dt:float,prev:Vector2) -> void:
	var n:int=b.no
	var g:=_state(m,n)
	if dt<=0.:return
	if g.has("start_x"):
		prev=Vector2(g.start_x,g.start_y)
		g.erase("start_x")
		g.erase("start_y")
	var active:bool=m.state in ["charge","strike"]
	var chasing:bool=m.get("field_chasing",false)
	var airborne_cast:bool=m.state=="strike" and m.get("tactic_air",false)
	if active:
		# A locked attack cannot teleport the body back to its former
		# altitude when its rock support is removed during the wind-up.
		var request:Vector2=m.p
		if n not in AIR and not airborne_cast:request.y=prev.y
		m.p=_sweep(d,prev,request)
		g.vx=0.
	_measure(d,m,g,n,dt)
	g.lift=move_toward(g.lift,0.,dt*4.4)
	g.jump_wait=maxf(0.,g.jump_wait-dt)
	g.t+=dt
	if m.has("crush"):
		g.vx=0.
		g.speed=0.
		g.action="idle"
		g.progress=0.
		# Stop walking, not gravity. A support mined out under a striking
		# creature still drops it. A cramped root can stand once it clears.
		if n not in AIR and not g.get("portal",false):
			_drop(d,m,g,n,dt,true)
		if Footfalls.Stride.supports(n):Footfalls.advance(n,g,m.p.x-prev.x,b.face,dt,0.)
		g.motion=Motion.sample(n,g,d.elapsed)
		return
	if m.state=="rebound" or airborne_cast:
		g.grounded=false
		g.vy=(m.p.y-prev.y)/dt
		g.action="leap" if g.vy<0. else "fall"
	elif chasing and g.get("portal",false):
		g.vy=(m.p.y-prev.y)/dt
		g.grounded=absf(m.p.y+g.scale*SOLE[n]-g.floor)<2. and absf(g.vy)<10.
		g.action="walk" if g.grounded else ("fly" if n in [7,10,13] else "climb")
		if g.action=="climb":
			var left:=_wall(d,m.p,-1)
			var right:=_wall(d,m.p,1)
			g.wall=1 if right-m.p.x<m.p.x-left else -1
			g.grip=right if g.wall==1 else left
			g.angle=move_toward(g.angle,clampf(g.vy*.006*b.face,-.81,.81),dt*6.)
	elif n in AIR:
		_attached(d,m,g,n,dt,active or not m.wake)
	else:
		_drop(d,m,g,n,dt,active or not m.wake)
	if active:
		g.action="windup" if m.state=="charge" else "strike"
		g.progress=b.fraction if m.state=="charge" else clampf(1.-m.timer/maxf(.001,m.window),0.,1.)
	elif g.action=="land":g.progress=1.-g.lift
	else:g.progress=0.
	var travel:=absf(m.p.x-prev.x)
	if travel>.01:g.direction=signf((m.p.x-prev.x)*b.face)
	if g.action in ["fly","climb","perch","swim"]:travel=m.p.distance_to(prev)
	var old_speed:float=g.speed
	g.speed=move_toward(g.speed,minf(travel/dt,260.),dt*1140.)
	if Footfalls.Stride.supports(n) and g.action!="climb":
		Footfalls.advance(n,g,m.p.x-prev.x,b.face,dt,old_speed)
	else:
		if g.has("pins"):Footfalls._clear(g)
		g.phase=fposmod(g.phase+TAU*travel/g.stride,TAU)
	g.motion=Motion.sample(n,g,d.elapsed)


static func draw(b,c:CanvasItem,m:Dictionary,cam:Vector2,t:float) -> void:
	if not m.has("gait"):return
	var g:Dictionary=m.gait
	var p:Vector2=m.p-cam
	var foot:=Vector2(p.x,g.floor-cam.y-1.)
	if b.no==16 or (b.no==5 and g.action=="perch"):
		var anchor:=Vector2(g.get("hook_x",m.p.x)-cam.x,g.ceiling-cam.y)
		var neck:=p+Vector2(0,-26)*float(g.scale)
		var links:=maxi(2,ceili(anchor.distance_to(neck)/5.2))
		for i in links:
			var pin:=anchor.lerp(neck,i/float(links))
			var color:=Color("ffce63") if b.no==16 else Color("90e9ed")
			c.draw_line(pin,anchor.lerp(neck,(i+1.)/links),Color("201830"),3.)
			c.draw_circle(pin,1.55 if i%2==0 else .93,color)
	if g.wall!=0 and g.action=="climb":
		for i in [-1,1]:
			var palm:=Vector2(g.grip-cam.x,p.y+float(i)*11.+sin(g.phase+i*1.57)*6.)
			if absf(palm.x-p.x)>56.:continue
			c.draw_line(p.lerp(palm,.52),palm,Color("c5995e"),1.25)
			c.draw_circle(palm,1.8,Color("ffe0a2"))
	if not g.grounded:return
	var foam:bool=g.wet or b.no in [6,9,12]
	if foam or b.no==3 or g.lift>.03:
		var tint:=Color("5fe6f2") if foam else Color("ffbc68")
		var width:float=g.span*(.51+.51*g.lift)
		for side in [-1.,1.]:
			for i in 9:
				var u:=fposmod(i*.617+t*(1.33 if foam else 1.96),1.)
				var at:=foot+Vector2(side*width*(.35+.81*u),-sin(u*PI)*(1.+i%3)*(1.+g.lift))
				c.draw_line(at,at+Vector2(side*(1.+i%5),1.),Color(tint,(1.-u)*.87),1.36)
