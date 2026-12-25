extends RefCounted
## S5 圣殿裂隙层 (y = 320..400, 1600–2000m) Stratum Mechanics:
## 1. Low-Gravity / Zero-G Rift Chambers (3 rotating gravity cores, 0.38x gravity within 28-tile aura)
## 2. 4 Elemental Star-Lock Altars (Light / Tide / Crystal / Mag-Rail) across 1,000m S5 width
##    + 2 Sanctum Resonance Mirror Shields flanking the Sanctum approach
##    Lighting all 4 persists in Game.s.world.star_altars, records "mech/s5_altars", and grants
##    permanent Sanctum Resonance Buff (+20% damage & +25% O2 efficiency in S5 Boss Arena).

const TEX_GRAV_CORE := "res://game/art/v23/mechanisms/s5_gravity_core.png"
const TEX_MIRROR := "res://game/art/v23/mechanisms/s5_mirror_shield.png"
const TEX_BEAM_SEG := "res://game/art/v23/mechanisms/s3_beam_seg.png"
const TEX_STAR_ORB := "res://game/art/v23/vfx/vfx_loot_orb_glow.png"

const ALTAR_SPECS := [
	{
		"key": "light",
		"title": "荧苔光坛",
		"coord": Vector2i(-136, 354),
		"sealed": "res://game/art/v23/mechanisms/s5_altar_light_sealed.png",
		"lit": "res://game/art/v23/mechanisms/s5_altar_light_lit.png",
		"color": Color("74ffcb"),
		"prompt": "[E]/[L] 点亮荧苔光坛",
		"clue": "探灯 [L]、交互 [E] 或射击均可唤醒表层荧苔之印",
	},
	{
		"key": "tide",
		"title": "暗河潮坛",
		"coord": Vector2i(-58, 360),
		"sealed": "res://game/art/v23/mechanisms/s5_altar_tide_sealed.png",
		"lit": "res://game/art/v23/mechanisms/s5_altar_tide_lit.png",
		"color": Color("62dcff"),
		"prompt": "[E] 注入潮汐脉动",
		"clue": "按 [E] 注入水压脉动或射击均可唤醒暗河潮汐之印",
	},
	{
		"key": "crystal",
		"title": "晶窟声坛",
		"coord": Vector2i(62, 360),
		"sealed": "res://game/art/v23/mechanisms/s5_altar_crystal_sealed.png",
		"lit": "res://game/art/v23/mechanisms/s5_altar_crystal_lit.png",
		"color": Color("d58cff"),
		"prompt": "[E]/射击 激发晶窟共鸣",
		"clue": "射击激发声波共振或按 [E] 均可唤醒毒沼晶窟之印",
	},
	{
		"key": "rail",
		"title": "古械磁坛",
		"coord": Vector2i(138, 354),
		"sealed": "res://game/art/v23/mechanisms/s5_altar_rail_sealed.png",
		"lit": "res://game/art/v23/mechanisms/s5_altar_rail_lit.png",
		"color": Color("ffb95c"),
		"prompt": "[E]/射击 接通磁轨星锁",
		"clue": "过载/电击命中或按 [E] 均可唤醒熔脊古械之印",
	},
]

const CORE_COORDS := [
	Vector2i(-110, 342), Vector2i(0, 344), Vector2i(110, 342),
]

const GLOW_RIFT := Color("8496ff")
const GLOW_SANCTUM := Color("ffe282")
const LOW_G_SCALE := 0.38
const CORE_INNER_PX := 440.0   # 22 tiles full 0.38x low-G
const CORE_OUTER_PX := 560.0   # 28 tiles smooth falloff edge
const USE_RANGE := 54.0
const LAMP_RANGE := 124.0

var cores: Array[Dictionary] = []
var altars: Array[Dictionary] = []
var mirrors: Array[Dictionary] = []
var _resonance_pulses: Array[Dictionary] = []
var _pending_restore: Dictionary = {}
var _kit_ref = null


func setup(dive, kit) -> void:
	_kit_ref = kit
	cores.clear()
	altars.clear()
	mirrors.clear()
	_resonance_pulses.clear()
	if dive == null or dive.cave == null or not dive.cave.continental:
		return
	var tile: float = float(dive.TILE)
	var saved_altars: Dictionary = {}
	var st: Dictionary = kit.game_state()
	if not st.is_empty():
		var world: Variant = st.get("world", {})
		if world is Dictionary:
			var sa: Variant = world.get("star_altars", {})
			if sa is Dictionary:
				saved_altars = sa

	# 1. 3 Low-Gravity / Zero-G Rift Cores
	for i in CORE_COORDS.size():
		var raw: Vector2i = CORE_COORDS[i]
		var cell: Vector2i = kit.map_cell(dive.cave, raw.x, raw.y, true)
		kit.carve_pocket(dive, cell.x, cell.y, 3, 2, 2)
		cores.append({
			"id": i,
			"cell": cell,
			"pos": dive.center_of(cell),
			"phase": float(i) * 1.9,
		})

	# 2. 4 Elemental Star-Lock Altars
	for i in ALTAR_SPECS.size():
		var spec: Dictionary = ALTAR_SPECS[i]
		var raw_a: Vector2i = spec.coord
		var mapped_a: Vector2i = kit.map_cell(dive.cave, raw_a.x, raw_a.y, true)
		var cell_a: Vector2i = kit.snap_floor(dive, mapped_a.x, mapped_a.y, 8)
		kit.carve_pocket(dive, cell_a.x, cell_a.y, 2, 2, 0)
		kit.ensure_pedestal(dive, cell_a.x, cell_a.y, 1, 2)
		var center_a: Vector2 = dive.center_of(cell_a)
		var key: String = str(spec.key)
		var is_lit: bool = bool(saved_altars.get(key, false))
		altars.append({
			"id": i,
			"key": key,
			"title": str(spec.title),
			"cell": cell_a,
			"pos": center_a,
			"base": Vector2(center_a.x, center_a.y + tile * 0.5),
			"sealed_tex": str(spec.sealed),
			"lit_tex": str(spec.lit),
			"color": Color(spec.color),
			"prompt": str(spec.prompt),
			"clue": str(spec.clue),
			"lit": is_lit,
		})

	# 3. 2 Sanctum Resonance Mirror Shields flanking the Sanctum Gate approach
	var gx: int = int(dive.cave.gate.x)
	var gy: int = maxi(322, int(dive.cave.gate.y) - 3)
	for side_idx in 2:
		var side: int = -1 if side_idx == 0 else 1
		var mx: int = clampi(gx + side * 12, -dive.cave.half_width + 6, dive.cave.half_width - 6)
		var m_cell: Vector2i = kit.snap_floor(dive, mx, gy, 8)
		kit.carve_pocket(dive, m_cell.x, m_cell.y, 2, 2, 0)
		kit.ensure_pedestal(dive, m_cell.x, m_cell.y, 1, 2)
		var mp: Vector2 = dive.center_of(m_cell)
		mirrors.append({
			"id": side_idx,
			"side": side,
			"cell": m_cell,
			"pos": mp,
			"base": Vector2(mp.x, mp.y + tile * 0.5),
			"used": false,
		})

	if not _pending_restore.is_empty():
		_apply_restore(_pending_restore)
		_pending_restore.clear()


func gravity_scale(world_pos: Vector2) -> float:
	var best := 1.0
	for core in cores:
		var d := world_pos.distance_to(Vector2(core.pos))
		if d <= CORE_INNER_PX:
			return LOW_G_SCALE
		if d < CORE_OUTER_PX:
			var sc := lerpf(LOW_G_SCALE, 1.0, smoothstep(CORE_INNER_PX, CORE_OUTER_PX, d))
			best = minf(best, sc)
	return best


func altars_lit_count() -> int:
	var n := 0
	for a in altars:
		if bool(a.lit):
			n += 1
	return n


func sanctum_resonance_active(dive) -> bool:
	if altars_lit_count() < 4:
		var st: Dictionary = _kit_ref.game_state() if _kit_ref != null else {}
		if st.is_empty() or not bool(st.get("world", {}).get("sanctum_resonance", false)):
			return false
	if dive == null:
		return true
	var in_s5: bool = int(dive.depth) >= 315
	var in_boss: bool = "fauna" in dive and dive.fauna != null and bool(dive.fauna.boss_active)
	return in_s5 or in_boss


func sanctum_damage_mult(dive) -> float:
	return 1.20 if sanctum_resonance_active(dive) else 1.0


func sanctum_o2_efficiency(dive) -> float:
	return 0.75 if sanctum_resonance_active(dive) else 1.0


func tick(dive, dt: float, kit) -> void:
	if dive == null or dive.cave == null or dt <= 0.0:
		return
	# 1. Low-G Rift Chamber slower jetpack drain & floaty deceleration aid!
	var g_sc := gravity_scale(dive.actor)
	if g_sc < 0.95 and dive.hp > 0.0 and not bool(dive.recovering):
		if bool(dive.suspended) and "jet_fuel" in dive and "JET_CAPACITY" in dive:
			dive.jet_fuel = minf(float(dive.JET_CAPACITY), float(dive.jet_fuel) + dt * 0.45 * (1.0 - g_sc))
		if not bool(dive.grounded) and float(dive.vel.y) > 95.0:
			dive.vel.y = move_toward(float(dive.vel.y), 95.0, 180.0 * dt)
			dive.fall_distance = minf(float(dive.fall_distance), 40.0)

	# 2. Sanctum Resonance Buff: +25% O2 efficiency in S5 / Boss Arena!
	if sanctum_resonance_active(dive) and dive.hp > 0.0 and int(dive.depth) > 0:
		kit.add_o2(dive, 0.35 * dt)

	# 3. Decay resonance beam pulses
	for i in range(_resonance_pulses.size() - 1, -1, -1):
		var rp: Dictionary = _resonance_pulses[i]
		rp.age = float(rp.age) + dt
		if float(rp.age) >= float(rp.life):
			_resonance_pulses.remove_at(i)


func use(dive, click_pos: Vector2, kit) -> bool:
	if dive == null or dive.cave == null:
		return false
	# 1. Elemental Star-Lock Altars (all 4 accept clear direct E/click interaction!)
	for a in altars:
		if not kit.is_surveyed(dive, a.cell):
			continue
		var ap: Vector2 = a.pos
		if click_pos.is_finite():
			if click_pos.distance_to(ap) > 26.0 or dive.actor.distance_to(ap) > 96.0:
				continue
		elif dive.actor.distance_to(ap) > USE_RANGE:
			continue
		return _light_altar(dive, a, kit)

	# 2. Sanctum Mirror Shields: reveal direction to nearest unlit altar + 10% O2 shimmer once!
	for m in mirrors:
		if not kit.is_surveyed(dive, m.cell):
			continue
		var mp: Vector2 = m.pos
		if click_pos.is_finite():
			if click_pos.distance_to(mp) > 26.0 or dive.actor.distance_to(mp) > 96.0:
				continue
		elif dive.actor.distance_to(mp) > USE_RANGE:
			continue
		_pulse_mirror(dive, m, kit)
		return true
	return false


func on_lamp(dive, kit) -> bool:
	if dive == null or dive.cave == null:
		return false
	for a in altars:
		if str(a.key) == "light" and not bool(a.lit) and dive.actor.distance_to(Vector2(a.pos)) <= LAMP_RANGE:
			return _light_altar(dive, a, kit)
	return false


func on_shot_hit(dive, seg_a: Vector2, seg_b: Vector2, kit) -> bool:
	if dive == null or dive.cave == null:
		return false
	for a in altars:
		if bool(a.lit):
			continue
		if kit.segment_hits_circle(seg_a, seg_b, Vector2(a.pos) + Vector2(0.0, -8.0), 22.0):
			return _light_altar(dive, a, kit)
	return false


func _light_altar(dive, altar: Dictionary, kit) -> bool:
	var ap: Vector2 = altar.pos
	var gate_pos: Vector2 = dive.center_of(dive.cave.gate)
	var col: Color = altar.color
	if bool(altar.lit):
		# Re-pulse beam toward Sanctum Gate!
		_resonance_pulses.append({"a": ap + Vector2(0.0, -24.0), "b": gate_pos, "color": col, "age": 0.0, "life": 1.6})
		kit.fx("bell")
		return true

	altar.lit = true
	var st: Dictionary = kit.game_state()
	if not st.is_empty():
		var world: Dictionary = st.get_or_add("world", {})
		var sa: Dictionary = world.get_or_add("star_altars", {})
		sa[str(altar.key)] = true
	kit.reveal_fog(dive, altar.cell, 10)
	_resonance_pulses.append({"a": ap + Vector2(0.0, -24.0), "b": gate_pos, "color": col, "age": 0.0, "life": 2.4})
	kit.fx("seal")
	kit.fx("bell")
	if dive.view != null:
		dive.view.ring(ap + Vector2(0.0, -14.0), col, 40.0, 0.46)
		dive.view.burst(ap + Vector2(0.0, -14.0), col, 18, 60.0)

	var count := altars_lit_count()
	if count >= 4:
		if not st.is_empty():
			st.get_or_add("world", {})["sanctum_resonance"] = true
		kit.record_discovery("mech/s5_altars")
		kit.fx("win")
		if dive.view != null:
			dive.view.ring(ap, GLOW_SANCTUM, 64.0, 0.65)
			dive.view.quake(2.4)
		if dive.hud != null:
			dive.hud.float_text(ap + Vector2(0.0, -30.0), "四象星锁全开！(4/4)", GLOW_SANCTUM)
		if dive.has_method("hint"):
			dive.hint("四象星锁祭坛全开 (4/4)！圣殿共鸣永久激活：S5 伤害 +20% · 氧气效率 +25%", 4.2)
	else:
		if dive.hud != null:
			dive.hud.float_text(ap + Vector2(0.0, -26.0), "%s 点亮 (%d/4)" % [str(altar.title), count], col)
		if dive.has_method("hint"):
			dive.hint("已点亮 %s (%d / 4) · 星光汇向古门圣殿" % [str(altar.title), count], 2.8)
	return true


func _pulse_mirror(dive, mirror: Dictionary, kit) -> void:
	var mp: Vector2 = mirror.pos
	kit.fx("bell")
	if not bool(mirror.used):
		mirror.used = true
		kit.add_o2(dive, dive.air_max * 0.10)
		if dive.hud != null:
			dive.hud.float_text(mp + Vector2(0.0, -24.0), "星镜护光 · 氧气 +10%", GLOW_SANCTUM)
	# Guide player toward nearest unlit Star-Lock Altar (or Sanctum Gate if all 4 lit!)
	var target: Vector2 = dive.center_of(dive.cave.gate)
	var best_d2 := INF
	var unlit_title := ""
	for a in altars:
		if bool(a.lit):
			continue
		var d2 := mp.distance_squared_to(Vector2(a.pos))
		if d2 < best_d2:
			best_d2 = d2
			target = Vector2(a.pos)
			unlit_title = str(a.title)
	var dist := mp.distance_to(target)
	var dir := (target - mp) / maxf(0.001, dist)
	var start_pt := mp + Vector2(0.0, -20.0)
	var end_pt := target
	var fade_end := false
	if dist > 680.0:
		end_pt = start_pt + dir * 680.0
		fade_end = true
	_resonance_pulses.append({"a": start_pt, "b": end_pt, "color": GLOW_SANCTUM, "age": 0.0, "life": 2.2, "fade_end": fade_end})
	if dive.has_method("hint"):
		if unlit_title.is_empty():
			dive.hint("星镜共鸣指向古门圣殿 · 四象星锁已全开 (4/4)", 2.6)
		else:
			var side_txt := "东侧" if target.x > mp.x else "西侧"
			dive.hint("星镜折射指引 · 未点亮的「%s」位于%s (%d/4)" % [unlit_title, side_txt, altars_lit_count()], 2.8)


func _draw_starlight_conduit(c: CanvasItem, start_pt: Vector2, target_pt: Vector2, col: Color, t: float, pulse: float, kit, alpha_mult := 1.0, fade_end := false) -> void:
	var delta := target_pt - start_pt
	var full_dist := delta.length()
	if full_dist < 1.0 or alpha_mult <= 0.01:
		return
	var dir := delta / full_dist
	# Extend past the 480x270 viewport edge when offscreen so the conduit never cuts off in view.
	var draw_dist := minf(full_dist, 680.0)
	var end_pt := start_pt + dir * draw_dist
	var reached_target := full_dist <= 680.0 and not fade_end
	# Layer 1: wide soft starlight aura strip (thickness 20, alpha 0.32)
	kit.draw_tiled_strip(c, TEX_BEAM_SEG, start_pt, end_pt, 20.0, Color(col.r, col.g, col.b, 0.32 * alpha_mult), t * 42.0, fade_end)
	# Layer 2: continuous seamless starlight core conduit (thickness 11, scroll t * 72)
	kit.draw_tiled_strip(c, TEX_BEAM_SEG, start_pt, end_pt, 11.0, Color(col.r, col.g, col.b, clampf((0.82 + 0.14 * pulse) * alpha_mult, 0.0, 1.0)), t * 72.0, fade_end)
	# Layer 3: traveling starlight energy orbs moving toward the gate
	var spacing := 88.0
	var offset := fposmod(t * 72.0, spacing)
	var orb_tint := col.lerp(Color.WHITE, 0.45)
	var d := offset
	var orb_guard := 0
	while d < draw_dist and orb_guard < 16:
		orb_guard += 1
		var op := start_pt + dir * d
		var oa := 0.88 * alpha_mult
		if fade_end and d > draw_dist * 0.70:
			var ef := clampf(1.0 - (d / draw_dist - 0.70) / 0.30, 0.0, 1.0)
			oa *= ef * ef
		if kit.is_on_screen(op, 28.0):
			kit.draw_sprite_centered(c, TEX_STAR_ORB, op, 14.0 + 3.0 * pulse, Color(orb_tint.r, orb_tint.g, orb_tint.b, oa), false, Vector2.ONE, t * 2.4 + float(orb_guard))
		d += spacing
	# Bright emitter glow flare at start_pt
	if kit.is_on_screen(start_pt, 32.0):
		kit.draw_glow(c, start_pt, 18.0 + 4.0 * pulse, col, 0.56 * alpha_mult)
		kit.draw_sprite_centered(c, TEX_STAR_ORB, start_pt, 16.0 + 3.0 * pulse, Color(orb_tint.r, orb_tint.g, orb_tint.b, 0.86 * alpha_mult), false, Vector2.ONE, -t * 1.8)
	# Smooth impact flare when terminating at the gate / altar target
	if reached_target and kit.is_on_screen(end_pt, 36.0):
		kit.draw_glow(c, end_pt, 20.0 + 4.0 * pulse, col, 0.48 * alpha_mult)
		kit.draw_sprite_centered(c, TEX_STAR_ORB, end_pt, 18.0 + 3.0 * pulse, Color(orb_tint.r, orb_tint.g, orb_tint.b, 0.78 * alpha_mult), false, Vector2.ONE, t * 2.0)


func paint_back(dive, c: CanvasItem, cam: Vector2, t: float, kit) -> void:
	if dive == null or dive.cave == null:
		return
	var gate_screen: Vector2 = dive.center_of(dive.cave.gate) - cam
	var lit_count := altars_lit_count()

	# 1. Rotating Low-Gravity Rift Cores
	for core in cores:
		if not kit.is_surveyed(dive, core.cell):
			continue
		var cp: Vector2 = Vector2(core.pos) - cam
		if not kit.is_on_screen(cp, 80.0):
			continue
		var pulse := 0.5 + 0.5 * sin(t * 2.8 + float(core.phase))
		var bob := sin(t * 1.9 + float(core.phase)) * 3.0
		kit.draw_glow(c, cp + Vector2(0.0, bob), 54.0 + 10.0 * pulse, GLOW_RIFT, 0.34 + 0.10 * pulse)
		kit.draw_sprite_centered(c, TEX_GRAV_CORE, cp + Vector2(0.0, bob), 34.0, Color.WHITE, false, Vector2.ONE, t * 0.65 + float(core.phase))

	# 2. 4 Elemental Star-Lock Altars
	for a in altars:
		if not kit.is_surveyed(dive, a.cell):
			continue
		var base: Vector2 = Vector2(a.base) - cam
		if not kit.is_on_screen(base, 64.0):
			continue
		var lit: bool = bool(a.lit)
		var col: Color = a.color
		var pulse := 0.5 + 0.5 * sin(t * 3.6 + float(a.id) * 1.2)
		kit.draw_glow(c, base + Vector2(0.0, -20.0), (30.0 if lit else 14.0) + 4.0 * pulse, col, 0.42 if lit else 0.16)
		kit.draw_sprite_grounded(c, str(a.lit_tex) if lit else str(a.sealed_tex), base + Vector2(0.0, 2.0), 38.0)
		# Continuous unbroken multi-layered starlight conduit toward the Sanctum Gate!
		if lit:
			var beam_top := base + Vector2(0.0, -28.0)
			_draw_starlight_conduit(c, beam_top, gate_screen, col, t, pulse, kit, 1.0, false)

	# 3. 2 Sanctum Resonance Mirror Shields
	for m in mirrors:
		if not kit.is_surveyed(dive, m.cell):
			continue
		var base: Vector2 = Vector2(m.base) - cam
		if not kit.is_on_screen(base, 64.0):
			continue
		var pulse := 0.5 + 0.5 * sin(t * 3.0 + float(m.id))
		kit.draw_glow(c, base + Vector2(0.0, -20.0), 22.0 + float(lit_count) * 4.0 + 3.0 * pulse, GLOW_SANCTUM, 0.22 + float(lit_count) * 0.08)
		kit.draw_sprite_grounded(c, TEX_MIRROR, base + Vector2(0.0, 2.0), 36.0, Color.WHITE, int(m.side) > 0)
		if lit_count >= 4:
			_draw_starlight_conduit(c, base + Vector2(0.0, -22.0), gate_screen, GLOW_SANCTUM, t, pulse, kit, 0.92, false)


func paint_front(dive, c: CanvasItem, cam: Vector2, t: float, kit) -> void:
	if dive == null or dive.cave == null:
		return
	# 1. Active Star-Lock & mirror resonance pulses
	for rp in _resonance_pulses:
		var a: Vector2 = Vector2(rp.a) - cam
		var b: Vector2 = Vector2(rp.b) - cam
		var prog := clampf(float(rp.age) / maxf(0.1, float(rp.life)), 0.0, 1.0)
		var alpha := clampf((1.0 - prog) * 1.8, 0.0, 1.0)
		var col: Color = rp.color
		var pulse := 0.5 + 0.5 * sin(t * 8.0)
		_draw_starlight_conduit(c, a, b, col, t * 1.25, pulse, kit, alpha, bool(rp.get("fade_end", false)))

	# 2. Subtle Low-G aura around diver inside Gravity Rift!
	if gravity_scale(dive.actor) < 0.90:
		var ap: Vector2 = dive.actor - cam
		kit.draw_glow(c, ap, 22.0 + 3.0 * sin(t * 5.0), GLOW_RIFT, 0.24)

	# 3. Interact prompts for nearby Altars & Mirror Shields
	for a in altars:
		if not kit.is_surveyed(dive, a.cell):
			continue
		var ap: Vector2 = a.pos
		if dive.actor.distance_to(ap) <= USE_RANGE + 8.0:
			var sc: Vector2 = ap - cam + Vector2(0.0, -40.0)
			if kit.is_on_screen(sc, 32.0):
				var lbl: String = str(a.prompt) if not bool(a.lit) else ("★ " + str(a.title) + " 已共鸣")
				kit.draw_prompt(c, sc, lbl, Color(a.color))
	for m in mirrors:
		if not kit.is_surveyed(dive, m.cell):
			continue
		var mp: Vector2 = m.pos
		if dive.actor.distance_to(mp) <= USE_RANGE + 8.0:
			var sc: Vector2 = mp - cam + Vector2(0.0, -38.0)
			if kit.is_on_screen(sc, 32.0):
				kit.draw_prompt(c, sc, "[E] 激活圣殿星镜指引", GLOW_SANCTUM)


func tip(dive, world_pos: Vector2, kit) -> String:
	for core in cores:
		if not kit.is_surveyed(dive, core.cell):
			continue
		if world_pos.distance_to(Vector2(core.pos)) <= 26.0:
			return "古代失重裂隙核心\n28 格范围内重力降至 38%，跳跃与空中机动大幅提升，喷气消耗减缓"
	for a in altars:
		if not kit.is_surveyed(dive, a.cell):
			continue
		if world_pos.distance_to(Vector2(a.pos)) <= 24.0:
			var count := altars_lit_count()
			if bool(a.lit):
				return "%s（已点亮 · %d/4）\n四座星锁全开将永久激活 S5 圣殿共鸣（伤害+20%%、氧气效率+25%%）" % [str(a.title), count]
			return "%s（封印中 · %d/4）\n%s" % [str(a.title), count, str(a.clue)]
	for m in mirrors:
		if not kit.is_surveyed(dive, m.cell):
			continue
		if world_pos.distance_to(Vector2(m.pos)) <= 24.0:
			return "圣殿共振星镜  ·  [E] 折射指引未点亮的星锁祭坛（首次恢复 10% 氧气）"
	return ""


func packed() -> Dictionary:
	var lit_keys: Array[String] = []
	for a in altars:
		if bool(a.lit):
			lit_keys.append(str(a.key))
	var used_mirrors: Array[int] = []
	for m in mirrors:
		if bool(m.used):
			used_mirrors.append(int(m.id))
	return {"lit": lit_keys, "mirrors": used_mirrors}


func restore(data: Dictionary) -> void:
	if data.is_empty():
		return
	if altars.is_empty():
		_pending_restore = data.duplicate(true)
		return
	_apply_restore(data)


func _apply_restore(data: Dictionary) -> void:
	var lit_keys: Array = data.get("lit", [])
	for a in altars:
		if lit_keys.has(str(a.key)):
			a.lit = true
	var used_mirrors: Array = data.get("mirrors", [])
	for m in mirrors:
		if used_mirrors.has(int(m.id)):
			m.used = true
