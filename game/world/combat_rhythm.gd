extends RefCounted
## A fresh manual press can interrupt one wind-up. Held shots, assist and
## projectiles have no edge. Only kills from confirmed weapon or gem contacts
## build a streak. Environmental and offscreen deaths never feed the tank.
const WINDOW := .16
const LEAD := .35
const GRACE := 2.4
const REFILL := .45
const COUNTER := Color("ffdb73")
const FINISH := Color("6dffe1")
const PARRYABLE := ["crab","mole","bat","slime","golem"]
var streak := 0
var left := 0.0
var held := false
var _press := false


func packed() -> Dictionary:
	return {"streak":streak,"left":left,"held":held}


func restore(data:Dictionary) -> void:
	left=clampf(data.get("left",0),0,GRACE)
	streak=clampi(data.get("streak",0),0,2) if left>0 else 0
	held=data.get("held",false)
	_press=false


func trigger(shot:Vector2,assisted:bool) -> void:
	var down:=not shot.is_zero_approx()
	_press=down and not held and not assisted
	held=down


func spend_edge()->bool:
	var edge:=_press
	_press=false
	return edge


func tick(dt:float) -> void:
	_press=false
	if streak==0:return
	left=maxf(0.0,left-dt)
	if left==0:streak=0


static func windup(m:Dictionary) -> bool:
	return m.kind in PARRYABLE and m.state=="charge" and m.timer>0 and m.timer<=LEAD and m.stun<=0


func claim(m:Dictionary) -> bool:
	if not _press or not windup(m) or m.timer>WINDOW:return false
	_press=false
	return true


func counter(d,m:Dictionary,at:Vector2) -> void:
	if m.hp>0:
		m.state="stun"
		m.stun=.48
		m.timer=0.0
		m.cool=maxf(m.cool,.82)
		m.vel=Vector2.ZERO
		if m.kind=="mole":m.echo=0.0
	d.hud.float_text(at+Vector2.UP*25,"反击",COUNTER)
	if d.view.has_method("accent"):
		d.view.accent("counter",at,d.actor.direction_to(at),COUNTER,.36)
	Sound.fx("riposte",clampf((at.x-d.actor.x)/160.0,-1,1))


func defeat(d,m:Dictionary,at:Vector2) -> void:
	if m.kind=="boss":return
	streak+=1
	left=GRACE
	if streak<2:return
	if streak==2:
		d.hud.combo_notice("二连击破",COUNTER)
		return
	# Fuel never exceeds the installed pack. A full pack cannot bank a bonus.
	streak=0
	left=0
	var before:float=d.jet_fuel
	d.jet_fuel=minf(d.JET_CAPACITY,before+REFILL)
	var restored:bool=d.jet_fuel>before
	d.hud.combo_notice("三连破 · 回能" if restored else "三连击破",FINISH)
	if d.view.has_method("accent"):
		d.view.accent("finish",at,d.actor.direction_to(at),FINISH,.54)
		if restored:d.view.ring(d.actor,FINISH,17,.29)
	Sound.fx("trinity",clampf((at.x-d.actor.x)/160.0,-1,1))
