extends Node
## Steamworks SDK v1.65 integration autoload.
## Bridges AbyssalSteamBridge GDExtension for achievements, stats, Steam Cloud
## saves, Rich Presence, Overlay auto-pause, language detection, DLC checks,
## screenshots, and Steam Game Recording Timeline.
##
## Safe when app_id is empty, when Steam client is offline, or in headless/test runs.

signal overlay_toggled(active: bool)
signal stats_ready
signal steam_shutdown

const CONFIG_PATH := "res://game/steam/steam_config.json"
const BRIDGE_CLASS := &"AbyssalSteamBridge"
const STATS_FLUSH_INTERVAL := 2.5

const STEAM_LANG_MAP := {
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
}

const TIMELINE_MODE_PLAYING := 1
const TIMELINE_MODE_STAGING := 2
const TIMELINE_MODE_MENUS := 3
const TIMELINE_MODE_LOADING := 4

var config: Dictionary = {}
var bridge: Object = null
var build_mode := "dev"
var configured_app_id := 0
var status := "unconfigured"
var last_error := ""
var initialized := false
var overlay_active := false
var app_id := 0
var build_id := 0
var steam_id := ""
var persona_name := ""
var sdk_version := "1.65"

var _stats_dirty := false
var _stats_flush_timer := 0.0
var _synced_achievements: Dictionary = {}
var _synced_stats: Dictionary = {}
var _progress_milestones: Dictionary = {}
var _last_rp: Dictionary = {}
var _is_shutting_down := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_config()
	if _should_skip_auto_init():
		status = "headless_disabled"
		return
	initialize()


func _exit_tree() -> void:
	shutdown()


func _should_skip_auto_init() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	for arg in OS.get_cmdline_user_args():
		# DEV_REPLAY_BEGIN
		if arg.begins_with("--replay=") or arg == "--verify-replay" or arg == "--no-steam":
		# DEV_REPLAY_ELSE
		# if arg == "--no-steam":
		# DEV_REPLAY_END
			return true
	return false


func load_config(path := CONFIG_PATH) -> void:
	config = {}
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			config = parsed
	build_mode = str(config.get("build_mode", "dev"))
	configured_app_id = _resolve_app_id()


func _resolve_app_id() -> int:
	if build_mode == "demo":
		var demo_raw := str(config.get("demo_app_id", "")).strip_edges()
		if demo_raw.is_valid_int() and int(demo_raw) > 0:
			return int(demo_raw)
	var raw := str(config.get("app_id", "")).strip_edges()
	if raw.is_valid_int() and int(raw) > 0:
		return int(raw)
	var env_id := OS.get_environment("SteamAppId").strip_edges()
	if env_id.is_valid_int() and int(env_id) > 0:
		return int(env_id)
	# In dev builds only, allow dropping a local steam_appid.txt beside the exe for quick testing.
	if not is_store_build():
		var exe_dir := OS.get_executable_path().get_base_dir()
		for candidate in [exe_dir.path_join("steam_appid.txt"), "res://steam_appid.txt"]:
			if FileAccess.file_exists(candidate):
				var txt := FileAccess.get_file_as_string(candidate).strip_edges()
				if txt.is_valid_int() and int(txt) > 0:
					return int(txt)
	return 0


func full_store_app_id() -> int:
	var full_raw := str(config.get("full_app_id", "")).strip_edges()
	if full_raw.is_valid_int() and int(full_raw) > 0:
		return int(full_raw)
	var raw := str(config.get("app_id", "")).strip_edges()
	if raw.is_valid_int() and int(raw) > 0:
		return int(raw)
	return 0


func is_shipping() -> bool:
	return build_mode == "shipping"


func is_demo_build() -> bool:
	return build_mode == "demo"


func is_store_build() -> bool:
	return build_mode in ["shipping", "demo"]


func is_dev_build() -> bool:
	return not is_store_build()


func _ensure_bridge() -> bool:
	if is_instance_valid(bridge):
		return true
	if ClassDB.class_exists(BRIDGE_CLASS):
		bridge = ClassDB.instantiate(BRIDGE_CLASS)
		if is_instance_valid(bridge):
			sdk_version = str(bridge.call("get_sdk_version"))
			return true
	return false


func attach_bridge_for_test(custom_bridge: Object) -> void:
	bridge = custom_bridge
	if is_instance_valid(bridge) and bridge.has_method("get_sdk_version"):
		sdk_version = str(bridge.call("get_sdk_version"))


func initialize(override_app_id := -1) -> bool:
	if initialized:
		return true
	last_error = ""
	if override_app_id >= 0:
		configured_app_id = override_app_id
	else:
		configured_app_id = _resolve_app_id()

	if not _ensure_bridge():
		status = "no_extension"
		last_error = "AbyssalSteamBridge GDExtension not loaded"
		return false

	if not bool(bridge.call("is_library_loaded")):
		status = "no_library"
		last_error = "steam_api library not found"
		return false

	if configured_app_id <= 0:
		status = "unconfigured"
		last_error = "Steam App ID is not configured yet"
		return false

	if is_store_build() and bool(config.get("require_steam_restart_in_shipping", true)):
		if bool(bridge.call("restart_app_if_necessary", configured_app_id)):
			status = "restarting"
			if is_inside_tree():
				get_tree().quit(0)
			return false

	var raw_res := str(bridge.call("init_steam", configured_app_id))
	var parsed: Variant = JSON.parse_string(raw_res)
	if not (parsed is Dictionary) or not bool(parsed.get("ok", false)):
		status = "offline"
		last_error = str(parsed.get("error", "SteamAPI_InitFlat failed")) if parsed is Dictionary else raw_res
		return false

	initialized = true
	status = "connected"
	app_id = int(bridge.call("get_app_id"))
	if app_id <= 0:
		app_id = configured_app_id
	build_id = int(bridge.call("get_app_build_id"))
	steam_id = str(bridge.call("get_steam_id"))
	persona_name = str(bridge.call("get_persona_name"))

	var notif_pos := int(config.get("overlay_notification_position", 3))
	bridge.call("set_overlay_notification_position", notif_pos)
	update_presence("title", {})
	return true


func shutdown() -> void:
	if _is_shutting_down:
		return
	_is_shutting_down = true
	if initialized and is_instance_valid(bridge):
		if _stats_dirty:
			bridge.call("store_stats")
			_stats_dirty = false
		bridge.call("clear_rich_presence")
		bridge.call("shutdown_steam")
	initialized = false
	overlay_active = false
	_is_shutting_down = false


func _process(delta: float) -> void:
	if not initialized or not is_instance_valid(bridge):
		return
	var raw_events := str(bridge.call("poll_callbacks"))
	if raw_events.length() > 2:
		var events: Variant = JSON.parse_string(raw_events)
		if events is Array:
			for ev in events:
				if ev is Dictionary:
					_handle_callback(ev)
	if _stats_dirty:
		_stats_flush_timer += delta
		if _stats_flush_timer >= STATS_FLUSH_INTERVAL:
			flush_stats()


func _handle_callback(ev: Dictionary) -> void:
	match str(ev.get("type", "")):
		"overlay":
			var active := bool(ev.get("active", false))
			if overlay_active != active:
				overlay_active = active
				overlay_toggled.emit(active)
		"stats_received":
			if int(ev.get("result", 0)) == 1:
				stats_ready.emit()
		"shutdown":
			steam_shutdown.emit()


static func steam_language_to_locale(steam_lang: String) -> String:
	var key := steam_lang.strip_edges().to_lower()
	return str(STEAM_LANG_MAP.get(key, ""))


func preferred_locale() -> String:
	if not initialized or not is_instance_valid(bridge):
		return ""
	var game_lang := str(bridge.call("get_current_game_language"))
	var mapped := steam_language_to_locale(game_lang)
	if not mapped.is_empty():
		return mapped
	var ui_lang := str(bridge.call("get_steam_ui_language"))
	return steam_language_to_locale(ui_lang)


func achievement_api_name(local_id: String) -> String:
	var table: Dictionary = config.get("achievements", {})
	return str(table.get(local_id, ""))


func stat_api_name(local_key: String) -> String:
	var table: Dictionary = config.get("stats", {})
	return str(table.get(local_key, ""))


func unlock_achievement(local_id: String) -> bool:
	var api_name := achievement_api_name(local_id)
	if api_name.is_empty():
		return false
	if _synced_achievements.get(api_name, false):
		return true
	if not initialized or not is_instance_valid(bridge):
		return false
	if bool(bridge.call("set_achievement", api_name)):
		_synced_achievements[api_name] = true
		_stats_dirty = true
		flush_stats()
		mark_timeline_event(L10n.t("成就解锁"), local_id, "steam_achievement", 75)
		return true
	return false


func report_achievement_progress(local_id: String, current_val: int, max_val: int) -> void:
	if not initialized or not is_instance_valid(bridge) or max_val <= 0 or current_val <= 0 or current_val >= max_val:
		return
	var api_name := achievement_api_name(local_id)
	if api_name.is_empty() or _synced_achievements.get(api_name, false):
		return
	# Notify at 25% / 50% / 75% progress tiers to avoid spamming overlay notifications.
	var tier := int(floor((float(current_val) * 4.0) / float(max_val)))
	if tier <= 0 or tier <= int(_progress_milestones.get(api_name, 0)):
		return
	_progress_milestones[api_name] = tier
	bridge.call("indicate_achievement_progress", api_name, current_val, max_val)


func set_stat(local_key: String, value: int) -> bool:
	var api_name := stat_api_name(local_key)
	if api_name.is_empty() or not initialized or not is_instance_valid(bridge):
		return false
	if int(_synced_stats.get(api_name, -999999)) == value:
		return true
	if bool(bridge.call("set_stat_int", api_name, value)):
		_synced_stats[api_name] = value
		_stats_dirty = true
		return true
	return false


func flush_stats() -> bool:
	if not initialized or not is_instance_valid(bridge):
		return false
	_stats_flush_timer = 0.0
	if not _stats_dirty:
		return true
	if bool(bridge.call("store_stats")):
		_stats_dirty = false
		return true
	return false


func sync_state_achievements_and_stats(state: Dictionary, flush_now := false) -> void:
	if not initialized or not is_instance_valid(bridge) or state.is_empty():
		return
	var ach_map: Dictionary = state.get("achievements", {})
	for local_id in ach_map:
		var api_name := achievement_api_name(str(local_id))
		if api_name.is_empty() or _synced_achievements.get(api_name, false):
			continue
		if bool(bridge.call("set_achievement", api_name)):
			_synced_achievements[api_name] = true
			_stats_dirty = true
	var stats_map: Dictionary = state.get("stats", {})
	for local_key in config.get("stats", {}):
		if stats_map.has(local_key):
			set_stat(str(local_key), int(stats_map.get(local_key, 0)))
	if flush_now and _stats_dirty:
		flush_stats()


func update_presence(phase: String, state: Dictionary = {}) -> void:
	if not initialized or not is_instance_valid(bridge):
		return
	if not bool(config.get("enable_rich_presence", true)):
		return
	var token := "#Status_Title"
	var fallback := "主菜单"
	var mode := TIMELINE_MODE_MENUS
	var planet := str(state.get("planet", ""))
	var day := int(state.get("day", 1))
	var depth := int(state.get("stats", {}).get("deepest", 0))

	match phase:
		"title":
			token = "#Status_Title"
			fallback = "主菜单"
			mode = TIMELINE_MODE_MENUS
		"intro", "landing", "ending":
			token = "#Status_Story"
			fallback = "航行剧情"
			mode = TIMELINE_MODE_LOADING
		"credits":
			token = "#Status_Credits"
			fallback = "演职表"
			mode = TIMELINE_MODE_MENUS
		"base":
			token = "#Status_Base"
			fallback = "%s · 第 %d 天 · 地表营地" % [planet, day] if not planet.is_empty() else "地表营地"
			mode = TIMELINE_MODE_STAGING
		"dive":
			token = "#Status_Dive"
			fallback = "%s · 第 %d 天 · 深渊下潜" % [planet, day] if not planet.is_empty() else "深渊下潜"
			mode = TIMELINE_MODE_PLAYING
		"dinner":
			token = "#Status_Dinner"
			fallback = "%s · 第 %d 天 · 餐馆晚市" % [planet, day] if not planet.is_empty() else "餐馆晚市"
			mode = TIMELINE_MODE_PLAYING
		"space":
			token = "#Status_Space"
			fallback = "星图航行"
			mode = TIMELINE_MODE_STAGING

	var next_rp := {
		"steam_display": token,
		"status": fallback,
		"planet": planet,
		"day": str(day),
		"depth": str(depth),
	}
	if next_rp != _last_rp:
		_last_rp = next_rp
		for k in next_rp:
			bridge.call("set_rich_presence", str(k), str(next_rp[k]))
	if bool(config.get("enable_timeline", true)):
		bridge.call("timeline_set_game_mode", mode)
		bridge.call("timeline_set_tooltip", fallback)


func mark_timeline_event(title: String, desc := "", icon := "steam_marker", priority := 50) -> void:
	if not initialized or not is_instance_valid(bridge):
		return
	if not bool(config.get("enable_timeline", true)):
		return
	bridge.call("timeline_add_event", title, desc, icon, priority)


func cloud_available() -> bool:
	if not initialized or not is_instance_valid(bridge):
		return false
	if not bool(config.get("enable_cloud_saves", true)):
		return false
	return bool(bridge.call("is_cloud_enabled"))


func cloud_upload_file(cloud_name: String, local_path: String) -> bool:
	if not cloud_available() or not FileAccess.file_exists(local_path):
		return false
	var raw := FileAccess.get_file_as_bytes(local_path)
	if raw.is_empty():
		return false
	return bool(bridge.call("cloud_file_write_base64", cloud_name, Marshalls.raw_to_base64(raw)))


func cloud_delete_file(cloud_name: String) -> bool:
	if not cloud_available():
		return false
	return bool(bridge.call("cloud_file_delete", cloud_name))


func cloud_pull_if_newer(cloud_name: String, local_path: String, validator: Callable = Callable()) -> bool:
	if not cloud_available():
		return false
	if not bool(bridge.call("cloud_file_exists", cloud_name)):
		return false
	var cloud_ts := int(bridge.call("cloud_file_timestamp", cloud_name))
	var local_ts := int(FileAccess.get_modified_time(local_path)) if FileAccess.file_exists(local_path) else 0
	if FileAccess.file_exists(local_path) and local_ts >= cloud_ts and cloud_ts > 0:
		return false
	var b64 := str(bridge.call("cloud_file_read_base64", cloud_name))
	if b64.is_empty():
		return false
	var raw := Marshalls.base64_to_raw(b64)
	if raw.is_empty():
		return false
	if validator.is_valid() and not bool(validator.call(raw)):
		return false
	var abs_local := ProjectSettings.globalize_path(local_path)
	var abs_tmp := abs_local + ".cloudtmp"
	var f := FileAccess.open(abs_tmp, FileAccess.WRITE)
	if not f:
		return false
	f.store_buffer(raw)
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	if not ok:
		DirAccess.remove_absolute(abs_tmp)
		return false
	if FileAccess.file_exists(abs_local):
		DirAccess.remove_absolute(abs_local)
	return DirAccess.rename_absolute(abs_tmp, abs_local) == OK


func is_dlc_owned(pack_id: String) -> bool:
	var dlc_map: Dictionary = config.get("dlc_packs", {})
	if not dlc_map.has(pack_id):
		return true
	var dlc_id := int(dlc_map.get(pack_id, 0))
	if dlc_id <= 0 or not initialized or not is_instance_valid(bridge):
		return true
	return bool(bridge.call("is_dlc_installed", dlc_id))


func open_achievements_overlay() -> void:
	if initialized and is_instance_valid(bridge) and bool(bridge.call("is_overlay_enabled")):
		bridge.call("activate_overlay", "Achievements")


func open_store_page(target_app_id: int = 0) -> bool:
	var store_id := target_app_id if target_app_id > 0 else full_store_app_id()
	if initialized and is_instance_valid(bridge) and store_id > 0 and bool(bridge.call("is_overlay_enabled")):
		bridge.call("activate_overlay_store", store_id)
		return true
	var url := str(config.get("store_url", "")).strip_edges()
	if url.is_empty() and store_id > 0:
		url = "https://store.steampowered.com/app/%d" % store_id
	if not url.is_empty():
		return OS.shell_open(url) == OK
	return false


func trigger_screenshot() -> void:
	if initialized and is_instance_valid(bridge):
		bridge.call("trigger_screenshot")


func status_label() -> String:
	match status:
		"connected":
			return L10n.t("Steam 已连接 · %s") % persona_name if not persona_name.is_empty() else L10n.t("Steam 已连接")
		"unconfigured":
			return L10n.t("Steam 待配置 App ID")
		"offline":
			return L10n.t("Steam 离线模式")
		"no_library", "no_extension":
			return L10n.t("Steam 未加载")
		_:
			return L10n.t("Steam 未启用")
