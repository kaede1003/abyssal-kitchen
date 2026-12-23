extends RefCounted
## Wind erosion between old boreholes. Both ends use existing voids. These
## survey depths mark the first permanent worksite on each story shaft.
## Freeze the survey with this relief version, just like the other landmarks.
## Moving a worksite must never move a saved tunnel or a replay's current.
## Never generate from a selected winch, active quest, loot or creatures.
const SURVEY_DEPTHS := {
	0:{-40:56,60:92,-60:32,0:184,100:238,-100:294,120:344,80:108,40:64,10:28,-10:28},
	1:{40:152}, 2:{-60:196}, 3:{60:92}, 4:{-20:112}, 5:{-80:212}, 6:{-10:156},
	7:{-40:196}, 8:{80:324,-60:252,60:286}, 9:{80:336}, 10:{-40:208}, 11:{60:312},
	12:{40:286}, 13:{40:262}, 14:{-40:276}, 15:{-60:318}, 18:{60:368},
	20:{-100:360}, 23:{-60:366}
}
const ROCK := ["rock","dense"]
const UNSTABLE := ["sand","icicle","spire","water","swamp","lava"]
const WET := ["water","swamp","lava"]
const MIN_REACH := 8
const MAX_REACH := 15
const MIN_DROP := 18
const MAX_DROP := 32


static func generate(c, state:Dictionary) -> Array:
	var result := []
	var district := int(state.get("district",0))
	var story:bool = state.get("atlas",{}).get("required",false)
	var wells:Dictionary = SURVEY_DEPTHS.get(district,{}).duplicate() if story else {}
	if district==8 and wells.has(80):
		# The sunken city moves up on shallower planets.
		wells[80] = mini(wells[80],c.depth-21)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(c.relief_seed, 37101))
	# A second family in the open hinterland, leaving intact ridges between.
	for well:int in c.stops:
		if well in wells or rng.randf() > 0.37: continue
		if well-20 in wells or well+20 in wells: continue
		wells[well] = c.depth
	if wells.is_empty():
		wells[c.stops[rng.randi_range(0,c.stops.size()-1)]] = c.depth
	var blocked := _protected(c)
	for well:int in wells:
		if well not in c.stops: continue
		var limit := mini(c.depth-9, wells[well]-4)
		var y := 4
		var sign_x := -1 if rng.randi() % 2 else 1
		while y <= limit-MIN_DROP:
			if c.tile(well,y) != "air":
				y += 1
				continue
			var start := Vector2i(well,y)
			for side:int in [sign_x,-sign_x]:
				var route := _passage(c,blocked,start,limit,side,rng)
				if route.is_empty(): continue
				_erode(c,blocked,route,rng)
				result.append({"well":well,"band":y/20,"side":side,
					"cells":route,"mouth":start,"exit":route.back()})
				y = route.back().y
				sign_x = -side
				break
			y += 2
	return result


static func _protected(c) -> Dictionary:
	var keep:Dictionary = c.sites.pieces.duplicate()
	keep.merge(c.mainland._supports)
	var areas:Array = c.mainland._reserved.duplicate()
	for site in c.law_sites:
		areas.append(Rect2i(site.cell-Vector2i(4,4),Vector2i(9,9)))
	for p:Vector2i in c._nurseries:
		areas.append(Rect2i(p-Vector2i(2,0),Vector2i(5,3)))
	for area:Rect2i in areas:
		for y in range(area.position.y,area.end.y):
			for x in range(area.position.x,area.end.x):
				keep[Vector2i(x,y)] = true
	for well:int in c.stops:
		for y in c.depth:
			keep[Vector2i(well,y)] = true
	return keep


static func _free(grid:PackedStringArray,w:int,i:int,keep:Dictionary,p:Vector2i) -> bool:
	if grid[i] == "air": return true
	if grid[i] not in ROCK or keep.has(p): return false
	return grid[i-w] not in UNSTABLE and grid[i-1] not in WET and grid[i+1] not in WET and grid[i+w] not in ["icicle","spire"]


static func _passage(c, keep:Dictionary, start:Vector2i, limit:int, side:int, rng:RandomNumberGenerator) -> Array[Vector2i]:
	var reach := mini(MAX_REACH, c.half_width - 2 - side * start.x)
	for other:int in c.stops:
		if (other - start.x)*side > 0:
			reach = mini(reach,(other - start.x)*side - 1)
	if reach < MIN_REACH: return []
	var w:int = c.width
	var cells:PackedStringArray = c._grid
	var origin:int = start.y*w + c.half_width + start.x
	if not _free(cells,w,origin+side,keep,start+Vector2i(side,0)): return []
	# Prefer deep, gently meandering galleries. Test all available rejoin
	# points in one grid, trying the nearest to the chosen drop first.
	var exits:Array[int] = []
	var height := 0
	var wanted := mini(limit-start.y,rng.randi_range(21,29))
	for offset in 2 * (MAX_DROP-MIN_DROP) + 1:
		var dy := wanted + (offset+1)/2 * (1 if offset%2 else -1)
		if dy < MIN_DROP or dy > MAX_DROP or start.y+dy > limit: continue
		var i := origin+dy*w
		if cells[i]=="air" and _free(cells,w,i+side,keep,start+Vector2i(side,dy)):
			exits.append(dy)
			height = maxi(height,dy)
	if exits.is_empty(): return []
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(1,0,reach,height+1)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	var bend := rng.randi_range(10,reach) if reach>9 else reach
	for y in range(height+1):
		# Softer strata can pull the curve away from its nominal arch.
		var wall := bend*sin(PI*(y+2)/(exits[0]+4))
		var seam := false
		for x in range(1,reach+1):
			var pos := start + Vector2i(x*side,y)
			var local := Vector2i(x,y)
			var i := origin + x*side + y*w
			if not _free(cells,w,i,keep,pos):
				grid.set_point_solid(local)
				continue
			seam = true
			var resistance := 1.0 if cells[i] == "air" else 1.65
			grid.set_point_weight_scale(local,resistance + absf(x-wall)*0.53 + rng.randf()*0.4)
		if not seam and y <= MIN_DROP: return []
	for drop in exits:
		var path := grid.get_id_path(Vector2i(1,0),Vector2i(1,drop))
		var route:Array[Vector2i] = [start]
		var extent := 0
		for p in path:
			if p.y > drop:
				extent = 0
				break
			extent = maxi(extent,p.x)
			route.append(start + Vector2i(p.x*side,p.y))
		if extent < MIN_REACH: continue
		route.append(start+Vector2i(0,drop))
		return route
	return []


static func _erode(c, keep:Dictionary, route:Array[Vector2i], rng:RandomNumberGenerator) -> void:
	for i in range(1,route.size()-1):
		var p := route[i]
		c._put(p.x,p.y,"air")
		# Vary the shoulder, occasionally opening onto existing galleries.
		for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.LEFT]:
			var q:Vector2i = p+d
			var idx:int = q.y*c.width+c.half_width+q.x
			if rng.randf() < 0.48 and _free(c._grid,c.width,idx,keep,q):
				c._put(q.x,q.y,"air")
