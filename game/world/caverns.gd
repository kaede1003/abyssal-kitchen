extends RefCounted
## The original geology is regenerated from the planet seed. A sparse physics
## snapshot stores moving water, holes, settled blocks and falling pieces.
## Coordinates from the expedition are in tiles, with
## the surface at y=0 and the centre landing site at x=0.

const Relief = preload("res://game/world/cavern_volume.gd")
const Artwork = preload("res://game/world/cavern_art.gd")
const Strata = preload("res://game/world/cavern_physics.gd")
const Sluice = preload("res://game/world/gate_sluice.gd")
const Sites = preload("res://game/field/sites.gd")
const Laws = preload("res://game/world/planet_laws.gd")
const Land = preload("res://game/world/continent_terrain.gd")
const Habitats = preload("res://game/world/habitats.gd")
const TILE := 20
const HALF_WIDTH := 48
const WIDTH := HALF_WIDTH * 2 + 1
const DEPTH := 80
const CEILING := 44
const PASSABLE := ["air", "water", "lava", "swamp"]
const DEPOSITS := ["stone", "ore", "spice", "cap", "eel", "crystal", "chip", "relic"]
const DRILL_TIME := {
	"sand":0.14,"icicle":0.23,"spire":0.39,
	"obsidian": 0.76, "rock": 0.22, "dense": 0.49, "stone": 0.34, "ore": 0.39, "spice": 0.25,
	"cap": 0.22, "eel": 0.35, "crystal": 0.54, "chip": 0.56,
	"relic": 0.71, "gate": 0.6,
	"site_wall": 0.34, "site_pot": 0.14, "site_crate": 0.22, "site_chest": 0.40,
}

# Runtime bounds in tiles. Only old worlds use the constants above.
# y=depth is the bedrock row, with the surface at zero.
var width: int = WIDTH
var half_width: int = HALF_WIDTH
var depth: int = DEPTH
var ceiling: int = CEILING
var stops: Array[int] = [-20, -10, 0, 10, 20]
var continental := false
var laws: Dictionary = {}
var law_sites: Array[Dictionary] = []
var gravity := 392.0
var volume: Relief
var physics: Strata
var sluice:=Sluice.new()
var sites: Sites
var mainland: Land
var gate: Vector2i
var vault: Vector2i
var spawns: Array = []
var hollows: Array = []
var seed_id: int
# Planet identity and underground relief have separate lifetimes. Zero means
# the original excavated grid; never apply a new cave to old tunnel indices.
var relief_seed := 0
var biome: int
var day: int

var _world: Dictionary
var _grid := PackedStringArray()
var _holes: Dictionary
var _gardens: Dictionary
var _nurseries: Array[Vector2i] = []
var protected_pedestals: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _art: RefCounted


const CONTINENT_METERS_PER_TILE := 5
const HORIZONTAL_METERS_PER_TILE := 2.5


static func depth_meters(tile_y: int, is_continental: bool = true) -> int:
	return tile_y * (CONTINENT_METERS_PER_TILE if is_continental else 1)


static func horizontal_meters(tile_x: int) -> int:
	return roundi(absf(float(tile_x)) * HORIZONTAL_METERS_PER_TILE)


static func width_meters(tile_width: int) -> int:
	return roundi(float(tile_width - 1) * HORIZONTAL_METERS_PER_TILE)


static func dimensions(planet_seed: int, story: bool) -> Vector2i:
	if story:
		return Vector2i(401, 400)
	return Vector2i(321 + 20 * posmod(hash(Vector2i(planet_seed, 2909)), 5),
		320 + 20 * posmod(hash(Vector2i(planet_seed, 4099)), 7))


static func docks(radius: int) -> Array[int]:
	var list: Array[int] = [-20, -10, 0, 10, 20]
	if radius <= HALF_WIDTH:
		return list
	for x in range(40, radius - 7, 20):
		list.push_front(-x)
		list.append(x)
	return list


static func special_sites(_seed_id: int, _story: bool) -> Array[Vector2i]:
	return Habitats.Routes.FIXED_BEDS.duplicate()


static func vault_column(planet_seed: int, wide: bool = false) -> int:
	if wide:
		var slot := posmod(hash(Vector2i(planet_seed, 814)), 4)
		return (-1 if slot < 2 else 1) * (10 + 10 * (slot % 2))
	var roll := absi(hash(Vector2i(planet_seed, 817))) % 12
	return (7 + roll % 6) * (-1 if roll < 6 else 1)


func layer_name(y: int) -> String:
	if continental:
		return Habitats.NAMES[Habitats.zone_at(0, y, seed_id, 0)]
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


func _setup_prepare(planet_seed: int, planet_biome: int, local_day: int, state: Dictionary, warden: String = "") -> bool:
	seed_id = planet_seed
	biome = clampi(planet_biome, 0, 2)
	day = local_day
	_world = state
	_holes = state.get("tunnels", {})
	_gardens = {}
	protected_pedestals.clear()
	_art = null
	var layout: Dictionary = state.get("continent", {})
	continental = int(layout.get("version", 0)) == 1
	var story: bool = layout.get("story", false)
	var relief: Variant = layout.get("relief", 0)
	relief_seed = 0
	if continental and relief is int and relief > 0 and relief <= 99999999:
		relief_seed = 1 + posmod(hash(Vector2i(relief, seed_id)), 99999999)
	laws = {}
	law_sites.clear()
	if continental and not story and state.get("journey", false) and int(state.get("law_seed", 0)) > 0:
		laws = Laws.profile(state.law_seed)
	gravity = laws.get("gravity", 392.0)
	var size := dimensions(seed_id, story) if continental else Vector2i(WIDTH, DEPTH)
	width = size.x
	depth = size.y
	half_width = width / 2
	ceiling = depth - 24 if continental else CEILING
	stops = docks(half_width)
	Habitats.configure(seed_id, width, depth, story, layout.get("routes", 0))
	_grid.resize(width * (depth + 1))
	_grid.fill("rock")
	gate = Vector2i(vault_column(seed_id, continental), ceiling)
	vault = gate + Vector2i(0, 8)
	sluice = Sluice.new()
	sluice.configure(self, state, warden)
	_rng.seed = hash(Vector2i(seed_id, biome))
	var legacy := state.has("tunnels") or state.has("strata")
	var old_profile := not continental and int(state.get("geology", 1 if legacy else 2)) == 1
	state["geology"] = 1 if old_profile else 2
	mainland = null
	return old_profile


func _setup_stage_carve(old_profile: bool) -> void:
	if continental:
		mainland = Land.new(self, Habitats.layers(seed_id).chart.beds)
		mainland.shape(self)
	else:
		_cut_caves()
		if old_profile:
			_legacy_deposits()
		_arrange_stops()
	_make_vault()


func _setup_stage_routes() -> void:
	_support_lakes()
	_anchor_fragments()
	_weathering()
	_cistern()
	sites = Sites.new()
	sites.setup(self, _world)
	if mainland != null:
		mainland.connect_routes(self)
	preload("res://game/field/life_habitat.gd").nurseries(self, _world)


func _setup_stage_seams(old_profile: bool) -> void:
	if not old_profile:
		preload("res://game/world/seams.gd").new().generate(self)
	if mainland != null:
		mainland.stock(self)
		preload("res://game/world/loose_strata.gd").seed_beds(self)
		sluice.shape(self)
	hollows = []
	if mainland != null and _world.get("atlas", {}).get("gulf", false):
		hollows = preload("res://game/world/wind_hollows.gd").generate(self, _world)
		preload("res://game/world/shoulder_seams.gd").distribute(self, _world)
	volume = Relief.new(_grid, width, gate, seed_id)


func _setup_stage_physics_and_life(do_sync: bool = true) -> void:
	var saved: Dictionary = _world.get("strata", {})
	physics = Strata.new()
	# The seed pod roots into the back wall, independent of the
	# two harvestable side stones. Its anchor can still be drilled.
	for site in law_sites:
		if site.kind == Laws.BLOOM:
			physics.mount[site.anchor.y * width + half_width + site.anchor.x] = true
	physics.native_roots(self)
	_restore(physics.protected_cells(saved))
	physics.setup(self, saved)
	sluice.prime(self)
	_spawn_life()
	if do_sync:
		sync_save()


func _report_progress(on_progress: Callable, pct: float, caption: String) -> void:
	if on_progress.is_valid():
		on_progress.call(pct, caption)


func setup(planet_seed: int, planet_biome: int, local_day: int, state: Dictionary, warden: String="") -> void:
	var old_profile := _setup_prepare(planet_seed, planet_biome, local_day, state, warden)
	_setup_stage_carve(old_profile)
	_setup_stage_routes()
	_setup_stage_seams(old_profile)
	_setup_stage_physics_and_life(true)


func setup_async(planet_seed: int, planet_biome: int, local_day: int, state: Dictionary, warden: String = "",
		tree: SceneTree = null, on_progress: Callable = Callable(), sync_after: bool = true) -> void:
	var old_profile := _setup_prepare(planet_seed, planet_biome, local_day, state, warden)
	_report_progress(on_progress, 0.15, "地层与溶洞雕琢...")
	if tree != null:
		await tree.process_frame
	_setup_stage_carve(old_profile)
	_report_progress(on_progress, 0.38, "湖泊与通道联通...")
	if tree != null:
		await tree.process_frame
	_setup_stage_routes()
	_report_progress(on_progress, 0.62, "矿脉与宝藏分布...")
	if tree != null:
		await tree.process_frame
	_setup_stage_seams(old_profile)
	_report_progress(on_progress, 0.82, "岩层稳定与生物群落...")
	if tree != null:
		await tree.process_frame
	_setup_stage_physics_and_life(sync_after)
	_report_progress(on_progress, 0.95, "视觉图集与视野初始化...")
	if tree != null:
		await tree.process_frame
	if DisplayServer.get_name() != "headless" and _art == null:
		_art = Artwork.new()
	if sync_after:
		_report_progress(on_progress, 1.0, "准备就绪！")



func sync_save() -> void:
	if not laws.is_empty():Laws.markers(self)
	if sluice.id: _world["sluice"]=sluice.packed()
	_world["tunnels"] = _holes
	_world["strata"] = physics.packed()


func tile(x: int, y: int) -> String:
	if absi(x) > half_width or y > depth:
		return "bedrock"
	if y < 0:
		return "air"
	return _grid[y * width + half_width + x]


func solid(x: int, y: int) -> bool:
	return tile(x, y) not in PASSABLE


func set_pedestal(x: int, y: int, kind: String = "dense") -> void:
	if absi(x) > half_width or y < 1 or y >= depth:
		return
	var idx := y * width + half_width + x
	var cell := Vector2i(x, y)
	protected_pedestals[cell] = true
	var cur := _grid[idx]
	if cur == "bedrock" or cur == "gate":
		return
	# cavern_art.gd skips standalone site_* tiles, so default site_wall requests to dense plinth stone.
	var solid_kind := "dense" if (kind.is_empty() or kind.begins_with("site_") or kind in PASSABLE) else kind
	_grid[idx] = solid_kind
	_holes.erase(str(idx))
	if volume != null:
		volume.place(idx)
	if physics != null:
		physics.liquid.erase(idx)
		physics.falling.erase(idx)
		physics._awake.erase(idx)
		physics.placed.erase(idx)
		physics.mount[idx] = true
	_changed(idx)


func hardness(x: int, y: int) -> float:
	if protected_pedestals.has(Vector2i(x, y)):
		return -1.0
	var kind:=tile(x,y)
	var base:float=DRILL_TIME.get(kind,-1.0)
	if not continental or kind not in ["rock","stone","obsidian","dense","ore","crystal","chip","relic"]:
		return base
	# Pressure rises continuously. A slowly undulating bedding plane
	# keeps adjacent cuts coherent and avoids per-block noise.
	var pressure:=clampf((y-8.0)/maxf(1,depth-8),0.0,1.0)
	var fold:=sin(x*.27+y*.46+seed_id%13)*sin(x*.075-y*.24)
	match kind:
		"rock":base=.205
		"stone":base=.32
		"dense":base=.68
		"ore":base=.41
	if not laws.is_empty():base*=Laws.hardness(self,x,y,kind)
	return base*(1.0+pressure*.36+fold*.075)


func dig(x: int, y: int) -> void:
	if protected_pedestals.has(Vector2i(x, y)) or hardness(x, y) < 0:
		return
	var index := y * width + half_width + x
	if continental and (_grid[index] in ["icicle","spire"] or (_grid[index]=="crystal" and y>35)):
		preload("res://game/world/loose_strata.gd").shatter(self,Vector2i(x,y),_grid[index])
	if not laws.is_empty():Laws.cut(self,Vector2i(x,y))
	_release(index)
	physics.cut(index)


func _release(index: int) -> void:
	_holes[str(index)] = day
	_grid[index] = "air"
	volume.cut(index)
	_changed(index)


func _changed(index: int) -> void:
	if _art != null:
		_art.invalidate(index % width - half_width, index / width)


func can_break_support(x: int, y: int) -> bool:
	if protected_pedestals.has(Vector2i(x, y)):
		return false
	return y > 0 and y < depth and absi(x) < half_width and tile(x, y) in ["rock", "dense"]


func fluid_level(x: int, y: int) -> float:
	if absi(x) > half_width or y < 0 or y > depth:
		return 0.0
	return physics.level(y * width + half_width + x)


func fluid_at(p: Vector2) -> String:
	var x := floori(p.x / TILE)
	var y := floori(p.y / TILE)
	var fill := fluid_level(x, y)
	var i:=y*width+half_width+x
	if fill<=0:
		# The stone face lies partway into its tile while falling. Its
		# trailing jet occupies only the open headroom above the face.
		if absi(x)<=half_width and y>0 and y<=depth and physics.falling.has(i):
			var trail:=physics.stream(i-width)
			if trail and trail.touches(p.x-x*TILE,p.y-(y-1)*TILE):
				return tile(x,y-1)
		return "air"
	var flow:=physics.stream(i)
	if flow:
		if flow.touches(p.x-x*TILE,p.y-y*TILE):return tile(x,y)
		if flow.falling:return "air"
	return tile(x, y) if p.y >= (y + 1 - fill) * TILE else "air"


func standing_fluid_at(p: Vector2) -> String:
	var x := floori(p.x / TILE)
	var y := floori(p.y / TILE)
	var fill := fluid_level(x, y)
	if fill <= 0.0:
		return "air"
	var flow := physics.stream(y * width + half_width + x)
	if flow and flow.falling:
		return "air"
	return tile(x, y) if p.y >= (y + 1 - fill) * TILE else "air"


func falling_at(x: int, y: int) -> String:
	if absi(x) > half_width or y < 0 or y > depth:
		return "air"
	return physics.falling.get(y * width + half_width + x, {}).get("kind", "air")


func step(dt: float) -> Array:
	return physics.step(self, dt)


func lift_pillars() -> void:
	if physics.released:
		return
	physics.released = true
	if sluice.id and not sluice.old_room:return
	for side in [-6, 6]:
		for j in range(2):
			var index: int = (vault.y - j) * width + half_width + gate.x + side
			if _grid[index] == "air" and not physics.falling.has(index):
				physics.install(self, index, "rock" if j == 0 else "dense")


func render(c: CanvasItem, cam: Vector2, player: Vector2, t: float) -> void:
	if _art == null:
		_art = Artwork.new()
	_art.render(self, c, cam.round(), player, t)


func foreground(c: CanvasItem, cam: Vector2, player: Vector2, t: float) -> void:
	if _art != null:
		_art.foreground(self, c, cam.round(), player, t)


func _put(x: int, y: int, kind: String) -> void:
	if absi(x) <= half_width and y >= 0 and y <= depth:
		_grid[y * width + half_width + x] = kind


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


func _passage(a: Vector2i, b: Vector2i, span: int) -> void:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
	var bend := _rng.randf_range(-2.2, 2.2)
	var side := Vector2(b - a).normalized().orthogonal()
	for i in range(steps + 1):
		var f := float(i) / maxf(1.0, steps)
		var p := (Vector2(a).lerp(Vector2(b), f) + side * (bend * sin(PI * f))).round()
		for u in range(span):
			for v in range(2):
				if p.y + v >= 2:
					_put(int(p.x) + u, int(p.y) + v, "air")


func _cut_caves() -> void:
	# Each horizon contains an offset chain of lakes and pockets, with a
	# handful of crooked fissures connecting it to the layer above.
	var last: Array[Vector2i] = []
	for stratum: int in [5, 14, 25, 37, 48, 61, 74]:
		var row: Array[Vector2i] = []
		var x := -45 + _rng.randi_range(0, 6)
		while x <= 46:
			var p := Vector2i(x, stratum + _rng.randi_range(-2, 2))
			if not row.is_empty() and _rng.randf() < 0.63:
				_passage(row.back(), p, 2)
			if not last.is_empty() and _rng.randf() < 0.45:
				_passage(last[mini(last.size() - 1, row.size())], p, _rng.randi_range(2, 3))
			row.append(p)
			x += _rng.randi_range(13, 18)
		for p in row:
			var water := ""
			if stratum == 14 and (absi(p.x) <= 10 or _rng.randf() < 0.57):
				water = "water"
			elif stratum == 25 and (absi(p.x) <= 10 or _rng.randf() < 0.56):
				water = "swamp"
			elif stratum == 37 and (absi(p.x) > 3 or _rng.randf() < 0.24):
				water = "lava"
			elif stratum >= 60 and _rng.randf() < 0.36:
				water = "water" if _rng.randf() > 0.5 else "lava"
			var rx := _rng.randi_range(4, 8)
			var ry := _rng.randi_range(2, 3) if stratum == 5 else _rng.randi_range(3, 5)
			_chamber(p.x, p.y, rx, ry, water, p.y + ry - _rng.randi_range(1, 2))
		last = row
	# Tiny isolated air pockets vary the silhouettes between larger rooms.
	for i in range(32):
		_chamber(_rng.randi_range(-47, 47), _rng.randi_range(7, 77), 2, 1)


func _legacy_deposits() -> void:
	# Vein lengths favour small, readable clusters over checkerboard ore.
	var deposits := [
		["stone", 260, 1, 80, 4], ["ore", 205, 1, 80, 3],
		["cap", 140, 1, 31, 2], ["spice", 90, 2, 39, 2],
		["crystal", 170, 7, 80, 3], ["chip", 58, 12, 80, 1],
		["relic", 45, 16, 80, 1], ["eel", 65, 9, 31, 1],
	]
	for vein in deposits:
		for attempt in range(vein[1]):
			var x := _rng.randi_range(-half_width, half_width)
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
	_gardens[y * width + half_width + x] = cycle


func _arrange_stops() -> void:
	# A hand-shaped starter pocket below every possible landing site prevents
	# bad rolls. The centre shaft never closes. Lateral buds grow back.
	_nurseries.clear()
	for x in range(-20, 21, 10):
		var side := -1 if _rng.randf() < 0.5 else 1
		var floor_y := _rng.randi_range(6, 8)
		# Both banks of the first cistern need a level approach. Keep the
		# random draws above so the other three shafts retain their layouts.
		if x == 0 or x == 10:
			side = -1 if x == 0 else 1
			floor_y = 7
		_nurseries.append(Vector2i(x + 3 * side, floor_y - 1))
		for u in range(-3, 4):
			for y in range(3, floor_y):
				_put(x + u, y, "air")
			if not solid(x + u, floor_y):
				_put(x + u, floor_y, "rock")
		_put(x, 0, "rock")
		_put(x, 1, "cap")
		_put(x, 2, "ore")
		if _world.geology == 2:
			# A hanging seam needs a solid shoulder on either side of the
			# winch. Reserve them before springs and ruins are generated.
			for direction in [-2,-1,1,2]:
				if not solid(x+direction, 2):
					_put(x+direction, 2, "rock")
			# Shape a thick, tapering lip under the nursery. The next
			# chamber can otherwise cut right up to the floor, leaving
			# only isolated points on which supplies could grow.
			for dx in range(-3,4):
				var lip:=3-absi(dx-side)/2
				for below in range(1,lip+1):
					if tile(x+dx,floor_y+below) != "air":
						if not solid(x+dx,floor_y+below):break
						continue
					_put(x+dx,floor_y+below,"rock")
		_put(x, floor_y, "stone")
		_put(x, floor_y + 1, "ore")
		_put(x - side, _rng.randi_range(1, 2), "stone")
		_garden(x + 2 * side, 1, "ore", 1)
		_garden(x + 3 * side, floor_y + 1, "spice", 1)
		_garden(x - (1 if x == 10 else 3) * side, floor_y, "cap", 1)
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
		for y in range(ceiling, vault.y + 2):
			var border := dx == 9 or y == ceiling or y == vault.y + 1
			_put(x, y, "bedrock" if border else "air")
		if dx <= 2:
			_put(x, ceiling, "gate")
		if dx <= 5:
			for y in range(ceiling - 3, ceiling):
				_put(x, y, "air")


func _support_lakes() -> void:
	# A shaft carved subsequently can intersect a lake. Give the initial
	# pool a visible mineral basin rather than leaving suspended liquid.
	for y in range(9, depth + 1):
		for x in range(-half_width, half_width + 1):
			var current := _grid[y * width + x + half_width]
			if current != "water" and current != "lava" and current != "swamp":
				continue
			if y + 1 >= ceiling - 3 and y <= ceiling and absi(x - gate.x) <= 5:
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
	for y in range(8, depth):
		for x in range(-half_width + 1, half_width):
			var index := y * width + x + half_width
			if _grid[index] in PASSABLE or _grid[index] == "bedrock" or y == ceiling:
				continue
			if _grid[index - width] not in PASSABLE or _grid[index + width] not in PASSABLE:
				continue
			if _grid[index - 1] not in PASSABLE or _grid[index + 1] not in PASSABLE:
				continue
			if y < ceiling and y > ceiling - 9 and absi(x - gate.x) <= 5:
				continue
			var end := y + 1
			while end <= y + 6 and not solid(x, end):
				end += 1
			if end <= y + 6:
				for v in range(y + 1, end):
					_put(x, v, "rock")
					if v > y + 2 and not solid(x - 1, v):
						_put(x - 1, v, "rock")


func _weathering() -> void:
	for y in range(depth + 1):
		var line := y * width
		_grid[line] = "bedrock"
		_grid[line + width - 1] = "bedrock"
		if y < 2:
			continue
		for x in range(1, width - 1):
			var i := line + x
			if y == depth:
				_grid[i] = "bedrock"
			elif _grid[i] == "rock" and absi(hash(Vector2i(i, seed_id))) % 100 < (4 if y < 20 else 8):
				_grid[i] = "dense"


func _cistern() -> void:
	# One point of attachment at (3,6). The gangue cup and its blue-grey
	# keystone are physically separate from both banks and the roof.
	for x in range(4, 8):
		_put(x, 1, "rock")
		_put(x, 2, "air")
		for y in range(3, 6):
			_put(x, y, "rock" if x in [4, 7] else "water")
		_put(x, 6, "dense" if x == 6 else "rock")
		for y in range(7, 14):
			_put(x, y, "rock" if y == 10 else "air")
		if x != 7:
			_put(x, 14, "rock")
	_put(3, 6, "rock")
	for x in [3, 8]:
		for y in range(7, 15):
			if not solid(x, y):
				_put(x, y, "rock")
	# The right bank must have actual contact with the native massif.
	for x in range(3, 9):
		if not solid(x, 14):
			_put(x, 14, "rock")
	_put(4, 14, "bedrock")


func fracture_doors() -> void:
	# Only a live generator can unlatch the lateral plugs. On the next dive
	# the same two doors are restored before replaying all actual excavations.
	if _world.get("fractured_doors",false):return
	_world.fractured_doors=true
	_release_doors()


func _release_doors() -> void:
	for side in [-9,9]:
		var x:int=gate.x+side
		for y in range(ceiling+1,vault.y+1):
			if tile(x,y)=="bedrock":
				_grid[y*width+half_width+x]="dense"
				_changed(y*width+half_width+x)


func _restore(protected: Dictionary) -> void:
	if _world.get("fractured_doors",false):_release_doors()
	# A recovery cache takes precedence over regrowth, even across many days.
	for cache in _world.get("caches", []):
		for y in range(int(cache.y) - 1, int(cache.y) + 2):
			for x in range(int(cache.x) - 1, int(cache.x) + 2):
				protected[y * width + half_width + x] = true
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
	if mainland != null:
		mainland.populate(self, day)
		return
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
	for floor_y in range(6, depth, 5):
		var col_step := 5 if floor_y >= 28 else (7 if floor_y >= 16 else 10)
		for column in range(-47, 46, col_step):
			for trial in range(12):
				var x := _rng.randi_range(column, mini(45, column + col_step - 1))
				var y := _rng.randi_range(floor_y - 1, mini(depth - 2, floor_y + 3))
				if y >= ceiling - 2 and y <= vault.y and absi(x - vault.x) <= 9:
					continue
				if y < 10 and absi(x) < 28:
					continue
				if tile(x, y) != "air" or tile(x, y - 1) != "air":
					continue
				if not solid(x, y + 1) or (solid(x - 1, y) and solid(x + 1, y)):
					continue
				var kind: String = fauna[biome][_rng.randi_range(0, 2)]
				if y >= 28 and _rng.randf() < 0.56:
					kind = "golem"
				elif y >= 18 and y < 28:
					kind = "slime" if _rng.randf() < 0.72 else "bat"
				elif y < 12:
					kind = "crab"
				spawns.append({"x": x, "y": y, "kind": kind})
				break
