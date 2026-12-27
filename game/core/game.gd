extends Node
## One authoritative campaign state. Screens keep the in-flight simulation
## under dive/dinner. Transactions on the surface always validate up front.
signal phase_changed(phase: String)
signal toast(message: String)
signal menu_requested(id: String)

const FireArchive = preload("res://game/core/fire_archive.gd")
const Chef=preload("res://game/core/deep_chef.gd")
const Commissions=preload("res://game/core/commissions.gd")
const Strata=preload("res://game/core/strata.gd")
const Keepsakes=preload("res://game/core/keepsakes.gd")
const Convoy=preload("res://game/world/convoy.gd")
const Reef=preload("res://game/world/reef.gd")
const Biosphere=preload("res://game/world/biosphere.gd")
const Chapters=preload("res://game/world/chapters.gd")
const PlanetStories=preload("res://game/core/planet_stories.gd")
const Journey=preload("res://game/core/journey.gd")
const Districts = preload("res://game/core/districts.gd")
const Research = preload("res://game/core/research.gd")
const RouteEvent = preload("res://game/core/route_event.gd")
const Routes = preload("res://game/world/planet_routes.gd")
const Kit = preload("res://game/core/descent_kit.gd")
const Nav = preload("res://game/core/navigation.gd")
const Catalog = preload("res://game/core/catalog.gd")
const Arsenal = preload("res://game/world/arsenal.gd")
const Storage = preload("res://game/core/storage.gd")
const Expansions = preload("res://game/core/expansions.gd")
const Records = preload("res://game/field/records.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const Demo = preload("res://game/core/demo.gd")
var fleet:Dictionary={"F01":true}
const PHASE_NAMES := {"intro":"序章","base":"地表营地","dive":"井下探索","dinner":"夜间营业","credits":"制作名单","space":"星际航图","ending":"引擎点火","landing":"降落"}
const SETTINGS_PATH := "user://settings.cfg"
const DEFAULT_SETTINGS := {
	"master": 0.9,
	"music": 0.8,
	"fx": 1.0,
	"fullscreen": false,
	"window_width": 0,
	"window_height": 0,
	"motion": true,
	"hints": true,
	"large_text": false,
	"autopause": true,
}
var s: Dictionary
var settings := DEFAULT_SETTINGS.duplicate()
var slot: int = 0
var test_mode: bool = false
var replay_sink = null # DEV_REPLAY
var replay_playing := false # DEV_REPLAY
var playing: bool = false
const PlanetSky=preload("res://game/core/planet_sky.gd")
const PlayClock=preload("res://game/core/play_clock.gd")
var play_clock:PlayClock
var storage := Storage.new()
var dlc := Expansions.new()
var last_save_ok: bool = true
var last_slot: int = 0
var story_cleared: bool = false
var _display_apply_seq: int = 0

func _sync_cloud_saves() -> void:
	if test_mode or not Steam or not Steam.cloud_available():
		return
	Steam.cloud_pull_if_newer("settings.cfg", SETTINGS_PATH)
	for i in range(1, 4):
		var fname := "voyage-%d.sav" % i
		Steam.cloud_pull_if_newer(fname, storage._path(i), storage.validate_bytes)

func _ready() -> void:
	_sync_cloud_saves()
	dlc.scan()
	s = _initial("story",42)
	load_settings()
	_import_prior()

func load_settings() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return false
	for key in DEFAULT_SETTINGS:
		settings[key] = DEFAULT_SETTINGS[key]
	for key in DEFAULT_SETTINGS:
		if not cfg.has_section_key("options", key):
			continue
		var raw: Variant = cfg.get_value("options", key, DEFAULT_SETTINGS[key])
		var def: Variant = DEFAULT_SETTINGS[key]
		match typeof(def):
			TYPE_FLOAT:
				if raw is float or raw is int:
					settings[key] = clampf(float(raw), 0.0, 1.0)
			TYPE_INT:
				if raw is int or raw is float:
					settings[key] = maxi(0, roundi(float(raw)))
			TYPE_BOOL:
				if raw is bool:
					settings[key] = raw
				elif raw is int:
					settings[key] = raw != 0
			_:
				if typeof(raw) == typeof(def):
					settings[key] = raw
	last_slot = clampi(int(cfg.get_value("profile", "last", 0)), 0, 3)
	story_cleared = bool(cfg.get_value("profile", "story_cleared", false))
	var found: Variant = cfg.get_value("profile", "fleet", {})
	if found is Dictionary:
		for k in ["F02", "F03", "F04", "F05"]:
			if found.get(k, false) == true:
				fleet[k] = true
	return true

func endless_unlocked() -> bool:
	if Demo.is_demo():
		return false
	if story_cleared:
		return true
	for i in range(1,4):
		var entry := storage.load_slot(i)
		if entry.is_empty():
			continue
		if bool(entry.get("story_complete",false)) or (entry.get("achievements",{}).has("departure") and int(entry.get("repaired",0))>=3):
			story_cleared = true
			save_settings()
			return true
	return false

func save_settings() -> bool:
	# DEV_REPLAY_BEGIN
	if test_mode or replay_playing:
		return false
	# DEV_REPLAY_ELSE
	# if test_mode:
	# 	return false
	# DEV_REPLAY_END
	var user_dir := ProjectSettings.globalize_path("user://")
	if not user_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(user_dir)
	var cfg := ConfigFile.new()
	for k in settings:
		cfg.set_value("options", k, settings[k])
	cfg.set_value("profile", "last", last_slot)
	cfg.set_value("profile", "fleet", fleet)
	cfg.set_value("profile", "story_cleared", story_cleared)
	var err := cfg.save(SETTINGS_PATH)
	if err != OK:
		push_warning("Game.save_settings failed to write %s (err=%d)" % [SETTINGS_PATH, err])
		return false
	if Steam and Steam.cloud_available():
		Steam.cloud_upload_file("settings.cfg", SETTINGS_PATH)
	return true

func apply_levels() -> void:
	Sound.set_levels(settings.master,settings.music,settings.fx)

const RESOLUTIONS := [
	Vector2i(960,540), Vector2i(1280,720), Vector2i(1440,810), Vector2i(1600,900),
	Vector2i(1920,1080), Vector2i(2560,1440), Vector2i(3840,2160)
]

static func window_choices_for_screen(screen_size: Vector2i) -> Array[Vector2i]:
	var options: Array[Vector2i] = []
	if screen_size.x <= 0 or screen_size.y <= 0:
		return [Vector2i(960, 540), Vector2i(1280, 720)]
	for res in RESOLUTIONS:
		if res.x <= screen_size.x and res.y <= screen_size.y:
			options.append(res)
	if options.is_empty():
		options.append(Vector2i(960, 540))
		if screen_size.x >= 1280 and screen_size.y >= 720:
			options.append(Vector2i(1280, 720))
	return options

func window_choices() -> Array[Vector2i]:
	if DisplayServer.get_name() == "headless":
		return []
	var screen := DisplayServer.window_get_current_screen()
	var screen_size := DisplayServer.screen_get_size(screen)
	return window_choices_for_screen(screen_size)

func resolve_window_size(screen_size: Vector2i, usable_rect: Rect2i) -> Vector2i:
	var available := window_choices_for_screen(screen_size)
	var req_w := int(settings.get("window_width", 0))
	var req_h := int(settings.get("window_height", 0))
	if req_w > 0:
		for val in available:
			if val.x == req_w and (req_h <= 0 or val.y == req_h):
				return val
		for val in available:
			if val.x == req_w:
				return val
		if req_h > 0 and screen_size.x > 0 and screen_size.y > 0 and req_w <= screen_size.x and req_h <= screen_size.y:
			return Vector2i(maxi(960, req_w), maxi(540, req_h))
		if screen_size.x > 0 and screen_size.y > 0:
			return available.back()
		return Vector2i(maxi(960, req_w), maxi(540, req_h if req_h > 0 else roundi(float(req_w) * 9.0 / 16.0)))
	var area := usable_rect if (usable_rect.size.x > 0 and usable_rect.size.y > 0) else Rect2i(Vector2i.ZERO, screen_size)
	var chosen: Vector2i = available.front()
	for val in available:
		if val.x <= 1920 and val.x <= int(area.size.x * 0.93) and val.y <= area.size.y - 62:
			chosen = val
	return chosen

static func _centered_window_pos(area: Rect2i, win_size: Vector2i) -> Vector2i:
	var pos := area.position + (area.size - win_size) / 2
	pos.x = maxi(area.position.x, pos.x)
	pos.y = maxi(area.position.y, pos.y)
	return pos

func apply_display() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	# Resize through both Window and DisplayServer and re-verify on the idle frame
	# so Windows/X11 never snap back to project.godot's 1280x720 override.
	_display_apply_seq += 1
	var seq := _display_apply_seq
	var window := get_window()
	if bool(settings.fullscreen):
		window.mode = Window.MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		call_deferred("_sync_fullscreen_mode", seq)
		return
	if window.mode != Window.MODE_WINDOWED:
		window.mode = Window.MODE_WINDOWED
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var screen := DisplayServer.window_get_current_screen()
	var screen_size := DisplayServer.screen_get_size(screen)
	var area := DisplayServer.screen_get_usable_rect(screen)
	if area.size.x <= 0 or area.size.y <= 0:
		area = Rect2i(Vector2i.ZERO, screen_size)
	var target_size := resolve_window_size(screen_size, area)
	var target_pos := _centered_window_pos(area, target_size)
	window.size = target_size
	DisplayServer.window_set_size(target_size)
	window.position = target_pos
	DisplayServer.window_set_position(target_pos)
	call_deferred("_sync_window_rect", target_size, target_pos, seq)

func _sync_fullscreen_mode(seq: int) -> void:
	if seq != _display_apply_seq or DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	if not bool(settings.fullscreen):
		return
	var window := get_window()
	if window.mode != Window.MODE_FULLSCREEN:
		window.mode = Window.MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _sync_window_rect(target_size: Vector2i, target_pos: Vector2i, seq: int) -> void:
	if seq != _display_apply_seq or DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	if bool(settings.fullscreen):
		return
	var window := get_window()
	if window.mode != Window.MODE_WINDOWED:
		window.mode = Window.MODE_WINDOWED
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	if window.size != target_size:
		window.size = target_size
		DisplayServer.window_set_size(target_size)
	if window.position != target_pos:
		window.position = target_pos
		DisplayServer.window_set_position(target_pos)

func set_fullscreen(flag: bool) -> void:
	settings.fullscreen = flag
	apply_display()
	save_settings()

func _planet_title(seed_id: int, biome: int) -> String:
	var choices: Array = Catalog.PREFIXES[biome] + dlc.names[biome]
	return "%s · %02d" % [choices[(seed_id/100)%choices.size()], seed_id%100]

func planet_name(raw: String = "") -> String:
	var src := raw if not raw.is_empty() else str(s.get("planet", ""))
	return src.get_slice("·", 0).strip_edges()

func _initial(mode: String, seed_id: int) -> Dictionary:
	var biome := posmod(seed_id,3)
	var state := {
		"schema":Storage.VERSION,"saved_at":0,"seed_id":seed_id,"biome":biome,
		"planet":_planet_title(seed_id,biome), "visited":1,"day":1,"total_days":1,
		"mode":mode, "phase":"intro" if mode=="story" else "base", "evening":false,
		"credits":35,"rep":10,"clues":0,"fuel":0,"repaired":0 if mode=="story" else 3,
		"magazines":Arsenal.Magazines.fresh(),"gems":Arsenal.Gems.fresh(),
		"kit":"standard","protection":{},"boss_dead":false,"site_x":0,"gear":{},"weapon":"blade","sidearm":"pulse","modules":[],"shop":{},
		"stock":{"cap":2,"stone":1},"bag":{},"consumables":{"med":2,"air":1,"bomb":2},
		"achievements":{},"stats":{},"world":{},"dive":{},"dinner":{},"report":{},
		"log":[],"quest":{},"market":false,"market_left":0,"debrief":{},"routes":[],
		"prepaid":0,"story_complete":false,"intro_page":0,"landing":{},"news":[],
		"new_quest":false,"solar":{},"flight":{},"opened_day":1, "play_seconds":0.0, "packs":dlc.packs.duplicate(),
		"look":0,"hull":0,"ship_name":"胡椒号","base_seats":3,"max_fuel":12,"burn_rate":0,"burn_debt":0,
		"climate":0,"guards":{"0":true},"protected_sky":true,
		"book":Records.book(),"field_stock":{},"contracts":[],"ship_start":0,"harvest":{},
		"warden":"B014","charted":{},"exhibit":"",
		"dish_cooked":{},"story_quests":{},"comics_seen":[],
		"tutorial_done":mode!="story","dive_tutorial_done":mode!="story"
	}
	for key in Catalog.GEAR:
		state.gear[key] = 1
	for key in Catalog.SHOP:
		state.shop[key] = 0
	for id in Catalog.ITEMS:
		if not state.stock.has(id):
			state.stock[id] = 0
	state.book.fleet=fleet.duplicate()
	state.book.seen["W001"]=1
	return state

func new_game(mode: String="story", seed_id: int=0, save_slot: int=1, look:int=0, hull:int=0) -> void:
	# The crash, districts and quest coordinates use the story chart. Only
	# its geology rolls on a new adventure. An explicit seed can reproduce it.
	_start_run(mode,42 if mode=="story" else seed_id,save_slot,look,hull,true,seed_id)

# Reproduce the original single-basin M1 saves in legacy regressions and galleries.
func new_scenario(mode:String,seed_id:int,save_slot:int=1,look:int=0,hull:int=0)->void:
	_start_run(mode,seed_id,save_slot,look,hull,false)

func _start_run(mode:String,seed_id:int,save_slot:int,look:int,hull:int,full_map:bool,geography:int=0)->void:
	slot = clampi(save_slot,1,3)
	last_slot = slot
	playing = true
	s = _initial("endless" if mode=="endless" else "story", randi_range(10000,99999999) if seed_id==0 else clampi(seed_id,1,99999999))
	if full_map:
		s.world.continent=Routes.chart(s.mode=="story")
		s.world.continent.relief=(randi_range(1,99999999) if geography==0 else clampi(geography,1,99999999)) if s.mode=="story" else s.seed_id
		Districts.start(s,s.mode=="story")
		if s.mode=="story":s.world.atlas.inlay_plan=true
	_prepare_biomes()
	s.look=clampi(look,0,95)
	if owned(hull):Records.hull_info(s,hull)
	if s.mode=="endless":
		s.climate=Records.travel_climate(s.seed_id,s.biome)
		Records.hull_info(s,s.hull)
		s.warden=Records.next_guardian(s)
	s.charted[s.warden]=true
	s.ship_start=s.hull
	log_line(s.ship_name+"迫降。给路过的人做点热的。" if s.mode=="story" else "第一站，%s。让%s开张吧。" % [s.planet,s.ship_name])
	refresh_collection()
	save_game(true)
	if play_clock and not test_mode:play_clock.begin(slot,true,last_save_ok)
	save_settings()
	phase_changed.emit(s.phase)

func read_slot(save_slot: int) -> bool:
	if replay_playing:return false # DEV_REPLAY
	var loaded := storage.load_slot(save_slot)
	if loaded.is_empty():
		return false
	var fallback := storage.recovered
	var defaults := _initial(loaded.mode,loaded.seed_id)
	defaults.merge(loaded,true)
	# Older completed saves predate the explicit ending flag. Fleet permits
	# are account-wide, so only use this campaign’s own departure record.
	if not loaded.has("story_complete") and loaded.achievements.has("departure") and loaded.repaired==3:
		defaults.story_complete=true
	s = defaults
	if s.story_complete:
		story_cleared = true
	# Existing M4 continental charts keep the old departure contract.
	# Adding local stations does not reseed the already excavated ground.
	if s.world.has("continent") and not s.world.has("atlas"):Districts.start(s,false,false)
	Journey.migrate(s)
	s.kit=Kit.current(s)
	_prepare_biomes()
	s.sidearm = Arsenal.spare(s)
	for route in s.routes:
		if not route.has("climate"):
			route.climate=s.climate if route.seed_id==s.seed_id else Records.travel_climate(route.seed_id,route.biome)
	for key in Records.book():
		if not s.book.has(key):s.book[key]=Records.book()[key]
	s.book.fleet.merge(fleet)
	fleet.merge(s.book.fleet)
	if not loaded.has("book") and (s.boss_dead or s.achievements.has("boss")):
		# M1 called the boss the gatekeeper. Its historical kill counts.
		for key in ["B014","K014","X014"]:
			Records.award(s,key)
	s.charted[s.warden]=true
	if not s.get("dish_cooked") is Dictionary:
		s.dish_cooked = {}
	if not s.get("story_quests") is Dictionary:
		s.story_quests = {}
	if not s.get("comics_seen") is Array:
		s.comics_seen = []
	var cur_rope := int(s.gear.get("rope", 1))
	var cur_bit := preload("res://game/core/outfit.gd").level(s, "bit")
	var backfill: Array[String] = []
	if cur_bit >= 1 or cur_rope >= 2 or s.story_quests.has("story_s1_survey"):
		backfill.append_array(["story_s1_lightroot", "story_s1_survey"])
	if cur_rope >= 2 or s.story_quests.has("story_rope_lv2"):
		backfill.append_array(["story_s1_lightroot", "story_s1_survey", "story_rope_lv2"])
	if cur_bit >= 3 or cur_rope >= 3 or s.story_quests.has("story_s2_caverns"):
		backfill.append_array(["story_s1_lightroot", "story_s1_survey", "story_rope_lv2", "story_s2_sluice", "story_s2_caverns"])
	if cur_rope >= 3 or s.story_quests.has("story_rope_lv3"):
		backfill.append_array(["story_s1_lightroot", "story_s1_survey", "story_rope_lv2", "story_s2_sluice", "story_s2_caverns", "story_rope_lv3"])
	if cur_rope >= 4 or s.story_quests.has("story_rope_lv4"):
		backfill.append_array(["story_s1_lightroot", "story_s1_survey", "story_rope_lv2", "story_s2_sluice", "story_s2_caverns", "story_rope_lv3", "story_s3_prism", "story_s3_moth", "story_rope_lv4"])
	if cur_bit >= 7 or cur_rope >= 5 or s.story_quests.has("story_s4_sanctum"):
		backfill.append_array(["story_s1_lightroot", "story_s1_survey", "story_rope_lv2", "story_s2_sluice", "story_s2_caverns", "story_rope_lv3", "story_s3_prism", "story_s3_moth", "story_rope_lv4", "story_s4_magrail", "story_s4_arachnid", "story_s4_sanctum"])
	for qid in backfill:
		if not s.story_quests.has(qid):
			s.story_quests[qid] = 1
	if not loaded.has("tutorial_done") and (int(s.day) > 1 or int(s.stats.get("dives", 0)) > 0):
		s.tutorial_done = true
		s.dive_tutorial_done = true
		if "ch1_call" not in s.comics_seen:
			s.comics_seen.append("ch1_call")
	Records.hull_info(s,s.hull)
	refresh_collection()
	slot = save_slot
	playing = true
	last_slot = slot
	last_save_ok = true
	if play_clock and not test_mode:play_clock.begin(slot,false)
	save_settings()
	Steam.sync_state_achievements_and_stats(s, true)
	Steam.update_presence(s.phase, s)
	phase_changed.emit(s.phase)
	if fallback:
		notice("主存档异常，已从最近的有效备份恢复")
	return true

func delete_slot(save_slot: int) -> bool:
	# DEV_REPLAY_BEGIN
	if replay_playing or save_slot < 1 or save_slot > 3:
	# DEV_REPLAY_ELSE
	# if save_slot < 1 or save_slot > 3:
	# DEV_REPLAY_END
		return false
	if not storage.delete_slot(save_slot):
		return false
	if not test_mode and Steam and Steam.cloud_available():
		Steam.cloud_delete_file("voyage-%d.sav" % save_slot)
	if playing and slot == save_slot:
		playing = false
	if last_slot == save_slot or last_slot < 1 or not storage.exists(last_slot):
		var newest := 0
		var newest_time := -1
		for i in range(1, 4):
			var entry := storage.load_slot(i)
			if not entry.is_empty() and int(entry.get("saved_at", 0)) > newest_time:
				newest_time = int(entry.get("saved_at", 0))
				newest = i
		last_slot = newest
	save_settings()
	return true

func save_game(replace: bool=false) -> bool:
	# DEV_REPLAY_BEGIN
	if test_mode or not playing or replay_playing:
	# DEV_REPLAY_ELSE
	# if test_mode or not playing:
	# DEV_REPLAY_END
		return true
	s.saved_at = int(Time.get_unix_time_from_system())
	var ok := storage.write(slot,s,replace)
	if ok:
		Steam.sync_state_achievements_and_stats(s)
		if Steam.cloud_available():
			Steam.cloud_upload_file("voyage-%d.sav" % slot, storage._path(slot))
	elif last_save_ok:
		notice("保存失败，请检查磁盘空间和目录权限")
	last_save_ok = ok
	return ok

func go(phase: String) -> void:
	if not phase in Storage.PHASES:
		push_error("Invalid game phase: "+phase)
		return
	s.phase = phase
	save_game()
	Steam.update_presence(phase, s)
	phase_changed.emit(phase)

func notice(message: String) -> void:
	toast.emit(message)

func log_line(message: String) -> void:
	s.log.push_front({"day":s.day,"planet":s.planet,"text":message})
	if s.log.size()>48:
		s.log.pop_back()

func inc(key: String, amount: int=1) -> void:
	s.stats[key] = int(s.stats.get(key,0))+amount
	if key=="served":
		Steam.report_achievement_progress("constellation", int(s.stats[key]), 100)
		if s.stats[key]>=100:
			achieve("constellation")

func achieve(id: String) -> void:
	if id in s.achievements or not id in Catalog.REWARDS:
		return
	s.achievements[id] = s.total_days
	var title: String = Catalog.REWARDS[id][0]
	notice(L10n.t("成就解锁") + "   ·   " + L10n.t(title))
	Sound.fx("achievement")
	log_line("达成「%s」" % title)
	Steam.unlock_achievement(id)

func item_name(id: String) -> String:
	if id in Arsenal.LABELS:return Arsenal.LABELS[id]
	if Records.field_item(id):
		return Records.row(id).name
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
	if not from_bag and Records.field_item(id):
		return int(s.field_stock.get(id,0))
	return int((s.bag if from_bag else s.stock).get(id,0))

func give(id: String, n: int=1) -> void:
	if id=="credits":
		s.credits = maxi(0,s.credits+n)
	elif id in Catalog.ITEMS:
		s.stock[id] = maxi(0,count(id)+n)
	elif Records.field_item(id):
		var next_qty:=maxi(0,count(id)+n)
		if next_qty<=0:
			s.field_stock.erase(id)
		else:
			s.field_stock[id]=next_qty
		if n>0:Records.award(s,id)

	# Selling, serving and handing in today's harvest spend its origin
	# alongside the normal stock. Rebuying it cannot restore provenance.
	if n<0 and id!="credits" and local_haul():
		var supplies:Dictionary=s.world.landing_catch.food
		if supplies.has(id):
			supplies[id]=maxi(0,int(supplies[id])+n)
			if not supplies[id]:supplies.erase(id)


func has(cost: Dictionary) -> bool:
	for id in cost:
		if (id!="credits" and not id in Catalog.ITEMS and not Records.field_item(id)) or not cost[id] is int or cost[id]<0 or count(id)<cost[id]:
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
	if Records.field_item(id):return float(Records.row(id).mass)
	return Catalog.ITEMS[id][1] if id in Catalog.ITEMS else 1.0

func unit_volume(id: String) -> int:
	if Records.field_item(id):return int(Records.row(id).size)
	return Catalog.ITEMS[id][2] if id in Catalog.ITEMS else 1

func earned_repairs() -> int:
	# Direct endless starts with an operational ship (repaired == 3) but
	# never salvaged the upgrades. Small legacy caves keep their old stats.
	if not s.world.has("continent"):return 0
	return int(s.repaired) if s.mode=="story" or s.get("story_complete",false) else 0

func choose_kit(id:String)->bool:
	if id not in Kit.IDS or not Kit.can_change(s) or id==Kit.current(s):return false
	s.kit=id
	save_game()
	return true

func attr(key: String) -> float:
	if key=="rope":return rope_range(s.gear.rope)
	if key in Arsenal.WEAPONS:return float(Arsenal.profile(s,key).power)
	var group: String = {"weight":"pack","volume":"pack","hp":"armor"}.get(key,key)
	return gear_value(key,s.gear[group])

# The comparison screen and the actual dive share the same multipliers.
func gear_value(key:String,level:int)->float:
	var table: Array = Catalog.ATTRS[key]
	var base:float=float(table[clampi(level-1, 0, table.size()-1)])
	if key=="oxygen" and earned_repairs()>=1:base+=35
	if key=="drill" and earned_repairs()>=2:base*=1.15
	if key in ["weight","drill"] and s.get("hull",0)>0:
		base=snappedf(base*float(Records.gear_of(s.hull)[key]),0.01)
	var current:=Chef.value(s,key,Research.value(s,key,Kit.scale_value(s,key,base)))
	var tuned:=Keepsakes.value(s,key,PlanetStories.value(s,key,current))+Convoy.bonus(s,key)
	return preload("res://game/core/inlays.gd").value(s,key,tuned)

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
	if (not id in Catalog.ITEMS and not Records.field_item(id)) or n<=0 or unit_weight(id)<=0 or unit_volume(id)<=0:
		return 0
	var added := mini(n, mini(floori((attr("weight")-weight())/unit_weight(id)),floori((attr("volume")-volume())/unit_volume(id))))
	if added>0:
		s.bag[id] = count(id,true)+added
		if Records.field_item(id):Records.award(s,id)
	return maxi(0,added)

const Rig=preload("res://game/core/rig.gd")

func start_dive() -> bool:
	if s.phase!="base" or s.evening:
		return false
	s.dive = {}
	s.harvest = {}
	s.bag = {}
	Rig.depart(s)
	go("dive")
	return true

# Provenance is local to one day on one planet. Keep it separate from
# the debrief (dismissible), the bag (banked), and the ship's greenhouse.
const Forage=preload("res://game/food/forage_menu.gd")
const FRESH_FOOD:=["cap","meat","spice","eel","pearls","cinder"]


func local_haul()->bool:
	var landing:Dictionary=s.get("world",{}).get("landing_catch",{})
	return int(landing.get("day",-1))==int(s.get("day",0))


func local_food_count(id: String="")->int:
	if not local_haul():return 0
	var supplies:Dictionary=s.world.landing_catch.food
	if not id.is_empty():return mini(count(id),int(supplies.get(id,0)))
	var total:=0
	var regional:String=Forage.native(s).get("item","")
	for key:String in supplies:
		if not key.begins_with("D") or key==regional:
			total+=mini(count(key),int(supplies[key]))
	return total


func _mark_landing(dead:bool)->void:
	if not s.world.has("continent"):return
	s.world.erase("landing_catch")
	if dead:return
	var food:={}
	var cargo:=false
	for id:String in s.bag:
		var amount:=int(s.bag[id])
		if amount<=0:continue
		cargo=true
		if id in FRESH_FOOD or (id.begins_with("D") and Records.row(id).get("kind")=="食材"):
			food[id]=amount
	if cargo:
		s.world.landing_catch={"day":s.day,"food":food}
		Forage.record(s,s.world.landing_catch,s.bag)


func finish_dive(dead: bool, depth: int) -> void:
	if s.phase!="dive":
		return
	s.world.erase("rift_arena")
	if not bool(s.get("boss_dead", false)):
		s.world.erase("guardian_hp")
		s.world.erase("guardian_pool")
		s.world.erase("guardian_body")
		s.world.erase("guardian_ward")
	Rig.land(s)
	_mark_landing(dead)
	Districts.landed(s,dead,depth)
	preload("res://game/world/assay.gd").bank(self,dead)
	preload("res://game/core/crosscut.gd").bank(self,dead)
	preload("res://game/core/inlays.gd").bank(self,dead)
	s.stats.deepest = maxi(int(s.stats.get("deepest",0)),depth)
	s.debrief = {"dead":dead, "depth":depth, "haul":{} if dead else s.bag.duplicate()}
	PlanetSky.settle(s,false)
	s.evening = true
	var surf:=SurfaceWorld.ensure(s,cave_seed())
	surf.minutes=maxi(int(surf.minutes),SurfaceWorld.OPEN_MINUTES)
	var lim:=SurfaceWorld.limit(s)
	surf.player_x=0.0 if dead else clampf(float(s.site_x),-lim,lim)
	inc("dives")
	if dead:
		inc("deaths")
		achieve("clone")
		log_line("克隆舱启动，已记录遗失包的位置。")
	else:
		for id in s.bag:
			give(id,s.bag[id])
		# Only living plants picked in this very dive provide viable pollen.
		# Yesterday's stock, shop purchases and recovery crates do not seed it.
		if s.get("hull",0)==3 and s.world.get("life",{}).get("day",-1)==s.day:
			for code in s.world.life.get("taken",{}):
				var c:=Records.row(code)
				if c.get("body","")=="植物" and c.kind=="食材" and count(c.rawId,true)>0:
					s.harvest[c.rawId]=true
		if not s.bag.is_empty():
			achieve("first_dive")
		FireArchive.resolve(self)
		Journey.collect(self)
		PlanetStories.collect(self)
		log_line("安全返航，本次最深 %d 米。" % depth_meters(depth))
	if depth>=40:
		achieve("deep")
	else:
		Steam.report_achievement_progress("deep", depth, 40)
	Research.open_night(s,not dead and (depth>=14 or local_food_count()>0))
	s.bag = {}
	s.dive = {}
	Strata.refresh_state(s)
	refresh_collection()
	Steam.sync_state_achievements_and_stats(s)
	go("base")

func start_dinner(force: bool=false) -> bool:
	if s.phase!="base":
		return false
	PlanetSky.settle(s,false)
	if not s.evening:Research.open_night(s,false)
	elif local_food_count()>0:Research.open_night(s,true)
	s.dinner = {}
	s.market = false
	s.market_left = 0
	s.debrief = {}
	if s.hull==0 and count("cap")==0:
		# One backup portion. Charge it to the ship, never to the warehouse.
		s["backup_meal"]=true
	else:
		s["backup_meal"]=false
	if s.hull==3:
		var yielded:=0
		for raw in s.harvest:
			if count(raw)>0:
				give(raw)
				yielded+=1
				if yielded>=2:break
		if yielded>0:log_line("蜜巢号温室收成 %d 份。"%yielded)
	s.harvest={}
	go("dinner")
	return true

func finish_dinner(report: Dictionary) -> void:
	if s.phase!="dinner":
		return
	s.report = report.duplicate(true)
	s.rep = clampi(s.rep,0,100)
	s.dinner = {}
	if s.protected_sky and report.get("served",0)>0:
		Records.award(s,"W%02d"%(1+int(s.climate)))
	s.market_left = 2 if s.market else 0
	Districts.supper(self,report)
	Journey.collect(self,true)
	PlanetStories.collect(self,true)
	s.world.erase("landing_catch")
	log_line("打烊。招待 %d 位食客，收入 %d 星币。" % [report.get("served",0),report.get("earned",0)])
	if bool(report.get("farewell_banquet_done", false)) or str(report.get("special_night", "")) == "farewell_banquet":
		s["farewell_banquet_done"] = true
		if str(s.get("mode", "")) == "story":
			if not story_quest_done("story_s5_banquet"):
				complete_story_quest("story_s5_banquet")
			if "ch6_farewell_banquet" not in s.get("comics_seen", []):
				s["pending_comic"] = "ch6_farewell_banquet"
	PlanetSky.settle(s,true)
	s.day += 1
	s.total_days += 1
	s.evening = false
	var surf:=SurfaceWorld.ensure(s,cave_seed())
	surf.player_x=0.0
	surf.minutes=SurfaceWorld.DAWN_MINUTES
	inc("nights")
	refresh_collection()
	go("base")

const LANDER_OFFSET:=122.0


# site_x and district belong to the explorer. The crashed hull stays at
# the original landing site even when the crew works a far-away winch.
func ship_x()->int:
	return 0 if s.mode=="story" else int(s.site_x)


func ship_seed()->int:
	return int(s.seed_id) if s.mode=="story" else cave_seed()


func ship_here()->bool:
	return s.mode!="story" or int(s.world.get("district",0))==0


func cave_seed()->int:
	return Districts.active_seed(s)


func move_district(index:int)->bool:
	return Districts.move(self,index)


func local_chart()->Dictionary:
	var layout:Dictionary=s.get("world",{}).get("continent",{})
	if layout.get("routes",0)!=Routes.REVISION:return {}
	var plan:=preload("res://game/world/habitats.gd").layers(cave_seed())
	if plan.get("chart",{}).get("revision",0)!=Routes.REVISION:
		_prepare_biomes()
		plan=preload("res://game/world/habitats.gd").layers(cave_seed())
	return plan.chart


func bounty(depth:int)->String:
	var chart:=local_chart()
	if chart.is_empty():return BOUNTIES[depth]
	var p:Vector2i=chart.hunts[Routes.TROPHIES.find(depth)]
	return "%s  ·  %s，深 %d m"%[BOUNTIES[depth].get_slice(" ",0),Routes.coordinate(p),depth_meters(p.y)]


func bit_source(level:int)->Array:
	var fixed:Array=preload("res://game/core/outfit.gd").SOURCES[level]
	var chart:=local_chart()
	if chart.is_empty():return fixed
	var p:Vector2i=chart.beds[1] if level==5 else chart.hunts[[2,4,6].find(level)]
	return ["%s · %d m"%[Routes.coordinate(p),depth_meters(p.y)],fixed[1]]


func item_tip(id:String)->String:
	var description:String=Catalog.ITEMS[id][5]
	if id not in Routes.BEDS:return description
	var chart:=local_chart()
	if chart.is_empty():return description
	var p:Vector2i=chart.beds[Routes.BEDS.find(id)]
	var location:="%s 格、深 %d 米"%[Routes.coordinate(p),depth_meters(p.y)]
	return location+description.substr(description.find("米")+1)


func clue_text(step: int) -> String:
	if step in [1,2,3] and not local_chart().is_empty():
		var depth:int=Routes.TROPHIES[step-1]
		var lead:String="可取得首领甲核。" if step==1 else ("毒沼琥珀在"+bit_source(5)[0]+"。" if step==2 else "古门在地下 %d 米。"%depth_meters(gate_depth()))
		return bounty(depth)+"。"+lead
	if s.world.has("continent") and s.mode=="story" and step in [1,2,3]:
		var depth:int=[26,58,92][step-1]
		var message:String=BOUNTIES[depth]+"，身上有"+item_name(PARTS[depth])+"。"
		if step==3:message+="古门在地下 %d 米。"%depth_meters(gate_depth())
		return message
	if step==2:
		var guardian:=Records.row(s.warden)
		return "%s  ·  %s。"%[guardian.name,guardian.counter]
	return Catalog.CLUES[step-1].replace("44 米","%d 米"%depth_meters(gate_depth())) if step>0 and step<=3 else ""

func add_clue() -> bool:
	if s.clues>=3:
		return false
	if s.world.has("continent"):
		var nightly:Dictionary=s.dinner.get("report",{})
		if s.phase!="dinner" or nightly.get("served",0)<3 or nightly.get("clue",0)>0:return false
		if s.clues>=1 and nightly.get("local_meals",0)==0:return false
		if s.clues>=2 and nightly.get("aliens",0)==0:return false
	s.clues+=1
	log_line("情报 %d  ·  %s" % [s.clues,clue_text(s.clues)])
	return true

func _customer_orders()->Array:
	return [
		{"client":"矿工露露","item":"stone","qty":3,"reward":38},
		{"client":"巡线员","item":"cap","qty":2,"reward":40},
		{"client":"运货船长","item":"meat","qty":2,"reward":56},
		{"client":"街角厨师","item":"spice","qty":2,"reward":68},
		{"client":"电工阿诺","item":"crystal","qty":1,"reward":52}
	] + dlc.contracts + [
		{"client":"冷库管理员","item":"eel","qty":2,"reward":64},
		{"client":"铸锅匠","item":"ore","qty":2,"reward":57},
		{"client":"电台修理师","item":"chip","qty":1,"reward":88}
	]

func offer_quest() -> bool:
	if not s.quest.is_empty():
		return false
	var pool:=_customer_orders()
	var done:=Records.deliveries(s)
	# Keep the original opening order before requesting deeper supplies.
	var completed:=int(s.stats.get("quests",0))
	var size:=5+dlc.contracts.size() if completed==0 else pool.size()
	var i:int=posmod(int(s.seed_id)+s.day*5+completed,size)
	# Exhaust available first deliveries before repeating paid work.
	for offset in pool.size():
		var order:Dictionary=pool[(i+offset)%pool.size()]
		if done.has(Records.order_key(order)):continue
		i=(i+offset)%pool.size()
		break
	s.quest = pool[i].duplicate()
	s.new_quest = true
	log_line("收到委托 · "+quest_text())
	return true

func quest_text() -> String:
	if s.quest.is_empty():
		return "暂无委托"
	return "交付 %d 份%s · 赏金 %d 星币" % [s.quest.qty,item_name(s.quest.item),s.quest.reward]

func deliver() -> bool:
	if s.quest.is_empty() or not s.quest.get("qty") is int or int(s.quest.qty) <= 0 or not pay({s.quest.item:s.quest.qty}):
		return false
	var fee: int = s.quest.reward
	s.credits+=fee
	s.rep = mini(100,s.rep+3)
	log_line("完成%s的委托，收到 %d 星币。" % [s.quest.client,fee])
	var done:=Records.deliveries(s)
	var key:=Records.order_key(s.quest)
	if not done.has(key):done[key]=s.total_days
	s.quest = {}
	s.new_quest = false
	inc("quests")
	achieve("quest")
	refresh_collection()
	return _done("委托已交付   +%d 星币   +3 口碑" % fee,"cash")

func _done(text: String, sound: String="buy") -> bool:
	notice(text)
	Sound.fx(sound)
	save_game()
	return true

func upgrade_cost(id: String) -> Dictionary:
	if id in Arsenal.COSTS:return Arsenal.cost(s,id)
	var costs: Array = []
	var index: int = 0
	if id in Catalog.GEAR:
		costs = Catalog.GEAR[id][2]
		index = s.gear[id]-1
	elif id in Catalog.SHOP:
		costs = Catalog.SHOP[id][2]
		index = s.shop[id]
		if id=="hangar" and index==1 and s.get("loaned_hangar",false):
			# The portable slip belongs to the polar ship. Purchasing a
			# two-bay permanent hangar buys its fixed foundation as well.
			var full:Dictionary=costs[1].duplicate()
			for k in costs[0]:full[k]=int(full.get(k,0))+int(costs[0][k])
			return full
	if index>=costs.size():return {}
	if id in Catalog.GEAR:return preload("res://game/world/assay.gd").price(s,costs[index],mini(index,2))
	return costs[index]

func max_gear_level(id: String) -> int:
	if id in Catalog.GEAR:
		return (Catalog.GEAR[id][2] as Array).size() + 1
	if id in Arsenal.COSTS:
		return (Arsenal.COSTS[id] as Array).size()
	if id in Catalog.SHOP:
		return (Catalog.SHOP[id][2] as Array).size()
	return 4

func dish_cooked_count(dish_id: String) -> int:
	return int(s.get("dish_cooked", {}).get(dish_id, 0))


func dish_level(dish_id: String) -> int:
	var n := dish_cooked_count(dish_id)
	var lv := 1
	for i in Catalog.DISH_MASTERY_THRESHOLDS.size():
		if n >= int(Catalog.DISH_MASTERY_THRESHOLDS[i]):
			lv = i + 1
	return lv


func dish_mastery_mult(dish_id: String) -> float:
	if dish_id == "bread":
		return 1.0
	var idx := clampi(dish_level(dish_id) - 1, 0, Catalog.DISH_MASTERY_MULT.size() - 1)
	return float(Catalog.DISH_MASTERY_MULT[idx])


func record_dish_cooked(dish_id: String) -> bool:
	if not Catalog.RECIPES.has(dish_id):
		return false
	var prev_lv := dish_level(dish_id)
	var store: Dictionary = s.get_or_add("dish_cooked", {})
	store[dish_id] = int(store.get(dish_id, 0)) + 1
	var next_lv := dish_level(dish_id)
	if dish_id != "bread" and next_lv > prev_lv:
		var msg := L10n.t("菜品熟练度提升") + " · %s Lv%d" % [L10n.t(item_name(dish_id)), next_lv]
		log_line(msg)
		notice(msg)
		return true
	return false


func story_quest_done(qid: String) -> bool:
	return s.get("story_quests", {}).has(qid)


func complete_story_quest(qid: String) -> bool:
	if not Catalog.STORY_QUESTS.has(qid):
		return false
	var store: Dictionary = s.get_or_add("story_quests", {})
	if store.has(qid):
		return true
	var spec: Dictionary = Catalog.STORY_QUESTS[qid]
	store[qid] = int(s.get("day", 1))
	var reward := int(spec.get("reward_credits", 0))
	if reward > 0:
		give("credits", reward)
	s.rep = mini(100, int(s.rep) + 3)
	inc("quests")
	achieve("quest")
	var msg := "%s · +%d %s" % [L10n.t(str(spec.title)), reward, L10n.t("星币")]
	log_line(L10n.t("主线委托完成") + " · " + L10n.t(str(spec.title)))
	refresh_collection()
	return _done(msg, "upgrade")


func deliver_story_quest(qid: String) -> bool:
	if s.phase != "base" or not Catalog.STORY_QUESTS.has(qid):
		return false
	if story_quest_done(qid):
		return false
	if Demo.is_quest_locked(qid):
		notice(L10n.t("试玩版暂未开放更深层主线委托（正式版解锁）"))
		Sound.fx("deny")
		return false
	var spec: Dictionary = Catalog.STORY_QUESTS[qid]
	var order_idx := Commissions.STORY_ORDER.find(qid)
	if order_idx > 0:
		var prev_id: String = Commissions.STORY_ORDER[order_idx - 1]
		var prev_spec: Dictionary = Catalog.STORY_QUESTS.get(prev_id, {})
		var prev_gear := str(prev_spec.get("gear", ""))
		var prev_lv := int(prev_spec.get("target_level", 0))
		var cur_rope := int(s.get("gear", {}).get("rope", 1))
		var cur_bit := preload("res://game/core/outfit.gd").level(s, "bit")
		var prev_ok := story_quest_done(prev_id) or (prev_lv > 0 and prev_gear == "rope" and cur_rope >= prev_lv) or (prev_lv > 0 and prev_gear == "bit" and cur_bit >= prev_lv)
		if not prev_ok:
			notice(L10n.t("需先完成前置主线委托"))
			Sound.fx("deny")
			return false
	var deepest_m := depth_meters(int(s.get("stats", {}).get("deepest", 0)))
	if deepest_m < int(spec.get("min_depth_m", 0)):
		notice(L10n.t("探索深度尚未达到要求"))
		Sound.fx("deny")
		return false
	var stratum_id := int(spec.get("stratum", 1))
	var min_explore := int(spec.get("min_explore_pct", 0))
	if min_explore > 0 and Strata.stratum_pct(s, stratum_id) < min_explore:
		notice(L10n.t("该地层探索度尚未达到要求"))
		Sound.fx("deny")
		return false
	var req_disc := str(spec.get("requires_discovery", ""))
	if not req_disc.is_empty():
		var disc_ok: bool = bool(s.get("boss_dead", false)) if req_disc == "boss" else s.get("discoveries", {}).has(req_disc)
		if not disc_ok:
			if req_disc == "harvest/antitoxin":
				notice(L10n.t("需先采集毒沼琥珀"))
			elif req_disc == "boss":
				notice(L10n.t("需先击败古门守卫"))
			else:
				notice(L10n.t("前置探索尚未完成"))
			Sound.fx("deny")
			return false
	var req_repaired := int(spec.get("requires_repaired", 0))
	if req_repaired > 0 and int(s.get("repaired", 0)) < req_repaired and not bool(s.get("boss_dead", false)):
		notice(L10n.t("需先击败古门守卫或完成飞船修复"))
		Sound.fx("deny")
		return false
	var bill: Dictionary = spec.get("cost", {})
	if not bill.is_empty() and not pay(bill):
		notice(L10n.t("委托样本不足"))
		Sound.fx("deny")
		return false
	var ok := complete_story_quest(qid)
	if ok:
		var cid := str(spec.get("comic", ""))
		if not cid.is_empty() and cid not in s.get("comics_seen", []):
			s["pending_comic"] = cid
		if qid == Demo.CAPSTONE_QUEST:
			Demo.queue_finale_if_ready(s)
		save_game()
	return ok


func upgrade_lock_reason(id: String) -> String:
	if id == "rope" and Demo.is_rope_capped(int(s.get("gear", {}).get("rope", 1))):
		return L10n.t("试玩版牵引绳已达 3 级上限（正式版解锁更深层）")
	if id != "rope" or str(s.get("mode", "")) != "story" or not s.get("world", {}).has("continent"):
		return ""
	var lv := int(s.get("gear", {}).get("rope", 1))
	if lv == 1 and not story_quest_done("story_rope_lv2"):
		return L10n.t("需先完成主线委托「老友的信号样本」")
	if lv == 2 and not story_quest_done("story_rope_lv3"):
		return L10n.t("需先完成主线委托「中层中继校准」")
	if lv == 3 and not story_quest_done("story_rope_lv4"):
		return L10n.t("需先完成主线委托「深渊核心信标」")
	if lv == 4 and not story_quest_done("story_s4_sanctum"):
		return L10n.t("需先完成主线委托「古械圣殿密匙」")
	return ""


func can_upgrade(id: String) -> bool:
	if id in Arsenal.COSTS and s.phase != "base":
		return false
	if not upgrade_lock_reason(id).is_empty():
		return false
	var cost := upgrade_cost(id)
	return not cost.is_empty() and has(cost)


func upgrade(id: String) -> bool:
	if id in Arsenal.COSTS and s.phase!="base":return false
	var lock_msg := upgrade_lock_reason(id)
	if not lock_msg.is_empty():
		notice(lock_msg)
		Sound.fx("deny")
		return false
	var cost := upgrade_cost(id)
	if cost.is_empty() or not pay(cost):
		return false
	if id in Catalog.GEAR or id in Arsenal.COSTS:
		var max_lv := max_gear_level(id)
		if Arsenal.level(s, id) >= max_lv:
			return false
		s.gear[id]=Arsenal.level(s,id)+1
		if s.gear[id]==1:
			inc("upgrades")
			log_line("武装制成 · "+item_name(id))
			return _done(item_name(id)+"已制成","upgrade")
		if s.gear[id]>=max_lv:
			achieve("artisan")
	else:
		s.shop[id]+=1
		if id=="hangar":s.loaned_hangar=false
	inc("upgrades")
	log_line("改装完成 · "+item_name(id))
	return _done(item_name(id)+"已升级","upgrade")

func buy_ammo(id: String) -> bool:
	if s.phase!="base":return false
	var bill:=Arsenal.Magazines.quote(s,id)
	if bill.is_empty() or not pay({"credits":bill.price}):return false
	var qty:=Arsenal.Magazines.grant(s,id,bill.qty)
	return _done("%s   +%d"%[Arsenal.Magazines.FEEDS[id].name,qty])

func buy_supply(id: String) -> bool:
	if s.phase!="base" or not id in Catalog.SUPPLIES or s.consumables[id]>=9 or not pay({"credits":Catalog.SUPPLIES[id][1]}):
		return false
	s.consumables[id]+=1
	return _done("%s   ×%d" % [item_name(id),s.consumables[id]])

func trade(id: String, buying: bool, amount: int=1) -> bool:
	if s.phase!="base" or buying:
		return false
	if not id in Catalog.ITEMS or amount<1 or amount>999:
		return false
	var price: int = Catalog.ITEMS[id][3]
	if price<=0 or not pay({id:amount}):
		return false
	give("credits",amount*price)
	return _done("售出 %s ×%d" % [item_name(id),amount],"cash")

func repair() -> bool:
	if s.phase!="base" or s.repaired>=3 or s.mode!="story":
		return false
	var work: Array = repair_job(s.repaired)
	if not pay(work[2]):
		return false
	s.repaired+=1
	log_line("船坞维修  "+work[0])
	Steam.mark_timeline_event(L10n.t("船体修复"), str(work[0]), "steam_star", 65)
	return _done(work[0]+"完成","upgrade")

func make_fuel(source: String="yeast") -> bool:
	if s.phase!="base" or s.fuel>=s.max_fuel:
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
	add = mini(add,s.max_fuel-s.fuel)
	s.fuel+=add
	return _done("注入燃料   +%d" % add,"upgrade")

func launch_site() -> Dictionary:
	return {"seed_id":ship_seed(),"biome":s.biome,"pan":ship_x()*20.0,"dusk":(1.0 if s.evening else 0.0),
		"hangar":s.shop.hangar,"stove":s.shop.stove,"seats":s.base_seats+s.shop.seats}

func can_leave() -> bool:
	return s.fuel>=minimum_fuel() and s.repaired==3 and (s.mode=="endless" or (Districts.home_clear(s) and s.clues>=3 and not Districts.needs_route(s)))

func sale_value() -> int:
	var price := 10*mini(12,s.day-s.opened_day)+maxi(0,s.rep-10)
	for id in s.shop:
		for i in range(s.shop[id]):
			if id=="hangar" and i==0 and s.get("loaned_hangar",false):
				continue
			price += floori(Catalog.SHOP[id][2][i].credits*0.55)
	return price

func prepare_routes() -> void:
	if s.solar.is_empty() or s.routes.size()!=Nav.ORBITS:
		Nav.setup(s,_planet_title)
	if s.flight.is_empty():
		Nav.reset_ship(s)

func launch() -> bool:
	if Demo.is_demo():
		notice(L10n.t("星海多星球航行将于正式版开放，感谢游玩试玩版！"))
		Demo.mark_finale_seen(s)
		save_game()
		menu_requested.emit("demo_finale")
		return false
	if s.phase!="base" or not can_leave():
		return false
	if s.mode=="story":
		s.prepaid=3
		s.fuel-=3
		s.story_complete=true
		story_cleared=true
		save_settings()
		log_line("古门之火再次点亮%s。我们自由了。"%s.ship_name)
		achieve("departure")
		Steam.mark_timeline_event(L10n.t("重燃启航"), s.ship_name, "steam_star", 90)
	prepare_routes()
	go("ending")
	return true

func finish_takeoff() -> void:
	if s.phase=="ending":
		go("credits" if s.mode=="story" else "space")

func finish_credits() -> void:
	if s.phase=="credits":
		s.mode="endless"
		story_cleared=true
		save_settings()
		refresh_collection()
		go("space")

func fly_to(index: int) -> bool:
	if not Nav.start(s,index):
		return false
	RouteEvent.depart(s,index)
	Sound.fx("launch" if index==Nav.GATE else "thruster")
	save_game()
	return true

func advance_flight(dt: float) -> bool:
	if not Nav.advance(s,dt,_planet_title):
		return false
	RouteEvent.arrive(s)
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
	RouteEvent.leave(s)
	Nav.remember(s)
	s.credits+=sale
	log_line("转让本地餐厅，入账 %d 星币。降落在%s。" % [sale,route.planet])
	for id in s.shop:
		s.shop[id]=0
	s.loaned_hangar=false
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
	var legacy:bool=not s.world.has("continent")
	Nav.arrive(s,index)
	if first and not legacy:
		s.world.continent=Routes.chart(false)
		s.world.continent.relief=s.seed_id
	if s.world.has("continent") and not s.world.has("atlas"):Districts.start(s,false,first)
	Journey.migrate(s)
	_prepare_biomes()
	s.climate=int(route.get("climate",Records.travel_climate(s.seed_id,s.biome)))
	if first:
		s.warden=Records.next_guardian(s)
		s.routes[index].warden=s.warden
	s.charted[s.warden]=true
	Records.hull_info(s,s.hull)
	s.contracts=[]
	s.harvest={}
	if first:
		give(route.gift,route.qty)
		log_line("新星球，新招牌。港口送来了%s。" % item_name(route.gift))
	else:
		log_line("回到熟悉的星球，店面要从头经营。")
	if s.visited>=3:
		achieve("traveler")
	refresh_collection()
	go("landing")
	return true

# Carry forward an existing M1 voyage on first read. All writes use the
# new directory, so the older executable can still open its originals.
func _import_prior()->void:
	if test_mode or OS.has_feature("web") or not OS.get_user_data_dir().ends_with("AbyssalKitchenTides"):
		return
	var path:=OS.get_user_data_dir().get_base_dir().path_join("AbyssalKitchen")
	if not DirAccess.dir_exists_absolute(path):
		return
	storage.previous=path
	# Never grant a story ship based on a fresh endless save.
	for i in range(1,4):
		var old:Dictionary=storage.load_slot(i)
		if old.get("story_complete",false) and old.get("mode","")=="endless" and old.achievements.has("departure"):
			fleet["F05"]=true

func minimum_fuel()->int:
	return 3+int((int(s.burn_debt)+int(s.burn_rate)*3)/100)

func owned(index:int)->bool:
	if Demo.is_demo():
		return index == 0
	return index>=0 and index<5 and fleet.has("F%02d"%(index+1))

func switch_ship(index:int)->bool:
	if s.phase!="base" or not owned(index) or index==s.hull:
		return false
	if s.fuel>Records.gear_of(index).fuel:
		notice("目标油箱容不下现有燃料")
		return false
	Records.hull_info(s,index)
	refresh_collection()
	return _done(s.ship_name+"  ·  接管停泊位","servo")

func install_guard()->bool:
	if s.phase!="base" or s.protected_sky:
		return false
	var sky:Dictionary=Records.db().skies[s.climate]
	if not pay({"credits":int(sky.cost)}):
		notice("防护装置还缺 %d 星币"%(int(sky.cost)-s.credits))
		return false
	s.guards[str(s.climate)]=true
	Records.hull_info(s,s.hull)
	Records.award(s,sky.moduleId)
	refresh_collection()
	return _done(sky.module+"  ·  通电","upgrade")

func _migrate_medals()->void:
	Records.migrate_surveys(s)
	var done:=Records.deliveries(s)
	# Older saves only have a running count and a short, human-readable
	# history. Recover unambiguous receipts, never infer a set from a sum.
	if s.stats.get("quests",0)>0:
		var receipts:={}
		for order in _customer_orders():
			var line:="完成%s的委托，收到 %d 星币。"%[order.client,order.reward]
			if receipts.has(line):receipts[line]=""
			else:receipts[line]=Records.order_key(order)
		for entry in s.log:
			if not entry is Dictionary:continue
			var key:String=receipts.get(entry.get("text",""),"")
			if not key.is_empty() and not done.has(key):done[key]=entry.get("day",1)
	s.book.verified_medals=true

func refresh_collection()->void:
	if not s.has("book"):return
	var migrating:bool=not s.book.has("verified_medals")
	if migrating:_migrate_medals()
	var ok:=Records.unlocks(s)
	for i in ok.size():
		var id:="F%02d"%(i+1)
		if ok[i] and not fleet.has(id):
			fleet[id]=true
			log_line("船坞收到了%s的航行许可。"%Records.gear_of(i).name)
			notice("飞船解锁  ·  "+Records.gear_of(i).name)
			save_settings()
		if fleet.has(id):s.book.fleet[id]=true
	var results:=Records.profiles(s)
	for m in Records.db().medals:
		if migrating and m.id in ["M095","M096"] and s.book.earned.has(m.id) and results[m.id]<m.count:
			if not s.book.has("legacy_medals"):s.book.legacy_medals={}
			s.book.legacy_medals[m.id]=s.book.earned[m.id]
			s.book.earned.erase(m.id)
			var message:="旧勋章「%s」留作纪念，按%s重新计数。"%[m.name,"实际采样" if m.id=="M095" else "不同交付"]
			log_line(message)
			notice(message)
		if results[m.id]>=m.count and not s.book.earned.has(m.id):
			s.book.earned[m.id]=s.total_days
			log_line("点亮勋章「%s」"%m.name)
			Sound.fx("achievement")

func record_ruin(id:String)->void:
	var entry:=Records.row(id)
	if entry.is_empty():return
	if Records.award(s,id):
		Records.award(s,entry.artifactId)
		log_line("在%s找到%s。"%[entry.name,entry.artifact])
		for task in Records.db().jobs:
			if task.type=="访古" and task.target==id and Records.award(s,task.id):
				give("credits",int(task.credit))
				log_line("%s付了 %d 星币的勘查费。"%[task.client,task.credit])
				break
		Strata.refresh_state(s)
		refresh_collection()

func record_beast(kind:String)->void:
	if kind=="boss":
		var boss:=Records.row(s.get("warden","B014"))
		if boss.is_empty():return
		for id in [boss.id,boss.relicId,boss.decorId]:Records.award(s,id)
		log_line("击败%s，回收%s。"%[boss.name,boss.relic])
		refresh_collection()
		return
	var id:String={"mole":"C015","crab":"C008","bat":"C013","slime":"C052","golem":"C149"}.get(kind,"")
	if not id.is_empty():Records.award(s,id)

func observe(id:String)->void:
	if id.begins_with("C") and Records.award(s,id):
		log_line("记录了%s。"%item_name_or_species(id))
		refresh_collection()

func item_name_or_species(id:String)->String:
	return str(Records.row(id).get("name",item_name(id)))

func process_sample(id:String)->bool:
	var c:=Records.row(id)
	if s.phase!="base" or not id.begins_with("C") or c.is_empty():
		return false
	if c.type!="料理" and count(c.outId)>0:
		return false
	var local:bool=c.type=="料理" and local_food_count(c.rawId)>0
	if not pay({c.rawId:1,"credits":int(c.cost)}):
		return false
	if count(c.rawId)==0:s.harvest.erase(c.rawId)
	give(c.outId)
	if local:
		var supplies:Dictionary=s.world.landing_catch.food
		supplies[c.outId]=int(supplies.get(c.outId,0))+1
	log_line("%s制成%s。"%[c.item,c.use])
	refresh_collection()
	return _done(c.use+"  × 1","cash")

func claim_job(id:String)->bool:
	var task:=Records.row(id)
	if s.phase!="base" or not id.begins_with("Q") or task.is_empty() or s.book.seen.has(id) or task.type=="访古":return false
	var item:String=task.target
	if task.type=="考察":
		if not s.book.seen.has(item):return false
		item=Records.row(item).rawId
	if not pay({item:int(task.qty)}):return false
	Records.award(s,id)
	give("credits",int(task.credit))
	s.rep=mini(s.rep+1,100)
	refresh_collection()
	log_line("%s收货，付了%d星币。"%[task.client,task.credit])
	return _done("委托完成  ·  +%d 星币"%task.credit,"cash")

func field_offer(exclude_ids:Array=[])->Dictionary:
	# Pick crafted fresh garnishes (P***) first, then crafted stocked garnishes,
	# then raw fresh/stocked wild ingredients (D*** kind=="食材") so wild harvest
	# ingredients are actually cooked and consumed during restaurant service.
	var winner:Dictionary={}
	var best:=-1
	var regional_item:String=Forage.native(s).get("item","")
	for k in s.field_stock:
		if int(s.field_stock[k])<=0 or k in exclude_ids:continue
		if k.begins_with("P"):
			var dish:=Records.row(k)
			if dish.get("kind","")!="料理":continue
			var priority:=3 if local_food_count(k)>0 else 2
			if priority>best or (priority==best and float(dish.sell)>float(winner.get("sell",0))):
				winner=dish
				best=priority
		elif k.begins_with("D"):
			if k in ["D021","D038","D079"]:continue
			var raw:=Records.row(k)
			if raw.get("kind","")!="食材" or int(raw.get("sell",0))<=0:continue
			var priority:=1 if local_food_count(k)>0 else 0
			if priority>best or (priority==best and float(raw.sell)>float(winner.get("sell",0))):
				winner=raw
				best=priority
	return winner

func display_item(id:String)->bool:
	if s.phase!="base" or not s.book.seen.has(id):return false
	var item:=Records.row(id)
	if not item.get("kind","") in ["部件","外观","文物","陈列品","首领遗物"]:
		return false
	s.exhibit="" if s.exhibit==id else id
	save_game()
	return true


# The field guide is usable on the surface before its cave has been mounted.
func _prepare_biomes()->void:
	var layout:Dictionary=s.world.get("continent",{})
	var story:bool=layout.get("story",false)
	var size:=preload("res://game/world/caverns.gd").dimensions(cave_seed(),story) if not layout.is_empty() else Vector2i(97,80)
	preload("res://game/world/habitats.gd").configure(cave_seed(),size.x,size.y,story,layout.get("routes",0))

func depth_meters(tile_depth: int) -> int:
	return tile_depth * (5 if s.world.has("continent") else 1)

func gate_depth()->int:
	if not s.world.has("continent"):return 44
	return preload("res://game/world/caverns.gd").dimensions(cave_seed(),s.world.continent.story).y-24

func rope_range(level:int)->int:
	var idx := clampi(level - 1, 0, 4)
	return [130,240,370,560,760][idx] if s.world.has("continent") else Catalog.ATTRS.rope[idx]

const PARTS:={26:"servo",58:"gyro",92:"igniter"}
const BOUNTIES:={26:"镜钳岩蟹  ·  西 36，深 320 m",58:"逐金鼹王  ·  东 52，深 760 m",92:"焚脉傀儡  ·  西 72，深 1240 m"}

func elite_loot(depth:int)->void:
	if not PARTS.has(depth) or not s.world.has("continent"):return
	var id:String=PARTS[depth]
	give("carapace")
	var first:bool=s.mode=="story" and count(id)==0 and s.repaired<=PARTS.keys().find(depth)
	if first:
		give(id)
		log_line("打捞到"+item_name(id)+"，已送至船坞。")
	notice("首领甲核 +1"+("    "+item_name(id)+" +1" if first else ""))

func repair_job(stage:int)->Array:
	var job:Array=Catalog.REPAIRS[stage].duplicate(true)
	if s.world.has("continent") and s.mode=="story":
		var depth:int=[26,58,92][stage]
		job[2][PARTS[depth]]=1
		job[2].carapace=1
		job[1]=bounty(depth)+"\n"+["密封供氧 +35 秒","导航校准 · 钻速 +15%","点燃引擎"][stage]+"\n首领甲核与钻头共用，次日可再战。"
		if s.world.get("journey",false) and Commissions.wreck_part(s,Journey.HUNTS[stage])!="":
			job[1]+="\n也可在着陆坡追猎"+["裂角牦王","月潮伞母","双秒蝶后"][stage]+"，在委托中选物资。"
	return job
