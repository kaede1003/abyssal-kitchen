extends RefCounted
## A reproducible, input-only combat pilot. The tests and the movie use
## the same steering. No teleport, artificial protection or damage edits.
static func run(d, dt: float, supplies := true) -> void:
	if supplies and d.hp<=d.hp_max*0.49 and Game.s.consumables.med>0:
		d.use_supply("med")
	if supplies and d.oxygen<21 and Game.s.consumables.air>0:
		d.use_supply("air")
	var m: Dictionary = d.fauna.guardian
	var steer := 0
	var wind := false
	var sink := false
	var hold := false
	var actor:Vector2=d.actor
	var center:Vector2=d.center_of(d.cave.vault)+Vector2(0,10)
	var height:=center.y-actor.y
	var melee: bool = Game.s.weapon=="blade"
	var attacking := not m.is_empty()
	if attacking:
		var to := Vector2.ZERO
		var shortest:=INF
		for part in d.fauna._preferred_targets(m,not melee):
			var delta:=Vector2(part.x,part.y)-actor
			if delta.length()-part.z<shortest:
				shortest=delta.length()-part.z
				to=delta
		var close: bool=shortest<=d.weapon_stats().reach-3
		if m.state=="resonance":
			var mark:=Vector2(m.mark_x,m.mark_y)
			var gap:=mark.distance_to(actor)
			if gap<43:
				if mark.y>center.y-92:
					wind=true
				else:
					sink=true
					steer=1 if actor.x<=center.x else -1
			else: hold=true
			attacking=false
		elif melee:
			if shortest>25:
				if absf(to.x)>12:
					steer=signi(roundi(to.x))
				if to.y < -24 and height<113:
					wind=true
				elif to.y>25 and height>24:
					sink=true
				else: hold=true
			else: hold=true
			if m.state=="charge" and m.pattern=="quake" and not close:
				wind=height<84
				hold=not wind
				sink=false
			attacking=close
		else:
			if m.state=="charge" and m.pattern=="quake":
				wind=height<81
				hold=not wind
			elif m.state=="charge" and m.pattern=="laser":
				var nearest:=Geometry2D.get_closest_point_to_segment(actor,m.p,m.target)
				if actor.distance_to(nearest)<23:
					wind=height<95
					sink=not wind
				else: hold=true
			elif height>110:
				sink=true
			elif height<46: wind=true
			else: hold=true
			if not wind and not sink:
				steer=signi(roundi(center.x-actor.x)) if absf(center.x-actor.x)>29 else 0
				if not close:
					steer=signi(roundi(to.x)) if shortest<INF else (1 if actor.x<center.x else -1)
			if d.exposure=="lava" and height<115:
				wind=true
				hold=false
				sink=false
	if hold and not d.suspended and not wind and not sink:
		d.toggle_hover()
	if not hold and d.suspended and not wind and not sink:
		d.toggle_hover()
	var aim:Vector2=d.fauna.assist(Vector2(d.facing,0)) if attacking else Vector2.ZERO
	d.advance(dt,steer,sink,wind,Vector2.ZERO,aim,attacking)
