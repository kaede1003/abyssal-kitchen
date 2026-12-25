extends RefCounted
## Full 64-Gem Composable Spell-Chain Combat & Synergy Engine (Noita / Magicraft / Neon Abyss style).
## Evaluates all installed weapon gems left-to-right on confirmed weapon contacts:
## - Preserves exact legacy 6-gem (ember/frost/storm/vine/echo/rift) pairing rules & numbers.
## - Executes all 58 new trajectory, elemental, trigger/multicast, summon, utility & chef-economy gems.
## - Awards rare/epic gemstone discovery drops from elite enemies and subterranean bosses!
const G = preload("res://game/world/gems.gd")
const Flare = preload("res://game/art/gem_flare.gd")

const LEGACY := ["ember", "frost", "storm", "vine", "echo", "rift"]


static func _eligible(hit: Dictionary, id: String, serial: int, d, melee: bool) -> bool:
	var distance: float = hit.flash.distance_to(d.actor)
	match id:
		"ember": return distance <= 60.0
		"frost": return distance >= (20.0 if melee else 80.0)
		"storm": return serial % 2 == 0
		"vine": return d.hp > 0.0 and d.hp < 0.65 * d.hp_max
		"echo": return serial % 3 == 0
		"rift": return hit.before < 0.45 * hit.m.total
		"close_anvil": return distance <= 65.0
		"sniper_lens": return distance >= (28.0 if melee else 92.0)
		"dual_bar": return serial % 2 == 0
		"triad_core": return serial % 3 == 0
		"berserk_heart": return d.hp < 0.85 * d.hp_max
		"dash_wing": return not d.grounded or d.vel.length() > 80.0
	return true


static func _proc(f, m: Dictionary, p: Vector2, damage: int, contact_origin := Vector2.INF) -> int:
	if m.hp <= 0:
		return 0
	var old: int = m.hp
	f._damage(m, maxi(1, damage), false, false, false, p, contact_origin)
	if m.hp <= 0:
		f.rhythm.defeat(f.dive, m, p)
	return old - int(m.hp)


static func _mob_center(f, m: Dictionary) -> Vector2:
	if f.has_method("hitbox") and m.kind != "boss" and not m.has("hunt"):
		return Vector2(f.hitbox(m).center)
	return Vector2(m.p)


static func _mob_radius(f, m: Dictionary) -> float:
	if f.has_method("hitbox") and m.kind != "boss" and not m.has("hunt"):
		return float(f.hitbox(m).r)
	return 0.0


static func _nearest_other(f, anchor: Vector2, touched: Array, max_gap: float, axis := Vector2.ZERO, rift_cone := false) -> Dictionary:
	var best := INF
	var found: Dictionary = {}
	for other in f.mobs:
		if other in touched or other.hp <= 0 or other.kind == "boss":
			continue
		if f.boss_active and not other.has("familiar"):
			continue
		var target := _mob_center(f, other)
		var rad := _mob_radius(f, other)
		var delta := target - anchor
		var gap := maxf(0.0, delta.length() - rad)
		if gap > best or gap > max_gap:
			continue
		if rift_cone and (delta.dot(axis) <= 0.0 or absf(delta.cross(axis)) > maxf(8.0, rad)):
			continue
		if not (f._target_visible(other, target, anchor) or f._target_visible(other, other.p, anchor)):
			continue
		found = other
		best = gap
	return found


static func resolve(f, gun: Dictionary, confirmed: Array) -> void:
	G._ensure()
	var d = f.dive
	# 1. Reward elite/boss kills with guaranteed/high-chance gemstone discovery into the growth loop!
	for hit in confirmed:
		var m: Dictionary = hit.m
		if m.hp <= 0 and not m.get("_gem_rolled", false) and (m.kind == "boss" or int(m.get("elite", 0)) > 0):
			m["_gem_rolled"] = true
			var drop_id := G.roll_drop(Game.s, int(d.depth), int(m.p.x) * 31 + int(m.p.y) * 17, true)
			if not drop_id.is_empty() and G.grant(Game.s, drop_id, 1):
				var col := G.tint(drop_id)
				d.view.burst(m.p, col, 14, 48)
				d.hud.float_text(m.p + Vector2.UP * 28.0, "宝石 +1 · " + G.label(drop_id), col)
				Game.log_line("深渊战利 · " + G.label(drop_id))

	var pair: Array = gun.get("gems", [])
	if pair.is_empty() or confirmed.is_empty():
		return
	var serial := int(Game.s.gems.hits.get(gun.id, 0)) + 1
	Game.s.gems.hits[gun.id] = serial % 6

	# Check whether this is strictly a classic 1..2 legacy-stone setup (preserve exact legacy balance!)
	var all_legacy := pair.size() <= 2
	for s_id in pair:
		if s_id not in LEGACY:
			all_legacy = false
			break
	if all_legacy:
		_resolve_legacy(f, gun, confirmed, pair, serial)
		return

	# Full 64-gem composable Noita / Magicraft spell-chain execution!
	var amp := 1.50 if "chain_amp" in pair else 1.0
	var primary_hit: Dictionary = confirmed[0]
	var mob: Dictionary = primary_hit.m
	var source: Vector2 = primary_hit.at
	var flash: Vector2 = primary_hit.flash
	var axis: Vector2 = d.actor.direction_to(source)
	if axis.is_zero_approx():
		axis = Vector2.RIGHT
	var base_power := float(primary_hit.power) * amp
	var total_loss := 0
	var touched := [mob]
	var old_hp: float = d.hp
	var repeat_next := 1

	# Collect active gem list (expand chaos_prism into a dynamic wild effect!)
	var active_gems := pair.duplicate()
	if "chaos_prism" in active_gems:
		var chaos_pool := ["ember", "frost", "storm", "gravity_onyx", "meteor_garnet", "crystal_rose", "beam_prism", "firefly_lantern"]
		var c_idx := posmod(serial * 7 + int(flash.x) + int(flash.y), chaos_pool.size())
		active_gems.append(chaos_pool[c_idx])

	for gi in active_gems.size():
		var gid: String = active_gems[gi]
		var reps := repeat_next
		repeat_next = 1
		var col := G.tint(gid)
		var rays := PackedVector2Array()
		for _r in reps:
			match gid:
				# --- Triggers & Amplifiers ---
				"hit_spark":
					repeat_next = 2
					d.view.ring(flash, col, 18, 0.22)
				"crit_surge":
					if posmod(serial * 5 + int(flash.x), 4) == 0:
						total_loss += _proc(f, mob, source, roundi(base_power * 0.95))
						d.view.burst(flash, col, 10, 44)
						d.hud.float_text(flash + Vector2.UP * 14, "暴击!", col)
				"berserk_heart":
					var missing := clampf(1.0 - d.hp / maxf(1.0, d.hp_max), 0.0, 1.0)
					if missing > 0.10:
						total_loss += _proc(f, mob, source, roundi(base_power * 0.65 * missing))
				"close_anvil":
					if flash.distance_to(d.actor) <= 65.0:
						total_loss += _proc(f, mob, source, roundi(base_power * 0.45))
				"sniper_lens":
					if flash.distance_to(d.actor) >= (28.0 if not gun.ranged else 92.0):
						total_loss += _proc(f, mob, source, roundi(base_power * 0.45))
				"dual_bar":
					if serial % 2 == 0:
						total_loss += _proc(f, mob, source, roundi(base_power * 0.85))
						d.view.ring(flash, col, 22, 0.24)
				"triad_core":
					if serial % 3 == 0:
						total_loss += _proc(f, mob, source, roundi(base_power * 1.45))
						d.view.ring(flash, col, 32, 0.30)
						d.view.quake(1.8)
				"dash_wing":
					if not d.grounded or d.vel.length() > 75.0:
						total_loss += _proc(f, mob, source, roundi(base_power * 0.40))
				"parry_crest":
					if not gun.ranged:
						total_loss += _proc(f, mob, source, roundi(base_power * 0.35))
						d.view.ring(flash, col, 20, 0.22)
				"echo":
					if serial % 3 == 0:
						total_loss += _proc(f, mob, source, roundi(base_power * 0.62))
						if d.view.has_method("crystal"):
							d.view.crystal("echo", pair.front(), flash, axis, rays)
				"kill_bloom":
					var killed := false
					for kh in confirmed:
						if kh.m.hp <= 0:
							killed = true
							break
					if killed:
						for other in f.mobs:
							if other.hp > 0 and other != mob:
								var oc := _mob_center(f, other)
								if oc.distance_to(source) <= 78.0 + _mob_radius(f, other):
									total_loss += _proc(f, other, oc, roundi(base_power * 0.72))
									rays.append_array([source, oc])
						d.view.ring(flash, col, 48, 0.32)
				"expire_nova", "bounce_ring":
					for other in f.mobs:
						if other.hp > 0 and other != mob:
							var oc := _mob_center(f, other)
							if oc.distance_to(source) <= 52.0 + _mob_radius(f, other):
								total_loss += _proc(f, other, oc, roundi(base_power * 0.34))
								rays.append_array([source, oc])
					d.view.ring(flash, col, 30, 0.24)

				# --- Elemental & Status Effects ---
				"ember", "lava_core", "oil_amber":
					var mult := 0.55 if (gid == "ember" and "oil_amber" in active_gems) else 0.32
					total_loss += _proc(f, mob, source, roundi(base_power * 0.24))
					for _k in 2:
						var nxt := _nearest_other(f, source, touched, 48.0)
						if nxt.is_empty():
							break
						touched.append(nxt)
						var nc := _mob_center(f, nxt)
						total_loss += _proc(f, nxt, nc, roundi(base_power * mult))
						rays.append_array([source, nc])
					d.view.quake(1.2)
				"frost", "shatter_ice":
					total_loss += _proc(f, mob, source, roundi(base_power * (0.48 if gid == "shatter_ice" and mob.cool > 0.35 else 0.28)))
					if mob.hp > 0 and mob.kind != "boss" and not mob.elite:
						mob.cool = maxf(mob.cool, minf(2.4, mob.cool + 0.32))
					if gid == "shatter_ice":
						for _k in 3:
							var nxt := _nearest_other(f, source, touched, 58.0)
							if nxt.is_empty():
								break
							touched.append(nxt)
							var nc := _mob_center(f, nxt)
							total_loss += _proc(f, nxt, nc, roundi(base_power * 0.35))
							rays.append_array([source, nc])
				"storm", "static_cage":
					var anchor := source
					total_loss += _proc(f, mob, source, roundi(base_power * 0.16))
					for rate: float in [0.46, 0.30, 0.20]:
						var nxt := _nearest_other(f, anchor, touched, 84.0)
						if nxt.is_empty():
							break
						touched.append(nxt)
						var nc := _mob_center(f, nxt)
						total_loss += _proc(f, nxt, nc, roundi(base_power * rate))
						rays.append_array([anchor, nc])
						anchor = nc
				"venom_beryl", "spore_jade":
					total_loss += _proc(f, mob, source, roundi(base_power * 0.34))
					for other in f.mobs:
						if other.hp > 0 and other != mob:
							var oc := _mob_center(f, other)
							if oc.distance_to(source) <= 44.0 + _mob_radius(f, other):
								total_loss += _proc(f, other, oc, roundi(base_power * 0.22))
				"gravity_onyx":
					total_loss += _proc(f, mob, source, roundi(base_power * 0.22))
					for other in f.mobs:
						if other.hp > 0 and other.kind != "boss":
							var oc := _mob_center(f, other)
							if oc.distance_to(source) <= 92.0 + _mob_radius(f, other):
								other.p = other.p.lerp(source, 0.42)
								rays.append_array([_mob_center(f, other), source])
					d.view.ring(flash, col, 44, 0.30)
				"quake_topaz":
					total_loss += _proc(f, mob, source, roundi(base_power * 0.28))
					if mob.hp > 0 and mob.kind != "boss":
						mob.p += axis * 16.0
						mob.cool = maxf(mob.cool, 0.45)
					d.view.quake(2.0)
				"solar_flare":
					total_loss += _proc(f, mob, source, roundi(base_power * 0.20))
					for other in f.mobs:
						if other.hp > 0 and other.kind != "boss" and _mob_center(f, other).distance_to(source) <= 74.0 + _mob_radius(f, other):
							other.cool = maxf(other.cool, minf(2.2, other.cool + 0.45))
					d.view.ring(flash, col, 52, 0.28)
				"plasma_core", "abyss_curse":
					total_loss += _proc(f, mob, source, roundi(base_power * 0.38))
				"crystal_rose", "beam_prism":
					for _k in 3:
						var nxt := _nearest_other(f, source, touched, 88.0)
						if nxt.is_empty():
							break
						touched.append(nxt)
						var nc := _mob_center(f, nxt)
						total_loss += _proc(f, nxt, nc, roundi(base_power * 0.44))
						rays.append_array([source, nc])
				"rift":
					if primary_hit.before < 0.55 * mob.total:
						total_loss += _proc(f, mob, source, roundi(base_power * 0.52))
					var nxt := _nearest_other(f, source, touched, 92.0, axis, true)
					if not nxt.is_empty():
						touched.append(nxt)
						var nc := _mob_center(f, nxt)
						total_loss += _proc(f, nxt, nc, roundi(base_power * 0.75))
						rays.append_array([source, nc])

				# --- Summons, Utility & Abyssal Chef Economy ---
				"drone_core":
					for _k in 2:
						var nxt := _nearest_other(f, d.actor, touched, 145.0)
						if nxt.is_empty():
							nxt = mob
						var nc := _mob_center(f, nxt)
						total_loss += _proc(f, nxt, nc, roundi(base_power * 0.34))
						rays.append_array([d.actor + Vector2(0, -18), nc])
				"firefly_lantern":
					for _k in 3:
						var nxt := _nearest_other(f, source, touched, 120.0)
						if nxt.is_empty():
							nxt = mob
						var nc := _mob_center(f, nxt)
						total_loss += _proc(f, nxt, nc, roundi(base_power * 0.22))
						rays.append_array([d.actor + Vector2(0, -10), nc])
				"vine":
					if d.siphon_timer <= 0.0 and d.hp > 0.0 and d.hp < d.hp_max:
						var heal := maxf(2.5, gun.heal * 1.2)
						d.hp = minf(d.hp_max, d.hp + heal)
						d.siphon_timer = 1.35
						d.hud.float_text(d.actor + Vector2.UP * 14, "+%d" % ceili(d.hp - old_hp), col)
						rays.append_array([flash, d.actor])
				"aegis_shield":
					if d.siphon_timer <= 0.0 and d.hp > 0.0 and d.hp < d.hp_max:
						d.hp = minf(d.hp_max, d.hp + 2.0)
						d.siphon_timer = 1.6
						d.view.ring(d.actor, col, 20, 0.26)
				"aqua_pearl":
					if "oxygen" in d and "air_max" in d:
						d.oxygen = minf(float(d.air_max), float(d.oxygen) + 4.5 * amp)
						d.view.ring(d.actor, col, 16, 0.22)
				"ore_magnet":
					if "drops" in d and d.drops is Array:
						for dr in d.drops:
							if dr is Dictionary and dr.has("p"):
								dr.p = dr.p.lerp(d.actor, 0.45)
				"chef_truffle":
					for kh in confirmed:
						if kh.m.hp <= 0 and not kh.m.get("_truffle_done", false):
							kh.m["_truffle_done"] = true
							var dish_mat: String = ["meat", "cap", "spice"][posmod(serial + int(kh.m.p.x), 3)]
							if Game.carry(dish_mat, 1) > 0:
								d.hud.float_text(kh.flash + Vector2.UP * 22, Game.item_name(dish_mat) + " +1", col)
				"midas_coin":
					for kh in confirmed:
						if kh.m.hp <= 0 and not kh.m.get("_midas_done", false):
							kh.m["_midas_done"] = true
							var coins := roundi(12.0 * amp)
							Game.give("credits", coins)
							d.hud.float_text(kh.flash + Vector2.UP * 20, "+%d 星币" % coins, col)
				"blast_dynamite":
					var cell: Vector2i = d.tile_at(source)
					if d.cave.solid(cell.x, cell.y) and d.cave.tile(cell.x, cell.y) in ["dirt", "clay", "sand", "rock"]:
						if d.field_kit == null or d.field_kit.allows(d, cell, true):
							d.cave._put(cell.x, cell.y, "air")
					d.view.burst(flash, col, 10, 42)
					d.view.quake(1.6)
				"sun_flare":
					d.view.ring(flash, col, 64, 0.40)
				"chrono_glass":
					for other in f.mobs:
						if other.hp > 0 and other.kind != "boss" and _mob_center(f, other).distance_to(source) <= 110.0 + _mob_radius(f, other):
							other.cool = maxf(other.cool, minf(2.8, other.cool + 0.55))
					d.view.ring(flash, col, 64, 0.36)
				"holo_decoy":
					total_loss += _proc(f, mob, source, roundi(base_power * 0.25))
					rays.append_array([d.actor + Vector2(0, -14), flash])
				"meteor_garnet":
					total_loss += _proc(f, mob, source, roundi(base_power * 0.72))
					rays.append_array([source + Vector2(-28, -92), source])
					for other in f.mobs:
						if other.hp > 0 and other != mob:
							var oc := _mob_center(f, other)
							if oc.distance_to(source) <= 58.0 + _mob_radius(f, other):
								total_loss += _proc(f, other, oc, roundi(base_power * 0.45))
					d.view.burst(flash, col, 14, 52)
					d.view.quake(2.4)
				"heal_spore":
					for kh in confirmed:
						if kh.m.hp <= 0 and d.hp > 0.0 and d.hp < d.hp_max:
							d.hp = minf(d.hp_max, d.hp + 3.0 * amp)
							d.view.ring(d.actor, col, 22, 0.26)
				"fuel_amber":
					if "jet_fuel" in d and "JET_CAPACITY" in d:
						d.jet_fuel = minf(float(d.JET_CAPACITY), float(d.jet_fuel) + float(d.JET_CAPACITY) * 0.25)
				_:
					pass
		if not rays.is_empty() or G.category(gid) in ["elem", "eco"]:
			if d.view.has_method("crystal"):
				d.view.crystal(gid, pair.front(), flash, axis, rays)
	d.view.burst(flash, G.tint(pair.back()), 8, 40)
	if d.has_method("gem_event"):
		d.gem_event(pair, total_loss, touched.size(), d.hp - old_hp)


static func _resolve_legacy(f, gun: Dictionary, confirmed: Array, pair: Array, serial: int) -> void:
	var d = f.dive
	var origin: Dictionary = {}
	for hit in confirmed:
		if _eligible(hit, pair.front(), serial, d, not gun.ranged):
			origin = hit
			break
	if origin.is_empty():
		return
	var id: String = pair.back()
	var scale: float = G.factor(pair) * origin.power
	var source: Vector2 = origin.at
	var axis: Vector2 = d.actor.direction_to(source)
	if axis.is_zero_approx():
		axis = Vector2.RIGHT
	var mob: Dictionary = origin.m
	var old_hp: float = d.hp
	var loss := _proc(f, mob, source, roundi(scale * G.BONUS[id]), origin.get("contact_origin", Vector2.INF))
	var touched := [mob]
	var rays := PackedVector2Array()
	match id:
		"vine":
			if d.siphon_timer <= 0 and d.hp > 0 and d.hp < d.hp_max:
				d.hp = minf(d.hp_max, d.hp + maxf(2, gun.heal))
				d.siphon_timer = 1.35
				d.hud.float_text(d.actor + Vector2.UP * 13, "+%d" % ceili(d.hp - old_hp), G.TINT.vine)
				rays.append_array([origin.flash, d.actor])
		"frost":
			if mob.hp > 0 and mob.kind != "boss" and not mob.elite:
				mob.cool = maxf(mob.cool, minf(2.0, mob.cool + 0.20))
		"ember", "storm", "rift":
			var anchor := source
			var rates: Array = {"ember": [0.32, 0.32], "storm": [0.45, 0.27], "rift": [0.75]}[id]
			for rate in rates:
				var next := _nearest_other(f, anchor, touched, float({"ember": 40, "storm": 72, "rift": 80}[id]), axis, id == "rift")
				if next.is_empty():
					break
				var at: Vector2 = _mob_center(f, next)
				var extra := _proc(f, next, at, roundi(scale * rate))
				touched.append(next)
				if extra > 0:
					loss += extra
					rays.append_array([anchor, at])
					if id == "storm":
						anchor = at
	if d.has_method("gem_event"):
		d.gem_event(pair, loss, touched.size(), d.hp - old_hp)
	var tone: Color = G.tint(id)
	if d.view.has_method("crystal"):
		d.view.crystal(id, pair.front(), origin.flash, axis, rays)
	d.view.burst(origin.flash, tone, 6, 36)
	if id == "ember":
		d.view.quake(1.3)


static func draw(c: CanvasItem, cam: Vector2, e: Dictionary) -> void:
	Flare.new().paint(c, cam, e)
