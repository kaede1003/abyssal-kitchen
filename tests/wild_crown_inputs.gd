extends RefCounted
const DT:=1./60.


static func step(d,site:Dictionary)->void:
	var h=d.wilds.parts[site.index]
	if not h.active():
		d.advance(DT)
		return
	var t:Dictionary=h.task
	var base:Vector2=h.base()
	var x:float=(d.actor.x-base.x)*t.side
	var y:float=d.actor.y-base.y
	var aim:=Vector2.ZERO
	var cut:=Vector2.ZERO
	var to:float=t.span-6.
	match t.phase:
		"trail":
			if absf(y)<=8 and not h._path(d,base,h.nest()):cut=Vector2(t.side,0)
		"beetles":aim=d.actor.direction_to(h.bug(0 if t.bugs&1 else 1))
		"moth":aim=d.actor.direction_to(h.moth())
		"pounce":to=6.
		"return":to=t.span-5.
		"quill":to=5. if t.aim>t.span*.5 else t.span-4.
		"break","sac","feed":
			to=6. if t.phase=="break" else t.span-4.
			aim=d.actor.direction_to(h.weak())
		"pod":to=t.span*.55
		"carry":
			if site.get("pick",0)==0:to=1.
			elif h.close(d,h.nest(),21.):cut=Vector2(t.side,0)
	var lift:=false
	if y>2.:
		to=0.
		lift=true
	elif y< -13.:to=0.
	var steer:int=signi(roundi((to-x)*t.side)) if absf(to-x)>3. else 0
	if y>2. and absf(x)>5.:lift=false
	# Align the whole helmet with a one-tile gallery in a flooded hive.
	var sink:=y<(-.5 if d.wet() else -6.)
	if t.phase=="trail" and steer and absf(y)<8. and not d.rope.fits(d.actor+Vector2(steer,0)):
		var edge:Vector2=d.actor+Vector2(7.*steer,-8. if y<0 else 8.)
		var lip:Vector2i=d.tile_at(edge)
		if d.cave.solid(lip.x,lip.y):cut=d.actor.direction_to(d.center_of(lip))
	d.advance(DT,steer,sink,lift,cut,aim)
