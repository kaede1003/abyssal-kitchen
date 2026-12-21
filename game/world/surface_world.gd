extends RefCounted
## Free-roam planetary surface simulation with Terraria-inspired procedural
## biome generation, ecotone transitions, oasis spore ponds, clustered canopy
## groves, multi-layer ecological stratification, distance-graded wildlife
## niches, diurnal/nocturnal creature rhythms, finite-stock surface merchants,
## local residents, dig-anywhere shaft entry, 19:00 opening clock, and ATV.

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

const CHOPPABLE_INFO := {
	"tree": {"label": "荒野古木", "hp": 2, "loot": "spice", "verb": "砍倒"},
	"wind_tree": {"label": "风蚀古柏", "hp": 2, "loot": "spice", "verb": "砍倒"},
	"giant_shroom": {"label": "巨伞光菇", "hp": 2, "loot": "cap", "verb": "砍倒"},
	"cactus": {"label": "赤岩仙人柱", "hp": 2, "loot": "cap", "verb": "砍断"},
	"crystal_spire": {"label": "晶石簇", "hp": 2, "loot": "stone", "verb": "击碎"}
}

const RESIDENT_SCRIPTS := [
	{
		"id": "moss_picker", "name": "采菌人阿苔", "kind": "moss", "sprite": "moss_picker", "zone": "菌伞绿洲",
		"x_full": -24.0, "x_small": -19.0, "facing": 1, "walk_range": 2.0,
		"chat": ["菌池边的光菇又长高了", "今天风好柔呀"],
		"lines": [
			"西边的菌伞绿洲土壤松软，在任意地点都能直接下井勘探。",
			"黄昏时荧孢灯蛾会在菌池和古木间飞出来，顺手观察常能拾到好食材。",
			"返航后记得回到飞船旁边，晚上 19:00 餐馆开张最热闹。"
		]
	},
	{
		"id": "surveyor", "name": "测绘员老岩", "kind": "mole", "sprite": "surveyor", "zone": "赤岩裂谷",
		"x_full": 22.0, "x_small": 17.0, "facing": -1, "walk_range": 2.0,
		"chat": ["前头陆蟹出没，带好家伙", "这片赤岩层厚得很"],
		"lines": [
			"赤岩裂谷地势起伏，前面的地表行商每天会带些限量岩板和铜矿。",
			"出了飞船安全区就能直接拔出武器迎战赤岩陆蟹和棘尾沙蜥！",
			"如果白天就提前营业，收摊后会直接结束这一天，每天只能开一次店。"
		]
	},
	{
		"id": "scholar", "name": "遗迹学者岚", "kind": "slug", "sprite": "scholar", "zone": "晶石断垣",
		"x_full": -80.0, "x_small": -35.0, "facing": 1, "walk_range": 2.0,
		"chat": ["古门铭文正在共鸣…", "秘金圣甲现身了？"],
		"lines": [
			"晶石断垣下面藏着深层矿脉，从这里直接打井可以少绕很多路。",
			"深处偶尔能遇见闪着金光的秘金圣甲，碰到了一定别错过。",
			"车子耗尽燃料或撞坏了也没关系，回船坞用材料修复或重新铸造就行。"
		]
	},
	{
		"id": "keeper", "name": "守灯人老柯", "kind": "pilot", "sprite": "keeper", "zone": "风蚀驿站",
		"x_full": 78.0, "x_small": 34.0, "facing": -1, "walk_range": 2.0,
		"chat": ["入夜前把路灯都点亮", "驿站今天真热闹"],
		"lines": [
			"风蚀驿站沿着古柏和路灯延伸，晚上 19:00 后灯火亮起格外好看。",
			"听说后期餐馆名气大了会有醉客闹事，早点雇保安比较稳妥。",
			"飞船周边最安全，越往外围荒野走，领地生物越凶悍，收获也越丰厚。"
		]
	}
]

const STROLLER_SCRIPTS := [
	# Busy Ship Apron & Restaurant Promenade (always lively near home base!)
	{
		"id": "st_diner1", "name": "早市食客阿团", "kind": "jelly", "sprite": "diner", "zone": "着陆坡",
		"x_full": -4.5, "x_small": -4.5, "walk_range": 6.5, "speed": 0.42,
		"chat": ["今晚吃啥好呢…", "闻到锅气啦！", "早点来占个好位子"],
		"lines": ["听说飞船餐馆每晚 19:00 开张，我提前来散散步闻闻香味！", "飞船附近最安全，出了标桩外面可就有野兽了。"]
	},
	{
		"id": "st_mech", "name": "检修学徒小铁", "kind": "robot", "sprite": "mechanic", "zone": "着陆坡",
		"x_full": 4.2, "x_small": 4.2, "walk_range": 6.0, "speed": 0.48,
		"chat": ["船体支架检查完毕", "气压阀门正常～", "全地形车胎压满分！"],
		"lines": ["我在巡检起落架和补给管道，船舱随时可以开火营业！", "走出着陆坡标桩会自动切出随身武装，右键或按 K 就能开火！"]
	},
	{
		"id": "st_peddler", "name": "过路商旅老巴", "kind": "merchant", "sprite": "peddler", "zone": "着陆坡",
		"x_full": 9.0, "x_small": 8.5, "walk_range": 5.5, "speed": 0.36,
		"chat": ["刚从裂谷捎回好货", "晚上一定来捧场", "这颗星球真热闹"],
		"lines": ["往东走是赤岩裂谷，往西是菌伞绿洲，两边的商人每天都有新鲜限量货。", "记得多备点医疗包，野外按 1 就能随手回血！"]
	},
	{
		"id": "st_walker", "name": "采风旅人小苔", "kind": "moss", "sprite": "moss_picker", "zone": "菌伞绿洲",
		"x_full": -14.5, "x_small": -13.5, "walk_range": 6.5, "speed": 0.38,
		"chat": ["菌池边的青蛙真可爱", "空气里全是孢子香"],
		"lines": ["绿洲这边大多是温顺的小生灵，轻轻靠近按 E 还能观察拾获食材。", "大树和巨伞光菇也能砍倒收集资源哦。"]
	},
	# Spore Oasis lively gatherers
	{
		"id": "st_forager", "name": "采菇学徒阿露", "kind": "moss", "sprite": "moss_picker", "zone": "菌伞绿洲",
		"x_full": -36.0, "x_small": -25.0, "walk_range": 8.5, "speed": 0.40,
		"chat": ["这朵光菇比我还高！", "别惊着绒角鹿～"],
		"lines": ["绿洲深处有两个发光菌池，黄昏时荧孢灯蛾全会飞出来！", "采够蘑菇就回飞船，今晚要吃菌菇汤！"]
	},
	{
		"id": "st_painter", "name": "写生画家波波", "kind": "slug", "sprite": "diner", "zone": "菌伞绿洲",
		"x_full": -48.5, "x_small": -31.0, "walk_range": 6.5, "speed": 0.32,
		"chat": ["光影太迷人了…", "再画两笔就去吃饭"],
		"lines": ["我在画苔藓枯木和晶石过渡带的风景，颜色一层层渐变真好看。", "再往西进晶石断垣可得拿稳武器，晶刺甲虫可不好惹！"]
	},
	# Redrock Canyon lively prospectors & courier
	{
		"id": "st_courier", "name": "送货伙计快脚", "kind": "pilot", "sprite": "courier", "zone": "赤岩裂谷",
		"x_full": 18.0, "x_small": 15.0, "walk_range": 7.5, "speed": 0.56,
		"chat": ["给行商补一批货！", "裂谷风真大～"],
		"lines": ["我天天在飞船和地表行商之间跑腿送货，路熟得很！", "碰到赤岩陆蟹直接按右键开火或者按 Q 切热能刃劈开！"]
	},
	{
		"id": "st_miner", "name": "勘探矿工阿砾", "kind": "mole", "sprite": "surveyor", "zone": "赤岩裂谷",
		"x_full": 39.5, "x_small": 28.5, "walk_range": 8.5, "speed": 0.42,
		"chat": ["砂岩拱门下矿脉丰厚", "敲开一块好铜矿！"],
		"lines": ["击败地表的领地野兽会直接掉兽肉、矿石和星币，练手又赚钱！", "开全地形车猛撞也能把它们撞飞，不过车壳会掉一点耐久。"]
	},
	# Outer Frontier (Crystal Ruins & Windcarved Outpost)
	{
		"id": "st_scout", "name": "晶脉拓荒者赛琳", "kind": "pilot", "sprite": "courier", "zone": "晶石断垣",
		"x_full": -86.0, "x_small": -39.0, "walk_range": 9.5, "speed": 0.44,
		"chat": ["晶石古拱门在共鸣", "脉冲枪对甲虫很管用"],
		"lines": ["晶石断垣这片古迹底下直通深层，随时按 Enter 就能就地开井。", "要是血量见底别慌，飞船的救援无人机马上会把你接回去。"]
	},
	{
		"id": "st_lamplight", "name": "驿站巡灯员老灯", "kind": "robot", "sprite": "keeper", "zone": "风蚀驿站",
		"x_full": 72.0, "x_small": 36.5, "walk_range": 10.0, "speed": 0.42,
		"chat": ["检查 3 号风蚀路灯", "蓬鼠又在偷吃香料豆"],
		"lines": ["风蚀驿站的路灯和风旗指着回船的方向，晚上亮起来特别安心。", "外围的风崖巨钳很凶猛，用爆破弹（按 3）炸它一下立竿见影！"]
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


const Districts = preload("res://game/core/districts.gd")

static func ensure(s: Dictionary, cave_seed: int = -1) -> Dictionary:
	var lim := limit(s)
	var seed_val := cave_seed if cave_seed >= 0 else (Districts.active_seed(s) if s.has("seed_id") else 42)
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


static func _pool_centers(seed_id: int, full: bool) -> Array:
	var j1 := float(posmod(seed_id * 37 + 11, 7) - 3) * 0.65
	var j2 := float(posmod(seed_id * 53 + 23, 7) - 3) * 0.65
	if full:
		return [
			{"x": -31.5 + j1, "half_w": 4.4},
			{"x": -46.5 + j2, "half_w": 3.8}
		]
	return [
		{"x": -23.5 + j1 * 0.4, "half_w": 3.2}
	]


static func _base_elevation(x: float, seed_id: int) -> float:
	# Flat landing apron around the ship [-12..+12], smooth Terraria-style biome relief elsewhere.
	var ax := absf(x)
	if ax <= 12.0:
		return 0.0
	var blend := smoothstep(12.0, 21.0, ax)
	var ph := float(posmod(seed_id * 17, 360)) * 0.01745
	# Smoothly blend neighboring biome height profiles across ±6m transition zones.
	var h_crystal := sin(x * 0.14 + ph) * 4.8 + cos(x * 0.34 - ph) * 2.4 - 2.4
	var h_oasis := sin(x * 0.105 + ph) * 3.8 + sin(x * 0.24 - ph * 0.5) * 1.4 + 0.8
	var h_canyon := clampf(sin(x * 0.125 + ph * 0.7) * 1.45, -1.0, 1.0) * 5.2 - 1.4
	var h_outpost := sin(x * 0.088 - ph) * 5.4 + cos(x * 0.22 + ph) * 1.8 - 1.8
	var h := 0.0
	if x < 0.0:
		var t_cr := smoothstep(-52.0, -64.0, x)
		h = lerpf(h_oasis, h_crystal, t_cr)
	else:
		var t_out := smoothstep(52.0, 64.0, x)
		h = lerpf(h_canyon, h_outpost, t_out)
	return clampf(h * blend, -9.0, 7.5)


static func elevation(x: float, seed_id: int, full: bool = true) -> float:
	var h := _base_elevation(x, seed_id)
	# Gently carve shallow Terraria-style spore pool basins inside the Oasis.
	if x < -14.0 and x > -56.0:
		for pool in _pool_centers(seed_id, full):
			var dist := absf(x - float(pool.x))
			var hw := float(pool.half_w)
			if dist < hw + 1.8:
				var u := 1.0 - smoothstep(0.0, hw + 1.8, dist)
				h += u * u * 3.8
	return clampf(h, -9.0, 9.2)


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


static func _density_noise(x: float, seed_id: int) -> float:
	# Multi-octave deterministic noise in [0, 1] creating Terraria groves vs clearings.
	var ph := float(posmod(seed_id * 29, 360)) * 0.01745
	var n := sin(x * 0.21 + ph) * 0.55 + cos(x * 0.49 - ph * 1.3) * 0.30 + sin(x * 0.11 + ph * 2.1) * 0.15
	return clampf(0.5 + n * 0.5, 0.0, 1.0)


static func _ecotone_zone(x: float, rng: RandomNumberGenerator) -> String:
	# Soft ±6m Terraria-style ecotone overlap across biome borders (-58, -12, +12, +58).
	if x < -64.0:
		return "crystal"
	if x < -52.0:
		var p_crystal := clampf((-52.0 - x) / 12.0, 0.0, 1.0)
		return "crystal" if rng.randf() < p_crystal else "oasis"
	if x < -12.0:
		return "oasis"
	if x <= 12.0:
		return "apron"
	if x < 52.0:
		return "canyon"
	if x < 64.0:
		var p_outpost := clampf((x - 52.0) / 12.0, 0.0, 1.0)
		return "outpost" if rng.randf() < p_outpost else "canyon"
	return "outpost"


static func _too_close(x: float, points: Array, min_dist: float) -> bool:
	for px in points:
		if absf(x - float(px)) < min_dist:
			return true
	return false


static func build_layout(seed_id: int, lim: float) -> Dictionary:
	var key := "%d_%d" % [seed_id, roundi(lim)]
	if _layout_cache.has(key):
		return _layout_cache[key]
	var full := lim > 60.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_id) * 9187 + 1337

	# 1. Residents & lively roaming strollers
	var residents: Array = []
	var strollers: Array = []
	var reserved: Array = []
	for spec in RESIDENT_SCRIPTS:
		var r: Dictionary = spec.duplicate(true)
		r.x = float(spec.x_full if full else spec.x_small)
		r.walk_range = float(spec.get("walk_range", 2.0)) * (1.0 if full else 0.75)
		r.speed = rng.randf_range(0.28, 0.40)
		r.phase = rng.randf_range(0.0, TAU)
		residents.append(r)
		reserved.append(r.x)
	for spec in STROLLER_SCRIPTS:
		var st_npc: Dictionary = spec.duplicate(true)
		var base_x := float(spec.x_full if full else spec.x_small)
		st_npc.x = clampf(base_x, -lim + 4.0, lim - 4.0)
		st_npc.walk_range = float(spec.get("walk_range", 6.0)) * (1.0 if full else 0.65)
		st_npc.speed = float(spec.get("speed", 0.42))
		st_npc.phase = rng.randf_range(0.0, TAU)
		st_npc.facing = 1 if rng.randf() < 0.5 else -1
		strollers.append(st_npc)
	# Merchants sit at (+38 / -54) on full or (+26 / -28) on small
	reserved.append(38.0 if full else 26.0)
	reserved.append(-54.0 if full else -28.0)

	# 2. Rough terrain hazards (damage ATV durability if driven into fast)
	var hazards: Array = []
	var hazard_xs: Array = []
	var hx_list: Array = [-96.0, -73.0, -42.0, 31.0, 66.0, 94.0] if full else [-38.0, -24.0, 22.0, 36.0]
	for hx in hx_list:
		var z_id := str(zone_at(hx).id)
		hazards.append({"x": hx, "zone": z_id, "variant": "crystal" if z_id == "crystal" else "canyon"})
		hazard_xs.append(hx)

	# 3. Terraria Pass 1: Shallow Oasis Spore Ponds (carved into elevation basins)
	var pools: Array = []
	var pool_xs: Array = []
	for pc in _pool_centers(seed_id, full):
		var px := float(pc.x)
		var hw := float(pc.half_w)
		var rim_h := minf(elevation(px - hw, seed_id, full), elevation(px + hw, seed_id, full))
		pools.append({"x": px, "half_w": hw, "surface_h": rim_h + 0.9})
		pool_xs.append(px)

	var flora: Array = []
	var fid_seq := 0
	var add_prop := func(px: float, kind: String, layer: String, scale_min: float, scale_max: float) -> void:
		fid_seq += 1
		flora.append({
			"id": "f_%d" % fid_seq,
			"x": clampf(px, -lim + 1.5, lim - 1.5),
			"kind": kind,
			"layer": layer,
			"scale": rng.randf_range(scale_min, scale_max),
			"phase": rng.randf_range(0.0, TAU),
			"tint": rng.randi() % 3,
			"breakable": CHOPPABLE_INFO.has(kind)
		})

	var trunk_xs: Array = []
	var landmark_xs: Array = []

	# 4. Terraria Pass 2: Iconic Biome Micro-Landmarks (Arches, Obelisks, Fallen Logs, Fumaroles, Waypoints)
	# Crystal Ruins shrine archway + twin obelisks
	var cr_arch_x := (-89.0 if full else -40.5) + rng.randf_range(-2.0, 2.0)
	if not _too_close(cr_arch_x, reserved, 4.0) and not _too_close(cr_arch_x, hazard_xs, 3.0):
		add_prop.call(cr_arch_x, "crystal_arch", "back", 1.0, 1.12)
		landmark_xs.append(cr_arch_x)
		add_prop.call(cr_arch_x - 4.4, "pillar", "back", 0.92, 1.05)
		add_prop.call(cr_arch_x + 4.4, "pillar", "back", 0.88, 1.02)
		add_prop.call(cr_arch_x - 2.3, "crystal_shrub", "mid", 0.88, 1.05)
		add_prop.call(cr_arch_x + 2.4, "crystal_shrub", "front", 0.84, 1.0)
	if full:
		for px in [-64.0, -108.0]:
			var ox := float(px) + rng.randf_range(-1.8, 1.8)
			if not _too_close(ox, reserved, 3.5):
				add_prop.call(ox, "pillar", "back", 0.92, 1.12)
				add_prop.call(ox + rng.randf_range(-1.8, 1.8), "crystal_shrub", "mid", 0.85, 1.08)
				landmark_xs.append(ox)

	# Oasis pond banks: reeds, glowing spore bulbs, mossy fallen logs!
	for pool in pools:
		var px := float(pool.x)
		var hw := float(pool.half_w)
		add_prop.call(px - hw - 0.5, "reed", "front", 0.88, 1.08)
		add_prop.call(px + hw + 0.5, "reed", "front", 0.85, 1.05)
		add_prop.call(px - hw - 2.1, "spore_bulb", "mid", 0.92, 1.12)
		add_prop.call(px + hw + 2.0, "fern", "front", 0.90, 1.10)
		add_prop.call(px + hw + 3.4, "moss_log", "mid", 0.95, 1.08)
		landmark_xs.append(px + hw + 3.4)

	# Redrock Canyon sandstone arches + geothermal fumarole vents
	var arch_spots: Array = [27.5, 48.0] if full else [31.5]
	for ax in arch_spots:
		var rx := float(ax) + rng.randf_range(-1.5, 1.5)
		if not _too_close(rx, reserved, 4.0) and not _too_close(rx, hazard_xs, 2.5):
			add_prop.call(rx, "rock_arch", "back", 0.96, 1.12)
			add_prop.call(rx - 2.6, "mesa_bush", "front", 0.85, 1.05)
			landmark_xs.append(rx)
	var vent_spots: Array = [17.5, 43.5, 53.5] if full else [19.5, 34.0]
	for vx in vent_spots:
		var fx := float(vx) + rng.randf_range(-1.2, 1.2)
		if not _too_close(fx, reserved, 3.0) and not _too_close(fx, hazard_xs, 2.2):
			add_prop.call(fx, "vent", "mid", 0.90, 1.12)
			landmark_xs.append(fx)

	# Windcarved Outpost frontier trail waypoints (lampposts, wind-banners, trail cairns)
	var wp_spots: Array = [63.5, 83.5, 104.5, 117.0] if full else [38.5]
	for i in wp_spots.size():
		var wx := float(wp_spots[i]) + rng.randf_range(-1.2, 1.2)
		if _too_close(wx, reserved, 3.2) or _too_close(wx, hazard_xs, 2.2):
			continue
		add_prop.call(wx, "lantern_post", "back", 0.96, 1.08)
		add_prop.call(wx + (2.4 if i % 2 == 0 else -2.4), "banner" if i % 2 == 0 else "cairn", "mid", 0.92, 1.08)
		add_prop.call(wx - 1.5, "reed", "front", 0.84, 1.04)
		landmark_xs.append(wx)

	# 5. Terraria Pass 3: Noise-Clustered Canopy Groves (WorldGen.AddTrees min-spacing & ecotone blending!)
	var canopy_cursor := -lim + 3.0
	var oasis_trees := 0
	while canopy_cursor <= lim - 3.0:
		var density := _density_noise(canopy_cursor, seed_id)
		var step := lerpf(5.4, 3.4, density) + rng.randf_range(-0.45, 0.55)
		var cx := canopy_cursor
		canopy_cursor += step
		if absf(cx) < 13.2:
			continue
		if _too_close(cx, reserved, 3.3) or _too_close(cx, hazard_xs, 2.5) or _too_close(cx, landmark_xs, 2.8):
			continue
		# Never plant trunks inside oasis water pools!
		var in_pool := false
		for pool in pools:
			if absf(cx - float(pool.x)) < float(pool.half_w) + 1.4:
				in_pool = true
				break
		if in_pool or _too_close(cx, trunk_xs, 3.2):
			continue
		# Noise gating creates scenic Terraria clearings alternating with dense groves.
		if density < 0.24 and rng.randf() < 0.72:
			continue
		var ez := _ecotone_zone(cx, rng)
		var kind := "tree"
		match ez:
			"crystal":
				kind = "crystal_spire"
			"oasis":
				# Cluster ancient broadleaf trees & giant bioluminescent mushrooms organically
				kind = "giant_shroom" if (density > 0.54 or rng.randf() < 0.45) else "tree"
				oasis_trees += 1
			"canyon":
				kind = "cactus"
			"outpost":
				kind = "wind_tree" if rng.randf() < 0.78 else "tree"
			_:
				continue
		add_prop.call(cx, kind, "back", 0.88, 1.18)
		trunk_xs.append(cx)
		# Terraria root-companion flora nestled naturally at tree/spire bases!
		if rng.randf() < 0.72:
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var comp_x := cx + side * rng.randf_range(0.9, 1.9)
			match kind:
				"tree":
					add_prop.call(comp_x, "fern" if rng.randf() < 0.6 else "flower", "front", 0.80, 1.08)
				"giant_shroom":
					add_prop.call(comp_x, "spore_bulb" if rng.randf() < 0.55 else "fern", "front", 0.82, 1.08)
				"crystal_spire":
					add_prop.call(comp_x, "crystal_shrub", "mid", 0.78, 1.05)
				"cactus":
					add_prop.call(comp_x, "mesa_bush", "front", 0.80, 1.06)
				"wind_tree":
					add_prop.call(comp_x, "cairn" if rng.randf() < 0.35 else "reed", "front", 0.80, 1.05)

	# Guarantee rich Oasis grove right west of the landing apron (also satisfies v19 test contract)
	if oasis_trees < 2:
		for fallback_x in [-16.5, -39.5]:
			if not _too_close(fallback_x, reserved, 2.5) and not _too_close(fallback_x, trunk_xs, 2.5):
				add_prop.call(fallback_x, "tree" if fallback_x > -25.0 else "giant_shroom", "back", 0.96, 1.14)
				trunk_xs.append(fallback_x)

	# 6. Terraria Pass 4: Biome-Layered Understory & Meadow Groundcover
	var cover_count := 62 if full else 32
	for i in cover_count:
		var gx := lerpf(-lim + 2.0, lim - 2.0, float(i) / float(maxi(1, cover_count - 1))) + rng.randf_range(-1.3, 1.3)
		if absf(gx) < 10.8:
			continue
		var in_pool := false
		for pool in pools:
			if absf(gx - float(pool.x)) < float(pool.half_w) - 0.3:
				in_pool = true
				break
		if in_pool:
			continue
		var ez := _ecotone_zone(gx, rng)
		var gkind := "fern"
		var glayer := "front" if (i % 2 == 0) else "mid"
		match ez:
			"crystal":
				gkind = ["crystal_shrub", "crystal_shrub", "fern", "cairn"][rng.randi() % 4]
			"oasis":
				gkind = ["fern", "spore_bulb", "flower", "fern", "moss_log"][rng.randi() % 5]
				if gkind == "moss_log":
					glayer = "mid"
			"canyon":
				gkind = ["mesa_bush", "mesa_bush", "cairn", "flower"][rng.randi() % 4]
			"outpost":
				gkind = ["reed", "cairn", "flower", "mesa_bush"][rng.randi() % 4]
			_:
				gkind = ["flower", "fern"][rng.randi() % 2]
		add_prop.call(gx, gkind, glayer, 0.78, 1.12)

	# Apron edge welcoming wildflower & fern fringes (just like Terraria spawn forest clearing)
	for ax in [-11.8, -10.9, 10.9, 11.8]:
		add_prop.call(float(ax), "flower" if absf(ax) < 11.4 else "fern", "front", 0.80, 0.98)

	# 7. Terraria Pass 5: Biome-Native, Distance-Graded & Diurnal/Nocturnal Wildlife Communities
	# Safe zone around ship (|x| < 16): strictly peaceful critters only.
	# Outer biomes scale into territorial predators + rare golden relic scarab!
	var wildlife: Array = []
	var pool0_x := float(pools[0].x) if pools.size() > 0 else -28.0
	var pool1_x := float(pools[1].x) if pools.size() > 1 else -46.0
	var spawns: Array = [
		# --- Safe Apron Edge & Spore Oasis (Peaceful Critters & Grazers) ---
		{"id": "w_moth0", "kind": "moth", "name": "荧孢灯蛾", "hostile": false, "home": -14.5, "range": 5.0, "loot": "cap", "ai": "flutter", "nocturnal": true, "rare": false},
		{"id": "w_frog1", "kind": "frog", "name": "跳苔蛙", "hostile": false, "home": pool0_x - 3.6, "range": 3.8, "loot": "cap", "ai": "hop", "nocturnal": false, "rare": false},
		{"id": "w_deer1", "kind": "deer", "name": "绒角鹿", "hostile": false, "home": -39.5, "range": 7.5, "loot": "cap", "ai": "graze", "nocturnal": false, "rare": false},
		{"id": "w_moth1", "kind": "moth", "name": "荧孢灯蛾", "hostile": false, "home": pool1_x + 1.0, "range": 6.0, "loot": "cap", "ai": "flutter", "nocturnal": true, "rare": false},
		# --- Crystal Ruins (Sky Flyers + Armored Territorial + Rare Golden Critter!) ---
		{"id": "w_bird1", "kind": "bird", "name": "晶羽雀", "hostile": false, "home": -71.0, "range": 10.5, "loot": "stone", "ai": "soar", "nocturnal": false, "rare": false},
		{"id": "w_beetle1", "kind": "beetle", "name": "晶刺甲虫", "hostile": true, "home": -67.0, "range": 7.0, "loot": "", "ai": "march", "nocturnal": false, "rare": false},
		{"id": "w_scarab1", "kind": "scarab", "name": "秘金圣甲", "hostile": false, "home": -96.0, "range": 5.5, "loot": "crystal", "ai": "glint", "nocturnal": false, "rare": true},
		# --- Redrock Canyon (Territorial Crustaceans & Lizards + Agile Desert Critter) ---
		{"id": "w_crab1", "kind": "crab", "name": "赤岩陆蟹", "hostile": true, "home": 28.5, "range": 6.5, "loot": "", "ai": "scuttle", "nocturnal": false, "rare": false},
		{"id": "w_liz1", "kind": "lizard", "name": "棘尾沙蜥", "hostile": true, "home": 49.0, "range": 7.5, "loot": "", "ai": "dart", "nocturnal": false, "rare": false},
		# --- Windcarved Outpost (Frontier Mice + Lantern Moth + Giant Frontier Predator) ---
		{"id": "w_mouse1", "kind": "mouse", "name": "驿站蓬鼠", "hostile": false, "home": 69.0, "range": 6.8, "loot": "spice", "ai": "scurry", "nocturnal": false, "rare": false},
		{"id": "w_stalker1", "kind": "stalker", "name": "风崖巨钳", "hostile": true, "home": 91.0, "range": 8.0, "loot": "", "ai": "scuttle", "nocturnal": false, "rare": false},
	]
	if full:
		spawns.append_array([
			{"id": "w_frog2", "kind": "frog", "name": "跳苔蛙", "hostile": false, "home": pool1_x - 3.2, "range": 3.5, "loot": "cap", "ai": "hop", "nocturnal": false, "rare": false},
			{"id": "w_deer2", "kind": "deer", "name": "绒角鹿", "hostile": false, "home": -21.0, "range": 5.2, "loot": "cap", "ai": "graze", "nocturnal": false, "rare": false},
			{"id": "w_bird2", "kind": "bird", "name": "晶羽雀", "hostile": false, "home": 74.0, "range": 12.0, "loot": "stone", "ai": "soar", "nocturnal": false, "rare": false},
			{"id": "w_beetle2", "kind": "beetle", "name": "晶刺甲虫", "hostile": true, "home": -108.0, "range": 8.0, "loot": "", "ai": "march", "nocturnal": false, "rare": false},
			{"id": "w_mouse2", "kind": "mouse", "name": "驿站蓬鼠", "hostile": false, "home": 18.5, "range": 4.2, "loot": "spice", "ai": "scurry", "nocturnal": false, "rare": false},
			{"id": "w_moth2", "kind": "moth", "name": "荧孢灯蛾", "hostile": false, "home": 84.0, "range": 5.5, "loot": "spice", "ai": "flutter", "nocturnal": true, "rare": false},
			{"id": "w_stalker2", "kind": "stalker", "name": "风崖巨钳", "hostile": true, "home": 113.0, "range": 7.5, "loot": "", "ai": "scuttle", "nocturnal": false, "rare": false},
		])

	for sp in spawns:
		var home := float(sp.home) if full else clampf(float(sp.home) * 0.42, -lim + 4.0, lim - 4.0)
		if bool(sp.hostile) and absf(home) < 16.5:
			home = 17.5 if home >= 0.0 else -17.5
		wildlife.append({
			"id": sp.id, "kind": sp.kind, "name": sp.name, "hostile": bool(sp.hostile),
			"home": home, "range": float(sp.range) * (1.0 if full else 0.62),
			"loot": str(sp.loot), "ai": str(sp.ai),
			"nocturnal": bool(sp.nocturnal), "rare": bool(sp.rare),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.42, 0.78)
		})

	var layout := {
		"residents": residents,
		"strollers": strollers,
		"pools": pools,
		"flora": flora,
		"wildlife": wildlife,
		"hazards": hazards
	}
	_layout_cache[key] = layout
	return layout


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


static func _stop_and_go_u(theta: float, rest_ratio: float) -> float:
	# Maps a continuous phase theta into a smooth stop-and-go wave in [-1, 1]
	# so frogs pause between hops, deer pause to graze, and NPCs stroll & pause naturally.
	var half_cycle := fposmod(theta / PI, 2.0)
	var forward := half_cycle < 1.0
	var local_t := half_cycle if forward else (half_cycle - 1.0)
	var active := clampf((local_t - rest_ratio) / maxf(0.05, 1.0 - rest_ratio), 0.0, 1.0)
	var eased := active * active * (3.0 - 2.0 * active)
	return lerpf(-1.0, 1.0, eased) if forward else lerpf(1.0, -1.0, eased)


static func npc_pose(npc: Dictionary, t: float, player_x: float = 9999.0) -> Dictionary:
	var home := float(npc.x)
	var span := float(npc.get("walk_range", 2.0))
	var spd := float(npc.get("speed", 0.34))
	var ph := float(npc.get("phase", 0.0))
	var theta := t * spd + ph
	var u := _stop_and_go_u(theta, 0.34)
	var u2 := _stop_and_go_u(theta + 0.06, 0.34)
	var nx := home + u * span
	var walking := absf(u2 - u) > 0.0025 and span > 0.1
	var dir := 1 if (u2 >= u if walking else int(npc.get("facing", 1)) >= 0) else -1
	var near_player := absf(player_x - nx) <= 4.2
	if near_player:
		dir = 1 if player_x >= nx else -1
	var bubble := ""
	var chats: Array = npc.get("chat", [])
	if not chats.is_empty() and not walking:
		# Show a cozy ambient chatter line periodically when an NPC pauses to look around
		var cycle := fposmod(t * 0.22 + ph * 0.7, 1.0)
		if cycle < 0.42:
			var idx := posmod(int(floor(t * 0.22 + ph * 0.7)), chats.size())
			bubble = str(chats[idx])
	return {
		"x": nx,
		"dir": dir,
		"pose": "walk" if (walking and not near_player) else "idle",
		"bubble": bubble
	}


static func creature_pose(w: Dictionary, t: float, dusk: float = 0.0) -> Dictionary:
	var home := float(w.home)
	var rng_span := float(w.range)
	var spd := float(w.speed)
	var ph := float(w.phase)
	var ai := str(w.get("ai", "graze"))
	var theta := t * spd + ph
	var x := home
	var dir := 1
	var y_off := 0.0
	var sx := 1.0
	var sy := 1.0
	var rot := 0.0
	var alpha := 1.0

	match ai:
		"hop":
			# Terraria-style rhythmic crouch -> parabolic leap -> land pause.
			var hop_cycle := fposmod(t * 1.15 + ph, 1.0)
			var u := _stop_and_go_u(theta * 0.85, 0.32)
			var u2 := _stop_and_go_u((theta + 0.05) * 0.85, 0.32)
			x = home + u * rng_span
			dir = 1 if u2 >= u else -1
			if hop_cycle < 0.22:
				var c := sin((hop_cycle / 0.22) * PI)
				sx = 1.0 + 0.14 * c
				sy = 1.0 - 0.14 * c
			elif hop_cycle < 0.64:
				var air := (hop_cycle - 0.22) / 0.42
				y_off = sin(air * PI) * 8.5
				sx = 0.92
				sy = 1.10
				rot = dir * lerpf(-0.14, 0.14, air)
			else:
				var land := clampf((hop_cycle - 0.64) / 0.16, 0.0, 1.0)
				var sq := sin(land * PI)
				sx = 1.0 + 0.10 * sq
				sy = 1.0 - 0.09 * sq
		"graze":
			# Calm meadow deer stride alternating with head-down grazing pauses.
			var u := _stop_and_go_u(theta * 0.68, 0.38)
			var u2 := _stop_and_go_u((theta + 0.05) * 0.68, 0.38)
			x = home + u * rng_span
			var moving := absf(u2 - u) > 0.002
			dir = 1 if (u2 >= u if moving else cos(theta * 0.68) >= 0.0) else -1
			if moving:
				y_off = absf(sin(t * 7.2 + ph)) * 1.6
				rot = sin(t * 7.2 + ph) * 0.03
			else:
				# Gentle grazing head-dip
				var nod := 0.5 + 0.5 * sin(t * 2.2 + ph)
				rot = dir * 0.07 * nod
				sy = 1.0 - 0.03 * nod
		"soar":
			# Terraria high-canopy gliding songbird with wingbeat flap pulses.
			x = home + sin(theta * 1.15) * rng_span
			dir = 1 if cos(theta * 1.15) >= 0.0 else -1
			var glide := sin(t * 2.1 + ph) * 9.0 + sin(t * 5.2 + ph * 0.5) * 3.0
			y_off = 25.0 + glide
			var flap := sin(t * 14.0 + ph)
			sy = 0.88 + 0.18 * absf(flap)
			rot = dir * clampf(cos(t * 2.1 + ph) * 0.14, -0.18, 0.18)
		"scurry":
			# Frontier plume-mouse: quick dashes with alert stand-and-sniff pauses.
			var u := _stop_and_go_u(theta * 1.35, 0.44)
			var u2 := _stop_and_go_u((theta + 0.05) * 1.35, 0.44)
			x = home + u * rng_span
			var scurrying := absf(u2 - u) > 0.003
			dir = 1 if (u2 >= u if scurrying else cos(theta * 1.35) >= 0.0) else -1
			if scurrying:
				y_off = absf(sin(t * 14.0 + ph)) * 2.2
				sx = 1.06
				sy = 0.94
			else:
				sy = 1.0 + 0.05 * sin(t * 5.0 + ph)
		"flutter":
			# Terraria Firefly / Spore-Moth: figure-8 glowing drift, brightest at dusk/evening!
			x = home + sin(theta * 0.95) * rng_span
			dir = 1 if cos(theta * 0.95) >= 0.0 else -1
			var lift := lerpf(7.5, 19.0, clampf(0.35 + dusk * 0.65, 0.0, 1.0))
			y_off = lift + sin(t * 3.4 + ph) * 5.2 + cos(t * 6.8 + ph) * 1.6
			var wing := sin(t * 15.5 + ph)
			sx = 0.86 + 0.18 * absf(wing)
			sy = 0.92 + 0.12 * absf(cos(t * 15.5 + ph))
			rot = sin(t * 3.4 + ph) * 0.10
			alpha = lerpf(0.68, 1.0, clampf(dusk * 1.25, 0.0, 1.0))
		"glint":
			# Rare Golden Relic Scarab: crisp shimmering skitter.
			var u := _stop_and_go_u(theta * 1.05, 0.28)
			var u2 := _stop_and_go_u((theta + 0.05) * 1.05, 0.28)
			x = home + u * rng_span
			dir = 1 if u2 >= u else -1
			y_off = absf(sin(t * 9.0 + ph)) * 1.2
			rot = sin(t * 9.0 + ph) * 0.04
		"dart":
			# Redrock sand lizard: sun-bask stillness then fast sprint bursts.
			var u := _stop_and_go_u(theta * 1.25, 0.50)
			var u2 := _stop_and_go_u((theta + 0.05) * 1.25, 0.50)
			x = home + u * rng_span
			var darting := absf(u2 - u) > 0.004
			dir = 1 if (u2 >= u if darting else cos(theta * 1.25) >= 0.0) else -1
			if darting:
				y_off = absf(sin(t * 15.0 + ph)) * 1.8
				sx = 1.08
				sy = 0.92
		"scuttle":
			# Redrock crab & gale-cliff stalker: snappy territorial side-scuttle & claw rock.
			var u := _stop_and_go_u(theta * 0.95, 0.24)
			var u2 := _stop_and_go_u((theta + 0.05) * 0.95, 0.24)
			x = home + u * rng_span
			dir = 1 if u2 >= u else -1
			y_off = absf(sin(t * 10.5 + ph)) * 1.6
			rot = sin(t * 10.5 + ph) * 0.06
		"march":
			# Heavy armored crystal beetle: steady unstoppable patrol stride.
			x = home + sin(theta * 0.80) * rng_span
			dir = 1 if cos(theta * 0.80) >= 0.0 else -1
			y_off = absf(sin(t * 6.5 + ph)) * 1.1
			rot = sin(t * 6.5 + ph) * 0.04
		_:
			x = home + sin(theta) * rng_span
			dir = 1 if cos(theta) >= 0.0 else -1

	return {
		"x": x, "y_off": y_off, "dir": dir,
		"sx": sx, "sy": sy, "rot": rot, "alpha": alpha
	}


static func creature_x(w: Dictionary, t: float) -> float:
	return float(creature_pose(w, t, 0.0).x)


static func creature_dir(w: Dictionary, t: float) -> int:
	return int(creature_pose(w, t, 0.0).dir)


static func nearby_interactable(s: Dictionary, cave_seed: int, t: float) -> Dictionary:
	var surf := ensure(s, cave_seed)
	var px := float(surf.player_x)
	var rover := ensure_rover(s)
	var layout := build_layout(cave_seed, limit(s))
	# Priority 1: Surface shops (地表行商 / 神秘商人)
	for st in surf.shops:
		if absf(px - float(st.x)) <= 4.5:
			return {"type": "shop", "data": st, "label": str(st.name), "prompt": "[E] 交易  " + str(st.name)}
	# Priority 2: Named local residents (check both live walking pos and home post)
	for npc in layout.residents:
		var nx := float(npc_pose(npc, t, px).x)
		if absf(px - nx) <= 4.5 or absf(px - float(npc.x)) <= 3.0:
			return {"type": "npc", "data": npc, "label": str(npc.name), "prompt": "[E] 对话  " + str(npc.name)}
	# Priority 2b: Roaming townsfolk & travelers
	for st_npc in layout.get("strollers", []):
		var sx := float(npc_pose(st_npc, t, px).x)
		if absf(px - sx) <= 3.6:
			return {"type": "npc", "data": st_npc, "label": str(st_npc.name), "prompt": "[E] 对话  " + str(st_npc.name)}
	# Priority 3: Docile surface creature with available daily forage
	for w in layout.wildlife:
		if w.hostile or surf.foraged.has(w.id):
			continue
		var wx := creature_x(w, t)
		if absf(px - wx) <= 4.5:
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
