extends RefCounted
## All activation and confirmation goes through the player's normal E
## action. The pilot reads the four visible lamps and solves their coupled
## switches. No direct task, movement, terrain or health writes.
const DT:=1./60.
const Story=preload("res://game/world/trench_chapter.gd")


static func _key(d,code:Key)->void:
	var key:=InputEventKey.new()
	key.keycode=code
	key.pressed=true
	d._unhandled_input(key)


static func plan(bits:int)->int:
	for pattern in 16:
		var guess:=bits
		for i in 4:
			if pattern&(1<<i):guess^=Story.LINKS[i]
		if guess==Story.FULL:return pattern
	return -1


static func _target(pattern:int)->int:
	for i in 4:
		if pattern&(1<<i):return i
	return -1


static func step(d,site:Dictionary)->void:
	var rig=d.saga.parts[7]
	var t:Dictionary=rig.task
	var goal:Vector2=rig.anchor
	var food:bool=site.get("choice",0)==1
	var attack:=Vector2.ZERO
	var mine:=Vector2.ZERO
	var rise:=false
	if t.is_empty() or t.returning:
		d.advance(DT)
		return
	if t.stars!=Story.FULL:
		var gear:=_target(plan(t.stars))
		goal=rig.wheel(gear)
		if d.actor.distance_to(goal)<13.:_key(d,KEY_E)
	elif t.packet==int(food):
		if d.actor.distance_to(goal)<17.:_key(d,KEY_E)
	elif food:
		if not t.caught:
			var high:float=goal.y-d.actor.y
			if high<Story.SEED_HEIGHT and d.vel.y<=0.:
				goal-=Vector2(0,Story.SEED_HEIGHT+20)
			elif high<Story.SEED_HEIGHT-18.:
				goal-=Vector2(0,Story.SEED_HEIGHT+20)
		elif d.actor.distance_to(goal)<21.:
			mine=Story.SPOON[t.stir]
	else:
		var height:float=goal.y-d.actor.y
		if height<Story.HEIGHT-25 or (d.climbing and height<Story.HEIGHT+12):
			rise=true
			if height>Story.HEIGHT-12. and d.strike_cooldown<=0.:
				attack=d.actor.direction_to(goal)
		elif height>Story.HEIGHT-25 and d.strike_cooldown>0.:rise=false
	var delta:Vector2=goal-d.actor
	var steer:=signi(roundi(delta.x)) if absf(delta.x)>5 else 0
	d.advance(DT,steer,not rise and delta.y>4.,rise or delta.y< -13.,mine,attack)
