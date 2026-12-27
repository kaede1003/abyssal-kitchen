extends RefCounted
## 4 Stratum Wing Mid-Bosses (Mechanism-Driven Weak-Point Combat, Daily Rematchable)
## + 3-Phase Final Sanctum Boss Enhancement (Ground Pillars -> Star-Mirror Reflectors -> Core-Flame Overdrive).
## Strict Art Law: ZERO procedural geometric shapes for monster bodies, pylons, shields,
## mirrors, or attack VFX — uses ONLY formal Live2D rigs and formal VFX PNG sprites.

const MonsterLive2D = preload("res://game/art/monster_live2d.gd")
const Chain = preload("res://game/art/wyrm_chain.gd")
const Shell = preload("res://game/world/dive_resonance.gd")
const Stage = preload("res://game/world/warden_stage.gd")

const TEX_SOFT_GLOW := "res://game/art/v23/vfx/vfx_loot_orb_glow.png"
const TEX_BEAM_SEG := "res://game/art/v23/mechanisms/s3_beam_seg.png"
const TEX_ARC_SEG := "res://game/art/v23/mechanisms/s4_arc_seg.png"
const TEX_MIRROR_SHIELD := "res://game/art/v23/mechanisms/s5_mirror_shield.png"

const KINDS := ["tortoise", "jelly", "chronomoth", "arachnid"]

const SPECS := {
	"tortoise": {
		"id": "tortoise",
		"stratum": 1,
		"cell": Vector2i(112, 42),
		"name": "巨型苔背龟",
		"hp": 210,
		"dmg": 14,
		"speed": 18.0,
		"range": 92.0,
		"aggro": 156.0,
		"charge": 0.95,
		"flying": false,
		"drops": [["crystal", 3], ["meat", 3]],
		"tint": Color("6ef2cf"),
	},
	"jelly": {
		"id": "jelly",
		"stratum": 2,
		"cell": Vector2i(-116, 114),
		"name": "月潮伞母",
		"hp": 320,
		"dmg": 18,
		"speed": 28.0,
		"range": 128.0,
		"aggro": 172.0,
		"charge": 0.90,
		"flying": true,
		"drops": [["pearls", 1], ["crystal", 4], ["eel", 3]],
		"tint": Color("8fd8ff"),
	},
	"chronomoth": {
		"id": "chronomoth",
		"stratum": 3,
		"cell": Vector2i(124, 204),
		"name": "双秒蝶后",
		"hp": 440,
		"dmg": 23,
		"speed": 42.0,
		"range": 138.0,
		"aggro": 184.0,
		"charge": 0.85,
		"flying": true,
		"drops": [["chip", 2], ["crystal", 4], ["spice", 3]],
		"tint": Color("d59cff"),
	},
	"arachnid": {
		"id": "arachnid",
		"stratum": 4,
		"cell": Vector2i(128, 292),
		"name": "雷霆机枢蜘蛛",
		"hp": 580,
		"dmg": 28,
		"speed": 24.0,
		"range": 146.0,
		"aggro": 180.0,
		"charge": 0.95,
		"flying": false,
		"drops": [["chip", 3], ["relic", 1], ["carapace", 1]],
		"tint": Color("66e0ff"),
	},
}

const PYLON_BASE_HP := 45
const VIEW_RECT := Rect2(-120, -120, 720, 510)

static var _tex_cache: Dictionary = {}

# Transient visual effects (never serialized)
var corpses: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _pulses: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _fx_sprites: Array[Dictionary] = []

# Transient 3-Phase Final Sanctum Boss state
var sanctum_phase: int = 0
var _sanctum_announced: int = 0
var _pillar_cd: float = 4.5
var _pillars: Array[Dictionary] = []
var _o2_bonus_cd: float = 8.0
var _mirrors: Array[Dictionary] = []
var _wave_cd: float = 3.8
var _wave: Dictionary = {}
var _reflect_beams: Array[Dictionary] = []


static func _tex(path: String) -> Texture2D:
	return Stage.tex(path)


static func is_midboss(m: Dictionary) -> bool:
	return bool(m.get("midboss", false)) or str(m.get("kind", "")) in KINDS


static func cleared(world: Dictionary, id: String) -> bool:
	var victories: Variant = world.get("midbosses", {})
	if not (victories is Dictionary):
		return false
	return int(victories.get(id, 0)) == int(Game.s.day)


func reset() -> void:
	corpses.clear()
	_beams.clear()
	_pulses.clear()
	_bolts.clear()
	_fx_sprites.clear()
	sanctum_phase_idle()


func clear_transient() -> void:
	corpses.clear()
	_beams.clear()
	_pulses.clear()
	_bolts.clear()
	_fx_sprites.clear()
	_pillars.clear()
	_wave.clear()
	_reflect_beams.clear()


func sanctum_phase_idle() -> void:
	sanctum_phase = 0
	_sanctum_announced = 0
	_pillar_cd = 4.5
	_pillars.clear()
	_o2_bonus_cd = 8.0
	_mirrors.clear()
	_wave_cd = 3.8
	_wave.clear()
	_reflect_beams.clear()


func initialize(m: Dictionary) -> void:
	var id := str(m.get("kind", ""))
	if id not in KINDS:
		return
	m["midboss"] = true
	m["midboss_id"] = id
	m["elite"] = 0
	m["tier"] = 0
	match id:
		"tortoise":
			m.merge({
				"shell_broken": false,
				"shell_hits": 0,
				"weakened": false,
				"drill_crack_acc": 0.0,
			})
		"jelly":
			m.merge({
				"weakened": false,
				"tide_regen_acc": 0.0,
				"tide_was_weak": false,
			})
		"chronomoth":
			m.merge({
				"clone_active": false,
				"clone_cd": 3.5,
				"clone_pulse_hits": 0,
				"weakened": false,
				"weak_timer": 0.0,
			})
		"arachnid":
			m.merge({
				"pylons_alive": 3,
				"pylon_hp": [PYLON_BASE_HP, PYLON_BASE_HP, PYLON_BASE_HP],
				"weakened": false,
				"weak_timer": 0.0,
				"rod_cd": 0.0,
			})


func populate(fauna) -> void:
	var dive = fauna.dive
	if dive == null or dive.cave == null:
		return
	if not dive.cave.continental and dive.cave.depth < 100:
		return
	var world: Dictionary = Game.s.world
	if not world.has("midbosses") or not (world["midbosses"] is Dictionary):
		world["midbosses"] = {}
	for id in KINDS:
		if cleared(world, id):
			continue
		var present := false
		for m in fauna.mobs:
			if str(m.get("kind", "")) == id:
				present = true
				break
		if present:
			continue
		var spec: Dictionary = SPECS[id]
		var at: Vector2i = spec.cell
		var max_x := maxi(10, dive.cave.half_width - 8)
		if absi(at.x) > max_x:
			at.x = signi(at.x) * max_x
		var max_y := maxi(10, dive.cave.depth - 12)
		if at.y > max_y:
			at.y = max_y
		if dive.cave.solid(at.x, at.y):
			at = dive.tile_at(dive._nearest_gap(at, Vector2(10.0, 10.0)))
		if not _is_spawn_clear(fauna, at):
			at = _relocate_spawn(fauna, at)
		spawn(fauna, id, at)


static func _is_spawn_clear(fauna, cell: Vector2i) -> bool:
	var dive = fauna.dive
	if Vector2(cell).distance_to(Vector2(dive.cave.vault)) < 14.0:
		return false
	for m in fauna.mobs:
		if int(m.get("elite", 0)) > 0 or is_midboss(m):
			var mc: Vector2i = dive.tile_at(m.p)
			if Vector2(cell).distance_to(Vector2(mc)) < 14.0:
				return false
	return true


static func _relocate_spawn(fauna, origin: Vector2i) -> Vector2i:
	var cave = fauna.dive.cave
	for r in range(14, 36, 2):
		for k in range(16):
			var ang := float(k) * TAU / 16.0
			var cx := clampi(origin.x + roundi(cos(ang) * r), -cave.half_width + 8, cave.half_width - 8)
			var cy := clampi(origin.y + roundi(sin(ang) * r), 8, cave.depth - 10)
			var c := Vector2i(cx, cy)
			if not cave.solid(c.x, c.y) and _is_spawn_clear(fauna, c):
				return c
	return origin


func spawn(fauna, id: String, at: Vector2i) -> Dictionary:
	var spec: Dictionary = SPECS[id]
	var world: Dictionary = Game.s.world
	var m: Dictionary = fauna.add(id, at)
	m["midboss"] = true
	m["midboss_id"] = id
	m["elite"] = 0
	m["tier"] = 0
	m["total"] = roundi(float(spec.hp) * fauna._difficulty)
	m["hp"] = int(m["total"])
	m["damage_scale"] = 1.0
	m["speed_scale"] = 1.0
	m["attack_speed"] = 1.0
	m["cool"] = 0.65
	m["rematch"] = int(world.get("midbosses", {}).get(id, 0)) > 0
	initialize(m)
	return m


func _mob_seed(m: Dictionary) -> float:
	var home: Vector2 = m.get("home", m.p)
	return fposmod(home.x * 0.13 + home.y * 0.07, TAU)


func _arachnid_pylon_world_pos(fauna, m: Dictionary, slot_idx: int) -> Vector2:
	var feet: Vector2 = m.p + Vector2(0.0, 7.0)
	var h := MonsterLive2D.world_height("arachnid", false)
	var anim_t := float(fauna.dive.elapsed) + _mob_seed(m)
	return MonsterLive2D.arachnid_pylon_world_pos(feet, h, int(m.facing), anim_t, slot_idx)


func targets(fauna, m: Dictionary) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if int(m.hp) <= 0:
		return out
	var kind := str(m.kind)
	var h := MonsterLive2D.world_height(kind, false)
	var feet_y: float = float(m.p.y) + 7.0
	var fdir := float(m.facing)
	match kind:
		"tortoise":
			# 72px tall moss-shelled tortoise: full shell dome + front head/forelegs + rear shell
			out.append(Vector3(m.p.x, feet_y - h * 0.48, h * 0.50))
			out.append(Vector3(m.p.x + fdir * h * 0.30, feet_y - h * 0.38, h * 0.34))
			out.append(Vector3(m.p.x - fdir * h * 0.25, feet_y - h * 0.40, h * 0.32))
		"jelly":
			# 78px tall moon-jelly: upper translucent bell + radiant core/tentacles
			out.append(Vector3(m.p.x, feet_y - h * 0.64, h * 0.42))
			out.append(Vector3(m.p.x, feet_y - h * 0.32, h * 0.34))
		"chronomoth":
			# 76px tall stained-glass moth: thorax/head + swept crystal wings + lower body
			out.append(Vector3(m.p.x + fdir * h * 0.12, feet_y - h * 0.50, h * 0.38))
			out.append(Vector3(m.p.x - fdir * h * 0.24, feet_y - h * 0.58, h * 0.40))
			out.append(Vector3(m.p.x, feet_y - h * 0.30, h * 0.32))
		"arachnid":
			# 84px tall mecha-spider: central chassis + front head/legs + rear abdomen + orbiting pylons
			out.append(Vector3(m.p.x, feet_y - h * 0.40, h * 0.34))
			out.append(Vector3(m.p.x + fdir * h * 0.28, feet_y - h * 0.34, h * 0.27))
			out.append(Vector3(m.p.x - fdir * h * 0.26, feet_y - h * 0.36, h * 0.27))
			if int(m.get("pylons_alive", 0)) > 0:
				var hp_arr: Array = m.get("pylon_hp", [PYLON_BASE_HP, PYLON_BASE_HP, PYLON_BASE_HP])
				for i in mini(3, hp_arr.size()):
					if int(hp_arr[i]) > 0:
						var pp := _arachnid_pylon_world_pos(fauna, m, i)
						out.append(Vector3(pp.x, pp.y, 16.0))
		_:
			out.append(Vector3(m.p.x, feet_y - h * 0.48, maxf(20.0, h * 0.46)))
	return out


# ── Duck-typed environmental mechanism probes ────────────────────────────────

func _world_mech_flag(world: Dictionary, keywords: Array[String]) -> bool:
	var mechs: Variant = world.get("mechanisms", {})
	if mechs is Dictionary:
		for k in mechs:
			var ks := str(k).to_lower()
			for kw in keywords:
				if ks.find(kw) >= 0:
					var v: Variant = mechs[k]
					if v is bool and v:
						return true
					if (v is int or v is float) and float(v) > 0.0:
						return true
					if v is Dictionary and (bool(v.get("open", false)) or bool(v.get("lit", false)) or bool(v.get("active", false)) or bool(v.get("charged", false))):
						return true
	return false


func _s1_light_root_active(dive, m: Dictionary) -> bool:
	# Check drill right next to tortoise, lamp survey pulse, or lit S1 light-root mechanism
	if dive.drill_cell != dive.NONE and dive.drill_part > 0.15:
		var dp: Vector2 = dive.center_of(dive.drill_cell)
		if dp.distance_squared_to(m.p) <= 68.0 * 68.0:
			return true
	if dive.field_kit != null and dive.field_kit.lamp > 0 and dive.actor.distance_squared_to(m.p) <= 125.0 * 125.0:
		return true
	if _world_mech_flag(Game.s.world, ["light_root", "s1_light"]):
		return true
	var mechs: Variant = dive.get("mechanisms")
	if mechs != null and mechs is Object:
		if mechs.has_method("light_root_near") and bool(mechs.call("light_root_near", m.p, 160.0)):
			return true
		if mechs.has_method("is_light_root_lit") and bool(mechs.call("is_light_root_lit", m.p)):
			return true
	return false


func _s2_low_tide_or_sluice(dive, m: Dictionary) -> bool:
	# Drained cavern air tile immediately weakens the Jelly-Matriarch
	if dive.cave.fluid_at(m.p) == "air" and dive.cave.fluid_at(m.p + Vector2(0.0, 10.0)) == "air":
		return true
	if _world_mech_flag(Game.s.world, ["sluice", "s2_sluice", "valve"]):
		return true
	var mechs: Variant = dive.get("mechanisms")
	if mechs != null and mechs is Object:
		if mechs.has_method("is_sluice_open") and bool(mechs.call("is_sluice_open")):
			return true
		if mechs.has_method("is_low_tide") and bool(mechs.call("is_low_tide")):
			return true
	# Rhythmic lunar ebb tide window ensures fair counterplay even in flooded chambers
	return sin(float(dive.elapsed) * 0.42) < -0.18


func _s3_prism_resonating(dive, m: Dictionary) -> bool:
	if _world_mech_flag(Game.s.world, ["prism", "s3_prism", "acoustic"]):
		return true
	var mechs: Variant = dive.get("mechanisms")
	if mechs != null and mechs is Object:
		if mechs.has_method("prism_resonating_near") and bool(mechs.call("prism_resonating_near", m.p, 220.0)):
			return true
		if mechs.has_method("is_prism_lit") and bool(mechs.call("is_prism_lit", m.p)):
			return true
	return false


func _s4_lightning_rod_charged(dive, m: Dictionary) -> bool:
	if _world_mech_flag(Game.s.world, ["lightning_rod", "s4_rod", "tesla_rod"]):
		return true
	var mechs: Variant = dive.get("mechanisms")
	if mechs != null and mechs is Object:
		if mechs.has_method("lightning_rod_near") and bool(mechs.call("lightning_rod_near", m.p, 200.0)):
			return true
		if mechs.has_method("is_rod_charged") and bool(mechs.call("is_rod_charged", m.p)):
			return true
	return false


# Public mechanism hooks callable directly by stratum mechanism controllers
func trigger_light_root_pulse(fauna, world_pos: Vector2, radius: float = 160.0) -> void:
	for m in fauna.mobs:
		if str(m.get("kind", "")) == "tortoise" and not bool(m.get("shell_broken", false)):
			if Vector2(m.p).distance_to(world_pos) <= radius:
				_crack_tortoise_shell(fauna, m)


func trigger_sluice_drain(fauna) -> void:
	for m in fauna.mobs:
		if str(m.get("kind", "")) == "jelly":
			m["weakened"] = true
			m["tide_was_weak"] = true
			fauna.dive.hud.float_text(m.p + Vector2(0.0, -48.0), "水闸排空 · 月潮伞母失水虚弱！", Color("7ef6ff"))
			_spawn_pulse(m.p + Vector2(0.0, -24.0), Color("7ef6ff"), 54.0, 0.55)


func trigger_prism_resonance(fauna, world_pos: Vector2, radius: float = 220.0) -> void:
	for m in fauna.mobs:
		if str(m.get("kind", "")) == "chronomoth":
			if Vector2(m.p).distance_to(world_pos) <= radius:
				_shatter_chronomoth_clones(fauna, m)


func trigger_lightning_rod_overload(fauna, world_pos: Vector2, radius: float = 200.0) -> void:
	for m in fauna.mobs:
		if str(m.get("kind", "")) == "arachnid" and int(m.get("pylons_alive", 0)) > 0:
			if Vector2(m.p).distance_to(world_pos) <= radius:
				_sever_next_pylon(fauna, m, world_pos)


# ── Unique mid-boss mechanic state transitions ───────────────────────────────

func _crack_tortoise_shell(fauna, m: Dictionary) -> void:
	if bool(m.get("shell_broken", false)):
		return
	var d = fauna.dive
	m["shell_broken"] = true
	m["weakened"] = true
	m["stun"] = maxf(float(m.get("stun", 0.0)), 1.5)
	m["state"] = "stun"
	m["vel"] = Vector2.ZERO
	m["cool"] = maxf(float(m.cool), 1.6)
	_spawn_pulse(m.p + Vector2(0.0, -26.0), Color("78faff"), 58.0, 0.52)
	d.view.burst(m.p + Vector2(0.0, -24.0), Color("78faff"), 18, 76)
	d.view.quake(2.2)
	d.trigger_hitstop(0.055)
	d.hud.float_text(m.p + Vector2(0.0, -52.0), "苔甲碎裂 · 弱点暴露！", Color("78faff"))
	Sound.fx("break")


func _shatter_chronomoth_clones(fauna, m: Dictionary) -> void:
	var d = fauna.dive
	var had_clones := bool(m.get("clone_active", false))
	m["clone_active"] = false
	m["clone_pulse_hits"] = 0
	m["clone_cd"] = 12.0
	m["weakened"] = true
	m["weak_timer"] = 8.0
	m["stun"] = maxf(float(m.get("stun", 0.0)), 2.5)
	m["state"] = "stun"
	m["vel"] = Vector2.ZERO
	m["cool"] = maxf(float(m.cool), 2.6)
	if had_clones:
		for sx in [-1.0, 1.0]:
			var cp: Vector2 = m.p + Vector2(sx * 58.0, -14.0)
			_spawn_beam(cp, m.p + Vector2(0.0, -24.0), TEX_BEAM_SEG, 18.0, Color("86f8ff"), 0.36)
			_spawn_pulse(cp, Color("d498ff"), 42.0, 0.44)
			d.view.burst(cp, Color("9ef8ff"), 14, 68)
	_spawn_pulse(m.p + Vector2(0.0, -24.0), Color("86f8ff"), 60.0, 0.52)
	d.view.quake(2.3)
	d.trigger_hitstop(0.055)
	d.hud.float_text(m.p + Vector2(0.0, -54.0), "镜像碎裂 · 双秒蝶后失衡！", Color("86f8ff"))
	Sound.fx("riposte")


func _sever_pylon_slot(fauna, m: Dictionary, slot_idx: int, arc_from: Vector2 = Vector2.INF) -> void:
	var hp_arr: Array = m.get("pylon_hp", [PYLON_BASE_HP, PYLON_BASE_HP, PYLON_BASE_HP])
	if slot_idx < 0 or slot_idx >= hp_arr.size() or int(hp_arr[slot_idx]) <= 0:
		return
	var d = fauna.dive
	var pp := _arachnid_pylon_world_pos(fauna, m, slot_idx)
	hp_arr[slot_idx] = 0
	m["pylon_hp"] = hp_arr
	var alive := 0
	for v in hp_arr:
		if int(v) > 0:
			alive += 1
	m["pylons_alive"] = alive
	if arc_from.is_finite():
		_spawn_beam(arc_from, pp, TEX_ARC_SEG, 24.0, Color("80f6ff"), 0.38)
	_spawn_pulse(pp, Color("7ef6ff"), 48.0, 0.45)
	d.view.burst(pp, Color("7ef6ff"), 16, 72)
	d.view.quake(2.0)
	Sound.fx("break")
	if alive <= 0:
		m["weakened"] = true
		m["weak_timer"] = 11.0
		m["stun"] = maxf(float(m.get("stun", 0.0)), 3.2)
		m["state"] = "stun"
		m["vel"] = Vector2.ZERO
		m["cool"] = maxf(float(m.cool), 3.3)
		_spawn_pulse(m.p + Vector2(0.0, -28.0), Color("ffd866"), 72.0, 0.62)
		d.view.quake(3.0)
		d.trigger_hitstop(0.068)
		d.hud.float_text(m.p + Vector2(0.0, -60.0), "三座雷枢全毁 · 护盾崩溃！", Color("ffd866"))
		Sound.fx("riposte")
	else:
		var destroyed := 3 - alive
		d.hud.float_text(pp + Vector2(0.0, -14.0), "雷枢击毁 (%d/3)" % destroyed, Color("7ef6ff"))


func _sever_next_pylon(fauna, m: Dictionary, arc_from: Vector2 = Vector2.INF) -> void:
	var hp_arr: Array = m.get("pylon_hp", [PYLON_BASE_HP, PYLON_BASE_HP, PYLON_BASE_HP])
	for i in hp_arr.size():
		if int(hp_arr[i]) > 0:
			_sever_pylon_slot(fauna, m, i, arc_from)
			return


# ── Hit resolution & damage scaling ──────────────────────────────────────────

func on_hit(fauna, m: Dictionary, amount: int, pulse: bool, impact: bool, blade: bool, contact: Vector2) -> Dictionary:
	var kind := str(m.kind)
	var final_dmg := amount
	var is_crit := false
	var prefix := ""

	match kind:
		"tortoise":
			if not bool(m.get("shell_broken", false)):
				m["shell_hits"] = int(m.get("shell_hits", 0)) + 1
				var should_crack := impact or int(m["shell_hits"]) >= 4 or _s1_light_root_active(fauna.dive, m)
				if should_crack:
					_crack_tortoise_shell(fauna, m)
					final_dmg = maxi(1, roundi(float(amount) * 1.25))
					is_crit = true
					prefix = "破甲 "
				else:
					final_dmg = maxi(1, roundi(float(amount) * 0.45))
					prefix = "苔甲 "
			else:
				final_dmg = maxi(1, roundi(float(amount) * 2.0))
				is_crit = true
				prefix = "弱点 "

		"jelly":
			if bool(m.get("weakened", false)):
				final_dmg = maxi(1, roundi(float(amount) * 1.75))
				is_crit = true
				prefix = "干涸弱点 "
			else:
				final_dmg = maxi(1, roundi(float(amount) * 0.85))
				prefix = "潮幕 "

		"chronomoth":
			if bool(m.get("clone_active", false)):
				if pulse or impact or _s3_prism_resonating(fauna.dive, m):
					m["clone_pulse_hits"] = int(m.get("clone_pulse_hits", 0)) + (2 if impact else 1)
					if int(m["clone_pulse_hits"]) >= 2 or _s3_prism_resonating(fauna.dive, m):
						_shatter_chronomoth_clones(fauna, m)
						final_dmg = maxi(1, roundi(float(amount) * 1.5))
						is_crit = true
						prefix = "破镜 "
					else:
						final_dmg = maxi(1, roundi(float(amount) * 0.72))
						prefix = "干扰镜像 "
				else:
					final_dmg = maxi(1, roundi(float(amount) * 0.65))
					prefix = "镜像偏折 "
			elif bool(m.get("weakened", false)):
				final_dmg = maxi(1, roundi(float(amount) * 1.85))
				is_crit = true
				prefix = "失衡弱点 "

		"arachnid":
			var alive := int(m.get("pylons_alive", 0))
			if alive > 0:
				var hp_arr: Array = m.get("pylon_hp", [PYLON_BASE_HP, PYLON_BASE_HP, PYLON_BASE_HP])
				var hit_slot := -1
				var best_d := 22.0
				if contact.is_finite():
					for i in mini(3, hp_arr.size()):
						if int(hp_arr[i]) <= 0:
							continue
						var pp := _arachnid_pylon_world_pos(fauna, m, i)
						var d_p := contact.distance_to(pp)
						if d_p < best_d:
							best_d = d_p
							hit_slot = i
				if impact:
					# Explosive overload immediately severs a live pylon
					_sever_next_pylon(fauna, m, contact if contact.is_finite() else m.p)
					final_dmg = maxi(1, roundi(float(amount) * 0.60))
					is_crit = true
					prefix = "过载爆破 "
				elif hit_slot >= 0:
					# Direct weapon strike onto a Tesla Power Pylon
					hp_arr[hit_slot] = maxi(0, int(hp_arr[hit_slot]) - maxi(12, amount))
					m["pylon_hp"] = hp_arr
					var pp := _arachnid_pylon_world_pos(fauna, m, hit_slot)
					_spawn_pulse(pp, Color("7cf8ff"), 28.0, 0.25)
					if int(hp_arr[hit_slot]) <= 0:
						_sever_pylon_slot(fauna, m, hit_slot)
						prefix = "雷枢击毁 "
						is_crit = true
					else:
						prefix = "雷枢受击 "
					final_dmg = maxi(1, roundi(float(amount) * 0.35))
				else:
					# Shielded body hit cuts damage by 55% and arcs half of the strike into nearest pylon
					final_dmg = maxi(1, roundi(float(amount) * 0.45))
					prefix = "雷盾 "
					for i in mini(3, hp_arr.size()):
						if int(hp_arr[i]) > 0:
							var bleed := maxi(8, roundi(float(amount) * 0.65))
							hp_arr[i] = maxi(0, int(hp_arr[i]) - bleed)
							m["pylon_hp"] = hp_arr
							if int(hp_arr[i]) <= 0:
								_sever_pylon_slot(fauna, m, i)
							break
			elif bool(m.get("weakened", false)):
				final_dmg = maxi(1, roundi(float(amount) * 1.80))
				is_crit = true
				prefix = "破盾弱点 "

	if blade and is_crit:
		final_dmg = maxi(1, roundi(float(final_dmg) * 1.05))
	return {"damage": final_dmg, "crit": is_crit, "prefix": prefix}


# ── Defeat, Loot, Daily Persistence, Discovery & 1:1 Dead Pose ───────────────

func on_defeat(fauna, m: Dictionary, _source: Vector2, _crush: bool) -> void:
	var d = fauna.dive
	var id := str(m.get("midboss_id", m.kind))
	var spec: Dictionary = SPECS.get(id, {})
	var world: Dictionary = Game.s.world
	if not world.has("midbosses") or not (world["midbosses"] is Dictionary):
		world["midbosses"] = {}
	world["midbosses"][id] = int(Game.s.day)

	if not Game.s.has("discoveries") or not (Game.s["discoveries"] is Dictionary):
		Game.s["discoveries"] = {}
	var disc_key := "midboss/" + id
	if not Game.s["discoveries"].has(disc_key):
		Game.s["discoveries"][disc_key] = int(Game.s.day)
	if id == "jelly" and Game.story_quest_done("story_rope_lv3"):
		preload("res://game/core/demo.gd").queue_finale_if_ready(Game.s)

	# Spawn strict 1:1 full-size defeated corpse rendered via MonsterLive2D ("dead" pose)
	corpses.append({
		"kind": id,
		"feet": Vector2(m.p) + Vector2(0.0, 7.0),
		"facing": int(m.facing),
		"seed": _mob_seed(m),
		"age": 0.0,
		"life": 4.4,
		"meta": {
			"shell_broken": bool(m.get("shell_broken", false)),
			"weakened": true,
			"pylons_alive": 0,
			"clone_active": false,
		},
	})

	var tint: Color = spec.get("tint", Color("ffd470"))
	_spawn_pulse(m.p + Vector2(0.0, -24.0), tint, 78.0, 0.70)
	d.view.quake(2.9)
	d.view.burst(m.p + Vector2(0.0, -20.0), tint, 24, 96)
	d.trigger_hitstop(0.068)
	Sound.fx("win")
	Game.inc("kills")
	d.issue_ammo("elite", m.p)
	if Game.has_method("record_beast"):
		Game.call("record_beast", id)

	# Award drops cleanly at breathable rest position
	var rest: Vector2 = m.p
	var cell: Vector2i = d.tile_at(rest)
	if d.cave.solid(cell.x, cell.y):
		rest = d._nearest_gap(cell)
	var drops: Array = spec.get("drops", [])
	var drop_idx := 0
	for entry in drops:
		if entry is Array and entry.size() >= 2:
			var item_id := str(entry[0])
			var item_qty := int(entry[1])
			if not _crush and d.has_method("spawn_drop"):
				var ox := (float(drop_idx) - float(drops.size() - 1) * 0.5) * 8.0
				d.spawn_drop(item_id, item_qty, rest + Vector2(ox, 0.0), Color(d.ORE_COLORS.get(item_id, "ffd97d")))
			else:
				d.award(item_id, item_qty, rest)
			drop_idx += 1

	# Release a celebratory O2 bubble via boss_o2 so the explorer can recover cleanly
	if "boss_o2" in fauna and fauna.boss_o2 != null:
		fauna.boss_o2._spawn_bubble(d, m.p + Vector2(0.0, -20.0), false)

	var title := str(spec.get("name", id))
	d.hint("击破区域首领 · %s（次日可再次挑战）" % title, 3.4)


# ── Per-Frame Mid-Boss AI & Combat ───────────────────────────────────────────

func tick_midboss(fauna, m: Dictionary, dt: float, in_vault: bool) -> void:
	var d = fauna.dive
	var id := str(m.kind)
	var spec: Dictionary = SPECS.get(id, {})
	if spec.is_empty():
		return

	m.hurt = maxf(0.0, float(m.hurt) - dt)
	m.cool = maxf(0.0, float(m.cool) - dt)
	m.stun = maxf(0.0, float(m.get("stun", 0.0)) - dt)

	# Species-specific ongoing environmental mechanics
	match id:
		"tortoise":
			if not bool(m.get("shell_broken", false)) and _s1_light_root_active(d, m):
				m["drill_crack_acc"] = float(m.get("drill_crack_acc", 0.0)) + dt
				if float(m["drill_crack_acc"]) >= 0.45:
					_crack_tortoise_shell(fauna, m)
		"jelly":
			var low_now := _s2_low_tide_or_sluice(d, m)
			m["weakened"] = low_now
			if low_now and not bool(m.get("tide_was_weak", false)) and bool(m.wake):
				d.hud.float_text(m.p + Vector2(0.0, -52.0), "退潮核心暴露 · 伤害提升！", Color("82f8ff"))
				_spawn_pulse(m.p + Vector2(0.0, -24.0), Color("82f8ff"), 44.0, 0.42)
			m["tide_was_weak"] = low_now
			if not low_now and bool(m.wake) and int(m.hp) > 0 and int(m.hp) < int(m.total):
				m["tide_regen_acc"] = float(m.get("tide_regen_acc", 0.0)) + 4.0 * dt
				if float(m["tide_regen_acc"]) >= 1.0:
					var heal := floori(float(m["tide_regen_acc"]))
					m["tide_regen_acc"] = float(m["tide_regen_acc"]) - float(heal)
					m["hp"] = mini(int(m.total), int(m.hp) + heal)
		"chronomoth":
			if bool(m.get("weakened", false)):
				m["weak_timer"] = maxf(0.0, float(m.get("weak_timer", 0.0)) - dt)
				if float(m["weak_timer"]) <= 0.0:
					m["weakened"] = false
			if bool(m.wake) and not bool(m.get("weakened", false)) and float(m.stun) <= 0.0:
				if bool(m.get("clone_active", false)):
					if _s3_prism_resonating(d, m):
						_shatter_chronomoth_clones(fauna, m)
				else:
					m["clone_cd"] = maxf(0.0, float(m.get("clone_cd", 4.0)) - dt)
					if float(m["clone_cd"]) <= 0.0:
						m["clone_active"] = true
						m["clone_pulse_hits"] = 0
						m["clone_cd"] = 13.0
						_spawn_pulse(m.p + Vector2(0.0, -28.0), Color("d59cff"), 52.0, 0.48)
						d.hud.float_text(m.p + Vector2(0.0, -56.0), "双秒镜像展开 · 脉冲或棱镜共鸣破镜！", Color("e6b8ff"))
						Sound.fx("seal")
		"arachnid":
			if bool(m.get("weakened", false)):
				m["weak_timer"] = maxf(0.0, float(m.get("weak_timer", 0.0)) - dt)
				if float(m["weak_timer"]) <= 0.0:
					m["weakened"] = false
			m["rod_cd"] = maxf(0.0, float(m.get("rod_cd", 0.0)) - dt)
			if int(m.get("pylons_alive", 0)) > 0 and float(m["rod_cd"]) <= 0.0 and bool(m.wake):
				if _s4_lightning_rod_charged(d, m):
					m["rod_cd"] = 3.5
					_sever_next_pylon(fauna, m, m.p + Vector2(0.0, -90.0))

	var to_player: Vector2 = d.actor - m.p
	var distance := to_player.length()
	var aggro := float(spec.aggro)
	if bool(m.get("rematch", false)) and not bool(m.wake) and distance > 56.0:
		m.state = "idle"
		_move_midboss(fauna, m, Vector2.ZERO, dt, bool(spec.flying), 0.0)
		return

	var visible: bool = (distance < aggro * (1.65 if bool(m.wake) else 1.0)
		and fauna._visible(m.p, d.actor))

	if float(m.stun) > 0.0:
		m.state = "stun"
		_move_midboss(fauna, m, Vector2.ZERO, dt, bool(spec.flying), 0.0)
		return

	if visible:
		if not bool(m.wake):
			d.hud.float_text(m.p + Vector2(0.0, -58.0), str(spec.name), spec.tint)
			Sound.fx("roar")
		m.wake = true
		fauna.combat = true
	elif distance > aggro * 1.85:
		m.wake = false
		if id == "chronomoth":
			m["clone_active"] = false

	if m.state == "charge" or m.state == "strike":
		m.timer = float(m.timer) - dt
		if float(m.timer) <= 0.0:
			if m.state == "charge":
				_strike_midboss(fauna, m, spec)
			else:
				m.state = "idle"
				m.cool = 1.15 if bool(m.get("weakened", false)) else 0.85
		if m.state == "strike" and m.pattern == "chrono_dash":
			var next_p: Vector2 = m.p.move_toward(m.target, 320.0 * dt)
			if fauna._free(next_p):
				m.p = next_p
		else:
			_move_midboss(fauna, m, Vector2.ZERO, dt, bool(spec.flying), 0.0)
		return

	if visible:
		if absf(to_player.x) > 2.0:
			m.facing = -1 if to_player.x < 0.0 else 1
		var atk_range := float(spec.range)
		if float(m.cool) <= 0.0 and distance <= atk_range:
			_prepare_midboss(fauna, m, spec)
		else:
			m.state = "walk" if distance > atk_range * 0.55 else "idle"
			_move_midboss(fauna, m, to_player, dt, bool(spec.flying), float(spec.speed))
	else:
		m.state = "idle"
		var back_home: Vector2 = Vector2(m.home) - m.p
		if back_home.length() > 140.0:
			_move_midboss(fauna, m, back_home, dt, bool(spec.flying), float(spec.speed) * 0.6)
		else:
			_move_midboss(fauna, m, Vector2.ZERO, dt, bool(spec.flying), 0.0)


func _prepare_midboss(fauna, m: Dictionary, spec: Dictionary) -> void:
	var d = fauna.dive
	m.state = "charge"
	m.target = d.actor
	m.duration = float(spec.charge)
	m.timer = m.duration
	m.vel = Vector2.ZERO
	var r := int(m.get("round", 0))
	m["round"] = r + 1
	match str(m.kind):
		"tortoise":
			m.pattern = "stomp" if r % 2 == 0 else "lunge"
		"jelly":
			m.pattern = "lunar_wave" if r % 2 == 0 else "tidal_ray"
			if m.pattern == "tidal_ray":
				var dir: Vector2 = (d.actor - m.p).normalized()
				if dir.is_zero_approx():
					dir = Vector2(float(m.facing), 0.0)
				m.target = fauna._trace(m.p + Vector2(0.0, -22.0), dir, 152.0)
		"chronomoth":
			m.pattern = "chrono_dash" if r % 2 == 0 else "prism_beam"
			var dir: Vector2 = (d.actor - m.p).normalized()
			if dir.is_zero_approx():
				dir = Vector2(float(m.facing), 0.0)
			if m.pattern == "chrono_dash":
				m.target = fauna._trace(m.p, dir, minf(118.0, m.p.distance_to(d.actor) + 22.0))
			else:
				m.target = fauna._trace(m.p + Vector2(0.0, -26.0), dir, 162.0)
		"arachnid":
			m.pattern = "tesla_arc" if r % 2 == 0 else "volt_slam"
			if m.pattern == "tesla_arc":
				var dir: Vector2 = (d.actor - m.p).normalized()
				if dir.is_zero_approx():
					dir = Vector2(float(m.facing), 0.0)
				m.target = fauna._trace(m.p + Vector2(0.0, -24.0), dir, 164.0)
	Sound.fx("charge", clampf((m.p.x - d.actor.x) / 210.0, -1.0, 1.0))


func _strike_midboss(fauna, m: Dictionary, spec: Dictionary) -> void:
	var d = fauna.dive
	m.state = "strike"
	m.timer = 0.30
	var dmg := roundf(float(spec.dmg) * fauna._difficulty)
	var hit := false
	var clear: bool = fauna._visible(m.p, d.actor)

	match str(m.pattern):
		"stomp":
			var ground_p: Vector2 = m.p + Vector2(0.0, 4.0)
			_spawn_pulse(ground_p, Color("86f8cf"), 78.0, 0.42)
			_spawn_fx_sprite("vfx_shockwave_ring.png", ground_p, Vector2(148.0, 52.0), Color("86f8cf"), 0.44, 0.0, 1.55)
			for i in 5:
				var ox := (float(i) - 2.0) * 24.0
				_spawn_fx_sprite("vfx_smoke_cloud_%d.png" % (i % 3), ground_p + Vector2(ox, -10.0), Vector2.ONE * 34.0, Color("9ab09e"), 0.56, float(i), 1.4, Vector2(ox * 0.45, -24.0))
				_spawn_fx_sprite("vfx_rock_shard_%d.png" % (i % 3), ground_p + Vector2(ox * 0.85, -8.0), Vector2.ONE * 15.0, Color("a8f6c4"), 0.48, float(i) * 1.3, 1.0, Vector2(ox * 0.9, -46.0))
			_shatter_soft_tiles(fauna, ground_p, 48.0)
			d.view.quake(2.3)
			d.view.burst(ground_p, Color("a8f6c4"), 14, 68)
			Sound.fx("blast")
			hit = absf(d.actor.x - m.p.x) <= 78.0 and absf(d.actor.y - m.p.y) <= 34.0
		"lunge":
			var tip: Vector2 = m.p + Vector2(float(m.facing) * 44.0, -14.0)
			_spawn_pulse(tip, Color("ffd26a"), 44.0, 0.32)
			Sound.fx("swing")
			hit = d.actor.distance_to(tip) <= 36.0
		"lunar_wave":
			_spawn_pulse(m.p + Vector2(0.0, -22.0), Color("8cd8ff"), 88.0, 0.46)
			for i in 4:
				var ang := float(i) * TAU / 4.0 + 0.4
				_spawn_beam(m.p + Vector2(0.0, -22.0), m.p + Vector2(0.0, -22.0) + Vector2.from_angle(ang) * 76.0, TEX_BEAM_SEG, 16.0, Color("9ce4ff"), 0.30)
			Sound.fx("seal")
			hit = d.actor.distance_to(m.p + Vector2(0.0, -20.0)) <= 84.0
		"tidal_ray":
			var origin: Vector2 = m.p + Vector2(0.0, -22.0)
			var end_p: Vector2 = fauna._trace(origin, m.target - origin, origin.distance_to(m.target))
			_spawn_beam(origin, end_p, TEX_BEAM_SEG, 22.0, Color("84f4ff"), 0.34)
			d.view.burst(end_p, Color("84f4ff"), 10, 52)
			Sound.fx("blast")
			var nearest := Geometry2D.get_closest_point_to_segment(d.actor, origin, end_p)
			hit = nearest.distance_to(d.actor) <= 13.0
		"chrono_dash":
			var origin: Vector2 = m.p + Vector2(0.0, -22.0)
			var dest: Vector2 = m.target + Vector2(0.0, -22.0)
			_spawn_beam(origin, dest, TEX_BEAM_SEG, 26.0, Color("df9eff"), 0.36)
			Sound.fx("swing")
			var nearest := Geometry2D.get_closest_point_to_segment(d.actor, m.p, m.target)
			hit = nearest.distance_to(d.actor) <= 22.0
		"prism_beam":
			var origin: Vector2 = m.p + Vector2(0.0, -26.0)
			var end_p: Vector2 = fauna._trace(origin, m.target - origin, origin.distance_to(m.target))
			_spawn_beam(origin, end_p, TEX_BEAM_SEG, 24.0, Color("e6a8ff"), 0.36)
			d.view.burst(end_p, Color("e6a8ff"), 12, 58)
			Sound.fx("seal")
			var nearest := Geometry2D.get_closest_point_to_segment(d.actor, origin, end_p)
			hit = nearest.distance_to(d.actor) <= 13.0
		"tesla_arc":
			var origin: Vector2 = m.p + Vector2(0.0, -24.0)
			var end_p: Vector2 = fauna._trace(origin, m.target - origin, origin.distance_to(m.target))
			_spawn_bolt(origin, end_p, 38.0, Color("9efaff"), 0.34)
			_spawn_beam(origin, end_p, TEX_ARC_SEG, 20.0, Color("86f8ff"), 0.32)
			_spawn_fx_sprite("lightning_impact_burst.png", end_p, Vector2.ONE * 54.0, Color("aafcff"), 0.36, 0.0, 1.35)
			_spawn_fx_sprite("vfx_shockwave_ring.png", end_p, Vector2.ONE * 46.0, Color("7ef6ff"), 0.38, 0.0, 1.55)
			d.view.burst(end_p, Color("86f8ff"), 14, 62)
			Sound.fx("blast")
			var nearest := Geometry2D.get_closest_point_to_segment(d.actor, origin, end_p)
			hit = nearest.distance_to(d.actor) <= 14.0
		"volt_slam":
			var ground_p: Vector2 = m.p + Vector2(0.0, 2.0)
			var left_p: Vector2 = m.p + Vector2(-72.0, 2.0)
			var right_p: Vector2 = m.p + Vector2(72.0, 2.0)
			_spawn_bolt(m.p + Vector2(-36.0, -96.0), left_p, 36.0, Color("8ef8ff"), 0.38)
			_spawn_bolt(m.p + Vector2(36.0, -96.0), right_p, 36.0, Color("ffd970"), 0.38)
			_spawn_beam(left_p, right_p, TEX_ARC_SEG, 26.0, Color("ffd45c"), 0.36)
			_spawn_fx_sprite("lightning_impact_burst.png", ground_p, Vector2.ONE * 76.0, Color("b4fcff"), 0.42, 0.0, 1.3)
			_spawn_fx_sprite("vfx_shockwave_ring.png", ground_p, Vector2(152.0, 56.0), Color("80f4ff"), 0.45, 0.0, 1.55)
			for i in 5:
				var ox := (float(i) - 2.0) * 26.0
				_spawn_fx_sprite("vfx_smoke_cloud_%d.png" % (i % 3), ground_p + Vector2(ox, -10.0), Vector2.ONE * 32.0, Color("7f97b0"), 0.52, float(i), 1.35, Vector2(ox * 0.4, -22.0))
				_spawn_fx_sprite("vfx_rock_shard_%d.png" % (i % 3), ground_p + Vector2(ox * 0.9, -8.0), Vector2.ONE * 15.0, Color("ffd45c"), 0.46, float(i) * 1.1, 1.0, Vector2(ox * 0.85, -44.0))
			_shatter_soft_tiles(fauna, ground_p, 52.0)
			_spawn_pulse(m.p + Vector2(0.0, -8.0), Color("80f4ff"), 74.0, 0.40)
			d.view.quake(2.4)
			Sound.fx("blast")
			hit = absf(d.actor.x - m.p.x) <= 74.0 and absf(d.actor.y - m.p.y) <= 32.0

	if hit and clear:
		d.hurt(dmg, m.p, "遭遇" + str(spec.name))


func _shatter_soft_tiles(fauna, center: Vector2, radius_px: float) -> void:
	var d = fauna.dive
	var world = d.cave
	var cell: Vector2i = d.tile_at(center)
	var span := ceili(radius_px / 20.0)
	for y in range(cell.y, mini(cell.y + 2, world.depth)):
		for x in range(cell.x - span, cell.x + span + 1):
			if x <= -world.half_width or x >= world.half_width or y <= 1 or y >= world.depth:
				continue
			if y <= world.vault.y and absi(x - world.vault.x) <= 10:
				continue
			var p := Vector2(x * 20.0 + 10.0, y * 20.0 + 10.0)
			if p.distance_squared_to(center) > radius_px * radius_px:
				continue
			var kind: String = world.tile(x, y)
			if kind in ["rock", "stone", "sand"] and world.hardness(x, y) >= 0.0:
				world.dig(x, y)
				if d.view != null and d.view.has_method("spawn_rock_debris"):
					d.view.spawn_rock_debris(p, kind, 5)


func _move_midboss(fauna, m: Dictionary, to_goal: Vector2, dt: float, flying: bool, speed: float) -> void:
	var thrust := Vector2.ZERO
	if speed > 0.0 and not to_goal.is_zero_approx():
		if flying:
			var dir := to_goal.normalized()
			thrust = dir * speed
			thrust.y += sin(float(fauna.dive.elapsed) * 2.6 + _mob_seed(m)) * 12.0
		else:
			thrust.x = signf(to_goal.x) * speed
	m.vel.x = move_toward(float(m.vel.x), thrust.x, 260.0 * dt)
	if flying:
		m.vel.y = move_toward(float(m.vel.y), thrust.y, 240.0 * dt)
	else:
		m.vel.y = minf(152.0, float(m.vel.y) + 345.0 * dt)
	var x_next: Vector2 = m.p + Vector2(float(m.vel.x) * dt, 0.0)
	if fauna._free(x_next):
		m.p = x_next
	elif not flying and bool(m.ground) and speed > 0.0:
		m.vel.y = -112.0
	var dy: float = float(m.vel.y) * dt
	var step_y: float = fauna._bridge_drop(m.p, dy) if (not flying and dy > 0.0) else dy
	var on_bridge: bool = (not flying and dy > 0.0 and step_y < dy - 0.0001)
	var y_next: Vector2 = m.p + Vector2(0.0, step_y)
	m.ground = false
	if fauna._free(y_next):
		m.p = y_next
		if on_bridge:
			m.ground = true
			m.vel.y = 0.0
	else:
		m.ground = float(m.vel.y) > 0.0
		m.vel.y = 0.0
	if not flying and m.state == "walk" and speed > 0.0:
		if not m.has("_stuck_x"):
			m["_stuck_x"] = m.p.x
			m["_stuck_t"] = 0.0
		if absf(m.p.x - float(m["_stuck_x"])) < 2.5:
			m["_stuck_t"] = float(m["_stuck_t"]) + dt
			if float(m["_stuck_t"]) >= 0.40:
				var dir_x := signf(thrust.x) if absf(thrust.x) > 0.1 else (signf(to_goal.x) if absf(to_goal.x) > 0.1 else float(m.facing))
				if fauna._free(m.p + Vector2(dir_x * 8.0, -20.0)):
					m.vel.y = -148.0
					m.vel.x = dir_x * maxf(52.0, speed * 1.4)
				m["_stuck_t"] = 0.0
				m["_stuck_x"] = m.p.x
		else:
			m["_stuck_t"] = 0.0
			m["_stuck_x"] = m.p.x
	elif m.has("_stuck_t"):
		m["_stuck_t"] = 0.0
		m["_stuck_x"] = m.p.x


# ── VFX Helpers (Formal PNG Sprites ONLY) ────────────────────────────────────

func _spawn_beam(a: Vector2, b: Vector2, path: String, thickness: float, tint: Color, life: float) -> void:
	_beams.append({
		"a": a, "b": b, "path": path, "thickness": thickness,
		"tint": tint, "age": 0.0, "life": life,
	})


func _spawn_bolt(a: Vector2, b: Vector2, width: float, tint: Color, life: float) -> void:
	_bolts.append({
		"a": a, "b": b, "width": width, "tint": tint, "age": 0.0, "life": life,
	})


func _spawn_fx_sprite(name: String, p: Vector2, size: Vector2, tint: Color, life: float,
		rot := 0.0, grow := 1.0, drift := Vector2.ZERO) -> void:
	_fx_sprites.append({
		"path": Stage.VFX_DIR + name, "p": p, "size": size, "tint": tint,
		"age": 0.0, "life": life, "rot": rot, "grow": grow, "drift": drift,
	})


func _spawn_pulse(p: Vector2, tint: Color, radius: float, life: float) -> void:
	_pulses.append({
		"p": p, "tint": tint, "radius": radius, "age": 0.0, "life": life,
	})


static func _draw_sprite_glow(c: CanvasItem, screen_p: Vector2, radius: float, col: Color, alpha: float) -> void:
	if alpha <= 0.01 or radius <= 0.5:
		return
	var tex := _tex(TEX_SOFT_GLOW)
	if tex == null:
		return
	var sz := Vector2(radius * 2.0, radius * 2.0)
	c.draw_texture_rect(tex, Rect2(screen_p - sz * 0.5, sz), false, Color(col.r, col.g, col.b, clampf(alpha, 0.0, 1.0)))


static func _draw_sprite_seg(c: CanvasItem, a: Vector2, b: Vector2, path: String, thickness: float, tint: Color) -> void:
	Stage.draw_seg(c, a, b, path, thickness, tint)


func tick_fx(_fauna, dt: float) -> void:
	for i in range(corpses.size() - 1, -1, -1):
		var c: Dictionary = corpses[i]
		c.age = float(c.age) + dt
		if float(c.age) >= float(c.life):
			corpses.remove_at(i)
	for i in range(_beams.size() - 1, -1, -1):
		var b: Dictionary = _beams[i]
		b.age = float(b.age) + dt
		if float(b.age) >= float(b.life):
			_beams.remove_at(i)
	for i in range(_bolts.size() - 1, -1, -1):
		var bt: Dictionary = _bolts[i]
		bt.age = float(bt.age) + dt
		if float(bt.age) >= float(bt.life):
			_bolts.remove_at(i)
	for i in range(_fx_sprites.size() - 1, -1, -1):
		var fx: Dictionary = _fx_sprites[i]
		fx.age = float(fx.age) + dt
		if float(fx.age) >= float(fx.life):
			_fx_sprites.remove_at(i)
	for i in range(_pulses.size() - 1, -1, -1):
		var p: Dictionary = _pulses[i]
		p.age = float(p.age) + dt
		if float(p.age) >= float(p.life):
			_pulses.remove_at(i)


func paint_world(fauna, c: CanvasItem, cam: Vector2, t: float) -> void:
	# 1. Strict 1:1 full-size defeated mid-boss corpses
	for corpse in corpses:
		var sp: Vector2 = Vector2(corpse.feet) - cam
		if not VIEW_RECT.has_point(sp):
			continue
		var ratio := clampf(float(corpse.age) / maxf(0.01, float(corpse.life)), 0.0, 1.0)
		var alpha := 1.0 - smoothstep(0.72, 1.0, ratio)
		var h := MonsterLive2D.world_height(str(corpse.kind), false)
		var tint := Color(1.0, 1.0, 1.0, alpha)
		MonsterLive2D.draw_monster(c, str(corpse.kind), sp, h, int(corpse.facing), "dead", t, float(corpse.seed), 0.0, 0.0, tint, false, corpse.meta)

	# 2. Translucent Chronomoth mirror clones (formal Live2D rigs + s3_beam_seg.png resonance tethers)
	for m in fauna.mobs:
		if str(m.get("kind", "")) != "chronomoth" or not bool(m.get("clone_active", false)):
			continue
		var main_p: Vector2 = Vector2(m.p) - cam
		if not VIEW_RECT.has_point(main_p):
			continue
		var h := MonsterLive2D.world_height("chronomoth", false)
		var seed_v := _mob_seed(m)
		var act := "windup" if m.state == "charge" else ("attack" if m.state == "strike" else "idle")
		var w_u := clampf(1.0 - float(m.timer) / maxf(0.01, float(m.duration)), 0.0, 1.0) if m.state == "charge" else 0.0
		for sx in [-1.0, 1.0]:
			var bob := Vector2(sx * (54.0 + sin(t * 2.8 + sx) * 8.0), -14.0 + cos(t * 3.4 + sx) * 6.0)
			var clone_feet: Vector2 = main_p + bob + Vector2(0.0, 7.0)
			_draw_sprite_seg(c, main_p + Vector2(0.0, -24.0), clone_feet + Vector2(0.0, -32.0), TEX_BEAM_SEG, 12.0, Color(0.82, 0.72, 1.0, 0.52))
			var clone_tint := Color(0.74, 0.90, 1.18, 0.48 + 0.08 * sin(t * 9.0 + sx))
			MonsterLive2D.draw_monster(c, "chronomoth", clone_feet, h, int(m.facing), act, t + sx * 0.4, seed_v, w_u, 0.0, clone_tint, false, {"clone_active": false})

	# 3. Formal VFX beams, animated lightning bolts, layered sprites & pulse glows
	for b in _beams:
		var a: Vector2 = Vector2(b.a) - cam
		var bp: Vector2 = Vector2(b.b) - cam
		if not VIEW_RECT.has_point(a) and not VIEW_RECT.has_point(bp):
			continue
		var u := clampf(float(b.age) / maxf(0.01, float(b.life)), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.25, 1.0, u)
		var col: Color = b.tint
		_draw_sprite_seg(c, a, bp, str(b.path), float(b.thickness) * (1.15 - 0.35 * u), Color(col.r, col.g, col.b, col.a * fade))
	for bt in _bolts:
		var a: Vector2 = Vector2(bt.a) - cam
		var bp: Vector2 = Vector2(bt.b) - cam
		if not VIEW_RECT.has_point(a) and not VIEW_RECT.has_point(bp):
			continue
		var u := clampf(float(bt.age) / maxf(0.01, float(bt.life)), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.2, 1.0, u)
		var col: Color = bt.tint
		var frame := posmod(floori(t * 20.0 + u * 8.0), 3)
		Stage.draw_bolt(c, a, bp, frame, float(bt.width) * (1.0 - 0.25 * u), Color(col.r, col.g, col.b, col.a * fade))
	for fx in _fx_sprites:
		var u := clampf(float(fx.age) / maxf(0.01, float(fx.life)), 0.0, 1.0)
		var sp: Vector2 = Vector2(fx.p) + Vector2(fx.drift) * u - cam
		if not VIEW_RECT.has_point(sp):
			continue
		var fade := 1.0 - smoothstep(0.22, 1.0, u)
		var col: Color = fx.tint
		var scale_f := lerpf(0.75, float(fx.grow), sqrt(u))
		Stage.draw_sprite(c, str(fx.path), sp, Vector2(fx.size) * scale_f, float(fx.rot) + u * 1.4, Color(col.r, col.g, col.b, col.a * fade))
	for p in _pulses:
		var sp: Vector2 = Vector2(p.p) - cam
		if not VIEW_RECT.has_point(sp):
			continue
		var u := clampf(float(p.age) / maxf(0.01, float(p.life)), 0.0, 1.0)
		var r := float(p.radius) * (0.45 + 0.85 * sqrt(u))
		var fade := (1.0 - u) * 0.85
		_draw_sprite_glow(c, sp, r, p.tint, fade)


# ── 3-Phase Final Sanctum Boss Enhancement ───────────────────────────────────

func _ensure_sanctum_mirrors(dive) -> void:
	if _mirrors.size() == 2:
		return
	_mirrors.clear()
	var vault: Vector2i = dive.cave.vault
	var floor_y: float = dive.center_of(vault).y + 10.0
	for idx in 2:
		var side := -1 if idx == 0 else 1
		var cx := vault.x + side * 6
		var cell := Vector2i(cx, vault.y)
		if dive.cave.solid(cell.x, cell.y):
			cell = Vector2i(vault.x + side * 4, vault.y)
		var pos := Vector2(dive.center_of(cell).x, floor_y)
		_mirrors.append({
			"p": pos,
			"side": side,
			"primed": false,
			"cd": 0.0,
			"flash": 0.0,
		})


func _reflect_from_mirror(fauna, guardian: Dictionary, mirror: Dictionary) -> void:
	var d = fauna.dive
	mirror["primed"] = false
	mirror["cd"] = 4.2
	mirror["flash"] = 0.55
	_wave.clear()

	var from_p: Vector2 = Vector2(mirror.p) + Vector2(0.0, -22.0)
	var to_p: Vector2 = Vector2(guardian.p)
	_reflect_beams.append({
		"a": from_p,
		"b": to_p,
		"age": 0.0,
		"life": 0.52,
	})
	_spawn_pulse(from_p, Color("86faff"), 46.0, 0.45)
	_spawn_pulse(to_p, Color("ffe27a"), 72.0, 0.55)

	# Heavy poise break on Sanctum Guardian
	guardian["opening"] = maxf(float(guardian.get("opening", 0.0)), 3.2)
	if guardian.state == "charge":
		guardian.state = "idle"
		guardian.timer = 0.0
	guardian.cool = maxf(float(guardian.cool), 2.1)
	guardian.hurt = 0.28

	# Safe HP/plate damage preserving Wyrm plates + skull_hp invariants
	var bonus_dmg := maxi(28, roundi(float(guardian.total) * 0.055))
	var dealt := 0
	if guardian.has("plates"):
		var broke_plate := false
		for i in Chain.COUNT:
			if int(guardian.plates[i]) > 0:
				var cut := mini(bonus_dmg, int(guardian.plates[i]))
				guardian.plates[i] = int(guardian.plates[i]) - cut
				guardian.flares[i] = 0.25
				dealt = cut
				if int(guardian.plates[i]) <= 0:
					broke_plate = true
					guardian.shed[i] = Chain.SPLIT_TIME
					fauna.aftermath.begin(fauna, guardian, i)
					if guardian.plates.count(0) == Chain.COUNT and int(guardian.get("ward", 0)) == 0:
						guardian.ward = 1
						guardian.ward_wait = 0.15
						Game.s.world.guardian_ward = 1
				break
		if dealt == 0 and int(guardian.get("ward", 0)) != 1:
			dealt = mini(bonus_dmg, int(guardian.skull_hp))
			guardian.skull_hp = int(guardian.skull_hp) - dealt
		var sum_hp := int(guardian.skull_hp)
		for p_hp in guardian.plates:
			sum_hp += int(p_hp)
		guardian.hp = sum_hp
		Game.s.world.guardian_body = Chain.world_state(guardian)
		if dealt > 0 and "boss_o2" in fauna and fauna.boss_o2 != null:
			fauna.boss_o2.on_boss_damaged(d, guardian, dealt, to_p, broke_plate)
	else:
		var applied := Shell.constrain(fauna, guardian, bonus_dmg, to_p)
		dealt = mini(applied, int(guardian.hp))
		guardian.hp = maxi(0, int(guardian.hp) - dealt)
		if dealt > 0 and "boss_o2" in fauna and fauna.boss_o2 != null:
			fauna.boss_o2.on_boss_damaged(d, guardian, dealt, to_p, false)

	Game.s.world.guardian_hp = int(guardian.hp)
	d.view.quake(2.6)
	d.view.burst(to_p, Color("86faff"), 20, 86)
	d.trigger_hitstop(0.062)
	Sound.fx("riposte")
	d.hud.float_text(to_p + Vector2(0.0, -28.0), "星镜折返 · 架势崩解 -%d" % dealt, Color("86faff"))
	if int(guardian.hp) <= 0:
		fauna._defeat(guardian, from_p, false)


func on_player_attack(fauna, direction: Vector2, ranged: bool) -> void:
	if not fauna.boss_active or fauna.guardian.is_empty() or _mirrors.is_empty():
		return
	var guardian: Dictionary = fauna.guardian
	if guardian.has("field_boss") or int(guardian.hp) <= 0:
		return
	var d = fauna.dive
	var origin: Vector2 = d.actor
	var axis := direction.normalized()
	if axis.is_zero_approx():
		return
	var max_reach := 210.0 if ranged else 52.0
	for mirror in _mirrors:
		if float(mirror.cd) > 0.0:
			continue
		var mp: Vector2 = Vector2(mirror.p) + Vector2(0.0, -18.0)
		var delta := mp - origin
		var dist := delta.length()
		if dist > max_reach + 24.0:
			continue
		var proj := delta.dot(axis)
		if proj < -12.0 or proj > max_reach + 24.0:
			continue
		var lateral := absf(delta.cross(axis))
		if lateral <= (24.0 if ranged else 30.0):
			_reflect_from_mirror(fauna, guardian, mirror)
			return


func sanctum_phase_tick(fauna, guardian: Dictionary, dt: float) -> void:
	if fauna == null or guardian.is_empty() or guardian.has("field_boss") or int(guardian.hp) <= 0:
		return
	var d = fauna.dive
	var frac := float(guardian.hp) / maxf(1.0, float(guardian.total))
	var target_phase := 1 if frac > 0.65 else (2 if frac > 0.30 else 3)
	sanctum_phase = target_phase

	if target_phase > _sanctum_announced:
		_sanctum_announced = target_phase
		match target_phase:
			1:
				pass
			2:
				_ensure_sanctum_mirrors(d)
				d.view.quake(2.6)
				Sound.fx("seal")
				d.hint("二阶段 · 低重力星镜共鸣！射击或贴近两侧星镜反射首领光波", 4.2)
			3:
				_ensure_sanctum_mirrors(d)
				d.view.quake(3.4)
				Sound.fx("roar")
				d.hint("终末三阶段 · 地心焰过载！氧泉全开，全力终结守卫！", 4.2)
				if "boss_o2" in fauna and fauna.boss_o2 != null:
					var vp: Vector2 = d.center_of(d.cave.vault)
					fauna.boss_o2._spawn_bubble(d, vp + Vector2(-72.0, -16.0), true)
					fauna.boss_o2._spawn_bubble(d, vp + Vector2(72.0, -16.0), true)

	# Advance reflected star-beams
	for i in range(_reflect_beams.size() - 1, -1, -1):
		var rb: Dictionary = _reflect_beams[i]
		rb.age = float(rb.age) + dt
		if float(rb.age) >= float(rb.life):
			_reflect_beams.remove_at(i)

	# Phase 1: Ground slam pillars + generous O2 bubbles via boss_o2
	if sanctum_phase == 1:
		if "boss_o2" in fauna and fauna.boss_o2 != null:
			for v in fauna.boss_o2.vents:
				v.timer = minf(fauna.boss_o2.VENT_PERIOD, float(v.timer) + dt * 0.35)
			_o2_bonus_cd -= dt
			if _o2_bonus_cd <= 0.0:
				_o2_bonus_cd = 11.0
				if fauna.boss_o2.bubbles.size() < 2:
					var vp: Vector2 = d.center_of(d.cave.vault)
					fauna.boss_o2._spawn_bubble(d, vp + Vector2(randf_range(-88.0, 88.0), -18.0), true)
		_pillar_cd -= dt
		if _pillar_cd <= 0.0 and bool(guardian.wake):
			_pillar_cd = 6.2
			var vault_c: Vector2 = d.center_of(d.cave.vault)
			var floor_y := vault_c.y + 10.0
			for ox in [-56.0, 56.0]:
				var px := clampf(d.actor.x + ox, vault_c.x - 138.0, vault_c.x + 138.0)
				_pillars.append({
					"p": Vector2(px, floor_y),
					"age": 0.0,
					"warn": 1.05,
					"ttl": 1.55,
					"struck": false,
				})

	# Update any active ground slam pillars
	for i in range(_pillars.size() - 1, -1, -1):
		var pl: Dictionary = _pillars[i]
		pl.age = float(pl.age) + dt
		if not bool(pl.struck) and float(pl.age) >= float(pl.warn):
			pl.struck = true
			var pp: Vector2 = pl.p
			d.view.burst(pp, Color("ffb854"), 14, 72)
			d.view.quake(1.7)
			Sound.fx("blast")
			if absf(d.actor.x - pp.x) <= 15.0 and d.actor.y >= pp.y - 68.0 and d.actor.y <= pp.y + 8.0:
				d.hurt(roundf(16.0 * fauna._difficulty), pp, "地柱震击")
		if float(pl.age) >= float(pl.ttl):
			_pillars.remove_at(i)

	# Phase 2 & 3: Low-G Rift Resonance + 2 Star-Mirror Reflectors
	if sanctum_phase >= 2:
		_ensure_sanctum_mirrors(d)
		# Gentle Low-G buoyancy in Phase 2 (and subtle residual lift in Phase 3)
		var lift := 82.0 if sanctum_phase == 2 else 46.0
		if not d.grounded and float(d.vel.y) > -85.0:
			d.vel.y = float(d.vel.y) - lift * dt

		for m_idx in _mirrors.size():
			var mirror: Dictionary = _mirrors[m_idx]
			mirror.cd = maxf(0.0, float(mirror.cd) - dt)
			mirror.flash = maxf(0.0, float(mirror.flash) - dt)
			# Proximity interact/touch reflection when mirror is primed (or player close & mirror ready)
			var mp: Vector2 = Vector2(mirror.p) + Vector2(0.0, -18.0)
			if float(mirror.cd) <= 0.0 and bool(mirror.primed) and d.actor.distance_to(mp) <= 28.0:
				_reflect_from_mirror(fauna, guardian, mirror)
				break

		if _wave.is_empty():
			_wave_cd -= dt
			if _wave_cd <= 0.0 and bool(guardian.wake) and _mirrors.size() == 2:
				_wave_cd = 5.4 if sanctum_phase == 2 else 6.6
				var pick := posmod(int(guardian.get("round", 0)) + floori(float(d.elapsed)), 2)
				var chosen: Dictionary = _mirrors[pick]
				if float(chosen.cd) > 0.0:
					chosen = _mirrors[1 - pick]
				if float(chosen.cd) <= 0.0:
					chosen["primed"] = true
					_wave = {
						"origin": Vector2(guardian.p),
						"target_idx": _mirrors.find(chosen),
						"age": 0.0,
						"life": 3.4,
					}
					Sound.fx("charge")
		else:
			_wave.age = float(_wave.age) + dt
			if float(_wave.age) >= float(_wave.life):
				var tidx := int(_wave.get("target_idx", 0))
				if tidx >= 0 and tidx < _mirrors.size():
					_mirrors[tidx]["primed"] = false
				_wave.clear()

	# Phase 3: Core-Flame Overdrive — intensified attack cadence + burst O2 vents
	if sanctum_phase == 3:
		if float(guardian.cool) > 0.0:
			guardian.cool = maxf(0.0, float(guardian.cool) - dt * 0.48)
		if guardian.state == "charge" and float(guardian.timer) > 0.12:
			guardian.timer = maxf(0.10, float(guardian.timer) - dt * 0.24)
		if "boss_o2" in fauna and fauna.boss_o2 != null:
			for v in fauna.boss_o2.vents:
				v.timer = minf(fauna.boss_o2.VENT_PERIOD, float(v.timer) + dt * 1.15)


func sanctum_phase_draw(fauna, c: CanvasItem, cam: Vector2, t: float, guardian: Dictionary) -> void:
	if fauna == null or guardian.is_empty() or guardian.has("field_boss"):
		return
	if not fauna.boss_active:
		return

	# Phase 3: Radiant golden Core-Flame Overdrive aura (formal soft_glow.png)
	if sanctum_phase == 3:
		var gp: Vector2 = Vector2(guardian.p) - cam
		var pulse := 0.5 + 0.5 * sin(t * 7.5)
		_draw_sprite_glow(c, gp, 78.0 + 18.0 * pulse, Color("ffbb38"), 0.34 + 0.14 * pulse)
		_draw_sprite_glow(c, gp, 44.0 + 10.0 * pulse, Color("fff0a4"), 0.42 + 0.16 * pulse)
		for i in 4:
			var ang := t * 2.4 + float(i) * TAU / 4.0
			var orb := gp + Vector2(cos(ang) * 52.0, sin(ang) * 34.0)
			_draw_sprite_glow(c, orb, 16.0, Color("ffdf72"), 0.58)

	# Phase 1: Ground slam pillar fissures & eruptions (soft_glow.png + s4_arc_seg.png, ZERO red circles)
	for pl in _pillars:
		var pp: Vector2 = Vector2(pl.p) - cam
		var age := float(pl.age)
		var warn := float(pl.warn)
		if age < warn:
			var u := clampf(age / maxf(0.01, warn), 0.0, 1.0)
			_draw_sprite_glow(c, pp + Vector2(0.0, -6.0), 16.0 + 18.0 * u, Color("ffb648"), 0.30 + 0.45 * u)
		else:
			var u2 := clampf((age - warn) / maxf(0.01, float(pl.ttl) - warn), 0.0, 1.0)
			var fade := 1.0 - u2
			_draw_sprite_seg(c, pp, pp + Vector2(0.0, -72.0), TEX_ARC_SEG, 24.0 * fade + 6.0, Color(1.0, 0.76, 0.36, fade))
			_draw_sprite_glow(c, pp + Vector2(0.0, -28.0), 34.0, Color("ffd264"), fade * 0.72)

	# Phase 2 & 3: 2 Ancient Star-Mirror Reflectors (formal s5_mirror_shield.png)
	var mirror_tex := _tex(TEX_MIRROR_SHIELD)
	for mirror in _mirrors:
		var mp: Vector2 = Vector2(mirror.p) - cam
		var primed := bool(mirror.get("primed", false))
		var cd := float(mirror.get("cd", 0.0))
		var flash := float(mirror.get("flash", 0.0))
		var pulse := 0.5 + 0.5 * sin(t * 6.0)
		if primed or flash > 0.0:
			var gc := Color("88ffff") if flash > 0.0 else Color("a8e4ff")
			_draw_sprite_glow(c, mp + Vector2(0.0, -20.0), 36.0 + 8.0 * pulse, gc, 0.65 if flash > 0.0 else 0.46)
		if mirror_tex != null:
			var m_h := 38.0
			var aspect := float(mirror_tex.get_width()) / maxf(1.0, float(mirror_tex.get_height()))
			var m_w := m_h * aspect
			var flip_x := -1.0 if int(mirror.side) > 0 else 1.0
			var tint := Color(0.55, 0.62, 0.74, 0.78) if cd > 0.0 else (Color(1.24, 1.30, 1.36, 1.0) if (primed or flash > 0.0) else Color.WHITE)
			var xf := Transform2D(0.0, Vector2(flip_x, 1.0), 0.0, mp)
			c.draw_set_transform_matrix(xf)
			c.draw_texture_rect(mirror_tex, Rect2(-m_w * 0.5, -m_h, m_w, m_h), false, tint)
			c.draw_set_transform_matrix(Transform2D.IDENTITY)

	# Incoming Rift Energy Wave toward primed Star-Mirror
	if not _wave.is_empty():
		var tidx := int(_wave.get("target_idx", 0))
		if tidx >= 0 and tidx < _mirrors.size():
			var from_p: Vector2 = Vector2(guardian.p) - cam
			var to_p: Vector2 = Vector2(_mirrors[tidx].p) + Vector2(0.0, -20.0) - cam
			var u := clampf(float(_wave.age) / maxf(0.01, float(_wave.life)), 0.0, 1.0)
			var shimmer := 0.62 + 0.28 * sin(t * 14.0)
			_draw_sprite_seg(c, from_p, to_p, TEX_BEAM_SEG, 16.0 + 6.0 * sin(u * PI), Color(0.76, 0.92, 1.0, shimmer))
			var pulse_pt := from_p.lerp(to_p, fposmod(t * 1.4, 1.0))
			_draw_sprite_glow(c, pulse_pt, 22.0, Color("9ef8ff"), 0.75)

	# Reflected Counter-Beams striking Sanctum Guardian
	for rb in _reflect_beams:
		var a: Vector2 = Vector2(rb.a) - cam
		var b: Vector2 = Vector2(rb.b) - cam
		var u := clampf(float(rb.age) / maxf(0.01, float(rb.life)), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.2, 1.0, u)
		_draw_sprite_seg(c, a, b, TEX_BEAM_SEG, 30.0 * fade + 8.0, Color(0.75, 1.0, 1.0, fade))
		_draw_sprite_seg(c, a, b, TEX_ARC_SEG, 24.0 * fade + 6.0, Color(1.0, 0.92, 0.55, fade * 0.9))
		_draw_sprite_glow(c, b, 46.0 * fade + 12.0, Color("fff2a8"), fade * 0.85)
