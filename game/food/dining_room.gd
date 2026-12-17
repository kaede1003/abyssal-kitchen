extends Node2D
## Surface and dinner use the same landscape, hull, pad, guests and ship clock.
## Local origin is the top-left of the cutaway, in the ship's double density.
const Cast = preload("res://game/art/cast.gd")
const Vista = preload("res://game/art/vista.gd")
const Hulls = preload("res://game/art/hulls.gd")
const Interior = preload("res://game/food/interior.gd")
const Shift = preload("res://game/food/shift.gd")
const GOLD := Color("ffb04d")
const MINT := Color("6ee6c2")
const HOT := Color("ff6744")
const INK := Color("130f21")
const ZOOM := 2.25
const GROUND := 570
const DOCK_TIME := 1.45

var shift: Shift
var decor: Interior
var t := 0.0
var last_draw := -1.0
var elapsed := 0.0
var closing_time := 0.0
var security := 0.0
var focus_index := -1
var departures: Array[Dictionary] = []


func _init(model: Shift) -> void:
	shift = model
	shift.departing.connect(_depart)
	decor = Interior.new(Hulls.selected(), shift.d.slots.size(), shift.level("stove"), shift.level("cook") > 0)
	scale = Vector2(ZOOM, ZOOM)
	# Keep both landing feet in frame. The wider apron unfolds to port.
	var framed := shift.level("hangar") > 0 or int(Game.s.get("climate", 0)) > 0
	var center: int = [849, 825, 838, 851, 831][decor.hull] if framed else 760
	position = (Vector2(center, GROUND) - decor.pivot * ZOOM).round()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t = float(shift.d.clock)
	if shift.d.stage != "prep":
		elapsed = DOCK_TIME - (float(shift.d.next) if shift.d.index == 0 else 0.0)


func docking_delay() -> float:
	if shift.level("hangar") > 0 and Game.settings.motion:
		return maxf(0.0, DOCK_TIME - elapsed)
	return 0.0


func _depart(kind: String) -> void:
	# The seat is now free. The walk down the stairs is only an animation.
	departures.append({"kind": kind, "start": t})


func animate(dt: float) -> void:
	t += dt
	elapsed += dt
	if shift.d.stage == "report":
		closing_time += dt
	while not departures.is_empty() and t - departures.front().start > 3.2:
		departures.pop_front()
	if shift.level("guard") > 0:
		var target := 0.0
		for guest in shift.d.slots:
			if guest.get("saved", false) and guest.get("state") == "wait":
				target = 1.0
		security = move_toward(security, target, 1.25 * dt)
	if t - last_draw >= 0.033:
		last_draw = t
		queue_redraw()


func seat(i: int) -> Vector2:
	return position + Vector2(decor.seat(i), decor.table_y) * ZOOM


func hit_area(i: int) -> Rect2:
	# Adjacent buttons meet at the exact midpoint. The orchard's central
	# galley, in particular, must not trigger either neighbouring order.
	var at := seat(i)
	var left := maxf(at.x - 61, position.x)
	var right := minf(at.x + 61, position.x + decor.area.size.x * ZOOM)
	if i > 0:
		left = maxf(left, (seat(i - 1).x + at.x) * .5)
	if i + 1 < decor.amount:
		right = minf(right, (seat(i + 1).x + at.x) * .5)
	# Cover the meal icon as well as the guest's face and the numbered stool.
	var top := position.y + minf(-1, decor.order_y - 14) * ZOOM
	return Rect2(roundf(left), roundf(top), roundf(right) - roundf(left), roundf(at.y + 14) - roundf(top))


func _rect(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(roundf(x), roundf(y), roundf(w), roundf(h)), color)


func _light(x: float, y: float, rw: float, rh: float, color: Color, energy: float) -> void:
	draw_texture_rect(decor.halo, Rect2(roundf(x - rw), roundf(y - rh), rw * 2, rh * 2), false, Color(color, energy))


func _spark(x: float, y: float, color: Color, radius: int) -> void:
	_rect(x - radius, y, radius * 2 + 1, 1, color)
	_rect(x, y - radius, 1, radius * 2 + 1, color)
	_rect(x, y, 1, 1, Color.WHITE)


func _steam(x: int, y: int, count: int) -> void:
	if not Game.settings.motion:
		return
	for i in range(count):
		var u := fposmod(t * 0.7 + float(i) / count, 1.0)
		var dx := 2 * sin(9 * u + i) + (i % 3 - 1) * 3
		var width := 1 + roundi(u * 2)
		_rect(x + dx, y - 18 * u, width, width + 1, Color("ffefd4", 0.66 * (1 - u)))


func _crew() -> void:
	var busy := shift.active("cook") >= 0
	if shift.level("cook") > 0:
		Cast.guest(self, Vector2(decor.cook_x, decor.floor_y - 1), t, "cook", decor.direction, "cook" if busy else "idle", 1.5)
		if busy:
			_steam(decor.tray_x, decor.deck - 9, 5)
	var cooking: bool = shift.active("chef") >= 0 or shift.d.stage == "prep"
	var x := decor.fire_x
	var y := decor.deck
	if cooking:
		for i in range(5):
			var h := 6 + roundi(3 * sin(t * 15.0 + i * 7.0))
			_rect(x - 7 + i * 3, y - h, 2, h, HOT)
			_rect(x - 6 + i * 3, y + 2 - h, 1, h, GOLD)
		_light(x, y - 4, 24, 20, HOT, 0.57)
		_steam(x - 1, y - 11, 9)
	var chef := Vector2(decor.chef_x, decor.floor_y)
	Cast.chef(self, chef, t, decor.direction, "cook" if cooking else "idle", "none", 1.65)


func _step_height(x: float, traveller: bool) -> float:
	if not traveller and x < 0:
		return lerpf(decor.area.size.y, decor.pivot.y, clampf(-x / decor.ramp_width, 0.0, 1.0))
	return decor.area.size.y


func _waiting_x() -> float:
	return -decor.ramp_width - 39.0


func _moving(i: int, guest: Dictionary, outside: bool) -> void:
	var arriving: bool = guest.state == "arrive"
	var duration := float(guest.duration) if arriving else Shift.LEAVING
	var u := clampf(float(guest.time) / duration, 0.0, 1.0)
	var alien := Shift.TRAVELLERS.has(guest.kind)
	var dest := decor.seat(i)
	var entry := decor.pad.x + 14.0 if alien else _waiting_x()
	var x := lerpf(entry, dest, u) if arriving else lerpf(dest, 0, u)
	if (x < 0) != outside:
		return
	var y := lerpf(_step_height(x, alien), decor.floor_y, smoothstep(0, minf(dest, 30), x))
	Cast.guest(self, Vector2(x, y).round(), t + i, guest.kind, 1 if arriving else -1, "walk", decor.guest_size)


func _seated(i: int, guest: Dictionary) -> void:
	var x := decor.seat(i)
	var action := "sit"
	match guest.state:
		"eat": action = "eat"
		"mad": action = "mad"
	Cast.guest(self, Vector2(x, decor.floor_y), t + i * 2.13, guest.kind, 1 if x < decor.chef_x else -1, action, decor.guest_size)
	if guest.state == "mad":
		_light(x, decor.deck - 20, 22, 18, HOT, 0.36)
		for j in range(4):
			_rect(x + sin(t * 12 + j * 2.3) * 8, decor.order_y + 4 - j * 3, 2, 2, HOT)
	elif guest.state == "wait":
		var tint := MINT if shift.d.ticket == i else HOT if Shift.time_left(guest) < 5 else GOLD
		var y := decor.order_y + roundi(sin(t * 2.6 + i))
		if focus_index == i:
			y = maxi(11, y - 2)
			_light(x, y, 24, 24, tint, 0.7)
			_spark(x - 12, y - 6, Color.WHITE, 1)
			_spark(x + 12, y + 6, Color.WHITE, 1)
		draw_circle(Vector2(x,y), 11.5, Color("170f24ce"), true, -1, true)
		draw_arc(Vector2(x,y),11.3,PI*.32,PI*.68,9,tint,1.3,true)
		Cast.item(self, Vector2(x, y), guest.dish, 1.5)
		if shift.d.tea_time > 0:
			Cast.item(self, Vector2(x + 10, y + 11 - shift.d.tea_time * 7), "heart", 1.0)
	elif guest.state == "eat":
		_light(x, decor.order_y, 16, 14, GOLD, 0.5)
		if guest.time < 0.7:
			for j in range(5):
				var a := j * TAU / 5.0
				var r := 5.0 + float(guest.time) * 11.0
				_spark(x + cos(a) * r, decor.order_y + sin(a) * r, GOLD, 1)


func _speaker(i: int) -> String:
	if shift.d.report.clue > 0 and i == floori((shift.d.slots.size() - 1) * 0.5):
		return shift.d.informant
	if shift.d.report.market and i == shift.d.slots.size() - 1 and shift.d.informant != "merchant":
		return "merchant"
	return ""


func _closing_time() -> void:
	for i in range(shift.d.slots.size()):
		var visitor := _speaker(i)
		if visitor.is_empty():
			continue
		var x := decor.seat(i)
		Cast.guest(self, Vector2(x, decor.floor_y), t, visitor, 1 if x < decor.chef_x else -1, "sit", decor.guest_size)
		var symbol := "coin" if visitor == "merchant" and shift.d.informant != "merchant" else "signal"
		_light(x, decor.order_y, 16, 16, GOLD if symbol == "coin" else MINT, 0.55)
		Cast.item(self, Vector2(x, decor.order_y + roundi(sin(t * 2))), symbol, 1.5)


func _plates() -> void:
	for i in range(shift.d.slots.size()):
		var x := decor.seat(i)
		var guest: Dictionary = shift.d.slots[i]
		var state: String = guest.get("state", "")
		if shift.d.stage == "prep":
			if i == floori(shift.d.slots.size() * 0.5):
				_plate(x, decor.deck - 3, shift.d.special)
			else:
				_cup(x, decor.deck)
		elif shift.d.stage == "report":
			if _speaker(i) != "":
				_cup(x + 6, decor.deck)
		elif state == "eat":
			_plate(x + 4, decor.deck, guest.dish)
		elif state == "fly":
			var u := clampf(float(guest.time) / Shift.FLIGHT, 0.0, 1.0)
			var h := 30.0 * sin(u * PI)
			var draw_x := lerpf(decor.tray_x if guest.lane == "cook" else decor.fire_x, x + 4, u)
			var y := lerpf(decor.deck - 7, decor.deck, u) - h
			_light(draw_x, y, 17, 16, GOLD, 0.8)
			_plate(roundi(draw_x), roundi(y), guest.dish, true)
			for j in range(3):
				_spark(draw_x + signf(decor.chef_x - x) * (11 + 4 * j), y + sin(t * 12 + j) * 4, GOLD, 1)
		elif state in ["wait", "cook"]:
			_cup(x - 5, decor.deck)


func _cup(x: int, y: int) -> void:
	_rect(x - 4, y - 5, 8, 8, INK)
	_rect(x - 3, y - 4, 6, 6, Color("59bdb6"))
	_rect(x - 2, y - 4, 2, 5, Color("9ee2ca"))
	_rect(x - 3, y - 4, 6, 1, Color("994e38"))
	_steam(x, y - 5, 3)


func _plate(x: int, y: int, id: String, flying := false) -> void:
	_rect(x - 10, y + 4, 20, 3, INK)
	_rect(x - 9, y + 5, 18, 1, Color("fff3bc"))
	Cast.item(self, Vector2(x, y - 1), id, 1.5)
	if not flying:
		_steam(x - 1, y - 8, 5)


func _cabin(area: Rect2) -> void:
	Interior.chairs(self, area, decor.hull, decor.amount)
	if shift.d.stage == "report":
		_closing_time()
	for i in decor.amount:
		var guest: Dictionary = shift.d.slots[i]
		if guest.get("state") in ["arrive", "leave"]:
			_moving(i, guest, false)
	_crew()
	for i in decor.amount:
		var guest: Dictionary = shift.d.slots[i]
		if not guest.is_empty() and not guest.state in ["arrive", "leave"]:
			_seated(i, guest)
	Hulls.counter(self, decor.hull, area)
	Interior.settings(self, area, decor.hull, decor.amount, decor.stove, shift.d.stage == "service")
	_plates()


func _dock() -> void:
	if shift.level("hangar") == 0:
		return
	var flight := 0.0
	if Game.settings.motion:
		if shift.d.stage == "report":
			flight = smoothstep(1.2, 4.0, closing_time)
		else:
			flight = 1.0 - smoothstep(0.0, DOCK_TIME, elapsed)
	var center := decor.pad - Vector2(199.0 * flight * flight, 112.0 * flight)
	_light(decor.pad.x, decor.pad.y + 14, 45, 8, MINT, 0.4)
	if flight < 1.0:
		var variant := 1 if decor.hull == 1 else 0 if decor.hull == 4 else int(Game.s.day) % 2
		Vista.shuttle(self, center.round(), t, 1, minf(1.0, flight * 4), 2.0, variant)


func _ramp() -> void:
	# Passengers leave via the pad. Locals descend the stairs to the surface.
	for actor in departures:
		var alien := Shift.TRAVELLERS.has(actor.kind)
		var age := t - float(actor.start)
		if alien and age > 1.05:
			continue
		if shift.d.stage == "report" and actor.kind in ["merchant", shift.d.informant]:
			continue
		var x := (decor.pad.x + 14.0 if alien else _waiting_x()) * age
		Cast.guest(self, Vector2(x, _step_height(x, alien)).round(), t, actor.kind, -1, "walk", 1.5)
	# Advance the line only when a local (not a visitor) starts climbing.
	var step := 0.0
	var last := int(shift.d.index) - 1
	if last >= 0 and not Shift.TRAVELLERS.has(shift.d.queue[last].kind):
		step = smoothstep(Shift.ARRIVAL_GAP - 0.64, Shift.ARRIVAL_GAP, shift.d.next)
	var outside := 0
	for j in range(int(shift.d.index), shift.d.queue.size()):
		var kind: String = shift.d.queue[j].kind
		if Shift.TRAVELLERS.has(kind):
			continue
		var x := _waiting_x() - 31 * outside - roundi(31 * step)
		_rect(x - 10, decor.pivot.y - 1, 21, 3, Color("140e2699"))
		Cast.guest(self, Vector2(x, decor.pivot.y), t + j, kind, 1, "walk" if step > 0 else "idle", 1.5)
		outside += 1
		if outside == 3:
			break
	if shift.level("guard") > 0:
		var x := lerpf(-decor.ramp_width - 4, -10, security)
		var action := "walk" if security > 0 and security < 1 else "idle"
		Cast.guest(self, Vector2(x, _step_height(x, false)).round(), t, "guard", 1 if security > 0 else -1, action, 1.5)
	for i in range(shift.d.slots.size()):
		var guest: Dictionary = shift.d.slots[i]
		if guest.get("state") == "arrive":
			_moving(i, guest, true)


func _draw() -> void:
	# Keep the same planet, horizon and pan used by the surface screen.
	draw_set_transform((Vector2(0, GROUND - 618) - position) / ZOOM, 0.0, Vector2.ONE * 3.0 / ZOOM)
	Vista.land(self, t if Game.settings.motion else 0.0, Game.s.biome, Game.s.site_x * 20.0, 1.0, Game.s.seed_id)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	Vista.venue(self, decor.pivot, t if Game.settings.motion else 0.0, shift.level("hangar"), shift.level("stove"), _cabin)
	_dock()
	_ramp()
