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
	Game.s.bag[id] = int(Game.s.bag[id])-1
	if not Game.s.bag[id]:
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
	wallet.navigate.connect(func(dest: String): requests.append(dest))
	wallet.use_supply.connect(func(id: String): supplies.append(id))
	add_child(wallet)
	_check(wallet.rows.size() == 18, "No warehouse contents underground")
	_check(wallet.selection == "D031" and wallet.current.origin == "蜜囊藤", "Origin")
	_check(wallet.current.use == "琥珀布丁" and wallet.current.icon == "P031", "Recipe icon")
	_check(wallet.current.mass == .25 and wallet.current.volume == 1, "Unit amounts")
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
	_check(wallet.current.qty == 1 and wallet.selection == "O028", "Retain stack selection")
	_click(wallet.action)
	_check(drops.size() == 2 and wallet.selection != "O028", "Last copy removed")
	_click(wallet.tabs[0])
	Game.s.bag = {"cap":2, "ore":2, "stone":3, "eel":1, "chip":3, "spice":2}
	Game.s.consumables = {"med":2,"air":1,"bomb":2}
	wallet.refresh()
	_check(wallet.rows.size() == 9, "Base goods and supplies")
	_click(wallet.tabs[4])
	_check(wallet.current.supply and wallet.active_slots == 3, "Three consumables")
	await _frame("supply")
	for i in 3:
		_click(wallet.pockets[i])
		_click(wallet.action)
	_check(supplies == ["med","air","bomb"], "Route supply requests")
	_check(Game.s.consumables.med == 2 and drops.size() == 2, "The component spends nothing directly")
	_check(wallet.sections.is_empty(), "No right-edge page shortcuts in Satchel")
	Game.s.bag = {}
	Game.s.consumables = {}
	Game.s.gems = Satchel.Gems.fresh()
	wallet.refresh()
	_check(wallet.current.is_empty() and not wallet.action.visible, "Empty bag")
	_check(wallet.category == 0 and wallet.selection.is_empty(), "No stale filter")
	# Verify owned weapon gems appear under 宝石 tab cleanly and cannot be dropped underground
	Satchel.Gems.grant(Game.s, "twin_fork", 1)
	Satchel.Gems.grant(Game.s, "meteor_garnet", 2)
	wallet.refresh()
	_check(wallet.tabs[5].visible and not wallet.tabs[5].disabled, "Gems tab active when owning gems")
	_click(wallet.tabs[5])
	_check(wallet.filtered.size() == 2 and not wallet.action.visible, "Gems listed and protected from underground drop")
	Game.s.gems = Satchel.Gems.fresh()
	wallet.refresh()
	await _frame("empty")


func _warehouse() -> void:
	Game.s.phase = "base"
	Game.s.stock = {}
	Game.s.field_stock = {}
	Game.s.gems = Satchel.Gems.fresh()
	Game.s.bag = {"stone":1}
	var data: Array = Satchel.Records.db().items
	for entry in data:
		Game.s.field_stock[entry.id] = 1
	Game.s.field_stock.D031 = 999999
	var before := JSON.stringify(Game.s)
	wallet.setup(false)
	_check(not wallet.action.visible and wallet.sections.is_empty(), "Warehouse is read-only without side shortcuts")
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
	_check(JSON.stringify(Game.s) == before, "Opening and browsing leave save state intact")
	Game.s.stock = {"stone":3,"ore":2,"relic":1}
	Game.s.field_stock = {}
	wallet.refresh()
	_check(wallet.active_slots == 3 and wallet.pages == 1 and wallet.page == 0, "List can shrink")
	_click(wallet.close_button)
	_check(exits == 1 and wallet.handle_back() and exits == 1, "Dismiss once")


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
	await _warehouse()
	print("Satchel • %d checks • %d errors" % [checks, errors])
	await Sound.shutdown()
	get_tree().quit(1 if errors else 0)
