extends Node
## Headless by default. Append -- /path/to/screenshots [large] to capture.
const Satchel = preload("res://game/field/satchel.gd")
const UI = preload("res://game/ui/ui.gd")
const SAMPLE := [
	["D031",3], ["D004",2], ["D055",2], ["D046",1], ["D015",1], ["D094",1],
	["D067",1], ["O028",2], ["O029",1], ["O022",1], ["O008",1], ["O003",1],
	["O041",1], ["D092",1], ["O032",1], ["O044",1], ["O021",2], ["O011",1]
]
var checks := 0
var errors := 0
var exits := 0
var requests := []
var supplies := []
var drops := []
var out := ""
var wallet: Satchel


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("Satchel / " + what)


func _hover(p: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = p
	get_viewport().push_input(motion, true)


func _click(button: Control) -> void:
	var point := button.get_global_rect().get_center()
	_hover(point)
	for state in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = state
		get_viewport().push_input(e, true)


func _key(code: Key) -> void:
	for state in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = state
		get_viewport().push_input(e, true)


func _drop(id: String) -> void:
	drops.append(id)
	if Satchel.Catalog.SUPPLIES.has(id):
		var left := maxi(0, int(Game.s.consumables.get(id, 0)) - 1)
		Game.s.consumables[id] = left
		return
	Game.s.bag[id] = int(Game.s.bag[id]) - 1
	if not Game.s.bag[id]:
		Game.s.bag.erase(id)


func _drop_all(id: String) -> void:
	drops.append("all:" + id)
	if Satchel.Catalog.SUPPLIES.has(id):
		Game.s.consumables[id] = 0
		return
	Game.s.bag.erase(id)


func _frame(tag: String) -> void:
	if out.is_empty():
		return
	_hover(Vector2(84, 98))
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_check(image.save_png(out.path_join("satchel-" + tag + ".png")) == OK, tag)


func _field() -> void:
	Game.s.phase = "dive"
	Game.s.bag = {}
	Game.s.consumables = {}
	Game.s.stock = {"cap":77, "meat":11}
	Game.s.field_stock = {"D028":190}
	Game.s.gear.pack = 3
	for entry in SAMPLE:
		_check(Game.carry(entry[0],entry[1]) == entry[1], "Sample fits " + entry[0])
	wallet = Satchel.new()
	wallet.theme = UI.make_theme()
	wallet.setup(true)
	wallet.closed.connect(func(): exits += 1)
	wallet.drop_one.connect(_drop)
	wallet.drop_all.connect(_drop_all)
	wallet.navigate.connect(func(dest: String): requests.append(dest))
	wallet.use_supply.connect(func(id: String): supplies.append(id))
	add_child(wallet)
	_check(wallet.rows.size() == 18, "No warehouse contents underground")
	_check(wallet.selection == "D031" and wallet.current.origin == "蜜囊藤", "Origin")
	_check(wallet.current.use == "琥珀布丁" and wallet.current.icon == "P031", "Recipe icon")
	_check(wallet.current.mass == .25 and wallet.current.volume == 1, "Unit amounts")
	_check(wallet.action.visible and wallet.action.accessibility_name == "丢弃 1 份", "Primary discard button labeled 丢弃 1 份")
	_check(wallet.secondary_action.visible and wallet.secondary_action.accessibility_name == "全部丢弃", "Multi-stack offers 全部丢弃")
	_check(Game.weight() == 53.0 and Game.volume() == 33, "Two real capacity gauges")
	_check(Satchel._kg(0.25) == "0.25" and Satchel._kg(10) == "10" and Satchel._kg(0) == "0", "Exact kilogram format")
	await _frame("fruit")
	_click(wallet.tabs[3])
	_check(wallet.filtered.size() == 10, "Material filter")
	_click(wallet.organize)
	_check(wallet.sorted, "Sort by stack mass")
	var previous := INF
	for item in wallet.filtered:
		var mass := float(item.mass) * float(item.qty)
		_check(mass <= previous, "Mass ordering")
		previous = mass
	_click(wallet.pockets[2])
	_check(wallet.selection == "O028", "Select sorted crystal")
	_check(wallet.current.origin == "和弦晶簇", "Named source landmark")
	await _frame("crystal")
	_click(wallet.action)
	_check(drops == ["O028"] and Game.count("O028",true) == 1, "One drop request")
	_check(Game.weight() == 51.0 and Game.volume() == 31, "Gauges follow drop")
	_check(wallet.current.qty == 1 and wallet.selection == "O028" and not wallet.secondary_action.visible, "Retain stack selection and hide 全部丢弃 for qty 1")
	_click(wallet.action)
	_check(drops.size() == 2 and wallet.selection != "O028", "Last copy removed")
	# Test 全部丢弃 on a multi-unit stack (restore original order first so D031 is at pockets[0])
	_click(wallet.organize)
	_click(wallet.tabs[0])
	_click(wallet.pockets[0])
	_check(wallet.selection == "D031" and int(wallet.current.qty) == 3 and wallet.secondary_action.visible, "Multi-unit fruit selected")
	_click(wallet.secondary_action)
	_check(drops.back() == "all:D031" and Game.count("D031", true) == 0, "全部丢弃 removes whole stack")
	Game.s.bag = {"cap":2, "ore":2, "stone":3, "eel":1, "chip":3, "spice":2}
	Game.s.consumables = {"med":2,"air":1,"bomb":2}
	wallet.refresh()
	_check(wallet.rows.size() == 9, "Base goods and supplies")
	_click(wallet.tabs[4])
	_check(wallet.current.supply and wallet.active_slots == 3, "Three consumables")
	_check(wallet.action.visible and wallet.action.accessibility_name == "使用", "Consumable primary button uses supply")
	_check(wallet.secondary_action.visible and wallet.secondary_action.accessibility_name == "丢弃 1 份", "Consumable secondary button discards supply")
	await _frame("supply")
	for i in 3:
		_click(wallet.pockets[i])
		_click(wallet.action)
	_check(supplies == ["med","air","bomb"], "Route supply requests")
	_check(Game.s.consumables.med == 2 and drops.size() == 3, "Using supply emits signal without directly mutating")
	# Discard 1 consumable underground via secondary button
	_click(wallet.pockets[0])
	_click(wallet.secondary_action)
	_check(Game.s.consumables.med == 1, "Consumable can be discarded underground")
	_check(wallet.sections.is_empty(), "No right-edge page shortcuts in Satchel")
	Game.s.bag = {}
	Game.s.consumables = {}
	Game.s.gems = Satchel.Gems.fresh()
	wallet.refresh()
	_check(wallet.current.is_empty() and not wallet.action.visible and not wallet.secondary_action.visible, "Empty bag")
	_check(wallet.category == 0 and wallet.selection.is_empty(), "No stale filter")
	# Verify owned weapon gems appear under 宝石 tab cleanly and cannot be dropped underground
	Satchel.Gems.grant(Game.s, "twin_fork", 1)
	Satchel.Gems.grant(Game.s, "meteor_garnet", 2)
	wallet.refresh()
	_check(wallet.tabs[5].visible and not wallet.tabs[5].disabled, "Gems tab active when owning gems")
	_click(wallet.tabs[5])
	_check(wallet.filtered.size() == 2 and not wallet.action.visible and not wallet.secondary_action.visible, "Gems listed and protected from underground drop")
	Game.s.gems = Satchel.Gems.fresh()
	wallet.refresh()
	await _frame("empty")


func _camp_and_pagination() -> void:
	# 1. Verify full field catalog artwork, labels, pagination & keyboard navigation via carried bag.
	Game.s.phase = "dive"
	Game.s.stock = {}
	Game.s.field_stock = {}
	Game.s.consumables = {}
	Game.s.gems = Satchel.Gems.fresh()
	Game.s.bag = {}
	var data: Array = Satchel.Records.db().items
	for entry in data:
		Game.s.bag[entry.id] = 1
	Game.s.bag.D031 = 999999
	var before := JSON.stringify(Game.s)
	wallet.setup(false)
	_check(not wallet.action.visible and not wallet.secondary_action.visible and wallet.sections.is_empty(), "Camp view is read-only without side shortcuts")
	_check(wallet.rows.size() == data.size() and wallet.pages == ceili(data.size()/24.0), "All field entries paginate")
	_check(wallet.page == 0 and wallet.previous.visible and wallet.previous.disabled, "First page")
	await _frame("warehouse")
	var viewed := {}
	for page in wallet.pages:
		if page > 0:
			_click(wallet.forward)
		_check(wallet.page == page, "Page advance")
		for i in wallet.active_slots:
			wallet._select(i)
			var row := wallet.current
			_check(not viewed.has(row.id) and Satchel.Artwork.texture(row.id) != null, "Picture " + row.id)
			_check(Satchel.fitted(row.name, 262, 32) >= 22 and Satchel.fitted(row.origin,199,20) >= 17, "Full labels " + row.id)
			for text in Satchel._lines(row.use):
				var px := Satchel.fitted(text,262,20,UI.FONT)
				_check(px >= 16 and Satchel._measure(text,px,UI.FONT) <= 262, "No clipped description " + row.id)
			viewed[row.id] = true
	_check(viewed.size() == data.size(), "No missing pages")
	_check(wallet.forward.disabled and wallet.active_slots == 8, "Final partial page")
	await _frame("last")
	_key(KEY_PAGEUP)
	_check(wallet.page == wallet.pages - 2, "Keyboard page")
	_key(KEY_PAGEDOWN)
	_key(KEY_RIGHT)
	_check(wallet.selection == wallet.filtered[24*wallet.page+1].id, "Keyboard navigation")
	wallet._act()
	wallet._act_secondary()
	_check(JSON.stringify(Game.s) == before, "Opening and browsing at camp leave save state intact")
	Game.s.bag = {"stone":3,"ore":2,"relic":1}
	wallet.refresh()
	_check(wallet.active_slots == 3 and wallet.pages == 1 and wallet.page == 0, "List can shrink")

	# 2. Verify auto-deposit on return (finish_dive) moves all bag materials into warehouse and keeps Camp backpack clean!
	Game.new_scenario("story", 42)
	Game.go("base")
	_check(Game.start_dive(), "Start dive for auto-deposit check")
	var stock_cap_before := Game.count("cap")
	var stock_ore_before := Game.count("ore")
	Game.carry("cap", 3)
	Game.carry("ore", 2)
	Game.carry("D031", 1)
	Game.s.consumables = {"med": 2, "air": 1, "bomb": 2}
	Game.finish_dive(false, 18)
	_check(Game.s.phase == "base" and Game.s.bag.is_empty(), "finish_dive clears bag after auto-deposit")
	_check(Game.count("cap") == stock_cap_before + 3 and Game.count("ore") == stock_ore_before + 2 and Game.count("D031") == 1, "Materials auto-deposited into ship warehouse")
	wallet.setup(false)
	_check(wallet.rows.size() == 3, "Camp backpack shows only carried consumables, NOT warehouse stock")
	for row in wallet.rows:
		_check(bool(row.get("supply", false)), "No warehouse material leaked into Camp backpack: " + str(row.id))
	Game.s.consumables = {"med": 0, "air": 0, "bomb": 0}
	wallet.refresh()
	_check(wallet.rows.is_empty() and wallet.current.is_empty(), "Camp backpack is empty when no consumables/gems carried even with full warehouse")
	_click(wallet.close_button)
	_check(exits == 1 and wallet.handle_back() and exits == 1, "Dismiss once")


func _expedition_discard() -> void:
	# 3. Live Expedition + Overlay + Satchel integration: discard single, discard all, discard consumable, zero auto-recollect!
	var Expedition := preload("res://game/world/expedition.gd")
	Game.new_scenario("story", 42)
	Game.go("base")
	Game.s.gear.pack = 3
	_check(Game.start_dive(), "Start live dive for discard integration")
	var dive = Expedition.new()
	dive.size = Vector2(1440, 810)
	add_child(dive)
	dive.set_physics_process(false)
	Game.s.bag = {}
	Game.s.consumables = {"med": 2, "air": 1, "bomb": 2}
	_check(Game.carry("ore", 3) == 3 and Game.carry("stone", 2) == 2, "Carry materials underground")
	var w0 := Game.weight()
	var v0 := Game.volume()
	dive.show_card("pack")
	await get_tree().process_frame
	var sat: Satchel = null
	for ch in dive.hud.find_children("*", "Control", true, false):
		if ch is Satchel:
			sat = ch
			break
	_check(sat != null and sat.underground, "Live satchel mounted inside overlay")
	if sat != null and sat.underground:
		# Select ore and click 丢弃 1 份
		for i in sat.active_slots:
			if sat.filtered[i].id == "ore":
				sat._select(i)
				break
		_check(sat.selection == "ore" and sat.action.visible and sat.secondary_action.visible, "Ore shows both 丢弃 1 份 and 全部丢弃")
		sat._act()
		_check(Game.count("ore", true) == 2 and Game.weight() < w0 and Game.volume() < v0, "丢弃 1 份 removes 1 ore and lowers weight/volume")
		_check(dive.caches.is_empty() and dive.drops.is_empty(), "Discarding creates no pickup cache or magnet drop")
		var w1 := Game.weight()
		# Click 全部丢弃 on remaining 2 ore
		sat._act_secondary()
		_check(Game.count("ore", true) == 0 and Game.weight() < w1, "全部丢弃 removes remaining ore stack")
		# Select med consumable and discard 1
		sat._filter(4)
		for i in sat.active_slots:
			if sat.filtered[i].id == "med":
				sat._select(i)
				break
		_check(sat.selection == "med" and sat.secondary_action.visible, "Consumable shows discard button underground")
		sat._act_secondary()
		_check(int(Game.s.consumables.get("med", -1)) == 1, "Consumable discarded cleanly underground")
	dive.show_card("")
	for _step in 60:
		dive.advance(1.0 / 60.0)
	_check(Game.count("ore", true) == 0 and int(Game.s.consumables.get("med", -1)) == 1 and dive.caches.is_empty(), "Discarded items never auto-recollect")
	dive.free()


func _check_meter_shapes() -> void:
	var dial=preload("res://game/ui/instruments.gd")
	for height in [9,11]:
		for width in range(6,246):
			var edges:PackedVector2Array=dial._badge_edges(Rect2(250,626,width,height),4)
			var triangles:=Geometry2D.triangulate_polygon(edges)
			_check(edges.size()==20 and triangles.size()==54,"Meter %d × %d can be drawn"%[width,height])


func _ready() -> void:
	Game.test_mode = true
	Game.settings.hints = true
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		out = args[0]
		get_window().size = Vector2i(1920,1080) if "large" in args else Vector2i(1440,810)
		await get_tree().process_frame
		await get_tree().process_frame
	_check_meter_shapes()
	await _field()
	await _camp_and_pagination()
	await _expedition_discard()
	print("Satchel • %d checks • %d errors" % [checks, errors])
	await Sound.shutdown()
	get_tree().quit(1 if errors else 0)
