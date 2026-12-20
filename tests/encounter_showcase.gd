extends "res://tests/gate_endurance.gd"
## Follow the equipped test pilot from the surface into each continental
## vault. Sample the opening of the actual fight, including post-load HUD.
const SEEDS := [12,24,51,1,4,13,19,2,31,6,7,16,17,42,9,21]


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0,0,0)
	Game.storage.folder = "user://encounter-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var subset := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
		if arg.begins_with("--ids="): subset = arg.trim_prefix("--ids=").split(",")
		if arg.begins_with("--lang="): L10n.choose(arg.trim_prefix("--lang="))
		if arg == "--large": Game.settings.large_text = true
	if not shots.is_empty(): DirAccess.make_dir_recursive_absolute(shots)
	for index in SEEDS.size():
		proof.expected = "B%03d" % (index + 1)
		if not subset.is_empty() and not proof.expected in subset: continue
		planet = SEEDS[index]
		if _reach() and proof.prepare(self):
			await _sample_fight()
		if is_instance_valid(d): d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("ENCOUNTER PREVIEW · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures > 0))


func _sample_fight() -> void:
	var m: Dictionary = d.fauna.guardian
	var captured := {}
	for frame in 1080:
		if not d.fauna.boss_active or d.hp <= 0: break
		Driver.run(d, DT)
		var moment := ""
		if not captured.has("tell") and not m.get("tell","").is_empty() and frame > 6:
			moment = "tell"
		elif not captured.has("open") and m.get("opening",0.) > .0:
			moment = "open"
		elif not captured.has("strike") and frame > 185 and m.state == "strike":
			moment = "strike"
		elif not captured.has("hit") and frame > 150 and d.firing > 0 and m.hurt > .03:
			moment = "hit"
		if moment.is_empty(): continue
		captured[moment] = frame
		check(d.hud._in_battle and d.hud._battle_key == proof.expected, "Live identity in HUD")
		check(d.hud._regions.boss.visible, "Active meter")
		if not shots.is_empty():
			d.view.tick(0)
			d.hud.tick(0)
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			var target := shots.path_join(proof.expected + "-" + moment + ".png")
			check(image.save_png(target) == OK, "Save " + target)
		if captured.size() == 4: break
	print("ENCOUNTER ",proof.expected," ",captured," hp ",d.hp," damage ",m.total-m.hp)
	check(d.hp > 0 and m.total > m.hp, "Pilot survives and lands a hit")
	check(captured.has("tell") or captured.has("open"), "Encounter offers a counter")
