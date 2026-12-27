extends RefCounted
## The first verified discovery of a type earns one choice per campaign.
## Tradable supplies cost more than cash and resell for less. Crash debris
## replaces the trade bundle only for missing story parts. It cannot be sold.
const Book=preload("res://game/core/journey.gd")
const Catalog=preload("res://game/core/catalog.gd")
const Strata=preload("res://game/core/strata.gd")
const Outfit=preload("res://game/core/outfit.gd")
const Demo=preload("res://game/core/demo.gd")
const SALVAGE:=["servo","gyro","igniter"]
# Old campaigns keep the original manifests below. New ones receive
# samples, keeping the rest of each upgrade tied to the field. A dish made
# from a discovery should not grant a second copy of its mining reward.
const SAMPLE_LIMITS:={"crystal":2,"chip":1,"relic":1}
const TASTING_SUPPLIES:={
	"dish/shell":{"crystal":1,"cap":4,"eel":2},
	"dish/smoke":{"chip":1,"ore":4,"meat":3},
	"dish/prism":{"crystal":1,"ore":6,"spice":3},
	"dish/ember":{"chip":1,"ore":7,"eel":3},
	"dish/star":{"crystal":1,"chip":1,"spice":4}}
# Eight field supply drops for distinct guardians per planet. These are
# pack items, not a replacement for the gatekeeper's key or a ship part.
const FIELD_DROPS:={
	1:{"crystal":1},3:{"spice":2},5:{"chip":1},7:{"eel":1},
	9:{"crystal":1},11:{"meat":2},13:{"chip":1},15:{"crystal":1}}
const REPORTS:=[
	["event/rescue","引路的灯雀","救护站","灯雀不肯松开你的帽檐。下次别忘了给它留盏小灯。",115,{"ore":3,"stone":4,"crystal":1}],
	["event/tune","听潮古钟","测潮人","钟声对应着涨潮。今晚渡口可以多开一班船了。",145,{"stone":4,"ore":4,"crystal":1}],
	["event/fossil","琥珀鱼龙","博物馆","这三处骨纹，刚好补全了鱼龙的左鳍。",260,{"crystal":3,"ore":4,"stone":3}],
	["event/pollinate","月翼传粉","温室长","花粉已经结籽。植物舱的孩子都想替新树取名。",325,{"crystal":3,"ore":4,"spice":3}],
	["event/forge","熔心铸印","造船坞","这道熔印能让深井钻头少一道淬火工序。",450,{"chip":3,"crystal":4,"ore":4}],
	["event/jet","浮空籽","气象台","浮空籽飘到了破船上方。风口就在那里。",530,{"chip":4,"crystal":5,"ore":3}],
	["event/cargo","冰卵护送","孵化所","壳里传回三下敲击声。小家伙平安。",645,{"ore":7,"crystal":6,"chip":4}],
	["event/lens","星镜残片","夜航员","第一道光从镜中出来，照在老港口的屋顶上。",710,{"ore":8,"crystal":7,"chip":4}],
	["elite/26","镜钳岩蟹","绞盘班","把卸下的钳尖装在绞盘上，终于拉动了那块岩石。",180,{"ore":4,"stone":4,"crystal":2}],
	["elite/58","逐金鼹王","矿务局","巢里那堆闪亮的东西，有一半是失踪的餐叉。",380,{"ore":4,"chip":2,"crystal":4}],
	["elite/92","焚脉傀儡","锻造师","傀儡停机后，地炉第一次没有烧穿铁锅。",580,{"chip":4,"crystal":5,"ore":5}],
	["midboss/tortoise","岩壳巨龟","地勘队","这片厚甲岩纹证明表层水脉曾在百年前干涸过。",160,{"stone":4,"ore":3,"cap":3}],
	["midboss/jelly","深渊水母母体","潮汐站","荧光伞膜记录下了暗河每一次涨落的节律。",280,{"ore":4,"crystal":3,"eel":2}],
	["midboss/chronomoth","时序巨蛾","声波所","鳞粉里的共振晶屑让我们的测距仪精准了一倍。",420,{"crystal":4,"chip":2,"spice":3}],
	["midboss/arachnid","雷霆机械蛛","古械院","它腹腔里的磁轨校准环竟还能通电运转。",580,{"chip":3,"relic":1,"crystal":4}],
	["harvest/pearls","月白蚌","养殖户","见过月白蚌的人都说，壳里藏着两颗月亮。",260,{"ore":4,"crystal":5}],
	["harvest/antitoxin","毒沼琥珀","药剂师","滤罐里也能长出会发亮的花。",435,{"chip":3,"crystal":5}],
	["harvest/cinder","焰心果","深岩果园","果肉做成了酱，余温还能烘干一板种子。",680,{"chip":4,"crystal":6,"ore":6}],
	["hunt/ram","裂角牦王","观兽员","新凿出的角痕，比前一代又高了两指。",335,{"ore":5,"crystal":3,"meat":3}],
	["hunt/bell","月潮伞母","海底电站","沿着潮环铺线，海底电站又亮了。",505,{"relic":2,"chip":2,"crystal":3}],
	["hunt/moth","双秒蝶后","钟表匠","两片翼晶总是差半拍。原来这是它们传信的方式。",770,{"relic":3,"chip":3,"crystal":5}],
	["dish/dawn","浅层试菜","早班厨师","第一锅留给刚下夜班的人。",140,{"ore":2,"crystal":2,"stone":3}],
	["dish/shell","月白蚌试菜","潮港食堂","船还没靠岸，就能闻到开锅的香气。",285,{"crystal":3,"ore":4,"eel":2}],
	["dish/smoke","琥珀试菜","熏炉坊","换了新炉材，隔壁学校都闻到了。",405,{"ore":4,"crystal":4,"chip":2}],
	["dish/prism","矿脊试菜","野炊队","巡山的时候，大家争着背下一餐的食盒。",515,{"ore":6,"crystal":5,"chip":2}],
	["dish/ember","焰心试菜","深井厨房","连看守古门的石像，似乎也悄悄咽了口水。",655,{"chip":4,"crystal":5,"ore":7}],
	["dish/star","星核试菜","星港船队","这是我们吃过离星空最远的晚饭。谢谢主厨。",795,{"chip":5,"relic":2,"crystal":4}]]


static func wreck_part(s:Dictionary,id:String)->String:
	if s.mode!="story" or s.get("commissions",{}).has("hunt/"+id):return ""
	var stage:=Book.HUNTS.find(id)
	if stage<0 or stage<s.repaired or s.stock.get(SALVAGE[stage],0)>0:return ""
	return SALVAGE[stage]


static func field_drop(s:Dictionary,guardian:String)->Dictionary:
	var atlas:Dictionary=s.get("world",{}).get("atlas",{})
	if not atlas.get("crosscut",false):return {"chip":1,"crystal":2}
	if not Book.known_key("guardian/"+guardian):return {}
	var seen:Dictionary=atlas.get_or_add("field_guardians",{})
	if seen.has(guardian):return {}
	seen[guardian]=true
	return FIELD_DROPS.get(seen.size(),{}).duplicate()


static func offers(s:Dictionary)->Array:
	if not s.get("world",{}).get("journey",false):return []
	var paid:Dictionary=s.get("commissions",{})
	var facts:Dictionary=s.get("discoveries",{})
	var prospecting:bool=s.world.get("atlas",{}).get("crosscut",false)
	var entries:=[]
	for row in REPORTS:
		var id:String=row[0]
		var price:int=row[4]
		var items:Dictionary=row[5]
		if prospecting:
			items=TASTING_SUPPLIES.get(id,items).duplicate()
			# Cash is worth at most 80% of the reduced bundle's appraisal,
			# rounded down to five. Selling the bundle pays less than cash.
			var value:=0
			for item in items:
				if SAMPLE_LIMITS.has(item):items[item]=mini(items[item],SAMPLE_LIMITS[item])
				value+=Catalog.ITEMS[item][4]*items[item]
			price=mini(price,5*floori(value*.8/5.))
		else:items=items.duplicate()
		if id.begins_with("hunt/"):
			var species:=id.trim_prefix("hunt/")
			var part:=wreck_part(s,species)
			if part!="" and s.world.atlas.get("wreckage",{}).has(species):
				items={part:1}
				# The deepest den already awards a core with the trophy.
				if part!=SALVAGE[2]:items.carapace=1
		entries.append({"key":id,"title":row[1],"from":row[2],"note":row[3],"price":price,
			"items":items,"ready":facts.has(id) and not paid.has(id),"claimed":paid.has(id)})
	return entries


static func pending(s:Dictionary)->bool:
	for row in REPORTS:
		if s.get("discoveries",{}).has(row[0]) and not s.get("commissions",{}).has(row[0]):return true
	return false


static func take(game,id:String,cash:bool)->bool:
	var s:Dictionary=game.s
	if s.phase!="base":return false
	for order in offers(s):
		if order.key!=id or not order.ready:continue
		var goods:Dictionary={"credits":order.price} if cash else order.items
		s.get_or_add("commissions",{})[id]="cash" if cash else "gear"
		for item in goods:game.give(item,goods[item])
		var detail:String=order["from"]+" · "+game.cost_text(goods)
		game.log_line(detail)
		return game._done(detail)
	return false


static func _valid_drops(world:Dictionary)->bool:
	var atlas:Variant=world.get("atlas",{})
	if not atlas is Dictionary:return false
	var seen:Variant=atlas.get("field_guardians",{})
	if not seen is Dictionary or seen.size()>16:return false
	for guardian in seen:
		if not is_same(atlas.get("crosscut",false),true) or not guardian is String:return false
		if not Book.known_key("guardian/"+guardian) or not is_same(seen[guardian],true):return false
	return true


static func valid(s:Dictionary)->bool:
	if not _valid_drops(s.get("world",{})):return false
	var archive:Variant=s.get("solar",{}).get("archive",{})
	if not archive is Dictionary:return false
	for entry in archive.values():
		if not entry is Dictionary or not entry.get("world",{}) is Dictionary:return false
		if not _valid_drops(entry.get("world",{})):return false
	var paid:Variant=s.get("commissions",{})
	if not paid is Dictionary:return false
	for id in paid:
		if not s.get("discoveries",{}).has(id) or paid[id] not in ["cash","gear"]:return false
		if not REPORTS.any(func(r):return r[0]==id):return false
	return true


const STORY_ORDER := [
	"story_s1_lightroot",
	"story_s1_survey",
	"story_rope_lv2",
	"story_s2_sluice",
	"story_s2_caverns",
	"story_rope_lv3",
	"story_s3_prism",
	"story_s3_moth",
	"story_rope_lv4",
	"story_s4_magrail",
	"story_s4_arachnid",
	"story_s4_sanctum",
	"story_s5_altars",
	"story_s5_guardian",
	"story_s5_banquet",
]


static func story_offers(s: Dictionary) -> Array:
	if str(s.get("mode", "")) != "story" or not s.get("world", {}).has("continent"):
		return []
	var done: Dictionary = s.get("story_quests", {})
	var deepest_tiles: int = int(s.get("stats", {}).get("deepest", 0))
	var deepest_m: int = deepest_tiles * 5
	var cur_rope: int = int(s.get("gear", {}).get("rope", 1))
	var cur_bit: int = Outfit.level(s, "bit")
	var boss_dead: bool = bool(s.get("boss_dead", false))
	var repaired: int = int(s.get("repaired", 0))
	var out: Array = []
	var prev_claimed := true
	for i in STORY_ORDER.size():
		var qid: String = STORY_ORDER[i]
		if Demo.is_quest_locked(qid):
			continue
		var spec: Dictionary = Catalog.STORY_QUESTS[qid]
		var stratum_id: int = int(spec.get("stratum", 1))
		var layer: Dictionary = Strata.layer_info(stratum_id)
		var explore_pct: int = Strata.stratum_pct(s, stratum_id)
		var min_explore_pct: int = int(spec.get("min_explore_pct", 0))
		var explore_ok: bool = explore_pct >= min_explore_pct
		var gear_id: String = str(spec.get("gear", ""))
		var target_lv: int = int(spec.get("target_level", 0))
		var claimed: bool = done.has(qid) or (target_lv > 0 and gear_id == "rope" and cur_rope >= target_lv) or (target_lv > 0 and gear_id == "bit" and cur_bit >= target_lv)
		var prev_ok: bool = (i == 0) or prev_claimed
		var depth_ok: bool = deepest_m >= int(spec.get("min_depth_m", 0))
		var req_disc: String = str(spec.get("requires_discovery", ""))
		var disc_ok: bool = true
		var disc_hint := ""
		if not req_disc.is_empty():
			disc_ok = boss_dead if req_disc == "boss" else s.get("discoveries", {}).has(req_disc)
			if not disc_ok:
				if req_disc == "harvest/antitoxin":
					disc_hint = "需先采集毒沼琥珀"
				elif req_disc == "boss":
					disc_hint = "需先击败古门守卫"
				else:
					disc_hint = "需先完成探索：" + req_disc
		var req_repaired: int = int(spec.get("requires_repaired", 0))
		var repaired_ok: bool = (req_repaired <= 0) or repaired >= req_repaired or boss_dead
		if not repaired_ok and disc_hint.is_empty():
			disc_hint = "需先击败古门守卫或完成飞船修复"
		var items_ok := true
		var stock: Dictionary = s.get("stock", {})
		for item_id in spec.cost:
			if int(stock.get(item_id, 0)) < int(spec.cost[item_id]):
				items_ok = false
				break
		out.append({
			"key": qid,
			"title": str(spec.title),
			"client": str(spec.client),
			"desc": str(spec.desc),
			"gear": gear_id,
			"target_level": target_lv,
			"stratum": stratum_id,
			"stratum_name": str(layer.get("name", "")),
			"explore_pct": explore_pct,
			"min_explore_pct": min_explore_pct,
			"explore_ok": explore_ok,
			"min_depth_m": int(spec.get("min_depth_m", 0)),
			"requires_discovery": req_disc,
			"requires_repaired": req_repaired,
			"disc_ok": disc_ok and repaired_ok,
			"repaired_ok": repaired_ok,
			"disc_hint": disc_hint,
			"cost": spec.cost.duplicate(),
			"reward_credits": int(spec.reward_credits),
			"unlock_label": str(spec.get("unlock_label", "")),
			"comic": str(spec.get("comic", "")),
			"prev_ok": prev_ok,
			"depth_ok": depth_ok,
			"items_ok": items_ok,
			"ready": (not claimed) and prev_ok and depth_ok and explore_ok and disc_ok and repaired_ok and items_ok,
			"claimed": claimed,
		})
		prev_claimed = claimed
	return out


static func story_ready(s: Dictionary, qid: String) -> bool:
	for row in story_offers(s):
		if str(row.key) == qid:
			return bool(row.ready)
	return false


static func story_pending(s: Dictionary) -> bool:
	return not next_ready_story_quest(s).is_empty()


static func next_ready_story_quest(s: Dictionary) -> String:
	for row in story_offers(s):
		if bool(row.ready):
			return str(row.key)
	return ""


static func next_active_story_quest(s: Dictionary) -> Dictionary:
	for row in story_offers(s):
		if not bool(row.claimed):
			return row
	return {}


static func take_story(game, qid: String) -> bool:
	if game == null or not game.has_method("deliver_story_quest"):
		return false
	return bool(game.deliver_story_quest(qid))
