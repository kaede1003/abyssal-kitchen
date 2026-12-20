extends RefCounted
## Pilot reads the same tracked markers as the rendering layer. No aiming
## through cover, time fast-forwarding or forced exposure of the weak point.
const DT:=1./60.


static func step(d,site:Dictionary)->void:
	var h=d.reef.parts[3]
	if not h.active() or h.cinema():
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
			# Do not camp at the socket. Sweep the pilot across the claw
			# between thrusts, then get back to the cable before the dash.
			var lane:float=m.span-37. if blade else m.span*.33
			var swing:=18. if int(m.clock/1.87)%2==0 else -18.
			walk=clampf(lane+swing,5.,m.span-4.)
			if not blade or d.actor.distance_to(h.weak())<39.:shoot=d.actor.direction_to(h.weak())
		"charge":
			# On a reverse tide, avoid floating so high that the submerged
			# down-thruster cannot clear the follow-up wave in time.
			lift=y> -41.
			dive=y< -47.
		"ebb":
			walk=30.
		"siege":
			var p:Dictionary=m.pattern
			var weak:Vector2=h.weak()
			# Read the announced safe area. While the tracking reticle is
			# still following us, keep our current line of sight.
			walk=p.slot if p.locked else x
			if p.form=="surge":
				walk=0.
				lift=y> -41.
				dive=y< -47.
			elif blade and h.exposed() and y> -6. and m.duration-m.clock>.72+absf(walk-x)/40.:
				walk=clampf((weak.x-cx)*m.side+6.,3.,m.span-4.)
			if not blade or d.actor.distance_to(weak)<39.:shoot=d.actor.direction_to(weak)
		"split":
			var released:bool=site.get("pick",0)==0
			var goal:Vector2=h.latch() if released else h.weak()
			walk=(goal.x-cx)*m.side-16.
			if m.clock>.57 and d.actor.distance_to(goal)<26.:
				if released:cut=d.actor.direction_to(goal)
				elif d.strike_cooldown<=0.:shoot=d.actor.direction_to(goal)
	if y< -6.:walk=0.
	# Reel all the way back onto the ledge before trying to run sideways.
	if y>.01:
		walk=0.
		lift=true
	var steer:=signi(roundi((walk-x)*m.side)) if absf(walk-x)>3 else 0
	d.advance(DT,steer,dive and not lift,lift,cut,shoot)
