extends Control

const Instruments = preload("res://game/ui/instruments.gd")
const UI = preload("res://game/ui/ui.gd")
const Surface = preload("res://game/art/surface.gd")
const Workshop = preload("res://game/screen/workshop.gd")
const Cave = preload("res://game/world/caverns.gd")
const Ground = preload("res://game/screen/ground_hud.gd")
const Device = preload("res://game/field/overlay.gd")
const Ink = preload("res://game/ui/breeze.gd")
const Art = preload("res://game/field/artwork.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const Market = preload("res://game/screen/market.gd")
const VisitorDialog = preload("res://game/screen/visitor_dialog.gd")
const StoryFlow = preload("res://game/ui/story_flow.gd")
const StratumRelays = preload("res://game/world/stratum_relays.gd")
const CampDummies = preload("res://game/world/camp_dummies.gd")
const Arsenal = preload("res://game/world/arsenal.gd")

var view: Node2D
var hud: Control
var overlay: Control
var dialogue_box: Control
var modal_id := ""
var nav_stack: Array[Dictionary] = []
var visitors_mgr: Dictionary = {}
var active_visitor_uid := ""
var time_paused := false
var time_speed := 1
var camp_dummies: CampDummies

var pad
var _held_left := false
var _held_right := false
var _time_acc := 0.0
var _hud_sig := ""

static func _key_held(code: Key) -> bool:
	return Input.is_key_pressed(code) or Input.is_physical_key_pressed(code)

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	SurfaceWorld.ensure(Game.s, Game.cave_seed())
	visitors_mgr = SurfaceWorld.create_visitor_manager(Game.cave_seed(), Game.s.day)
	camp_dummies = CampDummies.new()
	view = Surface.new()
	view.visitors_mgr = visitors_mgr
	view.camp_dummies = camp_dummies
	add_child(view)
	hud = UI.layer(self)
	view.instruments.connect(_show_instruments)
	rebuild()
	if not Game.s.debrief.is_empty():
		_debrief()
	else:
		StoryFlow.check_camp_triggers(self)

func _show_instruments(alpha: float) -> void:
	hud.modulate.a = alpha
	hud.visible = alpha > .01 and (not is_instance_valid(overlay) or modal_id == "tutorial_mask")

func can_shift_shaft() -> bool:
	return false

func set_time_paused(paused: bool) -> void:
	time_paused = paused
	if is_instance_valid(hud):
		var dial := hud.get_node_or_null("CelestialDial")
		if dial:
			dial.set_state(time_paused, time_speed)

func set_time_speed(rate: int) -> void:
	time_speed = 2 if rate >= 2 else 1
	time_paused = false
	if is_instance_valid(hud):
		var dial := hud.get_node_or_null("CelestialDial")
		if dial:
			dial.set_state(time_paused, time_speed)

func _hud_signature() -> String:
	var open_flag := 1 if SurfaceWorld.is_open_hour(Game.s) else 0
	var q_item := str(Game.s.quest.get("item", ""))
	var q_sig := q_item + ":" + str(Game.count(q_item) if not q_item.is_empty() else 0)
	var sq_ready := Game.Commissions.next_ready_story_quest(Game.s)
	var relay_cnt := StratumRelays.count_unlocked(Game.s)
	var drop_id := str(Game.s.get("world", {}).get("drop_relay", ""))
	return "%d|%d|%s|%s|%d|%s" % [open_flag, Game.s.credits, q_sig, sq_ready, relay_cnt, drop_id]

func jump_surface() -> bool:
	if is_instance_valid(overlay) or Game.s.phase != "base" or not is_instance_valid(view):
		return false
	return view.trigger_jump()

func attack_surface(use_sub := false, aim_screen := Vector2.INF) -> bool:
	if is_instance_valid(overlay) or is_instance_valid(dialogue_box) or Game.s.phase != "base" or camp_dummies == null:
		return false
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var jy: float = float(view.jump_y) if is_instance_valid(view) else 0.0
	var fired := camp_dummies.attack(Game.s, surf, jy, use_sub, aim_screen)
	if fired:
		if is_instance_valid(view):
			view.queue_redraw()
		if is_instance_valid(hud):
			var rng_ov := hud.get_node_or_null("CampRangeOverlay")
			if rng_ov:
				rng_ov.queue_redraw()
	return fired

func swap_camp_weapon() -> void:
	if is_instance_valid(overlay) or Game.s.phase != "base" or camp_dummies == null:
		return
	Arsenal.swap(Game.s)
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	camp_dummies.notify_swap(str(Game.s.get("weapon", "blade")), int(surf.get("facing", 1)))
	Sound.fx("select")
	if is_instance_valid(view):
		view.queue_redraw()
	if is_instance_valid(hud):
		var rng_ov := hud.get_node_or_null("CampRangeOverlay")
		if rng_ov:
			rng_ov.queue_redraw()

func dummy_stats() -> Array:
	return camp_dummies.stats() if camp_dummies != null else []

func _is_open_camp_viewport(pos: Vector2) -> bool:
	# Exclude bottom HUD command dock & launch deck, plus top telemetry/celestial strips.
	if pos.y >= 672.0:
		return false
	if Rect2(12.0, 8.0, 424.0, 148.0).has_point(pos):
		return false
	if Rect2(566.0, 0.0, 308.0, 134.0).has_point(pos):
		return false
	if Rect2(948.0, 8.0, 480.0, 80.0).has_point(pos):
		return false
	return true

func _sync_surface_clock(surf: Dictionary) -> void:
	var sky := Game.PlanetSky.sample(Game.s)
	var mins := posmod(floori(float(sky.phase) * 1440.0 + 0.000001), 1440)
	surf.minutes = mins


func _process(dt: float) -> void:
	if Game.s.phase != "base":
		return
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	_sync_surface_clock(surf)
	var sim_dt := 0.0 if time_paused else dt * float(time_speed)
	if sim_dt > 0.0:
		SurfaceWorld.tick_visitors(visitors_mgr, sim_dt, float(surf.player_x), active_visitor_uid)
	if camp_dummies != null and not is_instance_valid(overlay):
		camp_dummies.tick(dt)
	if is_instance_valid(view):
		view.talking_uid = active_visitor_uid
	if is_instance_valid(hud) and hud.visible:
		var rl := hud.get_node_or_null("VisitorRings")
		if rl:
			rl.queue_redraw()
		var kl := hud.get_node_or_null("VisitorKeyPrompt")
		if kl:
			kl.queue_redraw()
		var bl := hud.get_node_or_null("VisitorBubbles")
		if bl:
			bl.queue_redraw()
		var rng_ov := hud.get_node_or_null("CampRangeOverlay")
		if rng_ov:
			rng_ov.queue_redraw()
	if is_instance_valid(overlay):
		if is_instance_valid(view):
			view.moving = false
		return
	# Live keyboard + physical scancode state is the source of truth (immune to
	# Windows Chinese IME composition interception and swallowed key-ups).
	var left := _held_left
	var right := _held_right
	# DEV_REPLAY_BEGIN
	if not Game.replay_playing:
		left = _key_held(KEY_A) or _key_held(KEY_LEFT) or (pad != null and pad.move.x < -0.35)
		right = _key_held(KEY_D) or _key_held(KEY_RIGHT) or (pad != null and pad.move.x > 0.35)
		_held_left = left
		_held_right = right
	# DEV_REPLAY_ELSE
	# left = _key_held(KEY_A) or _key_held(KEY_LEFT) or (pad != null and pad.move.x < -0.35)
	# right = _key_held(KEY_D) or _key_held(KEY_RIGHT) or (pad != null and pad.move.x > 0.35)
	# DEV_REPLAY_END
	var dir := int(right) - int(left)
	step_surface(dir, dt)

func step_surface(dir: int, dt: float) -> void:
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	_sync_surface_clock(surf)
	var lim := SurfaceWorld.APRON_LIMIT
	var face_locked := camp_dummies != null and camp_dummies.is_face_locked()
	view.move_dir = dir
	if dir != 0:
		_close_dialogue()
		if face_locked:
			surf.facing = camp_dummies.pose_facing
		else:
			surf.facing = 1 if dir > 0 else -1
		var was := float(surf.player_x)
		surf.player_x = clampf(was + float(dir) * SurfaceWorld.WALK_SPEED * dt, -lim, lim)
		# Pressing into the edge of the apron is standing still, not a
		# stride frozen mid-step.
		view.moving = absf(float(surf.player_x) - was) > 0.0001
		Game.s.site_x = clampi(roundi(float(surf.player_x)), -int(lim), int(lim))
	else:
		if face_locked:
			surf.facing = camp_dummies.pose_facing
		view.moving = false
	view.nearby = SurfaceWorld.nearest_visitor(visitors_mgr, float(surf.player_x))
	var sig := _hud_signature()
	if sig != _hud_sig and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_hud_sig = sig
		rebuild()

func _close_dialogue() -> void:
	if is_instance_valid(dialogue_box):
		dialogue_box.queue_free()
		dialogue_box = null

func interact_surface() -> bool:
	if is_instance_valid(overlay) or Game.s.phase != "base":
		return false
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var hit := SurfaceWorld.nearest_visitor(visitors_mgr, float(surf.player_x))
	if hit.is_empty():
		return false
	return interact_visitor(hit)

func interact_visitor(v: Dictionary) -> bool:
	if v.is_empty() or Game.s.phase != "base":
		return false
	if str(v.get("state", "")) not in ["greet", "waiting"]:
		return false
	active_visitor_uid = str(v.uid)
	if is_instance_valid(view):
		view.talking_uid = active_visitor_uid
	if str(v.role) == "caravan":
		_open_surface_shop(SurfaceWorld.visitor_shop(Game.s, v), v)
		return true
	if StoryFlow.try_npc_story_turn_in(self, v):
		active_visitor_uid = ""
		if is_instance_valid(view):
			view.talking_uid = ""
		return true
	_open_visitor_dialog(v, 0)
	return true

func _open_visitor_dialog(v: Dictionary, start_tab := 0) -> void:
	_held_left = false
	_held_right = false
	_teardown_overlay(false)
	nav_stack.clear()
	var dlg := VisitorDialog.new()
	dlg.setup(v, start_tab)
	dlg.closed.connect(close_modal)
	dlg.open_commissions.connect(open_device.bind("journey"))
	overlay = dlg
	modal_id = "visitor"
	hud.visible = false
	UI.place(self, overlay, UI.RECT, Control.MOUSE_FILTER_STOP)
	Sound.fx("open")

func _open_surface_shop(shop_data: Dictionary, visitor: Dictionary = {}) -> void:
	_held_left = false
	_held_right = false
	_teardown_overlay(false)
	nav_stack.clear()
	var m := Market.new()
	m.setup(null, shop_data)
	m.closed.connect(close_modal)
	overlay = m
	modal_id = "market"
	hud.visible = false
	UI.place(self, overlay, UI.RECT, Control.MOUSE_FILTER_STOP)
	Sound.fx("open")

func rebuild() -> void:
	UI.clear(hud)
	hud.visible = not is_instance_valid(overlay) or modal_id == "tutorial_mask"
	_hud_sig = _hud_signature()
	Ground.render(self)
	_attach_range_overlay()
	StoryFlow.attach_camp_story_chip(self)
	_attach_relay_drop_pill()

func _attach_range_overlay() -> void:
	if not is_instance_valid(hud) or camp_dummies == null:
		return
	var layer := UI.layer(hud, UI.RECT)
	layer.name = "CampRangeOverlay"
	layer.draw.connect(func():
		if camp_dummies == null or is_instance_valid(overlay):
			return
		var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
		var jy: float = float(view.jump_y) if is_instance_valid(view) else 0.0
		var anim_t: float = float(view.t) if is_instance_valid(view) else 0.0
		camp_dummies.draw_hud_overlay(layer, surf, jy, anim_t)
	)

func _cycle_drop_relay() -> void:
	var unlocked: Array = StratumRelays.unlocked_list(Game.s)
	if unlocked.is_empty():
		return
	var options: Array = [""]
	options.append_array(unlocked)
	var world: Dictionary = Game.s.get_or_add("world", {})
	var cur := str(world.get("drop_relay", ""))
	var idx := options.find(cur)
	var next_id := str(options[(idx + 1) % options.size()])
	world["drop_relay"] = next_id
	Sound.fx("select")
	Game.save_game()
	rebuild()

func _attach_relay_drop_pill() -> void:
	if Game.s.evening or not is_instance_valid(hud):
		return
	var unlocked: Array = StratumRelays.unlocked_list(Game.s)
	if unlocked.is_empty():
		return
	var world: Dictionary = Game.s.get_or_add("world", {})
	var drop_id := str(world.get("drop_relay", ""))
	if not drop_id.is_empty() and drop_id not in unlocked:
		drop_id = ""
		world["drop_relay"] = ""
	var label_txt := "速降: 地表井口" if drop_id.is_empty() else ("速降: " + StratumRelays.short_label(drop_id))
	var tip_txt := "点击切换下井速降点（已激活 %d / 15 处地层锚点）" % unlocked.size()
	var pill := Ink.key(hud, Rect2(1114, 634, 288, 38), _cycle_drop_relay, tip_txt, func(b: Button):
		var pressed := b.button_pressed
		var hot := b.is_hovered()
		var active_drop := not drop_id.is_empty()
		var bg := Color("e2cfab") if pressed else (Color("fff6e0f8") if hot else Color("f6ead0f0"))
		var rim := Color("16695ef0") if active_drop else (Color("c98b32f0") if hot else Color("8a6642c8"))
		var st := UI.box(bg, rim, 9, 2 if hot or active_drop else 1, 1 if pressed else 2)
		st.anti_aliasing = true
		st.corner_detail = 6
		b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
		if not pressed:
			b.draw_line(Vector2(10, 2), Vector2(b.size.x - 10, 2), Color("fffaf084"), 1.0)
		var dy := 1.0 if pressed else 0.0
		var dot_col := Color("16695e") if active_drop else Color("9a520d")
		b.draw_circle(Vector2(18.0, 19.0 + dy), 4.5, dot_col)
		if active_drop:
			b.draw_circle(Vector2(18.0, 19.0 + dy), 2.1, Color("84f7e4"))
		Ink.text(b, Vector2(28.0, 25.0 + dy), label_txt, 16, Color("165a52") if active_drop else Color("3b2514"), 234.0, UI.CENTER, false)
		Ink.text(b, Vector2(262.0, 25.0 + dy), "▸", 15, Color("8a6642") if not hot else Color("b06012"), 18.0, UI.CENTER, false)
	)
	pill.name = "RelayDropPill"

func _teardown_overlay(clear_visitor := true) -> void:
	_held_left = false
	_held_right = false
	_close_dialogue()
	if clear_visitor:
		active_visitor_uid = ""
		if is_instance_valid(view):
			view.talking_uid = ""
	if is_instance_valid(overlay):
		overlay.hide()
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		remove_child(overlay)
		overlay.queue_free()
		overlay = null

func _snapshot_overlay() -> Dictionary:
	if not is_instance_valid(overlay) or modal_id in ["", "haul", "skip", "market", "visitor", "story_comic", "tutorial_mask", "story_quest"]:
		return {}
	if modal_id == "workshop":
		return {"kind": "workshop", "page": overlay.page, "pick": overlay.pick.duplicate()}
	if modal_id == "protection":
		return {"kind": "device", "id": "protection", "selected": overlay.selected}
	return {"kind": "device", "id": modal_id}

func _restore_overlay(entry: Dictionary) -> void:
	if entry.get("kind", "") == "workshop":
		_mount_book(int(entry.get("page", 0)), "", entry.get("pick", []))
	else:
		_mount_device(str(entry.get("id", "")), entry)

func _navigate_child(dest: String) -> void:
	if dest == "gear":
		open_book(0, "", true)
	else:
		open_device(dest, true)

func open_record(section: int) -> void:
	if not Game.s.world.get("journey", false): return
	open_device("journey")
	overlay._open(section)
	for i in overlay.rows.size():
		if not overlay.rows[i].get("done", false):
			overlay._choose(i)
			break


func _combat_return(id: String) -> void:
	if not nav_stack.is_empty() and nav_stack.back().get("id", "") == "protection":
		var entry: Dictionary = nav_stack.pop_back()
		entry.selected = id
		_teardown_overlay()
		_restore_overlay(entry)
		return
	open_device("protection", true)
	if modal_id == "protection": overlay._select(id)


func _supply_report(key: String) -> void:
	if not Game.s.world.get("journey", false): return
	open_device("journey", true)
	overlay._open(4)
	# The ready list is re-sorted every visit. Match the same commission,
	# never a stale list index. Payment is still a separate player choice.
	var row: int = overlay.rows.find_custom(func(order): return order.key == key)
	if row >= 0: overlay._choose(row)


func open_device(which: String, push_parent := false) -> void:
	if which == "gear":
		open_book(0, "", push_parent)
		return
	var from_bench := which == "life_support" and modal_id == "protection"
	var part: String = overlay.selected if from_bench else "bit"
	if push_parent and is_instance_valid(overlay) and modal_id not in ["", "haul", "skip", "market"]:
		if not nav_stack.is_empty() and nav_stack.back().get("kind", "") == "device" and nav_stack.back().get("id", "") == which:
			var back_entry: Dictionary = nav_stack.pop_back()
			_teardown_overlay()
			_restore_overlay(back_entry)
			return
		var snap := _snapshot_overlay()
		if not snap.is_empty(): nav_stack.append(snap)
	elif not push_parent:
		nav_stack.clear()
	_teardown_overlay()
	_mount_device(which, {"from_bench": from_bench, "part": part})


func _mount_device(which: String, opts: Dictionary = {}) -> void:
	var from_bench: bool = bool(opts.get("from_bench", false))
	var part: String = str(opts.get("part", "bit"))
	if which == "explore":
		overlay = preload("res://game/screen/explore_hub.gd").new()
		overlay.navigate.connect(_navigate_child)
		overlay.district_step.connect(func(dx):
			close_modal(false)
			change_district(dx)
		)
		overlay.closed.connect(close_modal)
	elif which == "chapters":
		if not Game.s.world.has("journey"): return
		overlay = preload("res://game/screen/chapter_book.gd").new()
		overlay.wilds.connect(open_device.bind("wilds", true))
		overlay.convoy.connect(open_device.bind("convoy", true))
		overlay.closed.connect(close_modal)
		overlay.berth.connect(_berth)
		overlay.supply.connect(_outfit_for_site)
	elif which == "reef":
		if not Game.s.world.get("journey", false): return
		overlay = preload("res://game/screen/reef_book.gd").new()
		overlay.tides.connect(open_device.bind("wilds", true))
		overlay.closed.connect(close_modal)
		overlay.berth.connect(_berth)
		overlay.supply.connect(_outfit_for_site)
	elif which == "wilds":
		if not Game.s.world.get("journey", false): return
		overlay = preload("res://game/screen/tidebook.gd").new()
		overlay.reef.connect(open_device.bind("reef", true))
		overlay.journal.connect(open_device.bind("chapters", true))
		overlay.closed.connect(close_modal)
		overlay.berth.connect(_berth)
		overlay.supply.connect(_outfit_for_site)
	elif which == "convoy":
		if not Game.s.world.get("journey", false): return
		overlay = preload("res://game/screen/convoy_ticket.gd").new()
		overlay.journal.connect(open_device.bind("chapters", true))
		overlay.closed.connect(close_modal)
		overlay.berth.connect(_berth)
		overlay.supply.connect(_outfit_for_site)
	elif which == "journey":
		if not Game.s.world.has("journey"): return
		overlay = preload("res://game/screen/journey_log.gd").new()
		overlay.closed.connect(close_modal)
		overlay.berth.connect(_berth)
		overlay.bench.connect(open_device.bind("field_build", true))
	elif which == "field_build":
		if not Game.s.world.has("journey"): return
		overlay = preload("res://game/screen/field_build_bench.gd").new()
		overlay.closed.connect(close_modal)
	elif which == "district":
		if not Game.s.world.has("atlas"): return
		overlay = preload("res://game/screen/relay_log.gd").new()
		overlay.closed.connect(close_modal)
		overlay.relocated.connect(move_to_district)
		overlay.chapters.connect(open_device.bind("chapters", true))
		overlay.journey.connect(open_device.bind("journey", true))
	elif which == "research":
		if not Game.Research.available(Game.s): return
		overlay = preload("res://game/screen/research_board.gd").new()
		overlay.closed.connect(close_modal)
	elif which == "life_support":
		if not Game.s.world.get("journey", false): return
		overlay = preload("res://game/screen/life_support.gd").new()
		overlay.from_bench = from_bench
		overlay.protection.connect(_combat_return.bind(part))
		overlay.closed.connect(close_modal)
	elif which == "protection":
		if not Game.s.world.has("continent"): return
		overlay = preload("res://game/screen/outfit_shop.gd").new()
		if opts.has("selected"): overlay.selected = str(opts.selected)
		overlay.source_requested.connect(_parts_source)
		overlay.report_requested.connect(_supply_report)
		overlay.combat_requested.connect(open_device.bind("life_support", true))
		overlay.closed.connect(close_modal)
	elif which == "outfit":
		overlay = preload("res://game/screen/outfit.gd").new()
		overlay.setup(Game.s.look)
		overlay.accepted.connect(_change_style)
		overlay.cancelled.connect(close_modal)
	else:
		overlay = Device.new()
		overlay.setup(null, which)
		overlay.closed.connect(close_modal)
		overlay.navigate.connect(_navigate_child)
	modal_id = which
	hud.visible = false
	UI.place(self, overlay, UI.RECT, Control.MOUSE_FILTER_STOP)
	Sound.fx("open")

func _change_style(value: int) -> void:
	Game.s.look = value
	Game.save_game()
	close_modal(true)

func _goal() -> Array:
	var s := Game.s
	if s.mode == "endless" and s.world.has("law_seed") and s.protected_sky and not s.evening:
		for letter in Game.PlanetStories.entries(s):
			if not letter.done and not letter.locked:
				var note: String = letter.hint + "   P  星闻"
				if Game.can_leave(): note += "    船坞可启航"
				return [letter.icon, letter.title, note, 7]
	if Game.can_leave():
		return ["compass", "可以启航了", "前往船坞查看航线。启航后，下一站的店面要重新布置。"]
	var mainland: bool = s.world.has("continent")
	if mainland and not s.protected_sky:
		var sky: Dictionary = Game.Records.db().skies[s.climate]
		return ["guard", "风暴避险  " + sky.module, "机库装好%s后恢复接驳。没有防护时仍可给当地人供应应急餐。" % sky.module]
	if mainland and s.evening and s.clues < 3:
		var amount := Game.local_food_count()
		if amount > 0:
			var lead := "第三条情报还需要星际来客。" if s.clues == 2 else "当晚可获一条情报。"
			return ["dinner", "今日鲜货 %d 份" % amount, "回到飞船旁开店营业，招待三位客人可得一份星酵。" + lead]
		if s.clues > 0:
			return ["dinner", "晚市整备补给", "今晚可以赚星币。明日带回灯菇或蟹肉做招牌，继续打听情报。"]
	if mainland and s.mode == "endless" and s.clues == 0:
		return ["compass", "第 %d 站 巡回餐厅" % s.visited, "带回本星鲜货做晚餐，赚取星酵。也可留下挑战守卫。"]
	if s.mode == "endless" and s.clues == 0:
		return ["compass", "第 %d 站 巡回餐厅" % s.visited, "经营换星酵，在船坞提炼燃料后换星。也可留下挑战守卫。"]
	if s.evening and s.clues < 2:
		return ["dinner", "听听食客的故事", "返回飞船旁开店营业，招待三位客人打听古门线索。"]
	if s.clues == 0:
		return ["drill", "第一顿晚餐", "在飞船周围按 Enter 下井采灯菇和铜矿。R 返航。"]
	if s.clues == 1 and mainland:
		return ["signal", "古门传闻 1/3", "带回今日食材做晚餐，招待三位客人。机库需要岩板 2、铜矿 2 和 75 星币。"]
	if s.clues == 1:
		return ["signal", "古门传闻 1/3", "服务 3 人。机库需岩板 2、铜矿 2 和 75 星币。"]
	if s.clues == 2 and s.shop.hangar == 0:
		return ["hangar", "把机库修起来", "到「餐厅」装机库，星际客人才会来。"]
	if s.clues == 2 and mainland:
		return ["signal", "星际来客 2/3", "用今日收获做晚餐，招待至少三人，其中一位要来自太空。"]
	if s.clues == 2:
		return ["signal", "星际来客 2/3", "有机库了。今晚招待一位星际客人，并让至少 3 位食客满意。"]
	if s.mode == "story" and s.world.get("district", 0) > 0 and s.repaired == 3 and not Game.Districts.home_clear(s):
		return ["core", "返回着陆坡", "还需击败着陆坡的古门守卫。从地表返回着陆坡，再从古门进入。"]
	if Game.Districts.needs_route(s):
		var next := Game.Journey.recommended(s)
		var limit := preload("res://game/core/outfit.gd").depth_limit(s)
		if s.repaired == 3 or limit >= Game.Journey.DEPTHS[next]:
			return ["signal", "黑匣子 " + Game.Journey.TITLES[next], Game.Journey.HINTS[next] + "   P"]
	if s.mode == "story" and s.repaired == 3 and Game.Districts.home_clear(s):
		return ["fuel", "离港燃料", "航道已打通。用星酵提炼燃料后启航。"]
	if not s.boss_dead:
		if mainland and s.mode == "story" and s.repaired < 3:
			var next_hunt := Game.gate_depth()
			for depth in Game.PARTS:
				if s.repaired <= Game.PARTS.keys().find(depth) and Game.count(Game.PARTS[depth]) == 0:
					next_hunt = depth
					break
			var kit = preload("res://game/core/outfit.gd")
			var bit := kit.level(s, "bit")
			if kit.depth_limit(s) < next_hunt:
				if bit == 4 and Game.count("antitoxin") == 0:
					if kit.level(s, "mask") == 0:
						return ["repair", "缺少防毒面具", "在井下防护中制作面具，才能采集毒沼琥珀。"]
					return ["signal", "毒沼琥珀", "下潜至 %d 米探索毒沼寻找琥珀。" % Game.depth_meters(188)]
				if kit.shortage("bit", "carapace") > 0:
					if s.world.has("journey") and Game.Journey.DRILLS.has(bit + 1):
						var clue: int = Game.Journey.DRILLS[bit + 1]
						return ["signal", "黑匣子 " + Game.Journey.TITLES[clue], Game.Journey.HINTS[clue] + " 取得配方后可用模组代替甲核。"]
					return ["repair", "再取一枚甲核", "重战已发现的地层首领获取甲核（次日可再战）。"]
				return ["armor", "深层抗压罩 %d 级" % (bit + 1), "当前抗压罩只能抵达 %d 米。打开井下防护查看材料。" % Game.depth_meters(kit.depth_limit(s))]
			if Game.attr("rope") < next_hunt + 4:
				if not Game.upgrade_lock_reason("rope").is_empty():
					return ["rope", "交付主线委托", Game.upgrade_lock_reason("rope")]
				return ["rope", "升级牵引绳", "下一站在地下 %d 米。为绕过岩层留出余量。" % Game.depth_meters(next_hunt)]
			if Game.PARTS.has(next_hunt):
				var part: String = Game.PARTS[next_hunt]
				for order in Game.Commissions.offers(s):
					if order.ready and order["items"].has(part):
						return ["repair", Game.item_name(part), "黑匣子 → 委托，选择「" + order.title + "」的物资回报。"]
				return ["repair", Game.item_name(part), Game.bounty(next_hunt)]
		var gate := Cave.vault_column(Game.cave_seed(), s.world.has("continent"))
		var where := "%s %d 米" % ["西" if gate < 0 else "东", absi(gate)]
		if Game.attr("rope") < Game.gate_depth() + 12:
			if not Game.upgrade_lock_reason("rope").is_empty():
				return ["rope", "交付主线委托", Game.upgrade_lock_reason("rope")]
			return ["rope", "古门在地下 %d 米" % Game.depth_meters(Game.gate_depth()), "延长牵引绳，在飞船旁下井深入探明古门位置。"]
		return ["core", "古门入口 " + where, Game.Records.row(s.warden).counter]
	if s.repaired < 3:
		if Game.count("core") == 0:
			return ["pack", "找回地心焰", "沿原路下井，按 M 查找遗失包。靠近物资后按 E 拾取。"]
		return ["repair", "重燃引擎 %d/3" % s.repaired, "到船坞完成维修。材料可通过探索或向地表/井下商人限量购买。"]
	if mainland:
		return ["fuel", "下一站的燃料", "用当天带回的食材招待客人。一份星酵可在船坞提炼两格燃料。"]
	return ["fuel", "下一站的燃料", "每服务 3 位客人能获得一份星酵。在船坞用它提炼 2 格燃料。"]


func open_goal(next: Array) -> void:
	if next.size() > 3:
		open_record(int(next[3]))
		return
	var title := str(next[1]) if next.size() > 1 else ""
	if title == "交付主线委托":
		StoryFlow.open_story_quest_dialog(self)
	elif title.begins_with("黑匣子"):
		open_device("journey")
	elif title.begins_with("深层抗压罩") or title.contains("防毒面具"):
		open_device("protection")
	elif title.begins_with("升级牵引绳") or title.begins_with("古门在地下"):
		if not Game.upgrade_lock_reason("rope").is_empty():
			StoryFlow.open_story_quest_dialog(self)
		else:
			open_book(0, "rope")
	elif title.begins_with("把机库修起来"):
		open_book(1, "hangar")
	elif title.begins_with("风暴避险"):
		open_device("hangar")
	elif title.begins_with("可以启航") or title.begins_with("离港燃料") or title.begins_with("重燃引擎") or title.begins_with("下一站的燃料"):
		open_book(3)
	elif Game.s.evening and (title.begins_with("今日鲜货") or title.begins_with("晚市") or title.begins_with("听听食客")):
		_open_restaurant_check()
	else:
		open_book(4)


func _pause() -> void:
	Game.menu_requested.emit("pause")

func _manual() -> void:
	Game.menu_requested.emit("help")

func stops() -> Array[int]:
	var s := Game.s
	var radius := Cave.dimensions(Game.cave_seed(), s.world.continent.story).x / 2 if s.world.has("continent") else 48
	return Cave.docks(radius)

func change_district(direction: int) -> void:
	var count := Game.Districts.unlocked(Game.s)
	if not count or Game.s.evening: return
	var index := posmod(int(Game.s.world.district) + direction, count + 1)
	move_to_district(index, signi(direction))


func move_to_district(index: int, aim_dir := 0) -> void:
	var count := Game.Districts.unlocked(Game.s)
	if not count or Game.s.evening: return
	var old := int(Game.s.world.district)
	if index == old or index < 0 or index > count: return
	var departure := Game.cave_seed()
	if not Game.move_district(index): return
	SurfaceWorld.ensure(Game.s, Game.cave_seed())
	view.transfer(departure, aim_dir if aim_dir != 0 else (1 if index > old else -1))
	if is_instance_valid(overlay) and modal_id == "district":
		close_modal(false)
	else:
		rebuild()


func _parts_source(index: int, choice: int) -> void:
	open_device("chapters", true)
	overlay._select(index)
	if overlay.preview != choice: overlay._toggle()


func _outfit_for_site(id: String) -> void:
	if id == "rope":
		open_book(0, "rope", true)
	else:
		open_device("protection", true)
		overlay._select(id)


func _berth(shaft: int) -> void:
	if Game.s.evening: return
	view.move_to(shaft)
	close_modal(false)


func _drive(_dx: int) -> void:
	pass

func open_book(index: int, section: String = "", push_parent := false) -> void:
	if is_instance_valid(overlay) and modal_id == "workshop" and not push_parent:
		overlay.select(index, section)
		return
	if push_parent and is_instance_valid(overlay) and modal_id not in ["", "haul", "skip", "market"]:
		if not nav_stack.is_empty() and nav_stack.back().get("kind", "") == "workshop":
			var back_entry: Dictionary = nav_stack.pop_back()
			_teardown_overlay()
			_restore_overlay(back_entry)
			if section != "" or index != overlay.page:
				overlay.select(index, section)
			return
		var snap := _snapshot_overlay()
		if not snap.is_empty(): nav_stack.append(snap)
	elif not push_parent:
		nav_stack.clear()
	_teardown_overlay()
	_mount_book(index, section)

func _mount_book(index: int, section: String = "", saved_pick: Array = []) -> void:
	overlay = Workshop.new()
	modal_id = "workshop"
	if not saved_pick.is_empty() and saved_pick.size() == overlay.pick.size():
		overlay.pick = saved_pick.duplicate()
	UI.place(self, overlay, UI.RECT, Control.MOUSE_FILTER_STOP)
	overlay.closed.connect(close_modal)
	overlay.navigate.connect(_navigate_child)
	overlay.report_requested.connect(_supply_report)
	overlay.select(index, section)
	Sound.fx("open")

func close_modal(pop_stack := true) -> void:
	var was_modal := modal_id
	var was_haul := was_modal == "haul"
	_teardown_overlay()
	if was_haul:
		Game.s.debrief = {}
		Game.save_game()
	modal_id = ""
	if pop_stack and not nav_stack.is_empty():
		var parent: Dictionary = nav_stack.pop_back()
		_restore_overlay(parent)
		return
	nav_stack.clear()
	rebuild()
	if was_modal in ["haul", "workshop", "story_quest", "visitor"]:
		StoryFlow.check_camp_triggers(self)

func _open_restaurant_check() -> void:
	if is_instance_valid(overlay):
		return
	if not SurfaceWorld.near_ship(Game.s):
		Sound.fx("deny")
		Game.notice("需返回飞船旁才能营业（距飞船 %d m）" % SurfaceWorld.ship_distance(Game.s))
		return
	if SurfaceWorld.is_open_hour(Game.s):
		Game.start_dinner()
	else:
		_skip_prompt()

func _primary() -> void:
	if Game.s.evening:
		_open_restaurant_check()
	else:
		var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
		var lim := int(SurfaceWorld.APRON_LIMIT)
		# Only snap site_x to physical apron coordinates when not programmatically targeted at a deep chapter column
		if absi(int(Game.s.site_x)) <= lim:
			Game.s.site_x = clampi(roundi(float(surf.player_x)), -lim, lim)
		Game.start_dive()

func _skip_prompt() -> void:
	if is_instance_valid(overlay):
		return
	if SurfaceWorld.is_open_hour(Game.s):
		Game.start_dinner()
		return
	_held_left = false
	_held_right = false
	_close_dialogue()
	overlay = UI.layer(self, UI.RECT, true)
	modal_id = "skip"
	UI.swatch(overlay, UI.RECT, Color("1a120ac0"))
	var p := UI.layer(overlay, Rect2(376, 232, 688, 344))
	Ink.backplate(p, Rect2(Vector2.ZERO, p.size), .94)
	var now_str := SurfaceWorld.time_text(int(SurfaceWorld.ensure(Game.s, Game.cave_seed()).minutes))
	UI.label(p, "提前开店营业？", Rect2(40, 32, 608, 52), 32, Ink.Gold)
	UI.paragraph(p, "当前时间 %s，尚未进入晚市。\n提前营业收摊后将直接结束今日。" % now_str, Rect2(40, 102, 608, 114), 21, Ink.Fog)
	UI.button(p, "继续整备", Rect2(44, 246, 276, 62), close_modal)
	UI.button(p, "确认提前营业", Rect2(364, 246, 280, 62), Game.start_dinner, "primary")

func _debrief() -> void:
	_teardown_overlay()
	nav_stack.clear()
	hud.visible = false
	overlay = UI.layer(self, UI.RECT, true)
	modal_id = "haul"
	var data: Dictionary = Game.s.debrief
	UI.swatch(overlay, UI.RECT, Color("1a120ac0"))
	var p := UI.layer(overlay, Rect2(240, 118, 960, 574))
	Ink.backplate(p, Rect2(Vector2.ZERO, p.size), .94)
	UI.icon(p, "heart" if data.dead else "pack", Vector2(64, 58), 4)
	UI.label(p, "克隆舱已激活" if data.dead else "返航清单", Rect2(108, 25, 450, 60), 31, Ink.Pink if data.dead else Ink.Aqua)
	UI.label(p, "本次最深  %d 米" % Game.depth_meters(int(data.depth)), Rect2(576, 38, 296, 40), 21, Ink.Fog, UI.RIGHT)
	Instruments.key(p, "close", Rect2(890, 22, 52, 54), close_modal, "关闭    Esc", "", "plain", 1.15).name = "CloseHaul"
	UI.swatch(p, Rect2(38, 106, 884, 2), Color("8b67405c"))
	if data.dead:
		var lost: Array = Game.s.world.get("lost", [])
		var note := "背包留在了井下。"
		if not lost.is_empty():
			var pt: Dictionary = lost.back()
			note = "遗失包  横坐标 %d  地下 %d 米" % [pt.x, Game.depth_meters(int(pt.y))]
		UI.paragraph(p, note, Rect2(52, 152, 840, 168), 24, Ink.White)
	elif data.haul.is_empty():
		UI.paragraph(p, "空手返航，井道已记录。", Rect2(52, 152, 840, 157), 24, Ink.White)
	else:
		# Scrollable loot sheet (replaces pagination)
		var scroll := ScrollContainer.new()
		scroll.name = "HaulScroll"
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		UI.place(p, scroll, Rect2(38, 122, 884, 258), Control.MOUSE_FILTER_PASS)
		var grid := GridContainer.new()
		grid.columns = 3
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 10)
		scroll.add_child(grid)
		for id in data.haul.keys():
			var card := Panel.new()
			card.custom_minimum_size = Vector2(280, 62)
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var st := UI.box(Color("fbf1daea"), Color("8a664288"), 10, 1)
			card.add_theme_stylebox_override("panel", st)
			grid.add_child(card)
			var tex := Art.texture(id)
			if tex:
				var face := TextureRect.new()
				face.texture = tex
				face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				UI.place(card, face, Rect2(10, 8, 46, 46))
			else:
				UI.icon(card, id, Vector2(33, 31), 2.8)
			UI.label(card, Game.item_name(id), Rect2(64, 7, 156, 28), 19, Ink.White)
			UI.label(card, "×%d" % data.haul[id], Rect2(214, 15, 56, 32), 21, Ink.Gold, UI.RIGHT)
		UI.label(p, "已入仓 %d 种" % data.haul.size(), Rect2(42, 386, 480, 30), 17, Ink.Fog)
	if not data.dead and Game.s.world.has("atlas"):
		var s := Game.s
		var D = preload("res://game/core/districts.gd")
		var Meals = preload("res://game/core/shore_suppers.gd")
		var Hearth = preload("res://game/world/hearth.gd")
		var scan := D.survey(s)
		var order := Meals.request(s)
		var note_text := ""
		var note_col := Ink.Fog
		var note_tip := ""
		if not order.is_empty() and int(order.get("left", 1)) == 0:
			var dish_name: String = Game.recipes()[order.dish].name
			var fresh_ready: bool = Meals.fresh_for(order.dish)
			note_col = Ink.Gold if fresh_ready else Ink.Pink
			note_text = "深井饭盒就绪：今晚供应当日鲜味「%s」可收来信" % dish_name if fresh_ready else "深井饭盒就绪：需当日鲜料烹饪「%s」才可收信" % dish_name
			note_tip = "餐厅将自动精选最佳鲜味菜单。"
		elif scan.tier == 0 and scan.seats.size() >= 4 and scan.n >= 3 and scan.food.is_empty():
			note_col = Ink.Aqua
			note_text = "信标即将点亮：今晚供应一份当日鲜味即可点亮「%s」" % D.NAMES[int(s.world.district)]
			note_tip = "打烊结算后点亮本区信标。"
		else:
			note_text = "%s  井口 %d/4  发现 %d/3  遗灶复燃 %d 处" % [D.NAMES[int(s.world.district)], scan.seats.size(), scan.n, Hearth.score(s.world)]
			note_tip = "按 M 打开深井记录查看本区详情与 24 区航灯总览。"
		var fitted := preload("res://game/core/inlays.gd").report(s)
		if not fitted.is_empty():
			var names := PackedStringArray()
			var notes := PackedStringArray()
			for row in fitted:
				names.append(row[0])
				notes.append("%s  %s  %s  %s" % row)
			note_text = L10n.t("已镶入") + "   " + "  ".join(names)
			note_col = Ink.Gold
			note_tip = "\n".join(notes) + "\n" + note_text if names.size() > 3 else "\n".join(notes)
		var strip := UI.label(p, note_text, Rect2(42, 422, 876, 34), 18, note_col)
		UI.tip(strip, note_tip)
	Ink.main(p, Rect2(618, 472, 286, 72), "dinner", "开店营业", Game.start_dinner, "开店营业  Enter")

func handle_back() -> bool:
	if is_instance_valid(dialogue_box):
		_close_dialogue()
		return true
	if not is_instance_valid(overlay):
		return false
	if overlay.has_method("handle_back") and overlay.handle_back():
		return true
	close_modal()
	return true

func _input(e: InputEvent) -> void:
	if not e is InputEventKey or is_instance_valid(overlay) or Game.s.phase != "base":
		return
	var code: Key = e.keycode if e.keycode != KEY_NONE else e.physical_keycode
	var pcode: Key = e.physical_keycode
	if (code in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D] or pcode in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]) and e.pressed:
		# Release focused HUD buttons BEFORE Godot's GUI focus navigation consumes arrow keys.
		var fv := get_viewport()
		if fv and fv.gui_get_focus_owner():
			fv.gui_release_focus()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if not e.pressed or is_instance_valid(overlay) or is_instance_valid(dialogue_box) or Game.s.phase != "base":
			return
		if e.button_index == MOUSE_BUTTON_LEFT or e.button_index == MOUSE_BUTTON_RIGHT:
			var click_pos: Vector2 = get_canvas_transform().affine_inverse() * e.position
			if _is_open_camp_viewport(click_pos):
				if attack_surface(e.button_index == MOUSE_BUTTON_RIGHT, click_pos):
					var vp_m := get_viewport()
					if vp_m:
						vp_m.set_input_as_handled()
		return
	if not e is InputEventKey:
		return
	var code: Key = e.keycode if e.keycode != KEY_NONE else e.physical_keycode
	var pcode: Key = e.physical_keycode
	if code in [KEY_LEFT, KEY_A] or pcode in [KEY_LEFT, KEY_A]:
		_held_left = e.pressed
		if not is_instance_valid(overlay):
			var vp_l := get_viewport()
			if vp_l: vp_l.set_input_as_handled()
			return
	elif code in [KEY_RIGHT, KEY_D] or pcode in [KEY_RIGHT, KEY_D]:
		_held_right = e.pressed
		if not is_instance_valid(overlay):
			var vp_r := get_viewport()
			if vp_r: vp_r.set_input_as_handled()
			return
	if not e.pressed or e.echo:
		return
	var vp := get_viewport()
	if is_instance_valid(overlay):
		if modal_id == "haul" and code == KEY_ENTER:
			if vp: vp.set_input_as_handled()
			Game.start_dinner()
		elif modal_id == "skip" and code == KEY_ENTER:
			if vp: vp.set_input_as_handled()
			Game.start_dinner()
		elif modal_id in ["workshop", "protection", "life_support"]:
			if vp: vp.set_input_as_handled()
			overlay.key_pressed(code)
		return
	if code == KEY_J or pcode == KEY_J:
		if vp: vp.set_input_as_handled()
		attack_surface(false)
		return
	elif code == KEY_K or pcode == KEY_K:
		if vp: vp.set_input_as_handled()
		attack_surface(true)
		return
	elif code == KEY_Q or pcode == KEY_Q:
		if vp: vp.set_input_as_handled()
		swap_camp_weapon()
		return
	if code >= KEY_1 and code <= KEY_5:
		if vp: vp.set_input_as_handled()
		open_book(code - KEY_1)
		return
	match code:
		KEY_SPACE:
			if vp: vp.set_input_as_handled()
			jump_surface()
		KEY_ENTER:
			if vp: vp.set_input_as_handled()
			_primary()
		KEY_N:
			if vp: vp.set_input_as_handled()
			_open_restaurant_check()
		KEY_E:
			if vp: vp.set_input_as_handled()
			interact_surface()
		KEY_M:
			if vp: vp.set_input_as_handled()
			open_device("district")
		KEY_Z:
			if vp: vp.set_input_as_handled()
			open_device("field_build")
		KEY_6:
			if vp: vp.set_input_as_handled()
			open_device("life_support")
		KEY_7:
			if vp: vp.set_input_as_handled()
			open_device("reef")
		KEY_8:
			if vp: vp.set_input_as_handled()
			open_device("wilds")
		KEY_P:
			if vp: vp.set_input_as_handled()
			open_device("journey")
		KEY_R:
			if vp: vp.set_input_as_handled()
			open_record(4)
		KEY_T:
			if vp: vp.set_input_as_handled()
			open_device("research")
		KEY_U:
			if vp: vp.set_input_as_handled()
			open_device("protection")
		KEY_C:
			if vp: vp.set_input_as_handled()
			open_device("chef")
		KEY_B:
			if vp: vp.set_input_as_handled()
			open_device("pack")
		KEY_H:
			if vp: vp.set_input_as_handled()
			open_device("medals")
		KEY_G:
			if vp: vp.set_input_as_handled()
			open_device("book")
		KEY_V:
			if vp: vp.set_input_as_handled()
			open_device("hangar")
		KEY_I:
			if vp: vp.set_input_as_handled()
			open_book(2)
		KEY_TAB:
			if vp: vp.set_input_as_handled()
			open_book(0)
