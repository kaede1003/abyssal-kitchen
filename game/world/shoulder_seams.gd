extends RefCounted
## Slide intact lenses along the bedding to windows in the side galleries.
## Neither the amount available at a depth nor the path through it changes.
const Seams = preload("res://game/world/seams.gd")
const Habitats = preload("res://game/world/habitats.gd")


static func distribute(cave, state: Dictionary) -> void:
	if cave.mainland == null or not state.get("atlas", {}).get("gulf", false):
		return
	var width: int = cave.width
	var half: int = cave.half_width
	var grid: PackedStringArray = cave._grid
	var axes := [-1, 1, -width, width]
	var closed := _protected(cave)
	var wind := _shoulders(cave, axes)
	var distance := PackedInt32Array()
	for x in range(-half, half + 1):
		var near := width
		for well: int in cave.stops:
			near = mini(near, absi(well - x))
		distance.append(near)
	# Index visible faces by row. Leave a cell of matrix between different
	# deposits. Never place a new pocket on a shaft or its immediate banks.
	var windows := []
	var eligible := PackedByteArray()
	eligible.resize(grid.size())
	var deposits: Array[int] = []
	for y in cave.depth:
		windows.append([])
		for i in range(y * width + 1, (y + 1) * width - 1):
			if grid[i] in Seams.MATERIALS:
				deposits.append(i)
			if y < 5 or closed[i] or grid[i] != "rock" or distance[i % width] < 3:
				continue
			var face := 0
			eligible[i] = 1
			for step: int in axes:
				if grid[i + step] in Seams.MATERIALS:
					eligible[i] = 0
					break
				if grid[i + step] == "air":
					face = maxi(face, wind.get(i + step, 1))
			if eligible[i] and face and distance[i % width] >= 4:
				windows[y].append(Vector2i(i, face))

	var seen := {}
	for start in deposits:
		if seen.has(start):
			continue
		var kind := grid[start]
		var group := [start]
		var movable := kind != "eel"
		var on_axis := false
		var visible := false
		seen[start] = true
		var cursor := 0
		while cursor < group.size():
			var cell: int = group[cursor]
			cursor += 1
			if closed[cell] or cell < width * 5:
				movable = false
			on_axis = on_axis or distance[cell % width] <= 1
			for step: int in axes:
				var next := cell + step
				if grid[next] == "air":
					visible = true
					if wind.has(next):
						movable = false
				if grid[next] == kind and not seen.has(next):
					seen[next] = true
					group.append(next)
		# Keep good existing galleries, plus occasional common shaft finds.
		if not movable or (visible and not on_axis) or group.size() > 14:
			continue
		var salt := posmod(hash(Vector2i(start, cave.relief_seed)), 100)
		if salt < (17 if on_axis else 31):
			continue
		var shift := 0
		var best := 0
		var zone: int = cave.mainland.zones[cave.mainland._band(start / width)]
		var native: bool = cave.mainland.SAMPLE[zone] == kind
		for cell: int in group:
			for face: Vector2i in windows[cell / width]:
				if not on_axis and not native and face.y == 1:
					continue
				var offset := face.x - cell
				var score := (face.y * 20 + distance[face.x % width] +
						posmod(hash(Vector2i(face.x, salt)), 7))
				if score <= best or not eligible[face.x] or absi(offset) < 4:
					continue
				if _compatible(cave, group, offset, eligible):
					best = score
					shift = offset
		if shift == 0:
			continue
		for old: int in group:
			var dest := old + shift
			grid[old] = "rock"
			grid[dest] = kind
			if cave._gardens.has(old):
				cave._gardens[dest] = cave._gardens[old]
				cave._gardens.erase(old)
			eligible[dest] = 0
			for step: int in axes:
				eligible[dest + step] = 0


static func _protected(cave) -> PackedByteArray:
	var width: int = cave.width
	var half: int = cave.half_width
	var closed := PackedByteArray()
	closed.resize(cave._grid.size())
	# Preserve starter provisions, first blue lens, staged beds, locks and supports.
	var reserves: Array = cave.mainland._reserved.duplicate()
	reserves.append(Rect2i(-12, 0, 25, 20))
	for p: Vector2i in cave._nurseries:
		reserves.append(Rect2i(p - Vector2i(3, 1), Vector2i(7, 4)))
	for site: Dictionary in cave.law_sites:
		reserves.append(Rect2i(site.cell - Vector2i(4, 4), Vector2i(9, 9)))
	var bounds := Rect2i(-half, 0, width, cave.depth)
	for rect: Rect2i in reserves:
		var box := rect.intersection(bounds)
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				closed[y * width + half + x] = 1
	for lookup: Dictionary in [cave.mainland._samples, cave.mainland._supports, cave.sites.pieces]:
		for p: Vector2i in lookup:
			if bounds.has_point(p):
				closed[p.y * width + half + p.x] = 1
	return closed


static func _shoulders(cave, axes: Array) -> Dictionary:
	# Prefer faces directly on the route over those across a one-cell recess.
	var width: int = cave.width
	var half: int = cave.half_width
	var grid: PackedStringArray = cave._grid
	var wind := {}
	for path: Dictionary in cave.hollows:
		for p: Vector2i in path.cells:
			if absi(p.x - path.well) < 5:
				continue
			var tunnel: int = p.y * width + half + p.x
			wind[tunnel] = 3
			for step: int in axes:
				var open := tunnel + step
				if grid[open] == "air" and not wind.has(open):
					wind[open] = 2
	return wind


static func _compatible(cave, group: Array, offset: int, eligible: PackedByteArray) -> bool:
	# The habitat boundary undulates. A horizontal translation can still
	# cross a climate border, so compare every cell rather than the seed.
	var width: int = cave.width
	var half: int = cave.half_width
	for old: int in group:
		var dest := old + offset
		if dest / width != old / width or not eligible[dest]:
			return false
		if Habitats.zone_at(old % width - half, old / width, cave.seed_id, 0) != \
				Habitats.zone_at(dest % width - half, dest / width, cave.seed_id, 0):
			return false
	return true
