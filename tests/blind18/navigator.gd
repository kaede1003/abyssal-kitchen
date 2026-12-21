extends "res://tests/blind17/approach.gd"
## Same exploration and safety policy as M17. The only new inputs are the
## local A/D cue and whether the pilot is in the current. Probe anonymous
## rock on the outer wall, never an item, mineral type or entity position.
var caught:=false
var ignore_until:=0.
var cut:=0
var last_cut:=-100
var contacts:={}
var starting_x:=0.
var first:=true
var side_trip:=0
var branch_at:=0.
var branch_time:=0.
var branch_hp:=0.
var last_trip:=-100
var retract:=false
var last_progress:=Vector2.ZERO
var stalled:=0
var winch:=0


func step(o:Dictionary)->Dictionary:
	if first:
		first=false
		starting_x=o.x
	# A body-wide lip above the drill can pin the helmet against a shelf.
	# After an unsuccessful cut, back out along the existing cable, looking
	# only at the pilot's own movement and the key cue.
	if not contacts.is_empty() and not o.riding and absf(o.x-starting_x)>12.:
		var here:=Vector2(o.x,o.y)
		if here.distance_to(last_progress)>4.:
			last_progress=here
			stalled=0
		else:stalled+=1
		if stalled>=46 and not winch:
			side_trip=0
			direction=0
			returning=false
			stalled=0
			winch=100
		if winch>0:
			winch-=1
			var band:=floori(o.depth/4.)
			if o.flow and contacts.get(band,0)<2:
				contacts[band]=contacts.get(band,0)+1
				winch=0
				return {"steer":o.flow}
			# W alone cannot free a suit buried by a fresh collapse.
			# Use the ordinary W+J upward cut only while still immobilised.
			if stalled>=18:return {"reel":true,"mine":Vector2.UP}
			return {"reel":true}
	else:
		winch=0
		stalled=0
	# On a wide excursion leave the current to test the outer shelf,
	# up to the same eight metres as the old pilot. Reel only to the
	# next visible current, not all the way back to the starting well.
	if side_trip:
		var travelled:float=(o.x-branch_at)*side_trip
		if travelled>=150. or o.elapsed-branch_time>=1.65 or o.hp<branch_hp-1.:
			retract=true
		if not retract:return {"steer":side_trip,"mine":Vector2(side_trip,0)}
		if o.flow and not o.riding:
			side_trip=0
			return {"steer":o.flow}
		if travelled>0. and o.elapsed-branch_time<3.6:return {"reel":true}
		side_trip=0
	if o.riding:
		caught=true
		visited[floori(o.depth/20.)]=true
		var a:={"steer":o.flow}
		var distance:float=(o.x-starting_x)*o.flow
		var rock:bool=o.solid.get(Vector2i(o.flow,0),false)
		if distance>=155. and o.depth>last_trip+17 and o.oxygen>70. and o.hp>o.hp_max*.55 and o.target-o.depth>=12:
			branch_hp=o.hp
			branch_time=o.elapsed
			branch_at=o.x
			last_trip=o.depth
			side_trip=o.flow
			retract=false
			cut=0
			return {} # Let go first so the drill isn't bracing against the current.
		if rock and (cut>0 or (distance>=120. and o.depth>=last_cut+4 and o.oxygen>55.)):
			if cut==0:
				last_cut=o.depth
				cut=20
			a.mine=Vector2(o.flow,0)
			cut-=1
		else:cut=0
		return a
	if caught:
		caught=false
		direction=0
		returning=false
		cut=0
		blocked=0
		cooldown=20
		ignore_until=o.elapsed+.12
	var level:=floori(o.depth/4.)
	if o.flow and o.elapsed>=ignore_until and o.target-o.depth>8 and o.hp>o.hp_max*.3 and contacts.get(level,0)<2:
		contacts[level]=contacts.get(level,0)+1
		ignore_until=o.elapsed+.3
		return {"steer":o.flow}
	return super.step(o)
