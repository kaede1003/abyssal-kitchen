extends RefCounted
## Arena oxygen supply for Sanctum Guardians and Field/Ruin Bosses.
## Releases buoyant oxygen bubbles from anchored hydrothermal floor vents
## and from dealing sustained damage / shattering armour plates on the boss.

const TEX_BUBBLE: Texture2D = preload("res://game/art/v23/vfx/boss_o2_bubble.png")
const TEX_VENT: Texture2D = preload("res://game/art/v23/vfx/boss_o2_vent.png")
const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")

const O2_REFILL := 36.0
const HP_REFILL := 12.0
const MAX_BUBBLES := 4
const BUBBLE_LIFE := 22.0
const PICKUP_RADIUS := 22.0
const VENT_PERIOD := 20.0
const DAMAGE_CHUNK_FRAC := 0.10

const DEFAULT_SEED := 77321
const AQUA := Color("72f7fb")
const PEARL := Color("d8ffff")
const SCREEN := Rect2(-48, -48, 576, 366)

var bubbles: Array[Dictionary] = []
var vents: Array[Dictionary] = []
var _dmg_accum: Dictionary = {}
var _active_key: String = ""
var _hint_shown: bool = false
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = DEFAULT_SEED


func reset(seed_val: int = DEFAULT_SEED) -> void:
	bubbles.clear()
	vents.clear()
	_dmg_accum.clear()
	_active_key = ""
	_hint_shown = false
	_rng.seed = seed_val


func clear_vents() -> void:
	vents.clear()
	_active_key = ""


func _boss_key(boss: Dictionary, is_field: bool) -> String:
	var warden := str(boss.get("warden", "B014"))
	if not is_field:
		return "gate:" + warden
	var home: Vector2 = boss.get("home", boss.get("p", Vector2.ZERO))
	return "field:%s:%d:%d" % [warden, roundi(home.x), roundi(home.y)]


func _find_floor_cell(dive, col_x: int, y_from: int, y_to: int) -> Vector2i:
	if absi(col_x) >= dive.cave.half_width:
		return dive.NONE
	var lo := clampi(y_from, 1, dive.cave.depth - 1)
	var hi := clampi(y_to, lo, dive.cave.depth - 1)
	for vy in range(lo, hi + 1):
		if not dive.cave.solid(col_x, vy) and dive.cave.solid(col_x, vy + 1):
			var center: Vector2 = dive.center_of(Vector2i(col_x, vy))
			if dive.cave.fluid_at(center) != "lava":
				return Vector2i(col_x, vy)
	return dive.NONE


func ensure_vents(dive, boss: Dictionary, is_field: bool) -> void:
	if dive == null or boss.is_empty():
		return
	var key := _boss_key(boss, is_field)
	if _active_key == key:
		return
	vents.clear()
	_active_key = key
	var initial_timers := [7.0, 16.0]
	if not is_field:
		var vault: Vector2i = dive.cave.vault
		var cols := [vault.x - 5, vault.x + 5]
		for idx in cols.size():
			var base_x: int = cols[idx]
			var found: Vector2i = _find_floor_cell(dive, base_x, vault.y - 1, vault.y + 4)
			if found == dive.NONE:
				found = _find_floor_cell(dive, base_x + (1 if idx == 0 else -1), vault.y - 1, vault.y + 4)
			if found != dive.NONE:
				vents.append({
					"cell": found,
					"p": dive.center_of(found),
					"timer": float(initial_timers[idx]),
					"ready": float(initial_timers[idx]) >= VENT_PERIOD - 2.5,
					"boss_key": key,
				})
	else:
		var boss_pos: Vector2 = boss.get("p", boss.get("home", dive.actor))
		var boss_cell: Vector2i = dive.tile_at(boss_pos)
		var cols := [boss_cell.x - 4, boss_cell.x + 4]
		for idx in cols.size():
			var found: Vector2i = _find_floor_cell(dive, cols[idx], boss_cell.y - 3, boss_cell.y + 5)
			if found != dive.NONE:
				vents.append({
					"cell": found,
					"p": dive.center_of(found),
					"timer": float(initial_timers[idx]),
					"ready": float(initial_timers[idx]) >= VENT_PERIOD - 2.5,
					"boss_key": key,
				})


func _open_air_pos(dive, raw: Vector2, fallback: Vector2) -> Vector2:
	var cell: Vector2i = dive.tile_at(raw)
	if not dive.cave.solid(cell.x, cell.y):
		return raw
	for offset: Vector2 in [
		Vector2(0.0, -14.0), Vector2(-16.0, 0.0), Vector2(16.0, 0.0),
		Vector2(0.0, 14.0), Vector2(-16.0, -14.0), Vector2(16.0, -14.0),
	]:
		var cand: Vector2 = raw + offset
		var cc: Vector2i = dive.tile_at(cand)
		if not dive.cave.solid(cc.x, cc.y):
			return cand
	var fb_cell: Vector2i = dive.tile_at(fallback)
	if not dive.cave.solid(fb_cell.x, fb_cell.y):
		return fallback
	if dive.has_method("_nearest_gap"):
		return dive._nearest_gap(cell, Vector2(6.0, 6.0))
	return raw


func _spawn_bubble(dive, pos: Vector2, from_vent: bool) -> void:
	while bubbles.size() >= MAX_BUBBLES:
		bubbles.remove_at(0)
	var fallback: Vector2 = dive.actor if dive else pos
	var spawn_p := _open_air_pos(dive, pos, fallback) if dive else pos
	var vel := Vector2(_rng.randf_range(-10.0, 10.0), -24.0) if from_vent else Vector2(_rng.randf_range(-42.0, 42.0), _rng.randf_range(-34.0, -18.0))
	bubbles.append({
		"p": spawn_p,
		"vel": vel,
		"age": 0.0,
		"life": BUBBLE_LIFE,
		"phase": _rng.randf_range(0.0, TAU),
		"from_vent": from_vent,
	})
	if dive and dive.view:
		dive.view.ring(spawn_p, AQUA, 16.0, 0.30)
		if from_vent:
			dive.view.burst(spawn_p, AQUA, 6, 30.0)
	if from_vent:
		Sound.fx("bubble")


func on_boss_damaged(dive, boss: Dictionary, damage: int, hit_pos: Vector2, plate_broken: bool = false) -> void:
	if dive == null or boss.is_empty() or damage <= 0:
		return
	var is_field: bool = boss.has("field_boss")
	var key := _boss_key(boss, is_field)
	var total_hp := maxi(1, int(boss.get("total", boss.get("hp", 1000))))
	var threshold := maxf(180.0, float(total_hp) * DAMAGE_CHUNK_FRAC)
	var acc := float(_dmg_accum.get(key, 0.0)) + float(damage)
	var count := 0
	if plate_broken:
		count = 2
		acc = maxf(0.0, acc - threshold)
	else:
		while acc >= threshold:
			acc -= threshold
			count += 1
			if count >= 2:
				break
	_dmg_accum[key] = acc
	if count <= 0:
		return
	var base: Vector2 = hit_pos if hit_pos.is_finite() else Vector2(boss.get("p", dive.actor))
	for i in count:
		var spread := Vector2.ZERO if count == 1 else Vector2(-14.0 if i == 0 else 14.0, -6.0)
		_spawn_bubble(dive, base + spread, false)
	if not _hint_shown:
		_hint_shown = true
		if dive.has_method("hint"):
			dive.hint("攻击首领震落了氧气气泡 · 触碰补充氧气", 3.2)


func _has_bubble_near(pos: Vector2, radius: float) -> bool:
	var r2 := radius * radius
	for b in bubbles:
		if Vector2(b.p).distance_squared_to(pos) <= r2:
			return true
	return false


func tick(dive, dt: float) -> void:
	if dive == null or dt <= 0.0:
		return
	var active_boss: Dictionary = {}
	var is_field := false
	if "fauna" in dive and dive.fauna != null:
		if not dive.fauna.free_guard.active.is_empty():
			active_boss = dive.fauna.free_guard.active
			is_field = true
		elif dive.fauna.boss_active and not dive.fauna.guardian.is_empty():
			active_boss = dive.fauna.guardian
			is_field = false
	if not active_boss.is_empty() and int(active_boss.get("hp", 0)) > 0:
		ensure_vents(dive, active_boss, is_field)
		for v in vents:
			v.timer = minf(VENT_PERIOD, float(v.timer) + dt)
			v.ready = float(v.timer) >= VENT_PERIOD - 2.5
			if float(v.timer) >= VENT_PERIOD:
				var nozzle: Vector2 = Vector2(v.p) + Vector2(0.0, -14.0)
				if bubbles.size() < MAX_BUBBLES and not _has_bubble_near(nozzle, 24.0):
					v.timer = 0.0
					v.ready = false
					_spawn_bubble(dive, nozzle, true)
	elif not vents.is_empty() and (_active_key.begins_with("field:") or bool(Game.s.get("boss_dead", false))):
		clear_vents()

	var sanctum_ceil_y := -INF
	if _active_key.begins_with("gate:") and dive.cave != null:
		sanctum_ceil_y = float(dive.cave.gate.y + 1) * float(dive.TILE) + 12.0

	for a in bubbles.size():
		for b_idx in range(a + 1, bubbles.size()):
			var pa: Vector2 = bubbles[a].p
			var pb: Vector2 = bubbles[b_idx].p
			var diff: Vector2 = pb - pa
			var dist := diff.length()
			if dist < 24.0:
				var push_x := (1.0 if diff.x >= 0.0 else -1.0) * (24.0 - dist) * 1.6
				var va: Vector2 = bubbles[a].vel
				var vb: Vector2 = bubbles[b_idx].vel
				va.x -= push_x * dt
				vb.x += push_x * dt
				bubbles[a].vel = va
				bubbles[b_idx].vel = vb

	for i in range(bubbles.size() - 1, -1, -1):
		var b: Dictionary = bubbles[i]
		b.age = float(b.age) + dt
		if float(b.age) >= float(b.life):
			bubbles.remove_at(i)
			continue
		var vel: Vector2 = b.vel
		vel.x = move_toward(vel.x, sin(float(b.age) * 2.1 + float(b.phase)) * 10.0, 52.0 * dt)
		vel.y = move_toward(vel.y, -11.0, 40.0 * dt)
		var p: Vector2 = b.p
		var next_x := p.x + vel.x * dt
		var probe_x := next_x + (7.0 if vel.x >= 0.0 else -7.0)
		var cx: Vector2i = dive.tile_at(Vector2(probe_x, p.y))
		if dive.cave.solid(cx.x, cx.y):
			vel.x = -vel.x * 0.45
		else:
			p.x = next_x
		var next_y := p.y + vel.y * dt
		var ceil_cell: Vector2i = dive.tile_at(Vector2(p.x, next_y - 12.0))
		var hit_ceil: bool = dive.cave.solid(ceil_cell.x, ceil_cell.y)
		if vel.y < 0.0 and (hit_ceil or next_y < sanctum_ceil_y):
			if hit_ceil:
				var hold_y := float(ceil_cell.y + 1) * float(dive.TILE) + 12.0
				var hc: Vector2i = dive.tile_at(Vector2(p.x, hold_y))
				if not dive.cave.solid(hc.x, hc.y):
					p.y = maxf(p.y, hold_y)
			else:
				p.y = maxf(p.y, sanctum_ceil_y)
			vel.y = 0.0
		else:
			var floor_cell: Vector2i = dive.tile_at(Vector2(p.x, next_y + 8.0))
			if vel.y > 0.0 and dive.cave.solid(floor_cell.x, floor_cell.y):
				vel.y = -8.0
			else:
				p.y = next_y
		b.p = p
		b.vel = vel

		if dive.hp > 0.0 and not dive.recovering and dive.actor.distance_to(p) <= PICKUP_RADIUS:
			dive.oxygen = minf(dive.air_max, dive.oxygen + O2_REFILL)
			dive.hp = minf(dive.hp_max, dive.hp + HP_REFILL)
			Sound.fx("bubble")
			Sound.fx("pickup")
			if dive.view:
				dive.view.burst(p, AQUA, 12, 54.0)
				dive.view.ring(p, AQUA, 22.0, 0.34)
			if dive.hud:
				dive.hud.float_text(p + Vector2.UP * 10.0, "+%ds 氧气" % int(O2_REFILL), AQUA)
			bubbles.remove_at(i)


func draw(c: CanvasItem, cam: Vector2, t: float) -> void:
	for v in vents:
		var p: Vector2 = Vector2(v.p) - cam
		if not SCREEN.has_point(p):
			continue
		var charge := clampf(float(v.timer) / VENT_PERIOD, 0.0, 1.0)
		var nozzle := Vector2(p.x, p.y - 10.0)
		var pulse := 0.5 + 0.5 * sin(t * (6.0 if charge > 0.78 else 3.2))
		var glow_r := 7.0 + 11.0 * charge + 1.8 * pulse
		var glow_a := 0.14 + 0.44 * pow(charge, 1.5) * (0.75 + 0.25 * pulse)
		c.draw_texture_rect(SOFT_GLOW, Rect2(nozzle - Vector2(glow_r, glow_r), Vector2(glow_r * 2.0, glow_r * 2.0)), false, Color(AQUA.r, AQUA.g, AQUA.b, glow_a))
		# Seat the 28x28 brass-and-coral hydrothermal vent cleanly on the floor tile lip.
		var vent_rect := Rect2(Vector2(p.x - 14.0, p.y - 16.5), Vector2(28.0, 28.0))
		c.draw_texture_rect(TEX_VENT, vent_rect, false, Color.WHITE)
		if charge > 0.72:
			var spark_a := (charge - 0.72) / 0.28 * (0.55 + 0.45 * pulse)
			c.draw_circle(nozzle + Vector2(0.0, -2.0 * pulse), 2.1, Color(PEARL.r, PEARL.g, PEARL.b, spark_a))

	for b in bubbles:
		var bp: Vector2 = Vector2(b.p) - cam
		if not SCREEN.has_point(bp):
			continue
		var bob := sin(t * 3.4 + float(b.phase)) * 2.2
		var sc := 1.01 + 0.07 * sin(t * 4.2 + float(b.phase))
		var rem := float(b.life) - float(b.age)
		var alpha := 1.0
		if rem < 4.0:
			alpha = clampf(0.32 + 0.68 * (0.5 + 0.5 * sin(t * 14.0)) * clampf(rem / 4.0 + 0.35, 0.0, 1.0), 0.18, 1.0)
		var draw_p := bp + Vector2(0.0, bob)
		var aura_r := 15.5 * sc
		c.draw_texture_rect(SOFT_GLOW, Rect2(draw_p - Vector2(aura_r, aura_r), Vector2(aura_r * 2.0, aura_r * 2.0)), false, Color(AQUA.r, AQUA.g, AQUA.b, 0.34 * alpha))
		var sz := Vector2(20.0, 20.0) * sc
		c.draw_texture_rect(TEX_BUBBLE, Rect2(draw_p - sz * 0.5, sz), false, Color(1.0, 1.0, 1.0, alpha))


func nearest_bubble(actor: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_d2 := INF
	for b in bubbles:
		var p: Vector2 = b.p
		var d2 := actor.distance_squared_to(p)
		if d2 < best_d2:
			best_d2 = d2
			best = p
	return best
