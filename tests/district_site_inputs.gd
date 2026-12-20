extends RefCounted
## A player-input probe for real rooms. Solve from live gauges or the
## tablet's visible score. Never change the mechanism or the player's bag.
const District=preload("res://game/field/district_sites.gd")
const DT:=1.0/60

static func press(d,code:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	d._unhandled_input(e)

static func _dial(r:Dictionary)->int:
	for left in 4:
		for right in 4:
			var good:=true
			for k in 2:
				var next:=posmod(r.state.dials[k]+r.gear[0][k]*left+r.gear[1][k]*right,4)
				if next!=r.goal[k]:good=false
			if good:return 0 if left>0 else 1
	return 2

static func _bulb(r:Dictionary)->int:
	for selection in range(1,8):
		var value:int=r.state.lit
		for i in 3:
			if selection & (1<<i):value^=r.flips[i]
		if value==r.goal:
			for i in 3:
				if selection & (1<<i):return i
	return 0

static func target(r:Dictionary)->int:
	match int(r.station.type):
		1,11,13:return _bulb(r)
		2,14,15:return _dial(r)
		5,12:
			if r.state.cups[1]==r.capacity[1]:return 2
			if r.state.cups[0]==0:return 0
			return 1
	return r.notes[r.state.step]

static func _walk(d,cell:Vector2i)->int:
	var gap:float=d.center_of(cell).x-d.actor.x
	return signi(roundi(gap)) if absf(gap)>4.3 else 0

static func score(d,room:Dictionary,age:int)->int:
	if room.state.open:return 0
	var index:int=target(room)
	var steer:=_walk(d,room.switches[index])
	if steer or not d.grounded or age%12!=0:return steer
	match int(room.station.type):
		3,8:
			var p:Vector2i=room.caps[index]
			if d.cave.solid(p.x,p.y):return 0
		6,9:
			if not District.in_window(room):return 0
		7:
			if room.state.step==1:
				press(d,KEY_SPACE)
				return 0
	press(d,KEY_E)
	return 0

static func _approach(d,p:Vector2i,to:Vector2i)->void:
	var aim:=Vector2.ZERO
	var target_position:Vector2=d.center_of(p)
	if d.cave.solid(p.x,p.y) and d.actor.distance_to(target_position)<39:
		aim=d.actor.direction_to(target_position)
	elif d.cave.solid(to.x,to.y) and d.actor.distance_to(d.center_of(to))<=d.REACH:
		# Standing on two collapsed blocks puts the target centre just over
		# 39 px away. The normal drilling ray clears the upper block first.
		aim=d.actor.direction_to(d.center_of(to))
	d.advance(DT,_walk(d,to),d.wet(),false,aim)

static func step(d,room:Dictionary,age:int)->bool:
	if room.state.looted:return true
	if room.state.open:
		var near:Vector2i=room.chest-Vector2i(room.dir,0)
		_approach(d,room.crate,near)
		if _walk(d,near)==0 and age%12==0:press(d,KEY_E)
	elif d.cave.solid(room.entry.x,room.entry.y) and _walk(d,room.switches[0])==room.dir:
		_approach(d,room.entry,room.switches[0])
	else:
		var aim:=Vector2.ZERO
		if room.station.type in [3,8]:
			var i:=target(room)
			var p:Vector2i=room.caps[i]
			if not _walk(d,room.switches[i]) and d.cave.solid(p.x,p.y):
				aim=d.actor.direction_to(d.center_of(p))
		d.advance(DT,score(d,room,age),d.wet() and room.station.type!=7,false,aim)
	return room.state.looted
