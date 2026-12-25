extends RefCounted
## A reproducible, input-only combat pilot. The tests and the movie use
## the same steering. No teleport, artificial protection or damage edits.
const Gate=preload("res://tests/gate_inputs.gd")


static func run(d, dt: float, supplies := true) -> void:
	if supplies and d.hp<=d.hp_max*0.49 and Game.s.consumables.med>0:
		d.use_supply("med")
	if supplies and d.oxygen<21 and Game.s.consumables.air>0:
		d.use_supply("air")
	var m: Dictionary = d.fauna.guardian
	if supplies and m.has("press_age") and Game.s.weapon=="pulse":
		Gate.run(d,dt,m)
		return
	var steer := 0
	var wind := false
	var sink := false
	var hold := false
	var actor:Vector2=d.actor
	var center:Vector2=d.center_of(d.cave.vault)+Vector2(0,10)
	var height:=center.y-actor.y
	var melee: bool = Game.s.weapon=="blade"
	var attacking := not m.is_empty()
	var to := Vector2.ZERO
	if attacking:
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
	if m.get("roving",false) and m.state!="resonance" and m.pattern=="bore":
		var lane:=Geometry2D.get_closest_point_to_segment(actor,Vector2(m.anchor_x,m.anchor_y),m.target)
		var incoming:bool=m.state=="charge" and m.timer<.42 or m.state=="strike" and m.p.distance_to(actor)>64
		steer=0
		wind=incoming and lane.y>actor.y-24 and absf(lane.y-actor.y)<57 and height<103
		sink=height>116 or not incoming and height>30
		hold=height>58 and incoming
		if melee and not wind and m.state!="strike" and not incoming:
			steer=signi(roundi(to.x)) if absf(to.x)>22 else 0
			wind=to.y< -15 and height<111
			sink=to.y>16
	# No invisible lock. Pulse the real winch to arrest a fall, then let
	# gravity pull the diver back down. Brake before a dangerous landing.
	d.jet_held=false
	if hold and not wind and not sink and d.vel.y>23 and height>20:wind=true
	if d.fall_distance>78.0 and d.vel.y>133:wind=true
	if d.exposure=="lava" and absf(actor.x-center.x)<50:
		d.set_meta("hot_shaft",true)
	if d.has_meta("hot_shaft"):
		# A magmatic stream can reach the entrance. Escape sideways; the
		# winch alone would pull straight into the same descending current.
		var offset:float=actor.x-center.x
		var bank:=59.0 if melee else -58.0
		if m.state=="resonance":
			wind=false
			hold=false
			sink=false
			steer=-1 if m.mark_x>center.x-37 else 1
		elif m.get("roving",false):
			wind=false
			if d.exposure=="lava" or height<53:
				d.jet_held=d.jet_fuel>.15
				if not d.jet_held:wind=true
				sink=false
			elif height>91:
				d.jet_held=false
				sink=true
			if melee and absf(to.x)>21:steer=signi(roundi(to.x))
		elif (bank-offset)*signf(bank)>0 and height>15 and not (m.state=="charge" and m.pattern=="quake"):
			steer=signi(roundi(bank))
			sink=height>103
			wind=false
		elif offset*signf(bank)>absf(bank)+30:
			steer=-signi(roundi(bank))
			wind=false
	if height>127:wind=false
	if wind:sink=false
	# Wait out the first half of an exposed laser wind-up to parry
	# the shot. Burning supplies in the submerged shaft is not viable.
	if d.has_meta("hot_shaft") and melee and m.state=="charge" and m.timer>.46 and m.timer<.75 and not m.brace and m.ward==2:
		attacking=false
	var aim:Vector2=d.fauna.assist(Vector2(d.facing,0)) if attacking else Vector2.ZERO
	d.advance(dt,steer,sink,wind,Vector2.ZERO,aim,attacking)
