extends RefCounted
## Live survey and recovery overlays. Inventory keeps its legacy entry point.

const UI = preload("res://game/ui/ui.gd")
const Cast = preload("res://game/art/cast.gd")
const Dial = preload("res://game/world/dive_instruments.gd")
const INNER := Color("221810")
const Cores=preload("res://game/core/crosscut.gd")
const ETCH := Color("7d583055")
const GEARS := ["rope", "drill", "oxygen", "armor", "blade", "pulse"]
const MAP_GOLD := Color("ffd275")
const MAP_AQUA := Color("62e8d8")
const MAP_PINK := Color("ff7e76")


class Housing extends Control:
	var accent := Color("b06012")

	func _draw() -> void:
		B.console_frame(self, Rect2(Vector2.ZERO, size), 0.96, Color("16695e"), Color("7d5830"))
		var stripe := Rect2(26, 12, 74, 4)
		draw_rect(stripe, accent)
		draw_rect(Rect2(26, 77, size.x - 52, 2), Color("7d583055"))


class Suit extends Control:
	var loadout: String

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, (size.y - 60.0) * 0.5).round()
		var radius := minf(101.0, c.y - 9)
		Dial.cut(self, Rect2(Vector2.ZERO, size), Color("e9d7b2"), 9)
		for y in range(10, int(size.y) - 60, 18):
			draw_rect(Rect2(7, y, size.x - 14, 1), Color("7d583018"))
		draw_circle(c, radius, Color("f6ead0"))
		draw_circle(c, radius - 9, Color("efe0bc"))
		for i in 36:
			var axis := Vector2.from_angle(TAU * i / 36.0)
			draw_line(c + axis * (radius - (12 if i % 9 == 0 else 4)),
				c + axis * radius, Color("16695e") if i % 9 == 0 else Color("8b6b49"), 2)
		draw_line(c - Vector2(radius + 15, 0), c + Vector2(radius + 15, 0), Color("7d583033"))
		draw_line(c - Vector2(0, radius + 5), c + Vector2(0, radius + 5), Color("7d583033"))
		var factor := minf(6.0, radius / 14.0)
		var feet := c + Vector2(-11, factor * 12.0)
		Dial.cut(self, Rect2(feet + Vector2(-45, 0), Vector2(100, 7)), Color("7d583044"), 3)
		Cast.chef(self, feet, 0.31, 1, "idle", loadout, factor)
		for i in GEARS.size():
			var p := Vector2(22 + 40 * i, size.y - 37)
			var id: String = GEARS[i]
			Cast.item(self, p, id, 2.45)
			for tick in 4:
				var lit: bool = tick < Game.s.gear[id]
				draw_rect(Rect2(p + Vector2(-14 + tick * 7, 20), Vector2(5, 4)),
					Color("b06012") if lit else Color("cbb48c"))


const B = preload("res://game/ui/breeze.gd")
const Habitat = preload("res://game/world/habitats.gd")
const Art = preload("res://game/field/artwork.gd")
const Ink = preload("res://game/world/survey_ink.gd")
const MUTE := Color("61482f")
const MAP_INK := Color("1a1109")
const GRID := Color("7d583044")


class Haze extends Control:
	var pane := Rect2(69, 32, 1302, 744)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("160e0796"))
		B.console_frame(self, pane, 0.97, Color("16695e"), Color("7d5830"))


class Legend:
	static func shaft(dive)->Vector2i:
		return Vector2i(floori(dive.rope.anchor.x/dive.TILE),0)

	static func berth(dive)->Vector2i:
		# The hull and the current tool attachment are independent. Above
		# the crash site, use the same hull centre as the expedition view.
		if Game.s.mode!="story":return shaft(dive)
		if not Game.ship_here():return Vector2i(0,-1)
		return Vector2i(Game.ship_x()+roundi(Game.LANDER_OFFSET/dive.TILE),0)

	static func read(dive,_tiles:Dictionary,frame:=Rect2i())->Dictionary:
		var field=dive.cave
		var rooms:=0
		var opened:=0
		var pins:Array[Dictionary]=[]
		var losses:Array[Vector2i]=[]
		if field.get("sites") != null:
			var is_atlas: bool = Game.s.world.has("atlas")
			var trail: Dictionary = Game.s.world.get("sites", {}).get("trail", {})
			for room in field.sites.rooms:
				if frame.has_area() and not frame.intersects(room.area):continue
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
		# Sites only become destinations after the target cell itself is
		# revealed. A neighbouring room or an undiscovered rock is not a hint.
		for family in ["saga","wilds","reef"]:
			if not family in dive:continue
			for part in dive.get(family).parts.values():
				if part.task.get("returning",false):continue
				var p:Vector2i=dive.tile_at(part.anchor)
				if _tiles.get(p,"") in Ink.OPEN:
					pins.append({"p":p,"kind":"event","text":part.site.title})
		if "lifeboat" in dive:
			var pod=dive.lifeboat
			if pod.index>=0 and not pod.returning:
				var p:Vector2i=dive.tile_at(pod.marker())
				if _tiles.get(p,"") in Ink.OPEN:
					pins.append({"p":p,"kind":"event","text":pod.NAMES[pod.index]})
		return {"rooms":rooms,"opened":opened,"pins":pins,"losses":losses}


class Scanner extends Control:
	## Local and full-planet surveys share one projection. No pin or hover
	## may disclose a tile that has not entered the persistent survey.
	var ink:=Ink.new()
	const PAD := Vector2(58, 48)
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
		var ship:=Legend.berth(dive)
		if ship.y==0 and absi(ship.x-actor.x)<=24:
			_bounds=_bounds.expand(ship)
		var record:=Legend.read(dive,_tiles)
		pins=record.pins
		rooms=record.rooms
		opened=record.opened
		losses=record.losses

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
		if first_row==0 and at.y<top:
			var ship:=Legend.berth(dive)
			if _contains(ship) and _hull(ship).distance_to(at)<12.:
				return Game.s.ship_name+"\n"+command
			var shaft:=Legend.shaft(dive)
			if Game.s.mode=="story" and _contains(shaft) and _rig(shaft).distance_to(at)<(16. if pitch>=9 else 9.):
				return L10n.t("地表井口")+"\n"+command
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
		return "%s    横坐标 %+d    地下 %d 米\n%s" % [title, cell.x, Game.depth_meters(cell.y), command]

	func _rig(cell:Vector2i)->Vector2:
		return Vector2(_map(cell).x-10.,top-10.) if pitch>=9 else Vector2(_map(cell).x-5.,top-7.)

	func _hull(cell:Vector2i)->Vector2:
		if Game.s.mode!="story":return Vector2(_map(cell).x,top-8.)
		# At overview zoom, keep a short vertical separation instead of
		# shifting the ship horizontally into another shaft's column.
		var close:=absi(cell.x-Legend.shaft(dive).x)*pitch<27
		return Vector2(_map(cell).x,top-(24. if close else 11.))

	func _draw_scale() -> void:
		var step := 5 if pitch >= 17 else (10 if pitch >= 9 else (20 if pitch>=4 else 40))
		var end := Vector2(offset + columns * pitch, top + rows * pitch)
		for x in range(first, first + columns):
			if posmod(x, step):
				continue
			var u := _map(Vector2i(x, 0)).x
			var value := "0" if x == 0 else ("西 %d" if x < 0 else "东 %d") % absi(x)
			var ship:=Legend.berth(dive)
			if not _contains(ship) or _hull(ship).y>top-20 or absf(_map(ship).x-u)>32:
				Dial.readout(self, Vector2(u,top-36 if Game.s.mode=="story" else top-31), value, 16, MUTE)
			for v in range(roundi(top), roundi(end.y), 13):
				draw_rect(Rect2(u, v, 1, 3), GRID)
		for y in range(first_row, first_row + rows):
			if posmod(y, step):
				continue
			var v := _map(Vector2i(0, y)).y
			Dial.readout(self, Vector2(offset - 11, v), "%d m" % Game.depth_meters(y), 16, MUTE, UI.RIGHT)
			for u in range(roundi(offset), roundi(end.x), 13):
				draw_rect(Rect2(u, v, 3, 1), GRID)

	func _cable(a: Vector2, b: Vector2) -> void:
		var n := maxi(1, ceili(a.distance_to(b) / (dive.TILE * 0.4)))
		var last := a
		for j in range(1, n + 1):
			var current := a.lerp(b, float(j) / n)
			var cell: Vector2i = dive.tile_at((current + last) * 0.5)
			if _tiles.has(cell) and _contains(cell):
				draw_line(_project(last), _project(current), Color("092031"), 5, true)
				draw_line(_project(last), _project(current), MAP_AQUA, 2.6, true)
			last = current

	func _draw() -> void:
		var area:=Rect2i(first,first_row,columns,rows)
		var vp := Rect2(offset - 3.0, top - 3.0, columns * pitch + 6.0, rows * pitch + 6.0)
		draw_rect(vp, Color("141b24"))
		draw_rect(vp, Color("7d5830cc"), false, 2.0)
		_draw_scale()
		ink.chart(self,dive,area,pitch,_tiles,Vector2(offset,top))
		var last: Vector2 = dive.rope.anchor
		for bend: Vector2 in dive.rope.bends:
			_cable(last, bend)
			last = bend
		_cable(last, dive.actor)
		for pin in pins:
			if _contains(pin.p):
				if pitch<7:Pins.small(self,_map(pin.p).round(),pin.kind)
				else:Pins.mark(self, _map(pin.p).round(), pin.kind, true, int(pin.get("phase", 0)))
		var shaft:=Legend.shaft(dive)
		var ship:=Legend.berth(dive)
		if Game.s.mode=="story" and _contains(shaft):
			Ink.stamp(self,_rig(shaft),"winch",2 if pitch>=9 else 1)
		if _contains(ship) and (Game.s.mode=="story" or _tiles.has(ship)):
			var hull:=_hull(ship)
			if Game.s.mode=="story" and hull.y>top-20.:
				# A berth is public, but the geology underneath may be unknown.
				draw_rect(Rect2(hull.x-14,top-2,28,3),MAP_INK)
				draw_rect(Rect2(hull.x-12,top-2,24,1),MAP_GOLD)
			Cast.item(self,hull,"ship",1.6 if hull.y<=top-20. else 2.2)
		var actor: Vector2i = dive.tile_at(dive.actor)
		actor.y = maxi(0, actor.y)
		if _contains(actor):
			var spot := _project(dive.actor)
			spot.y=maxf(spot.y,top+11)
			if pitch<7:Ink.stamp(self,spot.round(),"actor")
			else:Pins.mark(self, spot.round(), "actor", true)


class Strata extends Control:
	## A row of sixteen sockets, in this planet's actual depth order. Focus
	## belongs to the map only. Previewing a layer never edits the survey.
	const Inlays = preload("res://game/core/inlays.gd")
	const Keeper = preload("res://game/world/ruin_keepers.gd")
	signal preview
	var zones: Array
	var local: int
	var pinned := -1
	var hovered := -1
	var routes: Dictionary = {}
	var marks: Dictionary = {}

	func setup(d, player: Vector2i, habitat: int) -> void:
		zones = Habitat.layers(d.cave.seed_id).zones
		local = habitat if d.depth > 0 else zones[0]
		var closest := {}
		for z in zones:
			marks[z] = 2 if Inlays.has(Game.s,z) else int(Inlays.pending(Game.s,z))
		# Only coarse bearings to entrances. Even if an unmapped chest has
		# been raided, do not inspect it or reveal its position here.
		for room in d.cave.sites.rooms:
			if room.micro or room.mode == "district": continue
			var z := Keeper.zone_of(room.id)
			if not marks.has(z): continue
			var entrance: Vector2i = room.origin
			var inside: bool = room.area.grow_individual(0,-1,0,-1).has_point(player)
			if inside: local = z
			var gap := entrance.x - player.x
			var distance := -1 if inside else absi(gap)
			if distance >= closest.get(z, 10000): continue
			closest[z] = distance
			var bearing := 0 if inside or absi(gap)<3 else signi(gap)
			var near := maxi(5,roundi(absi(gap)/5.)*5)
			# Mouth spans four cells above the walking surface.
			routes[z] = {"dir":bearing,"near":near,"low":entrance.y+3,"high":entrance.y+6,
				"inside":inside,"clear":inside and (room.state.open or Keeper.cleared(Game.s.world,room))}
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		mouse_exited.connect(_hover.bind(-1))

	func focus_zone() -> int:
		return zones[hovered] if hovered >= 0 else (zones[pinned] if pinned >= 0 else local)

	func _hover(index: int) -> void:
		if hovered == index: return
		hovered = index
		preview.emit()
		queue_redraw()

	func _index(x: float) -> int:
		return clampi(floori(x * zones.size()/size.x),0,zones.size()-1)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseMotion:
			_hover(_index(ev.position.x))
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			var i := _index(ev.position.x)
			pinned = -1 if i == pinned or zones[i] == local else i
			Sound.fx("select")
			preview.emit()
			queue_redraw()
			accept_event()

	func _get_tooltip(at: Vector2) -> String:
		if not Game.settings.hints or hovered < 0: return ""
		var z: int = zones[_index(at.x)]
		return L10n.t(Habitat.NAMES[z])+"  ·  "+L10n.t(Inlays.NAMES[z])+"\n"+L10n.t("悬停查看，点击固定")

	func _draw() -> void:
		var step := size.x / zones.size()
		var mid := roundf(size.y * .5)
		var span := Rect2(step*.5,mid-1,size.x-step,3)
		draw_rect(span.grow(1), MAP_INK)
		draw_rect(span, ETCH)
		for i in zones.size():
			var z: int = zones[i]
			var p := Vector2(roundf((i+.5)*step),mid)
			var hot := z == focus_zone()
			var color: Color = Ink.RIM[z]
			if z == local:
				for n in 4:
					draw_rect(Rect2(p.x-7+n*2,mid-24+n*2,14-4*n,2),B.Gold)
			if i == pinned or hot:
				draw_rect(Rect2(p.x-9,mid+19,18,3),color.darkened(0.35) if hot and color.get_luminance() > 0.48 else (color if hot else MUTE))
			Ink.gem(self,p,z,marks[z],hot)
			if Inlays.tuned(Game.s,z):
				var star := p+Vector2(11,-11)
				draw_rect(Rect2(star-Vector2(5,1),Vector2(10,2)),B.Gold)
				draw_rect(Rect2(star-Vector2(1,5),Vector2(2,10)),B.Gold)


class InlayNote extends Control:
	const Inlays = preload("res://game/core/inlays.gd")
	var strip: Strata
	var habitat: int

	func bonus(z: int) -> String:
		return Inlays.enhanced(z) if Inlays.tuned(Game.s,z) else Inlays.BONUS[z]

	func _get_tooltip(_at: Vector2) -> String:
		if not Game.settings.hints: return ""
		var z := strip.focus_zone()
		if strip.marks[z]==2:
			if Inlays.tuned(Game.s,z): return L10n.t("已精调")+"  ·  "+L10n.t(bonus(z))
			return L10n.t("精调条件")+"  ·  "+L10n.t(Inlays.condition(Game.s,z))+"\n"+L10n.t(Inlays.enhanced(z))
		var tip := "安全返航" if strip.marks[z]==1 else "深入遗迹，解开机关或击败守兽。\n开箱后安全返航。旧箱可再次靠近。"
		return L10n.t(tip)+"\n"+L10n.t(Game.cost_text(Inlays.PAY[z]))

	func _draw() -> void:
		var z := strip.focus_zone()
		var raw_tint: Color = Ink.RIM[z]
		var tint: Color = raw_tint.darkened(0.42) if raw_tint.get_luminance() > 0.42 else raw_tint
		var room: Dictionary = strip.routes.get(z,{})
		var mark: int = strip.marks[z]
		var status := ""
		var heading := ""
		var direction := 0
		if mark==2:
			heading = "已精调" if Inlays.tuned(Game.s,z) else "已镶入"
		elif mark==1:
			heading = "等待返航"
		elif room.is_empty():
			heading = "往着陆坡找同层遗迹"
		else:
			direction = room.dir
			heading = "遗迹入口"
			if room.inside: heading = "遗迹内"
			elif direction: heading = ("向西约 %d 格" if direction<0 else "向东约 %d 格")%room.near
			status = "%d–%d m"%[Game.depth_meters(int(room.low)),Game.depth_meters(int(room.high))]
		var here := z == habitat
		B.text(self,Vector2(0,23),Inlays.TASK[z],22,B.Gold,192 if here else 164)
		if not here:
			B.text(self,Vector2(169,22),Habitat.NAMES[z],18,tint,154,UI.RIGHT)
		elif mark == 0:
			var items: Dictionary = Inlays.PAY[z]
			var x := 322-(items.size()-1)*63
			for id in items:
				Cast.item(self,Vector2(x-48,15),id,2.3)
				B.text(self,Vector2(x-32,22),"×%d"%items[id],17,B.White,32,UI.RIGHT)
				x+=61
		if direction:
			for i in 5:
				draw_rect(Rect2(10+direction*(4-2*i),49-i*2,4,3),B.Aqua)
				draw_rect(Rect2(10+direction*(4-2*i),49+i*2,4,3),B.Aqua)
		else:
			Pins.mark(self,Vector2(12,50),"looted" if mark else "site",false)
		B.text(self,Vector2(34,57),heading,20,B.Aqua,284 if status.is_empty() else 181)
		if not status.is_empty():
			B.text(self,Vector2(217,57),status,19,B.Fog,106,UI.RIGHT)
		Ink.gem(self,Vector2(14,91),z,2,true)
		B.text(self,Vector2(35,98),Inlays.NAMES[z],20,B.White,132)
		B.text(self,Vector2(169,98),Inlays.TARGET[z],19,B.Fog,154,UI.RIGHT)
		B.text(self,Vector2(35,129),bonus(z),20,B.Gold if Inlays.tuned(Game.s,z) else tint,285)
		if mark == 0 and not room.is_empty():
			var goal := "开门或击退守兽" if not room.clear else "深入遗迹，接近宝箱"
			B.text(self,Vector2(0,168),goal,18,B.Fog,201)
			Ink.stamp(self,Vector2(222,161),"chest",2)
			B.text(self,Vector2(237,168),"安全返航",18,B.Gold,86,UI.RIGHT)
		elif mark==1:
			B.text(self,Vector2(0,168),Game.cost_text(Inlays.PAY[z]),19,B.Gold,323)
		elif mark==2 and not Inlays.tuned(Game.s,z):
			if Inlays.ready(Game.s,z):
				B.text(self,Vector2(0,168),"可精调",18,B.Gold,104)
				B.text(self,Vector2(104,168),Inlays.enhanced(z),18,B.Aqua,219,UI.RIGHT)
			else:
				B.text(self,Vector2(0,168),"精调条件",18,B.Fog,80)
				B.text(self,Vector2(84,168),Inlays.condition(Game.s,z),18,B.Gold,239,UI.RIGHT)
		draw_rect(Rect2(0,187,323,1),GRID)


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
	static func small(c:CanvasItem,pos:Vector2,kind:String)->void:
		match kind:
			"chest":Ink.stamp(c,pos,"chest")
			"looted":Ink.stamp(c,pos,"chest",1,Color("8caccd"))
			"site", "stele", "stele_lit", "gate":
				var tint:=MAP_GOLD if kind=="gate" else MAP_AQUA
				c.draw_rect(Rect2(pos-Vector2(6,5),Vector2(12,10)),MAP_INK)
				c.draw_rect(Rect2(pos-Vector2(5,4),Vector2(10,2)),tint)
				for x in [-4,2]:c.draw_rect(Rect2(pos+Vector2(x,-2),Vector2(2,6)),tint)
			"lit","hearth","core":Cast.item(c,pos,"core",1.05)
			"event":Cast.item(c,pos,"signal",1.05)
			"hunt":Cast.item(c,pos,"blade",1.05)
			"vendor":Cast.item(c,pos,"coin",1.05)
			"air","antitoxin","cinder","pearls":Cast.item(c,pos,kind,1.05)
			_:
				var color:=MAP_PINK if kind=="lost" else MAP_GOLD
				c.draw_circle(pos,5,MAP_INK)
				c.draw_circle(pos,3.6,color)
				c.draw_rect(Rect2(pos-Vector2(1,2),Vector2(2,4)),MAP_INK)

	static func mark(c: CanvasItem, at: Vector2, kind: String, shadow: bool, extra := 0) -> void:
		if kind in ["water", "swamp", "lava"]:
			var color:Color = Ink.WATER[kind]
			c.draw_rect(Rect2(at - Vector2(9, 6), Vector2(18, 13)), color)
			c.draw_rect(Rect2(at - Vector2(9, 6), Vector2(18, 2)), color.lightened(0.48))
			return
		if shadow:
			c.draw_circle(at, 14, Color("09111cde"), true, -1, true)
		var g_col := MAP_GOLD if shadow else B.Gold
		var a_col := MAP_AQUA if shadow else B.Aqua
		var p_col := MAP_PINK if shadow else B.Pink
		match kind:
			"event":Cast.item(c,at,"signal",1.68)
			"hunt":Cast.item(c,at,"blade",1.70)
			"vendor":Cast.item(c,at,"coin",1.65)
			"air","antitoxin","cinder","pearls":Cast.item(c,at,kind,1.85)
			"actor":
				Ink.stamp(c,at,"actor",2)
			"chest":
				Ink.stamp(c,at,"chest",2)
			"gate", "site":
				var col := g_col if kind == "gate" else a_col
				c.draw_colored_polygon(PackedVector2Array([at + Vector2(-11,-3),at + Vector2(0,-10),at + Vector2(11,-3)]),col)
				c.draw_rect(Rect2(at + Vector2(-9, 6),Vector2(18,3)),col)
				for dx in [-7, 0, 7]:
					c.draw_rect(Rect2(at + Vector2(dx-1, -2),Vector2(3,8)),col)
			"stele", "stele_lit":
				var col := (Color("6effc5") if shadow else B.Aqua) if kind == "stele_lit" else (Color("86dcff") if shadow else Color("2b637e"))
				var pts := PackedVector2Array([at + Vector2(0, -11), at + Vector2(8, -1), at + Vector2(5, 9), at + Vector2(-5, 9), at + Vector2(-8, -1)])
				c.draw_colored_polygon(pts, col)
				c.draw_circle(at + Vector2(0, -1), 3.2, Color("fff4cf") if kind == "stele_lit" else MAP_INK)
				if kind == "stele_lit":
					c.draw_arc(at, 11.5, 0, TAU, 24, Color(col, 0.55), 1.5, true)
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
			"looted":
				var col := Color("9ab0c4") if shadow else MUTE
				c.draw_rect(Rect2(at - Vector2(9, 0), Vector2(18, 8)), col)
				c.draw_rect(Rect2(at - Vector2(9, 10), Vector2(18, 5)), col)
				c.draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 6)), MAP_INK)
				c.draw_polyline(PackedVector2Array([at+Vector2(0,3),at+Vector2(5,8),at+Vector2(12,-3)]), a_col, 3)
			_:
				var col := p_col if kind == "lost" else (g_col if kind == "core" else a_col)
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
				detail = "%s × %d\n%.2f kg" % [Game.item_name(id), amount,
					Game.unit_weight(id) * amount]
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
				Dial.shadow(self, area.get_center(), Vector2(352, 81), Color("d492382c"))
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
		UI.swatch(root, UI.RECT, Color("160e079b"))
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
			header_sub+="    ·    "+where.title+"   %d m"%Game.depth_meters(int(where.y))
		else:header_sub+="    ·    专列待返航"
	B.label(root, header_sub, Rect2(390, 53, 690, 51), 22, B.Fog)
	var info := UI.layer(root, Rect2(997, 144, 323, 529))
	var tile: Vector2i = d.tile_at(d.actor)
	var zone := Habitat.zone_at(tile.x, tile.y, int(Game.cave_seed()), int(Game.s.get("climate", 0)))
	var habitat: String = Habitat.NAMES[zone] if d.depth > 0 else "地表井口"
	var modern := Strata.Inlays.enabled(Game.s) and not Habitat.layers(d.cave.seed_id).is_empty()
	B.label(info, habitat, Rect2(0, 0, 215 if modern else 315, 49), 29)
	B.label(info, _coordinate(tile.x, d.depth), Rect2(0, 51, 307, 42), 22, B.Aqua)
	var atlas: bool = Game.s.world.has("atlas")
	var tail := 323 if modern else 290
	var row_y := 292 if modern else (102 if atlas else 119)
	var row_step := 38 if modern else (44 if atlas else 52)
	var count := "%d / %d" % [survey.opened, survey.rooms]
	B.label(info, "已开箱的遗迹", Rect2(0, row_y, 204, 43), 21, B.Fog)
	B.label(info, count, Rect2(tail - 100, row_y - 3, 100, 46), 25, B.Gold, UI.RIGHT)
	UI.tip(UI.layer(info, Rect2(0, row_y - 3, tail, row_step)), "已开启的宝箱数与已发现的遗迹数")
	row_y += row_step
	if atlas:
		var lit_count := preload("res://game/world/hearth.gd").score(Game.s.world)
		B.label(info, "本区炉火", Rect2(0, row_y, 204, 42), 21, B.Fog)
		B.label(info, "%d / 32" % lit_count, Rect2(tail - 120, row_y - 3, 120, 46), 24, B.Gold if lit_count > 0 else B.White, UI.RIGHT)
		var hearth_tip := "本区已复燃的遗灶数量。开箱后靠近按 Y 可点火复燃。"
		if int(Game.s.world.get("district", 0)) > 0:
			var trail_info: Dictionary = preload("res://game/field/district_sites.gd").report(Game.s.world)
			hearth_tip += "\n回响碑共鸣：%d / 4  ·  %s" % [int(trail_info.cleared), str(trail_info.hint)]
		UI.tip(UI.layer(info, Rect2(0, row_y - 3, tail, row_step)), hearth_tip)
		row_y += row_step
	var condition := "已开启" if Game.s.boss_dead else "%d / 3" % int(Game.s.clues)
	B.label(info, "古门情报", Rect2(0, row_y, 204, 42), 21, B.Fog)
	B.label(info, condition, Rect2(tail - 124, row_y - 3, 124, 46), 25, B.White, UI.RIGHT)
	var signal_tip := "招待食客取得情报，集齐三条后可钻开古门。"
	if int(Game.s.clues) > 0:
		signal_tip += "\n" + _coordinate(d.cave.gate.x, d.cave.gate.y)
	UI.tip(UI.layer(info, Rect2(0, row_y - 3, tail, row_step)), signal_tip)
	row_y += row_step
	if not survey.losses.is_empty() or not Cores.enabled(Game.s):
		B.label(info, "回收信标", Rect2(0, row_y, 200, 44), 21, B.Fog)
		B.label(info, str(survey.losses.size()), Rect2(tail - 105, row_y - 3, 105, 47), 25,
				B.Pink if not survey.losses.is_empty() else B.White, UI.RIGHT)
	if not survey.losses.is_empty():
		var where: Vector2i = survey.losses.front()
		B.label(info, _coordinate(where.x, where.y), Rect2(0, row_y + 42, 300, 34), 18, B.Pink)
		UI.tip(UI.layer(info, Rect2(0, row_y - 2, tail, 82)), "接近信标后按 E 取回遗失物资。")
	elif Cores.enabled(Game.s):
		var band:=clampi(tile.y/Cores.WIDTH,0,Cores.END)
		var banked:Dictionary=Game.s.world.atlas.get("cores",{})
		var fresh:Dictionary=Game.s.world.get("core_bag",{})
		var held:=fresh.has(str(band))
		var found:=banked.has(str(band))
		var offset:=absi(tile.x-Game.s.site_x)
		var target:=Cores.span(band)
		var status:="◆" if found else "◇" if held else "↔ %d m"%target
		if not held and not found and tile.y<5:status="↓ %d m"%Game.depth_meters(5)
		B.label(info,L10n.t("岩芯")+"  ×%d"%banked.size(),Rect2(0,row_y+1,150,40),20,B.Fog)
		var band_lo:=Game.depth_meters(maxi(5,band*Cores.WIDTH))
		var band_hi:=Game.depth_meters(mini(Cores.MAX_DEPTH,band*Cores.WIDTH+Cores.WIDTH-1))
		B.label(info,"%d–%d m   "%[band_lo,band_hi]+status,Rect2(107,row_y,216,42),19,
			B.Aqua if held or found else B.Gold if tile.y>=5 and offset>=target else B.White,UI.RIGHT)
		var details:="▤  %d m   ·   ↔ %d m\n"%[Game.depth_meters(tile.y),offset]+L10n.t("每 %d 米一层，每层只取一次。离井横钻岩壁，存活返航后提炼。")%Game.depth_meters(Cores.WIDTH)
		if not held and not found:details+="\n"+L10n.t("岩芯 · %d 米层，离井 %d 米横钻")%[band_lo,target]
		if held:details+="\n"+L10n.t("岩芯入钻 · 返航提炼")
		UI.tip(UI.layer(info,Rect2(0,row_y,tail,42)),details)
	if modern:
		var stored:Dictionary=Game.s.world.atlas.get("assays",{})
		var fresh:Dictionary=Game.s.world.get("field_samples",{})
		var deepest:=0
		for row in stored.values():deepest=maxi(deepest,row[1])
		var samples:=B.label(info,"矿样",Rect2(0,493,142,38),20,B.Fog)
		var progress:="×%d"%stored.size()
		if not fresh.is_empty():progress+="  +%d"%fresh.size()
		if deepest>0:progress+="   ·   %d m"%Game.depth_meters(deepest)
		B.label(info,progress,Rect2(140,493,183,38),20,B.Aqua,UI.RIGHT)
		samples.mouse_filter=Control.MOUSE_FILTER_STOP
		UI.tip(samples,"离井横向至少五格，手钻闪光矿脉，带矿返航。每种生境取样一次，含一份指定深度矿样可省材料。")
	var marks := Symbols.new()
	if modern:
		var strip := Strata.new()
		strip.name = "InlayTrail"
		strip.setup(d,tile,zone)
		UI.place(root,strip,Rect2(358,693,624,70),Control.MOUSE_FILTER_STOP)
		var note := InlayNote.new()
		note.name = "InlayHint"
		note.strip = strip
		note.habitat = zone if d.depth > 0 else -1
		strip.preview.connect(note.queue_redraw)
		UI.place(info,note,Rect2(0,99,323,190),Control.MOUSE_FILTER_STOP)
		marks.visible = false
		UI.place(info,marks,Rect2(0,103,316,188))
		var flip := func():
			marks.visible = not marks.visible
			note.visible = not marks.visible
			strip.visible = note.visible
		B.key(info,Rect2(215,0,108,49),flip,"图例  ·  地层镶片",func(btn):
			var text := "图例" if note.visible else "地层镶片"
			B.text(btn,Vector2(0,32),text,20,B.Gold if btn.is_hovered() else B.Aqua,105,UI.RIGHT)
		).name = "MapLegend"
	else:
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
	var primary := "最深 %d m" % Game.depth_meters(int(d.deepest))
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
		if not Game.s.world.get("core_bag",{}).is_empty():
			var stock:={}
			for band in Game.s.world.core_bag:
				var goods:=Cores.yield_for(int(band))
				for id in goods:stock[id]=int(stock.get(id,0))+goods[id]
			detail=L10n.t("岩芯提炼")
			for id in stock:detail+="   "+Game.item_name(id)+" +"+str(stock[id])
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


static func _case(root: Control, dims: Vector2, icon: String, name_text: String, accent := Color("b06012")) -> Housing:
	var shell := Housing.new()
	shell.accent = accent
	UI.place(root, shell, Rect2(((UI.RECT.size - dims) * 0.5).round(), dims))
	UI.icon(shell, icon, Vector2(48, 44), 3.0)
	UI.label(shell, name_text, Rect2(83, 14, 230, 56), 26, B.White)
	return shell


static func _nav(shell: Control, d, next: String) -> void:
	var w := shell.size.x
	var alt := UI.button(shell, "", Rect2(w - 144, 17, 62, 52), d.toggle_card.bind(next), "quiet")
	UI.icon(alt, next, Vector2(31, 26), 2.8)
	UI.tip(alt, "M 洞穴图" if next == "map" else "B 背包")
	var close := UI.button(shell, "×", Rect2(w - 74, 12, 59, 61), d.show_card.bind(""), "quiet", 34)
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
		var paint := B.Gold if i == 0 else B.Aqua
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
		UI.label(shell, "背包空空", Rect2(290, height * 0.5 + 52, 530, 34), 20, B.Fog, UI.CENTER)
		return
	for header in [["物资", 306], ["数量", 452], ["重量", 548], ["体积", 672]]:
		UI.label(shell, header[0], Rect2(header[1], 92, 86, 32), 17, B.Fog)
	for i in items.size():
		var id: String = items[i]
		var count := Game.count(id, true)
		var y := 130 + 43 * i
		UI.swatch(shell, Rect2(296, y - 2, 519, 1), ETCH)
		UI.icon(shell, id, Vector2(321, y + 19), 2.5)
		UI.label(shell, Game.item_name(id), Rect2(350, y, 101, 39), 19, B.White)
		UI.label(shell, "×%d" % count, Rect2(451, y, 75, 39), 19, B.Gold)
		UI.label(shell, "%s 千克" % str(Game.unit_weight(id) * count), Rect2(546, y, 120, 39), 17, UI.DIM)
		UI.label(shell, "%d 格" % (Game.unit_volume(id) * count), Rect2(673, y, 71, 39), 17, UI.DIM)
		var info := UI.layer(shell, Rect2(294, y, 457, 41))
		UI.tip(info, Game.item_tip(id))
		var drop := UI.button(shell, "－", Rect2(761, y, 55, 40), d.drop_one.bind(id), "quiet", 24)
		UI.tip(drop, "放下 1 份%s   ·   E 重新拾取" % Game.item_name(id))


static func _coordinate(x: int, y: int) -> String:
	var bearing := "原点" if x == 0 else (("西 %d" if x < 0 else "东 %d") % absi(x))
	return "%s   ·   地下 %d 米" % [bearing, Game.depth_meters(maxi(0, y))]

class Pocket:
	## The inset follows the player's sub-tile position. A one-tile apron
	## around the glass avoids snapping the terrain when the player moves.
	const PITCH:=7
	var ink:=Ink.new()
	var pins:Array[Dictionary]=[]
	var _checked:=-1.0

	func _route(c:CanvasItem,d,frame:Rect2i,zero:Vector2,clip:Rect2)->void:
		var a:Vector2=d.rope.anchor
		for b:Vector2 in d.rope.bends+[d.actor]:
			var start:Vector2=(a/d.TILE)*PITCH+zero
			var finish:Vector2=(b/d.TILE)*PITCH+zero
			if Rect2(start,Vector2.ZERO).expand(finish).grow(1).intersects(clip):
				var n:=maxi(1,ceili(start.distance_to(finish)/3.))
				var previous:=start
				for i in range(1,n+1):
					var next:=start.lerp(finish,float(i)/n)
					var cell:=Vector2i((((previous+next)*.5-zero)/PITCH).floor())
					if frame.has_point(cell) and ink.known(cell) and clip.has_point(previous) and clip.has_point(next):
						c.draw_line(previous,next,MAP_INK,3.6,true)
						c.draw_line(previous,next,MAP_AQUA,1.65,true)
					previous=next
			a=b

	func draw(c:CanvasItem,d,box:Rect2)->void:
		var field=d.cave
		if d.seen.size()!=field.width*(field.depth+1):return
		var clip:=box.grow(-3)
		var at:Vector2=d.actor/d.TILE
		var half:=clip.size/(2*PITCH)
		var camera:=at.clamp(Vector2(-field.half_width, -5)+half, Vector2(field.half_width+1,field.depth+1)-half)
		var ship:=Legend.berth(d)
		var story:bool=Game.s.mode=="story"
		if story and ship.y==0 and at.y<2.:
			# If the two berths fit on one glass, frame both while on the
			# surface. Ease back to the player during the first two metres.
			var delta:float=ship.x+.5-at.x
			if absf(delta)<2.*half.x-6.:
				camera.x+=signf(delta)*maxf(0.,absf(delta)-half.x+2.5)*(1.-smoothstep(0.,2.,at.y))
		var zero:Vector2=(clip.get_center()-camera*PITCH).round()
		var near:=Vector2i((camera-half).floor())-Vector2i.ONE
		var far:=Vector2i((camera+half).ceil())+Vector2i.ONE
		var frame:=Rect2i(near,far-near).intersection(Rect2i(-field.half_width,0,field.width,field.depth+1))
		var origin:=zero+Vector2(frame.position)*PITCH
		var refreshed:=ink.nearby(d,frame,PITCH)
		if refreshed or d.elapsed-_checked>.3:
			pins=Legend.read(d,ink.cells(),frame).pins
			_checked=d.elapsed
		# Quiet registration marks on the dark uncharted area.
		for y in range(frame.position.y,frame.end.y):
			if posmod(y,4):continue
			for x in range(frame.position.x,frame.end.x):
				if posmod(x,4):continue
				var mark:=zero+Vector2(x,y)*PITCH
				if clip.grow(-2).has_point(mark):
					c.draw_rect(Rect2(mark-Vector2(1,0),Vector2(3,1)),Color("9ac5d430"))
					c.draw_rect(Rect2(mark-Vector2(0,1),Vector2(1,3)),Color("9ac5d430"))
		Ink.skyline(c,clip,zero.y)
		ink.window(c,origin,clip)
		_route(c,d,frame,zero,clip.grow(-2))
		var home:Vector2=zero+(d.rope.anchor/d.TILE)*PITCH
		var pilot:Vector2=(zero+at*PITCH).round()
		pilot=pilot.clamp(clip.position+Vector2(11,11),clip.end-Vector2(11,11))
		if story and ship.y==0:
			var hull:=Vector2(zero.x+(ship.x+.5)*PITCH,home.y-16.)
			if clip.grow(-12).has_point(hull):Cast.item(c,hull,"ship",2.0)
		if story and home.y>=clip.position.y+22 and home.x>=clip.position.x+13 and home.x<=clip.end.x-3:
			var raised:=maxf(0.,1.-at.y)*4.
			Ink.stamp(c,home-Vector2(5,6+raised),"winch")
		elif not story and home.y>=clip.position.y+22 and home.x>=clip.position.x+13 and home.x<=clip.end.x-13:
			Cast.item(c,home-Vector2(0,16),"ship",2.15)
		elif home.y<clip.position.y+22:
			# Index the heading back to the winch even when the ship is off screen.
			var axis:=clampf(home.x,clip.position.x+5,clip.end.x-5)
			var edge:=Vector2(axis,clip.position.y+3)
			c.draw_polyline(PackedVector2Array([edge+Vector2(-4,4),edge,edge+Vector2(4,4)]),MAP_INK,4,true)
			c.draw_polyline(PackedVector2Array([edge+Vector2(-4,4),edge,edge+Vector2(4,4)]),MAP_AQUA,2,true)
		for pin in pins:
			var p:Vector2=(zero+(Vector2(pin.p)+Vector2(.5,.5))*PITCH).round()
			if not clip.grow(-6).has_point(p):continue
			if p.distance_squared_to(pilot)<115.:continue
			Pins.small(c,p,pin.kind)
		if at.y>1.:
			var pulse:=.5+.5*sin(4.*d.elapsed) if Game.settings.motion else .5
			var ring:=Color("ffe890")
			ring.a=.70-.47*pulse
			c.draw_arc(pilot,9.5+2*pulse,.4,2.75,14,ring,1.35,true)
			c.draw_arc(pilot,9.5+2*pulse,PI+.4,PI+2.75,14,ring,1.35,true)
		Ink.stamp(c,pilot,"actor")
