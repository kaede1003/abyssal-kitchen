extends RefCounted
## S4 熔脊古械层 (y = 240..320, 1200–1600m) Stratum Mechanics:
## 1. Geothermal Overheat-to-Overcharge Vents (5 vents: 0.35..0.92 Overcharge = +35..40% dmg & drill!)
## 2. Repairable Ancient Mag-Rail Spanning the 1,000 m Chasm (y = 276, 4 pylons + rideable Mag-Cart ±280 px/s)
## 3. Storm Lightning Rods (4 tesla spires discharging crackling chain-lightning arcs for 55 electric dmg to 3 foes)

const TEX_TRACK := "res://game/art/v23/mechanisms/s4_magrail_track.png"
const TEX_POST_BROKEN := "res://game/art/v23/mechanisms/s4_magrail_post_broken.png"
const TEX_POST_LIT := "res://game/art/v23/mechanisms/s4_magrail_post_lit.png"
const TEX_MAGCART := "res://game/art/v23/mechanisms/s4_magcart.png"
const TEX_VENT_IDLE := "res://game/art/v23/mechanisms/s4_thermal_vent_idle.png"
const TEX_VENT_SURGE := "res://game/art/v23/mechanisms/s4_thermal_vent_surge.png"
const TEX_ROD_DIM := "res://game/art/v23/mechanisms/s4_lightning_rod_dim.png"
const TEX_ROD_CHARGED := "res://game/art/v23/mechanisms/s4_lightning_rod_charged.png"
const TEX_ARC_SEG := "res://game/art/v23/mechanisms/s4_arc_seg.png"
const TEX_ARC_IMPACT := "res://game/art/v23/vfx/lightning_impact_burst.png"
const TEX_ARC_SPARK := "res://game/art/v23/vfx/lightning_orb_spark.png"
const TEX_SMOKE := [
	"res://game/art/v23/vfx/smoke_0.png",
	"res://game/art/v23/vfx/smoke_1.png",
	"res://game/art/v23/vfx/smoke_2.png",
	"res://game/art/v23/vfx/smoke_3.png",
]

const VENT_COORDS := [
	Vector2i(-134, 260), Vector2i(-64, 294), Vector2i(4, 266),
	Vector2i(72, 292), Vector2i(136, 262),
]
const PYLON_XS := [-150, -50, 50, 150]
const RAIL_ROW := 276
const ROD_COORDS := [
	Vector2i(-118, 256), Vector2i(-36, 286), Vector2i(42, 258), Vector2i(122, 288),
]

const GLOW_EMBER := Color("ff8e42")
const GLOW_RAIL := Color("5cf4ff")
const GLOW_ARC := Color("ffe66b")
const USE_RANGE := 50.0
const VENT_HEAT_RADIUS := 62.0
const CART_SPEED := 280.0
const ROD_CHARGE_TIME := 9.0
const ROD_ARC_RANGE := 280.0
const ROD_ELECTRIC_DMG := 55

var vents: Array[Dictionary] = []
var pylons: Array[Dictionary] = []
var rods: Array[Dictionary] = []
var arcs: Array[Dictionary] = []
var steam_puffs: Array[Dictionary] = []

var overheat := 0.0
var _steam_lock := 0.0
var _overcharge_notified := false

var rail_y := RAIL_ROW
var rail_left_x := -3000.0
var rail_right_x := 3000.0
var rail_powered := false
var cart_x := 0.0
var cart_facing := 1
var riding_cart := false
var _rope_warn_cd := 0.0
var _pending_restore: Dictionary = {}


func setup(dive, kit) -> void:
	vents.clear()
	pylons.clear()
	rods.clear()
	arcs.clear()
	steam_puffs.clear()
	overheat = 0.0
	_steam_lock = 0.0
	_overcharge_notified = false
	rail_powered = false
	riding_cart = false
	_rope_warn_cd = 0.0
	if dive == null or dive.cave == null or not dive.cave.continental:
		return
	var tile: float = float(dive.TILE)

	# 1. Geothermal Overheat-to-Overcharge Vents
	for i in VENT_COORDS.size():
		var raw: Vector2i = VENT_COORDS[i]
		var mapped: Vector2i = kit.map_cell(dive.cave, raw.x, raw.y)
		var cell: Vector2i = kit.snap_floor(dive, mapped.x, mapped.y, 8)
		kit.carve_pocket(dive, cell.x, cell.y, 2, 2, 0)
		kit.ensure_pedestal(dive, cell.x, cell.y, 1, 2)
		var cpos: Vector2 = dive.center_of(cell)
		vents.append({
			"id": i,
			"cell": cell,
			"pos": cpos,
			"base": Vector2(cpos.x, cpos.y + tile * 0.5),
			"phase": float(i) * 2.1,
			"surging": false,
		})

	# 2. Repairable Ancient Mag-Rail Spanning the 1,000 m Chasm (y = 276)
	var sample_y: int = kit.map_cell(dive.cave, 0, RAIL_ROW).y
	rail_y = sample_y
	for i in PYLON_XS.size():
		var p_cell: Vector2i = kit.map_cell(dive.cave, PYLON_XS[i], RAIL_ROW)
		p_cell.y = rail_y
		kit.carve_pocket(dive, p_cell.x, p_cell.y, 3, 2, 0)
		kit.ensure_pedestal(dive, p_cell.x, p_cell.y, 1, 2)
		var ppos: Vector2 = dive.center_of(p_cell)
		pylons.append({
			"id": i,
			"cell": p_cell,
			"pos": ppos,
			"base": Vector2(ppos.x, ppos.y + tile * 0.5),
			"repaired": false,
		})
	if not pylons.is_empty():
		rail_left_x = Vector2(pylons.front().pos).x
		rail_right_x = Vector2(pylons.back().pos).x
		cart_x = Vector2(pylons[mini(1, pylons.size() - 1)].pos).x

	# 3. Storm Lightning Rods
	for i in ROD_COORDS.size():
		var raw_r: Vector2i = ROD_COORDS[i]
		var mapped_r: Vector2i = kit.map_cell(dive.cave, raw_r.x, raw_r.y)
		var r_cell: Vector2i = kit.snap_floor(dive, mapped_r.x, mapped_r.y, 8)
		kit.carve_pocket(dive, r_cell.x, r_cell.y, 2, 2, 0)
		kit.ensure_pedestal(dive, r_cell.x, r_cell.y, 1, 2)
		var rpos: Vector2 = dive.center_of(r_cell)
		var init_charge := clampf(0.76 + float(i) * 0.08, 0.0, 1.0)
		rods.append({
			"id": i,
			"cell": r_cell,
			"pos": rpos,
			"base": Vector2(rpos.x, rpos.y + tile * 0.5),
			"charge": init_charge,
			"charged": init_charge >= 0.99,
		})

	if not _pending_restore.is_empty():
		_apply_restore(_pending_restore)
		_pending_restore.clear()


func overheat_ratio() -> float:
	return clampf(overheat, 0.0, 1.0)


func overcharge_mult() -> float:
	if overheat >= 0.35 and overheat <= 0.92:
		return lerpf(1.35, 1.40, clampf((overheat - 0.35) / 0.57, 0.0, 1.0))
	return 1.0


func is_riding_cart() -> bool:
	return riding_cart


func _cart_pos(dive) -> Vector2:
	var tile: float = float(dive.TILE) if dive != null else 20.0
	return Vector2(cart_x, (float(rail_y) + 0.5) * tile - 6.0)


func tick(dive, dt: float, kit) -> void:
	if dive == null or dive.cave == null or dt <= 0.0:
		return
	var t_now: float = float(dive.elapsed)
	_steam_lock = maxf(0.0, _steam_lock - dt)
	_rope_warn_cd = maxf(0.0, _rope_warn_cd - dt)

	# 1. Geothermal Overheat-to-Overcharge Vents
	var near_surge := false
	for v in vents:
		var cycle := fposmod(t_now + float(v.phase), 10.0)
		var surging := cycle >= 4.2
		v.surging = surging
		if surging and dive.actor.distance_to(Vector2(v.pos)) <= VENT_HEAT_RADIUS:
			near_surge = true
	if near_surge and _steam_lock <= 0.0 and dive.hp > 0.0 and not bool(dive.recovering):
		overheat = minf(1.0, overheat + 0.28 * dt)
		if overheat >= 0.35 and not _overcharge_notified:
			_overcharge_notified = true
			kit.fx("charge")
			if dive.hud != null:
				dive.hud.float_text(dive.actor + Vector2(0.0, -18.0), "地热过载增益！伤害+35% 钻速+40%", GLOW_EMBER)
		if overheat >= 1.0:
			_trigger_steam_reset(dive, kit)
	else:
		overheat = maxf(0.0, overheat - 0.08 * dt)
		if overheat < 0.25:
			_overcharge_notified = false

	# 2. Rideable Mag-Cart High-Speed Chasm Glide
	if riding_cart:
		_step_cart_ride(dive, dt, kit)

	# 3. Storm Lightning Rods periodic charging
	for rod in rods:
		if not bool(rod.charged):
			rod.charge = minf(1.0, float(rod.charge) + dt / ROD_CHARGE_TIME)
			if float(rod.charge) >= 1.0:
				rod.charged = true
				if dive.view != null and kit.is_on_screen(Vector2(rod.pos) - dive.view.cam, 48.0):
					dive.view.ring(Vector2(rod.pos) + Vector2(0.0, -14.0), GLOW_ARC, 18.0, 0.25)

	# 4. Decay chain-lightning arcs & steam puffs
	for i in range(arcs.size() - 1, -1, -1):
		var a: Dictionary = arcs[i]
		a.age = float(a.age) + dt
		if float(a.age) >= float(a.life):
			arcs.remove_at(i)
	for i in range(steam_puffs.size() - 1, -1, -1):
		var sp: Dictionary = steam_puffs[i]
		sp.age = float(sp.age) + dt
		if float(sp.age) >= float(sp.life):
			steam_puffs.remove_at(i)


func _trigger_steam_reset(dive, kit) -> void:
	overheat = 0.0
	_steam_lock = 2.2
	_overcharge_notified = false
	kit.fx("hiss")
	steam_puffs.append({"pos": dive.actor, "age": 0.0, "life": 0.65})
	if dive.view != null:
		dive.view.ring(dive.actor, GLOW_EMBER, 30.0, 0.34)
		dive.view.burst(dive.actor, Color("ffd2a0"), 12, 48.0)
	var shell_lv: int = kit.shell_level()
	if shell_lv < 3:
		if dive.has_method("hurt"):
			dive.hurt(6.0, dive.actor, "地热过载灼伤")
		if dive.has_method("hint"):
			dive.hint("地热过载泄压 -6 HP · 升级隔热甲 Lv3 可免疫", 2.4)
	else:
		if dive.hud != null:
			dive.hud.float_text(dive.actor + Vector2(0.0, -18.0), "隔热甲 Lv3 免疫泄压", GLOW_RAIL)


func _step_cart_ride(dive, dt: float, kit) -> void:
	if not rail_powered or dive.hp <= 0.0 or bool(dive.recovering) or bool(dive.climbing):
		riding_cart = false
		return
	# Jumping with SPACE cleanly dismounts with a crisp upward hop!
	if "_jump_buffer" in dive and float(dive._jump_buffer) > 0.0:
		riding_cart = false
		dive._jump_buffer = 0.0
		dive.vel.y = -182.0
		dive.grounded = false
		kit.fx("jump")
		return
	var left := Input.is_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var right := Input.is_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	if "pad" in dive and dive.pad != null:
		left = left or dive.pad.move.x < -0.35
		right = right or dive.pad.move.x > 0.35
	var steer: int = int(right) - int(left)
	if steer != 0:
		cart_facing = steer
		dive.facing = steer
	var target_x := clampf(cart_x + float(steer) * CART_SPEED * dt, rail_left_x, rail_right_x)
	var seat_y := (float(rail_y) + 0.5) * float(dive.TILE) - 10.0
	# Clear any drillable stray rock tiles directly ahead along the 2-tile rail gallery!
	var ahead_tx: int = floori((target_x + float(cart_facing) * 16.0) / float(dive.TILE))
	kit.dig_safe(dive, ahead_tx, rail_y)
	kit.dig_safe(dive, ahead_tx, rail_y - 1)
	if "rope" in dive and dive.rope != null:
		var dx: float = target_x - float(dive.actor.x)
		var dy: float = seat_y - float(dive.actor.y)
		if absf(dy) > 0.1:
			dive.rope.move_axis(1, clampf(dy, -220.0 * dt, 220.0 * dt))
		if absf(dx) > 0.05:
			dive.rope.move_axis(0, dx)
		cart_x = clampf(dive.actor.x, rail_left_x, rail_right_x)
		if steer != 0 and dive.rope.taut and _rope_warn_cd <= 0.0:
			_rope_warn_cd = 2.6
			if dive.has_method("hint"):
				dive.hint("牵引绳达最大长度 · 按 [E] 或空格离开磁轨车", 2.2)
	else:
		cart_x = target_x
	dive.vel = Vector2(float(steer) * CART_SPEED, 0.0)
	dive.grounded = true
	dive.fall_distance = 0.0


func use(dive, click_pos: Vector2, kit) -> bool:
	if dive == null or dive.cave == null:
		return false
	# 1. If currently riding the Mag-Cart, E dismounts immediately!
	if riding_cart and not click_pos.is_finite():
		riding_cart = false
		kit.fx("servo")
		if dive.hud != null:
			dive.hud.float_text(dive.actor + Vector2(0.0, -16.0), "离开磁轨车", GLOW_RAIL)
		return true

	# 2. Board / Dismount Mag-Cart when powered
	if rail_powered:
		var cpos := _cart_pos(dive)
		var can_board := false
		if click_pos.is_finite():
			can_board = click_pos.distance_to(cpos) <= 28.0 and dive.actor.distance_to(cpos) <= 96.0
		else:
			can_board = dive.actor.distance_to(cpos) <= USE_RANGE
		if can_board:
			riding_cart = not riding_cart
			kit.fx("servo")
			if riding_cart:
				if dive.view != null:
					dive.view.ring(cpos, GLOW_RAIL, 26.0, 0.30)
				if dive.has_method("hint"):
					dive.hint("磁轨车已启动 · A / D 高速横渡熔脊裂隙，[E] 或空格下车", 2.6)
			return true

	# 3. Repair broken Mag-Rail Pylon (or summon cart to lit pylon!)
	for p in pylons:
		if not kit.is_surveyed(dive, p.cell):
			continue
		var pp: Vector2 = p.pos
		if click_pos.is_finite():
			if click_pos.distance_to(pp) > 26.0 or dive.actor.distance_to(pp) > 96.0:
				continue
		elif dive.actor.distance_to(pp) > USE_RANGE:
			continue
		if not rail_powered:
			return _repair_magrail(dive, p, kit)
		# Rail already powered: summon cart right to this pylon and board!
		cart_x = pp.x
		riding_cart = true
		kit.fx("servo")
		if dive.view != null:
			dive.view.ring(pp, GLOW_RAIL, 28.0, 0.32)
		if dive.has_method("hint"):
			dive.hint("已呼叫磁轨车 · A / D 高速滑行，[E] 或空格下车", 2.4)
		return true

	# 4. Trigger charged Storm Lightning Rod with E/click too!
	for rod in rods:
		if not bool(rod.charged) or not kit.is_surveyed(dive, rod.cell):
			continue
		var rp: Vector2 = rod.pos
		if click_pos.is_finite():
			if click_pos.distance_to(rp) > 24.0 or dive.actor.distance_to(rp) > 96.0:
				continue
		elif dive.actor.distance_to(rp) > USE_RANGE:
			continue
		_discharge_rod(dive, rod, kit)
		return true
	return false


func on_shot_hit(dive, seg_a: Vector2, seg_b: Vector2, kit) -> bool:
	if dive == null or dive.cave == null:
		return false
	for rod in rods:
		if not bool(rod.charged):
			continue
		if kit.segment_hits_circle(seg_a, seg_b, Vector2(rod.pos) + Vector2(0.0, -8.0), 22.0):
			_discharge_rod(dive, rod, kit)
			return true
	return false


func _repair_magrail(dive, pylon: Dictionary, kit) -> bool:
	# Consume 1 ore if carried in bag; otherwise use free built-in mechanical calibration so player NEVER soft-locks!
	var used_ore := false
	var st: Dictionary = kit.game_state()
	if not st.is_empty():
		var bag: Variant = st.get("bag", {})
		if bag is Dictionary and int(bag.get("ore", 0)) >= 1:
			bag["ore"] = int(bag["ore"]) - 1
			if int(bag["ore"]) <= 0:
				bag.erase("ore")
			used_ore = true
	rail_powered = true
	for p in pylons:
		p.repaired = true
	var pp: Vector2 = pylon.pos
	cart_x = pp.x
	kit.reveal_fog(dive, pylon.cell, 10)
	kit.fx("upgrade")
	kit.fx("seal")
	if dive.view != null:
		dive.view.ring(pp, GLOW_RAIL, 44.0, 0.48)
		dive.view.burst(pp, GLOW_RAIL, 18, 64.0)
	var is_new: bool = kit.record_discovery("mech/s4_magrail")
	if dive.hud != null:
		dive.hud.float_text(pp + Vector2(0.0, -26.0), "全线磁轨通电！", GLOW_RAIL)
	if dive.has_method("hint"):
		var prefix := "消耗矿石 ×1 修复磁轨塔" if used_ore else "机械校准开关复位"
		dive.hint(prefix + (" · 全线 1000m 磁轨通电！按 [E] 搭乘磁轨车" if is_new else " · 磁轨已通电，按 [E] 搭乘磁轨车"), 3.2)
	return true


func _discharge_rod(dive, rod: Dictionary, kit) -> void:
	rod.charged = false
	rod.charge = 0.0
	var tip_pos: Vector2 = Vector2(rod.pos) + Vector2(0.0, -24.0)
	kit.fx("ion_snap")
	kit.fx("blast")
	if dive.view != null:
		dive.view.ring(tip_pos, GLOW_ARC, 36.0, 0.34)
		dive.view.quake(2.0)

	# Collect up to 3 nearest hostile targets (including Arachnid Mid-Boss & pylons!) within 280 px.
	var candidates: Array[Dictionary] = []
	if "fauna" in dive and dive.fauna != null:
		for m in dive.fauna.mobs:
			if int(m.get("hp", 0)) <= 0:
				continue
			var mp: Vector2 = m.get("p", Vector2.ZERO)
			var d2 := tip_pos.distance_squared_to(mp)
			if d2 <= ROD_ARC_RANGE * ROD_ARC_RANGE:
				candidates.append({"mob": m, "pos": mp, "d2": d2})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.d2) < float(b.d2))

	var chain_count := mini(3, candidates.size())
	var prev_pt := tip_pos
	for k in chain_count:
		var entry: Dictionary = candidates[k]
		var m: Dictionary = entry.mob
		var mp: Vector2 = entry.pos
		arcs.append({"a": prev_pt, "b": mp, "age": 0.0, "life": 0.45})
		kit.damage_mob(dive, m, ROD_ELECTRIC_DMG, mp, 0.9, "雷电连锁")
		prev_pt = mp
	if chain_count == 0:
		# Visual discharge burst toward cavern ceiling/ground for instant crisp feedback!
		arcs.append({"a": tip_pos, "b": tip_pos + Vector2(-46.0, -28.0), "age": 0.0, "life": 0.38})
		arcs.append({"a": tip_pos, "b": tip_pos + Vector2(46.0, -24.0), "age": 0.0, "life": 0.38})
		if dive.hud != null:
			dive.hud.float_text(tip_pos + Vector2(0.0, -14.0), "雷塔放电", GLOW_ARC)
	else:
		if dive.hud != null:
			dive.hud.float_text(tip_pos + Vector2(0.0, -14.0), "连锁雷击 ×%d" % chain_count, GLOW_ARC)


func paint_back(dive, c: CanvasItem, cam: Vector2, t: float, kit) -> void:
	if dive == null or dive.cave == null:
		return
	var tile: float = float(dive.TILE)

	# 1. Continuous Mag-Rail Track (commercial s4_magrail_track.png tiled along y = rail_y)
	if not pylons.is_empty():
		var track_y_world := (float(rail_y) + 0.5) * tile + 4.0
		var screen_y := track_y_world - cam.y
		if screen_y >= -48.0 and screen_y <= 320.0:
			var vis_left := maxf(rail_left_x, cam.x - 40.0)
			var vis_right := minf(rail_right_x, cam.x + 520.0)
			if vis_right > vis_left:
				var seg_step := 40.0
				var start_x := floorf(vis_left / seg_step) * seg_step
				var track_tint := Color.WHITE if rail_powered else Color(0.56, 0.54, 0.60, 0.92)
				var x := start_x
				while x < vis_right:
					var seg_end := minf(vis_right, x + seg_step)
					var mid_tx := floori((x + seg_end) * 0.5 / tile)
					if kit.is_surveyed(dive, Vector2i(mid_tx, rail_y)):
						var a := Vector2(x - cam.x, screen_y)
						var b := Vector2(seg_end - cam.x, screen_y)
						kit.draw_tiled_strip(c, TEX_TRACK, a, b, 18.0, track_tint, t * 48.0 if rail_powered else 0.0)
					x += seg_step

	# 2. Mag-Rail Junction Pylons
	for p in pylons:
		if not kit.is_surveyed(dive, p.cell):
			continue
		var base: Vector2 = Vector2(p.base) - cam
		if not kit.is_on_screen(base, 56.0):
			continue
		var lit: bool = bool(p.repaired) or rail_powered
		var pulse := 0.5 + 0.5 * sin(t * 4.2 + float(p.id))
		if lit:
			kit.draw_glow(c, base + Vector2(0.0, -22.0), 26.0 + 4.0 * pulse, GLOW_RAIL, 0.36 + 0.10 * pulse)
		else:
			kit.draw_glow(c, base + Vector2(0.0, -18.0), 14.0, GLOW_EMBER, 0.18 + 0.10 * pulse)
		kit.draw_sprite_grounded(c, TEX_POST_LIT if lit else TEX_POST_BROKEN, base + Vector2(0.0, 2.0), 38.0)

	# 3. Geothermal Overheat-to-Overcharge Vents
	for v in vents:
		if not kit.is_surveyed(dive, v.cell):
			continue
		var base: Vector2 = Vector2(v.base) - cam
		if not kit.is_on_screen(base, 56.0):
			continue
		var surging: bool = bool(v.surging)
		var pulse := 0.5 + 0.5 * sin(t * 9.0 + float(v.phase))
		if surging:
			kit.draw_glow(c, base + Vector2(0.0, -18.0), 32.0 + 6.0 * pulse, GLOW_EMBER, 0.42 + 0.14 * pulse)
			kit.draw_sprite_grounded(c, TEX_VENT_SURGE, base + Vector2(0.0, 2.0), 34.0, Color.WHITE, false, Vector2(1.0 + 0.03 * pulse, 1.0 + 0.05 * pulse))
		else:
			kit.draw_glow(c, base + Vector2(0.0, -10.0), 14.0, GLOW_EMBER, 0.18)
			kit.draw_sprite_grounded(c, TEX_VENT_IDLE, base + Vector2(0.0, 2.0), 21.0)

	# 4. Storm Lightning Rods
	for rod in rods:
		if not kit.is_surveyed(dive, rod.cell):
			continue
		var base: Vector2 = Vector2(rod.base) - cam
		if not kit.is_on_screen(base, 56.0):
			continue
		var chg: bool = bool(rod.charged)
		var pulse := 0.5 + 0.5 * sin(t * 10.0 + float(rod.id))
		if chg:
			kit.draw_glow(c, base + Vector2(0.0, -24.0), 26.0 + 6.0 * pulse, GLOW_ARC, 0.44 + 0.14 * pulse)
		else:
			kit.draw_glow(c, base + Vector2(0.0, -20.0), 14.0 * float(rod.charge), GLOW_RAIL, 0.18 * float(rod.charge))
		kit.draw_sprite_grounded(c, TEX_ROD_CHARGED if chg else TEX_ROD_DIM, base + Vector2(0.0, 2.0), 38.0)

	# 5. Parked Mag-Cart (drawn behind pilot when NOT riding)
	if rail_powered and not riding_cart:
		var cpos: Vector2 = _cart_pos(dive) - cam
		if kit.is_on_screen(cpos, 48.0):
			kit.draw_glow(c, cpos + Vector2(0.0, 4.0), 20.0, GLOW_RAIL, 0.28)
			kit.draw_sprite_centered(c, TEX_MAGCART, cpos, 25.0, Color.WHITE, cart_facing < 0)


func paint_front(dive, c: CanvasItem, cam: Vector2, t: float, kit) -> void:
	if dive == null or dive.cave == null:
		return
	# 1. Active Riding Mag-Cart drawn in front with glowing thrusters!
	if rail_powered and riding_cart:
		var cpos: Vector2 = _cart_pos(dive) - cam
		if kit.is_on_screen(cpos, 48.0):
			var bob := sin(t * 16.0) * 0.8
			kit.draw_glow(c, cpos + Vector2(-float(cart_facing) * 16.0, 2.0), 18.0, GLOW_EMBER, 0.42)
			kit.draw_glow(c, cpos + Vector2(float(cart_facing) * 16.0, 2.0), 16.0, GLOW_RAIL, 0.32)
			kit.draw_sprite_centered(c, TEX_MAGCART, cpos + Vector2(0.0, bob), 26.0, Color.WHITE, cart_facing < 0)
			kit.draw_prompt(c, cpos + Vector2(0.0, -28.0), "A/D 磁轨疾驰 · [E]/空格 下车", GLOW_RAIL)

	# 2. Thermal Overcharge aura shimmer around diver when active!
	if overcharge_mult() > 1.01:
		var ap: Vector2 = dive.actor - cam
		var pulse := 0.5 + 0.5 * sin(t * 11.0)
		kit.draw_glow(c, ap, 22.0 + 4.0 * pulse, GLOW_EMBER, 0.28 + 0.12 * pulse)

	# 3. Crackling Chain-Lightning Arcs (multi-layered commercial lightning VFX!)
	for a in arcs:
		var pa: Vector2 = Vector2(a.a) - cam
		var pb: Vector2 = Vector2(a.b) - cam
		var prog := clampf(float(a.age) / maxf(0.05, float(a.life)), 0.0, 1.0)
		var alpha := clampf((1.0 - prog) * 1.6, 0.0, 1.0)
		var fade_scale := 1.0 - prog * 0.3
		# Outer violet corona strip
		kit.draw_tiled_strip(c, TEX_ARC_SEG, pa, pb, 25.0 * fade_scale, Color(0.68, 0.42, 1.0, 0.42 * alpha), t * 92.0)
		# Crisp bright core arc strip
		kit.draw_tiled_strip(c, TEX_ARC_SEG, pa, pb, 16.0 * fade_scale, Color(1.0, 1.0, 1.0, alpha), t * 140.0)
		# Traveling crackling orb spark motes along the span
		var dist := pa.distance_to(pb)
		var mote_count := clampi(roundi(dist / 58.0), 2, 5)
		var perp := (pb - pa).normalized().orthogonal() if dist > 1.0 else Vector2.UP
		for k in mote_count:
			var frac := fposmod((float(k) / float(mote_count)) + t * 2.2, 1.0)
			var jitter := sin(t * 36.0 + float(k) * 2.7) * 3.5 * sin(frac * PI)
			var mp := pa.lerp(pb, frac) + perp * jitter
			var m_sz := (10.5 + 3.0 * sin(t * 28.0 + float(k))) * (0.75 + 0.25 * (1.0 - prog))
			kit.draw_sprite_centered(c, TEX_ARC_SPARK, mp, m_sz, Color(1.0, 1.0, 1.0, alpha * 0.90), false, Vector2.ONE, t * 5.0 + float(k))
		# Impact bursts at both endpoints
		var burst_sz := (22.0 + 6.0 * sin(prog * PI)) * (0.85 + 0.2 * (1.0 - prog))
		kit.draw_glow(c, pa, 16.0, Color("b880ff"), 0.42 * alpha)
		kit.draw_sprite_centered(c, TEX_ARC_IMPACT, pa, burst_sz * 0.82, Color(1.0, 1.0, 1.0, alpha * 0.85), false, Vector2.ONE, t * 3.5)
		kit.draw_glow(c, pb, 24.0, GLOW_ARC, 0.56 * alpha)
		kit.draw_sprite_centered(c, TEX_ARC_IMPACT, pb, burst_sz, Color(1.0, 1.0, 1.0, alpha), true, Vector2.ONE, -t * 4.2)

	# 4. Steam Reset Puffs (commercial smoke_0..3.png!)
	for sp in steam_puffs:
		var prog := clampf(float(sp.age) / maxf(0.1, float(sp.life)), 0.0, 1.0)
		var fr := clampi(floori(prog * 3.99), 0, 3)
		var p: Vector2 = Vector2(sp.pos) - cam - Vector2(0.0, prog * 18.0)
		if kit.is_on_screen(p, 48.0):
			kit.draw_sprite_centered(c, TEX_SMOKE[fr], p, 24.0 + prog * 22.0, Color(1.0, 0.92, 0.85, (1.0 - prog) * 0.82))

	# 5. Interact prompts for nearby Pylons, Cart, and Charged Rods
	if not riding_cart:
		for p in pylons:
			if not kit.is_surveyed(dive, p.cell):
				continue
			var pp: Vector2 = p.pos
			if dive.actor.distance_to(pp) <= USE_RANGE + 8.0:
				var sc: Vector2 = pp - cam + Vector2(0.0, -40.0)
				if kit.is_on_screen(sc, 32.0):
					var lbl := "[E] 修复并接通磁轨" if not rail_powered else "[E] 呼叫并搭乘磁轨车"
					kit.draw_prompt(c, sc, lbl, GLOW_RAIL)
		if rail_powered:
			var cpos := _cart_pos(dive)
			if dive.actor.distance_to(cpos) <= USE_RANGE + 8.0:
				var sc: Vector2 = cpos - cam + Vector2(0.0, -26.0)
				if kit.is_on_screen(sc, 32.0):
					kit.draw_prompt(c, sc, "[E] 搭乘古械磁轨车", GLOW_RAIL)
		for rod in rods:
			if not bool(rod.charged) or not kit.is_surveyed(dive, rod.cell):
				continue
			var rp: Vector2 = rod.pos
			if dive.actor.distance_to(rp) <= USE_RANGE + 8.0:
				var sc: Vector2 = rp - cam + Vector2(0.0, -40.0)
				if kit.is_on_screen(sc, 32.0):
					kit.draw_prompt(c, sc, "[E]/射击 触发连锁雷击", GLOW_ARC)


func tip(dive, world_pos: Vector2, kit) -> String:
	for v in vents:
		if not kit.is_surveyed(dive, v.cell):
			continue
		if world_pos.distance_to(Vector2(v.pos)) <= 24.0:
			var st := "喷涌中" if bool(v.surging) else "蓄热中"
			return "地热过载喷口（%s · 热量 %d%%）\n热量处于 35%%–92%% 时获得过载增益（钻速+40%%、伤害+35%%）；满槽泄压" % [st, roundi(overheat * 100.0)]
	for p in pylons:
		if not kit.is_surveyed(dive, p.cell):
			continue
		if world_pos.distance_to(Vector2(p.pos)) <= 24.0:
			if rail_powered:
				return "古械磁轨塔（已通电）  ·  [E] 呼叫并搭乘磁轨车横跨裂隙"
			return "损毁的古械磁轨塔  ·  [E] 修复接通全线 1000m 磁轨\n消耗矿石 ×1 或启用应急机械校准开关"
	if rail_powered and world_pos.distance_to(_cart_pos(dive)) <= 24.0:
		return "古械磁轨车  ·  [E] 搭乘 / 下车，A / D 高速滑行"
	for rod in rods:
		if not kit.is_surveyed(dive, rod.cell):
			continue
		if world_pos.distance_to(Vector2(rod.pos)) <= 24.0:
			if bool(rod.charged):
				return "风暴引雷塔（已充能）  ·  射击/[E] 释放连锁电弧\n电击附近至多 3 名敌人造成 55 电击伤害"
			return "风暴引雷塔（充能 %d%%）  ·  充能完毕后可射击引爆连锁雷击" % roundi(float(rod.charge) * 100.0)
	return ""


func packed() -> Dictionary:
	return {
		"overheat": overheat,
		"rail_powered": rail_powered,
		"cart_x": cart_x,
		"cart_facing": cart_facing,
	}


func restore(data: Dictionary) -> void:
	if data.is_empty():
		return
	if pylons.is_empty():
		_pending_restore = data.duplicate(true)
		return
	_apply_restore(data)


func _apply_restore(data: Dictionary) -> void:
	overheat = clampf(float(data.get("overheat", 0.0)), 0.0, 0.95)
	rail_powered = bool(data.get("rail_powered", false))
	if rail_powered:
		for p in pylons:
			p.repaired = true
	if data.has("cart_x"):
		cart_x = clampf(float(data.get("cart_x", cart_x)), rail_left_x, rail_right_x)
	cart_facing = -1 if int(data.get("cart_facing", 1)) < 0 else 1
	riding_cart = false
