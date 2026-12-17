extends Node
## One authoritative campaign state. Screens keep the in-flight simulation
## under dive/dinner. Transactions on the surface always validate up front.
signal phase_changed(phase: String)
signal toast(message: String)
signal menu_requested(id: String)

const Nav = preload("res://game/core/navigation.gd")
const Catalog = preload("res://game/core/catalog.gd")
const Storage = preload("res://game/core/storage.gd")
const Expansions = preload("res://game/core/expansions.gd")
const PHASE_NAMES := {"intro":"序章","base":"地表营地","dive":"井下探索","dinner":"夜间营业","credits":"制作名单","space":"星际航图","ending":"引擎点火","landing":"降落"}
const SETTINGS_PATH := "user://settings.cfg"
var s: Dictionary
var settings := {"master":0.9,"music":0.8,"fx":1.0,"fullscreen":false,"window_width":0,"motion":true,"hints":true,"autopause":true}
var slot: int = 0
var test_mode: bool = false
var playing: bool = false
var storage := Storage.new()
var dlc := Expansions.new()
var last_save_ok: bool = true
var last_slot: int = 0

func _ready() -> void:
	dlc.scan()
	s = _initial("story",42)
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for key in settings:
			var value: Variant = cfg.get_value("options", key, settings[key])
			if typeof(value) == typeof(settings[key]):
				settings[key] = clampf(value,0,1) if value is float else value
		last_slot = clampi(int(cfg.get_value("profile", "last", 0)),0,3)

func save_settings() -> void:
	if test_mode:
		return
	var cfg := ConfigFile.new()
	for k in settings:
		cfg.set_value("options",k,settings[k])
	cfg.set_value("profile","last",last_slot)
	cfg.save(SETTINGS_PATH)

func apply_levels() -> void:
	Sound.set_levels(settings.master,settings.music,settings.fx)

const RESOLUTIONS := [
	Vector2i(960,540), Vector2i(1280,720), Vector2i(1440,810), Vector2i(1600,900),
	Vector2i(1920,1080), Vector2i(2560,1440), Vector2i(3840,2160)
]

func window_choices() -> Array[Vector2i]:
	var options: Array[Vector2i] = []
	if DisplayServer.get_name()=="headless":
		return options
	var area := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	for res in RESOLUTIONS:
		if res.x<=area.size.x and res.y<=area.size.y:
			options.append(res)
	return options

func apply_display() -> void:
	if DisplayServer.get_name()=="headless" or OS.has_feature("web"):
		return
	# Resize through Window so its stretched canvas and the physical surface
	# stay in sync even on X11 without a window manager.
	var window:=get_window()
	if settings.fullscreen:
		window.mode=Window.MODE_FULLSCREEN
		return
	if window.mode!=Window.MODE_WINDOWED:
		window.mode=Window.MODE_WINDOWED
	var area := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var available := window_choices()
	if available.is_empty():
		return
	var size: Vector2i = available.front()
	for val in available:
		if settings.window_width==val.x or (settings.window_width==0 and val.x<=1920 and val.x<=area.size.x*0.93 and val.y<=area.size.y-62):
			size=val
	if settings.window_width!=0 and settings.window_width!=size.x:
		size=available[maxi(0,available.size()-2)]
	window.size=size
	window.position=area.position+(area.size-size)/2

func set_fullscreen(flag: bool) -> void:
	settings.fullscreen = flag
	apply_display()
	save_settings()

func _planet_title(seed_id: int, biome: int) -> String:
	var choices: Array = Catalog.PREFIXES[biome] + dlc.names[biome]
	return "%s · %02d" % [choices[(seed_id/100)%choices.size()], seed_id%100]

func _initial(mode: String, seed_id: int) -> Dictionary:
	var biome := posmod(seed_id,3)
	var state := {
		"schema":Storage.VERSION,"saved_at":0,"seed_id":seed_id,"biome":biome,
		"planet":_planet_title(seed_id,biome), "visited":1,"day":1,"total_days":1,
		"mode":mode, "phase":"intro" if mode=="story" else "base", "evening":false,
		"credits":35,"rep":10,"clues":0,"fuel":0,"repaired":0 if mode=="story" else 3,
		"boss_dead":false,"site_x":0,"gear":{},"weapon":"blade","shop":{},
		"stock":{"cap":2,"stone":1},"bag":{},"consumables":{"med":2,"air":1,"bomb":2},
		"achievements":{},"stats":{},"world":{},"dive":{},"dinner":{},"report":{},
		"log":[],"quest":{},"market":false,"market_left":0,"debrief":{},"routes":[],
		"prepaid":0,"story_complete":false,"intro_page":0,"landing":{},"news":[],
		"new_quest":false,"solar":{},"flight":{},"opened_day":1, "play_seconds":0.0, "packs":dlc.packs.duplicate()
	}
	for key in Catalog.GEAR:
		state.gear[key] = 1
	for key in Catalog.SHOP:
		state.shop[key] = 0
	for id in Catalog.ITEMS:
		if not state.stock.has(id):
			state.stock[id] = 0
	return state

func new_game(mode: String="story", seed_id: int=0, save_slot: int=1) -> void:
	slot = clampi(save_slot,1,3)
	last_slot = slot
	playing = true
	s = _initial("endless" if mode=="endless" else "story", randi_range(10000,99999999) if seed_id==0 else clampi(seed_id,1,99999999))
	log_line("胡椒号迫降。活下去，给路过的人做点热的。" if s.mode=="story" else "第一站，%s。让胡椒号开张吧。" % s.planet)
	save_game(true)
	save_settings()
	phase_changed.emit(s.phase)

func read_slot(save_slot: int) -> bool:
	var loaded := storage.load_slot(save_slot)
	if loaded.is_empty():
		return false
	var fallback := storage.recovered
	var defaults := _initial(loaded.mode,loaded.seed_id)
	defaults.merge(loaded,true)
	s = defaults
	slot = save_slot
	playing = true
	last_slot = slot
	last_save_ok = true
	save_settings()
	phase_changed.emit(s.phase)
	if fallback:
		notice("主存档异常，已从最近的有效备份恢复")
	return true

func save_game(replace: bool=false) -> bool:
	if test_mode or not playing:
		return true
	s.saved_at = int(Time.get_unix_time_from_system())
	var ok := storage.write(slot,s,replace)
	if not ok and last_save_ok:
		notice("保存失败，请检查磁盘空间和目录权限")
	last_save_ok = ok
	return ok

func go(phase: String) -> void:
	if not phase in Storage.PHASES:
		push_error("Invalid game phase: "+phase)
		return
	s.phase = phase
	save_game()
	phase_changed.emit(phase)

func notice(message: String) -> void:
	toast.emit(message)

func log_line(message: String) -> void:
	s.log.push_front({"day":s.day,"planet":s.planet,"text":message})
	if s.log.size()>48:
		s.log.pop_back()

func inc(key: String, amount: int=1) -> void:
	s.stats[key] = int(s.stats.get(key,0))+amount
	if key=="served" and s.stats[key]>=100:
		achieve("constellation")

func achieve(id: String) -> void:
	if id in s.achievements or not id in Catalog.REWARDS:
		return
	s.achievements[id] = s.total_days
	var title: String = Catalog.REWARDS[id][0]
	notice("成就解锁   ·   "+title)
	Sound.fx("achievement")
	log_line("达成「%s」" % title)

func item_name(id: String) -> String:
	if id in Catalog.ITEMS:
		return Catalog.ITEMS[id][0]
	if id in Catalog.RECIPES:
		return Catalog.RECIPES[id].name
	if id in Catalog.SUPPLIES:
		return Catalog.SUPPLIES[id][0]
	if id in Catalog.GEAR:
		return Catalog.GEAR[id][0]
	if id in Catalog.SHOP:
		return Catalog.SHOP[id][0]
	return {"credits":"星币","coin":"星币","fuel":"燃料"}.get(id,id)

func recipes() -> Dictionary:
	return Catalog.RECIPES

func count(id: String, from_bag: bool=false) -> int:
	if not from_bag and id=="credits":
		return int(s.credits)
	return int((s.bag if from_bag else s.stock).get(id,0))

func give(id: String, n: int=1) -> void:
	if id=="credits":
		s.credits = maxi(0,s.credits+n)
	elif id in Catalog.ITEMS:
		s.stock[id] = maxi(0,count(id)+n)

func has(cost: Dictionary) -> bool:
	for id in cost:
		if (id!="credits" and not id in Catalog.ITEMS) or not cost[id] is int or cost[id]<0 or count(id)<cost[id]:
			return false
	return true

func pay(cost: Dictionary) -> bool:
	if not has(cost):
		return false
	for id in cost:
		give(id,-int(cost[id]))
	return true

func cost_text(cost: Dictionary, missing: bool=false) -> String:
	var pieces := PackedStringArray()
	for id in cost:
		var n := int(cost[id]) - (count(id) if missing else 0)
		if n>0:
			pieces.append(("%d 星币" % n) if id=="credits" else ("%s ×%d" % [item_name(id),n]))
	return "   ".join(pieces)

func unit_weight(id: String) -> float:
	return Catalog.ITEMS[id][1] if id in Catalog.ITEMS else 1.0

func unit_volume(id: String) -> int:
	return Catalog.ITEMS[id][2] if id in Catalog.ITEMS else 1

func attr(key: String) -> float:
	var group: String = {"weight":"pack","volume":"pack","hp":"armor"}.get(key,key)
	return Catalog.ATTRS[key][s.gear[group]-1]

func weight() -> float:
	var total := 0.0
	for id in s.bag:
		total += unit_weight(id) * int(s.bag[id])
	return total

func volume() -> int:
	var total := 0
	for id in s.bag:
		total += unit_volume(id) * int(s.bag[id])
	return total

func carry(id: String, n: int=1) -> int:
	if not id in Catalog.ITEMS or n <= 0:
		return 0
	var added := mini(n, mini(floori((attr("weight")-weight())/unit_weight(id)),floori((attr("volume")-volume())/unit_volume(id))))
	if added>0:
		s.bag[id] = count(id,true)+added
	return maxi(0,added)

func start_dive() -> bool:
	if s.phase!="base" or s.evening:
		return false
	s.dive = {}
	s.bag = {}
	go("dive")
	return true

func finish_dive(dead: bool, depth: int) -> void:
	if s.phase!="dive":
		return
	s.stats.deepest = maxi(int(s.stats.get("deepest",0)),depth)
	s.debrief = {"dead":dead, "depth":depth, "haul":{} if dead else s.bag.duplicate()}
	s.evening = true
	inc("dives")
	if dead:
		inc("deaths")
		achieve("clone")
		log_line("克隆舱启动，已记录遗失包的位置。")
	else:
		for id in s.bag:
			give(id,s.bag[id])
		if not s.bag.is_empty():
			achieve("first_dive")
		log_line("安全返航，本次最深 %d 米。" % depth)
	if depth>=40:
		achieve("deep")
	s.bag = {}
	s.dive = {}
	go("base")

func start_dinner() -> bool:
	if s.phase!="base":
		return false
	s.dinner = {}
	s.market = false
	s.market_left = 0
	s.debrief = {}
	go("dinner")
	return true

func finish_dinner(report: Dictionary) -> void:
	if s.phase!="dinner":
		return
	s.report = report.duplicate(true)
	s.rep = clampi(s.rep,0,100)
	s.dinner = {}
	s.market_left = 2 if s.market else 0
	log_line("打烊。招待 %d 位食客，收入 %d 星币。" % [report.get("served",0),report.get("earned",0)])
	s.day += 1
	s.total_days += 1
	s.evening = false
	inc("nights")
	go("base")

func clue_text(step: int) -> String:
	return Catalog.CLUES[step-1] if step>0 and step<=3 else ""

func add_clue() -> bool:
	if s.clues>=3:
		return false
	s.clues+=1
	log_line("情报 %d  ·  %s" % [s.clues,clue_text(s.clues)])
	return true

func offer_quest() -> bool:
	if not s.quest.is_empty():
		return false
	var pool := [
		{"client":"矿工露露","item":"stone","qty":3,"reward":38},
		{"client":"巡线员","item":"cap","qty":2,"reward":40},
		{"client":"运货船长","item":"meat","qty":2,"reward":56},
		{"client":"街角厨师","item":"spice","qty":2,"reward":68},
		{"client":"电工阿诺","item":"crystal","qty":1,"reward":52}
	] + dlc.contracts
	var i: int = (int(s.seed_id)+s.day*5+int(s.stats.get("quests",0)))%pool.size()
	s.quest = pool[i].duplicate()
	s.new_quest = true
	log_line("收到委托 · "+quest_text())
	return true

func quest_text() -> String:
	if s.quest.is_empty():
		return "暂无委托"
	return "交付 %d 份%s · 赏金 %d 星币" % [s.quest.qty,item_name(s.quest.item),s.quest.reward]

func deliver() -> bool:
	if s.quest.is_empty() or not pay({s.quest.item:s.quest.qty}):
		return false
	var fee: int = s.quest.reward
	s.credits+=fee
	s.rep = mini(100,s.rep+3)
	log_line("完成%s的委托，收到 %d 星币。" % [s.quest.client,fee])
	s.quest = {}
	s.new_quest = false
	inc("quests")
	achieve("quest")
	return _done("委托已交付   +%d 星币   +3 口碑" % fee,"cash")

func _done(text: String, sound: String="buy") -> bool:
	notice(text)
	Sound.fx(sound)
	save_game()
	return true

func upgrade_cost(id: String) -> Dictionary:
	var costs: Array = []
	var index: int
	if id in Catalog.GEAR:
		costs = Catalog.GEAR[id][2]
		index = s.gear[id]-1
	elif id in Catalog.SHOP:
		costs = Catalog.SHOP[id][2]
		index = s.shop[id]
	return costs[index] if index < costs.size() else {}

func upgrade(id: String) -> bool:
	var cost := upgrade_cost(id)
	if cost.is_empty() or not pay(cost):
		return false
	if id in Catalog.GEAR:
		s.gear[id]+=1
		if s.gear[id]==4:
			achieve("artisan")
	else:
		s.shop[id]+=1
	inc("upgrades")
	log_line("改装完成 · "+item_name(id))
	return _done(item_name(id)+"已升级","upgrade")

func buy_supply(id: String) -> bool:
	if not id in Catalog.SUPPLIES or s.consumables[id]>=9 or not pay({"credits":Catalog.SUPPLIES[id][1]}):
		return false
	s.consumables[id]+=1
	return _done("%s   ×%d" % [item_name(id),s.consumables[id]])

func trade(id: String, buying: bool, amount: int=1) -> bool:
	if not id in Catalog.ITEMS or amount<1 or amount>999:
		return false
	var price: int = Catalog.ITEMS[id][4 if buying else 3]
	if price<=0 or not pay({"credits":price*amount} if buying else {id:amount}):
		return false
	give(id if buying else "credits",amount if buying else amount*price)
	return _done(("购入" if buying else "售出")+" %s ×%d" % [item_name(id),amount],"cash")

func repair() -> bool:
	if s.repaired>=3 or s.mode!="story":
		return false
	var work: Array = Catalog.REPAIRS[s.repaired]
	if not pay(work[2]):
		return false
	s.repaired+=1
	log_line("船坞维修 · "+work[0])
	return _done(work[0]+"完成","upgrade")

func make_fuel(source: String="yeast") -> bool:
	if s.fuel>=12:
		return false
	var add := 0
	match source:
		"market":
			if not s.market or s.market_left<=0 or not pay({"credits":45}):
				return false
			s.market_left-=1
			add = 1
		"core":
			if s.repaired!=3 or not pay({"core":1}):
				return false
			add = 6
		"yeast":
			if not pay({"yeast":1}):
				return false
			add = 2
		_:
			return false
	add = mini(add,12-s.fuel)
	s.fuel+=add
	return _done("注入燃料   +%d" % add,"upgrade")

func launch_site() -> Dictionary:
	return {"seed_id":s.seed_id,"biome":s.biome,"pan":s.site_x*20.0,"dusk":(1.0 if s.evening else 0.0),
		"hangar":s.shop.hangar,"stove":s.shop.stove,"seats":3+s.shop.seats}

func can_leave() -> bool:
	return s.fuel>=3 and s.repaired==3 and (s.mode=="endless" or (s.boss_dead and s.clues>=3))

func sale_value() -> int:
	var price := 10*mini(12,s.day-s.opened_day)+maxi(0,s.rep-10)
	for id in s.shop:
		for i in range(s.shop[id]):
			price += floori(Catalog.SHOP[id][2][i].credits*0.55)
	return price

func prepare_routes() -> void:
	if s.solar.is_empty() or s.routes.size()!=Nav.ORBITS:
		Nav.setup(s,_planet_title)
	if s.flight.is_empty():
		Nav.reset_ship(s)

func launch() -> bool:
	if s.phase!="base" or not can_leave():
		return false
	if s.mode=="story":
		s.prepaid=3
		s.fuel-=3
		s.story_complete=true
		log_line("古门之火再次点亮胡椒号。我们自由了。")
		achieve("departure")
	prepare_routes()
	go("ending")
	return true

func finish_takeoff() -> void:
	if s.phase=="ending":
		go("credits" if s.mode=="story" else "space")

func finish_credits() -> void:
	if s.phase=="credits":
		s.mode="endless"
		go("space")

func fly_to(index: int) -> bool:
	if not Nav.start(s,index):
		return false
	Sound.fx("launch" if index==Nav.GATE else "thruster")
	save_game()
	return true

func advance_flight(dt: float) -> bool:
	if not Nav.advance(s,dt,_planet_title):
		return false
	inc("flights")
	Sound.fx("bell")
	save_game()
	return true

func return_to_surface() -> bool:
	if s.phase!="space" or Nav.busy(s) or s.flight.legs>0 or s.prepaid!=0:
		return false
	s.flight={}
	go("base")
	return true

func land(index: int) -> bool:
	if not Nav.can_land(s,index):
		return false
	var route: Dictionary=s.routes[index]
	var sale:=sale_value()
	var first: bool=not route.seen
	s.landing={
		"from":s.planet,"sale":sale,"cost":s.flight.spent,
		"gift":route.gift,"qty":route.qty if first else 0
	}
	Nav.remember(s)
	s.credits+=sale
	log_line("转让本地餐厅，入账 %d 星币。降落在%s。" % [sale,route.planet])
	for id in s.shop:
		s.shop[id]=0
	s.seed_id=route.seed_id
	s.biome=route.biome
	s.planet=route.planet
	s.visited+=1
	s.rep=10
	s.market=false
	s.market_left=0
	s.site_x=0
	s.evening=false
	s.new_quest=false
	for key in ["bag","dinner","dive","report","quest","debrief"]:
		s[key]={}
	Nav.arrive(s,index)
	if first:
		give(route.gift,route.qty)
		log_line("新星球，新招牌。港口送来了%s。" % item_name(route.gift))
	else:
		log_line("回到熟悉的星球，店面要从头经营。")
	if s.visited>=3:
		achieve("traveler")
	go("landing")
	return true
