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
		"wait_sec": 34.0,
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
		"wait_sec": 32.0,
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
		"wait_sec": 30.0,
		"greet": "咕噜噜～漂洋过海送来补给泡泡啦！",
		"bye": "乘着晚风继续漂流咯～",
		"lines": [
			"我用发光气泡保鲜了鲜嫩菌菇、岩壳肉和随身氧气罐，卖完就得等明天补舱啦。",
			"飞船的香气飘得好远，晚上 19:00 我还想变回食客来蹭饭呢！"
		]
	},
	{
		"id": "quest_courier", "role": "quest",
		"name": "翎羽专员", "title": "星港委托信使", "accent": Color("6ce8ff"),
		"wait_sec": 30.0,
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
		"wait_sec": 29.0,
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
		"wait_sec": 28.0,
		"greet": "喵～闻着香味就找来了，今晚菜单准备好了吗？",
		"bye": "期待今晚 19:00 的热菜，我先去转转啦喵～",
		"lines": [
			"星际食客们最挑剔食材的新鲜度了！把多余的鲜肉交给我试菜，我会给餐馆写好评提口碑。",
			"听说只要在晚上 19:00 准时开店，整条航线的饕客都会循着香味赶来呢。"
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
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(seed_id + day * 131, 9107))
	var order: Array = []
	for row in VISITOR_ROSTER:
		order.append(str(row.id))
	# Deterministic pleasant mix: always alternate caravan <-> quest so both appear quickly!
	var caravans := ["caravan_trader", "caravan_mystic", "caravan_jelly"]
	var quests := ["quest_courier", "quest_scholar", "quest_critic"]
	var c_start := posmod(day + seed_id, caravans.size())
	var q_start := posmod(day * 2 + seed_id, quests.size())
	var queue: Array = []
	for i in 3:
		queue.append(caravans[(c_start + i) % caravans.size()])
		queue.append(quests[(q_start + i) % quests.size()])
	return {
		"seed": seed_id,
		"day": day,
		"queue": queue,
		"cursor": 0,
		"next_spawn": 0.35, # First visitor walks in from off-screen almost immediately!
		"visitors": [],     # Array of live visitor dicts (max 2: left slot & right slot)
		"serial": 0
	}


const QUEUE_SLOTS := [6.8, 10.2, 13.4]


static func _next_queue_index(mgr: Dictionary) -> int:
	var taken := {}
	for v in mgr.visitors:
		var q_idx := int(v.get("queue_slot", -1))
		if q_idx >= 0 and str(v.state) != "leaving":
			taken[q_idx] = true
	for i in QUEUE_SLOTS.size():
		if not taken.has(i):
			return i
	return -1


static func _repack_queue(mgr: Dictionary) -> void:
	# Smoothly step queued right-side visitors forward when a front slot frees up!
	var queued: Array = []
	for v in mgr.visitors:
		if int(v.get("queue_slot", -1)) >= 0 and str(v.state) in ["entering", "greet", "waiting"]:
			queued.append(v)
	queued.sort_custom(func(a, b): return int(a.get("queue_slot", 99)) < int(b.get("queue_slot", 99)))
	for i in queued.size():
		var v: Dictionary = queued[i]
		v.queue_slot = i
		var want_x: float = QUEUE_SLOTS[mini(i, QUEUE_SLOTS.size() - 1)]
		if absf(float(v.stop_x) - want_x) > 0.05:
			v.stop_x = want_x
			if str(v.state) == "waiting" and absf(float(v.x) - want_x) > 0.12:
				v.state = "entering"
				v.state_t = 0.0


static func spawn_visitor(mgr: Dictionary, forced_id: String = "", forced_side: int = 0) -> Dictionary:
	var q_slot := -1
	var side := 1
	var stop_x := 6.8
	if forced_side < 0:
		side = -1
		stop_x = -10.2 - float(int(mgr.serial) % 3) * 0.55
	else:
		q_slot = _next_queue_index(mgr)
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
	# Advance orderly right-side arrival queue (up to 3 visitors lined up neatly beside the ship!)
	if _next_queue_index(mgr) >= 0:
		mgr.next_spawn = maxf(0.0, float(mgr.next_spawn) - dt)
		if float(mgr.next_spawn) <= 0.0:
			var spawned := spawn_visitor(mgr)
			if not spawned.is_empty():
				mgr.next_spawn = 3.2 if mgr.visitors.size() < 2 else 6.8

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
				v.facing = 1 if target_x >= old_x else -1
				v.x = move_toward(old_x, target_x, VISITOR_WALK_SPEED * dt)
				v.walk_dist = float(v.get("walk_dist", 0.0)) + absf(float(v.x) - old_x)
				if absf(float(v.x) - target_x) <= 0.08:
					v.x = target_x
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
					v.state = "waiting"
					v.state_t = 0.0
			"waiting":
				if absf(player_x - float(v.x)) <= 5.5:
					v.facing = 1 if player_x >= float(v.x) else -1
				else:
					v.facing = -int(v.side)
				if not is_talking:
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
					mgr.next_spawn = minf(float(mgr.next_spawn), 3.8)
					departed_any = true
		vi -= 1
	if departed_any:
		_repack_queue(mgr)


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
