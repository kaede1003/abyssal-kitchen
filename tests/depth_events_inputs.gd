extends RefCounted
## Simulated movement, tool and interaction inputs only. No event state writes.
const DT:=1.0/60

static func _key(d)->void:
	var key:=InputEventKey.new()
	key.keycode=KEY_E
	key.pressed=true
	d._unhandled_input(key)


static func step(d,item:Dictionary)->void:
	var events=d.depth_events
	if events.task.is_empty() or d.hp<=0:return
	var task:Dictionary=events.task
	var active:Dictionary=events.current
	var origin:Vector2=d.center_of(Vector2i(active.x,active.y))
	var p:Vector2=origin-d.actor
	var steer:=0
	var attack:=Vector2.ZERO
	var mine:=Vector2.ZERO
	var reel:=p.y< -16
	var down:=p.y>15
	match item.id:
		"rescue","cargo":reel=true
		"tune":
			var seal:Vector2i=events.next_tune_seal()
			var end:Vector2=d.center_of(seal)
			var delta:Vector2=end-d.actor
			var closer:bool=delta.length()<d.actor.distance_to(origin)
			if delta.length()<=30.0 and closer and not d.cave.solid(seal.x,seal.y) and d.fauna._visible(d.actor,end):
				_key(d)
			else:
				steer=signi(roundi(delta.x)) if absf(delta.x)>5.0 else 0
				down=delta.y>10.0
				reel=delta.y< -10.0
				if delta.y< -8.0 and absf(delta.x)>8.0:
					reel=false
					d.jet_tap()
				if d.cave.solid(seal.x,seal.y):
					mine=delta.normalized()
		"fossil":
			var cell:Vector2i=events.fossil()
			var end:Vector2=d.center_of(cell)
			var delta:Vector2=end-d.actor
			if delta.length()<=33 and not d.cave.solid(cell.x,cell.y) and d.fauna._visible(d.actor,end):
				_key(d)
			else:
				steer=signi(roundi(delta.x)) if absf(delta.x)>5 else 0
				mine=delta.normalized()
				if absf(delta.x)>13 and absf(delta.y)<10:mine=Vector2(steer,0)
				# A one-tile lateral cut leaves the casing caught against
				# the ceiling. Widen it with the drill, using ordinary inputs.
				if task.age>2.0 and steer!=0:
					var side:=Vector2i(d.tile_at(d.actor).x+steer,cell.y)
					for level in [0,-1,1]:
						var obstacle:=side+Vector2i(0,level)
						if d.cave.solid(obstacle.x,obstacle.y) and d.impact.seconds(d,obstacle)>0:
							mine=d.actor.direction_to(d.center_of(obstacle))
							break
				if p.y< -9:
					reel=false
					d.jet_tap()
		"pollinate":
			if task.stage==1:reel=true
		"forge":
			if task.heat>=.61 and task.heat<.83 and (not active.native or task.stage>0) and p.length()<31:
				_key(d)
			elif task.heat<.59 or (active.native and task.stage==0):
				attack=Vector2.RIGHT
		"jet":
			if active.native and task.stage==1:
				down=true
				reel=false
			else:
				# Reel along the open shaft. Save thrust for the two
				# visible rings, even after a detour depleted the pack.
				var offset:float=p.y-40.*(task.stage+1)
				if d.jet_fuel<=0.:
					reel=false
					down=not d.grounded and p.y> -64.
				elif offset< -8.:
					reel=true
					down=false
				elif offset>7.:
					reel=false
					down=true
				else:
					reel=false
					down=false
					d.jet_tap()
		"lens":
			var goal:=1 if active.native else 0
			var direction:=-1 if task.a!=goal else 1
			if d.facing==direction and p.length()<30:_key(d)
			else:steer=direction
	d.advance(DT,steer,down,reel,mine,attack)


static func drive(d,item:Dictionary)->void:
	step(d,item)
