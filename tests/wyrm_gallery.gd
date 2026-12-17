extends Node
## Optional motion proof. Start with a three-clue, long-rope test character.
## The engine handles the dive, combat, winch, collision and actual rewards.
const Dive = preload("res://game/world/expedition.gd")
const DT := 1.0 / 60.0
var d
var path := ""
var seed_id := 43
var movie := false
var frames := 0


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0, 0, 0)
	path = ProjectSettings.globalize_path("user://wyrm")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			path = arg.trim_prefix("--shots=")
		if arg.begins_with("--seed="):
			seed_id = arg.trim_prefix("--seed=").to_int()
		if arg == "--movie":
			movie = true
	DirAccess.make_dir_recursive_absolute(path)
	Game.new_game("story", seed_id)
	Game.s.gear.rope = 3
	Game.s.clues = 3
	Game.s.site_x = -10 if Dive.Caverns.vault_column(seed_id) < 0 else 10
	Game.go("base")
	Game.start_dive()
	d = Dive.new()
	d.size = Vector2(1440, 810)
	add_child(d)
	d.set_physics_process(false)
	for i in 1100:
		if d.fauna.boss_active:
			break
		d.advance(DT, 0, true, false, Vector2.DOWN)
	if not d.fauna.boss_active:
		push_error("Could not reach the vault, stopped at %s" % d.actor)
		get_tree().quit(1)
		return
	print("arena seed ", seed_id, " HP ", d.hp, " actor ",d.actor)
	var last := {}
	for i in 780:
		var pulling: bool = i >= 258 and i < 300
		var shooting: bool = i >= 323 and not Game.s.boss_dead
		if i == 322 and Game.s.weapon != "pulse":
			d.swap_weapon()
		if i == 300:
			d.toggle_hover()
		if i == 325 and d.suspended:
			d.toggle_hover()
		var shot: Vector2 = d.fauna.assist(Vector2.RIGHT) if shooting else Vector2.ZERO
		d.advance(DT, 0, false, pulling, Vector2.ZERO, shot, true)
		if not d.card.is_empty():
			break
		if movie and i % 2 == 0:
			await _take("f-%04d" % frames)
			frames += 1
		var g: Dictionary = d.fauna.guardian
		if g.is_empty():
			await _take("defeat")
			for j in 40:
				d.advance(DT)
				if movie and j % 2 == 0:
					await _take("f-%04d" % frames)
					frames += 1
			break
		var name := ""
		if i == 47:
			name = "idle"
		if g.state == "charge" and float(g.timer) / g.duration < 0.21:
			name = g.pattern + "-warn"
		if g.state == "strike" and g.timer < 0.20:
			name = g.pattern + "-hit"
		if i == 305:
			name = "rope"
		if not name.is_empty() and not last.has(name):
			await _take(name)
			last[name] = true
			print(name, " actor ", d.actor, " jaw ", g.p, " hp ", g.hp, " timer ", g.timer)
	print("completed ",Game.s.boss_dead," HP ",d.hp, " actor ",d.actor," loot ", Game.s.bag)
	d.free()
	await Sound.shutdown()
	get_tree().quit(0 if Game.s.boss_dead else 1)


func _take(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var status := img.save_png(path.path_join(label + ".png"))
	if status != OK:
		push_error(error_string(status))
