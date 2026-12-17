extends RefCounted
## The world's fixed geology is regenerated from the planet seed. Only mined
## cells are serialized. Coordinates from the expedition are in tiles, with
## the surface at y=0 and the centre landing site at x=0.

const Relief = preload("res://game/world/cavern_volume.gd")
const Artwork = preload("res://game/world/cavern_art.gd")
const TILE := 20
const HALF_WIDTH := 48
const WIDTH := HALF_WIDTH * 2 + 1
const DEPTH := 80
const CEILING := 44
const PASSABLE := ["air", "water", "lava", "swamp"]
const DRILL_TIME := {
	"rock": 0.22, "stone": 0.34, "ore": 0.39, "spice": 0.25,
	"cap": 0.22, "eel": 0.35, "crystal": 0.54, "chip": 0.56,
	"relic": 0.71, "gate": 0.6,
}

var volume: Relief
var gate: Vector2i
var vault: Vector2i
var spawns: Array = []
var seed_id: int
var biome: int
var day: int

var _world: Dictionary
var _grid := PackedStringArray()
var _holes: Dictionary
var _gardens: Dictionary
var _nurseries: Array[Vector2i] = []
var _rng := RandomNumberGenerator.new()
var _art: RefCounted


static func vault_column(planet_seed: int) -> int:
	var roll := absi(hash(Vector2i(planet_seed, 817))) % 12
	return (7 + roll % 6) * (-1 if roll < 6 else 1)


func layer_name(y: int) -> String:
	if y < 9:
		return "荧苔浅层"
	if y < 20:
		return "潮息暗河"
	if y < 32:
		return "雾沼菌谷"
	if y < 44:
		return "黑曜熔脊"
	if y < 56:
		return "回响遗迹"
	return "星核裂隙"


func setup(planet_seed: int, planet_biome: int, local_day: int, state: Dictionary) -> void:
	seed_id = planet_seed
	biome = clampi(planet_biome, 0, 2)
	day = local_day
	_world = state
	_holes = state.get("tunnels", {})
	_gardens = {}
	_art = null
	_grid.resize(WIDTH * (DEPTH + 1))
	_grid.fill("rock")
	gate = Vector2i(vault_column(seed_id), CEILING)
	vault = gate + Vector2i(0, 8)
	_rng.seed = hash(Vector2i(seed_id, biome))
	_cut_caves()
	_seed_veins()
	_arrange_stops()
	_make_vault()
	_support_lakes()
	_anchor_fragments()
	volume = Relief.new(_grid, WIDTH, gate, seed_id)
	_restore()
	_spawn_life()
	sync_save()


func sync_save() -> void:
	_world["tunnels"] = _holes


func tile(x: int, y: int) -> String:
	if absi(x) > HALF_WIDTH or y > DEPTH:
		return "bedrock"
	if y < 0:
		return "air"
	return _grid[y * WIDTH + HALF_WIDTH + x]


func solid(x: int, y: int) -> bool:
	return tile(x, y) not in PASSABLE


func hardness(x: int, y: int) -> float:
	return DRILL_TIME.get(tile(x, y), -1.0)


func dig(x: int, y: int) -> void:
	if hardness(x, y) < 0:
		return
	var index := y * WIDTH + HALF_WIDTH + x
	_holes[str(index)] = day
	_grid[index] = "air"
	volume.cut(index)
	if _art != null:
		_art.invalidate(x, y)


func render(c: CanvasItem, cam: Vector2, player: Vector2, t: float) -> void:
	if _art == null:
		_art = Artwork.new()
	_art.render(self, c, cam.round(), player, t)


func foreground(c: CanvasItem, cam: Vector2, player: Vector2, t: float) -> void:
	if _art != null:
		_art.foreground(self, c, cam.round(), player, t)


func _put(x: int, y: int, kind: String) -> void:
	if absi(x) <= HALF_WIDTH and y >= 0 and y <= DEPTH:
		_grid[y * WIDTH + HALF_WIDTH + x] = kind


func _chamber(x: int, y: int, rx: int, ry: int, liquid: String = "", level: int = 0) -> void:
	# Slightly faceted vaults with a relatively flat floor for ground fauna.
	for u in range(-rx, rx + 1):
		var lip := maxi(0, absi(u) - int(rx * 0.55))
		var top := y - ry + int(lip * 0.65) + _rng.randi_range(-1, 1)
		var bottom := y + ry - int(lip * 0.4) - _rng.randi_range(0, 1)
		for v in range(maxi(2, top), bottom + 1):
			_put(x + u, v, liquid if not liquid.is_empty() and v >= level else "air")
		if not liquid.is_empty() and bottom >= level:
			_put(x + u, bottom + 1, "eel" if liquid == "water" and u % 3 == 0 else "rock")


func _passage(a: Vector2i, b: Vector2i, width: int) -> void:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
	var bend := _rng.randf_range(-2.2, 2.2)
	var side := Vector2(b - a).normalized().orthogonal()
	for i in range(steps + 1):
		var f := float(i) / maxf(1.0, steps)
		var p := (Vector2(a).lerp(Vector2(b), f) + side * (bend * sin(PI * f))).round()
		for u in range(width):
			for v in range(2):
				if p.y + v >= 2:
					_put(int(p.x) + u, int(p.y) + v, "air")


func _cut_caves() -> void:
	# Each horizon contains an offset chain of lakes and pockets, with a
	# handful of crooked fissures connecting it to the layer above.
	var last: Array[Vector2i] = []
	for depth: int in [5, 14, 25, 37, 48, 61, 74]:
		var row: Array[Vector2i] = []
		var x := -45 + _rng.randi_range(0, 6)
		while x <= 46:
			var p := Vector2i(x, depth + _rng.randi_range(-2, 2))
			if not row.is_empty() and _rng.randf() < 0.63:
				_passage(row.back(), p, 2)
			if not last.is_empty() and _rng.randf() < 0.45:
				_passage(last[mini(last.size() - 1, row.size())], p, _rng.randi_range(2, 3))
			row.append(p)
			x += _rng.randi_range(13, 18)
		for p in row:
			var water := ""
			if depth == 14 and (absi(p.x) <= 10 or _rng.randf() < 0.57):
				water = "water"
			elif depth == 25 and (absi(p.x) <= 10 or _rng.randf() < 0.56):
				water = "swamp"
			elif depth == 37 and (absi(p.x) > 3 or _rng.randf() < 0.24):
				water = "lava"
			elif depth >= 60 and _rng.randf() < 0.36:
				water = "water" if _rng.randf() > 0.5 else "lava"
			var rx := _rng.randi_range(4, 8)
			var ry := _rng.randi_range(2, 3) if depth == 5 else _rng.randi_range(3, 5)
			_chamber(p.x, p.y, rx, ry, water, p.y + ry - _rng.randi_range(1, 2))
		last = row
	# Tiny isolated air pockets vary the silhouettes between larger rooms.
	for i in range(32):
		_chamber(_rng.randi_range(-47, 47), _rng.randi_range(7, 77), 2, 1)


func _seed_veins() -> void:
	# Vein lengths favour small, readable clusters over checkerboard ore.
	var deposits := [
		["stone", 260, 1, 80, 4], ["ore", 205, 1, 80, 3],
		["cap", 140, 1, 31, 2], ["spice", 90, 2, 39, 2],
		["crystal", 170, 7, 80, 3], ["chip", 58, 12, 80, 1],
		["relic", 45, 16, 80, 1], ["eel", 65, 9, 31, 1],
	]
	for vein in deposits:
		for attempt in range(vein[1]):
			var x := _rng.randi_range(-HALF_WIDTH, HALF_WIDTH)
			var y := _rng.randi_range(vein[2], vein[3])
			for step in range(_rng.randi_range(1, vein[4])):
				if y > 0 and tile(x, y) == "rock":
					_put(x, y, vein[0])
				if _rng.randf() > 0.5:
					x += _rng.randi_range(-1, 1)
				else:
					y += _rng.randi_range(-1, 1)


func _garden(x: int, y: int, kind: String, cycle: int) -> void:
	_put(x, y, kind)
	_gardens[y * WIDTH + HALF_WIDTH + x] = cycle


func _arrange_stops() -> void:
	# A hand-shaped starter pocket below every possible landing site prevents
	# bad rolls. The centre shaft never closes. Lateral buds grow back.
	_nurseries.clear()
	for x in range(-20, 21, 10):
		var side := -1 if _rng.randf() < 0.5 else 1
		var floor_y := _rng.randi_range(6, 8)
		_nurseries.append(Vector2i(x + 3 * side, floor_y - 1))
		for u in range(-3, 4):
			for y in range(3, floor_y):
				_put(x + u, y, "air")
			if not solid(x + u, floor_y):
				_put(x + u, floor_y, "rock")
		_put(x, 0, "rock")
		_put(x, 1, "cap")
		_put(x, 2, "ore")
		_put(x, floor_y, "stone")
		_put(x, floor_y + 1, "ore")
		_put(x - side, _rng.randi_range(1, 2), "stone")
		_garden(x + 2 * side, 1, "ore", 1)
		_garden(x + 3 * side, floor_y + 1, "spice", 1)
		_garden(x - 3 * side, floor_y, "cap", 1)
		_garden(x - 2 * side, _rng.randi_range(1, 2), "cap", 1)
		_garden(x - 2 * side, floor_y, "stone", 1)
		_garden(x + 3 * side, floor_y, "ore", 1)
		_garden(x + 2 * side, floor_y + 2, "crystal", 2)
		_garden(x - 3 * side, 14, "eel", 2)
		_garden(x - 2 * side, 18, "relic", 3)
		_garden(x + 3 * side, 23, "chip", 3)
		_garden(x + 3 * side, 27, "crystal", 2)


func _make_vault() -> void:
	for x in range(gate.x - 9, gate.x + 10):
		var dx := absi(x - gate.x)
		for y in range(CEILING, vault.y + 2):
			var border := dx == 9 or y == CEILING or y == vault.y + 1
			_put(x, y, "bedrock" if border else "air")
		if dx <= 2:
			_put(x, CEILING, "gate")
		if dx <= 5:
			for y in range(CEILING - 3, CEILING):
				_put(x, y, "air")


func _support_lakes() -> void:
	# A shaft carved subsequently can intersect a lake. Give the initial
	# pool a visible mineral basin rather than leaving suspended liquid.
	for y in range(9, DEPTH + 1):
		for x in range(-HALF_WIDTH, HALF_WIDTH + 1):
			var current := _grid[y * WIDTH + x + HALF_WIDTH]
			if current != "water" and current != "lava" and current != "swamp":
				continue
			if y + 1 >= CEILING - 3 and y <= CEILING and absi(x - gate.x) <= 5:
				_put(x, y, "rock")
				continue
			if tile(x, y + 1) == "air":
				_put(x, y + 1, "rock")
			for dx in [-1, 1]:
				if tile(x + dx, y) == "air":
					_put(x + dx, y, "rock")


func _anchor_fragments() -> void:
	# Small mineral pockets sometimes intersect natural chambers. Extend
	# unsupported deposits towards the floor, leaving navigation shafts free.
	for y in range(8, DEPTH):
		for x in range(-HALF_WIDTH + 1, HALF_WIDTH):
			var index := y * WIDTH + x + HALF_WIDTH
			if _grid[index] in PASSABLE or _grid[index] == "bedrock" or y == CEILING:
				continue
			if _grid[index - WIDTH] not in PASSABLE or _grid[index + WIDTH] not in PASSABLE:
				continue
			if _grid[index - 1] not in PASSABLE or _grid[index + 1] not in PASSABLE:
				continue
			if y < CEILING and y > CEILING - 9 and absi(x - gate.x) <= 5:
				continue
			var end := y + 1
			while end <= y + 6 and not solid(x, end):
				end += 1
			if end <= y + 6:
				for v in range(y + 1, end):
					_put(x, v, "rock")
					if v > y + 2 and not solid(x - 1, v):
						_put(x - 1, v, "rock")


func _restore() -> void:
	# A recovery cache takes precedence over regrowth, even across many days.
	var protected := {}
	for cache in _world.get("caches", []):
		for y in range(int(cache.y) - 1, int(cache.y) + 2):
			for x in range(int(cache.x) - 1, int(cache.x) + 2):
				protected[y * WIDTH + HALF_WIDTH + x] = true
	for key in _holes.keys():
		var index := int(key)
		if index < 0 or index >= _grid.size():
			_holes.erase(key)
			continue
		if _gardens.has(index) and day - int(_holes[key]) >= int(_gardens[index]):
			if not protected.has(index):
				_holes.erase(key)
				continue
			# Once a cache is collected, reloading during the same dive must
			# not let a bud grow into the player's feet or across the rope.
			_holes[key] = day - int(_gardens[index]) + 1
		if _grid[index] != "bedrock":
			_grid[index] = "air"
			volume.cut(index)


func _spawn_life() -> void:
	spawns.clear()
	_rng.seed = hash(Vector3i(seed_id, biome, day))
	# One guaranteed crab per landing on a new planet. On return visits
	# a removed ledge stays gone, so the crab looks for a nearby foothold.
	for p in _nurseries:
		for offset in [0, -1, 1, -2, 2]:
			var tx: int = p.x + offset
			if tile(tx, p.y) == "air" and solid(tx, p.y + 1):
				spawns.append({"x": tx, "y": p.y, "kind": "crab"})
				break
	var fauna := [["crab", "crab", "bat"], ["slime", "slime", "crab"], ["bat", "crab", "bat"]]
	for floor_y in range(6, DEPTH, 6):
		for column in range(-47, 46, 12):
			for trial in range(12):
				var x := _rng.randi_range(column, column + 9)
				var y := _rng.randi_range(floor_y - 1, floor_y + 4)
				if y >= CEILING - 2 and y <= vault.y and absi(x - vault.x) <= 9:
					continue
				if y < 10 and absi(x) < 28:
					continue
				if tile(x, y) != "air" or tile(x, y - 1) != "air":
					continue
				if not solid(x, y + 1) or (solid(x - 1, y) and solid(x + 1, y)):
					continue
				var kind: String = fauna[biome][_rng.randi_range(0, 2)]
				if y >= 30 and _rng.randf() < 0.49:
					kind = "golem"
				elif y >= 20 and y < 30:
					kind = "slime"
				elif y < 12:
					kind = "crab"
				spawns.append({"x": x, "y": y, "kind": kind})
				break
