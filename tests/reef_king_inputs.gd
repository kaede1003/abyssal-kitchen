extends RefCounted
## Pilot reads the same tracked markers as the rendering layer. No aiming
## through cover, time fast-forwarding or forced exposure of the weak point.
const DT:=1./60.


static func step(d,site:Dictionary)->void:
	var h=d.reef.parts[3]
	if not h.active():
		d.advance(DT)
		return
	var m:Dictionary=h.task
	var cx:float=h.root_pos().x
	var x:float=(d.actor.x-cx)*m.side
	var y:float=d.actor.y-h.root_pos().y
	var walk:=0.
	var shoot:=Vector2.ZERO
	var cut:=Vector2.ZERO
	var lift:=false
	var dive:=y< -1.8
	var blade:bool=Game.s.weapon=="blade"
	match m.phase:
		"channel":
			walk=m.span-5.
			if absf(y)<7.:cut=Vector2(m.side,0)
		"orb":
			lift=y> -60.
			dive=not lift
		"escort":
			walk=m.span*.38
		"bell":
			if m.bell==0:
				if blade:lift=y> -36.
				dive=false
			elif blade:walk=m.span-43.
			if not blade or d.actor.distance_to(h.beacon())<36:shoot=d.actor.direction_to(h.beacon())
		"pin":
			walk=maxf(3.,(h.weak().x-cx)*m.side-20.) if blade else 10.
			if not blade or d.actor.distance_to(h.weak())<37:shoot=d.actor.direction_to(h.weak())
		"charge":
			# On a reverse tide, avoid floating so high that the submerged
			# down-thruster cannot clear the follow-up wave in time.
			lift=y>(-41. if site.variant==1 else -54.)
			dive=site.variant==1 and y< -47.
		"ebb":
			walk=30.
		"siege":
			walk=m.span-11. if m.lock_x*m.side<m.span*.5 else 7.
			if blade and h.exposed() and m.clock<.46:walk=clampf((h.weak().x-cx)*m.side+7.,3.,m.span)
			if not blade or d.actor.distance_to(h.weak())<38.:shoot=d.actor.direction_to(h.weak())
		"split":
			var released:bool=site.get("pick",0)==0
			var goal:Vector2=h.latch() if released else h.weak()
			walk=(goal.x-cx)*m.side-16.
			if m.clock>.57 and d.actor.distance_to(goal)<26.:
				if released:cut=d.actor.direction_to(goal)
				elif d.strike_cooldown<=0.:shoot=d.actor.direction_to(goal)
	if y< -6.:walk=0.
	if y>2.:
		walk=0.
		lift=true
	var steer:=signi(roundi((walk-x)*m.side)) if absf(walk-x)>3 else 0
	d.advance(DT,steer,dive and not lift,lift,cut,shoot)
