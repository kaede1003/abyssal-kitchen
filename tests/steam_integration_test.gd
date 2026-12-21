extends Node
## End-to-end verification of the Steamworks SDK v1.65 GDExtension bridge,
## Steam autoload lifecycle, achievements, stats, progress toasts, Steam Cloud
## validated sync, Rich Presence, Timeline markers, Overlay pause, and language mapping.

const Catalog = preload("res://game/core/catalog.gd")
const Storage = preload("res://game/core/storage.gd")


class MockSteamBridge extends RefCounted:
	var library_loaded := true
	var init_ok := true
	var restart_needed := false
	var overlay_enabled := true
	var cloud_enabled := true
	var game_language := "japanese"
	var ui_language := "english"
	var app_id := 480
	var build_id := 20261221
	var steam_id := "76561198000000001"
	var persona_name := "AbyssalChef"

	var restart_checks: Array = []
	var init_calls: Array = []
	var shutdown_count := 0
	var unlocked_achievements: Dictionary = {}
	var progress_calls: Array = []
	var stats: Dictionary = {}
	var store_stats_count := 0
	var rich_presence: Dictionary = {}
	var timeline_mode := 0
	var timeline_tooltip := ""
	var timeline_events: Array = []
	var overlay_calls: Array = []
	var cloud_files: Dictionary = {}
	var cloud_timestamps: Dictionary = {}
	var dlc_owned: Dictionary = {}
	var pending_events: Array = []
	var notif_position := -1

	func get_sdk_version() -> String:
		return "1.65"

	func is_library_loaded() -> bool:
		return library_loaded

	func restart_app_if_necessary(aid: int) -> bool:
		restart_checks.append(aid)
		return restart_needed

	func init_steam(aid: int) -> String:
		init_calls.append(aid)
		if init_ok:
			app_id = aid
			return JSON.stringify({"ok": true, "app_id": aid})
		return JSON.stringify({"ok": false, "error": "Mock offline"})

	func shutdown_steam() -> void:
		shutdown_count += 1

	func poll_callbacks() -> String:
		var out := pending_events.duplicate(true)
		pending_events.clear()
		return JSON.stringify(out)

	func get_app_id() -> int:
		return app_id

	func get_app_build_id() -> int:
		return build_id

	func get_steam_id() -> String:
		return steam_id

	func get_persona_name() -> String:
		return persona_name

	func get_current_game_language() -> String:
		return game_language

	func get_steam_ui_language() -> String:
		return ui_language

	func set_overlay_notification_position(pos: int) -> void:
		notif_position = pos

	func set_achievement(api_name: String) -> bool:
		unlocked_achievements[api_name] = true
		return true

	func indicate_achievement_progress(api_name: String, cur: int, mx: int) -> bool:
		progress_calls.append({"api": api_name, "cur": cur, "max": mx})
		return true

	func set_stat_int(api_name: String, value: int) -> bool:
		stats[api_name] = value
		return true

	func store_stats() -> bool:
		store_stats_count += 1
		return true

	func set_rich_presence(k: String, v: String) -> bool:
		rich_presence[k] = v
		return true

	func clear_rich_presence() -> void:
		rich_presence.clear()

	func timeline_set_game_mode(mode: int) -> void:
		timeline_mode = mode

	func timeline_set_tooltip(text: String) -> void:
		timeline_tooltip = text

	func timeline_add_event(title: String, desc: String, icon: String, priority: int) -> void:
		timeline_events.append({"title": title, "desc": desc, "icon": icon, "priority": priority})

	func is_cloud_enabled() -> bool:
		return cloud_enabled

	func cloud_file_exists(name: String) -> bool:
		return cloud_files.has(name)

	func cloud_file_timestamp(name: String) -> int:
		return int(cloud_timestamps.get(name, 0))

	func cloud_file_write_base64(name: String, b64: String) -> bool:
		cloud_files[name] = b64
		cloud_timestamps[name] = int(Time.get_unix_time_from_system())
		return true

	func cloud_file_read_base64(name: String) -> String:
		return str(cloud_files.get(name, ""))

	func cloud_file_delete(name: String) -> bool:
		cloud_files.erase(name)
		cloud_timestamps.erase(name)
		return true

	func is_dlc_installed(dlc_id: int) -> bool:
		return bool(dlc_owned.get(dlc_id, false))

	func is_overlay_enabled() -> bool:
		return overlay_enabled

	func activate_overlay(dialog: String) -> void:
		overlay_calls.append(dialog)

	func activate_overlay_store(aid: int) -> void:
		overlay_calls.append("store:%d" % aid)

	func trigger_screenshot() -> void:
		overlay_calls.append("screenshot")


var failures: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		push_error("FAIL: " + msg)


func _ready() -> void:
	_test_native_extension()
	_test_config_completeness()
	_test_language_mapping()
	_test_mock_lifecycle_and_achievements()
	_test_shipping_restart_gate()
	_test_cloud_validated_sync()
	_test_i18n_steam_table()

	if failures.is_empty():
		print("PASS steam_integration_test · all assertions verified (SDK v1.65 native + mock)")
		get_tree().quit(0)
	else:
		print("FAIL steam_integration_test · %d failures" % failures.size())
		get_tree().quit(1)


func _test_native_extension() -> void:
	_check(ClassDB.class_exists(&"AbyssalSteamBridge"), "AbyssalSteamBridge GDExtension class must be registered")
	var native_bridge: Object = ClassDB.instantiate(&"AbyssalSteamBridge")
	_check(native_bridge != null, "AbyssalSteamBridge must instantiate cleanly")
	if native_bridge != null:
		_check(str(native_bridge.call("get_sdk_version")) == "1.65", "Native bridge SDK version must be 1.65")
		_check(bool(native_bridge.call("is_library_loaded")), "Native bridge must dynamically load Valve steam_api library")
		_check(not bool(native_bridge.call("is_initialized")), "Native bridge starts uninitialized")
		# Verify real SteamAPI_InitFlat gracefully reports failure without Steam client running.
		var res: Variant = JSON.parse_string(str(native_bridge.call("init_steam", 0)))
		_check(res is Dictionary and not bool(res.get("ok", true)), "init_steam without Steam client must fail gracefully")
		native_bridge.call("shutdown_steam")

	# Default repo config must leave app_id empty and build_mode == dev.
	Steam.load_config()
	_check(str(Steam.config.get("app_id", "X")) == "", "Default steam_config.json app_id must be empty")
	_check(Steam.build_mode == "dev" and Steam.is_dev_build() and not Steam.is_shipping(), "Default build_mode must be dev")
	_check(Steam.configured_app_id == 0, "Empty app_id must resolve to 0 when SteamAppId env is unset")
	_check(not Steam.initialize(), "initialize() with empty app_id must return false cleanly")
	_check(Steam.status == "unconfigured", "Empty app_id status must be 'unconfigured'")
	_check(Steam.status_label() == L10n.t("Steam 待配置 App ID"), "Unconfigured status label must match")


func _test_config_completeness() -> void:
	var ach_map: Dictionary = Steam.config.get("achievements", {})
	_check(ach_map.size() == Catalog.REWARDS.size(),
		"steam_config.json must map all %d game achievements (got %d)" % [Catalog.REWARDS.size(), ach_map.size()])
	for local_id in Catalog.REWARDS:
		_check(ach_map.has(local_id) and str(ach_map[local_id]).begins_with("ACH_"),
			"Achievement %s must map to a Steam API name" % local_id)
	var stat_map: Dictionary = Steam.config.get("stats", {})
	for key in ["dives", "served", "earned", "deepest", "kills", "nights", "interventions"]:
		_check(stat_map.has(key) and str(stat_map[key]).begins_with("STAT_"),
			"Core stat %s must map to a Steam API name" % key)


func _test_language_mapping() -> void:
	var cases := {
		"schinese": "zh_CN",
		"tchinese": "zh_TW",
		"english": "en",
		"japanese": "ja",
		"koreana": "ko",
		"french": "fr",
		"german": "de",
		"spanish": "es",
		"latam": "es",
		"brazilian": "pt_BR",
		"portuguese": "pt_BR",
		"russian": "ru",
		"klingon": "",
	}
	for k in cases:
		_check(Steam.steam_language_to_locale(k) == cases[k], "Language map mismatch for %s" % k)


func _test_mock_lifecycle_and_achievements() -> void:
	var mock := MockSteamBridge.new()
	Steam.shutdown()
	Steam.attach_bridge_for_test(mock)
	Steam.build_mode = "dev"
	_check(Steam.initialize(480), "Steam.initialize(480) with mock bridge must succeed")
	_check(Steam.initialized and Steam.status == "connected", "Steam must report connected status")
	_check(mock.restart_checks.is_empty(), "Dev mode must NOT call restart_app_if_necessary")
	_check(Steam.app_id == 480 and Steam.persona_name == "AbyssalChef", "App ID and persona name must populate")
	_check(Steam.preferred_locale() == "ja", "preferred_locale() must translate Steam 'japanese' to 'ja'")

	# Overlay callback emission test.
	var overlay_events: Array = []
	var cb := func(active: bool): overlay_events.append(active)
	Steam.overlay_toggled.connect(cb)
	mock.pending_events.append({"type": "overlay", "active": true})
	Steam._process(0.016)
	mock.pending_events.append({"type": "overlay", "active": false})
	Steam._process(0.016)
	Steam.overlay_toggled.disconnect(cb)
	_check(overlay_events == [true, false], "Overlay callbacks must toggle active state and emit signal")

	# Exercise Game.achieve() for all 15 achievements and verify Steam sync.
	Game.test_mode = true
	Game.new_game("story", 1, 12345)
	for local_id in Catalog.REWARDS:
		Game.achieve(local_id)
		var api := Steam.achievement_api_name(local_id)
		_check(mock.unlocked_achievements.has(api), "Game.achieve(%s) must unlock %s" % [local_id, api])
	_check(mock.unlocked_achievements.size() == 15, "All 15 achievements must be unlocked")

	# Progress milestones (reset internal synced map for constellation to verify 25/50/75% tiers).
	var constellation_api := Steam.achievement_api_name("constellation")
	Steam._synced_achievements.erase(constellation_api)
	Steam._progress_milestones.erase(constellation_api)
	Steam.report_achievement_progress("constellation", 25, 100)
	Steam.report_achievement_progress("constellation", 30, 100)  # same 25% tier -> suppressed
	Steam.report_achievement_progress("constellation", 50, 100)
	Steam.report_achievement_progress("constellation", 75, 100)
	_check(mock.progress_calls.size() == 3, "Progress notifications must fire once per 25/50/75%% tier (got %d)" % mock.progress_calls.size())

	# Stats & Rich Presence & Timeline.
	Game.s.stats.dives = 12
	Game.s.stats.served = 88
	Game.s.stats.deepest = 142
	Game.s.stats.kills = 45
	Steam.sync_state_achievements_and_stats(Game.s, true)
	_check(mock.stats.get("STAT_DIVES", -1) == 12, "STAT_DIVES must sync")
	_check(mock.stats.get("STAT_DEEPEST_M", -1) == 142, "STAT_DEEPEST_M must sync")
	_check(mock.stats.get("STAT_KILLS", -1) == 45, "STAT_KILLS must sync")

	Steam.update_presence("dive", Game.s)
	_check(mock.rich_presence.get("steam_display", "") == "#Status_Dive", "Rich Presence token must update for dive")
	_check(mock.timeline_mode == Steam.TIMELINE_MODE_PLAYING, "Timeline mode must switch to PLAYING during dive")
	Steam.mark_timeline_event("Test Boss", "Warden", "steam_combat", 85)
	_check(mock.timeline_events.size() >= 1, "Timeline events must record")

	Steam.open_achievements_overlay()
	_check("Achievements" in mock.overlay_calls, "open_achievements_overlay must call activate_overlay('Achievements')")

	Steam.shutdown()
	_check(mock.shutdown_count == 1 and not Steam.initialized, "Steam.shutdown() must cleanly shut down")


func _test_shipping_restart_gate() -> void:
	var mock := MockSteamBridge.new()
	mock.restart_needed = true
	Steam.shutdown()
	Steam.attach_bridge_for_test(mock)
	var isolated: Node = load("res://game/core/steam.gd").new()
	isolated.load_config()
	isolated.build_mode = "shipping"
	isolated.attach_bridge_for_test(mock)
	var ok: bool = isolated.initialize(480)
	_check(not ok and isolated.status == "restarting", "Shipping mode must return false & set status=restarting when Steam requests relaunch")
	_check(mock.restart_checks == [480], "Shipping mode must call restart_app_if_necessary(app_id)")
	isolated.free()
	Steam.build_mode = "dev"


func _test_cloud_validated_sync() -> void:
	var mock := MockSteamBridge.new()
	Steam.shutdown()
	Steam.attach_bridge_for_test(mock)
	Steam.build_mode = "dev"
	_check(Steam.initialize(480), "Steam re-init for Cloud test must succeed")

	var tmp_dir := "user://steam_cloud_test_dir"
	var abs_dir := ProjectSettings.globalize_path(tmp_dir)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var orig_folder := Game.storage.folder
	Game.storage.folder = tmp_dir
	Game.test_mode = true
	Game.new_game("story", 54321, 2)
	Game.s.credits = 777
	Game.test_mode = false
	_check(Game.save_game(true), "Game.save_game() must write save and upload to Steam Cloud")
	Game.test_mode = true
	_check(mock.cloud_files.has("voyage-2.sav"), "Game.save_game() must upload voyage-2.sav to Steam Cloud")

	var local_path := Game.storage._path(2)
	var abs_local := ProjectSettings.globalize_path(local_path)
	var saved_bytes := FileAccess.get_file_as_bytes(abs_local)
	_check(Game.storage.validate_bytes(saved_bytes), "Storage.validate_bytes must accept genuine signed save bytes")
	_check(not Game.storage.validate_bytes("{\"bad\":true}".to_utf8_buffer()), "Storage.validate_bytes must reject forged/corrupt save bytes")

	# Remove local save and verify cloud_pull_if_newer restores it cleanly.
	DirAccess.remove_absolute(abs_local)
	_check(not FileAccess.file_exists(abs_local), "Local file removed before cloud pull")
	_check(Steam.cloud_pull_if_newer("voyage-2.sav", local_path, Game.storage.validate_bytes), "cloud_pull_if_newer must restore valid save")
	_check(FileAccess.file_exists(abs_local), "Restored local file must exist")

	# Tamper cloud file with invalid bytes and bump timestamp -> validator MUST reject and preserve local file!
	mock.cloud_files["voyage-2.sav"] = Marshalls.raw_to_base64("corrupted-bytes".to_utf8_buffer())
	mock.cloud_timestamps["voyage-2.sav"] = int(Time.get_unix_time_from_system()) + 3600
	_check(not Steam.cloud_pull_if_newer("voyage-2.sav", local_path, Game.storage.validate_bytes),
		"cloud_pull_if_newer must reject corrupted cloud bytes")
	_check(Game.storage.validate_bytes(FileAccess.get_file_as_bytes(abs_local)), "Valid local save must remain intact after rejecting bad cloud data")

	# Clean up temp test files and restore original folder.
	for fn in ["voyage-2.sav", "voyage-2.sav.bak", "voyage-2.sav.tmp", "voyage-3.sav", "voyage-3.sav.bak", "voyage-3.sav.tmp"]:
		var p := abs_dir.path_join(fn)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	DirAccess.remove_absolute(abs_dir)
	Game.storage.folder = orig_folder
	Steam.shutdown()


func _test_i18n_steam_table() -> void:
	var raw := FileAccess.get_file_as_string("res://game/i18n/steam.json")
	var table: Variant = JSON.parse_string(raw)
	_check(table is Dictionary and table.size() >= 12, "game/i18n/steam.json must contain all Steam UI keys")
	if table is Dictionary:
		for k in table:
			var row: Variant = table[k]
			_check(row is Array and row.size() == 9, "steam.json key %s must have 9 translations" % k)
			if row is Array:
				for item in row:
					_check(item is String and not str(item).strip_edges().is_empty(), "steam.json key %s has empty translation" % k)
