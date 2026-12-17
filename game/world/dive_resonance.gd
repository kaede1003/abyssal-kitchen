extends RefCounted
## A guardian's second shell feeds on the spot where it planted the mark.
## Break the circuit by leaving that spot. Timing and positions live in
## the enemy save, including the gap between the warning and the next cast.
const Art = preload("res://game/world/warden_stage.gd")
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
			Sound.fx("hit")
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
	d.view.ring(d.actor,DANGER,RADIUS,0.34)
	Sound.fx("charge")


static func _detonate(f, m: Dictionary) -> void:
	var d = f.dive
	var mark := Vector2(m.mark_x,m.mark_y)
	var safe: bool = mark.distance_squared_to(d.actor)>RADIUS*RADIUS
	var tone := OPEN if safe else DANGER
	d.view.quake(3.2)
	d.view.burst(mark, tone, 17, 105)
	d.view.ring(mark, tone, RADIUS+5, 0.25)
	d.view.beam(mark, m.p, tone, 3.0, 0.28)
	Sound.fx("blast")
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
	Sound.fx("break")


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


static func _glyph(c: CanvasItem, p: Vector2, t: float, glow: Color, radius: float, heat: float) -> void:
	for i in 7:
		var phi := t*1.5+i*TAU/7.0
		var axis := Vector2.from_angle(phi)
		var side := axis.orthogonal()
		var a := p+axis*radius
		var points := PackedVector2Array([a-side*6,a+axis*7,a+side*6,a-axis*2,a-side*6])
		c.draw_colored_polygon(points, Color(glow,0.19+0.45*heat))
		c.draw_polyline(points, INK,2.5)
		c.draw_polyline(points, glow,1.0)
		c.draw_line(a,a+axis*4,IVORY,1.1)


static func paint(f, c: CanvasItem, m: Dictionary, t: float) -> void:
	var cam: Vector2 = f.dive.view.cam
	var p: Vector2 = m.p-cam
	if m.state=="rebound":
		var u := 1.0-clampf(m.timer/HOLD,0,1)
		var old := Vector2(m.before_x,m.before_y)-cam
		for i in 18:
			var ray := Vector2.from_angle(TAU*i/18+0.14*sin(i*3.1))
			var at := old+ray*(34.0 + (45+i%5*12)*u)+Vector2.DOWN*(58*u*u)
			c.draw_line(at,at-ray*8,Color(OPEN,(1-u)*0.7),1)
			Art.gem(c,at,(1.0-u)*3.5+0.12,AMBER,t+i)
		return
	if m.ward != 1:
		return
	var pulse := 0.5+0.5*cos(8*t)
	var flash := clampf(m.ward_flash/0.15,0,1)
	Art.halo(c,p,65, AMBER, 0.12+0.25*flash)
	_glyph(c,p,t,AMBER,39+2*pulse,flash)
	for i in 7:
		var a := i*TAU/7 + t*1.5
		c.draw_arc(p,39+2*pulse,a+0.22,a+0.68,6,Color(AMBER,0.45+0.3*pulse),1.3)
	if m.state != "resonance": return
	var mark := Vector2(m.mark_x,m.mark_y)-cam
	var escaped: bool = (f.dive.actor-cam).distance_squared_to(mark)>RADIUS*RADIUS
	var tone := OPEN if escaped else DANGER
	var u := clampf(1-m.timer/m.duration,0.0,1.0)
	var span := p.direction_to(mark)
	var line := PackedVector2Array([p])
	for i in range(1,12):
		line.append(p.lerp(mark,i/12.0)+span.orthogonal()*sin(31*t+i*1.7)*(1.7+2.2*u))
	line.append(mark)
	c.draw_polyline(line,Color(INK,0.65),2.8)
	c.draw_polyline(line,Color(tone,0.87),1.2)
	c.draw_circle(mark,RADIUS,Color(tone,0.10+0.18*u))
	c.draw_arc(mark,RADIUS,0,TAU,48,INK,3.8)
	c.draw_arc(mark,RADIUS,0,TAU,48,tone,1.7)
	c.draw_arc(mark,RADIUS+3,-PI/2,-PI/2+TAU*maxf(0.001,u),44,IVORY,1.5)
	var closing := maxf(0.25,(1.0-u)*RADIUS)
	c.draw_arc(mark,closing,0,TAU,27,Color(tone,0.7),0.9)
	for i in 8:
		var axis := Vector2.from_angle(TAU*i/8.0)
		var ray := mark + axis * (RADIUS+7+4*sin(12*t))
		var points := PackedVector2Array([ray-axis*4+axis.orthogonal()*3,ray,ray-axis*4-axis.orthogonal()*3])
		c.draw_polyline(points,INK,3)
		c.draw_polyline(points,tone,1.5)
	Art.glint(c,mark,4.0,tone)
