extends RefCounted
## The field log is a single die-cut instrument. Inventory and survey share
## its housing. The chapter beneath remains visible and locally suspended.

const UI = preload("res://game/ui/ui.gd")
const Cast = preload("res://game/art/cast.gd")
const Dial = preload("res://game/world/dive_instruments.gd")
const INNER := Color("101927")
const ETCH := Color("34435a")
const GEARS := ["rope", "drill", "oxygen", "armor", "blade", "pulse"]


class Housing extends Control:
	var accent := Dial.WARM

	func _draw() -> void:
		Dial.plate(self, Rect2(Vector2.ZERO, size), Color("192333fd"), Color("586573"), 19)
		var stripe := Rect2(22, 4, 78, 5)
		draw_rect(stripe, accent)
		Dial.stripes(self, Vector2(109, 11), 4, accent)
		for x in [15, size.x - 15]:
			Dial.pin(self, Vector2(x, size.y - 14))
		draw_rect(Rect2(22, 77, size.x - 44, 2), Dial.BLACK)
		draw_rect(Rect2(22, 79, size.x - 44, 1), ETCH)


class Suit extends Control:
	var loadout: String

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, (size.y - 60.0) * 0.5).round()
		var radius := minf(101.0, c.y - 9)
		Dial.cut(self, Rect2(Vector2.ZERO, size), INNER, 9)
		for y in range(10, int(size.y) - 60, 18):
			draw_rect(Rect2(7, y, size.x - 14, 1), Color("80a9ce10"))
		draw_circle(c, radius, Color("1d3041"))
		draw_circle(c, radius - 9, Color("18283a"))
		for i in 36:
			var axis := Vector2.from_angle(TAU * i / 36.0)
			draw_line(c + axis * (radius - (12 if i % 9 == 0 else 4)),
				c + axis * radius, Dial.SEA if i % 9 == 0 else Color("507080"), 2)
		draw_line(c - Vector2(radius + 15, 0), c + Vector2(radius + 15, 0), Color("66bbec27"))
		draw_line(c - Vector2(0, radius + 5), c + Vector2(0, radius + 5), Color("66bbec27"))
		var factor := minf(6.0, radius / 14.0)
		var feet := c + Vector2(-11, factor * 12.0)
		Dial.cut(self, Rect2(feet + Vector2(-45, 0), Vector2(100, 7)), Dial.BLACK, 3)
		Cast.chef(self, feet, 0.31, 1, "idle", loadout, factor)
		for i in GEARS.size():
			var p := Vector2(22 + 40 * i, size.y - 37)
			var id: String = GEARS[i]
			Cast.item(self, p, id, 2.45)
			for tick in 4:
				var lit: bool = tick < Game.s.gear[id]
				draw_rect(Rect2(p + Vector2(-14 + tick * 7, 20), Vector2(5, 4)),
					Dial.WARM if lit else ETCH)


class Scanner extends Control:
	var dive
	var pitch := 6
	var columns := 97
	var rows := 81
	var first := -48
	var overview := false
	var inspecting := false
	var offset := 0.0

	func _ready() -> void:
		_fit()

	# Frame all surveyed cells and any known beacons. A fresh expedition
	# therefore shows a useful close-up, while mature mines retain context.
	func _fit() -> void:
		var field = dive.cave
		var left: int = dive.tile_at(dive.actor).x
		var right := left
		var bottom := 0
		for i in dive.seen.size():
			if not dive.seen[i]:
				continue
			var x: int = i % field.WIDTH - field.HALF_WIDTH
			left = mini(left, x)
			right = maxi(right, x)
			bottom = maxi(bottom, i / field.WIDTH)
		var pins := []
		if int(Game.s.clues) > 0:
			pins.append(field.gate)
		for cache in dive.caches:
			pins.append(Vector2i(cache.x, cache.y))
		for p in pins:
			left = mini(left, p.x)
			right = maxi(right, p.x)
			bottom = maxi(bottom, p.y)
		var zoom := minf(size.x / (right - left + 5), size.y / (bottom + 3))
		pitch = 6 if overview else clampi(floori(zoom), 6, 22)
		columns = floori(size.x / pitch)
		rows = floori(size.y / pitch)
		first = clampi(roundi((left + right + 1 - columns) * 0.5),
			-field.HALF_WIDTH, field.HALF_WIDTH - columns + 1)
		offset = roundf((size.x - columns * pitch) * 0.5)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			inspecting = true
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			inspecting = false
			overview = not overview
			Sound.fx("select")
			_fit()
			accept_event()

	func _map(p: Vector2i) -> Vector2:
		return Vector2(offset + (p.x - first + 0.5) * pitch, maxf(-3.0, (p.y + 0.5) * pitch))

	func _pin(p: Vector2, color: Color, kind: String) -> void:
		draw_rect(Rect2(p - Vector2(7, 7), Vector2(14, 14)), Dial.BLACK)
		match kind:
			"actor":
				draw_colored_polygon(PackedVector2Array([
					p + Vector2(-6, -6), p + Vector2(6, -6), p + Vector2(0, 6),
				]), color)
			"gate":
				draw_rect(Rect2(p - Vector2(10, 5), Vector2(20, 10)), color)
				draw_rect(Rect2(p - Vector2(4, 2), Vector2(8, 7)), Dial.BLACK)
			_:
				draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), color)
				draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Dial.BLACK)

	func _get_tooltip(at: Vector2) -> String:
		if not inspecting or not Game.settings.hints:
			return ""
		var cell := Vector2i(((at - Vector2(offset, 0)) / pitch).floor())
		var field = dive.cave
		if cell.x < 0 or cell.x >= columns or cell.y >= rows:
			return ""
		cell.x += first
		var index: int = cell.y * field.WIDTH + cell.x + field.HALF_WIDTH
		var tile_name := "未探明"
		if index >= 0 and index < dive.seen.size() and dive.seen[index]:
			tile_name = dive.tile_title(field.tile(cell.x, cell.y))
			if tile_name.is_empty():
				tile_name = "巷道"
		if int(Game.s.clues) >= 1 and cell.distance_to(field.gate) < 2:
			tile_name = "古门"
		for cache in dive.caches:
			if cell.distance_to(Vector2i(cache.x, cache.y)) < 1.5:
				tile_name = "E 拾取   ·   " + Game.cost_text(cache.items)
				break
		return "%s    横坐标 %+d    地下 %d 米\n%s" % [tile_name, cell.x, cell.y,
			"单击查看已探索区域" if overview else "单击查看整张地图"]

	func _draw() -> void:
		var field = dive.cave
		var palette: Dictionary = dive.ORE_COLORS.duplicate()
		palette.merge({"rock": "274156", "air": "62808a", "water": "45b8f1", "lava": "f06439",
			"swamp": "7ab969", "bedrock": "67557b", "gate": "faaa52"}, true)
		draw_rect(Rect2(-2, -12, size.x + 4, size.y + 14), Dial.CHROME)
		draw_rect(Rect2(0, -10, size.x, size.y + 10), Color("0b1926"))
		var marks := 5 if pitch >= 11 else 10
		for x in range(first, first + columns):
			if x % marks:
				continue
			var xx := _map(Vector2i(x, 0)).x
			draw_rect(Rect2(xx, -9, 1, size.y + 9), Color("4f819229"))
			Dial.caption(self, Vector2(xx, -28), str(x), 15, Dial.FOG)
		for y in range(0, rows, marks):
			draw_rect(Rect2(0, y * pitch, size.x, 1), Color("4f819229"))
			Dial.caption(self, Vector2(-24, y * pitch), str(y), 15, Dial.FOG)
			for x in range(first, first + columns):
				if x % marks == 0:
					draw_rect(Rect2(_map(Vector2i(x, 0)).x - 1, y * pitch - 1, 3, 3), Color("355267"))
		for y in rows:
			for x in range(first, first + columns):
				if not dive.seen[y * field.WIDTH + x + field.HALF_WIDTH]:
					continue
				var key: String = field.tile(x, y)
				var p := Vector2(offset + (x - first) * pitch, y * pitch)
				var fill := Color(palette.get(key, "465874"))
				var inset := 1 if pitch >= 12 else 0
				draw_rect(Rect2(p, Vector2.ONE * (pitch - inset)), fill)
				if pitch >= 14 and key in Game.Catalog.ITEMS:
					Cast.item(self, p + Vector2.ONE * pitch * 0.5, key, (pitch - 2) / 12.0)
		var origin := Vector2(offset - pitch * first, 0)
		var factor: float = pitch / float(dive.TILE)
		var last: Vector2 = origin + dive.rope.anchor * factor
		for bend in dive.rope.bends:
			var next: Vector2 = origin + bend * factor
			draw_line(last, next, Dial.SEA, 2)
			last = next
		draw_line(last, origin + dive.actor * factor, Dial.SEA, 2)
		if int(Game.s.clues) >= 1 and not Game.s.boss_dead:
			_pin(_map(field.gate), Dial.WARM, "gate")
		for cache in dive.caches:
			var p := _map(Vector2i(int(cache.x), int(cache.y)))
			if cache.items.has("core"):
				_pin(p, Dial.WARM, "core")
			elif cache.kind == "lost":
				_pin(p, UI.RED, "lost")
			else:
				draw_rect(Rect2(p - Vector2(2, 2), Vector2(5, 5)), Dial.SEA)
		_pin(_map(dive.tile_at(dive.actor)), Dial.PAPER, "actor")


static func open(root: Control, d) -> void:
	UI.swatch(root, UI.RECT, Color("0409179b"))
	match d.card:
		"pack": _pack(root, d)
		"map": _map(root, d)
		"death", "return": _leave(root, d, d.card == "death")


static func _case(root: Control, dims: Vector2, icon: String, name_text: String, accent := Dial.WARM) -> Housing:
	var shell := Housing.new()
	shell.accent = accent
	UI.place(root, shell, Rect2(((UI.RECT.size - dims) * 0.5).round(), dims))
	UI.icon(shell, icon, Vector2(48, 44), 3.0)
	UI.label(shell, name_text, Rect2(83, 14, 230, 56), 26)
	return shell


static func _nav(shell: Control, d, next: String) -> void:
	var w := shell.size.x
	var alt := UI.button(shell, "", Rect2(w - 144, 17, 62, 52), d.toggle_card.bind(next), "bare")
	UI.icon(alt, next, Vector2(31, 26), 2.8)
	UI.tip(alt, "M 洞穴图" if next == "map" else "Tab 背包")
	var close := UI.button(shell, "×", Rect2(w - 74, 12, 59, 61), d.show_card.bind(""), "bare", 34)
	UI.tip(close, "Esc 继续探索")


static func _pack(root: Control, d) -> void:
	var items := []
	for id in d.PRIORITY:
		if Game.count(id, true) > 0:
			items.append(id)
	var height := maxi(416, 161 + 43 * items.size())
	var shell := _case(root, Vector2(850, height), "pack", "背包")
	_nav(shell, d, "map")
	var weight := "负重  %s / %d 千克" % [str(Game.weight()), int(Game.attr("weight"))]
	var capacity := "容量  %d / %d 格" % [Game.volume(), int(Game.attr("volume"))]
	for i in 2:
		var x := 208 + 246 * i
		var value := Game.weight() / Game.attr("weight") if i == 0 else Game.volume() / Game.attr("volume")
		var paint := Dial.WARM if i == 0 else Dial.SEA
		UI.label(shell, weight if i == 0 else capacity, Rect2(x, 15, 237, 35), 18, UI.RED if value >= 1.0 else paint)
		UI.meter(shell, Rect2(x, 55, 200, 6), value, paint)
	var figure := Suit.new()
	figure.loadout = Game.s.weapon
	UI.place(shell, figure, Rect2(25, 99, 246, height - 123))
	for i in GEARS.size():
		var id: String = GEARS[i]
		var target := UI.layer(figure, Rect2(2 + i * 40, figure.size.y - 58, 40, 56))
		UI.tip(target, "%s   %d 级\n%s" % [Game.item_name(id), Game.s.gear[id], Game.Catalog.GEAR[id][1]])
	if items.is_empty():
		UI.icon(shell, "pack", Vector2(552, height * 0.5 + 13), 4.5)
		UI.label(shell, "背包空空", Rect2(290, height * 0.5 + 52, 530, 34), 20, Dial.FOG, UI.CENTER)
		return
	for header in [["物资", 306], ["数量", 452], ["重量", 548], ["体积", 672]]:
		UI.label(shell, header[0], Rect2(header[1], 92, 86, 32), 17, Dial.FOG)
	for i in items.size():
		var id: String = items[i]
		var count := Game.count(id, true)
		var y := 130 + 43 * i
		UI.swatch(shell, Rect2(296, y - 2, 519, 1), ETCH)
		UI.icon(shell, id, Vector2(321, y + 19), 2.5)
		UI.label(shell, Game.item_name(id), Rect2(350, y, 101, 39), 19)
		UI.label(shell, "×%d" % count, Rect2(451, y, 75, 39), 19, Dial.WARM)
		UI.label(shell, "%s 千克" % str(Game.unit_weight(id) * count), Rect2(546, y, 120, 39), 17, UI.DIM)
		UI.label(shell, "%d 格" % (Game.unit_volume(id) * count), Rect2(673, y, 71, 39), 17, UI.DIM)
		var info := UI.layer(shell, Rect2(294, y, 457, 41))
		UI.tip(info, Game.Catalog.ITEMS[id][5])
		var drop := UI.button(shell, "－", Rect2(761, y, 55, 40), d.drop_one.bind(id), "bare", 24)
		UI.tip(drop, "放下 1 份%s   ·   E 重新拾取" % Game.item_name(id))


static func _coordinate(x: int, y: int) -> String:
	var bearing := "原点" if x == 0 else (("西 %d" if x < 0 else "东 %d") % absi(x))
	return "%s   ·   地下 %d 米" % [bearing, maxi(0, y)]


static func _map(root: Control, d) -> void:
	var shell := _case(root, Vector2(932, 648), "map", "洞穴图", Dial.SEA)
	_nav(shell, d, "pack")
	UI.label(shell, Game.s.planet, Rect2(230, 22, 445, 44), 19, Dial.FOG)
	var survey := Scanner.new()
	survey.dive = d
	UI.place(shell, survey, Rect2(61, 133, 582, 486), Control.MOUSE_FILTER_STOP)
	var info := UI.layer(shell, Rect2(672, 101, 231, 517))
	UI.label(info, d.cave.layer_name(d.depth) if d.depth > 0 else "地表井口", Rect2(0, 0, 225, 36), 23, Dial.PAPER)
	UI.label(info, _coordinate(d.tile_at(d.actor).x, d.depth), Rect2(0, 38, 229, 36), 18, UI.DIM)
	UI.swatch(info, Rect2(0, 87, 226, 1), ETCH)
	UI.icon(info, "core", Vector2(18, 123), 2.5)
	UI.label(info, "古门", Rect2(46, 105, 95, 36), 20, Dial.WARM)
	var progress := "已开启" if Game.s.boss_dead else "%d / 3" % int(Game.s.clues)
	UI.label(info, progress, Rect2(125, 105, 100, 36), 19, Dial.WARM, UI.RIGHT)
	var position := "信号未知" if int(Game.s.clues) < 1 else _coordinate(d.cave.gate.x, d.cave.gate.y)
	UI.label(info, position, Rect2(0, 143, 226, 34), 18, UI.DIM)
	UI.tip(UI.layer(info, Rect2(0, 99, 225, 79)), "招待食客获得情报。集齐三条后可钻开封印。")
	var entries := []
	var core := ""
	for cache in d.caches:
		if cache.items.has("core"):
			core = "地心焰   " + _coordinate(cache.x, cache.y)
		elif cache.kind == "lost":
			entries.push_front(_coordinate(cache.x, cache.y))
	if not core.is_empty():
		entries.push_front(core)
	UI.swatch(info, Rect2(0, 190, 226, 1), ETCH)
	UI.icon(info, "signal", Vector2(18, 224), 2.5)
	UI.label(info, "回收信标", Rect2(46, 207, 130, 35), 20)
	UI.label(info, str(entries.size()), Rect2(175, 207, 49, 35), 20, UI.RED if entries else Dial.FOG, UI.RIGHT)
	if entries:
		UI.label(info, "\n".join(entries.slice(0, 2)), Rect2(0, 243, 231, 61), 16, UI.RED)
	UI.tip(UI.layer(info, Rect2(0, 203, 231, 101)), "E 拾取物资箱和遗失包")
	var legend := [
		["当前位置", "fff1d5"], ["物资箱", "6ee6c2"], ["遗失包", "ff7766"],
		["地下水", "45b8f1"], ["沼泽", "7ab969"], ["熔岩", "f06439"],
		["铜矿", "ffa575"], ["蓝晶", "57ecff"], ["遗物", "ffdb6e"], ["灯菇", "90f6b9"],
	]
	UI.swatch(info, Rect2(0, 322, 226, 1), ETCH)
	for i in legend.size():
		var x := (i % 2) * 119
		var y := 339 + (i / 2) * 35
		UI.swatch(info, Rect2(x, y + 9, 12, 12), Color(legend[i][1]))
		UI.label(info, legend[i][0], Rect2(x + 20, y, 95, 32), 17, UI.DIM)


static func _leave(root: Control, d, dead: bool) -> void:
	var color := UI.RED if dead else Dial.WARM
	var shell := _case(root, Vector2(530, 274), "heart" if dead else "ship",
		"克隆舱待命" if dead else "收绳返航？", color)
	UI.label(shell, "最深 %d 米" % d.deepest, Rect2(303, 21, 193, 45), 20, Dial.FOG, UI.RIGHT)
	if dead:
		UI.label(shell, d.death_cause, Rect2(24, 90, 482, 44), 23, color, UI.CENTER)
		var cargo := "无遗失物资"
		for cache in d.caches:
			if cache.kind == "lost" and int(cache.day) == int(Game.s.day):
				cargo = "遗失包   " + _coordinate(cache.x, cache.y)
				break
		var where := UI.label(shell, cargo, Rect2(24, 133, 482, 33), 18, UI.DIM, UI.CENTER)
		UI.tip(where, "明天按 M 查看位置，靠近后按 E 取回。")
		var rebirth := UI.button(shell, "重生", Rect2(116, 191, 298, 56), d._finish.bind(true), "primary", 21)
		UI.tip(rebirth, "Enter 返回地表克隆舱")
	else:
		var cargo: Array = Game.s.bag.keys()
		if cargo.is_empty():
			UI.label(shell, "背包空空", Rect2(35, 102, 460, 52), 21, Dial.FOG, UI.CENTER)
		for i in cargo.size():
			var id: String = cargo[i]
			var x := 265 + (i - (cargo.size() - 1) * 0.5) * 46
			var icon := UI.icon(shell, id, Vector2(x, 117), 2.9)
			UI.tip(icon, Game.item_name(id))
			UI.label(shell, "×%d" % Game.count(id, true), Rect2(x - 23, 138, 46, 30), 16, Dial.PAPER, UI.CENTER)
		var stay := UI.button(shell, "留下", Rect2(34, 189, 222, 56), d.show_card.bind(""), "bare", 21)
		UI.tip(stay, "Esc 继续探索")
		var go := UI.button(shell, "返航", Rect2(274, 189, 222, 56), d.start_recall, "primary", 21)
		UI.tip(go, "Enter 结束白天，物资自动入库")
