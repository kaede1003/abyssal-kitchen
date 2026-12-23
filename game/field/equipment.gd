extends Control
## Unified Character Equipment, Surface Upgrade & Composable Weapon Gem Socket Console.
## - Mode 0 (装备强化): Clean core equipment inspection & inline surface upgrading (NO gem panel).
## - Mode 1 (武器配件): Weapons (distinct 3..5 circular gem sockets per weapon + lightweight bag gem
##   popover picker — shows "空" when empty!) & combat modules.
## - Right rail: concise 3 tabs (人物, 背包, 成就) — NO redundant 造型 shortcut (click Chef directly).
## - Center stage: autonomous random action + 10s grounded idle loop (NO hover tool swap, NO bottom hint pill).
signal closed
signal navigate(section: String)

const Kit = preload("res://game/core/descent_kit.gd")
const Gear = preload("res://game/world/arsenal.gd")
const Gems = Gear.Gems
const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const Dial = preload("res://game/ui/instruments.gd")
const Catalog = preload("res://game/core/catalog.gd")
const Cast = preload("res://game/art/cast.gd")
const Robot = preload("res://game/art/robot.gd")
const ChefLive2D = preload("res://game/art/chef_live2d.gd")
const Outfit = preload("res://game/core/outfit.gd")
const Assay = preload("res://game/world/assay.gd")

const IDS := ["drill", "armor", "rope", "oxygen", "pack"]
const ATTRS := ["drill", "hp", "rope", "oxygen", "weight"]
const TITLES := ["钻速", "耐久", "绳长", "供氧", "载重"]
const ORDER := [1, 3, 2, 0, 4]
const TABS := [
	["chef", "cook", "人物", "C"],
	["pack", "pack", "背包", "B"],
	["medals", "achievement", "成就", "H"],
]

const GOLD := Color("f5c469")
const MINT := Color("69e8d3")
const PAPER := Color("fff8e8")
const FOG := Color("9bb4cc")
const PINK := Color("ff8e7a")

const STAGE_PIVOT := Vector2(670.0, 620.0)
const CHEF_SCALE := 9.8

# Autonomous showcase actions: [action, gear_override, duration_s]
const AUTO_SHOWS := [
	["dig", "drill", 2.4],
	["shoot", "blade", 1.7],
	["shoot", "pulse", 1.9],
	["cook", "none", 3.2],
	["wave", "none", 2.2],
]
const IDLE_WAIT := 10.0

const MAX_CIRCLES := 5
const PICKER_RECT := Rect2(906, 388, 396, 382)
const PICKER_PER_PAGE := 9

var underground := false
var mode := 0 # 0 = 装备强化, 1 = 武器配件
var selected := 0
var selected_arm := ""
var buttons := {}
var _time := 0.0
var _closing := false
var _last := []
var _feedback := ""
var _feedback_t := 0.0

# Lightweight floating gem picker state (anchored under circular sockets on Mode 1)
var _picker_slot := -1
var _picker_page := 0
var _picker_items: Array[String] = []
var _picker_layer: Control
var _picker_btns: Array[Button] = []
var _picker_backdrop: Button
var _picker_unequip: Button
var _picker_close: Button
var _picker_prev: Button
var _picker_next: Button

# Autonomous random showcase loop (ZERO mouse-hover gear swap, ZERO cursor turning!)
var _show_idx := -1
var _show_t := 0.0
var _idle_countdown := 3.0
var _rng := RandomNumberGenerator.new()

var _hero: Control


func setup(below: bool, initial_mode := 0) -> void:
	underground = below
	mode = clampi(initial_mode, 0, 1)
	selected_arm = str(Game.s.weapon)


func _ready() -> void:
	size = UI.RECT.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_rng.randomize()
	Gems._ensure()
	if selected_arm.is_empty():
		selected_arm = str(Game.s.weapon)
	_hero = UI.layer(self)
	_hero.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var crisp := ShaderMaterial.new()
	crisp.shader = preload("res://game/art/pixel_crisp.gdshader")
	_hero.material = crisp
	_hero.draw.connect(_draw_hero)
	draw.connect(_hero.queue_redraw)
	_build_buttons()
	_build_picker_overlay()
	refresh()


func _build_buttons() -> void:
	for k in buttons:
		if is_instance_valid(buttons[k]):
			buttons[k].queue_free()
	buttons.clear()

	# Top mode tabs & close
	_button("mode_gear", Rect2(224, 30, 152, 48), _set_mode.bind(0), "核心装备与强化")
	_button("mode_arms", Rect2(386, 30, 152, 48), _set_mode.bind(1), "武器与战斗配件")
	_button("close", Rect2(1344, 24, 66, 66), handle_back, "关闭    Esc")

	# Right vertical rail (concise 3 items ONLY: 人物, 背包, 成就 — NO redundant 造型 button!)
	for i in TABS.size():
		var tab: Array = TABS[i]
		var hint: String = ["人物装备    C", "背包    B", "成就    H"][i]
		_button("go_" + str(tab[0]), Rect2(1338, 126 + i * 102, 82, 92), _jump.bind(str(tab[0])), hint)
		buttons["go_" + str(tab[0])].accessibility_name = str(tab[2])

	# Left column — Mode 0: 5 core non-weapon equipment rows (weapons live strictly in Mode 1!)
	for i in IDS.size():
		_button(IDS[i], Rect2(54, 156 + i * 84, 376, 74), _choose_gear.bind(i), "")

	# Left column — Mode 1: 5 weapons + 4 modules
	for i in Gear.WEAPONS.size():
		var wid: String = Gear.WEAPONS[i]
		_button("arm_" + wid, Rect2(54, 156 + i * 68, 376, 60), _choose_arm.bind(wid), "")
	for i in Gear.PARTS.size():
		var pid: String = Gear.PARTS[i]
		var col := i % 2
		var row := i / 2
		_button("arm_" + pid, Rect2(54 + col * 192, 540 + row * 112, 184, 102), _choose_arm.bind(pid), "")

	# Center column: Kit selector (cleanly ABOVE Chef's tall hat!) + click Chef portrait for Outfit
	if Kit.available(Game.s):
		_button("kit", Rect2(526, 126, 288, 52), _cycle_kit.bind(1), "")
		if not underground and Kit.can_change(Game.s):
			_button("kit_left", Rect2(480, 126, 44, 52), _cycle_kit.bind(-1), "")
			_button("kit_right", Rect2(816, 126, 44, 52), _cycle_kit.bind(1), "")
		else:
			buttons.kit.mouse_default_cursor_shape = Control.CURSOR_HELP
	_button("portrait", Rect2(536, 300, 268, 348), _portrait_pressed, "点击播放演示动作" if underground else "点击主厨更换造型")

	# Right column: up to 5 circular weapon gem sockets (Mode 1 unlocked weapon ONLY!)
	for i in MAX_CIRCLES:
		_button("gem_circle_" + str(i), Rect2(912 + i * 74, 294, 58, 58), _open_picker.bind(i), "点击镶嵌或更换宝石")

	# Right column action buttons (positioned dynamically in refresh() — zero overlap with costs!)
	_button("upgrade", Rect2(912, 448, 384, 54), _do_upgrade, "强化装备")
	_button("equip_main", Rect2(912, 448, 102, 54), _equip_selected.bind(false), "设为主手武器")
	_button("equip_spare", Rect2(1022, 448, 102, 54), _equip_selected.bind(true), "设为副手武器")


func _build_picker_overlay() -> void:
	_picker_layer = Control.new()
	_picker_layer.name = "GemPickerPopover"
	_picker_layer.visible = false
	_picker_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_picker_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UI.place(self, _picker_layer, UI.RECT, Control.MOUSE_FILTER_STOP)
	_picker_layer.draw.connect(_draw_picker)

	# Fullscreen transparent click-outside dismissal layer behind the popover card
	_picker_backdrop = _make_bare_btn(_picker_layer, UI.RECT, _close_picker, "")
	_picker_backdrop.mouse_default_cursor_shape = Control.CURSOR_ARROW

	_picker_close = _make_bare_btn(_picker_layer, Rect2(PICKER_RECT.end.x - 42, PICKER_RECT.position.y + 10, 32, 32), _close_picker, "关闭")
	_picker_unequip = _make_bare_btn(_picker_layer, Rect2(PICKER_RECT.end.x - 122, PICKER_RECT.position.y + 10, 74, 32), _picker_clear_slot, "卸下当前槽位宝石")
	_picker_prev = _make_bare_btn(_picker_layer, Rect2(PICKER_RECT.position.x + 16, PICKER_RECT.end.y - 42, 68, 30), _picker_turn.bind(-1), "上一页")
	_picker_next = _make_bare_btn(_picker_layer, Rect2(PICKER_RECT.end.x - 84, PICKER_RECT.end.y - 42, 68, 30), _picker_turn.bind(1), "下一页")

	_picker_btns.clear()
	for i in PICKER_PER_PAGE:
		var col := i % 3
		var row := i / 3
		var br := Rect2(PICKER_RECT.position.x + 14 + col * 124, PICKER_RECT.position.y + 56 + row * 94, 118, 86)
		var b := _make_bare_btn(_picker_layer, br, _picker_choose.bind(i), "")
		_picker_btns.append(b)


func _make_bare_btn(parent: Control, box: Rect2, action: Callable, tip: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.pressed.connect(action)
	b.mouse_entered.connect(_picker_layer.queue_redraw)
	b.mouse_exited.connect(_picker_layer.queue_redraw)
	UI.place(parent, b, box, Control.MOUSE_FILTER_STOP)
	if not tip.is_empty():
		UI.tip(b, tip)
	return b


func _button(key: String, box: Rect2, action: Callable, tip: String) -> void:
	var button := Button.new()
	button.name = key
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	button.pressed.connect(action)
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)
	UI.place(self, button, box, Control.MOUSE_FILTER_STOP)
	if not tip.is_empty():
		UI.tip(button, tip)
		button.accessibility_name = tip
	buttons[key] = button


func _place_btn(button: Button, box: Rect2) -> void:
	button.position = box.position
	button.size = box.size


func _hover(key: String) -> bool:
	return buttons.has(key) and buttons[key].visible and buttons[key].is_hovered()


func _gear(index: int) -> String:
	return IDS[clampi(index, 0, IDS.size() - 1)]


func _attribute(index: int) -> String:
	return ATTRS[clampi(index, 0, ATTRS.size() - 1)]


func _lock_reason(id: String) -> String:
	if Game.has_method("upgrade_lock_reason"):
		return str(Game.call("upgrade_lock_reason", id))
	return ""


func _raw_at(index: int, level: int) -> float:
	var lv := clampi(level, 1, 4)
	if index == 2:
		return float(Game.depth_meters(Game.rope_range(lv)))
	return Game.gear_value(_attribute(index), lv)


func _value_at(index: int, level: int) -> String:
	var value := _raw_at(index, level)
	var number := str(roundi(value)) if is_equal_approx(value, roundf(value)) else String.num(value, 2)
	match index:
		0: return "×" + number
		2: return number + " m"
		3: return number + " s"
		4: return number + " kg"
	return number


func _value(index: int) -> String:
	var id := _gear(index)
	return _value_at(index, int(Game.s.gear.get(id, 1)))


func _active_id() -> String:
	return _gear(selected) if mode == 0 else selected_arm


func _showing_sockets() -> bool:
	return mode == 1 and selected_arm in Gear.WEAPONS and Gear.level(Game.s, selected_arm) > 0


func _socket_center(index: int, total: int) -> Vector2:
	# Distribute 3, 4, or 5 circular sockets evenly across right panel inner width (x=912..1296, center=1104)!
	var step := 94.0 if total <= 3 else (82.0 if total == 4 else 76.0)
	var span := step * float(total - 1)
	var start_x := 1104.0 - span * 0.5
	return Vector2(start_x + float(index) * step, 322.0)


func _state() -> Array:
	var key := [Game.s.weapon, Gear.spare(Game.s), Game.s.get("hull", 0), Game.s.get("look", 0), Kit.current(Game.s), Game.s.credits, Game.s.modules.duplicate(), Gems.installed(Game.s, selected_arm if selected_arm in Gear.WEAPONS else str(Game.s.weapon))]
	for id in Game.s.gear:
		key.append(Game.s.gear[id])
	return key


func refresh() -> void:
	_last = _state()
	_kit_hints()
	var is_gear := mode == 0
	selected = clampi(selected, 0, IDS.size() - 1)
	for i in IDS.size():
		buttons[IDS[i]].visible = is_gear
		var id := _gear(i)
		var desc: String = Catalog.GEAR[id][1]
		if i == 4:
			desc = "容积 %d 格" % int(Game.attr("volume"))
		var head := "%s  %d 级" % [Game.item_name(id), int(Game.s.gear[id])]
		var hint := "%s\n%s %s\n%s" % [head, TITLES[i], _value(i), desc]
		buttons[IDS[i]].accessibility_name = head
		UI.tip(buttons[IDS[i]], hint)

	for wid in Gear.WEAPONS:
		var b: Button = buttons["arm_" + wid]
		b.visible = not is_gear
		var lv := Gear.level(Game.s, wid)
		var tag := "图纸" if lv == 0 else "%d 级 · %d 槽" % [lv, Gems.max_slots(wid)]
		var ammo := Gear.Magazines.tip(Game.s, wid)
		UI.tip(b, "%s  %s\n%s%s" % [Gear.LABELS[wid], tag, Gear.DESCRIPTIONS[wid], ("\n" + ammo) if not ammo.is_empty() else ""])
	for pid in Gear.PARTS:
		var b: Button = buttons["arm_" + pid]
		b.visible = not is_gear
		var lv := Gear.level(Game.s, pid)
		var tag := "图纸" if lv == 0 else "%d 级" % lv
		UI.tip(b, "%s  %s\n%s" % [Gear.LABELS[pid], tag, Gear.DESCRIPTIONS[pid]])

	# Circular weapon gem sockets (strictly visible ONLY in Mode 1 for unlocked weapons!)
	var show_sock := _showing_sockets()
	var scount := Gems.max_slots(selected_arm) if show_sock else 0
	var fitted := Gems.installed(Game.s, selected_arm) if show_sock else []
	for i in MAX_CIRCLES:
		var b: Button = buttons["gem_circle_" + str(i)]
		b.visible = show_sock and i < scount
		if b.visible:
			var sc := _socket_center(i, scount)
			_place_btn(b, Rect2(sc - Vector2(29.0, 29.0), Vector2(58.0, 58.0)))
			if i < fitted.size():
				var gid: String = fitted[i]
				UI.tip(b, "%s  (%s)\n%s\n点击更换或卸下" % [Gems.label(gid), Gems.CAT_LABELS.get(Gems.category(gid), ""), Gems.description(gid)])
			else:
				UI.tip(b, "宝石槽位 %d（空）\n点击从背包中选择宝石镶嵌" % (i + 1))

	# Detail panel action buttons (positioned below circular sockets in Mode 1, or compact in Mode 0!)
	var cur := _active_id()
	var lv := Gear.level(Game.s, cur) if (cur in Gear.WEAPONS or cur in Gear.PARTS) else int(Game.s.gear.get(cur, 1))
	var cost := Game.upgrade_cost(cur)
	var lock_reason := _lock_reason(cur)
	var can_up := not underground and not cost.is_empty() and lock_reason.is_empty() and Game.has(cost)
	var action_y := 456.0 if show_sock else 348.0
	buttons.upgrade.visible = not underground and not cost.is_empty()
	buttons.upgrade.disabled = not can_up
	if buttons.upgrade.visible:
		if not lock_reason.is_empty():
			UI.tip(buttons.upgrade, "%s 暂未解锁\n%s" % [Game.item_name(cur), lock_reason])
		else:
			var verb := "制造" if lv == 0 else "强化"
			var miss := Game.cost_text(cost, true)
			UI.tip(buttons.upgrade, "%s %s\n%s" % [verb, Game.item_name(cur), "材料齐备" if miss.is_empty() else "还缺 " + miss])

	var is_wep := cur in Gear.WEAPONS
	var is_part := cur in Gear.PARTS
	buttons.equip_main.visible = (mode == 1) and lv > 0 and (is_wep or is_part)
	buttons.equip_spare.visible = (mode == 1) and lv > 0 and is_wep
	if buttons.equip_main.visible and buttons.equip_spare.visible:
		if buttons.upgrade.visible:
			_place_btn(buttons.equip_main, Rect2(912, action_y, 102, 52))
			_place_btn(buttons.equip_spare, Rect2(1022, action_y, 102, 52))
			_place_btn(buttons.upgrade, Rect2(1132, action_y, 164, 52))
		else:
			_place_btn(buttons.equip_main, Rect2(912, action_y, 188, 52))
			_place_btn(buttons.equip_spare, Rect2(1108, action_y, 188, 52))
	elif buttons.equip_main.visible:
		if buttons.upgrade.visible:
			_place_btn(buttons.equip_main, Rect2(912, action_y, 186, 52))
			_place_btn(buttons.upgrade, Rect2(1106, action_y, 190, 52))
		else:
			_place_btn(buttons.equip_main, Rect2(912, action_y, 384, 52))
	elif buttons.upgrade.visible:
		_place_btn(buttons.upgrade, Rect2(912, action_y, 384, 52))
	if buttons.equip_main.visible:
		UI.tip(buttons.equip_main, ("卸下配件" if cur in Game.s.modules else "装上配件") if is_part else "设为主手武器")
	if buttons.equip_spare.visible:
		UI.tip(buttons.equip_spare, "设为副手武器")

	if _picker_slot >= 0:
		if not show_sock or _picker_slot >= scount:
			_close_picker()
		else:
			_sync_picker()

	queue_redraw()


func _open_picker(slot_idx: int) -> void:
	if not _showing_sockets():
		return
	_picker_slot = slot_idx
	_picker_page = 0
	_picker_layer.visible = true
	Sound.fx("select")
	_sync_picker()


func _close_picker() -> void:
	if _picker_slot < 0 and not _picker_layer.visible:
		return
	_picker_slot = -1
	_picker_layer.visible = false
	queue_redraw()


func _sync_picker() -> void:
	var gun := selected_arm
	_picker_items = Gems.available_for(Game.s, gun)
	var fitted := Gems.installed(Game.s, gun)
	var has_current := _picker_slot >= 0 and _picker_slot < fitted.size()
	_picker_unequip.visible = has_current
	var total_pages := maxi(1, ceili(float(_picker_items.size()) / float(PICKER_PER_PAGE)))
	_picker_page = clampi(_picker_page, 0, total_pages - 1)
	_picker_prev.visible = total_pages > 1
	_picker_next.visible = total_pages > 1
	_picker_prev.disabled = _picker_page <= 0
	_picker_next.disabled = _picker_page + 1 >= total_pages
	var start := _picker_page * PICKER_PER_PAGE
	for i in PICKER_PER_PAGE:
		var idx := start + i
		var b := _picker_btns[i]
		if idx < _picker_items.size():
			var gid := _picker_items[idx]
			b.visible = true
			UI.tip(b, "%s  [%s]\n%s" % [Gems.label(gid), Gems.CAT_LABELS.get(Gems.category(gid), ""), Gems.description(gid)])
		else:
			b.visible = false
	_picker_layer.queue_redraw()


func _picker_turn(step: int) -> void:
	_picker_page += step
	Sound.fx("click")
	_sync_picker()


func _picker_choose(btn_idx: int) -> void:
	var idx := _picker_page * PICKER_PER_PAGE + btn_idx
	if _picker_slot < 0 or idx < 0 or idx >= _picker_items.size():
		return
	var gid := _picker_items[idx]
	if Gems.set_slot(Game.s, selected_arm, _picker_slot, gid):
		if not underground:
			Game.save_game()
		Sound.fx("servo")
		_notice("已镶嵌 " + Gems.label(gid))
		_close_picker()
		refresh()


func _picker_clear_slot() -> void:
	if _picker_slot < 0:
		return
	if Gems.set_slot(Game.s, selected_arm, _picker_slot, ""):
		if not underground:
			Game.save_game()
		Sound.fx("back")
		_notice("已卸下宝石")
		_close_picker()
		refresh()


func _set_mode(next_mode: int) -> void:
	if mode == next_mode:
		return
	_close_picker()
	mode = clampi(next_mode, 0, 1)
	if mode == 1 and selected_arm.is_empty():
		selected_arm = str(Game.s.weapon)
	Sound.fx("click")
	refresh()


func _choose_gear(index: int) -> void:
	selected = index
	Sound.fx("select")
	refresh()


func _choose_arm(id: String) -> void:
	_close_picker()
	selected_arm = id
	Sound.fx("select")
	refresh()


func _do_upgrade() -> void:
	if underground:
		return
	var id := _active_id()
	var cost := Game.upgrade_cost(id)
	if cost.is_empty():
		return
	var lock_reason := _lock_reason(id)
	if not lock_reason.is_empty():
		_notice(lock_reason)
		Sound.fx("deny")
		return
	if not Game.upgrade(id):
		_notice("还缺 " + Game.cost_text(cost, true))
		Sound.fx("deny")
		return
	_notice(Game.item_name(id) + " 已强化")
	Sound.fx("upgrade")
	refresh()


func _equip_selected(secondary: bool) -> void:
	var id := selected_arm
	var lv := Gear.level(Game.s, id)
	if lv <= 0:
		return
	if id in Gear.PARTS:
		if not Gear.toggle(Game.s, id):
			_notice("配件槽已满，先卸下一件")
			Sound.fx("deny")
			return
	elif not Gear.equip(Game.s, id, secondary):
		return
	if not underground:
		Game.save_game()
	Sound.fx("servo")
	refresh()


func _notice(msg: String) -> void:
	_feedback = msg
	_feedback_t = 2.0
	queue_redraw()


func _trigger_random_show() -> void:
	var next := _rng.randi_range(0, AUTO_SHOWS.size() - 1)
	if next == _show_idx:
		next = (next + 1) % AUTO_SHOWS.size()
	_show_idx = next
	_show_t = 0.0
	_idle_countdown = IDLE_WAIT


func _portrait_pressed() -> void:
	if _picker_slot >= 0:
		_close_picker()
		return
	if underground:
		_trigger_random_show()
		Sound.fx("select")
		queue_redraw()
	else:
		_jump("outfit")


func _jump(section: String) -> void:
	if not _closing and (not underground or section in ["chef", "pack", "medals", "map"]):
		_close_picker()
		Sound.fx("click")
		navigate.emit(section)


func handle_back() -> bool:
	if _picker_slot >= 0:
		_close_picker()
		return true
	if not _closing:
		_closing = true
		closed.emit()
	return true


func _cycle_kit(step: int) -> void:
	if underground or _closing or not Kit.can_change(Game.s):
		return
	var index: int = Kit.IDS.find(Kit.current(Game.s))
	if not Game.choose_kit(Kit.IDS[posmod(index + step, Kit.IDS.size())]):
		return
	Sound.fx("servo")
	refresh()


func _kit_hints() -> void:
	if not buttons.has("kit"):
		return
	var current := Kit.current(Game.s)
	var idx := Kit.IDS.find(current)
	for key: String in ["kit", "kit_left", "kit_right"]:
		if not buttons.has(key):
			continue
		var step := 0 if key == "kit" else (-1 if key == "kit_left" else 1)
		var id: String = Kit.IDS[posmod(idx + step, Kit.IDS.size())]
		var heading: String = Kit.LABEL[id] + "  " + Kit.TOOL[id]
		var detail: String = Kit.BONUS[id]
		if not Kit.COST[id].is_empty():
			detail += "\n" + Kit.COST[id]
		var action := "左右切换    ← / →" if Kit.can_change(Game.s) else "地表白天可更换"
		buttons[key].accessibility_name = heading
		var note: String = Kit.NOTE[id]
		if id == "light":
			note = note % Game.Forage.PICKER
		if id == "heavy":
			note = note % Game.Forage.CASE
		UI.tip(buttons[key], heading + "\n" + detail + "\n" + note + "\n" + action)


func _unhandled_key_input(event: InputEvent) -> void:
	if _closing or not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if _picker_slot >= 0:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_close_picker()
		return
	if event.keycode in [KEY_LEFT, KEY_RIGHT] and not underground and Kit.can_change(Game.s):
		get_viewport().set_input_as_handled()
		_cycle_kit(1 if event.keycode == KEY_RIGHT else -1)
		return
	if event.keycode not in [KEY_Q, KEY_C, KEY_ESCAPE, KEY_B, KEY_TAB, KEY_H, KEY_X, KEY_F, KEY_ENTER, KEY_KP_ENTER]:
		return
	get_viewport().set_input_as_handled()
	match event.keycode:
		KEY_Q:
			Gear.swap(Game.s)
			if not underground:
				Game.save_game()
			Sound.fx("servo")
			refresh()
		KEY_X:
			_set_mode(1 - mode)
		KEY_F:
			if buttons.upgrade.visible:
				_do_upgrade()
		KEY_ENTER, KEY_KP_ENTER:
			if mode == 1:
				_equip_selected(event.shift_pressed)
		KEY_ESCAPE, KEY_C:
			handle_back()
		KEY_B:
			_jump("pack")
		KEY_TAB:
			_jump("map" if underground else "pack")
		KEY_H:
			_jump("medals")


func _process(delta: float) -> void:
	if _state() != _last:
		refresh()
	if _feedback_t > 0.0:
		_feedback_t = maxf(0.0, _feedback_t - delta)
		queue_redraw()
	if not Game.settings.motion:
		return
	_time += delta
	if _show_idx >= 0:
		_show_t += delta
		var dur: float = float(AUTO_SHOWS[_show_idx][2])
		if _show_t >= dur:
			_show_idx = -1
			_show_t = 0.0
			_idle_countdown = IDLE_WAIT
	else:
		_idle_countdown -= delta
		if _idle_countdown <= 0.0:
			_trigger_random_show()
	queue_redraw()


func _draw_hero() -> void:
	var look := Robot.current_look(self)
	if _show_idx >= 0:
		var spec: Array = AUTO_SHOWS[_show_idx]
		var act: String = spec[0]
		var prop: String = spec[1]
		var dur: float = float(spec[2])
		var u := clampf(_show_t / maxf(0.1, dur), 0.0, 1.0)
		var sw := fposmod(_show_t * 1.4, 1.0) if act == "shoot" else -1.0
		var aim_a := -0.06 if prop == "pulse" else (0.08 if prop == "drill" else -0.10)
		if act == "cook":
			ChefLive2D.draw_kitchen_chef(_hero, STAGE_PIVOT, _show_t + 0.6, look, true, ChefLive2D.RIG_TO_LOGICAL * CHEF_SCALE, true)
		else:
			Robot.draw(_hero, STAGE_PIVOT, _time, 1, act, prop, CHEF_SCALE, aim_a, look, sw, u)
		return
	Robot.draw(_hero, STAGE_PIVOT, _time, 1, "idle", "none", CHEF_SCALE, 0.0, look)


func _txt(p: Vector2, line: String, sz: int, col: Color, w: float, align := HORIZONTAL_ALIGNMENT_LEFT, target: CanvasItem = self, shadow := true) -> void:
	var text := L10n.t(line)
	while sz > 12 and UI.FONT.get_string_size(text, 0, -1, sz).x > w:
		sz -= 1
	Ink.text(target, p, text, sz, col, w, align, shadow)


func _draw_wrapped(pos: Vector2, line: String, sz: int, col: Color, max_w: float, max_lines := 2, line_h := 20.0) -> void:
	var text := L10n.t(line).strip_edges()
	if text.is_empty():
		return
	var lines: Array[String] = []
	var cur := ""
	for i in text.length():
		var ch := text.substr(i, 1)
		if ch == "\n":
			lines.append(cur)
			cur = ""
			if lines.size() >= max_lines:
				break
			continue
		var cand := cur + ch
		if not cur.is_empty() and UI.FONT.get_string_size(cand, 0, -1, sz).x > max_w:
			lines.append(cur)
			if lines.size() >= max_lines:
				cur = ""
				break
			cur = ch
		else:
			cur = cand
	if not cur.is_empty() and lines.size() < max_lines:
		lines.append(cur)
	for li in lines.size():
		Ink.text(self, pos + Vector2(0.0, float(li) * line_h), lines[li], sz, col, max_w, HORIZONTAL_ALIGNMENT_LEFT, false)


func _panel_bg(r: Rect2, alpha := 0.94) -> void:
	draw_style_box(UI.box(Color(0.05, 0.095, 0.165, alpha), Color("584c35"), 12, 1), r)


func _draw_header() -> void:
	_panel_bg(Rect2(36, 20, 1280, 68), 0.95)
	_txt(Vector2(58, 63), "主厨装备", 28, GOLD, 160)
	var tabs := [["mode_gear", "装备强化", Rect2(224, 30, 152, 48), mode == 0], ["mode_arms", "武器配件", Rect2(386, 30, 152, 48), mode == 1]]
	for t in tabs:
		var key: String = t[0]
		var r: Rect2 = t[2]
		var active: bool = t[3]
		var hot := _hover(key)
		var bg := Color("1a334e") if active else (Color("14273e") if hot else Color("0d1a2c"))
		var rim := GOLD if active else (MINT if hot else Color("36526d"))
		draw_style_box(UI.box(bg, rim, 9, 2 if active else 1), r)
		_txt(Vector2(r.position.x, r.position.y + 32), t[1], 20, GOLD if active else PAPER, r.size.x, UI.CENTER)
	Cast.item(self, Vector2(1176, 54), "coin", 3.1)
	_txt(Vector2(1204, 63), str(Game.s.credits), 24, GOLD, 100)
	var hot_c := _hover("close")
	draw_style_box(UI.box(Color("1a2d44") if hot_c else Color("0f1e31"), GOLD if hot_c else Color("43607b"), 10, 1), Rect2(1344, 24, 66, 66))
	Dial.mark(self, "close", Vector2(1377, 57), GOLD if hot_c else PAPER, 1.05)


func _draw_left_panel() -> void:
	_panel_bg(Rect2(36, 104, 412, 682), 0.94)
	if mode == 0:
		_txt(Vector2(58, 140), "核心装备", 20, MINT, 220)
		_txt(Vector2(278, 140), "地表可直接强化" if not underground else "井下只读", 16, FOG, 150, UI.RIGHT)
		for i in IDS.size():
			var id := _gear(i)
			var lv := int(Game.s.gear[id])
			var cost := Game.upgrade_cost(id)
			var locked := not _lock_reason(id).is_empty()
			var can_up := not underground and not cost.is_empty() and not locked and Game.has(cost)
			var r := Rect2(54, 156 + i * 84, 376, 74)
			var chosen := i == selected
			var hot := _hover(IDS[i])
			var bg := Color("1a334c") if chosen else (Color("13263b") if hot else Color("0c1828"))
			var rim := GOLD if chosen else (MINT if hot else Color("2b435c"))
			draw_style_box(UI.box(bg, rim, 9, 2 if chosen else 1), r)
			Cast.item(self, r.position + Vector2(36, 37), id, 3.1)
			_txt(r.position + Vector2(72, 33), Game.item_name(id), 20, GOLD if chosen else PAPER, 165)
			_txt(r.position + Vector2(72, 57), "%s  %s" % [TITLES[i], _value(i)], 16, MINT if chosen else FOG, 185)
			var rank_txt := "满级" if cost.is_empty() else "%d 级" % lv
			_txt(r.position + Vector2(256, 44), rank_txt, 18, GOLD if chosen else PAPER, 96, UI.RIGHT)
			if can_up:
				draw_circle(r.position + Vector2(362, 37), 4.5, MINT)
			elif locked and not cost.is_empty():
				draw_circle(r.position + Vector2(362, 37), 4.5, Color("f5b64c"))
		draw_rect(Rect2(54, 596, 376, 1), Color("2b445e"))
		_txt(Vector2(58, 624), "机体核心参数", 17, MINT, 200)
		var core_stats := [
			["armor", "耐久", _value(1), selected == 1],
			["oxygen", "供氧", _value(3), selected == 3],
			["rope", "绳长", _value(2), selected == 2],
			["drill", "钻速", _value(0), selected == 0],
			["pack", "载重", _value(4), selected == 4],
			["pack", "容积", "%d 格" % int(Game.attr("volume")), selected == 4],
		]
		for k in core_stats.size():
			var st: Array = core_stats[k]
			var col := k % 2
			var row := k / 2
			var sx := 56.0 + float(col) * 190.0
			var sy := 640.0 + float(row) * 44.0
			Cast.item(self, Vector2(sx + 16, sy + 18), st[0], 1.9)
			_txt(Vector2(sx + 36, sy + 24), st[1], 15, FOG, 74)
			_txt(Vector2(sx + 110, sy + 24), st[2], 17, GOLD if st[3] else PAPER, 70, UI.RIGHT)
	else:
		_txt(Vector2(58, 140), "主副武器", 20, MINT, 160)
		_txt(Vector2(218, 140), "点击强化与镶嵌", 16, FOG, 210, UI.RIGHT)
		for i in Gear.WEAPONS.size():
			var wid: String = Gear.WEAPONS[i]
			var lv := Gear.level(Game.s, wid)
			var wcost := Game.upgrade_cost(wid)
			var wlocked := not _lock_reason(wid).is_empty()
			var wcan_up := not underground and not wcost.is_empty() and not wlocked and Game.has(wcost)
			var r := Rect2(54, 156 + i * 68, 376, 60)
			var chosen := selected_arm == wid
			var hot := _hover("arm_" + wid)
			var is_main: bool = wid == str(Game.s.weapon)
			var is_spare: bool = wid == Gear.spare(Game.s)
			var bg := Color("1a334c") if chosen else (Color("13263b") if hot else Color("0c1828"))
			var rim := GOLD if chosen else (MINT if is_main else Color("2b435c"))
			draw_style_box(UI.box(bg, rim, 9, 2 if chosen else 1), r)
			Cast.item(self, r.position + Vector2(32, 30), wid, 2.9)
			_txt(r.position + Vector2(66, 30), Gear.LABELS[wid], 19, GOLD if chosen else (PAPER if lv > 0 else FOG), 144)
			# Mini socket dot preview under weapon name showing distinct 3 / 4 / 5 slot counts!
			var scount := Gems.max_slots(wid)
			var fitted := Gems.installed(Game.s, wid)
			for si in scount:
				var dp := r.position + Vector2(72.0 + float(si) * 14.0, 47.0)
				if si < fitted.size():
					draw_circle(dp, 4.0, Gems.tint(fitted[si]))
				else:
					draw_arc(dp, 3.6, 0.0, TAU, 16, Color("486985"), 1.3, true)
			if is_main or is_spare:
				var pill := Rect2(r.position + Vector2(214, 16), Vector2(56, 28))
				draw_style_box(UI.box(Color("154946") if is_main else Color("4a3818"), MINT if is_main else GOLD, 6, 1), pill)
				_txt(pill.position + Vector2(0, 20), "主手" if is_main else "副手", 15, MINT if is_main else GOLD, pill.size.x, UI.CENTER)
			var rtxt := "未制造" if lv == 0 else ("满级" if wcost.is_empty() else "%d 级" % lv)
			_txt(r.position + Vector2(276, 36), rtxt, 17, PAPER if lv > 0 else FOG, 74, UI.RIGHT)
			if wcan_up:
				draw_circle(r.position + Vector2(362, 30), 4.2, MINT)
			elif wlocked and not wcost.is_empty():
				draw_circle(r.position + Vector2(362, 30), 4.2, Color("f5b64c"))

		draw_rect(Rect2(54, 504, 376, 1), Color("2b445e"))
		_txt(Vector2(58, 530), "战斗配件  (%d / 2)" % Game.s.modules.size(), 19, MINT, 360)
		for i in Gear.PARTS.size():
			var pid: String = Gear.PARTS[i]
			var lv := Gear.level(Game.s, pid)
			var armed: bool = pid in Game.s.modules
			var col := i % 2
			var row := i / 2
			var r := Rect2(54 + col * 192, 540 + row * 112, 184, 102)
			var chosen := selected_arm == pid
			var hot := _hover("arm_" + pid)
			var bg := Color("1a334c") if chosen else (Color("123138") if armed else (Color("13263b") if hot else Color("0c1828")))
			var rim := GOLD if chosen else (MINT if armed else Color("2b435c"))
			draw_style_box(UI.box(bg, rim, 9, 2 if chosen else 1), r)
			Cast.item(self, r.position + Vector2(34, 38), pid, 2.8)
			_txt(r.position + Vector2(66, 36), Gear.LABELS[pid], 18, GOLD if chosen else (PAPER if lv > 0 else FOG), 110)
			_txt(r.position + Vector2(66, 60), "未制造" if lv == 0 else "%d 级" % lv, 15, FOG, 90)
			if armed:
				_txt(r.position + Vector2(14, 90), "已装配", 15, MINT, 156, UI.CENTER)


func _draw_center_stage() -> void:
	_panel_bg(Rect2(464, 104, 412, 682), 0.92)
	# Dedicated Upper Kit Card (y=120..248 -> 90+ px clear ABOVE Chef's tall hat! ZERO overlap!)
	var kit_box := Rect2(480, 120, 380, 128)
	draw_style_box(UI.box(Color("0b1627e8"), Color("33506c"), 10, 1), kit_box)
	if Kit.available(Game.s):
		var kid := Kit.current(Game.s)
		var accent: Color = {"light": MINT, "standard": PAPER, "heavy": GOLD}[kid]
		_txt(Vector2(526, 158), Kit.LABEL[kid], 24, accent, 288, UI.CENTER)
		for side in [-1, 1]:
			var kkey := "kit_left" if side < 0 else "kit_right"
			var kp := Vector2(502.0 if side < 0 else 838.0, 150.0)
			if buttons.has(kkey):
				var hot := _hover(kkey)
				Dial.mark(self, "left" if side < 0 else "right", kp, GOLD if hot else accent, 0.72)
		_txt(Vector2(492, 186), Kit.TOOL[kid], 17, PAPER, 356, UI.CENTER)
		if kid == "standard":
			_txt(Vector2(492, 218), "均衡配置  无属性衰减", 16, FOG, 356, UI.CENTER)
		else:
			_txt(Vector2(492, 214), Kit.BONUS[kid], 16, MINT, 356, UI.CENTER)
			if not Kit.COST[kid].is_empty():
				_txt(Vector2(492, 238), Kit.COST[kid], 15, PINK, 356, UI.CENTER)
	else:
		_txt(Vector2(492, 174), "主厨机体", 24, MINT, 356, UI.CENTER)
		_txt(Vector2(492, 208), "状态在线", 17, FOG, 356, UI.CENTER)

	# Illuminated Grounded Holo-Pedestal under Chef (NO redundant bottom hint text pill!)
	draw_set_transform(STAGE_PIVOT + Vector2(0.0, 5.0), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 134.0, Color("071526e8"), true, -1, true)
	draw_arc(Vector2.ZERO, 130.0, 0.0, TAU, 64, Color("5edec866"), 3.0, true)
	draw_arc(Vector2.ZERO, 96.0, 0.0, TAU, 48, Color("f0be6a44"), 2.0, true)
	draw_circle(Vector2.ZERO, 54.0, Color("040a14bb"), true, -1, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

	# Transient toast ONLY when a user action produces feedback (e.g., upgrade/socket confirmation)
	if not _feedback.is_empty() and _feedback_t > 0.0:
		var pill := Rect2(530, 718, 280, 40)
		draw_style_box(UI.box(Color("112338e8"), GOLD, 9, 1), pill)
		_txt(Vector2(pill.position.x, pill.position.y + 27), _feedback, 17, GOLD, pill.size.x, UI.CENTER)


func _draw_right_panel() -> void:
	_panel_bg(Rect2(892, 104, 424, 682), 0.94)
	var id := _active_id()
	var is_wep := id in Gear.WEAPONS
	var is_part := id in Gear.PARTS
	var lv := Gear.level(Game.s, id) if (is_wep or is_part) else int(Game.s.gear.get(id, 1))
	var cost := Game.upgrade_cost(id)
	var lock_reason := _lock_reason(id)
	var is_locked := not lock_reason.is_empty() and not cost.is_empty()
	var can_up := not underground and not cost.is_empty() and not is_locked and Game.has(cost)
	var show_sock := _showing_sockets()

	# Selected item emblem + name + rank
	draw_circle(Vector2(946, 158), 32.0, Color("0c1a2c"), true, -1, true)
	draw_arc(Vector2(946, 158), 32.0, 0.0, TAU, 40, GOLD, 1.8, true)
	Cast.item(self, Vector2(946, 158), id, 3.6)
	_txt(Vector2(994, 152), Game.item_name(id), 26, PAPER, 210)
	var rank_str := "未制造" if lv == 0 else ("已满级" if cost.is_empty() else "%d 级" % lv)
	_txt(Vector2(994, 182), rank_str, 18, GOLD, 160)

	# Concise non-clipping single-line description
	var desc: String = str(Gear.DESCRIPTIONS[id]) if (is_wep or is_part) else str(Catalog.GEAR[id][1])
	var tdesc := L10n.t(desc)
	if UI.FONT.get_string_size(tdesc, 0, -1, 16).x > 384.0 and tdesc.contains("。"):
		var sents := tdesc.split("。", false)
		var short := sents[0] + "。"
		if sents.size() > 1 and UI.FONT.get_string_size(short + sents[1] + "。", 0, -1, 16).x <= 384.0:
			short += sents[1] + "。"
		tdesc = short
	Ink.text(self, Vector2(912, 224), tdesc, 16, FOG, 384)

	# Stat line (Current -> Next)
	var stat_cur := ""
	var stat_next := ""
	if is_wep:
		var prof := Gear.profile(Game.s, id)
		stat_cur = "攻击 %d    射程 %.1f m" % [prof.power, prof.reach / 20.0]
		if lv > 0 and lv < 4:
			stat_next = "→ %d" % Gear.POWER[id][lv]
	elif is_part:
		var amt: float = Gear.BONUSES[id][maxi(0, lv - 1)]
		stat_cur = "+%d" % int(amt) if id == "siphon" else "%s%d%%" % ["+" if id == "focus" else "-", roundi(amt * 100)]
		if lv > 0 and lv < 4:
			var amt2: float = Gear.BONUSES[id][lv]
			stat_next = "→ " + ("+%d" % int(amt2) if id == "siphon" else "%s%d%%" % ["+" if id == "focus" else "-", roundi(amt2 * 100)])
	else:
		stat_cur = "%s  %s" % [TITLES[selected], _value(selected)]
		if not cost.is_empty():
			stat_next = "→ " + _value_at(selected, lv + 1)
	_txt(Vector2(912, 258), stat_cur, 19, PAPER, 250)
	if not stat_next.is_empty():
		_txt(Vector2(1156, 258), stat_next, 19, MINT, 140, UI.RIGHT)

	# Circular Weapon Gem Sockets right inside the Weapon Detail Card (Mode 1 unlocked weapon ONLY!)
	if show_sock:
		draw_rect(Rect2(912, 274, 384, 1), Color("274059"))
		var scount := Gems.max_slots(id)
		var fitted := Gems.installed(Game.s, id)
		for i in scount:
			var sc := _socket_center(i, scount)
			if i > 0:
				var prev_sc := _socket_center(i - 1, scount)
				var mid := (prev_sc + sc) * 0.5
				draw_line(prev_sc + Vector2(28.0, 0.0), sc - Vector2(28.0, 0.0), Color("3c5e7c"), 1.6, true)
				draw_circle(mid, 2.2, Color("69e8d399"))
			var has_g := i < fitted.size()
			var active_slot := _picker_slot == i
			var hot_s := _hover("gem_circle_" + str(i))
			var gcol: Color = Gems.tint(fitted[i]) if has_g else Color("4a6e8d")
			var bg := Color("19324b") if (active_slot or hot_s) else (Color("112337") if has_g else Color("0a1525"))
			var rim := GOLD if active_slot else (gcol if has_g else (MINT if hot_s else Color("3a5975")))
			draw_circle(sc, 27.0, bg, true, -1, true)
			draw_arc(sc, 27.0, 0.0, TAU, 36, rim, 2.4 if (has_g or active_slot or hot_s) else 1.5, true)
			if has_g:
				Gems.icon(self, sc, fitted[i], 42.0)
			else:
				draw_line(sc + Vector2(-7, 0), sc + Vector2(7, 0), Color("5c82a3"), 2.0, true)
				draw_line(sc + Vector2(0, -7), sc + Vector2(0, 7), Color("5c82a3"), 2.0, true)
		_txt(Vector2(912, 376), Gems.combo_summary(fitted), 15, MINT if not fitted.is_empty() else FOG, 384, UI.CENTER)

	# Material costs row (cleanly below sockets in Mode 1 or below stats in Mode 0)
	var cost_y := 418.0 if show_sock else 310.0
	if not underground and not cost.is_empty():
		var keys := cost.keys()
		var cw := 384.0 / float(maxi(1, keys.size()))
		for i in keys.size():
			var cid: String = keys[i]
			var req := int(cost[cid])
			var have := Game.count(cid)
			var cx := 912.0 + float(i) * cw
			Cast.item(self, Vector2(cx + 16, cost_y - 6.0), "coin" if cid == "credits" else cid, 2.2)
			_txt(Vector2(cx + 36, cost_y + 1.0), "%d/%d" % [have, req], 16, MINT if have >= req else PINK, cw - 38)
	elif cost.is_empty():
		_txt(Vector2(912, cost_y), "已强化至最高等级", 17, MINT, 384)
	else:
		_txt(Vector2(912, cost_y), "返回地表后可制造与强化", 17, FOG, 384)

	# Action buttons (high-contrast crisp warm-ivory text on rich burnt-copper primary button)
	if buttons.equip_spare.visible:
		var r_sp: Rect2 = buttons.equip_spare.get_rect()
		var is_sp := id == Gear.spare(Game.s)
		var hot_sp := _hover("equip_spare")
		draw_style_box(UI.box(Color("27394f") if is_sp else (Color("1b334b") if hot_sp else Color("122235")), GOLD if (is_sp or hot_sp) else Color("43607b"), 9, 2 if is_sp else 1), r_sp)
		var sp_lbl := "已副手" if (is_sp and r_sp.size.x < 130.0) else ("当前副手" if is_sp else ("副手" if r_sp.size.x < 130.0 else "设为副手"))
		_txt(r_sp.position + Vector2(0, 33), sp_lbl, 17, GOLD if is_sp else PAPER, r_sp.size.x, UI.CENTER, self, false)

	if buttons.equip_main.visible:
		var r_m: Rect2 = buttons.equip_main.get_rect()
		var hot_m := _hover("equip_main")
		var active_m: bool = (id in Game.s.modules) if is_part else (id == str(Game.s.weapon))
		var lbl_m := ""
		if is_part:
			lbl_m = "卸下配件" if active_m else "装上配件"
		elif r_m.size.x < 130.0:
			lbl_m = "已主手" if active_m else "主手"
		else:
			lbl_m = "当前主手" if active_m else "设为主手"
		draw_style_box(UI.box(Color("16524d") if active_m else (Color("1d3a54") if hot_m else Color("122437")), MINT if (active_m or hot_m) else Color("456480"), 9, 2 if active_m else 1), r_m)
		_txt(r_m.position + Vector2(0, 33), lbl_m, 17, Color("dcfff8") if active_m else PAPER, r_m.size.x, UI.CENTER, self, false)

	if buttons.upgrade.visible:
		var r_u: Rect2 = buttons.upgrade.get_rect()
		var hot_u := _hover("upgrade")
		var fill_u := (Color("df7732") if hot_u else Color("c75d24")) if can_up else (Color("2a1f10") if is_locked else Color("182433"))
		var rim_u := GOLD if can_up else (Color("e0a448") if is_locked else Color("33485e"))
		draw_style_box(UI.box(fill_u, rim_u, 9, 2 if (can_up or is_locked) else 1), r_u)
		var up_lbl := "需达成解锁条件" if is_locked else ("制造" if lv == 0 else "强化")
		_txt(r_u.position + Vector2(0, 34), up_lbl, 20 if is_locked else 21, PAPER if can_up else (GOLD if is_locked else FOG), r_u.size.x, UI.CENTER, self, false)

	# Lower detail section: Mode 0 = Growth Preview & Unlock Conditions (NO duplicate 6-stat list!)
	var sep_y := 532.0 if show_sock else 422.0
	draw_rect(Rect2(912, sep_y, 384, 1), Color("28415a"))
	if mode == 0:
		_draw_growth_and_unlock(id, lv, cost, lock_reason, can_up, sep_y)
	elif show_sock:
		var fitted := Gems.installed(Game.s, id)
		_txt(Vector2(912, sep_y + 30), "当前连锁效果  (%d / %d 槽)" % [fitted.size(), Gems.max_slots(id)], 18, GOLD, 384)
		if fitted.is_empty():
			_txt(Vector2(912, sep_y + 74), "未镶嵌宝石，点击上方圆形槽位从背包选装。", 16, FOG, 384)
		else:
			var row_step := 33.0 if is_locked else 38.0
			for gi in fitted.size():
				var gid: String = fitted[gi]
				var gy := sep_y + 44.0 + float(gi) * row_step
				Gems.icon(self, Vector2(928, gy + 12), gid, 26.0)
				_txt(Vector2(948, gy + 17), Gems.label(gid), 15, Gems.tint(gid), 98)
				_txt(Vector2(1048, gy + 17), Gems.short_tag(gid), 14, PAPER, 244)
		if is_locked:
			draw_style_box(UI.box(Color("2b1e0c"), Color("f5b64c"), 8, 1), Rect2(912, 722, 384, 48))
			Ink.pill(self, Rect2(920, 734, 78, 24), "解锁条件", Color("f5b64c"), 13)
			_txt(Vector2(1006, 751), lock_reason, 14, Color("ffe8b8"), 282)
	else:
		_txt(Vector2(912, sep_y + 34), "战斗配件说明" if is_part else "武器蓝图说明", 18, MINT, 384)
		_draw_wrapped(Vector2(912, sep_y + 68), "最多同时装配 2 件战斗配件，对主副手均生效。" if is_part else "制造解锁后即可在上方圆形槽位自由组合宝石。", 15, FOG, 384, 2, 22.0)
		if is_locked:
			draw_style_box(UI.box(Color("2b1e0c"), Color("f5b64c"), 9, 2), Rect2(912, 668, 384, 100))
			Ink.pill(self, Rect2(924, 680, 86, 24), "解锁条件", Color("f5b64c"), 14)
			_txt(Vector2(1018, 697), "剧情/探索进度门槛", 14, GOLD, 266, UI.RIGHT)
			_draw_wrapped(Vector2(924, 728), lock_reason, 15, Color("ffe8b8"), 360, 2, 22.0)


func _draw_growth_and_unlock(id: String, lv: int, cost: Dictionary, lock_reason: String, can_up: bool, sep_y: float) -> void:
	var maxed := cost.is_empty()
	var is_locked := not lock_reason.is_empty() and not maxed
	_txt(Vector2(912, sep_y + 28), "升级成长预览与解锁条件", 18, MINT, 286)
	_txt(Vector2(1204, sep_y + 28), "LV %d / 4" % lv, 16, GOLD, 92, UI.RIGHT)

	# 1. Stat Growth Progress Bar & 4-Tier Ladder (y=464..586)
	var growth_rect := Rect2(912, sep_y + 42.0, 384, 124)
	draw_style_box(UI.box(Color("0b1727"), Color("28415a"), 9, 1), growth_rect)
	var cur_raw := _raw_at(selected, lv)
	var next_lv := mini(4, lv + 1)
	var next_raw := _raw_at(selected, next_lv)
	var max_raw := maxf(0.01, _raw_at(selected, 4))
	var cur_ratio := clampf(cur_raw / max_raw, 0.0, 1.0)
	var next_ratio := clampf(next_raw / max_raw, 0.0, 1.0)
	_txt(Vector2(926, growth_rect.position.y + 26.0), TITLES[selected] + "成长", 15, FOG, 92)
	if maxed:
		_txt(Vector2(1022, growth_rect.position.y + 26.0), "已达最高强化档位", 15, GOLD, 260, UI.RIGHT)
	else:
		var delta_raw := next_raw - cur_raw
		var delta_s := ""
		match selected:
			0: delta_s = "+%d%%" % roundi((next_raw / maxf(0.01, cur_raw) - 1.0) * 100.0)
			2: delta_s = "+%dm" % roundi(delta_raw)
			3: delta_s = "+%ds" % roundi(delta_raw)
			4: delta_s = "+%dkg" % roundi(delta_raw)
			_: delta_s = "+%d" % roundi(delta_raw)
		_txt(Vector2(1018, growth_rect.position.y + 26.0), "%s → %s (%s)" % [_value_at(selected, lv), _value_at(selected, next_lv), delta_s], 15, MINT, 264, UI.RIGHT)

	var bar := Rect2(926, growth_rect.position.y + 38.0, 356, 16)
	draw_style_box(UI.box(Color("07111d"), Color("2c4762"), 6, 1), bar)
	if next_ratio > cur_ratio:
		draw_rect(Rect2(bar.position.x + 2.0, bar.position.y + 2.0, maxf(2.0, (bar.size.x - 4.0) * next_ratio), bar.size.y - 4.0), Color(MINT, 0.36))
	draw_rect(Rect2(bar.position.x + 2.0, bar.position.y + 2.0, maxf(4.0, (bar.size.x - 4.0) * cur_ratio), bar.size.y - 4.0), GOLD if maxed else Color("e9ae52"))
	for tier in range(1, 4):
		var tx := bar.position.x + 2.0 + (bar.size.x - 4.0) * clampf(_raw_at(selected, tier) / max_raw, 0.0, 1.0)
		draw_line(Vector2(tx, bar.position.y + 1.0), Vector2(tx, bar.end.y - 1.0), Color("07111d"), 1.5)

	# 4-tier numeric comparison strip
	for k in 4:
		var cell := Rect2(924.0 + float(k) * 90.5, growth_rect.position.y + 64.0, 84.5, 48.0)
		var is_cur := (k + 1) == lv
		var is_nxt := (not maxed) and (k + 1) == next_lv
		var cbg := Color("19314a") if is_cur else (Color("102736") if is_nxt else Color("08121f"))
		var crim := GOLD if is_cur else (MINT if is_nxt else Color("22384f"))
		draw_style_box(UI.box(cbg, crim, 6, 1), cell)
		_txt(Vector2(cell.position.x, cell.position.y + 19.0), "%d 级" % (k + 1), 13, GOLD if is_cur else (MINT if is_nxt else FOG), cell.size.x, UI.CENTER, self, false)
		_txt(Vector2(cell.position.x, cell.position.y + 39.0), _value_at(selected, k + 1), 14, PAPER if (is_cur or is_nxt) else FOG, cell.size.x, UI.CENTER, self, false)

	# 2. Stratum Capability / Equipment Role Card (y=598..672)
	var role_rect := Rect2(912, growth_rect.end.y + 10.0, 384, 72)
	draw_style_box(UI.box(Color("0b1727"), Color("274059"), 9, 1), role_rect)
	var has_prot := Outfit.enabled(Game.s)
	var cap_m := Game.depth_meters(Outfit.depth_limit(Game.s))
	var role_title := ""
	var role_tag := ""
	var role_body := ""
	match id:
		"drill":
			role_title = "凿岩提速 · 岩层协同"
			role_tag = ("抗压上限 %d m" % cap_m) if has_prot else "全地形提速"
			role_body = "冲击钻加快挖矿并省氧；解锁更深岩层权限需在「深井防护」升级深层抗压罩。" if has_prot else "显著加快岩脉与硬层凿穿效率，降低单潜氧气消耗。"
		"rope":
			role_title = "直井下探与绕岩余量"
			role_tag = ("抗压上限 %d m" % cap_m) if has_prot else ("当前 %s" % _value(2))
			role_body = "与深层抗压罩共同决定可达深度，并为横向绕岩与矿样采集保留绳索余量。" if has_prot else "延长可抵达的地下深度，深入古门与深层矿脉。"
		"oxygen":
			role_title = "高压储气与深层续航"
			role_tag = "当前 " + _value(3)
			role_body = "提升储氧上限并缓减深层毒雾与高压区的额外耗氧压力。"
		"armor":
			role_title = "机体耐久与抗冲击"
			role_tag = "当前 " + _value(1)
			role_body = "提高生命值上限，增强高处坠落与深层守卫遭遇战的生存容错。"
		"pack":
			role_title = "负重与货舱容积双提升"
			role_tag = "当前 %d 格" % int(Game.attr("volume"))
			role_body = ("下级升至 %s / %d 格，单潜可带回更多珍稀矿材与食材。" % [_value_at(4, next_lv), int(Game.gear_value("volume", next_lv))]) if not maxed else "载重与货舱容积均已强化至最高规格。"
	_txt(Vector2(926, role_rect.position.y + 23.0), role_title, 15, GOLD, 232)
	_txt(Vector2(1158, role_rect.position.y + 23.0), role_tag, 14, MINT, 124, UI.RIGHT)
	_draw_wrapped(Vector2(926, role_rect.position.y + 44.0), role_body, 13, FOG, 356, 2, 18.0)

	# 3. Quest Unlock Gate / Local Craft Status Card (y=680..772)
	var gate_rect := Rect2(912, role_rect.end.y + 10.0, 384, 90)
	if is_locked:
		draw_style_box(UI.box(Color("2b1e0c"), Color("f5b64c"), 10, 2), gate_rect)
		Ink.pill(self, Rect2(924, gate_rect.position.y + 11.0, 86, 24), "解锁条件", Color("f5b64c"), 14)
		_txt(Vector2(1018, gate_rect.position.y + 28.0), "剧情任务 / 探索里程碑", 14, GOLD, 266, UI.RIGHT)
		_draw_wrapped(Vector2(924, gate_rect.position.y + 56.0), lock_reason, 15, Color("ffe8b8"), 360, 2, 21.0)
	elif maxed:
		draw_style_box(UI.box(Color("0b1f28"), Color("5eb8a8"), 9, 1), gate_rect)
		Ink.pill(self, Rect2(924, gate_rect.position.y + 11.0, 74, 24), "已满级", MINT, 14)
		_txt(Vector2(1008, gate_rect.position.y + 28.0), "工艺强化完成", 14, GOLD, 276, UI.RIGHT)
		_draw_wrapped(Vector2(924, gate_rect.position.y + 56.0), "该核心装备已完成全部 4 级强化，各项参数达到巅峰。", 14, FOG, 360, 2, 20.0)
	else:
		draw_style_box(UI.box(Color("0b1929"), Color("2f566c"), 9, 1), gate_rect)
		Ink.pill(self, Rect2(924, gate_rect.position.y + 11.0, 74, 24), "已解锁", MINT, 14)
		var craft_tag := "强化条件已满足"
		var craft_col := FOG
		if Game.s.world.get("continent", {}).has("relief") and Catalog.GEAR.has(id):
			var idx := clampi(lv - 1, 0, Catalog.GEAR[id][2].size() - 1)
			var base_cr: int = int(Catalog.GEAR[id][2][idx].credits)
			var local_ok := int(cost.get("credits", base_cr)) < base_cr
			if local_ok:
				craft_tag = "本地矿样工艺 −8%"
				craft_col = MINT
			else:
				var adepth: int = Assay.LOW[clampi(idx, 0, Assay.LOW.size() - 1)]
				craft_tag = "采矿样 ×%d (%dm+) 省料" % [lv, Game.depth_meters(adepth)]
				craft_col = GOLD
		_txt(Vector2(1006, gate_rect.position.y + 28.0), craft_tag, 14, craft_col, 278, UI.RIGHT)
		var foot := ""
		var foot_col := FOG
		if can_up:
			foot = "材料齐备，点击上方「强化」按钮或按 F 键即可升级。"
			foot_col = MINT
		elif underground:
			foot = "当前位于井下，返回地表飞船旁后即可执行装备强化。"
			foot_col = FOG
		else:
			foot = "当前缺少：" + Game.cost_text(cost, true)
			foot_col = PINK
		_draw_wrapped(Vector2(924, gate_rect.position.y + 56.0), foot, 14, foot_col, 360, 2, 20.0)


func _draw_picker() -> void:
	if not _picker_layer.visible:
		return
	var c := _picker_layer
	c.draw_rect(UI.RECT, Color(0.02, 0.04, 0.08, 0.45))
	c.draw_style_box(UI.box(Color("0c192cf5"), GOLD, 12, 2), PICKER_RECT)
	_txt(PICKER_RECT.position + Vector2(18, 33), "背包宝石 · 槽位 %d" % (_picker_slot + 1), 19, GOLD, 220, HORIZONTAL_ALIGNMENT_LEFT, c, false)

	# Close X button
	var r_cl := _picker_close.get_rect()
	c.draw_style_box(UI.box(Color("1c3048") if _picker_close.is_hovered() else Color("112033"), GOLD if _picker_close.is_hovered() else Color("446380"), 7, 1), r_cl)
	Dial.mark(c, "close", r_cl.get_center(), PAPER, 0.65)

	# Unequip button (only if current slot holds a gem)
	if _picker_unequip.visible:
		var r_un := _picker_unequip.get_rect()
		c.draw_style_box(UI.box(Color("45232b") if _picker_unequip.is_hovered() else Color("2a1820"), PINK, 7, 1), r_un)
		_txt(r_un.position + Vector2(0, 22), "卸下", 15, PINK, r_un.size.x, UI.CENTER, c, false)

	c.draw_rect(Rect2(PICKER_RECT.position.x + 14, PICKER_RECT.position.y + 48, PICKER_RECT.size.x - 28, 1), Color("2b4662"))

	# Empty bag state -> cleanly shows "空"
	if _picker_items.is_empty():
		_txt(Vector2(PICKER_RECT.position.x, PICKER_RECT.position.y + 210), "空", 36, FOG, PICKER_RECT.size.x, UI.CENTER, c, false)
		return

	var start := _picker_page * PICKER_PER_PAGE
	for i in PICKER_PER_PAGE:
		var idx := start + i
		if idx >= _picker_items.size():
			break
		var gid := _picker_items[idx]
		var br := _picker_btns[i].get_rect()
		var hot := _picker_btns[i].is_hovered()
		var gcol := Gems.tint(gid)
		c.draw_style_box(UI.box(Color("18324c") if hot else Color("0f1f33"), gcol if hot else Color("33506b"), 9, 2 if hot else 1), br)
		Gems.icon(c, br.position + Vector2(br.size.x * 0.5, 29.0), gid, 44.0)
		_txt(br.position + Vector2(4, 64), Gems.label(gid), 15, PAPER, br.size.x - 8, UI.CENTER, c, false)
		_txt(br.position + Vector2(4, 80), Gems.short_tag(gid), 12, gcol, br.size.x - 8, UI.CENTER, c, false)

	# Pager footer when player owns > 9 gems
	var total_pages := maxi(1, ceili(float(_picker_items.size()) / float(PICKER_PER_PAGE)))
	if total_pages > 1:
		for btn: Button in [_picker_prev, _picker_next]:
			var r := btn.get_rect()
			c.draw_style_box(UI.box(Color("19314a") if btn.is_hovered() and not btn.disabled else Color("102033"), Color("4a6d8c"), 7, 1), r)
		_txt(_picker_prev.get_rect().position + Vector2(0, 21), "上一页", 14, PAPER if not _picker_prev.disabled else FOG, _picker_prev.size.x, UI.CENTER, c, false)
		_txt(_picker_next.get_rect().position + Vector2(0, 21), "下一页", 14, PAPER if not _picker_next.disabled else FOG, _picker_next.size.x, UI.CENTER, c, false)
		_txt(Vector2(PICKER_RECT.position.x, PICKER_RECT.end.y - 21), "%d / %d" % [_picker_page + 1, total_pages], 15, GOLD, PICKER_RECT.size.x, UI.CENTER, c, false)


func _draw_rail() -> void:
	for i in TABS.size():
		var tab: Array = TABS[i]
		var key: String = "go_" + str(tab[0])
		var r := Rect2(1338, 126 + i * 102, 82, 92)
		var active := i == 0
		var hot := _hover(key)
		var bg := Color("1b334c") if active else (Color("14273e") if hot else Color("0d1a2ce0"))
		var rim := GOLD if active else (MINT if hot else Color("334f6b"))
		draw_style_box(UI.box(bg, rim, 10, 2 if active else 1), r)
		var ic := Vector2(r.position.x + r.size.x * 0.5, r.position.y + 34.0)
		Cast.item(self, ic, str(tab[1]), 3.1)
		_txt(Vector2(r.position.x, r.position.y + 78), str(tab[2]), 18, GOLD if (active or hot) else PAPER, r.size.x, UI.CENTER)


func _draw() -> void:
	draw_rect(UI.RECT, Color("07101ee6"))
	_draw_header()
	_draw_left_panel()
	_draw_center_stage()
	_draw_right_panel()
	_draw_rail()
