extends RefCounted
## Prices are in 星币. Each unit takes both capacity and mass in the field.
## Slot 4 remains a reference value for appraisals and balance reports.
## Only can_buy() can promote that value to a merchant offer.
const SALVAGE := ["crystal","chip","relic"]
const ITEMS := {
	"stone": ["岩板", 2.0, 1, 3, 15, "加固船体、绞盘与背包。浅层的灰白岩脉常有。"],
	"ore": ["铜矿", 2.5, 2, 7, 30, "改装和维修的导体。留意岩壁里的橙色矿脉。"],
	"crystal": ["蓝晶", 1.0, 2, 14, 55, "给动力部件供能。深处的晶簇会泛蓝光。"],
	"cap": ["灯菇", 0.5, 1, 4, 12, "煮一碗灯菇汤。浅层和潮湿岩壁上的常客。"],
	"meat": ["蟹肉", 1.0, 1, 6, 18, "炙烤岩蟹的主料。狩猎洞穴生物取得。"],
	"spice": ["星椒", 0.25, 1, 10, 24, "给蟹串和盛宴添一味辣。在地底寻找红色果实。"],
	"eel": ["银鳗", 1.5, 2, 12, 30, "釜饭和盛宴的鲜味来源。寻找地下水域。"],
	"relic": ["遗物", 3.0, 3, 42, 145, "修复航电，也能卖个好价钱。留意古代遗迹。"],
	"chip": ["模组", 0.5, 1, 28, 98, "失落的改装零件。强化顶级装备要用到它。"],
	"yeast": ["星酵", 0.25, 1, 0, 0, "晚市供应当日鲜味可获。到船坞提炼燃料。"],
	"core": ["地心焰", 2.0, 2, 0, 0, "古门守卫的能量核心。能点燃引擎，也能提炼燃料。"],
	"carapace": ["首领甲核", 0.5, 1, 0, 0, "击败镜钳岩蟹、逐金鼹王或焚脉傀儡。修船、钻头与顶级配件共用，次日可再战。"],
	"antitoxin": ["毒沼琥珀", 0.5, 1, 0, 0, "东 96 格、深 940 米的毒沼。戴面具才能取出。"],
	"pearls": ["月白蚌", 0.5, 1, 0, 0, "西 48 格、深 560 米。自动加入银鳗釜饭。"],
	"cinder": ["焰心果", 0.5, 1, 0, 0, "西 108 格、深 1480 米。自动加入地心盛宴。"],
	"servo": ["舱门伺服器", 0.5, 1, 0, 0, "镜钳岩蟹背甲中的飞船零件。修复密封舱体。"],
	"gyro": ["导航陀螺", 0.5, 1, 0, 0, "逐金鼹王吞下的飞船零件。校准航电。"],
	"igniter": ["点火线圈", 0.5, 1, 0, 0, "焚脉傀儡胸口的飞船零件。重燃引擎。"],
}
const RECIPES := {
	"soup": {"name":"灯菇汤","cost":{"cap":1},"price":18,"level":0,"stratum":1},
	"grill": {"name":"炙烤岩蟹","cost":{"meat":1},"price":23,"level":0,"stratum":1},
	"moss_salad": {"name":"荧苔脆沙拉","cost":{"cap":2},"price":28,"level":0,"stratum":1},
	"spore_chowder": {"name":"孢子奶油浓汤","cost":{"cap":1,"meat":1},"price":34,"level":0,"stratum":1},
	"skewer": {"name":"星椒蟹串","cost":{"meat":1,"spice":1},"price":40,"level":1,"stratum":2},
	"rice": {"name":"银鳗釜饭","cost":{"eel":1,"cap":1},"price":48,"level":1,"stratum":2},
	"tide_sashimi": {"name":"月潮银鳗刺身","cost":{"eel":1,"spice":1},"price":56,"level":1,"stratum":2},
	"pearl_stew": {"name":"月白蚌炖锅","cost":{"eel":1,"cap":2},"price":64,"level":1,"stratum":2},
	"crystal_skewers": {"name":"晶盐蜜烤串","cost":{"meat":2,"spice":1},"price":72,"level":1,"stratum":3},
	"amber_broth": {"name":"琥珀解毒清汤","cost":{"cap":2,"spice":1,"crystal":1},"price":86,"level":1,"stratum":3},
	"feast": {"name":"地心盛宴","cost":{"spice":1,"eel":1,"meat":1},"price":80,"level":2,"stratum":4},
	"magma_steak": {"name":"熔岩炙排","cost":{"meat":2,"spice":2},"price":96,"level":2,"stratum":4},
	"volt_noodles": {"name":"雷椒铁板面","cost":{"eel":1,"meat":1,"spice":2},"price":108,"level":2,"stratum":4},
	"starlight_souffle": {"name":"星隙舒芙蕾","cost":{"cap":2,"spice":2,"crystal":1},"price":128,"level":2,"stratum":5},
	"abyssal_banquet": {"name":"深渊星海满汉全席","cost":{"meat":2,"eel":2,"spice":2,"cap":1},"price":165,"level":2,"stratum":5},
	"bread": {"name":"应急烤饼","cost":{},"price":4,"level":0,"stratum":0},
}
const ATTRS := {
	"rope":[24,42,62,84,112], "oxygen":[150,240,340,460,580], "hp":[100,135,170,210,260],
	"weight":[32,48,64,86,112],"volume":[24,36,48,60,76],"drill":[1.0,1.5,2.1,3.0,4.1],
	"blade":[15,24,34,46,62],"pulse":[9,15,22,30,41],
}
const GEAR := {
	"rope": ["牵引绳", "延长绳索，绕开突岩，深入古门。", [
		{"credits":55,"stone":2,"ore":1},
		{"credits":115,"ore":2,"crystal":1},
		{"credits":225,"chip":1,"crystal":3},
		{"credits":420,"chip":3,"relic":1,"crystal":4}]],
	"oxygen": ["氧气瓶", "提升储量，大幅降低深层地压耗氧。", [
		{"credits":45,"stone":1,"ore":1},
		{"credits":95,"ore":2,"crystal":1},
		{"credits":165,"chip":1,"ore":3},
		{"credits":360,"chip":2,"relic":1,"crystal":3}]],
	"drill": ["冲击钻", "加快凿岩与横向钻速，节省氧气。", [
		{"credits":55,"ore":2}, {"credits":105,"ore":2,"crystal":2}, {"credits":195,"chip":1,"crystal":3},
		{"credits":395,"chip":3,"relic":1,"crystal":4}]],
	"pack": ["折叠背包", "同时提升载重和容积。", [
		{"credits":50,"stone":2}, {"credits":110,"stone":2,"ore":2,"crystal":1}, {"credits":170,"chip":1,"ore":2},
		{"credits":350,"chip":2,"relic":1,"crystal":3}]],
	"armor": ["勘探服", "增加生命上限，降低意外风险。", [
		{"credits":65,"stone":1,"ore":1}, {"credits":125,"stone":2,"ore":2,"crystal":1}, {"credits":165,"chip":1,"crystal":2},
		{"credits":370,"chip":2,"relic":1,"crystal":4}]],
	"blade": ["热能刃", "近身挥砍，单次攻击伤害高。", [
		{"credits":45,"ore":1}, {"credits":90,"ore":2,"crystal":1}, {"credits":185,"chip":1,"ore":3},
		{"credits":340,"chip":2,"relic":1,"crystal":3}]],
	"pulse": ["脉冲枪", "远距离射击，克制蓄力中的守卫。", [
		{"credits":55,"ore":1}, {"credits":115,"ore":2,"crystal":1}, {"credits":200,"chip":1,"crystal":2},
		{"credits":380,"chip":3,"relic":1,"crystal":3}]]
}
const SHOP := {
	"hangar": ["机库",["接待星际客人，换取最后一条情报。","扩建泊位，吸引更多星际客人。"],[
		{"credits":75,"stone":2,"ore":2}, {"credits":215,"ore":3,"crystal":2}]],
	"stove": ["炉灶",["解锁星椒蟹串和银鳗釜饭。","解锁售价最高的地心盛宴。"],[
		{"credits":65,"stone":2,"ore":1}, {"credits":170,"ore":2,"crystal":2}]],
	"seats": ["餐位",["增设一座，接待更多客人。","加装观景卡座，餐位升到五席。"],[
		{"credits":60,"stone":2}, {"credits":150,"stone":2,"ore":1}]],
	"cook": ["厨师",["雇厨师自动分担订单。","聘请主厨，更快地服务客人。"],[
		{"credits":95}, {"credits":210,"crystal":1}]],
	"guard": ["保安",["雇保安拦下闹事的客人。","聘请安保队长，加强秩序维护。"],[
		{"credits":65}, {"credits":145,"ore":1}]],
}
const SUPPLIES := {
	"med": ["医疗包",18,"恢复生命"],
	"air": ["氧气罐",16,"补充氧气"],
	"bomb": ["爆破弹",20,"炸开周围岩石"],
}
const REPAIRS := [
	["密封舱体", "堵住小行星撞出的裂口。", {"stone":3,"ore":2}],
	["校准航电", "用古代星图重建导航回路。", {"ore":2,"crystal":1,"relic":1}],
	["重燃引擎", "把守卫的地心焰接入反应炉。", {"ore":1,"crystal":2,"core":1}]
]
const REWARDS := {
	"first_dive":["初次下潜","平安带货返回地表","drill"],
	"first_meal":["开张大吉","服务第一位食客","dinner"],
	"clone":["备用的我","在克隆舱里醒来","heart"],
	"recover":["失物招领","取回遗落在井下的物资","pack"],
	"relic":["旧世界的回声","找到一件遗物","relic"],
	"deep":["暗处有光","深入地下 200 米","crystal"],
	"perfect":["满堂彩","整晚让每一位食客满意","star"],
	"security":["今晚平安","保安拦下闹事的客人","guard"],
	"alien":["天外来客","款待一位星际食客","hangar"],
	"quest":["老客的托付","交付一张委托","journal"],
	"artisan":["全速运转","任意一件装备升到满级","repair"],
	"boss":["熄灭的守卫","击败古门的守卫","core"],
	"departure":["胡椒号重燃","完成故事并启航","fuel"],
	"traveler":["巡回餐厅","在第三颗星球落脚","compass"],
	"constellation":["星际食堂","累计招待一百位客人","dinner"],
}
const CLUES := [
	"地心焰在地下 44 米的古门之后。地图上标好了入口。",
	"守卫蓄力时，脉冲枪能击穿它的甲壳。",
	"收好这枚星钥，古门会为你开启。"
]
const PREFIXES := [
	["赤霞","丹砂","暖砾","红潮","绯岩","暮沙","琥珀","赤炉"],
	["青苔","雾荫","绿汐","幽蕨","苔露","青铃","菌林","碧湾"],
	["霜痕","星霰","紫雪","银澜","霜糖","寒岬","冷杉","静海"]
]
const BIOMES := ["赤色台地","菌林湿地","极光冰原"]
const TRAITS := ["岩脊与暖沙","湿苔与荧菇","蓝晶与冻土"]

## v27 Validated Balance Curves (verified by tools/balance/simulate_progression.py)
const DISH_MASTERY_THRESHOLDS := [0, 3, 8, 16, 28]
const DISH_MASTERY_MULT := [1.0, 1.18, 1.38, 1.62, 1.90]
const DISH_MASTERY_TIP_STEP := 0.04
const STRATUM_DEPTHS := [0, 300, 700, 1200, 1600, 2000]
const STRATUM_SCALE := [1.0, 1.55, 2.35, 3.35, 4.5]
const STORY_QUESTS := {
	"story_s1_lightroot": {
		"title": "表层光根图谱",
		"client": "老友机械师",
		"stratum": 1,
		"min_explore_pct": 20,
		"min_depth_m": 60,
		"cost": {"stone": 2, "cap": 1},
		"reward_credits": 45,
		"unlock_label": "表层光根图谱",
		"gear": "",
		"target_level": 0,
		"comic": "",
		"desc": "初探表层荧苔层浅穴光根分布（探索度 ≥ 20%、深度 ≥ 60m），带回岩板 ×2 与灯菇 ×1，绘制表层光根图谱。",
	},
	"story_s1_survey": {
		"title": "表层勘探图谱",
		"client": "老友机械师",
		"stratum": 1,
		"min_explore_pct": 35,
		"min_depth_m": 120,
		"cost": {"stone": 3, "ore": 2},
		"reward_credits": 65,
		"unlock_label": "深层抗压罩 1–2 级",
		"gear": "bit",
		"target_level": 1,
		"comic": "",
		"desc": "向东西两侧充分勘察表层荧苔层（探索度 ≥ 35%、深度 ≥ 120m），带回岩板 ×3 与铜矿 ×2，解锁深层抗压罩 1–2 级蓝图。",
	},
	"story_rope_lv2": {
		"title": "老友的信号样本",
		"client": "老友机械师",
		"stratum": 1,
		"min_explore_pct": 45,
		"min_depth_m": 220,
		"cost": {"crystal": 1, "ore": 2},
		"reward_credits": 85,
		"unlock_label": "牵引绳 2 级",
		"gear": "rope",
		"target_level": 2,
		"comic": "ch2_rope_lv2",
		"desc": "横探表层荧苔层两侧矿脉（探索度 ≥ 45%、深度 ≥ 220m），采回蓝晶 ×1 与铜矿 ×2，解锁牵引绳 2 级蓝图。",
	},
	"story_s2_sluice": {
		"title": "暗河水闸潮汐图",
		"client": "老友机械师",
		"stratum": 2,
		"min_explore_pct": 24,
		"min_depth_m": 360,
		"cost": {"ore": 3, "crystal": 1},
		"reward_credits": 95,
		"unlock_label": "暗河水闸潮汐图",
		"gear": "",
		"target_level": 0,
		"comic": "",
		"desc": "勘测暗河潮窟层东西水闸通道（探索度 ≥ 24%、深度 ≥ 360m），交付铜矿 ×3 与蓝晶 ×1，校准暗河水闸潮汐图。",
	},
	"story_s2_caverns": {
		"title": "暗河遗迹测绘",
		"client": "老友机械师",
		"stratum": 2,
		"min_explore_pct": 40,
		"min_depth_m": 460,
		"cost": {"ore": 3, "crystal": 2},
		"reward_credits": 120,
		"unlock_label": "深层抗压罩 3–4 级",
		"gear": "bit",
		"target_level": 3,
		"comic": "",
		"desc": "向东西支洞深入测绘暗河潮窟层（探索度 ≥ 40%、深度 ≥ 460m），交付铜矿 ×3 与蓝晶 ×2，解锁深层抗压罩 3–4 级蓝图。",
	},
	"story_rope_lv3": {
		"title": "中层中继校准",
		"client": "老友机械师",
		"stratum": 2,
		"min_explore_pct": 48,
		"min_depth_m": 560,
		"cost": {"pearls": 1, "crystal": 2},
		"reward_credits": 145,
		"unlock_label": "牵引绳 3 级",
		"gear": "rope",
		"target_level": 3,
		"comic": "",
		"desc": "将暗河潮窟层横向勘探至 48% 以上并抵达西侧 560m 潮穴，采回月白蚌 ×1 与蓝晶 ×2，解锁牵引绳 3 级蓝图。",
	},
	"story_s3_prism": {
		"title": "晶棱声波共鸣谱",
		"client": "老友机械师",
		"stratum": 3,
		"min_explore_pct": 24,
		"min_depth_m": 780,
		"cost": {"crystal": 3, "spice": 2},
		"reward_credits": 165,
		"unlock_label": "晶棱声波共鸣谱",
		"gear": "",
		"target_level": 0,
		"comic": "",
		"desc": "勘探毒沼晶窟层晶棱回廊（探索度 ≥ 24%、深度 ≥ 780m），交付蓝晶 ×3 与星椒 ×2，测定晶棱声波共鸣谱。",
	},
	"story_s3_moth": {
		"title": "毒沼深层配额",
		"client": "老友机械师",
		"stratum": 3,
		"min_explore_pct": 36,
		"min_depth_m": 880,
		"cost": {"crystal": 3, "chip": 1},
		"reward_credits": 195,
		"unlock_label": "毒沼深层配额",
		"gear": "",
		"target_level": 0,
		"comic": "",
		"desc": "深入毒沼晶窟层中下带探明巢脉分布（探索度 ≥ 36%、深度 ≥ 880m），交付蓝晶 ×3 与模组 ×1，核发毒沼深层配额。",
	},
	"story_rope_lv4": {
		"title": "深渊核心信标",
		"client": "老友机械师",
		"stratum": 3,
		"min_explore_pct": 46,
		"min_depth_m": 960,
		"requires_discovery": "harvest/antitoxin",
		"cost": {"antitoxin": 1, "chip": 2},
		"reward_credits": 235,
		"unlock_label": "牵引绳 4 级 · 抗压罩 5–6 级",
		"gear": "rope",
		"target_level": 4,
		"comic": "",
		"desc": "在毒沼晶窟层达成 46% 探索度并深入 960m 采集毒沼琥珀，交付毒沼琥珀 ×1 与模组 ×2，解锁牵引绳 4 级与抗压罩 5–6 级蓝图。",
	},
	"story_s4_magrail": {
		"title": "古械磁轨通行证",
		"client": "老友机械师",
		"stratum": 4,
		"min_explore_pct": 24,
		"min_depth_m": 1260,
		"cost": {"ore": 4, "chip": 1},
		"reward_credits": 260,
		"unlock_label": "古械磁轨通行证",
		"gear": "",
		"target_level": 0,
		"comic": "",
		"desc": "测绘熔脊古械层东西磁轨走廊（探索度 ≥ 24%、深度 ≥ 1260m），交付铜矿 ×4 与模组 ×1，签发古械磁轨通行证。",
	},
	"story_s4_arachnid": {
		"title": "雷霆机枢校准码",
		"client": "老友机械师",
		"stratum": 4,
		"min_explore_pct": 36,
		"min_depth_m": 1380,
		"cost": {"crystal": 3, "chip": 2},
		"reward_credits": 295,
		"unlock_label": "雷霆机枢校准码",
		"gear": "",
		"target_level": 0,
		"comic": "",
		"desc": "探明熔脊古械层深段雷霆机枢（探索度 ≥ 36%、深度 ≥ 1380m），交付蓝晶 ×3 与模组 ×2，破译雷霆机枢校准码。",
	},
	"story_s4_sanctum": {
		"title": "古械圣殿密匙",
		"client": "老友机械师",
		"stratum": 4,
		"min_explore_pct": 46,
		"min_depth_m": 1480,
		"cost": {"chip": 2, "relic": 1},
		"reward_credits": 340,
		"unlock_label": "深层抗压罩 7–8 级 · 牵引绳 5 级",
		"gear": "bit",
		"target_level": 7,
		"comic": "ch5_sanctum_seals",
		"desc": "横向探索熔脊古械层至 46% 以上并深入 1480m 岩巢，交付模组 ×2 与遗物 ×1 组装古门密匙，解锁深层抗压罩 7–8 级与牵引绳 5 级蓝图。",
	},
	"story_s5_altars": {
		"title": "圣殿四象星锁共振",
		"client": "老友机械师",
		"stratum": 5,
		"min_explore_pct": 20,
		"min_depth_m": 1660,
		"cost": {"crystal": 3, "relic": 1},
		"reward_credits": 380,
		"unlock_label": "圣殿四象星锁共振",
		"gear": "",
		"target_level": 0,
		"comic": "ch3_ancient_gate",
		"desc": "深入圣殿裂隙层勘察四象星锁祭坛（探索度 ≥ 20%、深度 ≥ 1660m），交付蓝晶 ×3 与遗物 ×1，唤醒古门四象星锁共振。",
	},
	"story_s5_guardian": {
		"title": "地心焰重燃核心",
		"client": "老友机械师",
		"stratum": 5,
		"min_explore_pct": 32,
		"min_depth_m": 1800,
		"requires_discovery": "boss",
		"cost": {"crystal": 2},
		"reward_credits": 450,
		"unlock_label": "地心焰重燃核心",
		"gear": "",
		"target_level": 0,
		"comic": "ch4_finale",
		"desc": "在圣殿裂隙层达成 32% 探索度并深入 1800m 击败古门守卫，交付蓝晶 ×2 稳定地心焰反应核心（地心焰本体保留用于重燃飞船引擎）。",
	},
	"story_s5_banquet": {
		"title": "星港告别盛宴",
		"client": "老友机械师",
		"stratum": 5,
		"min_explore_pct": 35,
		"min_depth_m": 1800,
		"requires_repaired": 3,
		"cost": {},
		"reward_credits": 520,
		"unlock_label": "星港告别盛宴",
		"gear": "",
		"target_level": 0,
		"comic": "ch6_farewell_banquet",
		"desc": "击败古门守卫或完成飞船全部修复后（S5 探索度 ≥ 35%、深度 ≥ 1800m），为整座星港办一场星海告别盛宴，准备启航！",
	},
}


static func can_buy(id: String) -> bool:
	return id in ITEMS and id not in SALVAGE and ITEMS[id][4]>0
