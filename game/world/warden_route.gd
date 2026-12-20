extends RefCounted
## The narrowest traversable passage is a single dug cell. Search four
## neighbours at a time, then remove bends only after a swept body test.
## Only the remaining world-space waypoints enter the normal foe save.
const HALF := preload("res://game/world/warden_traversal.gd").STEP
const SIDES := [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
const REFRESH := .27


static func fits(d,p:Vector2) -> bool:
	var a:Vector2i=d.tile_at(p-HALF+Vector2.ONE*.01)
	var b:Vector2i=d.tile_at(p+HALF-Vector2.ONE*.01)
	return a.y>=0 and not (d.cave.solid(a.x,a.y) or d.cave.solid(b.x,a.y)
		or d.cave.solid(a.x,b.y) or d.cave.solid(b.x,b.y))


static func floor_at(d,p:Vector2) -> float:
	var tile:Vector2i=d.tile_at(p)
	for y in range(maxi(0,tile.y),d.cave.depth+1):
		if d.cave.solid(tile.x,y):return float(y*d.TILE)
	return float((d.cave.depth+1)*d.TILE)


static func _distance(a:Vector2i,b:Vector2i) -> int:
	return absi(a.x-b.x)+absi(a.y-b.y)


static func _corners(d,previous:Dictionary,last:Vector2i) -> Array:
	var result:=[]
	var axis:=Vector2i.ZERO
	while previous.has(last):
		var prior:Vector2i=previous[last]
		var step:=last-prior
		if step!=axis:
			var p:Vector2=d.center_of(last)
			result.append([roundi(p.x),roundi(p.y)])
			axis=step
		last=prior
	# Starting between cells can require a short recenter before the
	# first bend. The first sweep discards this point in open space.
	var start:Vector2=d.center_of(last)
	result.append([roundi(start.x),roundi(start.y)])
	result.reverse()
	return result


static func _search(d,start:Vector2i,goal:Vector2i) -> Array:
	# Sparse A*. Encode priority and a stable row-major tie breaker in
	# one int. A newly excavated shortcut never requires a global rebuild.
	var mine=d.cave
	var stride:int=mine.width
	var cells:int=stride*(mine.depth+1)
	var queue:Array[int]=[-(start.y*stride+start.x+mine.half_width)]
	var previous:={}
	var cost:={start:0}
	var visited:={}
	while not queue.is_empty():
		var index:int=-queue.pop_back()%cells
		var here:=Vector2i(index%stride-mine.half_width,floori(float(index)/stride))
		if visited.has(here):continue
		if here==goal:return _corners(d,previous,goal)
		visited[here]=true
		var next_cost:int=cost[here]+1
		for side:Vector2i in SIDES:
			var cell:=here+side
			if cell.y<0 or cell.y>mine.depth or absi(cell.x)>mine.half_width:continue
			if visited.has(cell) or cost.get(cell,cells)<=next_cost:continue
			if mine.solid(cell.x,cell.y):continue
			previous[cell]=here
			cost[cell]=next_cost
			var priority:=next_cost+_distance(cell,goal)
			var key:int=-(priority*cells+cell.y*stride+cell.x+mine.half_width)
			queue.insert(queue.bsearch(key),key)
	return []


static func _point(pair:Array) -> Vector2:
	return Vector2(pair[0],pair[1])


static func _next(d,m:Dictionary) -> Vector2:
	var route:Array=m.field_path
	# The last few corners are not tested every frame on long climbs.
	for i in range(mini(7,route.size()-1),-1,-1):
		var p:=_point(route[i])
		if i==0 and route.size()>1 and m.p.distance_squared_to(p)<.25:
			# No further leg was clear, even from the corner. The next
			# corridor has changed and needs a different route.
			return Vector2.INF
		if not fits(d,p) or not d.rope.clear(m.p,p,HALF):continue
		if i>0:m.field_path=route.slice(i)
		return p
	return Vector2.INF


static func waypoint(d,m:Dictionary,dt:float) -> Vector2:
	var goal:Vector2i=d.tile_at(d.actor)
	if goal.y<0 or not fits(d,m.p):return Vector2.INF
	# The pilot is slightly narrower than a guardian. Aim inside the
	# same cell when the pilot is pressed against a wall.
	var end:Vector2=d.actor if fits(d,d.actor) else d.center_of(goal)
	if fits(d,end) and d.rope.clear(m.p,end,HALF):
		m.field_path=[]
		m.field_replan=0.
		return end
	m.field_replan=maxf(0.,m.get("field_replan",0.)-dt)
	var path:Array=m.get("field_path",[])
	if not path.is_empty():
		var at:=_next(d,m)
		var old:Vector2i=d.tile_at(_point(path.back()))
		if at.is_finite() and (m.field_replan>0. or old==goal):return at
	elif m.field_replan>0.:return Vector2.INF
	m.field_path=_search(d,d.tile_at(m.p),goal)
	m.field_replan=REFRESH if not m.field_path.is_empty() else .65
	return _next(d,m)
