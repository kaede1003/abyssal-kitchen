extends RefCounted
## Control the winch and fire along the pilot's real sight line. The caller
## handles disembarking and, if needed, using a medical kit.
const DT:=1./60.


static func step(d,_site:Dictionary,choice:=0,error:=0.)->void:
	var leg=d.convoy.part
	if not leg or not leg.active():
		d.advance(DT)
		return
	var state:Dictionary=leg.task
	var rise:float=d.actor.y-leg.anchor.y
	var steer:=signi(roundi(leg.anchor.x-d.actor.x)) if absf(d.actor.x-leg.anchor.x)>3. else 0
	var lift:=false
	var down:=false
	var shot:=Vector2.ZERO
	match state.phase:
		"watch":
			# A heavy pod has to capture lightning in its near field. The
			# whale sings only when intercepted in the far field.
			down=rise< -17.
			lift=rise>6.
			if leg.site.cargo==1 or state.assist or leg.fraction()>=.49:
				shot=d.actor.direction_to(leg.spike())
		"dive":
			if state.target> -46.:
				lift=rise> (-106. if choice==0 else -61.)
			else:
				down=rise< -17.
		"roll":
			lift=choice==0 and rise> -104.
			down=choice==1 and rise< -15.
			if state.clock>=.30:
				var aim:Vector2=leg.spot(choice)
				if (choice==0 and d.actor.y<aim.y-3.) or (choice==1 and d.actor.y>aim.y+3.):
					shot=d.actor.direction_to(aim)
	d.advance(DT,steer,down,lift,Vector2.ZERO,shot.rotated(error))
