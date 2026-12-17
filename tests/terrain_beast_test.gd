extends Node
## Run the real terrain solver, AI and save codec at a fixed 60 Hz. Only
## the isolated liquid reaction tests replace a small patch with a fixture.
const Dive = preload("res://game/world/expedition.gd")
const Ecology = preload("res://game/world/dive_ecology.gd")
const DT := 1.0 / 60.0
var d
var checks := 0
var failed := 0


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0.0, 0.0, 0.0)
	_mole()
	_hard_stop()
	_fall()
	_water()
	_lava()
	_guardian()
	_legacy()
	if is_instance_valid(d):
		d.free()
	await Sound.shutdown()
	print("TERRAIN BEASTS · %d checks | %d failed" % [checks, failed])
	get_tree().quit(1 if failed else 0)


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		push_error(message)
		failed += 1


func _mount() -> void:
	d = Dive.new()
	d.size = Vector2(1440, 810)
	add_child(d)
	d.set_physics_process(false)


func _start(seed_id := 42) -> void:
	if is_instance_valid(d):
		d.free()
	Game.new_scenario("story", seed_id)
	Game.s.gear.rope = 3
	Game.go("base")
	check(Game.start_dive(), "New day permits a dive")
	_mount()


func _reload(legacy := false) -> void:
	d.sync_save()
	var snapshot := JSON.stringify(Game.s, "", false, true)
	var saved: Dictionary = Game.storage._as_ints(JSON.parse_string(snapshot))
	if legacy:
		for creature in saved.dive.foes:
			for extra in [Ecology.MEMORY, Ecology.MOLE_MEMORY, Ecology.HOT_MEMORY]:
				for key in extra:
					creature.erase(key)
	check(Game.storage._valid(saved), "Save passes the normal slot validator")
	d.free()
	Game.s = saved
	_mount()


func _find(kind: String, cell: Vector2i) -> Dictionary:
	for creature in d.fauna.mobs:
		if creature.kind == kind and Dive.tile_at(creature.p) == cell:
			return creature
	return {}


func _run(frames: int, terrain := false) -> void:
	for frame in frames:
		if terrain:
			d._step_terrain(DT)
		d.fauna.tick(DT)
		d.view.tick(DT)


func _player(cell: Vector2i) -> void:
	d.rope.center = Dive.center_of(cell)
	d._update_position()


func _mole() -> void:
	for seed_id in [11, 42, 43, 44]:
		_start(seed_id)
		var bank := Vector2i(8, 6)
		var floor_before:String=d.cave.tile(bank.x,bank.y+1)
		check(floor_before=="rock" and d.cave.tile(10,7)=="stone","The clay bank leads to the thick stone bed")
		var mole := _find("mole", bank)
		check(not mole.is_empty(), "Mole present on the far bank, seed %d" % seed_id)
		if mole.is_empty():
			continue
		_player(Vector2i(0, 6))
		d.drill_cell = Vector2i(0, 7)
		d.drill_part = 0.3
		_run(45)
		check(mole.echo == 0.0 and mole.state == "idle", "The starter shaft is out of earshot")
		_player(Vector2i(2, 6))
		d.drill_cell = Vector2i(3, 6)
		_run(1)
		d.drill_part = 0.0
		d.drill_cell = d.NONE
		check(mole.state == "dig" and mole.timer > 0.6, "Mole announces an excavation before opening the clay")
		var tile := Dive.tile_at(mole.target)
		var duration := float(mole.timer)
		check(tile == Vector2i(7, 6) and d.cave.tile(tile.x, tile.y) == "rock", "First cut is on an actual clay face")
		var count: int = d.fauna.mobs.size()
		_reload()
		mole = _find("mole", bank)
		check(d.fauna.mobs.size() == count and mole.state == "dig", "No duplicate dens on reload")
		check(is_equal_approx(mole.timer, duration) and Dive.tile_at(mole.target) == tile, "Committed drill survives reload")
		_player(Vector2i(0, 6))
		_run(48, true)
		check(not d.cave.solid(tile.x, tile.y), "Mole completes its saved excavation")
		check(Game.s.stats.get("mined", 0) == 0 and Game.s.bag.is_empty(), "No block loot or player mining credit")
		_run(245, true)
		check(d.cave.tile(6, 6) == "dense" or d.cave.tile(6, 9) == "dense", "Mole cannot mine the dense keystone")
		check(d.cave.tile(7, 5) != "rock", "A drill sound can route the mole around dense rock and drain the cistern")
		check(d.cave.tile(8,7)==floor_before and d.cave.solid(8,7),"Mole leaves the support below its den intact")
		for x in range(10,13):
			check(d.cave.tile(x,7)=="stone","Mole leaves the complete mineral bed to the east intact")


func _place_tile(cell: Vector2i, kind: String) -> void:
	var index: int = cell.y * d.cave.WIDTH + d.cave.HALF_WIDTH + cell.x
	d.cave._put(cell.x, cell.y, kind)
	if kind in ["water", "swamp", "lava"]:
		d.cave.physics.liquid[index] = d.cave.physics.FULL
	else:
		d.cave.physics.liquid.erase(index)


func _room() -> void:
	d.fauna.mobs.clear()
	_player(Vector2i(-6, 6))
	for y in range(3, 8):
		for x in range(-5, 6):
			_place_tile(Vector2i(x, y), "bedrock" if y == 7 or y == 3 else "air")


func _hard_stop() -> void:
	_start()
	_room()
	var start := Vector2i(0, 6)
	var end := Vector2i(3, 6)
	for kind in ["dense", "stone", "ore", "bedrock", "gate"]:
		_place_tile(Vector2i(1, 6), kind)
		check(Ecology.next_cell(d, start, end, false) == start + Vector2i.UP, "Mole goes over " + kind)
		check(not Ecology.soft(d, Vector2i(1, 6)), "Mole respects " + kind)
	for y in range(4, 7):
		_place_tile(Vector2i(1, y), "bedrock")
	check(Ecology.next_cell(d, start, end, false) == start, "Enclosed den does not tunnel through an indestructible wall")
	var mole: Dictionary = d.fauna.add("mole", start)
	_place_tile(Vector2i(1, 6), "rock")
	d.drill_cell = end
	d.drill_part = 0.19
	_run(8)
	check(mole.state == "dig", "Mole takes a direct path through soft rock")
	d.drill_cell = d.NONE
	_place_tile(Vector2i(1, 6), "dense")
	_run(60)
	check(d.cave.tile(1, 6) == "dense", "A replacement keystone is checked again before impact")
	check(d.cave.tile(d.cave.gate.x, d.cave.gate.y) == "gate", "Sealed chamber still closed")


func _fall() -> void:
	_start(44)
	d.fauna.mobs.clear()
	var prey: Dictionary = d.fauna.add("crab", Vector2i(6, 9))
	var mined := int(Game.s.stats.get("mined", 0))
	check(d.break_support(Vector2i(3, 6)), "Real cistern support opens")
	for frame in 120:
		d._step_terrain(DT)
	check(d.cave.tile(6, 9) == "dense", "Keystone lands in the crab's cell")
	check(prey.hp == 0 and not d.fauna.mobs.has(prey), "A falling block can kill the creature under it")
	check(Game.s.stats.kills == 1 and Game.count("meat", true) == 1, "Only one enemy reward for the falling column")
	check(Game.s.bag.size() == 1 and Game.s.stats.get("mined", 0) == mined, "No items from environmental destruction")
	_reload()
	check(Game.count("meat", true) == 1 and d.fauna.mobs.is_empty(), "A crushed enemy and its reward cannot duplicate")
	var golem: Dictionary = d.fauna.add("golem", Vector2i(5, 9))
	d.fauna.rock_hit(Vector2i(5, 9), "rock", 115.0)
	var hp := int(golem.hp)
	d.fauna.rock_hit(Vector2i(5, 9), "rock", 115.0)
	check(golem.stun > 0.0 and golem.hp == hp and hp < golem.total, "A scrape stuns, and its repeat contact is filtered")
	_run(18)
	d.fauna.rock_hit(Dive.tile_at(golem.p), "dense", 210.0)
	check(golem.hp == 0 and Game.count("crystal", true) == 1, "A separate dense impact can finish a golem")


func _water() -> void:
	_start()
	_room()
	_place_tile(Vector2i(0, 6), "water")
	_place_tile(Vector2i(1, 6), "stone")
	var crab: Dictionary = d.fauna.add("crab", Vector2i(0, 6))
	crab.state = "charge"
	crab.timer = 0.12
	_run(1)
	check(crab.state == "flee" and crab.exposed > 0, "Flood interrupts the crab's attack")
	_run(60)
	check(Dive.tile_at(crab.p) == Vector2i(1, 5), "Crab climbs onto the high dry bank")
	d.fauna._damage(crab, 6, false)
	check(crab.hp == crab.total - 12, "A retreating crab exposes its flank")
	_room()
	var cell := Vector2i(0, 4)
	_place_tile(cell, "water")
	var bat: Dictionary = d.fauna.add("bat", cell)
	var y0 := float(bat.p.y)
	bat.state = "charge"
	bat.timer = 0.08
	_run(22)
	check(bat.state == "soaked" and bat.p.y > y0 + 12, "A soaked bat drops out of flight")
	d.fauna._damage(bat, 4, true)
	check(bat.hp == bat.total - 8, "A soaked bat takes extra damage")
	_place_tile(cell, "air")
	_run(125)
	check(bat.exposed == 0 and bat.state != "soaked", "Wings dry after leaving the stream")


func _lava() -> void:
	_start(44)
	_room()
	var golem: Dictionary = d.fauna.add("golem", Vector2i(0, 6))
	_place_tile(Vector2i(2, 6), "lava")
	var x0 := float(golem.p.x)
	_run(68)
	check(golem.p.x > x0 + 10 and golem.state == "warm", "A cooling golem heads toward the exposed lava")
	_run(90)
	var cell := Dive.tile_at(golem.p)
	check(cell == Vector2i(2, 6) and not golem.cracked, "Lava restores the shell")
	_place_tile(cell, "water")
	golem.state = "charge"
	golem.timer = 0.78
	_run(20)
	check(golem.state == "stun" and golem.cracked, "Water quenches the shell, interrupting its beam")
	d.fauna._damage(golem, 7, true)
	check(golem.hp == golem.total - 14, "Cracked armor makes subsequent hits stronger")
	_place_tile(cell, "lava")
	_run(90)
	check(not golem.cracked and golem.heat > 0.82, "Golem hardens again after sustained heat")
	d.fauna._damage(golem, 7, false)
	check(golem.hp == golem.total - 21, "Hot armor no longer takes bonus damage")
	_place_tile(cell, "air")
	_run(150)
	check(golem.cracked, "Draining the pool also exposes the shell")


func _guardian() -> void:
	for seed_id in [43, 44]:
		_start(seed_id)
		var boss: Dictionary = d.fauna.guardian
		var gate: Vector2i = d.cave.gate
		var floor_y: int = d.cave.vault.y
		var side := signi(gate.x)
		var hp := int(boss.hp)
		d.fauna.rock_hit(Dive.tile_at(boss.p), "dense", 220.0)
		check(boss.hp == hp, "A remote boulder cannot kill the sealed guardian")
		Game.s.clues = 3
		d.cave.lift_pillars()
		_player(Vector2i(gate.x + side * 7, floor_y - 1))
		# Force only the attack input. Wait for the naturally travelling
		# emitter to pass the low firing angle behind this particular wall.
		for tick in 420:
			d.elapsed+=DT
			d.fauna.wyrm.pose(d,boss,DT)
			if absf(boss.p.x-Dive.center_of(gate).x)<38 and boss.p.y>d.fauna.wyrm.floor_y(d)-43:
				break
		d.fauna._prepare(boss)
		var targets: Array = d.fauna._supports(boss)
		check(boss.state == "charge" and targets.size() == 1, "Beam predicts a single support at the pillar")
		if targets.is_empty():
			continue
		var hit: Vector2i = targets[0]
		var before := float(d.hp)
		check(d.cave.solid(hit.x, hit.y), "Cover persists throughout the warning")
		d.fauna._strike(boss)
		check(not d.cave.solid(hit.x, hit.y) and d.hp == before, "The marked pillar shields this beam before breaking")
		_player(Vector2i(gate.x - side * 6, floor_y - 2))
		d.fauna._prepare(boss)
		var foot := Vector2i(gate.x - side * 6, floor_y)
		check(boss.pattern == "quake" and d.fauna._supports(boss).has(foot), "Quake marks the lower support")
		d.fauna._strike(boss)
		check(not d.cave.solid(foot.x, foot.y), "Quake exposes the dense cap to gravity")
		for frame in 50:
			d._step_terrain(DT)
		check(d.cave.tile(foot.x, foot.y) == "dense", "Fallen cap reappears as a drillable obstacle")
		check(d.cave.tile(foot.x, floor_y + 1) == "bedrock" and d.cave.tile(gate.x, gate.y) == "gate", "Solid boundary and seal survive both patterns")
		check(Game.s.bag.is_empty(), "Boss destruction grants no items")


func _legacy() -> void:
	_start(42)
	var count: int = d.fauna.mobs.size()
	_reload(true)
	_run(6)
	check(count == d.fauna.mobs.size(), "Old saves initialize behavior memory without inserting any creatures")
	for m in d.fauna.mobs:
		check(m.has("rock_guard") and m.has("exposed"), "Per-enemy memory upgraded")
