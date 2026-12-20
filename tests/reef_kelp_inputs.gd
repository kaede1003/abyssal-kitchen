extends RefCounted
## Follow the physical lane. A wet boot may need to duck under the lip
## of the next tile; clear that edge instead of blindly holding right.
const DT:=1./60.
const InputRig=preload("res://tests/tide_chapter_inputs.gd")


static func _walk(d,v,want:float)->void:
	var target:Vector2=v.point(want)
	var diff:Vector2=target-d.actor
	var steer:=signi(roundi(diff.x)) if absf(diff.x)>4. else 0
	var aim:=Vector2(steer,clampf(.035*diff.y,-.3,.3)).normalized()
	var lip:Vector2i=d.tile_at(d.actor+Vector2(steer*6.,0))
	if d.cave.solid(lip.x,v.site.y):
		aim=d.actor.direction_to(d.center_of(Vector2i(lip.x,v.site.y)))
	elif steer and absf(diff.y)>10.:
		aim=Vector2(steer,signf(diff.y)).normalized()
	if diff.y< -7.:
		if absf(v.offset(d.actor))<6.:
			d.advance(DT,0,false,true)
			return
		if d.grounded:InputRig.key(d,KEY_SPACE)
		elif d.vel.y> -82. and d.jet_fuel>0.:d.jet_held=true
		if diff.y< -23.:aim=Vector2.UP
	if diff.y>23.:aim=Vector2.DOWN
	var down:=diff.y>(.26 if d.wet() else 16.)
	if d.wet() and steer and absf(diff.y)<10. and is_zero_approx(d.vel.x) and not d.rope.fits(d.actor+Vector2(.2*steer,0)):
		var ledge:=Vector2i(lip.x,v.site.y)
		if not d.cave.solid(ledge.x,ledge.y):
			ledge.y-=signi(roundi(diff.y))
			aim=d.actor.direction_to(d.center_of(ledge))
	d.advance(DT,steer,down,false,aim)


static func step(d,site:Dictionary)->void:
	d.jet_held=false
	var v=d.reef.parts[site.index]
	if not v.active():
		d.advance(DT)
		return
	var t:Dictionary=v.task
	var pick:int=site.get("pick",0)
	var farm:float=v.crop(pick)
	if t.net!=pick:
		if v.near(d,v.point(farm),19.):
			InputRig.key(d,KEY_E)
			d.advance(DT)
		else:_walk(d,v,farm)
		return
	if t.phase==v.SURVEY:
		if v.near(d,v.snail(),30.) and not v.blocked(d).is_finite():
			d.advance(DT,0,false,false,d.actor.direction_to(v.snail()))
		else:_walk(d,v,v.span())
		return
	if t.phase==v.GRAZE:
		if site.variant==1 and t.speed==0.:
			if v.near(d,v.snail(),30.):
				d.advance(DT,0,false,false,Vector2.ZERO,d.actor.direction_to(v.snail()))
			else:_walk(d,v,t.pos)
			return
		if not site.variant and not t.curl and absf(v.stopping_point()-farm)<9. and v.near(d,v.snail(),64.):
			InputRig.key(d,KEY_L)
		_walk(d,v,farm)
		return
	if t.phase==v.PENNED:
		if not v.near(d,v.snail(),21.):_walk(d,v,farm)
		elif pick==0:
			InputRig.key(d,KEY_E)
			d.advance(DT)
		else:d.advance(DT,0,false,false,d.actor.direction_to(v.snail()))
		return
	if pick and v.near(d,v.anchor,23.):
		InputRig.key(d,KEY_E)
		d.advance(DT)
	elif not pick and absf(v.offset(d.actor))<6.:
		if d.actor.y<v.pool().y:d.advance(DT,0,true)
		else:d.advance(DT,0,false,true)
	else:_walk(d,v,0.)
