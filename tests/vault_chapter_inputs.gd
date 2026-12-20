extends RefCounted
## One genuine physics step. No changes to the world, task, actor or stores.
const Site=preload("res://game/world/vault_chapter.gd")
const DT:=1./60.


static func press(d,code:=KEY_E)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	d._unhandled_input(e)


static func walk(d,target:Vector2)->void:
	var delta:Vector2=target-d.actor
	var step:=signi(roundi(delta.x)) if absf(delta.x)>4 else 0
	var cut:=delta.normalized()
	if absf(delta.x)>19:
		var side:=Vector2i(d.tile_at(d.actor).x+step,d.tile_at(target).y)
		if d.cave.solid(side.x,side.y):cut=d.actor.direction_to(d.center_of(side))
		else:
			cut=Vector2(step,clampf(delta.y*.08,-1.,1.)).normalized()
			if absf(delta.y)>19.:cut=Vector2(0,signf(delta.y))
	if delta.y< -9 and not d.wet():
		if d.grounded:press(d,KEY_SPACE)
		elif d.vel.y> -minf(118.,sqrt(-560.*delta.y)) and d.jet_fuel>0:d.jet_held=true
		elif d.jet_fuel<=0 and delta.y< -80.:
			d.advance(DT,0,false,true)
			return
	var down:=delta.y>(3 if d.wet() else 17)
	# Buoyancy can wedge the chef's helmet on a one-tile flooded passage
	# even if the straight shot ahead is clear. Duck and trim that lip.
	if d.wet() and step and absf(delta.y)<9 and is_zero_approx(d.vel.x) and not d.rope.fits(d.actor+Vector2(step*.2,0)):
		var tile:=Vector2i(d.tile_at(d.actor).x+step,d.tile_at(target).y)
		down=delta.y>.3
		if not d.cave.solid(tile.x,tile.y):
			tile.y-=signi(roundi(delta.y))
			cut=d.actor.direction_to(d.center_of(tile))
	d.advance(DT,step,down,false,cut)


static func focus(d,rig,choice:int)->void:
	var a:Array=rig.task.face
	var b:Array=rig.task.goal
	var dx:int=b[0]-a[0]
	var dy:int=b[1]-a[1]
	if rig.aligned():
		if rig.near(d,rig.anchor):
			if d.facing==(1 if choice else -1):press(d)
			d.advance(DT,1 if choice else -1)
		else:walk(d,rig.anchor)
		return
	var side:=-1 if posmod(dx+2*dy,4)>0 else 1
	var p:Vector2=rig.wing(side)
	if rig.near(d,p) and rig.channel(d,side):
		press(d)
		d.advance(DT,0,p.y>d.actor.y+2)
		return
	for i in range(1,rig.task.arms[int(side>0)]+1):
		var q:Vector2=rig.anchor+Vector2.RIGHT*i*side*20
		var tile:Vector2i=d.tile_at(q)
		if d.cave.solid(tile.x,tile.y):
			walk(d,q)
			return
	walk(d,p)


static func dispatch(d,rig,choice:int)->void:
	var phase:int=rig.task.stage
	var dir:int=rig.task.way
	match phase:
		Site.CHOOSE,Site.SIGNAL:
			var way:=(-1 if choice==0 else 1) if phase==Site.CHOOSE else -dir
			var lamp:Vector2=rig.lamp_at(way)
			var start:Vector2=rig.anchor if phase==Site.CHOOSE else rig.top()
			var diff:Vector2=start-d.actor
			if absf(diff.x)>8 or absf(diff.y)>24:
				if absf(diff.x)<10 and diff.y< -17:d.advance(DT,0,false,true)
				else:walk(d,start)
				return
			if not rig.near(d,lamp,76.):d.advance(DT,0,false,false,d.actor.direction_to(lamp))
			else:d.advance(DT,0,false,false,Vector2.ZERO,d.actor.direction_to(lamp))
		Site.OUTBOUND,Site.INBOUND:
			var p:Vector2=rig.wing(dir) if phase==Site.OUTBOUND else rig.wing(-dir,true)
			var point:Vector2=rig.cart()+rig.axis()*13.
			if (p-point).dot(rig.axis())<0:point=p
			if not rig.near(d,p,19.):walk(d,point)
			else:d.advance(DT)
		Site.BRAKE:
			if rig.near(d,rig.cart(),23.):d.advance(DT,0,false,false,Vector2.RIGHT*dir)
			else:walk(d,rig.cart())
		Site.RETURN,Site.LIFT,Site.RISE:
			var diff:Vector2=rig.top()-d.actor
			if phase==Site.LIFT and rig.near(d,rig.top()):press(d)
			if absf(diff.x)>12:walk(d,rig.anchor)
			elif diff.y< -6:d.advance(DT,0,false,true)
			else:d.advance(DT,0,diff.y>6)
		Site.ARRIVED:
			if rig.near(d,rig.cart()):
				press(d)
				d.advance(DT)
			else:walk(d,rig.cart())


static func step(d,site:Dictionary,choice:=0)->void:
	var rig=d.saga.parts[site.index]
	d.jet_held=false
	if not rig.running():
		d.advance(DT)
		return
	if rig.moons():focus(d,rig,choice)
	else:dispatch(d,rig,choice)
