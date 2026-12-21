extends RefCounted
## Alternative emitters on three existing weapons. This object only knows
## about the current dive. Distance, collision and damage advance in fixed
## simulation steps. The renderer consumes the same points used for contact.
const Fire = preload("res://game/world/weapon_fire.gd")
const Arsenal = preload("res://game/world/arsenal.gd")
const Paint = preload("res://game/art/flight_fx.gd")
const LABEL := Arsenal.MODES
const SPEED := 228.0
const GRAVITY := 368.0
const SEGMENTS := 20
const SPHERE := 3.0
const BLAST_RADIUS := 36.0
const LASER_REACH := 54.0
const WHIP_TARGETS := 3
var modes:Dictionary = {}
var flights:Array[Dictionary] = []
var cord:Dictionary = {}
var bursts:Array[Dictionary] = []


func tip(id:String)->String:
	if not LABEL.has(id):return ""
	return "V  切回"+Arsenal.LABELS[id]+"  ·  "+LABEL[id] if modes.has(id) else "V  切换至"+LABEL[id]


func toggle(d)->void:
	var id:String=Game.s.weapon
	if not LABEL.has(id):
		d.hint("仅脉冲枪、霰星铳和引雷器支持切换",1.4)
		return
	cord.clear()
	if modes.has(id):
		modes.erase(id)
		d.hint(Arsenal.LABELS[id],1.0)
	else:
		modes[id]=true
		d.hint(LABEL[id],1.0)
	Sound.fx("select")


func packed()->Dictionary:
	# Never save live target references or an active trigger. Remaining
	# airborne charges retain their paid ammo and trajectory across a save.
	var flying:=[]
	for ball in flights:
		flying.append([ball.gun.id,ball.p.x,ball.p.y,ball.v.x,ball.v.y,ball.left,ball.auto])
	return {"modes":modes.keys(),"flying":flying}


func restore(data:Dictionary)->void:
	for id in data.get("modes",[]):
		if LABEL.has(id) and Arsenal.level(Game.s,id)>0:modes[id]=true
	for row in data.get("flying",[]):
		if not row is Array or row.size()!=7 or row[0] not in ["scatter","pulse"]:continue
		if Arsenal.level(Game.s,row[0])<1 or flights.size()>=8:continue
		var gun:=Arsenal.profile(Game.s,row[0],{},true)
		var p:=Vector2(row[1],row[2])
		var v:=Vector2(row[3],row[4])
		if not p.is_finite() or not v.is_finite() or v.length()<1.0:continue
		flights.append(_ball(gun,p,v,clampf(row[5],0,gun.reach),row[6]))


static func _ball(gun:Dictionary,p:Vector2,v:Vector2,left:float,auto:bool)->Dictionary:
	return {"gun":gun,"p":p,"v":v,"left":left,"auto":auto,"trail":PackedVector2Array([p])}


func launch(d,gun:Dictionary,axis:Vector2,assisted:bool)->void:
	if gun.id=="arc":
		var angles:PackedFloat32Array=cord.get("angles",PackedFloat32Array())
		if angles.is_empty():
			angles.resize(SEGMENTS)
			angles.fill(axis.angle())
		cord={"gun":gun,"angles":angles,"path":PackedVector2Array(),"hit":[],
			"auto":assisted,"spent":false,"left":gun.cooldown}
		Sound.fx("swing")
		return
	var v:=axis*260.0
	if gun.id=="scatter":
		# A horizontal throw lands close to its nominal range. Scale
		# speed and launch impulse together for a longer focusing lens.
		var scale:=sqrt(float(gun.reach)/127.0)
		v=(axis*SPEED+Vector2.UP*94.0*absf(axis.x))*scale
	flights.append(_ball(gun,d.actor,v,gun.reach,assisted))
	Sound.fx("blast" if gun.id=="scatter" else "charge")


static func _targets(d,p:Vector2,reach:float)->Array:
	var targets:=[]
	var f=d.fauna
	for m in f.mobs:
		if m.hp<=0 or (f.boss_active and m.kind!="boss" and not m.has("familiar")):continue
		# Wing crystals may be further than the ordinary body radius.
		if m.kind!="boss" and not m.has("hunt"):
			if p.distance_squared_to(m.p)>pow(reach+18,2):continue
		# The pilot can see over a low sill without having a straight
		# firing lane. Sweep to contact first, then trace from that contact.
		for part in f._targets(m,true,false):
			var at:=Vector2(part.x,part.y)
			if part.z>0 and at.distance_to(p)<=reach+part.z and (m.kind=="boss" or f._target_exposed(m,at)):
				targets.append({"m":m,"p":at,"r":part.z})
	return targets


static func _blocked(d,p:Vector2,r:float)->bool:
	for x in [-r,r]:
		for y in [-r,r]:
			var cell:Vector2i=d.tile_at(p+Vector2(x,y))
			if d.cave.solid(cell.x,cell.y):return true
	return false


static func _clip(d,a:Vector2,b:Vector2,r:float)->Vector2:
	if not _blocked(d,b,r) and d.rope.clear(a,b,Vector2.ONE*r):return b
	var last:=a
	for i in 7:
		var middle:=last.lerp(b,.5)
		if _blocked(d,middle,r) or not d.rope.clear(last,middle,Vector2.ONE*r):b=middle
		else:last=middle
	return last


func _fly(d,ball:Dictionary,dt:float)->bool:
	var lob:bool=ball.gun.id=="scatter"
	var p:Vector2=ball.p
	if _blocked(d,p,SPHERE):return true
	if lob:ball.v.y+=GRAVITY*dt
	var direction:Vector2=ball.v.normalized()
	var step:=minf(ball.v.length()*dt,ball.left)
	var wanted:=p+direction*step
	var end:=_clip(d,p,wanted,SPHERE)
	var blocked:=not end.is_equal_approx(wanted)
	var gap:=p.distance_to(end)
	var victim:={}
	for target in _targets(d,p,gap+SPHERE):
		var distance:=Fire.intersection(p,direction,gap,target.p,target.r+SPHERE)
		if distance<0 or not d.fauna._visible(p+direction*distance,target.p):continue
		victim=target
		gap=distance
	if not victim.is_empty():end=p+direction*gap
	if d.flora:d.flora.strike(d,p,end,true,ball.auto)
	ball.p=end
	ball.left-=step
	ball.trail.append(end)
	if ball.trail.size()>13:ball.trail.remove_at(0)
	if blocked or not victim.is_empty() or ball.left<=.0001:
		_detonate(d,ball,victim,lob)
		if blocked and victim.is_empty() and "fracture" in d:
			var wall:={}
			d.fracture.contact(d,ball.gun,p,wanted,SPHERE,wall)
			d.fracture.apply(d,ball.gun,wall)
		return true
	return false


func _detonate(d,ball:Dictionary,victim:Dictionary,lob:bool)->void:
	var p:Vector2=ball.p
	var radius:=BLAST_RADIUS if lob else LASER_REACH
	var gun:Dictionary=ball.gun
	var hits:=[]
	var ends:=PackedVector2Array()
	# A direct strike takes precedence over a nearby splash candidate,
	# including when two overlapping circles belong to a single boss.
	if not victim.is_empty():Fire._record(hits,victim,gun.power,p,ball.v.normalized())
	var targets:=_targets(d,p,radius)
	targets.sort_custom(func(a,b):return p.distance_squared_to(a.p)<p.distance_squared_to(b.p))
	for target in targets:
		if hits.size()>=4 or (not lob and ends.size()>=2):break
		if not Fire._entry(hits,target.m).is_empty() or not d.fauna._visible(p,target.p):continue
		var gap:=maxf(0,p.distance_to(target.p)-target.r)
		var power:=roundi(float(gun.power)*(lerpf(1.0,.40,gap/radius) if lob else .45))
		Fire._record(hits,target,maxi(1,power),target.p,p.direction_to(target.p))
		ends.append(target.p)
	if lob:
		if d.flora and not ball.auto:d.flora.blast(d,p,BLAST_RADIUS)
		d.view.quake(1.25)
	var pan:=clampf((p.x-d.actor.x)/180,-1,1)
	Sound.fx("fuse_pop" if lob else "ion_snap",pan)
	# A concave blast rim stops at the same solid cover as the explosion.
	# Quiet mode needs the same geometry to show a still impact outline.
	var rim:=PackedVector2Array()
	if lob:
		for i in 24:rim.append(d.fauna._trace(p,Vector2.from_angle(i*TAU/24),radius)-p)
	bursts.append({"p":p,"lob":lob,"ends":ends,"rim":rim,"age":0.0,"ttl":.33 if lob else .26})
	_resolve(d,gun,hits,p,false)


func _resolve(d,gun:Dictionary,hits:Array,p:Vector2,spent:bool)->bool:
	if hits.is_empty():return false
	var f=d.fauna
	if f.has_method("flight_start"):f.flight_start()
	var success:=Fire.resolve(f,gun,hits,p,spent)
	if f.has_method("flight_end"):f.flight_end(success and not spent)
	return success


func _whip(d,axis:Vector2,dt:float)->void:
	var gun:Dictionary=cord.gun
	var angles:PackedFloat32Array=cord.angles
	var path:=PackedVector2Array([d.actor])
	var wall:={}
	var targets:=_targets(d,d.actor,gun.reach+2)
	var hits:=[]
	var length:float=gun.reach/SEGMENTS
	var input:=axis.angle()
	for i in SEGMENTS:
		# Propagate the wrist turn down a fixed-length chain with angular
		# inertia. A late tail still cuts only along the displayed curve.
		var angle:=rotate_toward(angles[i],input,dt*(23.0-i*.48))
		input=angles[i]
		angles[i]=angle
		var q:=float(i)/SEGMENTS
		var wave:=sin(d.elapsed*13.0-q*TAU)*.16
		var a:=path[-1]
		var b:=a+Vector2.from_angle(angle+wave)*length
		var edge:=_clip(d,a,b,1.45)
		path.append(edge)
		if d.flora:d.flora.strike(d,a,edge,true,cord.auto)
		for target in targets:
			if cord.hit.size()>=WHIP_TARGETS:break
			if cord.hit.any(func(m):return is_same(m,target.m)):continue
			var at:=Geometry2D.get_closest_point_to_segment(target.p,a,edge)
			if at.distance_to(target.p)>target.r+1.45 or not d.fauna._visible(at,target.p):continue
			Fire._record(hits,target,gun.power,at,a.direction_to(edge))
			cord.hit.append(target.m)
		if not edge.is_equal_approx(b):
			if not cord.get("cut",false) and "fracture" in d:
				d.fracture.contact(d,gun,a,b,1.45,wall)
			break
	cord.path=path
	if _resolve(d,gun,hits,d.actor,cord.spent):cord.spent=true
	if not wall.is_empty():
		cord.cut=true
		d.fracture.apply(d,gun,wall)
	d.firing_side=d.facing
	d.firing_pitch=atan2(axis.y,absf(axis.x))
	d.firing=maxf(d.firing,.11)


func tick(d,dt:float,shot:Vector2)->void:
	for i in range(bursts.size()-1,-1,-1):
		var e:=bursts[i]
		e.age+=dt
		if e.age>=e.ttl:bursts.remove_at(i)
	for i in range(flights.size()-1,-1,-1):
		if _fly(d,flights[i],dt):flights.remove_at(i)
	if cord.is_empty():return
	if shot.is_zero_approx() or Game.s.weapon!="arc" or cord.left<=.00001:
		cord.clear()
		return
	_whip(d,shot,dt)
	cord.left-=dt


func paint(c:CanvasItem,cam:Vector2,t:float)->void:
	for ball in flights:Paint.ball(c,ball,cam,t)
	if not cord.is_empty():
		Paint.whip(c,cord.path,cam,t,WHIP_TARGETS-cord.hit.size(),clampf(cord.left/cord.gun.cooldown,0,1))
	for e in bursts:Paint.burst(c,e,cam)
