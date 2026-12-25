extends RefCounted
## One dinner's ledger and queue. Values reachable through d are JSON data.
## No timers outside the ledger, so a flying dish can be saved and paid exactly once.

signal cue(event: String, seat: int, line: String)
signal departing(kind: String)
# Fired once per paid order, after updating the report and earned yeast.
signal served(guest: Dictionary, fresh: bool, garnish: String)

const Chef = preload("res://game/core/deep_chef.gd")
const Market = preload("res://game/food/market_tips.gd")
const Style = preload("res://game/food/service_style.gd")
const Research = preload("res://game/core/research.gd")
const Regulars=preload("res://game/food/regulars.gd")
const Letter=preload("res://game/food/convoy_letter.gd")
const Bento=preload("res://game/food/convoy_bento.gd")
const Tasting=preload("res://game/food/wild_tasting.gd")
const Forage=preload("res://game/food/forage_menu.gd")
const DISHES := [
	"soup", "grill", "skewer", "rice", "feast", "bread",
	"moss_salad", "spore_chowder",
	"tide_sashimi", "pearl_stew",
	"crystal_skewers", "amber_broth",
	"magma_steak", "volt_noodles",
	"starlight_souffle", "abyssal_banquet",
]
# Optional deep ingredients improve the matching main course, independently
# of the prepared snack served alongside it. Prices precede menu/hull bonuses.
const SPECIALTIES := {
	"rice":{"item":"pearls","name":"月白蚌釜饭","extra":32},
	"feast":{"item":"cinder","name":"焰心果盛宴","extra":60}
}
const COOK_TIME := {
	"bread": 1.6, "soup": 2.1, "grill": 2.45, "skewer": 2.7, "rice": 2.9, "feast": 3.2,
	"moss_salad": 2.0, "spore_chowder": 2.35,
	"tide_sashimi": 2.6, "pearl_stew": 2.85,
	"crystal_skewers": 2.95, "amber_broth": 3.1,
	"magma_steak": 3.25, "volt_noodles": 3.35,
	"starlight_souffle": 3.55, "abyssal_banquet": 3.8,
}
const SPECIAL_NIGHTS := {
	"farewell_banquet": {
		"title": "星港告别盛宴",
		"badge": "告别盛宴  小费 +50%",
		"tip": "飞船已全面修复！今夜举办星港告别盛宴，全员小费 +50%，打烊后解锁星港告别盛宴剧情。",
		"tint": Color("b86714"),
	},
	"caravan_feast": {
		"title": "星际商队盛宴夜",
		"badge": "商队盛宴  菜价 +30%",
		"tip": "远航商队途经星港！今晚额外增加 2 位星际旅客，全部主菜售价 +30%。",
		"tint": Color("16695e"),
	},
	"critic_raid": {
		"title": "美食评审突访夜",
		"badge": "美食评审  招牌小费 +55%",
		"tip": "星际美食评审悄然造访！招牌主菜小费 +55%，且每份额外提升 +1 餐厅口碑。",
		"tint": Color("9a2c42"),
	},
}
const REGULARS := ["mole", "moss", "slug"]
const Weather = preload("res://game/food/service_weather.gd")
const Shuttle = preload("res://game/food/shuttle.gd")
const TRAVELLERS := Shuttle.TRAVELLERS


static func special_night_type(s: Dictionary) -> String:
	if str(s.get("mode", "")) == "story" and int(s.get("repaired", 0)) >= 3 and not bool(s.get("farewell_banquet_done", false)):
		return "farewell_banquet"
	var day := int(s.get("day", 1))
	if day >= 8 and day % 8 == 0:
		return "caravan_feast"
	if day >= 6 and day % 6 == 0:
		return "critic_raid"
	return ""
const GUESTS := {
	"mole": ["矿工阿砾", "grill", "多烤点焦边！", "香！", "明天还来。"],
	"moss": ["叶尾小青", "soup", "好香啊。", "热乎乎的！", "有家的味道。"],
	"slug": ["慢慢", "rice", "我不赶时间。", "连盘子都想吃。", "圆滚滚了。"],
	"pilot": ["飞行员啾啾", "skewer", "有辣的吗？", "值得绕路！", "准点起飞。"],
	"jelly": ["水母露露", "soup", "靠窗的座位！", "像银河一样。", "还想来一碗。"],
	"lamp": ["夜航灯鱼", "feast", "好暖的灯。", "下次还来！", "标进航图了。"],
	"robot": ["邮差七号", "rice", "请求补给。", "幸福满格。", "味觉测试通过。"],
	"merchant": ["灰帽商人", "grill", "明早有好货。", "明早见。", "黑市等你。"]
}
const TEA_SECONDS := 8.0
const COOLING_MARGIN := 3.0
const FLIGHT := 0.65
const LEAVING := 1.25
const ARRIVAL_GAP := 1.7
const EATING := 2.4
const BRAWL_TIME := 1.55
const PROTECTED_STOCK := ["core", "carapace", "antitoxin", "servo", "gyro", "igniter", "pearls", "cinder", "yeast"]

var d: Dictionary
var recipes: Dictionary


func _init() -> void:
	recipes = Game.recipes()
	if Game.s.dinner.is_empty():
		Game.s.dinner = _new_shift()
	d = Game.s.dinner
	Weather.prepare(Game.s,d,REGULARS)
	if not d.has("shuttle"):
		d.shuttle = Shuttle.manifest(d)
	# Old saves only recorded the chosen dish. If other meals were available,
	# bread had to be a deliberate choice. An empty pantry keeps auto-pairing.
	if not d.has("bread_only"):
		d.bread_only = d.special == "bread" and (d.get("reserve", false) or best_dish() != "bread")
	d.speed = 2 if int(d.get("speed", 1)) >= 2 else 1
	if d.stage == "prep" and Game.s.get("world", {}) is Dictionary and Game.s.world.has("pending_private_course"):
		var queued: Variant = Game.s.world.get("pending_private_course", {})
		Game.s.world.erase("pending_private_course")
		if queued is Dictionary and not str(queued.get("id", "")).is_empty():
			reserve_course(str(queued.id), str(queued.get("sample", "")))


func level(key: String) -> int:
	var rank := clampi(int(Game.s.shop.get(key, 0)), 0, 2)
	if key == "hangar" and Game.s.get("hull", 0) == 4:
		rank = maxi(1,rank)
	return rank


func _new_shift() -> Dictionary:
	var slots := []
	var hull := int(Game.s.get("hull", 0))
	var capacity := int([3,3,2,3,4][hull]) + level("seats")
	for i in range(capacity):
		slots.append({})
	var line := []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Game.s.seed_id) * 7477 + int(Game.s.total_days) * 3571 + int(Game.s.day)
	var storm:=Weather.restricted(Game.s)
	var hangar := level("hangar") if storm==Weather.CLEAR else 0
	var local_offset := rng.randi_range(0, 2)
	var visitor_offset := rng.randi_range(0, 3)
	var local := 0
	var visitor := 0
	var special_night := special_night_type(Game.s)
	var arrivals := 2 * capacity + hangar + (1 if hull == 4 else 0)
	if storm!=Weather.CLEAR:
		arrivals=Weather.EMERGENCY_GUESTS
	var late_game: bool = int(Game.s.day) >= 4 or int(Game.s.total_days) >= 4 or int(Game.s.clues) >= 2 or (str(Game.s.mode) == "story" and int(Game.s.repaired) >= 1)
	var brawl_quota := 0
	if late_game and storm == Weather.CLEAR and arrivals >= 5:
		brawl_quota = 2 if (int(Game.s.day) >= 8 or (str(Game.s.mode) == "story" and int(Game.s.repaired) >= 2)) else 1
	for i in range(arrivals):
		var kind: String
		if i == 1 and int(Game.s.day) % 2 == 0:
			kind = "merchant"
		elif hangar > 0 and ((hull == 4 and i == arrivals - 1) or i % (4 if hangar == 1 else 2) == 0):
			kind = TRAVELLERS[(visitor + visitor_offset) % TRAVELLERS.size()]
			visitor += 1
		else:
			kind = REGULARS[(local + local_offset) % REGULARS.size()]
			local += 1
		# Every rush has both a hurried and a laid-back customer.
		var impatient := i == 2 or (i > 2 and rng.randf() < 0.35)
		var patience := rng.randf_range(11.0, 13.0) if impatient else rng.randf_range(17.0, 21.0)
		if kind == "slug" and not impatient:
			patience += 3.0
		if storm==Weather.HEAT:patience-=2.0
		line.append({"kind": kind, "impatient": impatient, "limit": snappedf(patience, 0.1)})
	if special_night == "caravan_feast":
		for c_i in 2:
			var c_kind: String = TRAVELLERS[(visitor + visitor_offset + c_i) % TRAVELLERS.size()] if storm == Weather.CLEAR else REGULARS[(local + local_offset + c_i) % REGULARS.size()]
			var c_patience := rng.randf_range(17.5, 21.0)
			if storm == Weather.HEAT:
				c_patience -= 2.0
			line.append({"kind": c_kind, "impatient": false, "limit": snappedf(c_patience, 0.1)})
			arrivals += 1
	for b_i in brawl_quota:
		var tier := 1
		if int(Game.s.day) >= 9 or (Game.s.mode == "story" and int(Game.s.repaired) >= 2):
			tier = 2 + (rng.randi() % 2)
		elif int(Game.s.day) >= 6 or (Game.s.mode == "story" and int(Game.s.repaired) >= 1):
			tier = 1 + (rng.randi() % 2)
		var b_kind: String = REGULARS[rng.randi() % REGULARS.size()]
		var insert_at := mini(line.size(), maxi(2, line.size() - 1 - b_i * 2))
		line.insert(insert_at, {"kind": b_kind, "impatient": true, "limit": 12.0, "rowdy": true, "brawl_power": tier})
	var chosen := best_dish()
	if Game.s.world.has("atlas"):
		var order := preload("res://game/core/shore_suppers.gd").request(Game.s)
		if not order.is_empty() and int(order.get("left", 1)) == 0:
			var od := str(order.get("dish", ""))
			if servings(od) > 0 and local_recipe(od):
				chosen = od
	return {
		"weather":storm,"stage": "prep", "clock": 0.0, "speed": 1, "special": chosen,
		"special_night": special_night,
		"reserve": false, "bread_only": false, "queue": line, "index": 0, "next": 0.0,
		"slots": slots, "ticket": -1, "tea": 1, "tea_time": 0.0,
		"assistant": 0.25, "rep_start": int(Game.s.rep),
		"informant": "",
		"report": {"total": arrivals, "served": 0, "lost": 0, "earned": 0,
			"special_night": special_night,
			"bonus_dishes":0, "bonus_sales":0,
			"base": 0, "tips": 0, "rep_delta": 0, "clue": 0, "yeast": 0,
			"market": false, "quest": false, "aliens": 0, "dishes": {},
			"consumed": {}, "brawl_loss": 0, "stolen": {},
			"riots": 0, "interventions": 0}
	}


func servings(id: String, reserve_orders := false) -> int:
	if not recipes.has(id) or int(recipes[id].level) > level("stove"):
		return 0
	if id == "bread":
		return 999
	var portions := 999
	for item in recipes[id].cost:
		var count: int = Game.count(item)
		if id=="soup" and item=="cap" and Game.s.get("backup_meal",false):
			count+=1
		if reserve_orders:
			# Waiting customers have a claim, not a charge. If they leave,
			# the ingredients simply stay in the pantry.
			for guest in d.slots:
				if guest.get("state", "") in ["arrive", "wait"]:
					count -= int(recipes[guest.dish].cost.get(item, 0))
					if guest.has("bento") and item==guest.ingredient:count-=1
		portions = mini(portions, floori(float(count) / float(recipes[id].cost[item])))
	return maxi(0, portions)


static func specialty(id:String)->Dictionary:
	return SPECIALTIES[id] if SPECIALTIES.has(id) else Forage.choice(Game.s,id)


static func dish_name(id: String, ingredient := "") -> String:
	var extra:=specialty(id)
	if not extra.is_empty() and extra.item==ingredient:return extra.name
	return Game.item_name(id)


func specialty_count(id: String, claims := false) -> int:
	var extra:=specialty(id)
	if extra.is_empty():return 0
	var item:String=extra.item
	var available:=Game.count(item) if SPECIALTIES.has(id) else Game.local_food_count(item)
	if claims:
		for order in d.slots:
			if order.get("state") in ["arrive","wait"] and order.get("ingredient","")==item:
				available -= 1
	return maxi(0,available)


func _ingredient(id: String) -> String:
	return specialty(id).item if specialty_count(id,true)>0 else ""


func local_recipe(id:String)->bool:
	if not Game.local_haul() or not recipes.has(id):return false
	var extra:=specialty(id)
	if not extra.is_empty() and Game.local_food_count(extra.item)>0:return true
	for item in recipes[id].cost:
		if Game.local_food_count(item)>0:return true
	return false


func best_dish(reserve_orders := false) -> String:
	var winner := "bread"
	var best := price(winner,false)
	var fresh:=false
	for id in DISHES:
		var value := price(id,false,specialty_count(id,reserve_orders)>0)
		var local:=local_recipe(id)
		if ((local and not fresh) or (local==fresh and value>best)) and servings(id,reserve_orders)>0:
			winner=id
			best=value
			fresh=local
	return winner


func select(id: String) -> bool:
	if d.stage != "prep" or not DISHES.has(id) or servings(id) == 0:
		return false
	if d.special!=id:
		d.erase("private_order")
		d.erase("duo")
	d.special = id
	d.bread_only = id == "bread"
	return true


func keep_snacks_on_bread() -> bool:
	return d.bread_only if d.special == "bread" else d.reserve


func toggle_policy() -> void:
	if d.stage != "prep":
		return
	if d.special == "bread":
		d.bread_only = not d.bread_only
	elif d.has("duo"):
		d.erase("duo")
	elif d.reserve:
		d.reserve=false
		var second:=companion()
		if not second.is_empty():d.duo=second
	else:
		d.reserve=true


func companion()->String:
	if d.has("bento"):return ""
	return Market.companion(self) if Chef.available(Game.s) else ""


func _order(kind: String) -> String:
	if d.index==1 and d.has("duo") and servings(d.duo,true)>0:return d.duo
	if servings(d.special, true) > 0:
		return d.special
	if d.reserve:
		return "bread"
	var favorite: String = GUESTS[kind][1]
	return favorite if servings(favorite, true) > 0 else best_dish(true)


func style_id() -> String:
	var id: String = d.get("style","normal")
	return id if id in Style.IDS and Game.s.world.has("continent") else "normal"


func select_style(id: String) -> bool:
	if d.stage != "prep" or id not in Style.IDS or not Game.s.world.has("continent"):return false
	d.style = id
	return true


func style_issue(id := "") -> String:
	if id.is_empty():id = style_id()
	if id == "normal":return ""
	if id not in Style.IDS or not Game.s.world.has("continent"):return "此处仅常规营业"
	if id == "rush" and d.weather != Weather.CLEAR:return "请先安装防护"
	if id == "chef" and (d.special == "bread" or servings(d.special) == 0):return "请改选招牌主菜"
	var missing := int(Style.COST[id]) - Game.count("yeast")
	return "还缺 %d 星酵" % missing if missing > 0 else ""


func style_tip(id: String) -> String:
	if id not in Style.IDS:return ""
	var title: String = Style.LABEL[id]
	if id != "normal":title += "  开张消耗 %d 星酵" % Style.COST[id]
	var detail := title + "\n" + Style.description(id,level("cook"),level("guard"))
	var issue := style_issue(id) if d.stage=="prep" else ""
	return detail if issue.is_empty() else detail+"\n"+issue


func guest_total() -> int:
	if d.stage == "prep" and style_id() == "rush" and d.weather == Weather.CLEAR:
		return d.queue.size() + Style.EXTRA_GUESTS
	return d.report.total


func reserve_course(id:String,sample:="")->bool:
	if not id.is_empty() and d.has("bento"):return false
	return Chef.reserve(self,id,sample)


func taste(index:int)->bool:
	return Tasting.toggle(d,index)


func begin(docking_delay: float = 0.0) -> bool:
	if d.stage != "prep" or not is_same(d,Game.s.dinner) or not style_issue().is_empty():return false
	if not Chef.valid_booking(self):return false
	if d.has("bento") and not Bento.issue(self).is_empty():return false
	if d.has("duo") and d.duo!=companion():return false
	var id := style_id()
	if id != "normal" and not Game.pay({"yeast":Style.COST[id]}):return false
	Style.prepare(d,id,REGULARS,level("guard"))
	Chef.seat(d)
	Tasting.begin(d)
	d.shuttle = Shuttle.manifest(d)
	d.stage = "service"
	d.next = maxf(0.0, docking_delay)
	d.assistant = 0.25
	_arrival()
	cue.emit("open", -1, "")
	return true


func _arrival() -> void:
	if d.index >= d.queue.size() or d.next > 0.0:
		return
	var seat: int = d.slots.find({})
	if seat == -1 or seat>=Weather.open_places(d):
		return
	var guest: Dictionary = d.queue[d.index].duplicate()
	if guest.kind in TRAVELLERS and Shuttle.hatch_busy(d.shuttle):
		return
	guest.merge({
		"dish": _order(guest.kind), "state": "arrive", "time": 0.0,
		"wait": guest.limit, "duration": 1.1 if d.index == 0 else 1.25 + 0.2 * seat,
		"saved": false, "lane": "", "paid": 0, "bonus": 0
	})
	guest.ingredient = Chef.ingredient(guest) if guest.has("chef_order") else _ingredient(guest.dish)
	Bento.assign(d,guest)
	Tasting.assign(d,guest)
	Letter.assign(Game.s,d,guest)
	d.slots[seat] = guest
	d.index += 1
	d.next = 3.0 if d.weather==Weather.RAIN else ARRIVAL_GAP
	if style_id() == "rush":d.next = Style.RUSH_GAP
	if guest.kind == "merchant" and not Game.s.world.has("continent"):
		d.report.market = true
		Game.s.market = true
	cue.emit("door", seat, "")


func active(lane: String) -> int:
	for i in range(d.slots.size()):
		var guest: Dictionary = d.slots[i]
		if guest.get("state") == "cook" and guest.lane == lane:
			return i
	return -1


# An impatient guest will send back a cold pancake three seconds early.
# The card and the Space-key recommendation use this same effective deadline.
static func wants_hot(guest: Dictionary) -> bool:
	return guest.impatient and guest.dish == "bread" and not guest.saved


static func time_left(guest: Dictionary) -> float:
	return float(guest.wait) - (COOLING_MARGIN if wants_hot(guest) else 0.0)


func urgent(exclude_ticket := false) -> int:
	var result := -1
	var remaining := INF
	for i in range(d.slots.size()):
		var guest: Dictionary = d.slots[i]
		if guest.get("state") != "wait" or (exclude_ticket and i == d.ticket):
			continue
		if time_left(guest) < remaining:
			result = i
			remaining = time_left(guest)
	return result


func choose(index := -1) -> bool:
	if d.stage != "service":
		return false
	if d.ticket >= 0 and (d.ticket >= d.slots.size() or d.slots[int(d.ticket)].get("state") != "wait"):
		d.ticket = -1
	if index < 0:
		if d.ticket >= 0:
			return false
		index = urgent()
	if index < 0 or index >= d.slots.size() or d.slots[index].get("state") != "wait":
		return false
	if active("chef") == -1:
		_cook(index, "chef")
	elif d.ticket != index:
		d.ticket = index
		cue.emit("queue", index, "")
	else:
		return false
	return true


func _record_consumed(cost: Dictionary) -> void:
	if not d.report.has("consumed"):
		d.report.consumed = {}
	for item in cost:
		var qty := int(cost[item])
		if qty > 0:
			d.report.consumed[item] = int(d.report.consumed.get(item, 0)) + qty


func _cook(index: int, lane: String) -> void:
	var guest: Dictionary = d.slots[index]
	if d.ticket == index:
		d.ticket = -1
	# A waiting diner reserves one premium ingredient. Charge it in the same
	# transaction as the base recipe, and allow a cancelled claim to be reused.
	var cost: Dictionary = recipes[guest.dish].cost.duplicate()
	var ingredient: String = guest.get("ingredient","")
	if ingredient.is_empty():
		ingredient = _ingredient(guest.dish)
	if not ingredient.is_empty() and Game.count(ingredient)>0:
		cost[ingredient] = 1
	else:
		ingredient = ""
	var commissioned:=guest.has("chef_order")
	var complete:=not commissioned or not ingredient.is_empty() and Chef.chargeable(guest,cost)
	if guest.has("bento"):complete=ingredient==d.bento
	# Capture the origin before consuming the ingredients. This travels
	# with the order through cooking, flight and a possible mid-shift save.
	var fresh:=false
	guest.harvest=[]
	for item in cost:
		if Game.local_food_count(item)>0:
			fresh=true
			guest.harvest.append(item)
	var deep:=SPECIALTIES.has(guest.dish) and not ingredient.is_empty() and Game.local_food_count(ingredient)>0
	if guest.has("bento") and ingredient=="spice":deep=false
	# Starter ships supply one broth when the pantry lacks mushrooms.
	# A regional addition is still a real resource and must be charged.
	var broth:bool=guest.dish=="soup" and Game.s.get("backup_meal",false) and Game.count("cap")==0
	if broth:cost.erase("cap")
	if not complete or not Game.pay(cost):
		guest.harvest.clear()
		fresh=false
		deep=false
		ingredient = ""
		guest.erase("bento")
		if not broth:guest.dish = "bread"
	else:
		_record_consumed(cost)
		if commissioned:guest.chef_prepared=true
		elif guest.has("bento"):guest.bento="charged"
	if broth:Game.s.backup_meal=false
	guest.ingredient = ingredient
	guest.fresh=fresh
	guest.deep=deep
	guest.state = "cook"
	guest.duration = COOK_TIME[guest.dish] * (1.0 - 0.08 * level("stove"))
	if lane == "cook":
		guest.duration *= 1.45 if level("cook") == 1 else 1.15
	guest.duration *= Style.cook_factor(style_id(),level("cook"))
	guest.duration = Weather.cook_time(d,guest.duration)
	guest.lane = lane
	Tasting.plate(d,guest)
	guest.time = 0.0
	cue.emit("cook", index, "")


func tea() -> bool:
	if d.stage != "service" or d.tea <= 0 or urgent() == -1:
		return false
	d.tea -= 1
	d.tea_time = 1.5
	for guest in d.slots:
		if guest.get("state") == "wait":
			guest.wait += TEA_SECONDS+(3. if d.report.get("tasting_style")==0 else 0.)
	cue.emit("tea", -1, "")
	return true


func _resolve_brawl(i: int) -> void:
	var guest: Dictionary = d.slots[i]
	var guard_lv := level("guard")
	var threat := clampi(int(guest.get("brawl_power", 1)), 1, 3)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Game.s.seed_id) * 5113 + int(Game.s.day) * 97 + i * 31 + int(d.clock * 10.0)
	var won := false
	if guard_lv >= 2:
		won = true if threat <= 2 else (rng.randf() < 0.82)
	elif guard_lv == 1:
		won = true if threat <= 1 else (rng.randf() < (0.72 if threat == 2 else 0.35))
	if won:
		d.report.interventions = int(d.report.get("interventions", 0)) + 1
		Game.inc("interventions")
		Game.achieve("security")
		Shuttle.leave(d, guest)
		cue.emit("guard", i, "保安出手平息了闹事！")
		return
	# No guard or guard overpowered: revenue loss + small chance of losing 1 non-quest warehouse item
	d.report.riots = int(d.report.get("riots", 0)) + 1
	Game.inc("riots")
	var base_loss := maxi(12, roundi(maxi(40, int(d.report.earned)) * 0.22))
	var actual_loss := mini(mini(int(Game.s.credits), int(d.report.earned)), base_loss)
	Game.s.credits = maxi(0, int(Game.s.credits) - actual_loss)
	Game.s.stats["earned"] = maxi(0, int(Game.s.stats.get("earned", 0)) - actual_loss)
	d.report.earned = maxi(0, int(d.report.earned) - actual_loss)
	d.report.brawl_loss = int(d.report.get("brawl_loss", 0)) + actual_loss
	Game.s.rep = maxi(0, int(Game.s.rep) - 2)
	var stolen_item := ""
	var candidates: Array[String] = []
	for k in Game.s.stock:
		if k in PROTECTED_STOCK:
			continue
		if int(Game.s.stock[k]) > 0:
			candidates.append(str(k))
	if not candidates.is_empty() and rng.randf() < 0.22:
		stolen_item = candidates[rng.randi() % candidates.size()]
		Game.give(stolen_item, -1)
		if not d.report.has("stolen"):
			d.report.stolen = {}
		d.report.stolen[stolen_item] = int(d.report.stolen.get(stolen_item, 0)) + 1
	guest.state = "mad"
	guest.time = 0.0
	if not stolen_item.is_empty():
		cue.emit("angry", i, "闹事打翻柜台！损失 %d 星币，遗失%s×1！" % [actual_loss, Game.item_name(stolen_item)])
	elif guard_lv > 0:
		cue.emit("angry", i, "保安不敌闹事者！营业额损失 %d 星币！" % actual_loss)
	else:
		cue.emit("angry", i, "无人阻拦闹事！营业额损失 %d 星币！" % actual_loss)


func _lose_patience(i: int) -> void:
	var guest: Dictionary = d.slots[i]
	if d.ticket == i:
		d.ticket = -1
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Game.s.seed_id) * 6131 + int(Game.s.day) * 193 + int(Game.s.total_days) * 37 + i * 29 + int(d.report.get("lost", 0)) * 13 + int(d.report.get("riots", 0)) * 7
	var was_saved := bool(guest.get("saved", false))
	var is_impatient := bool(guest.get("impatient", false))
	var is_rowdy := bool(guest.get("rowdy", false))
	var triggers_riot := is_impatient or is_rowdy or (int(Game.s.day) >= 2 and rng.randf() < 0.35)
	var guard_lv := level("guard")
	var guard_lost := false
	if triggers_riot and not was_saved and guard_lv > 0:
		guest.saved = true
		var threat := clampi(int(guest.get("brawl_power", 1)), 1, 3)
		var guard_wins := true
		if is_rowdy or threat >= 2:
			if guard_lv >= 2:
				guard_wins = true if threat <= 2 else (rng.randf() < 0.82)
			else:
				guard_wins = true if threat <= 1 else (rng.randf() < (0.72 if threat == 2 else 0.35))
		if guard_wins:
			d.report.interventions = int(d.report.get("interventions", 0)) + 1
			Game.inc("interventions")
			Game.achieve("security")
			if is_rowdy:
				Shuttle.leave(d, guest)
				cue.emit("guard", i, "保安拦下并劝离闹事者！")
				Game.inc("lost_guests")
				d.report.lost += 1
			else:
				guest.wait = 5.0 * guard_lv
				cue.emit("guard", i, "保安安抚了食客，再等等。")
			return
		guard_lost = true
	if triggers_riot and (not was_saved or guard_lost):
		for j in range(d.slots.size()):
			if j == i:
				continue
			var other: Dictionary = d.slots[j]
			if other.get("state") == "wait" and absi(j - i) == 1:
				other.wait = maxf(0.0, float(other.wait) - 2.5)
		var rep_loss := 3 if (is_impatient or is_rowdy) else 2
		Game.s.rep = maxi(0, int(Game.s.rep) - rep_loss)
		var base_loss := maxi(6, roundi(maxi(24, int(d.report.earned)) * 0.14))
		var actual_loss := mini(mini(int(Game.s.credits), int(d.report.earned)), base_loss)
		if actual_loss > 0:
			Game.s.credits = maxi(0, int(Game.s.credits) - actual_loss)
			Game.s.stats["earned"] = maxi(0, int(Game.s.stats.get("earned", 0)) - actual_loss)
			d.report.earned = maxi(0, int(d.report.earned) - actual_loss)
			d.report.brawl_loss = int(d.report.get("brawl_loss", 0)) + actual_loss
		guest.state = "mad"
		guest.time = 0.0
		Game.inc("riots")
		d.report.riots = int(d.report.get("riots", 0)) + 1
		var complaint := "饼都凉了，闹事啦！" if wants_hot(guest) else "等太久闹事了！"
		if guard_lost:
			complaint = "保安不敌闹事者！" + complaint
		if actual_loss > 0:
			complaint += " -%d星币" % actual_loss
		cue.emit("angry", i, Letter.finish(Game.s, guest, false, complaint))
	else:
		Game.s.rep = maxi(0, int(Game.s.rep) - 1)
		Shuttle.leave(d, guest)
		cue.emit("late", i, Letter.finish(Game.s, guest, false, "先走了。"))
	Game.inc("lost_guests")
	d.report.lost += 1


func price(id: String, special: bool, rare := false) -> int:
	var posted := _list_price(id,special,rare)
	if rare or recipes[id].level == 0:return posted
	var cut := Research.discount(Game.s)
	if cut == 0:return posted
	# Only pressure the margin on commercial ingredients. A discounted
	# plate should never cost more, or fall below its wholesale bill.
	var supply:=0
	for item in recipes[id].cost:
		supply+=int(recipes[id].cost[item])*int(Game.Catalog.ITEMS[item][4])
	return clampi(roundi(posted*(100-cut)*.01),mini(supply,posted),posted)


func _list_price(id: String, special: bool, rare: bool) -> int:
	var base: float = float(recipes[id].price)
	if id != "bread":
		base *= Game.dish_mastery_mult(id)
	var total: int = roundi(base)
	if rare:total+=int(specialty(id).get("extra",0))
	if Game.s.get("hull", 0) == 1 and recipes[id].cost.has("eel"):
		total = roundi(total * 1.12)
	var night_event: String = str(d.get("special_night", special_night_type(Game.s))) if d is Dictionary and not d.is_empty() else special_night_type(Game.s)
	if night_event == "caravan_feast" and id != "bread":
		total = roundi(total * 1.30)
	return roundi(total * 1.25) if special and id != "bread" else total


func _deliver(i: int) -> void:
	var guest: Dictionary = d.slots[i]
	var report: Dictionary = d.report
	var alien := TRAVELLERS.has(guest.kind)
	var dish_lv: int = Game.dish_level(guest.dish)
	var base := price(guest.dish, d.special == guest.dish)
	if not guest.has("bento") and not guest.get("ingredient","").is_empty() and specialty(guest.dish).get("item","")==guest.ingredient:
		var upgraded := price(guest.dish, d.special == guest.dish, true)
		var regular := _list_price(guest.dish,d.special==guest.dish,false)
		report.rare_sales = int(report.get("rare_sales",0)) + upgraded - regular
		if not report.has("specialties"):
			report.specialties = {}
		report.specialties[guest.dish] = int(report.specialties.get(guest.dish,0))+1
		base = upgraded
	# Decide per plate. The last signature order may still be on its way
	# while a faster bread order is already reaching another seat.
	var keep: bool = (guest.dish=="bread" or (guest.has("bento") and d.special=="bread")) and keep_snacks_on_bread()
	var addon: Dictionary = {} if keep else Game.field_offer()
	var local:bool=guest.get("fresh",false)
	var fresh_snack:=not addon.is_empty() and Game.local_food_count(addon.id)>0
	var garnish:=""
	if not addon.is_empty() and Game.pay({addon.id:1}):
		_record_consumed({addon.id: 1})
		garnish=addon.id
		local=local or fresh_snack
		var extra:=int(addon.sell)
		if Game.s.get("hull",0)==1 and Game.Records.row("C"+str(addon.id).substr(1)).get("body","")=="水生":
			extra=roundi(extra*1.12)
		base+=extra
		report.bonus_dishes=int(report.get("bonus_dishes",0))+1
		report.bonus_sales=int(report.get("bonus_sales",0))+extra
		if not report.has("garnishes"):report.garnishes={}
		report.garnishes[addon.id]=int(report.garnishes.get(addon.id,0))+1
	base+=Chef.deliver(d,guest)
	var bonus := 0
	if guest.wait >= guest.limit * 0.5:
		bonus = maxi(1, roundi(base * (0.08 + 0.0015 * float(Game.s.rep))))
	if guest.dish != "bread" and dish_lv > 1:
		bonus += maxi(1, roundi(float(base) * float(Game.Catalog.DISH_MASTERY_TIP_STEP) * float(dish_lv - 1)))
	if alien:
		bonus += maxi(2, roundi(base * 0.3))
		if Game.s.get("hull", 0) == 4:
			bonus = roundi(bonus * 1.2)
		report.aliens += 1
		Game.inc("aliens")
		Game.achieve("alien")
	bonus=Market.settle(Game.s,d,guest,bonus,Research.discount(Game.s)>0)
	bonus += Weather.tip(Game.s,d,guest.dish)
	bonus += Style.signature_tip(d,guest,base,garnish)
	bonus += Research.gratuity(Game.s,report,guest)
	if Game.local_haul():
		bonus+=Forage.settle(Game.s.world.landing_catch,report,local)
	# Charge the single fixed course after computing tips. A pearl boat
	# cannot also earn a second pearl-rice surcharge.
	if guest.has("bento"):base+=Bento.deliver(d,guest)
	if guest.has("tasting"):base+=Tasting.deliver(d,guest)
	bonus+=Tasting.tip(d,guest)
	var night_event := str(d.get("special_night", ""))
	var extra_rep := 0
	if night_event == "critic_raid" and guest.dish == d.special and guest.dish != "bread":
		bonus += maxi(2, roundi(float(bonus) * 0.55)) if bonus > 0 else maxi(2, roundi(float(base) * 0.14))
		extra_rep = 1
	elif night_event == "farewell_banquet":
		bonus += maxi(3, roundi(float(bonus) * 0.50)) if bonus > 0 else maxi(3, roundi(float(base) * 0.15))
	guest.paid = base + bonus
	Style.receipt(report,guest)
	guest.bonus = bonus
	guest.time = 0.0
	guest.state = "eat"
	Game.s.credits += guest.paid
	Game.s.rep = mini(100, int(Game.s.rep) + 1 + extra_rep)
	Game.inc("served")
	Game.inc("earned", int(guest.paid))
	Game.achieve("first_meal")
	report.served += 1
	report.earned += guest.paid
	report.base += base
	report.tips += bonus
	report.dishes[guest.dish] = int(report.dishes.get(guest.dish, 0)) + 1
	Game.record_dish_cooked(guest.dish)
	if report.served == 1 and Game.s.quest.is_empty():
		report.quest = Game.offer_quest()
	# Settle after delivery, never at reservation. A local course and a
	# local garnish on one plate still serve just one guest.
	if local:
		report.local_meals=int(report.get("local_meals",0))+1
		if not report.has("local_dishes"):report.local_dishes={}
		report.local_dishes[guest.dish]=int(report.local_dishes.get(guest.dish,0))+1
	if guest.get("deep",false):report.deep_brew=1
	if guest.kind=="merchant" and Game.local_haul():
		report.market=true
		Game.s.market=true
	var entitlement:=int(report.served)/3
	if Game.s.world.has("continent"):
		entitlement=mini(entitlement,int(report.get("local_meals",0)))+int(report.get("deep_brew",0))
	var brew:=maxi(0,entitlement-int(report.yeast))
	if brew>0:
		report.yeast+=brew
		Game.give("yeast",brew)
	served.emit(guest,local,garnish)
	var variation := posmod(int(Game.s.day) + int(report.served) + i, 2)
	var reply: String = GUESTS[guest.kind][3 + variation]
	if guest.kind=="merchant" and not report.market:
		reply="这顿吃得好。"
	if brew>0:
		reply = "送你一份星酵！" if brew==1 else "送你两份星酵！"
	var thanks:=Regulars.paid(d,guest)
	if guest.get("chef_prepared",false):thanks=Chef.ANSWERS[Chef.IDS.find(guest.chef_order.id)]
	cue.emit("cash", i, Letter.finish(Game.s,guest,true,thanks if not thanks.is_empty() else reply))
	# Last clue comes from a visitor. They may already have eaten and left.
	if alien and report.clue == 0:
		d.informant = guest.kind
	if report.served >= 3 and report.clue == 0 and Game.s.clues < 3 and (Game.s.clues < 2 or report.aliens > 0):
		if Game.add_clue():
			report.clue = int(Game.s.clues)
			if report.clue != 3:
				d.informant = guest.kind
			var rumor := "听过古门吗？" if report.clue == 1 else "我见过守卫。"
			if report.clue == 3:
				rumor = "星钥交给你。" if alien else "有人给你留了信。"
			cue.emit("clue", i, rumor)


func _tick(i: int, dt: float) -> void:
	var guest: Dictionary = d.slots[i]
	if guest.is_empty():
		return
	guest.time += dt
	match guest.state:
		"arrive":
			if guest.time >= guest.duration:
				guest.time = 0.0
				if guest.get("rowdy", false) and not guest.get("courier", false):
					guest.state = "brawl"
					cue.emit("angry", i, "喝高了！把好货都交出来！")
					return
				guest.state = "wait"
				var greeting: String = GUESTS[guest.kind][2]
				if guest.kind=="merchant" and Game.s.world.has("continent"):
					greeting="今天有带货啊！" if Game.local_haul() else "今天就来吃饭。"
				if guest.impatient:
					greeting = "要热饼！" if wants_hot(guest) else "今天赶路！"
				if guest.has("chef_order"):greeting=Chef.REQUESTS[Chef.IDS.find(guest.chef_order.id)]
				else:greeting=Regulars.greeting(guest.kind,greeting)
				if guest.get("courier",false) and not Letter.today(Game.s).is_empty():
					greeting=Letter.greeting(Letter.today(Game.s))
				cue.emit("sit", i, greeting)
		"brawl":
			if guest.time >= BRAWL_TIME:
				_resolve_brawl(i)
		"wait":
			guest.wait -= dt
			if time_left(guest) <= 0:
				_lose_patience(i)
		"cook":
			if guest.time >= guest.duration:
				guest.state = "fly"
				guest.time = 0.0
				cue.emit("serve", i, "")
		"fly":
			if guest.time >= FLIGHT:
				_deliver(i)
		"eat":
			if guest.time >= EATING:
				Shuttle.leave(d, guest)
		"mad":
			if guest.time >= 1.8:
				Shuttle.leave(d, guest)
		"leave":
			if guest.time >= LEAVING:
				if guest.kind in TRAVELLERS:
					Shuttle.enter_pier(d.shuttle, guest.kind)
				else:
					departing.emit(guest.kind)
				d.slots[i] = {}


func advance(seconds: float, before_step := Callable()) -> void:
	# Small steps keep a speed change or a slow frame from skipping a transition.
	while seconds > 0.000001 and d.stage == "service":
		if before_step.is_valid():before_step.call(d)
		var dt := minf(seconds, 0.05)
		seconds -= dt
		d.clock += dt
		var sound := Shuttle.advance(d.shuttle, dt)
		if not sound.is_empty():
			cue.emit(sound, -1, "")
		d.next -= dt
		d.tea_time = maxf(0.0, d.tea_time - dt)
		var cook_lv := level("cook")
		if cook_lv > 0:
			var max_gap := 0.65 if cook_lv == 1 else 0.25
			if float(d.assistant) > max_gap:
				d.assistant = max_gap
			if active("cook") == -1:
				d.assistant = maxf(0.0, float(d.assistant) - dt)
		_arrival()
		for i in range(d.slots.size()):
			_tick(i, dt)
		# Chef only cooks when the player explicitly accepts/queues a waiting order.
		if d.ticket >= 0 and (d.ticket >= d.slots.size() or d.slots[int(d.ticket)].get("state") != "wait"):
			d.ticket = -1
		if active("chef") == -1 and d.ticket >= 0:
			_cook(int(d.ticket), "chef")
		# Hired Sous-Chef automatically accepts and cooks waiting orders with a brief natural breath delay.
		if cook_lv > 0 and float(d.assistant) <= 0.0 and active("cook") == -1:
			var index := urgent(true)
			if index == -1 and active("chef") != -1:
				index = urgent(false)
			if index != -1:
				_cook(index, "cook")
				d.assistant = 0.65 if cook_lv == 1 else 0.25
		if d.shuttle.phase == "away" and all_seats_clear():
			d.stage = "report"
			d.report.rep_delta = int(Game.s.rep) - int(d.rep_start)
			if d.report.served == d.report.total and int(d.report.get("riots", 0)) == 0:
				Game.achieve("perfect")
			if str(d.get("special_night", "")) == "farewell_banquet":
				Game.s["farewell_banquet_done"] = true
				d.report["farewell_banquet_done"] = true
				if str(Game.s.get("mode", "")) == "story":
					if not Game.story_quest_done("story_s5_banquet"):
						Game.complete_story_quest("story_s5_banquet")
					if "ch6_farewell_banquet" not in Game.s.get("comics_seen", []):
						Game.s["pending_comic"] = "ch6_farewell_banquet"
			cue.emit("close", -1, "")


func fast_finish() -> void:
	if d.stage == "prep":
		begin(0.0)
	var guard_steps := 0
	while d.stage == "service" and guard_steps < 12000:
		if active("chef") == -1 and urgent() != -1:
			choose(urgent())
		advance(0.15)
		guard_steps += 1


func all_seats_clear() -> bool:
	return d.index == d.queue.size() and d.slots.count({}) == d.slots.size()
