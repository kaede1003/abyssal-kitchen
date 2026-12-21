extends RefCounted
## A travelling encounter owns its own rig, health and position. Only the
## dormant gatekeeper can advance the gate, key item and planetary ledger.
const Wardens = preload("res://game/world/dive_wardens.gd")
const Wyrm = preload("res://game/art/wyrm.gd")
const Borer = preload("res://game/world/dive_borer.gd")
const Shell = preload("res://game/world/dive_resonance.gd")
const Route = preload("res://game/world/warden_route.gd")
const Traversal = preload("res://game/world/warden_traversal.gd")
const LIMIT := 3
const FIRST := 12
const SHRINE_DEPTH:=80
const RETREAT_DEPTH:=60
const SHRINE_HINT:="在地下 80 米以深的大型遗迹吹响唤潮螺"
const TIDE := Color("84f6e7")
const BREAK_AWAY := 4.5
const ESCAPE_TIP := "守卫正在追击，连按两次 4 可脱战"
const ESCAPE_CONFIRM := "再按 4 脱战，不消耗唤潮螺"
var active: Dictionary = {}
var body
var enabled := false
var trail: Dictionary = {}


func setup(f) -> void:
	var d = f.dive
	enabled = d.cave.continental and Game.s.world.get("journey",false) and d.combat_tuning.is_empty()
	if not enabled:return
	trail.clear()


func unlocked() -> bool:
	return enabled and Game.s.has("tide_shell")


func count() -> int:
	return clampi(int(Game.s.get("tide_shell",0)),0,LIMIT) if unlocked() else 0


func _key() -> String:
	return "B%03d" % clampi(int(Game.s.get("tide_target",1)),1,16)


func selection() -> String:
	return Wardens.Records.row(_key()).name


func hint() -> String:
	if active.is_empty():return ""
	if active.get("field_chasing",false):return ESCAPE_CONFIRM if active.get("field_escape",0.)>0. else ESCAPE_TIP
	if body is Wardens:return Wardens.ADVICE[body.no]
	return "打断发光节甲后击头。横冲前上喷或收绳。"


func grant(_d) -> void:
	if not enabled or count()>=LIMIT:return
	Game.s.tide_shell=count()+1
	Sound.fx("pickup")


func cycle(d) -> void:
	if not enabled or d.finished or d.recovering or d.hp<=0 or not d.card.is_empty():return
	if not unlocked():
		d.hint("下潜至 12 米可获得唤潮螺")
		return
	Game.s.tide_target=int(_key().substr(1))%16+1
	d.hud.reveal_guard()


func _reserved(f) -> bool:
	var d = f.dive
	for group in [d.saga,d.wilds,d.reef]:
		for part in group.parts.values():
			if not part.task.is_empty() and not part.task.get("returning",false):return true
	return f.hunting() or (not f.guardian.is_empty() and f._inside()) or not d.hearth.task.is_empty() or not d.trials.task.is_empty() \
		or not d.trek.task.is_empty() or not d.depth_events.task.is_empty() or d.lifeboat.phase!=0 \
		or not d.reef.meter().is_empty() or d.reef.performance()!=null or not d.convoy.meter().is_empty()


# Large, established ruins provide resonance. Keep using the same room
# after looting it so a failed attempt cannot exhaust the planet's sites.
func shrine(d)->Vector2:
	if d.actor.y<SHRINE_DEPTH*d.TILE or not d.cave.sites:return Vector2.INF
	var best:=Vector2.INF
	var gap:float=9.*d.TILE
	for room in d.cave.sites.rooms:
		if room.micro or room.origin.y+6<SHRINE_DEPTH:continue
		var at:Vector2=d.center_of(room.origin+Vector2i(6*room.dir,4))
		var distance:float=at.distance_to(d.actor)
		if distance<=gap:
			best=at
			gap=distance
	return best


func summon(f) -> bool:
	var d = f.dive
	if not enabled or d.finished or d.recovering or d.hp<=0 or not d.card.is_empty():return false
	# Once the pilot has broken contact, a deliberate second press ends
	# pursuit. The escape works even with an empty or still-locked slot.
	if active.get("field_chasing",false):
		if active.get("field_escape",0.)>0.:
			_leave(f)
			d.hint("已甩开守卫")
		else:
			active.field_escape=2.5
			d.hint(ESCAPE_CONFIRM,2.5)
		return false
	if not unlocked():
		d.hint("下潜至 12 米可获得唤潮螺")
		return false
	if not shrine(d).is_finite():
		d.hint(SHRINE_HINT)
		return false
	if count()==0:
		d.hint("手采晶矿或击败精英可补充唤潮螺")
		return false
	if not active.is_empty() or _reserved(f):
		d.hint("先完成当前遭遇，再吹响唤潮螺")
		return false
	if not _start(f,_key()):
		d.hint("附近没有空地，去开阔处吹螺")
		return false
	Game.s.tide_shell=count()-1
	return true


func restore(f,m:Dictionary) -> bool:
	if not enabled or not active.is_empty() or m.kind!="boss" or m.hp<=0:return false
	# A pre-M18 save may contain a surprise encounter, even at the surface.
	if not m.get("called",false) or minf(f.dive.actor.y,m.p.y)<RETREAT_DEPTH*f.dive.TILE:return false
	if m.get("warden","")!="B014" and not Wardens.supported(m.get("warden","")):return false
	active=m
	m.merge({"brace_x":f.dive.actor.x,"brace_y":f.dive.actor.y,"brace_time":0.})
	# Old clips may have been saved while a blink was pending. Re-enter
	# at the saved position and continue walking from there.
	m.field_lost=0.
	m.merge({"field_chasing":false,"field_blocked":0.,"field_path":[],
		"field_escape":0.,"field_pursuit":0.,"field_surface":0.})
	Wyrm.initialize(m)
	Shell.initialize(m)
	m.ward=2
	if m.warden=="B014":
		body=Wyrm.new()
		Wyrm.Chain.setup(m)
	else:
		body=Wardens.new(m.warden)
		body.configure(m)
	if m.has("gait"):
		m.gait.scale=1.
		m.gait.span=Traversal.SPAN[body.no]
		m.gait.stride=Traversal.STRIDE[body.no]
	body.pose(f.dive,m,0.)
	return true


func _spot(f) -> Vector2:
	var d = f.dive
	var altar:=shrine(d)
	if not altar.is_finite():return Vector2.INF
	var cell: Vector2i = d.tile_at(d.actor)
	var best := -INF
	var point := Vector2.INF
	# Prefer a clear 3x3 opening. A mined shaft still works if the visible
	# central hitbox fits, with no spawn inside rock or under the pilot.
	for dx in range(-7,8):
		for dy in range(-5,6):
			var tile := cell+Vector2i(dx,dy)
			if tile.y<SHRINE_DEPTH or not d.surveyed(tile) or d.cave.solid(tile.x,tile.y):continue
			var p: Vector2 = d.center_of(tile)
			if p.distance_to(altar)>12.*d.TILE:continue
			var delta: Vector2 = p-d.actor
			if delta.length()<80 or delta.length()>153 or absf(delta.y)>107:continue
			if not f._visible(p,d.actor) or d.cave.fluid_at(p)=="lava":continue
			var grade := 30.-absf(delta.length()-119.)-absf(delta.y)*.14
			if signf(delta.x)==d.facing:grade+=10.
			for i in range(-1,2):
				for j in range(-1,2):
					if not d.cave.solid(tile.x+i,tile.y+j):grade+=11.
			if grade>best:
				point=p
				best=grade
	return point


func _start(f,key:String) -> bool:
	var point := _spot(f)
	if not point.is_finite():return false
	var d = f.dive
	var m: Dictionary = f.add("hunt",d.tile_at(point))
	var row: Dictionary = Wardens.Records.row(key)
	m.kind="boss"
	m.warden=key
	m.field_boss=true
	m.field_title=row.name
	m.called=true
	m.home=point
	m.p=point
	m.total=roundi((1880.+float(row.tier)*125.+minf(980.,d.depth*5.5))*f._difficulty)
	m.hp=m.total
	m.damage_scale=.92+minf(.34,d.depth*.002)
	m.attack_speed=1.
	_arrive(f,m,point)
	restore(f,m)
	d.hint("唤潮螺  ·  "+m.field_title,2.8)
	return true


func _arrive(f,m:Dictionary,p:Vector2) -> void:
	var d = f.dive
	m.p=p
	m.facing=-1 if p.x>d.actor.x else 1
	m.field_x=d.actor.x
	m.field_y=Route.floor_at(d,d.actor)
	m.field_floor=Route.floor_at(d,p)
	m.field_delay=1.25
	m.field_lost=0.
	m.cool=.85
	m.state="idle"
	m.wake=false
	m.target=d.actor
	if m.warden=="B014":
		m.roving=true
		m.tilt=p.direction_to(d.actor).angle()
		m.roll_sign=m.facing
		m.bore_impact=0.
		m.track=[]
		for j in range(76,-1,-1):
			var at := p-Vector2.from_angle(m.tilt)*Borer.PITCH*j
			m.track.append([at.x,at.y])
	d.view.ring(p,TIDE,48,.74)
	d.view.burst(p,TIDE,15,46)
	Sound.fx("roar")


func defeat(f,m:Dictionary) -> void:
	if not is_same(m,active):return
	# Capture the roaming pose before releasing its independent body.
	f.aftermath.begin(f,m)
	active={}
	body=null
	var d = f.dive
	Game.inc("kills")
	preload("res://game/world/warden_sound.gd").play(int(m.warden.substr(1)),"death",m.p,d.actor)
	d.hint("击退守卫  ·  "+m.field_title)
	# Use normal pack capacity and leave overflow where the pilot can
	# collect it. No key, mission receipt or free replacement conch.
	d.issue_ammo("elite",d.actor)
	var drop:Dictionary=Game.Commissions.field_drop(Game.s,m.warden)
	for id in drop:d.award(id,drop[id],d.actor)


func _leave(f) -> void:
	if f.dive.hint_text in [ESCAPE_TIP,ESCAPE_CONFIRM]:f.dive.hint("",0.)
	f.Skills.retire(f,active)
	f.mobs.erase(active)
	active={}
	body=null


func _interrupt(m:Dictionary) -> void:
	m.state="idle"
	m.after=0.
	m.timer=0.
	m.tell=""
	for cast in ["storm","combo","carapace","tactic","tactic_air"]:m.erase(cast)
	m.brace=false
	m.cool=maxf(m.cool,.76)
	if body is Wardens:
		m.lanes=[]
		m.echoes=[]
		m.fired=0
		m.counter=0.


func _chasing(f,m:Dictionary,dt:float) -> bool:
	var d=f.dive
	var delta:Vector2=d.actor-m.p
	# These are cast ranges only. The same world actor remains alive and
	# moving outside them, even after the entire encounter leaves camera.
	var in_range:=absf(delta.x)<(165. if m.field_chasing else 193.) and absf(delta.y)<(105. if m.field_chasing else 124.)
	var pursuit:bool=not in_range or not Route.fits(d,m.p) or not f._visible(m.p,d.actor)
	if pursuit:
		if not m.field_chasing:_interrupt(m)
		m.field_pursuit+=dt
		m.field_escape=maxf(0.,m.field_escape-dt)
		if m.field_pursuit>.65 and m.field_escape<=0. and not m.get("escape_tip",false):
			m.escape_tip=true
			d.hint(ESCAPE_TIP,2.8)
	else:
		if m.field_chasing:
			if d.hint_text in [ESCAPE_TIP,ESCAPE_CONFIRM]:d.hint("",0.)
			m.cool=maxf(m.cool,.76)
			m.hatch_wait=maxf(.45,m.get("hatch_wait",0.))
		m.field_pursuit=0.
		m.field_escape=0.
		m.field_path=[]
		m.field_replan=0.
		m.field_blocked=0.
	m.field_chasing=pursuit
	return pursuit


# Resonance builds under stationary boots. Actual input and a full tile
# of displacement reset the tell. Getting knocked back won't do it for you.
func _tremor(f,m:Dictionary,dt:float)->void:
	var d=f.dive
	var origin:=Vector2(m.brace_x,m.brace_y)
	if f.gate_drive and d.actor.distance_to(origin)>=d.TILE:
		m.brace_time=0.
		m.brace_x=d.actor.x
		m.brace_y=d.actor.y
		return
	var previous:float=m.brace_time
	m.brace_time+=dt
	if previous<3. and m.brace_time>=3.:
		d.view.ring(d.actor+d.FOOT,Color("ff933e"),26.,1.)
		d.view.burst(d.actor+d.FOOT,Color("ffdd84"),8,36)
		Sound.fx("charge")
	if m.brace_time>=4.2:
		m.brace_time=0.
		d.view.quake(3.)
		d.view.burst(d.actor+d.FOOT,Color("ff9254"),19,72)
		d.hurt(ceilf(d.hp_max*.46),d.actor,"遗迹震荡")


func tick(f,dt:float,in_vault:bool) -> void:
	if not enabled:return
	var d = f.dive
	if d.hp<=0 or d.recovering:return
	if not unlocked() and d.depth>=FIRST:grant(d)
	if active.is_empty():return
	if in_vault or _reserved(f):
		_leave(f)
		return
	var m := active
	if minf(d.actor.y,m.p.y)<RETREAT_DEPTH*d.TILE:
		_leave(f)
		d.hint("已甩开守卫")
		return
	f.combat=true
	var species:int=14 if m.warden=="B014" else body.no
	if not m.wake:
		m.field_delay-=dt
		if m.field_delay>0.:
			Traversal.breach(d,m,species,dt)
			body.pose(d,m,dt)
			return
		m.wake=true
		m.hatch_wait=.45
	_tremor(f,m,dt)
	if d.hp<=0:return
	m.hurt=maxf(0,m.hurt-dt)
	m.opening=maxf(0,m.get("opening",0.)-dt)
	m.cool=maxf(0,m.cool-dt)
	_chasing(f,m,dt)
	if Traversal.breach(d,m,species,dt):
		body.pose(d,m,dt)
		return
	if m.state=="idle":
		_follow(f,m,dt)
		if m.field_blocked>=BREAK_AWAY:
			_leave(f)
			d.hint("岩壁隔断了追击")
			return
		if not m.field_chasing and m.cool<=0.:
			Wyrm.lock(m)
			m.state="charge"
			m.target=d.actor
			if body is Wardens:
				body.pose(d,m,0.)
				body.prepare(f,m)
			else:Borer.field_lock(f,m)
	elif body is Wardens:
		m.timer=maxf(0.,m.timer-dt)
		if m.state=="strike":
			body.resolve(f,m)
			if m.timer<=0.:
				m.state="idle"
				body.finish(f,m)
				m.cool=maxf(m.counter,Wardens.Pursuit.RECOVERY[body.no]*(.8 if m.phase2 else 1.))
		elif m.timer<=0.:body.strike(f,m)
	else:Borer.field_step(f,m,dt)
	body.pose(d,m,dt)


func _follow(f,m:Dictionary,dt:float) -> void:
	var d=f.dive
	var goal:Vector2=Route.waypoint(d,m,dt) if m.field_chasing else d.actor
	m.field_x=d.actor.x
	m.field_y=Route.floor_at(d,d.actor)
	m.field_floor=Route.floor_at(d,m.p)
	if not goal.is_finite():
		m.field_blocked+=dt
		return
	m.field_blocked=0.
	if absf(goal.x-m.p.x)>.5:m.facing=-1 if goal.x<m.p.x else 1
	if body is Wardens:
		Traversal.idle(body,d,m,dt,goal)
	else:
		_drill(d,m,dt,goal)


func _drill(d,m:Dictionary,dt:float,goal:Vector2) -> void:
	# Follow the same bends as the other bodies. Feed a point only when
	# the skull has travelled: the physical vertebrae wind around corners
	# instead of jumping directly onto the player's new heading.
	var before:Vector2=m.p
	var dir:=before.direction_to(goal)
	var speed:=154. if m.hp*2<=m.total else 124.
	var next:=before.move_toward(goal,speed*dt)
	if not m.field_chasing:
		var gap:=before.distance_to(goal)
		var delta:=dir*(gap-72.)+dir.orthogonal()*sin(d.elapsed*3.3)*33.
		next=before+delta.limit_length(86.*dt)
	if Route.fits(d,next) and d.rope.clear(before,next,Route.HALF):
		m.p=next
		Borer._feed(m,next)
	if not dir.is_zero_approx():
		m.tilt=rotate_toward(m.tilt,dir.angle(),dt*5.7)
		if absf(cos(m.tilt))>.2:m.roll_sign=1 if cos(m.tilt)>0 else -1
