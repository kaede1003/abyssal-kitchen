extends RefCounted
## S3 毒沼晶窟层 (y = 140..240, 700–1200m) Stratum Mechanics:
## 1. Resonant Crystal Prisms (6 rotatable 4-dir turrets firing commercial hand-painted acoustic beams)
## 2. Purifier Wind-Towers (3 towers purging toxic miasma within 36 tiles & stunning crystal foes/clones)
## 3. Giant Bounce-Cap Mushrooms (6 spring trampolines across S3 acid chasms, vel.y = -315)

const TEX_PRISM_IDLE := "res://game/art/v23/mechanisms/s3_prism_crystal.png"
const TEX_PRISM_LIT := "res://game/art/v23/mechanisms/s3_prism_lit.png"
const TEX_BEAM_SEG := "res://game/art/v23/mechanisms/s3_beam_seg.png"
const TEX_TOWER_DIM := "res://game/art/v23/mechanisms/s3_wind_tower_dim.png"
const TEX_TOWER_SPIN := "res://game/art/v23/mechanisms/s3_wind_tower_spin.png"
const TEX_SHROOM_IDLE := "res://game/art/v23/mechanisms/s3_bounce_shroom_idle.png"
const TEX_SHROOM_BOING := "res://game/art/v23/mechanisms/s3_bounce_shroom_boing.png"

# Directions: 0=E, 1=S, 2=W, 3=N
const DIRS := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
const DIR_LABELS := ["东 →", "南 ↓", "西 ←", "北 ↑"]

# 3 aligned acoustic circuits (West / Center / East): Prism A -> Prism B -> Wind-Tower
# [cell, initial_dir]
const PRISM_SPECS := [
	[Vector2i(-146, 174), 1], [Vector2i(-118, 174), 2],
	[Vector2i(-16, 186), 3],  [Vector2i(14, 186), 0],
	[Vector2i(116, 176), 1],  [Vector2i(144, 176), 3],
]
const TOWER_COORDS := [
	Vector2i(-118, 190), Vector2i(14, 202), Vector2i(144, 192),
]
const SHROOM_COORDS := [
	Vector2i(-158, 206), Vector2i(-92, 212), Vector2i(-34, 198),
	Vector2i(36, 208), Vector2i(98, 214), Vector2i(156, 204),
]

const GLOW_PRISM := Color("84f4ff")
const GLOW_VIOLET := Color("d285ff")
const GLOW_PURIFY := Color("78ffca")
const USE_RANGE := 48.0
const PURIFY_RADIUS_TILES := 36.0
const BEAM_RANGE := 740.0
const BEAM_DAMAGE := 32
const BOUNCE_VEL_Y := -315.0

var prisms: Array[Dictionary] = []
var towers: Array[Dictionary] = []
var shrooms: Array[Dictionary] = []
var beams: Array[Dictionary] = []
var _pending_restore: Dictionary = {}


func setup(dive, kit) -> void:
	prisms.clear()
	towers.clear()
	shrooms.clear()
	beams.clear()
	if dive == null or dive.cave == null or not dive.cave.continental:
		return
	var tile: float = float(dive.TILE)
	for i in PRISM_SPECS.size():
		var spec: Array = PRISM_SPECS[i]
		var raw: Vector2i = spec[0]
		# Keep exact mapped circuit coordinates so horizontal/vertical beams align cleanly!
		var cell: Vector2i = kit.map_cell(dive.cave, raw.x, raw.y)
		kit.carve_pocket(dive, cell.x, cell.y, 2, 2, 0)
		kit.ensure_pedestal(dive, cell.x, cell.y, 1, 2)
		var center: Vector2 = dive.center_of(cell)
		prisms.append({
			"id": i,
			"cell": cell,
			"pos": center,
			"base": Vector2(center.x, center.y + tile * 0.5),
			"dir": int(spec[1]) % 4,
			"lit_t": 0.0,
		})
	for i in TOWER_COORDS.size():
		var raw_t: Vector2i = TOWER_COORDS[i]
		var t_cell: Vector2i = kit.map_cell(dive.cave, raw_t.x, raw_t.y)
		kit.carve_pocket(dive, t_cell.x, t_cell.y, 2, 2, 0)
		kit.ensure_pedestal(dive, t_cell.x, t_cell.y, 1, 2)
		var tc: Vector2 = dive.center_of(t_cell)
		towers.append({
			"id": i,
			"cell": t_cell,
			"pos": tc,
			"base": Vector2(tc.x, tc.y + tile * 0.5),
			"active": false,
			"spin_t": 0.0,
		})
	for i in SHROOM_COORDS.size():
		var raw_s: Vector2i = SHROOM_COORDS[i]
		var mapped_s: Vector2i = kit.map_cell(dive.cave, raw_s.x, raw_s.y)
		var s_cell: Vector2i = kit.snap_floor(dive, mapped_s.x, mapped_s.y, 8)
		# Give generous upward headroom so bounce caps spring cleanly across acid chasms.
		kit.carve_pocket(dive, s_cell.x, s_cell.y, 2, 4, 0)
		kit.ensure_pedestal(dive, s_cell.x, s_cell.y, 1, 2)
		var sc: Vector2 = dive.center_of(s_cell)
		shrooms.append({
			"id": i,
			"cell": s_cell,
			"pos": sc,
			"base": Vector2(sc.x, sc.y + tile * 0.5),
			"boing_t": 0.0,
			"cool": 0.0,
		})
	if not _pending_restore.is_empty():
		_apply_restore(_pending_restore)
		_pending_restore.clear()


func poison_mitigation(world_pos: Vector2) -> float:
	var best := 0.0
	var max_r := PURIFY_RADIUS_TILES * 20.0
	for tw in towers:
		if not bool(tw.active):
			continue
		var d := world_pos.distance_to(Vector2(tw.pos))
		if d <= max_r:
			var falloff := 1.0 - smoothstep(max_r * 0.80, max_r, d)
			best = maxf(best, 0.65 * falloff)
	return best


func tick(dive, dt: float, kit) -> void:
	if dive == null or dive.cave == null or dt <= 0.0:
		return
	for p in prisms:
		p.lit_t = maxf(0.0, float(p.lit_t) - dt)
	for tw in towers:
		if bool(tw.active):
			tw.spin_t = float(tw.spin_t) + dt
	for i in range(beams.size() - 1, -1, -1):
		var bm: Dictionary = beams[i]
		bm.age = float(bm.age) + dt
		if float(bm.age) >= float(bm.life):
			beams.remove_at(i)

	# Passive toxic swamp mitigation inside a spinning Wind-Tower aura.
	var p_mit := poison_mitigation(dive.actor)
	if p_mit > 0.01 and str(dive.get("intake")) == "swamp" and dive.hp > 0.0:
		kit.add_o2(dive, p_mit * 1.35 * dt)

	# Giant Bounce-Cap Mushrooms: spring diver upward cleanly when landing on cap!
	var actor: Vector2 = dive.actor
	var foot_y: float = actor.y + float(dive.FOOT.y)
	for s in shrooms:
		s.boing_t = maxf(0.0, float(s.boing_t) - dt)
		s.cool = maxf(0.0, float(s.cool) - dt)
		if float(s.cool) > 0.0 or bool(dive.climbing) or bool(dive.recovering) or dive.hp <= 0.0:
			continue
		var sp: Vector2 = s.pos
		var cap_y: float = Vector2(s.base).y - 24.0
		if absf(actor.x - sp.x) <= 19.0 and foot_y >= cap_y - 6.0 and foot_y <= Vector2(s.base).y + 4.0 and float(dive.vel.y) >= -24.0:
			dive.vel.y = BOUNCE_VEL_Y
			dive.grounded = false
			dive.fall_distance = 0.0
			if "_jet_cushion" in dive:
				dive._jet_cushion = 0.45
			s.boing_t = 0.50
			s.cool = 0.28
			kit.fx("jump")
			kit.fx("bubble")
			if dive.view != null:
				dive.view.ring(Vector2(sp.x, cap_y), GLOW_VIOLET, 24.0, 0.30)
				dive.view.burst(Vector2(sp.x, cap_y), GLOW_PRISM, 10, 46.0)
			if dive.hud != null:
				dive.hud.float_text(Vector2(sp.x, cap_y - 12.0), "弹射菇！", GLOW_PRISM)


func use(dive, click_pos: Vector2, kit) -> bool:
	if dive == null or dive.cave == null:
		return false
	for p in prisms:
		if not kit.is_surveyed(dive, p.cell):
			continue
		var pp: Vector2 = p.pos
		if click_pos.is_finite():
			if click_pos.distance_to(pp) > 24.0 or dive.actor.distance_to(pp) > 96.0:
				continue
		elif dive.actor.distance_to(pp) > USE_RANGE:
			continue
		p.dir = (int(p.dir) + 1) % 4
		p.lit_t = maxf(float(p.lit_t), 0.75)
		kit.fx("click")
		kit.fx("select")
		if dive.view != null:
			dive.view.ring(pp + Vector2(0.0, -8.0), GLOW_PRISM, 20.0, 0.26)
		if dive.hud != null:
			dive.hud.float_text(pp + Vector2(0.0, -24.0), "棱镜转向 " + DIR_LABELS[int(p.dir)], GLOW_PRISM)
		# Fire a short resonance test pulse immediately so alignment feedback is crisp!
		_fire_prism_chain(dive, p, 1.35, kit)
		return true
	return false


func on_lamp(dive, kit) -> bool:
	if dive == null or dive.cave == null:
		return false
	for p in prisms:
		if dive.actor.distance_to(Vector2(p.pos)) <= 100.0:
			_fire_prism_chain(dive, p, 2.8, kit)
			return true
	return false


func on_shot_hit(dive, seg_a: Vector2, seg_b: Vector2, kit) -> bool:
	if dive == null or dive.cave == null:
		return false
	for p in prisms:
		var center: Vector2 = Vector2(p.pos) + Vector2(0.0, -6.0)
		if kit.segment_hits_circle(seg_a, seg_b, center, 20.0):
			_fire_prism_chain(dive, p, 2.8, kit)
			return true
	return false


func _fire_prism_chain(dive, start_prism: Dictionary, life: float, kit) -> void:
	kit.fx("seal")
	var visited: Dictionary = {}
	var hit_mobs: Array = []
	var cur: Dictionary = start_prism
	for _hop in 6:
		var cid: int = int(cur.id)
		if visited.has(cid):
			break
		visited[cid] = true
		cur.lit_t = maxf(float(cur.lit_t), life)
		var origin: Vector2 = Vector2(cur.pos) + Vector2(0.0, -10.0)
		var dir: Vector2 = DIRS[int(cur.dir) % 4]
		var end_pt: Vector2 = origin + dir * BEAM_RANGE
		var best_dist: float = BEAM_RANGE
		var next_prism: Dictionary = {}
		var hit_tower: Dictionary = {}

		# Check aligned neighbor prisms along ray (within 22 px perpendicular tolerance).
		for other in prisms:
			if int(other.id) == cid or visited.has(int(other.id)):
				continue
			var op: Vector2 = Vector2(other.pos) + Vector2(0.0, -10.0)
			var delta: Vector2 = op - origin
			var along: float = delta.dot(dir)
			if along <= 16.0 or along >= best_dist:
				continue
			var perp: float = absf(delta.cross(dir))
			if perp <= 22.0:
				best_dist = along
				end_pt = op
				next_prism = other
				hit_tower = {}

		# Check aligned Purifier Wind-Towers along ray.
		for tw in towers:
			var tp: Vector2 = Vector2(tw.pos) + Vector2(0.0, -12.0)
			var delta: Vector2 = tp - origin
			var along: float = delta.dot(dir)
			if along <= 16.0 or along >= best_dist:
				continue
			var perp: float = absf(delta.cross(dir))
			if perp <= 26.0:
				best_dist = along
				end_pt = tp
				hit_tower = tw
				next_prism = {}

		# If aiming into open rock with no target mechanism, stop cleanly at solid bedrock/wall after 320px.
		if next_prism.is_empty() and hit_tower.is_empty():
			var cap_d := minf(best_dist, 340.0)
			for step in range(20, int(cap_d), 10):
				var test_p := origin + dir * float(step)
				var tc: Vector2i = dive.tile_at(test_p)
				if dive.cave.tile(tc.x, tc.y) == "bedrock":
					cap_d = float(step)
					break
			end_pt = origin + dir * cap_d

		beams.append({
			"a": origin,
			"b": end_pt,
			"age": 0.0,
			"life": life,
		})

		# Acoustic beam damages & stuns enemies crossed along the segment!
		if "fauna" in dive and dive.fauna != null:
			for m_idx in range(dive.fauna.mobs.size() - 1, -1, -1):
				var m: Dictionary = dive.fauna.mobs[m_idx]
				if kit.has_ref(hit_mobs, m) or int(m.get("hp", 0)) <= 0:
					continue
				var mp: Vector2 = m.get("p", Vector2.ZERO)
				if kit.segment_hits_circle(origin, end_pt, mp, 18.0):
					hit_mobs.append(m)
					kit.damage_mob(dive, m, BEAM_DAMAGE, mp, 1.0, "声波共振")

		if not hit_tower.is_empty():
			_activate_wind_tower(dive, hit_tower, kit)
			break
		if next_prism.is_empty():
			break
		cur = next_prism


func _activate_wind_tower(dive, tw: Dictionary, kit) -> void:
	var was_active: bool = bool(tw.active)
	tw.active = true
	var tp: Vector2 = tw.pos
	kit.reveal_fog(dive, tw.cell, 12)
	if dive.view != null:
		dive.view.ring(tp + Vector2(0.0, -14.0), GLOW_PURIFY, 48.0, 0.52)
		dive.view.burst(tp + Vector2(0.0, -14.0), GLOW_PURIFY, 18, 68.0)
		dive.view.quake(1.8)
	kit.fx("win" if not was_active else "bell")

	# Stun nearby crystal foes and Chrono Moth-Queen clones within 36 tiles!
	var stun_r := PURIFY_RADIUS_TILES * 20.0
	if "fauna" in dive and dive.fauna != null:
		for m_idx in range(dive.fauna.mobs.size() - 1, -1, -1):
			var m: Dictionary = dive.fauna.mobs[m_idx]
			if int(m.get("hp", 0)) <= 0:
				continue
			var mp: Vector2 = m.get("p", Vector2.ZERO)
			if mp.distance_to(tp) <= stun_r:
				var is_clone: bool = bool(m.get("clone", false)) or str(m.get("kind", "")).find("clone") >= 0 or str(m.get("hunt", "")) == "moth"
				kit.damage_mob(dive, m, 45 if is_clone else 20, mp, 2.5, "净风震荡")

	var is_new: bool = kit.record_discovery("mech/s3_prism")
	if not was_active:
		if dive.hud != null:
			dive.hud.float_text(tp + Vector2(0.0, -28.0), "净风塔启动！毒雾净化", GLOW_PURIFY)
		if dive.has_method("hint"):
			dive.hint("共鸣棱镜启动净风塔 · 36 格毒沼净化并震晕附近晶兽与蝶影！" if is_new else "净风塔已永久运转 · 周边毒雾大幅减缓", 3.2)


func paint_back(dive, c: CanvasItem, cam: Vector2, t: float, kit) -> void:
	if dive == null or dive.cave == null:
		return
	# 1. Resonant Crystal Prisms
	for p in prisms:
		if not kit.is_surveyed(dive, p.cell):
			continue
		var base: Vector2 = Vector2(p.base) - cam
		if not kit.is_on_screen(base, 56.0):
			continue
		var lit: bool = float(p.lit_t) > 0.0
		var pulse := 0.5 + 0.5 * sin(t * 3.8 + float(p.id))
		kit.draw_glow(c, base + Vector2(0.0, -18.0), (26.0 if lit else 15.0) + 3.0 * pulse, GLOW_PRISM if lit else GLOW_VIOLET, 0.42 if lit else 0.20)
		kit.draw_sprite_grounded(c, TEX_PRISM_LIT if lit else TEX_PRISM_IDLE, base + Vector2(0.0, 2.0), 34.0)
		# Crisp directional pointer stub using commercial s3_beam_seg.png (ZERO procedural arrows!)
		var dvec: Vector2 = DIRS[int(p.dir) % 4]
		var stub_a: Vector2 = base + Vector2(0.0, -18.0) + dvec * 9.0
		var stub_b: Vector2 = stub_a + dvec * (16.0 + 3.0 * pulse)
		kit.draw_tiled_strip(c, TEX_BEAM_SEG, stub_a, stub_b, 8.5, Color(1.0, 1.0, 1.0, 0.78 if lit else 0.52), t * 22.0)

	# 2. Purifier Wind-Towers
	for tw in towers:
		if not kit.is_surveyed(dive, tw.cell):
			continue
		var base: Vector2 = Vector2(tw.base) - cam
		if not kit.is_on_screen(base, 64.0):
			continue
		var act: bool = bool(tw.active)
		var pulse := 0.5 + 0.5 * sin(t * 4.5 + float(tw.id))
		if act:
			kit.draw_glow(c, base + Vector2(0.0, -22.0), 38.0 + 7.0 * pulse, GLOW_PURIFY, 0.36 + 0.10 * pulse)
		else:
			kit.draw_glow(c, base + Vector2(0.0, -20.0), 16.0, GLOW_PRISM, 0.14)
		var sway := sin(t * 8.0) * 0.015 if act else 0.0
		kit.draw_sprite_grounded(c, TEX_TOWER_SPIN if act else TEX_TOWER_DIM, base + Vector2(0.0, 2.0), 42.0, Color.WHITE, false, Vector2.ONE, sway)

	# 3. Giant Bounce-Cap Mushrooms
	for s in shrooms:
		if not kit.is_surveyed(dive, s.cell):
			continue
		var base: Vector2 = Vector2(s.base) - cam
		if not kit.is_on_screen(base, 56.0):
			continue
		var bt: float = float(s.boing_t)
		var is_boing: bool = bt > 0.0
		var sc := Vector2.ONE
		if is_boing:
			var w := sin((0.50 - bt) * 28.0) * (bt / 0.50)
			sc = Vector2(1.0 - 0.18 * w, 1.0 + 0.22 * w)
		kit.draw_glow(c, base + Vector2(0.0, -16.0), 22.0 if is_boing else 15.0, GLOW_PRISM, 0.34 if is_boing else 0.18)
		kit.draw_sprite_grounded(c, TEX_SHROOM_BOING if is_boing else TEX_SHROOM_IDLE, base + Vector2(0.0, 2.0), 32.0, Color.WHITE, false, sc)


func paint_front(dive, c: CanvasItem, cam: Vector2, t: float, kit) -> void:
	if dive == null or dive.cave == null:
		return
	# 1. Commercial hand-painted Acoustic Resonance Beams (s3_beam_seg.png)
	for bm in beams:
		var a: Vector2 = Vector2(bm.a) - cam
		var b: Vector2 = Vector2(bm.b) - cam
		var prog := clampf(float(bm.age) / maxf(0.1, float(bm.life)), 0.0, 1.0)
		var alpha := clampf((1.0 - prog) * 2.4, 0.0, 1.0)
		var thickness := 13.5 * (0.88 + 0.16 * sin(t * 24.0))
		kit.draw_tiled_strip(c, TEX_BEAM_SEG, a, b, thickness, Color(1.0, 1.0, 1.0, alpha), t * 95.0)
		kit.draw_glow(c, a, 16.0, GLOW_PRISM, 0.45 * alpha)
		kit.draw_glow(c, b, 20.0, GLOW_VIOLET, 0.48 * alpha)

	# 2. Interact prompts for nearby Prisms
	for p in prisms:
		if not kit.is_surveyed(dive, p.cell):
			continue
		var pp: Vector2 = p.pos
		if dive.actor.distance_to(pp) <= USE_RANGE + 8.0:
			var sc: Vector2 = pp - cam + Vector2(0.0, -36.0)
			if kit.is_on_screen(sc, 32.0):
				kit.draw_prompt(c, sc, "[E] 旋转棱镜(" + DIR_LABELS[int(p.dir)] + ") · 射击激发", GLOW_PRISM)


func tip(dive, world_pos: Vector2, kit) -> String:
	for p in prisms:
		if not kit.is_surveyed(dive, p.cell):
			continue
		if world_pos.distance_to(Vector2(p.pos)) <= 22.0:
			return "共鸣晶柱棱镜（朝向 %s）  ·  [E] 旋转 / 射击发射声波\n串联光束击中净风塔可永久净化周边毒雾" % DIR_LABELS[int(p.dir)]
	for tw in towers:
		if not kit.is_surveyed(dive, tw.cell):
			continue
		if world_pos.distance_to(Vector2(tw.pos)) <= 24.0:
			if bool(tw.active):
				return "净风塔（运转中）  ·  36 格内毒雾危害大幅降低"
			return "休眠净风塔  ·  用共鸣棱镜声波光束击中启动\n可永久净化 36 格毒沼并震晕晶兽与蝶影"
	for s in shrooms:
		if not kit.is_surveyed(dive, s.cell):
			continue
		if world_pos.distance_to(Vector2(s.pos)) <= 22.0:
			return "巨型弹射菇  ·  踩上菌盖高高弹起，飞跃毒沼裂隙"
	return ""


func packed() -> Dictionary:
	var dirs: Array[int] = []
	for p in prisms:
		dirs.append(int(p.dir))
	var active_towers: Array[int] = []
	for tw in towers:
		if bool(tw.active):
			active_towers.append(int(tw.id))
	return {"dirs": dirs, "towers": active_towers}


func restore(data: Dictionary) -> void:
	if data.is_empty():
		return
	if prisms.is_empty() and towers.is_empty():
		_pending_restore = data.duplicate(true)
		return
	_apply_restore(data)


func _apply_restore(data: Dictionary) -> void:
	var dirs: Array = data.get("dirs", [])
	for i in mini(dirs.size(), prisms.size()):
		prisms[i].dir = int(dirs[i]) % 4
	var active_list: Array = data.get("towers", [])
	for tw in towers:
		if active_list.has(int(tw.id)):
			tw.active = true
