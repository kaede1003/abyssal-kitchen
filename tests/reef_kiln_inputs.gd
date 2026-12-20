extends RefCounted
## One normal input frame at a time. Travel to the taller branch first
## to avoid hauling the pilot through the same layer twice.
const DT:=1./60


static func _press(d,key:Key)->void:
	var event:=InputEventKey.new()
	event.pressed=true
	event.keycode=key
	d._unhandled_input(event)


static func _walk(d,goal:Vector2,drilling:=true)->void:
	var delta:Vector2=goal-d.actor
	var dx:=signi(roundi(delta.x)) if absf(delta.x)>4. else 0
	var cut:=Vector2(dx,0) if drilling else Vector2.ZERO
	if absf(delta.y)>12. and drilling:cut=delta.normalized()
	var swim:bool=d.wet() and delta.y>6.
	if delta.y< -7.:
		if d.grounded or d.wet():_press(d,KEY_SPACE)
		elif d.vel.y> -58.:d.jet_held=true
	if swim and delta.y>20.:
		dx=0
		cut=Vector2.DOWN
	d.advance(DT,dx,swim,false,cut)


static func _position(d,rig,p:Vector2)->bool:
	var delta:Vector2=p-d.actor
	if absf(delta.y)<10.:return true
	if absf(delta.x)>6.:
		_walk(d,Vector2(p.x,d.actor.y))
	elif delta.y<0.:d.advance(DT,0,false,true)
	else:d.advance(DT,0,true,false,Vector2.DOWN)
	return false


static func _route(d,rig,i:int,wall:Vector2)->void:
	var turn:Vector2=rig.elbow(i)
	var nozzle:Vector2=rig.head(i)
	var dx:float=turn.x-d.actor.x
	var dy:float=turn.y-d.actor.y
	if absf(dy)>20. or dx*rig.span(i)>0.:
		if not _position(d,rig,turn):return
	if absf(dx)<8. and dy< -1.4:
		d.advance(DT,0,false,true)
		return
	if wall.is_finite():
		var cut:Vector2=d.actor.direction_to(wall)
		if d.actor.distance_to(wall)<27.:d.advance(DT,0,false,false,cut)
		else:_walk(d,wall)
		return
	if i==rig.HOT and rig.near(d,nozzle,28.):
		d.advance(DT,0,false,false,d.actor.direction_to(nozzle))
		return
	if i==rig.COLD and rig.near(d,nozzle,d.weapon_stats("pulse").reach-2.):
		if Game.s.weapon!="pulse":_press(d,KEY_Q)
		if d.projectiles.modes.has("pulse"):_press(d,KEY_V)
		if d.actor.distance_to(nozzle)>6.:
			d.advance(DT,0,false,false,Vector2.ZERO,d.actor.direction_to(nozzle))
		else:_walk(d,turn,false)
		return
	_walk(d,nozzle)


static func step(d,site:Dictionary)->void:
	d.jet_held=false
	var rig=d.reef.parts[site.index]
	if not rig.live() or d.hp<=0 or rig.task.flow>0.:
		d.advance(DT)
		return
	var t:Dictionary=rig.task
	for i in [site.variant,1-site.variant]:
		var wall:Vector2=rig.obstruction(d,i)
		if not rig.opened(i) or (wall.is_finite() and rig.level(i)<rig.length_px(i)):
			_route(d,rig,i,wall)
			return
	var here:Vector2=rig.anchor
	if not _position(d,rig,here):return
	if not rig.primed():
		d.advance(DT)
		return
	var pick:int=site.pick
	if absf(t.shape)>=1. and int(t.shape>0.)==pick and rig.workable() and rig.near(d,here):
		_press(d,KEY_L)
		d.advance(DT)
		return
	if t.variant:
		if t.heat<.55 or (rig.feeding(d) and t.heat<.68):
			_walk(d,rig.plate())
			return
		if rig.feeding(d) or absf(d.actor.x-here.x)>7.:
			_walk(d,here,false)
			return
	elif rig.near(d,here):
		if t.valve and t.heat>=.63 or not t.valve and t.heat<=.47:_press(d,KEY_E)
	else:
		_walk(d,here)
		return
	var shaping:bool=not rig.feeding(d) and rig.workable()
	var tool:=Vector2.RIGHT if pick==0 else Vector2.UP
	d.advance(DT,0,false,false,tool if shaping else Vector2.ZERO)
