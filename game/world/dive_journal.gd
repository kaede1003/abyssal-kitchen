extends RefCounted
## Live survey and recovery overlays. Inventory keeps its legacy entry point.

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


const B = preload("res://game/ui/breeze.gd")
const Habitat = preload("res://game/world/habitats.gd")
const Art = preload("res://game/field/artwork.gd")
const Rock = preload("res://game/world/cavern_atlas.gd")
const MUTE := Color("92adbd")
const MAP_INK := Color("09152b")
const GRID := Color("9ac5d438")


class Haze extends Control:
	var pane := Rect2(69, 32, 1302, 744)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("0509173b"))
		var a := pane.position
		var b := pane.end
		var points := PackedVector2Array([a + Vector2(10, 0), Vector2(b.x - 10, a.y),
			Vector2(b.x, a.y + 10), b - Vector2(0, 10), b - Vector2(10, 0),
			Vector2(a.x + 10, b.y), Vector2(a.x, b.y - 10), a + Vector2(0, 10)])
		draw_colored_polygon(points, Color(0.0431, 0.1059, 0.1686, 0.72))
		points.append(points[0])
		draw_polyline(points, Color("9cbacd95"), 1.5, true)


class Scanner extends Control:
	## Local and full-planet surveys share one projection. No pin or hover
	## may disclose a tile that has not entered the persistent survey.
	const SWATCH := {
		"obsidian": "8578ae", "air": "395b69", "water": "39b4d8", "swamp": "85b856", "lava": "ff7444",
		"bedrock": "605774", "gate": "edbb59", "dense": "3c5470", "sand":"d4964c","icicle":"abedff","spire":"b494e9",
		"site_wall": "645665", "site_door": "b07552", "site_pot": "ba7045",
		"site_crate": "a0784e", "site_chest": "ca9151"
	}
	const PAD := Vector2(58, 42)
	var dive
	var pitch := 6
	var columns := 97
	var rows := 81
	var first := -48
	var first_row := 0
	var overview := false
	var inspecting := false
	var offset := 0.0
	var top := 0.0
	var pins: Array[Dictionary] = []
	var rooms := 0
	var opened := 0
	var losses: Array[Vector2i] = []
	var _dragging := false
	var _start := Vector2.ZERO
	var _old_first := Vector2i.ZERO
	var _bounds := Rect2i()
	var _tiles := {}

	func _ready() -> void:
		clip_contents = true
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_exited.connect(_reset)
		_read_chart()
		_fit()

	func _reset() -> void:
		inspecting = false
		_dragging = false
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _read_chart() -> void:
		_tiles.clear()
		pins.clear()
		losses.clear()
		rooms = 0
		opened = 0
		var field = dive.cave
		var actor: Vector2i = dive.tile_at(dive.actor)
		actor.y = maxi(actor.y, 0)
		_bounds = Rect2i(actor, Vector2i.ONE)
		for i in dive.seen.size():
			if not dive.seen[i]:
				continue
			var cell := Vector2i(i % field.width - field.half_width, i / field.width)
			_tiles[cell] = field.tile(cell.x, cell.y)
			_bounds = _bounds.expand(cell)
		if field.get("sites") != null:
			var is_atlas: bool = Game.s.world.has("atlas")
			var trail: Dictionary = Game.s.world.get("sites", {}).get("trail", {})
			for room in field.sites.rooms:
				# A mural belongs to the visible portion of the ruin. Even
				# a known mural cannot reveal the location of an unseen box.
				var center: Vector2i = room.area.get_center()
				var anchor := Vector2i(-100, -100)
				var distance := 1.0e7
				for piece in room.parts:
					var p: Vector2i = piece.p
					if not _tiles.has(p):
						continue
					var d := float(p.distance_squared_to(center))
					if d < distance:
						anchor = p
						distance = d
				if distance >= 1.0e7:
					continue
				rooms += 1
				var title: String = room.title
				var chest: Vector2i = room.chest
				var visited := _tiles.has(chest)
				var looted := visited and bool(room.state.looted)
				var is_stele: bool = is_atlas and (room.has("station") or trail.has(room.id))
				var echoed: bool = is_stele and bool(room.state.open)
				if looted:
					opened += 1
				if not visited or anchor.distance_squared_to(chest) >= 4:
					var site_kind := ("stele_lit" if echoed else "stele") if is_stele else "site"
					var site_text := title + (" · 回响碑已共鸣" if echoed else " · 回响碑未共鸣") if is_stele else title
					pins.append({"p":anchor, "kind":site_kind, "text":site_text})
				if visited:
					var pin:="looted" if looted else "chest"
					var desc:=" · 宝箱已开" if looted else " · 宝箱未开"
					var phase:=0
					if is_stele and anchor.distance_squared_to(chest) < 4:
						desc += " · 回响碑已共鸣" if echoed else " · 回响碑未共鸣"
					if looted and is_atlas:
						phase = int(Game.s.world.get("hearths",{}).get(room.id,0))
						if phase>=4:
							desc+=" · 炉火已复燃"
							pin="lit"
						elif phase>0:
							desc+=" · 遗灶已守住 %d / 4 轮"%phase
							pin="hearth"
						else:desc+=" · 遗灶待复燃"
					pins.append({"p":chest,"kind":pin,"text":title+desc,"phase":phase})
		if "depth_events" in dive and Game.s.world.get("journey",false):
			for event in dive.depth_events.nodes:
				var pos:=Vector2i(event.x,event.y)
				if not event.done and _tiles.has(pos):
					pins.append({"p":pos,"kind":"event","text":event.title+" · "+event.hint})
			for target in preload("res://game/world/deep_hunt.gd").routes(Game.s):
				var pos:=Vector2i(target.x,target.y-1)
				if not target.done and _tiles.has(pos):
					pins.append({"p":pos,"kind":"hunt","text":target.title+" · "+target.hint})
		if "convoy" in dive and dive.convoy.part and dive.convoy.stage<3:
			var target:Dictionary=dive.convoy.part.site
			var station:=Vector2i(target.x,target.y)
			if _tiles.has(station):
				pins.append({"p":station,"kind":"event","text":"夜航专列 · "+target.title})
		if "ambience" in dive:
			for vent in dive.ambience.vents:
				var point:=Vector2i(vent.x,vent.y)
				if _tiles.has(point) and dive.ambience.usable(field,vent):
					pins.append({"p":point,"kind":"air","text":dive.ambience.tip(dive,point)})
		if "harvest" in dive:
			for i in dive.harvest.beds.size():
				var p:Vector2i=dive.harvest.beds[i]
				if _tiles.has(p) and dive.harvest.available(i):
					var id:String=dive.harvest.IDS[i]
					pins.append({"p":p,"kind":id,"text":Game.item_name(id)})
		if "shops" in dive:
			for shop in dive.shops.sites:
				var where:=Vector2i(shop.x,shop.y)
				if _tiles.has(where):
					pins.append({"p":where,"kind":"vendor","text":shop.name})
		if _tiles.has(field.gate) and not Game.s.boss_dead:
			pins.append({"p":field.gate, "kind":"gate", "text":"古门"})
		for cache in dive.caches:
			var p := Vector2i(int(cache.x), int(cache.y))
			if not _tiles.has(p):
				continue
			var kind := "lost" if cache.kind == "lost" else "cache"
			var detail := "遗失包" if kind == "lost" else ("落果" if cache.kind=="fruit" else "物资箱")
			if cache.items.has("core"):
				kind = "core"
				detail = "地心焰"
			if kind in ["lost", "core"]:
				losses.push_front(p)
			pins.append({"p":p, "kind":kind, "text":detail + " · " + Game.cost_text(cache.items)})

	func _min_pitch()->int:
		var extent:=size-PAD-Vector2(20,18)
		return clampi(floori(minf(extent.x/dive.cave.width,extent.y/(dive.cave.depth+1))),1,6)

	func _frame(view_pitch: int, center: Vector2) -> void:
		var field = dive.cave
		pitch = clampi(view_pitch, _min_pitch(), 42)
		var extent := size - PAD - Vector2(20, 18)
		columns = mini(field.width, floori(extent.x / pitch))
		rows = mini(field.depth + 1, floori(extent.y / pitch))
		first = clampi(roundi(center.x - (columns - 1) * 0.5), -field.half_width, field.half_width + 1 - columns)
		first_row = clampi(roundi(center.y - (rows - 1) * 0.5), 0, field.depth + 1 - rows)
		offset = PAD.x + roundf((extent.x - columns * pitch) * 0.5)
		top = PAD.y + roundf((extent.y - rows * pitch) * 0.5)
		queue_redraw()

	func _fit() -> void:
		var extent := size - PAD - Vector2(20, 18)
		var wanted := Vector2(_bounds.size + Vector2i(5, 4))
		var auto := clampi(floori(minf(extent.x / wanted.x, extent.y / wanted.y)), _min_pitch(), 36)
		var center := Vector2(_bounds.position) + Vector2(_bounds.size - Vector2i.ONE) * 0.5
		_frame(_min_pitch() if overview else auto, Vector2(0, dive.cave.depth/2) if overview else center)
		if not overview and first_row == 0 and _bounds.end.y + 2 < rows:
			rows = _bounds.end.y + 2
			top = PAD.y + roundf((extent.y - rows * pitch) * 0.5)
			queue_redraw()

	func _cell(at: Vector2) -> Vector2i:
		return Vector2i(((at - Vector2(offset, top)) / pitch).floor()) + Vector2i(first, first_row)

	func _map(p: Vector2i) -> Vector2:
		return Vector2(offset + (p.x + 0.5 - first) * pitch, top + (p.y + 0.5 - first_row) * pitch)

	func _project(point: Vector2) -> Vector2:
		var q := point / float(dive.TILE) - Vector2(first, first_row)
		return Vector2(offset, top) + q * pitch

	func _contains(p: Vector2i) -> bool:
		return p.x >= first and p.x < first + columns and p.y >= first_row and p.y < first_row + rows

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			inspecting = true
			if _dragging:
				var moved := Vector2i(((_start - event.position) / pitch).round())
				var center := Vector2(_old_first + moved) + Vector2(columns - 1, rows - 1) * 0.5
				_frame(pitch, center)
				accept_event()
		if not event is InputEventMouseButton:
			return
		if event.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
			_dragging = event.pressed
			_start = event.position
			_old_first = Vector2i(first, first_row)
			mouse_default_cursor_shape = Control.CURSOR_DRAG if _dragging else Control.CURSOR_POINTING_HAND
			accept_event()
			return
		if not event.pressed:
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			inspecting = false
			overview = not overview
			Sound.fx("select")
			_fit()
			accept_event()
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var sign_x := 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1
			var target := clampi(pitch + sign_x * maxi(2, pitch / 4), _min_pitch(), 42)
			var q: Vector2 = Vector2(first, first_row) + (event.position - Vector2(offset, top)) / pitch
			var delta: Vector2 = event.position - (size + PAD - Vector2(20, 18)) * 0.5
			_frame(target, q - delta / target - Vector2(0.5, 0.5))
			overview = pitch == _min_pitch()
			accept_event()

	func _get_tooltip(at: Vector2) -> String:
		if not inspecting or _dragging or not Game.settings.hints:
			return ""
		var cell := _cell(at)
		var command := ("单击查看已勘察范围" if overview else "单击查看全图") + "  ·  滚轮缩放  ·  右键拖动"
		if not _contains(cell):
			return command
		if not _tiles.has(cell):
			return "未探明\n" + command
		var title: String = dive.tile_title(_tiles[cell])
		if title.is_empty():
			title = "巷道"
		var nearest := 15.0
		for pin in pins:
			var range_px := _map(pin.p).distance_to(at)
			if range_px < nearest:
				title = pin.text
				cell = pin.p
				nearest = range_px
		return "%s    横坐标 %+d    地下 %d 米\n%s" % [title, cell.x, cell.y, command]

	func _draw_scale() -> void:
		var step := 5 if pitch >= 17 else (10 if pitch >= 9 else 20)
		var end := Vector2(offset + columns * pitch, top + rows * pitch)
		for x in range(first, first + columns):
			if posmod(x, step):
				continue
			var u := _map(Vector2i(x, 0)).x
			var value := "0" if x == 0 else ("西 %d" if x < 0 else "东 %d") % absi(x)
			Dial.readout(self, Vector2(u, top - 23), value, 16, MUTE)
			for v in range(roundi(top), roundi(end.y), 13):
				draw_rect(Rect2(u, v, 1, 3), GRID)
		for y in range(first_row, first_row + rows):
			if posmod(y, step):
				continue
			var v := _map(Vector2i(0, y)).y
			Dial.readout(self, Vector2(offset - 11, v), "%d m" % y, 16, MUTE, UI.RIGHT)
			for u in range(roundi(offset), roundi(end.x), 13):
				draw_rect(Rect2(u, v, 3, 1), GRID)

	func _rock(cell: Vector2i, key: String, p: Vector2, colors: Dictionary) -> void:
		var span := Vector2.ONE * pitch
		var box := Rect2(p, span)
		var field = dive.cave
		if SWATCH.has(key):
			var paint := Color(SWATCH[key])
			if key in ["water", "swamp", "lava"]:
				draw_rect(box, Color(SWATCH.air))
				var h := maxf(1, roundf(field.fluid_level(cell.x, cell.y) * pitch))
				draw_rect(Rect2(p + Vector2(0, pitch - h), Vector2(pitch, h)), paint)
				if _tiles.get(cell + Vector2i.UP) != key:
					draw_rect(Rect2(p + Vector2(0, pitch - h), Vector2(pitch, 1)), paint.lightened(0.46))
			elif key == "dense":
				draw_texture_rect_region(Rock.CONTACT, box, Rock.pressure_rock(cell.x, field.seed_id))
			else:
				draw_rect(box, paint)
			return
		var source := Vector2(posmod(cell.x + field.seed_id, 32), posmod(cell.y + field.seed_id / 37, 24))
		draw_texture_rect_region(Rock.MATRIX, box, Rect2(source * 40 + Rock.BIAS, Vector2(40, 40)), Color("5286a2"))
		var above: String = _tiles.get(cell + Vector2i.UP, "")
		if above in ["air", "water", "lava", "swamp"]:
			draw_rect(Rect2(p, Vector2(pitch, 2 if pitch >= 15 else 1)), Color("86c8c2"))
		var id := Rock.ORES.find(key)
		if id < 0:
			return
		if pitch <= 12:
			draw_circle(box.get_center(), pitch * 0.32, Color(colors.get(key, "bbc9d5")))
			return
		# Census joins are built only with already-charted neighbours.
		var joins := 0
		for i in range(8):
			if _tiles.get(cell + Rock.PORTS[i]) == key:
				joins |= 1 << i
		Rock.material_band(self, box, id, joins, cell, field.seed_id)

	func _cable(a: Vector2, b: Vector2) -> void:
		var n := maxi(1, ceili(a.distance_to(b) / (dive.TILE * 0.4)))
		var last := a
		for j in range(1, n + 1):
			var current := a.lerp(b, float(j) / n)
			var cell: Vector2i = dive.tile_at((current + last) * 0.5)
			if _tiles.has(cell) and _contains(cell):
				draw_line(_project(last), _project(current), Color("092031"), 5, true)
				draw_line(_project(last), _project(current), B.Aqua, 2.6, true)
			last = current

	func _draw() -> void:
		_draw_scale()
		for y in range(first_row, first_row + rows):
			for x in range(first, first + columns):
				var cell := Vector2i(x, y)
				if not _tiles.has(cell):
					continue
				var point := Vector2(offset + (x - first) * pitch, top + (y - first_row) * pitch)
				_rock(cell, _tiles[cell], point, dive.ORE_COLORS)
		var last: Vector2 = dive.rope.anchor
		for bend: Vector2 in dive.rope.bends:
			_cable(last, bend)
			last = bend
		_cable(last, dive.actor)
		for pin in pins:
			if _contains(pin.p):
				Pins.mark(self, _map(pin.p).round(), pin.kind, true, int(pin.get("phase", 0)))
		var actor: Vector2i = dive.tile_at(dive.actor)
		actor.y = maxi(0, actor.y)
		if _contains(actor):
			var spot := _project(dive.actor)
			spot.y = maxf(spot.y, top + 3)
			Pins.mark(self, spot.round(), "actor", true)


class Symbols extends Control:
	func _draw() -> void:
		var atlas: bool = Game.s.world.has("atlas")
		var items := [["actor", "当前位置"], ["site", "遗迹"], ["chest", "宝箱"], ["looted", "已开启"],
				["lit", "炉火复燃"], ["stele_lit", "回响碑"], ["water", "暗河"], ["swamp", "毒沼"], ["lava", "熔岩"], ["lost", "遗失包"]] if atlas else [
				["actor", "当前位置"], ["site", "遗迹"], ["chest", "宝箱"], ["looted", "已开启"],
				["water", "暗河"], ["swamp", "毒沼"], ["lava", "熔岩"], ["lost", "遗失包"]]
		var step_y := 37 if atlas else 42
		var base_y := 16 if atlas else 19
		for j in items.size():
			var center := Vector2((j % 2) * 152 + 14, (j / 2) * step_y + base_y)
			Pins.mark(self, center, items[j][0], false)
			Dial.readout(self, center + Vector2(23, 0), items[j][1], 18, B.Fog, HORIZONTAL_ALIGNMENT_LEFT)


class Pins:
	static func mark(c: CanvasItem, at: Vector2, kind: String, shadow: bool, extra := 0) -> void:
		if kind in ["water", "swamp", "lava"]:
			var color := Color(Scanner.SWATCH[kind])
			c.draw_rect(Rect2(at - Vector2(9, 6), Vector2(18, 13)), color)
			c.draw_rect(Rect2(at - Vector2(9, 6), Vector2(18, 2)), color.lightened(0.48))
			return
		if shadow:
			c.draw_circle(at, 14, Color("09111cde"), true, -1, true)
		match kind:
			"event":Cast.item(c,at,"signal",1.68)
			"hunt":Cast.item(c,at,"blade",1.70)
			"vendor":Cast.item(c,at,"coin",1.65)
			"air","antitoxin","cinder","pearls":Cast.item(c,at,kind,1.85)
			"actor":
				c.draw_circle(at, 10.5, B.White, false, 2.0, true)
				c.draw_circle(at, 5, B.White)
				c.draw_line(at - Vector2(0, 17), at - Vector2(0, 10), B.White, 3)
			"gate", "site":
				var col := B.Gold if kind == "gate" else B.Aqua
				c.draw_colored_polygon(PackedVector2Array([at + Vector2(-11,-3),at + Vector2(0,-10),at + Vector2(11,-3)]),col)
				c.draw_rect(Rect2(at + Vector2(-9, 6),Vector2(18,3)),col)
				for dx in [-7, 0, 7]:
					c.draw_rect(Rect2(at + Vector2(dx-1, -2),Vector2(3,8)),col)
			"stele", "stele_lit":
				var col := Color("6effc5") if kind == "stele_lit" else Color("86dcff")
				var pts := PackedVector2Array([at + Vector2(0, -11), at + Vector2(8, -1), at + Vector2(5, 9), at + Vector2(-5, 9), at + Vector2(-8, -1)])
				c.draw_colored_polygon(pts, col)
				c.draw_circle(at + Vector2(0, -1), 3.2, Color("fff4cf") if kind == "stele_lit" else MAP_INK)
				if kind == "stele_lit":
					c.draw_arc(at, 11.5, 0, TAU, 24, Color("6effc588"), 1.5, true)
			"lit":
				c.draw_circle(at, 11.5, Color("46291e"))
				c.draw_arc(at, 11.5, 0, TAU, 24, Color("ffbe62"), 1.8, true)
				Cast.item(c, at, "core", 1.90)
			"hearth":
				c.draw_circle(at, 10.0, Color("20313d"))
				c.draw_arc(at, 10.0, 0, TAU, 24, Color("567185"), 1.8, true)
				var frac := clampf(float(maxi(1, extra)) / 4.0, 0.25, 0.75)
				c.draw_arc(at, 10.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 24, Color("6effc5"), 2.6, true)
				c.draw_circle(at, 4.2, Color("ffb55c"))
				c.draw_circle(at + Vector2(0, -1), 2.0, Color("fff6d6"))
			"looted", "chest":
				var col := B.Gold if kind == "chest" else MUTE
				c.draw_rect(Rect2(at - Vector2(9, 0), Vector2(18, 8)), col)
				c.draw_rect(Rect2(at - Vector2(9, 7 if kind == "chest" else 10), Vector2(18, 5)), col)
				c.draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 6)), MAP_INK)
				if kind == "looted":
					c.draw_polyline(PackedVector2Array([at+Vector2(0,3),at+Vector2(5,8),at+Vector2(12,-3)]), B.Aqua, 3)
			_:
				var col := B.Pink if kind == "lost" else (B.Gold if kind == "core" else B.Aqua)
				var r := 10 if kind == "lost" else 7
				c.draw_colored_polygon(PackedVector2Array([at + Vector2(-r,0), at + Vector2(0,-r), at + Vector2(r,0), at + Vector2(0,r)]), col)
				c.draw_circle(at, 3, MAP_INK)

class Cargo extends Control:
	const PER_PAGE := 12
	const STRIDE := 302
	const STEP := 67
	var cargo := {}
	var ids: Array[String] = []
	var page := 0
	var pages := 1
	var hovered := -1
	var detail := ""
	var metric := 0
	var left: Button
	var right: Button

	func setup(items: Dictionary) -> void:
		cargo = items.duplicate()
		for id in cargo:
			if int(cargo[id]) > 0:
				ids.append(id)
				metric += int(cargo[id])
		pages = maxi(1, ceili(float(ids.size()) / PER_PAGE))

	func _ready() -> void:
		mouse_exited.connect(_reset)
		if pages < 2:
			return
		var y := size.y - 48
		left = B.key(self, Rect2(size.x * 0.5 - 108, y, 52, 44), flip.bind(-1),
				"上一页物资", _arrow.bind(-1))
		right = B.key(self, Rect2(size.x * 0.5 + 56, y, 52, 44), flip.bind(1),
				"下一页物资", _arrow.bind(1))
		flip(0)

	func _arrow(button: Button, dir: int) -> void:
		var color := Color(MUTE, 0.38) if button.disabled else (B.Gold if button.is_hovered() else B.White)
		var p := button.size * 0.5
		button.draw_polyline(PackedVector2Array([p + Vector2(-5 * dir, -9), p + Vector2(5 * dir, 0),
			p + Vector2(-5 * dir, 9)]), color, 3, true)

	func _reset() -> void:
		hovered = -1
		detail = ""
		queue_redraw()

	func flip(direction: int) -> void:
		page = clampi(page + direction, 0, pages - 1)
		if is_instance_valid(left):
			left.disabled = page == 0
			right.disabled = page == pages - 1
			left.queue_redraw()
			right.queue_redraw()
		_reset()

	func _count() -> int:
		return mini(PER_PAGE, ids.size() - page * PER_PAGE)

	func spot(index: int) -> Rect2:
		var count := _count()
		var cols := mini(count, 3)
		var rows := ceili(float(count) / 3.0)
		var origin := Vector2((size.x - cols * STRIDE) * 0.5, (size.y - (52 if pages > 1 else 0) - rows * STEP) * 0.5)
		return Rect2(origin + Vector2((index % 3) * STRIDE + 11, (index / 3) * STEP + 3), Vector2(STRIDE - 22, STEP - 6))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				flip(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
				accept_event()
		if event is InputEventMouseMotion:
			var which := -1
			for j in range(_count()):
				if spot(j).has_point(event.position):
					which = j
					break
			if which == hovered:
				return
			hovered = which
			detail = ""
			if which >= 0:
				var id := ids[page * PER_PAGE + which]
				var amount := int(cargo[id])
				detail = "%s × %d\n%.2f kg    ·    %d 格" % [Game.item_name(id), amount,
					Game.unit_weight(id) * amount, Game.unit_volume(id) * amount]
			queue_redraw()

	func _get_tooltip(_at: Vector2) -> String:
		return detail if Game.settings.hints else ""

	func _draw() -> void:
		for n in range(_count()):
			var area := spot(n)
			var center := (area.position + Vector2(26, area.size.y * 0.5)).round()
			var id := ids[page * PER_PAGE + n]
			var name_text := Game.item_name(id)
			var count := "× %d" % int(cargo[id])
			if hovered == n:
				Dial.shadow(self, area.get_center(), Vector2(352, 81), Color("63d6e627"))
			var texture: Texture2D = Art.texture(id)
			if texture:
				draw_texture_rect(texture, Rect2(center - Vector2(27, 27), Vector2(54, 54)), false)
			else:
				Cast.item(self, center, id, 3.68)
			var px := 21
			var label_width := 203.0 - UI.FONT.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			while px > 15 and UI.FONT.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > label_width:
				px -= 1
			B.text(self, center + Vector2(35, px * 0.35), name_text, px, B.White, maxf(56, label_width))
			B.text(self, center + Vector2(151, 8), count, 22, B.Aqua, 100, UI.RIGHT)
		if pages > 1:
			Dial.readout(self, Vector2(size.x * 0.5, size.y - 27), "%d / %d" % [page + 1, pages], 20, B.Fog)


static func open(root: Control, d) -> void:
	if d.card == "pack":
		# Legacy entry point. The live belt routes inventory to the satchel.
		UI.swatch(root, UI.RECT, Color("0409179b"))
		_pack(root, d)
		return
	var shade := Haze.new()
	shade.name = "JournalVeil"
	UI.place(root, shade, UI.RECT, Control.MOUSE_FILTER_STOP)
	match d.card:
		"map": _map(root, d)
		"death", "return": _leave(root, d, d.card == "death")


static func _close(root: Control, d) -> void:
	B.key(root, Rect2(1286, 39, 66, 65), d.show_card.bind(""), "Esc  ·  继续探索", func(b):
		var p: Vector2 = b.size * 0.5
		var color := B.Gold if b.is_hovered() else B.White
		b.draw_line(p - Vector2(11,11), p + Vector2(11,11), color, 3.1, true)
		b.draw_line(p - Vector2(-11,11), p + Vector2(-11,11), color, 3.1, true)
	)


static func _map(root: Control, d) -> void:
	var survey := Scanner.new()
	survey.name = "Chart"
	survey.dive = d
	UI.place(root, survey, Rect2(72, 124, 861, 563), Control.MOUSE_FILTER_STOP)
	B.tile(root, Rect2(1133, 40, 69, 65), "journal", "", d.toggle_card.bind("book"), "G  ·  本地生物手记").name="FieldBook"
	B.tile(root, Rect2(1209, 40, 69, 65), "pack", "", d.toggle_card.bind("pack"), "B  ·  背包")
	_close(root, d)
	UI.icon(root, "map", Vector2(130, 77), 4.13)
	B.label(root, "洞穴图", Rect2(177, 43, 182, 65), 37)
	var header_sub: String = Game.s.planet
	if Game.s.world.has("atlas"):
		header_sub += "   ·   " + Game.Districts.NAMES[int(Game.s.world.district)]
	if "convoy" in d and d.convoy.part:
		if d.convoy.stage<3:
			var where:Dictionary=d.convoy.part.site
			header_sub+="    ·    "+where.title+"   %d m"%where.y
		else:header_sub+="    ·    专列待返航"
	B.label(root, header_sub, Rect2(345, 53, 664, 51), 22, B.Fog)
	var info := UI.layer(root, Rect2(998, 144, 323, 529))
	var tile: Vector2i = d.tile_at(d.actor)
	var zone := Habitat.zone_at(tile.x, tile.y, int(Game.cave_seed()), int(Game.s.get("climate", 0)))
	var habitat: String = Habitat.NAMES[zone] if d.depth > 0 else "地表井口"
	B.label(info, habitat, Rect2(0, 0, 315, 49), 29)
	B.label(info, _coordinate(tile.x, d.depth), Rect2(0, 51, 307, 42), 22, B.Aqua)
	var atlas: bool = Game.s.world.has("atlas")
	var row_y := 102 if atlas else 119
	var row_step := 44 if atlas else 52
	var count := "%d / %d" % [survey.opened, survey.rooms]
	B.label(info, "已开箱的遗迹", Rect2(0, row_y, 204, 43), 21, B.Fog)
	B.label(info, count, Rect2(190, row_y - 3, 100, 46), 25, B.Gold, UI.RIGHT)
	UI.tip(UI.layer(info, Rect2(0, row_y - 5, 293, 44)), "已开启的宝箱数与已发现的遗迹数")
	row_y += row_step
	if atlas:
		var lit_count := preload("res://game/world/hearth.gd").score(Game.s.world)
		B.label(info, "本区炉火", Rect2(0, row_y, 204, 42), 21, B.Fog)
		B.label(info, "%d / 32" % lit_count, Rect2(170, row_y - 3, 120, 46), 24, B.Gold if lit_count > 0 else B.White, UI.RIGHT)
		var hearth_tip := "本区已复燃的遗灶数量。开箱后靠近按 Y 可点火复燃。"
		if int(Game.s.world.get("district", 0)) > 0:
			var trail_info: Dictionary = preload("res://game/field/district_sites.gd").report(Game.s.world)
			hearth_tip += "\n回响碑共鸣：%d / 4  ·  %s" % [int(trail_info.cleared), str(trail_info.hint)]
		UI.tip(UI.layer(info, Rect2(0, row_y - 5, 293, 44)), hearth_tip)
		row_y += row_step
	var condition := "已开启" if Game.s.boss_dead else "%d / 3" % int(Game.s.clues)
	B.label(info, "古门情报", Rect2(0, row_y, 204, 42), 21, B.Fog)
	B.label(info, condition, Rect2(166, row_y - 3, 124, 46), 25, B.White, UI.RIGHT)
	var signal_tip := "招待食客取得情报，集齐三条后可钻开古门。"
	if int(Game.s.clues) > 0:
		signal_tip += "\n" + _coordinate(d.cave.gate.x, d.cave.gate.y)
	UI.tip(UI.layer(info, Rect2(0, row_y - 5, 293, 44)), signal_tip)
	row_y += row_step
	B.label(info, "回收信标", Rect2(0, row_y, 200, 44), 21, B.Fog)
	B.label(info, str(survey.losses.size()), Rect2(185, row_y - 3, 105, 47), 25,
			B.Pink if not survey.losses.is_empty() else B.White, UI.RIGHT)
	if not survey.losses.is_empty():
		var where: Vector2i = survey.losses.front()
		B.label(info, _coordinate(where.x, where.y), Rect2(0, row_y + 42, 300, 34), 18, B.Pink)
		UI.tip(UI.layer(info, Rect2(0, row_y - 2, 302, 82)), "接近信标后按 E 取回遗失物资。")
	var marks := Symbols.new()
	UI.place(info, marks, Rect2(0, 314 if atlas else 333, 316, 204 if atlas else 183))
	B.link(root, Rect2(108, 694, 227, 70), "compass", "回到当前位置",
			func(): survey.overview = false; survey._frame(30, Vector2(d.tile_at(d.actor))),
			"以当前位置为中心放大地图", B.Aqua, 20)
	B.link(root, Rect2(1031, 693, 239, 70), "ship", "收绳返航", d.toggle_card.bind("return"),
			"R  ·  查看带回的物资", B.White, 22)


static func _lost(d) -> Dictionary:
	# Death clears the pack, so report the actual new cache at the death
	# site rather than stale inventory or a different day's recovery box.
	var distance := INF
	var found := {}
	for cache in d.caches:
		if cache.kind != "lost" or int(cache.day) != int(Game.s.day):
			continue
		var dst: float = d.actor.distance_squared_to(d.cache_pos(cache))
		if dst <= distance:
			distance = dst
			found = cache
	return found


static func _leave(root: Control, d, dead: bool) -> void:
	var cargo := Cargo.new()
	cargo.name = "Manifest"
	var lost := _lost(d) if dead else {}
	var items: Dictionary = lost.get("items", {}) if dead else Game.s.bag
	cargo.setup(items)
	var rows := mini(4, ceili(cargo.ids.size() / 3.0))
	var height := maxi(86, rows * Cargo.STEP + (52 if cargo.pages > 1 else 0))
	var origin := roundf((810.0 - height - 292) * 0.5)
	var shade: Haze = root.get_node("JournalVeil")
	shade.pane = Rect2(200, origin - 38, 1040, height + 358)
	var accent := B.Pink if dead else B.Aqua
	var title := "克隆舱待命" if dead else "收绳返航？"
	B.label(root, title, Rect2(338, origin, 764, 62), 40, B.White, UI.CENTER)
	var primary := "最深 %d m" % int(d.deepest)
	if dead:
		primary += "   ·   " + str(d.death_cause)
	else:
		primary += "   ·   %d 种物资   ·   %d 份" % [cargo.ids.size(), cargo.metric]
	B.label(root, primary, Rect2(233, origin + 69, 974, 43), 24, accent, UI.CENTER)
	var detail := ""
	if dead and not lost.is_empty():
		detail = "遗失包   " + _coordinate(int(lost.x), int(lost.y))
	elif not dead:
		detail = "本次收获将存入餐厅仓库"
	if not detail.is_empty():
		var label := B.label(root, detail, Rect2(235, origin + 116, 970, 38), 20, B.Fog, UI.CENTER)
		if dead:
			UI.tip(label, "下次下井时按 M 找到信标，靠近后按 E 取回。")
	if cargo.ids.is_empty():
		cargo.free()
		B.label(root, "没有遗失物资" if dead else "背包空空",
				Rect2(320, origin + 168, 800, height), 23, B.Fog, UI.CENTER)
	else:
		UI.place(root, cargo, Rect2(252, origin + 168, 936, height), Control.MOUSE_FILTER_STOP)
	var y := origin + height + 211
	if dead:
		B.main(root, Rect2(586, y, 268, 70), "heart", "重生", d._finish.bind(true),
				"Enter  ·  回到地表克隆舱")
	else:
		B.link(root, Rect2(456, y, 232, 70), "drill", "继续探索", d.show_card.bind(""),
				"Esc  ·  回到洞穴", B.White, 24)
		B.main(root, Rect2(747, y, 251, 70), "ship", "返航", d.start_recall, "Enter  ·  结束探索，带回物资")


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
	UI.tip(alt, "M 洞穴图" if next == "map" else "B 背包")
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
		UI.tip(info, Game.item_tip(id))
		var drop := UI.button(shell, "－", Rect2(761, y, 55, 40), d.drop_one.bind(id), "bare", 24)
		UI.tip(drop, "放下 1 份%s   ·   E 重新拾取" % Game.item_name(id))


static func _coordinate(x: int, y: int) -> String:
	var bearing := "原点" if x == 0 else (("西 %d" if x < 0 else "东 %d") % absi(x))
	return "%s   ·   地下 %d 米" % [bearing, maxi(0, y)]

static func minimap(c: CanvasItem, dive, box: Rect2) -> void:
	# The surface view enlarges the shallow strip under the winch. All
	# clipping is explicit because the HUD owns its frame and hit target.
	var field = dive.cave
	if dive.seen.size() != field.width * (field.depth + 1):
		return
	var center: Vector2i = dive.tile_at(dive.actor)
	var pitch := 8 if center.y < 5 else 6
	var extent := Vector2i(((box.size - Vector2(14, 15)) / pitch).floor())
	if center.y < 0:
		extent.y = 7
	var first := center - extent / 2
	first.x = clampi(first.x, -field.half_width, field.half_width + 1 - extent.x)
	first.y = clampi(first.y, 0, field.depth + 1 - extent.y)
	var origin := (box.get_center() - Vector2(extent * pitch) * 0.5).round()
	var frame := Rect2i(first, extent)
	for y in range(first.y, frame.end.y, 4):
		for x in range(first.x, frame.end.x, 4):
			c.draw_rect(Rect2(origin + Vector2(Vector2i(x, y) - first) * pitch, Vector2(2, 2)), GRID)
	if center.y < 0:
		var home_x: float = origin.x + (dive.rope.anchor.x / dive.TILE - first.x) * pitch
		if home_x > box.position.x + 16 and home_x < box.end.x - 16:
			Cast.item(c, Vector2(home_x, origin.y - 16), "ship", 1.85)
	for y in range(first.y, frame.end.y):
		var index: int = y * field.width + first.x + field.half_width
		for x in range(first.x, frame.end.x):
			if not dive.seen[index + x - first.x]:
				continue
			var key: String = field.tile(x, y)
			var p := origin + Vector2(Vector2i(x, y) - first) * pitch
			var shade := Color("335166")
			if key == "air":
				shade = Color("73969c")
			elif key in ["water", "swamp", "lava"]:
				shade = Color(Scanner.SWATCH[key])
			elif key.begins_with("site_"):
				shade = Color("75666a")
			elif key == "gate":
				shade = B.Gold
			elif key == "bedrock":
				shade = Color("6a5b73")
			c.draw_rect(Rect2(p, Vector2.ONE * pitch), shade)
			if key in ["crystal", "relic", "ore", "cap"]:
				c.draw_rect(Rect2(p + Vector2(2, 2), Vector2(2, 2)), Color(dive.ORE_COLORS[key]))
	var rope_from: Vector2 = dive.rope.anchor
	var ends: Array = []
	ends.append_array(dive.rope.bends)
	ends.append(dive.actor)
	for end: Vector2 in ends:
		var n := maxi(1, ceili(rope_from.distance_to(end) / 5.0))
		for i in range(n + 1):
			var p := rope_from.lerp(end, float(i) / n)
			var cell: Vector2i = dive.tile_at(p)
			if not _charted(dive, frame, cell):
				continue
			var u: Vector2 = ((p / dive.TILE - Vector2(first)) * pitch).round() + origin
			c.draw_rect(Rect2(u - Vector2.ONE, Vector2(2, 2)), B.Aqua)
		rope_from = end
	if field.get("sites") != null:
		for room in field.sites.rooms:
			if not frame.intersects(room.area):
				continue
			var cell: Vector2i = room.chest
			var color := B.Gold if not room.state.looted else B.Aqua
			if room.state.looted and Game.s.world.has("atlas"):
				var phase := int(Game.s.world.get("hearths", {}).get(room.id, 0))
				if phase >= 4:
					color = Color("ffae52")
				elif phase > 0:
					color = Color("6effc5")
			if not _charted(dive, frame, cell):
				color = B.Aqua
				for part in room.parts:
					if _charted(dive, frame, part.p):
						cell = part.p
						break
			if _charted(dive, frame, cell):
				var p := origin + (Vector2(cell - first) + Vector2(0.5, 0.5)) * pitch
				c.draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), MAP_INK)
				c.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), color)
				c.draw_rect(Rect2(p - Vector2(1, 0), Vector2(2, 4)), MAP_INK)
	for cache in dive.caches:
		var cell := Vector2i(cache.x, cache.y)
		if _charted(dive, frame, cell):
			var p := origin + (Vector2(cell - first) + Vector2(0.5, 0.5)) * pitch
			c.draw_circle(p, 4.5, MAP_INK)
			c.draw_circle(p, 3, B.Pink if cache.kind == "lost" else B.Gold)
	if "convoy" in dive and dive.convoy.part and dive.convoy.stage<3:
		var target:Dictionary=dive.convoy.part.site
		var station:=Vector2i(target.x,target.y)
		if _charted(dive,frame,station):
			var point:=origin+(Vector2(station-first)+Vector2(.5,.5))*pitch
			c.draw_circle(point,6,MAP_INK)
			c.draw_arc(point,4,0,TAU,14,B.Gold,2.)
	var actor: Vector2 = origin + (dive.actor / dive.TILE - Vector2(first)) * pitch
	actor.y = maxf(origin.y + 2, actor.y)
	c.draw_circle(actor, 6.0, MAP_INK, true, -1, true)
	c.draw_circle(actor, 4.0, B.White, true, -1, true)
	c.draw_circle(actor, 1.5, B.Pink)


static func _charted(dive, frame: Rect2i, cell: Vector2i) -> bool:
	if not frame.has_point(cell):
		return false
	return dive.seen[cell.y * dive.cave.width + cell.x + dive.cave.half_width] == 1
