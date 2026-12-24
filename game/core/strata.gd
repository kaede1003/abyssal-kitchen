extends RefCounted
## Per-stratum exploration tracking across the 5 canonical underground dungeon layers.
## Combines fog-of-war coverage (68%), landmark/ruin/elite discoveries (22%), and
## depth penetration (10%) so players are encouraged to explore 30%–70% of each
## stratum rather than rushing a single vertical shaft.

const Caverns = preload("res://game/world/caverns.gd")
const Districts = preload("res://game/core/districts.gd")

const LAYERS := [
	{"id": 1, "name": "表层荧苔层", "min_m": 0,    "max_m": 300,  "min_row": 1,   "max_row": 60,  "target_pct": 35, "band_tiles": 2200, "landmarks": ["event/rescue", "event/tune", "ruin/R001", "ruin/R002", "elite/26"]},
	{"id": 2, "name": "暗河潮窟层", "min_m": 300,  "max_m": 700,  "min_row": 60,  "max_row": 140, "target_pct": 40, "band_tiles": 3200, "landmarks": ["event/fossil", "event/pollinate", "ruin/R003", "ruin/R004", "ruin/R005", "elite/58"]},
	{"id": 3, "name": "毒沼晶窟层", "min_m": 700,  "max_m": 1200, "min_row": 140, "max_row": 240, "target_pct": 42, "band_tiles": 3800, "landmarks": ["event/forge", "harvest/antitoxin", "ruin/R006", "ruin/R007", "ruin/R008", "ruin/R009", "elite/92"]},
	{"id": 4, "name": "熔脊古械层", "min_m": 1200, "max_m": 1600, "min_row": 240, "max_row": 320, "target_pct": 42, "band_tiles": 3200, "landmarks": ["event/cargo", "event/lens", "ruin/R010", "ruin/R011", "ruin/R012"]},
	{"id": 5, "name": "圣殿裂隙层", "min_m": 1600, "max_m": 2000, "min_row": 320, "max_row": 400, "target_pct": 30, "band_tiles": 2000, "landmarks": ["boss"]},
]

const ACTIVE_HALF_SPAN := 115
const SHAFT_HALF_SPAN := 14
const SHAFT_FOG_WEIGHT := 0.35
const FOG_WEIGHT := 68.0
const LANDMARK_STEP := 11.0
const LANDMARK_CAP := 22.0
const DEPTH_WEIGHT := 10.0


static func stratum_for_depth(depth_m: int) -> int:
	if depth_m < 300:
		return 1
	if depth_m < 700:
		return 2
	if depth_m < 1200:
		return 3
	if depth_m < 1600:
		return 4
	return 5


static func layer_info(stratum_id: int) -> Dictionary:
	return LAYERS[clampi(stratum_id - 1, 0, LAYERS.size() - 1)]


static func _has_landmark(s: Dictionary, key: String) -> bool:
	if key == "boss":
		return bool(s.get("boss_dead", false))
	var disc: Variant = s.get("discoveries", {})
	if disc is Dictionary and disc.has(key):
		return true
	var world: Variant = s.get("world", {})
	if not world is Dictionary:
		return false
	var atlas: Variant = world.get("atlas", {})
	if atlas is Dictionary:
		var traces: Variant = atlas.get("traces", {})
		if traces is Dictionary and traces.has(key):
			return true
	var slash := key.find("/")
	if slash <= 0:
		return false
	var kind := key.substr(0, slash)
	var id := key.substr(slash + 1)
	match kind:
		"event":
			var ex: Variant = world.get("expeditions", {})
			return ex is Dictionary and ex.has(id)
		"elite":
			var el: Variant = world.get("elites", {})
			return el is Dictionary and bool(el.get(id, false))
		"harvest":
			var sv: Variant = world.get("salvage", {})
			return sv is Dictionary and sv.has(id)
		"ruin":
			var sites: Variant = world.get("sites", {})
			if sites is Dictionary:
				var prog: Variant = sites.get("progress", {})
				if prog is Dictionary and prog.has(id):
					var row: Variant = prog[id]
					return row is Dictionary and bool(row.get("looted", false))
	return false


static func _landmark_bonus(s: Dictionary, layer: Dictionary) -> float:
	var found := 0
	for lm in layer.landmarks:
		if _has_landmark(s, str(lm)):
			found += 1
	return minf(LANDMARK_CAP, float(found) * LANDMARK_STEP)


static func _depth_bonus(s: Dictionary, layer: Dictionary, is_continental: bool, cave_depth: int) -> float:
	var stat_deep := int(s.get("stats", {}).get("deepest", 0))
	var dive_deep := int(s.get("dive", {}).get("deepest", 0))
	var deepest_tiles := maxi(stat_deep, dive_deep)
	var eff_m: float
	if is_continental:
		eff_m = float(deepest_tiles * Caverns.CONTINENT_METERS_PER_TILE)
	else:
		eff_m = float(deepest_tiles) * (2000.0 / maxf(1.0, float(cave_depth)))
	var min_m := float(layer.min_m)
	var max_m := float(layer.max_m)
	return clampf((eff_m - min_m) / maxf(1.0, max_m - min_m), 0.0, 1.0) * DEPTH_WEIGHT


static func _fog_ratio(layer: Dictionary, width: int, depth: int, half_width: int, is_continental: bool, seen: PackedByteArray) -> float:
	if width <= 0 or depth <= 0 or seen.size() < width * (depth + 1):
		return 0.0
	var x_lo := maxi(-half_width, -ACTIVE_HALF_SPAN)
	var x_hi := mini(half_width, ACTIVE_HALF_SPAN)
	var col_lo := x_lo + half_width
	var col_hi_excl := x_hi + half_width + 1
	var span_w := maxi(0, col_hi_excl - col_lo)
	if span_w <= 0:
		return 0.0

	var row_lo: int
	var row_hi: int
	var band_tiles: float
	if is_continental and depth == 400:
		row_lo = clampi(int(layer.min_row), 1, depth)
		row_hi = clampi(int(layer.max_row), row_lo, depth + 1)
		band_tiles = float(layer.band_tiles)
	else:
		var scale_r := float(depth) / 400.0
		row_lo = clampi(roundi(float(layer.min_row) * scale_r), 1, depth)
		row_hi = clampi(roundi(float(layer.max_row) * scale_r), row_lo, depth + 1)
		band_tiles = maxf(1.0, float(layer.band_tiles) * (float(span_w) / 231.0) * scale_r)

	var shaft_lo := maxi(col_lo, -SHAFT_HALF_SPAN + half_width)
	var shaft_hi_excl := mini(col_hi_excl, SHAFT_HALF_SPAN + half_width + 1)
	var shaft_w := maxi(0, shaft_hi_excl - shaft_lo)
	var weighted_seen := 0.0
	for y in range(row_lo, row_hi):
		var base := y * width
		var total_seen := span_w - seen.slice(base + col_lo, base + col_hi_excl).count(0)
		var central_seen := 0
		if shaft_w > 0:
			central_seen = shaft_w - seen.slice(base + shaft_lo, base + shaft_hi_excl).count(0)
		var lateral_seen := total_seen - central_seen
		weighted_seen += float(lateral_seen) + float(central_seen) * SHAFT_FOG_WEIGHT
	return clampf(weighted_seen / maxf(1.0, band_tiles), 0.0, 1.0)


static func _compute_layer_pct(s: Dictionary, layer: Dictionary, width: int, depth: int, half_width: int, is_continental: bool, seen: PackedByteArray) -> int:
	var fog_r := _fog_ratio(layer, width, depth, half_width, is_continental, seen)
	var lm := _landmark_bonus(s, layer)
	var dep := _depth_bonus(s, layer, is_continental, depth)
	return clampi(roundi(fog_r * FOG_WEIGHT + lm + dep), 0, 100)


static func _cave_dims_from_state(s: Dictionary) -> Dictionary:
	var world: Dictionary = s.get("world", {})
	var layout: Dictionary = world.get("continent", {})
	var is_cont := int(layout.get("version", 0)) == 1
	if not is_cont:
		return {"width": Caverns.WIDTH, "depth": Caverns.DEPTH, "half_width": Caverns.HALF_WIDTH, "continental": false}
	var story := bool(layout.get("story", false))
	var seed_id := Districts.active_seed(s)
	var dims := Caverns.dimensions(seed_id, story)
	return {"width": dims.x, "depth": dims.y, "half_width": dims.x / 2, "continental": true}


static func _write_cache(s: Dictionary, width: int, depth: int, half_width: int, is_continental: bool, seen: PackedByteArray) -> void:
	if s.is_empty():
		return
	var world: Dictionary = s.get_or_add("world", {})
	var cache: Dictionary = world.get_or_add("stratum_exp", {})
	var has_atlas := world.has("atlas") and world.atlas is Dictionary
	var atlas_cache: Dictionary = world.atlas.get_or_add("stratum_exp", {}) if has_atlas else {}
	for layer in LAYERS:
		var key := str(layer.id)
		var computed := _compute_layer_pct(s, layer, width, depth, half_width, is_continental, seen)
		var prev := int(cache.get(key, 0))
		if has_atlas:
			prev = maxi(prev, int(atlas_cache.get(key, 0)))
		var best := clampi(maxi(prev, computed), 0, 100)
		cache[key] = best
		if has_atlas:
			atlas_cache[key] = best


static func record_seen(s: Dictionary, cave, seen: PackedByteArray) -> void:
	if s.is_empty() or cave == null:
		return
	_write_cache(s, int(cave.width), int(cave.depth), int(cave.half_width), bool(cave.continental), seen)


static func refresh_state(s: Dictionary) -> void:
	if s.is_empty():
		return
	var world: Variant = s.get("world", {})
	if not world is Dictionary:
		return
	var dims := _cave_dims_from_state(s)
	var b64 := str(world.get("seen", ""))
	var raw := Marshalls.base64_to_raw(b64) if not b64.is_empty() else PackedByteArray()
	_write_cache(s, int(dims.width), int(dims.depth), int(dims.half_width), bool(dims.continental), raw)


static func stratum_pct(s: Dictionary, stratum_id: int) -> int:
	if s.is_empty():
		return 0
	var id := clampi(stratum_id, 1, LAYERS.size())
	var key := str(id)
	var layer: Dictionary = LAYERS[id - 1]
	var world: Variant = s.get("world", {})
	var cached := -1
	if world is Dictionary:
		var wexp: Variant = world.get("stratum_exp", {})
		if wexp is Dictionary and wexp.has(key):
			cached = maxi(cached, int(wexp[key]))
		var atlas: Variant = world.get("atlas", {})
		if atlas is Dictionary:
			var aexp: Variant = atlas.get("stratum_exp", {})
			if aexp is Dictionary and aexp.has(key):
				cached = maxi(cached, int(aexp[key]))
	if cached >= 0:
		var is_cont := world is Dictionary and int(world.get("continent", {}).get("version", 0)) == 1
		var cdepth := 400 if is_cont else Caverns.DEPTH
		var floor_pct := roundi(_landmark_bonus(s, layer) + _depth_bonus(s, layer, is_cont, cdepth))
		return clampi(maxi(cached, floor_pct), 0, 100)
	var dims := _cave_dims_from_state(s)
	var b64 := str(world.get("seen", "")) if world is Dictionary else ""
	var raw := Marshalls.base64_to_raw(b64) if not b64.is_empty() else PackedByteArray()
	return _compute_layer_pct(s, layer, int(dims.width), int(dims.depth), int(dims.half_width), bool(dims.continental), raw)


static func overall_pct(s: Dictionary) -> int:
	var total := 0
	for layer in LAYERS:
		total += stratum_pct(s, int(layer.id))
	return clampi(roundi(float(total) / float(LAYERS.size())), 0, 100)


static func all_progress(s: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for layer in LAYERS:
		var id := int(layer.id)
		var pct := stratum_pct(s, id)
		var target := int(layer.target_pct)
		rows.append({
			"id": id,
			"name": str(layer.name),
			"min_m": int(layer.min_m),
			"max_m": int(layer.max_m),
			"pct": pct,
			"target_pct": target,
			"cleared": pct >= target,
		})
	return rows
