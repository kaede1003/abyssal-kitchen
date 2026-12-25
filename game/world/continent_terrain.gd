extends RefCounted
## One continuous XY slice. A band shares its walls and fluid solver with
## its neighbours. Changing horizons never changes the seed or the camera.
const Karst = preload("res://game/world/karst.gd")
const Laws=preload("res://game/world/planet_laws.gd")
const Habitats = preload("res://game/world/habitats.gd")
const StratumRelays = preload("res://game/world/stratum_relays.gd")
var elites: Array[Vector2i]
var relay_cells: Array[Vector2i] = []
const FLUIDS := ["water", "swamp", "lava"]
const MARKER := "natural_shelf"
const SAMPLE := ["", "cap", "ore", "stone", "spice", "eel", "eel", "cap", "crystal",
	"eel", "crystal", "spice", "spice", "chip", "relic", "ore", "chip"]
enum { ROOTS, RIDGES, RIVER, SHELVES, FORGE, CALDERA }
const PROFILE := [ROOTS, ROOTS, RIDGES, RIDGES, ROOTS, RIVER, RIVER, SHELVES,
	RIDGES, RIVER, SHELVES, CALDERA, CALDERA, FORGE, FORGE, CALDERA, SHELVES]

var planet:Dictionary={}
var seed_id: int
var half: int
var depth: int
var ceiling: int
var gate: Vector2i
var stops: Array[int]
var points: Array[Vector2i]
var starts: Array[int]
var zones: Array
var halls: Array[Dictionary] = []
var devices: Array[Dictionary] = []
var _reserved: Array[Rect2i] = []
var _rng := RandomNumberGenerator.new()
var _floors: Array[PackedInt32Array] = []
var _pools: Array = []
var _samples := {}
var _supports := {}


func _init(field, sites: Array[Vector2i]) -> void:
	planet=field.laws
	seed_id = field.seed_id
	half = field.half_width
	depth = field.depth
	ceiling = field.ceiling
	gate = field.gate
	stops = field.stops
	points = sites
	var layout := Habitats.layers(seed_id)
	elites = layout.chart.hunts
	starts = layout.starts
	zones = layout.zones
	_rng.seed = hash(Vector2i(field.relief_seed if field.relief_seed > 0 else seed_id, 4591))
	_reserved.append(Rect2i(gate-Vector2i(12,5),Vector2i(25,20)))
	_reserved.append(Rect2i(-8,1,18,14))
	for p in points + elites:
		_reserved.append(Rect2i(p-Vector2i(10,5),Vector2i(21,9)))
	relay_cells.clear()
	for spec in StratumRelays.SITES:
		var rp: Vector2i = StratumRelays.resolved_cell(spec, half, depth)
		relay_cells.append(rp)
		_reserved.append(Rect2i(rp - Vector2i(3, 4), Vector2i(7, 7)))
	_reserved.append(layout.chart.bog.grow(2))
	_plan_halls()


func _free_box(area: Rect2i) -> bool:
	for taken in _reserved:
		if taken.intersects(area):
			return false
	return true


const HALL_ARCHES := [
	["hall", Vector2i(14, 8)],
	["colonnade", Vector2i(15, 11)],
	["sanctum", Vector2i(15, 12)],
	["cloister", Vector2i(15, 10)],
]


func _clear_of_stops(left_x: int, width: int) -> bool:
	var right_x := left_x + width - 1
	for s in stops:
		if left_x <= s + 2 and right_x >= s - 2:
			return false
	return true


func _plan_halls() -> void:
	# Two distinct relics per biome. A room fits between winch columns;
	# neither the survey plate nor an arena can be occupied by its shell.
	# Use a separate RNG for archetype/destiny so cave geology RNG stays exact.
	var arch_rng := RandomNumberGenerator.new()
	arch_rng.seed = hash(Vector2i(seed_id, 9187))
	var previous := {}
	for band in 16:
		var base_y := maxi(1, starts[band] + (starts[band + 1] - starts[band] - 8) / 2)
		for side: int in [-1, 1]:
			var id: int = 2 * zones[band] - (1 if side < 0 else 0)
			if id == 1:
				continue
			var arch_idx := 0
			if band >= 2:
				var pool := [1, 2, 3, 0] if band >= 6 else [0, 1, 3, 2]
				arch_idx = pool[arch_rng.randi_range(0, pool.size() - 1)]
			var spec: Array = HALL_ARCHES[arch_idx]
			var arch_name: String = spec[0]
			var dim: Vector2i = spec[1]
			var best := 0
			var best_y := base_y
			var score := -100.0
			# Pick slot using original 14x8 bounds and _rng sequence first.
			for slot in range(23, half - 14, 20):
				var x := side * slot
				var bounds := Rect2i(x - (13 if side < 0 else 0), base_y, 14, 8)
				if not _free_box(bounds):
					continue
				var quality := _rng.randf() - (2.0 if x == previous.get(side) else 0.0)
				if band == 0:
					quality -= slot * 0.1
				if quality > score:
					score = quality
					best = x
			if best == 0:
				for slot in range(22, half - 14):
					var x := slot * side
					if _free_box(Rect2i(x - (13 if side < 0 else 0), base_y, 14, 8)):
						best = x
						break
			if best == 0:
				continue
			var style := _rng.randi_range(0, 3)
			# Upgrade to the larger archetype only when the enlarged footprint
			# fits cleanly between winch columns without colliding with shafts or halls.
			var chosen_dim := Vector2i(14, 8)
			var chosen_arch := "hall"
			if arch_idx > 0 and starts[band + 1] - starts[band] >= dim.y - 2:
				var big_y := maxi(1, starts[band] + (starts[band + 1] - starts[band] - dim.y) / 2)
				if big_y >= starts[band] and big_y + dim.y <= depth - 1:
					var left_x := best - (dim.x - 1 if side < 0 else 0)
					if left_x > -half + 2 and left_x + dim.x < half - 2 and _clear_of_stops(left_x, dim.x) and _free_box(Rect2i(left_x, big_y, dim.x, dim.y)):
						chosen_dim = dim
						chosen_arch = arch_name
						best_y = big_y
			var deep_cut := maxi(80, depth / 2)
			var destiny := "quiet"
			if best_y >= deep_cut:
				var roll := arch_rng.randf()
				destiny = "boss" if roll < 0.40 else ("warp" if roll < 0.65 else "quiet")
			halls.append({"band": band, "x": best, "y": best_y, "side": side,
				"id": id, "style": style,
				"w": chosen_dim.x, "h": chosen_dim.y, "arch": chosen_arch, "destiny": destiny})
			previous[side] = best
			_reserved.append(Rect2i(best - (chosen_dim.x - 1 if side < 0 else 0), best_y, chosen_dim.x, chosen_dim.y))
	# Guarantee deep exploration always contains at least 2 boss ruins and 1 warp ruin.
	var deep_halls: Array[Dictionary] = []
	var boss_count := 0
	var warp_count := 0
	var deep_cut := maxi(80, depth / 2)
	for hall in halls:
		if int(hall.y) >= deep_cut:
			deep_halls.append(hall)
			if hall.destiny == "boss":
				boss_count += 1
			elif hall.destiny == "warp":
				warp_count += 1
	for hall in deep_halls:
		if boss_count >= 2:
			break
		if hall.destiny == "quiet":
			hall.destiny = "boss"
			boss_count += 1
	for hall in deep_halls:
		if warp_count >= 1:
			break
		if hall.destiny == "quiet":
			hall.destiny = "warp"
			warp_count += 1
	if warp_count == 0 and deep_halls.size() >= 3:
		deep_halls[-1].destiny = "warp"



func _row(band: int, x: int) -> int:
	return _floors[band][clampi(x, -half, half)+half]


func _road(band: int) -> void:
	var line := PackedInt32Array()
	var mode: int = PROFILE[zones[band]]
	var amplitude: float = [1.9, 2.8, 1.0, 2.2, 1.0, 1.6][mode]
	var freq := _rng.randf_range(.10,.21)
	var phase := _rng.randf() * TAU
	var base := (starts[band]+starts[band+1])/2
	var y := base
	for x in range(-half, half+1):
		var slope := amplitude * sin(phase+x*freq) + 1.23 * sin(phase*3.1-x*.067)
		var level := base + roundi(slope + .7 * sin(x*.39))
		if mode == FORGE:
			level = base + roundi(slope*.67)
		var low := 5 if band == 0 else starts[band]+2
		var high := starts[band+1]-3
		y = clampi(clampi(level,y-1,y+1),low,high)
		line.append(y)
	_floors.append(line)


func _cut(cave, x: int, y: int) -> void:
	if absi(x) < half and y >= 3 and y < depth:
		cave._put(x,y,"air")


func _walk(cave, band: int) -> void:
	# The lower route always fits a full body. High bypasses zig-zag
	# above it; uncut shoulders take the weight of the adjoining strata.
	for x in range(-half+3,half-2):
		var base := _row(band,x)
		var rise := 2 + int(absi(x + seed_id + band * 3) % 17 < 6)
		match Laws.terrain(planet,band,x):
			Laws.WIND:rise+=int(posmod(x,13)<5)
			Laws.LIGHTNING:rise+=1
			Laws.BLOOM:rise+=int(posmod(x,11)<6)
			Laws.SAND:rise=2
		for y in range(base-rise+1,base+1):
			_cut(cave,x,y)


func _chimneys(cave, band: int) -> void:
	var kind: int = PROFILE[zones[band]]
	var x := -half+_rng.randi_range(8,17)
	while x < half-5:
		var top := _row(band,x)
		var turn := _rng.randi_range(2,8) * (-1 if _rng.randf()>.5 else 1)
		match Laws.terrain(planet,band,x):
			Laws.WIND:turn=clampi(turn,-2,2)
			Laws.TIDE:turn=clampi(turn*2,-10,10)
		var bottom := _row(band+1,x+turn)
		var span := _rng.randi_range(1,2 if kind==RIDGES else 4)
		var last := x
		for y in range(top,bottom+1):
			var t := float(y-top)/maxi(1,bottom-top)
			var next := x+roundi(turn*(t-.23*sin(TAU*t)))
			for u in range(mini(last,next),maxi(last,next)+span):
				_cut(cave,u,y)
			last=next
		x += _rng.randi_range(13,20 if kind in [ROOTS,SHELVES] else 27)


func _pocket(cave, band: int, x: int, kind: int) -> void:
	var bottom := _row(band, x)
	var mode: int = PROFILE[kind]
	var radius := _rng.randi_range(5, 9)
	var rise := _rng.randi_range(4, 7)
	if band == 0:
		rise = 4
	if mode == RIVER:
		radius += 5 if kind == 9 else 2
	if mode == SHELVES:
		rise += 2
	for dx in range(-radius, radius + 1):
		var u := x + dx
		var side := absf(float(dx) / radius)
		var top := bottom - rise
		match mode:
			ROOTS:
				top += roundi(side * side * 3.0 + sin(dx * 1.26) * 1.2)
			RIDGES:
				top += roundi(side * 4.0 + dx * 0.18)
			RIVER:
				top += roundi(side * side * 3.5)
			SHELVES:
				top += int(side * 2.2) * 2
			FORGE:
				top += 2 if absi(dx) % 5 == 2 else 0
			CALDERA:
				top += _rng.randi_range(0, 2) + roundi(side * 2.0)
		var high := maxi(starts[band], top)
		var low := mini((starts[band+1]-1) - 1, _row(band, u))
		for y in range(high, low + 1):
			_cut(cave, u, y)
	if band == 0:
		return
	if mode == RIVER or mode == CALDERA or kind in [4, 8]:
		var liquid := "water"
		if kind in [11,12]:
			liquid = "swamp"
		if kind == 15:
			liquid = "lava"
		var shore := _rng.randi_range(3, 5) if mode == RIVER else _rng.randi_range(2, 4)
		if kind == 9:
			shore += 7
		_pools.append([band, x, shore, liquid, kind == 9])
	elif mode == SHELVES or mode == ROOTS:
		# Breakable perches within tall voids let the player climb back
		# over a lip or cut a socket to drop an entire mass.
		var level := maxi(starts[band] + 1, bottom - 3)
		for dx in range(-3, 3):
			if level < _row(band, x + dx) - 1:
				cave._put(x + dx, level, "dense" if dx == 2 else "rock")
	elif mode == RIDGES:
		var level := maxi(starts[band] + 1, bottom - 3)
		for dy in range(starts[band], level + 1):
			cave._put(x, dy, "dense" if dy == level else "rock")
	elif mode == FORGE:
		# A low bypass behind a square, weakened bulkhead.
		for dx in range(-4, 5):
			_cut(cave, x + dx, bottom - 4)
			_cut(cave, x + dx, bottom - 5)
			if absi(dx) < 3:
				cave._put(x + dx, bottom - 3, "rock")


func _basin(cave, band: int, center: int, width: int, liquid: String, deep: bool) -> void:
	var left := maxi(-half+2, center - width)
	var right := mini(half-2, center + width)
	var top := _row(band, center) + 1
	for x in range(left, right + 1):
		top = maxi(top, _row(band, x) + 1)
	var bottom := mini((starts[band+1]-1) - 1, top + _rng.randi_range(1, 3))
	if deep:
		top = starts[band] + 1
		bottom = starts[band+1] - 2
	if bottom <= top:
		return
	for x in range(left, right + 1):
		var lip := int(x == left or x == right)
		for y in range(top, bottom - lip + 1):
			cave._put(x, y, liquid)
		cave._put(x, bottom - lip + 1, "rock")
		if x in [left, right]:
			var edge := x + (-1 if x == left else 1)
			for y in range(top, bottom + 1):
				cave._put(edge, y, "rock")


func _legacy(cave) -> void:
	for band in 16:
		_road(band)
	for band in 15:
		_chimneys(cave,band)
	for band in 16:
		var x := -half + _rng.randi_range(3,10)
		var kind: int = zones[band]
		while x < half:
			_pocket(cave,band,x,kind)
			x += _rng.randi_range(11,17) if kind != 9 else _rng.randi_range(17,23)
		_walk(cave,band)


func shape(cave) -> void:
	# Saved excavations are sparse deltas, so legacy maps must retain both
	# their original sequence of random draws and every original empty cell.
	if cave.relief_seed > 0:
		Karst.new().carve(cave,self)
	else:
		_legacy(cave)
	for spec in _pools:
		_basin(cave,spec[0],spec[1],spec[2],spec[3],spec[4])
	cave._nurseries.clear()
	for x in stops:
		var side := -1 if _rng.randf() < .5 else 1
		var floor_y := _row(0,x)+1
		if absi(x) <= 20:
			floor_y = 7
		if x==0:
			side = -1
		elif x==10:
			side = 1
		cave._nurseries.append(Vector2i(x+side*3,floor_y-1))
		for u in range(x-3,x+4):
			cave._put(u,1,"rock")
			cave._put(u,2,"rock")
			for y in range(3,floor_y):
				_cut(cave,u,y)
			for y in range(floor_y, floor_y+2):
				cave._put(u,y,"rock")


func _bypass(cave, x: int, y: int) -> void:
	if y < 3 or y >= depth or absi(x) > half - 1:
		return
	var old: String = cave.tile(x,y)
	if old == "bedrock" or old == "gate" or old.begins_with("site_"):
		return
	if cave.sites.pieces.has(Vector2i(x,y)):
		return
	_cut(cave, x, y)


func _open_halls(cave) -> void:
	for hall in halls:
		var sign_x: int = hall.side
		var entry_y: int = hall.y + 6
		var from: int = hall.x - sign_x * 3
		# An apron from the local gallery climbs up or descends to the
		# actual breakable entrance pot. It stops before the puzzle.
		if hall.band == 0:
			# Keep the renewable two-cell-thick bank of the +20 winch.
			# Its upper path meets the near face of the pot one step up.
			for x in range(from, hall.x, sign_x):
				_bypass(cave,x,entry_y-1)
				_bypass(cave,x,entry_y-2)
			continue
		var previous := _row(hall.band, from)
		for x in range(from, hall.x, sign_x):
			var target := entry_y if absi(x - hall.x) <= 2 else previous + signi(entry_y - previous)
			for y in range(mini(target, previous) - 1, maxi(target, previous) + 1):
				_bypass(cave, x, y)
			previous = target
		for dx in [1, 2]:
			var x: int = hall.x - sign_x * dx
			if not cave.solid(x, entry_y + 1) and not _vault(Vector2i(x,entry_y+1)):
				cave._put(x, entry_y + 1, "rock")


func _vault(p: Vector2i) -> bool:
	return p.y >= ceiling-3 and p.y <= ceiling+11 and absi(p.x-gate.x) <= 9


func _band(y: int) -> int:
	for k in 16:
		if y < starts[k+1]:
			return k
	return 15


func _alcove(cave, p: Vector2i, elite: bool, prize: String = "") -> void:
	# Give the player two approaches. The survey plates and elite rooms
	# are level even if the natural gallery rises across their footprint.
	var band := _band(p.y)
	var span := 6 if elite else 4
	for x in range(p.x-span-3,p.x+span+4):
		var distance := absi(x-p.x)-span
		var target := _row(band,x)
		var base := p.y if distance <= 0 else clampi(target,p.y-distance,p.y+distance)
		var top := base - (4 if elite else 3)
		if distance == 3:
			top = mini(top,target-1)
			base = maxi(base,target)
		for y in range(top,base+1):
			_bypass(cave,x,y)
		if distance <= 0:
			cave._put(x,p.y+1,"rock")
	# Cut a diagonal approach at the nearest winch. The tether can then
	# shorten the bend rather than spending its last metre on a square turn.
	var launch := roundi(p.x/20.0) * 20
	for x in range(mini(launch,p.x),maxi(launch,p.x)+1):
		for y in range(p.y-3,p.y+1):
			_bypass(cave,x,y)
	if prize != "":
		# A slanted seam underneath the platform survives excavations of
		# the adjacent ledge. The scan itself always sits on a dry surface.
		for d: Vector2i in [Vector2i(-2,2), Vector2i(-1,2), Vector2i(0,2),
				Vector2i(1,2), Vector2i(-1,3), Vector2i(0,3)]:
			var cell := p+d
			cave._put(cell.x,cell.y,MARKER)
			_samples[cell]=prize


func _bog(cave) -> void:
	# The bog spills inward. The winch above the dry bank stays clear.
	var p:=points[1]
	var inward:=-signi(p.x)
	for distance in range(1,12):
		var x:=p.x+inward*distance
		for dy in range(-3,4):
			var y:=p.y+dy
			if _samples.has(Vector2i(x,y)):continue
			var kind:="rock"
			if dy<0 or (dy==0 and distance<4):kind="air"
			elif distance>=4 and distance<=10 and dy<3:kind="swamp"
			cave._put(x,y,kind)


func _gallery(cave) -> void:
	var side := signi(gate.x)
	for u in range(-9,11):
		var x := gate.x + side * u
		cave._put(x,ceiling+10,"air")
		cave._put(x,ceiling+11,"water" if u in [3,4,5] else "rock")
		if u in [3,4,5]:
			cave._put(x,ceiling+12,"rock")


func _open_zone(band: int, direction: int, extent: int) -> int:
	# Find a free footprint for a spring or side route without sealing a
	# well or damaging any pre-planned chamber.
	var count := half-18
	var offset := _rng.randi_range(0,count-1)
	for n in count:
		var x := direction * (10 + (offset+n)%count)
		var safe := true
		for well in stops:
			if absi(x-well)<=extent:
				safe=false
				break
		if not safe:
			continue
		var box := Rect2i(x-extent,starts[band],extent*2+1,starts[band+1]-starts[band])
		if _free_box(box):
			_reserved.append(box)
			return x
	return 0


func nurseries(cave) -> void:
	# Both living banks and real fluid are needed in the water habitats.
	# These are seeded once, before physics restores any drained springs.
	for band in range(1,16):
		var zone: int = zones[band]
		if zone not in [2,4,5,6,8,9,10,11,12,14,15,16]:
			continue
		var medium := "water"
		if zone in [11,12]:
			medium = "swamp"
		if zone == 15:
			medium = "lava"
		for side: int in [-1,1]:
			var x := _open_zone(band,side,4)
			if x == 0:
				continue
			var y := (starts[band] + starts[band+1]) / 2
			for dx in range(-4,5):
				for dy in range(-2,2):
					cave._put(x+dx,y+dy,"air" if dy < 0 else (medium if absi(dx)<2 else "rock"))
				cave._put(x+dx,y+2,"rock")
			if zone != 9:
				break
	_drain_edges(cave)


func _detours(cave) -> void:
	# A broken toe lets a weight fall, while the underside of a perched
	# aquifer releases finite liquid. Both use the normal fixed-step solver.
	for band in range(1,16):
		var side := -1 if _rng.randf()<.5 else 1
		var x := _open_zone(band,side,3)
		if x == 0:
			x = _open_zone(band,-side,3)
		if x == 0:
			continue
		var zone: int = zones[band]
		var wet := zone in [2,4,5,6,8,9,11,12,15]
		var y := starts[band]+1
		var source := Vector2i(x,y+1)
		for u in range(x-2,x+3):
			for v in range(y,y+6):
				_cut(cave,u,v)
			cave._put(u,y+6,"rock")
		if wet:
			var fluid := "water"
			if zone in [11,12]:
				fluid = "swamp"
			elif zone == 15:
				fluid = "lava"
			for u in range(x-2,x+3):
				cave._put(u,y-1,"rock")
				cave._put(u,y+2,"rock")
				for v in range(y,y+2):
					cave._put(u,v,fluid if absi(u-x)<2 else "rock")
			cave._put(x,y+2,"dense")
			devices.append({"band":band,"source":source,"release":Vector2i(x,y+2),"kind":fluid})
		else:
			# Keep the toe in the same 11-column support group as the
			# suspended mass. Otherwise the solver can bolt the weight
			# itself to the rear wall along the boundary of two groups.
			var brace := 1 if (x+half)%11 < 5 else -1
			for v in range(y,y+6):
				cave._put(x+2*brace,v,"rock")
			var toe := Vector2i(x+brace,y+1)
			cave._put(toe.x,toe.y,MARKER)
			cave._put(source.x,source.y,MARKER)
			_supports[toe] = "rock"
			_supports[source] = "dense"
			devices.append({"band":band,"source":source,"release":toe,"kind":"dense"})


func _drain_edges(cave) -> void:
	# A new chamber can remove a pool wall. Seal only the exposed edge.
	# The route directly over the gate also has a dry drillable column.
	var stride: int = cave.width
	var grid: PackedStringArray = cave._grid
	for i in range(3*stride,depth*stride):
		if grid[i] not in FLUIDS:
			continue
		var x := i%stride-half
		if x == gate.x and i/stride < ceiling:
			grid[i] = "rock"
		elif x in stops and grid[i] in ["lava","swamp"]:
			grid[i] = "rock"
		elif grid[i+stride] == "air" or grid[i-1] == "air" or grid[i+1] == "air":
			grid[i] = "rock"


func _relay_alcoves(cave) -> void:
	# Carve dry, flat 5x4 sanctuary pockets with solid rock floors at all 15
	# underground anchor relay coordinates so relays are never buried or over lava.
	for p: Vector2i in relay_cells:
		if absi(p.x) >= half - 3 or p.y < 5 or p.y >= depth - 3 or _vault(p):
			continue
		for x in range(p.x - 3, p.x + 4):
			if absi(x) >= half:
				continue
			for y in range(p.y - 4, p.y + 3):
				if y >= 2 and y < depth and cave.tile(x, y) in FLUIDS:
					cave._put(x, y, "rock")
		for x in range(p.x - 2, p.x + 3):
			for y in range(p.y - 3, p.y + 1):
				_bypass(cave, x, y)
		for x in range(p.x - 3, p.x + 4):
			if absi(x) >= half:
				continue
			var f1: String = cave.tile(x, p.y + 1)
			if f1 != "bedrock" and f1 != "gate" and not f1.begins_with("site_"):
				cave._put(x, p.y + 1, "rock")
			if p.y + 2 < depth and not cave.solid(x, p.y + 2):
				cave._put(x, p.y + 2, "rock")
		for side: int in [-1, 1]:
			var sx := p.x + side * 3
			var outer := p.x + side * 4
			if absi(sx) < half - 1 and cave.tile(outer, p.y) not in FLUIDS and cave.tile(outer, p.y - 1) not in FLUIDS:
				_bypass(cave, sx, p.y)
				_bypass(cave, sx, p.y - 1)


func connect_routes(cave) -> void:
	_open_halls(cave)
	_gallery(cave)
	Laws.carve(cave,self)
	_detours(cave)
	for p: Vector2i in elites:
		_alcove(cave,p,true)
	for i in points.size():
		_alcove(cave,points[i],false,["eel","chip","spice"][i])
	_bog(cave)
	_relay_alcoves(cave)


func stock(cave) -> void:
	for p: Vector2i in _supports:
		cave._put(p.x,p.y,_supports[p])
	for p: Vector2i in _samples:
		cave._put(p.x,p.y,_samples[p])
		cave._gardens[p.y*cave.width+half+p.x]=3


func _safe_spawn(cave, p: Vector2i, occupied: Array[Vector2i]) -> bool:
	if absi(p.x)>half-3 or p.y<3 or p.y>=depth or p.x in stops or _vault(p):
		return false
	if cave.tile(p.x,p.y)!="air" or cave.tile(p.x,p.y-1)!="air":
		return false
	if cave.sites.pieces.has(p):
		return false
	var wall_left: bool = cave.solid(p.x-1,p.y)
	var wall_right: bool = cave.solid(p.x+1,p.y)
	if p == Vector2i(-3,6):
		if wall_right:
			return false
	elif wall_left or wall_right:
		return false
	for target: Vector2i in elites:
		if absi(target.x-p.x)<=7 and absi(target.y-p.y)<=5:
			return false
	for target in points:
		if p.distance_squared_to(target)<9:
			return false
	for rp: Vector2i in relay_cells:
		if absi(rp.x - p.x) <= 3 and absi(rp.y - p.y) <= 3:
			return false
	var min_sep := 4 if p.y >= 95 else (5 if p.y >= 55 else 8)
	for other in occupied:
		if p.distance_squared_to(other)<min_sep:
			return false
	return true


func _spawn(cave,p: Vector2i,role: String,occupied: Array[Vector2i]) -> void:
	occupied.append(p)
	cave.spawns.append({"x":p.x,"y":p.y,"kind":role})


func _pack(cave, band: int, axis: int, occupied: Array[Vector2i]) -> void:
	var zone: int = zones[band]
	var side := -1 if _rng.randf()>.5 else 1
	var pack_size := 3 if band < 3 else (4 if band < 7 else (5 if band < 11 else 6))
	var lo_y: int = starts[band] + 1
	var hi_y: int = starts[band + 1] - 1
	for ordinal in pack_size:
		var spread := (ordinal / 2 + 1) * 4
		var flank := side * (-spread if ordinal % 2 == 0 else spread)
		var best := Vector2i.ZERO
		var quality := -1000.0
		var role := "crab"
		for x in range(axis+flank-5,axis+flank+6):
			if absi(x-axis)<2:
				continue
			var row := _row(band,x)
			for y in range(maxi(lo_y, row - 7), mini(hi_y, row + 6)):
				var p := Vector2i(x,y)
				if not _safe_spawn(cave,p,occupied):
					continue
				if cave.tile(x,y+1).begins_with("site_"):
					continue
				var perch: bool = cave.solid(x,y+1)
				if not perch and (y>row-2 or ordinal==0):
					continue
				var candidate := "crab"
				if not perch:
					candidate = "bat"
				elif zone in [7,11,12]:
					candidate = "slime"
				elif ordinal >= 1 and (zone==15 or band>=5 and (ordinal>=2 or band>=8)):
					candidate = "golem"
				elif cave.solid(x,y-2) or (ordinal==0 and zone in [3,10,13,14]):
					candidate = "mole"
				var value := _rng.randf()*2 - .68*absi(x-axis-flank)
				if ordinal >= 1 and candidate in ["bat","golem"]:
					value += 3.0
				if value>quality:
					best=p
					quality=value
					role=candidate
		if best != Vector2i.ZERO:
			_spawn(cave,best,role,occupied)


func populate(cave, day: int) -> void:
	_rng.seed = hash(Vector3i(seed_id,day,4107))
	var occupied: Array[Vector2i] = []
	for i in stops.size():
		var x := stops[i]
		var y: int = cave._nurseries[i].y
		var dx: int = cave._nurseries[i].x-x
		for offset: int in [dx,-dx,2,-2]:
			if x==0 and offset != -3:
				continue
			var p := Vector2i(x+offset,y)
			if cave.solid(p.x,y+1) and _safe_spawn(cave,p,occupied):
				_spawn(cave,p,"crab",occupied)
				break
	for band in range(1,16):
		var groups := 6 if band < 3 else (9 if band < 7 else (12 if band < 11 else 15))
		var span := maxi(16, half*2/groups)
		for group in groups:
			var lo := -half + span * group + 6
			var hi := mini(half - 6, lo + span - 12)
			if hi <= lo:continue
			var x := _rng.randi_range(lo, hi)
			_pack(cave,band,x,occupied)
