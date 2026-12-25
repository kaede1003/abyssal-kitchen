extends RefCounted
## A guardian's second shell feeds on the spot where it planted the mark.
## Break the circuit by leaving that spot. Timing and positions live in
## the enemy save, including the gap between the warning and the next cast.
const Art = preload("res://game/world/warden_stage.gd")
const Voice = preload("res://game/world/warden_sound.gd")
const RADIUS := 25.0
const INK := Color("190f2e")
const IVORY := Color("fff3d4")
const AMBER := Color("ffc358")
const DANGER := Color("ff5944")
const OPEN := Color("71ffec")
const HOLD := 0.84
const DEFAULTS := {"ward":0, "ward_wait":0.0, "ward_miss":0, "ward_flash":0.0,
	"mark_x":0.0, "mark_y":0.0, "before_x":0.0, "before_y":0.0, "ward_flip":false}


static func initialize(m: Dictionary) -> void:
	if not m.has("ward") and m.hp*2 <= m.total:
		# Mid-fight saves made before the new phase retain their progress.
		m.ward = 2
	m.merge(DEFAULTS)


static func constrain(f, m: Dictionary, damage: int, point: Vector2) -> int:
	if m.ward == 2:
		return damage
	if m.ward == 1:
		if m.ward_flash <= 0:
			m.ward_flash = 0.15
			f.dive.view.ring(point, AMBER, 11, 0.16)
			f.dive.view.burst(point, AMBER, 4, 37)
			Voice.play(Voice.number(m),"impact",point,f.dive.actor,-6.,"armor")
		return 0
	var half := floori(m.total*0.5)
	if int(m.hp) - damage > half:
		return damage
	m.ward = 1
	m.ward_wait = 0.16
	Game.s.world.guardian_ward = 1
	f.dive.view.ring(m.p, AMBER, 55, 0.32)
	f.dive.view.burst(m.p, AMBER, 12, 63)
	f.dive.hud.float_text(m.p + Vector2.UP*24,"共鸣护甲", AMBER)
	Sound.fx("seal")
	return maxi(0,int(m.hp)-half)


static func _warn(f, m: Dictionary) -> void:
	var d = f.dive
	m.state = "resonance"
	m.brace = false
	m.mark_x = d.actor.x
	m.mark_y = d.actor.y
	m.duration = clampf(1.38 / float(m.attack_speed), 0.94, 1.86)
	m.timer = m.duration
	m.after = 0.0
	m.ward_wait = 0.0
	Voice.play(Voice.number(m),"windup",m.p,d.actor)


static func _detonate(f, m: Dictionary) -> void:
	var d = f.dive
	var mark := Vector2(m.mark_x,m.mark_y)
	var safe: bool = mark.distance_squared_to(d.actor)>RADIUS*RADIUS
	var tone := OPEN if safe else DANGER
	d.view.quake(3.2)
	d.view.burst(mark, tone, 17, 105)
	d.view.ring(mark, tone, RADIUS+5, 0.25)
	d.view.beam(mark, m.p, tone, 3.0, 0.28)
	Voice.play(Voice.number(m),"attack",mark,d.actor)
	if not safe:
		m.ward_miss += 1
		m.state = "idle"
		m.ward_wait = 0.47
		d.hurt(roundf(26*f._difficulty*m.damage_scale),mark,"共鸣震爆")
		return
	m.ward = 2
	Game.s.world.guardian_ward = 2
	m.state = "rebound"
	m.timer = HOLD
	m.before_x = m.p.x
	m.before_y = m.p.y
	m.ward_flip = true
	m.hurt = 0.26
	m.cool = 0.18
	if m.has("counter"):
		m.counter = HOLD + 0.32
	d.hud.float_text(m.p+Vector2.UP*23,"反震破甲",OPEN)
	d.view.ring(m.p,OPEN,83,0.52)
	d.view.burst(m.p,AMBER,22,115)
	Voice.play(Voice.number(m),"break",m.p,d.actor,-2.)


static func tick(f, m: Dictionary, dt: float) -> bool:
	m.ward_flash = maxf(0, m.ward_flash-dt)
	if m.state == "rebound":
		m.timer -= dt
		if m.timer <= 0:
			m.state = "idle"
			m.cool = 0.44
		return true
	if m.ward != 1 or m.state in ["charge", "strike"]:
		return false
	if m.state == "resonance":
		m.timer -= dt
		if m.timer <= 0:
			_detonate(f,m)
	else:
		m.ward_wait -= dt
		if m.ward_wait <= 0:
			_warn(f,m)
	return true


static func rebounding(m: Dictionary, origin: Vector2) -> Vector2:
	var u := clampf(1.0-float(m.timer)/HOLD,0,1)
	var direction := 1 if m.before_x > origin.x else -1
	var end := origin+Vector2(-direction*64,-53)
	var point := Vector2(m.before_x,m.before_y).lerp(end,smoothstep(0,1,u))
	point.y -= 44.0*sin(PI*u)
	return point


static func _armor(c:CanvasItem,p:Vector2,t:float,heat:float)->void:
	for i in 7:
		var angle:=t*1.65+TAU*i/7.
		var at:=p+Vector2(cos(angle)*35.,sin(angle*2.)*12.+sin(angle)*18.)
		var depth:=.5+.5*cos(angle-.7)
		Art.halo(c,at,12.+6.*depth,AMBER,.28+.48*heat)
		Art.draw_sprite(c,Art.VFX_DIR+"boss_reactor_node_lit.png",at,Vector2.ONE*(9.+5.*depth),angle+.47,Color.WHITE.lerp(AMBER,.35))


static func paint(f, c: CanvasItem, m: Dictionary, t: float) -> void:
	var cam: Vector2 = f.dive.view.cam
	var p: Vector2 = m.p-cam
	if m.state=="rebound":
		var u := 1.0-clampf(m.timer/HOLD,0,1)
		var old := Vector2(m.before_x,m.before_y)-cam
		Art.draw_sprite(c,Art.VFX_DIR+"vfx_shockwave_ring.png",old,Vector2.ONE*(42.0+96.0*u),t*2.0,Color(OPEN,(1.0-u)*0.82))
		Art.draw_sprite(c,Art.VFX_DIR+"vfx_impact_starburst.png",old,Vector2.ONE*(52.0+36.0*(1.0-u)),t*3.0,Color(IVORY,(1.0-u)*0.75))
		for i in 10:
			var ray := Vector2.from_angle(TAU*i/10+0.14*sin(i*3.1))
			var at := old+ray*(28.0 + (48+i%5*12)*u)+Vector2.DOWN*(52*u*u)
			Art.halo(c,at,8.0*(1.0-u)+2.0,OPEN,(1.0-u)*0.55)
			Art.draw_sprite(c,Art.VFX_DIR+"vfx_rock_shard_%d.png"%(i%3),at,Vector2.ONE*((1.0-u)*14.0+3.0),t*6.0+i,Color(AMBER.lerp(OPEN,0.35),1.0-u))
		return
	if m.ward != 1:
		return
	var flash := clampf(m.ward_flash/0.15,0,1)
	Art.halo(c,p,65, AMBER, 0.14+0.25*flash)
	Art.draw_sprite(c,Art.VFX_DIR+"vfx_shockwave_ring.png",p,Vector2.ONE*(76.0+10.0*sin(t*4.0)),t*0.5,Color(AMBER,0.28+0.28*flash))
	_armor(c,p,t,flash)
	if m.state != "resonance": return
	var u := clampf(1-m.timer/m.duration,0.,1.)
	Art.draw_sprite(c,Art.VFX_DIR+"vfx_shockwave_ring.png",p,Vector2.ONE*(94.0-52.0*u),t*2.4,Color(AMBER,0.55+0.35*u))
	for j in 10:
		var phase:=fposmod(t*(.92+u)+j*.38197,1.)
		var radius:=(48.-21.*u)*(1.-phase)
		var dir:=Vector2.from_angle(j*2.4+t*3.+phase*1.9)
		var at:=p+dir*radius
		Art.draw_sprite(c,Art.VFX_DIR+"vfx_impact_starburst.png",at,Vector2.ONE*(8.0+6.0*u),t*5.0+j,Color(AMBER,sin(phase*PI)*0.85))
	Art.halo(c,p,28+10*u,IVORY,u*u*.72)
