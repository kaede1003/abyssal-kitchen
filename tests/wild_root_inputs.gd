extends RefCounted
## The same keys as a player. No mutations of the mycelium or terrain.
const DT:=1./60.
const Helper=preload("res://tests/tide_chapter_inputs.gd")


static func cross(d,v,x:float,upper:bool)->void:
	var diff:Vector2=v.point(x,upper)-d.actor
	var steer:=signi(roundi(diff.x)) if absf(diff.x)>4. else 0
	var aim:=diff.normalized()
	if diff.y< -8.:
		d.jet_held=d.jet_fuel>.01
		if not d.jet_held:
			d.advance(DT,0,false,true)
			return
		if absf(diff.y)>19.:aim=Vector2.UP
	elif diff.y>16.:aim=Vector2.DOWN
	elif steer:aim=Vector2(steer,clampf(diff.y*.03,-.28,.28)).normalized()
	d.advance(DT,steer,diff.y>(6. if d.wet() else 16.),false,aim)


static func step(d,site:Dictionary)->void:
	var v=d.wilds.parts[site.index]
	d.jet_held=false
	if not v.live():
		d.advance(DT)
		return
	var state:Dictionary=v.task
	var far:float=v.span()
	var along:float=v.offset(d.actor)
	if state.phase==v.SCION:
		if v.near(d,v.point(far,false),19.) and v.open_end(d,false)>=far:
			Helper.key(d,KEY_E)
			d.advance(DT)
		else:cross(d,v,far,false)
		return
	if state.phase==v.CARRY:
		if absf(along)>5.:cross(d,v,0.,false)
		elif d.actor.y<v.top().y+5.:d.advance(DT,0,true)
		else:d.advance(DT,0,false,true)
		return
	if state.phase==v.RIPE:
		if site.get("pick",0)==1:
			if v.near(d,v.point(far),20.):
				Helper.key(d,KEY_E)
				d.advance(DT)
			else:cross(d,v,far,true)
		elif v.near(d,v.anchor,20.):
			Helper.key(d,KEY_E)
			d.advance(DT)
		elif absf(along)>5.:cross(d,v,0.,true)
		else:d.advance(DT,0,true,false,Vector2.DOWN)
		return
	if absf(along)<7. and d.actor.y>v.top().y+1.15:
		# Maintain tool contact while taking up the last slack at a rock lip.
		var cut:Vector2=d.actor.direction_to(v.point(20.)) if d.actor.y<v.top().y+12. else Vector2.ZERO
		d.advance(DT,0,false,true,cut)
		return
	if state.flags==3:
		cross(d,v,far,true)
		return
	if v.site.variant==1:
		if not state.flags:
			Helper.key(d,KEY_L)
			d.advance(DT)
		else:cross(d,v,minf(far,state.bee+33.),true)
		return
	var i:=0 if not state.flags&1 else 1
	var target:Vector2=v.node(d,i)
	if not v.near(d,target,23.):
		cross(d,v,v.offset(target),true)
	elif i==0 and v.site.variant==0:
		Helper.key(d,KEY_L)
		d.advance(DT)
	else:
		d.advance(DT,0,false,false,d.actor.direction_to(target))
