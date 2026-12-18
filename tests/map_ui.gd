extends Node
## Run headless for controls and data coverage. With a display pass
## -- --shots=/absolute/path to capture the same live dive at 1440 × 810.
const Dive = preload("res://game/world/expedition.gd")
const Journal = preload("res://game/world/dive_journal.gd")
const UI = preload("res://game/ui/ui.gd")
const ViewArt = preload("res://game/field/artwork.gd")
const STEP := 1.0 / 60.0
var shots := ""
var checks := 0
var errors := 0
var d


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(message)


func _ready() -> void:
	Game.test_mode = true
	Game.settings.motion = false
	Game.settings.hints = true
	Sound.set_levels(0, 0, 0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name() != "headless":
			shots = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	Game.new_scenario("story", 42)
	Game.go("base")
	check(Game.start_dive(), "Expedition begins")
	d = Dive.new()
	d.size = Vector2(1440, 810)
	d.theme = UI.make_theme()
	add_child(d)
	d.set_physics_process(false)
	for i in range(146):
		d.advance(STEP, 0, true, false, Vector2.DOWN)
		if d.grounded and d.depth >= 6:
			break
	await _test_chart()
	await _test_field_book()
	await _test_cargo()
	d.free()
	_recall()
	await Sound.shutdown()
	print("MAP UI · %d assertions · %d failed" % [checks, errors])
	get_tree().quit(int(errors > 0))


func save(tag: String) -> void:
	if shots.is_empty():
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	check(img.get_size() == Vector2i(1440, 810), "Full-resolution screenshot")
	check(img.save_png(shots.path_join(tag + ".png")) == OK, "Saved " + tag)
	print(tag, " ", img.get_size())


func _test_chart() -> void:
	d.show_card("map")
	var survey: Journal.Scanner = d.hud.find_child("Chart", true, false)
	check(survey != null and survey.columns < d.cave.WIDTH and survey.pitch > 6, "Local survey")
	check(survey._tiles.size() == d.seen.count(1), "Chart contains exactly explored cells")
	var start := survey.size * 0.5
	check(survey._get_tooltip(start).is_empty(), "No idle hover")
	for pin in survey.pins:
		check(survey._tiles.has(pin.p), "Unseen marker leaked")
	await save("01-local")
	var move := InputEventMouseMotion.new()
	move.position = start
	survey._gui_input(move)
	check(survey._get_tooltip(start).contains("单击"), "Pointer hint")
	Game.settings.hints = false
	check(survey._get_tooltip(start).is_empty(), "Hints switch")
	Game.settings.hints = true
	var click := InputEventMouseButton.new()
	click.position = start
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	survey._gui_input(click)
	check(survey.overview and survey.columns == 97 and survey.rows == 81, "Planet-wide survey")
	for p in [Vector2i(-48, 0), Vector2i(48, 80), Vector2i(0, 0)]:
		check(survey._cell(survey._map(p)) == p, "Coordinate round-trip")
	survey._gui_input(move)
	var unavailable := survey._map(Vector2i(42, 73))
	check(survey._get_tooltip(unavailable).begins_with("未探明"), "No remote tile tooltip")
	click.button_index = MOUSE_BUTTON_WHEEL_UP
	survey._gui_input(click)
	check(survey.pitch > 6, "Zoom into map")
	d.show_card("")
	var room: Dictionary = d.cave.sites.rooms[0]
	var area: Rect2i = room.area
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			d.seen[y * d.cave.WIDTH + x + d.cave.HALF_WIDTH] = 1
	room.state.looted = true
	for y in [8, 14, 21, 28, 35]:
		d._reveal(Vector2i(roundi(sin(float(y) / 9) * 9), y))
	d._reveal(d.tile_at(d.actor))
	d.seen[16 * d.cave.WIDTH + 8 + d.cave.HALF_WIDTH] = 1
	d.caches.append({"kind":"lost", "items":{"ore":2}, "x":8, "y":16, "day":0})
	d.show_card("map")
	survey = d.hud.find_child("Chart", true, false)
	check(survey.opened > 0 and survey.rooms >= survey.opened, "Ruin count and opened chest")
	check(survey.losses.size() == 1, "Known lost bag")
	var visible := 0
	for pin in survey.pins:
		check(survey._tiles.has(pin.p), "No pin beyond fog")
		if pin.kind == "looted" and pin.p == room.chest:
			visible += 1
	check(visible == 1, "Opened treasure anchored at exact tile")
	await save("02-chart")
	survey.overview = true
	survey._fit()
	await save("03-overview")
	d.handle_back()
	check(d.card == "", "Resume with existing back action")


func _test_field_book() -> void:
	var air:float=d.oxygen
	var seen:PackedByteArray=d.seen.duplicate()
	var party:Dictionary=Game.s.bag.duplicate()
	d.show_card("map")
	var link:Button=d.hud.find_child("FieldBook",true,false)
	check(link!=null,"Map links to the field notebook")
	link.pressed.emit()
	check(d.card=="book","Open the field guide from the map")
	var book=d.hud._dialogs.get_child(0).panel
	# The live shelf is filtered by both habitat and line-of-sight discoveries.
	# A revealed map tile alone must not publish an unknown specimen's profile.
	var expected:=PackedStringArray()
	var actual:=PackedStringArray()
	for i in range(1,11):
		var code:="C%03d"%i
		if Game.s.book.seen.has(code) or Game.s.book.get("encounters",{}).has(code):expected.append(code)
	for entry in book.matches:actual.append(entry.id)
	check(book.zone==1 and actual==expected and not actual.is_empty() and actual.size()<10,"No unseen species on the local shelf")
	book._open("C031")
	check(book.pick=="C031" and book.paper.has_node("Entry_C031/Silhouette")
		and book.find_child("Action",true,false)==null,"A hidden species has no recipe action")
	book._back()
	# Model a return visit with the entire local shelf and an affordable
	# recipe. An empty stock would also disable the button on the surface.
	for i in range(1,11):Game.observe("C%03d"%i)
	Game.observe("C031")
	Game.give("D031")
	book._refresh()
	check(book.zone==1 and book.matches.size()==10,"Biome filter follows the player, not the chart cursor")
	book._open("C031")
	var button:Button=book.find_child("Action",true,false)
	check(button!=null and button.disabled,"Cannot spend ingredients in the cavern")
	var credits:int=Game.s.credits
	check(credits>=Game.Records.row("C031").cost and Game.count("D031")==1,"Recipe is funded")
	book._cook("C031")
	check(Game.count("D031")==1 and Game.count("P031")==0 and Game.s.credits==credits,"Underground crafting also blocked by game state")
	await save("03-field-book")
	d._physics_process(1.)
	check(d.oxygen==air and d.seen==seen and Game.s.bag==party,"Reading pauses exploration without discovering distant rooms")
	check(d.handle_back() and d.card=="book" and book.zone==1,"Return to the previous collection page")
	check(d.handle_back() and d.card=="","Close the notebook")
	var event:=InputEventKey.new()
	event.pressed=true
	event.keycode=KEY_G
	d._unhandled_input(event)
	check(d.card=="book","G opens the guide underground")
	d.hud._dialogs.get_child(0).panel._goto("pack")
	check(d.card=="pack","Inspect the live backpack from the guide")
	d.show_card("")


func _test_cargo() -> void:
	Game.s.bag = {}
	d.show_card("return")
	await save("04-empty")
	d.show_card("")
	for item in ["cap", "ore", "crystal", "stone", "meat", "D005", "O003"]:
		Game.s.bag[item] = 2
	d.show_card("return")
	var pane: Journal.Cargo = d.hud.find_child("Manifest", true, false)
	check(pane.ids.size() == 7 and pane.metric == 14, "Standard cargo")
	await save("05-return")
	d.show_card("")
	for i in range(1, 26):
		var key := "%s%03d" % ["D" if i % 2 else "O", i]
		Game.s.bag[key] = i
		check(ViewArt.texture(key) != null and not Game.item_name(key).is_empty(), "Extended item " + key)
	var saved: Dictionary = Game.s.bag.duplicate()
	d.show_card("return")
	pane = d.hud.find_child("Manifest", true, false)
	check(pane.pages >= 3 and pane.left.disabled and not pane.right.disabled, "Large load paginates")
	var all := {}
	for page in pane.pages:
		var slots: Array[Rect2] = []
		for i in pane._count():
			var r := pane.spot(i)
			check(Rect2(Vector2.ZERO, pane.size).encloses(r), "No cargo overflow")
			for used in slots:
				check(not r.intersects(used), "Distinct cargo bounds")
			slots.append(r)
			all[pane.ids[page * Journal.Cargo.PER_PAGE + i]] = true
		await save("06-cargo-" + str(page))
		if page < pane.pages - 1:
			pane.right.pressed.emit()
			check(pane.page == page + 1, "Next page")
	check(all.size() == Game.s.bag.size() and pane.right.disabled, "All items reachable")
	pane.left.pressed.emit()
	check(pane.page == pane.pages - 2, "Previous page")
	d.handle_back()
	check(Game.s.bag == saved, "Viewing cargo cannot change items")
	d.death_cause = "氧气耗尽"
	d.hp = 0
	d._die()
	check(d.card == "death" and Game.s.bag.is_empty(), "Actual clone recovery event")
	pane = d.hud.find_child("Manifest", true, false)
	check(pane.cargo == saved, "Death card links to fresh lost bundle")
	await save("07-recovery")
	d._finish(true)
	check(d.finished, "Clone action returned to the surface")

func _recall() -> void:
	# During an animated recall the regular movement step is bypassed.
	# The live survey must still follow the actor all the way up the shaft.
	Game.settings.motion = true
	Game.new_scenario("story", 42)
	Game.go("base")
	check(Game.start_dive(), "Recall expedition began")
	d = Dive.new()
	d.size = Vector2(1440, 810)
	add_child(d)
	d.set_physics_process(false)
	for i in range(146):
		d.advance(STEP, 0, true, false, Vector2.DOWN)
		if d.grounded and d.depth >= 6:
			break
	d.show_card("return")
	d.start_recall()
	var crossed := {}
	for i in range(60):
		d._physics_process(STEP)
		if d.finished:
			break
		var p: Vector2i = d.tile_at(d.actor)
		if p.y < 0:
			continue
		crossed[p.y] = true
		var idx: int = p.y * d.cave.WIDTH + p.x + d.cave.HALF_WIDTH
		check(d.sight.visible[idx] and d._previous == p, "Animated recall lost visibility")
	check(crossed.size() > 3 and d.finished, "Return passed several tile boundaries")
	d.free()
