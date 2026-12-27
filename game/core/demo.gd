extends RefCounted
## Central controller for Abyssal Kitchen Commercial Demo mode (S1 + S2, 0–700m).
## Zero impact on full-game builds when is_demo() is false.
## Saves remain 100% schema-compatible and share user://AbyssalKitchenTides so
## players keep every minute of progress when upgrading to the full game.

const Strata = preload("res://game/core/strata.gd")

const MAX_STRATUM := 2
const MAX_DEPTH_TILES := 140 # 700m (exact S2/S3 geological border at 5m/tile)
const MAX_DEPTH_METERS := 700
const MAX_BIT_LEVEL := 3     # Lv0..Lv3 (clamped to 700m); Lv4..Lv8 reserved for full game
const MAX_ROPE_LEVEL := 3    # Lv1..Lv3 unlocked through S1-S2 quests; Lv4..Lv5 full game
const CAPSTONE_QUEST := "story_rope_lv3"
const ALLOWED_QUESTS := [
	"story_s1_lightroot",
	"story_s1_survey",
	"story_rope_lv2",
	"story_s2_sluice",
	"story_s2_caverns",
	"story_rope_lv3",
]

## Automated test hook: -1 = auto detect, 0 = force full game, 1 = force demo mode.
static var _test_override := -1


static func set_test_override(mode: int) -> void:
	_test_override = clampi(mode, -1, 1)


static func is_demo() -> bool:
	if _test_override == 1:
		return true
	if _test_override == 0:
		return false
	if OS.has_feature("demo"):
		return true
	if "--demo" in OS.get_cmdline_user_args():
		return true
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		var steam_node := tree.root.get_node_or_null("Steam")
		if steam_node != null and steam_node.has_method("is_demo_build") and bool(steam_node.call("is_demo_build")):
			return true
	return false


static func demo_cap_tiles() -> int:
	return MAX_DEPTH_TILES


static func is_stratum_locked(stratum_id: int) -> bool:
	return is_demo() and stratum_id > MAX_STRATUM


static func is_quest_locked(qid: String) -> bool:
	if not is_demo():
		return false
	return qid not in ALLOWED_QUESTS


static func is_bit_capped(rank: int) -> bool:
	return is_demo() and rank >= MAX_BIT_LEVEL


static func is_rope_capped(level: int) -> bool:
	return is_demo() and level >= MAX_ROPE_LEVEL


static func can_trigger_finale(s: Dictionary) -> bool:
	return is_demo() and not bool(s.get("demo_finale_seen", false))


static func mark_finale_seen(s: Dictionary) -> void:
	s["demo_finale_seen"] = true
	s.erase("pending_demo_finale")


static func queue_finale_if_ready(s: Dictionary) -> void:
	if can_trigger_finale(s):
		s["pending_demo_finale"] = true


static func collect_summary(s: Dictionary) -> Dictionary:
	var stats: Dictionary = s.get("stats", {})
	var world: Dictionary = s.get("world", {})
	var midbosses: Dictionary = world.get("midbosses", {})
	var deepest_tiles := int(stats.get("deepest", 0))
	var deepest_m := mini(MAX_DEPTH_METERS, deepest_tiles * 5) if bool(world.has("continent")) else deepest_tiles
	var gems_owned := 0
	var gems_bag: Variant = s.get("gems", {})
	if gems_bag is Dictionary:
		var stock_map: Variant = gems_bag.get("stock", null)
		if stock_map is Dictionary:
			for k in stock_map:
				var q: Variant = stock_map[k]
				if q is int or q is float:
					gems_owned += maxi(0, int(q))
		else:
			for k in gems_bag:
				var v: Variant = gems_bag[k]
				if v is int or v is float:
					gems_owned += maxi(0, int(v))
	var weapons: Variant = s.get("weapons", {})
	if weapons is Dictionary and gems_owned == 0:
		for wk in weapons:
			var winfo: Variant = weapons[wk]
			if winfo is Dictionary:
				var gs: Variant = winfo.get("gems", [])
				if gs is Array:
					gems_owned += gs.size()
	var s1_pct := clampi(Strata.stratum_pct(s, 1), 0, 100)
	var s2_pct := clampi(Strata.stratum_pct(s, 2), 0, 100)
	var q_done := 0
	var sq: Dictionary = s.get("story_quests", {})
	for qid in ALLOWED_QUESTS:
		if sq.has(qid):
			q_done += 1
	return {
		"day": int(s.get("day", 1)),
		"deepest_m": deepest_m,
		"served": int(stats.get("served", 0)),
		"earned": int(stats.get("earned", 0)),
		"gems": gems_owned,
		"s1_pct": s1_pct,
		"s2_pct": s2_pct,
		"s1_boss": midbosses.has("tortoise"),
		"s2_boss": midbosses.has("jelly"),
		"quests_done": q_done,
		"quests_total": ALLOWED_QUESTS.size(),
		"play_minutes": int(float(s.get("play_seconds", 0.0)) / 60.0),
	}


static func open_wishlist() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var steam_node: Node = tree.root.get_node_or_null("Steam") if (tree != null and tree.root != null) else null
	if steam_node != null and steam_node.has_method("open_store_page"):
		var opened: bool = bool(steam_node.call("open_store_page"))
		if opened:
			return {"opened": true, "message": "已打开 Steam 商店页，感谢加入愿望单！"}
	return {"opened": false, "message": "Steam 正式版商店页即将开放，感谢支持《深渊厨房》！"}
