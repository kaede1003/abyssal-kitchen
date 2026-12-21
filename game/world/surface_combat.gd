extends RefCounted
## Real-time planetary surface combat engine active outside the ship's safe apron
## (|x| > SHIP_OPEN_DIST). Shares the player's equipped Arsenal weapons, modules,
## magazines, armor HP, and consumables with underground expeditions.

const Arsenal = preload("res://game/world/arsenal.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")

const ENEMY_SPECS := {
	"crab": {"hp": 38, "dmg": 9, "speed": 4.2, "aggro": 11.5, "reach": 2.1, "loot": "meat", "credits": 12, "color": Color("ff7a52")},
	"lizard": {"hp": 34, "dmg": 10, "speed": 5.8, "aggro": 12.5, "reach": 2.2, "loot": "spice", "credits": 14, "color": Color("ff9e4a")},
	"beetle": {"hp": 54, "dmg": 12, "speed": 3.8, "aggro": 11.5, "reach": 2.3, "loot": "crystal", "credits": 18, "color": Color("6ee2ff")},
	"stalker": {"hp": 64, "dmg": 14, "speed": 5.0, "aggro": 13.0, "reach": 2.5, "loot": "ore", "credits": 22, "color": Color("c79eff")}
}

var hp := 100.0
var hp_max := 100.0
var trail_hp := 100.0
var jump_y := 0.0
var vy := 0.0
var attack_cd := 0.0
var invuln_t := 0.0
var supply_cd := 0.0
var muzzle_t := 0.0
var aim_dir := 1
var engaged_id := ""
var engaged_timer := 0.0
var _seed_key := ""

var foes: Array[Dictionary] = []
var shots: Array[Dictionary] = []
var slashes: Array[Dictionary] = []
var bolts: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var floats: Array[Dictionary] = []


func sync_stats() -> void:
	var new_max := float(maxi(40, int(Game.attr("hp"))))
	if hp_max <= 1.0 or absf(new_max - hp_max) > 0.5:
		var ratio := clampf(hp / maxf(1.0, hp_max), 0.0, 1.0) if hp_max > 1.0 else 1.0
		hp_max = new_max
		hp = clampf(hp_max * ratio, 1.0, hp_max)
		trail_hp = maxf(trail_hp, hp)
	if not Game.s.has("magazines") or not Game.s.magazines is Dictionary:
		Game.s.magazines = Arsenal.Magazines.fresh()


func ensure_foes(seed_id: int, lim: float) -> void:
	var key := "%d_%d" % [seed_id, roundi(lim)]
	if key == _seed_key and not foes.is_empty():
		return
	_seed_key = key
	foes.clear()
	var layout := SurfaceWorld.build_layout(seed_id, lim)
	for w in layout.wildlife:
		if not bool(w.get("hostile", false)):
			continue
		var kind := str(w.kind)
		var spec: Dictionary = ENEMY_SPECS.get(kind, ENEMY_SPECS["crab"])
		foes.append({
			"id": str(w.id),
			"kind": kind,
			"name": str(w.name),
			"home": float(w.home),
			"range": float(w.range),
			"wx": float(w.home),
			"vx": 0.0,
			"dir": 1 if float(w.home) < 0.0 else -1,
			"hp": float(spec.hp),
			"hp_max": float(spec.hp),
			"dmg": float(spec.dmg),
			"speed": float(spec.speed),
			"aggro": float(spec.aggro),
			"reach": float(spec.reach),
			"loot": str(spec.loot),
			"credits": int(spec.credits),
			"color": spec.color,
			"phase": float(w.phase),
			"alive": true,
			"respawn_t": 0.0,
			"state": "patrol",
			"state_t": 0.0,
			"atk_cd": 0.0,
			"hit_flash": 0.0,
			"y_off": 0.0
		})


func active_target() -> Dictionary:
	if engaged_timer <= 0.0 or engaged_id.is_empty():
		return {}
	for f in foes:
		if str(f.id) == engaged_id and bool(f.alive):
			return f
	return {}


func is_combat_zone() -> bool:
	return not SurfaceWorld.near_ship(Game.s)


func jump() -> bool:
	if jump_y > 0.5:
		return false
	vy = 112.0
	jump_y = 0.6
	Sound.fx("select")
	return true


func swap_weapon() -> void:
	Arsenal.swap(Game.s)
	Sound.fx("select")


func reload_weapon() -> bool:
	if not Game.s.has("magazines") or not Game.s.magazines is Dictionary:
		Game.s.magazines = Arsenal.Magazines.fresh()
	if Arsenal.Magazines.reload_gun(Game.s, str(Game.s.weapon)):
		Sound.fx("click")
		return true
	return false


func use_supply(id: String, camp) -> bool:
	if supply_cd > 0.0:
		return false
	var supplies: Dictionary = Game.s.consumables
	if int(supplies.get(id, 0)) <= 0:
		Game.notice(Game.item_name(id) + "已用尽")
		Sound.fx("deny")
		return false
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var px := float(surf.player_x)
	match id:
		"med":
			if hp >= hp_max - 0.5:
				Game.notice("生命已满")
				Sound.fx("deny")
				return false
			var heal := minf(hp_max - hp, ceilf(hp_max * 0.55))
			hp = minf(hp_max, hp + heal)
			supplies[id] = int(supplies[id]) - 1
			supply_cd = 0.30
			_spawn_float(px, -24.0, "生命 +%d" % roundi(heal), Color("80efaa"))
			rings.append({"wx": px, "oy": -10.0, "r": 4.0, "max_r": 26.0, "col": Color("74ffc7"), "t": 0.0, "dur": 0.36})
			Sound.fx("pickup")
			return true
		"bomb":
			supplies[id] = int(supplies[id]) - 1
			supply_cd = 0.45
			var bx := clampf(px + float(surf.facing) * 3.8, -SurfaceWorld.limit(Game.s) + 1.0, SurfaceWorld.limit(Game.s) - 1.0)
			rings.append({"wx": bx, "oy": -8.0, "r": 5.0, "max_r": 54.0, "col": Color("ffb95c"), "t": 0.0, "dur": 0.42})
			_spawn_sparks(bx, -10.0, Color("ffc879"), 22)
			Sound.fx("bomb")
			for f in foes:
				if bool(f.alive) and absf(float(f.wx) - bx) <= 6.2:
					_damage_foe(f, 34.0, signf(float(f.wx) - bx), true)
			# Also shatters nearby breakable flora in blast radius!
			var layout := SurfaceWorld.build_layout(Game.cave_seed(), SurfaceWorld.limit(Game.s))
			for prop in layout.flora:
				if bool(prop.get("breakable", false)) and not SurfaceWorld.is_flora_broken(Game.s, str(prop.id)):
					if absf(float(prop.x) - bx) <= 3.6 and camp != null and camp.has_method("_chop_flora"):
						camp._chop_flora(prop, 2, false)
			return true
	return false


func attack(camp, aim_wx: float = NAN) -> bool:
	if not is_combat_zone() or attack_cd > 0.0:
		return false
	sync_stats()
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var px := float(surf.player_x)
	var weapon_id := str(Game.s.get("weapon", "blade"))
	var gun: Dictionary = Arsenal.profile(Game.s, weapon_id)
	var dir := int(surf.facing)
	if not is_nan(aim_wx) and absf(aim_wx - px) > 0.25:
		dir = 1 if aim_wx >= px else -1
	else:
		# Auto-aim toward nearest living hostile beast within weapon sightline
		var best_d := 16.0
		for f in foes:
			if not bool(f.alive):
				continue
			var d := absf(float(f.wx) - px)
			if d < best_d:
				best_d = d
				dir = 1 if float(f.wx) >= px else -1
	surf.facing = dir
	aim_dir = dir

	if not Arsenal.Magazines.discharge(Game.s, weapon_id):
		if int(Game.s.magazines.get(weapon_id, {}).get("wait", 0)) <= 0:
			Sound.fx("deny")
			if reload_weapon():
				_spawn_float(px, -24.0, "装填中...", Color("ffd488"))
		return false

	var cooldown := float(gun.get("cooldown", 0.32))
	var dmg := float(gun.get("damage", 10.0))
	var reach_m := clampf(float(gun.get("reach", 42.0)) / 16.0, 2.8, 18.0)
	var tint: Color = Arsenal.TINT.get(weapon_id, Color("66eeff"))
	attack_cd = cooldown
	muzzle_t = 0.14

	match weapon_id:
		"blade":
			slashes.append({
				"wx": px + float(dir) * 1.4, "oy": -11.0 - jump_y * 0.45,
				"dir": dir, "col": tint, "t": 0.0, "dur": 0.22, "radius": maxf(24.0, reach_m * 9.0)
			})
			Sound.fx("slash")
			var hit_any := false
			for f in foes:
				if not bool(f.alive):
					continue
				var dx := float(f.wx) - px
				if dx * float(dir) >= -0.8 and absf(dx) <= maxf(3.6, reach_m + 0.8):
					_damage_foe(f, dmg, float(dir), false)
					hit_any = true
			if not hit_any and camp != null and camp.has_method("_chop_flora"):
				# Swinging blade right next to a breakable tree/shroom/cactus/crystal also chops it!
				var prop := SurfaceWorld.nearest_choppable(Game.s, Game.cave_seed(), px + float(dir) * 1.6, 2.2)
				if not prop.is_empty():
					camp._chop_flora(prop, 1, false)
		"scatter":
			var pellets := int(gun.get("count", 5))
			for i in pellets:
				var spread := (float(i) / float(maxi(1, pellets - 1)) - 0.5) * 0.34
				shots.append({
					"wx": px + float(dir) * 0.8, "oy": -10.5 - jump_y * 0.45,
					"vx": float(dir) * 26.0, "vy": spread * 32.0,
					"dmg": dmg, "col": tint, "pierce": 0, "hits": {},
					"t": 0.0, "life": clampf(reach_m / 24.0, 0.22, 0.48), "size": 2.4, "kind": "scatter"
				})
			Sound.fx("shot")
		"lance":
			shots.append({
				"wx": px + float(dir) * 0.9, "oy": -11.0 - jump_y * 0.45,
				"vx": float(dir) * 42.0, "vy": 0.0,
				"dmg": dmg, "col": tint, "pierce": int(gun.get("pierce", 2)), "hits": {},
				"t": 0.0, "life": clampf(reach_m / 36.0, 0.35, 0.65), "size": 4.2, "kind": "lance"
			})
			Sound.fx("shot")
		"arc":
			var max_chains := int(gun.get("count", 3))
			var targets: Array[Dictionary] = []
			for f in foes:
				if bool(f.alive) and absf(float(f.wx) - px) <= reach_m + 2.0:
					if (float(f.wx) - px) * float(dir) >= -2.5:
						targets.append(f)
			targets.sort_custom(func(a, b): return absf(float(a.wx) - px) < absf(float(b.wx) - px))
			if targets.is_empty():
				bolts.append({
					"x0": px + float(dir) * 0.8, "y0": -11.0 - jump_y * 0.45,
					"x1": px + float(dir) * minf(reach_m, 7.5), "y1": -11.0,
					"col": tint, "t": 0.0, "dur": 0.20
				})
			else:
				var prev_x := px + float(dir) * 0.7
				var prev_y := -11.0 - jump_y * 0.45
				for i in mini(max_chains, targets.size()):
					var tgt := targets[i]
					bolts.append({
						"x0": prev_x, "y0": prev_y,
						"x1": float(tgt.wx), "y1": -11.0,
						"col": tint, "t": 0.0, "dur": 0.24
					})
					_damage_foe(tgt, dmg, signf(float(tgt.wx) - px), false)
					prev_x = float(tgt.wx)
					prev_y = -11.0
			Sound.fx("shot")
		_:
			# Pulse rifle (infinite energy)
			shots.append({
				"wx": px + float(dir) * 0.9, "oy": -10.5 - jump_y * 0.45,
				"vx": float(dir) * 32.0, "vy": 0.0,
				"dmg": dmg, "col": tint, "pierce": 0, "hits": {},
				"t": 0.0, "life": clampf(reach_m / 28.0, 0.35, 0.72), "size": 3.0, "kind": "pulse"
			})
			Sound.fx("shot")
	return true


func _damage_foe(f: Dictionary, amount: float, knock_dir: float, is_blast: bool) -> void:
	if not bool(f.alive):
		return
	var dmg := maxf(1.0, roundf(amount))
	f.hp = maxf(0.0, float(f.hp) - dmg)
	f.hit_flash = 0.20
	f.vx = (knock_dir if absf(knock_dir) > 0.1 else 1.0) * (7.5 if is_blast else 4.2)
	f.state = "chase"
	engaged_id = str(f.id)
	engaged_timer = 5.0
	_spawn_sparks(float(f.wx), -10.0, f.color, 10 if is_blast else 6)
	_spawn_float(float(f.wx), -22.0, "-%d" % int(dmg), Color("ffe484") if is_blast else Color("ffffff"))
	# Siphon module lifesteal
	if "siphon" in Game.s.get("modules", []):
		var rk := Arsenal.level(Game.s, "siphon")
		if rk > 0:
			var leech := float(Arsenal.BONUSES.siphon[clampi(rk - 1, 0, 3)])
			hp = minf(hp_max, hp + leech)
	if float(f.hp) <= 0.0:
		f.alive = false
		f.respawn_t = 45.0
		Game.inc("kills")
		_spawn_sparks(float(f.wx), -11.0, f.color, 20)
		rings.append({"wx": float(f.wx), "oy": -10.0, "r": 3.0, "max_r": 28.0, "col": f.color, "t": 0.0, "dur": 0.34})
		var loot := str(f.loot)
		var reward_credits := int(f.credits)
		if not loot.is_empty():
			Game.give(loot, 1)
		if reward_credits > 0:
			Game.give("credits", reward_credits)
			var surf_b := SurfaceWorld.ensure(Game.s, Game.cave_seed())
			surf_b.bounty = int(surf_b.get("bounty", 0)) + reward_credits
		_spawn_float(float(f.wx), -30.0, "+1 %s  +%d星币" % [Game.item_name(loot), reward_credits], Color("8effd4"))
		Game.notice("击退地表生物 %s · 获得 %s ×1、+%d 星币" % [str(f.name), Game.item_name(loot), reward_credits])
		Sound.fx("pickup")
		Game.save_game()
	else:
		Sound.fx("hit")


func _hurt_player(camp, amount: float, knock_dir: float, source_name: String) -> void:
	if invuln_t > 0.0:
		return
	var ward_reduce := 0.0
	if "ward" in Game.s.get("modules", []):
		var rk := Arsenal.level(Game.s, "ward")
		if rk > 0:
			ward_reduce = float(Arsenal.BONUSES.ward[clampi(rk - 1, 0, 3)])
	var dmg := maxf(2.0, roundf(amount * (1.0 - ward_reduce)))
	hp = maxf(0.0, hp - dmg)
	invuln_t = 0.90
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var lim := SurfaceWorld.limit(Game.s)
	surf.player_x = clampf(float(surf.player_x) + knock_dir * 2.1, -lim, lim)
	Game.s.site_x = clampi(roundi(float(surf.player_x)), -int(lim), int(lim))
	if camp != null and is_instance_valid(camp.view):
		camp.view.flash_hit()
	_spawn_float(float(surf.player_x), -25.0, "-%d" % int(dmg), Color("ff7b7b"))
	Sound.fx("hit")
	if hp <= 0.0:
		# Emergency rescue drone brings the chef safely back to the ship apron
		hp = hp_max
		trail_hp = hp_max
		jump_y = 0.0
		vy = 0.0
		surf.player_x = 0.0
		Game.s.site_x = 0
		engaged_id = ""
		engaged_timer = 0.0
		Game.notice("被%s击倒！紧急救援无人机已将你带回飞船旁" % source_name)
		Sound.fx("deny")


func _spawn_sparks(wx: float, oy: float, col: Color, count: int) -> void:
	for i in count:
		var ang := -PI * 0.5 + (float(i) / float(maxi(1, count)) - 0.5) * TAU
		var spd := 24.0 + float((i * 23) % 34)
		sparks.append({
			"wx": wx, "oy": oy,
			"vx": cos(ang) * spd * 0.08, "vy": sin(ang) * spd - 16.0,
			"col": col, "size": 1.6 + float(i % 3) * 0.55,
			"t": 0.0, "life": 0.34 + float(i % 4) * 0.08
		})


func _spawn_float(wx: float, oy: float, text: String, col: Color) -> void:
	floats.append({"wx": wx, "oy": oy, "text": text, "col": col, "t": 0.0, "dur": 1.05})


func tick(camp, dt: float) -> void:
	sync_stats()
	var seed_id := Game.cave_seed()
	var lim := SurfaceWorld.limit(Game.s)
	ensure_foes(seed_id, lim)
	var surf := SurfaceWorld.ensure(Game.s, seed_id)
	var rover := SurfaceWorld.ensure_rover(Game.s)
	var px := float(surf.player_x)
	var in_wild := not SurfaceWorld.near_ship(Game.s)
	var mounted := bool(rover.owned and rover.mounted and not rover.broken)

	Arsenal.Magazines.tick(Game.s, dt)
	if attack_cd > 0.0: attack_cd = maxf(0.0, attack_cd - dt)
	if invuln_t > 0.0: invuln_t = maxf(0.0, invuln_t - dt)
	if supply_cd > 0.0: supply_cd = maxf(0.0, supply_cd - dt)
	if muzzle_t > 0.0: muzzle_t = maxf(0.0, muzzle_t - dt)
	if engaged_timer > 0.0: engaged_timer = maxf(0.0, engaged_timer - dt)
	trail_hp = move_toward(trail_hp, hp, 28.0 * dt)

	# Ship safe zone heals HP cleanly back to full!
	if not in_wild and hp < hp_max:
		hp = minf(hp_max, hp + 22.0 * dt)
		trail_hp = maxf(trail_hp, hp)

	# Player jump physics
	if jump_y > 0.0 or vy > 0.0:
		jump_y += vy * dt
		vy -= 340.0 * dt
		if jump_y <= 0.0:
			jump_y = 0.0
			vy = 0.0

	# Update projectiles
	var si := shots.size() - 1
	while si >= 0:
		var s: Dictionary = shots[si]
		s.t = float(s.t) + dt
		s.wx = float(s.wx) + float(s.vx) * dt
		s.oy = float(s.oy) + float(s.vy) * dt
		var remove := float(s.t) >= float(s.life) or absf(float(s.wx)) > lim
		if not remove:
			for f in foes:
				if not bool(f.alive) or s.hits.has(f.id):
					continue
				if absf(float(f.wx) - float(s.wx)) <= 1.5:
					s.hits[f.id] = true
					_damage_foe(f, float(s.dmg), signf(float(s.vx)), false)
					if int(s.pierce) <= 0:
						remove = true
						break
					s.pierce = int(s.pierce) - 1
		if remove:
			shots.remove_at(si)
		si -= 1

	# Step hostile surface creatures AI & combat
	var sim_t: float = camp.view.t if (camp != null and is_instance_valid(camp.view)) else 0.0
	for f in foes:
		if not bool(f.alive):
			f.respawn_t = maxf(0.0, float(f.respawn_t) - dt)
			if float(f.respawn_t) <= 0.0 and absf(px - float(f.home)) > 18.0:
				f.alive = true
				f.hp = float(f.hp_max)
				f.wx = float(f.home)
				f.state = "patrol"
				f.hit_flash = 0.0
			continue
		if float(f.hit_flash) > 0.0:
			f.hit_flash = maxf(0.0, float(f.hit_flash) - dt)
		if float(f.atk_cd) > 0.0:
			f.atk_cd = maxf(0.0, float(f.atk_cd) - dt)
		# Apply knockback decay
		if absf(float(f.vx)) > 0.1:
			f.wx = clampf(float(f.wx) + float(f.vx) * dt, -lim + 1.5, lim - 1.5)
			f.vx = move_toward(float(f.vx), 0.0, 26.0 * dt)
		var dist := px - float(f.wx)
		var adist := absf(dist)
		var home_dist := absf(float(f.wx) - float(f.home))
		var player_safe := not in_wild or absf(px) <= SurfaceWorld.SHIP_OPEN_DIST + 0.8
		var can_chase := (not player_safe) and adist <= float(f.aggro) and home_dist <= float(f.range) + 12.0

		if can_chase:
			f.dir = 1 if dist >= 0.0 else -1
			engaged_id = str(f.id)
			engaged_timer = maxf(engaged_timer, 2.5)
			match str(f.state):
				"windup":
					f.state_t = float(f.state_t) - dt
					f.y_off = absf(sin(sim_t * 22.0)) * 1.4
					if float(f.state_t) <= 0.0:
						f.state = "lunge"
						f.state_t = 0.28
						f.vx = float(f.dir) * float(f.speed) * 2.35
						f.atk_cd = 1.45
				"lunge":
					f.state_t = float(f.state_t) - dt
					f.y_off = sin(clampf(1.0 - float(f.state_t) / 0.28, 0.0, 1.0) * PI) * 5.0
					if float(f.state_t) <= 0.0:
						f.state = "chase"
						f.y_off = 0.0
				_:
					f.state = "chase"
					if adist <= float(f.reach) + 1.2 and float(f.atk_cd) <= 0.0:
						f.state = "windup"
						f.state_t = 0.34
					else:
						var next_x := float(f.wx) + float(f.dir) * float(f.speed) * dt
						# Hostile beasts never cross into the ship safe sanctuary!
						if absf(next_x) > SurfaceWorld.SHIP_OPEN_DIST + 1.6:
							f.wx = clampf(next_x, -lim + 1.5, lim - 1.5)
						f.y_off = absf(sin(sim_t * 11.0 + float(f.phase))) * 1.8
		else:
			f.state = "patrol"
			var target_patrol := float(f.home) + sin(sim_t * 0.55 + float(f.phase)) * float(f.range)
			var pd := target_patrol - float(f.wx)
			if absf(pd) > 0.2:
				f.dir = 1 if pd >= 0.0 else -1
				f.wx += signf(pd) * minf(absf(pd), float(f.speed) * 0.55 * dt)
			f.y_off = absf(sin(sim_t * 8.0 + float(f.phase))) * 1.3

		# Contact combat resolution (only when player is outside safe zone and not jumping high over the beast!)
		if not player_safe and adist <= (2.3 if mounted else 1.55) and jump_y < 10.0:
			if mounted:
				if camp != null and float(camp._hazard_cd) <= 0.0:
					camp._hazard_cd = 1.25
					_damage_foe(f, 18.0, float(surf.facing), true)
					camp._damage_rover(rover, 10.0, "全地形车撞击%s，车辆耐久下降" % str(f.name))
			else:
				_hurt_player(camp, float(f.dmg), 1.0 if dist >= 0.0 else -1.0, str(f.name))

	# Step VFX lists
	_step_timed(slashes, dt)
	_step_timed(bolts, dt)
	_step_timed(rings, dt)
	_step_timed(floats, dt)
	var pi := sparks.size() - 1
	while pi >= 0:
		var sp: Dictionary = sparks[pi]
		sp.t = float(sp.t) + dt
		if float(sp.t) >= float(sp.life):
			sparks.remove_at(pi)
		else:
			sp.wx = float(sp.wx) + float(sp.vx) * dt
			sp.vy = float(sp.vy) + 120.0 * dt
			sp.oy = minf(1.0, float(sp.oy) + float(sp.vy) * dt)
		pi -= 1


func _step_timed(arr: Array[Dictionary], dt: float) -> void:
	var i := arr.size() - 1
	while i >= 0:
		arr[i].t = float(arr[i].t) + dt
		if float(arr[i].t) >= float(arr[i].dur):
			arr.remove_at(i)
		i -= 1
