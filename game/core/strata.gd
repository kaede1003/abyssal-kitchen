extends RefCounted
## Per-stratum exploration tracking across the 5 canonical underground dungeon layers.
## Combines fog-of-war coverage (55%), ALL landmark/ruin/event/harvest/elite/boss
## discoveries (25%, or 37% when a layer has no story quests), layer story quests
## (12%), and depth penetration (8%). Reaching 100% strictly requires clearing fog
## (>= 98%), full depth (>= 99%), ALL landmarks, and ALL layer story quests.

const Caverns = preload("res://game/world/caverns.gd")
const Districts = preload("res://game/core/districts.gd")

const LAYERS := [
	{"id": 1, "name": "表层荧苔层", "min_m": 0,    "max_m": 300,  "min_row": 1,   "max_row": 60,  "target_pct": 35, "band_tiles": 3400, "landmarks": ["event/rescue", "event/tune", "ruin/R001", "ruin/R002", "elite/26", "midboss/tortoise"], "story_quests": ["story_s1_lightroot", "story_s1_survey", "story_rope_lv2"]},
	{"id": 2, "name": "暗河潮窟层", "min_m": 300,  "max_m": 700,  "min_row": 60,  "max_row": 140, "target_pct": 40, "band_tiles": 5000, "landmarks": ["event/fossil", "event/pollinate", "ruin/R003", "ruin/R004", "ruin/R005", "elite/58", "midboss/jelly"], "story_quests": ["story_s2_sluice", "story_s2_caverns", "story_rope_lv3"]},
	{"id": 3, "name": "毒沼晶窟层", "min_m": 700,  "max_m": 1200, "min_row": 140, "max_row": 240, "target_pct": 42, "band_tiles": 6000, "landmarks": ["event/forge", "harvest/antitoxin", "ruin/R006", "ruin/R007", "ruin/R008", "ruin/R009", "elite/92", "midboss/chronomoth"], "story_quests": ["story_s3_prism", "story_s3_moth", "story_rope_lv4"]},
	{"id": 4, "name": "熔脊古械层", "min_m": 1200, "max_m": 1600, "min_row": 240, "max_row": 320, "target_pct": 42, "band_tiles": 5000, "landmarks": ["event/cargo", "event/lens", "ruin/R010", "ruin/R011", "ruin/R012", "midboss/arachnid"], "story_quests": ["story_s4_magrail", "story_s4_arachnid", "story_s4_sanctum"]},
	{"id": 5, "name": "圣殿裂隙层", "min_m": 1600, "max_m": 2000, "min_row": 320, "max_row": 400, "target_pct": 30, "band_tiles": 3200, "landmarks": ["boss"], "story_quests": ["story_s5_altars", "story_s5_guardian", "story_s5_banquet"]},
]

const ACTIVE_HALF_SPAN := 192
const SHAFT_HALF_SPAN := 14
const SHAFT_FOG_WEIGHT := 0.35
const FOG_WEIGHT := 55.0
const LANDMARK_WEIGHT := 25.0
const QUEST_WEIGHT := 12.0
const DEPTH_WEIGHT := 8.0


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
		"midboss":
			var mb: Variant = world.get("midbosses", {})
			if mb is Dictionary and bool(mb.get(id, false)):
				return true
			var def: Variant = world.get("midboss_defeated", {})
			return def is Dictionary and bool(def.get(id, false))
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


static func _has_story_quest(s: Dictionary, qid: String) -> bool:
	var sq: Variant = s.get("story_quests", {})
	return sq is Dictionary and sq.has(qid)


static func _landmark_counts(s: Dictionary, layer: Dictionary) -> Dictionary:
	var list: Array = layer.get("landmarks", [])
	var found := 0
	for lm in list:
		if _has_landmark(s, str(lm)):
			found += 1
	return {"found": found, "total": list.size()}


static func _quest_counts(s: Dictionary, layer: Dictionary) -> Dictionary:
	var list: Array = layer.get("story_quests", [])
	var found := 0
	for qid in list:
		if _has_story_quest(s, str(qid)):
			found += 1
	return {"found": found, "total": list.size()}


static func _depth_ratio(s: Dictionary, layer: Dictionary, is_continental: bool, cave_depth: int) -> float:
	var stats: Variant = s.get("stats", {})
	var dive: Variant = s.get("dive", {})
	var stat_deep := int(stats.get("deepest", 0)) if stats is Dictionary else 0
	var dive_deep := int(dive.get("deepest", 0)) if dive is Dictionary else 0
	var deepest_tiles := maxi(stat_deep, dive_deep)
	var eff_m: float
	if is_continental:
		eff_m = float(deepest_tiles * Caverns.CONTINENT_METERS_PER_TILE)
	else:
		eff_m = float(deepest_tiles) * (2000.0 / maxf(1.0, float(cave_depth)))
	var min_m := float(layer.min_m)
	var max_m := float(layer.max_m)
	return clampf((eff_m - min_m) / maxf(1.0, max_m - min_m), 0.0, 1.0)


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
		band_tiles = maxf(1.0, float(layer.band_tiles) * (float(span_w) / float(ACTIVE_HALF_SPAN * 2 + 1)) * scale_r)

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


static func _pct_from_fog(s: Dictionary, layer: Dictionary, fog_r: float, is_continental: bool, cave_depth: int) -> int:
	var eff_fog := clampf(fog_r, 0.0, 1.0)
	var lm_counts := _landmark_counts(s, layer)
	var q_counts := _quest_counts(s, layer)
	var found_lm := int(lm_counts.found)
	var total_lm := int(lm_counts.total)
	var found_q := int(q_counts.found)
	var total_q := int(q_counts.total)
	var lm_weight := LANDMARK_WEIGHT + (QUEST_WEIGHT if total_q == 0 else 0.0)
	var q_weight := QUEST_WEIGHT if total_q > 0 else 0.0
	var lm_bonus := (float(found_lm) / float(total_lm)) * lm_weight if total_lm > 0 else 0.0
	var q_bonus := (float(found_q) / float(total_q)) * q_weight if total_q > 0 else 0.0
	var dep_r := _depth_ratio(s, layer, is_continental, cave_depth)
	var all_lm_done := total_lm == 0 or found_lm >= total_lm
	var all_q_done := total_q == 0 or found_q >= total_q
	var raw := eff_fog * FOG_WEIGHT + lm_bonus + q_bonus + dep_r * DEPTH_WEIGHT
	var pct := clampi(roundi(raw), 0, 100)
	if pct >= 100 and not (eff_fog >= 0.98 and all_lm_done and all_q_done and dep_r >= 0.99):
		pct = 99
	return pct


static func _compute_layer_pct(s: Dictionary, layer: Dictionary, width: int, depth: int, half_width: int, is_continental: bool, seen: PackedByteArray) -> int:
	var fog_r := _fog_ratio(layer, width, depth, half_width, is_continental, seen)
	return _pct_from_fog(s, layer, fog_r, is_continental, depth)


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
	var fog_cache: Dictionary = world.get_or_add("stratum_fog", {})
	var has_atlas := world.has("atlas") and world.atlas is Dictionary
	var atlas_cache: Dictionary = world.atlas.get_or_add("stratum_exp", {}) if has_atlas else {}
	var atlas_fog_cache: Dictionary = world.atlas.get_or_add("stratum_fog", {}) if has_atlas else {}
	var has_live_fog := width > 0 and depth > 0 and seen.size() >= width * (depth + 1)
	for layer in LAYERS:
		var key := str(layer.id)
		var has_fog_key := fog_cache.has(key) or (has_atlas and atlas_fog_cache.has(key))
		var best_fog := 0.0
		if fog_cache.has(key):
			best_fog = maxf(best_fog, float(fog_cache[key]))
		if has_atlas and atlas_fog_cache.has(key):
			best_fog = maxf(best_fog, float(atlas_fog_cache[key]))
		if has_live_fog:
			best_fog = maxf(best_fog, _fog_ratio(layer, width, depth, half_width, is_continental, seen))
		best_fog = clampf(best_fog, 0.0, 1.0)
		if has_live_fog or has_fog_key:
			fog_cache[key] = best_fog
			if has_atlas:
				atlas_fog_cache[key] = best_fog
		var computed := _pct_from_fog(s, layer, best_fog, is_continental, depth)
		var prev := int(cache.get(key, 0))
		if has_atlas:
			prev = maxi(prev, int(atlas_cache.get(key, 0)))
		var best := clampi(maxi(prev, computed), 0, 100)
		if best >= 100 and computed < 100:
			best = 99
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
	var dims := _cave_dims_from_state(s)
	var has_fog_cache := false
	var best_fog_r := 0.0
	var legacy_exp := -1
	if world is Dictionary:
		var wfog: Variant = world.get("stratum_fog", {})
		if wfog is Dictionary and wfog.has(key):
			has_fog_cache = true
			best_fog_r = maxf(best_fog_r, float(wfog[key]))
		var wexp: Variant = world.get("stratum_exp", {})
		if wexp is Dictionary and wexp.has(key):
			legacy_exp = maxi(legacy_exp, int(wexp[key]))
		var atlas: Variant = world.get("atlas", {})
		if atlas is Dictionary:
			var afog: Variant = atlas.get("stratum_fog", {})
			if afog is Dictionary and afog.has(key):
				has_fog_cache = true
				best_fog_r = maxf(best_fog_r, float(afog[key]))
			var aexp: Variant = atlas.get("stratum_exp", {})
			if aexp is Dictionary and aexp.has(key):
				legacy_exp = maxi(legacy_exp, int(aexp[key]))
		var b64 := str(world.get("seen", ""))
		if not b64.is_empty():
			var raw := Marshalls.base64_to_raw(b64)
			if raw.size() >= int(dims.width) * (int(dims.depth) + 1):
				best_fog_r = maxf(best_fog_r, _fog_ratio(layer, int(dims.width), int(dims.depth), int(dims.half_width), bool(dims.continental), raw))
	var live_pct := _pct_from_fog(s, layer, best_fog_r, bool(dims.continental), int(dims.depth))
	if not has_fog_cache and legacy_exp >= 0:
		if live_pct >= 100:
			return 100
		return clampi(maxi(live_pct, mini(legacy_exp, 99)), 0, 99)
	return live_pct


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
