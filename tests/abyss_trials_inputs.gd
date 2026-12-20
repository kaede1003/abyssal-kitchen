extends RefCounted
## Deterministic controls for the four winch sites. Calls no progress,
## reward or terrain mutation API. The campaign runner can sample each tick.
const DT:=1./60.


static func _key(d,code:Key)->void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	d._unhandled_input(event)


static func _side_step(d)->void:
	var rig=d.trials
	var spot:Vector2=rig.marker()
	var delta:Vector2=spot-d.actor
	var left:float=d.actor.x-rig.anchor.x
	var side:float=spot.x-rig.anchor.x
	d.jet_held=false
	if rig.current.id=="whale" and rig.task.dim!=rig.dark():_key(d,KEY_L)
	if rig._in_range(d,spot,26.) and not rig.task.armed:
		_key(d,KEY_E)
		d.advance(DT)
		return
	if rig.task.armed and rig._in_range(d,spot,d.weapon_stats().reach):
		d.advance(DT,0,false,false,Vector2.ZERO,delta.normalized())
		return
	if (side*left<0 and absf(left)>7.) or (absf(left)<8. and delta.y< -8.):
		d.advance(DT,0,false,true)
		return
	if absf(left)<8. and delta.y>12.:
		d.advance(DT,0,true)
		return
	var steer:=signi(roundi(delta.x)) if absf(delta.x)>6 else 0
	var direction:=Vector2(steer,0)
	if delta.y< -5:
		if d.grounded and delta.y< -28. and d.jet_fuel<.82:
			d.advance(DT,0,false,false,Vector2.UP)
			return
		if d.grounded and delta.y< -14.:
			if d.find_tile(Vector2.UP)==d.NONE:_key(d,KEY_SPACE)
		elif d.vel.y> -minf(128.,sqrt(-560.*delta.y)) and d.jet_fuel>0:d.jet_held=true
		elif d.jet_fuel<=0 and delta.y< -95.:
			d.advance(DT,0,false,true)
			return
	if absf(delta.y)>19.:
		direction=Vector2(0,signf(delta.y))
	elif absf(delta.y)>2. and d.find_tile(direction)==d.NONE:
		direction=Vector2(steer,-.75 if delta.y>0 else .75).normalized()
	d.advance(DT,steer,delta.y>10.,false,direction)


static func step(d,item:Dictionary)->void:
	var rig=d.trials
	if not rig.active() or d.hp<=0:return
	if rig.outlying():
		_side_step(d)
		return
	var task:Dictionary=rig.task
	var p:Vector2=rig.marker()
	var delta:Vector2=p-d.actor
	var steer:=0
	var reel:=delta.y< -12.
	var down:=delta.y>15.
	var shot:=Vector2.ZERO
	var mine:=Vector2.ZERO
	if absf(delta.x)>9:steer=signi(roundi(delta.x))
	match item.id:
		"bellows":
			match task.stage:
				0:
					reel=delta.y<12
					down=not reel
				2:
					reel=d.jet_fuel<=0 and delta.y< -12.
					down=delta.y>17.
					if not reel and not down:d.jet_tap()
				_:
					down=delta.y>= -15
					reel=not down
		"skiff":
			if delta.length()<=18 and d.strike_cooldown<=0:
				shot=d.actor.direction_to(rig.mine())
		"seam":
			if delta.length()<15:
				reel=false
				down=false
				mine=Vector2(rig.side(),0)
			elif delta.y< -14 and absf(delta.x)>9:
				d.jet_tap()
				reel=false
		"whale":
			if task.dim!=rig.dark():_key(d,KEY_L)
			reel=true
			down=false
	d.advance(DT,steer,down,reel,mine,shot)
