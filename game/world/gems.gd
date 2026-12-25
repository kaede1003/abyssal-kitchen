extends RefCounted
## 64 Composable Weapon Gemstones (Noita / Magicraft / Neon Abyss style).
## Every weapon has its own distinct circular socket count (3 to 5 slots).
## Gems installed left-to-right compile into live projectile modifiers,
## elemental status effects, multicast/trigger chains, summons, and economy perks.
## Preserves 100% compatibility with the 6 original stone IDs (ember/frost/storm/vine/echo/rift).

const GUNS := ["blade", "pulse", "scatter", "lance", "arc"]
# Distinct circular socket counts per weapon (ordered left-to-right chain execution!)
const SLOTS := {
	"blade": 3,
	"pulse": 4,
	"scatter": 3,
	"lance": 4,
	"arc": 5,
}
const CAT_LABELS := {
	"traj": "弹道形态",
	"elem": "元素异常",
	"trig": "触发连携",
	"eco": "召唤生态",
}
const CAT_COLORS := {
	"traj": Color("58e6ff"),
	"elem": Color("ff7a52"),
	"trig": Color("ffd058"),
	"eco": Color("74f0a6"),
}

# 64 Unique Gems: [id, label, cat, tier(1..4), hex, short_tag, desc, price, tribute_item, tribute_qty, deed, merchant]
const SPECS := [
	# === A. 16 弹道与形态宝石 (Trajectory & Projectile Modifiers) ===
	["twin_fork", "双叉晶", "traj", 1, "4be8ff", "双叉分射", "弹道分裂为双束夹角齐射。", 95, "ore", 2, 0, "井道补给机"],
	["tri_fan", "三棱扇晶", "traj", 2, "52f5d4", "三叉扇射", "追加两道扇形弹道，扩大覆盖面。", 165, "crystal", 2, 26, "钳匠工坊"],
	["seeker_eye", "寻踪金瞳", "traj", 2, "ffc84a", "自动追踪", "弹丸自动偏转锁定附近敌怪。", 180, "crystal", 2, 26, "星铃商队"],
	["boomerang_jade", "回旋翠玉", "traj", 2, "4ee08a", "折返回旋", "射至末端后折返二次切穿敌群。", 155, "cap", 3, 26, "露芽药铺"],
	["ricochet_opal", "弹射魔方", "traj", 1, "98d6ff", "岩壁弹射", "遇岩壁反弹两次并锁定近敌。", 115, "stone", 3, 0, "井道补给机"],
	["drill_quartz", "螺旋钻晶", "traj", 2, "e89458", "穿透增伤", "穿透额外目标并削弱岩甲。", 150, "ore", 3, 26, "钳匠工坊"],
	["giant_ruby", "巨化红星", "traj", 3, "ff4e6a", "巨型重弹", "弹体与威力大幅扩张，攻速略降。", 220, "crystal", 3, 58, "旧舰密库"],
	["rapid_shard", "轻盈绿片", "traj", 1, "8cf252", "高速连射", "显著缩短攻击间隔，轻量化连发。", 110, "cap", 3, 0, "露芽药铺"],
	["mortar_basalt", "重炮玄球", "traj", 2, "ff9442", "抛物爆破", "改为高爆抛物线重炮，落地轰炸。", 175, "ore", 3, 26, "钳匠工坊"],
	["sine_serpent", "蛇行翠晶", "traj", 1, "48dc8c", "蛇形波动", "弹道呈高频波浪推进并增幅伤害。", 105, "cap", 2, 0, "露芽药铺"],
	["orbit_pearl", "卫环明珠", "traj", 3, "d8f2ff", "环绕卫球", "释放环绕自身的护体光球持续撞击。", 235, "crystal", 3, 58, "冰泉冷柜"],
	["backfire_arrow", "双向双矢", "traj", 1, "d95eff", "前后齐发", "向背后同步发射一支反击弹矢。", 100, "stone", 2, 0, "井道补给机"],
	["rocket_flame", "喷射焰晶", "traj", 2, "ff6838", "加速突进", "弹丸持续喷射加速，越远伤害越高。", 160, "ore", 2, 26, "井道补给机"],
	["hover_mine", "滞空感应雷", "traj", 3, "45f2e6", "悬停地雷", "在终点布设高爆感应浮雷。", 215, "chip", 2, 58, "旧舰密库"],
	["beam_prism", "虹光棱镜", "traj", 4, "d8a8ff", "折射分束", "命中后向四周折射出三道虹光射线。", 285, "relic", 2, 92, "旧舰密库"],
	["phase_ghost", "幽灵相位晶", "traj", 4, "b2f6ff", "穿墙幽影", "无视岩层阻挡直接穿透地形打击。", 295, "relic", 2, 92, "星铃商队"],

	# === B. 16 元素与异常状态宝石 (Elemental & Status Effects — includes legacy ember/frost/storm/rift) ===
	["ember", "焰心石", "elem", 1, "ff744e", "近距爆燃", "点燃目标并爆燃波及周围两敌。", 120, "ore", 2, 26, "井道补给机"],
	["frost", "雾凇石", "elem", 2, "84ebff", "冰棱缓速", "冰霜冻结并延迟敌怪下次攻击。", 175, "crystal", 2, 58, "冰泉冷柜"],
	["storm", "雷纹石", "elem", 2, "ffcc4e", "连锁雷弧", "高压电弧向附近两名敌人连续跳转。", 195, "chip", 2, 58, "钳匠工坊"],
	["venom_beryl", "剧毒绿柱", "elem", 1, "70f242", "酸毒持续", "附着剧毒酸液，持续腐蚀敌方血量。", 115, "cap", 3, 0, "露芽药铺"],
	["gravity_onyx", "奇点黑曜", "elem", 3, "a66cff", "黑洞牵引", "命中处生成微型引力井聚拢敌群。", 240, "chip", 2, 58, "旧舰密库"],
	["quake_topaz", "震地黄玉", "elem", 1, "e8b24c", "重击震荡", "强力震退敌怪并震碎脆弱护甲。", 110, "stone", 3, 0, "钳匠工坊"],
	["shatter_ice", "极寒碎冰", "elem", 3, "a8f4ff", "碎冰迸裂", "命中冻结敌人时爆裂出六枚冰刺。", 225, "crystal", 3, 58, "冰泉冷柜"],
	["lava_core", "熔岩地核", "elem", 3, "ff5e28", "岩浆尾迹", "沿弹道洒落炽热熔岩灼烧经过敌人。", 230, "ore", 4, 58, "井道补给机"],
	["spore_jade", "荧光孢玉", "elem", 2, "96f558", "毒孢弥漫", "爆散致幻菌雾，持续毒害区域敌人。", 150, "cap", 4, 26, "露芽药铺"],
	["solar_flare", "日冕耀晶", "elem", 2, "ffe054", "强光致盲", "闪耀日斑致盲敌人并驱散洞穴黑暗。", 165, "crystal", 2, 26, "星铃商队"],
	["plasma_core", "电浆核晶", "elem", 3, "ff5ce0", "高温破甲", "等离子灼穿护甲，令目标受击增伤。", 245, "chip", 2, 58, "钳匠工坊"],
	["abyss_curse", "深渊咒瞳", "elem", 3, "9458ff", "深渊易伤", "施加诅咒印记，额外承伤 35%。", 235, "relic", 1, 58, "星铃商队"],
	["oil_amber", "黑油琥珀", "elem", 2, "c89448", "燃油助燃", "泼洒易燃重油，遇火触发剧烈爆燃。", 145, "ore", 2, 26, "井道补给机"],
	["static_cage", "静电力场", "elem", 2, "5cb8ff", "高压电网", "在落点展开持续电击的静电牢笼。", 185, "chip", 1, 26, "钳匠工坊"],
	["crystal_rose", "蔷薇晶簇", "elem", 2, "ff82b8", "晶刺溅射", "命中炸出锐利粉晶碎片贯穿周遭。", 170, "crystal", 2, 26, "冰泉冷柜"],
	["rift", "裂隙晶", "elem", 4, "ff78af", "虚空斩杀", "重创低血敌人并向后撕开虚空裂隙。", 290, "chip", 3, 92, "旧舰密库"],

	# === C. 16 触发与连携宝石 (Triggers & Multicasts — includes legacy echo) ===
	["hit_spark", "命中迸发", "trig", 2, "ffaa38", "命中触发", "命中瞬间将后续宝石再释放一次。", 185, "crystal", 2, 26, "星铃商队"],
	["kill_bloom", "斩杀绽放", "trig", 2, "ff4a68", "击杀连爆", "击败敌怪时向四周爆发出环状弹幕。", 190, "meat", 3, 26, "星铃商队"],
	["bounce_ring", "弹跳激荡", "trig", 2, "52f0c4", "反弹触发", "每次弹射额外放出脉冲光环。", 170, "crystal", 2, 26, "冰泉冷柜"],
	["expire_nova", "终末星爆", "trig", 3, "ff9e78", "消散新星", "弹丸到达终点时绽放高伤星环爆裂。", 225, "chip", 2, 58, "旧舰密库"],
	["double_cast", "双重咏唱", "trig", 3, "ffd458", "双重施放", "单次攻击连续触发两轮完整弹道。", 250, "chip", 2, 58, "星铃商队"],
	["triple_crown", "三重皇冠", "trig", 4, "b86eff", "三重齐放", "单次攻击华丽连发三轮完整弹幕！", 320, "relic", 2, 92, "旧舰密库"],
	["echo", "回声晶", "trig", 3, "c3a1ff", "三击回声", "每 3 次命中在落点引爆高频声波。", 255, "relic", 2, 92, "星铃商队"],
	["crit_surge", "暴击涌动", "trig", 2, "ff5e48", "暴击增幅", "25% 概率打出双倍暴击并溅射火星。", 175, "ore", 3, 26, "钳匠工坊"],
	["berserk_heart", "狂战血晶", "trig", 2, "ff3c54", "残血超载", "耐久越低攻速与威力越高（至多 +65%）。", 160, "meat", 3, 26, "露芽药铺"],
	["close_anvil", "近战铁砧", "trig", 1, "e87c38", "近身重压", "3 米内命中伤害提升 45%。", 115, "ore", 2, 0, "钳匠工坊"],
	["sniper_lens", "狙击晶镜", "trig", 2, "68d8ff", "远距狙杀", "射程延长 35%，远距命中增伤 45%。", 170, "crystal", 2, 26, "冰泉冷柜"],
	["dual_bar", "双拍共振", "trig", 1, "98d0ff", "双发充能", "每第 2 次攻击威力翻倍并附带震波。", 125, "stone", 3, 0, "井道补给机"],
	["triad_core", "三核聚能", "trig", 2, "5498ff", "三连大招", "每第 3 次攻击化作巨幅三倍充能炮。", 195, "chip", 2, 58, "旧舰密库"],
	["dash_wing", "疾翼瞬发", "trig", 2, "68f5e8", "机动增伤", "腾空或喷气机动时攻速与暴击暴涨。", 165, "crystal", 2, 26, "星铃商队"],
	["parry_crest", "格挡反纹", "trig", 2, "ffc248", "反击强化", "格挡或反击命中后瞬间释放金芒冲击。", 180, "ore", 3, 26, "钳匠工坊"],
	["chain_amp", "无限连携", "trig", 4, "ff5eb8", "全链倍增", "使同武器所有其他宝石效果提升 50%！", 310, "relic", 2, 92, "旧舰密库"],

	# === D. 16 召唤、功能与深渊大厨经济宝石 (Summons, Utility & Chef Economy — includes legacy vine) ===
	["drone_core", "浮游炮核", "eco", 3, "5ce6ff", "自动炮台", "开火时召唤自动索敌浮游炮协同射击。", 245, "chip", 2, 58, "旧舰密库"],
	["firefly_lantern", "萤灯蜂群", "eco", 2, "ffcf58", "追踪萤群", "放出三只发光追踪萤火虫扑向敌人。", 185, "spice", 2, 26, "星铃商队"],
	["vine", "青藤玉", "eco", 1, "75ec88", "汲能回血", "命中吸取生命精华修复机体耐久。", 135, "cap", 4, 26, "露芽药铺"],
	["aegis_shield", "圣盾翠晶", "eco", 2, "48e6a8", "护盾充能", "连续命中积攒临时能量护盾抵伤。", 190, "crystal", 2, 58, "冰泉冷柜"],
	["aqua_pearl", "深海氧珠", "eco", 2, "6ef0ff", "命中回氧", "击败或重创敌怪补充宝贵氧气续航。", 175, "eel", 2, 26, "冰泉冷柜"],
	["ore_magnet", "磁力吸矿石", "eco", 1, "ff6868", "掉落吸附", "大幅扩大矿材与食材掉落的磁吸范围。", 105, "ore", 2, 0, "井道补给机"],
	["chef_truffle", "松露香料晶", "eco", 2, "e6a84c", "嫩肉增产", "精准锁鲜处理，击败生物额外掉落食材！", 180, "spice", 3, 26, "露芽药铺"],
	["midas_coin", "点金冠玉", "eco", 3, "ffd648", "点金生财", "每次击败敌怪额外迸发璀璨星币。", 235, "crystal", 3, 58, "星铃商队"],
	["blast_dynamite", "爆矿雷管晶", "eco", 2, "ff5644", "爆破采矿", "弹丸命中岩壁时引爆小范围采矿冲击。", 170, "ore", 3, 26, "井道补给机"],
	["sun_flare", "圣阳照明晶", "eco", 1, "ffdc52", "照明光弹", "弹丸沿途照亮深渊迷雾，持久照明。", 95, "cap", 2, 0, "露芽药铺"],
	["chrono_glass", "时沙蓝晶", "eco", 4, "6cb0ff", "时停缓速", "命中展开时间减速领域，令群敌迟滞。", 280, "relic", 2, 92, "冰泉冷柜"],
	["holo_decoy", "全息诱饵晶", "eco", 3, "62f2ff", "全息分身", "暴击或连击时留下一道全息折射波。", 225, "chip", 2, 58, "旧舰密库"],
	["meteor_garnet", "陨星石榴石", "eco", 4, "ff6234", "召唤星陨", "命中召唤炽热陨石从天而降轰击目标！", 300, "relic", 2, 92, "井道补给机"],
	["heal_spore", "再生菌晶", "eco", 2, "7ef2b4", "治愈菌丝", "击杀敌怪绽放治愈菌雾缓慢回复耐久。", 165, "cap", 3, 26, "露芽药铺"],
	["fuel_amber", "喷气回燃晶", "eco", 1, "ff9e38", "回充喷气", "命中敌人迅速回复喷气背包推进燃料。", 120, "ore", 2, 0, "钳匠工坊"],
	["chaos_prism", "混沌万花钻", "eco", 4, "f0a8ff", "混沌随机", "每次开火随机觉醒一种强力元素或弹道！", 330, "relic", 3, 92, "星铃商队"],
]

# Fast static lookup tables built once on demand
const LEGACY_IDS := ["ember", "frost", "storm", "vine", "echo", "rift"]
static var _init_done := false
static var IDS: Array[String] = []
static var LABELS := {}
static var CATS := {}
static var TIERS := {}
static var TINT := {}
static var SHORTS := {}
static var ACTION := {}
static var DESCRIPTIONS := {}
static var PRICE := {}
static var TRIBUTE := {}
static var DEEDS := {}
static var MERCHANT := {}
static var _tex_cache := {}

# Legacy compatibility dictionaries for tests & tooltips
const FIND := {
	"32": ["ember", "vine", "twin_fork", "ricochet_opal", "venom_beryl", "close_anvil", "ore_magnet", "rapid_shard", "sun_flare", "fuel_amber"],
	"80": ["frost", "storm", "tri_fan", "seeker_eye", "boomerang_jade", "drill_quartz", "hit_spark", "kill_bloom", "chef_truffle", "firefly_lantern", "gravity_onyx", "double_cast"],
	"140": ["echo", "rift", "beam_prism", "phase_ghost", "triple_crown", "chain_amp", "drone_core", "meteor_garnet", "chrono_glass", "chaos_prism"],
}
const REQUIRED := 3
const TRIGGER := {
	"ember": "3 米内命中", "frost": "远距命中", "storm": "每 2 次命中",
	"vine": "耐久低于 65%", "echo": "每 3 次命中", "rift": "目标耐久低于 45%",
}
const SCALE := {
	"ember": 1.0, "frost": 1.0, "storm": 1.25, "vine": 1.25, "echo": 1.70, "rift": 1.50,
}
const BONUS := {
	"ember": 0.22, "frost": 0.32, "storm": 0.10, "vine": 0.18, "echo": 0.39, "rift": 0.16,
}


static func _static_init() -> void:
	_ensure()


static func _ensure() -> void:
	if _init_done:
		return
	_init_done = true
	IDS.clear()
	for row: Array in SPECS:
		var id: String = row[0]
		IDS.append(id)
		LABELS[id] = row[1]
		CATS[id] = row[2]
		TIERS[id] = int(row[3])
		TINT[id] = Color(row[4])
		SHORTS[id] = row[5]
		ACTION[id] = row[5]
		DESCRIPTIONS[id] = row[6]
		PRICE[id] = int(row[7])
		TRIBUTE[id] = [row[8], int(row[9])]
		DEEDS[id] = int(row[10])
		MERCHANT[id] = row[11]


static func all_ids() -> Array[String]:
	_ensure()
	return IDS


static func label(id: String) -> String:
	_ensure()
	return str(LABELS.get(id, id))


static func tint(id: String) -> Color:
	_ensure()
	return TINT.get(id, Color("84ebff"))


static func short_tag(id: String) -> String:
	_ensure()
	return str(SHORTS.get(id, ""))


static func description(id: String) -> String:
	_ensure()
	return str(DESCRIPTIONS.get(id, ""))


static func category(id: String) -> String:
	_ensure()
	return str(CATS.get(id, "elem"))


static func tier(id: String) -> int:
	_ensure()
	return int(TIERS.get(id, 1))


static func max_slots(gun: String) -> int:
	return int(SLOTS.get(gun, 3))


static func texture(id: String) -> Texture2D:
	_ensure()
	if not _tex_cache.has(id):
		var path := "res://game/art/v23/gems/%s.png" % id
		if ResourceLoader.exists(path):
			_tex_cache[id] = load(path)
		else:
			_tex_cache[id] = null
	return _tex_cache[id]


static func icon(c: CanvasItem, center: Vector2, id: String, size: float = 32.0) -> void:
	_ensure()
	var tex := texture(id)
	if tex != null:
		c.draw_texture_rect(tex, Rect2((center - Vector2.ONE * size * 0.5).round(), Vector2.ONE * size), false)
		return
	c.draw_circle(center, size * 0.36, tint(id))


static func fresh() -> Dictionary:
	return {"stock": {}, "sockets": {}, "hits": {}}


static func count(state: Dictionary, id: String) -> int:
	return int(state.get("gems", {}).get("stock", {}).get(id, 0))


static func owned_ids(state: Dictionary) -> Array[String]:
	_ensure()
	var out: Array[String] = []
	for id in IDS:
		if count(state, id) > 0:
			out.append(id)
	return out


static func available_for(state: Dictionary, gun: String) -> Array[String]:
	## Returns owned gems that have at least 1 unequipped copy available for `gun`
	## (not already installed on `gun`, and count > used elsewhere).
	_ensure()
	var fitted := installed(state, gun)
	var out: Array[String] = []
	for id in IDS:
		if id in fitted:
			continue
		if count(state, id) > used(state, id):
			out.append(id)
	return out


static func grant(state: Dictionary, id: String, qty := 1) -> bool:
	_ensure()
	if id not in IDS or qty < 1 or count(state, id) + qty > GUNS.size():
		return false
	if not state.has("gems"):
		state.gems = fresh()
	state.gems.stock[id] = count(state, id) + qty
	return true


static func price(state: Dictionary, id: String) -> int:
	_ensure()
	return ceili(float(PRICE.get(id, 140)) * (1.0 + count(state, id) * 0.50))


static func unlocked(state: Dictionary, id: String) -> bool:
	_ensure()
	var deed: int = int(DEEDS.get(id, 0))
	if deed <= 0:
		return true
	return int(state.world.get("elites", {}).get(str(deed), 0)) > 0


static func sold_today(state: Dictionary) -> bool:
	_ensure()
	var today := int(state.get("day", 0))
	var world: Variant = state.get("world", {})
	var shops_node: Variant = world.get("shops", {}) if world is Dictionary else {}
	var surface: Variant = state.get("surface", {})
	var groups := [
		shops_node.get("sites", []) if shops_node is Dictionary else [],
		surface.get("shops", []) if surface is Dictionary else [],
	]
	for group in groups:
		if not group is Array:
			continue
		for shop in group:
			if not shop is Dictionary or int(shop.get("day", -1)) != today:
				continue
			var sold: Variant = shop.get("sold", {})
			if not sold is Dictionary:
				continue
			for gem in sold:
				if gem in IDS and int(sold[gem]) > 0:
					return true
	return false


static func band(y: int) -> String:
	return "80" if y >= 190 else ("32" if y >= 32 else "")


static func seals(world: Dictionary, key: String) -> Array:
	return world.get("gem_seals", {}).get(key, [])


static func ruin_hint(world: Dictionary, y: int) -> String:
	var key := band(y)
	if key.is_empty():
		return ""
	var missing := REQUIRED - seals(world, key).size()
	if missing <= 0:
		return ""
	var depth := "160 至 945 米" if key == "32" else "950 米以下深渊"
	return "%s  ·  再解封 %d 座遗迹可得宝石" % [depth, missing]


static func roll_drop(state: Dictionary, depth_m: int, salt: int, elite := false) -> String:
	## Pick a deterministic biome/depth-weighted unowned (or low-count) gem for ruins, elites, bosses & caravans!
	_ensure()
	var max_tier := 1 if depth_m < 30 else (2 if depth_m < 75 else (3 if depth_m < 130 else 4))
	if elite:
		max_tier = mini(4, max_tier + 1)
	var pool: Array[String] = []
	for id in IDS:
		if tier(id) <= max_tier and count(state, id) < GUNS.size():
			pool.append(id)
	if pool.is_empty():
		return ""
	# Prefer gems the player doesn't own yet to make discovery exciting!
	var fresh_pool: Array[String] = []
	for id in pool:
		if count(state, id) == 0:
			fresh_pool.append(id)
	var use_pool := fresh_pool if not fresh_pool.is_empty() else pool
	var idx := posmod(hash(Vector3i(int(state.get("seed_id", 42)), depth_m + int(state.get("day", 1)) * 17, salt)), use_pool.size())
	return use_pool[idx]


static func merchant_stock(state: Dictionary, kind: int) -> Array[String]:
	## Rotating curated gems offered by underground shops, vending machines, and surface caravans.
	_ensure()
	var day_n := int(state.get("day", 1))
	var seed_id := int(state.get("seed_id", 42))
	var picks: Array[String] = []
	# Always preserve the iconic 6 shop-specific legacy gems on kinds 0..5 so existing shop progression stays intact!
	var legacy := ["ember", "vine", "frost", "storm", "echo", "rift"]
	if kind >= 0 and kind < legacy.size():
		picks.append(legacy[kind])
	# Plus 2 rotating gems from the full 64-gem pool scaled by planet depth / day!
	var tier_cap := clampi(1 + day_n / 2 + (1 if kind >= 4 else 0), 1, 4)
	var pool: Array[String] = []
	for id in IDS:
		if id not in picks and tier(id) <= tier_cap:
			pool.append(id)
	for slot in 2:
		if pool.is_empty():
			break
		var h := posmod(hash(Vector3i(seed_id, day_n * 31 + kind * 13, slot * 97 + 7)), pool.size())
		picks.append(pool[h])
		pool.remove_at(h)
	return picks


static func unseal(state: Dictionary, room: Dictionary) -> String:
	_ensure()
	var key := band(room.chest.y)
	if key.is_empty() or room.micro or not room.state.open or not room.state.looted:
		return ""
	var world: Dictionary = state.world
	var entries := seals(world, key)
	if entries.size() >= REQUIRED or room.id in entries:
		return ""
	if not world.has("gem_seals"):
		world.gem_seals = {}
	entries.append(room.id)
	world.gem_seals[key] = entries
	if entries.size() < REQUIRED:
		return ""
	var pool: Array = FIND.get(key, FIND["32"])
	var pick := posmod(hash(Vector2i(state.seed_id, int(key))), pool.size())
	for id in pool:
		if count(state, id) < count(state, pool[pick]):
			pick = pool.find(id)
	return pool[pick] if grant(state, pool[pick]) else "relic"


static func installed(state: Dictionary, gun: String) -> Array:
	return state.get("gems", {}).get("sockets", {}).get(gun, []).duplicate()


static func used(state: Dictionary, id: String, ignore := "") -> int:
	var total := 0
	for k in state.get("gems", {}).get("sockets", {}):
		if k != ignore and id in state.gems.sockets[k]:
			total += 1
	return total


static func valid_pair(pair: Variant, gun := "") -> bool:
	_ensure()
	var cap := max_slots(gun) if not gun.is_empty() else 5
	if not pair is Array or pair.size() > cap:
		return false
	for stone in pair:
		if stone not in IDS or pair.count(stone) != 1:
			return false
	return true


static func valid(state: Dictionary) -> bool:
	_ensure()
	var seals_by_band: Variant = state.get("world", {}).get("gem_seals", {})
	if not seals_by_band is Dictionary:
		return false
	var seen := {}
	for key in seals_by_band:
		var group: Variant = seals_by_band[key]
		if key not in FIND or not group is Array or group.size() > REQUIRED:
			return false
		for room_id in group:
			if not room_id is String or seen.has(room_id):
				return false
			seen[room_id] = true
	if not state.has("gems"):
		return true
	var g: Variant = state.gems
	if not g is Dictionary:
		return false
	for k in ["stock", "sockets", "hits"]:
		if not g.get(k) is Dictionary:
			return false
	for id in g.stock:
		if id not in IDS or not g.stock[id] is int or g.stock[id] not in range(1, 6):
			return false
	for gun in g.sockets:
		if gun not in GUNS or state.gear.get(gun, 0) < 1 or not valid_pair(g.sockets[gun], gun):
			return false
	for id in IDS:
		if used(state, id) > count(state, id):
			return false
	for gun in g.hits:
		if gun not in GUNS or not g.hits[gun] is int or g.hits[gun] not in range(12):
			return false
	return true


static func set_pair(state: Dictionary, gun: String, pair: Array) -> bool:
	_ensure()
	if gun not in GUNS or state.gear.get(gun, 0) <= 0 or not valid_pair(pair, gun):
		return false
	for id in pair:
		if used(state, id, gun) >= count(state, id):
			return false
	if not state.has("gems"):
		state.gems = fresh()
	if installed(state, gun) == pair:
		return true
	state.gems.sockets[gun] = pair.duplicate()
	state.gems.hits[gun] = 0
	return true


static func set_slot(state: Dictionary, gun: String, slot_idx: int, gid: String) -> bool:
	## Place or remove a gem at a specific circular socket index cleanly!
	_ensure()
	var cap := max_slots(gun)
	if slot_idx < 0 or slot_idx >= cap:
		return false
	var cur := installed(state, gun)
	if gid.is_empty():
		if slot_idx < cur.size():
			cur.remove_at(slot_idx)
			return set_pair(state, gun, cur)
		return true
	if gid in cur:
		var old_i := cur.find(gid)
		if old_i == slot_idx:
			return true
		cur.remove_at(old_i)
	if slot_idx < cur.size():
		cur[slot_idx] = gid
	else:
		cur.append(gid)
	return set_pair(state, gun, cur)


static func fixture(state: Dictionary, gun: String, pair: Array) -> void:
	state.gems = fresh()
	for id in pair:
		grant(state, id)
	set_pair(state, gun, pair)


static func tax(pair: Array) -> float:
	_ensure()
	if pair.is_empty():
		return 1.0
	# Preserve exact legacy 2-gem rate tax (1.05 / 1.12) while respecting rapid/giant/multicast modifiers!
	var base: float = [1.0, 1.05, 1.12, 1.18, 1.24, 1.30][mini(pair.size(), 5)]
	for gid in pair:
		match gid:
			"rapid_shard": base *= 0.78
			"dash_wing": base *= 0.90
			"giant_ruby": base *= 1.16
			"double_cast": base *= 1.12
			"triple_crown": base *= 1.24
	return clampf(base, 0.55, 1.85)


static func compile_chain(gun_id: String, gems: Array) -> Dictionary:
	## Compiles the ordered socket sequence into live Noita/Magicraft combat modifiers!
	_ensure()
	var amp := 1.50 if "chain_amp" in gems else 1.0
	var out := {
		"count_add": 0,
		"spread_add": 0.0,
		"pierce_add": 0,
		"reach_mult": 1.0,
		"dmg_mult": 1.0,
		"bursts": 1,
		"bounces": 0,
		"homing": false,
		"boomerang": false,
		"spiral": false,
		"sine": false,
		"orbit": false,
		"backfire": false,
		"rocket": false,
		"mine": false,
		"prism": false,
		"phase": false,
		"mortar": false,
		"giant": false,
		"crit_chance": 0.0,
		"amp": amp,
		"elements": [],
		"triggers": [],
		"ecos": [],
		"tint": Color.WHITE,
	}
	for gid in gems:
		if gid not in IDS:
			continue
		var c := category(gid)
		if c == "elem":
			out.elements.append(gid)
		elif c == "trig":
			out.triggers.append(gid)
		elif c == "eco":
			out.ecos.append(gid)
		match gid:
			"twin_fork":
				out.count_add += 1
				out.spread_add += 0.14
			"tri_fan":
				out.count_add += 2
				out.spread_add += 0.24
			"seeker_eye":
				out.homing = true
				out.reach_mult *= 1.12
			"boomerang_jade":
				out.boomerang = true
				out.dmg_mult *= 1.0 + 0.18 * amp
			"ricochet_opal":
				out.bounces += 2
			"drill_quartz":
				out.pierce_add += 2
				out.dmg_mult *= 1.0 + 0.12 * amp
			"giant_ruby":
				out.giant = true
				out.dmg_mult *= 1.0 + 0.42 * amp
			"rapid_shard":
				out.dmg_mult *= 0.94
			"mortar_basalt":
				out.mortar = true
				out.dmg_mult *= 1.0 + 0.35 * amp
			"sine_serpent":
				out.sine = true
				out.dmg_mult *= 1.0 + 0.16 * amp
			"orbit_pearl":
				out.orbit = true
			"backfire_arrow":
				out.backfire = true
			"rocket_flame":
				out.rocket = true
				out.reach_mult *= 1.22
			"hover_mine":
				out.mine = true
			"beam_prism":
				out.prism = true
			"phase_ghost":
				out.phase = true
				out.pierce_add += 1
			"double_cast":
				out.bursts = maxi(out.bursts, 2)
			"triple_crown":
				out.bursts = maxi(out.bursts, 3)
			"crit_surge":
				out.crit_chance += 0.25 * amp
			"sniper_lens":
				out.reach_mult *= 1.35
			"chain_amp":
				pass
	if not gems.is_empty():
		out.tint = tint(gems.back())
	# Keep blade melee reach crisp while allowing ranged projectiles to scale generously
	if gun_id == "blade":
		out.reach_mult = clampf(out.reach_mult, 0.9, 1.45)
	return out


static func combo_summary(gems: Array) -> String:
	_ensure()
	if gems.is_empty():
		return "点击圆形槽位镶嵌宝石，自由组合射击特效"
	var tags: Array[String] = []
	for gid in gems:
		tags.append(short_tag(gid))
	return " → ".join(tags)


static func factor(pair: Array) -> float:
	_ensure()
	if pair.is_empty():
		return 0.0
	var base := float(SCALE.get(pair.front(), 1.10 + float(tier(pair.front()) - 1) * 0.12))
	var chain_bonus := 1.0 + 0.12 * float(maxi(0, pair.size() - 2))
	if "chain_amp" in pair:
		chain_bonus *= 1.50
	return base * (0.7 if pair.size() == 1 else chain_bonus)


static func requirement(gun: String, stone: String) -> String:
	_ensure()
	if stone == "frost":
		return "至少 %d 米命中" % (1 if gun == "blade" else 4)
	if TRIGGER.has(stone):
		return TRIGGER[stone]
	return short_tag(stone)


static func detail(pair: Array) -> String:
	_ensure()
	if pair.is_empty():
		return ""
	if pair.size() > 2:
		return combo_summary(pair)
	var power := factor(pair)
	match pair.back():
		"ember": return "2 米内溅射 ×2 · 各 %d%%" % roundi(32 * power)
		"frost": return "延迟普通敌人出招 0.20 秒"
		"storm": return "3.6 米连锁 · %d%% → %d%%" % [roundi(45 * power), roundi(27 * power)]
		"vine": return "修复 2 耐久 · 间隔 1.35 秒"
		"echo": return "单体重击 · 沿用命中部位"
		"rift": return "向后贯穿 4 米 · %d%%" % roundi(75 * power)
	return description(pair.back())


static func bonus(pair: Array) -> int:
	_ensure()
	if pair.is_empty():
		return 0
	var b := float(BONUS.get(pair.back(), 0.14 + float(tier(pair.back()) - 1) * 0.06))
	return roundi(100.0 * factor(pair) * b)
