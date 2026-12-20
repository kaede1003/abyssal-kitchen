extends RefCounted
## A single attack is planned in world coordinates. Only the route, lane
## geometry, and tile coordinates survive the lock, never a cave reference.
const Pursuit = preload("res://game/world/warden_pursuit.gd")
const LIMIT := 24
var f
var d
var b
var m: Dictionary
var p: Vector2
var a: Vector2
var side: float
var field: bool
var path: Array
var info: Dictionary


func _init(body, fauna, actor: Dictionary) -> void:
	f = fauna
	d = f.dive
	b = body
	m = actor
	p = m.target
	a = m.p
	side = signf(p.x-a.x) if absf(a.x-p.x)>2. else (1. if b.face>=0. else -1.)
	field = m.has("field_boss")
	path = [[a.x, a.y, 0.]]
	info = {"pins": [], "hint": "", "key": "", "ground": "", "route": path}


## Search only the connected pocket; return the face of a real tile. A
## preferred breakable ledge wins over permanent stone in the same pocket.
func surface(at: Vector2, dir: Vector2, length := 164.) -> Dictionary:
	var step := dir.normalized()
	var hit: Vector2 = f._trace(at,step,length)
	if hit.distance_to(at) >= length-.1: return {}
	var cell: Vector2i = d.tile_at(hit + step*1.8)
	if not d.cave.solid(cell.x, cell.y): return {}
	var contact := hit-step*2.5
	if not f._visible(at, contact): return {}
	return {"x":cell.x, "y":cell.y, "point":contact, "kind":"rock"}


func roof(at: Vector2) -> Dictionary:
	var best := {}
	var distance := INF
	for i: int in [0,1,-1,2,-2,3,-3]:
		var pin := surface(at, Vector2(i*.42,-1.),183.)
		if pin.is_empty(): continue
		var score := at.distance_to(pin.point)
		if d.cave.can_break_support(pin.x,pin.y): score -= 115.
		if score < distance:
			best = pin
			distance = score
	return best


## Water conducts along the actual, fractional surface. An empty column
## or a tall step ends the wave; we never resume on an isolated puddle.
func water(at: Vector2, depth := 148.) -> Dictionary:
	var cell: Vector2i = d.tile_at(at)
	for row in range(cell.y,cell.y+1+ceili(depth/20.)):
		if d.cave.solid(cell.x,row): break
		var kind: String = d.cave.tile(cell.x,row)
		if kind not in ["water","swamp","lava"]: continue
		if d.cave.fluid_level(cell.x,row)<.13: continue
		# A submerged diver may have several liquid tiles overhead.
		while row>cell.y-6 and d.cave.tile(cell.x,row-1)==kind and d.cave.fluid_level(cell.x,row-1)>=.13:
			row -= 1
		var y: float = 20.*(row+1.-d.cave.fluid_level(cell.x,row))
		var point := Vector2(at.x,y+1.)
		if absf(point.y-at.y)>depth or not f._visible(at,point):break
		return {"x":cell.x, "y":row, "point":point, "kind":kind}
	return {}


func pin(source: Dictionary, hanging := false) -> int:
	if source.is_empty(): return -1
	var tip: Vector2 = source.point
	info.pins.append([source.x, source.y, source.kind, tip.x, tip.y, hanging])
	return info.pins.size()-1


func can_see(at: Vector2) -> bool:
	var cell: Vector2i = d.tile_at(at)
	if d.cave.solid(cell.x,cell.y): return false
	if not field: return true
	return f._target_visible(m,at)


## A lane can depend on an earlier segment and/or one tile. New cover
## clips it again at impact. Removing old cover cannot extend the tip.
func lane(start: Vector2, end: Vector2, radius: float, delay: float, shape: String,
		pin_id := -1, parent := -1, sweep := false) -> int:
	if m.lanes.size()>=LIMIT or not can_see(start): return -1
	var tip: Vector2 = f._trace(start,end-start,start.distance_to(end))
	if field and not can_see(tip):
		tip = tip.move_toward(start,3.)
		if not can_see(tip): return -1
	b._cap(m,start,tip,radius,delay,shape)
	var part: Dictionary = m.lanes.back()
	if parent>=0: part.prev = parent
	if pin_id>=0: part.pin = pin_id
	if sweep: part.sweep = true
	if tip.distance_to(end)>.5: return -1
	return m.lanes.size()-1


## Time-sampled path of a thrown object. A contact cannot skip a thin
## post directly between two sample points, even after a save.
func sweep(points: PackedVector2Array, radius: float, start: float, span: float,
		shape: String, pin_id := -1, parent := -1) -> int:
	for i in range(1,points.size()):
		parent = lane(points[i-1],points[i],radius,start+span*i/(points.size()-1),shape,pin_id,parent,true)
		if parent<0: break
	return parent


func arc(start: Vector2, end: Vector2, height: float, steps := 5) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in range(steps+1):
		var u := float(i)/steps
		result.append(start.lerp(end,u)-Vector2(0.,4.*height*u*(1.-u)))
	return result


func move(end: Vector2, time: float) -> void:
	var last: Array = path.back()
	if time<=last[2]:return
	var to := Pursuit._travel(d,Vector2(last[0],last[1]),end)
	path.append([to.x,to.y,time])


func grounded(source: Dictionary, sign_x: float, count: int, start: float,
		shape: String, parent := -1) -> int:
	# Split the shock at tile boundaries. Both the forward face and the
	# still-solid footing of each beat have to exist when it arrives.
	var at: Vector2 = source.point
	var row: int = source.y
	var height := 13. if shape=="magma" else 9.
	var step := int(sign_x)
	var low := Vector2(at.x,row*20.-height)
	for i in count:
		var x: int = source.x+step*i
		if not d.cave.solid(x,row) or d.cave.solid(x,row-1): break
		if shape=="magma" and d.cave.tile(x,row-1) in ["water","swamp"] and d.cave.fluid_level(x,row-1)>.3: break
		var tip := Vector2(x*20.+10.+step*9.,low.y)
		var root := pin({"x":x,"y":row,"kind":"rock","point":Vector2(x*20.+10.,row*20.-1.)})
		parent = lane(low,tip,height+2.,start+.083*i,shape,root,parent,true)
		if parent<0: break
		if shape=="sand" and i%2==1:
			var plume := Vector2(x*20.+10.,tip.y)
			lane(plume,plume+Vector2.UP*(44. if m.phase2 else 31.),10.,start+.083*i+.15,"sand",root,parent)
		low = tip
	return parent


func current(source: Dictionary, sign_x: float, count: int, start: float, shape: String,
		parent := -1) -> int:
	var step := int(sign_x)
	var point: Vector2 = source.point
	for i in count:
		var x: int = source.x+step*i
		var edge := water(Vector2(x*20.+10.,point.y-9.),26.)
		if edge.is_empty() or edge.kind!=source.kind or absf(edge.point.y-point.y)>11.: break
		var tip := Vector2(edge.point.x+step*9.,edge.point.y)
		if not f._visible(point,tip): break
		var radius := 12. if shape=="bolt" else 15.
		parent = lane(point,tip,radius,start+.072*i,shape,pin(edge),parent,true)
		if parent<0: break
		point = tip
	return parent
