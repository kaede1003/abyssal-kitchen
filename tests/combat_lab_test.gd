extends Node
## Real-physics acceptance tests. Never force an attack's outcome by writing
## post-spawn health, damage or armour flags directly.
const Rules = preload("res://tests/combat_lab/config.gd")
const Batch = preload("res://tests/combat_lab/batch.gd")
const Trial = preload("res://tests/combat_lab/trial.gd")
const Deck = preload("res://tests/combat_lab/deck.gd")
var checks := 0
var failures := 0

func _ready() -> void:
	Game.test_mode = true
	Game.playing = false
	Sound.set_levels(0, 0, 0)
	call_deferred("_tests")


func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("COMBAT_LAB_FAIL " + description)


func _tests() -> void:
	_validation()
	_controlled()
	_boss()
	_items()
	_widgets()
	print("COMBAT_LAB_TEST checks=%d failed=%d" % [checks, failures])
	get_tree().quit(1 if failures or checks < 50 else 0)


func _run(patch: Dictionary) -> Dictionary:
	var error := Rules.validate(patch)
	check(error.is_empty(), "fixture validity: " + error)
	var r := Batch.operate(self, Rules.resolve(patch), true)
	check(r.target_start - r.target_left == r.damage, "conservation of enemy HP")
	check(is_equal_approx(snappedf(r.hp_start - r.hp_lost + r.hp_repaired, .01), snappedf(r.hp_left, .01)), "player HP balance")
	check(r.landed <= r.shots and r.frames > 0 and r.outcome != "running", "bounded trial")
	return r


func _validation() -> void:
	for bad in [{"seed": -2}, {"seconds": 99.2}, {"target": "B000"}, {"parts": ["ward", "ward"]},
			{"tuning": {"power": "3"}}, {"tuning": {"guard": 1}}, {"target": "B014", "health": 6},
			{"fx": {"duration": 0}}, {"events": [{"frame": 1000, "use": "med"}]}, {"power": 9},
			{"supplies": {"med": -1}}, {"cover": true, "distance": 1.5}]:
		check(not Rules.validate(bad).is_empty(), "invalid config accepted: " + str(bad))
	for bad in [{"base": {"pilot": "manual"}}, {"seeds": []}, {"builds": [{"target": "B003"}]},
			{"scenarios": [{"weapon": "lance"}]}, {"seeds": range(300)}, {"trace": 1}]:
		check(Rules.plan(bad).has("error"), "invalid matrix accepted")
	check(Batch.flags(["--config=a.json", "--out=a.json"]).has("error"), "overwrites input")
	check(Batch.flags(["--trace", "--trace"]).has("error"), "duplicate flags")
	var spec: Dictionary = Batch.parse_file("res://tests/combat_lab/example.json").data
	var before := JSON.stringify(spec)
	var plan := Rules.plan(spec)
	check(plan.runs.size() == 24, "matrix size")
	check(before == JSON.stringify(spec), "input mutated during planning")
	check(plan.runs[1].control and plan.runs[1].config.pilot == "hold" and plan.runs[1].config.still, "paired control")
	check(plan.runs[0].config.seed == plan.runs[2].config.seed and plan.runs[2].config.parts.size() == 2, "build pairing")
	var found := Rules.targets()
	check(found.size() == 24 and "E092" in found and "B014" in found and "B016" in found, "5 species, 3 elites and 16 bosses")


func _controlled() -> void:
	for sample in ["misses", "cover"]:
		var spec: Dictionary = Batch.parse_file("res://tests/combat_lab/" + sample + ".json").data
		var report := Batch.run(self, spec)
		check(not report.has("error"), "negative control matrix")
		check(report.runs[0].metrics.damage > 0, "unobstructed positive control " + sample)
		for row in report.runs.slice(1):
			var r: Dictionary = row.metrics
			check(r.shots > 0 and r.damage == 0 and r.landed == 0 and r.kills == 0,
				"phantom hit in %s %s" % [sample, row.scenario_name])
	var base := {"weapon": "pulse", "target": "golem", "still": true, "pilot": "hold", "count": 1,
		"health": 7, "distance": 3.0, "tuning": {"power": 103}}
	var over := _run(base)
	check(over.damage == 7 and over.frames == 1 and over.first_hit_frame == 1, "overkill counted as damage")
	check(over == _run(base), "same seed and input must replay bit-for-bit")
	var stats := []
	for id in Rules.Arsenal.WEAPONS:
		var c := {"weapon": id, "level": 2, "target": "golem", "count": 3, "distance": 1.25,
			"health": 900, "seconds": 1, "still": true, "pilot": "hold", "parts": ["focus"]}
		var r := _run(c)
		check(r.damage > 0 and r.profile.id == id and r.flashes > 0, "armed " + id)
		stats.append(r)
	check(stats[3].contacts > stats[3].shots and stats[4].contacts > stats[4].shots, "piercing and chain")
	for code in Rules.ELITES:
		var r := _run({"target": code, "health": 25, "weapon": "lance", "pilot": "hold", "seconds": 2})
		check(r.kills == 1 and r.target_start == 25, "elite spawn and reward: " + code)
	var compare := Batch.run(self, {"base": {"seconds": 2, "target": "golem", "distance": 4, "count": 1,
		"pilot": "hold", "still": true, "health": 1000}, "builds": [{"weapon": "pulse"},
		{"weapon": "pulse", "parts": ["overdrive"]}, {"weapon": "pulse", "fx": {"sparks": 0.0, "duration": 3.0}}],
		"control": false})
	var a: Dictionary = compare.runs[0].metrics
	var b: Dictionary = compare.runs[1].metrics
	var fx: Dictionary = compare.runs[2].metrics
	check(a.spawn == b.spawn and b.shots > a.shots and b.damage > a.damage, "same chamber, different equipment")
	check(fx.sparks == 0 and a.sparks > 0 and fx.damage == a.damage and fx.shots == a.shots, "visual invariance")


func _boss() -> void:
	var cfg := {"target": "B014", "seed": 42, "weapon": "pulse", "level": 3, "pilot": "chase",
		"armor": 3, "seconds": 30, "med_threshold": 25}
	var r := _run(cfg)
	check(r.broken_plates == 6 and r.plates_left.count(0) == 6 and r.skull_hp == 0, "all six sections and skull")
	check(r == _run(cfg), "moving boss trace must be deterministic")
	check(r.ward == 2 and r.outcome == "clear" and r.target_left == 0, "break resonance by leaving mark")
	var broken := {}
	for e in r.events:
		if e.event == "break":
			check(not broken.has(e.section), "same plate broke twice")
			broken[e.section] = e.frame
		if e.event == "contact" and e.loss > 0:
			check(e.section >= -1 and (e.section >= 0 or broken.size() == 6), "invisible contact or early skull damage")
	check(broken.size() == 6, "trace lost plate changes")
	var idle := _run({"target": "B014", "seconds": 4, "pilot": "idle", "health": 110})
	check(idle.damage == 0 and idle.target_left == 110 and idle.broken_plates == 0 and idle.plates_left.reduce(func(n, v): return n + v, idle.skull_hp) == 110,
		"untouched worm lost life")
	# Aim at a real plate from the opposite side of a physical wall.
	# The active plate behind us stays visible, but must not attract the ray.
	var wall := Trial.new()
	wall.configure({"target": "B014", "still": true, "distance": 10.0, "cover": true,
		"seconds": 1, "pilot": "manual", "weapon": "lance", "seed": 42}, true)
	add_child(wall)
	# A wrapped serpent can extend a different body part in front of cover.
	# Check the geometry first, so a legitimate hit cannot fail this test.
	var aim := Vector2.ZERO
	for raw in wall.meter.wyrm.targets(wall.foe, wall.actor, true):
		var point := Vector2(raw.x, raw.y)
		if wall.meter.wyrm.section(point) < 0 or wall.meter._visible(wall.actor, point): continue
		if wall.cave.solid(wall.tile_at(point).x, wall.tile_at(point).y): continue
		var axis := wall.actor.direction_to(point)
		var end := wall.meter._trace(wall.actor, axis, wall.weapon_stats().reach)
		if wall.actor.distance_to(end) >= wall.actor.distance_to(point) - raw.z: continue
		var clear := true
		for circle in wall.meter._targets(wall.foe, true):
			var p := Vector2(circle.x, circle.y)
			if Geometry2D.get_closest_point_to_segment(p, wall.actor, end).distance_to(p) <= circle.z:
				clear = false
		if clear:
			aim = axis
			break
	check(not aim.is_zero_approx(), "wall fixture has no isolated hidden plate")
	for i in 60: wall.step({"shot": aim})
	check(wall.meter.shots > 0 and wall.meter.dealt == 0 and wall.meter.broken == 0, "B014 behind bedrock")
	wall.free()


func _items() -> void:
	var r := _run({"seconds": 1, "pilot": "idle", "still": true, "target": "golem", "count": 1,
		"distance": 2.0, "hp_pct": 20, "air_pct": 20, "health": 100,
		"events": [{"frame": 1, "use": "med"}, {"frame": 1, "use": "air"},
			{"frame": 17, "use": "air"}, {"frame": 35, "use": "bomb"}]})
	check(r.item_rejections == 1 and r.consumed == {"air": 1, "med": 1, "bomb": 1}, "supply cooldown/consumption")
	check(r.hp_repaired > 0 and r.air_left > 50 and r.damage == 44 and r.weapon_damage == 0, "supply effects")
	var dead := _run({"pilot": "idle", "hp_pct": 1, "air_pct": 0, "seconds": 2, "still": true})
	check(dead.outcome == "dead" and dead.hp_left == 0 and not dead.death_cause.is_empty(), "safe death state")


func _widgets() -> void:
	var desk := Deck.new()
	desk.size = Vector2(1440, 810)
	add_child(desk)
	desk.build(Rules.resolve({"pilot": "manual"}))
	for i in 4: desk._panel.jump_to(i)
	var click := InputEventMouseButton.new()
	click.position = Vector2(573, 400)
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	get_viewport().push_input(click, true)
	desk._tick()
	check(not desk.paused and desk.trial.meter.shots == 1, "right click reaches playable chamber")
	click.pressed = false
	get_viewport().push_input(click, true)
	check(not desk._right, "release stops aim")
	desk._toggle()
	var key := InputEventKey.new()
	key.keycode = KEY_K
	key.pressed = true
	get_viewport().push_input(key, true)
	check(not desk.paused, "manual input starts lab")
	desk._panel.change("weapon", "arc", "", false)
	check(desk.dirty and desk.paused, "pending changes")
	desk._step_once()
	check(desk.paused and desk.trial.frame == 1 and desk.trial.cfg.weapon == "arc", "step applied draft")
	desk._toggle_pin()
	check(desk.same_arena() and desk.pin.metrics.frames == 1 and desk.pin.config.weapon == "arc", "pinned baseline")
	desk._panel.change("target", "B014", "", false)
	desk._panel.jump_to(1)
	desk.restart()
	check(not desk.same_arena() and desk.trial.foe.has("plates") and desk.trial.cfg.count == 1, "live enemy switch")
	desk._toggle()
	check(desk.paused and Game.test_mode and not Game.playing, "safe pause and no campaign save")
	desk.free()
