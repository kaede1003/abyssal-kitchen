extends Node
## Deterministic checks against the same fixed-step simulation used in play.
## Run with godot --headless res://tests/expedition_test.tscn.

const HuntPilot = preload("res://tests/hunt_inputs.gd")
const Dive = preload("res://game/world/expedition.gd")
const DT := 1.0 / 60.0
var errors := 0
var checks := 0
var d


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0, 0, 0)
	_first_trip()
	_shaft()
	_jet()
	_gravity()
	_supplies()
	_clone()
	_vault()
	_hover_interface()
	await Sound.shutdown()
	print("EXPEDITION · %d checks | %d failed" % [checks, errors])
	get_tree().quit(1 if errors else 0)


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		push_error(label)
		errors += 1


func _enter() -> void:
	d = Dive.new()
	d.size = Vector2(1440, 810)
	add_child(d)
	d.set_physics_process(false)


func _start(seed_id: int, rope_level := 1, parking := 0) -> void:
	Game.new_scenario("story", seed_id)
	Game.s.gear.rope = rope_level
	Game.s.site_x = parking
	Game.go("base")
	check(Game.start_dive(), "Start expedition from surface")
	_enter()


func _reload() -> void:
	d.sync_save()
	# Real saves rehydrate all whole numbers, including whole-valued
	# simulation times, as integers.
	var encoded := JSON.stringify(Game.s, "", false, true)
	var state: Dictionary = Game.storage._as_ints(JSON.parse_string(encoded))
	check(Game.storage._valid(state), "Expedition snapshot passes storage validation")
	d.free()
	Game.s = state
	_enter()


func _key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	d._unhandled_input(event)


func _down(steps: int) -> void:
	for i in steps:
		d.advance(DT, 0, true, false, Vector2.DOWN)


func _attack(steps: int) -> void:
	for i in steps:
		d.advance(DT, 0, false, false, Vector2.ZERO, d.fauna.assist(Vector2.RIGHT), true)


func _back_to_base() -> void:
	_key(KEY_R)
	check(d.card == "return", "R asks before ending the daylight shift")
	_key(KEY_ENTER)
	for i in 50:
		d._physics_process(DT)
	check(Game.s.phase == "base" and Game.s.evening, "Recall ends at evening surface")
	d.free()


func _first_trip() -> void:
	_start(42)
	d.advance(DT)
	var start: Vector2 = d.actor
	_key(KEY_SPACE)
	for i in 10:
		d.advance(DT)
	check(d.actor.y < start.y - 10, "Jump leaves the floor")
	for i in 65:
		d.advance(DT)
	check(d.actor.is_equal_approx(start), "Gravity and surface collision")
	for i in 180:
		_down(1)
		if d.depth >= 5 and d.grounded:
			break
	check(d.depth >= 6 and d.depth <= 8, "Starter chamber reached by drilling")
	check(Game.count("cap", true) == 1 and Game.count("ore", true) == 1, "Food and metal in first shaft")
	check(Game.count("ore") == 0, "Nothing banked before return")
	check(d.oxygen < d.air_max and d.rope.length > 0, "Air and length spent")
	_attack(140)
	check(Game.count("meat", true) >= 1 and Game.s.stats.get("kills", 0) > 0, "Automatic melee collects crab meat")
	var oxygen: float = d.oxygen
	_key(KEY_M)
	_down(40)
	check(d.card == "map" and d.oxygen == oxygen, "Survey pauses hazards")
	_key(KEY_TAB)
	check(d.card == "", "Tab closes the map opened by M")
	_key(KEY_TAB)
	check(d.card == "map", "Tab opens the expanded survey")
	_key(KEY_B)
	check(d.card == "pack", "Survey and pack can switch directly")
	d.drop_one("ore")
	check(Game.count("ore", true) == 0 and d.caches.size() == 1, "Drop one item on the current tile")
	check(d.handle_back() and d.card == "", "Escape closes the pack first")
	_key(KEY_E)
	check(Game.count("ore", true) == 1 and d.caches.is_empty(), "E takes the supply crate once")
	var old_pos: Vector2 = d.actor
	var explored: PackedByteArray = d.seen.duplicate()
	var foes: int = d.fauna.mobs.size()
	var cargo: Dictionary = Game.s.bag.duplicate()
	_reload()
	check(d.actor.is_equal_approx(old_pos) and is_equal_approx(oxygen, d.oxygen), "Resume at the same place with the same oxygen")
	check(d.cave.tile(0, 0) == "air" and d.fauna.mobs.size() == foes, "No terrain rollback or monster duplication")
	check(d.seen == explored, "Discovered survey cells persist")
	check(Game.s.bag == cargo, "Carried resources round-trip")
	_key(KEY_R)
	check(d.handle_back() and not Game.s.evening and Game.s.bag == cargo, "Cancelling recall preserves the day and cargo")
	_back_to_base()
	check(Game.count("ore") == 1 and Game.count("meat") >= 1 and Game.s.bag.is_empty(), "Recall transfers once")
	check(not Game.start_dive(), "No second daytime trip before dinner")


func _shaft() -> void:
	_start(43)
	_down(80)
	for i in 36:
		d.advance(DT, 1, false, false, Vector2.RIGHT)
	_down(76)
	check(d.rope.bends.size() > 1, "Tether bends around a drilled corner")
	check(d.rope.length > d.actor.distance_to(d.rope.anchor), "Each bend consumes cable")
	var p: Vector2 = d.actor
	_reload()
	check(d.actor.distance_to(p) < 0.05, "Bent tether survives a save boundary")
	var clear := true
	for i in 295:
		d.advance(DT, 0, false, true)
		clear = clear and d.rope.fits(d.actor)
	check(clear and d.actor.distance_to(d.rope.anchor) < 0.05, "Winch reverses bends without cutting through solid tiles")
	for i in 30:
		d.advance(DT)
	check(d.depth == 0, "Brake holds the diver over an open shaft")
	_down(475)
	check(d.rope.length <= d.rope.max_length + 0.01 and d.depth <= 24, "Base tether enforces depth cap")
	check(d.rope.max_length - d.rope.length < 1.0, "Full-length cable reachable")
	d.free()


func _supplies() -> void:
	_start(44)
	var med: int = Game.s.consumables.med
	_key(KEY_1)
	check(Game.s.consumables.med == med, "Full health does not waste a medical pack")
	d.hurt(40, d.actor, "test")
	_key(KEY_1)
	check(d.hp == d.hp_max and Game.s.consumables.med == med - 1, "Medical pack restores health")
	_down(60)
	d.oxygen = 10.0
	_key(KEY_2)
	check(d.oxygen > 70.0 and Game.s.consumables.air == 0, "Reserve air")
	_down(24)
	var mined := int(Game.s.stats.get("mined", 0))
	var bombs: int = Game.s.consumables.bomb
	_key(KEY_3)
	check(Game.s.consumables.bomb == bombs - 1 and d.active_bombs.size() == 1 and int(Game.s.stats.get("mined", 0)) == mined, "KEY_3 drops a countdown fuse bomb without instant detonation")
	for _b in 165:
		d.advance(DT)
		if d.active_bombs.is_empty():
			break
	check(d.active_bombs.is_empty() and Game.s.stats.mined > mined, "Blast excavates after countdown and consumes one bomb")
	_key(KEY_Q)
	check(Game.s.weapon == "pulse", "Weapon switch")
	Game.s.bag.clear()
	Game.carry("stone", 16)
	d.award("ore", 1, d.actor)
	check(d.caches.size() == 1 and Game.count("ore", true) == 0, "Excess mass leaves a crate")
	Game.s.bag.clear()
	Game.carry("cap", 24)
	d.collect_cache()
	check(d.caches.size() == 1 and Game.count("ore", true) == 0, "Excess volume keeps the crate intact")
	Game.s.bag.clear()
	d.collect_cache()
	check(d.caches.is_empty() and Game.count("ore", true) == 1, "Make room then claim the crate")
	d.free()


func _jet() -> void:
	_start(42)
	_down(72)
	_key(KEY_F)
	for i in 12:d.advance(DT)
	check(not d.jet_held and is_equal_approx(d.jet_fuel,d.JET_CAPACITY),"Cancelled F key does not fire jetpack")
	_key(KEY_F,false)
	var y:float=d.actor.y
	var air:float=d.oxygen
	_key(KEY_W)
	for i in 38:d.advance(DT)
	check(d.jet_fuel<d.JET_CAPACITY and d.actor.y<y,"Jet lifts the pilot on W")
	check(d.oxygen<air,"Jet does not pause oxygen use")
	var fuel:float=d.jet_fuel
	_reload()
	check(not d.jet_held and is_equal_approx(d.jet_fuel,fuel),"No held key or fuel refill on load")
	var pos:float=d.actor.y
	for i in 80:d.advance(DT)
	check(d.actor.y>pos and not d.suspended,"An unsupported pilot falls after release")
	_key(KEY_W)
	d.advance(DT,0,false,true)
	check(not d.suspended and d.climbing,"Winch takes priority")
	d.free()


func _gravity() -> void:
	_start(42)
	_down(76)
	for i in 17: d.advance(DT, 0, false, true)
	var y: float = d.actor.y
	for i in 7: d.advance(DT)
	var before: float = d.vel.y
	var air: float = d.actor.y
	check(air > y and before > 0. and not d.grounded, "Release pays out under gravity")
	d.advance(DT, 0, false, true)
	check(d.actor.y > air and d.vel.y > 0., "Tapping the reel cannot stop free fall")
	for i in 18: d.advance(DT, 0, false, i % 3 == 0)
	check(d.actor.y > air + 8. and not d.suspended, "Short reel pulses cannot hover")
	d.free()


func _clone() -> void:
	_start(45)
	_down(62)
	d.hp = 8.0
	d.oxygen = 0.1
	var bag: Dictionary = Game.s.bag.duplicate()
	for i in 85:
		d.advance(DT)
	check(not bag.is_empty() and d.card == "death" and d.death_cause == "氧气耗尽", "Asphyxia opens clone recovery")
	check(Game.s.bag.is_empty() and Game.s.world.lost.size() == 1, "Cargo remains underground")
	var lost: Dictionary = Game.s.world.lost[0].duplicate()
	_reload()
	check(d.card == "death" and d.caches.size() == 1, "Reload during death cannot copy the haul")
	_key(KEY_ENTER)
	d.free()
	check(Game.s.phase == "base" and Game.s.debrief.dead and Game.s.achievements.has("clone"), "Clone chamber returns to surface")
	check(Game.start_dinner(), "Can run dinner after death")
	Game.finish_dinner({"served": 1})
	check(Game.start_dive(), "Can depart next day")
	_enter()
	for i in 50:
		d.advance(DT)
	check(d.depth == 0, "No automatic fall into yesterday's hole")
	check(d.caches.size() == 1 and d.caches[0].items == bag and d.caches[0].x == lost.x and d.caches[0].y == lost.y, "Cache survives overnight at death coordinates")
	for i in 220:
		if d.near_cache >= 0:
			break
		_down(1)
	_key(KEY_E)
	d.sync_save()
	check(d.caches.is_empty() and Game.s.world.lost.is_empty(), "Recovery removes the marker")
	check(Game.s.achievements.has("recover") and Game.count("ore", true) >= int(bag.get("ore", 0)), "Cargo actually recovered")
	_back_to_base()


func _vault() -> void:
	_start(43, 3, -10)
	Game.s.clues = 2
	var gate: Vector2i = d.cave.gate
	var reached:=0
	for i in 1150:
		_down(1)
		if d.depth>=gate.y and d.grounded:
			reached=i+1
			break
	print("Locked gate reached on step ",reached," depth ",d.depth," exposure ",d.exposure)
	check(reached>0 and d.depth == gate.y and d.cave.tile(gate.x, gate.y) == "gate", "The third guest clue gates the vault")
	_key(KEY_3)
	check(d.cave.tile(gate.x, gate.y) == "gate", "Bomb cannot bypass a seal")
	Game.add_clue()
	_key(KEY_Q)
	_down(130)
	# A breached seal can now contain flowing water, swamp or magma.
	var breached: bool = d.depth > gate.y and d.fauna.boss_active
	for offset in range(-2, 3):
		breached = breached and not d.cave.solid(gate.x + offset, gate.y)
	check(breached, "Crystal key and drill open all five cells and the diver enters the vault")
	check(Game.s.achievements.has("deep"), "Depth reward")
	for i in 125:
		if d.fauna.guardian.state == "charge":
			break
		d.advance(DT)
	check(d.fauna.guardian.state == "charge", "Boss telegraphs an attack")
	_reload()
	check(d.fauna.guardian.state == "charge", "Boss windup resumes after reload")
	var before: int = d.fauna.guardian.hp
	var opening: Vector2 = d.actor
	_attack(1)
	check(d.fauna.guardian.hp == before - 3 * int(Game.attr("pulse")), "Pulse hits the charging weak point")
	Game.carry("cap", 99)
	var saw_quake := false
	var evaded := false
	var movement := 0.0
	for i in 1850:
		if Game.s.boss_dead or d.hp<=0:
			break
		if d.fauna.guardian.pattern == "quake" and d.fauna.guardian.state == "charge":
			saw_quake = true
		evaded = evaded or d.fauna.guardian.ward==2
		movement = maxf(movement,opening.distance_to(d.actor))
		HuntPilot.run(d, DT)
	check(saw_quake and evaded and movement>25, "Bolt and spike phases require real repositioning to break resonance")
	check(Game.s.boss_dead and Game.s.achievements.has("boss"), "Guardian can be defeated at base weapon level")
	var core_box: Dictionary = {}
	for entry in d.caches:
		if entry.items.has("core"):
			core_box = entry
	check(not core_box.is_empty(), "Full bag never destroys the unique core")
	if not core_box.is_empty():
		_reload()
		check(d.fauna.guardian.is_empty() and d.caches.has(core_box), "Restart cannot respawn a defeated guardian or remove its core")
		d.jet_held=false
		for i in 240:
			if d.near_cache >= 0 and d.caches[d.near_cache].items.has("core"):
				break
			var offset:Vector2=d.cache_pos(core_box)-d.actor
			var steer:=int(signf(offset.x)) if absf(offset.x)>6 else 0
			# Jet against buoyancy without winching sideways away from the core.
			d.jet_held=offset.y< -14 and d.vel.y> -65
			d.advance(DT,steer,offset.y>5,offset.y< -30 and d.jet_fuel<.01)
		d.show_card("pack")
		for i in 5:
			d.drop_one("cap")
		d.show_card("")
		_key(KEY_E)
		check(Game.count("core", true) == 1, "Recover unique core before picking up discarded food")
	_back_to_base()
	check(Game.count("core") == 1, "Core banked for engine repair")


func _hover_interface() -> void:
	var original: bool = Game.settings.hints
	Game.settings.hints = true
	_start(42)
	var sensor = d.hud._rail.get_child(0)
	var p: Vector2 = (d.actor - d.view.cam) * 3.0
	check(sensor._get_tooltip(p).is_empty(), "No movement prompt before pointer interaction")
	var motion := InputEventMouseMotion.new()
	motion.position = p
	d._input(motion)
	check(sensor._get_tooltip(p).is_empty(), "Hover tooltip popovers remain disabled over the diver")
	check(d.hud._regions.pack.tooltip_text == "" and d.hud._regions.pack.text == "" and d.hud._regions.map.tooltip_text == "",
		"Belt regions expose zero hover tooltip popovers")
	_key(KEY_M)
	var scanner = null
	for node in d.hud.find_children("*", "Control", true, false):
		if node is Dive.Hud.Journal.Scanner:
			scanner = node
	if check_scanner(scanner):
		var center: Vector2 = scanner.size * 0.5
		check(scanner._get_tooltip(center) == "", "Opening survey with a key does not create a hover")
		scanner._gui_input(motion)
		check(scanner._get_tooltip(center) == "", "Survey keeps hover tooltip popovers disabled on pointer movement")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		scanner._gui_input(click)
		check(scanner.overview and scanner.columns == d.cave.WIDTH, "Survey toggles the full planet cross-section")
	d.handle_back()
	Game.settings.hints = false
	d.hud.tick(0.2)
	check(sensor._get_tooltip(p).is_empty() and d.hud._regions.pack.tooltip_text == "",
		"Disabling hover hints keeps all field tooltips empty")
	Game.settings.hints = original
	d.free()


func check_scanner(scanner) -> bool:
	check(scanner != null, "Survey active")
	if scanner == null:
		return false
	check(scanner.columns < d.cave.WIDTH and scanner.pitch > 6, "New mines open at close range")
	return true
