extends RefCounted
## Free-roam planetary surface simulation: diverse landforms, swaying flora,
## local residents with dialogue, finite-stock surface merchants, roaming
## surface creatures, dig-anywhere shaft entry, 19:00 opening clock, and
## single-unit All-Terrain Vehicle (ATV) with fuel and durability mechanics.

const LIMIT_FULL := 124.0
const LIMIT_SMALL := 44.0
const SHIP_OPEN_DIST := 12.0
const DAWN_MINUTES := 480
const OPEN_MINUTES := 1140
const WALK_SPEED := 9.8
const ROVER_SPEED := 22.5
const ROVER_FUEL_BURN := 2.4
const ROVER_CRAFT_COST := {"credits": 120, "stone": 3, "ore": 3, "chip": 1}
const ROVER_REPAIR_COST := {"credits": 45, "ore": 2, "stone": 1}
const ROVER_REFUEL_COST := {"credits": 20}

const ZONES := [
	{"id": "crystal", "name": "晶石断垣", "min": -999.0, "max": -58.0, "color": Color("65c4f0")},
	{"id": "oasis", "name": "菌伞绿洲", "min": -58.0, "max": -12.0, "color": Color("6be3b5")},
	{"id": "apron", "name": "着陆坡", "min": -12.0, "max": 12.0, "color": Color("ffd488")},
	{"id": "canyon", "name": "赤岩裂谷", "min": 12.0, "max": 58.0, "color": Color("f08e5a")},
	{"id": "outpost", "name": "风蚀驿站", "min": 58.0, "max": 999.0, "color": Color("d5a6ff")}
]

const RESIDENT_SCRIPTS := [
	{
		"id": "moss_picker", "name": "采菌人阿苔", "kind": "moss", "zone": "菌伞绿洲",
		"x_full": -24.0, "x_small": -19.0, "facing": 1,
		"lines": [
			"西边的菌伞绿洲土壤松软，在任意地点都能直接下井勘探。",
			"再往西走能遇到神秘商人，他每天的稀有存货都是限量的。",
			"返航后记得回到飞船旁边，晚上 19:00 餐馆开张最热闹。"
		]
	},
	{
		"id": "surveyor", "name": "测绘员老岩", "kind": "mole", "zone": "赤岩裂谷",
		"x_full": 22.0, "x_small": 17.0, "facing": -1,
		"lines": [
			"赤岩裂谷地势起伏，前面的地表行商每天会带些限量岩板和铜矿。",
			"裂谷里的赤岩陆蟹脾气暴躁，开全地形车经过时小心磕碰。",
			"如果白天就提前营业，收摊后会直接结束这一天，每天只能开一次店。"
		]
	},
	{
		"id": "scholar", "name": "遗迹学者岚", "kind": "slug", "zone": "晶石断垣",
		"x_full": -80.0, "x_small": -35.0, "facing": 1,
		"lines": [
			"晶石断垣下面藏着深层矿脉，从这里直接打井可以少绕很多路。",
			"升级飞船后就能在船坞铸造全地形车，往返远方井口快得多。",
			"车子耗尽燃料或撞坏了也没关系，回船坞用材料修复或重新铸造就行。"
		]
	},
	{
		"id": "keeper", "name": "守灯人老柯", "kind": "pilot", "zone": "风蚀驿站",
		"x_full": 78.0, "x_small": 34.0, "facing": -1,
		"lines": [
			"风蚀驿站常有远道而来的商旅，晚上 19:00 后飞船餐厅灯火最亮。",
			"听说后期餐馆名气大了会有醉客闹事，早点雇保安比较稳妥。",
			"地表这些小生灵大多温顺，轻手靠近有时能捡到它们藏的食材。"
		]
	}
]

static var _layout_cache: Dictionary = {}


static func limit(s: Dictionary) -> float:
	return LIMIT_FULL if s.get("world", {}).has("continent") else LIMIT_SMALL


static func rover_unlocked(s: Dictionary) -> bool:
	return int(s.get("shop", {}).get("hangar", 0)) >= 1 or int(s.get("repaired", 0)) >= 1 or int(s.get("hull", 0)) > 0


static func ensure_rover(s: Dictionary) -> Dictionary:
	if not s.has("rover") or not s.rover is Dictionary:
		s.rover = {
			"owned": false, "mounted": false, "x": 6.0,
			"hp": 100.0, "hp_max": 100.0, "fuel": 100.0, "fuel_max": 100.0,
			"broken": false
		}
	var r: Dictionary = s.rover
	r.owned = bool(r.get("owned", false))
	r.mounted = bool(r.get("mounted", false)) and r.owned and not bool(r.get("broken", false))
	r.x = float(r.get("x", 6.0))
	r.hp_max = maxf(1.0, float(r.get("hp_max", 100.0)))
	r.hp = clampf(float(r.get("hp", r.hp_max)), 0.0, r.hp_max)
	r.fuel_max = maxf(1.0, float(r.get("fuel_max", 100.0)))
	r.fuel = clampf(float(r.get("fuel", r.fuel_max)), 0.0, r.fuel_max)
	r.broken = bool(r.get("broken", false)) or (r.owned and r.hp <= 0.0)
	if r.broken:
		r.mounted = false
	return r


static func _default_shops(s: Dictionary) -> Array:
	var full: bool = s.get("world", {}).has("continent")
	return [
		{
			"id": "trader", "kind": 10, "name": "地表行商", "zone": "赤岩裂谷",
			"x": 38 if full else 26, "day": int(s.get("day", 1)), "surface": true, "sold": {}
		},
		{
			"id": "mystic", "kind": 11, "name": "神秘商人", "zone": "菌伞绿洲",
			"x": -54 if full else -28, "day": int(s.get("day", 1)), "surface": true, "sold": {}
		}
	]


static func ensure(s: Dictionary, cave_seed: int = -1) -> Dictionary:
	var lim := limit(s)
	var seed_val := cave_seed if cave_seed >= 0 else int(s.get("seed_id", 42))
	var day := int(s.get("day", 1))
	if not s.has("surface") or not s.surface is Dictionary:
		s.surface = {
			"player_x": 0.0, "facing": 1, "minutes": OPEN_MINUTES if s.get("evening", false) else DAWN_MINUTES,
			"day": day, "seed": seed_val, "foraged": {}, "talked": {}, "chopped": {}, "flora_hits": {},
			"shops": _default_shops(s)
		}
	var surf: Dictionary = s.surface
	surf.player_x = clampf(float(surf.get("player_x", 0.0)), -lim, lim)
	surf.facing = -1 if int(surf.get("facing", 1)) < 0 else 1
	surf.minutes = clampi(int(surf.get("minutes", DAWN_MINUTES)), 0, 1439)
	if not surf.get("foraged") is Dictionary:
		surf.foraged = {}
	if not surf.get("talked") is Dictionary:
		surf.talked = {}
	if not surf.get("chopped") is Dictionary:
		surf.chopped = {}
	if not surf.get("flora_hits") is Dictionary:
		surf.flora_hits = {}
	if not surf.get("shops") is Array or surf.shops.size() < 2:
		surf.shops = _default_shops(s)
	if int(surf.get("seed", -1)) != seed_val:
		surf.seed = seed_val
		surf.player_x = 0.0
		surf.foraged = {}
		surf.chopped = {}
		surf.flora_hits = {}
		var r := ensure_rover(s)
		r.mounted = false
		r.x = 6.0
	if int(surf.get("day", -1)) != day:
		surf.day = day
		surf.minutes = OPEN_MINUTES if s.get("evening", false) else DAWN_MINUTES
		surf.foraged = {}
		surf.chopped = {}
		surf.flora_hits = {}
		for st in surf.shops:
			st.day = day
			st.sold = {}
	if bool(s.get("evening", false)) and int(surf.minutes) < OPEN_MINUTES:
		surf.minutes = OPEN_MINUTES
	var rover := ensure_rover(s)
	rover.x = clampf(float(rover.x), -lim, lim)
	return surf


static func zone_at(x: float) -> Dictionary:
	for z in ZONES:
		if x >= float(z.min) and x < float(z.max):
			return z
	return ZONES[2]


static func elevation(x: float, seed_id: int) -> float:
	# Flat landing apron around the ship [-12..+12], smooth diverse relief elsewhere.
	var ax := absf(x)
	if ax <= 12.0:
		return 0.0
	var blend := smoothstep(12.0, 22.0, ax)
	var ph := float(posmod(seed_id * 17, 360)) * 0.01745
	var h := 0.0
	if x < -58.0:
		# Crystal ruins: stepped jagged ridges
		h = sin(x * 0.16 + ph) * 5.2 + cos(x * 0.37 - ph) * 2.8 - 2.5
	elif x < -12.0:
		# Spore oasis: gentle lush rolling mounds & shallow pool basins
		h = sin(x * 0.11 + ph) * 4.5 + sin(x * 0.23) * 1.6 + 1.0
	elif x <= 58.0:
		# Redrock canyon: broad mesas with terraced dips
		var wave := sin(x * 0.13 + ph * 0.7)
		h = clampf(wave * 1.4, -1.0, 1.0) * 5.5 - 1.5
	else:
		# Windcarved outpost: sweeping dunes and cliff shelves
		h = sin(x * 0.09 - ph) * 5.8 + cos(x * 0.24 + ph) * 2.0 - 2.0
	return clampf(h * blend, -9.0, 7.5)


static func near_ship(s: Dictionary) -> bool:
	var surf := ensure(s)
	return absf(float(surf.player_x)) <= SHIP_OPEN_DIST


static func ship_distance(s: Dictionary) -> int:
	var surf := ensure(s)
	return roundi(absf(float(surf.player_x)))


static func time_text(minutes: int) -> String:
	var m := clampi(minutes, 0, 1439)
	return "%02d:%02d" % [m / 60, m % 60]


static func is_open_hour(s: Dictionary) -> bool:
	var surf := ensure(s)
	return bool(s.get("evening", false)) or int(surf.minutes) >= OPEN_MINUTES


static func build_layout(seed_id: int, lim: float) -> Dictionary:
	var key := "%d_%d" % [seed_id, roundi(lim)]
	if _layout_cache.has(key):
		return _layout_cache[key]
	var full := lim > 60.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_id) * 9187 + 1337

	# 1. Residents
	var residents: Array = []
	for spec in RESIDENT_SCRIPTS:
		var r: Dictionary = spec.duplicate(true)
		r.x = float(spec.x_full if full else spec.x_small)
		residents.append(r)

	# 2. Rich stylized vegetation (96 props on full map, 48 on small)
	var flora: Array = []
	var count := 96 if full else 48
	for i in count:
		var fx := lerpf(-lim + 2.0, lim - 2.0, float(i) / float(maxi(1, count - 1))) + rng.randf_range(-0.9, 0.9)
		if absf(fx) < 10.5:
			continue
		var z := zone_at(fx)
		var kind := "fern"
		match z.id:
			"crystal":
				kind = ["crystal_spire", "crystal_shrub", "pillar", "fern"][rng.randi() % 4]
			"oasis":
				kind = ["giant_shroom", "fern", "spore_bulb", "flower", "tree"][rng.randi() % 5]
			"canyon":
				kind = ["cactus", "mesa_bush", "vent", "rock_arch", "dry_grass"][rng.randi() % 5]
			"outpost":
				kind = ["reed", "lantern_post", "banner", "tree", "cairn"][rng.randi() % 5]
			_:
				kind = ["fern", "flower"][rng.randi() % 2]
		# Keep tall breakable flora clear of the immediate ship landing pad apron
		if kind in ["tree", "giant_shroom", "cactus", "crystal_spire"] and absf(fx) < 13.2:
			kind = "fern"
		var fid := "f_%d" % i
		flora.append({
			"id": fid, "x": fx, "kind": kind, "scale": rng.randf_range(0.84, 1.24),
			"phase": rng.randf_range(0.0, TAU), "tint": rng.randi() % 3,
			"breakable": CHOPPABLE_INFO.has(kind)
		})

	# 3. Surface creatures (docile forageable + territorial hazards)
	var wildlife: Array = []
	var spawns: Array = [
		{"id": "w_frog1", "kind": "frog", "name": "跳苔蛙", "hostile": false, "home": -18.0, "range": 5.5, "loot": "cap"},
		{"id": "w_deer1", "kind": "deer", "name": "绒角鹿", "hostile": false, "home": -40.0, "range": 8.0, "loot": "cap"},
		{"id": "w_bird1", "kind": "bird", "name": "晶羽雀", "hostile": false, "home": -70.0, "range": 9.0, "loot": "stone"},
		{"id": "w_frog2", "kind": "frog", "name": "驿站蓬鼠", "hostile": false, "home": 68.0, "range": 7.0, "loot": "spice"},
		{"id": "w_crab1", "kind": "crab", "name": "赤岩陆蟹", "hostile": true, "home": 29.0, "range": 6.5, "loot": ""},
		{"id": "w_liz1", "kind": "lizard", "name": "棘尾沙蜥", "hostile": true, "home": 50.0, "range": 7.5, "loot": ""},
		{"id": "w_beetle1", "kind": "beetle", "name": "晶刺甲虫", "hostile": true, "home": -66.0, "range": 7.0, "loot": ""},
		{"id": "w_crab2", "kind": "crab", "name": "风崖巨钳", "hostile": true, "home": 92.0, "range": 8.0, "loot": ""}
	]
	for sp in spawns:
		var home := float(sp.home) if full else clampf(float(sp.home) * 0.42, -lim + 4.0, lim - 4.0)
		if absf(home) < 13.0:
			home = 15.0 if home >= 0 else -15.0
		wildlife.append({
			"id": sp.id, "kind": sp.kind, "name": sp.name, "hostile": sp.hostile,
			"home": home, "range": float(sp.range) * (1.0 if full else 0.65),
			"loot": sp.loot, "phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.45, 0.85)
		})

	# 4. Rough terrain hazards (damage ATV durability if driven into fast)
	var hazards: Array = []
	var hx_list: Array = [-94.0, -72.0, -45.0, 32.0, 62.0, 88.0] if full else [-38.0, -24.0, 22.0, 36.0]
	for hx in hx_list:
		hazards.append({"x": hx, "zone": zone_at(hx).id})

	var layout := {"residents": residents, "flora": flora, "wildlife": wildlife, "hazards": hazards}
	_layout_cache[key] = layout
	return layout


const CHOPPABLE_INFO := {
	"tree": {"label": "荒野古木", "hp": 2, "loot": "spice", "verb": "砍倒"},
	"giant_shroom": {"label": "巨伞光菇", "hp": 2, "loot": "cap", "verb": "砍倒"},
	"cactus": {"label": "赤岩仙人柱", "hp": 2, "loot": "cap", "verb": "砍断"},
	"crystal_spire": {"label": "晶石簇", "hp": 2, "loot": "stone", "verb": "击碎"}
}


static func flora_info(kind: String) -> Dictionary:
	return CHOPPABLE_INFO.get(kind, {})


static func is_flora_broken(s: Dictionary, prop_id: String) -> bool:
	var surf := ensure(s)
	return bool(surf.chopped.get(prop_id, false))


static func hit_flora(s: Dictionary, prop: Dictionary, dmg: int = 1) -> Dictionary:
	var surf := ensure(s)
	var fid := str(prop.get("id", ""))
	var info := flora_info(str(prop.get("kind", "")))
	if fid.is_empty() or info.is_empty() or bool(surf.chopped.get(fid, false)):
		return {}
	var max_hp := int(info.hp)
	var hits := mini(max_hp, int(surf.flora_hits.get(fid, 0)) + maxi(1, dmg))
	surf.flora_hits[fid] = hits
	var broken := hits >= max_hp
	if broken:
		surf.chopped[fid] = true
		surf.flora_hits.erase(fid)
	return {
		"id": fid, "hits": hits, "max": max_hp, "broken": broken,
		"loot": str(info.loot), "label": str(info.label), "verb": str(info.verb)
	}


static func nearest_choppable(s: Dictionary, cave_seed: int, target_x: float, max_dist: float = 3.8) -> Dictionary:
	var surf := ensure(s, cave_seed)
	var layout := build_layout(cave_seed, limit(s))
	var best: Dictionary = {}
	var best_d := max_dist
	for prop in layout.flora:
		if not bool(prop.get("breakable", false)):
			continue
		if bool(surf.chopped.get(str(prop.id), false)):
			continue
		var d := absf(target_x - float(prop.x))
		if d <= best_d:
			best_d = d
			best = prop
	return best


static func creature_x(w: Dictionary, t: float) -> float:
	return float(w.home) + sin(t * float(w.speed) + float(w.phase)) * float(w.range)


static func creature_dir(w: Dictionary, t: float) -> int:
	return 1 if cos(t * float(w.speed) + float(w.phase)) >= 0.0 else -1


static func nearby_interactable(s: Dictionary, cave_seed: int, t: float) -> Dictionary:
	var surf := ensure(s, cave_seed)
	var px := float(surf.player_x)
	var rover := ensure_rover(s)
	var layout := build_layout(cave_seed, limit(s))
	# Priority 1: Surface shops (地表行商 / 神秘商人)
	for st in surf.shops:
		if absf(px - float(st.x)) <= 4.5:
			return {"type": "shop", "data": st, "label": str(st.name), "prompt": "[E] 交易  " + str(st.name)}
	# Priority 2: Local residents
	for npc in layout.residents:
		if absf(px - float(npc.x)) <= 4.0:
			return {"type": "npc", "data": npc, "label": str(npc.name), "prompt": "[E] 对话  " + str(npc.name)}
	# Priority 3: Docile surface creature with available daily forage
	for w in layout.wildlife:
		if w.hostile or surf.foraged.has(w.id):
			continue
		var wx := creature_x(w, t)
		if absf(px - wx) <= 4.2:
			return {"type": "wildlife", "data": w, "label": str(w.name), "prompt": "[E] 观察  " + str(w.name)}
	# Priority 4: Intact breakable trees / giant mushrooms / cacti / crystals
	var prop := nearest_choppable(s, cave_seed, px, 3.6)
	if not prop.is_empty():
		var info := flora_info(str(prop.kind))
		return {
			"type": "flora", "data": prop, "label": str(info.label),
			"prompt": "[E] %s  %s" % [str(info.verb), str(info.label)]
		}
	# Priority 5: ATV mount/dismount info (F key)
	if rover.owned and not rover.mounted and absf(px - float(rover.x)) <= 6.0:
		if rover.broken:
			return {"type": "rover_broken", "data": rover, "label": "损毁的全地形车", "prompt": "车辆已损毁，请前往船坞修复或重新铸造"}
		return {"type": "rover", "data": rover, "label": "全地形车", "prompt": "[F] 驾驶全地形车"}
	return {}
