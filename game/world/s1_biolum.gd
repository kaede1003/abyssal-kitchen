extends RefCounted
## S1 表层荧苔层 (y = 1..60, 0–300m) Stratum Mechanics:
## 1. Bioluminescent Light-Root Conduits (6 nodes across West/Center/East wings)
## 2. Controlled Rockfall Seams (4 fragile overhang boulders in West/East wings)

const TEX_ROOT_DIM := "res://game/art/v23/mechanisms/s1_light_root_dim.png"
const TEX_ROOT_LIT := "res://game/art/v23/mechanisms/s1_light_root_lit.png"
const TEX_SPORE_ORB := "res://game/art/v23/mechanisms/s1_spore_orb.png"
const TEX_BOULDER := "res://game/art/v23/mechanisms/s1_rockfall_boulder.png"
const TEX_SMOKE := [
	"res://game/art/v23/vfx/smoke_0.png",
	"res://game/art/v23/vfx/smoke_1.png",
	"res://game/art/v23/vfx/smoke_2.png",
	"res://game/art/v23/vfx/smoke_3.png",
]

const ROOT_COORDS := [
	Vector2i(-148, 22), Vector2i(-76, 36), Vector2i(-24, 24),
	Vector2i(28, 34), Vector2i(86, 26), Vector2i(148, 40),
]
const BOULDER_COORDS := [
	Vector2i(-126, 18), Vector2i(-54, 42), Vector2i(62, 18), Vector2i(128, 44),
]

const GLOW_MINT := Color("6ef7c8")
const GLOW_GOLD := Color("ffd67a")
const ROCK_DAMAGE := 65
const REVEAL_RADIUS := 10
const LAMP_RANGE := 124.0
const USE_RANGE := 48.0

var roots: Array[Dictionary] = []
var boulders: Array[Dictionary] = []
var spores: Array[Dictionary] = []
var _pending_restore: Dictionary = {}


func setup(dive, kit) -> void:
	roots.clear()
	boulders.clear()
	spores.clear()
	if dive == null or dive.cave == null or not dive.cave.continental:
		return
	var tile: float = float(dive.TILE)
	for i in ROOT_COORDS.size():
		var raw: Vector2i = ROOT_COORDS[i]
		var mapped: Vector2i = kit.map_cell(dive.cave, raw.x, raw.y)
		var cell: Vector2i = kit.snap_floor(dive, mapped.x, mapped.y, 8)
		kit.carve_pocket(dive, cell.x, cell.y, 2, 2, 0)
		kit.ensure_pedestal(dive, cell.x, cell.y, 1, 2)
		var center: Vector2 = dive.center_of(cell)
		roots.append({
			"id": i,
			"cell": cell,
			"pos": center,
			"base": Vector2(center.x, center.y + tile * 0.5),
			"lit": false,
			"bloom": 0.0,
			"pulse_cd": 0.0,
		})
	for i in BOULDER_COORDS.size():
		var raw_b: Vector2i = BOULDER_COORDS[i]
		var mapped_b: Vector2i = kit.map_cell(dive.cave, raw_b.x, raw_b.y)
		# Carve hanging pocket with drop space beneath and fragile seal floor 4 tiles below.
		kit.carve_pocket(dive, mapped_b.x, mapped_b.y, 2, 1, 3)
		var b_center: Vector2 = dive.center_of(mapped_b)
		boulders.append({
			"id": i,
			"cell": mapped_b,
			"pos": b_center,
			"home": b_center,
			"state": "hanging",
			"vy": 0.0,
			"rot": 0.0,
			"cracks": 0.0,
			"smoke_t": 0.0,
			"smoke_pos": b_center,
			"hit_mobs": [],
		})
	if not _pending_restore.is_empty():
		_apply_restore(_pending_restore)
		_pending_restore.clear()


func tick(dive, dt: float, kit) -> void:
	if dive == null or dive.cave == null or dt <= 0.0:
		return
	# Animate light-root bloom and pulse cooldowns.
	for r in roots:
		if bool(r.lit):
			r.bloom = minf(1.0, float(r.bloom) + dt * 2.4)
		r.pulse_cd = maxf(0.0, float(r.pulse_cd) - dt)

	# Advance floating glowing spore trail orbs toward secret veins / ruins / mid-bosses.
	for i in range(spores.size() - 1, -1, -1):
		var s: Dictionary = spores[i]
		s.age = float(s.age) + dt
		var delay: float = float(s.delay)
		if float(s.age) < delay:
			continue
		var prog: float = clampf((float(s.age) - delay) / maxf(0.1, float(s.life)), 0.0, 1.0)
		var a: Vector2 = s.start
		var b: Vector2 = s.target
		var dir: Vector2 = (b - a).normalized()
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var arc: float = sin(prog * PI) * float(s.arc) + sin(prog * TAU * 1.5 + float(s.phase)) * 6.0
		var pos: Vector2 = a.lerp(b, smoothstep(0.0, 1.0, prog)) + perp * arc
		s.pos = pos
		if prog >= 0.45 and not bool(s.mid_revealed):
			s.mid_revealed = true
			kit.reveal_fog(dive, dive.tile_at(pos), 3)
		if prog >= 1.0:
			kit.reveal_fog(dive, dive.tile_at(b), 4)
			if dive.view != null and kit.is_on_screen(b - dive.view.cam, 48.0):
				dive.view.ring(b, GLOW_MINT, 18.0, 0.34)
			spores.remove_at(i)

	# Check player drilling near hanging rockfall seams and advance falling boulders.
	var drilling_pos := Vector2.INF
	if "drill_cell" in dive and dive.drill_cell != dive.NONE:
		drilling_pos = dive.center_of(dive.drill_cell)
	for b in boulders:
		if float(b.smoke_t) > 0.0:
			b.smoke_t = maxf(0.0, float(b.smoke_t) - dt)
		var st: String = str(b.state)
		if st == "hanging":
			if drilling_pos.is_finite() and drilling_pos.distance_to(Vector2(b.pos)) <= 32.0:
				b.cracks = float(b.cracks) + dt * 2.2
				if float(b.cracks) >= 0.42:
					_trigger_rockfall(dive, b, kit)
			else:
				b.cracks = maxf(0.0, float(b.cracks) - dt * 0.5)
		elif st == "falling":
			var vy: float = minf(360.0, float(b.vy) + 560.0 * dt)
			b.vy = vy
			var p: Vector2 = Vector2(b.pos) + Vector2(0.0, vy * dt)
			b.pos = p
			b.rot = float(b.rot) + 4.4 * dt
			# Crush any enemies beneath for 65 damage!
			if "fauna" in dive and dive.fauna != null:
				var hit_mobs: Array = b.hit_mobs
				for m_idx in range(dive.fauna.mobs.size() - 1, -1, -1):
					var m: Dictionary = dive.fauna.mobs[m_idx]
					if kit.has_ref(hit_mobs, m):
						continue
					var mp: Vector2 = m.get("p", Vector2.ZERO)
					if absf(mp.x - p.x) <= 26.0 and absf(mp.y - p.y) <= 24.0:
						hit_mobs.append(m)
						kit.damage_mob(dive, m, ROCK_DAMAGE, p, 1.2, "落岩重击")
			# Check floor impact after dropping clear of overhang.
			var drop_dist: float = p.y - Vector2(b.home).y
			var below_cell: Vector2i = dive.tile_at(p + Vector2(0.0, 12.0))
			if drop_dist >= 22.0 and (dive.cave.solid(below_cell.x, below_cell.y) or drop_dist >= 220.0):
				_shatter_rockfall(dive, b, below_cell, kit)


func use(dive, click_pos: Vector2, kit) -> bool:
	if dive == null or dive.cave == null:
		return false
	# 1. Check Light-Root Conduits.
	for r in roots:
		var rp: Vector2 = r.pos
		if not kit.is_surveyed(dive, r.cell):
			continue
		if click_pos.is_finite():
			if click_pos.distance_to(rp) > 24.0 or dive.actor.distance_to(rp) > 96.0:
				continue
		elif dive.actor.distance_to(rp) > USE_RANGE:
			continue
		return _activate_root(dive, r, kit)
	# 2. Check hanging Rockfall Seams (pry loose manually if close).
	for b in boulders:
		if str(b.state) != "hanging":
			continue
		var bp: Vector2 = b.pos
		if not kit.is_surveyed(dive, b.cell):
			continue
		if click_pos.is_finite():
			if click_pos.distance_to(bp) > 24.0 or dive.actor.distance_to(bp) > 96.0:
				continue
		elif dive.actor.distance_to(bp) > USE_RANGE:
			continue
		_trigger_rockfall(dive, b, kit)
		return true
	return false


func on_lamp(dive, kit) -> bool:
	if dive == null or dive.cave == null:
		return false
	var activated := false
	for r in roots:
		var rp: Vector2 = r.pos
		if dive.actor.distance_to(rp) <= LAMP_RANGE:
			if _activate_root(dive, r, kit):
				activated = true
	return activated


func on_shot_hit(dive, seg_a: Vector2, seg_b: Vector2, kit) -> bool:
	if dive == null or dive.cave == null:
		return false
	var hit_any := false
	for r in roots:
		if kit.segment_hits_circle(seg_a, seg_b, Vector2(r.pos) - Vector2(0.0, 4.0), 18.0):
			if _activate_root(dive, r, kit):
				hit_any = true
	for b in boulders:
		if str(b.state) != "hanging":
			continue
		if kit.segment_hits_circle(seg_a, seg_b, Vector2(b.pos), 20.0):
			_trigger_rockfall(dive, b, kit)
			hit_any = true
	return hit_any


func _activate_root(dive, r: Dictionary, kit) -> bool:
	var first_lit: bool = not bool(r.lit)
	if not first_lit and float(r.pulse_cd) > 0.0:
		return false
	r.lit = true
	r.pulse_cd = 6.0
	var pos: Vector2 = r.pos
	kit.reveal_fog(dive, r.cell, REVEAL_RADIUS)
	var target: Vector2 = _find_secret_target(dive, r.cell, pos)
	var orb_count: int = 6 if first_lit else 3
	var rng: RandomNumberGenerator = kit.seeded_rng(dive.cave, 1101 + int(r.id) * 37 + spores.size())
	for k in orb_count:
		spores.append({
			"start": pos + Vector2(0.0, -10.0),
			"target": target,
			"pos": pos + Vector2(0.0, -10.0),
			"age": 0.0,
			"delay": float(k) * 0.14,
			"life": 1.65 + float(k) * 0.10,
			"arc": rng.randf_range(-24.0, 24.0),
			"phase": float(k) * 1.1,
			"mid_revealed": false,
		})
	if dive.view != null:
		dive.view.ring(pos + Vector2(0.0, -8.0), GLOW_MINT, 34.0, 0.44)
		dive.view.burst(pos + Vector2(0.0, -8.0), GLOW_MINT, 14, 48.0)
	kit.fx("bell")
	if first_lit:
		var o2_gain: float = dive.air_max * 0.15
		kit.add_o2(dive, o2_gain)
		if dive.hud != null:
			dive.hud.float_text(pos + Vector2(0.0, -22.0), "荧苔绽放  氧气 +%d" % roundi(o2_gain), GLOW_MINT)
		var is_new: bool = kit.record_discovery("mech/s1_lightroot")
		if dive.has_method("hint"):
			dive.hint("荧苔光根绽放 · 孢子流指引隐秘矿脉与遗迹，氧气 +15%" if is_new else "荧苔光根绽放 · 驱散迷雾并指引附近秘藏", 2.8)
	else:
		if dive.hud != null:
			dive.hud.float_text(pos + Vector2(0.0, -20.0), "荧苔指引", GLOW_MINT)
	return true


func _find_secret_target(dive, origin_cell: Vector2i, origin_pos: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_d2 := INF
	# 1. Nearest active S1 elite / mid-boss.
	if "fauna" in dive and dive.fauna != null:
		for m in dive.fauna.mobs:
			if int(m.get("hp", 0)) <= 0:
				continue
			var mp: Vector2 = m.get("p", Vector2.ZERO)
			if mp.y > 66.0 * float(dive.TILE):
				continue
			if int(m.get("elite", 0)) > 0 or m.has("hunt") or m.has("mid_boss"):
				var d2 := origin_pos.distance_squared_to(mp)
				if d2 < best_d2 and d2 > 900.0:
					best_d2 = d2
					best = mp
	if best.is_finite():
		return best
	# 2. Nearest unlooted S1 ruin chamber.
	if dive.cave.sites != null and "rooms" in dive.cave.sites:
		for room in dive.cave.sites.rooms:
			var ry: int = int(room.get("y", 999))
			if ry > 64:
				continue
			var state: Dictionary = room.get("state", {})
			if bool(state.get("looted", false)):
				continue
			var rp: Vector2 = dive.center_of(Vector2i(int(room.get("x", 0)), ry + 3))
			var d2 := origin_pos.distance_squared_to(rp)
			if d2 < best_d2 and d2 > 900.0:
				best_d2 = d2
				best = rp
	if best.is_finite():
		return best
	# 3. Nearest unrevealed rich vein within 26 tiles.
	var half: int = dive.cave.half_width
	var max_y: int = mini(dive.cave.depth - 2, 62)
	for dy in range(-14, 15, 2):
		var ty: int = clampi(origin_cell.y + dy, 3, max_y)
		for dx in range(-24, 25, 2):
			var tx: int = clampi(origin_cell.x + dx, -half + 2, half - 2)
			var k: String = dive.cave.tile(tx, ty)
			if k in ["crystal", "relic", "chip", "ore"]:
				var vp: Vector2 = dive.center_of(Vector2i(tx, ty))
				var d2 := origin_pos.distance_squared_to(vp)
				if d2 < best_d2 and d2 > 2500.0:
					best_d2 = d2
					best = vp
	if best.is_finite():
		return best
	return origin_pos + Vector2(180.0 * (-1.0 if origin_cell.x > 0 else 1.0), 40.0)


func _trigger_rockfall(dive, b: Dictionary, kit) -> void:
	if str(b.state) != "hanging":
		return
	b.state = "falling"
	b.vy = 45.0
	b.hit_mobs = []
	kit.fx("break")
	if dive.view != null:
		dive.view.quake(1.6)
		dive.view.burst(Vector2(b.pos), GLOW_GOLD, 10, 42.0)


func _shatter_rockfall(dive, b: Dictionary, floor_cell: Vector2i, kit) -> void:
	b.state = "shattered"
	b.smoke_t = 0.72
	var impact_pos: Vector2 = Vector2(b.pos)
	b.smoke_pos = impact_pos
	kit.fx("blast")
	if dive.view != null:
		dive.view.quake(3.2)
		dive.view.ring(impact_pos, GLOW_GOLD, 36.0, 0.36)
		dive.view.burst(impact_pos, Color("e6ba7a"), 16, 68.0)
	# Shatter fragile floor seal tiles beneath impact to expose bonus vein cache!
	for dx in range(-1, 2):
		for dy in range(0, 2):
			kit.dig_safe(dive, floor_cell.x + dx, floor_cell.y + dy)
	if "rope" in dive and dive.rope != null:
		dive.rope.polish()
	kit.reveal_fog(dive, floor_cell, 5)
	# Spawn hidden crystal & ore bonus drops!
	var drop_origin := impact_pos + Vector2(0.0, -6.0)
	if dive.has_method("spawn_drop"):
		dive.spawn_drop("crystal", 1, drop_origin, Color("57ecff"))
		dive.spawn_drop("ore", 2, drop_origin + Vector2(8.0, 0.0), Color("ffa575"))
	elif dive.has_method("award"):
		dive.award("crystal", 1, drop_origin)
		dive.award("ore", 2, drop_origin)
	if dive.hud != null:
		dive.hud.float_text(drop_origin + Vector2(0.0, -14.0), "落岩震碎暗封！", GLOW_GOLD)


func paint_back(dive, c: CanvasItem, cam: Vector2, t: float, kit) -> void:
	if dive == null or dive.cave == null:
		return
	# 1. Light-Root Conduits
	for r in roots:
		if not kit.is_surveyed(dive, r.cell):
			continue
		var base: Vector2 = Vector2(r.base) - cam
		if not kit.is_on_screen(base, 56.0):
			continue
		var lit: bool = bool(r.lit)
		var bloom: float = float(r.bloom)
		var pulse := 0.5 + 0.5 * sin(t * (3.2 if lit else 1.8) + float(r.id) * 1.4)
		var glow_r := (26.0 + 6.0 * pulse) if lit else (12.0 + 2.5 * pulse)
		var glow_a := (0.38 + 0.14 * pulse) if lit else (0.14 + 0.06 * pulse)
		kit.draw_glow(c, base + Vector2(0.0, -18.0), glow_r, GLOW_MINT, glow_a)
		var path := TEX_ROOT_LIT if lit else TEX_ROOT_DIM
		var sway := sin(t * 1.9 + float(r.id)) * (0.04 if lit else 0.015)
		var sc := Vector2(1.0 + 0.06 * sin(bloom * PI), 1.0 + 0.05 * pulse * bloom)
		kit.draw_sprite_grounded(c, path, base + Vector2(0.0, 2.0), 34.0, Color.WHITE, false, sc, sway)

	# 2. Hanging / Falling Rockfall Boulders & Impact Smoke
	for b in boulders:
		var st: String = str(b.state)
		if st == "shattered":
			var sm: float = float(b.smoke_t)
			if sm > 0.0:
				var sp: Vector2 = Vector2(b.smoke_pos) - cam
				if kit.is_on_screen(sp, 56.0):
					var prog := clampf(1.0 - sm / 0.72, 0.0, 1.0)
					var fr := clampi(floori(prog * 3.99), 0, 3)
					kit.draw_sprite_centered(c, TEX_SMOKE[fr], sp - Vector2(0.0, prog * 14.0), 26.0 + prog * 18.0, Color(1.0, 0.94, 0.84, (1.0 - prog) * 0.78))
			continue
		if not kit.is_surveyed(dive, b.cell):
			continue
		var bp: Vector2 = Vector2(b.pos) - cam
		if not kit.is_on_screen(bp, 48.0):
			continue
		var jitter := Vector2.ZERO
		if st == "hanging" and float(b.cracks) > 0.01:
			jitter = Vector2(sin(t * 48.0) * 1.6, cos(t * 41.0) * 1.0)
		var glow_a := 0.22 + 0.14 * sin(t * 3.8 + float(b.id)) + float(b.cracks) * 0.35
		kit.draw_glow(c, bp + jitter, 18.0, GLOW_GOLD, glow_a)
		kit.draw_sprite_centered(c, TEX_BOULDER, bp + jitter, 24.0, Color.WHITE, false, Vector2.ONE, float(b.rot))


func paint_front(dive, c: CanvasItem, cam: Vector2, t: float, kit) -> void:
	if dive == null or dive.cave == null:
		return
	# 1. Floating glowing Spore Orbs
	for s in spores:
		if float(s.age) < float(s.delay):
			continue
		var sp: Vector2 = Vector2(s.pos) - cam
		if not kit.is_on_screen(sp, 36.0):
			continue
		var pulse := 0.85 + 0.22 * sin(t * 9.0 + float(s.phase))
		kit.draw_glow(c, sp, 13.0 * pulse, GLOW_MINT, 0.48)
		kit.draw_sprite_centered(c, TEX_SPORE_ORB, sp, 12.0 * pulse, Color.WHITE, false, Vector2.ONE, t * 1.4 + float(s.phase))

	# 2. Interact prompts for nearby Light-Roots & Boulders
	for r in roots:
		if not kit.is_surveyed(dive, r.cell):
			continue
		var rp: Vector2 = r.pos
		if dive.actor.distance_to(rp) <= USE_RANGE + 8.0:
			var sc: Vector2 = rp - cam + Vector2(0.0, -36.0)
			if kit.is_on_screen(sc, 32.0):
				var label := "[E]/[L] 点亮荧苔光根" if not bool(r.lit) else "[E] 重放孢子指引"
				if bool(r.lit) and float(r.pulse_cd) > 0.0:
					continue
				kit.draw_prompt(c, sc, label, GLOW_MINT)
	for b in boulders:
		if str(b.state) != "hanging" or not kit.is_surveyed(dive, b.cell):
			continue
		var bp: Vector2 = b.pos
		if dive.actor.distance_to(bp) <= USE_RANGE + 8.0:
			var sc: Vector2 = bp - cam + Vector2(0.0, -24.0)
			if kit.is_on_screen(sc, 32.0):
				kit.draw_prompt(c, sc, "[E]/射击 震落悬岩", GLOW_GOLD)


func tip(dive, world_pos: Vector2, kit) -> String:
	for r in roots:
		if not kit.is_surveyed(dive, r.cell):
			continue
		if world_pos.distance_to(Vector2(r.pos)) <= 22.0:
			if bool(r.lit):
				return "荧苔光根（已绽放）  ·  [E]/[L] 重新指引秘藏"
			return "荧苔光根  ·  [E]/[L]/射击 唤醒\n驱散 10 格迷雾、恢复 15% 氧气，并释放孢子指向附近秘藏"
	for b in boulders:
		if str(b.state) != "hanging" or not kit.is_surveyed(dive, b.cell):
			continue
		if world_pos.distance_to(Vector2(b.pos)) <= 20.0:
			return "脆弱悬岩缝  ·  射击/钻探/[E] 震落\n砸击下方敌人造成 65 伤害，并震开隐藏矿藏密室"
	return ""


func packed() -> Dictionary:
	var lit_ids: Array[int] = []
	for r in roots:
		if bool(r.lit):
			lit_ids.append(int(r.id))
	var shattered_ids: Array[int] = []
	for b in boulders:
		if str(b.state) == "shattered":
			shattered_ids.append(int(b.id))
	return {"lit": lit_ids, "shattered": shattered_ids}


func restore(data: Dictionary) -> void:
	if data.is_empty():
		return
	if roots.is_empty() and boulders.is_empty():
		_pending_restore = data.duplicate(true)
		return
	_apply_restore(data)


func _apply_restore(data: Dictionary) -> void:
	var lit_list: Array = data.get("lit", [])
	for r in roots:
		if lit_list.has(int(r.id)):
			r.lit = true
			r.bloom = 1.0
	var shat_list: Array = data.get("shattered", [])
	for b in boulders:
		if shat_list.has(int(b.id)):
			b.state = "shattered"
			b.smoke_t = 0.0
