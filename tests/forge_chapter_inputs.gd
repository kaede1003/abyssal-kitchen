extends RefCounted
## Ordinary winch and weapon inputs only. Shoot the actual moving socket.
const DT:=1./60

static func step(d,_site:Dictionary)->void:
	fight(d,false)


static func fight(d,high:bool)->void:
	var slot=d.fauna.dens
	if not slot.ringing():
		d.advance(DT)
		return
	var m:Dictionary=slot.active
	var dy:float=d.actor.y-m.home.y
	var steer:=signi(roundi(m.home.x-d.actor.x)) if absf(m.home.x-d.actor.x)>4 else 0
	var lift:=false
	var shot:=Vector2.ZERO
	var drill:=Vector2.ZERO
	if m.phase in ["wind","blast","echo"]:
		var lane:float=m.target.y-m.home.y
		var threshold:=38. if m.phase=="wind" else 68.
		lift=lane> -26 and dy>lane-threshold
	elif m.phase in ["stagger","heart"]:
		var at:Vector2=slot.socket(m,m.lock) if m.phase=="stagger" else m.p
		if m.phase=="heart":
			lift=high and dy> -33
			if m.hp<=d.weapon_stats().power and (dy< -19)!=high:
				d.advance(DT,steer,false,lift)
				return
		if d.fauna._target_visible(m,at):
			shot=d.actor.direction_to(at)
		elif not lift:drill=d.actor.direction_to(at)
	d.advance(DT,steer,false,lift,drill,shot)
