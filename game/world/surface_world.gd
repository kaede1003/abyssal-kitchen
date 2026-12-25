extends RefCounted
## Ship-apron surface simulation:
## - Player movement & manual shaft diving are strictly restricted around the Pepper ship
##   (|x| <= APRON_LIMIT = 14.0m), with jumping allowed and NO surface combat/attack.
## - Periodically spawns Alien-Diner-style Live2D Caravans (商队) and Quest NPCs (任务NPC)
##   from off-screen edges (±22.5m) who walk up to the ship, pause with an overhead radial
##   countdown ring while available for trading / quests / dialogue, then wave goodbye and
##   walk back off-screen when time runs out.

const Districts = preload("res://game/core/districts.gd")

const APRON_LIMIT := 14.0
const VIEWPORT_EDGE_X := 22.5
const WALK_SPEED := 6.4
const VISITOR_WALK_SPEED := 4.35
const INTERACT_RANGE := 3.6
const DAWN_MINUTES := 480
const OPEN_MINUTES := 1140

const VISITOR_ROSTER := [
	{
		"id": "caravan_trader", "role": "caravan", "shop_idx": 0, "shop_kind": 10,
		"name": "咕噜商长", "title": "星际行商商队", "accent": Color("ffb85c"),
		"wait_sec": 52.0,
		"greet": "星际行商商队路过，来看看今日限量补给！",
		"bye": "商队启程去下一站啦，明天再见～",
		"lines": [
			"我的背囊里装着刚从外环运来的新鲜食材、矿材与井下医疗包，每日限量供应！",
			"主厨只管在飞船附近安心开井，路上顺道碰见我们商队就来补补货吧！"
		]
	},
	{
		"id": "caravan_mystic", "role": "caravan", "shop_idx": 1, "shop_kind": 11,
		"name": "星瞳秘商", "title": "秘境黑市商队", "accent": Color("a48cff"),
		"wait_sec": 48.0,
		"greet": "星光指引我来到船前……要看些稀有珍藏吗？",
		"bye": "星雾散去，我们下个潮汐再会。",
		"lines": [
			"我随身带着深层香料、晶片、爆破弹药与稀有星际燃料，每件都是当日限量。",
			"若在偶数日满载返航，别忘了在我这里换取紧俏的黑市燃料。"
		]
	},
	{
		"id": "caravan_jelly", "role": "caravan", "shop_idx": 0, "shop_kind": 10,
		"name": "泡芙海商", "title": "深海补给商队", "accent": Color("72ece1"),
		"wait_sec": 50.0,
		"greet": "咕噜噜～漂洋过海送来补给泡泡啦！",
		"bye": "乘着晚风继续漂流咯～",
		"lines": [
			"我用发光气泡保鲜了鲜嫩菌菇、岩壳肉和随身氧气罐，卖完就得等明天补舱啦。",
			"飞船的香气飘得好远，今晚开市我还想变回食客来蹭饭呢！"
		]
	},
	{
		"id": "quest_courier", "role": "quest",
		"name": "翎羽专员", "title": "星港委托信使", "accent": Color("6ce8ff"),
		"wait_sec": 48.0,
		"greet": "主厨！星港刚发来一批紧急物资委托！",
		"bye": "我先飞去下一座着陆场派单，祝下井顺利！",
		"lines": [
			"星港货运网急需本地井下的鲜活食材与矿石样本，接单交付即可领取丰厚星币与口碑！",
			"有已经完成或待领取的星港委托，随时可以趁我停靠飞船前直接结算。"
		],
		"micro": {"item": "ore", "qty": 2, "reward": 48, "rep": 2, "label": "星港急件：回收 2 份铜矿"}
	},
	{
		"id": "quest_scholar", "role": "quest",
		"name": "茸茸博士", "title": "深渊生态学者", "accent": Color("79f2a8"),
		"wait_sec": 46.0,
		"greet": "呀！这艘飞船底下的地层孢子好有趣！",
		"bye": "标本记录完毕，回营地整理论文去咯！",
		"lines": [
			"我正在收集各颗星球的深渊菌菇与岩层标本，愿意高价收购主厨手头多余的采集物。",
			"每次在飞船周围开井都能触及不同深度的生态层，采集到好样本记得拿来找我！"
		],
		"micro": {"item": "cap", "qty": 2, "reward": 44, "rep": 2, "label": "生态采样：提供 2 份灯菇"}
	},
	{
		"id": "quest_critic", "role": "quest",
		"name": "咪酱评审", "title": "星际美食评委", "accent": Color("ff9e7d"),
		"wait_sec": 45.0,
		"greet": "喵～闻着香味就找来了，今晚菜单准备好了吗？",
		"bye": "期待今晚的热菜，我先去转转啦喵～",
		"lines": [
			"星际食客们最挑剔食材的新鲜度了！把多余的鲜肉交给我试菜，我会给餐馆写好评提口碑。",
			"听说只要每晚准时开店，整条航线的饕客都会循着香味赶来呢。"
		],
		"micro": {"item": "meat", "qty": 2, "reward": 54, "rep": 3, "label": "试菜征集：提供 2 份岩蟹肉"}
	}
]

static var _layout_cache: Dictionary = {}


static func limit(_s: Dictionary = {}) -> float:
	return APRON_LIMIT


static func near_ship(_s: Dictionary = {}) -> bool:
	return true


static func ship_distance(s: Dictionary) -> int:
	var surf := ensure(s)
	return roundi(absf(float(surf.player_x)))


static func is_open_hour(s: Dictionary) -> bool:
	var surf := ensure(s)
	return bool(s.get("evening", false)) or int(surf.minutes) >= OPEN_MINUTES


static func time_text(minutes: int) -> String:
	var m := clampi(minutes, 0, 1439)
	return "%02d:%02d" % [m / 60, m % 60]


static func _default_shops(s: Dictionary) -> Array:
	var day := int(s.get("day", 1))
	return [
		{
			"id": "trader", "kind": 10, "name": "星际行商商队", "zone": "飞船停机坪",
			"x": -7, "day": day, "surface": true, "sold": {}
		},
		{
			"id": "mystic", "kind": 11, "name": "秘境黑市商队", "zone": "飞船停机坪",
			"x": 8, "day": day, "surface": true, "sold": {}
		}
	]


static func ensure(s: Dictionary, cave_seed: int = -1) -> Dictionary:
	var seed_val := cave_seed if cave_seed >= 0 else (Districts.active_seed(s) if s.has("seed_id") else 42)
	var day := int(s.get("day", 1))
	if not s.has("surface") or not s.surface is Dictionary:
		s.surface = {
			"player_x": 0.0, "facing": 1, "minutes": OPEN_MINUTES if s.get("evening", false) else DAWN_MINUTES,
			"day": day, "seed": seed_val, "talked": {}, "micro_done": {},
			"shops": _default_shops(s)
		}
	var surf: Dictionary = s.surface
	surf.player_x = clampf(float(surf.get("player_x", 0.0)), -APRON_LIMIT, APRON_LIMIT)
	surf.facing = -1 if int(surf.get("facing", 1)) < 0 else 1
	surf.minutes = clampi(int(surf.get("minutes", DAWN_MINUTES)), 0, 1439)
	if not surf.get("talked") is Dictionary:
		surf.talked = {}
	if not surf.get("micro_done") is Dictionary:
		surf.micro_done = {}
	if not surf.get("shops") is Array or surf.shops.size() < 2:
		surf.shops = _default_shops(s)
	if int(surf.get("seed", -1)) != seed_val:
		surf.seed = seed_val
		surf.player_x = 0.0
	if int(surf.get("day", -1)) != day:
		surf.day = day
		surf.minutes = OPEN_MINUTES if s.get("evening", false) else DAWN_MINUTES
		surf.micro_done = {}
		for st in surf.shops:
			st.day = day
			st.sold = {}
	if bool(s.get("evening", false)) and int(surf.minutes) < OPEN_MINUTES:
		surf.minutes = OPEN_MINUTES
	return surf


static func zone_at(_x: float) -> Dictionary:
	return {"id": "apron", "name": "飞船停机坪", "min": -APRON_LIMIT, "max": APRON_LIMIT, "color": Color("ffd480")}


static func elevation(_x: float, _seed_id: int = 42) -> float:
	# Flush with Vista.land / Climate.landscape native planetary horizon at y = 206.
	return 0.0


static func build_layout(seed_id: int, _lim: float = APRON_LIMIT) -> Dictionary:
	if _layout_cache.has(seed_id):
		return _layout_cache[seed_id]
	var layout := {"seed": seed_id, "props": []}
	_layout_cache[seed_id] = layout
	return layout


static func visitor_spec(vid: String) -> Dictionary:
	for row in VISITOR_ROSTER:
		if str(row.id) == vid:
			return row
	return VISITOR_ROSTER[0]


static func create_visitor_manager(seed_id: int, day: int) -> Dictionary:
	# Calm, non-spammy daily queue:
	# - Days 3, 6, 9, 12...: Black-Market Curio Caravan (caravan_mystic) + 1 Quest Delegate
	# - Odd non-multiple-of-3 days (1, 5, 7, 11...): Supply Caravan (Day 1 guaranteed caravan_trader) + 1 Quest Delegate
	# - Remaining even days (2, 4, 8, 10...): Quiet exploration days with only 1 Quest Delegate
	var quests := ["quest_courier", "quest_scholar", "quest_critic"]
	var quest: String = quests[posmod(day - 1, quests.size())]
	var queue: Array
	if day >= 3 and day % 3 == 0:
		queue = ["caravan_mystic", quest]
	elif day % 2 == 1:
		var caravan := "caravan_trader" if posmod((day - 1) / 2, 2) == 0 else "caravan_jelly"
		queue = [caravan, quest]
	else:
		queue = [quest]
	return {
		"seed": seed_id,
		"day": day,
		"queue": queue,
		"cursor": 0,
		"next_spawn": 2.0, # First visitor walks in smoothly shortly after arriving on apron
		"visitors": [],    # Array of live visitor dicts (capped at MAX_CONCURRENT_VISITORS)
		"serial": 0
	}


const MAX_CONCURRENT_VISITORS := 2
const QUEUE_SLOTS := [6.2, 10.4]
const MIN_VISITOR_GAP := 4.0


static func _next_queue_index(mgr: Dictionary, allow_front_fill: bool = false) -> int:
	var taken := {}
	var max_taken := -1
	for v in mgr.visitors:
		var q_idx := int(v.get("queue_slot", -1))
		if q_idx >= 0 and str(v.state) != "leaving":
			taken[q_idx] = true
			if q_idx > max_taken:
				max_taken = q_idx
	# Prefer appending cleanly behind the active queue so incoming visitors never walk through
	# a stationary talking/bye visitor; fall back to any open slot only when explicitly forced.
	for i in range(max_taken + 1, QUEUE_SLOTS.size()):
		if not taken.has(i):
			return i
	if allow_front_fill:
		for i in QUEUE_SLOTS.size():
			if not taken.has(i):
				return i
	return -1


static func _repack_queue(mgr: Dictionary, paused_uid: String = "") -> void:
	# Keep EVERY active non-"leaving" right-side visitor ("entering", "greet", "waiting", "bye")
	# in a strictly unique QUEUE_SLOTS index without ever stacking onto a "bye" or talking NPC.
	var pinned_slots := {}
	var movable: Array = []
	for v in mgr.visitors:
		if int(v.get("side", 1)) <= 0 or str(v.state) == "leaving":
			continue
		var st := str(v.state)
		var is_talking := (not paused_uid.is_empty() and str(v.get("uid", "")) == paused_uid)
		var cur_slot := int(v.get("queue_slot", -1))
		if st == "bye" or is_talking:
			if cur_slot < 0 or cur_slot >= QUEUE_SLOTS.size() or pinned_slots.has(cur_slot):
				# Pick the closest unassigned slot to this pinned visitor's current X.
				var best_i := -1
				var best_d := 1e9
				for si in QUEUE_SLOTS.size():
					if pinned_slots.has(si):
						continue
					var d := absf(float(v.x) - QUEUE_SLOTS[si])
					if d < best_d:
						best_d = d
						best_i = si
				cur_slot = best_i
			if cur_slot >= 0:
				v.queue_slot = cur_slot
				pinned_slots[cur_slot] = v
		elif cur_slot >= 0:
			movable.append(v)

	movable.sort_custom(func(a, b):
		var sa := int(a.get("queue_slot", 99))
		var sb := int(b.get("queue_slot", 99))
		if sa != sb:
			return sa < sb
		return float(a.get("x", 0.0)) < float(b.get("x", 0.0))
	)

	var used_slots := pinned_slots.duplicate()
	for v in movable:
		var old_slot := int(v.get("queue_slot", QUEUE_SLOTS.size()))
		# Find the lowest free slot without leapfrogging past a pinned ("bye"/talking) visitor ahead of us.
		var min_slot := 0
		for ps in pinned_slots.keys():
			if int(ps) < old_slot and int(ps) + 1 > min_slot:
				min_slot = int(ps) + 1
		var chosen := -1
		for si in range(min_slot, QUEUE_SLOTS.size()):
			if not used_slots.has(si):
				chosen = si
				break
		if chosen < 0:
			for si in QUEUE_SLOTS.size():
				if not used_slots.has(si):
					chosen = si
					break
		if chosen < 0:
			continue
		used_slots[chosen] = v
		v.queue_slot = chosen
		var want_x: float = QUEUE_SLOTS[chosen]
		if absf(float(v.stop_x) - want_x) > 0.05:
			v.stop_x = want_x
			if str(v.state) == "waiting" and absf(float(v.x) - want_x) > 0.12:
				v.state = "entering"
				v.state_t = 0.0


static func _needs_repack(mgr: Dictionary, paused_uid: String) -> bool:
	var seen := {}
	var has_gap_before_movable := false
	var lowest_free := -1
	var pinned := {}
	for v in mgr.visitors:
		if int(v.get("side", 1)) <= 0 or str(v.state) == "leaving":
			continue
		var q_idx := int(v.get("queue_slot", -1))
		if q_idx < 0 or q_idx >= QUEUE_SLOTS.size() or seen.has(q_idx):
			return true
		seen[q_idx] = v
		var is_talking := (not paused_uid.is_empty() and str(v.get("uid", "")) == paused_uid)
		if str(v.state) == "bye" or is_talking:
			pinned[q_idx] = true
	for si in QUEUE_SLOTS.size():
		if not seen.has(si):
			if lowest_free < 0:
				lowest_free = si
		elif lowest_free >= 0 and not pinned.has(si):
			var blocked := false
			for ps in pinned.keys():
				if int(ps) > lowest_free and int(ps) < si:
					blocked = true
					break
			if not blocked:
				has_gap_before_movable = true
				break
	return has_gap_before_movable


static func _enforce_visitor_separation(mgr: Dictionary, paused_uid: String) -> void:
	# Hard pairwise non-overlap safeguard: no two stationary ("waiting"/"greet"/"bye") visitors
	# may ever stand within MIN_VISITOR_GAP (>= 2.8) world units of each other on X.
	var stationary: Array = []
	for v in mgr.visitors:
		if str(v.state) in ["waiting", "greet", "bye"]:
			stationary.append(v)
	if stationary.size() < 2:
		return
	stationary.sort_custom(func(a, b):
		var xa := float(a.get("x", 0.0))
		var xb := float(b.get("x", 0.0))
		if absf(xa - xb) > 0.001:
			return xa < xb
		return int(a.get("queue_slot", 99)) < int(b.get("queue_slot", 99))
	)
	for _pass in 2:
		for i in range(stationary.size() - 1):
			var a: Dictionary = stationary[i]
			var b: Dictionary = stationary[i + 1]
			var dx := float(b.x) - float(a.x)
			if dx >= MIN_VISITOR_GAP:
				continue
			var deficit := MIN_VISITOR_GAP - dx
			var a_pin := (str(a.state) == "bye") or (not paused_uid.is_empty() and str(a.get("uid", "")) == paused_uid)
			var b_pin := (str(b.state) == "bye") or (not paused_uid.is_empty() and str(b.get("uid", "")) == paused_uid)
			var a_min := 5.6 if int(a.get("side", 1)) > 0 else -VIEWPORT_EDGE_X + 1.0
			var b_max := VIEWPORT_EDGE_X - 1.5
			if a_pin and not b_pin:
				b.x = minf(b_max, float(a.x) + MIN_VISITOR_GAP)
			elif b_pin and not a_pin:
				var want_a := float(b.x) - MIN_VISITOR_GAP
				if want_a >= a_min:
					a.x = want_a
				else:
					a.x = a_min
					b.x = minf(b_max, float(a.x) + MIN_VISITOR_GAP)
			else:
				var shift_a := minf(deficit * 0.5, maxf(0.0, float(a.x) - a_min))
				a.x = float(a.x) - shift_a
				b.x = minf(b_max, float(a.x) + MIN_VISITOR_GAP)
			# Keep non-pinned waiting stop_x aligned if pushed past tolerance so they don't snap back into overlap.
			if not b_pin and absf(float(b.stop_x) - float(a.x)) < MIN_VISITOR_GAP:
				b.stop_x = maxf(float(b.stop_x), float(b.x))


static func spawn_visitor(mgr: Dictionary, forced_id: String = "", forced_side: int = 0) -> Dictionary:
	var q_slot := -1
	var side := 1
	var stop_x: float = QUEUE_SLOTS[0]
	if forced_side < 0:
		side = -1
		stop_x = -10.2 - float(int(mgr.serial) % 3) * 0.55
	else:
		q_slot = _next_queue_index(mgr, not forced_id.is_empty())
		if q_slot < 0:
			return {}
		side = 1
		stop_x = QUEUE_SLOTS[q_slot]
	var vid := forced_id
	if vid.is_empty():
		var active_ids: Array = []
		for ex in mgr.visitors:
			active_ids.append(str(ex.id))
		var q: Array = mgr.queue
		for _try in q.size():
			var cand := str(q[int(mgr.cursor) % q.size()])
			mgr.cursor = (int(mgr.cursor) + 1) % q.size()
			if not cand in active_ids:
				vid = cand
				break
		if vid.is_empty():
			vid = str(q[0])
	var sp := visitor_spec(vid)
	mgr.serial = int(mgr.serial) + 1
	var v := {
		"uid": "%s_%d" % [vid, int(mgr.serial)],
		"id": vid,
		"role": str(sp.role),
		"name": str(sp.name),
		"title": str(sp.title),
		"accent": sp.accent,
		"shop_idx": int(sp.get("shop_idx", -1)),
		"side": side,
		"queue_slot": q_slot,
		"x": float(side) * VIEWPORT_EDGE_X,
		"stop_x": stop_x,
		"facing": -side, # Walks inward toward the ship!
		"state": "entering", # entering -> greet -> waiting -> bye -> leaving
		"state_t": 0.0,
		"wait_total": float(sp.wait_sec),
		"wait_left": float(sp.wait_sec),
		"phase": float(mgr.serial) * 1.37,
		"bubble": "",
		"bubble_t": 0.0,
		"greeted": false,
		"walk_dist": 0.0
	}
	mgr.visitors.append(v)
	return v


static func tick_visitors(mgr: Dictionary, dt: float, player_x: float, paused_uid: String = "") -> void:
	if mgr.is_empty():
		return
	# Advance orderly right-side arrival queue (capped at MAX_CONCURRENT_VISITORS with calm cadence)
	var active_count: int = mgr.visitors.size()
	if active_count < MAX_CONCURRENT_VISITORS and _next_queue_index(mgr) >= 0:
		mgr.next_spawn = maxf(0.0, float(mgr.next_spawn) - dt)
		if float(mgr.next_spawn) <= 0.0:
			var spawned := spawn_visitor(mgr)
			if not spawned.is_empty():
				var rng := RandomNumberGenerator.new()
				rng.seed = hash(Vector3i(int(mgr.get("seed", 42)), int(mgr.get("day", 1)), int(mgr.get("serial", 0)) * 37 + 19))
				mgr.next_spawn = 34.0 + float(rng.randi_range(0, 14))

	var departed_any := false
	var vi: int = mgr.visitors.size() - 1
	while vi >= 0:
		var v: Dictionary = mgr.visitors[vi]
		v.state_t = float(v.state_t) + dt
		if float(v.bubble_t) > 0.0:
			v.bubble_t = maxf(0.0, float(v.bubble_t) - dt)
			if float(v.bubble_t) <= 0.0:
				v.bubble = ""
		var st := str(v.state)
		var is_talking := (not paused_uid.is_empty() and str(v.uid) == paused_uid)
		match st:
			"entering":
				var target_x := float(v.stop_x)
				var old_x := float(v.x)
				# Maintain strict queue ordering while walking leftward toward the ship: never overtake or
				# stack onto an active non-"leaving" visitor holding an earlier slot ahead in line.
				if int(v.get("side", 1)) > 0 and old_x > target_x:
					var my_slot := int(v.get("queue_slot", -1))
					var min_walk_x := target_x
					for other in mgr.visitors:
						if other == v or str(other.state) == "leaving" or int(other.get("side", 1)) <= 0:
							continue
						var o_slot := int(other.get("queue_slot", -1))
						if o_slot >= 0 and (my_slot < 0 or o_slot < my_slot):
							min_walk_x = maxf(min_walk_x, float(other.x) + MIN_VISITOR_GAP)
					target_x = min_walk_x
				v.facing = 1 if target_x >= old_x else -1
				v.x = move_toward(old_x, target_x, VISITOR_WALK_SPEED * dt)
				v.walk_dist = float(v.get("walk_dist", 0.0)) + absf(float(v.x) - old_x)
				if absf(float(v.x) - float(v.stop_x)) <= 0.08:
					v.x = float(v.stop_x)
					v.facing = -int(v.side)
					if not bool(v.get("greeted", false)):
						v.greeted = true
						v.state = "greet"
						v.state_t = 0.0
						var sp := visitor_spec(str(v.id))
						v.bubble = str(sp.greet)
						v.bubble_t = 3.2
					else:
						v.state = "waiting"
						v.state_t = 0.0
			"greet":
				v.facing = 1 if player_x >= float(v.x) else -1
				if float(v.state_t) >= 1.35 or is_talking:
					if not is_talking and absf(float(v.x) - float(v.stop_x)) > 0.2:
						v.state = "entering"
					else:
						v.state = "waiting"
					v.state_t = 0.0
			"waiting":
				if absf(player_x - float(v.x)) <= 5.5:
					v.facing = 1 if player_x >= float(v.x) else -1
				else:
					v.facing = -int(v.side)
				if not is_talking:
					if absf(float(v.x) - float(v.stop_x)) > 0.2:
						v.state = "entering"
						v.state_t = 0.0
					else:
						v.wait_left = maxf(0.0, float(v.wait_left) - dt)
						if float(v.wait_left) <= 0.0:
							v.state = "bye"
							v.state_t = 0.0
							var sp := visitor_spec(str(v.id))
							v.bubble = str(sp.bye)
							v.bubble_t = 2.6
			"bye":
				if float(v.state_t) >= 1.05:
					v.state = "leaving"
					v.state_t = 0.0
					v.queue_slot = -1
					v.facing = int(v.side) # Turn outward toward viewport edge!
					departed_any = true
			"leaving":
				var exit_x := float(v.side) * (VIEWPORT_EDGE_X + 1.5)
				var old_x := float(v.x)
				v.facing = 1 if exit_x >= old_x else -1
				v.x = move_toward(old_x, exit_x, VISITOR_WALK_SPEED * dt)
				v.walk_dist = float(v.get("walk_dist", 0.0)) + absf(float(v.x) - old_x)
				if absf(float(v.x) - exit_x) <= 0.15:
					mgr.visitors.remove_at(vi)
					mgr.next_spawn = maxf(float(mgr.next_spawn), 22.0)
					departed_any = true
		vi -= 1
	if departed_any or _needs_repack(mgr, paused_uid):
		_repack_queue(mgr, paused_uid)
	_enforce_visitor_separation(mgr, paused_uid)


static func visitor_action(v: Dictionary, paused_uid: String = "") -> String:
	var st := str(v.get("state", "waiting"))
	if not paused_uid.is_empty() and str(v.get("uid", "")) == paused_uid:
		return "talk"
	match st:
		"entering", "leaving":
			return "walk"
		"greet":
			return "greet"
		"bye":
			return "bye"
		_:
			return "idle"


static func nearest_visitor(mgr: Dictionary, player_x: float, max_dist: float = INTERACT_RANGE) -> Dictionary:
	if mgr.is_empty():
		return {}
	var best: Dictionary = {}
	var best_d := max_dist
	for v in mgr.get("visitors", []):
		if str(v.state) not in ["greet", "waiting"]:
			continue
		var d := absf(float(v.x) - player_x)
		if d < best_d:
			best_d = d
			best = v
	return best


static func prompt_for_visitor(v: Dictionary) -> String:
	if v.is_empty():
		return ""
	if str(v.role) == "caravan":
		return "[E] " + L10n.t("访问商队") + " " + L10n.t(str(v.name))
	return "[E] " + L10n.t("对话") + " " + L10n.t(str(v.name))


static func visitor_shop(s: Dictionary, v: Dictionary) -> Dictionary:
	var surf := ensure(s)
	var idx := clampi(int(v.get("shop_idx", 0)), 0, maxi(0, surf.shops.size() - 1))
	if surf.shops.is_empty():
		return {}
	var st: Dictionary = surf.shops[idx]
	st.name = str(v.get("title", st.get("name", "星际行商商队")))
	st.visitor_id = str(v.get("id", "caravan_trader"))
	st.visitor_name = str(v.get("name", "咕噜商长"))
	st.x = roundi(float(v.get("x", st.get("x", -10))))
	return st


static func micro_order_available(s: Dictionary, vid: String) -> Dictionary:
	var surf := ensure(s)
	if bool(surf.micro_done.get(vid, false)):
		return {}
	var sp := visitor_spec(vid)
	return sp.get("micro", {}).duplicate()


static func complete_micro_order(game, vid: String) -> bool:
	var order := micro_order_available(game.s, vid)
	if order.is_empty():
		return false
	var item := str(order.item)
	var qty := int(order.qty)
	if not game.pay({item: qty}):
		return false
	var reward := int(order.reward)
	var rep_add := int(order.rep)
	game.s.credits += reward
	game.s.rep = mini(100, int(game.s.rep) + rep_add)
	var surf := ensure(game.s, game.cave_seed())
	surf.micro_done[vid] = true
	surf.visitor_bounty = int(surf.get("visitor_bounty", 0)) + reward
	var sp := visitor_spec(vid)
	game.log_line("完成%s的来访小委托，获得 %d 星币、+%d 口碑。" % [str(sp.name), reward, rep_add])
	game.notice("来访委托完成   +%d 星币   +%d 口碑" % [reward, rep_add])
	Sound.fx("cash")
	game.save_game()
	return true
