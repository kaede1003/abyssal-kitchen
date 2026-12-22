extends Control
## Native control, statistics, upgrade, gem socketing, and navigation checks for the unified Equipment panel.
## godot --headless res://tests/equipment_test.tscn
const UI = preload("res://game/ui/ui.gd")
const Field = preload("res://game/field/overlay.gd")
const Equipment = preload("res://game/field/equipment.gd")
const Robot = preload("res://game/art/robot.gd")
const Gems = preload("res://game/world/gems.gd")

var checks := 0
var errors := 0
var card: Field
var panel: Equipment
var destinations: Array[String] = []
var returns := 0


func _ready() -> void:
	Game.test_mode = true
	Game.settings.hints = true
	Game.settings.motion = false
	Game.settings.autopause = false
	Sound.set_levels(0, 0, 0)
	theme = UI.make_theme()
	Game.s = Game._initial("story", 173)
	Game.s.look = 84
	await _mount(false)
	_check_game_state()
	_check_ground()
	await _mount(true)
	_check_dive()
	card.free()
	await Sound.shutdown()
	print("EQUIPMENT · %d checks | %d failed" % [checks, errors])
	get_tree().quit(1 if errors else 0)


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(note)


func _mount(below: bool) -> void:
	if is_instance_valid(card):
		card.free()
	destinations.clear()
	returns = 0
	card = Field.new()
	card.setup(self if below else null, "chef")
	card.closed.connect(func(): returns += 1)
	card.navigate.connect(func(section: String): destinations.append(section))
	UI.place(self, card, UI.RECT, Control.MOUSE_FILTER_STOP)
	panel = card.panel
	await get_tree().process_frame
	_check(panel.underground == below, "Mounted correct mode")
	_check(not panel.buttons.has("go_armory"), "Standalone Armory button removed")
	_check(not panel.buttons.has("go_outfit"), "Redundant Outfit right-rail button removed")
	_check(not panel.buttons.has("lever"), "Redundant weapon-swap lever removed")
	_check(not panel.buttons.has("gem_slot_0"), "Old bottom gem panel removed")
	_check(panel.buttons.has("mode_gear") and panel.buttons.has("mode_arms"), "Unified gear & weapon tabs exist")
	_check(panel.buttons.has("gem_circle_0") and panel.buttons.has("gem_circle_4"), "Up to 5 circular gem sockets exist")
	_check(not panel.buttons.gem_circle_0.visible, "Circular gem sockets hidden on Mode 0 Gear page")
	for id in panel.buttons:
		_check(UI.RECT.encloses(panel.buttons[id].get_global_rect()), "Hit region " + id)


func show_card(section: String) -> void:
	if section.is_empty():
		returns += 1
	else:
		destinations.append(section)


func _click(name: String) -> void:
	_click_btn(panel.buttons[name])


func _click_btn(btn: Control) -> void:
	var point: Vector2 = btn.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	get_viewport().push_input(move, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _key(code: Key, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.echo = echo
	get_viewport().push_input(event, true)


func _check_game_state() -> void:
	for style in 5:
		Game.s.hull = style
		for level in range(1, 5):
			for id in Game.s.gear:
				Game.s.gear[id] = level
			for weapon in ["blade", "pulse"]:
				Game.s.weapon = weapon
				panel._process(0)
				_check(panel._gear(2) == weapon, "Current weapon")
				_check(Robot._pose("aim", weapon) == "aim", "Non-firing inspection pose")
				for i in Equipment.IDS.size():
					var id := panel._gear(i)
					_check(panel.buttons[Equipment.IDS[i]].tooltip_text.contains(Game.item_name(id)), "Gear hover name " + id)
					var number := panel._value(i).trim_prefix("×").split(" ")[0].to_float()
					_check(is_equal_approx(number, Game.attr(panel._attribute(i))), "Live property " + id)
	Game.s.hull = 0
	for id in Game.s.gear:
		Game.s.gear[id] = 3 if id == "rope" else 2
	Game.s.weapon = "pulse"
	panel._process(0)
	var reference := ["135", "200 s", "62 m", "×1.5", "48 kg", "15"]
	for row in Equipment.ORDER.size():
		_check(panel._value(Equipment.ORDER[row]) == reference[row], "Reference row %d" % row)
	_check(panel.buttons.pack.tooltip_text.contains("36 格"), "Volume and weight are separate")
	_check(panel.buttons.go_pack.tooltip_text != panel.buttons.pack.tooltip_text, "Navigation doesn't overwrite slot")
	for hints in [false, true]:
		Game.settings.hints = hints
		UI.refresh_hints(card)
		for id in panel.buttons:
			if panel.buttons[id].visible:
				_check(panel.buttons[id].tooltip_text.is_empty() != hints, "Hover preference " + id)


func _check_ground() -> void:
	for index in [0, 1, 2, 3, 4, 5]:
		_click(Equipment.IDS[index])
		_check(panel.selected == index and Game.s.weapon == "pulse", "Select gear without swapping")
	# Autonomous showcase does NOT change on hover!
	var prev_show: int = panel._show_idx
	_click("drill")
	_check(panel._show_idx == prev_show, "Clicking/hovering gear does not override autonomous showcase")
	# Inline upgrade right inside Equipment screen!
	Game.give("credits", 500)
	for item_id in Game.Catalog.ITEMS:
		Game.give(item_id, 20)
	panel.refresh()
	var old_drill: int = int(Game.s.gear.drill)
	_click("upgrade")
	_check(int(Game.s.gear.drill) == old_drill + 1, "Inline upgrade increases drill level")
	# Weapon swap via Q (no key repeat)
	_key(KEY_Q)
	_key(KEY_Q, true)
	_check(Game.s.weapon == "blade", "No key repeat on Q")
	# Mode 1: Weapon & Module tab + per-weapon circular gem sockets + lightweight bag picker
	_click("mode_arms")
	_check(panel.mode == 1, "Switch to weapons & modules mode")
	_click("arm_blade")
	_check(panel.buttons.gem_circle_2.visible and not panel.buttons.gem_circle_3.visible, "Blade has 3 circular sockets")
	_click("arm_pulse")
	_check(panel.buttons.gem_circle_3.visible and not panel.buttons.gem_circle_4.visible, "Pulse has 4 circular sockets")
	_click("equip_main")
	_check(Game.s.weapon == "pulse", "Equip primary weapon inside unified panel")
	# Empty picker check when player owns no gems
	_click("gem_circle_0")
	_check(panel._picker_layer.visible and panel._picker_items.is_empty(), "Empty gem picker opens showing 空")
	_click_btn(panel._picker_close)
	_check(not panel._picker_layer.visible, "Close empty gem picker cleanly")
	# Populated picker check with 64-gem catalog entries
	Gems.grant(Game.s, "twin_fork", 1)
	Gems.grant(Game.s, "ember", 1)
	Gems.grant(Game.s, "seeker_eye", 1)
	panel.refresh()
	_click("gem_circle_0")
	_check(panel._picker_layer.visible and panel._picker_items.size() == 3, "Picker lists 3 available bag gems")
	_click_btn(panel._picker_btns[0])
	_check(not panel._picker_layer.visible and Gems.installed(Game.s, "pulse").size() == 1, "Pick 1st gem from popover")
	_click("gem_circle_1")
	_click_btn(panel._picker_btns[0])
	_check(Gems.installed(Game.s, "pulse").size() == 2, "Pick 2nd gem from popover")
	_click("gem_circle_0")
	_click_btn(panel._picker_unequip)
	_check(Gems.installed(Game.s, "pulse").size() == 1, "Unequip gem from circular socket via popover")
	# Navigation rail (concise 3 items: chef, pack, medals; Outfit via portrait click!)
	for name in ["chef", "pack", "medals"]:
		_click("go_" + name)
		_check(destinations.back() == name, "Surface navigation " + name)
	_click("portrait")
	_check(destinations.back() == "outfit", "Reconfigure via portrait")
	_key(KEY_B)
	_key(KEY_H)
	_check(destinations.slice(-2) == ["pack", "medals"], "Navigation shortcuts")
	_click("close")
	panel.handle_back()
	_check(returns == 1, "Closed once")


func _check_dive() -> void:
	_check(not panel.buttons.has("go_outfit") and not panel.buttons.has("go_gear"), "Surface tabs absent underground")
	_check(not panel.buttons.upgrade.visible, "Upgrade hidden underground")
	panel._jump("outfit")
	panel._jump("gear")
	_click("portrait")
	_check(destinations.is_empty(), "No upgrade or customization during expedition")
	var previous: String = Game.s.weapon
	_key(KEY_Q)
	_check(Game.s.weapon != previous, "Swap while checking gear underground")
	_click("mode_arms")
	_click("arm_" + previous)
	_click("equip_main")
	_check(Game.s.weapon == previous, "Re-equip previous weapon underground")
	_check(Game.s.look == 84, "No appearance writes")
	_click("go_pack")
	_click("go_medals")
	_check(destinations == ["pack", "medals"], "Expedition routes")
	_key(KEY_ESCAPE)
	_check(returns == 1, "Escape restores play")
