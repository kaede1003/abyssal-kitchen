extends RefCounted
## The survey rig belongs to the crew. Expedition-local warning timers belong
## to the dive, and equipment purchases never alter ship or combat gear.
const Habitats = preload("res://game/world/habitats.gd")
const Catalog = preload("res://game/core/catalog.gd")
const Strata = preload("res://game/core/strata.gd")
const Demo = preload("res://game/core/demo.gd")
const IDS := ["bit","mask","rod","lamp","shell","jet"]
const LABEL := {"bit":"深层抗压罩","mask":"防毒面具","rod":"避雷针","lamp":"随行探灯","shell":"隔热甲","jet":"喷气背包"}
const LIMIT := [48,84,124,168,220,276,336,404,460]
const FIELD_ONLY := ["carapace","antitoxin"]
const SOURCES := {
	2:["西 36 · 320 m","镜钳岩蟹"],
	4:["东 52 · 760 m","逐金鼹王"],
	5:["东 96 · 940 m","毒沼琥珀"],
	6:["西 72 · 1240 m","焚脉傀儡"]
}
const JET:=[.64,.88,1.16,1.50]
const CHARGE:=[.36,.46,.59,.76]
const SETTLE:=[.38,.30,.23,.15]
const POISON:=[9,5,2,0]
const FUME:=[9,4,0,0]
const FILTER := [.90,.54,.23,0.0]
const SHOCK := [14,9,4,0]
const HEAT := [8,5,2,0]
const PERIOD := 8.0
const WARNING := 1.6
const STRIKE_RADIUS := 23.0
const LAMP_RADIUS := [62.0, 122.0, 168.0, 224.0]
const LAMP_STRENGTH := [0.78, 1.00, 1.08, 1.16]
const LAMP_BEAM := [0.0, 135.0, 190.0, 250.0]
const LAMP_CONE := [0.34, 0.44, 0.48, 0.52]
const LAMP_TINT := [
	Vector3(0.84, 0.96, 1.04),
	Vector3(1.04, 0.95, 0.82),
	Vector3(1.06, 0.96, 0.84),
	Vector3(1.08, 0.99, 0.88),
]
const PRICES := {
	"bit":[
		{"credits":45,"stone":1,"ore":1},
		{"credits":95,"ore":2,"crystal":1,"carapace":1},
		{"credits":165,"ore":3,"crystal":2},
		{"credits":255,"ore":3,"crystal":3,"carapace":1},
		{"credits":350,"crystal":3,"chip":1,"antitoxin":1},
		{"credits":460,"ore":4,"chip":2,"carapace":1},
		{"credits":590,"ore":5,"crystal":4,"chip":2},
		{"credits":735,"ore":6,"crystal":5,"chip":3}],
	"mask":[
		{"credits":75,"stone":1,"ore":2},
		{"credits":120,"ore":1,"crystal":2},
		{"credits":195,"crystal":2,"chip":1}],
	"jet":[
		{"credits":60,"ore":2},
		{"credits":135,"chip":1,"crystal":2},
		{"credits":235,"relic":1,"chip":2}],
	"rod":[
		{"credits":55,"ore":2},
		{"credits":115,"ore":2,"crystal":2},
		{"credits":185,"ore":3,"chip":1}],
	"lamp":[
		{"credits":30,"stone":1},
		{"credits":75,"ore":1,"crystal":1},
		{"credits":135,"crystal":2,"chip":1}],
	"shell":[
		{"credits":65,"stone":2,"ore":1},
		{"credits":115,"stone":2,"crystal":2},
		{"credits":195,"ore":2,"crystal":1,"chip":1}]
}
var cap: int
var lamp: int
var exposure := ""
var intensity := 0.0
var elapsed := 0.0
var target := Vector2.ZERO
var flash := 0.0
var _warn_at := 0.0


static func enabled(state: Dictionary) -> bool:
	return state.get("world",{}).has("continent")


static func level(state: Dictionary, id: String) -> int:
	if not PRICES.has(id):
		return 0
	var gear: Dictionary = state.get("protection",{})
	return clampi(int(gear.get(id,0)),0,PRICES[id].size())


static func depth_limit(state: Dictionary) -> int:
	var raw: int = LIMIT[level(state,"bit")] if enabled(state) else 80
	if Demo.is_demo() and enabled(state):
		return mini(raw, Demo.demo_cap_tiles())
	return raw


static func cost(state: Dictionary, id: String, core:=false) -> Dictionary:
	if not enabled(state) or not PRICES.has(id):
		return {}
	var lv := level(state,id)
	if id == "bit" and Demo.is_bit_capped(lv):
		return {}
	if lv>=PRICES[id].size():return {}
	var bill:Dictionary=PRICES[id][lv].duplicate()
	if id=="bit" and not core and preload("res://game/core/journey.gd").blueprint(state,lv+1):
		bill.erase("carapace")
		bill.chip=int(bill.get("chip",0))+1
	return bill


# Blueprints come from field evidence. No second core, repeated gathering,
# or unspent quest item is required. Older small caves lack these encounters.
static func requirement(state:Dictionary,id:String)->String:
	if id=="bit":
		var rank:=level(state,id)
		if Demo.is_bit_capped(rank):
			return "试玩版探索上限（正式版开放 2000m 深渊）"
		if str(state.get("mode",""))=="story" and state.get("world",{}).has("continent"):
			var done:Dictionary=state.get("story_quests",{})
			if rank==0 and not done.has("story_s1_survey"):
				return "需完成主线「表层勘探图谱」"
			if rank==2 and not done.has("story_s2_caverns"):
				return "需完成主线「暗河遗迹测绘」"
			if rank==4 and not done.has("story_rope_lv4"):
				return "需完成主线「深渊核心信标」"
			if rank==6 and not done.has("story_s4_sanctum"):
				return "需完成主线「古械圣殿密匙」"
		var core:=preload("res://game/core/crosscut.gd").hint(state,rank+1)
		if not core.is_empty():return core
		return preload("res://game/core/inlays.gd").bit_hint(state,rank+1)
	if id not in ["mask","jet"] or not state.world.get("journey",false):return ""
	var facts:Dictionary=state.get("discoveries",{})
	var native:Dictionary=state.world.atlas.get("wilds",{})
	var rank:=level(state,id)
	if rank>=3:return ""
	if rank==1:
		if facts.has("harvest/pearls") or native.has("1"):return ""
		return "%d 米护送飞鳍或 %d 米采月白蚌" % [Game.depth_meters(38), Game.depth_meters(48)]
	if id=="jet":
		if rank==0:
			if facts.has("event/rescue") or facts.has("event/tune") or native.has("0"):return ""
			return "%d 米救灯雀或 %d 米培育菇伞" % [Game.depth_meters(12), Game.depth_meters(16)]
		if facts.has("elite/92") or facts.has("hunt/moth") or native.has("3"):return ""
		return "%d 米击败傀儡或 %d 米猎刃枭" % [Game.depth_meters(92), Game.depth_meters(104)]
	if rank==0:
		if facts.has("elite/26") or facts.has("hunt/ram") or state.world.get("elites",{}).has("26"):return ""
		return "%d 米击败岩蟹或 %d 米猎牦王" % [Game.depth_meters(26), Game.depth_meters(36)]
	return "" if facts.has("harvest/antitoxin") else ("%d 米采回毒沼琥珀" % Game.depth_meters(72))


static func purchase(id: String,core:=false) -> bool:
	var state := Game.s
	var bill := cost(state,id,core)
	if state.phase != "base" or bill.is_empty() or not requirement(state,id).is_empty() or not Game.pay(bill):
		return false
	if not state.has("protection"):
		state.protection = {}
	var rank := level(state,id)+1
	state.protection[id] = rank
	Game.inc("upgrades")
	Game.log_line("井下防护 · %s %d 级" % [LABEL[id],rank])
	return Game._done("%s  ·  %d 级" % [LABEL[id],rank],"upgrade")


static func shortage(id: String, part: String,core:=false) -> int:
	return maxi(0,int(cost(Game.s,id,core).get(part,0))-Game.count(part))


static func restock(id: String, part: String,core:=false) -> bool:
	if not Catalog.can_buy(part):
		return false
	var n := shortage(id,part,core)
	return Game.s.phase=="base" and n>0 and Game.trade(part,true,n)


static func danger(zone: int, depth: int) -> String:
	if depth >= 20 and zone in [7,11,12]:
		return "mask"
	if depth >= 40 and zone in [10,13,14]:
		return "rod"
	if depth >= 60 and zone in [15,16]:
		return "shell"
	return ""


static func exposure_value(state: Dictionary, hazard: String) -> float:
	var rank := level(state,hazard)
	match hazard:
		"mask": return FILTER[rank]
		"rod": return SHOCK[rank]
		"shell": return HEAT[rank]
	return 0.0


func _init(state: Dictionary, saved: Dictionary = {}) -> void:
	cap = depth_limit(state)
	lamp = level(state,"lamp")
	exposure = str(saved.get("exposure",""))
	elapsed = clampf(float(saved.get("elapsed",0.0)),0.0,PERIOD)
	target = Vector2(float(saved.get("x",0.0)),float(saved.get("y",0.0)))
	intensity = exposure_value(state,exposure)


func packed() -> Dictionary:
	return {"exposure":exposure,"elapsed":elapsed,"x":target.x,"y":target.y}


static func depth_darkness(world_y: float, continental: bool = true, max_depth_tiles: int = 400) -> float:
	if world_y <= 0.0:
		return 0.0
	var meters: float
	if continental:
		meters = world_y * 0.25
	else:
		var total_px := maxf(20.0, float(max_depth_tiles) * 20.0)
		meters = (world_y / total_px) * 1600.0
	if meters <= 300.0:
		return lerpf(0.25, 0.68, pow(clampf(meters / 300.0, 0.0, 1.0), 0.85))
	elif meters <= 700.0:
		return lerpf(0.68, 0.88, clampf((meters - 300.0) / 400.0, 0.0, 1.0))
	return lerpf(0.88, 0.965, pow(clampf((meters - 700.0) / 1300.0, 0.0, 1.0), 0.82))


static func subtitle(state: Dictionary, id: String) -> String:
	if id == "bit":
		var lv := level(state, "bit")
		if Demo.is_bit_capped(lv):
			return "试玩版抗压罩已达上限（%dm），正式版解锁更深地层" % Game.depth_meters(Demo.demo_cap_tiles())
		if lv >= PRICES.bit.size():
			return "抵御深层地压，已达 %dm 极限下潜权限" % Game.depth_meters(LIMIT[lv])
		var next_tiles: int = mini(LIMIT[lv + 1], Demo.demo_cap_tiles()) if Demo.is_demo() else LIMIT[lv + 1]
		return "抵御深层地压，解锁 %dm 岩层下潜权限" % Game.depth_meters(next_tiles)
	match id:
		"mask": return "隔绝深层毒雾与毒液侵蚀，降低额外耗氧"
		"rod": return "吸收深层强电场落雷，减免电弧伤害"
		"lamp":
			var lv := level(state, "lamp")
			if lv <= 0:
				return "激活随行探灯与定向光束，照破深层黑暗"
			return "增强深层照明与定向探照光束（当前 %d 级）" % lv
		"shell": return "隔绝高温岩层辐射热，减免周期灼伤"
		"jet": return "提供垂直喷气机动，着地后自动回充"
	return ""


func _blocked(dive) -> void:
	if float(dive.elapsed) < _warn_at:
		return
	_warn_at = float(dive.elapsed)+2.5
	if Demo.is_demo() and cap >= Demo.demo_cap_tiles():
		dive.hint("已抵达试玩版 %d 米深渊封印  ·  S3–S5 更深地层将于正式版开放" % Game.depth_meters(Demo.demo_cap_tiles()), 3.0)
		Sound.fx("deny")
		if Demo.can_trigger_finale(Game.s):
			Game.menu_requested.emit("demo_finale")
		return
	var req := requirement(Game.s,"bit")
	var target_lv := maxi(1,LIMIT.find(cap)+1)
	if not req.is_empty():
		if str(Game.s.get("mode",""))=="story" and Game.s.get("world",{}).has("continent"):
			var gate_map := {
				0:[1,35,"story_s1_survey"],
				2:[2,40,"story_s2_caverns"],
				4:[3,46,"story_rope_lv4"],
				6:[4,46,"story_s4_sanctum"],
			}
			var rank := level(Game.s,"bit")
			var done:Dictionary = Game.s.get("story_quests",{})
			if gate_map.has(rank) and not done.has(str(gate_map[rank][2])):
				var gate_sid := int(gate_map[rank][0])
				var need_pct := int(gate_map[rank][1])
				var cur_pct := Strata.stratum_pct(Game.s,gate_sid)
				if cur_pct >= need_pct:
					dive.hint("%d 米深层地压阻隔  ·  S%d 探索已达标，回营地交付委托解锁 %d 级抗压罩" % [Game.depth_meters(cap+1),gate_sid,target_lv],2.4)
				else:
					dive.hint("%d 米深层地压阻隔  ·  请东西横探 S%d 至 %d%%（当前 %d%%）解锁 %d 级抗压罩" % [Game.depth_meters(cap+1),gate_sid,need_pct,cur_pct,target_lv],2.4)
				Sound.fx("deny")
				return
		dive.hint("%d 米深层地压阻隔  ·  %s" % [Game.depth_meters(cap+1),req],2.4)
	else:
		dive.hint("%d 米深层地压  ·  请回地表装配 %d 级深层抗压罩" % [Game.depth_meters(cap+1),target_lv],2.4)
	Sound.fx("deny")


func allows(dive, cell: Vector2i, silent := false) -> bool:
	if cap >= dive.cave.depth or cell.y < cap or not dive.combat_tuning.is_empty():
		return true
	if not silent:
		_blocked(dive)
	return false


func descent(dive, step: float) -> float:
	# The limit is a depth plane under the diver's boots. Restrict positive
	# travel before the tether updates its bend list, even in open shafts.
	# A loaded position below the limit can still return by the same cable.
	if step<=0.0 or cap>=dive.cave.depth or not dive.combat_tuning.is_empty():
		return step
	var remaining := maxf(0.0,cap*dive.TILE-dive.actor.y-dive.FOOT.y)
	if step>remaining and (remaining>.01 or _warn_at==0.0):
		_blocked(dive)
	return minf(step,remaining)


func charging() -> bool:
	return intensity>0.0 and exposure in ["rod","shell"] and elapsed>=PERIOD-WARNING


func tick(dive, dt: float) -> void:
	flash = maxf(0.0,flash-dt)
	if not dive.combat_tuning.is_empty() or dive.recovering or dive.climbing or dive.hp<=0:
		return
	var p: Vector2i = dive.tile_at(dive.actor)
	var zone := Habitats.zone_at(p.x,p.y,Game.cave_seed(),Game.s.climate)
	var hazard := "" if dive.fauna.boss_active else danger(zone,dive.depth)
	if hazard != exposure:
		exposure = hazard
		elapsed = 0.0
		flash = 0.0
		intensity = exposure_value(Game.s,exposure)
		if exposure=="mask" and preload("res://game/core/inlays.gd").has(Game.s,11):intensity*=.50 if preload("res://game/core/inlays.gd").tuned(Game.s,11) else .75
		if exposure=="rod" and preload("res://game/core/inlays.gd").has(Game.s,13):intensity*=.45 if preload("res://game/core/inlays.gd").tuned(Game.s,13) else .70
		if intensity > 0 and dive.hint_time <= 0.0:
			match exposure:
				"mask": dive.hint("毒雾  ·  每秒额外耗氧 %.2f" % intensity)
				"rod": dive.hint("强电场  ·  落雷伤害 %d" % int(intensity))
				"shell": dive.hint("热辐射  ·  每 8 秒伤害 %d" % int(intensity))
	if intensity <= 0:
		return
	if exposure == "mask":
		# The submerged filter already pays this load at the intake.
		if dive.intake=="swamp":return
		dive.oxygen = maxf(0.0, float(dive.oxygen)-intensity*dt)
		return
	var was_charging := charging()
	elapsed += dt
	if not was_charging and charging():
		target = dive.actor
		Sound.fx("charge" if exposure=="rod" else "hiss")
	if elapsed < PERIOD:
		return
	elapsed = fmod(elapsed,PERIOD)
	flash = .21
	if exposure=="rod":
		if target.distance_squared_to(dive.actor) <= STRIKE_RADIUS * STRIKE_RADIUS:
			dive.hurt(intensity,dive.actor,"电弧灼伤")
	else:
		dive.hurt(intensity,dive.actor,"热辐射")
