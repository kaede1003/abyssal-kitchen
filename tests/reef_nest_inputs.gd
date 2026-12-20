extends RefCounted
## Aim at an actual visible member of the swarm. A pilot can stop at any
## time and descend past this station without shooting or activating it.
static func step(d,_site:Dictionary)->void:
	var nest=d.reef.parts[4]
	var task:Dictionary=nest.task
	var distance:Vector2=nest.anchor-d.actor
	var shot:=Vector2.ZERO
	var drill:=Vector2.ZERO
	if task.is_empty() or task.cut>=1.:
		if distance.length()<24.:
			var e:=InputEventKey.new()
			e.keycode=KEY_E
			e.pressed=true
			d._unhandled_input(e)
	elif nest.pod_ready():
		distance=nest.pod()-d.actor
		if distance.length()<17.:drill=nest.pod_direction()
	elif nest._cleared()==31:drill=Vector2.UP
	else:
		var nearest:=INF
		for body in d.fauna.mobs:
			if not body.has("reef_bat") or not d.fauna._target_visible(body,body.p):continue
			var gap:float=d.actor.distance_to(body.p)
			if gap>=nearest:continue
			nearest=gap
			shot=d.actor.direction_to(body.p)
		if shot.is_zero_approx():drill=Vector2.UP
	var steer:=signi(roundi(distance.x)) if absf(distance.x)>5 else 0
	d.advance(1./60.,steer,distance.y>6.,distance.y< -10. and drill.is_zero_approx(),drill,shot)
