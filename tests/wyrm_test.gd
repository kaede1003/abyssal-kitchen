extends Node
## Real fixed-step fights on both sides of the planet. These are isolated
## encounters: only clues and rope level are granted before drilling in.
const HuntPilot = preload("res://tests/hunt_inputs.gd")
const Dive = preload("res://game/world/expedition.gd")
const DT := 1.0 / 60.0
var d
var checks := 0
var failures := 0


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0, 0, 0)
	_telegraph_and_resume()
	_thrust_dodge()
	_armored_cover()
	_melee(43)
	_melee(44)
	_pulse()
	if is_instance_valid(d):
		d.free()
	await Sound.shutdown()
	print("WYRM · %d checks | %d failed" % [checks, failures])
	get_tree().quit(1 if failures else 0)


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _mount() -> void:
	d = Dive.new()
	d.size = Vector2(1440, 810)
	add_child(d)
	d.set_physics_process(false)


func _enter(seed_id: int) -> bool:
	if is_instance_valid(d):
		d.free()
	Game.new_scenario("story", seed_id)
	Game.s.gear.rope = 3
	Game.s.clues = 3
	Game.s.site_x = -10 if Dive.Caverns.vault_column(seed_id) < 0 else 10
	Game.go("base")
	check(Game.start_dive(), "Start a new dive")
	_mount()
	for i in 1100:
		if d.fauna.boss_active:
			break
		d.advance(DT, 0, true, false, Vector2.DOWN)
	check(d.fauna.boss_active, "Reach the open vault at seed %d" % seed_id)
	return d.fauna.boss_active


func _reload() -> void:
	d.sync_save()
	var text := JSON.stringify(Game.s, "", false, true)
	var save: Dictionary = Game.storage._as_ints(JSON.parse_string(text))
	check(Game.storage._valid(save), "Encounter state serializes through the campaign codec")
	d.free()
	Game.s = save
	_mount()


func _wait_for(pattern: String, timer: float) -> bool:
	for i in 330:
		var guard: Dictionary = d.fauna.guardian
		if guard.is_empty():
			return false
		if guard.state == "charge" and guard.pattern == pattern and guard.timer <= timer:
			return true
		d.advance(DT)
	return false


func _telegraph_and_resume() -> void:
	if not _enter(43):
		return
	check(_wait_for("laser", 0.66), "First attack is a clearly delayed beam")
	var g: Dictionary = d.fauna.guardian
	var aim: Vector2 = g.target
	var t := float(g.timer)
	var start: Vector2 = g.p
	var rig = d.fauna.wyrm
	var tip: Vector2 = rig.tip
	var vents: PackedVector2Array = rig.vents.duplicate()
	check(rig.spine.size() >= 21 and vents.size() >= 4, "A long articulated arc with exposed joints")
	var visible := true
	for point in vents:
		visible = visible and d.cave.tile(Dive.tile_at(point).x, Dive.tile_at(point).y) != "bedrock"
	check(visible, "Heat points stay inside the vault")
	_reload()
	g = d.fauna.guardian
	check(g.state == "charge" and is_equal_approx(g.timer, t), "Resume on the exact beat of the telegraph")
	check(g.target.is_equal_approx(aim) and g.p.is_equal_approx(start), "Reload cannot retarget a committed beam")
	d.fauna.wyrm.pose(d, g, 0.0)
	check(d.fauna.wyrm.tip.distance_to(tip) < 0.1, "The animated jaw is deterministic on reload")
	check(vents.size() == d.fauna.wyrm.vents.size(), "Reload preserves attackable segment count")
	if vents.size() == d.fauna.wyrm.vents.size():
		for i in vents.size():
			check(d.fauna.wyrm.vents[i].distance_to(vents[i]) < 0.1, "Rebuild a heat point from the pose, not a new random roll")
	var hit_joint := false
	for circle in d.fauna._preferred_targets(g,true):
		var point:=Vector2(circle.x,circle.y)
		var direction: Vector2 = (point - d.actor).normalized()
		if absf((g.p - d.actor).cross(direction)) < 32 or not d.fauna._visible(d.actor, point):
			continue
		var before := int(g.hp)
		d.fauna.attack(direction, true, false)
		hit_joint = g.hp == before - 3 * int(Game.attr("pulse"))
		if hit_joint:
			break
	check(hit_joint, "A shot through an exposed segment away from the head earns exactly one triple hit")
	var plate := int(g.hp)
	var hp := float(d.hp)
	for i in 20:
		d.advance(DT, 0, false, true)
	check(g.target.is_equal_approx(aim) and g.p.is_equal_approx(start), "Reeling does not drag the locked warning")
	for i in 24:
		d.advance(DT, 0, false, true)
	check(d.hp == hp, "Reeling clears the beam rather than taking unavoidable damage")
	check(g.state == "strike" and g.hp == plate, "An attack is resolved once")
	_reload()
	check(d.fauna.guardian.state == "strike" and d.fauna.guardian.hp == plate, "Impact phase also survives reload")
	hp = d.hp
	for i in 18:
		d.advance(DT)
	check(d.hp == hp, "The same blow cannot hit twice across a save")


func _thrust_dodge() -> void:
	if not _enter(43):
		return
	check(_wait_for("quake", 1.25), "Second wind-up marks three floor fractures")
	var hp := float(d.hp)
	var lock: Vector2 = d.fauna.guardian.target
	for i in 38:
		d.advance(DT, 0, false, true)
	var initial:float=d.jet_fuel
	d.jet_held=true
	for i in 16:d.advance(DT)
	check(d.suspended and d.jet_fuel<initial and d.actor.y < d.fauna.wyrm.floor_y(d) - 57.0, "Throttle spends fuel to escape the rising spikes")
	d.jet_held=false
	for i in 30:d.advance(DT)
	check(d.fauna.guardian.target.is_equal_approx(lock), "Quake stays on its original columns")
	check(d.hp == hp and d.fauna.guardian.after > 0, "A short thrust dodges the actual ground impact")
	var before := int(d.fauna.guardian.hp)
	_reload()
	check(not d.suspended and d.jet_fuel<initial and d.fauna.guardian.hp == before, "Save retains jet expenses and shared health")


func _armored_cover() -> void:
	if not _enter(43):
		return
	check(_wait_for("laser", 0.75), "Fresh attack committed")
	var g: Dictionary = d.fauna.guardian
	var lock: Vector2 = g.target
	var origin: Vector2 = g.p
	# The player may have kept falling since the beam was locked, especially
	# in flooded chambers. Place the fragment on the committed trajectory.
	var sample := minf(43.0,origin.distance_to(lock)*0.6)
	var wall := Dive.tile_at(origin.move_toward(lock, sample))
	var index: int = wall.y * d.cave.WIDTH + d.cave.HALF_WIDTH + wall.x
	d.cave.physics.install(d.cave, index, "dense")
	check(d.fauna._supports(g).has(wall), "Newly settled cover intercepts the already committed beam")
	var hp := float(d.hp)
	d.fauna._strike(g)
	check(d.hp == hp and not d.cave.solid(wall.x, wall.y), "New cover absorbs one beam and is destroyed")
	check(origin.distance_to(g.target) < origin.distance_to(lock), "Beam was shortened instead of piercing cover")
	var seal: Vector2i = d.cave.gate + Vector2i(3,0)
	g.target = Dive.center_of(seal)
	check(not d.fauna._supports(g).has(seal), "No attack can open the bedrock outside the gate")


func _melee(seed_id: int) -> void:
	if not _enter(seed_id):
		return
	check(Game.s.weapon == "blade", "Default blade equipped")
	var guarded := false
	var twice := false
	var prior := int(d.fauna.guardian.hp)
	var broken:=0
	var rejoined:=false
	for frame in 2600:
		if Game.s.boss_dead or d.hp <= 0.0:
			break
		HuntPilot.run(d,DT)
		var g: Dictionary = d.fauna.guardian
		if not g.is_empty():
			if "--trace" in OS.get_cmdline_user_args() and frame%40==0:
				var pin:Vector2=d.center_of(d.cave.vault)
				print(seed_id," ",frame," ",g.state," ",g.pattern," ",(d.actor-pin).round()," ",(g.p-pin).round()," ",d.hp,"/",g.hp," ",d.exposure)
			broken=maxi(broken,g.plates.count(0))
			if broken>0 and broken<6 and not rejoined:
				var plates: Array=g.plates.duplicate()
				var p: Vector2=g.p
				_reload()
				g=d.fauna.guardian
				check(g.plates==plates and g.p.is_equal_approx(p),"Save cannot regrow an intercepted plate or move the head")
				rejoined=true
			twice = twice or prior - g.hp == int(Game.attr("blade")) * 2
			prior = g.hp
			if not guarded and g.brace:
				guarded = true
				_reload()
				check(d.fauna.guardian.brace, "A successful close parry remains braced after reload")
	print("Blade ", seed_id, " HP ", d.hp, " dead ", Game.s.boss_dead, " remaining ", prior)
	check(broken==6 and rejoined,"All six armour groups must separate before the skull dies")
	check(twice, "Close-range cuts gain double damage during a wind-up")
	check(guarded, "The base blade can parry the final part of a wind-up")
	check(d.hp > 0.0 and Game.s.boss_dead, "The unmodified starter blade can defeat the beast")
	check(Game.count("core", true) == 1, "Victory awards a single core")


func _pulse() -> void:
	if not _enter(44):
		return
	Game.s.gear.pulse = 2
	d.swap_weapon()
	# A full pack cannot destroy the story-critical drop when the head is
	# high above the player. The core must come to rest near the floor.
	Game.carry("cap", 999)
	var dodged := false
	var late:=false
	for frame in 2600:
		if Game.s.boss_dead or d.hp <= 0.0:
			break
		var m: Dictionary = d.fauna.guardian
		if m.pattern=="quake" and m.state=="strike" and d.actor.y<d.fauna.wyrm.floor_y(d)-57:
			dodged=true
		late=late or (m.ward==2 and m.plates.count(0)==6)
		HuntPilot.run(d,DT)
	check(dodged, "Pulse user evades the marked ground attack")
	check(late,"Six severed armour groups and a shattered resonant shell")
	print("Pulse 44 HP ", d.hp, " dead ", Game.s.boss_dead)
	check(Game.s.boss_dead and d.hp > 0, "Starter pulse weapon also wins")
	var drops := 0
	for cache in d.caches:
		if cache.items.has("core"):
			drops += int(cache.items.core)
			check(cache.y >= d.cave.vault.y - 1, "The core is reachable from the floor")
			check(not d.cave.solid(cache.x, cache.y), "The core is clear of the supports")
	check(drops == 1 and Game.count("core", true) == 0, "A full pack creates exactly one core cache")
	_reload()
	check(d.fauna.guardian.is_empty() and Game.s.boss_dead, "Victory cannot respawn a defeated guardian")
