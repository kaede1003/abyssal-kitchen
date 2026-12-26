extends RefCounted
## S2 暗河潮窟层 (y = 60..140, 300–700m) Stratum Mechanics:
## 1. Periodic 45-second Smooth Low Tide / High Tide Cycle (used by S2 Mid-Boss 月潮伞母)
## 2. Ancient Hydraulic Sluice Valves (4 valves) + Buoyant Coral-Cork Walkable Platforms
## 3. Directional Hydro-Jet Current Vents (4 fast traversal water currents + +8 O2/s bubble stream)

const TEX_SLUICE_CLOSED := "res://game/art/v23/mechanisms/s2_sluice_closed.png"
const TEX_SLUICE_OPEN := "res://game/art/v23/mechanisms/s2_sluice_open.png"
const TEX_BUOY_PLAT := "res://game/art/v23/mechanisms/s2_buoy_platform.png"
const TEX_CURRENT_VENT_BODY := "res://game/art/v41/mechanisms/s2_current_vent_body.png"
const TEX_HYDRO_JETS := [
	"res://game/art/v41/vfx/s2_hydro_jet_0.png",
	"res://game/art/v41/vfx/s2_hydro_jet_1.png",
	"res://game/art/v41/vfx/s2_hydro_jet_2.png",
	"res://game/art/v41/vfx/s2_hydro_jet_3.png",
]
const TEX_SPLASH_MIST := "res://game/art/v41/vfx/fluid_splash_mist.png"
const TEX_BUBBLE := "res://game/art/v23/vfx/boss_o2_bubble.png"

const TIDE_PERIOD := 45.0
const VALVE_COORDS := [
	Vector2i(-128, 92), Vector2i(-54, 108), Vector2i(58, 96), Vector2i(136, 112),
]
# [cell, direction (+1 right / -1 left)]
const VENT_SPECS := [
	[Vector2i(-152, 82), 1],
	[Vector2i(-22, 86), -1],
	[Vector2i(22, 118), 1],
	[Vector2i(150, 122), -1],
]

const GLOW_AQUA := Color("62e8ff")
const GLOW_TIDE := Color("94f6ff")
const USE_RANGE := 48.0
const DRAIN_RADIUS := 240.0
const JET_LENGTH := 185.0
const JET_HALF_H := 20.0
const JET_O2_PER_SEC := 8.0
const PLAT_HALF_W := 22.0
const PLAT_LIFT_PX := 66.0

var tide_clock := 0.0
var valves: Array[Dictionary] = []
var platforms: Array[Dictionary] = []
var vents: Array[Dictionary] = []
var _o2_toast_cd := 0.0
var _pending_restore: Dictionary = {}


func setup(dive, kit) -> void:
	valves.clear()
	platforms.clear()
	vents.clear()
	_o2_toast_cd = 0.0
	if dive == null or dive.cave == null or not dive.cave.continental:
		return
	var tile: float = float(dive.TILE)
	for i in VALVE_COORDS.size():
		var raw: Vector2i = VALVE_COORDS[i]
		var mapped: Vector2i = kit.map_cell(dive.cave, raw.x, raw.y)
		var cell: Vector2i = kit.snap_floor(dive, mapped.x, mapped.y, 8)
		kit.carve_pocket(dive, cell.x, cell.y, 2, 2, 0)
		kit.ensure_pedestal(dive, cell.x, cell.y, 1, 2)
		var center: Vector2 = dive.center_of(cell)
		valves.append({
			"id": i,
			"cell": cell,
			"pos": center,
			"base": Vector2(center.x, center.y + tile * 0.5),
			"open": false,
			"spin": 0.0,
		})
		# Paired Buoyant Coral-Cork Platform beside valve + elevated treasure alcove above!
		var side: int = 1 if i % 2 == 0 else -1
		var plat_cell := Vector2i(clampi(cell.x + side * 4, -dive.cave.half_width + 6, dive.cave.half_width - 6), cell.y)
		kit.carve_pocket(dive, plat_cell.x, plat_cell.y, 2, 5, 0)
		# Carve small elevated treasure alcove reachable when the platform rises!
		var alcove_cell := Vector2i(clampi(plat_cell.x + side * 2, -dive.cave.half_width + 5, dive.cave.half_width - 5), maxi(62, plat_cell.y - 4))
		kit.carve_pocket(dive, alcove_cell.x, alcove_cell.y, 2, 1, 0)
		var p_center: Vector2 = dive.center_of(plat_cell)
		platforms.append({
			"id": i,
			"valve_id": i,
			"cell": plat_cell,
			"base_pos": p_center + Vector2(0.0, 4.0),
			"pos": p_center + Vector2(0.0, 4.0),
			"prev_y": p_center.y + 4.0,
			"lift": 0.0,
		})

	for i in VENT_SPECS.size():
		var spec: Array = VENT_SPECS[i]
		var raw_v: Vector2i = spec[0]
		var dir: int = int(spec[1])
		var mapped_v: Vector2i = kit.map_cell(dive.cave, raw_v.x, raw_v.y)
		var v_cell: Vector2i = kit.snap_floor(dive, mapped_v.x, mapped_v.y, 8)
		# Carve open tunnel along jet nozzle so the water current flows cleanly.
		kit.carve_pocket(dive, v_cell.x + dir * 2, v_cell.y, 3, 1, 0)
		kit.ensure_pedestal(dive, v_cell.x, v_cell.y, 1, 2)
		var vc: Vector2 = dive.center_of(v_cell)
		vents.append({
			"id": i,
			"cell": v_cell,
			"pos": vc,
			"base": Vector2(vc.x, vc.y + tile * 0.5),
			"dir": dir,
		})

	if not _pending_restore.is_empty():
		_apply_restore(_pending_restore)
		_pending_restore.clear()


func tide_level() -> float:
	return 0.5 - 0.5 * cos(TAU * tide_clock / TIDE_PERIOD)


func is_low_tide() -> bool:
	return tide_level() < 0.38


func water_mitigation(world_pos: Vector2) -> float:
	var best := 0.0
	for v in valves:
		if not bool(v.open):
			continue
		var d := world_pos.distance_to(Vector2(v.pos))
		if d <= DRAIN_RADIUS:
			var falloff := 1.0 - smoothstep(DRAIN_RADIUS * 0.72, DRAIN_RADIUS, d)
			best = maxf(best, 0.65 * falloff)
	return best


func rail(dive, drop: float) -> float:
	if dive == null or drop <= 0.0:
		return drop
	var actor: Vector2 = dive.actor
	var foot_y: float = actor.y + float(dive.FOOT.y)
	var best := drop
	for p in platforms:
		var pp: Vector2 = p.pos
		if absf(actor.x - pp.x) > PLAT_HALF_W + 3.0:
			continue
		var deck_y: float = pp.y - 6.0
		var gap: float = deck_y - foot_y
		if gap >= -1.5 and gap < best:
			best = maxf(0.0, gap)
	return best


func tick(dive, dt: float, kit) -> void:
	if dive == null or dive.cave == null or dt <= 0.0:
		return
	tide_clock = fposmod(tide_clock + dt, TIDE_PERIOD)
	_o2_toast_cd = maxf(0.0, _o2_toast_cd - dt)
	var cur_tide := tide_level()
	var t_now: float = float(dive.elapsed)

	# 1. Update valves, local water drain mitigation & nearby S2 Jelly Mid-Boss weakening.
	for v in valves:
		if bool(v.open):
			v.spin = float(v.spin) + dt * 2.2
			var vp: Vector2 = v.pos
			# Weaken nearby aquatic / S2 Moon-Jelly mid-boss inside drained zone!
			if "fauna" in dive and dive.fauna != null:
				for m in dive.fauna.mobs:
					if int(m.get("hp", 0)) <= 0:
						continue
					var mp: Vector2 = m.get("p", Vector2.ZERO)
					if mp.distance_squared_to(vp) <= DRAIN_RADIUS * DRAIN_RADIUS:
						var title := str(m.get("field_title", ""))
						var kind := str(m.get("kind", ""))
						if kind == "slime" or str(m.get("hunt", "")) == "bell" or title.find("月潮") >= 0 or kind.find("jelly") >= 0:
							m["tide_weakened"] = true
							m["exposed"] = maxf(float(m.get("exposed", 0.0)), 0.35)

	# Reduce diver water exposure penalty by 65% near an open Sluice Valve.
	var w_mit := water_mitigation(dive.actor)
	if w_mit > 0.01 and str(dive.get("intake")) == "water" and dive.hp > 0.0:
		var bonus_o2: float = w_mit * 1.15 * dt
		kit.add_o2(dive, bonus_o2)

	# 2. Update Buoyant Coral-Cork Platforms & smoothly lift riding diver!
	var down_held := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	for p in platforms:
		var vid: int = int(p.valve_id)
		var v_open: bool = vid >= 0 and vid < valves.size() and bool(valves[vid].open)
		var target_lift: float = 1.0 if v_open else (0.10 + 0.30 * cur_tide)
		p.lift = move_toward(float(p.lift), target_lift, dt * 0.62)
		var bob := sin(t_now * 2.3 + float(p.id) * 1.5) * 2.2
		var old_y: float = Vector2(p.pos).y
		var base_p: Vector2 = p.base_pos
		var new_pos := Vector2(base_p.x, base_p.y - float(p.lift) * PLAT_LIFT_PX + bob)
		p.prev_y = old_y
		p.pos = new_pos
		# Support and smoothly lift the diver if standing on top of the buoyant platform!
		if not down_held and not bool(dive.climbing) and float(dive.vel.y) >= -15.0:
			var actor: Vector2 = dive.actor
			var foot_y: float = actor.y + float(dive.FOOT.y)
			var old_deck: float = old_y - 6.0
			var new_deck: float = new_pos.y - 6.0
			if absf(actor.x - new_pos.x) <= PLAT_HALF_W + 3.0 and foot_y >= minf(old_deck, new_deck) - 4.0 and foot_y <= maxf(old_deck, new_deck) + 7.5:
				var dy := (new_deck - float(dive.FOOT.y)) - actor.y
				if absf(dy) > 0.001 and "rope" in dive and dive.rope != null:
					dive.rope.move_axis(1, dy)
				dive.vel.y = 0.0
				dive.grounded = true
				dive.fall_distance = 0.0

	# 3. Directional Hydro-Jet Current Vents: push diver horizontally & refill +8 O2/s!
	if dive.hp > 0.0 and not bool(dive.climbing) and not bool(dive.recovering):
		for vent in vents:
			var vp: Vector2 = vent.pos
			var dir: int = int(vent.dir)
			var rel: Vector2 = dive.actor - vp
			var along: float = rel.x * float(dir)
			if along >= -6.0 and along <= JET_LENGTH and absf(rel.y) <= JET_HALF_H:
				var falloff := 1.0 - smoothstep(JET_LENGTH * 0.72, JET_LENGTH, along)
				var target_vx := float(dir) * (220.0 * maxf(0.45, falloff))
				dive.vel.x = move_toward(float(dive.vel.x), target_vx, 540.0 * dt)
				dive.vel.y = move_toward(float(dive.vel.y), -rel.y * 1.4, 240.0 * dt)
				dive.fall_distance = 0.0
				kit.add_o2(dive, JET_O2_PER_SEC * dt)
				if _o2_toast_cd <= 0.0 and dive.hud != null:
					_o2_toast_cd = 1.6
					kit.fx("bubble")
					dive.hud.float_text(dive.actor + Vector2(0.0, -16.0), "暖流供氧 +8/s", GLOW_TIDE)


func use(dive, click_pos: Vector2, kit) -> bool:
	if dive == null or dive.cave == null:
		return false
	for v in valves:
		if not kit.is_surveyed(dive, v.cell):
			continue
		var vp: Vector2 = v.pos
		if click_pos.is_finite():
			if click_pos.distance_to(vp) > 24.0 or dive.actor.distance_to(vp) > 96.0:
				continue
		elif dive.actor.distance_to(vp) > USE_RANGE:
			continue
		v.open = not bool(v.open)
		kit.fx("servo")
		kit.fx("splash")
		if dive.view != null:
			dive.view.ring(vp, GLOW_AQUA, 32.0, 0.40)
			dive.view.burst(vp, GLOW_TIDE, 14, 52.0)
		var is_new: bool = kit.record_discovery("mech/s2_sluice")
		if bool(v.open):
			kit.reveal_fog(dive, v.cell, 8)
			if dive.hud != null:
				dive.hud.float_text(vp + Vector2(0.0, -22.0), "水闸开启 · 排涝 65%", GLOW_AQUA)
			if dive.has_method("hint"):
				dive.hint("古代水闸开启 · 局部水压排降 65%，浮木平台升起！" if is_new else "水闸已开启 · 附近浮木平台升起，暗河水位排降", 2.8)
		else:
			if dive.hud != null:
				dive.hud.float_text(vp + Vector2(0.0, -22.0), "水闸关闭", Color("a8cce0"))
			if dive.has_method("hint"):
				dive.hint("水闸已关闭 · 浮木平台随潮汐回落", 1.8)
		return true
	return false


func paint_back(dive, c: CanvasItem, cam: Vector2, t: float, kit) -> void:
	if dive == null or dive.cave == null:
		return
	var cur_tide := tide_level()
	# 1. Ancient Hydraulic Sluice Valves
	for v in valves:
		if not kit.is_surveyed(dive, v.cell):
			continue
		var base: Vector2 = Vector2(v.base) - cam
		if not kit.is_on_screen(base, 56.0):
			continue
		var opened: bool = bool(v.open)
		var pulse := 0.5 + 0.5 * sin(t * 3.4 + float(v.id))
		if opened:
			kit.draw_glow(c, base + Vector2(0.0, -16.0), 28.0 + 4.0 * pulse, GLOW_AQUA, 0.36 + 0.10 * pulse)
		else:
			kit.draw_glow(c, base + Vector2(0.0, -14.0), 14.0, GLOW_AQUA, 0.14)
		kit.draw_sprite_grounded(c, TEX_SLUICE_OPEN if opened else TEX_SLUICE_CLOSED, base + Vector2(0.0, 2.0), 34.0)

	# 2. Buoyant Coral-Cork Platforms
	for p in platforms:
		if not kit.is_surveyed(dive, p.cell):
			continue
		var pp: Vector2 = Vector2(p.pos) - cam
		if not kit.is_on_screen(pp, 56.0):
			continue
		var vid: int = int(p.valve_id)
		var lifted: bool = vid >= 0 and vid < valves.size() and bool(valves[vid].open)
		kit.draw_glow(c, pp + Vector2(0.0, 5.0), 24.0 if lifted else 16.0, GLOW_AQUA, 0.28 if lifted else (0.14 + 0.08 * cur_tide))
		kit.draw_sprite_centered(c, TEX_BUOY_PLAT, pp, 19.0)

	# 3. Directional Hydro-Jet Current Vents (dry housing + animated 4-frame pressurized water plume + O2 bubbles)
	for vent in vents:
		if not kit.is_surveyed(dive, vent.cell):
			continue
		var base: Vector2 = Vector2(vent.base) - cam
		if not kit.is_on_screen(base, 210.0):
			continue
		var dir: int = int(vent.dir)
		var vid_phase := float(vent.id) * 1.73
		var surge := 0.5 + 0.5 * sin(t * 7.2 + vid_phase)
		var vent_h := 22.0
		var body_tex: Texture2D = kit.tex(TEX_CURRENT_VENT_BODY)
		var vent_w := vent_h * (float(body_tex.get_width()) / maxf(1.0, float(body_tex.get_height()))) if body_tex != null else 40.0
		var sx := 1.0 - 0.032 * surge
		var sy := 1.0 + 0.026 * surge
		var kick := Vector2(-float(dir) * 0.75 * surge, 0.0)
		var base_draw := base + Vector2(0.0, 2.0) + kick
		# Stone-side aqua rune pulse aura
		var rune_pos := base_draw + Vector2(-float(dir) * vent_w * 0.28, -vent_h * 0.48)
		kit.draw_glow(c, rune_pos, 14.0 + 4.0 * surge, GLOW_AQUA, 0.20 + 0.14 * surge)
		# Dry weathered brass nozzle + carved rune stone housing (sprite faces LEFT natively, so flip when dir > 0)
		kit.draw_sprite_grounded(c, TEX_CURRENT_VENT_BODY, base_draw, vent_h, Color.WHITE, dir > 0, Vector2(sx, sy))
		# Exact hollow brass nozzle mouth coordinates (mouth_u=0.055 from barrel end, mouth_v=0.471 from top)
		var mouth := base_draw + Vector2(float(dir) * 0.445 * vent_w * sx, -0.529 * vent_h * sy)
		kit.draw_glow(c, mouth + Vector2(float(dir) * 6.0, 0.0), 15.0 + 4.5 * surge, GLOW_TIDE, 0.30 + 0.14 * surge)
		# Animated 4-frame hydro-jet water plume (cross-faded smoothly + secondary surge layer)
		var jet_phase := fposmod(t * 9.6 + vid_phase, 4.0)
		var f0 := posmod(floori(jet_phase), 4)
		var f1 := (f0 + 1) % 4
		var blend := fmod(jet_phase, 1.0)
		var f2 := (f0 + 2) % 4
		var jet_w := 56.0 + 8.0 * surge
		var jet_h := jet_w * (144.0 / 256.0)
		var flip_scale := Vector2(-1.0 if dir > 0 else 1.0, 1.0)
		var pin_u := 244.0 / 256.0
		var tex_f2: Texture2D = kit.tex(TEX_HYDRO_JETS[f2])
		if tex_f2 != null:
			var w2 := jet_w * 1.26
			var h2 := jet_h * 1.12
			c.draw_set_transform(mouth, 0.0, flip_scale)
			c.draw_texture_rect(tex_f2, Rect2(-pin_u * w2 + 1.5, -h2 * 0.5, w2, h2), false, Color(0.86, 0.98, 1.0, 0.44))
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
		var tex_f0: Texture2D = kit.tex(TEX_HYDRO_JETS[f0])
		var tex_f1: Texture2D = kit.tex(TEX_HYDRO_JETS[f1])
		c.draw_set_transform(mouth, 0.0, flip_scale)
		if tex_f0 != null:
			c.draw_texture_rect(tex_f0, Rect2(-pin_u * jet_w + 1.5, -jet_h * 0.5, jet_w, jet_h), false, Color(1.0, 1.0, 1.0, 0.94 * (1.0 - blend * 0.65)))
		if tex_f1 != null:
			c.draw_texture_rect(tex_f1, Rect2(-pin_u * jet_w + 1.5, -jet_h * 0.5, jet_w, jet_h), false, Color(1.0, 1.0, 1.0, 0.88 * blend))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		# Billowing pressurized spray mist drifting down the hydro-current
		for m in 3:
			var mu := fposmod(t * 1.35 + float(m) / 3.0 + vid_phase * 0.25, 1.0)
			var mp := mouth + Vector2(float(dir) * (16.0 + mu * (JET_LENGTH * 0.62)), sin(mu * TAU + t * 5.0 + float(m)) * 4.5)
			if not kit.is_on_screen(mp, 32.0):
				continue
			var mh := 10.0 + mu * 11.0
			var ma := sin(mu * PI) * 0.46
			kit.draw_sprite_centered(c, TEX_SPLASH_MIST, mp, mh, Color(0.88, 0.99, 1.0, ma), dir > 0, Vector2(1.0, 1.0), -float(dir) * 1.5708)
		# Streaming warm O2 bubbles along the current tunnel (commercial boss_o2_bubble.png!)
		for k in 7:
			var frac := fposmod(t * 0.78 + float(k) / 7.0 + float(vent.id) * 0.19, 1.0)
			var bx := mouth.x + float(dir) * (8.0 + frac * (JET_LENGTH - 18.0))
			var by := mouth.y + sin(frac * TAU * 1.8 + t * 4.2 + float(k)) * 6.5
			var bp := Vector2(bx, by)
			if not kit.is_on_screen(bp, 24.0):
				continue
			var a := sin(frac * PI) * 0.85
			var sz := 8.5 + 4.5 * sin(frac * PI)
			kit.draw_glow(c, bp, sz * 1.05, GLOW_TIDE, a * 0.30)
			kit.draw_sprite_centered(c, TEX_BUBBLE, bp, sz, Color(1.0, 1.0, 1.0, a))


func paint_front(dive, c: CanvasItem, cam: Vector2, _t: float, kit) -> void:
	if dive == null or dive.cave == null:
		return
	for v in valves:
		if not kit.is_surveyed(dive, v.cell):
			continue
		var vp: Vector2 = v.pos
		if dive.actor.distance_to(vp) <= USE_RANGE + 8.0:
			var sc: Vector2 = vp - cam + Vector2(0.0, -34.0)
			if kit.is_on_screen(sc, 32.0):
				var label := "[E] 关闭水闸" if bool(v.open) else "[E] 开启水闸排涝"
				kit.draw_prompt(c, sc, label, GLOW_AQUA)


func tip(dive, world_pos: Vector2, kit) -> String:
	var phase_label := "低潮期" if is_low_tide() else "高潮期"
	for v in valves:
		if not kit.is_surveyed(dive, v.cell):
			continue
		if world_pos.distance_to(Vector2(v.pos)) <= 22.0:
			var st := "已开启" if bool(v.open) else "已关闭"
			return "古代水闸（%s · %s）  ·  [E] 切换\n开启可排降 65%% 局部水压、削弱月潮伞母并升起浮木平台" % [st, phase_label]
	for p in platforms:
		if not kit.is_surveyed(dive, p.cell):
			continue
		if world_pos.distance_to(Vector2(p.pos)) <= 26.0:
			return "浮木珊瑚平台  ·  可站立承重\n开启附近水闸可升起通往高处暗格"
	for vent in vents:
		if not kit.is_surveyed(dive, vent.cell):
			continue
		if world_pos.distance_to(Vector2(vent.pos)) <= 24.0:
			var dir_txt := "向东" if int(vent.dir) > 0 else "向西"
			return "定向水压喷口（%s高速暗流）\n顺流横穿洞窟并持续恢复 +8 氧气/秒" % dir_txt
	return ""


func packed() -> Dictionary:
	var open_ids: Array[int] = []
	for v in valves:
		if bool(v.open):
			open_ids.append(int(v.id))
	return {"tide_clock": tide_clock, "open": open_ids}


func restore(data: Dictionary) -> void:
	if data.is_empty():
		return
	tide_clock = fposmod(float(data.get("tide_clock", 0.0)), TIDE_PERIOD)
	if valves.is_empty():
		_pending_restore = data.duplicate(true)
		return
	_apply_restore(data)


func _apply_restore(data: Dictionary) -> void:
	var open_list: Array = data.get("open", [])
	for v in valves:
		if open_list.has(int(v.id)):
			v.open = true
	for p in platforms:
		var vid: int = int(p.valve_id)
		if open_list.has(vid):
			p.lift = 1.0
			p.pos = Vector2(p.base_pos) + Vector2(0.0, -PLAT_LIFT_PX)
