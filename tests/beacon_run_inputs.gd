extends RefCounted
## One tick of ordinary controls. Steering around a submerged corner and
## pressing a switch use the same keys as the two deep M8 expeditions.
const Pilot=preload("res://tests/vault_chapter_inputs.gd")
const DT:=1./60.


static func along_shaft(d,goal:Vector2)->void:
	if absf(d.actor.x-goal.x)>5.:
		Pilot.walk(d,Vector2(goal.x,d.actor.y))
	elif d.actor.y>goal.y+5.:d.advance(DT,0,false,true)
	else:d.advance(DT,0,true,false,Vector2.DOWN)


static func pier(d,b,target:Vector2)->void:
	if b.chart() and d.actor.y>target.y+1.2 and absf(d.actor.x-b.anchor.x)<9.:
		d.advance(DT,0,false,true)
	elif d.actor.y>target.y+6. and d.wet():
		d.jet_held=d.vel.y> -86.
		Pilot.walk(d,target)
	else:Pilot.walk(d,target)


static func switchback(d,b,target:Vector2)->void:
	var x:float=target.x-d.actor.x
	if absf(x)>4.75:
		Pilot.walk(d,Vector2(target.x,d.actor.y))
		return
	if b.chart():
		d.advance(DT,0,true,false,Vector2.DOWN)
	else:
		d.jet_held=not d.wet() and d.vel.y> -95.
		if d.grounded and d.jet_fuel<.05:Pilot.press(d,KEY_SPACE)
		d.advance(DT,0,false,false,Vector2.UP)


static func step(d,_site:Dictionary,choice:=0)->void:
	d.jet_held=false
	var b=d.convoy.part
	if d.convoy.stage!=0 or not b.running():
		d.advance(DT)
		return
	var a:Vector2=b.pivot(b.chart())
	var end:Vector2=b.pivot(not b.chart())
	if not b.task.bend:
		if b.near(d,a) and not b.first_block(d).is_finite():
			Pilot.press(d)
			d.advance(DT)
		else:pier(d,b,a)
		return
	if not b.task.lock:
		if not b.near(d,end,17.) or b.first_block(d).is_finite():
			switchback(d,b,end)
		elif b.chart():
			d.advance(DT,0,false,false,Vector2.LEFT*signi(b.task.arm))
		else:
			var aim:Vector2=d.actor.direction_to(a)
			if not d.weapon_stats().ranged or d.strike_cooldown>0.:
				d.advance(DT,0,false,false,Vector2.DOWN)
			else:d.advance(DT,0,false,false,Vector2.ZERO,aim)
		return
	var station:Vector2=b.shaft(choice==1)
	if absf(d.actor.x-station.x)>6.:
		Pilot.walk(d,b.shaft(not b.chart()))
	elif b.near(d,station,14.) and b.ready(d):
		Pilot.press(d)
		d.advance(DT)
	else:along_shaft(d,station)
