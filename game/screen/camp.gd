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
const SurfaceCombat = preload("res://game/world/surface_combat.gd")
const Arsenal = preload("res://game/world/arsenal.gd")
const Market = preload("res://game/screen/market.gd")

var view: Node2D
var hud: Control
var overlay: Control
var dialogue_box: Control
var modal_id := ""
var nav_stack: Array[Dictionary] = []
var combat := SurfaceCombat.new()

var _held_left := false
var _held_right := false
var _held_attack := false
var _time_acc := 0.0
var _hazard_cd := 0.0
var _stall_warned := false
var _hud_sig := ""

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	SurfaceWorld.ensure(Game.s, Game.cave_seed())
	combat.sync_stats()
	combat.ensure_foes(Game.cave_seed(), SurfaceWorld.limit(Game.s))
	view = Surface.new()
	view.combat = combat
	add_child(view)
	hud = UI.layer(self)
	view.instruments.connect(_show_instruments)
	rebuild()
	if not Game.s.debrief.is_empty():
		_debrief()

func _show_instruments(alpha: float) -> void:
	hud.modulate.a = alpha
	hud.visible = alpha > .01 and not is_instance_valid(overlay)

func can_shift_shaft() -> bool:
	return false

func _hud_signature() -> String:
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var rover := SurfaceWorld.ensure_rover(Game.s)
	var z := SurfaceWorld.zone_at(float(surf.player_x))
	var dist := SurfaceWorld.ship_distance(Game.s)
	var near := SurfaceWorld.near_ship(Game.s)
	var mins := int(surf.minutes) / 5
	var rhp := int(roundf(float(rover.hp) / 5.0))
	var rfuel := int(roundf(float(rover.fuel) / 5.0))
	var wep := str(Game.s.get("weapon", "blade"))
	var mag := Arsenal.Magazines.counter(Game.s, wep)
	var med_q := int(Game.s.get("consumables", {}).get("med", 0))
	var bomb_q := int(Game.s.get("consumables", {}).get("bomb", 0))
	var tgt := combat.active_target()
	var t_sig := "%s:%d" % [str(tgt.get("id", "")), ceili(float(tgt.get("hp", 0.0)))] if not tgt.is_empty() else ""
	var prompt_sig := str(view.nearby.get("prompt", "")) if is_instance_valid(view) else ""
	return "%s|%s|%d|%d|%s|%s|%d|%d|%s|%d|%s|%s|%d|%d|%s|%s" % [
		z.id, str(near), dist / 2, mins, str(rover.owned), str(rover.mounted), rhp, rfuel, str(rover.broken),
		ceili(combat.hp), wep, mag, med_q, bomb_q, t_sig, prompt_sig
	]

func _mouse_world_x() -> float:
	if not is_instance_valid(view):
		return NAN
	var mpos := get_local_mouse_position()
	return float(view.cam_x) + (mpos.x / 3.0 - 240.0) / float(Surface.TILE_PX)

func _combat_swap_weapon() -> void:
	combat.swap_weapon()
	rebuild()

func _combat_use_supply(id: String) -> void:
	if combat.use_supply(id, self):
		rebuild()

func combat_attack(aim_wx: float = NAN) -> bool:
	var ok := combat.attack(self, aim_wx)
	if ok:
		rebuild()
	return ok

func _process(dt: float) -> void:
	if Game.s.phase != "base" or is_instance_valid(overlay):
		if is_instance_valid(view):
			view.moving = false
		_held_attack = false
		return
	var left := _held_left
	var right := _held_right
	var fire_held := _held_attack
	# DEV_REPLAY_BEGIN
	if not Game.replay_playing:
		left = left or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
		right = right or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
		fire_held = fire_held or Input.is_key_pressed(KEY_K)
	# DEV_REPLAY_ELSE
	# left = left or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	# right = right or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	# fire_held = fire_held or Input.is_key_pressed(KEY_K)
	# DEV_REPLAY_END
	var dir := int(right) - int(left)
	step_surface(dir, dt)
	if fire_held and combat.is_combat_zone():
		combat.attack(self, _mouse_world_x() if _held_attack else NAN)

func step_surface(dir: int, dt: float) -> void:
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var rover := SurfaceWorld.ensure_rover(Game.s)
	var lim := SurfaceWorld.limit(Game.s)
	if _hazard_cd > 0.0:
		_hazard_cd = maxf(0.0, _hazard_cd - dt)
	if dir != 0:
		_close_dialogue()
		surf.facing = dir
		if rover.owned and rover.mounted and not rover.broken:
			if float(rover.fuel) <= 0.01:
				view.moving = false
				if not _stall_warned:
					_stall_warned = true
					Game.notice("全地形车燃料耗尽，按 F 下车或回船坞补油")
					Sound.fx("deny")
			else:
				_stall_warned = false
				rover.fuel = maxf(0.0, float(rover.fuel) - SurfaceWorld.ROVER_FUEL_BURN * dt)
				surf.player_x = clampf(float(surf.player_x) + float(dir) * SurfaceWorld.ROVER_SPEED * dt, -lim, lim)
				rover.x = float(surf.player_x)
				view.moving = true
				_check_surface_hazards(surf, rover, dir)
		else:
			_stall_warned = false
			surf.player_x = clampf(float(surf.player_x) + float(dir) * SurfaceWorld.WALK_SPEED * dt, -lim, lim)
			view.moving = true
			_check_surface_hazards(surf, rover, dir)
		Game.s.site_x = clampi(roundi(float(surf.player_x)), -int(lim), int(lim))
		if not Game.s.evening and int(surf.minutes) < SurfaceWorld.OPEN_MINUTES:
			_time_acc += dt * 1.65
			if _time_acc >= 1.0:
				var add := int(floorf(_time_acc))
				_time_acc -= float(add)
				surf.minutes = mini(SurfaceWorld.OPEN_MINUTES, int(surf.minutes) + add)
	else:
		view.moving = false
		_stall_warned = false
	combat.tick(self, dt)
	view.nearby = SurfaceWorld.nearby_interactable(Game.s, Game.cave_seed(), view.t)
	var sig := _hud_signature()
	if sig != _hud_sig:
		_hud_sig = sig
		rebuild()

func _check_surface_hazards(surf: Dictionary, rover: Dictionary, _dir: int) -> void:
	if _hazard_cd > 0.0:
		return
	var px := float(surf.player_x)
	var layout := SurfaceWorld.build_layout(Game.cave_seed(), SurfaceWorld.limit(Game.s))
	var mounted := bool(rover.owned and rover.mounted and not rover.broken)
	if mounted:
		for hz in layout.hazards:
			if absf(px - float(hz.x)) <= 1.35:
				_hazard_cd = 1.7
				_damage_rover(rover, 8.0, "驶过崎岖岩障，车辆耐久磨损")
				return
		# Driving ATV into an intact breakable tree/shroom/cactus/crystal rams & snaps it down!
		for prop in layout.flora:
			if not bool(prop.get("breakable", false)):
				continue
			if bool(surf.chopped.get(str(prop.id), false)):
				continue
			if absf(px - float(prop.x)) <= 1.75:
				_chop_flora(prop, 2, true)
				if float(rover.hp) > 12.0:
					rover.hp = maxf(10.0, float(rover.hp) - 2.0)
				return

func _chop_flora(prop: Dictionary, dmg: int = 1, by_rover: bool = false) -> bool:
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var res := SurfaceWorld.hit_flora(Game.s, prop, dmg)
	if res.is_empty():
		return false
	var dir := 1.0 if float(prop.x) >= float(surf.player_x) else -1.0
	if by_rover:
		dir = float(surf.get("facing", 1))
	if is_instance_valid(view):
		view.trigger_flora_hit(prop, dir, bool(res.broken))
	if bool(res.broken):
		Sound.fx("break")
		var loot := str(res.loot)
		if not loot.is_empty():
			Game.give(loot, 1)
			if by_rover:
				Game.notice("全地形车撞断%s，获得 %s ×1" % [str(res.label), Game.item_name(loot)])
			else:
				Game.notice("%s%s，获得 %s ×1" % [str(res.verb), str(res.label), Game.item_name(loot)])
		Game.save_game()
		rebuild()
	else:
		Sound.fx("hit")
	return true

func chop_nearest_tree() -> bool:
	if is_instance_valid(overlay) or Game.s.phase != "base":
		return false
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var prop := SurfaceWorld.nearest_choppable(Game.s, Game.cave_seed(), float(surf.player_x), 3.8)
	if prop.is_empty():
		return false
	return _chop_flora(prop, 1, false)

func _damage_rover(rover: Dictionary, amount: float, msg: String) -> void:
	rover.hp = maxf(0.0, float(rover.hp) - amount)
	if is_instance_valid(view):
		view.flash_hit()
	if float(rover.hp) <= 0.01:
		rover.hp = 0.0
		rover.broken = true
		rover.mounted = false
		Sound.fx("break")
		Game.notice("全地形车已损毁，请前往船坞修复或重新铸造")
		Game.save_game()
		rebuild()
	else:
		Sound.fx("hit")
		Game.notice(msg + "（剩余 %d%%）" % roundi(100.0 * float(rover.hp) / maxf(1.0, float(rover.hp_max))))

func _close_dialogue() -> void:
	if is_instance_valid(dialogue_box):
		dialogue_box.queue_free()
		dialogue_box = null

func _show_dialogue(speaker: String, zone: String, line: String) -> void:
	_close_dialogue()
	dialogue_box = UI.layer(self, Rect2(310, 526, 820, 148), true)
	Ink.backplate(dialogue_box, Rect2(Vector2.ZERO, dialogue_box.size), .94)
	Ink.label(dialogue_box, speaker, Rect2(28, 16, 360, 34), 23, Ink.Gold)
	Ink.label(dialogue_box, zone, Rect2(540, 18, 250, 30), 17, Ink.Aqua, UI.RIGHT)
	UI.swatch(dialogue_box, Rect2(26, 54, 768, 2), Color("628da855"))
	UI.paragraph(dialogue_box, line, Rect2(28, 64, 764, 68), 20, Ink.White)
	Ink.label(dialogue_box, "E 继续  /  移动离开", Rect2(560, 118, 232, 24), 14, Ink.Fog, UI.RIGHT)
	Sound.fx("select")

func interact_surface() -> bool:
	if is_instance_valid(overlay) or Game.s.phase != "base":
		return false
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var hit := SurfaceWorld.nearby_interactable(Game.s, Game.cave_seed(), view.t)
	if hit.is_empty():
		return false
	match str(hit.type):
		"shop":
			_close_dialogue()
			_open_surface_shop(hit.data)
			return true
		"npc":
			var npc: Dictionary = hit.data
			var idx := int(surf.talked.get(npc.id, 0))
			var lines: Array = npc.lines
			var line := str(lines[idx % lines.size()])
			surf.talked[npc.id] = idx + 1
			_show_dialogue(str(npc.name), str(npc.zone), line)
			return true
		"wildlife":
			var w: Dictionary = hit.data
			surf.foraged[w.id] = true
			var loot := str(w.loot)
			if not loot.is_empty():
				Game.give(loot, 1)
				Game.notice("%s很亲人，拾获 %s ×1" % [str(w.name), Game.item_name(loot)])
				Sound.fx("pickup")
				Game.save_game()
			return true
		"flora":
			return _chop_flora(hit.data, 1, false)
		"rover_broken":
			Game.notice("全地形车已损毁，请前往船坞修复或重新铸造")
			Sound.fx("deny")
			return true
		"rover":
			return toggle_rover()
	return false

func toggle_rover() -> bool:
	if is_instance_valid(overlay) or Game.s.phase != "base":
		return false
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var rover := SurfaceWorld.ensure_rover(Game.s)
	if not rover.owned:
		return false
	if rover.mounted:
		rover.mounted = false
		Game.notice("已离开全地形车")
		Sound.fx("select")
		rebuild()
		return true
	if absf(float(surf.player_x) - float(rover.x)) > 6.5:
		return false
	if rover.broken:
		Game.notice("全地形车已损毁，请前往船坞修复或重新铸造")
		Sound.fx("deny")
		return true
	rover.mounted = true
	surf.player_x = float(rover.x)
	Sound.fx("select")
	Game.notice("已驾驶全地形车（A/D 行驶，F 下车）")
	rebuild()
	return true

func _open_surface_shop(shop_data: Dictionary) -> void:
	_held_left = false
	_held_right = false
	_teardown_overlay()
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
	hud.visible = not is_instance_valid(overlay)
	_hud_sig = _hud_signature()
	Ground.render(self)

func _teardown_overlay() -> void:
	_held_left = false
	_held_right = false
	_close_dialogue()
	if is_instance_valid(overlay):
		overlay.hide()
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		remove_child(overlay)
		overlay.queue_free()
		overlay = null

func _snapshot_overlay() -> Dictionary:
	if not is_instance_valid(overlay) or modal_id in ["", "haul", "skip", "market"]:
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
	elif which == "guestbook":
		if not Game.s.world.has("continent"): return
		overlay = preload("res://game/food/regular_book.gd").new()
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
			return ["dinner", "今日鲜货 %d 份" % amount, "回到飞船旁 19:00 营业，招待三位客人可得一份星酵。" + lead]
		if s.clues > 0:
			return ["dinner", "晚市整备补给", "今晚可以赚星币。明日带回灯菇或蟹肉做招牌，继续打听情报。"]
	if mainland and s.mode == "endless" and s.clues == 0:
		return ["compass", "第 %d 站 巡回餐厅" % s.visited, "带回本星鲜货做晚餐，赚取星酵。也可留下挑战守卫。"]
	if s.mode == "endless" and s.clues == 0:
		return ["compass", "第 %d 站 巡回餐厅" % s.visited, "经营换星酵，在船坞提炼燃料后换星。也可留下挑战守卫。"]
	if s.evening and s.clues < 2:
		return ["dinner", "听听食客的故事", "返回飞船旁 19:00 开店，招待三位客人打听古门线索。"]
	if s.clues == 0:
		return ["drill", "第一顿晚餐", "地表自由走动，随时按 Enter 下井采灯菇和铜矿。R 返航。"]
	if s.clues == 1 and mainland:
		return ["signal", "古门传闻 1/3", "带回今日食材做晚餐，招待三位客人。机库需要岩板 2、铜矿 2 和 75 星币。"]
	if s.clues == 1:
		return ["signal", "古门传闻 1/3", "服务 3 人。机库需岩板 2、铜矿 2 和 75 星币。"]
	if s.clues == 2 and s.shop.hangar == 0:
		return ["hangar", "把机库修起来", "到「餐厅」装机库，星际客人才会来，同时解锁全地形车。"]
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
					return ["signal", "毒沼琥珀", "下潜至 72 米探索毒沼寻找琥珀。"]
				if kit.shortage("bit", "carapace") > 0:
					if s.world.has("journey") and Game.Journey.DRILLS.has(bit + 1):
						var clue: int = Game.Journey.DRILLS[bit + 1]
						return ["signal", "黑匣子 " + Game.Journey.TITLES[clue], Game.Journey.HINTS[clue] + " 取得配方后可用模组代替甲核。"]
					return ["repair", "再取一枚甲核", "可重战已发现的地层首领。每位首领次日恢复。甲核可修船，也可升级钻头。"]
				return ["drill", "破层钻头 %d 级" % (bit + 1), "当前钻头只能抵达 %d 米。打开井下防护查看材料。" % kit.depth_limit(s)]
			if Game.attr("rope") < next_hunt + 4:
				return ["rope", "升级牵引绳", "下一站在地下 %d 米。为绕过岩层留出余量。" % next_hunt]
			if Game.PARTS.has(next_hunt):
				var part: String = Game.PARTS[next_hunt]
				for order in Game.Commissions.offers(s):
					if order.ready and order["items"].has(part):
						return ["repair", Game.item_name(part), "黑匣子 → 委托，选择「" + order.title + "」的物资回报。"]
				return ["repair", Game.item_name(part), Game.bounty(next_hunt)]
		var gate := Cave.vault_column(Game.cave_seed(), s.world.has("continent"))
		var where := "%s %d 米" % ["西" if gate < 0 else "东", absi(gate)]
		if Game.attr("rope") < Game.gate_depth() + 12:
			return ["rope", "古门在地下 %d 米" % Game.gate_depth(), "延长牵引绳，可步行到地表%s处直接下井。" % where]
		return ["core", "古门入口 " + where, Game.Records.row(s.warden).counter]
	if s.repaired < 3:
		if Game.count("core") == 0:
			return ["pack", "找回地心焰", "沿原路下井，按 M 查找遗失包。靠近物资后按 E 拾取。"]
		return ["repair", "重燃引擎 %d/3" % s.repaired, "到船坞完成维修。材料可通过探索或向地表/井下商人限量购买。"]
	if mainland:
		return ["fuel", "下一站的燃料", "用当天带回的食材招待客人。一份星酵可在船坞提炼两格燃料。"]
	return ["fuel", "下一站的燃料", "每服务 3 位客人能获得一份星酵。在船坞用它提炼 2 格燃料。"]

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
	var was_haul := modal_id == "haul"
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
		var lim := int(SurfaceWorld.limit(Game.s))
		Game.s.site_x = clampi(roundi(float(surf.player_x)), -lim, lim)
		Game.start_dive()

func _skip_prompt() -> void:
	if is_instance_valid(overlay):
		return
	if not SurfaceWorld.near_ship(Game.s):
		Sound.fx("deny")
		Game.notice("需返回飞船旁才能营业（距飞船 %d m）" % SurfaceWorld.ship_distance(Game.s))
		return
	if SurfaceWorld.is_open_hour(Game.s):
		Game.start_dinner()
		return
	_held_left = false
	_held_right = false
	_close_dialogue()
	overlay = UI.layer(self, UI.RECT, true)
	modal_id = "skip"
	UI.swatch(overlay, UI.RECT, Color("090d1bc4"))
	var p := UI.layer(overlay, Rect2(376, 232, 688, 344))
	Ink.backplate(p, Rect2(Vector2.ZERO, p.size), .94)
	var now_str := SurfaceWorld.time_text(int(SurfaceWorld.ensure(Game.s, Game.cave_seed()).minutes))
	UI.label(p, "提前开店营业？", Rect2(40, 32, 608, 52), 32, Ink.Gold)
	UI.paragraph(p, "当前时间 %s，正式营业时间为晚上 19:00。\n提前开店在收摊后会直接结束今天，每天只能经营一次。" % now_str, Rect2(40, 102, 608, 114), 21, Ink.Fog)
	UI.button(p, "继续探索", Rect2(44, 246, 276, 62), close_modal)
	UI.button(p, "确认提前营业", Rect2(364, 246, 280, 62), Game.start_dinner, "primary")

func _debrief() -> void:
	_teardown_overlay()
	nav_stack.clear()
	hud.visible = false
	overlay = UI.layer(self, UI.RECT, true)
	modal_id = "haul"
	var data: Dictionary = Game.s.debrief
	UI.swatch(overlay, UI.RECT, Color("070c18c4"))
	var p := UI.layer(overlay, Rect2(240, 118, 960, 574))
	Ink.backplate(p, Rect2(Vector2.ZERO, p.size), .94)
	UI.icon(p, "heart" if data.dead else "pack", Vector2(64, 58), 4)
	UI.label(p, "克隆舱已激活" if data.dead else "返航清单", Rect2(108, 25, 480, 60), 31, UI.RED if data.dead else UI.MINT)
	UI.label(p, "本次最深  %d 米" % data.depth, Rect2(640, 38, 278, 40), 21, UI.DIM, UI.RIGHT)
	UI.swatch(p, Rect2(38, 106, 884, 2), Color("5b85a066"))
	if data.dead:
		var lost: Array = Game.s.world.get("lost", [])
		var note := "背包留在了井下。"
		if not lost.is_empty():
			var pt: Dictionary = lost.back()
			note = "遗失包  横坐标 %d  地下 %d 米" % [pt.x, pt.y]
		UI.paragraph(p, note, Rect2(52, 152, 840, 168), 24, UI.CREAM)
	elif data.haul.is_empty():
		UI.paragraph(p, "空手返航，井道已记录。", Rect2(52, 152, 840, 157), 24, UI.CREAM)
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
			var st := UI.box(Color("0f1d30d8"), Color("537d9966"), 10, 1)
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
		UI.label(p, "已入仓 %d 种（可上下滚动查看全部）" % data.haul.size(), Rect2(42, 386, 480, 30), 17, Ink.Fog)
	var near_ship := SurfaceWorld.near_ship(Game.s)
	if not data.dead and not near_ship:
		UI.label(p, "当前位于井口（距飞船 %d m），返回飞船旁即可在 19:00 营业" % SurfaceWorld.ship_distance(Game.s), Rect2(42, 422, 876, 32), 19, Ink.Gold)
	elif not data.dead and Game.s.world.has("atlas"):
		var s := Game.s
		var D = preload("res://game/core/districts.gd")
		var Meals = preload("res://game/core/shore_suppers.gd")
		var Hearth = preload("res://game/world/hearth.gd")
		var scan := D.survey(s)
		var order := Meals.request(s)
		var note_text := ""
		var note_col := UI.SKY
		var note_tip := ""
		if not order.is_empty() and int(order.get("left", 1)) == 0:
			var dish_name: String = Game.recipes()[order.dish].name
			var fresh_ready: bool = Meals.fresh_for(order.dish)
			note_col = Ink.Gold if fresh_ready else UI.AMBER
			note_text = "深井饭盒就绪：今晚供应当日鲜味「%s」可收来信" % dish_name if fresh_ready else "深井饭盒就绪：需当日鲜料烹饪「%s」才可收信" % dish_name
			note_tip = "餐厅将自动精选最佳鲜味菜单。"
		elif scan.tier == 0 and scan.seats.size() >= 4 and scan.n >= 3 and scan.food.is_empty():
			note_col = Ink.Aqua
			note_text = "信标即将点亮：今晚供应一份当日鲜味即可点亮「%s」" % D.NAMES[int(s.world.district)]
			note_tip = "打烊结算后点亮本区信标并记录舰载研究进度。"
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
	Ink.link(p, Rect2(64, 470, 273, 76), "repair", "地表整备", close_modal, "返回地表  Esc", Ink.White, 24)
	if near_ship:
		Ink.main(p, Rect2(618, 472, 286, 72), "dinner", "19:00 营业", Game.start_dinner, "自动开店营业  Enter")
	else:
		Ink.main(p, Rect2(618, 472, 286, 72), "compass", "返回地表", close_modal, "先返回飞船旁再开店  Enter")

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

func _unhandled_input(e: InputEvent) -> void:
	var in_wild: bool = (not is_instance_valid(overlay)) and Game.s.phase == "base" and combat.is_combat_zone()
	if e is InputEventMouseButton:
		var me := e as InputEventMouseButton
		if me.button_index == MOUSE_BUTTON_RIGHT:
			if not me.pressed:
				_held_attack = false
			elif in_wild and is_instance_valid(view):
				_held_attack = true
				combat_attack(_mouse_world_x())
				var vp_rm := get_viewport()
				if vp_rm: vp_rm.set_input_as_handled()
				return
		elif me.pressed and me.button_index == MOUSE_BUTTON_LEFT and not is_instance_valid(overlay) and Game.s.phase == "base" and is_instance_valid(view):
			var click_sx: float = me.position.x / 3.0
			var click_wx: float = float(view.cam_x) + (click_sx - 240.0) / float(Surface.TILE_PX)
			var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
			if absf(click_wx - float(surf.player_x)) <= 7.0:
				var prop := SurfaceWorld.nearest_choppable(Game.s, Game.cave_seed(), click_wx, 2.5)
				if not prop.is_empty() and _chop_flora(prop, 1, false):
					var vp_m := get_viewport()
					if vp_m: vp_m.set_input_as_handled()
					return
			# Outside ship safe zone, left-clicking in the wilds also fires/swings equipped weapon!
			if in_wild and me.position.y > 106.0 and me.position.y < 690.0:
				if combat_attack(click_wx):
					var vp_atk := get_viewport()
					if vp_atk: vp_atk.set_input_as_handled()
					return
	if not e is InputEventKey:
		return
	if e.keycode in [KEY_LEFT, KEY_A]:
		_held_left = e.pressed
		if not is_instance_valid(overlay):
			var vp_l := get_viewport()
			if vp_l: vp_l.set_input_as_handled()
			return
	elif e.keycode in [KEY_RIGHT, KEY_D]:
		_held_right = e.pressed
		if not is_instance_valid(overlay):
			var vp_r := get_viewport()
			if vp_r: vp_r.set_input_as_handled()
			return
	if not e.pressed or e.echo:
		return
	var vp := get_viewport()
	if is_instance_valid(overlay):
		if modal_id == "haul" and e.keycode == KEY_ENTER:
			if vp: vp.set_input_as_handled()
			if SurfaceWorld.near_ship(Game.s):
				Game.start_dinner()
			else:
				close_modal()
		elif modal_id == "skip" and e.keycode == KEY_ENTER:
			if vp: vp.set_input_as_handled()
			Game.start_dinner()
		elif modal_id in ["workshop", "protection", "life_support"]:
			if vp: vp.set_input_as_handled()
			overlay.key_pressed(e.keycode)
		return
	# Combat hotkeys when roaming outside the ship's safe apron
	if in_wild:
		match e.keycode:
			KEY_K:
				if vp: vp.set_input_as_handled()
				combat_attack()
				return
			KEY_SPACE:
				if vp: vp.set_input_as_handled()
				combat.jump()
				return
			KEY_Q:
				if vp: vp.set_input_as_handled()
				_combat_swap_weapon()
				return
			KEY_R:
				if vp: vp.set_input_as_handled()
				if combat.reload_weapon():
					rebuild()
				return
			KEY_1:
				if vp: vp.set_input_as_handled()
				_combat_use_supply("med")
				return
			KEY_3:
				if vp: vp.set_input_as_handled()
				_combat_use_supply("bomb")
				return
	if e.keycode >= KEY_1 and e.keycode <= KEY_5:
		if vp: vp.set_input_as_handled()
		open_book(e.keycode - KEY_1)
		return
	match e.keycode:
		KEY_ENTER, KEY_SPACE:
			if vp: vp.set_input_as_handled()
			_primary()
		KEY_N:
			if vp: vp.set_input_as_handled()
			_open_restaurant_check()
		KEY_E:
			if vp: vp.set_input_as_handled()
			if not interact_surface():
				change_district(1)
		KEY_F:
			if vp: vp.set_input_as_handled()
			if not toggle_rover():
				open_device("chapters")
		KEY_Q:
			if vp: vp.set_input_as_handled()
			change_district(-1)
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
		KEY_9:
			if vp: vp.set_input_as_handled()
			open_device("convoy")
		KEY_P:
			if vp: vp.set_input_as_handled()
			open_device("journey")
		KEY_R:
			if vp: vp.set_input_as_handled()
			open_record(4)
		KEY_T:
			if vp: vp.set_input_as_handled()
			open_device("research")
		KEY_J:
			if vp: vp.set_input_as_handled()
			open_device("guestbook")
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
