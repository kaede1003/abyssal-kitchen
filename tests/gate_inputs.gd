extends RefCounted
## Continuous maps only. Shift between two heights using the real winch
## and gravity. A telegraphed attack interrupts the crossing. The pilot
## sees the same charge lines, oxygen, HP and shield light as the player.
const LIMIT:=80*60*60


## Short preview reels get a separate, input-only pilot. Its memory never
## enters a save or a replay. The endurance run below stays independent.
class Showcase:
	var side := 0
	var steps := 0
	var on_floor := 0
	var jumping := 0
	var jets := 0
	var closest := INF
	var farthest := -INF
	var wait := 0
	var burn := 0
	var blocked := 0
	var turns := 0
	var escorts := 0
	var swimmers := 0
	var cast := 0

	func _key(d, code:int) -> void:
		var press := InputEventKey.new()
		press.keycode = code
		press.pressed = true
		d._unhandled_input(press)

	func run(d, dt:float, m:Dictionary) -> void:
		var floor_at: Vector2 = d.center_of(d.cave.vault)+Vector2(0.,10.)
		var x: float = d.actor.x-floor_at.x
		var height: float = floor_at.y-d.actor.y
		var no := int(str(m.get("warden","B014")).substr(1))
		if side == 0: side = -1 if m.p.x>d.actor.x else 1
		steps += 1
		if m.has("hatch"): escorts += 1
		if d.wet(): swimmers += 1
		closest = minf(closest,x)
		farthest = maxf(farthest,x)
		wait = maxi(0,wait-1)
		if d.grounded: on_floor += 1
		var charging: bool = m.state=="charge"
		var low := no in [2,3,6,7,9,12,14,15]
		var edge := 66.+float((no*11+turns*7)%31)
		var jammed: bool = absf(d.vel.x)<6. and not d.rope.fits(d.actor+Vector2(side*4.,0))
		blocked = blocked+1 if jammed else 0
		if side*x>=edge or blocked>=32:
			side *= -1
			turns += 1
			blocked = 0
		# Cross the projected lane once it locks, preserving the direction
		# of the leap through takeoff instead of correcting every tick.
		if charging and cast!=m.round:
			cast = m.round
			if m.get("escape",0)!=0 and absf(x)<52.:
				side = m.escape
			elif absf(x)>46.:
				side = -signi(roundi(x))
			elif no in [4,6] and absf(m.p.x-d.actor.x)>25.:
				side = signi(roundi(m.p.x-d.actor.x))
		if m.state=="resonance" and absf(x)<16.:
			side = 1 if m.mark_x<=floor_at.x else -1
		var about: bool = charging and m.timer<(.64 if low else .48) and m.timer>.16
		var hop: bool = blocked>=4 or about or (d.grounded and absf(x)>49. and turns%2==1)
		var lift: bool = m.state=="resonance" or d.exposure=="lava" or about or blocked>=8
		if hop and wait==0 and (d.grounded or d.wet()) and height<61.:
			_key(d,KEY_SPACE)
			jumping += 1
			wait = 56
		if lift and burn<=0 and height<(78. if d.wet() else 57.) and d.jet_fuel>.1:
			burn = 19 if low else 13
		if d.fall_distance>70 and d.vel.y>137. and height<59.: burn = 10
		d.jet_held = burn>0 and height<86. and d.jet_fuel>.001
		burn = maxi(0,burn-1)
		if d.jet_held: jets += 1
		if d.reflector.ready(d) and m.timer<=.41: _key(d,KEY_E)
		# Cast a short salvo of ion orbs in open air against the fliers.
		# Switch back before the first parry to commit the killing blow
		# with a direct shot, not a projectile left over from another cast.
		if no in [1,5,7,8,10,11,13,16] and steps in [22,107]: _key(d,KEY_V)
		var shot := Vector2.ZERO
		# Let the first signature wind-up read before attempting a counter.
		var hold: bool = charging and m.round==1 and no in [1,4,6,8,10,15] and m.timer>.37
		if not hold and m.state!="resonance" and d.strike_cooldown<=dt:
			shot = d.fauna.assist(Vector2.ZERO)
		var dive: bool = no in [6,9,12] and d.wet() and not lift and not d.jet_held and height>22. and m.state=="idle"
		if dive and d.strike_cooldown>dt: shot = d.aim
		d.advance(dt,side,dive,false,Vector2.ZERO,shot,not shot.is_zero_approx())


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
	if d.has_meta("showcase_pilot"):
		d.get_meta("showcase_pilot").run(d,dt,m)
		return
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
