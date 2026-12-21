extends Node
## Focused verification suite covering all 9 M18 bugfixes & feature upgrades:
## 1) Gravity in falling liquid (no buoyant floating)
## 2) Lateral collapse between standing water and falling swamp / pressurized streams
## 3) Void-healing inside massive surging liquid bodies
## 4) Falling & destruction of unsupported vending machines/stalls, caches, ruin mechanisms
## 5) Stable pool surface height under continuous pouring (no flickering)
## 6) Denser underground fauna & depth scaling challenge
## 7) Diverse larger ruins, quiet/boss/warp destinies, boss coalescing, warp rift arena
## 8) Rope resting stability (no continuous trembling/jitter)
## 9) Jump height clears >= 1 full tile (20px) dry, in shallow puddles, and at high gravity

const DT := 1.0 / 60.0
var checks := 0
var failures := 0
var d
var _shots_dir := ""


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)
	return ok


const Expedition = preload("res://game/world/expedition.gd")


func _mount() -> void:
	d = Expedition.new()
	var vp_size := get_viewport().get_visible_rect().size
	d.size = vp_size if vp_size.x > 64.0 else Vector2(1440, 810)
	add_child(d)
	d.set_physics_process(false)


func _clear_save_dir() -> void:
	if Game.storage.folder.is_empty() or not DirAccess.dir_exists_absolute(Game.storage.folder):
		return
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)


func _wait_frames(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw


func _snap(name: String) -> void:
	if _shots_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	d._update_position()
	if d.has_method("_update_sight"):
		d._update_sight()
	d.view._focus = d.view._target()
	d.view.cam = d.view._focus.round()
	d.view.tick(DT)
	d.hud.tick(DT)
	await _wait_frames(3)
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(_shots_dir.path_join(name + ".png"))


func _ready() -> void:
	Game.test_mode = true
	Game.settings.motion = true
	Game.settings.locale = "zh"
	Sound.set_levels(0, 0, 0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots_dir = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(_shots_dir)
	Game.storage.folder = "user://fixes-m18-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Game.new_game("endless", 43)
	Game.s.protection = {"bit": 8, "lamp": 3, "rod": 3, "shell": 3, "mask": 3}
	for id in Game.s.gear:
		Game.s.gear[id] = 4
	Game.go("base")
	check(Game.start_dive(), "Start continental dive")
	_mount()

	await _test_falling_liquid_gravity()
	await _test_lateral_mix_and_void_heal()
	await _test_surface_stability()
	await _test_unsupported_props_and_broken_shops()
	await _test_fauna_density_and_depth_scaling()
	await _test_rope_stability()
	await _test_jump_heights()
	await _test_ruins_coalescing_and_rift_arena()

	if is_instance_valid(d):
		d.free()
	_clear_save_dir()
	await Sound.shutdown()
	print("FIXES M18 · ", checks, " checks | ", failures, " failed")
	get_tree().quit(int(failures > 0))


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


func _place_player(cell: Vector2i, anchor_cell: Vector2i) -> void:
	var p: Vector2 = d.center_of(cell)
	var a: Vector2 = d.center_of(anchor_cell)
	d.rope.setup(d.cave, a, maxf(Game.attr("rope"), 500.0), [[p.x, p.y]], false)
	d.vel = Vector2.ZERO
	d._update_position()
	d.view._focus = d.view._target()
	d.view.cam = d.view._focus.round()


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


func _test_falling_liquid_gravity() -> void:
	_carve_box(36, 12, 48, 28)
	# Pour a narrow falling water column above player with open air underneath.
	for y in range(13, 24):
		_put_fluid(42, y, "water", int(d.cave.physics.GRAVITY["water"]))
	d.cave.physics._falls.clear()
	_place_player(Vector2i(42, 19), Vector2i(42, 12))
	var start_y: float = d.actor.y
	var standing: String = d.cave.standing_fluid_at(d.actor)
	var raw_fluid: String = d.cave.fluid_at(d.actor)
	check(standing == "air" and raw_fluid == "water", "Falling stream reports air to buoyancy (standing=%s raw=%s)" % [standing, raw_fluid])
	for i in 24:
		d.advance(DT, 0, false, false, Vector2.ZERO)
	check(d.actor.y > start_y + 18.0 and d.pool_immersion < 0.01, "Player falls under gravity in falling liquid (dy=%.1f imm=%.2f)" % [d.actor.y - start_y, d.pool_immersion])
	await _snap("01_falling_stream_gravity")


func _test_lateral_mix_and_void_heal() -> void:
	# Scenario A: standing water bank beside falling swamp stream must react/mix laterally.
	_carve_box(55, 12, 68, 26)
	for y in range(18, 27):
		for x in range(62, 69):
			_put_fluid(x, y, "water")
	for y in range(13, 25):
		_put_fluid(61, y, "swamp")
	d.cave.physics._falls.clear()
	var changed := 0
	var before_water := 0
	for y in range(18, 27):
		for x in range(62, 69):
			if d.cave.tile(x, y) == "water":
				before_water += 1
	for i in 45:
		d.cave.step(DT)
	var after_water := 0
	var spilled_left := false
	for y in range(18, 27):
		for x in range(62, 69):
			var t: String = d.cave.tile(x, y)
			if t == "water":
				after_water += 1
			elif t != "air":
				changed += 1
		if d.cave.tile(59, y) != "air" or d.cave.tile(60, y) != "air":
			spilled_left = true
	check(after_water < before_water or changed > 0 or spilled_left, "Water bank next to falling swamp flows/reacts laterally (before=%d after=%d changed=%d spilled=%s)" % [before_water, after_water, changed, str(spilled_left)])

	# Scenario B: thick surging swamp column leaves zero trapped interior empty air holes.
	_carve_box(74, 12, 86, 28)
	var holes := 0
	for tick in 75:
		for x in range(79, 82):
			_put_fluid(x, 12, "swamp")
		d.cave.step(DT)
		if tick >= 30 and tick % 15 == 0:
			for x in range(79, 82):
				for y in range(14, 27):
					if d.cave.tile(x, y) == "air" and d.cave.tile(x, y - 1) == "swamp" and d.cave.tile(x, y + 1) == "swamp":
						holes += 1
	check(holes == 0, "Zero interior empty holes inside surging swamp stream (holes=%d)" % holes)
	_place_player(Vector2i(76, 24), Vector2i(76, 12))
	await _snap("02_surge_no_holes_lateral")


func _test_surface_stability() -> void:
	_carve_box(92, 12, 102, 24)
	for x in range(92, 103):
		for y in range(21, 25):
			_put_fluid(x, y, "water")
	var heights: Array[float] = []
	for tick in 120:
		_put_fluid(97, 12, "water")
		d.cave.step(DT)
		if tick >= 60:
			var h := 0.0
			for y in range(13, 25):
				if d.cave.tile(94, y) == "water":
					h += d.cave.fluid_level(94, y)
			heights.append(h)
	var max_jump := 0.0
	var max_drop := 0.0
	var reversals := 0
	var prev_dir := 0
	for i in range(1, heights.size()):
		var diff := heights[i] - heights[i - 1]
		max_jump = maxf(max_jump, absf(diff))
		if diff < 0.0:
			max_drop = maxf(max_drop, -diff)
		var dir := 1 if diff > 0.04 else (-1 if diff < -0.04 else 0)
		if dir != 0 and prev_dir != 0 and dir != prev_dir:
			reversals += 1
		if dir != 0:
			prev_dir = dir
	check(max_drop < 0.09 and max_jump <= 0.30, "Continuous pouring maintains steady pool surface flank (max_delta=%.3f max_drop=%.3f reversals=%d)" % [max_jump, max_drop, reversals])


func _test_unsupported_props_and_broken_shops() -> void:
	# Test falling & destroyed vending machine + stall.
	check(d.shops.sites.size() >= 2, "Shops spawned for fall test")
	var machine: Dictionary = {}
	var stall: Dictionary = {}
	for s in d.shops.sites:
		if int(s.kind) in d.shops.VEND and machine.is_empty():
			machine = s
		elif not (int(s.kind) in d.shops.VEND) and stall.is_empty():
			stall = s
	if check(not machine.is_empty() and not stall.is_empty(), "Found both machine and stall"):
		var mx: int = machine.x
		var my: int = machine.y
		_carve_box(mx - 3, my - 2, mx + 3, my + 5)
		d.cave._put(mx, my + 6, "bedrock")
		_place_player(Vector2i(mx - 2, my + 5), Vector2i(mx - 2, my - 2))
		for i in 120:
			d.shops.tick(d, DT)
		check(machine.y >= my + 3 and bool(machine.get("broken", false)), "Dropped machine fell and broke (y %d->%d broken=%s)" % [my, machine.y, str(machine.get("broken", false))])
		check(not d.shops.usable(d, machine), "Broken machine marked unusable")
		check(d.shops.tip(d, Vector2i(machine.x, machine.y)).contains("损毁"), "Broken machine tooltip reports destroyed")
		await _snap("03_broken_vending_machine")

		var sx: int = stall.x
		var sy: int = stall.y
		_carve_box(sx - 4, sy - 2, sx + 4, sy + 5)
		for ux in range(sx - 2, sx + 3):
			d.cave._put(ux, sy + 6, "bedrock")
		for i in 120:
			d.shops.tick(d, DT)
		check(stall.y >= sy + 3 and bool(stall.get("broken", false)) and not d.shops.usable(d, stall), "Dropped stall fell and broke (y %d->%d)" % [sy, stall.y])

	# Test falling cache.
	_carve_box(-52, 12, -46, 22)
	var test_cache := {"kind": "supply", "x": -49, "y": 14, "items": {"ore": 1}}
	d.caches.append(test_cache)
	for i in 90:
		d._step_caches(DT)
	check(int(test_cache.y) == 22, "Unsupported cache falls until resting on floor (y=%d)" % int(test_cache.y))

	# Test falling ruin floor mechanism (lever).
	var lever_room: Dictionary = {}
	var lever_part: Dictionary = {}
	for r in d.cave.sites.rooms:
		if r.micro:
			continue
		for part in r.parts:
			if part.tile == "" and part.kind == "lever" and part.role not in ["source", "sink", "memory", "marker"]:
				lever_room = r
				lever_part = part
				break
		if not lever_part.is_empty():
			break
	if check(not lever_part.is_empty(), "Found floor-mounted ruin lever"):
		var lp: Vector2i = lever_part.p
		for dy in range(1, 4):
			d.cave._put(lp.x, lp.y + dy, "air")
		d.cave._put(lp.x, lp.y + 4, "bedrock")
		for i in 90:
			d.cave.sites._drop_parts(d, DT)
		check(lever_part.p.y == lp.y + 3 and d.cave.sites.pieces.has(lever_part.p), "Unsupported ruin lever falls until supported (y %d->%d)" % [lp.y, lever_part.p.y])


func _test_fauna_density_and_depth_scaling() -> void:
	var shallow_mobs := 0
	var deep_mobs := 0
	var shallow_hp := 0.0
	var deep_hp := 0.0
	for m in d.fauna.mobs:
		if m.kind == "boss":
			continue
		var ty: int = d.tile_at(m.p).y
		if ty < 35:
			shallow_mobs += 1
			shallow_hp += m.total
		elif ty >= 80:
			deep_mobs += 1
			deep_hp += m.total
	var s_avg := shallow_hp / maxf(1.0, float(shallow_mobs))
	var d_avg := deep_hp / maxf(1.0, float(deep_mobs))
	check(d.fauna.mobs.size() >= 45, "Dense underground fauna population (total=%d shallow=%d deep=%d)" % [d.fauna.mobs.size(), shallow_mobs, deep_mobs])
	check(deep_mobs >= shallow_mobs and d_avg > s_avg * 1.15, "Deeper strata hold stronger/denser fauna (deep=%d avg_hp=%.0f vs shallow=%d avg_hp=%.0f)" % [deep_mobs, d_avg, shallow_mobs, s_avg])


func _test_rope_stability() -> void:
	_carve_box(-36, 12, -26, 22)
	_place_player(Vector2i(-31, 22), Vector2i(-31, 13))
	# Let player settle on floor under slack rope.
	for i in 90:
		d.advance(DT, 0, false, false, Vector2.ZERO)
	var prev: PackedVector2Array = d.rope.hose.points.duplicate()
	var max_step := 0.0
	for i in 90:
		d.advance(DT, 0, false, false, Vector2.ZERO)
		var cur: PackedVector2Array = d.rope.hose.points
		if cur.size() == prev.size():
			for k in cur.size():
				max_step = maxf(max_step, cur[k].distance_to(prev[k]))
		prev = cur.duplicate()
	check(max_step < 0.35, "Resting rope has no continuous jitter (max_vertex_step=%.4fpx)" % max_step)
	await _snap("04_steady_rope")


func _test_jump_heights() -> void:
	_carve_box(-22, 12, -12, 22)
	var saved_g: float = d.cave.gravity
	# Dry jump at standard gravity.
	d.cave.gravity = 392.0
	_place_player(Vector2i(-17, 22), Vector2i(-17, 13))
	for i in 30:
		d.advance(DT, 0, false, false, Vector2.ZERO)
	var y0: float = d.actor.y
	d._jump_buffer = 0.14
	var min_y := y0
	for i in 45:
		d.advance(DT, 0, false, false, Vector2.ZERO)
		min_y = minf(min_y, d.actor.y)
	check(y0 - min_y >= 24.0, "Dry jump clears full tile (gain=%.1fpx)" % (y0 - min_y))

	# Shallow puddle jump.
	for x in range(-21, -13):
		_put_fluid(x, 22, "water", int(d.cave.physics.FULL * 0.45))
	for i in 30:
		d.advance(DT, 0, false, false, Vector2.ZERO)
	y0 = d.actor.y
	d._jump_buffer = 0.14
	min_y = y0
	for i in 45:
		d.advance(DT, 0, false, false, Vector2.ZERO)
		min_y = minf(min_y, d.actor.y)
	check(y0 - min_y >= 21.0, "Shallow puddle jump clears full tile (gain=%.1fpx)" % (y0 - min_y))

	# High gravity jump (427).
	for x in range(-21, -13):
		_put_fluid(x, 22, "air")
	d.cave.gravity = 427.0
	for i in 30:
		d.advance(DT, 0, false, false, Vector2.ZERO)
	y0 = d.actor.y
	d._jump_buffer = 0.14
	min_y = y0
	for i in 45:
		d.advance(DT, 0, false, false, Vector2.ZERO)
		min_y = minf(min_y, d.actor.y)
	check(y0 - min_y >= 24.0, "High-gravity jump clears full tile (gain=%.1fpx)" % (y0 - min_y))
	d.cave.gravity = saved_g


func _test_ruins_coalescing_and_rift_arena() -> void:
	var arches := {}
	var enlarged := 0
	var quiet_room: Dictionary = {}
	var boss_room: Dictionary = {}
	var warp_room: Dictionary = {}
	var boss_deep := 0
	var warp_deep := 0
	for r in d.cave.sites.rooms:
		if r.micro:
			continue
		arches[str(r.get("arch", "hall"))] = true
		if r.area.size.x > 14 or r.area.size.y > 8:
			enlarged += 1
		var floor_row: int = r.origin.y + int(r.area.size.y) - 2
		if floor_row >= 80:
			match str(r.get("destiny", "quiet")):
				"quiet":
					if quiet_room.is_empty():
						quiet_room = r
				"boss":
					boss_deep += 1
					if boss_room.is_empty():
						boss_room = r
				"warp":
					warp_deep += 1
					if warp_room.is_empty():
						warp_room = r
	check(enlarged >= 4 and arches.size() >= 3, "Diverse enlarged ruins generated (enlarged=%d arches=%s)" % [enlarged, str(arches.keys())])
	check(boss_deep >= 2 and warp_deep >= 1 and not quiet_room.is_empty(), "Deep strata contain quiet/boss/warp destinies (boss=%d warp=%d)" % [boss_deep, warp_deep])

	var g = d.fauna.free_guard
	g.grant(d)
	# Quiet ruin must refuse summoning.
	var q_pos: Vector2i = quiet_room.origin + Vector2i(int(quiet_room.dir) * 4, int(quiet_room.area.size.y) - 2)
	_place_player(q_pos, q_pos + Vector2i(0, -2))
	check(not g.shrine(d).is_finite() and not d.summon_guard() and d.hint_text == g.QUIET_HINT, "Quiet ruin refuses boss summoning")

	# Capture an enlarged ruin view (warp ruin showing swirling portal + big arch!).
	var w_pos: Vector2i = warp_room.origin + Vector2i(int(warp_room.dir) * 5, int(warp_room.area.size.y) - 2)
	for x in range(warp_room.area.position.x, warp_room.area.end.x):
		for y in range(warp_room.area.position.y, warp_room.area.end.y):
			var idx: int = y * d.cave.width + d.cave.half_width + x
			if idx >= 0 and idx < d.seen.size():
				d.seen[idx] = 1
	_place_player(w_pos, w_pos + Vector2i(0, -3))
	await _snap("05_enlarged_warp_ruin")

	# Boss ruin starts coalescing animation before waking up.
	var b_pos: Vector2i = boss_room.origin + Vector2i(int(boss_room.dir) * 4, int(boss_room.area.size.y) - 2)
	for x in range(boss_room.area.position.x, boss_room.area.end.x):
		for y in range(boss_room.area.position.y, boss_room.area.end.y):
			var idx: int = y * d.cave.width + d.cave.half_width + x
			if idx >= 0 and idx < d.seen.size():
				d.seen[idx] = 1
	_place_player(b_pos, b_pos + Vector2i(0, -3))
	check(d.summon_guard() and float(g.active.get("forming", 0.0)) > 1.8 and not g.active.wake, "Boss ruin summoning triggers coalescing phase")
	for i in 48:
		d.fauna.tick(DT)
	await _snap("06_boss_coalescing")
	for i in 160:
		d.fauna.tick(DT)
		if g.active.get("wake", false):
			break
	check(g.active.get("wake", false) and float(g.active.get("forming", 1.0)) <= 0.001, "Boss completes coalescing and wakes")
	g._leave(d.fauna)

	# Warp ruin teleports to isolated unknown Rift Arena, spawns coalescing boss, opens return portal on defeat.
	_place_player(w_pos, w_pos + Vector2i(0, -3))
	var ret_before: Vector2 = d.actor
	check(d.enter_rift(warp_room) and Game.s.world.has("rift_arena"), "Warp ruin teleports to isolated Rift Arena")
	check(bool(g.active.get("rift_arena", false)) and float(g.active.get("forming", 0.0)) > 1.5, "Rift Arena spawns coalescing boss")
	check(not g.return_from_rift(d.fauna), "Return portal stays sealed while rift boss lives")
	for i in 55:
		d.fauna.tick(DT)
	await _snap("07_rift_arena_boss")
	var relic_before: int = Game.count("relic", true)
	g.defeat(d.fauna, g.active)
	check(bool(Game.s.world.rift_arena.get("portal_open", false)) and Game.count("relic", true) > relic_before, "Defeating rift boss opens return portal and grants bonus loot")
	check(g.return_from_rift(d.fauna) and not Game.s.world.has("rift_arena"), "Return portal restores player to original ruin")
	check(d.actor.distance_to(ret_before) < 24.0, "Returned near original warp ruin (dist=%.1f)" % d.actor.distance_to(ret_before))
