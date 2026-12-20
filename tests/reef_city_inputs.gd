extends RefCounted
## Real controls for the two workshop keys and the two archive routes.
const Pilot=preload("res://tests/vault_chapter_inputs.gd")
const DT:=1./60.


static func shaft(d,p:Vector2)->void:
	if absf(d.actor.x-p.x)>5.:
		Pilot.walk(d,Vector2(p.x,d.actor.y))
	elif d.actor.y>p.y+1.25:d.advance(DT,0,false,true)
	else:d.advance(DT,0,true,false,Vector2.DOWN)


static func walk(d,m,p:Vector2)->void:
	var dy:float=p.y-d.actor.y
	if absf(d.actor.x-m.anchor.x)<8. and (dy< -1.35 or dy>5.):
		shaft(d,Vector2(m.anchor.x,p.y))
		return
	if d.wet() and dy< -6.:d.jet_held=d.vel.y> -72.
	Pilot.walk(d,p)


static func activate(d,m,pick:int)->void:
	if m.task.gate==-1:
		var side:int=pick if m.dual() else int(m.site.kelp<0)
		var p:Vector2=m.keyhole(side)
		if not m.near(d,p,18.):
			walk(d,m,p)
			return
		if m.workshop(side)==0:
			Pilot.press(d,KEY_E if side==0 else KEY_L)
			d.advance(DT)
		elif side==0:d.advance(DT,0,false,false,Vector2.LEFT)
		elif d.weapon_stats().ranged and not d.weapon_stats().has("mode") and d.strike_cooldown<=0:
			d.advance(DT,0,false,false,Vector2.ZERO,d.actor.direction_to(p))
		else:d.advance(DT,0,false,false,Vector2.UP)
		return
	var target:Vector2=m.anchor if m.task.weight==1 else m.keyhole(m._spare())
	if m.near(d,target,12.):
		Pilot.press(d)
		d.advance(DT)
	else:walk(d,m,target)


static func step(d,site:Dictionary)->void:
	var m=d.reef.parts[site.index]
	var pick:int=site.get("pick",0)
	d.jet_held=false
	if not m.live():
		d.advance(DT)
	elif not m.charged():
		activate(d,m,pick)
	elif m.task.cargo>=0:
		if absf(d.actor.x-m.anchor.x)>5.:
			walk(d,m,m.axis(pick))
		elif m.near(d,m.anchor,13.):
			Pilot.press(d)
			d.advance(DT)
		else:shaft(d,m.anchor)
	elif not m.known(pick):
		var p:Vector2=m.mural(pick)
		if m.near(d,p,17.):
			Pilot.press(d)
			d.advance(DT)
		else:walk(d,m,p)
	else:
		var p:Vector2=m.true_vault(pick)
		if not m.near(d,p,14.):
			walk(d,m,p)
		elif m.breached(pick):
			Pilot.press(d)
			d.advance(DT)
		elif m.site.variant==0:
			d.jet_held=true
			d.advance(DT)
		else:d.advance(DT,0,false,false,Vector2.DOWN)
