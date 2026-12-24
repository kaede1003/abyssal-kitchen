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
const RETREAT_DEPTH:=24
const SHRINE_HINT:="在地下 80 米以深的首领或裂隙遗迹吹响唤潮螺"
const QUIET_HINT:="此间遗迹已归于沉寂，无法共鸣首领"
const FORMING_TIME:=2.4
const TIDE := Color("84f6e7")
const RIFT_OUT := Color("7d6dff")
const RIFT_IN := Color("59f7ff")
const BREAK_AWAY := 12.0
const FLEE_DIST := 420.0
const ESCAPE_TIP := "守卫正在追击，连按两次 4 可脱战"
const ESCAPE_CONFIRM := "再按 4 脱战，不消耗唤潮螺"
const RuinArt = preload("res://game/field/ruin_art.gd")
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
	if float(active.get("forming", 0.0)) > 0.0:return "首领凝聚成型中 · 做好迎战准备"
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
		d.hint("下潜至 %d 米可获得唤潮螺" % Game.depth_meters(FIRST))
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


func _room_center(d, room: Dictionary) -> Vector2:
	var sz: Vector2i = room.area.size
	return d.center_of(room.origin + Vector2i(maxi(1, sz.x / 2 - 1) * int(room.dir), maxi(1, sz.y / 2)))


func quiet_shrine(d) -> bool:
	if d.actor.y < SHRINE_DEPTH * d.TILE or not d.cave.sites:
		return false
	for room in d.cave.sites.rooms:
		var floor_row: int = room.origin.y + int(room.area.size.y) - 2
		if room.micro or floor_row < SHRINE_DEPTH:
			continue
		if str(room.get("destiny", "quiet")) != "quiet":
			continue
		if _room_center(d, room).distance_to(d.actor) <= maxf(9.0, float(room.area.size.x) * 0.65) * d.TILE:
			return true
	return false


# Large, established boss/warp ruins provide resonance. Keep using the same room
# after looting it so a failed attempt cannot exhaust the planet's sites.
func shrine(d)->Vector2:
	if d.actor.y<SHRINE_DEPTH*d.TILE or not d.cave.sites:return Vector2.INF
	var best:=Vector2.INF
	var gap:float=12.*d.TILE
	for room in d.cave.sites.rooms:
		var floor_row: int = room.origin.y + int(room.area.size.y) - 2
		if room.micro or floor_row<SHRINE_DEPTH:continue
		if str(room.get("destiny", "boss")) not in ["boss", "warp"]:continue
		var reach: float = maxf(9.0, float(room.area.size.x) * 0.65) * d.TILE
		var at:Vector2=_room_center(d, room)
		var distance:float=at.distance_to(d.actor)
		if distance<=reach and distance<=gap:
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
		d.hint("下潜至 %d 米可获得唤潮螺" % Game.depth_meters(FIRST))
		return false
	if not shrine(d).is_finite():
		d.hint(QUIET_HINT if quiet_shrine(d) else ("在地下 %d 米以深的首领或裂隙遗迹吹响唤潮螺" % Game.depth_meters(SHRINE_DEPTH)))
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
	if not m.get("called",false) or (not bool(m.get("rift_arena", false)) and f.dive.actor.y<RETREAT_DEPTH*f.dive.TILE):return false
	if m.get("warden","")!="B014" and not Wardens.supported(m.get("warden","")):return false
	active=m
	m.merge({"brace_x":f.dive.actor.x,"brace_y":f.dive.actor.y,"brace_time":0.})
	m.merge({"forming":0.0,"forming_total":FORMING_TIME,"forming_pulse":0.0})
	# Old clips may have been saved while a blink was pending. Re-enter
	# at the saved position and continue walking from there.
	m.field_lost=0.
	m.merge({"field_chasing":false,"field_blocked":0.,"field_far":0.,"field_path":[],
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
	m.forming_total=FORMING_TIME
	m.forming=FORMING_TIME
	m.forming_pulse=0.0
	m.field_delay=FORMING_TIME
	m.field_lost=0.
	m.field_far=0.
	m.cool=.35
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
	d.view.ring(p,TIDE,58,.86)
	d.view.burst(p,TIDE,18,52)
	Sound.fx("charge")


func defeat(f,m:Dictionary) -> void:
	if not is_same(m,active):return
	var was_rift := bool(m.get("rift_arena", false))
	# Capture the roaming pose before releasing its independent body.
	f.aftermath.begin(f,m)
	active={}
	body=null
	var d = f.dive
	Game.inc("kills")
	preload("res://game/world/warden_sound.gd").play(int(m.warden.substr(1)),"death",m.p,d.actor)
	# Use normal pack capacity and leave overflow where the pilot can
	# collect it. No key, mission receipt or free replacement conch.
	d.issue_ammo("elite",d.actor)
	var drop:Dictionary=Game.Commissions.field_drop(Game.s,m.warden)
	for id in drop:d.award(id,drop[id],d.actor)
	if was_rift:
		var arena: Dictionary = Game.s.world.get("rift_arena", {})
		if not arena.is_empty():
			arena["portal_open"] = true
			if d.cave.sites:
				for room in d.cave.sites.rooms:
					if room.id == str(arena.get("room", "")):
						room.state["rift_cleared"] = true
						break
		d.award("relic", 1, d.actor)
		d.award("crystal", 2, d.actor)
		d.view.ring(m.p, RIFT_IN, 64, 0.9)
		d.hint("裂隙首领已击溃 · 返回传送门已开启（按 E 或左键返回原遗迹）", 4.0)
	else:
		d.hint("击退守卫  ·  "+m.field_title)


func _leave(f) -> void:
	if f.dive.hint_text in [ESCAPE_TIP,ESCAPE_CONFIRM]:f.dive.hint("",0.)
	if "boss_o2" in f:f.boss_o2.clear_vents()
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
	var m := active
	var is_rift := bool(m.get("rift_arena", false))
	# Only check _reserved(f) before spawning a new boss (summon/enter_rift),
	# NEVER silently despawn an actively engaged boss during combat.
	if in_vault and not is_rift:
		_leave(f)
		return
	# Do not despawn an engaged boss unless the player genuinely returned near the surface (< 24 * TILE).
	if not is_rift and d.actor.y < RETREAT_DEPTH * d.TILE:
		_leave(f)
		d.hint("已甩开守卫")
		return
	f.combat=true
	var species:int=14 if m.warden=="B014" else body.no
	if not m.wake:
		m.field_delay-=dt
		m.forming=maxf(0.0,float(m.get("forming",0.0))-dt)
		m.forming_pulse=float(m.get("forming_pulse",0.0))+dt
		if m.forming_pulse>=0.58 and m.forming>0.0:
			m.forming_pulse=0.0
			var frac:=clampf(m.forming/maxf(0.1,float(m.get("forming_total",FORMING_TIME))),0.0,1.0)
			var col:=RIFT_IN if is_rift else TIDE
			d.view.ring(m.p,col,20.0+54.0*frac,0.44)
			d.view.burst(m.p,col,6,28.0)
		if m.field_delay>0.:
			Traversal.breach(d,m,species,dt)
			body.pose(d,m,dt)
			return
		m.forming=0.0
		m.wake=true
		m.hatch_wait=.35
		m.cool=minf(float(m.cool),.35)
		d.view.ring(m.p,Color("fff0ba"),64.0,0.62)
		d.view.burst(m.p,RIFT_IN if is_rift else TIDE,20,66.0)
		d.view.quake(1.8)
		Sound.fx("roar")
	_tremor(f,m,dt)
	if d.hp<=0:return
	m.hurt=maxf(0,m.hurt-dt)
	m.opening=maxf(0,m.get("opening",0.)-dt)
	m.cool=maxf(0,m.cool-dt)
	if not is_rift and m.p.distance_to(d.actor) > FLEE_DIST:
		m.field_far = float(m.get("field_far", 0.0)) + dt
		if float(m.field_far) >= BREAK_AWAY:
			_leave(f)
			d.hint("已甩开守卫")
			return
	else:
		m.field_far = maxf(0.0, float(m.get("field_far", 0.0)) - dt * 2.0)
	_chasing(f,m,dt)
	if Traversal.breach(d,m,species,dt):
		body.pose(d,m,dt)
		return
	if m.state=="idle":
		_follow(f,m,dt)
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


func enter_rift(f, room: Dictionary) -> bool:
	var d = f.dive
	if d.finished or d.recovering or d.hp <= 0 or not d.card.is_empty():
		return false
	if not d.cave.continental:
		return false
	if not active.is_empty() or _reserved(f):
		d.hint("先完成当前遭遇，再踏入裂隙")
		return false
	if not enabled:
		enabled = true
	var rw := 26
	var rh := 13
	var ay := clampi(d.cave.ceiling + 3, 92, d.cave.depth - rh - 1)
	var ax: int = (-int(d.cave.half_width) + 4) if int(d.cave.gate.x) >= 0 else (int(d.cave.half_width) - 4 - rw)
	for x in range(ax, ax + rw):
		for y in range(ay, ay + rh):
			var border: bool = x == ax or x == ax + rw - 1 or y == ay or y == ay + rh - 1
			d.cave._put(x, y, "bedrock" if border else "air")
			var idx: int = y * d.cave.width + d.cave.half_width + x
			d.cave.physics.cut(idx)
			d.cave.physics.liquid.erase(idx)
			d.cave.physics._falls.erase(idx)
			if d.cave.physics.falling.has(idx):
				d.cave.physics.falling.erase(idx)
	# Reveal the isolated chamber cleanly.
	for x in range(ax - 1, ax + rw + 1):
		for y in range(ay - 1, ay + rh + 1):
			if absi(x) <= d.cave.half_width and y >= 0 and y <= d.cave.depth:
				var idx: int = y * d.cave.width + d.cave.half_width + x
				if idx >= 0 and idx < d.seen.size():
					d.seen[idx] = 1
	var ret_pts: Array = []
	for i in range(1, d.rope.bends.size()):
		ret_pts.append([d.rope.bends[i].x, d.rope.bends[i].y])
	if ret_pts.is_empty():
		ret_pts.append([d.actor.x, d.actor.y])
	Game.s.world["rift_arena"] = {
		"x": ax, "y": ay, "w": rw, "h": rh,
		"portal_open": false, "room": str(room.get("id", "")),
		"ret_x": d.actor.x, "ret_y": d.actor.y,
		"ret_anchor": [d.rope.anchor.x, d.rope.anchor.y],
		"ret_pts": ret_pts,
	}
	var perch: Vector2 = d.center_of(Vector2i(ax + 5, ay + rh - 2))
	var anchor: Vector2 = d.center_of(Vector2i(ax + 5, ay + 1))
	d.rope.setup(d.cave, anchor, maxf(Game.attr("rope"), 620.0), [[perch.x, perch.y]], d.rope.reserve > 0.)
	d._update_position()
	d.vel = Vector2.ZERO
	d.facing = 1
	d.view._focus = d.view._target()
	d.view.cam = d.view._focus.round()
	var key := "B%03d" % (1 + posmod(hash(str(room.get("id", "rift"))), 16))
	var boss_pos: Vector2 = d.center_of(Vector2i(ax + 14, ay + rh - 3))
	var m: Dictionary = f.add("hunt", d.tile_at(boss_pos))
	var row: Dictionary = Wardens.Records.row(key)
	m.kind = "boss"
	m.warden = key
	m.field_boss = true
	m.rift_arena = true
	m.field_title = row.name
	m.called = true
	m.home = boss_pos
	m.p = boss_pos
	m.total = roundi((1880. + float(row.tier) * 125. + minf(980., d.depth * 5.5)) * f._difficulty)
	m.hp = m.total
	m.damage_scale = .92 + minf(.34, d.depth * .002)
	m.attack_speed = 1.
	_arrive(f, m, boss_pos)
	restore(f, m)
	d.view.ring(perch, RIFT_OUT, 52.0, 0.72)
	d.view.burst(perch, RIFT_IN, 16, 48.0)
	Sound.fx("seal")
	d.hint("未知裂隙  ·  首领正在凝聚成型  ·  " + m.field_title, 3.2)
	return true


func return_from_rift(f) -> bool:
	var arena: Dictionary = Game.s.world.get("rift_arena", {})
	if arena.is_empty():
		return false
	if not active.is_empty() and not bool(arena.get("portal_open", false)):
		f.dive.hint("击败裂隙首领后方可开启返回传送门", 1.8)
		return false
	var d = f.dive
	var ra: Array = arena.get("ret_anchor", [(Game.s.site_x + 0.5) * d.TILE, 0.0])
	var ret_pts: Array = arena.get("ret_pts", [[arena.ret_x, arena.ret_y]])
	d.rope.setup(d.cave, Vector2(float(ra[0]), float(ra[1])), Game.attr("rope"), ret_pts, d.rope.reserve > 0.)
	d._update_position()
	d.vel = Vector2.ZERO
	d.view._focus = d.view._target()
	d.view.cam = d.view._focus.round()
	Game.s.world.erase("rift_arena")
	if "boss_o2" in f:f.boss_o2.reset(hash(Vector3i(d.cave.seed_id, int(Game.s.day), 77329)))
	d.view.ring(d.actor, RIFT_IN, 48.0, 0.7)
	d.view.burst(d.actor, RIFT_OUT, 14, 42.0)
	Sound.fx("seal")
	d.hint("已从未知裂隙返回原遗迹", 2.0)
	return true


func _portal_cell(arena: Dictionary) -> Vector2i:
	return Vector2i(int(arena.x) + 3, int(arena.y) + int(arena.h) - 2)


func use_rift(f, cell: Vector2i) -> bool:
	var arena: Dictionary = Game.s.world.get("rift_arena", {})
	if arena.is_empty():
		return false
	var d = f.dive
	var pcell := _portal_cell(arena)
	if cell != d.NONE and (absi(cell.x - pcell.x) > 1 or absi(cell.y - pcell.y) > 1):
		return false
	if d.actor.distance_to(d.center_of(pcell)) > 48.0:
		return false
	return return_from_rift(f)


func rift_tip(d, cell: Vector2i) -> String:
	var arena: Dictionary = Game.s.world.get("rift_arena", {})
	if arena.is_empty():
		return ""
	var pcell := _portal_cell(arena)
	if absi(cell.x - pcell.x) > 1 or absi(cell.y - pcell.y) > 1:
		return ""
	if bool(arena.get("portal_open", false)) or active.is_empty():
		return "返回传送门\n按 E 或左键返回原遗迹"
	return "封印中的返回传送门\n击败裂隙首领后开启"


func paint_rift(c: CanvasItem, d, cam: Vector2, t: float) -> void:
	var arena: Dictionary = Game.s.world.get("rift_arena", {})
	if arena.is_empty():
		return
	var rect := Rect2(Vector2(int(arena.x), int(arena.y)) * d.TILE - cam, Vector2(int(arena.w), int(arena.h)) * d.TILE)
	if not Rect2(-64, -64, 608, 398).intersects(rect):
		return
	c.draw_rect(rect.grow(-20), Color("0e0c26", 0.72))
	RuinArt._glow(c, rect.get_center(), rect.size.x * 0.42, RIFT_OUT, 0.22 + 0.06 * sin(t * 1.9))
	for k in range(2, int(arena.w) - 1, 5):
		var px: float = rect.position.x + float(k) * float(d.TILE) + 6.0
		c.draw_rect(Rect2(Vector2(px, rect.position.y + 20.0), Vector2(8.0, rect.size.y - 40.0)), Color("201a42", 0.65))
		c.draw_rect(Rect2(Vector2(px + 2.0, rect.position.y + 24.0), Vector2(2.0, rect.size.y - 48.0)), Color("6a68d8", 0.30 + 0.14 * sin(t * 2.0 + k)))
	for i in 28:
		var sx := fposmod(float(i * 61) + sin(t * 0.7 + i) * 6.0, rect.size.x - 40.0)
		var sy := fposmod(float(i * 37) - t * (10.0 + i % 6), rect.size.y - 40.0)
		c.draw_rect(Rect2(rect.position + Vector2(20.0 + sx, 20.0 + sy), Vector2(1.5, 1.5)), Color(RIFT_IN if i % 2 == 0 else RIFT_OUT, 0.35 + 0.25 * sin(t * 3.0 + i)))
	var pcell := _portal_cell(arena)
	var portal_pos: Vector2 = d.center_of(pcell) + Vector2(0, -4) - cam
	RuinArt.draw_portal(c, portal_pos, t, RIFT_OUT, RIFT_IN, bool(arena.get("portal_open", false)) or active.is_empty())



func _recover_position(d, m: Dictionary, dt: float) -> bool:
	var cur_p: Vector2 = m.p
	var actor_p: Vector2 = d.actor
	var origin: Vector2i = d.tile_at(cur_p)
	var is_rift: bool = bool(m.get("rift_arena", false))
	var arena: Dictionary = Game.s.world.get("rift_arena", {}) if is_rift else {}
	var best_p := Vector2.INF
	var best_score := -INF
	var cur_fits: bool = Route.fits(d, cur_p)
	for dx in range(-7, 8):
		for dy in range(-6, 7):
			var cell := origin + Vector2i(dx, dy)
			if cell.y < 2 or cell.y >= d.cave.depth or absi(cell.x) >= d.cave.half_width:
				continue
			if is_rift and not arena.is_empty():
				if cell.x <= int(arena.x) or cell.x >= int(arena.x) + int(arena.w) - 1:
					continue
				if cell.y <= int(arena.y) or cell.y >= int(arena.y) + int(arena.h) - 1:
					continue
			if d.cave.solid(cell.x, cell.y):
				continue
			var cand: Vector2 = d.center_of(cell)
			if not Route.fits(d, cand) or d.cave.fluid_at(cand) == "lava":
				continue
			var dist_actor: float = cand.distance_to(actor_p)
			var dist_self: float = cand.distance_to(cur_p)
			if dist_self < 2.0 and cur_fits:
				continue
			var score: float = -dist_actor - dist_self * 0.42
			if cur_fits and bool(d.rope.clear(cur_p, cand, Route.HALF)):
				score += 48.0
			for ox in [-1, 1]:
				if not d.cave.solid(cell.x + ox, cell.y):
					score += 6.0
			for oy in [-1, 1]:
				if not d.cave.solid(cell.x, cell.y + oy):
					score += 6.0
			if score > best_score:
				best_score = score
				best_p = cand
	if not best_p.is_finite():
		return false
	var speed: float = 155.0 if not cur_fits else 118.0
	var next_p: Vector2 = cur_p.move_toward(best_p, speed * dt)
	var can_step: bool = (not cur_fits) or (Route.fits(d, next_p) and bool(d.rope.clear(cur_p, next_p, Route.HALF)))
	if not can_step and float(m.get("field_blocked", 0.0)) >= 0.75:
		# Smoothly unsnag across a tight corner without despawning the boss.
		can_step = true
	if not can_step:
		return false
	var dir: Vector2 = cur_p.direction_to(best_p)
	m.p = next_p
	if absf(best_p.x - next_p.x) > 0.5:
		m.facing = -1 if best_p.x < next_p.x else 1
	elif absf(actor_p.x - next_p.x) > 0.5:
		m.facing = -1 if actor_p.x < next_p.x else 1
	if m.warden == "B014":
		Borer._feed(m, next_p)
		if not dir.is_zero_approx():
			m.tilt = rotate_toward(m.tilt, dir.angle(), dt * 5.7)
			if absf(cos(m.tilt)) > 0.2:
				m.roll_sign = 1 if cos(m.tilt) > 0 else -1
	if next_p.distance_squared_to(best_p) <= 16.0:
		m.field_path = []
		m.field_replan = 0.0
		m.field_blocked = 0.0
	return true


func _follow(f,m:Dictionary,dt:float) -> void:
	var d=f.dive
	var goal:Vector2=Route.waypoint(d,m,dt) if m.field_chasing else d.actor
	m.field_x=d.actor.x
	m.field_y=Route.floor_at(d,d.actor)
	m.field_floor=Route.floor_at(d,m.p)
	if not goal.is_finite():
		m.field_blocked+=dt
		_recover_position(d,m,dt)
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
