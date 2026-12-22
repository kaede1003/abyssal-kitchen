extends Control
## Unified Character Equipment, Upgrade, Weapon/Module & Gem Socketing Console.
## Consolidates all gear inspection, surface upgrades, weapon/module loadout,
## descent kit selection, and weapon gem socketing into one clean dark-slate screen
## (removing the bloated standalone Armory popup).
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

const IDS := ["drill", "armor", "weapon", "rope", "oxygen", "pack"]
const ATTRS := ["drill", "hp", "weapon", "rope", "oxygen", "weight"]
const TITLES := ["钻速", "耐久", "攻击", "绳长", "供氧", "载重"]
const ORDER := [1, 4, 3, 0, 5, 2]
const TABS := [
	["chef", "cook", "人物", "C"],
	["pack", "pack", "背包", "B"],
	["medals", "achievement", "成就", "H"],
	["outfit", "", "造型", ""],
]

const GOLD := Color("f5c469")
const MINT := Color("69e8d3")
const PAPER := Color("f6ebd2")
const FOG := Color("9bb4cc")
const PINK := Color("ff8e7a")
const INK := Color("0a1322")
const WEAPON := 2

const STAGE_PIVOT := Vector2(670.0, 608.0)
const CHEF_SCALE := 9.6

# Autonomous showcase actions: [action, gear_override, duration_s]
const AUTO_SHOWS := [
	["dig", "drill", 2.4],
	["shoot", "blade", 1.7],
	["shoot", "pulse", 1.9],
	["cook", "none", 3.2],
	["wave", "none", 2.2],
]
const IDLE_WAIT := 10.0

var underground := false
var mode := 0 # 0 = 装备强化, 1 = 武器配件
var selected := WEAPON # index into IDS when mode==0
var selected_arm := "" # weapon or module id when mode==1
var buttons := {}
var _time := 0.0
var _closing := false
var _last := []
var _feedback := ""
var _feedback_t := 0.0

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

	# Right vertical rail (concise 4 items on surface, 3 underground — NO Armory / NO Upgrade clutter!)
	var rail_count := 3 if underground else TABS.size()
	for i in rail_count:
		var tab: Array = TABS[i]
		var hint: String = ["人物装备    C", "背包    B", "成就    H", "更改主厨造型"][i]
		_button("go_" + tab[0], Rect2(1338, 126 + i * 102, 82, 92), _jump.bind(tab[0]), hint)
		buttons["go_" + tab[0]].accessibility_name = tab[2]

	# Left column buttons — Mode 0: 6 core equipment rows
	for i in IDS.size():
		_button(IDS[i], Rect2(54, 156 + i * 74, 376, 66), _choose_gear.bind(i), "")

	# Left column buttons — Mode 1: 5 weapons + 4 modules
	for i in Gear.WEAPONS.size():
		var wid: String = Gear.WEAPONS[i]
		_button("arm_" + wid, Rect2(54, 156 + i * 68, 376, 60), _choose_arm.bind(wid), "")
	for i in Gear.PARTS.size():
		var pid: String = Gear.PARTS[i]
		var col := i % 2
		var row := i / 2
		_button("arm_" + pid, Rect2(54 + col * 192, 540 + row * 112, 184, 102), _choose_arm.bind(pid), "")

	# Center column: Kit selector (cleanly ABOVE Chef head — zero text overlap!) & click portrait for Outfit
	if Kit.available(Game.s):
		_button("kit", Rect2(526, 126, 288, 52), _cycle_kit.bind(1), "")
		if not underground and Kit.can_change(Game.s):
			_button("kit_left", Rect2(480, 126, 44, 52), _cycle_kit.bind(-1), "")
			_button("kit_right", Rect2(816, 126, 44, 52), _cycle_kit.bind(1), "")
		else:
			buttons.kit.mouse_default_cursor_shape = Control.CURSOR_HELP
	_button("portrait", Rect2(536, 300, 268, 330), _portrait_pressed, "点击播放演示动作" if underground else "更改主厨造型")

	# Right column top: inline Upgrade / Build & Equip Main / Spare / Toggle Module
	# Rects are dynamically arranged on the single action row y=336..388 in refresh() so they NEVER overlap material costs!
	_button("upgrade", Rect2(912, 336, 384, 52), _do_upgrade, "强化装备")
	_button("equip_main", Rect2(912, 336, 102, 52), _equip_selected.bind(false), "设为主手武器")
	_button("equip_spare", Rect2(1022, 336, 102, 52), _equip_selected.bind(true), "设为副手武器")

	# Right column bottom: Integrated Weapon Gem Socketing (2 active slots + swap + clear + 6 gem cards)
	_button("gem_slot_0", Rect2(912, 474, 134, 62), _remove_gem.bind(0), "取下触发槽宝石")
	_button("gem_swap", Rect2(1054, 484, 44, 42), _swap_gems, "交换宝石顺序")
	_button("gem_slot_1", Rect2(1106, 474, 134, 62), _remove_gem.bind(1), "取下效果槽宝石")
	_button("gem_clear", Rect2(1248, 484, 48, 42), _clear_gems, "清空当前武器宝石")
	for i in Gems.IDS.size():
		var gid: String = Gems.IDS[i]
		var col := i % 3
		var row := i / 3
		_button("gem_" + gid, Rect2(912 + col * 130, 588 + row * 90, 122, 82), _pick_gem.bind(gid), "")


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
	return str(Game.s.weapon) if index == WEAPON else IDS[index]


func _attribute(index: int) -> String:
	return str(Game.s.weapon) if index == WEAPON else ATTRS[index]


func _value(index: int) -> String:
	var value: float = Game.attr(_attribute(index))
	var number := str(roundi(value)) if is_equal_approx(value, roundf(value)) else String.num(value, 2)
	match index:
		0: return "×" + number
		3: return number + " m"
		4: return number + " s"
		5: return number + " kg"
	return number


func _active_id() -> String:
	return _gear(selected) if mode == 0 else selected_arm


func _gem_weapon() -> String:
	if mode == 1 and selected_arm in Gear.WEAPONS and Gear.level(Game.s, selected_arm) > 0:
		return selected_arm
	return str(Game.s.weapon)


func _state() -> Array:
	var key := [Game.s.weapon, Gear.spare(Game.s), Game.s.get("hull", 0), Game.s.get("look", 0), Kit.current(Game.s), Game.s.credits, Game.s.modules.duplicate(), Gems.installed(Game.s, _gem_weapon())]
	for id in Game.s.gear:
		key.append(Game.s.gear[id])
	return key


func refresh() -> void:
	_last = _state()
	_kit_hints()
	var is_gear := mode == 0
	for i in IDS.size():
		buttons[IDS[i]].visible = is_gear
		var id := _gear(i)
		var desc: String = Gear.DESCRIPTIONS[id] if i == WEAPON else Catalog.GEAR[id][1]
		if i == 5:
			desc = "容积 %d 格" % int(Game.attr("volume"))
		elif i == WEAPON:
			desc += preload("res://game/world/reef_gun.gd").suffix(Game.s, id)
		var head := "%s  %d 级" % [Game.item_name(id), int(Game.s.gear[id])]
		var hint := "%s\n%s %s\n%s" % [head, TITLES[i], _value(i), desc]
		buttons[IDS[i]].accessibility_name = head
		UI.tip(buttons[IDS[i]], hint)

	for wid in Gear.WEAPONS:
		var b: Button = buttons["arm_" + wid]
		b.visible = not is_gear
		var lv := Gear.level(Game.s, wid)
		var tag := "图纸" if lv == 0 else "%d 级" % lv
		var ammo := Gear.Magazines.tip(Game.s, wid)
		UI.tip(b, "%s  %s\n%s%s" % [Gear.LABELS[wid], tag, Gear.DESCRIPTIONS[wid], ("\n" + ammo) if not ammo.is_empty() else ""])
	for pid in Gear.PARTS:
		var b: Button = buttons["arm_" + pid]
		b.visible = not is_gear
		var lv := Gear.level(Game.s, pid)
		var tag := "图纸" if lv == 0 else "%d 级" % lv
		UI.tip(b, "%s  %s\n%s" % [Gear.LABELS[pid], tag, Gear.DESCRIPTIONS[pid]])

	# Detail panel action buttons
	var cur := _active_id()
	var lv := Gear.level(Game.s, cur) if (cur in Gear.WEAPONS or cur in Gear.PARTS) else int(Game.s.gear.get(cur, 1))
	var cost := Game.upgrade_cost(cur)
	var can_up := not underground and not cost.is_empty() and Game.has(cost)
	buttons.upgrade.visible = not underground and not cost.is_empty()
	buttons.upgrade.disabled = not can_up
	if buttons.upgrade.visible:
		var verb := "制造" if lv == 0 else "强化"
		var miss := Game.cost_text(cost, true)
		UI.tip(buttons.upgrade, "%s %s\n%s" % [verb, Game.item_name(cur), "材料齐备" if miss.is_empty() else "还缺 " + miss])

	var is_wep := cur in Gear.WEAPONS
	var is_part := cur in Gear.PARTS
	buttons.equip_main.visible = (mode == 1) and lv > 0 and (is_wep or is_part)
	buttons.equip_spare.visible = (mode == 1) and lv > 0 and is_wep
	if buttons.equip_main.visible and buttons.equip_spare.visible:
		if buttons.upgrade.visible:
			_place_btn(buttons.equip_main, Rect2(912, 336, 102, 52))
			_place_btn(buttons.equip_spare, Rect2(1022, 336, 102, 52))
			_place_btn(buttons.upgrade, Rect2(1132, 336, 164, 52))
		else:
			_place_btn(buttons.equip_main, Rect2(912, 336, 188, 52))
			_place_btn(buttons.equip_spare, Rect2(1108, 336, 188, 52))
	elif buttons.equip_main.visible:
		if buttons.upgrade.visible:
			_place_btn(buttons.equip_main, Rect2(912, 336, 186, 52))
			_place_btn(buttons.upgrade, Rect2(1106, 336, 190, 52))
		else:
			_place_btn(buttons.equip_main, Rect2(912, 336, 384, 52))
	elif buttons.upgrade.visible:
		_place_btn(buttons.upgrade, Rect2(912, 336, 384, 52))
	if buttons.equip_main.visible:
		if is_part:
			UI.tip(buttons.equip_main, "卸下配件" if cur in Game.s.modules else "装上配件")
		else:
			UI.tip(buttons.equip_main, "设为主手武器")
	if buttons.equip_spare.visible:
		UI.tip(buttons.equip_spare, "设为副手武器")

	# Integrated Gem Socketing tooltips
	for i in Gems.IDS.size():
		var gid: String = Gems.IDS[i]
		var b: Button = buttons["gem_" + gid]
		var fee: Array = Gems.TRIBUTE[gid]
		var tip := "%s\n%s\n%s  %s ×%d  %d 星币" % [Gems.LABELS[gid], Gems.DESCRIPTIONS[gid], Gems.MERCHANT[gid], Game.item_name(fee[0]), fee[1], Gems.price(Game.s, gid)]
		if not Gems.unlocked(Game.s, gid):
			tip += "\n须先击败 " + Game.bounty(Gems.DEEDS[gid])
		UI.tip(b, tip)

	queue_redraw()


func _set_mode(next_mode: int) -> void:
	if mode == next_mode:
		return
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


func _pick_gem(gid: String) -> void:
	var gun := _gem_weapon()
	var pair := Gems.installed(Game.s, gun)
	if gid in pair:
		_remove_gem(pair.find(gid))
		return
	if Gems.count(Game.s, gid) <= Gems.used(Game.s, gid):
		_notice("先从另一件武器取下" if Gems.count(Game.s, gid) > 0 else "可在" + Gems.MERCHANT[gid] + "换取")
		Sound.fx("deny")
		return
	var next_pair := pair.duplicate()
	if next_pair.size() == 2:
		next_pair.pop_back()
	next_pair.append(gid)
	if Gems.set_pair(Game.s, gun, next_pair):
		if not underground:
			Game.save_game()
		Sound.fx("servo")
		refresh()


func _remove_gem(slot_idx: int) -> void:
	var gun := _gem_weapon()
	var pair := Gems.installed(Game.s, gun)
	if slot_idx < pair.size():
		var next_pair := pair.duplicate()
		next_pair.remove_at(slot_idx)
		if Gems.set_pair(Game.s, gun, next_pair):
			if not underground:
				Game.save_game()
			Sound.fx("servo")
			refresh()


func _swap_gems() -> void:
	var gun := _gem_weapon()
	var pair := Gems.installed(Game.s, gun)
	if pair.size() == 2 and Gems.set_pair(Game.s, gun, [pair[1], pair[0]]):
		if not underground:
			Game.save_game()
		Sound.fx("servo")
		refresh()


func _clear_gems() -> void:
	var gun := _gem_weapon()
	if not Gems.installed(Game.s, gun).is_empty() and Gems.set_pair(Game.s, gun, []):
		if not underground:
			Game.save_game()
		Sound.fx("back")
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
	if underground:
		_trigger_random_show()
		Sound.fx("select")
		queue_redraw()
	else:
		_jump("outfit")


func _jump(section: String) -> void:
	if not _closing and (not underground or section in ["chef", "pack", "medals", "map"]):
		Sound.fx("click")
		navigate.emit(section)


func handle_back() -> bool:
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
	# Autonomous random showcase: play 1 random action with matching prop -> wait 10s in grounded idle -> next action!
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
	# Strictly autonomous facing=1 grounded showcase (NEVER swaps tool on mouse hover, NEVER rotates toward cursor!)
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


func _txt(p: Vector2, line: String, sz: int, col: Color, w: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var text := L10n.t(line)
	while sz > 14 and UI.FONT.get_string_size(text, 0, -1, sz).x > w:
		sz -= 1
	Ink.text(self, p, text, sz, col, w, align)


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
			var can_up := not underground and not cost.is_empty() and Game.has(cost)
			var r := Rect2(54, 156 + i * 74, 376, 66)
			var chosen := i == selected
			var hot := _hover(IDS[i])
			var bg := Color("1a334c") if chosen else (Color("13263b") if hot else Color("0c1828"))
			var rim := GOLD if chosen else (MINT if hot else Color("2b435c"))
			draw_style_box(UI.box(bg, rim, 9, 2 if chosen else 1), r)
			Cast.item(self, r.position + Vector2(34, 33), id, 3.0)
			_txt(r.position + Vector2(68, 30), Game.item_name(id), 20, GOLD if chosen else PAPER, 165)
			_txt(r.position + Vector2(68, 53), "%s  %s" % [TITLES[i], _value(i)], 16, MINT if chosen else FOG, 185)
			var rank_txt := "满级" if cost.is_empty() else "%d 级" % lv
			_txt(r.position + Vector2(256, 40), rank_txt, 18, GOLD if chosen else PAPER, 96, UI.RIGHT)
			if can_up:
				draw_circle(r.position + Vector2(362, 33), 4.5, MINT)
		# Compact 2x3 live stat summary card at bottom of left panel
		draw_rect(Rect2(54, 608, 376, 1), Color("2b445e"))
		_txt(Vector2(58, 634), "机体实时参数", 17, FOG, 200)
		for k in ORDER.size():
			var idx: int = ORDER[k]
			var col := k % 2
			var row := k / 2
			var sx := 56.0 + float(col) * 190.0
			var sy := 648.0 + float(row) * 42.0
			Cast.item(self, Vector2(sx + 16, sy + 18), _gear(idx), 1.9)
			_txt(Vector2(sx + 38, sy + 24), TITLES[idx], 16, FOG, 56)
			_txt(Vector2(sx + 92, sy + 24), _value(idx), 17, GOLD if idx == selected else PAPER, 86, UI.RIGHT)
	else:
		_txt(Vector2(58, 140), "主副武器", 20, MINT, 180)
		_txt(Vector2(246, 140), "点击配置与强化", 16, FOG, 182, UI.RIGHT)
		for i in Gear.WEAPONS.size():
			var wid: String = Gear.WEAPONS[i]
			var lv := Gear.level(Game.s, wid)
			var r := Rect2(54, 156 + i * 68, 376, 60)
			var chosen := selected_arm == wid
			var hot := _hover("arm_" + wid)
			var is_main: bool = wid == str(Game.s.weapon)
			var is_spare: bool = wid == Gear.spare(Game.s)
			var bg := Color("1a334c") if chosen else (Color("13263b") if hot else Color("0c1828"))
			var rim := GOLD if chosen else (MINT if is_main else Color("2b435c"))
			draw_style_box(UI.box(bg, rim, 9, 2 if chosen else 1), r)
			Cast.item(self, r.position + Vector2(32, 30), wid, 2.9)
			_txt(r.position + Vector2(66, 36), Gear.LABELS[wid], 20, GOLD if chosen else (PAPER if lv > 0 else FOG), 146)
			if is_main or is_spare:
				var pill := Rect2(r.position + Vector2(218, 16), Vector2(58, 28))
				draw_style_box(UI.box(Color("154946") if is_main else Color("4a3818"), MINT if is_main else GOLD, 6, 1), pill)
				_txt(pill.position + Vector2(0, 20), "主手" if is_main else "副手", 15, MINT if is_main else GOLD, pill.size.x, UI.CENTER)
			var rtxt := "未制造" if lv == 0 else "%d 级" % lv
			_txt(r.position + Vector2(282, 36), rtxt, 17, PAPER if lv > 0 else FOG, 78, UI.RIGHT)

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
	# 1. Dedicated Upper Kit Card (y=120..248 -> 90+ px clear ABOVE Chef's tall hat! ZERO overlap!)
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

	# 2. Illuminated Grounded Holo-Pedestal under Chef
	draw_set_transform(STAGE_PIVOT + Vector2(0.0, 5.0), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 134.0, Color("071526e8"), true, -1, true)
	draw_arc(Vector2.ZERO, 130.0, 0.0, TAU, 64, Color("5edec866"), 3.0, true)
	draw_arc(Vector2.ZERO, 96.0, 0.0, TAU, 48, Color("f0be6a44"), 2.0, true)
	draw_circle(Vector2.ZERO, 54.0, Color("040a14bb"), true, -1, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

	# 3. Clean footer status hint below pedestal
	var sub_txt := "点击更换主厨造型" if not underground else "点击切换演示动作"
	if not _feedback.is_empty() and _feedback_t > 0.0:
		sub_txt = _feedback
	var pill := Rect2(530, 718, 280, 42)
	draw_style_box(UI.box(Color("102033"), GOLD if (_feedback_t > 0.0 or _hover("portrait")) else Color("34516c"), 9, 1), pill)
	_txt(Vector2(pill.position.x, pill.position.y + 28), sub_txt, 17, GOLD if _feedback_t > 0.0 else FOG, pill.size.x, UI.CENTER)


func _draw_right_panel() -> void:
	_panel_bg(Rect2(892, 104, 424, 682), 0.94)
	# TOP HALF: Selected Gear / Weapon Detail + Inline Upgrade & Equip!
	var id := _active_id()
	var is_wep := id in Gear.WEAPONS
	var is_part := id in Gear.PARTS
	var lv := Gear.level(Game.s, id) if (is_wep or is_part) else int(Game.s.gear.get(id, 1))
	var cost := Game.upgrade_cost(id)
	var can_up := not underground and not cost.is_empty() and Game.has(cost)

	draw_circle(Vector2(946, 158), 32.0, Color("0c1a2c"), true, -1, true)
	draw_arc(Vector2(946, 158), 32.0, 0.0, TAU, 40, GOLD, 1.8, true)
	Cast.item(self, Vector2(946, 158), id, 3.6)
	_txt(Vector2(994, 152), Game.item_name(id), 26, PAPER, 210)
	var rank_str := "未制造" if lv == 0 else ("已满级" if cost.is_empty() else "%d 级" % lv)
	_txt(Vector2(994, 182), rank_str, 18, GOLD, 160)

	var desc := ""
	if is_wep or is_part:
		desc = Gear.DESCRIPTIONS[id]
	else:
		desc = Catalog.GEAR[id][1]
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
			stat_next = "→ %d 级" % (lv + 1)
	_txt(Vector2(912, 258), stat_cur, 19, PAPER, 250)
	if not stat_next.is_empty():
		_txt(Vector2(1156, 258), stat_next, 19, MINT, 140, UI.RIGHT)

	# Material costs row (when upgradeable on surface)
	if not underground and not cost.is_empty():
		var keys := cost.keys()
		var cw := 384.0 / float(maxi(1, keys.size()))
		for i in keys.size():
			var cid: String = keys[i]
			var req := int(cost[cid])
			var have := Game.count(cid)
			var cx := 912.0 + float(i) * cw
			Cast.item(self, Vector2(cx + 16, 304), "coin" if cid == "credits" else cid, 2.2)
			_txt(Vector2(cx + 36, 311), "%d/%d" % [have, req], 16, MINT if have >= req else PINK, cw - 38)
	elif cost.is_empty():
		_txt(Vector2(912, 310), "已强化至最高等级", 17, MINT, 384)
	else:
		_txt(Vector2(912, 310), "返回地表后可制造与强化", 17, FOG, 384)

	# Action buttons (Equip Main/Spare + Upgrade/Build) — strictly on row y=336..388, ZERO overlap with costs!
	if buttons.equip_spare.visible:
		var r_sp: Rect2 = buttons.equip_spare.get_rect()
		var is_sp := id == Gear.spare(Game.s)
		var hot_sp := _hover("equip_spare")
		draw_style_box(UI.box(Color("283446") if is_sp else (Color("1b334b") if hot_sp else Color("122235")), GOLD if (is_sp or hot_sp) else Color("43607b"), 8, 1), r_sp)
		var sp_lbl := "已副手" if (is_sp and r_sp.size.x < 130.0) else ("当前副手" if is_sp else ("副手" if r_sp.size.x < 130.0 else "设为副手"))
		_txt(r_sp.position + Vector2(0, 33), sp_lbl, 17, GOLD if is_sp else PAPER, r_sp.size.x, UI.CENTER)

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
		draw_style_box(UI.box(Color("154946") if active_m else (Color("1c3852") if hot_m else Color("122437")), MINT if (active_m or hot_m) else Color("456480"), 9, 1), r_m)
		_txt(r_m.position + Vector2(0, 33), lbl_m, 17, MINT if active_m else PAPER, r_m.size.x, UI.CENTER)

	if buttons.upgrade.visible:
		var r_u: Rect2 = buttons.upgrade.get_rect()
		var hot_u := _hover("upgrade")
		var fill_u := (Color("e3a844") if hot_u else Color("c98d2e")) if can_up else Color("182433")
		var rim_u := GOLD if can_up else Color("33485e")
		draw_style_box(UI.box(fill_u, rim_u, 9, 2 if can_up else 1), r_u)
		_txt(r_u.position + Vector2(0, 34), "制造" if lv == 0 else "强化", 20, Color("101724") if can_up else FOG, r_u.size.x, UI.CENTER)

	# BOTTOM HALF: Integrated Weapon Gem Socketing (NO separate Armory / JewelDial!)
	draw_rect(Rect2(912, 408, 384, 1), Color("2f4b66"))
	var gun := _gem_weapon()
	var pair := Gems.installed(Game.s, gun)
	_txt(Vector2(912, 444), "宝石镶嵌", 22, GOLD, 130)
	Cast.item(self, Vector2(1144, 437), gun, 2.3)
	_txt(Vector2(1164, 444), Gear.LABELS.get(gun, Game.item_name(gun)), 18, MINT, 132, UI.RIGHT)

	# 2 active Gem Sockets + Swap + Clear (symmetrically aligned inside x=912..1296)
	var slot_titles := ["触发槽", "效果槽"]
	for i in 2:
		var sr: Rect2 = buttons["gem_slot_" + str(i)].get_rect()
		var hot_s := _hover("gem_slot_" + str(i))
		var has_g := i < pair.size()
		var gcol: Color = Gems.TINT[pair[i]] if has_g else Color("3c5a75")
		draw_style_box(UI.box(Color("15283d") if hot_s else Color("0d1b2c"), gcol if (has_g or hot_s) else Color("324d68"), 9, 2 if has_g else 1), sr)
		if has_g:
			Gems.icon(self, sr.position + Vector2(30, 31), pair[i], 38)
			_txt(sr.position + Vector2(56, 28), Gems.LABELS[pair[i]], 16, PAPER, 74)
			_txt(sr.position + Vector2(56, 49), slot_titles[i], 13, gcol, 74)
		else:
			_txt(sr.position + Vector2(0, 29), "+ " + slot_titles[i], 16, FOG, sr.size.x, UI.CENTER)
			_txt(sr.position + Vector2(0, 49), "空槽", 13, Color("56728c"), sr.size.x, UI.CENTER)

	var r_sw: Rect2 = buttons.gem_swap.get_rect()
	var hot_sw := _hover("gem_swap")
	draw_style_box(UI.box(Color("1a324a") if hot_sw else Color("102033"), GOLD if hot_sw else Color("3d5c78"), 8, 1), r_sw)
	_txt(r_sw.position + Vector2(0, 29), "⇄", 20, GOLD if pair.size() == 2 else FOG, r_sw.size.x, UI.CENTER)

	var r_cl: Rect2 = buttons.gem_clear.get_rect()
	var hot_cl := _hover("gem_clear")
	draw_style_box(UI.box(Color("2b1c26") if hot_cl else Color("102033"), PINK if hot_cl else Color("3d5c78"), 8, 1), r_cl)
	_txt(r_cl.position + Vector2(0, 27), "清", 16, PINK if not pair.is_empty() else FOG, r_cl.size.x, UI.CENTER)

	# Concise synergy line
	var syn := "点击下方已获宝石即可镶嵌"
	if pair.size() == 2:
		syn = "%s 触发  →  %s 生效" % [Gems.LABELS[pair[0]], Gems.LABELS[pair[1]]]
	elif pair.size() == 1:
		syn = "%s 生效中（可再嵌 1 颗）" % Gems.LABELS[pair[0]]
	_txt(Vector2(912, 568), syn, 16, MINT if not pair.is_empty() else FOG, 384, UI.CENTER)

	# 3x2 Grid of all 6 Gems
	for i in Gems.IDS.size():
		var gid: String = Gems.IDS[i]
		var col := i % 3
		var row := i / 3
		var gr := Rect2(912 + col * 130, 588 + row * 90, 122, 82)
		var hot_g := _hover("gem_" + gid)
		var fitted := gid in pair
		var rem := Gems.count(Game.s, gid) - Gems.used(Game.s, gid)
		var gcol: Color = Gems.TINT[gid]
		var bg := Color("193248") if fitted else (Color("14283e") if hot_g else Color("0c1828"))
		var rim := gcol if (fitted or hot_g) else Color("2b435c")
		draw_style_box(UI.box(bg, rim, 9, 2 if fitted else 1), gr)
		Gems.icon(self, gr.position + Vector2(30, 34), gid, 40)
		if rem <= 0 and not fitted:
			draw_circle(gr.position + Vector2(30, 34), 20.0, Color("07101ca8"))
		_txt(gr.position + Vector2(56, 33), Gems.LABELS[gid], 16, PAPER if (fitted or rem > 0) else FOG, 62)
		var sub_g := "已嵌" if fitted else ("余 %d" % rem if rem > 0 else "未获")
		_txt(gr.position + Vector2(56, 56), sub_g, 14, gcol if fitted else (MINT if rem > 0 else Color("5c758f")), 62)


func _draw_rail() -> void:
	var rail_count := 3 if underground else TABS.size()
	for i in rail_count:
		var tab: Array = TABS[i]
		var key: String = "go_" + str(tab[0])
		var r := Rect2(1338, 126 + i * 102, 82, 92)
		var active := i == 0
		var hot := _hover(key)
		var bg := Color("1b334c") if active else (Color("14273e") if hot else Color("0d1a2ce0"))
		var rim := GOLD if active else (MINT if hot else Color("334f6b"))
		draw_style_box(UI.box(bg, rim, 10, 2 if active else 1), r)
		var ic := Vector2(r.position.x + r.size.x * 0.5, r.position.y + 34.0)
		if tab[0] == "outfit":
			var look := Robot.current_look(self)
			var sp := Transform2D(0.0, Vector2(0.88, 0.88), 0.0, ic + Vector2(-2.0, 14.0))
			ChefLive2D.draw_head_and_hat(self, sp, Transform2D.IDENTITY, look / 16, (look / 4) % 4, look % 4, _time, Vector2(0.2, 0.0), "normal", 0.0, Color.WHITE)
			draw_set_transform_matrix(Transform2D.IDENTITY)
		else:
			Cast.item(self, ic, tab[1], 3.1)
		_txt(Vector2(r.position.x, r.position.y + 78), tab[2], 18, GOLD if (active or hot) else PAPER, r.size.x, UI.CENTER)


func _draw() -> void:
	draw_rect(UI.RECT, Color("07101ee6"))
	_draw_header()
	_draw_left_panel()
	_draw_center_stage()
	_draw_right_panel()
	_draw_rail()
