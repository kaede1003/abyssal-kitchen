extends RefCounted
## Move the expedition through its normal physics and interaction controls.
const DT:=1./60.


static func key(d,code:Key)->void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	d._unhandled_input(event)


static func move(d,p:Vector2)->void:
	var v:Vector2=p-d.actor
	var steer:=signi(roundi(v.x)) if absf(v.x)>6 else 0
	d.jet_held=false
	var cut:Vector2=v.normalized()
	if absf(v.x)>28:cut=Vector2(steer,clampf(v.y*.07,-1.,1.)).normalized()
	# Keep pressure on the intake rock while the winch holds the pilot
	# against the lip. Releasing the drill every few frames resets progress.
	if d.drill_part>0. and d.drill_cell==d.tile_at(p) and v.length()<36.:
		d.advance(DT,0,false,v.y< -9.,cut)
		return
	if v.y< -8:
		d.jet_held=true
		if d.jet_fuel<.04:
			if d.grounded:key(d,KEY_SPACE)
			else:
				d.advance(DT,0,false,true,cut)
				return
	if absf(v.y)>22:cut=Vector2(0,signf(v.y))
	d.advance(DT,steer,v.y>14,false,cut)


static func step(d,site:Dictionary)->void:
	var m=d.saga.parts[site.index]
	var t:Dictionary=m.task
	var pick:int=site.get("pick",0)
	d.jet_held=false
	if t.is_empty() or t.returning:
		d.advance(DT)
		return
	if m.garden():
		if t.phase==0:
			if m.close(d,m.bud(),35.) and d.actor.y>m.bud().y+5:d.advance(DT,0,false,false,Vector2.UP)
			elif d.actor.y<m.bud().y+8:d.advance(DT,0,true)
			else:d.advance(DT,0,false,true)
		elif t.phase==1:d.advance(DT,0,false,true)
		elif t.cargo<0:
			var p:Vector2=m.blossom(pick)
			if m.close(d,p,19.):
				d.jet_held=pick==0
				d.advance(DT,0,false,pick==1)
			else:move(d,p)
		elif m.close(d,m.anchor,24.):
			key(d,KEY_E)
			d.advance(DT)
		elif pick==1 and absf(d.actor.x-m.anchor.x)>34. and d.actor.y>=m.anchor.y-16.:
			d.advance(DT,0,false,true)
		else:move(d,m.anchor)
		return
	var target:int=2
	if t.phase==0:
		var rock:Vector2i=m.obstruction(d)
		if rock!=d.NONE:
			move(d,d.center_of(rock))
			return
	else:
		if t.mask==m.LOAVES[pick]:
			if m.close(d,m.anchor,18.):
				key(d,KEY_E)
				d.advance(DT)
			else:move(d,m.anchor)
			return
		if t.mask==6:target=0 if pick==0 else 1
		elif t.mask==1:target=0
	var p:Vector2=m.valve(target)
	if m.close(d,p,19.):
		key(d,KEY_E)
		d.advance(DT)
	else:move(d,p)
