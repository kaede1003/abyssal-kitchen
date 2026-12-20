extends RefCounted
## The three hull-part hunts are shorter duels. The first wound calls a
## counter at the firing point. Moving out snaps the tether for this fight.
## All mark fields are scalar and travel with the foe across a save.
const RADIUS:=14.
const WINDUP:=2.8
const WARN:=Color("ff9758")
const FREE:=Color("83eddf")
const NOTE:="首次命中后，主动移出橙色爪印破甲。"


static func guard(d,m:Dictionary,value:int)->int:
	if not d.cave.continental or m.get("released",false):return value
	if not m.has("snare"):
		m.snare=0.
		m.step_left=0.
		m.snare_x=d.actor.x
		m.snare_y=d.actor.y
	# The remaining plates absorb fire from the marked position.
	return mini(value,maxi(0,m.hp-ceili(.25*m.total)))


static func tick(f,m:Dictionary,dt:float)->void:
	if not m.has("snare"):return
	var d=f.dive
	var pin:=Vector2(m.snare_x,m.snare_y)
	m.step_left=.48 if f.gate_drive else maxf(0.,m.step_left-dt)
	if d.actor.distance_squared_to(pin)>RADIUS*RADIUS:
		if m.step_left>0.:
			m.released=true
			for key in ["snare","snare_x","snare_y","step_left"]:m.erase(key)
			d.view.ring(pin,FREE,20,.24)
			d.view.burst(m.p,FREE,9,55.)
			Sound.fx("seal")
		return
	var was:float=m.snare
	m.snare+=dt
	if was<WINDUP-.9 and m.snare>=WINDUP-.9:
		Sound.fx("charge")
	if m.snare<WINDUP:return
	m.snare=0.
	d.view.quake(2.)
	d.view.burst(pin,WARN,17,72.)
	Sound.fx("blast")
	d.hurt(ceilf(.47*d.hp_max),pin,"锁足反击")


static func draw(c:CanvasItem,p:Vector2,m:Dictionary)->void:
	if not m.has("snare"):return
	var k:=clampf(m.snare/WINDUP,0,1)
	var tone:=WARN.lerp(Color("ff4058"),k)
	for side:float in [-1.,1.]:
		var eye:=p+Vector2(side*5.,-4.)
		c.draw_circle(eye,2.+k*2.,Color(tone,.32))
		c.draw_rect(Rect2(eye-Vector2(1,1),Vector2(2,2)),tone)
