extends Control
## Skyrim-style horizontal steampunk brass Dive Compass & off-screen quest indicator.
## Shows cardinal bearings with gentle sway, live underground objectives, active quest
## distance/elevation sub-ribbon, and a safe-margin viewport-edge directional chevron.
signal menu_requested

const UI = preload("res://game/ui/ui.gd")
const Strata = preload("res://game/core/strata.gd")
const Catalog = preload("res://game/core/catalog.gd")
const Outfit = preload("res://game/core/outfit.gd")
const Elites = preload("res://game/world/dive_elites.gd")

const FRAME_TEX: Texture2D = preload("res://game/art/v23/ui/dive_compass_frame.png")

# Root sits strictly between HEALTH/AIR (x<=396) and WINCH (x>=1131) on 1440x810 HUD.
const ROOT_POS := Vector2(460, 8)
const ROOT_SIZE := Vector2(520, 92)
const BAR_RECT := Rect2(0, 0, 520, 54)
# Exact pixel-measured inner sepia channel bounds on dive_compass_frame.png (1040x115) mapped to 520x54.
const SLOT_RECT := Rect2(55, 12, 410, 30)
# Compact circular brass pause button socketed cleanly inside the right filigree diamond cap.
const PAUSE_RECT := Rect2(482, 11, 32, 32)
const PX_PER_DEG := 1.80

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
const ELITE_DEPTHS := [26, 58, 92]
const FIXED_ELITES := [Vector2i(-36, 64), Vector2i(52, 152), Vector2i(-72, 248)]
const FIXED_BEDS := [Vector2i(-48, 112), Vector2i(96, 188), Vector2i(-108, 296)]

const GOLD := Color("ffd66e")
const GOLD_BRIGHT := Color("ffebb0")
const AMBER := Color("f0a848")
const TEAL := Color("62e8d8")
const VIOLET := Color("c78cff")
const CORAL := Color("ff7a6e")
const PARCHMENT := Color("f4e6c7ee")
const INK := Color("2b1b0e")
const BRASS := Color("d4a052")
const BRASS_DIM := Color("7d5830")
const SEPIA_DARK := Color("21160f")

var dive
var _tape: Tape
var _pause_btn: Button
var _edge: EdgeIndicator
var _markers: Array[Dictionary] = []
var _primary: Dictionary = {}
var _sway_deg := 0.0
var _anim_t := 0.0
var _refresh_t := 0.0


class Tape extends Control:
	var owner_compass

	func _draw() -> void:
		if owner_compass == null:
			return
		owner_compass._draw_tape(self)


class EdgeIndicator extends Control:
	var owner_compass

	func _draw() -> void:
		if owner_compass == null:
			return
		owner_compass._draw_edge_indicator(self)


func setup(dive_ref) -> void:
	dive = dive_ref
	_refresh_markers()
	_queue_all_redraw()


func attach_edge_indicator(parent: Control) -> void:
	if not is_instance_valid(parent):
		return
	if is_instance_valid(_edge):
		if _edge.get_parent() == parent:
			return
		_edge.queue_free()
	_edge = EdgeIndicator.new()
	_edge.name = "DiveQuestEdge"
	_edge.owner_compass = self
	_edge.position = Vector2.ZERO
	_edge.size = UI.RECT.size
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	parent.add_child(_edge)
	_edge.queue_redraw()


func _ready() -> void:
	name = "DiveCompass"
	position = ROOT_POS
	size = ROOT_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	_tape = Tape.new()
	_tape.name = "CompassTape"
	_tape.owner_compass = self
	_tape.position = SLOT_RECT.position
	_tape.size = SLOT_RECT.size
	_tape.clip_contents = true
	_tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tape.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_tape)

	_pause_btn = Button.new()
	_pause_btn.name = "CompassPause"
	_pause_btn.position = PAUSE_RECT.position
	_pause_btn.size = PAUSE_RECT.size
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_pause_btn.accessibility_name = L10n.t("暂停菜单  Esc")
	_pause_btn.tooltip_text = ""
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		_pause_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_pause_btn.pressed.connect(UI._click.bind(func(): menu_requested.emit()))
	_pause_btn.draw.connect(_draw_pause_btn)
	_pause_btn.mouse_entered.connect(_pause_btn.queue_redraw)
	_pause_btn.mouse_exited.connect(_pause_btn.queue_redraw)
	add_child(_pause_btn)

	if dive != null:
		_refresh_markers()
	_queue_all_redraw()


func _exit_tree() -> void:
	if is_instance_valid(_edge):
		_edge.queue_free()
		_edge = null


func _is_hud_active() -> bool:
	if dive == null or not is_instance_valid(dive):
		return false
	if not dive.card.is_empty():
		return false
	if "reef" in dive and dive.reef != null and dive.reef.performance() != null:
		return false
	return true


func _process(dt: float) -> void:
	if not _is_hud_active():
		if visible:
			_queue_all_redraw()
		return
	_anim_t += dt
	if Game.settings.motion:
		var vel_x := 0.0
		if dive.vel is Vector2:
			vel_x = dive.vel.x
		var facing := int(dive.facing)
		var target_sway := clampf(float(facing) * 5.5 + clampf(vel_x / 16.0, -10.5, 10.5), -16.0, 16.0)
		_sway_deg = lerpf(_sway_deg, target_sway, 1.0 - exp(-dt * 6.0))
	else:
		_sway_deg = 0.0

	_refresh_t -= dt
	if _refresh_t <= 0.0:
		_refresh_t = 0.10
		_refresh_markers()
	_queue_all_redraw()


func _queue_all_redraw() -> void:
	queue_redraw()
	if is_instance_valid(_tape):
		_tape.queue_redraw()
	if is_instance_valid(_pause_btn):
		_pause_btn.queue_redraw()
	if is_instance_valid(_edge):
		_edge.queue_redraw()


func _draw_pause_btn() -> void:
	var c := _pause_btn.size * 0.5
	var r := 13.0
	var hot := _pause_btn.is_hovered()
	var pressed := _pause_btn.is_pressed()
	_pause_btn.draw_circle(c + Vector2(0, 1.0), r + 1.5, Color("110a06b8"))
	_pause_btn.draw_circle(c, r + 1.0, Color("3c2716"))
	_pause_btn.draw_circle(c, r, Color("2e3e52") if hot else Color("1c2836"))
	if pressed:
		_pause_btn.draw_circle(c, r - 1.0, Color("4a321a"))
	elif hot:
		_pause_btn.draw_circle(c, r - 1.2, Color("f0bd632e"))
	_pause_btn.draw_arc(c, r - 1.3, -PI * 0.9, -PI * 0.1, 20, Color("090f18a0"), 1.2, true)
	_pause_btn.draw_arc(c, r - 0.5, 0.0, TAU, 32, Color("ffe08e") if hot else BRASS, 1.8 if hot else 1.3, true)
	var bar_col := Color("fff5d6") if hot else Color("e6c585")
	for sx: float in [-3.4, 1.1]:
		_pause_btn.draw_rect(Rect2(c.x + sx, c.y - 4.0, 2.3, 9.0), Color("0b1018d0"))
		_pause_btn.draw_rect(Rect2(c.x + sx, c.y - 4.6, 2.3, 9.0), bar_col)


func _tile_to_world(cell: Vector2i) -> Vector2:
	var t := float(dive.TILE)
	return Vector2((float(cell.x) + 0.5) * t, (float(cell.y) + 0.5) * t)


func _winch_world() -> Vector2:
	var ax := 0.0
	if "rope" in dive and dive.rope != null and dive.rope.anchor is Vector2:
		ax = dive.rope.anchor.x
	return Vector2(ax, 0.0)


func _is_explored(tx: int, ty: int) -> bool:
	if dive == null or not dive.has_method("surveyed"):
		return false
	return bool(dive.surveyed(Vector2i(tx, ty)))


func _mainland_point(index: int, fallback: Vector2i) -> Vector2i:
	if dive.cave != null and dive.cave.get("mainland") != null:
		var ml = dive.cave.mainland
		if "points" in ml and ml.points is Array and index >= 0 and index < ml.points.size():
			return Vector2i(ml.points[index])
	return fallback


func _mainland_elite(index: int, fallback: Vector2i) -> Vector2i:
	if dive.cave != null and dive.cave.get("mainland") != null:
		var ml = dive.cave.mainland
		if "elites" in ml and ml.elites is Array and index >= 0 and index < ml.elites.size():
			return Vector2i(ml.elites[index])
	return fallback


func _add_marker(list: Array[Dictionary], id: String, title: String, world: Vector2, color: Color, glyph: String, priority: int, is_quest: bool, dim: bool = false) -> void:
	list.append({
		"id": id,
		"title": title,
		"world": world,
		"color": color,
		"glyph": glyph,
		"priority": priority,
		"is_quest": is_quest,
		"dim": dim,
	})


func _refresh_markers() -> void:
	_markers.clear()
	_primary = {}
	if dive == null or not is_instance_valid(dive) or dive.cave == null:
		return

	var list: Array[Dictionary] = []
	var is_cont := bool(dive.cave.get("continental"))
	var world_dict: Dictionary = Game.s.get("world", {}) if Game.s.get("world") is Dictionary else {}

	# 1. Active in-dive Events / Rescue / Trial / Lifeboat / Convoy (highest priority).
	if "depth_events" in dive and dive.depth_events != null:
		var de = dive.depth_events
		if de.task is Dictionary and not de.task.is_empty() and de.current is Dictionary and not de.current.is_empty():
			var ev_id := str(de.task.get("id", ""))
			var ev_title := L10n.t(str(de.current.get("title", "地底事件")))
			var ev_world := _tile_to_world(Vector2i(int(de.current.get("x", 0)), int(de.current.get("y", 0))))
			if ev_id == "rescue":
				ev_world = _tile_to_world(Vector2i(int(de.current.get("shaft", 0)), 0))
				ev_title += " · " + L10n.t("返回井口")
			elif ev_id == "cargo" and int(de.task.get("stage", 0)) > 0:
				ev_world = _tile_to_world(Vector2i(int(de.current.get("x", 0)), maxi(0, int(de.current.get("y", 8)) - 8)))
				ev_title += " · " + L10n.t("上浮")
			elif ev_id == "cargo" and de.task.has("reach") and de.has_method("remote"):
				ev_world = _tile_to_world(Vector2i(de.remote()))
			elif ev_id == "tune" and de.has_method("next_tune_seal"):
				ev_world = _tile_to_world(Vector2i(de.next_tune_seal()))
			elif ev_id == "fossil" and de.has_method("fossil"):
				ev_world = _tile_to_world(Vector2i(de.fossil()))
			_add_marker(list, "event_de", ev_title, ev_world, GOLD_BRIGHT, "diamond", 104, true)

	if "lifeboat" in dive and dive.lifeboat != null:
		var lb = dive.lifeboat
		if int(lb.index) >= 0:
			var lb_name := L10n.t(str(lb.NAMES[int(lb.index)]))
			if bool(lb.returning):
				_add_marker(list, "event_lb", lb_name + " · " + L10n.t("返航"), _winch_world(), GOLD_BRIGHT, "diamond", 103, true)
			else:
				_add_marker(list, "event_lb", lb_name, lb.marker(), GOLD_BRIGHT, "diamond", 103, true)

	if "trials" in dive and dive.trials != null and dive.trials.active():
		var tr_title := L10n.t(str(dive.trials.current.get("title", "深渊试炼")))
		_add_marker(list, "event_tr", tr_title, dive.trials.marker(), GOLD_BRIGHT, "diamond", 102, true)

	if "convoy" in dive and dive.convoy != null and dive.convoy.part != null and int(dive.convoy.stage) < 3:
		var cv_site = dive.convoy.part.get("site")
		if cv_site is Dictionary and cv_site.has("x") and cv_site.has("y"):
			var cv_title := L10n.t("夜航专列") + " · " + L10n.t(str(cv_site.get("title", "")))
			_add_marker(list, "event_cv", cv_title, _tile_to_world(Vector2i(int(cv_site.x), int(cv_site.y))), GOLD_BRIGHT, "diamond", 101, true)

	# 2. Active Main Story Quest (Story mode only).
	if str(Game.s.get("mode", "")) == "story":
		var done_map: Dictionary = Game.s.get("story_quests", {}) if Game.s.get("story_quests") is Dictionary else {}
		var cur_rope := int(Game.s.get("gear", {}).get("rope", 1))
		var cur_bit := Outfit.level(Game.s, "bit")
		var deepest_tiles := maxi(int(Game.s.get("stats", {}).get("deepest", 0)), int(Game.s.get("dive", {}).get("deepest", 0)))
		deepest_tiles = maxi(deepest_tiles, int(dive.depth))
		var deepest_m := Game.depth_meters(deepest_tiles)
		for qid in STORY_ORDER:
			if not Catalog.STORY_QUESTS.has(qid):
				continue
			var spec: Dictionary = Catalog.STORY_QUESTS[qid]
			var gear_id := str(spec.get("gear", ""))
			var target_lv := int(spec.get("target_level", 0))
			var completed := done_map.has(qid) or (target_lv > 0 and gear_id == "rope" and cur_rope >= target_lv) or (target_lv > 0 and gear_id == "bit" and cur_bit >= target_lv)
			if completed:
				continue
			var sid := int(spec.get("stratum", 1))
			var explore_ok := Strata.stratum_pct(Game.s, sid) >= int(spec.get("min_explore_pct", 0))
			var depth_ok := deepest_m >= int(spec.get("min_depth_m", 0))
			var req_disc := str(spec.get("requires_discovery", ""))
			var disc_ok := true
			if not req_disc.is_empty():
				disc_ok = bool(Game.s.get("boss_dead", false)) if req_disc == "boss" else Game.s.get("discoveries", {}).has(req_disc)
			var req_rep := int(spec.get("requires_repaired", 0))
			var rep_ok := (req_rep <= 0) or int(Game.s.get("repaired", 0)) >= req_rep or bool(Game.s.get("boss_dead", false))
			var items_ok := true
			var cost: Dictionary = spec.get("cost", {})
			for item_id in cost:
				if Game.count(str(item_id)) + Game.count(str(item_id), true) < int(cost[item_id]):
					items_ok = false
					break
			var q_title := L10n.t(str(spec.get("title", qid)))
			if explore_ok and depth_ok and disc_ok and rep_ok and items_ok:
				_add_marker(list, "story_" + qid, q_title + " · " + L10n.t("可返航交付"), _winch_world(), TEAL.lerp(GOLD, 0.45), "diamond", 90, true)
			else:
				var q_cell := _story_landmark(qid, is_cont)
				_add_marker(list, "story_" + qid, q_title, _tile_to_world(q_cell), GOLD, "diamond", 90, true)
			break

	# 3. Active NPC Commission (Game.s.quest).
	var npc_q = Game.s.get("quest", {})
	if npc_q is Dictionary and not npc_q.is_empty():
		var item_id := str(npc_q.get("item", ""))
		var qty := maxi(1, int(npc_q.get("qty", 1)))
		if not item_id.is_empty():
			var item_title := L10n.t(Game.item_name(item_id))
			if Game.count(item_id) + Game.count(item_id, true) >= qty:
				_add_marker(list, "npc_quest", item_title + " · " + L10n.t("可返航交付"), _winch_world(), AMBER, "diamond", 85, true)
			else:
				var npc_cell := _commission_landmark(item_id, is_cont, world_dict)
				if npc_cell != Vector2i(999999, 999999):
					_add_marker(list, "npc_quest", item_title, _tile_to_world(npc_cell), AMBER, "diamond", 85, true)

	# 4. Lost death pack & dropped core caches.
	if "caches" in dive and dive.caches is Array:
		for cache in dive.caches:
			if not cache is Dictionary:
				continue
			var items: Dictionary = cache.get("items", {}) if cache.get("items") is Dictionary else {}
			var kind := str(cache.get("kind", ""))
			if kind == "lost":
				_add_marker(list, "lost_pack", L10n.t("遗失包"), dive.cache_pos(cache), CORAL, "pack", 80, true)
			elif items.has("core"):
				_add_marker(list, "core_drop", L10n.t("地心焰"), dive.cache_pos(cache), GOLD_BRIGHT, "diamond", 82, true)

	# 5. Sanctum Gate (unlocked or clues == 3 or already discovered).
	if not bool(Game.s.get("boss_dead", false)) and "gate" in dive.cave:
		var g_cell := Vector2i(dive.cave.gate)
		if int(Game.s.get("clues", 0)) >= 3 or Game.story_quest_done("story_s4_sanctum") or _is_explored(g_cell.x, g_cell.y):
			_add_marker(list, "sanctum_gate", L10n.t("古门"), _tile_to_world(g_cell), VIOLET, "gate", 65, false)

	# 6. Uncleared daily stratum elites.
	if is_cont and dive.cave.get("mainland") != null:
		for i in ELITE_DEPTHS.size():
			var edepth: int = ELITE_DEPTHS[i]
			if Elites.cleared(world_dict, edepth):
				continue
			var ecell := _mainland_elite(i, FIXED_ELITES[i])
			var seen_e := _is_explored(ecell.x, ecell.y)
			var etitle := L10n.t(str(Elites.HOMES[edepth][2]))
			_add_marker(list, "elite_%d" % edepth, etitle, _tile_to_world(ecell), AMBER, "elite", 50, false, not seen_e)

	# 7. Return Winch Shaft (visible once below surface).
	if int(dive.depth) > 4:
		_add_marker(list, "winch_shaft", L10n.t("地表井口"), _winch_world(), TEAL, "anchor", 30, false)

	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.priority) < int(b.priority)
	)
	_markers = list

	for i in range(_markers.size() - 1, -1, -1):
		if bool(_markers[i].is_quest):
			_primary = _markers[i]
			break


func _story_landmark(qid: String, is_cont: bool) -> Vector2i:
	var gate_cell := Vector2i(dive.cave.gate) if "gate" in dive.cave else Vector2i(0, 376 if is_cont else 44)
	if not is_cont:
		match qid:
			"story_s1_lightroot":
				return Vector2i(-12, 12) if not _is_explored(-12, 12) else Vector2i(12, 14)
			"story_s1_survey":
				return Vector2i(-16, 18) if not _is_explored(-16, 18) else Vector2i(16, 22)
			"story_rope_lv2":
				return Vector2i(-20, 26)
			"story_s2_sluice":
				return Vector2i(-18, 29)
			"story_s2_caverns":
				return Vector2i(18, 32)
			"story_rope_lv3":
				return Vector2i(-22, 35)
			"story_s3_prism":
				return Vector2i(20, 37)
			"story_s3_moth":
				return Vector2i(-20, 39)
			"story_rope_lv4":
				return Vector2i(22, 40)
			"story_s4_magrail":
				return Vector2i(-18, 41)
			"story_s4_arachnid":
				return Vector2i(18, 42)
			"story_s4_sanctum", "story_s5_altars", "story_s5_guardian", "story_s5_banquet":
				return gate_cell
	match qid:
		"story_s1_lightroot":
			if not _is_explored(-18, 16):
				return Vector2i(-18, 16)
			return Vector2i(18, 20)
		"story_s1_survey":
			if not _is_explored(-26, 26):
				return Vector2i(-26, 26)
			if not _is_explored(26, 30):
				return Vector2i(26, 30)
			return Vector2i(-20, 42)
		"story_rope_lv2":
			if not _is_explored(-32, 48):
				return Vector2i(-32, 48)
			return Vector2i(32, 52)
		"story_s2_sluice":
			if not _is_explored(-38, 74):
				return Vector2i(-38, 74)
			return Vector2i(38, 82)
		"story_s2_caverns":
			var e0 := _mainland_elite(0, FIXED_ELITES[0])
			return e0 if not _is_explored(e0.x, e0.y) else Vector2i(44, 96)
		"story_rope_lv3":
			return _mainland_point(0, FIXED_BEDS[0])
		"story_s3_prism":
			if not _is_explored(-52, 158):
				return Vector2i(-52, 158)
			return _mainland_elite(1, FIXED_ELITES[1])
		"story_s3_moth":
			if not _is_explored(64, 178):
				return Vector2i(64, 178)
			return Vector2i(-58, 182)
		"story_rope_lv4":
			return _mainland_point(1, FIXED_BEDS[1])
		"story_s4_magrail":
			var e2 := _mainland_elite(2, FIXED_ELITES[2])
			return e2 if not _is_explored(e2.x, e2.y) else Vector2i(68, 256)
		"story_s4_arachnid":
			if not _is_explored(76, 278):
				return Vector2i(76, 278)
			return Vector2i(-72, 280)
		"story_s4_sanctum":
			return _mainland_point(2, FIXED_BEDS[2])
		"story_s5_altars":
			if not _is_explored(-46, 336):
				return Vector2i(-46, 336)
			if not _is_explored(46, 336):
				return Vector2i(46, 336)
			return gate_cell
		"story_s5_guardian":
			return gate_cell
		"story_s5_banquet":
			return gate_cell if not bool(Game.s.get("boss_dead", false)) else Vector2i(0, 0)
	return Vector2i(-24, 24)


func _commission_landmark(item_id: String, is_cont: bool, world_dict: Dictionary) -> Vector2i:
	match item_id:
		"pearls":
			if is_cont:
				return _mainland_point(0, FIXED_BEDS[0])
		"antitoxin":
			if is_cont:
				return _mainland_point(1, FIXED_BEDS[1])
		"cinder":
			if is_cont:
				return _mainland_point(2, FIXED_BEDS[2])
		"carapace":
			if is_cont:
				for i in ELITE_DEPTHS.size():
					if not Elites.cleared(world_dict, ELITE_DEPTHS[i]):
						return _mainland_elite(i, FIXED_ELITES[i])
		"core":
			if "gate" in dive.cave:
				return Vector2i(dive.cave.gate)
	return Vector2i(999999, 999999)


func _bearing_info(target_world: Vector2) -> Dictionary:
	var t: float = maxf(1.0, float(dive.TILE))
	var dx: float = (target_world.x - float(dive.actor.x)) / t
	var dy: float = (target_world.y - float(dive.actor.y)) / t
	var dist_tiles: float = Vector2(dx, dy).length()
	var meters: int = Game.depth_meters(roundi(dist_tiles))
	var ang_deg: float = rad_to_deg(atan2(dx, maxf(12.0, absf(dy))))
	var elev := 0
	if dy > 3.0:
		elev = 1
	elif dy < -3.0:
		elev = -1
	var dir_text := ""
	if absf(dx) < 3.0 and absf(dy) < 3.0:
		dir_text = "就在附近"
	elif absf(dx) < 3.0:
		dir_text = "正上方" if dy < 0.0 else "正下方"
	elif absf(dy) < 3.0:
		dir_text = "正西" if dx < 0.0 else "正东"
	elif absf(dx) >= absf(dy) * 0.6:
		var side := "西" if dx < 0.0 else "东"
		if absf(dy) < absf(dx) * 0.28:
			dir_text = side
		else:
			dir_text = side + ("偏上" if dy < 0.0 else "偏下")
	else:
		var vert := "上" if dy < 0.0 else "下"
		dir_text = vert + ("偏西" if dx < 0.0 else "偏东")
	return {
		"dx": dx,
		"dy": dy,
		"meters": meters,
		"ang_deg": ang_deg,
		"elev": elev,
		"dir_text": L10n.t(dir_text),
	}


func _draw_diamond(c: CanvasItem, p: Vector2, r: float, fill: Color, stroke: Color, inner_dot: bool = false) -> void:
	var pts := PackedVector2Array([
		p + Vector2(0, -r),
		p + Vector2(r, 0),
		p + Vector2(0, r),
		p + Vector2(-r, 0),
	])
	c.draw_colored_polygon(pts, fill)
	var closed := pts.duplicate()
	closed.append(pts[0])
	c.draw_polyline(closed, stroke, 1.3, true)
	if inner_dot:
		c.draw_circle(p, maxf(1.4, r * 0.30), Color("fff9e4"))


func _draw_marker_glyph(c: CanvasItem, p: Vector2, m: Dictionary, pulse: float) -> void:
	var col: Color = m.color
	var alpha := 0.58 if bool(m.dim) else 1.0
	var fill := Color(col, alpha)
	var edge := Color("180e08", alpha * 0.92)
	var is_primary: bool = not _primary.is_empty() and str(m.id) == str(_primary.id)
	var r := (6.2 if is_primary else 5.2)
	if is_primary:
		c.draw_circle(p, r + 3.4 + pulse * 1.4, Color(col, 0.22 + pulse * 0.14))

	match str(m.glyph):
		"gate":
			var gp := PackedVector2Array([p + Vector2(-5.5, 4.5), p + Vector2(-5.5, -2.5), p + Vector2(0, -6.0), p + Vector2(5.5, -2.5), p + Vector2(5.5, 4.5)])
			c.draw_colored_polygon(gp, fill)
			var gclosed := gp.duplicate()
			gclosed.append(gp[0])
			c.draw_polyline(gclosed, edge, 1.2, true)
			c.draw_rect(Rect2(p + Vector2(-1.6, -1.0), Vector2(3.2, 5.2)), Color("1d102b", alpha))
		"anchor":
			c.draw_circle(p + Vector2(0, -3.5), 2.3, Color("141a21", alpha))
			c.draw_arc(p + Vector2(0, -3.5), 2.3, 0.0, TAU, 14, fill, 1.4, true)
			c.draw_line(p + Vector2(0, -1.2), p + Vector2(0, 4.8), fill, 1.8, true)
			c.draw_arc(p + Vector2(0, 1.5), 4.0, PI * 0.15, PI * 0.85, 12, fill, 1.5, true)
		"elite":
			_draw_diamond(c, p, 4.8, fill, edge, false)
			c.draw_circle(p, 1.5, Color("fff3d0", alpha))
		"pack":
			c.draw_rect(Rect2(p - Vector2(4.4, 3.8), Vector2(8.8, 7.6)), edge)
			c.draw_rect(Rect2(p - Vector2(3.4, 2.8), Vector2(6.8, 5.6)), fill)
			c.draw_rect(Rect2(p - Vector2(3.4, 0.4), Vector2(6.8, 1.4)), edge)
		_:
			_draw_diamond(c, p, r, fill, edge, is_primary)


func _draw_tape(c: Control) -> void:
	if not _is_hud_active():
		return
	var w: float = c.size.x
	var h: float = c.size.y
	var cx: float = w * 0.5
	var cy: float = h * 0.5
	var pulse: float = 0.5 + 0.5 * sin(_anim_t * 4.2) if Game.settings.motion else 0.5

	# Subtle warm center highlight along the sight channel so active markers pop clearly.
	c.draw_rect(Rect2(cx - 56, 0, 112, h), Color("f2d5920e"))
	c.draw_line(Vector2(cx, 0), Vector2(cx, h), Color("ffd88424"), 1.0)

	# 1. Engraved scrolling degree ticks (every 10 deg minor, every 30 deg medium).
	for deg in range(-120, 121, 10):
		var tx: float = cx + (float(deg) - _sway_deg) * PX_PER_DEG
		if tx < -4.0 or tx > w + 4.0:
			continue
		var edge_fade: float = clampf(minf(tx, w - tx) / 28.0, 0.0, 1.0)
		var major: bool = posmod(deg, 30) == 0
		var tick_h: float = 5.5 if major else 3.0
		var tick_col := Color("d4b482", (0.58 if major else 0.30) * edge_fade)
		c.draw_line(Vector2(tx, 0.5), Vector2(tx, tick_h), tick_col, 1.1 if major else 1.0)
		c.draw_line(Vector2(tx, h - 0.5), Vector2(tx, h - tick_h), tick_col, 1.1 if major else 1.0)

	# 2. Cardinal labels: 西 (W, left), 北 (N, shaft center), 东 (E, right), 南 (S, outer wings).
	var cardinals := [
		[-108.0, "南", Color("b99c72"), 10],
		[-82.0, "西", Color("ead3a4"), 12],
		[0.0, "北", Color("fff0c4"), 13],
		[82.0, "东", Color("ead3a4"), 12],
		[108.0, "南", Color("b99c72"), 10],
	]
	for entry in cardinals:
		var lx: float = cx + (float(entry[0]) - _sway_deg) * PX_PER_DEG
		if lx < -18.0 or lx > w + 18.0:
			continue
		var edge_fade: float = clampf(minf(lx, w - lx) / 24.0, 0.15, 1.0)
		var txt := L10n.t(str(entry[1]))
		var px: int = int(entry[3])
		var tw: float = UI.FONT.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var pos := Vector2(lx - tw * 0.5, cy + px * 0.36).round()
		var col := Color(entry[2], (0.86 if absf(float(entry[0])) < 95.0 else 0.58) * edge_fade)
		c.draw_string_outline(UI.FONT, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 2, Color("140c06", 0.72 * edge_fade))
		c.draw_string(UI.FONT, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

	# 3. Projected underground objective markers (lowest priority drawn first).
	var half_usable: float = w * 0.5 - 20.0
	for m in _markers:
		var info := _bearing_info(m.world)
		var u: float = clampf((float(info.ang_deg) - _sway_deg * 0.25) / 85.0, -1.0, 1.0)
		var mx: float = cx + u * half_usable
		var mp := Vector2(mx, cy)
		var pinned: bool = absf(u) >= 0.995
		if pinned and bool(m.is_quest):
			c.draw_circle(mp, 9.0 + pulse * 1.5, Color(m.color, 0.16 + pulse * 0.12))
		_draw_marker_glyph(c, mp, m, pulse)
		var elev := int(info.elev)
		if elev != 0:
			var tip_y := mp.y + (9.5 if elev > 0 else -9.5)
			var tri := PackedVector2Array([
				Vector2(mx, tip_y + (2.0 if elev > 0 else -2.0)),
				Vector2(mx - 2.8, tip_y + (-1.8 if elev > 0 else 1.8)),
				Vector2(mx + 2.8, tip_y + (-1.8 if elev > 0 else 1.8)),
			])
			c.draw_colored_polygon(tri, Color(m.color, 0.70 if bool(m.dim) else 0.96))

	# 4. Soft left/right sepia vignette fades into the brass end-caps.
	for i in 10:
		var frac := 1.0 - float(i) / 10.0
		var col := Color(SEPIA_DARK, 0.88 * frac * frac)
		c.draw_rect(Rect2(float(i) * 2.2, 0, 2.4, h), col)
		c.draw_rect(Rect2(w - float(i + 1) * 2.2, 0, 2.4, h), col)


func _draw() -> void:
	if not _is_hud_active():
		return
	# Subtle drop shadow behind the brass bar for instant cavern legibility.
	draw_rect(Rect2(24, 6, BAR_RECT.size.x - 48, BAR_RECT.size.y - 6), Color("0a060458"))
	draw_texture_rect(FRAME_TEX, BAR_RECT, false)

	# Active Quest Bearing Sub-Ribbon directly under the compass bar.
	if not _primary.is_empty():
		var info := _bearing_info(_primary.world)
		var elev_sym := " ▲" if int(info.elev) < 0 else (" ▼" if int(info.elev) > 0 else "")
		var label := "%s  ·  %s %dm%s" % [str(_primary.title), str(info.dir_text), int(info.meters), elev_sym]
		var px := L10n.fit(UI.FONT, label, 430, 14, 10)
		var tw := UI.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var pill_w := clampf(tw + 38.0, 180.0, 488.0)
		var pill := Rect2((ROOT_SIZE.x - pill_w) * 0.5, 56.0, pill_w, 25.0)
		var st_sh := UI.box(Color("120b0678"), Color.TRANSPARENT, 9, 0)
		st_sh.anti_aliasing = true
		draw_style_box(st_sh, Rect2(pill.position + Vector2(0, 1.5), pill.size))
		var st_bg := UI.box(PARCHMENT, BRASS_DIM, 9, 2)
		st_bg.anti_aliasing = true
		draw_style_box(st_bg, pill)
		draw_line(pill.position + Vector2(10, 2.0), Vector2(pill.end.x - 10, pill.position.y + 2.0), Color("fffaf07a"), 1.0)
		var gem_c := Vector2(pill.position.x + 15.0, pill.get_center().y)
		_draw_diamond(self, gem_c, 5.2, _primary.color, Color("2b1b0e"), false)
		var text_pos := Vector2(pill.position.x + 25.0, pill.get_center().y + px * 0.35).round()
		draw_string(UI.FONT, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)


func _draw_edge_indicator(c: CanvasItem) -> void:
	if not _is_hud_active() or not Game.settings.hints or _primary.is_empty():
		return
	if bool(dive.recovering) or float(dive.hp) <= 0.0:
		return
	var target_screen: Vector2 = (_primary.world - dive.view.cam) * 3.0
	if Rect2(24, 96, 1392, 610).has_point(target_screen):
		return

	var actor_screen: Vector2 = (dive.actor - dive.view.cam) * 3.0
	var dir := (target_screen - actor_screen)
	if dir.length_squared() < 1.0:
		return
	dir = dir.normalized()

	# Ray-box clamp onto safe inner margin avoiding all corner HUD panels.
	var margin_l := 52.0
	var margin_r := 1388.0
	var margin_t := 118.0
	var margin_b := 676.0
	var center := Vector2(720.0, 405.0)
	var t_min := 1.0e9
	if dir.x > 0.0001:
		t_min = minf(t_min, (margin_r - center.x) / dir.x)
	elif dir.x < -0.0001:
		t_min = minf(t_min, (margin_l - center.x) / dir.x)
	if dir.y > 0.0001:
		t_min = minf(t_min, (margin_b - center.y) / dir.y)
	elif dir.y < -0.0001:
		t_min = minf(t_min, (margin_t - center.y) / dir.y)

	var p := center + dir * t_min
	p.x = clampf(p.x, margin_l, margin_r)
	p.y = clampf(p.y, margin_t, margin_b)
	# Dodge left vitals/aux, right winch/minimap, bottom map/return/hotbar/medals.
	if p.x < 424.0 and p.y < 196.0:
		p.y = 196.0
	elif p.x > 1110.0 and p.y < 224.0:
		p.y = 224.0
	if p.y > 642.0 and (p.x < 176.0 or p.x > 1106.0 or (p.x > 516.0 and p.x < 924.0)):
		p.y = 642.0

	var pulse := 0.5 + 0.5 * sin(_anim_t * 4.5) if Game.settings.motion else 0.5
	var col: Color = _primary.color
	var info := _bearing_info(_primary.world)

	# Outer brass-trimmed pointing chevron pointing cleanly toward the objective.
	var perp := Vector2(-dir.y, dir.x)
	var tip := p + dir * (13.0 + pulse * 2.5)
	var wing_l := p - dir * 5.0 + perp * 9.0
	var wing_r := p - dir * 5.0 - perp * 9.0
	var back := p - dir * 1.5
	c.draw_circle(p, 17.0 + pulse * 2.0, Color(col, 0.14 + pulse * 0.08))
	var chev := PackedVector2Array([tip, wing_l, back, wing_r])
	c.draw_colored_polygon(chev, col)
	var c_closed := chev.duplicate()
	c_closed.append(chev[0])
	c.draw_polyline(c_closed, Color("1f1209"), 1.6, true)

	# Crisp parchment meter badge tucked gently inward behind the chevron.
	var m_txt := "%dm" % int(info.meters)
	var m_px := 12
	var mw := UI.FONT.get_string_size(m_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, m_px).x
	var badge_c := p - dir * 27.0
	badge_c.x = clampf(badge_c.x, 42.0 + mw * 0.5, 1398.0 - mw * 0.5)
	badge_c.y = clampf(badge_c.y, 114.0, 682.0)
	if badge_c.x < 424.0 and badge_c.y < 196.0:
		badge_c.y = 196.0
	elif badge_c.x > 1110.0 and badge_c.y < 224.0:
		badge_c.y = 224.0
	if badge_c.y > 642.0 and (badge_c.x < 176.0 or badge_c.x > 1106.0 or (badge_c.x > 516.0 and badge_c.x < 924.0)):
		badge_c.y = 642.0
	var brect := Rect2(badge_c.x - mw * 0.5 - 7.0, badge_c.y - 9.5, mw + 14.0, 19.0)
	var st := UI.box(Color("1e140ce6"), BRASS, 6, 1)
	st.anti_aliasing = true
	c.draw_style_box(st, brect)
	c.draw_string(UI.FONT, Vector2(badge_c.x - mw * 0.5, badge_c.y + 4.0).round(), m_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, m_px, GOLD_BRIGHT)
