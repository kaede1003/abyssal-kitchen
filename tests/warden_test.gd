extends Node
## Real gate, ordinary weapons, ordinary damage, actual save codec. Only
## planet ID, three clues, and equipment are seeded before departure.
const HuntPilot = preload("res://tests/hunt_inputs.gd")
const Dive = preload("res://game/world/expedition.gd")
const Records = preload("res://game/field/records.gd")
const DT := 1.0 / 60.0
var d
var checks := 0
var failed := 0
var patterns := {}
var ident := ""


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0, 0, 0)
	var subset := PackedInt32Array()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--id="):
			for key in arg.trim_prefix("--id=").split(","):
				subset.append(int(key))
	for number in range(1, 17):
		if number == 14 or (not subset.is_empty() and number not in subset): continue
		_fight(number)
	if subset.is_empty():
		check(patterns.size() == 15, "All regional attacks are distinct")
	if subset.is_empty() or 9 in subset:
		_return_after_death()
	if is_instance_valid(d): d.free()
	await Sound.shutdown()
	print("WARDENS · %d checks | %d failed" % [checks, failed])
	get_tree().quit(1 if failed else 0)


func check(value: bool, reason: String) -> void:
	checks += 1
	if not value:
		failed += 1
		push_error(ident + " " + reason)


func _mount() -> void:
	d = Dive.new()
	d.size = Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)


func _reload() -> void:
	d.sync_save()
	var data: Dictionary = Game.storage._as_ints(JSON.parse_string(JSON.stringify(Game.s,"",false,true)))
	check(Game.storage._valid(data), "Save accepted by campaign codec")
	d.free()
	Game.s = data
	_mount()


func _enter(number: int) -> bool:
	if is_instance_valid(d): d.free()
	ident = "B%03d" % number
	var seed_id := 43 # The flooded vault keeps lava out of the damage assertions.
	Game.new_scenario("endless", seed_id)
	Game.s.warden = ident
	Game.s.clues = 3
	Game.s.gear.rope = 3
	Game.s.gear.armor = 4
	Game.s.gear.pack = 4
	Game.s.site_x = -10 if Dive.Caverns.vault_column(seed_id) < 0 else 10
	Game.go("base")
	check(Game.start_dive(), "Started from an endless world")
	_mount()
	return _reach()


func _reach() -> bool:
	for i in 1200:
		if d.fauna.boss_active: break
		d.advance(DT, 0, true, false, Vector2.DOWN)
	check(d.fauna.boss_active, "Entered the vault through the real shaft")
	return d.fauna.boss_active


func _charge() -> bool:
	for i in 330:
		var m: Dictionary = d.fauna.guardian
		if m.is_empty(): break
		if m.state == "charge" and m.timer <= 0.84: return true
		d.advance(DT,0,true)
	check(false, "Received a readable wind-up")
	return false


func _fight(number: int) -> void:
	if not _enter(number) or not _charge(): return
	var m: Dictionary = d.fauna.guardian
	var rig = d.fauna.wyrm
	var record := Records.row(ident)
	check(rig.id == ident and d.fauna.boss_name() == record.name, "Identity and HUD agree")
	check(d.hud._regions.boss.tooltip_text.contains(record.name), "Hover identifies current encounter")
	if number==2:
		check(m.lanes.is_empty() and m.has("carapace") and m.duration>1., "Only the shell movement winds up")
	else:check(m.lanes.size() >= 1 and m.duration > 1.0, "Warning geometry is armed")
	check(not Game.s.book.seen.has(record.relicId) and not Game.s.book.seen.has(record.decorId), "No rewards at discovery")
	patterns[m.pattern] = true
	var aim: Vector2 = m.target
	var body: Vector2 = m.p
	var before: float = d.hp
	var checkpoint: float = m.timer
	var line_count: int = m.lanes.size()
	_reload()
	m = d.fauna.guardian
	check(is_equal_approx(checkpoint,m.timer) and m.p.is_equal_approx(body) and m.target.is_equal_approx(aim), "Pose and aim survive a save")
	check(m.lanes.size()==line_count and m.fired==0 and m.warden==ident, "All delayed lanes restored")
	# Keep the same down input as _charge across both reloads. Releasing
	# it in the flooded vault floats the pilot clear of the narrow beams.
	for frame in 130:
		d.advance(DT, 0, true)
		if m.state == "strike" and m.fired: break
	check(m.fired != 0, "First volley fires")
	check(d.actor.is_equal_approx(aim), "Pilot stays on the marked spot until impact")
	_reload()
	m = d.fauna.guardian
	var bits: int = m.fired
	var once: float = d.hp
	for frame in 78: d.advance(DT, 0, true)
	check((m.fired & bits) == bits, "Applied impacts stay consumed")
	check(d.hp < before, "Standing still in the marked attack takes damage. Aim %s actor %s" % [aim,d.actor])
	check(once == before or d.hp == once, "A committed attack cannot damage twice across reload")
	if number==2:
		# Recover from the first launch before the next roll reaches us.
		# Holding down until the next commitment leaves the pilot pinned
		# against the bank with a full horizontal rope to take up.
		for frame in 360:
			if m.state=="charge" and m.timer<=.84:break
			d.advance(DT,0,false,d.actor.y>d.fauna.wyrm.origin.y-108.)
		check(m.state=="charge","Recovered for the second folding sequence")
	elif not _charge(): return
	m = d.fauna.guardian
	before = d.hp
	for frame in 38: d.advance(DT, 0, false, number!=2 or d.actor.y>d.fauna.wyrm.origin.y-110.)
	d.jet_held=true
	for frame in 17:d.advance(DT)
	check(d.suspended, "Operator thrust works during an armed attack")
	d.jet_held=false
	for frame in 63:d.advance(DT,0,false,d.actor.y>d.fauna.wyrm.origin.y-112. if number==2 else d.vel.y>18.0)
	if number not in [5, 8, 10, 13]:
		check(d.hp == before, "Winch escapes the active floor band or locked target %s actor %s" % [m.target, d.actor])
	var escaped := false
	var late := false
	var parried := false
	var was_hit := false
	var blade := number % 2 == 1
	if not blade: d.swap_weapon()
	for frame in 1900:
		if Game.s.boss_dead or d.hp <= 0.0: break
		m = d.fauna.guardian
		late = late or m.phase2
		parried = parried or m.brace
		escaped=escaped or m.ward==2
		var prior: int = m.hp
		HuntPilot.run(d,DT)
		was_hit = was_hit or prior > int(m.hp)
	check(escaped,"Moving outside the committed resonance causes the shell to shatter")
	check(was_hit and late, "Normal strikes reach the second phase")
	if blade: check(parried, "Close-range strikes can parry")
	print(ident, " ", record.name, " ", Game.s.weapon, " defeated ", Game.s.boss_dead, " hp ", d.hp, " phase2 ", late)
	check(Game.s.boss_dead and d.fauna.guardian.is_empty(), "Actual weapon damage defeats the guardian")
	if not Game.s.boss_dead: return
	check(Game.s.bag.get("core",0)==1, "Core awarded once")
	check(Game.s.book.seen.has(ident) and Game.s.book.seen.has(record.relicId) and Game.s.book.seen.has(record.decorId), "Named relic and decoration awarded")
	var found := false
	for medal in Records.db().medals:
		if medal.metric == "boss" and medal.link == ident:
			found = Game.s.book.earned.has(medal.id)
	check(found, "Corresponding medal unlocked")
	_reload()
	check(d.fauna.guardian.is_empty() and Game.s.boss_dead and Game.s.bag.get("core",0) == 1, "Victory persists without a duplicate boss")
	check(Game.s.book.seen.has(record.relicId) and Game.s.book.seen.has(record.decorId), "Loot persists")


func _return_after_death() -> void:
	if not _enter(9) or not _charge(): return
	d.swap_weapon()
	d.advance(DT, 0, false, false, Vector2.ZERO, d.fauna.assist(Vector2.RIGHT), true)
	var health: int = d.fauna.guardian.hp
	check(health < d.fauna.guardian.total, "First sortie injured the foe")
	for i in 2800:
		if d.hp <= 0: break
		d.advance(DT)
	check(d.card == "death" and not Game.s.boss_dead, "A missed encounter can actually kill the player")
	check(not Game.s.book.seen.has("K009"), "Death confers no trophy")
	d._finish(true)
	d.free()
	check(Game.start_dinner(), "Clone reaches dinner")
	Game.finish_dinner({"served": 1})
	check(Game.start_dive(), "A new day permits another sortie")
	_mount()
	check(d.fauna.guardian.hp == health and d.fauna.wyrm.id == ident, "A clone faces the same damaged boss")
	if not _reach(): return
	for i in 1500:
		if Game.s.boss_dead or d.hp <= 0: break
		HuntPilot.run(d,DT)
	check(Game.s.boss_dead and Game.s.book.seen.has("K009"), "Rematch earns the relic")
