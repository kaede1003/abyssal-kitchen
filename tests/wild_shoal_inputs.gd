extends RefCounted
## Treat the rear fish as the pacing target. Photo-negative shoals need a
## swimmer behind them, while glimmers follow a lamp held out in front.
const DT:=1./60


static func _tap(d,key:Key)->void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=key
	d._unhandled_input(e)


static func _to(d,goal:Vector2,wall:=Vector2.INF)->void:
	# A knockback can carry us above a sill. Clear that face before
	# swimming on, even though the pilot alone can pass over it.
	if wall.is_finite() and (wall.x-d.actor.x)*(goal.x-d.actor.x)<=0.:goal=wall
	var delta:Vector2=goal-d.actor
	var dir:=signi(roundi(delta.x)) if absf(delta.x)>5. else 0
	var cut:=Vector2(dir,0)
	if wall.is_finite() and d.actor.distance_to(wall)<33.:cut=d.actor.direction_to(wall)
	if delta.y< -8.:
		if absf(d.actor.x-goal.x)<9. or (d.jet_fuel<.15 and not d.grounded):
			d.advance(DT,0,false,true)
			return
		if d.grounded:_tap(d,KEY_SPACE)
		elif d.vel.y> -78.:d.jet_held=true
		if dir:cut=Vector2(dir,-1).normalized()
	var down:bool=delta.y>5. and d.wet()
	if down and (not dir or delta.y>21.):
		dir=0
		cut=Vector2.DOWN
	d.advance(DT,dir,down,false,cut)


static func _follow(d,rig)->void:
	var rear:float=rig.length_px()
	for fish in rig.task.swimmers:rear=minf(rear,fish[0])
	var far:float=rig.length_px()
	var aim:=clampf(rear+(-17. if rig.site.variant==rig.SURF else 37.),0.,far)
	var p:Vector2=rig.source()+rig.axis()*aim
	if rig.task.phase==rig.DIVE:
		var dy:float=p.y-d.actor.y
		if dy< -6. or (dy<10. and d.vel.y>89.):
			d.advance(DT,0,false,true)
		else:
			var down:bool=d.wet() and dy>3.
			d.advance(DT,0,down,false,Vector2.DOWN if down else Vector2.ZERO)
		return
	_to(d,p,rig.blocked(d,rig.task.side))


static func step(d,site:Dictionary)->void:
	d.jet_held=false
	var rig=d.wilds.parts[site.index]
	if not rig.live():
		d.advance(DT)
		return
	var t:Dictionary=rig.task
	if t.phase==rig.HARBOUR:
		if not rig.near(d,rig.anchor,25.):
			_to(d,rig.anchor)
			return
		var look:=1 if site.get("pick",0) else -1
		if d.facing==look:_tap(d,KEY_E)
		d.advance(DT,look)
		return
	if t.hunter>0:
		if Game.s.weapon!="pulse":_tap(d,KEY_Q)
		if d.projectiles.modes.has("pulse"):_tap(d,KEY_V)
		d.advance(DT,0,false,false,Vector2.ZERO,d.actor.direction_to(rig.hunter_at()))
		return
	if not t.swimmers.is_empty():
		_follow(d,rig)
		return
	if t.phase==rig.MERGE:
		if rig.near(d,rig.fork(),8.):
			_tap(d,KEY_L)
			d.advance(DT)
		else:_to(d,rig.fork())
		return
	var offset:Vector2=d.actor-rig.fork()
	if absf(offset.x)<12. and offset.y>(-2. if d.climbing else 1.35):
		d.advance(DT,0,false,true)
		return
	var side:=-1 if not rig.home(-1) else 1
	var goal:Vector2=rig.nest(side)
	var barrier:Vector2=rig.blocked(d,side)
	if barrier.is_finite():goal=barrier
	if rig.near(d,goal,10.) and not barrier.is_finite():
		_tap(d,KEY_L)
		d.advance(DT)
		return
	_to(d,goal,barrier)
