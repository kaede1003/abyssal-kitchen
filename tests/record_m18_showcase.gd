extends Node
## Records an 11-chapter playable .akrep showcase covering all M18.1 fixes and
## the core Base -> Dive -> Dinner loop. Every chapter captures a real Game.s
## snapshot and deterministic inputs via Capture so the unmodified release
## binary replays every frame cleanly with zero errors.

const DT := 1.0 / 60.0
const Capture = preload("res://game/replay/capture.gd")
const Camp = preload("res://game/screen/camp.gd")
const Expedition = preload("res://game/world/expedition.gd")
const Dinner = preload("res://game/food/dinner.gd")
const Track = preload("res://game/replay/dive_track.gd")
const Tape = preload("res://game/replay/tape.gd")

var out_path := ""
var cap: Capture
var d
var base_world: Dictionary = {}
var base_save_dir := ""


func _ready() -> void:
	Game.test_mode = true
	Game.settings.motion = true
	Game.settings.hints = true
	Game.settings.large_text = false
	Sound.set_levels(0, 0, 0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_path = arg.trim_prefix("--out=")
	if out_path.is_empty():
		out_path = ProjectSettings.globalize_path("user://replays/AbyssalKitchen-M18-FullCoverage.akrep")
	if FileAccess.file_exists(out_path):
		DirAccess.remove_absolute(out_path)
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())

	base_save_dir = "user://rec-m18-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(base_save_dir)
	Game.storage.folder = base_save_dir

	cap = Capture.new()
	Game.replay_sink = cap

	await _run_all()

	Game.replay_sink = null
	_clear_save_dir()
	await Sound.shutdown()
	get_tree().quit(0)


func _clear_save_dir() -> void:
	if base_save_dir.is_empty() or not DirAccess.dir_exists_absolute(base_save_dir):
		return
	for file in DirAccess.get_files_at(base_save_dir):
		DirAccess.remove_absolute(base_save_dir.path_join(file))
	DirAccess.remove_absolute(base_save_dir)


func _fresh_endless() -> void:
	Game.new_game("endless", 43)
	Game.s.protection = {"bit": 8, "lamp": 3, "rod": 3, "shell": 3, "mask": 3}
	for id in Game.s.gear:
		Game.s.gear[id] = 4
	Game.s.hp_bonus = 60
	Game.s.credits = 600
	Game.s.stock["cap"] = 10
	Game.s.stock["stone"] = 10
	Game.s.stock["ore"] = 8
	Game.s.stock["shroom"] = 6
	Game.s.stock["kelp"] = 6
	Game.s.stock["amber"] = 4
	Game.s.stock["yeast"] = 4
	Game.s.consumables["med"] = 4
	Game.s.consumables["air"] = 4
	Game.s.consumables["bomb"] = 4
	Game.go("base")


func _step_dive(steer: int, down: bool, reel: bool, mine := Vector2.ZERO, shot := Vector2.ZERO, assist := false, jet := false) -> void:
	d.jet_held = jet
	d.advance(DT, steer, down, reel, mine, shot, assist)


func _press_key(code: int) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	d._unhandled_input(e)


func _mount_dive() -> void:
	if is_instance_valid(d):
		remove_child(d)
		d.free()
		d = null
	d = Expedition.new()
	d.size = Vector2(1440, 810)
	add_child(d)
	d.set_physics_process(false)
	d.set_process(false)
	d.sync_save()


func _unmount_dive() -> void:
	if is_instance_valid(d):
		remove_child(d)
		d.free()
		d = null


func _carve_box(x0: int, y0: int, x1: int, y1: int) -> void:
	for x in range(x0 - 1, x1 + 2):
		for y in range(y0 - 1, y1 + 2):
			var border := x < x0 or x > x1 or y < y0 or y > y1
			d.cave._put(x, y, "bedrock" if border else "air")
			var idx: int = y * d.cave.width + d.cave.half_width + x
			d.cave.physics.cut(idx)
			d.cave.physics.liquid.erase(idx)
			d.cave.physics._falls.erase(idx)
			d.cave.physics.falling.erase(idx)
			if idx >= 0 and idx < d.seen.size():
				d.seen[idx] = 1


func _reveal_rect(area: Rect2i) -> void:
	for x in range(area.position.x - 1, area.end.x + 1):
		for y in range(area.position.y - 1, area.end.y + 1):
			if absi(x) <= d.cave.half_width and y >= 0 and y <= d.cave.depth:
				var idx: int = y * d.cave.width + d.cave.half_width + x
				if idx >= 0 and idx < d.seen.size():
					d.seen[idx] = 1


func _put_fluid(x: int, y: int, kind: String, amt: int = -1) -> void:
	var phys = d.cave.physics
	var idx: int = y * d.cave.width + d.cave.half_width + x
	d.cave._put(x, y, kind)
	if kind == "air":
		phys.cut(idx)
		phys.liquid.erase(idx)
		phys._falls.erase(idx)
	else:
		phys.liquid[idx] = phys.FULL if amt < 0 else amt
		phys._falls.erase(idx)
		phys._wake(idx)


func _place_player(cell: Vector2i, anchor_cell: Vector2i) -> void:
	var p: Vector2 = d.center_of(cell)
	var a: Vector2 = d.center_of(anchor_cell)
	d.rope.setup(d.cave, a, maxf(Game.attr("rope"), 600.0), [[p.x, p.y]], false)
	d.vel = Vector2.ZERO
	d.hp = d.hp_max
	d.oxygen = d.air_max
	d.jet_fuel = d.JET_CAPACITY
	d.invincible = 0.0
	d._update_position()
	d.view._focus = d.view._target()
	d.view.cam = d.view._focus.round()


func _begin_chapter(title: String, phase: String) -> void:
	if phase == "dive":
		# Clear transient combat/menu overlays before snapshotting.
		d.card = ""
		d.sync_save()
		Game.s.phase = "dive"
	else:
		Game.s.phase = phase
	# Pause recording sink during chapter begin so begin snapshot is pristine.
	Game.replay_sink = null
	if not cap.begin(phase):
		push_error("Capture begin failed: " + cap.failed)
		get_tree().quit(2)
	cap.part.title = title
	Game.replay_sink = cap


func _end_chapter() -> void:
	if not cap.seal():
		push_error("Capture seal failed: " + cap.failed)
		get_tree().quit(2)
	print("SEALED ", cap.writer.info.parts.back())


func _reset_world_from_base() -> void:
	Game.replay_sink = null
	Game.s = base_world.duplicate(true)
	Game.s.phase = "dive"
	Game.playing = true
	_mount_dive()
	d.fauna.free_guard.grant(d)
	Game.replay_sink = cap


func _run_all() -> void:
	# Prepare a clean base world once for fast consistent chapters.
	Game.replay_sink = null
	_fresh_endless()

	# Ch 1: Base camp opening (~3.5s)
	var camp := Camp.new()
	camp.size = Vector2(1440, 810)
	add_child(camp)
	camp.set_process(false)
	_begin_chapter("基地营地与整备出舱", "base")
	for i in 210:
		cap.fixed_step(camp)
	_end_chapter()
	remove_child(camp)
	camp.free()

	# Start a continental dive to capture our master planet snapshot.
	Game.replay_sink = null
	Game.start_dive()
	_mount_dive()
	d.fauna.free_guard.grant(d)
	base_world = Game.s.duplicate(true)
	Game.replay_sink = cap

	# Ch 2: Steady rope & single-tile jump (dry + shallow puddle) (~11s)
	_ch_rope_and_jump()
	# Ch 3: Falling water stream gravity (~8s)
	_ch_falling_gravity()
	# Ch 4: Massive swamp surge (zero holes + lateral mix) & steady pool surface (~11s)
	_ch_liquid_surge_and_surface()
	# Ch 5: Unsupported vending machine & cache fall + broken animation (~11s)
	_ch_falling_and_broken_shop()
	# Ch 6: Dense deep underground fauna & combat (~10s)
	_ch_deep_fauna_combat()
	# Ch 7: Enlarged quiet ruin refuses boss summoning (~6s)
	_ch_quiet_ruin()
	# Ch 8: Enlarged boss ruin + full 2.4s coalescing + combat (~12s)
	_ch_boss_ruin_coalesce()
	# Ch 9: Warp ruin portal -> isolated 26x13 Rift Arena + boss coalescing (~12s)
	_ch_warp_rift_enter()
	# Ch 10: Rift boss defeat -> return portal opens -> return to ruin (~9s)
	_ch_warp_rift_return()
	# Ch 11: Evening dinner shift showcase (~6s)
	_ch_dinner_shift()

	_unmount_dive()
	Game.replay_sink = null
	var title := "深渊厨房 M18.1 · 全功能覆盖演示"
	if not cap.export_to(out_path, title):
		push_error("Export failed: " + cap.failed)
		get_tree().quit(3)
	var check_tape := Tape.new()
	if not check_tape.open(out_path):
		push_error("Re-open check failed: " + check_tape.error)
		get_tree().quit(4)
	print("RECORDED FULL SHOWCASE · ", out_path)
	print("PARTS: ", check_tape.info.parts.size(), " | TOTAL TICKS: ", check_tape.info.total, " (%.1fs @ 1x)" % (float(check_tape.info.total) / 60.0))
	check_tape.close()
	await get_tree().process_frame


func _ch_rope_and_jump() -> void:
	_reset_world_from_base()
	_carve_box(-38, 12, -16, 22)
	# Clear a 1-tile stone step at x=-29 and shallow puddle from x=-25 to -19.
	d.cave._put(-29, 22, "rock")
	for x in range(-25, -18):
		_put_fluid(x, 22, "water", int(d.cave.physics.FULL * 0.45))
	_place_player(Vector2i(-33, 22), Vector2i(-33, 13))
	# Pre-settle player so Ch 2 starts immediately with steady rope.
	Game.replay_sink = null
	for i in 45:
		d.advance(DT, 0, false, false, Vector2.ZERO)
	d.cave.physics._falls.clear()
	_begin_chapter("绳索稳态与单格跳跃", "dive")
	# Hold still 3.0s -> showcase zero rope trembling.
	for i in 180:
		_step_dive(0, false, false)
	# Walk right toward the 1-tile stone step and press Space to jump over without jetpack.
	for i in 22:
		_step_dive(1, false, false)
	_press_key(KEY_SPACE)
	for i in 48:
		_step_dive(1, false, false)
	# Walk onto dry spot, pause briefly, walk into shallow puddle and jump cleanly!
	for i in 55:
		_step_dive(1, false, false)
	_press_key(KEY_SPACE)
	for i in 55:
		_step_dive(1, false, false)
	# Walk left back into puddle and do one more crisp hop.
	for i in 30:
		_step_dive(-1, false, false)
	_press_key(KEY_SPACE)
	for i in 65:
		_step_dive(0, false, false)
	_end_chapter()


func _ch_falling_gravity() -> void:
	_reset_world_from_base()
	_carve_box(34, 6, 48, 28)
	# Overhead finite-volume reservoir above a 1-tile nozzle at x=42, y=13 so water pours genuinely for ~8s.
	for y in range(7, 13):
		for x in range(36, 48):
			_put_fluid(x, y, "water")
	for x in range(34, 49):
		if x != 42:
			d.cave._put(x, 13, "bedrock")
		else:
			_put_fluid(x, 13, "water")
	# Pre-fill narrow falling column to just above player shelf.
	for y in range(14, 24):
		_put_fluid(42, y, "water", int(d.cave.physics.GRAVITY["water"]))
	# Side ledge for player to walk off into the waterfall.
	d.cave._put(39, 18, "bedrock")
	d.cave._put(40, 18, "bedrock")
	_place_player(Vector2i(40, 17), Vector2i(39, 14))
	_begin_chapter("瀑布下坠与真实重力", "dive")
	# Hold on ledge watching stream pour (1.8s).
	for i in 108:
		_step_dive(0, false, false)
	# Step right into the falling stream -> drops cleanly under gravity!
	for i in 38:
		_step_dive(1, false, false)
	for i in 120:
		_step_dive(0, false, false)
	# Move left out of shaft and reel up slightly, then drop right in again!
	for i in 45:
		_step_dive(-1, false, true)
	for i in 45:
		_step_dive(1, false, false)
	for i in 110:
		_step_dive(0, false, false)
	_end_chapter()


func _ch_liquid_surge_and_surface() -> void:
	_reset_world_from_base()
	# Left chamber (x=54..68): thick swamp pouring beside standing water bank -> lateral mix & zero holes.
	_carve_box(54, 6, 68, 26)
	# Overhead swamp tank with 3-tile sluice at x=59..61.
	for y in range(7, 13):
		for x in range(55, 67):
			_put_fluid(x, y, "swamp")
	for x in range(54, 69):
		if x < 59 or x > 61:
			d.cave._put(x, 13, "bedrock")
		else:
			_put_fluid(x, 13, "swamp")
	# Standing water bank beside the falling swamp column.
	for y in range(19, 27):
		for x in range(62, 69):
			_put_fluid(x, y, "water")
	# Right chamber (x=72..84): continuous water stream into calm basin -> flicker-free pool surface.
	_carve_box(72, 6, 84, 26)
	for y in range(7, 13):
		for x in range(73, 83):
			_put_fluid(x, y, "water")
	for x in range(72, 85):
		if x != 78:
			d.cave._put(x, 13, "bedrock")
		else:
			_put_fluid(x, 13, "water")
	for y in range(21, 27):
		for x in range(72, 85):
			_put_fluid(x, y, "water")
	# Observation bridge dividing the upper air so player sees both live cleanly.
	for x in range(67, 74):
		d.cave._put(x, 17, "bedrock")
	_place_player(Vector2i(70, 16), Vector2i(70, 7))
	_begin_chapter("沼泽涌流与稳定液面", "dive")
	# Watch both chambers pour simultaneously (3.5s).
	for i in 210:
		_step_dive(0, false, false)
	# Step left to inspect thick swamp surge and lateral bank reaction (3.5s).
	for i in 75:
		_step_dive(-1, false, false)
	for i in 120:
		_step_dive(0, false, false)
	# Move back right to inspect smooth water pool surface under pouring jet (4s).
	for i in 120:
		_step_dive(1, false, false)
	for i in 135:
		_step_dive(0, false, false)
	_end_chapter()


func _ch_falling_and_broken_shop() -> void:
	_reset_world_from_base()
	var machine: Dictionary = {}
	for s in d.shops.sites:
		if int(s.kind) in d.shops.VEND:
			machine = s
			break
	if machine.is_empty():
		push_error("No vending machine found for showcase")
		get_tree().quit(5)
	var mx: int = machine.x
	var my: int = machine.y
	_carve_box(mx - 5, my - 3, mx + 5, my + 5)
	# Place a single easily drillable sand support under the machine and a supply cache next to it.
	d.cave._put(mx, my + 1, "sand")
	d.cave._put(mx + 2, my + 1, "sand")
	d.caches.append({"kind": "supply", "x": mx + 2, "y": my, "items": {"ore": 1, "shroom": 1}})
	# Standing ledge for player right below/beside the sand blocks so drilling straight down works cleanly.
	d.cave._put(mx - 2, my + 1, "bedrock")
	d.cave._put(mx - 1, my + 1, "bedrock")
	_place_player(Vector2i(mx - 1, my), Vector2i(mx - 1, my - 2))
	_begin_chapter("悬空坠落与贩卖机损毁", "dive")
	# Hold briefly so viewer sees intact vending machine & cache on their supports.
	for i in 90:
		_step_dive(0, false, false)
	# Drill right-down to break the sand support under the vending machine!
	for i in 30:
		_step_dive(0, false, false, Vector2(1.0, 0.85))
	# Watch the vending machine crash down 4 tiles and shatter into broken state!
	for i in 150:
		_step_dive(0, false, false)
	# Walk right across to drop under the cache too, or jump right over and drill cache support.
	for i in 35:
		_step_dive(1, false, false)
	for i in 30:
		_step_dive(0, false, false, Vector2(1.0, 0.85))
	# Walk down onto the pit floor right next to the broken smoking vending machine!
	for i in 35:
		_step_dive(-1, false, false)
	for i in 210:
		_step_dive(0, false, false)
	print("CH5 CHECK machine y=", machine.y, " broken=", machine.get("broken", false))
	_end_chapter()


func _ch_deep_fauna_combat() -> void:
	_reset_world_from_base()
	# Pick a deep stratum spot with multiple real mobs nearby.
	var best_cell := Vector2i(0, 88)
	var best_count := -1
	for m in d.fauna.mobs:
		if m.kind == "boss":
			continue
		var c: Vector2i = d.tile_at(m.p)
		if c.y < 80:
			continue
		var nearby := 0
		for n in d.fauna.mobs:
			if n.kind != "boss" and Vector2(d.tile_at(n.p)).distance_to(Vector2(c)) <= 14.0:
				nearby += 1
		if nearby > best_count:
			best_count = nearby
			best_cell = c
	_carve_box(best_cell.x - 10, best_cell.y - 6, best_cell.x + 10, best_cell.y + 4)
	# Pull several nearby real deep mobs visibly into the revealed arena if they're behind rock.
	var placed := 0
	for m in d.fauna.mobs:
		if m.kind == "boss":
			continue
		var c: Vector2i = d.tile_at(m.p)
		if c.y >= 80 and placed < 6:
			var offset := Vector2i(-7 + placed * 3, -1 if placed % 2 == 0 else 2)
			if absi(offset.x) < 2:
				offset.x = 4
			var pos: Vector2 = d.center_of(best_cell + offset)
			m.p = pos
			m.home = pos
			m.target = d.center_of(best_cell)
			placed += 1
	_place_player(best_cell + Vector2i(0, 3), best_cell + Vector2i(0, -5))
	_begin_chapter("深层生物群落与战斗", "dive")
	# Engage live with auto-aimed weapon fire, movement & jumping!
	for i in 60:
		_step_dive(0, false, false)
	for i in 90:
		_step_dive(1, false, false, Vector2.ZERO, Vector2.RIGHT, true)
	_press_key(KEY_SPACE)
	for i in 90:
		_step_dive(-1, false, false, Vector2.ZERO, Vector2.LEFT, true)
	for i in 90:
		_step_dive(0, false, false, Vector2.ZERO, Vector2.RIGHT, true, true)
	for i in 90:
		_step_dive(1, false, false, Vector2.ZERO, Vector2.LEFT, true)
	for i in 90:
		_step_dive(0, false, false)
	print("CH6 CHECK deep_mobs_total=", d.fauna.mobs.size(), " placed=", placed, " depth_y=", best_cell.y)
	_end_chapter()


func _find_ruin(destiny: String) -> Dictionary:
	for r in d.cave.sites.rooms:
		if r.micro:
			continue
		var floor_row: int = r.origin.y + int(r.area.size.y) - 2
		if floor_row >= 80 and str(r.get("destiny", "quiet")) == destiny:
			return r
	return {}


func _ch_quiet_ruin() -> void:
	_reset_world_from_base()
	var q_room := _find_ruin("quiet")
	if q_room.is_empty():
		push_error("No quiet deep ruin found")
		get_tree().quit(6)
	_reveal_rect(q_room.area)
	var pos: Vector2i = q_room.origin + Vector2i(int(q_room.dir) * 4, int(q_room.area.size.y) - 2)
	_place_player(pos, pos + Vector2i(0, -3))
	_begin_chapter("沉寂遗迹 · 无法共鸣", "dive")
	for i in 90:
		_step_dive(0, false, false)
	# Blow Tide Conch inside quiet ruin -> live refusal message!
	_press_key(KEY_4)
	print("CH7 CHECK quiet_hint=", d.hint_text, " active=", not d.fauna.free_guard.active.is_empty())
	for i in 220:
		_step_dive(0, false, false)
	_end_chapter()


func _ch_boss_ruin_coalesce() -> void:
	_reset_world_from_base()
	var b_room := _find_ruin("boss")
	if b_room.is_empty():
		push_error("No boss deep ruin found")
		get_tree().quit(7)
	_reveal_rect(b_room.area)
	var pos: Vector2i = b_room.origin + Vector2i(int(b_room.dir) * 4, int(b_room.area.size.y) - 2)
	_place_player(pos, pos + Vector2i(0, -3))
	_begin_chapter("首领遗迹 · 凝聚成型", "dive")
	for i in 70:
		_step_dive(0, false, false)
	# Blow Tide Conch (4) -> full 2.4s triple rune-ring + 24 spiral motes coalescing animation!
	_press_key(KEY_4)
	print("CH8 CHECK summoned=", not d.fauna.free_guard.active.is_empty(), " forming=", d.fauna.free_guard.active.get("forming", 0.0))
	for i in 210:
		_step_dive(0, false, false)
	# Move & engage the awakened boss with gunfire!
	for i in 90:
		_step_dive(1, false, false, Vector2.ZERO, Vector2.RIGHT, true)
	_press_key(KEY_SPACE)
	for i in 120:
		_step_dive(-1, false, false, Vector2.ZERO, Vector2.RIGHT, true)
	for i in 120:
		_step_dive(0, false, false, Vector2.ZERO, Vector2.RIGHT, true)
	_end_chapter()


func _ch_warp_rift_enter() -> void:
	_reset_world_from_base()
	var w_room := _find_ruin("warp")
	if w_room.is_empty():
		push_error("No warp deep ruin found")
		get_tree().quit(8)
	_reveal_rect(w_room.area)
	var pos: Vector2i = w_room.rift if w_room.has("rift") else (w_room.origin + Vector2i(int(w_room.dir) * 5, int(w_room.area.size.y) - 2))
	_place_player(pos, pos + Vector2i(0, -3))
	_begin_chapter("未知裂隙竞技场 · 传送迎战", "dive")
	# Hold inside the enlarged warp ruin showing the swirling indigo portal.
	for i in 110:
		_step_dive(0, false, false)
	# Press E to teleport into the isolated 26x13 Rift Arena!
	_press_key(KEY_E)
	print("CH9 CHECK in_rift=", Game.s.world.has("rift_arena"), " active=", not d.fauna.free_guard.active.is_empty(), " actor=", d.actor)
	# Watch full 2.4s Rift boss coalescing inside the indigo arena!
	for i in 220:
		_step_dive(0, false, false)
	# Battle the coalesced Rift boss!
	for i in 120:
		_step_dive(1, false, false, Vector2.ZERO, Vector2.RIGHT, true)
	_press_key(KEY_SPACE)
	for i in 120:
		_step_dive(-1, false, false, Vector2.ZERO, Vector2.RIGHT, true)
	_end_chapter()


func _ch_warp_rift_return() -> void:
	_reset_world_from_base()
	var w_room := _find_ruin("warp")
	if w_room.is_empty():
		push_error("No warp deep ruin found")
		get_tree().quit(9)
	_reveal_rect(w_room.area)
	var pos: Vector2i = w_room.rift if w_room.has("rift") else (w_room.origin + Vector2i(int(w_room.dir) * 5, int(w_room.area.size.y) - 2))
	_place_player(pos, pos + Vector2i(0, -3))
	# Enter Rift Arena in setup, complete coalescing, and leave boss at low HP so 1 volley defeats it cleanly!
	Game.replay_sink = null
	d.enter_rift(w_room)
	for i in 160:
		d.advance(DT, 0, false, false)
	var g = d.fauna.free_guard
	if not g.active.is_empty():
		g.active.hp = 45.0
	_begin_chapter("裂隙凯旋 · 返回传送门", "dive")
	# Brief standoff then fire auto-aimed volley to defeat the Rift boss live!
	for i in 45:
		_step_dive(0, false, false)
	for i in 90:
		_step_dive(0, false, false, Vector2.ZERO, Vector2.RIGHT, true)
	print("CH10 MID boss_dead=", g.active.is_empty(), " portal_open=", Game.s.world.get("rift_arena", {}).get("portal_open", false))
	# Walk slightly left to stand next to the newly opened glowing return portal!
	for i in 65:
		_step_dive(-1, false, false)
	for i in 90:
		_step_dive(0, false, false)
	# Press E to teleport back to the original warp ruin!
	_press_key(KEY_E)
	print("CH10 END returned=", not Game.s.world.has("rift_arena"), " actor=", d.actor)
	for i in 150:
		_step_dive(0, false, false)
	_end_chapter()


func _ch_dinner_shift() -> void:
	_unmount_dive()
	Game.replay_sink = null
	_fresh_endless()
	Game.s.stock["cap"] = 10
	Game.s.stock["stone"] = 10
	Game.s.stock["shroom"] = 10
	Game.s.stock["kelp"] = 10
	Game.s.stock["ore"] = 10
	Game.s.phase = "dinner"
	var kitchen := Dinner.new()
	kitchen.size = Vector2(1440, 810)
	add_child(kitchen)
	kitchen.set_process(false)
	_begin_chapter("晚市营业 · 招牌菜收官", "dinner")
	# Press Enter to ring bell and start evening service, then hold/tick cleanly.
	var e := InputEventKey.new()
	e.keycode = KEY_ENTER
	e.pressed = true
	cap.event("key", [KEY_ENTER])
	kitchen._unhandled_input(e)
	for i in 330:
		cap.fixed_step(kitchen)
	_end_chapter()
	remove_child(kitchen)
	kitchen.free()
