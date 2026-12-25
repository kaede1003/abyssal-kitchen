extends RefCounted
## Once a gate has been opened, the worm breaks the mortar in its lateral
## doors and tunnels in the surrounding natural formation. The dash is
## committed before launch. Its hit, dust and warning use one curve.
const Fault=preload("res://game/world/bore_fault.gd")
const Voice=preload("res://game/world/warden_sound.gd")
const Cascade=preload("res://game/world/bore_cascade.gd")
const Counter=preload("res://game/world/gate_counter.gd")
const FIRE := Color("fe652b")
const CORE := Color("ffe9ab")
const ICE := Color("69fff7")
const SHALE := Color("986f66")
const PITCH := 4.0
const HISTORY := 240


static func awake(f) -> bool:
	var m:Dictionary = f.guardian
	if m.is_empty() or not m.get("roving",false):return false
	if m.p.distance_to(f.dive.actor) <= 420.0:
		return true
	var cell:Vector2i = f.dive.tile_at(f.dive.actor)
	var gate:Vector2i = f.dive.cave.gate
	var vault:Vector2i = f.dive.cave.vault
	return absi(cell.x - gate.x) <= 18 and cell.y >= gate.y - 6 and cell.y <= vault.y + 6


# A turn is a forward lead followed by a semicircle. Its centre, radius
# and signed heading survive saves. Only after the whole head has passed
# the tangent do we lock on for the next pass. The pilot can cross either
# door while turning without flipping the worm over its own trail.
const CUT := ["dense","rock","stone","sand","spire","icicle","obsidian","ore","crystal","cap","spice"]


static func _free(d,p:Vector2)->bool:
	var cell:Vector2i=d.tile_at(p)
	return not d.cave.solid(cell.x,cell.y) or (d.cave.tile(cell.x,cell.y) in CUT and d.cave.hardness(cell.x,cell.y)>=0.0)


static func _turn_point(m:Dictionary,u:float)->Vector2:
	var a:=Vector2(m.turn_x,m.turn_y)
	var lead:float=absf(m.bend_x-a.x)
	var radius:float=absf(m.bend_y)
	var distance:float=u*(lead+PI*radius)
	if distance<lead:return a+Vector2(m.heading*distance,0)
	var phi:=clampf((distance-lead)/radius,0,PI)
	return Vector2(m.bend_x+m.heading*radius*sin(phi),a.y+m.bend_y*(1.0-cos(phi)))


# As the chain shortens it no longer needs a full body's clearance.
# Keep an occasional wide excavation, then return inside pulse range.
# Recalculate only at the beginning of a move so a lost plate never
# changes a telegraphed path.
static func _reach(m:Dictionary)->float:
	if not m.has("gate_pool") or m.round%4==0:return 231.
	return 231.-minf(113.,float(m.plates.count(0))*22.)


static func _turn(f,m:Dictionary)->void:
	var d=f.dive
	var sign_x:int=m.heading
	var entry:Vector2=m.p
	var roof:float=(d.cave.gate.y+1)*d.TILE
	var floor_y:float=f.wyrm.floor_y(d)
	var low:=floor_y-14.0
	var high:=roof+14.0
	if entry.y<roof or entry.y>floor_y:
		low=minf(d.cave.depth*d.TILE-22,entry.y+192.0)
		high=maxf(28,entry.y-192.0)
	var offset:float=low-entry.y if entry.y<(low+high)*.5 else high-entry.y
	var radius:=clampf(absf(offset)*.5,30.0,96.0)
	m.pattern="bore"
	m.state="turn"
	m.loop_phase=0.0
	m.brace=false
	m.turn_x=entry.x
	m.turn_y=entry.y
	# Prefer sweeping majestic arcs like Terraria's worm bosses. Shorten the forward lead before
	# reaching permanent rock. The return trip is on the opposite bank.
	var lead:=clampf((d.actor.x-entry.x)*sign_x+_reach(m)+14.,10,420)
	var viable:=false
	var best_length:=-1.0
	var best_x:=entry.x
	var best_y:=signf(offset)*radius
	var radii:Array[float]=[]
	for cand in [radius,84.0,68.0,52.0,40.0,34.0,27.0]:
		var cr:=minf(cand,radius)
		if radii.is_empty() or absf(cr-radii[-1])>1.0:
			radii.append(cr)
	for r in radii:
		m.bend_y=signf(offset)*r
		var length:=lead
		while length>=0:
			m.bend_x=entry.x+sign_x*length
			var samples:=ceili((length+PI*r)/4.0)
			viable=true
			for n in range(1,samples+1):
				if not _free(d,_turn_point(m,float(n)/samples)):
					viable=false
					break
			if viable:
				var exit_point:=_turn_point(m,1.0)
				var run:=0.0
				while run<214 and _free(d,exit_point-Vector2(run*sign_x,0)):run+=5
				if run>best_length:
					best_x=m.bend_x
					best_y=m.bend_y
					best_length=run
				viable=run>=214
				if viable:break
			if length==0:break
			length=maxf(0,length-15)
		if viable:break
	m.bend_x=best_x
	m.bend_y=best_y
	m.target=_turn_point(m,1.0)
	m.anchor_x=m.bend_x
	m.anchor_y=m.target.y
	m.duration=clampf((absf(m.turn_x-m.bend_x)+PI*absf(m.bend_y))/286.0,.68,1.95)
	m.timer=m.duration


# A smooth S-curve meets both straight legs tangentially. The return lane
# keeps its height until enough body length has left the previous lane.
static func route(m:Dictionary,u:float)->Vector2:
	var a:=Vector2(m.anchor_x,m.anchor_y)
	var destination:Vector2=m.target
	var q:=a.lerp(destination,u)
	if m.has("blend_end"):
		q.y=lerpf(a.y,destination.y,smoothstep(0.0,m.blend_end,u))
	return q


static func _charge(f,m:Dictionary)->void:
	var d=f.dive
	var p:Vector2=d.actor
	var sign_x:int=m.heading
	var roof:float=(d.cave.gate.y+1)*d.TILE
	var floor_y:float=f.wyrm.floor_y(d)
	# The damaged head alternates a direct bite with a lead on the pilot's
	# ascent or descent. Reversing after the lock defeats the prediction.
	var lead:=0.
	if m.has("gate_pool") and m.hp*2<=m.total and m.round%2:
		lead=clampf(d.vel.y*.26,-33.,33.)
	var aim_y:=clampf(p.y+lead,30.0,d.cave.depth*20.0-38.0)
	if absi(d.tile_at(p).x-d.cave.gate.x)<19 and m.p.y>=roof and m.p.y<floor_y:
		aim_y=clampf(aim_y,roof+14.0,floor_y-14.0)
	var gap:float=(p.x-m.p.x)*sign_x
	var reach:=_reach(m)
	var range_x:=maxf(302.0,gap+reach)
	# When all plates are gone the remaining head can close the distance
	# during the warning. Both the last parry and a clean dodge are viable.
	var skull:bool=m.plates.count(0)==6
	var straight:=clampf(gap-59,0,230) if skull else clampf(gap-minf(157.,reach*.78),0,103)
	var x0:float=m.p.x+straight*sign_x
	var y0:float=move_toward(m.p.y,aim_y,.74*straight) if skull else m.p.y
	for j in range(1,ceili(straight/4.0)+1):
		var q:=minf(1.0,j*4.0/straight)
		var at:=Vector2(lerpf(m.p.x,x0,q),lerpf(m.p.y,y0,smoothstep(0,1,q)))
		if not _free(d,at):
			x0=m.p.x
			y0=m.p.y
			straight=0.0
			break
	m.round+=1
	m.pattern="bore"
	m.state="charge"
	m.brace=false
	m.bore_hit=false
	m.anchor_x=x0
	m.anchor_y=y0
	m.turn_x=m.p.x
	m.turn_y=m.p.y
	m.target=Vector2(m.p.x+sign_x*range_x,aim_y)
	m.blend_end=clampf(maxf(gap-straight,143.0)/(range_x-straight),.16,.84)
	# Reserve space to round the next corner. Never fold a clipped head
	# back along the last few points of its own neck.
	var length:=range_x-straight
	var samples:=ceili((length+58)/5)
	for j in range(1,samples+1):
		var u:float=j*5.0/length
		if not _free(d,route(m,u)):
			var shorter:=maxf(.01,u-58.0/length)
			if shorter*length<137:
				# Keep heading forward along the reserved bank rather
				# than attempting two adjacent hairpins at a ledge.
				var cruise:=0.0
				while cruise<length+58 and _free(d,Vector2(x0+sign_x*cruise,y0)):cruise+=4
				m.target=Vector2(x0+sign_x*maxf(1,cruise-58),y0)
			else:
				m.target=route(m,shorter)
				m.blend_end=minf(1.0,m.blend_end/shorter)
			break
	m.duration=clampf(1.24-0.054*m.plates.count(0),0.89,1.24)
	if absf(lead)>12.:m.duration=maxf(1.12,m.duration)
	m.timer=m.duration
	Counter.begin(m,14)
	Cascade.book(f,m)
	m.bore_impact=0.0
	m.bore_sparks=0.0
	Voice.play(14,"windup",m.p,d.actor,-2.)
	d.view.quake(1.6)


static func start(f,m:Dictionary)->void:
	var d=f.dive
	d.cave.fracture_doors()
	m.roving=true
	m.heading=1 if cos(m.tilt)>0 else -1
	m.roll_sign=m.heading
	m.bore_impact=0.0
	m.bore_sparks=0.0
	m.track=[]
	# Store only distance knots, not the sprite transforms. The first tail
	# follows its existing coil before unwinding into the newly drilled path.
	for i in range(f.wyrm.spine.size()-1,-1,-1):
		var q:Vector2=f.wyrm.spine[i].origin
		m.track.append([q.x,q.y])
	m.track.append([m.p.x,m.p.y])
	_turn(f,m)


static func _feed(m:Dictionary,q:Vector2)->void:
	if not m.has("track") or not (m.track is Array) or m.track.is_empty():
		m.track=[[q.x,q.y]]
		return
	var xy:Array=m.track.back()
	var p:=Vector2(xy[0],xy[1])
	if p.distance_squared_to(q)<PITCH*PITCH:return
	while p.distance_squared_to(q)>=PITCH*PITCH:
		p=p.move_toward(q,PITCH)
		m.track.append([p.x,p.y])
		if m.track.size()>HISTORY:m.track.pop_front()


# Away from the vault the drill can burrow cleanly through CUT terrain tiles
# during its committed bore pass while preserving protected structures.
static func field_lock(f,m:Dictionary)->void:
	var d=f.dive
	m.round+=1
	m.bore_hit=false
	m.pattern="laser" if m.round%2==0 else "bore"
	m.duration=1.12 if m.hp*2<=m.total else 1.42
	m.timer=m.duration
	var goal:Vector2=d.actor
	if m.hp*2<=m.total:goal+=d.vel.limit_length(118.)*.17
	var dir:Vector2=m.p.direction_to(goal)
	if dir.is_zero_approx():dir=Vector2(m.facing,0)
	m.tilt=dir.angle()
	m.roll_sign=1 if dir.x>=0 else -1
	m.target=f._trace(m.p,dir,181.)
	if m.pattern=="bore":
		m.target=m.p
		for i in range(3,176,3):
			var q:Vector2=m.p+dir*i
			if not _free(d,q):break
			m.target=q
			if i>=m.p.distance_to(goal)+52.:break
		Counter.begin(m,14)
		Cascade.book(f,m)
	Voice.play(14,"windup",m.p,d.actor,-2.)


static func field_step(f,m:Dictionary,dt:float)->void:
	var d=f.dive
	Cascade.update(f,m,dt)
	m.bore_impact=maxf(0.,float(m.get("bore_impact",0.))-dt)
	m.bore_sparks=maxf(0.,float(m.get("bore_sparks",0.))-dt)
	m.timer=maxf(0.,m.timer-dt)
	if m.state=="charge":
		if m.timer>0.:return
		m.state="strike"
		m.tell=""
		Voice.play(14,"attack" if m.pattern=="laser" else "dash",m.p,d.actor)
		if m.pattern=="laser":
			m.target=f.beam_end(m)
			m.timer=.3
			m.after=.3
			var near:=Geometry2D.get_closest_point_to_segment(d.actor,m.p,m.target)
			if not m.brace and d.actor.distance_to(near)<=11 and f._visible(near,d.actor):
				d.hurt(roundf(24*f._difficulty*m.damage_scale),m.p,"吞掘炽光")
		else:
			m.duration=maxf(.31,m.p.distance_to(m.target)/(297. if m.brace else 354.))
			m.timer=m.duration
		return
	if m.pattern=="bore":
		var before:Vector2=m.p
		var q:=route(m,1.-m.timer/m.duration)
		if not _quarry(f,m,q):
			m.timer=0.
		else:
			m.p=q
			_feed(m,q)
			var near:=before if q==before else Geometry2D.get_closest_point_to_segment(d.actor,before,q)
			if not m.brace and not m.bore_hit and d.actor.distance_to(near)<22 and f._visible(near,d.actor):
				m.bore_hit=true
				d.hurt(roundf(28*f._difficulty*m.damage_scale),q,"吞掘突袭")
	if m.timer<=0.:
		m.state="idle"
		m.cool=maxf(m.opening,1.13 if m.hp*2<=m.total else 1.53)


static func _quarry(f,m:Dictionary,position:Vector2)->bool:
	var d=f.dive
	var world=d.cave
	var cell:Vector2i=d.tile_at(position)
	# Keep the seal, permanent stone, protected pedestals, special sites, and treasure intact.
	# The cut goes through the exact same volume and support solver as a drill.
	for y in range(cell.y-2,cell.y+3):
		for x in range(cell.x-2,cell.x+3):
			var p:=Vector2(x*20+10,y*20+10)
			if p.distance_squared_to(position)>28.0*28.0:continue
			if x<=-world.half_width or x>=world.half_width or y<=1 or y>=world.depth:continue
			var kind:String=world.tile(x,y)
			if kind not in CUT or world.hardness(x,y)<0.0:continue
			world.dig(x,y)
			if absf(d.actor.x-p.x)<280 and absf(d.actor.y-p.y)<186:
				if d.view!=null and d.view.has_method("spawn_rock_debris"):
					d.view.spawn_rock_debris(p,kind,5)
				d.view.burst(p,SHALE,7,86.0)
				d.view.burst(p,CORE,3,66.0)
				if float(m.get("bore_sparks",0.0))<=0:
					m.bore_sparks=0.11
					Voice.rock(14,p,d.actor)
					d.view.quake(1.6)
					d.view.ring(p,FIRE,21,.18)
					m.bore_impact=.13
	return not world.solid(cell.x,cell.y)


static func _advance(f,m:Dictionary,q:Vector2,theta:float,dt:float)->void:
	var origin:Vector2=m.p
	var span:=(q-origin).limit_length(770*dt)
	var steps:=maxi(1,ceili(span.length()/7.0))
	for i in steps:
		var p:=origin+span*((i+1.0)/steps)
		if not _quarry(f,m,p):
			# An unbreakable relic, the roof, or bedrock stops this pass.
			if m.state=="strike":
				m.timer=0.0
				f.dive.view.burst(p,FIRE,19,92)
				f.dive.view.quake(3.0)
			break
		_feed(m,p)
		m.p=p
	if span.length_squared()>0.01:
		m.tilt=rotate_toward(m.tilt,theta,dt*11.5)


static func _attack(f,m:Dictionary,dt:float)->void:
	var d=f.dive
	var u:=clampf(1.0-float(m.timer)/m.duration,0.0,1.0)
	var before:Vector2=m.p
	var q:=route(m,u)
	var dir:=route(m,u-.004).direction_to(q)
	_advance(f,m,q,dir.angle(),dt)
	var end:Vector2=m.p
	var tip:=end+dir*57
	if not f._visible(end,tip):
		tip=f._trace(end,dir,57)
	var near:=Geometry2D.get_closest_point_to_segment(d.actor,before,tip)
	var r:=20.0 if near.distance_to(end)<24 else 12.0
	if not m.bore_hit and d.actor.distance_squared_to(near)<r*r and f._visible(end,d.actor):
		m.bore_hit=true
		if not m.brace:
			d.hurt(roundf(28*f._difficulty*m.damage_scale),end,"吞掘突袭")
			d.view.quake(5.7)
			d.view.burst(d.actor,CORE,23,123)
		else:
			d.view.ring(d.actor,ICE,36,.32)
	if m.timer<=0:
		_turn(f,m)
		m.after=.19
		d.view.quake(2.8)
		d.view.ring(end,FIRE,43,.29)
		Voice.play(14,"impact",end,d.actor,-1.)


static func tick(f,m:Dictionary,dt:float)->void:
	var d=f.dive
	Cascade.update(f,m,dt)
	if not m.has("heading"):
		# Upgrade an active pre-orbit save at the current head, preserving
		# an in-flight strike and the original armour and trail.
		m.heading=1 if cos(m.tilt)>=0 else -1
		m.roll_sign=m.heading
		if m.state=="turn" or (m.pattern=="bore" and m.state=="charge"):_turn(f,m)
	m.bore_impact=maxf(0,m.bore_impact-dt)
	m.bore_sparks=maxf(0,m.bore_sparks-dt)
	m.timer=maxf(0.0,m.timer-dt)
	var start:=Vector2(m.anchor_x,m.anchor_y)
	var u:=clampf(1.0-float(m.timer)/m.duration,0.0,1.0)
	if m.pattern=="fault" and m.state in ["charge","strike"]:
		if m.timer<=0.:
			if m.state=="charge":Fault.fire(f,m)
			else:_charge(f,m)
	elif m.pattern=="laser" and m.state in ["charge","strike"]:
		m.tilt=rotate_toward(m.tilt,m.p.direction_to(m.target).angle(),dt*3.3)
		if m.timer<=0:
			if m.state=="charge":f._strike(m)
			else:_charge(f,m)
	elif m.state=="charge":
		var origin:=Vector2(m.turn_x,m.turn_y)
		var slide:=smoothstep(0,.68,u)
		var p:=Vector2(lerpf(origin.x,start.x,slide),lerpf(origin.y,start.y,smoothstep(0,1,slide)))
		var theta:=0.0 if m.heading>0 else PI
		if p.distance_squared_to(m.p)>.01:theta=m.p.direction_to(p).angle()
		_advance(f,m,p,theta,dt)
		m.tilt=rotate_toward(m.tilt,theta,dt*2.5)
		if m.timer<=0:
			m.anchor_x=m.p.x
			m.anchor_y=m.p.y
			m.state="strike"
			m.duration=maxf(.26,m.p.distance_to(m.target)/(413+17*m.plates.count(0)))
			if m.has("gate_pool"):
				m.tell=""
				if m.get("opening",0.)>0. and m.brace:m.duration*=1.48
			m.timer=m.duration
			d.view.quake(4.4)
			d.view.ring(m.p,FIRE,59,.28)
			d.view.burst(m.p,CORE,24,117)
			Voice.play(14,"dash",m.p,d.actor)
	elif m.state=="strike":
		_attack(f,m,dt)
	elif m.state=="turn":
		m.loop_phase=u
		var pos:=_turn_point(m,u)
		var tangent:=_turn_point(m,u-.001).direction_to(pos)
		_advance(f,m,pos,tangent.angle(),dt)
		if m.timer<=0:
			m.heading=-m.heading
			m.erase("opening")
			var aim:Vector2=m.p.direction_to(d.actor)
			if m.round>0 and m.round%2==0 and aim.x*m.heading>.64 and m.p.distance_to(d.actor)<315 and f._visible(m.p,d.actor):
				m.state="charge"
				m.brace=false
				m.pattern="laser"
				m.duration=1.05
				m.timer=m.duration
				m.anchor_x=m.p.x
				m.anchor_y=m.p.y
				m.target=f._trace(m.p,d.actor-m.p,316)
				Voice.play(14,"windup",m.p,d.actor,-2.)
			elif not Fault.prepare(f,m):_charge(f,m)
	elif m.get("loop_phase",1.0)<1.0:
		# The shield interrupts a turn. Finish that same bend on rebound.
		m.state="turn"
		m.duration=clampf((absf(m.turn_x-m.bend_x)+PI*absf(m.bend_y))/286.0,.55,1.72)
		m.timer=m.duration*(1.0-m.loop_phase)
	else:_charge(f,m)
	f.wyrm.pose(d,m,dt)


static func draw(c:CanvasItem,w,m:Dictionary,cam:Vector2,t:float)->void:
	if m.pattern!="bore":return
	const Stage=preload("res://game/world/warden_stage.gd")
	Cascade.paint(c,m,cam,t)
	var head:Vector2=m.p-cam
	var axis:=Vector2.from_angle(m.tilt)
	var tip:Vector2=w.tip-cam
	var normal:=axis.orthogonal()
	if m.state=="strike":
		var impact:=clampf(float(m.get("bore_impact",0.0))/.13,0.0,1.0)
		var pulse:=0.92+0.12*sin(t*28.0)
		# Rotating/pulsing formal shockcone aligned along drill tip axis (+X).
		var cone_sz:=Vector2(86.0+impact*22.0,68.0+impact*16.0)*pulse
		Stage.draw_sprite(c,Stage.VFX_DIR+"boss_drill_shockcone.png",tip-axis*28.0,cone_sz,axis.angle(),Color(1.0,0.92,0.82,0.88))
		# Expanding shockwave rings drifting behind the drill head.
		for k in 3:
			var u:=fposmod(t*2.6+float(k)*0.33,1.0)
			var rp:=head-axis*(u*44.0-12.0)
			var rs:=26.0+u*56.0
			Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_shockwave_ring.png",rp,Vector2(rs*0.58,rs),axis.angle(),Color(FIRE.lerp(CORE,1.0-u),0.72*(1.0-u)))
		# Billowing smoke clouds & flying rock shard sparks along slipstream.
		for j in 6:
			var u:=fposmod(t*3.1+float(j)*0.17,1.0)
			var side:float=1.0 if j%2==0 else -1.0
			var sp:=tip-axis*(18.0+u*82.0)+normal*side*(10.0+u*(12.0+float(j)*2.2))
			var s_sz:=Vector2.ONE*(18.0+u*26.0)
			Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_smoke_cloud_%d.png"%(j%3),sp,s_sz,t*2.0+j,Color(SHALE.lerp(FIRE,0.35*(1.0-u)),0.52*(1.0-u)))
			if j%2==0:
				Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_rock_shard_%d.png"%(j%3),sp,Vector2.ONE*(11.0-u*4.0),t*11.0+j,Color(CORE.lerp(SHALE,u),0.9*(1.0-u)))
		Stage.halo(c,tip,22.0+impact*14.0,FIRE,0.48+impact*0.24)
		Stage.draw_sprite(c,Stage.VFX_DIR+"vfx_impact_starburst.png",tip,Vector2.ONE*(28.0+impact*20.0),t*9.0,Color(CORE,0.92))
