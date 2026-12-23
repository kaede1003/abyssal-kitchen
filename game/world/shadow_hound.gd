extends RefCounted
## A den belongs to a daily wildlife slot. Once assigned it is exclusively a
## combat body. All active attack fields are ordinary numbers except target,
## which uses the standard foe position codec.
const LifeArt=preload("res://game/field/life_art.gd")
const Shapes=preload("res://game/field/life_shapes.gd")
const ID:="C108"
const RING:="P108"
const RUST:=Color("ff6061")
const CYAN:=Color("82f8eb")
const HINT:="红齿蓄力时按 L 低照，或收绳躲开。扑空后双倍伤害。"
const WINDUP:=.94
const DASH:=.32

static func install(d,slot:Dictionary)->void:
	for m in d.fauna.mobs:
		if m.kind=="hound":return
	var p:=Vector2i(slot.x,slot.y)
	if d.cave.solid(p.x,p.y):
		p=d.tile_at(d._nearest_gap(p))
	var body:Dictionary=d.fauna.add("hound",p)
	body.cool=.74
	body.lured=false
	body.cast_x=body.p.x
	body.cast_y=body.p.y
	body.pattern="shadow"
	body.bite=false

static func light(d)->void:
	for m in d.fauna.mobs:
		if m.kind!="hound" or m.state!="mark" or m.lured or not d.fauna._target_visible(m,m.p):continue
		var direction:=Vector2(signf(d.actor.x-m.p.x)*.54,-1).normalized()
		var wall:Vector2=d.fauna._trace(d.actor,direction,37)
		m.lured=true
		m.cast_x=wall.x
		m.cast_y=wall.y
		d.view.ring(d.actor+Vector2.DOWN*6,CYAN,21,.36)
		d.view.burst(wall,CYAN,6,48)
		d.hud.float_text(wall,"移影",CYAN)
		Sound.fx("seal")
		return

static func _miss(f,m:Dictionary)->void:
	m.state="stun"
	m.stun=1.33
	m.exposed=m.stun
	m.cool=2.1
	m.vel=Vector2.ZERO
	f.dive.view.ring(m.p,CYAN,16,.24)
	f.dive.hud.float_text(m.p+Vector2.UP*14,"破绽",CYAN)
	Sound.fx("break")

static func lock_duration()->float:
	return .42 if Game.s.book.seen.has(RING) else 1.08


static func _snap(f,m:Dictionary)->void:
	var d=f.dive
	if m.lured or d.actor.distance_squared_to(m.target)>16*16 or not d.grounded:
		_miss(f,m)
		return
	if not f._target_visible(m,m.p) or d.actor.distance_squared_to(m.p)>21*21:
		_miss(f,m)
		return
	m.state="jaw"
	m.timer=.28
	m.cool=2.7
	m.bite=true
	var hp:float=d.hp
	d.hurt(roundi(f.STATS.hound[2]*f._difficulty*m.damage_scale),m.p,"咬影犬")
	if d.hp>=hp or d.hp<=0:return
	d.life.lock_arm(lock_duration())
	d.view.ring(d.actor,RUST,18,.24)
	d.view.burst(d.actor,RUST,11,60)
	d.hud.float_text(d.actor+Vector2.UP*12,"关节锁止",RUST)
	Sound.fx("hit")

static func _ground(f,p:Vector2)->bool:
	return not f._free(p+Vector2.DOWN*1.3)

static func step(f,m:Dictionary,dt:float,in_vault:bool)->void:
	var d=f.dive
	var delta:Vector2=d.actor-m.p
	var seen:bool=not in_vault and delta.length_squared()<129*129 and f._target_visible(m,m.p)
	if m.state=="stun":
		m.exposed=maxf(0,m.exposed-dt)
		m.stun=maxf(0,m.stun-dt)
		if m.stun<=0:m.state="idle"
		f._move(m,Vector2.ZERO,dt)
		return
	if not seen:
		m.state="idle"
		m.cool=maxf(.28,m.cool)
		m.bite=false
		f._move(m,Vector2.ZERO,dt)
		return
	f.combat=true
	m.wake=true
	if m.state=="mark":
		m.timer-=dt
		if not _ground(f,m.p):
			_miss(f,m)
		elif m.timer<=0:
			m.state="tunnel"
			m.timer=DASH
			m.track_x=m.p.x
			d.view.burst(m.p,RUST,6,41)
			Sound.fx("dig")
		return
	if m.state=="tunnel":
		# Travel underneath the exposed floor towards the committed shadow,
		# never through a new wall, an open shaft or a sealed floor.
		m.timer=maxf(0,m.timer-dt)
		var end:float=m.target.x-m.facing*minf(absf(m.target.x-m.track_x),15.0)
		var step_x:=lerpf(m.track_x,end,smoothstep(0,DASH,DASH-m.timer))
		var next:=Vector2(step_x,m.p.y)
		var cell:Vector2i=d.tile_at(next+Vector2.DOWN*8)
		if not f._free(next) or not _ground(f,next) or d.cave.tile(cell.x,cell.y) in ["bedrock","gate","site_door"]:
			_miss(f,m)
			return
		m.p=next
		if m.timer<=0:_snap(f,m)
		return
	if m.state=="jaw":
		m.timer-=dt
		if m.timer<=0:
			m.bite=false
			m.vel.x=-m.facing*78.0
			m.state="idle"
		return
	m.facing=-1 if delta.x<0 else 1
	if absf(delta.x)<=78 and absf(delta.y)<12 and d.grounded and m.ground and m.cool<=0:
		m.target=d.actor
		m.state="mark"
		m.vel=Vector2.ZERO
		m.duration=WINDUP
		m.timer=WINDUP
		m.lured=false
		Sound.fx("charge")
		return
	m.state="walk" if absf(delta.x)>38 else "idle"
	f._move(m,delta,dt)

# Full hierarchical Live2D shadow hound matching exact 1:1 alive/corpse species size (44px).
static func sprite(c:CanvasItem,feet:Vector2,side:int,t:float,state:String,jaw:float,tint:Color,scale:=1.0)->void:
	var live2d := preload("res://game/art/monster_live2d.gd")
	var h: float = live2d.world_height("hound", false, scale)
	var hit_u := clampf((tint.r - 1.0) * 1.4, 0.0, 1.0) if tint.r > 1.15 else 0.0
	var act := "idle"
	if state == "dead":
		act = "dead"
	elif state == "mark":
		act = "windup"
	elif state in ["tunnel", "jaw"]:
		act = "attack"
	elif hit_u > 0.01:
		act = "hit"
	elif state == "walk":
		act = "move"
	var draw_feet := feet + Vector2(0.0, h * 0.22) if state == "tunnel" else feet
	var base_tint := Color.WHITE if hit_u > 0.01 else tint
	live2d.draw_monster(c, "hound", draw_feet, h, side, act, t, 0.0, jaw, hit_u, base_tint, false)

static func draw(f,c:CanvasItem,m:Dictionary,feet:Vector2,t:float)->void:
	var d=f.dive
	var cam:Vector2=d.view.cam
	var jaw:=0.0
	if m.state in ["mark","tunnel"]:
		jaw=1.0 if m.state=="tunnel" else 1.0-clampf(m.timer/WINDUP,0,1)
		if m.lured:
			var at:Vector2=m.target-cam+Vector2.DOWN*8
			var spot:=Vector2(m.cast_x,m.cast_y)-cam
			LifeArt.glow(c,spot,18,CYAN,.38)
			var ink:=Color("26223a")
			# An elbow and a split claw silhouette at the lamp's focus.
			var elbow:=spot+Vector2(-1,2)
			c.draw_line(spot+Vector2(-7,-1),elbow,ink,3.3)
			c.draw_line(elbow,spot+Vector2(3,-2),ink,2.5)
			c.draw_circle(elbow,2.2,ink)
			c.draw_circle(elbow,.67,CYAN)
			for side in [-1,1]:
				c.draw_line(spot+Vector2(3,-2),spot+Vector2(6,-2+side*2),ink,1.2)
			for i in 4:
				var q:=fposmod(t*1.5+i*.25,1.0)
				c.draw_circle(at.lerp(spot,q)+Vector2(sin(17*q)*5*q,0),.55,Color(CYAN,.62))
	if m.state=="tunnel":
		for i in 8:
			c.draw_rect(Rect2(feet+Vector2(i*3.6-13.0,-absf(sin(t*24+i))*5.0),Vector2(2.4,1.8)),Color("d68c79"))
	if m.exposed>0:
		for i in 3:
			var p:=feet+Vector2(10.0*cos(t*9+TAU*i/3),-34.0+2.5*sin(t*9+TAU*i/3))
			c.draw_circle(p,1.15,CYAN)
	sprite(c,feet,m.facing,t,m.state,jaw,Color(1.62,1.17,1.23) if m.hurt>0 else Color.WHITE)
