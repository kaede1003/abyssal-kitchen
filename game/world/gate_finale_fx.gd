extends RefCounted
## All motion is sampled at the death event's actual age. The two passes
## bracket the articulated body, behind the avatar and the foreground HUD.
const Garden=preload("res://game/world/gate_finale_garden.gd")
const Sea=preload("res://game/world/gate_finale_tides.gd")
const Stars=preload("res://game/world/gate_finale_sky.gd")
const Stone=preload("res://game/world/gate_finale_stone.gd")


static func paint(c:CanvasItem,n:int,p:Vector2,u:float,e:Dictionary,front:bool)->void:
	var t:=clampf(u/e.burst,0.,1.)
	var s:=clampf((u-e.burst)/(1.-e.burst),0.,1.)
	var a:=smoothstep(.02,.26,t)*(1.-smoothstep(.59,1.,s))
	if a<.008:return
	var ground:=Vector2(e.origin.x,e.ground)
	var origin:Vector2=e.origin
	# Keep the wake anchored as a carcass erodes or drops out of view.
	var q:=p.lerp(origin,smoothstep(.0,.72,s)*.62)
	match n:
		1:Garden.lamps(c,q,ground,t,s,a,front)
		2:Stone.strata(c,q,ground,t,s,a,front)
		3:Stone.sandglass(c,q,ground,t,s,a,front)
		4:Garden.orchard(c,q,ground,t,s,a,front)
		5:Sea.grotto(c,q,ground,t,s,a,front)
		6:Sea.breakers(c,q,ground,t,s,a,front)
		7:Garden.sails(c,q,ground,t,s,a,front)
		8:Stars.antlers(c,q,ground,t,s,a,front)
		9:Sea.harbour(c,q,ground,t,s,a,front)
		10:Garden.chorus(c,q,t,s,a,front)
		11:Stars.eclipse(c,q,t,s,a,front)
		12:Sea.passage(c,q,ground,t,s,a,front)
		13:Stars.thunder(c,q,ground,t,s,a,front)
		14:Stone.fault(c,q,ground,t,s,a,front)
		15:Stone.furnace(c,q,ground,t,s,a,front)
		16:Stars.clockwork(c,q,t,s,a,front)
