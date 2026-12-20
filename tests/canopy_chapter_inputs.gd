extends RefCounted
## No teleports or terrain writes. The same frame callback is shared by
## the stand-alone winch tests and the fresh-save adventure pilot.
const DT:=1./60.


static func _press(d,code:Key)->void:
	var key:=InputEventKey.new()
	key.keycode=code
	key.pressed=true
	d._unhandled_input(key)


static func _walk(d,target:Vector2,spot:Vector2)->void:
	var delta:Vector2=target-d.actor
	var dir:int=signi(roundi(delta.x)) if absf(delta.x)>5 else 0
	var drill:=delta.normalized()
	if absf(delta.x)>30:drill=Vector2(dir,clampf(delta.y*.068,-1.,1.)).normalized()
	if spot.is_finite() and spot.distance_to(d.actor)<37.:
		drill=d.actor.direction_to(spot)
	elif absf(delta.x)<11 and absf(delta.y)>12:
		drill=Vector2(0,signf(delta.y))
	if delta.y< -9:
		# Swim against the current below the return prism. Reeling at
		# this point pulls back to the last lateral bend in the hose.
		if d.wet() and d.jet_fuel<.26:
			if d.vel.y> -50.:_press(d,KEY_SPACE)
		elif d.grounded and d.jet_fuel<.26:
			_press(d,KEY_SPACE)
		elif d.jet_fuel>.15 and d.vel.y> -minf(140.,sqrt(absf(delta.y)*480.)):d.jet_held=true
		elif absf(delta.x)<8 and d.jet_fuel<=.15 and d.vel.y>=0 and d.rope.bends.size()==1:
			d.advance(DT,0,false,true,drill)
			return
	if dir and absf(delta.y)<19 and d.find_tile(drill)==d.NONE:
		for height in [-1,1]:
			var other:=Vector2(dir,height*.93).normalized()
			if d.find_tile(other)!=d.NONE:
				drill=other
				break
	d.advance(DT,dir,delta.y>13,false,drill)


static func step(d,site:Dictionary,choice:=0)->void:
	d.jet_held=false
	var rig=d.saga.parts[site.index]
	if not rig.active() or d.hp<=0:
		d.advance(DT)
		return
	var t:Dictionary=rig.task
	var point:Vector2=rig.marker()
	var stop:Vector2=rig.light_stop(d)
	var delta:Vector2=point-d.actor
	if t.stage==1 and delta.y< (-.2 if site.index==2 else -8.):
		d.advance(DT,0,false,true)
		return
	if site.index==3 and t.phase:
		d.advance(DT,0,false,d.actor.y>rig.corner(1).y-48.)
		return
	if site.index==3 and t.stage==3:
		if Game.s.weapon!="pulse":_press(d,KEY_Q)
		if d.projectiles.modes.has("pulse"):_press(d,KEY_V)
		var nest:Vector2=rig.corner(2)
		var dist:float=d.actor.distance_to(nest)
		var shot:Vector2=d.actor.direction_to(nest)
		if rig.seen(d,nest) and d.fauna._visible(d.actor,nest) and dist<d.weapon_stats().reach and dist>absf(t.span)*14. and absf(delta.y)<15.:
			d.advance(DT,0,false,false,Vector2.ZERO,shot)
			return
		stop=rig.blocker(d,1)
	elif not stop.is_finite() and rig.near(d,point) and (delta.length()<(14 if t.stage<4 else 24) or d.jet_fuel<=.2):
		if site.index==2 and t.stage==2 and t.tint!=t.warm:_press(d,KEY_L)
		if t.stage==4 and t.tint!=choice:_press(d,KEY_L)
		_press(d,KEY_E)
		d.advance(DT)
		return
	if stop.is_finite() and delta.length()<28. and d.actor.distance_to(stop)>35.:
		point=stop
	if site.index==3 and t.stage==4:
		# A down input would drop through the calyx opened by the beetle.
		# Let the feet land and walk back over the already cleared gallery.
		var steer:=signi(roundi(delta.x)) if absf(delta.x)>5. else 0
		d.advance(DT,steer,false,delta.y < -18.)
		return
	_walk(d,point,stop)
