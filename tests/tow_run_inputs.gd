extends RefCounted
## Only a steer, reel, drill, jump or contextual key per fixed physics tick.
const DT:=1./60.


static func _tap(d,key:Key)->void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=key
	d._unhandled_input(e)


static func _shaft(d,p:Vector2)->void:
	var delta:Vector2=p-d.actor
	if absf(delta.x)>6.:
		d.advance(DT,signi(roundi(delta.x)),false,false,Vector2(signf(delta.x),0))
	elif delta.y < -8.:d.advance(DT,0,false,true)
	else:d.advance(DT,0,true,false,Vector2.DOWN)


static func _cross(d,rig,side:int,goal:Vector2)->void:
	var delta:Vector2=goal-d.actor
	var dir:=signi(roundi(delta.x)) if absf(delta.x)>4. else 0
	var rock:Vector2=rig.blocked(d,side)
	var drill:=Vector2(dir,0)
	if rock.is_finite() and d.actor.distance_to(rock)<33.:drill=d.actor.direction_to(rock)
	if delta.y < -6.:
		if d.grounded:_tap(d,KEY_SPACE)
		elif d.vel.y> -65.:d.jet_held=true
		if absf(delta.x)<=11.:drill=Vector2.UP
		if not dir and d.jet_fuel<=.03:
			d.advance(DT,0,false,true)
			return
	elif dir and absf(delta.y)>11.:drill=Vector2(dir,signf(delta.y)).normalized()
	# A flooded dock can float the pilot several metres above the
	# bridge. Swim down while keeping the cutter on the cargo lane.
	var descend:bool=delta.y>5. and d.wet()
	if descend and (not dir or delta.y>22.):
		dir=0
		drill=Vector2.DOWN
	d.advance(DT,dir,descend,false,drill)


static func step(d,site:Dictionary,choice:=0)->void:
	d.jet_held=false
	if d.convoy.stage!=1 or not d.convoy.part or d.convoy.part.task.is_empty():
		d.advance(DT)
		return
	var rig=d.convoy.part
	var task:Dictionary=rig.task
	var side:=1 if choice else -1
	if task.phase==rig.HOIST:
		if task.hold:
			if rig.near(d,rig.load_at()):
				_tap(d,KEY_L if site.cargo else KEY_E)
				d.advance(DT)
			else:_shaft(d,rig.load_at())
			return
		var gap:float=rig.load_at().y-d.actor.y
		var reel:bool=gap<(51. if rig.whale() else 38.) and d.actor.y>rig.pulley().y-22.
		d.advance(DT,0,false,reel)
		return
	if task.phase==rig.CROSS:
		var pos:Vector2=rig.dock(side)
		if task.hold and not rig.whale():
			if rig.near(d,rig.load_at()):
				_tap(d,KEY_E)
				d.advance(DT)
			else:_cross(d,rig,side,rig.load_at())
			return
		if rig.near(d,pos,19.) and not rig.blocked(d,side).is_finite():
			if rig.whale() and task.call!=side:_tap(d,KEY_L)
			if rig.moored(side):
				_tap(d,KEY_E)
				d.advance(DT)
				return
		_cross(d,rig,side,pos)
		return
	var x:float=rig.anchor.x-d.actor.x
	if absf(x)>5.:
		_cross(d,rig,side,rig.pulley())
	elif rig.near(d,rig.anchor,15.):
		_tap(d,KEY_E)
		d.advance(DT)
	else:_shaft(d,rig.anchor)
