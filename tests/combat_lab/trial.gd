extends "res://game/world/expedition.gd"
## The test fixture replaces only initial placement, inputs, HUD and the save
## transition. Movement, reload, terrain, hit resolution, use_supply, damage,
## oxygen and foe logic all run in Expedition.advance() at its native 60 Hz.
const Rules = preload("res://tests/combat_lab/config.gd")
const Meter = preload("res://tests/combat_lab/meter.gd")
const Effects = preload("res://tests/combat_lab/effects.gd")
const Floaters = preload("res://tests/combat_lab/floaters.gd")
const DT := 1.0 / 60.0
var cfg: Dictionary
var trace := false
var timeline := []
var frame := 0
var room: Vector2i
var meter := Meter.new()
var outcome := ""
var taken := 0.0
var healed := 0.0
var air_refill := 0.0
var start_hp: float
var start_air: float
var initial_target := 0
var start_at: Vector2
var target_at: Vector2
var foe: Dictionary
var rejected := 0
var _scheduled := {}
var _manual_queue := []
var _boss := false
var _shoot_dir := 1
var _weapon: Dictionary
var rounds_start:=0
var reloads:=0
var gem_procs:=0
var gem_damage:=0
var gem_healed:=0.0


func configure(configuration: Dictionary, collect_trace := false) -> void:
	cfg = Rules.resolve(configuration)
	trace = collect_trace
	_boss = cfg.target.begins_with("B")
	for event in cfg.events:
		var tick := int(event.frame)
		if not _scheduled.has(tick): _scheduled[tick] = []
		_scheduled[tick].append(event.use)


func _ready() -> void:
	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1440, 810)
	Game.test_mode = true
	Game.playing = false
	seed(cfg.seed)
	Game.s = Game._initial("endless", cfg.seed)
	var state := Game.s
	state.phase = "dive"
	state.achievements.deep = 1 # No unrelated discovery jingle on every reset.
	state.warden = cfg.target if _boss else "B014"
	state.clues = 3 if _boss else 0
	state.gear.armor = cfg.armor
	state.consumables = cfg.supplies.duplicate()
	Arsenal.fit(state, cfg.weapon, cfg.parts, cfg.level)
	Arsenal.Gems.fixture(state,cfg.weapon,cfg.gems)
	if cfg.weapon in Arsenal.Magazines.ORDERS:
		var feed:Dictionary=state.magazines[cfg.weapon]
		if cfg.rounds>=0:
			feed.loaded=mini(cfg.rounds,Arsenal.Magazines.FEEDS[cfg.weapon].size)
			feed.reserve=cfg.rounds-feed.loaded
		rounds_start=feed.loaded+feed.reserve
	combat_tuning = cfg.tuning.duplicate()
	if cfg.alternate:projectiles.modes[cfg.weapon]=true
	_weapon = weapon_stats()
	hp_max = Game.attr("hp")
	air_max = Game.attr("oxygen")
	hp = hp_max * cfg.hp_pct / 100.0
	oxygen = air_max * cfg.air_pct / 100.0
	start_hp = hp
	start_air = oxygen
	_arena(state)
	rope.setup(cave, Vector2(start_at.x, center_of(room).y - 140.0), Game.attr("rope"),
		[[start_at.x, start_at.y]])
	grounded = true
	facing = _shoot_dir
	aim = Vector2(facing, 0)
	seen.resize(Caverns.WIDTH * (Caverns.DEPTH + 1))
	seen.fill(1)
	sight.visible.fill(1)
	fauna = meter
	fauna.setup(self, [], true)
	_spawn()
	_update_position()
	view = Effects.new()
	view.scale = Vector2(3, 3)
	view.setup(self)
	add_child(view)
	hud = Floaters.new()
	hud.size = size
	hud.setup(self)
	add_child(hud)


func _arena(state: Dictionary) -> void:
	cave.setup(cfg.seed, state.biome, 1, state.world)
	state.world.gate_x = cave.gate.x
	state.world.gate_y = cave.gate.y
	room = cave.vault if _boss else Vector2i(0, 28)
	var at := center_of(room)
	if _boss:
		_shoot_dir = signi(room.x)
		target_at = at + Vector2(_shoot_dir * 82, -17)
		start_at = Vector2(target_at.x - cfg.distance * TILE * _shoot_dir, at.y + 1)
	else:
		# Ground mobs cannot enter the guardian's vault in production. Carve a
		# separate dry range, allowing the original sensor and movement rules.
		cave.sites.rooms.clear()
		cave.sites.pieces.clear()
		for x in range(-10, 11):
			for y in range(-8, 2):
				var border := absi(x) == 10 or y == -8 or y == 1
				cave._put(x, room.y + y, "bedrock" if border else "air")
		var half_span: float = (cfg.distance * TILE + (cfg.count - 1) * 24) * .5
		start_at = at + Vector2(-half_span, 1)
		target_at = start_at + Vector2(cfg.distance * TILE, 2)
	if cfg.cover:
		# Real bedrock. No test-only "blocked" flag in the hit path.
		var obstacle := tile_at((start_at + target_at) * .5)
		for y in range(5):
			cave._put(obstacle.x, room.y - y, "bedrock")
	if not _boss or cfg.cover:
		cave.volume = Caverns.Relief.new(cave._grid, Caverns.WIDTH, cave.gate, cfg.seed)
		cave.physics = Caverns.Strata.new()
		cave.physics.native_roots(cave)
		cave.physics.setup(cave, {})


func _spawn() -> void:
	for i in cfg.count:
		var m: Dictionary
		if cfg.target in Rules.ELITES:
			m = Fauna.Elites.spawn(fauna, Rules.ELITES[cfg.target], room)
		else:
			m = fauna.add("boss" if _boss else cfg.target, room)
		m.lab_id = i
		if _boss:
			fauna.guardian = m
			fauna.boss_active = true
			m.cool = 1.1
		else:
			m.p = target_at + Vector2(24 * i, 0)
			m.home = m.p
			m.target = m.p
			m.facing = -1
		m.wake = true
		m.damage_scale *= cfg.damage_scale
		m.speed_scale *= cfg.speed_scale
		m.attack_speed *= cfg.attack_speed
		if cfg.health > 0:
			m.total = cfg.health
			m.hp = cfg.health
			if m.has("plates"):
				for key in ["plates", "plate_hp", "skull_hp"]: m.erase(key)
				Fauna.Chain.setup(m)
		if _boss:
			Game.s.world.guardian_hp = m.hp
			fauna.wyrm.pose(self, m, 0.0)
			target_at = m.p
		initial_target += m.hp
		if i == 0: foe = m


func gem_event(pair:Array,loss:int,targets:int,repair:float)->void:
	gem_procs+=1
	gem_damage+=loss
	gem_healed+=repair
	mark("gem",{"gems":pair,"loss":loss,"targets":targets,"repair":repair})


func issue_ammo(_source:String,_pos:Vector2)->void:
	# Keep the supplied test budget fixed regardless of kill order.
	pass


func _tick_timers(dt:float)->void:
	var waiting:bool=Game.s.magazines.get(cfg.weapon,{}).get("wait",0)>0
	super._tick_timers(dt)
	if waiting and Game.s.magazines[cfg.weapon].wait==0:
		reloads+=1
		mark("reload",{"loaded":Game.s.magazines[cfg.weapon].loaded})


func _reveal(_cell: Vector2i) -> void:
	pass # The entire laboratory is visible.

func _die() -> void:
	card = "death" # No loss bag, save write or transition to campaign UI.

func _update_music() -> void:
	pass

func hurt(amount: float, source: Vector2, cause: String) -> void:
	var before := hp
	super.hurt(amount, source, cause)
	taken += before - hp
	if hp < before:
		mark("hurt", {"damage": snappedf(before - hp, .001), "cause": cause})


static func coords(v: Vector2) -> Array:
	return [snappedf(v.x, .0001), snappedf(v.y, .0001)]


func mark(event: String, data: Dictionary) -> void:
	if not trace: return
	data.frame = frame
	data.event = event
	timeline.append(data)


func queue_supply(id: String) -> void:
	if id in Rules.ITEMS and outcome.is_empty():
		_manual_queue.append(id)


func _supply(id: String) -> void:
	var before := hp
	var air := oxygen
	var count := int(Game.s.consumables[id])
	use_supply(id)
	healed += maxf(0.0, hp - before)
	air_refill += maxf(0.0, oxygen - air)
	var ok: bool = int(Game.s.consumables[id]) < count
	if not ok: rejected += 1
	mark("item", {"use": id, "ok": ok})


func _items() -> void:
	for id in _scheduled.get(frame, []): _supply(id)
	for id in _manual_queue: _supply(id)
	_manual_queue.clear()
	if _supply_cooldown > 0: return
	if Game.s.consumables.med > 0 and cfg.med_threshold > 0 and hp < hp_max and hp <= hp_max * cfg.med_threshold / 100.0:
		_supply("med")
	elif Game.s.consumables.air > 0 and cfg.air_threshold > 0 and oxygen < air_max and oxygen <= air_max * cfg.air_threshold / 100.0:
		_supply("air")


func _auto() -> Dictionary:
	var fallback := Vector2(_shoot_dir, 0)
	if cfg.pilot == "idle": return {}
	if cfg.pilot == "away": return {"shot": -fallback}
	var steer := 0
	var jump := false
	if cfg.pilot in ["chase", "dodge"]:
		var nearest := INF
		var dx := 0.0
		var dy := 0.0
		for m in fauna.mobs:
			var parts: Array = fauna.call("_preferred_targets", m, _weapon.ranged) if fauna.has_method("_preferred_targets") else fauna._targets(m, _weapon.ranged)
			for part in parts:
				var delta := Vector2(part.x, part.y) - actor
				if delta.length_squared() < nearest:
					nearest = delta.length_squared()
					dx = delta.x
					dy = delta.y
			if cfg.pilot == "dodge" and m.state == "charge" and m.timer < .40: jump = true
		# Same approach path across builds. Only target state, never the
		# weapon's reach or nominal damage, determines this steering.
		if absf(dx) > 23: steer = int(signf(dx))
		if absf(dx) > 1: fallback = Vector2(signf(dx), 0)
		if _boss and dy < -29 and absf(dx) < 38: jump = true
		if _boss and foe.state == "resonance":
			var origin := center_of(room)
			steer = -1 if foe.mark_x > origin.x else 1
			if absf(actor.x - foe.mark_x) > 42: steer = 0
			jump = false
	return {"steer": steer, "jump": jump, "shot": fauna.assist(fallback) if strike_cooldown <= DT or (cfg.weapon=="arc" and cfg.alternate) else aim, "assist": true}


func step(manual: Dictionary = {}) -> void:
	if not outcome.is_empty(): return
	frame += 1
	_items()
	if fauna.mobs.is_empty():
		outcome = "clear"
		return
	var keys := manual if cfg.pilot == "manual" else _auto()
	if keys.get("jump", false) and grounded: _jump_buffer = .14
	jet_held=keys.get("jet",false)
	advance(DT, keys.get("steer", 0), keys.get("down", false), keys.get("winch", false),
		keys.get("mine", Vector2.ZERO), keys.get("shot", Vector2.ZERO), keys.get("assist", false))
	if hp <= 0: outcome = "dead"
	elif fauna.mobs.is_empty(): outcome = "clear"
	elif frame >= cfg.seconds * 60: outcome = "timeout"


func remaining() -> int:
	var total := 0
	for m in fauna.mobs: total += int(m.hp)
	return total


func result() -> Dictionary:
	var consumed := {}
	for id in Rules.ITEMS:
		consumed[id] = int(cfg.supplies[id]) - int(Game.s.consumables[id])
	var report := {
		"outcome": outcome if outcome else "running", "frames": frame,
		"seconds": snappedf(frame * DT, .000001), "ttk": snappedf(frame * DT, .000001) if outcome == "clear" else null,
		"first_hit_frame": meter.first_hit if meter.first_hit >= 0 else null,
		"shots": meter.shots, "landed": meter.landed, "contacts": meter.contacts,
		"hit_rate": snappedf(float(meter.landed) / maxi(1, meter.shots), .00001),
		"gem_procs":gem_procs,"gem_damage":gem_damage,"gem_healed":gem_healed,
		"damage_events": meter.hits, "damage": meter.dealt, "weapon_damage": meter.weapon_damage,
		"dps": snappedf(meter.dealt * 60.0 / maxi(frame, 1), .001),
		"target_start": initial_target, "target_left": remaining(), "kills": meter.kills,
		"misses": meter.shots - meter.landed, "target_attacks": meter.strikes, "target_charges": meter.motions, "broken_plates": meter.broken,
		"hp_start": start_hp, "hp_left": snappedf(hp, .001), "hp_lost": snappedf(taken, .001),
		"hp_repaired": snappedf(healed, .001), "air_left": snappedf(oxygen, .001),
		"air_used": snappedf(start_air + air_refill - oxygen, .001),
		"consumed": consumed, "item_rejections": rejected, "death_cause": death_cause,
		"sparks": view.emitted, "peak_particles": view.peak, "flashes": view.flashes,
		"enemy": {"tier": foe.tier, "speed_scale": foe.speed_scale, "damage_scale": foe.damage_scale,
			"attack_speed": foe.attack_speed, "health": foe.total},
		"spawn": {"pilot": coords(start_at), "target": coords(target_at)}, "profile": _weapon
	}
	if cfg.weapon in Arsenal.Magazines.FEEDS:
		var slot:Dictionary=Game.s.magazines[cfg.weapon]
		report.feed={"loaded":slot.loaded,"reserve":slot.reserve,"cycles":reloads,"remaining":snappedf(slot.wait,.001)}
		if cfg.weapon in Arsenal.Magazines.ORDERS:
			report.feed.initial=rounds_start
			report.feed.used=rounds_start-slot.loaded-slot.reserve
	if foe.has("ward"):
		report.ward = foe.ward
		report.ward_misses = foe.ward_miss
	if foe.has("plates"):
		report.plates_left = foe.plates.duplicate()
		report.skull_hp = foe.skull_hp
	if trace: report.events = timeline.duplicate(true)
	return report
