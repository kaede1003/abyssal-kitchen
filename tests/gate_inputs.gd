extends RefCounted
## Continuous maps only. Shift between two heights using the real winch
## and gravity. A telegraphed attack interrupts the crossing. The pilot
## sees the same charge lines, oxygen, HP and shield light as the player.
const LIMIT:=80*60*60


static func _distance(p:Vector2,a:Vector2,b:Vector2)->float:
	if a.distance_squared_to(b)<.01:return p.distance_to(a)
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))


static func _lane(m:Dictionary,center:Vector2,at:Vector2)->Vector2:
	# Pick a clear position while the mask is charging. Delay lines remain
	# active until spent. Moving above the horizontal bands often suffices,
	# falling to the other side of a targeted column needs horizontal input.
	var target:=Vector2(0,0)
	var best:=-INF
	# Drips and magnetic bolts can cover all three centre columns at
	# once. Consider the gaps between the marked columns as well.
	var widths:=[-53.,0.,53.]
	if m.pattern in ["drip","pole"]:widths.append_array([-80.,-26.,26.,80.])
	for y in [-99.,-35.,-68.]:
		for x in widths:
			var p:=center+Vector2(x,y)
			var margin:=48.
			for i in m.lanes.size():
				if m.fired&(1<<i):continue
				var line:Dictionary=m.lanes[i]
				margin=minf(margin,_distance(p,Vector2(line.x,line.y),Vector2(line.u,line.v))-line.r)
			var score:=minf(margin,16.)-at.distance_to(p)*.048
			if score>best:
				target=p
				best=score
	return target


static func run(d,dt:float,m:Dictionary)->void:
	var center:Vector2=d.center_of(d.cave.vault)+Vector2(0,10)
	var at:Vector2=d.actor
	var height:=center.y-at.y
	var offset:=at.x-center.x
	var reel:bool=height<31. or (height<98. and d.climbing)
	var steer:=-signi(roundi(offset)) if absf(offset)>23. else 0
	var target:Vector2=Vector2.INF
	if m.state=="resonance":
		target=center+Vector2(0,-108 if center.y-m.mark_y<65. else -20)
	elif m.state in ["charge","strike"]:
		if m.get("roving",false):
			# Both the laser and the burrow target a locked lane. Don't
			# drop through it until the attacking head has passed the shaft.
			var incoming:bool=m.state=="charge" or m.pattern in ["laser","fault"] or (m.p.x-at.x)*m.heading<34.
			if incoming:target=center+Vector2(0,-107 if center.y-m.target.y<65. else -20)
		elif m.has("lanes") and not m.lanes.is_empty():
			target=_lane(m,center,at)
	if is_finite(target.y):
		steer=signi(roundi(target.x-at.x)) if absf(target.x-at.x)>8. else 0
		reel=at.y>target.y+2. or (at.y>target.y-6. and d.vel.y>55.)
	# Leave a pressure warning early, even when holding an advantageous
	# firing angle. Releasing the winch grants horizontal control again.
	if m.get("press_age",0.)>1.86:
		reel=center.y-m.press_y<64.
		steer=-1 if m.press_x>center.x else 1
	if height>121.:reel=false
	if height<17. or d.fall_distance>78. and d.vel.y>133.:reel=true
	d.jet_held=false
	if d.reflector.ready(d) and m.timer<=.47:
		var event:=InputEventKey.new()
		event.keycode=KEY_E
		event.pressed=true
		d._unhandled_input(event)
	# Reel without firing unless the pilot sees a target.
	var shot:=Vector2.ZERO
	if d.strike_cooldown<=dt and m.state!="resonance":
		shot=d.fauna.assist(Vector2.ZERO)
	# Down alone auto-drills. Holding K instead keeps the floor intact.
	if not reel and shot.is_zero_approx():
		shot=d.fauna.assist(Vector2(d.facing,0)) if d.strike_cooldown<=dt else Vector2(d.facing,0)
	d.advance(dt,steer,not reel,reel,Vector2.ZERO,shot,not shot.is_zero_approx())
