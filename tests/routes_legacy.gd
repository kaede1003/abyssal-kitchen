extends RefCounted
## M16 had no dedicated controller interface. Transcribe the two painted
## dial faces, the striped rail and the illuminated carriage. Do not read
## arm lengths, remaining travel, blocked terrain or hidden props.


static func _bearing(actor:Vector2,at:Vector2,tolerance:=5.)->Vector2i:
	var delta:=at-actor
	return Vector2i(signf(delta.x) if absf(delta.x)>tolerance else 0,signf(delta.y) if absf(delta.y)>3. else 0)


static func signal_view(d,goal:int)->Dictionary:
	if goal in [107,118]:
		var id:="cargo" if goal==107 else "lens"
		if Game.s.world.get("expeditions",{}).has(id):return {"done":true}
		var events=d.depth_events
		if events.task.get("id","")!=id:return {}
		if goal==107:return {"phase":"carry","compass":Vector2i.UP}
		var p:Vector2i=events.cell(events.current)
		if not events._visible(d,p):return {}
		var goal_face:=1 if events.current.native else 0
		return {"phase":"lens","aim":Vector2i.ZERO,"stars":events.task.a+4*events.task.b+80*goal_face,
			"use":events._reachable(d,p,Vector2.INF,33.),"compass":_bearing(d.actor,d.center_of(p))}
	var v=d.saga.parts[goal-201]
	if v.task.is_empty():return {}
	if v.task.returning:return {"done":true}
	var panel:={"phase":"dial","compass":_bearing(d.actor,v.anchor),"use":false,"aim":Vector2i.ZERO}
	if goal==206:
		# Same radius as vault_chapter_art.foreground. A blocked, unseen
		# wing cannot be read, aimed at or operated from the shaft.
		for point:Vector2 in [v.anchor,v.wing(-1),v.wing(1)]:
			if not v.near(d,point,35.):continue
			panel.stars=v.task.face[0]+4*v.task.face[1]+16*v.task.goal[0]+64*v.task.goal[1]
			if point!=v.anchor:
				panel.aim=Vector2i(signf(point.x-v.anchor.x),0)
				panel.use=v.near(d,point) and v.channel(d,panel.aim.x)
			break
		if v.aligned():
			panel.phase="home"
			panel.use=v.near(d,v.anchor)
		return panel
	# The dock lamp, track lights, brake gauge and engine heading encode
	# this sequence. Read the upper switch only while actually in sight.
	panel.phase=["dispatch","track","brake","back","switch","lift","signal","track","deliver"][v.task.stage]
	if v.task.stage>=v.LIFT:
		if v.visible(d,v.top()):panel.compass=_bearing(d.actor,v.top())
		else:panel.compass.y=-1
	if v.task.stage==v.LIFT:panel.use=v.near(d,v.top())
	if v.task.stage in [v.OUTBOUND,v.BRAKE,v.INBOUND,v.ARRIVED]:
		var side:int=v.task.way if v.task.stage<v.RETURN else -v.task.way
		panel.aim=Vector2i(side,0)
		if v.visible(d,v.cart()):panel.compass=_bearing(d.actor,v.cart(),11.)
		else:panel.compass.x=side
		if v.task.stage==v.ARRIVED:panel.use=v.near(d,v.cart())
	elif v.task.stage==v.SIGNAL:panel.aim=Vector2i(-v.task.way,0)
	return panel
