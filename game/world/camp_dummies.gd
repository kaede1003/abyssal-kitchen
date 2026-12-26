extends RefCounted
## Camp Combat Training Dummies & Live Weapon Range Controller.
## Places two distinct combat dummies on the left ship apron:
## - Dummy 1 (Light / 轻甲木桩, wx = -7.2, armor = 0.0)
## - Dummy 2 (Heavy / 重甲铁桩, wx = -10.2, armor = 0.35)
## Uses the player's ACTUAL equipped Main/Off-Hand weapons, upgrade levels,
## installed modules, and full 64-gem composable chains in Free Practice Mode
## (NEVER consumes dive ammo, NEVER harms visitors, NEVER mutates HP/oxygen/bag).

const Arsenal = preload("res://game/world/arsenal.gd")
const Gems = preload("res://game/world/gems.gd")
const WeaponFire = preload("res://game/world/weapon_fire.gd")
const WeaponFx = preload("res://game/art/weapon_fx.gd")
const GemFlare = preload("res://game/art/gem_flare.gd")
const ImpactArt = preload("res://game/art/impact_art.gd")
const Cast = preload("res://game/art/cast.gd")
const ChefLive2D = preload("res://game/art/chef_live2d.gd")
const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")

const DUMMY_LIGHT: Texture2D = preload("res://game/art/v38/dummies/dummy_light.png")
const DUMMY_HEAVY: Texture2D = preload("res://game/art/v38/dummies/dummy_heavy.png")
const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")

const TILE_PX := 12.0
const PAD_Y := 216.0
const DUMMY_LIGHT_WX := -7.2
const DUMMY_HEAVY_WX := -10.2
const DPS_FADE_START := 3.7
const DPS_RESET_TIME := 4.5
const DPS_WINDOW := 4.0

const STATUS_META := {
	"burn": {"label": "灼烧", "color": Color("ff7b3b")},
	"frost": {"label": "冰缓", "color": Color("80ebff")},
	"shock": {"label": "感电", "color": Color("ffd454")},
	"poison": {"label": "剧毒", "color": Color("7cf24a")},
	"shred": {"label": "破甲", "color": Color("ff74dc")},
	"curse": {"label": "易伤", "color": Color("b878ff")},
}

var clock := 0.0
var dummies: Array[Dictionary] = []

var pose_weapon := ""
var pose_aim := 0.0
var pose_facing := 1
var face_lock_t := 0.0
var swing_t := 99.0
var swing_dur := 0.34
var hold_t := 0.0
var swap_badge_t := 0.0
var swap_badge_id := ""

var _cd_by_weapon: Dictionary = {}
var _hit_serial: Dictionary = {}
var _salvos: Array[Dictionary] = []
var _flares: Array[Dictionary] = []
var _impacts: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _floats: Array[Dictionary] = []
var _steam_acc := 0.0
var _rng := RandomNumberGenerator.new()


static func _wx_to_sx(wx: float) -> float:
	return 240.0 + wx * TILE_PX


func _init() -> void:
	_rng.seed = 203804
	dummies = [
		_make_dummy("light", "轻甲木桩", DUMMY_LIGHT_WX, 0.0, 35.0, 9.5, 16.5, 115.0, 5.6),
		_make_dummy("heavy", "重甲铁桩", DUMMY_HEAVY_WX, 0.35, 37.5, 11.5, 17.5, 155.0, 7.4),
	]


func _make_dummy(id: String, label: String, wx: float, armor: float,
		height: float, rx: float, ry: float, spring_k: float, spring_c: float) -> Dictionary:
	return {
		"id": id,
		"label": label,
		"wx": wx,
		"sx": _wx_to_sx(wx),
		"armor": armor,
		"height": height,
		"rx": rx,
		"ry": ry,
		"spring_k": spring_k,
		"spring_c": spring_c,
		"tilt": 0.0,
		"tilt_vel": 0.0,
		"squash": 0.0,
		"flash_t": 0.0,
		"last_dmg": 0,
		"total_dmg": 0,
		"dps": 0.0,
		"hit_count": 0,
		"idle_t": 99.0,
		"session_start": 0.0,
		"events": [],
		"triggered_gems": [],
		"statuses": {},
	}


func _dummy_center(d: Dictionary) -> Vector2:
	return Vector2(float(d.sx), PAD_Y - float(d.height) * 0.50)


func is_face_locked() -> bool:
	return face_lock_t > 0.0 or swing_t < swing_dur


func notify_swap(weapon_id: String, facing := 0) -> void:
	pose_weapon = weapon_id
	hold_t = maxf(hold_t, 1.65)
	if facing != 0 and not is_face_locked():
		pose_facing = -1 if facing < 0 else 1
	swap_badge_id = weapon_id
	swap_badge_t = 1.90


func chef_pose_override() -> Dictionary:
	if pose_weapon.is_empty():
		return {"active": false, "facing": pose_facing, "face_locked": false}
	var locked := is_face_locked()
	if swing_t < swing_dur:
		return {
			"active": true,
			"weapon": pose_weapon,
			"action": "shoot",
			"aim": pose_aim,
			"swing": clampf(swing_t / maxf(0.01, swing_dur), 0.0, 0.999),
			"facing": pose_facing,
			"face_locked": locked,
		}
	if hold_t > 0.0 or locked:
		return {
			"active": true,
			"weapon": pose_weapon,
			"action": "aim",
			"aim": pose_aim,
			"swing": -1.0,
			"facing": pose_facing,
			"face_locked": locked,
		}
	return {"active": false, "facing": pose_facing, "face_locked": false}


func has_active_hud() -> bool:
	if not _floats.is_empty() or swap_badge_t > 0.0:
		return true
	for d in dummies:
		if float(d.idle_t) < DPS_RESET_TIME and int(d.total_dmg) > 0:
			return true
	return false


func stats() -> Array:
	var out: Array = []
	for d in dummies:
		var alpha := _readout_alpha(d)
		out.append({
			"id": str(d.id),
			"label": str(d.label),
			"wx": float(d.wx),
			"sx": float(d.sx),
			"armor": float(d.armor),
			"last_dmg": int(d.last_dmg),
			"total_dmg": int(d.total_dmg),
			"dps": float(d.dps),
			"hits": int(d.hit_count),
			"recoil": absf(float(d.tilt)) + absf(float(d.tilt_vel)) * 0.05,
			"tilt": float(d.tilt),
			"flash_t": float(d.flash_t),
			"statuses": d.statuses.keys(),
			"gems": d.triggered_gems.duplicate(),
			"visible_alpha": alpha,
		})
	return out


func _readout_alpha(d: Dictionary) -> float:
	var idle := float(d.idle_t)
	if int(d.total_dmg) <= 0 or idle >= DPS_RESET_TIME:
		return 0.0
	if idle <= DPS_FADE_START:
		return 1.0
	return clampf(1.0 - (idle - DPS_FADE_START) / maxf(0.01, DPS_RESET_TIME - DPS_FADE_START), 0.0, 1.0)


func tick(dt: float) -> void:
	if dt <= 0.0:
		return
	var step := minf(dt, 0.08)
	clock += step
	if swing_t < swing_dur:
		swing_t += step
	if face_lock_t > 0.0:
		face_lock_t = maxf(0.0, face_lock_t - step)
	if hold_t > 0.0:
		hold_t = maxf(0.0, hold_t - step)
	if swap_badge_t > 0.0:
		swap_badge_t = maxf(0.0, swap_badge_t - step)
	for wid in _cd_by_weapon.keys():
		var rem := float(_cd_by_weapon[wid]) - step
		if rem <= 0.0:
			_cd_by_weapon.erase(wid)
		else:
			_cd_by_weapon[wid] = rem

	# Gentle idle steam puff from Heavy Iron Dummy's chimney vent
	if Game.settings.motion:
		_steam_acc += step
		if _steam_acc >= 0.72:
			_steam_acc = 0.0
			var hd: Dictionary = dummies[1]
			var chimney := Vector2(float(hd.sx) - 2.2 + sin(float(hd.tilt)) * 31.0, PAD_Y - float(hd.height) * 0.90)
			_particles.append({
				"p": chimney,
				"v": Vector2(-3.5 + _rng.randf_range(-1.5, 1.5), -11.0 - _rng.randf_range(0.0, 4.0)),
				"g": -4.0,
				"size": 1.8,
				"color": Color("d8dce4"),
				"kind": "smoke",
				"age": 0.0,
				"life": 0.65,
				"rot": 0.0,
				"vrot": 0.0,
			})

	# Step each dummy's spring-damper physics, DoTs, and rolling DPS window
	for d in dummies:
		var tilt := float(d.tilt)
		var vel := float(d.tilt_vel)
		var k := float(d.spring_k)
		var c := float(d.spring_c)
		vel += (-k * tilt - c * vel) * step
		tilt = clampf(tilt + vel * step, -0.44, 0.44)
		if absf(tilt) < 0.0005 and absf(vel) < 0.005:
			tilt = 0.0
			vel = 0.0
		d.tilt = tilt
		d.tilt_vel = vel
		d.squash = maxf(0.0, float(d.squash) - step * 1.45)
		d.flash_t = maxf(0.0, float(d.flash_t) - step)
		d.idle_t = float(d.idle_t) + step

		# Tick active elemental statuses & DoT procs
		var status_keys: Array = d.statuses.keys()
		for sk in status_keys:
			var st: Dictionary = d.statuses[sk]
			st.rem = float(st.rem) - step
			if sk in ["burn", "poison"]:
				st.tick = float(st.tick) - step
				if float(st.tick) <= 0.0 and float(st.rem) > 0.0:
					st.tick = 0.62 if sk == "burn" else 0.66
					var dot_dmg := maxi(1, int(st.dmg))
					var cpos := _dummy_center(d)
					_record_damage(d, dot_dmg, false, false)
					d.flash_t = maxf(float(d.flash_t), 0.055)
					var sm: Dictionary = STATUS_META[sk]
					_spawn_float(cpos + Vector2(_rng.randf_range(-7.0, 7.0), -11.0), "%s -%d" % [sm.label, dot_dmg], sm.color, 17, false)
					_spawn_status_particles(d, sk, 4)
			elif Game.settings.motion and _rng.randf() < step * 5.0:
				_spawn_status_particles(d, sk, 1)
			if float(st.rem) <= 0.0:
				d.statuses.erase(sk)

		# Prune rolling DPS window and reset after 4.5s serene cooldown
		if float(d.idle_t) >= DPS_RESET_TIME:
			d.total_dmg = 0
			d.last_dmg = 0
			d.dps = 0.0
			d.hit_count = 0
			d.events.clear()
			d.triggered_gems.clear()
		elif int(d.total_dmg) > 0:
			var evs: Array = d.events
			while not evs.is_empty() and clock - float(evs[0].t) > DPS_WINDOW:
				evs.remove_at(0)
			var win_sum := 0
			for ev in evs:
				win_sum += int(ev.dmg)
			var span := clampf(clock - float(d.session_start), 1.0, DPS_WINDOW)
			d.dps = float(win_sum) / span

	# Step VFX arrays
	_step_fx_list(_salvos, step)
	_step_fx_list(_flares, step)
	_step_fx_list(_impacts, step)
	_step_fx_list(_rings, step)
	_step_fx_list(_beams, step)

	var pi := _particles.size() - 1
	while pi >= 0:
		var pt: Dictionary = _particles[pi]
		pt.age = float(pt.age) + step
		if float(pt.age) >= float(pt.life):
			_particles.remove_at(pi)
		else:
			var v: Vector2 = pt.v
			v.y += float(pt.g) * step
			pt.v = v
			var p: Vector2 = pt.p + v * step
			if pt.kind != "smoke" and p.y > PAD_Y + 0.5:
				p.y = PAD_Y + 0.5
				v.y = -absf(v.y) * 0.35
				v.x *= 0.65
				pt.v = v
			pt.p = p
			pt.rot = float(pt.rot) + float(pt.vrot) * step
		pi -= 1

	var fi := _floats.size() - 1
	while fi >= 0:
		var fl: Dictionary = _floats[fi]
		fl.age = float(fl.age) + step
		if float(fl.age) >= float(fl.life):
			_floats.remove_at(fi)
		else:
			fl.x = float(fl.x) + float(fl.vx) * step
			fl.y = float(fl.y) + float(fl.vy) * step
			fl.vy = float(fl.vy) * pow(0.18, step)
		fi -= 1


func _step_fx_list(arr: Array[Dictionary], dt: float) -> void:
	var i := arr.size() - 1
	while i >= 0:
		arr[i].age = float(arr[i].age) + dt
		if float(arr[i].age) >= float(arr[i].ttl):
			arr.remove_at(i)
		i -= 1


static func _compensate_fx_rays(weapon_id: String, lines: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, lines.size(), 2):
		var a := lines[i]
		var b := lines[i + 1]
		if i == 0 or weapon_id == "scatter":
			var d := a.distance_to(b)
			if d >= 0.5:
				var ray_dir := (b - a) / d
				var shift := minf(12.0, d * (0.53 / 0.47))
				a = a - ray_dir * shift
		out.append(a)
		out.append(b)
	return out


func attack(state: Dictionary, surf: Dictionary, jump_y: float,
		use_sub := false, aim_screen := Vector2.INF) -> bool:
	var weapon_id: String = Arsenal.spare(state) if use_sub else str(state.get("weapon", "blade"))
	if weapon_id not in Arsenal.WEAPONS:
		weapon_id = "blade"
	if float(_cd_by_weapon.get(weapon_id, 0.0)) > 0.0:
		return false

	var gun: Dictionary = Arsenal.profile(state, weapon_id)
	var chain: Dictionary = gun.get("gem_chain", {})
	var gems: Array = gun.get("gems", [])
	var ranged: bool = bool(gun.get("ranged", false))

	var chef_wx := float(surf.get("player_x", 0.0))
	var chef_sx := _wx_to_sx(chef_wx)
	var chef_base := Vector2(chef_sx, PAD_Y - jump_y)
	var torso_origin := Vector2(chef_sx, PAD_Y - jump_y - 16.0)
	var facing := int(surf.get("facing", 1))
	var direction := _resolve_aim(torso_origin, facing, float(gun.reach), aim_screen)
	facing = -1 if direction.x < -0.02 else (1 if direction.x > 0.02 else facing)
	surf.facing = facing
	pose_facing = facing

	# Update Chef combat pose & per-weapon cooldown (FREE practice: never drains magazines!)
	_cd_by_weapon[weapon_id] = float(gun.cooldown)
	pose_weapon = weapon_id
	pose_aim = clampf(atan2(direction.y, maxf(0.05, absf(direction.x))), -PI * 0.45, PI * 0.45)
	swing_dur = clampf(float(gun.cooldown) * 0.92, 0.24, 0.38)
	swing_t = 0.0
	hold_t = 1.65
	var fx_ttl := float(WeaponFx.LIFE.get(weapon_id, 0.24)) + 0.09
	face_lock_t = maxf(swing_dur + 0.10, fx_ttl + 0.08)

	var origin := torso_origin
	if ranged:
		origin = ChefLive2D.muzzle_world_pos(chef_base, facing, weapon_id, pose_aim, 1.24)
		if aim_screen.is_finite():
			var aim_log := aim_screen / 3.0
			var from_muz := aim_log - origin
			if from_muz.length_squared() > 9.0 and from_muz.x * float(facing) > 0.0:
				direction = from_muz.normalized()
				pose_aim = clampf(atan2(direction.y, maxf(0.05, absf(direction.x))), -PI * 0.45, PI * 0.45)
				origin = ChefLive2D.muzzle_world_pos(chef_base, facing, weapon_id, pose_aim, 1.24)
	else:
		origin = Vector2(chef_sx + float(facing) * 6.0, PAD_Y - jump_y - 16.0)

	# Build target list for BOTH dummies
	var targets: Array[Dictionary] = []
	for d in dummies:
		targets.append({
			"d": d,
			"p": _dummy_center(d),
			"rx": float(d.rx),
			"ry": float(d.ry),
			"r": maxf(float(d.rx), float(d.ry)),
		})

	var bursts := maxi(1, int(chain.get("bursts", 1)))
	var lines := PackedVector2Array()
	var hits: Array[Dictionary] = []
	var beam_col: Color = chain.get("tint", Arsenal.TINT[weapon_id]) if not gems.is_empty() else Arsenal.TINT[weapon_id]
	var width := 1.42 if bool(chain.get("giant", false)) else 1.0

	if not ranged:
		var melee_reach := float(gun.reach) * (1.22 if bool(chain.get("giant", false)) else 1.0)
		for _b in bursts:
			_swing_dummies(gun, origin, direction, melee_reach, targets, hits)
			_spawn_blade_salvo(origin, direction, melee_reach, facing, beam_col, width)
			if bool(chain.get("backfire", false)):
				_swing_dummies(gun, origin, -direction, melee_reach, targets, hits)
				_spawn_blade_salvo(origin, -direction, melee_reach, -facing, beam_col, width * 0.88)
	else:
		var count: int = int(gun.count) if (weapon_id == "scatter" or int(chain.get("count_add", 0)) > 0) else 1
		var spread: float = float(gun.spread) if float(gun.spread) > 0.0 else (0.14 if count > 1 else 0.0)
		var base_dir := direction
		# Seeker Eye homing gently steers toward nearest dummy within 36 deg
		if bool(chain.get("homing", false)):
			var best_ang := 0.62
			var seek_dir := base_dir
			for tg in targets:
				var to_t: Vector2 = tg.p - origin
				if to_t.length() > float(gun.reach) + float(tg.r) or to_t.is_zero_approx():
					continue
				var ang := absf(base_dir.angle_to(to_t))
				if ang < best_ang:
					best_ang = ang
					seek_dir = to_t.normalized()
			base_dir = seek_dir

		for b_i in bursts:
			var burst_shift := (float(b_i) - float(bursts - 1) * 0.5) * 0.065
			for i in count:
				var bias := 0.0 if count == 1 else lerpf(-spread, spread, float(i) / float(count - 1))
				var axis := base_dir.rotated(bias + burst_shift)
				var tip := _ray_dummies(gun, origin, axis, targets, hits, lines, torso_origin)
				# Ricochet Opal bounce toward the other dummy or off floor/edge!
				var bounces := int(chain.get("bounces", 0))
				if bounces > 0:
					var bounce_dir := _ricochet_dir(tip, axis, hits)
					_ray_dummies(gun, tip - axis * 1.5, bounce_dir, targets, hits, lines)
				# Boomerang Jade return cut!
				if bool(chain.get("boomerang", false)):
					_ray_dummies(gun, tip, -axis, targets, hits, lines)
			if bool(chain.get("backfire", false)):
				_ray_dummies(gun, origin, -base_dir, targets, hits, lines)

		# Chain lightning weapon ("arc") jumps cleanly from Dummy 1 -> Dummy 2!
		if weapon_id == "arc" and not hits.is_empty():
			_chain_dummies(gun, targets, hits, lines)

		var fx_lines := _compensate_fx_rays(weapon_id, lines)
		var fx_a := origin
		if not fx_lines.is_empty():
			var mid_idx := (fx_lines.size() / 4) * 2 if weapon_id == "scatter" else 0
			var mid_reach := fx_lines[mid_idx].distance_to(fx_lines[mid_idx + 1])
			var muz_off := 16.0 if weapon_id == "lance" else 12.0
			fx_a = origin - base_dir * minf(muz_off, mid_reach * 0.53)
		_salvos.append({
			"kind": "salvo",
			"id": weapon_id,
			"age": 0.0,
			"ttl": fx_ttl,
			"color": beam_col,
			"a": fx_a,
			"direction": base_dir,
			"rays": fx_lines,
			"walls": PackedInt32Array(),
			"fan": PackedVector2Array(),
			"width": width,
		})

	# Play authentic weapon firing SFX
	var fire_sfx: String = {"blade": "swing", "pulse": "shoot", "scatter": "blast", "lance": "charge", "arc": "seal"}.get(weapon_id, "shoot")
	Sound.fx(fire_sfx, clampf((chef_sx - 240.0) / 200.0, -1.0, 1.0))

	if not hits.is_empty():
		_resolve_hits(gun, hits, origin, jump_y)
	return true


func _resolve_aim(origin: Vector2, facing: int, reach: float, aim_screen: Vector2) -> Vector2:
	if aim_screen.is_finite():
		var aim_log := aim_screen / 3.0
		var delta := aim_log - origin
		if delta.length_squared() > 4.0:
			return delta.normalized()
		return Vector2(float(facing), 0.0)
	# Keyboard fire (J / K): ONLY auto-aim at dummies in front of current facing;
	# never snap backwards behind the Chef's back.
	var best_front: Dictionary = {}
	var best_front_d := INF
	for d in dummies:
		var c := _dummy_center(d)
		var dx := c.x - origin.x
		var dist := origin.distance_to(c)
		if dx * float(facing) >= -8.0 and dist < best_front_d:
			best_front_d = dist
			best_front = d
	if not best_front.is_empty() and best_front_d <= maxf(reach + 44.0, 140.0):
		var to_d := _dummy_center(best_front) - origin
		if to_d.x * float(facing) < 0.0:
			to_d.x = float(facing) * maxf(1.0, absf(to_d.x))
		if not to_d.is_zero_approx():
			return to_d.normalized()
	return Vector2(float(facing), 0.0)


func _spawn_blade_salvo(origin: Vector2, direction: Vector2, reach: float,
		facing: int, col: Color, width: float) -> void:
	var n := 28
	var side := 1.0 if facing > 0 else -1.0
	var fan := PackedVector2Array()
	for i in n + 1:
		var phi: float = side * WeaponFire.BLADE_HALF * (2.0 * float(i) / float(n) - 1.0)
		fan.append(origin + direction.rotated(phi) * reach)
	_salvos.append({
		"kind": "salvo",
		"id": "blade",
		"age": 0.0,
		"ttl": 0.28,
		"color": col,
		"a": origin,
		"direction": direction,
		"rays": PackedVector2Array(),
		"walls": PackedInt32Array(),
		"fan": fan,
		"width": width,
	})


func _hit_entry(hits: Array[Dictionary], dummy: Dictionary) -> Dictionary:
	for h in hits:
		if str(h.d.id) == str(dummy.id):
			return h
	return {}


func _record_hit(hits: Array[Dictionary], target: Dictionary, power: int,
		flash: Vector2, axis: Vector2) -> void:
	var h := _hit_entry(hits, target.d)
	if h.is_empty():
		h = {"d": target.d, "power": 0, "at": target.p, "flash": flash, "axis": axis, "pellets": 0}
		hits.append(h)
	h.power = int(h.power) + power
	h.pellets = int(h.pellets) + 1
	h.flash = flash
	h.axis = axis


func _swing_dummies(gun: Dictionary, origin: Vector2, direction: Vector2,
		reach: float, targets: Array[Dictionary], hits: Array[Dictionary]) -> void:
	for t in targets:
		var rx: float = float(t.rx)
		var ry: float = float(t.ry)
		var delta: Vector2 = t.p - origin
		var angle := clampf(direction.angle_to(delta), -WeaponFire.BLADE_HALF, WeaponFire.BLADE_HALF)
		var axis := direction.rotated(angle)
		var closest := origin + axis * clampf(delta.dot(axis), 0.0, reach)
		var hit_pt := Vector2.INF
		if WeaponFire._point_in_ellipse(closest, t.p, rx, ry):
			hit_pt = closest
		else:
			var best_d := INF
			for k in 5:
				var a_off := lerpf(-WeaponFire.BLADE_HALF, WeaponFire.BLADE_HALF, float(k) / 4.0)
				var ray_dir := direction.rotated(a_off)
				var d_hit := WeaponFire.intersection_ellipse(origin, ray_dir, reach, t.p, rx, ry)
				if d_hit >= 0.0 and d_hit < best_d:
					best_d = d_hit
					hit_pt = origin + ray_dir * d_hit
		if hit_pt.is_finite():
			_record_hit(hits, t, int(gun.power), hit_pt, direction)


func _ray_dummies(gun: Dictionary, origin: Vector2, direction: Vector2,
		targets: Array[Dictionary], hits: Array[Dictionary], lines: PackedVector2Array,
		barrel_base := Vector2.INF) -> Vector2:
	var reach := float(gun.reach)
	var tip := origin + direction * reach
	# Clip ray cleanly to viewport horizontal bounds and landing pad deck
	if tip.y > PAD_Y:
		var t_floor := (PAD_Y - origin.y) / maxf(0.001, direction.y)
		if t_floor > 0.0 and t_floor < reach:
			tip = origin + direction * t_floor
	if tip.x < 18.0 and direction.x < -0.001:
		var t_l := (18.0 - origin.x) / direction.x
		if t_l > 0.0 and t_l < origin.distance_to(tip):
			tip = origin + direction * t_l
	elif tip.x > 462.0 and direction.x > 0.001:
		var t_r := (462.0 - origin.x) / direction.x
		if t_r > 0.0 and t_r < origin.distance_to(tip):
			tip = origin + direction * t_r

	var length := origin.distance_to(tip)
	var contacts: Array[Dictionary] = []
	var has_barrel := barrel_base.is_finite() and barrel_base.distance_to(origin) > 0.5
	var barrel_len := barrel_base.distance_to(origin) if has_barrel else 0.0
	var barrel_dir := (origin - barrel_base) / barrel_len if has_barrel else direction
	for t in targets:
		var dist := WeaponFire.intersection_ellipse(origin, direction, length, t.p, float(t.rx), float(t.ry))
		if dist >= 0.0:
			contacts.append({"t": t, "distance": dist})
		elif has_barrel:
			var b_dist := WeaponFire.intersection_ellipse(barrel_base, barrel_dir, barrel_len, t.p, float(t.rx), float(t.ry))
			if b_dist >= 0.0:
				contacts.append({"t": t, "distance": 0.0})
	contacts.sort_custom(func(a, b): return float(a.distance) < float(b.distance))

	var seen_ids := {}
	var pierce := int(gun.pierce)
	for c in contacts:
		var did := str(c.t.d.id)
		if seen_ids.has(did):
			continue
		seen_ids[did] = true
		var hit_pt := origin + direction * float(c.distance)
		_record_hit(hits, c.t, int(gun.power), hit_pt, direction)
		if seen_ids.size() > pierce:
			tip = hit_pt
			break

	lines.append(origin)
	lines.append(tip)
	return tip


func _ricochet_dir(from_pt: Vector2, axis: Vector2, hits: Array[Dictionary]) -> Vector2:
	# Prefer bouncing cleanly toward the unhit dummy so Ricochet Opal visibly arcs across both!
	for d in dummies:
		var c := _dummy_center(d)
		if from_pt.distance_to(c) > 14.0 and _hit_entry(hits, d).is_empty():
			return (c - from_pt).normalized()
	return Vector2(-axis.x, axis.y * 0.5).normalized()


func _chain_dummies(gun: Dictionary, targets: Array[Dictionary],
		hits: Array[Dictionary], lines: PackedVector2Array) -> void:
	while hits.size() < int(gun.count):
		var start: Vector2 = hits.back().at
		var shortest := float(gun.chain_distance)
		var next_t: Dictionary = {}
		for t in targets:
			if not _hit_entry(hits, t.d).is_empty():
				continue
			var gap := maxf(0.0, start.distance_to(t.p) - float(t.r))
			if gap <= shortest:
				shortest = gap
				next_t = t
		if next_t.is_empty():
			break
		var power := maxi(1, roundi(float(gun.power) * pow(float(gun.chain_scale), float(hits.size()))))
		_record_hit(hits, next_t, power, next_t.p, start.direction_to(next_t.p))
		lines.append(start)
		lines.append(next_t.p)


func _other_dummy(d: Dictionary) -> Dictionary:
	return dummies[1] if str(d.id) == "light" else dummies[0]


func _effective_damage(d: Dictionary, raw: int, weapon_id: String, gems: Array) -> int:
	var eff_armor := float(d.armor)
	if weapon_id == "lance":
		eff_armor *= 0.50
	if "plasma_core" in gems or d.statuses.has("shred"):
		eff_armor = maxf(0.0, eff_armor - 0.20)
	if "drill_quartz" in gems:
		eff_armor = maxf(0.0, eff_armor - 0.15)
	if "quake_topaz" in gems:
		eff_armor = maxf(0.0, eff_armor - 0.10)
	var mult := 1.0 - eff_armor
	if d.statuses.has("curse") or "abyss_curse" in gems:
		mult *= 1.35
	return maxi(1, roundi(float(raw) * mult))


func _record_damage(d: Dictionary, dmg: int, is_primary: bool, count_hit := true) -> void:
	if dmg <= 0:
		return
	if int(d.total_dmg) == 0 or float(d.idle_t) >= DPS_RESET_TIME:
		d.session_start = clock
		d.total_dmg = 0
		d.hit_count = 0
		d.events.clear()
		d.triggered_gems.clear()
	d.idle_t = 0.0
	d.total_dmg = int(d.total_dmg) + dmg
	if is_primary:
		d.last_dmg = dmg
	elif count_hit:
		d.last_dmg = int(d.last_dmg) + dmg
	if count_hit:
		d.hit_count = int(d.hit_count) + 1
	d.events.append({"t": clock, "dmg": dmg})
	var win_sum := 0
	for ev in d.events:
		if clock - float(ev.t) <= DPS_WINDOW:
			win_sum += int(ev.dmg)
	var span := clampf(clock - float(d.session_start), 1.0, DPS_WINDOW)
	d.dps = float(win_sum) / span


func _apply_hit_impulse(d: Dictionary, dmg: int, axis_x: float, flash: Vector2,
		weapon_id: String, crit: bool, extra_knock := 1.0) -> void:
	var dir_x := -1.0 if axis_x < 0.0 else 1.0
	var heavy_damp := 0.72 if str(d.id) == "heavy" else 1.0
	var mag := clampf(0.50 + float(dmg) / 62.0, 0.50, 1.45) * heavy_damp * extra_knock
	d.tilt_vel = float(d.tilt_vel) + dir_x * mag * 13.0
	d.squash = maxf(float(d.squash), clampf(0.14 + float(dmg) / 220.0, 0.14, 0.28))
	d.flash_t = maxf(float(d.flash_t), 0.14 if crit else 0.10)

	# Directional debris particles (wooden splinters for Light, hot brass sparks for Heavy)
	var count := 9 if crit else 6
	for i in count:
		var spread_ang := _rng.randf_range(-1.15, 1.15)
		var pdir := Vector2(dir_x, -0.35).normalized().rotated(spread_ang)
		var spd := _rng.randf_range(34.0, 82.0) * (1.25 if crit else 1.0)
		if str(d.id) == "light":
			var wood_cols := [Color("d49a56"), Color("9e6430"), Color("f0cf7b"), Color("e25444")]
			_particles.append({
				"p": flash + Vector2(_rng.randf_range(-3.0, 3.0), _rng.randf_range(-4.0, 4.0)),
				"v": pdir * spd,
				"g": 195.0,
				"size": _rng.randf_range(1.4, 2.5),
				"color": wood_cols[i % wood_cols.size()],
				"kind": "wood",
				"age": 0.0,
				"life": _rng.randf_range(0.30, 0.52),
				"rot": _rng.randf_range(0.0, TAU),
				"vrot": _rng.randf_range(-14.0, 14.0),
			})
		else:
			var spark_cols := [Color("ffdf7a"), Color("ff9e38"), Color("fff8e2"), Color("d99e52")]
			_particles.append({
				"p": flash + Vector2(_rng.randf_range(-3.0, 3.0), _rng.randf_range(-4.0, 4.0)),
				"v": pdir * spd * 1.15,
				"g": 155.0,
				"size": _rng.randf_range(1.2, 2.1),
				"color": spark_cols[i % spark_cols.size()],
				"kind": "spark",
				"age": 0.0,
				"life": _rng.randf_range(0.22, 0.42),
				"rot": 0.0,
				"vrot": 0.0,
			})

	# Authentic ImpactArt starburst & shockwave ring
	var force := float(ImpactArt.FORCE.get(weapon_id, 0.85)) + clampf(float(dmg) / 52.0, 0.0, 0.62)
	_impacts.append({
		"a": flash,
		"axis": Vector2(dir_x, 0.0),
		"style": weapon_id,
		"color": Arsenal.TINT.get(weapon_id, Color("ffca56")),
		"force": force,
		"age": 0.0,
		"ttl": 0.24 if crit else 0.18,
		"origin": flash,
		"critical": crit,
		"sparks": 1.2 if crit else 0.9,
	})


func _mark_gem_triggered(d: Dictionary, gid: String) -> void:
	if gid.is_empty():
		return
	var arr: Array = d.triggered_gems
	if gid not in arr:
		arr.append(gid)
		if arr.size() > 5:
			arr.pop_front()


func _apply_status(d: Dictionary, sk: String, dur: float, dot_dmg := 0) -> void:
	var prev: Dictionary = d.statuses.get(sk, {})
	d.statuses[sk] = {
		"rem": maxf(float(prev.get("rem", 0.0)), dur),
		"tick": float(prev.get("tick", 0.55)) if prev.has("tick") else 0.55,
		"dmg": maxi(int(prev.get("dmg", 0)), dot_dmg),
	}


func _resolve_hits(gun: Dictionary, hits: Array[Dictionary], origin: Vector2, jump_y: float) -> void:
	var weapon_id: String = str(gun.id)
	var gems: Array = gun.get("gems", [])
	var chain: Dictionary = gun.get("gem_chain", {})
	var serial := int(_hit_serial.get(weapon_id, 0)) + 1
	_hit_serial[weapon_id] = serial

	var any_crit := false
	for h in hits:
		var d: Dictionary = h.d
		var flash: Vector2 = h.flash
		var axis: Vector2 = h.axis
		if axis.is_zero_approx():
			axis = origin.direction_to(h.at)
		var crit_chance := float(chain.get("crit_chance", 0.0)) + 0.08
		var is_crit := false
		if "crit_surge" in gems and posmod(serial * 5 + int(flash.x), 4) == 0:
			is_crit = true
		elif _rng.randf() < crit_chance:
			is_crit = true
		var dmg := _effective_damage(d, int(h.power), weapon_id, gems)
		if is_crit:
			dmg = maxi(dmg + 1, roundi(float(dmg) * 1.85))
			any_crit = true
		h["final_dmg"] = dmg
		h["crit"] = is_crit
		_record_damage(d, dmg, true, true)
		_apply_hit_impulse(d, dmg, axis.x, flash, weapon_id, is_crit)

		# Record trajectory gems visually on the dummy readout if installed
		for gid in gems:
			if Gems.category(gid) == "traj" or gid in ["double_cast", "triple_crown", "chain_amp"]:
				_mark_gem_triggered(d, gid)

		var num_col := Color("ffe25c") if is_crit else Color("fff8e6")
		var num_txt := "暴击 -%d!" % dmg if is_crit else "-%d" % dmg
		_spawn_float(flash + Vector2(_rng.randf_range(-6.0, 6.0), -10.0), num_txt, num_col, 24 if is_crit else 20, is_crit)

	# Hit audio feedback
	var pan := clampf((hits[0].at.x - 240.0) / 200.0, -1.0, 1.0)
	Sound.fx("hit", pan)
	if any_crit or (weapon_id == "blade" and int(hits[0].final_dmg) >= 20):
		Sound.fx("break", pan)

	# Resolve ALL socketed 64-gem combat & elemental combos!
	if not gems.is_empty():
		_resolve_gems(gun, hits, origin, jump_y, serial)


func _resolve_gems(gun: Dictionary, hits: Array[Dictionary], origin: Vector2,
		jump_y: float, serial: int) -> void:
	Gems._ensure()
	var gems: Array = gun.get("gems", [])
	var weapon_id: String = str(gun.id)
	var amp := 1.50 if "chain_amp" in gems else 1.0
	var primary: Dictionary = hits[0]
	var d: Dictionary = primary.d
	var other: Dictionary = _other_dummy(d)
	var source: Vector2 = primary.at
	var flash: Vector2 = primary.flash
	var axis: Vector2 = origin.direction_to(source)
	if axis.is_zero_approx():
		axis = Vector2.LEFT
	var base_power := float(primary.power) * amp
	var active_gems := gems.duplicate()
	if "chaos_prism" in active_gems:
		var chaos_pool := ["ember", "frost", "storm", "gravity_onyx", "meteor_garnet", "crystal_rose", "beam_prism", "firefly_lantern"]
		active_gems.append(chaos_pool[posmod(serial * 7 + int(flash.x), chaos_pool.size())])

	var repeat_next := 1
	var other_center := _dummy_center(other)
	var gap := source.distance_to(other_center)

	for gid in active_gems:
		var reps := repeat_next
		repeat_next = 1
		var col := Gems.tint(gid)
		var rays := PackedVector2Array()
		var triggered := false
		for _r in reps:
			match gid:
				"hit_spark":
					repeat_next = 2
					triggered = true
					_spawn_ring(flash, col, 18.0, 0.24)
				"crit_surge":
					if bool(primary.get("crit", false)):
						triggered = true
						_spawn_ring(flash, col, 22.0, 0.24)
				"close_anvil":
					if flash.distance_to(origin) <= 68.0:
						triggered = true
						_proc_gem_hit(d, roundi(base_power * 0.45), weapon_id, gems, col, "重压", flash, axis)
				"sniper_lens":
					if flash.distance_to(origin) >= (28.0 if not bool(gun.ranged) else 80.0):
						triggered = true
						_proc_gem_hit(d, roundi(base_power * 0.45), weapon_id, gems, col, "狙杀", flash, axis)
				"dual_bar":
					if serial % 2 == 0:
						triggered = true
						_proc_gem_hit(d, roundi(base_power * 0.85), weapon_id, gems, col, "双拍", flash, axis)
						_spawn_ring(flash, col, 22.0, 0.24)
				"triad_core":
					if serial % 3 == 0:
						triggered = true
						_proc_gem_hit(d, roundi(base_power * 1.45), weapon_id, gems, col, "三核", flash, axis)
						_spawn_ring(flash, col, 32.0, 0.30)
				"echo":
					if serial % 3 == 0:
						triggered = true
						_proc_gem_hit(d, roundi(base_power * 0.62), weapon_id, gems, col, "回声", flash, axis)
				"dash_wing":
					if jump_y > 1.0:
						triggered = true
						_proc_gem_hit(d, roundi(base_power * 0.40), weapon_id, gems, col, "疾翼", flash, axis)
				"parry_crest":
					if not bool(gun.ranged):
						triggered = true
						_proc_gem_hit(d, roundi(base_power * 0.35), weapon_id, gems, col, "反纹", flash, axis)
						_spawn_ring(flash, col, 20.0, 0.24)
				"expire_nova", "bounce_ring", "kill_bloom":
					triggered = true
					_spawn_ring(flash, col, 36.0, 0.28)
					if gap <= 62.0:
						_proc_gem_hit(other, roundi(base_power * 0.38), weapon_id, gems, col, "", other_center, source.direction_to(other_center))
						rays.append_array([source, other_center])
						_spawn_beam(source, other_center, col, 1.4, 0.24)

				# --- Elemental & Status Gems ---
				"ember", "lava_core", "oil_amber":
					triggered = true
					var mult := 0.55 if (gid == "ember" and "oil_amber" in active_gems) else 0.32
					var dot_d := maxi(2, roundi(base_power * 0.18))
					_apply_status(d, "burn", 3.0, dot_d)
					_proc_gem_hit(d, roundi(base_power * 0.24), weapon_id, gems, col, "灼烧", flash, axis)
					_spawn_status_particles(d, "burn", 6)
					_spawn_ring(flash, col, 28.0, 0.26)
					if gap <= 52.0:
						_apply_status(other, "burn", 2.6, dot_d)
						_proc_gem_hit(other, roundi(base_power * mult), weapon_id, gems, col, "爆燃", other_center, source.direction_to(other_center))
						rays.append_array([source, other_center])
						_spawn_status_particles(other, "burn", 5)
				"frost", "shatter_ice", "chrono_glass":
					triggered = true
					var was_chilled: bool = d.statuses.has("frost")
					_apply_status(d, "frost", 3.2, 0)
					var fmult := 0.48 if (gid == "shatter_ice" and was_chilled) else 0.28
					_proc_gem_hit(d, roundi(base_power * fmult), weapon_id, gems, col, "碎冰" if (gid == "shatter_ice" and was_chilled) else "冰缓", flash, axis)
					_spawn_status_particles(d, "frost", 6)
					if gid == "shatter_ice" and gap <= 62.0:
						_apply_status(other, "frost", 2.6, 0)
						_proc_gem_hit(other, roundi(base_power * 0.35), weapon_id, gems, col, "冰缓", other_center, source.direction_to(other_center))
						_spawn_beam(source, other_center, col, 1.5, 0.24)
					if gid == "chrono_glass":
						_spawn_ring(flash, col, 48.0, 0.34)
				"storm", "static_cage":
					triggered = true
					_apply_status(d, "shock", 2.6, 0)
					_proc_gem_hit(d, roundi(base_power * 0.20), weapon_id, gems, col, "感电", flash, axis)
					_spawn_status_particles(d, "shock", 5)
					if gap <= 86.0:
						_apply_status(other, "shock", 2.6, 0)
						_proc_gem_hit(other, roundi(base_power * 0.46), weapon_id, gems, col, "感电", other_center, source.direction_to(other_center))
						rays.append_array([source, other_center])
						_spawn_beam(source, other_center, col, 1.8, 0.26, true)
						Sound.fx("ion_snap", clampf((other_center.x - 240.0) / 200.0, -1.0, 1.0))
				"venom_beryl", "spore_jade":
					triggered = true
					var p_dot := maxi(2, roundi(base_power * 0.16))
					_apply_status(d, "poison", 3.2, p_dot)
					_proc_gem_hit(d, roundi(base_power * 0.30), weapon_id, gems, col, "剧毒", flash, axis)
					_spawn_status_particles(d, "poison", 6)
					if gap <= 52.0:
						_apply_status(other, "poison", 2.8, p_dot)
						_proc_gem_hit(other, roundi(base_power * 0.22), weapon_id, gems, col, "剧毒", other_center, source.direction_to(other_center))
						_spawn_ring(flash, col, 32.0, 0.28)
				"plasma_core":
					triggered = true
					_apply_status(d, "shred", 3.8, 0)
					_proc_gem_hit(d, roundi(base_power * 0.38), weapon_id, gems, col, "破甲", flash, axis)
					_spawn_ring(flash, col, 24.0, 0.24)
				"abyss_curse":
					triggered = true
					_apply_status(d, "curse", 4.0, 0)
					_proc_gem_hit(d, roundi(base_power * 0.34), weapon_id, gems, col, "易伤", flash, axis)
					_spawn_ring(flash, col, 26.0, 0.28)
				"quake_topaz":
					triggered = true
					_proc_gem_hit(d, roundi(base_power * 0.28), weapon_id, gems, col, "震击", flash, axis)
					d.tilt_vel = float(d.tilt_vel) + (-1.0 if axis.x < 0.0 else 1.0) * 6.0
					_spawn_ring(flash, col, 30.0, 0.26)
				"gravity_onyx":
					triggered = true
					_proc_gem_hit(d, roundi(base_power * 0.24), weapon_id, gems, col, "引力", flash, axis)
					_spawn_ring(flash, col, 38.0, 0.30)
					if gap <= 92.0:
						_spawn_beam(other_center, source, col, 1.3, 0.26)
				"solar_flare", "sun_flare":
					triggered = true
					_proc_gem_hit(d, roundi(base_power * 0.20), weapon_id, gems, col, "耀斑", flash, axis)
					_spawn_ring(flash, col, 44.0, 0.32)
				"crystal_rose", "beam_prism":
					triggered = true
					_proc_gem_hit(d, roundi(base_power * 0.28), weapon_id, gems, col, "", flash, axis)
					if gap <= 90.0:
						_proc_gem_hit(other, roundi(base_power * 0.44), weapon_id, gems, col, "折射", other_center, source.direction_to(other_center))
						rays.append_array([source, other_center])
						_spawn_beam(source, other_center, col, 1.7, 0.26)
				"rift":
					triggered = true
					_proc_gem_hit(d, roundi(base_power * 0.42), weapon_id, gems, col, "裂隙", flash, axis)
					if gap <= 92.0:
						_proc_gem_hit(other, roundi(base_power * 0.72), weapon_id, gems, col, "裂隙", other_center, source.direction_to(other_center))
						rays.append_array([source, other_center])

				# --- Summons & Practice-Safe Utility ---
				"drone_core":
					triggered = true
					var drone_p := origin + Vector2(0.0, -20.0)
					_proc_gem_hit(d, roundi(base_power * 0.34), weapon_id, gems, col, "", flash, drone_p.direction_to(flash))
					_spawn_beam(drone_p, flash, col, 1.5, 0.22)
					if gap <= 120.0:
						_proc_gem_hit(other, roundi(base_power * 0.34), weapon_id, gems, col, "", other_center, drone_p.direction_to(other_center))
						_spawn_beam(drone_p, other_center, col, 1.4, 0.22)
				"firefly_lantern":
					triggered = true
					var ff_p := origin + Vector2(0.0, -14.0)
					_proc_gem_hit(d, roundi(base_power * 0.24), weapon_id, gems, col, "", flash, ff_p.direction_to(flash))
					_spawn_beam(ff_p, flash, col, 1.2, 0.24)
					if gap <= 120.0:
						_proc_gem_hit(other, roundi(base_power * 0.22), weapon_id, gems, col, "", other_center, ff_p.direction_to(other_center))
						_spawn_beam(ff_p, other_center, col, 1.2, 0.24)
				"meteor_garnet":
					triggered = true
					var sky_p := source + Vector2(22.0, -86.0)
					_spawn_beam(sky_p, source, col, 3.0, 0.32)
					_spawn_ring(source, col, 38.0, 0.32)
					_proc_gem_hit(d, roundi(base_power * 0.72), weapon_id, gems, col, "陨星", source, Vector2.DOWN)
					if gap <= 64.0:
						_proc_gem_hit(other, roundi(base_power * 0.45), weapon_id, gems, col, "", other_center, source.direction_to(other_center))
				"holo_decoy":
					triggered = true
					_proc_gem_hit(d, roundi(base_power * 0.25), weapon_id, gems, col, "", flash, axis)
					_spawn_beam(origin + Vector2(0.0, -14.0), flash, col, 1.3, 0.22)
				"blast_dynamite":
					triggered = true
					_spawn_ring(flash, col, 34.0, 0.28)
					_proc_gem_hit(d, roundi(base_power * 0.30), weapon_id, gems, col, "爆破", flash, axis)
				"vine", "aegis_shield", "aqua_pearl", "fuel_amber", "heal_spore":
					# Practice-safe visual cue only (never alters real HP/oxygen/fuel)
					triggered = true
					_spawn_ring(origin, col, 18.0, 0.26)
				_:
					pass
		if triggered:
			_mark_gem_triggered(d, gid)
			if not rays.is_empty():
				_mark_gem_triggered(other, gid)
			_flares.append({
				"id": gid,
				"first": str(gems.front()),
				"a": flash,
				"axis": axis,
				"rays": rays,
				"color": col,
				"age": 0.0,
				"ttl": 0.34,
			})


func _proc_gem_hit(d: Dictionary, raw: int, weapon_id: String, gems: Array,
		col: Color, tag: String, at: Vector2, axis: Vector2) -> void:
	var dmg := _effective_damage(d, maxi(1, raw), weapon_id, gems)
	_record_damage(d, dmg, false, false)
	d.flash_t = maxf(float(d.flash_t), 0.08)
	d.tilt_vel = float(d.tilt_vel) + (-1.0 if axis.x < 0.0 else 1.0) * (1.8 if str(d.id) == "heavy" else 2.6)
	var label := ("%s -%d" % [tag, dmg]) if not tag.is_empty() else ("-%d" % dmg)
	_spawn_float(at + Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-16.0, -4.0)), label, col, 17, false)


func _spawn_ring(pos: Vector2, col: Color, radius: float, ttl: float) -> void:
	_rings.append({"p": pos, "color": col, "r": radius, "age": 0.0, "ttl": ttl})


func _spawn_beam(a: Vector2, b: Vector2, col: Color, width: float, ttl: float, jagged := false) -> void:
	_beams.append({"a": a, "b": b, "color": col, "w": width, "jagged": jagged, "age": 0.0, "ttl": ttl})


func _spawn_status_particles(d: Dictionary, sk: String, count: int) -> void:
	var c := _dummy_center(d)
	var col: Color = STATUS_META.get(sk, {}).get("color", Color.WHITE)
	for _i in count:
		var off := Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-12.0, 10.0))
		var v := Vector2(_rng.randf_range(-12.0, 12.0), -_rng.randf_range(12.0, 28.0))
		var g := -6.0
		if sk == "frost":
			v = Vector2(_rng.randf_range(-14.0, 14.0), _rng.randf_range(-6.0, 8.0))
			g = 24.0
		elif sk == "shock":
			v = Vector2(_rng.randf_range(-26.0, 26.0), _rng.randf_range(-26.0, 26.0))
			g = 0.0
		_particles.append({
			"p": c + off,
			"v": v,
			"g": g,
			"size": _rng.randf_range(1.1, 2.0),
			"color": col,
			"kind": sk,
			"age": 0.0,
			"life": _rng.randf_range(0.25, 0.50),
			"rot": _rng.randf_range(0.0, TAU),
			"vrot": _rng.randf_range(-8.0, 8.0),
		})


func _spawn_float(logical_pos: Vector2, text: String, col: Color, size: int, crit: bool) -> void:
	var sx := logical_pos.x * 3.0
	var sy := logical_pos.y * 3.0
	for _pass in 5:
		var bumped := false
		for prev in _floats:
			if float(prev.age) < 0.22 and absf(float(prev.x) - sx) < 92.0 and absf(float(prev.y) - sy) < 22.0:
				sy -= 24.0
				bumped = true
		if not bumped:
			break
	_floats.append({
		"x": sx,
		"y": sy,
		"vx": _rng.randf_range(-16.0, 16.0),
		"vy": -84.0 if crit else -60.0,
		"text": text,
		"color": col,
		"size": size,
		"crit": crit,
		"age": 0.0,
		"life": 1.05 if crit else 0.85,
	})
	if _floats.size() > 36:
		_floats.pop_front()


func draw_dummies(c: CanvasItem, dusk: float, anim_t: float) -> void:
	for idx in dummies.size():
		var d: Dictionary = dummies[idx]
		var sx := float(d.sx)
		var base := Vector2(sx, PAD_Y)
		var h := float(d.height)
		var is_heavy := str(d.id) == "heavy"
		var tex: Texture2D = DUMMY_HEAVY if is_heavy else DUMMY_LIGHT

		# Grounded contact shadow directly beneath bolted floor base plate
		c.draw_set_transform(Vector2(sx, PAD_Y + 0.5), 0.0, Vector2(1.0, 0.24))
		c.draw_circle(Vector2.ZERO, 12.0 if is_heavy else 10.2, Color("070c187c"), true, -1, true)
		c.draw_circle(Vector2.ZERO, 7.6 if is_heavy else 6.4, Color("040710aa"), true, -1, true)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)

		# Subtle warm furnace glow emanating from Heavy Iron Dummy's chest core & visor
		if is_heavy:
			var pulse := 0.72 + 0.28 * sin(anim_t * 3.4)
			var core_p := base + Vector2(sin(float(d.tilt)) * (h * 0.45) + 2.0, -h * 0.46)
			c.draw_texture_rect(SOFT_GLOW, Rect2(core_p - Vector2(13.0, 13.0), Vector2(26.0, 26.0)), false, Color("ff8c38", (0.20 + 0.24 * dusk) * pulse))

		# Spring-damper tilt + squash-and-stretch anchored firmly at bolted floor plate!
		var sq := float(d.squash)
		var sc := Vector2(1.0 + sq * 0.52, 1.0 - sq * 0.36)
		var tint := Color.WHITE
		if d.statuses.has("frost"):
			tint = tint.lerp(Color("a4ecff"), 0.38)
		elif d.statuses.has("poison"):
			tint = tint.lerp(Color("9eff88"), 0.32)
		elif d.statuses.has("burn"):
			tint = tint.lerp(Color("ffaa68"), 0.30)
		elif d.statuses.has("curse"):
			tint = tint.lerp(Color("cca0ff"), 0.35)
		if float(d.flash_t) > 0.0:
			var fl := clampf(float(d.flash_t) / 0.12, 0.0, 1.0)
			tint = Color(
				lerpf(tint.r, 2.35, fl),
				lerpf(tint.g, 2.25, fl),
				lerpf(tint.b, 2.05, fl),
				1.0
			)

		c.draw_set_transform(base, float(d.tilt), sc)
		if tex != null:
			var w := h * (float(tex.get_width()) / maxf(1.0, float(tex.get_height())))
			c.draw_texture_rect(tex, Rect2(-w * 0.5, -h + 1.0, w, h), false, tint)
		else:
			# Safe geometric fallback if texture ever missing
			c.draw_rect(Rect2(-8.0, -h, 16.0, h), Color("7a5838") * tint)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)

		# Live elemental status visual aura right on the dummy
		var center := _dummy_center(d) + Vector2(sin(float(d.tilt)) * (h * 0.45), 0.0)
		if d.statuses.has("shock"):
			for k in 2:
				var a0 := anim_t * 14.0 + float(k) * PI
				var p0 := center + Vector2(cos(a0) * 8.0, sin(a0) * 10.0)
				var p1 := center + Vector2(cos(a0 + 1.1) * 9.0, sin(a0 + 1.1) * 11.0)
				var mid := (p0 + p1) * 0.5 + Vector2(sin(anim_t * 32.0 + float(k)) * 3.0, -2.0)
				c.draw_polyline(PackedVector2Array([p0, mid, p1]), Color("ffd85a", 0.85), 1.3, true)
				c.draw_polyline(PackedVector2Array([p0, mid, p1]), Color("ffffff", 0.90), 0.6, true)
		if d.statuses.has("frost"):
			for k in 3:
				var ang := float(k) * TAU / 3.0 + anim_t * 0.8
				var tip := center + Vector2(cos(ang) * 9.0, sin(ang) * 11.0)
				c.draw_circle(tip, 1.3, Color("baf6ff", 0.82))
		if d.statuses.has("burn"):
			c.draw_texture_rect(SOFT_GLOW, Rect2(center - Vector2(14.0, 14.0), Vector2(28.0, 28.0)), false, Color("ff6e2b", 0.26 + 0.10 * sin(anim_t * 12.0)))


func draw_vfx(c: CanvasItem) -> void:
	# 1. Weapon salvo beams, crescent slash, pellets, lance rail, chain lightning
	for fx in _salvos:
		WeaponFx.draw(c, Vector2.ZERO, fx)
	# 2. Custom gem synergy beams (meteor, prism refraction, drone bolts, shock chains)
	for bm in _beams:
		var u := clampf(float(bm.age) / maxf(0.01, float(bm.ttl)), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.25, 1.0, u)
		var col: Color = bm.color
		var a: Vector2 = bm.a
		var b: Vector2 = bm.b
		var w := float(bm.w)
		if bool(bm.jagged):
			var pts := PackedVector2Array([a])
			var normal := a.direction_to(b).orthogonal()
			for k in range(1, 6):
				var q := float(k) / 6.0
				var j := sin(float(k) * 9.7 + floorf(u * 10.0) * 2.3) * 4.0 * sin(q * PI)
				pts.append(a.lerp(b, q) + normal * j)
			pts.append(b)
			c.draw_polyline(pts, Color(col, fade * 0.45), w * 2.4, true)
			c.draw_polyline(pts, Color(col, fade * 0.95), w, true)
			c.draw_polyline(pts, Color("fffee8", fade), w * 0.45, true)
		else:
			c.draw_line(a, b, Color(col, fade * 0.38), w * 2.6, true)
			c.draw_line(a, b, Color(col, fade * 0.92), w, true)
			c.draw_line(a, b, Color("fffee8", fade), w * 0.48, true)
	# 3. Authentic 64-Gem elemental & spell-chain flares
	for fl in _flares:
		GemFlare.new().paint(c, Vector2.ZERO, fl)
	# 4. ImpactArt hit bursts
	for imp in _impacts:
		ImpactArt.draw(c, Vector2.ZERO, imp)
	# 5. Expanding explosion / nova / aura rings
	for rg in _rings:
		var u := clampf(float(rg.age) / maxf(0.01, float(rg.ttl)), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.15, 1.0, u)
		var rad := lerpf(4.0, float(rg.r), 1.0 - pow(1.0 - u, 2.5))
		var col: Color = rg.color
		c.draw_arc(rg.p, rad, 0.0, TAU, 28, Color(col, fade * 0.82), 1.8 * fade + 0.5, true)
		c.draw_arc(rg.p, rad * 0.82, 0.0, TAU, 24, Color("fffbe8", fade * 0.55), 0.8, true)
	# 6. Wood splinters, brass sparks, elemental embers & chimney steam
	for pt in _particles:
		var u := clampf(float(pt.age) / maxf(0.01, float(pt.life)), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.35, 1.0, u)
		var col := Color(pt.color, fade)
		var p: Vector2 = pt.p
		var sz := float(pt.size)
		if pt.kind == "wood":
			var dvec := Vector2.from_angle(float(pt.rot)) * sz
			c.draw_line(p - dvec, p + dvec, Color("26170e", fade * 0.85), 1.5, true)
			c.draw_line(p - dvec * 0.85, p + dvec * 0.85, col, 0.95, true)
		elif pt.kind == "spark":
			var v: Vector2 = pt.v
			var tail := p - v.normalized() * minf(5.5, v.length() * 0.065)
			c.draw_line(tail, p, col, 1.25, true)
			c.draw_circle(p, 0.85, Color("fffdf0", fade))
		elif pt.kind == "smoke":
			c.draw_circle(p, sz * (1.0 + u * 1.4), Color(col.r, col.g, col.b, fade * 0.34))
		else:
			c.draw_circle(p, sz * (1.0 - u * 0.35), col)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func draw_hud_overlay(layer: Control, surf: Dictionary, jump_y: float, _anim_t: float) -> void:
	# 1. Auto-fading staggered parchment DPS & Hit micro-readouts above actively attacked dummies
	var a0 := _readout_alpha(dummies[0])
	var a1 := _readout_alpha(dummies[1])
	var both_active := a0 > 0.03 and a1 > 0.03
	var d0_rect := Rect2()
	for idx in dummies.size():
		var d: Dictionary = dummies[idx]
		var alpha := a0 if idx == 0 else a1
		if alpha <= 0.02:
			continue
		var screen_x := float(d.sx) * 3.0
		var dummy_top_y := (PAD_Y - float(d.height)) * 3.0
		var card_cx := screen_x
		var card_y := dummy_top_y - 108.0
		if both_active:
			# Stagger cleanly so both DPS micro-readouts NEVER overlap horizontally or vertically!
			if idx == 0:
				card_cx = screen_x + 4.0
				card_y = dummy_top_y - 116.0
			else:
				card_cx = screen_x - 32.0
				card_y = dummy_top_y - 186.0
		var drawn := _draw_dps_card(layer, d, Vector2(card_cx, card_y), Vector2(screen_x, dummy_top_y - 6.0), alpha)
		if idx == 0:
			d0_rect = drawn

	# 2. Brief crisp weapon-swap badge floating cleanly above Chef when pressing Q (never overlaps DPS card!)
	if swap_badge_t > 0.0 and not swap_badge_id.is_empty():
		var a := clampf(swap_badge_t * 2.2, 0.0, 1.0)
		var chef_screen_x := _wx_to_sx(float(surf.get("player_x", 0.0))) * 3.0
		var chef_top_y := (PAD_Y - jump_y - 40.0) * 3.0
		var wlabel: String = L10n.t(str(Arsenal.LABELS.get(swap_badge_id, swap_badge_id)))
		var txt := L10n.t("主手 · ") + wlabel
		var tw := UI.FONT.get_string_size(txt, 0, -1, 16).x
		var bw := clampf(tw + 52.0, 138.0, 240.0)
		var bh := 32.0
		var bx := clampf(chef_screen_x - bw * 0.5, 18.0, 1422.0 - bw)
		var by := chef_top_y - bh - 4.0
		var badge_rect := Rect2(bx, by, bw, bh)
		if d0_rect.size.x > 0.0 and badge_rect.grow(8.0).intersects(d0_rect):
			bx = clampf(d0_rect.end.x + 12.0, 18.0, 1422.0 - bw)
		var st := UI.box(Color(0.97, 0.92, 0.81, 0.95 * a), Color(0.55, 0.36, 0.18, 0.92 * a), 9, 2)
		layer.draw_style_box(st, Rect2(bx, by, bw, bh))
		if a > 0.22:
			Cast.item(layer, Vector2(bx + 20.0, by + bh * 0.5), swap_badge_id, 1.75, Color(1.0, 1.0, 1.0, a))
		layer.draw_string(UI.FONT, Vector2(bx + 36.0, by + 22.0), txt, HORIZONTAL_ALIGNMENT_LEFT, bw - 44.0, 16, Color(0.18, 0.11, 0.05, a))

	# 3. Native 1440x810 HD floating damage numbers & elemental tags (drawn on top for crisp readability!)
	for fl in _floats:
		var u := clampf(float(fl.age) / maxf(0.01, float(fl.life)), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.55, 1.0, u)
		var pop := 1.0 + (0.28 if bool(fl.crit) else 0.14) * (1.0 - smoothstep(0.0, 0.18, u))
		var fs := roundi(float(fl.size) * pop)
		var col := Color(fl.color, fade)
		var txt := L10n.t(str(fl.text))
		var tw := UI.FONT.get_string_size(txt, 0, -1, fs).x
		var pos := Vector2(float(fl.x) - tw * 0.5, float(fl.y)).round()
		layer.draw_string_outline(UI.FONT, pos + Vector2(0.0, 1.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5 if bool(fl.crit) else 4, Color(0.10, 0.06, 0.03, 0.92 * fade))
		layer.draw_string(UI.FONT, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _draw_dps_card(layer: Control, d: Dictionary, center: Vector2, anchor: Vector2, alpha: float) -> Rect2:
	var header := L10n.t("%s · %d%%甲") % [L10n.t(str(d.label)), roundi(float(d.armor) * 100.0)]
	var metrics := L10n.t("单发 %d | DPS %d | 总计 %d") % [int(d.last_dmg), roundi(float(d.dps)), int(d.total_dmg)]
	var gems: Array = d.triggered_gems
	var gem_w := (float(gems.size()) * 19.0 + 6.0) if not gems.is_empty() else 0.0
	var hw := UI.FONT.get_string_size(header, 0, -1, 13).x + gem_w + 26.0
	var mw := UI.FONT.get_string_size(metrics, 0, -1, 14).x + 26.0
	var bw := clampf(maxf(hw, mw), 206.0, 316.0)
	var bh := 48.0
	var bx := clampf(center.x - bw * 0.5, 16.0, 1424.0 - bw)
	var by := clampf(center.y - bh * 0.5, 164.0, 500.0)
	var rect := Rect2(bx, by, bw, bh)

	# Delicate brass lead line connecting staggered card to its dummy
	var lead_start := Vector2(clampf(anchor.x, bx + 18.0, bx + bw - 18.0), by + bh)
	layer.draw_line(lead_start, anchor, Color(0.84, 0.65, 0.36, 0.65 * alpha), 1.6, true)
	layer.draw_circle(anchor, 2.8, Color(0.95, 0.80, 0.48, 0.82 * alpha))

	# Warm parchment micro-plate matching Camp UI
	var bg := Color(0.97, 0.93, 0.83, 0.94 * alpha)
	var rim := Color(0.46, 0.30, 0.16, 0.92 * alpha) if str(d.id) == "light" else Color(0.68, 0.44, 0.18, 0.95 * alpha)
	var st := UI.box(bg, rim, 8, 2)
	layer.draw_style_box(st, rect)
	layer.draw_line(Vector2(bx + 8.0, by + 2.0), Vector2(bx + bw - 8.0, by + 2.0), Color(1.0, 0.99, 0.94, 0.72 * alpha), 1.2)

	# Row 1: Dummy armor badge + triggered gem icons
	var title_col := Color(0.58, 0.31, 0.08, alpha) if str(d.id) == "heavy" else Color(0.14, 0.40, 0.35, alpha)
	layer.draw_string(UI.FONT, Vector2(bx + 11.0, by + 18.0), header, HORIZONTAL_ALIGNMENT_LEFT, bw - 22.0, 13, title_col)
	if not gems.is_empty():
		var gx := bx + bw - 14.0
		for i in range(gems.size() - 1, -1, -1):
			var gid := str(gems[i])
			var gtex := Gems.texture(gid)
			if gtex != null:
				layer.draw_texture_rect(gtex, Rect2(gx - 8.0, by + 4.5, 16.0, 16.0), false, Color(1.0, 1.0, 1.0, alpha))
			else:
				layer.draw_circle(Vector2(gx, by + 12.5), 5.5, Color(Gems.tint(gid), alpha))
			gx -= 19.0

	# Row 2: Live single-hit / DPS / cumulative metrics
	var m_fs := L10n.fit(UI.FONT, metrics, bw - 20.0, 14)
	layer.draw_string(UI.FONT, Vector2(bx + 11.0, by + 39.0), metrics, HORIZONTAL_ALIGNMENT_LEFT, bw - 20.0, m_fs, Color(0.17, 0.11, 0.06, alpha))
	return rect
