extends Node
## godot --headless res://tests/bag_meter.tscn
## For live frames, use --resolution 1440x810 and -- out=/tmp/bag-meter
const Dive = preload("res://game/world/expedition.gd")
const LoadMeter = preload("res://game/world/dive_load_meter.gd")
var checks := 0
var errors := 0
var shots := ""


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		errors += 1


func _click(at: Vector2) -> void:
	var pos := (get_viewport().get_screen_transform() * at).round()
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	get_viewport().push_input(move, false)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = pos
		e.global_position = pos
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		e.pressed = pressed
		get_viewport().push_input(e, false)


func _shot(label: String) -> void:
	if shots.is_empty() or DisplayServer.get_name() == "headless":return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(label+".png")) == OK, label)


func _ready() -> void:
	Game.test_mode = true
	Game.settings.motion = false
	Game.settings.hints = true
	Game.settings.autopause = false
	Game.storage.folder = "user://bag-test-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):shots = arg.trim_prefix("out=")
	if not shots.is_empty():DirAccess.make_dir_recursive_absolute(shots)
	Sound.set_levels(0, 0, 0)
	Game.new_game("story", 42)
	Game.go("base")
	Game.start_dive()
	var d = Dive.new()
	d.size = Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	await get_tree().process_frame
	var targets: Dictionary = d.hud._regions
	var area: Rect2 = targets.pack.get_rect()
	check(area == LoadMeter.AREA, "Same paint and click footprint")
	check(Rect2(0,0,1440,810).encloses(area), "Fits canvas")
	check(not targets.medals.get_rect().intersects(area), "Achievement control remains clear")
	check(not d.hud.BOSS.intersects(area), "Boss meter remains clear")
	check(LoadMeter.levels() == Vector2.ZERO, "Empty pack")
	check(Game.carry("stone",13) == 13, "Partial load")
	check(LoadMeter.levels().is_equal_approx(Vector2(26./32.,13./24.)), "Separate units")
	check(LoadMeter.levels().x >= LoadMeter.WARNING and LoadMeter.levels().y < LoadMeter.WARNING, "Weight caution only")
	d.hud.tick(.3)
	await _shot("01-heavy")
	check(Game.carry("stone",4) == 3 and LoadMeter.levels().x == 1. and LoadMeter.levels().y < 1., "Mass limited")
	d.hud.tick(.3)
	await _shot("02-weight")
	Game.s.bag.clear()
	check(Game.carry("cap",25) == 24 and LoadMeter.levels().x < 1. and LoadMeter.levels().y == 1., "Volume limited")
	Game.settings.large_text = true
	d.fauna.boss_active = true
	d.hud.tick(.3)
	await _shot("03-capacity")
	check(targets.boss.visible and not targets.boss.get_rect().intersects(area), "Stays clear during an encounter")
	d.fauna.boss_active = false
	Game.s.bag.clear()
	Game.carry("spice",3)
	for locale in L10n.CODES:
		L10n._activate(locale)
		d.hud.tick(.3)
		var tip := L10n.t(targets.pack.tooltip_text)
		check(tip.contains("0.75") and tip.contains("24") and tip.contains("B"), "Precise hover detail "+locale)
		if locale not in ["zh_CN","zh_TW","ja"]:check(not tip.contains("背包") and not tip.contains("负重"), "Translated "+locale)
	L10n._activate("zh_CN")
	Game.settings.hints = false
	d.hud.tick(.3)
	check(targets.pack.tooltip_text.is_empty(), "Hints off")
	Game.s.gear.pack = 4
	check(LoadMeter.levels().is_equal_approx(Vector2(.75/86.,3./60.)), "Reacts to equipment")
	for offset in [Vector2(31,29),Vector2(118,19),Vector2(164,39),Vector2(222,30)]:
		_click(area.position + offset)
		check(d.card == "pack" and not d._left_held, "Pack opens with no leaked drill input")
		d.handle_back()
		check(d.card.is_empty(), "Close pack")
	d.free()
	await Sound.shutdown()
	print("BAG METER ",get_window().size," · ",checks," checks | ",errors," failed")
	get_tree().quit(int(errors>0))
