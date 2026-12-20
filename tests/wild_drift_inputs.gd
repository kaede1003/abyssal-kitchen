extends RefCounted
const Pilot=preload("res://tests/vault_chapter_inputs.gd")
const DT:=1./60.


static func walk(d,m,p:Vector2)->void:
	if absf(d.actor.x-m.anchor.x)<7. and absf(d.actor.y-m.anchor.y)>15.:
		if d.actor.y>m.anchor.y:d.advance(DT,0,false,true)
		else:d.advance(DT,0,true,false,Vector2.DOWN)
	else:
		if d.wet() and d.actor.y>p.y+5.:d.jet_held=true
		Pilot.walk(d,p)


static func step(d,site:Dictionary)->void:
	d.jet_held=false
	var m=d.wilds.parts[site.index]
	var t:Dictionary=m.task
	if not m.live():
		d.advance(DT)
		return
	if t.seal!=3:
		var side:int=t.head if not t.seal&2 else -t.head
		var tip:Vector2=m.end(side)
		if m.near(d,tip,19.) and m.clear(d,side):
			if side!=t.head:Pilot.press(d)
			d.advance(DT,0,false,false,Vector2.RIGHT*side)
		else:walk(d,m,tip)
		return
	if t.locks!=3:
		if m.ready(d):
			Pilot.press(d,KEY_L)
			d.advance(DT)
			return
		var dx:float=m.target(m.target_id())-m.pos(t.focus)
		var dir:float=signf(dx)*(-1 if m.lifted() else 1)
		var lever:Vector2=m.anchor+Vector2(dir*minf(56.,absf(m.bound(int(dir)))*.75),0)
		walk(d,m,lever)
		return
	if not t.heart:
		if m.near(d,m.core(),19.):
			Pilot.press(d)
			d.advance(DT)
		elif absf(d.actor.x-m.anchor.x)>5.:
			Pilot.walk(d,m.anchor)
		else:d.advance(DT,0,true,false,Vector2.DOWN)
		return
	var pick:int=site.get("pick",0)
	var dock:Vector2=m.end(t.head if pick else -t.head)
	if m.near(d,dock,18.):
		Pilot.press(d)
		d.advance(DT)
	elif d.actor.y>m.anchor.y+1.4 and absf(d.actor.x-m.anchor.x)<8:d.advance(DT,0,false,true)
	else:walk(d,m,dock)
