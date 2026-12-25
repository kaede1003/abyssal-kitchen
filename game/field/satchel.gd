extends Control
## The field bag and ship's storeroom share the same case. Contents always
## come from the owning scene. A request to use or drop an item never changes
## inventory here, so expedition rules, pickups and saves keep one authority.

signal closed
signal drop_one(id: String)
signal drop_all(id: String)
signal use_supply(id: String)
signal navigate(section: String)

const UI = preload("res://game/ui/ui.gd")
const Instruments = preload("res://game/ui/instruments.gd")
const Cast = preload("res://game/art/cast.gd")
const Artwork = preload("res://game/field/artwork.gd")
const Records = preload("res://game/field/records.gd")
const Catalog = preload("res://game/core/catalog.gd")
const Gems = preload("res://game/world/gems.gd")
const BAG = preload("res://game/field/images/field-kit.png")
const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")
const CANISTER_FRAMES := [
	preload("res://game/art/v23/vfx/canister_0.png"),
	preload("res://game/art/v23/vfx/canister_1.png"),
	preload("res://game/art/v23/vfx/canister_2.png"),
	preload("res://game/art/v23/vfx/canister_3.png"),
	preload("res://game/art/v23/vfx/canister_4.png"),
	preload("res://game/art/v23/vfx/canister_5.png"),
	preload("res://game/art/v23/vfx/canister_6.png"),
	preload("res://game/art/v23/vfx/canister_7.png"),
]
const FABRIC := Rect2(124, 21, 1152, 768)
const CANISTER_RECT := Rect2(142.0, 387.0, 57.0, 66.0)
const TYPE = Instruments.TYPE
const COLUMNS := 6
const PAGE_SIZE := 24
const FIRST := Vector2(293, 274)
const STEP := Vector2(89, 84)
const PAPER := Rect2(875, 190, 262, 460)
const PRODUCT_CENTER := Vector2(1006,302)
const AMBER := Color("ffcb71")
const MINT := Color("88e6d5")
const PALE := Color("fff3d6")
const DIM := Color("a3c2cc")
const INK := Color("050e1b")
const PRINT := Color("44242a")
const RED := Color("913a29")
const COPPER := Color("954921")
const RULE := Color("b4724399")
const RARITY := ["常见", "少见", "稀有", "珍奇"]
const TABS := ["全部", "食材", "素材", "矿材", "补给", "宝石"]
# Category, origin, rarity, and an optional quick recipe.
const BASICS := {
	"stone":["矿材", "浅层岩脉", 1, ""],
	"ore":["矿材", "铜矿脉", 1, ""],
	"crystal":["矿材", "深层晶簇", 2, ""],
	"cap":["食材", "潮湿岩壁", 1, "soup"],
	"meat":["食材", "岩蟹", 1, "grill"],
	"spice":["食材", "地底果实", 2, "skewer"],
	"eel":["食材", "地下水域", 2, "rice"],
	"relic":["素材", "古代遗迹", 3, ""],
	"chip":["素材", "旧机械", 3, ""],
	"yeast":["素材", "星际食客", 2, ""],
	"core":["素材", "古门守卫", 4, ""],
	"carapace":["素材", "地层首领", 4, ""],
	"antitoxin":["矿材", "蚀骨毒沼", 4, ""],
	"pearls":["食材", "暗河蚌床", 3, "rice"],
	"cinder":["食材", "深层焰枝", 4, "feast"],
	"servo":["素材", "镜钳岩蟹", 4, ""],
	"gyro":["素材", "逐金鼹王", 4, ""],
	"igniter":["素材", "焚脉傀儡", 4, ""]
}
const SUPPLY_TEXT := {"med":"恢复 55% 生命", "air":"补充 60% 氧气", "bomb":"爆破附近的岩层"}
static var _stock_data := {}
static var _zones := {}
static var _shine: GradientTexture2D

var underground := false
var show_navigation := false
var closing := false
var category := 0
var sorted := false
var page := 0
var pages := 1
var selection := ""
var rows: Array[Dictionary] = []
var filtered: Array[Dictionary] = []
var tabs: Array[Button] = []
var pockets: Array[Button] = []
var sections := {}
var previous: Button
var forward: Button
var organize: Button
var action: Button
var secondary_action: Button
var close_button: Button
var available := {}
var focus := -1
var active_slots := 0
var inventory_types := 0
var current: Dictionary = {}


static func _load_book() -> void:
	if not _stock_data.is_empty():
		return
	var book := Records.db()
	for entry in book.items:
		_stock_data[entry.id] = entry
	for zone in book.zones:
		_zones[int(zone.index)] = zone.name


static func _halo() -> GradientTexture2D:
	if _shine == null:
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([Color("ffca7190"), Color("ffb85255"), Color("ff993000")])
		gradient.offsets = PackedFloat32Array([0.0, .35, 1.0])
		_shine = GradientTexture2D.new()
		_shine.width = 96
		_shine.height = 96
		_shine.fill = GradientTexture2D.FILL_RADIAL
		_shine.fill_from = Vector2(.5,.5)
		_shine.fill_to = Vector2(1,.5)
		_shine.gradient = gradient
	return _shine


func setup(in_mine: bool) -> void:
	underground = in_mine
	closing = false
	page = 0
	category = 0
	sorted = false
	selection = ""
	if is_node_ready():
		refresh()


func _button(rect: Rect2, callback: Callable, accessible: String, hint := "") -> Button:
	var button := UI.button(self, "", rect, callback, "bare")
	button.accessibility_name = accessible
	if not hint.is_empty():
		UI.tip(button, hint)
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)
	return button


var _hero: Control

func _ready() -> void:
	size = UI.RECT.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_hero = UI.layer(self)
	_hero.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var crisp := ShaderMaterial.new()
	crisp.shader = preload("res://game/art/pixel_crisp.gdshader")
	_hero.material = crisp
	_hero.draw.connect(_draw_hero)
	draw.connect(_hero.queue_redraw)
	_load_book()
	for k in TABS.size():
		tabs.append(_button(Rect2(0,166,68,53), _filter.bind(k), TABS[k]))
	organize = _button(Rect2(686,166,109,53), _sort, "理包", "按整组重量从重到轻排列")
	for k in PAGE_SIZE:
		var box := Rect2(center(k) - Vector2(41,39), Vector2(83,78))
		var target := _button(box, _select.bind(k), "")
		target.mouse_entered.connect(_highlight.bind(k))
		target.mouse_exited.connect(_unhighlight.bind(k))
		pockets.append(target)
	action = _button(Rect2(915,598,174,53), _act, "")
	secondary_action = _button(Rect2(1010,598,124,53), _act_secondary, "")
	secondary_action.visible = false
	previous = Instruments.key(self, "left", Rect2(0,0,50,43), _turn.bind(-1), "上一页    PgUp")
	forward = Instruments.key(self, "right", Rect2(0,0,50,43), _turn.bind(1), "下一页    PgDn")
	close_button = Instruments.key(self, "close", Rect2(1315,23,72,72), _close, "关闭    Esc", "", "plain", 1.55)
	if show_navigation:
		for data in [["chef", "", "人物"], ["medals", "achievement", "成就"], ["map", "map", "洞穴图"]]:
			var icon := Instruments.key(self, data[1], Rect2(1315,128 + sections.size()*84,72,68), _jump.bind(data[0]), data[2], "", "plain", 1.18)
			if data[0] == "chef":
				icon.draw.connect(_portrait.bind(icon))
			sections[data[0]] = icon
	refresh()


func _portrait(icon: Button) -> void:
	var hot := icon.is_hovered()
	if hot:
		icon.draw_arc(Vector2(36, 36), 28.0, 0.0, TAU, 36, Color("ffcf7e90"), 2.0, true)
	Cast.chef(icon, Vector2(36, 53 if hot else 56), 0, 1, "idle", "none", 2.1)


func _jump(section: String) -> void:
	navigate.emit(section)


func _close() -> void:
	if not closing:
		closing = true
		closed.emit()


func handle_back() -> bool:
	_close()
	return true


static func center(slot: int) -> Vector2:
	return FIRST + Vector2(slot % COLUMNS, slot / COLUMNS) * STEP


static func _kg(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(roundi(value))
	return String.num(value, 2).trim_suffix("0").trim_suffix(".")


static func _amount(n: int) -> String:
	if n < 1000000:
		return str(n)
	if n < 100000000:
		return "%d万" % (n / 10000)
	return "%d亿" % (n / 100000000)


func _record(id: String, qty: int) -> Dictionary:
	if _stock_data.has(id):
		var entry: Dictionary = _stock_data[id]
		var use: String = entry.use
		var material: bool = _stock_data.has(use)
		return {
			"id":id, "qty":qty, "name":entry.name, "kind":entry.kind,
			"zone":_zones[int(entry.zone)], "rank":int(entry.rank),
			"mass":float(entry.mass), "volume":int(entry.size),
			"origin":Records.row(entry.source).get("name", _zones[int(entry.zone)]),
			"icon":use if material else "", "use":_stock_data[use].name if material else use,
			"detail":entry.detail, "supply":false
		}
	if Catalog.SUPPLIES.has(id):
		return {
			"id":id, "qty":qty, "name":Game.item_name(id), "kind":"补给",
			"zone":"随身工具", "rank":0, "mass":0.0, "volume":0,
			"origin":"仓库补给", "icon":"", "use":SUPPLY_TEXT.get(id, Catalog.SUPPLIES[id][2]),
			"detail":"补给单独存放，不占背包。", "supply":true
		}
	if Catalog.ITEMS.has(id):
		var item: Array = BASICS.get(id, ["其他", "地底", 1, ""])
		var notes := str(Game.item_tip(id))
		return {
			"id":id, "qty":qty, "name":Game.item_name(id), "kind":item[0],
			"zone":"星港餐厅" if id == "yeast" else "地下探索", "rank":item[2],
			"mass":Game.unit_weight(id), "volume":Game.unit_volume(id),
			"origin":item[1], "icon":item[3], "use":Game.item_name(item[3]) if item[3] != "" else notes.get_slice("。",0),
			"detail":notes, "supply":false
		}
	return {}


func _gather(contents: Dictionary, _from_field: bool = false) -> void:
	for key in contents:
		var id := str(key)
		var qty := int(contents[key])
		if qty <= 0:
			continue
		var row := _record(id, qty)
		if row.is_empty():
			continue
		var group := TABS.find(row.kind)
		row.group = group if group > 0 else TABS.size() - 1
		row.order = rows.size()
		rows.append(row)
		available[row.group] = true
		inventory_types += 1


func _gather_gems() -> void:
	var stock: Dictionary = Game.s.get("gems", {}).get("stock", {})
	if stock.is_empty():
		return
	for id in Gems.all_ids():
		var qty := int(stock.get(id, 0))
		if qty <= 0:
			continue
		var cat: String = Gems.category(id)
		var cat_label: String = Gems.CAT_LABELS.get(cat, "武装宝石")
		var origin: String = str(Gems.MERCHANT.get(id, "深渊探索"))
		var row := {
			"id": id, "qty": qty, "name": Gems.label(id), "kind": "宝石",
			"zone": cat_label, "rank": Gems.tier(id),
			"mass": 0.0, "volume": 0, "origin": origin,
			"icon": "", "use": Gems.description(id),
			"detail": Gems.short_tag(id), "supply": false, "is_gem": true,
			"group": 5, "order": rows.size(),
		}
		rows.append(row)
		available[5] = true
		inventory_types += 1


func refresh() -> void:
	if not is_node_ready() and tabs.is_empty():
		return
	rows.clear()
	available.clear()
	inventory_types = 0
	# Backpack only shows carried field bag items, consumables, and weapon gems.
	# Materials auto-deposit into the ship warehouse (Game.s.stock/field_stock) on return.
	_gather(Game.s.bag)
	_gather(Game.s.consumables)
	_gather_gems()
	var count := 6 if available.has(5) else 5
	for i in tabs.size():
		tabs[i].position.x = 242 + (70 if count == 6 else 83) * i
		tabs[i].disabled = i != 0 and not available.has(i)
		tabs[i].visible = i < count
	if category != 0 and not available.has(category):
		category = 0
	if sections.has("map"):
		sections.map.visible = underground
	_refresh_items(true)


func _filter(index: int) -> void:
	category = index
	page = 0
	selection = ""
	_refresh_items(false)


func _sort() -> void:
	sorted = not sorted
	page = 0
	UI.tip(organize, "恢复原来的顺序" if sorted else "按整组重量从重到轻排列")
	organize.accessibility_name = "原序" if sorted else "理包"
	_refresh_items(false)


static func _heavier(a: Dictionary, b: Dictionary) -> bool:
	var one := float(a.mass) * float(a.qty)
	var two := float(b.mass) * float(b.qty)
	return a.order < b.order if is_equal_approx(one, two) else one > two


func _refresh_items(follow: bool) -> void:
	filtered.clear()
	for row in rows:
		if category == 0 or row.group == category:
			filtered.append(row)
	if sorted:
		filtered.sort_custom(_heavier)
	pages = maxi(1, ceili(filtered.size() / float(PAGE_SIZE)))
	page = clampi(page, 0, pages - 1)
	if follow and not selection.is_empty():
		for i in filtered.size():
			if filtered[i].id == selection:
				page = i / PAGE_SIZE
				break
	previous.visible = pages > 1
	forward.visible = pages > 1
	previous.position = Vector2(586, 642 if underground else 601)
	forward.position = Vector2(739, 642 if underground else 601)
	previous.disabled = page == 0
	forward.disabled = page + 1 == pages
	active_slots = mini(PAGE_SIZE, filtered.size() - page * PAGE_SIZE)
	_highlight(-1)
	var picked := 0
	for i in PAGE_SIZE:
		var target := pockets[i]
		target.visible = i < active_slots
		if not target.visible:
			continue
		var row := filtered[page * PAGE_SIZE + i]
		target.accessibility_name = row.name
		if row.id == selection:
			picked = i
		var detail := "%s   × %d" % [row.name, row.qty]
		if row.mass > 0:
			detail += "\n%s kg" % _kg(row.mass * row.qty)
		elif row.supply:
			detail += "\n" + row.detail
		UI.tip(target, detail)
	organize.disabled = filtered.size() < 2
	_select(picked)


func _turn(direction: int) -> void:
	var next := clampi(page + direction, 0, pages - 1)
	if next == page:
		return
	page = next
	_refresh_items(false)


func _select(index: int) -> void:
	if index < active_slots:
		current = filtered[page * PAGE_SIZE + index]
		selection = current.id
		var is_gem: bool = bool(current.get("is_gem", false))
		if underground and not is_gem:
			action.visible = true
			if current.supply:
				action.position = Vector2(878, 598)
				action.size = Vector2(126, 53)
				action.accessibility_name = "使用"
				UI.tip(action, "使用%s" % current.name)
				secondary_action.visible = int(current.qty) > 0
				secondary_action.position = Vector2(1010, 598)
				secondary_action.size = Vector2(124, 53)
				secondary_action.accessibility_name = "丢弃 1 份"
				UI.tip(secondary_action, "丢弃 1 份%s。" % current.name)
			else:
				var multi: bool = int(current.qty) > 1
				action.position = Vector2(878, 598) if multi else Vector2(915, 598)
				action.size = Vector2(126, 53) if multi else Vector2(174, 53)
				action.accessibility_name = "丢弃 1 份"
				UI.tip(action, "丢弃 1 份，腾出背包载重与容积。")
				secondary_action.visible = multi
				secondary_action.position = Vector2(1010, 598)
				secondary_action.size = Vector2(124, 53)
				secondary_action.accessibility_name = "全部丢弃"
				UI.tip(secondary_action, "丢弃当前堆叠的全部 %d 份，腾出背包空间。" % int(current.qty))
		else:
			action.visible = false
			secondary_action.visible = false
	else:
		selection = ""
		current = {}
		action.visible = false
		secondary_action.visible = false
	queue_redraw()


func _highlight(index: int) -> void:
	focus = index
	queue_redraw()


func _unhighlight(index: int) -> void:
	if focus == index:
		_highlight(-1)


func _host_dive():
	var p := get_parent()
	if p != null and "dive" in p and p.dive != null and p.dive.has_method("discard_item"):
		return p.dive
	return null


func _act() -> void:
	if not underground or current.is_empty() or bool(current.get("is_gem", false)):
		return
	if current.supply:
		use_supply.emit(selection)
		return
	if Game.count(selection, true) <= 0:
		refresh()
		return
	var dive = _host_dive()
	if dive != null:
		dive.discard_item(selection, 1, false)
	else:
		drop_one.emit(selection)
	if is_inside_tree() and not is_queued_for_deletion():
		refresh()


func _act_secondary() -> void:
	if not underground or current.is_empty() or bool(current.get("is_gem", false)):
		return
	var dive = _host_dive()
	if current.supply:
		if int(Game.s.consumables.get(selection, 0)) <= 0:
			refresh()
			return
		if dive != null:
			dive.discard_item(selection, 1, false)
		else:
			drop_one.emit(selection)
	else:
		var qty := Game.count(selection, true)
		if qty <= 0:
			refresh()
			return
		if dive != null:
			dive.drop_all(selection, false)
		elif drop_all.get_connections().size() > 0:
			drop_all.emit(selection)
		else:
			for _k in qty:
				drop_one.emit(selection)
				if Game.count(selection, true) <= 0:
					break
	if is_inside_tree() and not is_queued_for_deletion():
		refresh()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and pages > 1:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_DOWN: _turn(1)
			MOUSE_BUTTON_WHEEL_UP: _turn(-1)


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_close()
			return
		KEY_PAGEUP: _turn(-1)
		KEY_PAGEDOWN: _turn(1)
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
			if filtered.is_empty():
				return
			var delta := -1 if event.keycode == KEY_LEFT else 1
			if event.keycode == KEY_UP or event.keycode == KEY_DOWN:
				delta = -COLUMNS if event.keycode == KEY_UP else COLUMNS
			var index := clampi(filtered.find(current) + delta, 0, filtered.size() - 1)
			if page != index / PAGE_SIZE:
				page = index / PAGE_SIZE
				_refresh_items(false)
			_select(index % PAGE_SIZE)
		_: return
	get_viewport().set_input_as_handled()


static func _measure(text: String, px: int, font: Font = TYPE) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


static func fitted(text: String, width: float, maximum: int, font: Font = TYPE) -> int:
	var px := maximum
	while px > 10 and _measure(text, px, font) > width:
		px -= 1
	return px


func _text(words: String, area: Rect2, maximum: int, tint: Color, align := HORIZONTAL_ALIGNMENT_LEFT, outline := 0, font: Font = TYPE) -> void:
	words=L10n.t(words)
	var px := fitted(words, area.size.x, maximum, font)
	var y := area.get_center().y + (font.get_ascent(px) - font.get_descent(px)) * .5
	var pen := Vector2(area.position.x, y).round()
	if outline > 0:
		draw_string_outline(font, pen, words, align, area.size.x, px, outline, INK)
	draw_string(font, pen, words, align, area.size.x, px, tint)


func _rule(x: int, y: int, span: int, tint: Color, dash := 5) -> void:
	for offset in range(0, span, dash+3):
		draw_rect(Rect2(x+offset, y, mini(dash, span-offset), 1), tint)


func _tabs() -> void:
	for i in tabs.size():
		var target := tabs[i]
		if not target.visible:
			continue
		var ink := DIM if not target.disabled else Color("637d86")
		if target.is_hovered() and not target.disabled:
			ink = PALE
		if category == i:
			ink = AMBER
			var x := target.position.x + 5
			draw_rect(Rect2(x,215,58,4), Color("964b2c"))
			draw_rect(Rect2(x,213,31,4), Color("f99948"))
			draw_rect(Rect2(x+28,212,30,4), Color("ffa753"))
		_text(TABS[i], target.get_rect(), 24, ink, UI.CENTER, 3)
	var mint := Color("5a797d") if organize.disabled else MINT
	if not organize.disabled and organize.is_hovered():
		mint = PALE
	_text("原序" if sorted else "理包", Rect2(727,166,65,53), 24, mint, UI.CENTER, 3)
	for side: int in [-1,1]:
		var x := 717 + side * 4
		var y := 192 + side * 8
		draw_rect(Rect2(x,184,2,17), mint)
		for tip: int in [-1,1]:
			draw_line(Vector2(x + 4 * tip, y - 4 * side), Vector2(x + .5, y), mint, 2)


func _picture(id: String, p: Vector2, edge: float) -> void:
	_picture_on(self, id, p, edge)


func _thread(p: Vector2) -> void:
	for x in [-1,1]:
		for y in [-1,1]:
			var a := p + Vector2(2*x,7*y)
			var b := p + Vector2(6*x,3*y)
			draw_line(a,b,Color("94a9a363"),1.5)


func _pockets() -> void:
	for i in PAGE_SIZE:
		var at := center(i)
		if i >= active_slots:
			_thread(at)
			continue
		var row := filtered[page * PAGE_SIZE + i]
		var selected: bool = row.id == selection
		var rise := 4 if focus == i and Game.settings.motion else 0
		if selected:
			draw_texture_rect(_halo(), Rect2(at - Vector2(45,45), Vector2(90,90)), false)
			draw_rect(Rect2(at.x-22,at.y+36,44,2), AMBER)
			draw_rect(Rect2(at.x-14,at.y+35,28,4), Color("ffdf9f"))
		else:
			_rule(roundi(at.x) - 36, roundi(at.y) + 36, 72, Color("72563c79"))
		if focus == i:
			draw_texture_rect(_halo(), Rect2(at - Vector2(39,43), Vector2(78,78)), false, Color(1,1,1,.65))
		_picture(row.id, at - Vector2(2, 2+rise), 64 if selected else 60)
		_text(_amount(row.qty), Rect2(at + Vector2(-34,12),Vector2(71,27)), 22, PALE, UI.RIGHT, 4)


func _meter(x: int, caption: String, value: float, limit: float, suffix: String, tint: Color) -> void:
	var fraction := clampf(value / maxf(limit,.01), 0.0, 1.0)
	var paint := Color("ff866c") if fraction >= 1 else tint
	_text(caption, Rect2(x,580,62,42), 21, PALE, HORIZONTAL_ALIGNMENT_LEFT,3)
	var amount := "%s / %s %s" % [_kg(value), _kg(limit), suffix]
	_text(amount, Rect2(x + 61,580,184,42), 22, PALE, UI.RIGHT,3)
	var rect := Rect2(x,625,247,14)
	Instruments.badge(self, rect.grow(2), Color("060b1b"),4)
	Instruments.badge(self, rect, Color("172438"),4)
	draw_rect(Rect2(x+5,637,237,1), Color("445463"))
	if fraction > 0:
		var w := maxf(6,roundf(245 * fraction))
		var fill := Rect2(x+1,626,w,11)
		Instruments.badge(self,fill,paint.darkened(.32),4)
		Instruments.badge(self,Rect2(x+1,626,w,9),paint,4)
		draw_rect(Rect2(x+4,627,maxf(2,w-6),2),paint.lightened(.55))


func _bottom() -> void:
	if underground:
		_meter(249, "载重", Game.weight(), Game.attr("weight"), "kg", Color("ff9c43"))
		_meter(539, "容积", Game.volume(), Game.attr("volume"), "格", Color("49e0bd"))
	else:
		if rows.is_empty():
			_text("背包为空 · 材料已自动入库", Rect2(250, 598, 420, 47), 21, MINT, HORIZONTAL_ALIGNMENT_LEFT, 3)
		else:
			_text("背包", Rect2(250, 596, 104, 50), 24, PALE, HORIZONTAL_ALIGNMENT_LEFT, 3)
			var st_w: float = UI.FONT.get_string_size(L10n.t("背包"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			var x_cnt := 250 + maxi(68, roundi(st_w) + 14)
			var cnt_txt := "%d 种" % inventory_types
			_text(cnt_txt, Rect2(x_cnt, 598, 110, 47), 22, MINT, HORIZONTAL_ALIGNMENT_LEFT, 3)
			if Game.s.bag.is_empty():
				var cnt_w: float = UI.FONT.get_string_size(L10n.t(cnt_txt), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
				var x_note := x_cnt + roundi(cnt_w) + 10
				_text("· 材料已自动入库", Rect2(x_note, 600, maxi(120, 578 - x_note), 44), 18, DIM, HORIZONTAL_ALIGNMENT_LEFT, 3)
	if pages > 1:
		var top := 642 if underground else 601
		_text("%d / %d" % [page+1,pages], Rect2(632,top,110,43), 21, PALE, UI.CENTER,3)


static func _lines(copy: String) -> PackedStringArray:
	# Prefer phrase breaks and balance the two lines on short recipes.
	if _measure(copy,20,UI.FONT) <= PAPER.size.x:
		return PackedStringArray([copy])
	var words:=copy.contains(" ") and L10n.current not in ["zh_CN","zh_TW","ja"]
	var split := maxi(1, copy.length() / 2)
	var score := INF
	for i in range(1, copy.length()):
		if (words and copy[i-1]!=" ") or copy[i] in "，。？！、；”）】":
			continue
		var left := _measure(copy.left(i),20,UI.FONT)
		var right := _measure(copy.substr(i),20,UI.FONT)
		var penalty := absf(left - right) + 4 * maxf(0,maxf(left,right)-PAPER.size.x)
		if copy[i-1] in "，。；":
			penalty -= 76
		if penalty < score:
			score = penalty
			split = i
	return PackedStringArray([copy.left(split).strip_edges(),copy.substr(split).strip_edges()])


func _draw_action_link(btn: Button, caption: String, base_col: Color, hover_col: Color, with_arrow := false) -> void:
	var r := btn.get_rect()
	var hot := btn.is_hovered()
	var tint := hover_col if hot else base_col
	if hot:
		draw_rect(Rect2(r.position.x + 2, r.position.y + 4, r.size.x - 4, r.size.y - 8), Color("b86c301c"))
	var max_px := 22 if with_arrow else 20
	if with_arrow:
		var w := minf(r.size.x - 42, _measure(L10n.t(caption), max_px))
		var start := r.get_center().x - (w + 39.0) * 0.5
		_picture("arrow", Vector2(start + 13, 624), 27)
		_text(caption, Rect2(start + 36, 604, w + 4, 39), max_px, tint, UI.CENTER)
		draw_rect(Rect2(start - 4, 641, w + 48, 2), tint)
	else:
		var w := minf(r.size.x - 16, _measure(L10n.t(caption), max_px))
		var start := r.get_center().x - w * 0.5
		_text(caption, Rect2(r.position.x + 6, 604, r.size.x - 12, 39), max_px, tint, UI.CENTER)
		draw_rect(Rect2(start - 6, 641, w + 12, 2), tint)


func _purpose() -> void:
	var y := 575 if (underground and action.visible) else 594
	if not current.icon.is_empty():
		var width := minf(208, _measure(L10n.t(current.use),21))
		var x := PRODUCT_CENTER.x - (width + 51) * .5
		_picture(current.icon, Vector2(x + 21,y), 43)
		_text(current.use, Rect2(x+51,y-21,width,42), 21, PRINT, UI.CENTER)
	else:
		var parts := _lines(L10n.t(current.use))
		for i in parts.size():
			var top := y - 13 + 24*i - 12*(parts.size()-1)
			_text(parts[i], Rect2(PAPER.position.x,top,PAPER.size.x,26), 20, PRINT, UI.CENTER,0,UI.FONT)
	if underground and action.visible:
		if secondary_action.visible:
			var left_base := Color("1e6e62") if current.supply else RED
			var left_hover := Color("289483") if current.supply else Color("ce5328")
			_draw_action_link(action, "使用" if current.supply else "丢弃 1 份", left_base, left_hover, false)
			draw_rect(Rect2(1006, 609, 1, 30), RULE)
			var right_cap := "丢弃 1 份" if current.supply else "全部丢弃"
			var right_base := RED if current.supply else Color("7e2420")
			var right_hover := Color("ce5328") if current.supply else Color("d94426")
			_draw_action_link(secondary_action, right_cap, right_base, right_hover, false)
		else:
			_draw_action_link(action, "使用" if current.supply else "丢弃 1 份", RED, Color("ce5328"), true)


func _picture_on(c: CanvasItem, id: String, p: Vector2, edge: float) -> void:
	var texture: Texture2D = null
	if _stock_data.has(id):
		texture = Artwork.texture(id)
	elif id in Gems.all_ids():
		texture = Gems.texture(id)
	if texture == null:
		if not _stock_data.has(id):
			Cast.item(c, p, id, edge / 12.0)
		return
	var size_px := Vector2.ONE * edge
	var rect := Rect2((p - size_px * .5).round(), size_px)
	var shadow := rect
	shadow.position.y += roundf(edge * .052)
	c.draw_texture_rect(texture, shadow, false, Color("59281838") if p.x > 830 else Color("030a1ba9"))
	c.draw_texture_rect(texture, rect, false)


func _draw_hero() -> void:
	if current.is_empty():
		_picture_on(_hero, "pack", PRODUCT_CENTER + Vector2(0,47), 100)
	else:
		_picture_on(_hero, current.id, PRODUCT_CENTER, 128)


func _paper() -> void:
	if current.is_empty():
		_text("背包空空", Rect2(875,421,262,44), 26, COPPER, UI.CENTER)
		return
	_text(current.zone, Rect2(875,195,153,34), 20, COPPER)
	_text(current.kind, Rect2(1029,195,108,34), 20, COPPER, UI.RIGHT)
	for j in range(-8,9):
		for k in range(-8,9):
			var d := Vector2(j,k)
			var alpha := .32 * clampf(1 - d.length()/8, 0, 1)
			if alpha > .01:
				draw_rect(Rect2(PRODUCT_CENTER + d*9, Vector2(2,2)), Color("b86c30",alpha))
	_text(current.name, Rect2(875,370,262,49), 32, PRINT, UI.CENTER)
	var sub := RARITY[clampi(int(current.rank)-1,0,3)] as String if current.rank > 0 else "消耗品"
	_text(sub, Rect2(875,414,262,35), 20, COPPER, UI.CENTER)
	_rule(875,458,262,RULE)
	_text("来源", Rect2(875,469,65,32), 20, COPPER)
	_text(current.origin, Rect2(938,469,199,32), 20, PRINT, UI.RIGHT)
	var packed: bool = current.mass > 0
	var label := "单重" if packed else "持有" if current.supply else "库存"
	var value := "%s kg" % _kg(current.mass) if packed else "%d / 9" % current.qty if current.supply else "%d 份" % current.qty
	_text(label, Rect2(875,501,65,32), 20, COPPER)
	_text(value, Rect2(938,501,199,32), 20, PRINT, UI.RIGHT)
	_rule(875,543,262,RULE)
	_purpose()


var _anim_t := 0.0


func _process(delta: float) -> void:
	if not visible or not Game.settings.motion:
		return
	_anim_t += delta
	queue_redraw()


func _draw() -> void:
	if tabs.is_empty():
		return
	draw_rect(UI.RECT, Color("160e07e5"))
	draw_texture_rect(BAG, FABRIC, false)
	# Crisp 8-frame bubbling cyan energy canister animation seamlessly aligned over field-kit.png lantern
	var c_frame: Texture2D = CANISTER_FRAMES[posmod(floori(_anim_t * 7.5), CANISTER_FRAMES.size())]
	draw_texture_rect(c_frame, CANISTER_RECT, false)
	var glow_a := 0.16 + 0.09 * sin(_anim_t * 4.2)
	draw_texture_rect(SOFT_GLOW, CANISTER_RECT.grow(20.0), false, Color(0.28, 0.96, 0.94, glow_a))
	_tabs()
	_pockets()
	_bottom()
	_paper()
