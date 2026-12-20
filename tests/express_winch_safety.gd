extends RefCounted
## Isolated edge cases complement the live two-day run. Only the terrain
## and the graphics sink are fixtures; the real body and tether do the work.
const Dive=preload("res://game/world/expedition.gd")
const Field=preload("res://game/world/caverns.gd")
const Convoy=preload("res://game/world/convoy.gd")
const DT:=1./60.


class NarrowShaft extends Field:
	var ground:=110
	var fluid:=""
	var waterline:=80

	func tile(x:int,y:int)->String:
		if x!=Convoy.X or y>=ground:return "rock"
		if not fluid.is_empty() and y>=waterline:return fluid
		return "air"

	func falling_at(_x:int,_y:int)->String:return "air"

	func fluid_at(p:Vector2)->String:
		if not fluid.is_empty() and p.y>=waterline*20.:return fluid
		return "air"


class Feedback extends RefCounted:
	func quake(_n):pass
	func burst(_p,_tint,_n,_v):pass
	func ring(_p,_tint,_n,_v):pass
	func float_text(_p,_text,_tint):pass


static func rig(floor_row:int,stage:=1,wire:=160,bit:=160)->Dive:
	var r:=Dive.new()
	var shaft:=NarrowShaft.new()
	shaft.ground=floor_row
	shaft.depth=175
	r.cave=shaft
	r.view=Feedback.new()
	r.hud=Feedback.new()
	r.hp=200.
	r.oxygen=255.
	r.field_kit=Dive.Outfit.new(Game.s)
	r.field_kit.cap=bit
	r.rope.setup(shaft,Vector2(Convoy.X*20+10,-9),wire,[])
	r.seen.resize(shaft.width*(shaft.depth+1))
	r.seen.fill(1)
	r.convoy.stage=stage
	r.convoy.part=Convoy.Legs[mini(stage,2)].new()
	r.express.setup(r)
	return r


static func lower(r:Dive,pressed:bool)->void:
	r.express.input(r,0,pressed,false,Vector2.DOWN,Vector2.ZERO)
	r._step_body(DT,0,pressed,false)


static func run(test)->void:
	var d:Dive
	for stage in [0,3]:
		d=rig(130,stage)
		test.check(d.express.limit==0.,"No winch outside a return journey")
		d.free()
	for station in [110,125]:
		for y in range(station-5,station+7):
			d=rig(y,1 if station==110 else 2)
			for i in 1200:
				lower(d,true)
				if d.grounded:break
			test.check(d.grounded and absf(d.actor.y+9.-20.*y)<.01,"No clipped floor at "+str(y))
			test.check((d.hp==200.)==(y<=station+4),"Dry impact threshold at "+str(y)+" HP "+str(d.hp))
			d.free()
	for boundary in [2180.,2480.]:
		d=rig(114 if boundary<2200. else 129,1 if boundary<2200. else 2)
		var restored:=false
		for i in 1100:
			lower(d,true)
			if d.grounded:break
			if not restored and d.actor.y+9.>boundary-8.:
				d.express.setup(d)
				restored=true
		test.check(restored and d.grounded and d.hp==200.,"Brake can resume near the dry impact threshold")
		d.free()
	d=rig(114)
	for i in 1200:
		lower(d,d.actor.y<680.)
		if d.grounded:break
	test.check(d.grounded and d.hp<200.,"Let go early and the original dry fall applies")
	d.free()
	for small in [true,false]:
		d=rig(130,1,24 if small else 160,160 if small else 19)
		for i in 225:lower(d,true)
		var reached:=d.actor.y+9.
		test.check(absf(reached-(480. if small else 380.))<.01 and d.grounded!=small,"Respect both the cable and drill limits")
		d.free()
	for liquid in ["water","swamp","lava"]:
		d=rig(110)
		var field:=d.cave as NarrowShaft
		field.fluid=liquid
		for i in 500:
			lower(d,true)
			if d.actor.y+9.>=field.waterline*20.:break
		test.check(d.vel.y<=202. and field.fluid_at(d.actor+d.FOOT)==liquid,"Cruise disengages before entering "+liquid)
		d.free()
	d=rig(110)
	for i in 60:lower(d,true)
	test.check(d.vel.y>202.,"Can cruise in a clear section")
	d.fauna.mobs.append({"p":d.actor+Vector2.DOWN*48.})
	lower(d,true)
	test.check(d.vel.y<=202.,"Physical contact corridor cancels the drive")
	d.fauna.mobs.clear()
	for op in [[1,false,Vector2.DOWN,Vector2.ZERO],[0,true,Vector2.DOWN,Vector2.ZERO],
			[0,false,Vector2.ZERO,Vector2.RIGHT],[0,false,Vector2.RIGHT,Vector2.ZERO]]:
		d.express.input(d,op[0],true,op[1],op[2],op[3])
		test.check(not d.express.held,"Do not hijack steering, reeling, shooting or aimed digging")
	d.free()
