extends Node2D
## Surface and dinner use the same landscape, hull, pad, guests and ship clock.
## Local origin is the top-left of the cutaway, in the ship's double density.
const Cast = preload("res://game/art/cast.gd")
const Vista = preload("res://game/art/vista.gd")
const Hulls = preload("res://game/art/hulls.gd")
const Interior = preload("res://game/food/interior.gd")
const Motion = preload("res://game/food/service_motion.gd")
const Shift = preload("res://game/food/shift.gd")
const Shuttle = preload("res://game/food/shuttle.gd")
const Post = preload("res://game/food/convoy_post.gd")
const BentoArt = preload("res://game/food/bento_art.gd")
const WildTray = preload("res://game/food/wild_tray.gd")
const CRAFT = preload("res://game/art/vista/spacecraft.png")
const CRISP_SHADER = preload("res://game/art/pixel_crisp.gdshader")
const GOLD := Color("ffb04d")
const MINT := Color("6ee6c2")
const HOT := Color("ff6744")
const INK := Color("130f21")
const ZOOM := 2.25
const GROUND := 570
const DOCK_TIME := 1.45
const DOOR_OFFSET := Vector2(-3, -4)
const BOARDING_END := 34.0

var shift: Shift
var decor: Interior
var t := 0.0
var motion := Motion.new()
var view: Dictionary
var gestures := 0.0
var _fraction := 0.0
var _guard_goal := 0.0
var _draw_time: float:
	get: return t + _fraction
var _draw_gestures: float:
	get: return gestures + _fraction / sqrt(float(shift.d.speed)) if shift.d.stage == "service" else gestures + _fraction
var scenery: Node2D
var last_sky := -1.0
var elapsed := 0.0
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
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Scenery is in native art pixels. Keep its command list while the
	# cast and foreground continue to articulate every rendered frame.
	scenery = Node2D.new()
	scenery.show_behind_parent = true
	scenery.draw.connect(_sky)
	add_child(scenery)
	var mat := ShaderMaterial.new()
	mat.shader = CRISP_SHADER
	scenery.material = mat
	var stage := ShaderMaterial.new()
	stage.shader = CRISP_SHADER
	stage.set_shader_parameter("guest_atlas", Cast.Guests.Layout.DINERS_SIZE)
	stage.set_shader_parameter("chef_atlas", Cast.Robot.Atlas.SIZE)
	material = stage
	t = float(shift.d.clock)
	gestures = t
	view = shift.d
	if shift.d.stage != "prep":
		elapsed = DOCK_TIME - (float(shift.d.next) if shift.d.index == 0 else 0.0)


func docking_delay() -> float:
	if shift.d.shuttle.total > 0 and Game.settings.motion:
		return maxf(0.0, DOCK_TIME - elapsed)
	return 0.0


func _depart(kind: String) -> void:
	# Only local walk-offs use a cosmetic timer. The launch is saved in shift.d.
	var at := t
	if not motion.samples.is_empty():
		at = motion.start + (shift.d.clock - motion.clock)
	departures.append({"kind": kind, "start": at})


func advance_story(duration: float) -> void:
	motion.begin(shift.d, t)
	shift.advance(duration, motion.remember)


func animate(dt: float) -> void:
	t += dt
	# In fast service the queue moves faster, but the chef's stirring and
	# the guests' blinks stay legible instead of playing at triple tempo.
	gestures += dt / sqrt(float(shift.d.speed)) if shift.d.stage == "service" else dt
	elapsed += dt
	while not departures.is_empty() and t - departures.front().start > 3.2:
		departures.pop_front()
	if shift.level("guard") > 0:
		var target := 0.0
		for guest in shift.d.slots:
			var st := str(guest.get("state", ""))
			if st == "brawl" or (guest.get("saved", false) and st == "wait"):
				target = 1.0
		_guard_goal = target
		security = move_toward(security, target, 1.8 * dt)
	if gestures-last_sky>=(1.0/30.0 if Game.settings.motion else .5)-1e-6:
		last_sky = gestures
		scenery.queue_redraw()
	queue_redraw()


# DEV_REPLAY_BEGIN
# Never advance service, arrivals, sound or saves from a partial replay
# tick. This offset is read only when drawing. A frame with no committed
# ticks must still redraw moving figures, and pausing retains the offset.
func present_replay(seconds: float) -> void:
	var rate := float(shift.d.speed) if shift.d.stage == "service" else 1.0
	_fraction = seconds * rate
	queue_redraw()
# DEV_REPLAY_END


func pose() -> Dictionary:
	return motion.frame(shift.d, t, _fraction)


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
		var u := fposmod(_draw_time * 0.7 + float(i) / count, 1.0)
		var dx := 2.4 * sin(9.0 * u + i) + (i % 3 - 1) * 3.0
		var r := 1.0 + u * 2.1
		var p := Vector2(x + dx, y - 19.0 * u)
		draw_circle(p, r, Color("ffefd4", 0.42 * (1.0 - u)))
		draw_circle(p - Vector2(0.4, 0.4), r * 0.55, Color("ffffff", 0.36 * (1.0 - u)))


func _crew() -> void:
	var busy := false
	var cooking: bool = view.stage == "prep"
	for guest in view.slots:
		if guest.get("state") == "cook":
			if guest.lane == "cook":busy = true
			else:cooking = true
	if shift.level("cook") > 0:
		Cast.guest(self, Vector2(decor.cook_x, decor.floor_y - 1), _draw_gestures, "cook", decor.direction, "cook" if busy else "idle", 1.64)
		if busy:
			_steam(decor.tray_x, decor.deck - 9, 5)
	var x := decor.fire_x
	var y := decor.deck
	if cooking:
		for i in range(5):
			var h := 6.5 + 3.0 * sin(_draw_time * 15.0 + i * 7.0)
			var bx := x - 7.0 + i * 3.0
			draw_colored_polygon(PackedVector2Array([Vector2(bx - 0.5, y), Vector2(bx + 2.5, y), Vector2(bx + 1.0, y - h - 1.5)]), Color("e84a2f"))
			draw_colored_polygon(PackedVector2Array([Vector2(bx, y), Vector2(bx + 2.0, y), Vector2(bx + 1.0, y - h)]), HOT)
			draw_colored_polygon(PackedVector2Array([Vector2(bx + 0.4, y), Vector2(bx + 1.6, y), Vector2(bx + 1.0, y - h * 0.65)]), GOLD)
		_light(x, y - 4, 26, 22, HOT, 0.62)
		_steam(x - 1, y - 11, 9)
	var chef := Vector2(decor.chef_x, decor.floor_y)
	Cast.chef(self, chef, _draw_gestures, decor.direction, "cook" if cooking else "idle", "none", 1.84)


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
	var entry := decor.pad.x + DOOR_OFFSET.x if alien else _waiting_x()
	var x := lerpf(dest, 0, Motion.stride(u, .18, .03))
	if arriving:
		x = Motion.approach(u, entry, dest, 0 if alien else decor.ramp_width, 0.0 if alien else decor.pivot.y - decor.area.size.y)
	if (x < 0) != outside:
		return
	var y := lerpf(_step_height(x, alien), decor.floor_y, smoothstep(0, minf(dest, 30), x))
	if arriving and alien and outside:
		_pier_guest(guest.kind, x, 1, _draw_gestures + i * 2.13)
		if guest.get("courier",false):Post.messenger(self,Vector2(x,y-38),guest,_draw_time)
		return
	var action := "sit" if guest.time < 0.0 else "walk"
	if not arriving and guest.get("courier",false) and guest.paid==0 and guest.time<.4:
		action="mad"
	var sit := smoothstep(.86, 1.0, u) if arriving else 1.0 - smoothstep(0.0, .18, u)
	var look := (1 if dest < decor.chef_x else -1) if sit > .75 else (1 if arriving else -1)
	var stature := lerpf(1.76, decor.guest_size, smoothstep(-decor.ramp_width, 0.0, x)) if not alien else decor.guest_size
	_footlight(x, y, stature)
	Cast.guest(self, Vector2(x, y), _draw_gestures + i * 2.13, guest.kind, look, action, stature, sit)
	if guest.get("courier",false):Post.messenger(self,Vector2(x,y-38),guest,_draw_time)


func _seated(i: int, guest: Dictionary) -> void:
	var x := decor.seat(i)
	var action := "sit"
	match guest.state:
		"eat": action = "eat"
		"mad", "brawl": action = "mad"
	var jitter := sin(_draw_time * 32.0 + i) * 1.4 if guest.state == "brawl" else 0.0
	Cast.guest(self, Vector2(x + jitter, decor.floor_y), _draw_gestures + i * 2.13, guest.kind, 1 if x < decor.chef_x else -1, action, decor.guest_size)
	if guest.state in ["mad", "brawl"]:
		_light(x, decor.deck - 20, 26 if guest.state == "brawl" else 22, 20, HOT, 0.52 if guest.state == "brawl" else 0.36)
		for j in range(5):
			_rect(x + sin(_draw_time * 14 + j * 2.1) * 10, decor.order_y + 4 - j * 3, 2, 2, GOLD if j % 2 == 0 else HOT)
		if guest.state == "brawl":
			draw_circle(Vector2(x, decor.order_y - 2), 9.0, Color("381018e0"))
			draw_arc(Vector2(x, decor.order_y - 2), 9.0, 0, TAU, 16, HOT, 1.5)
			_rect(x - 1, decor.order_y - 7, 2, 6, GOLD)
			_rect(x - 1, decor.order_y + 1, 2, 2, GOLD)
	elif guest.state == "wait":
		var tint := MINT if view.ticket == i else HOT if Shift.time_left(guest) < 5 else GOLD
		var y := decor.order_y + roundi(sin(_draw_time * 2.6 + i))
		if focus_index == i:
			y = maxi(1, y - 2)
			_light(x, y, 24, 24, tint, 0.7)
			_spark(x - 12, y - 6, Color.WHITE, 1)
			_spark(x + 12, y + 6, Color.WHITE, 1)
		draw_circle(Vector2(x,y), 11.5, Color("170f24ce"), true, -1, true)
		draw_arc(Vector2(x,y),11.3,PI*.32,PI*.68,9,tint,1.3,true)
		if guest.has("bento"):BentoArt.boat(self,Vector2(x,y),guest.ingredient=="pearls")
		else:Cast.item(self, Vector2(x, y), guest.dish, 1.5)
		if view.tea_time > 0:
			Cast.item(self, Vector2(x + 10, y + 11 - view.tea_time * 7), "heart", 1.0)
	elif guest.state == "eat":
		_light(x, decor.order_y, 20, 18, GOLD, 0.62)
		var chew_phase := fposmod(_draw_time * 1.4 + float(i) * 0.37, 1.0)
		var hy := decor.order_y - 3.0 - chew_phase * 8.0
		var ha := sin(chew_phase * PI) * 0.85
		draw_circle(Vector2(x + sin(chew_phase * TAU) * 4.0, hy), 1.6, Color(GOLD, ha))
		if guest.time < 0.85:
			for j in range(6):
				var a := j * TAU / 6.0 + _draw_time * 2.0
				var r := 5.0 + float(guest.time) * 12.0
				_spark(x + cos(a) * r, decor.order_y + sin(a) * r, GOLD, 1)
	if guest.get("courier",false):
		Post.messenger(self,Vector2(x,decor.order_y+(3 if guest.state=="eat" else 0)),guest,_draw_time)


func _speaker(i: int) -> String:
	# Travellers have already left. Their message remains on the receipt.
	if view.report.clue > 0 and i == floori((view.slots.size() - 1) * 0.5):
		if not view.informant in Shift.TRAVELLERS:
			return view.informant
	if view.report.market and i == view.slots.size() - 1 and view.informant != "merchant":
		return "merchant"
	return ""


func _closing_time() -> void:
	for i in range(view.slots.size()):
		var visitor := _speaker(i)
		if visitor.is_empty():
			continue
		var x := decor.seat(i)
		# Only the message remains at the speaker's vacated seat.
		var symbol := "coin" if visitor == "merchant" and view.informant != "merchant" else "signal"
		_light(x, decor.order_y, 16, 16, GOLD if symbol == "coin" else MINT, 0.55)
		Cast.item(self, Vector2(x, decor.order_y + roundi(sin(_draw_time * 2))), symbol, 1.5)


func _plates() -> void:
	for i in range(view.slots.size()):
		var x := decor.seat(i)
		var guest: Dictionary = view.slots[i]
		var state: String = guest.get("state", "")
		if view.stage == "prep":
			if i == floori(view.slots.size() * 0.5):
				_plate(x, decor.deck - 3, view.special,false,view.get("bento",""))
			else:
				_cup(x, decor.deck)
		elif state == "eat":
			_plate(x + 4, decor.deck, guest.dish,false,guest.ingredient if guest.has("bento") else "")
			if guest.has("tasting"):
				WildTray.dish(self,Vector2(x-9,decor.deck-2),guest.tasting)
		elif state == "fly":
			var u := clampf(float(guest.time) / Shift.FLIGHT, 0.0, 1.0)
			var h := 30.0 * sin(u * PI)
			var draw_x := lerpf(decor.tray_x if guest.lane == "cook" else decor.fire_x, x + 4, u)
			var y := lerpf(decor.deck - 7, decor.deck, u) - h
			_light(draw_x, y, 17, 16, GOLD, 0.8)
			if guest.has("bento"):
				draw_x+=4.*sin(u*TAU)
				for j in 3:
					var curl:float=sin(u*9.+j*2.)*1.5
					draw_arc(Vector2(draw_x-6+j*6,y+6+curl),3.2,0,PI,10,MINT,1.)
			_plate(draw_x, y, guest.dish, true,guest.ingredient if guest.has("bento") else "")
			if guest.has("tasting"):
				var side:=Vector2(draw_x-12.-sin(u*PI)*7,y-2.-sin(u*PI)*4)
				_light(side.x,side.y,13,10,WildTray.TINT[guest.tasting],.65)
				WildTray.dish(self,side,guest.tasting)
			for j in range(3):
				_spark(draw_x + signf(decor.chef_x - x) * (11 + 4 * j), y + sin(_draw_time * 12 + j) * 4, GOLD, 1)
		elif state in ["wait", "cook"]:
			_cup(x - 5, decor.deck)


func _cup(x: int, y: int) -> void:
	_rect(x - 4, y - 5, 8, 8, INK)
	_rect(x - 3, y - 4, 6, 6, Color("59bdb6"))
	_rect(x - 2, y - 4, 2, 5, Color("9ee2ca"))
	_rect(x - 3, y - 4, 6, 1, Color("994e38"))
	_steam(x, y - 5, 3)


func _plate(x: float, y: float, id: String, flying := false,boat:="") -> void:
	_rect(x - 10, y + 4, 20, 3, INK)
	_rect(x - 9, y + 5, 18, 1, Color("fff3bc"))
	if not boat.is_empty():BentoArt.boat(self,Vector2(x,y-3),boat=="pearls")
	else:Cast.item(self, Vector2(x, y - 1), id, 1.5)
	if not flying:
		_steam(roundi(x) - 1, roundi(y) - 8, 5)


func _cabin(area: Rect2) -> void:
	# Cozy amber izakaya cabin glow over the stools & chef wok while preserving crisp figure contrast
	draw_rect(Rect2(area.position, Vector2(area.size.x, decor.deck)), Color("1d122e36"))
	Interior.chairs(self, area, decor.hull, decor.amount)
	for i in decor.amount:
		var lx := decor.seat(i)
		var sway := 0.04 * sin(_draw_time * 2.2 + float(i) * 1.4)
		_light(lx, decor.deck - 22, 32, 28, Color("ffcf7d"), 0.32 + sway)
		# Tiny hanging warm paper lantern silhouette along the cabin rafters
		_rect(lx - 1, 2, 2, 3, Color("291826"))
		_rect(lx - 3, 5, 6, 5, Color("ffbe5c"))
		_rect(lx - 2, 6, 4, 3, Color("fff3be"))
	_light(decor.chef_x, decor.deck - 16, 36, 26, Color("ffb85c"), 0.28)
	if view.stage == "report":
		_closing_time()
	for i in decor.amount:
		var guest: Dictionary = view.slots[i]
		if guest.get("state") in ["arrive", "leave"]:
			_moving(i, guest, false)
	_crew()
	for i in decor.amount:
		var guest: Dictionary = view.slots[i]
		if not guest.is_empty() and not guest.state in ["arrive", "leave"]:
			_seated(i, guest)
	Hulls.counter(self, decor.hull, area)
	Interior.settings(self, area, decor.hull, decor.amount, decor.stove, view.stage == "service")
	_plates()


func _pier_guest(kind: String, x: float, direction: int, clock: float) -> void:
	# The last few steps are into the depth of the smaller passenger cabin.
	var front := smoothstep(decor.pad.x + 3.0, decor.pad.x + BOARDING_END, x)
	var feet := lerpf(decor.pad.y + 6.0, decor.area.size.y, front)
	var stature := lerpf(1.0, decor.guest_size, front)
	_footlight(x, feet, stature)
	Cast.guest(self, Vector2(x, feet), clock, kind, direction, "walk", stature)


func passenger_x(actor: Dictionary, final: bool) -> float:
	var age := float(actor.time)
	var threshold := decor.pad.x + DOOR_OFFSET.x
	var ramp := decor.pad.x + BOARDING_END
	if age < Shuttle.WALK:
		return lerpf(0.0, ramp, maxf(0.0,age) / Shuttle.WALK)
	if age < Shuttle.WALK + Shuttle.CLIMB:
		return lerpf(ramp, threshold, (age - Shuttle.WALK) / Shuttle.CLIMB)
	if final:
		return threshold
	# Earlier passengers step behind the inner wall to let the next one in.
	return threshold - 23.0 * smoothstep(Shuttle.WALK + Shuttle.CLIMB, Shuttle.CROSSING, age)


func _hatch_back(at: Vector2, opening: float, trim: Color) -> void:
	# Rails, lit vestibule and retractable boarding stairs. All dimensions
	# are in the same native pixels as the hull and passenger sprites.
	var x := at.x
	var y := at.y
	_rect(x - 14,y - 12,28,25,INK)
	_rect(x - 12,y - 14,24,2,INK)
	_rect(x - 11,y - 13,22,1,trim)
	_rect(x - 11,y - 12,22,23,Color("203850"))
	_rect(x - 9,y - 10,18,18,Color("10213d"))
	_rect(x - 8,y - 10,16,2,Color("527e90"))
	_rect(x - 6,y - 10,12,1,Color("caffff"))
	_rect(x - 10,y + 8,20,2,Color("7e4a45"))
	_rect(x - 11,y + 10,22,1,GOLD)
	if opening <= 0.0:
		return
	_light(x,y,21,24,Color("85eaf2"),.42 * opening)
	for step in ceili(6.0 * opening):
		var side := x + 9 + step * 5
		var top := y + 10 + step * 2
		_rect(side,top,7,3,INK)
		_rect(side,top,6,1,Color("ffdc8a"))
		_rect(side+2,top+1,3,1,Color("946044"))


func _hatch_front(at: Vector2, opening: float, trim: Color) -> void:
	var x := at.x
	var y := at.y
	var shut := roundi(11 * (1.0 - opening))
	# Two leaves meet at the centre. Their window lights turn green only
	# once the physical lock has closed, before the engines start.
	var latched: bool = view.shuttle.phase in ["locked", "lift"]
	var light := MINT if latched or opening >= .99 else GOLD
	for dir in [-1,1]:
		var edge := x - 13 if dir < 0 else x + 11
		_rect(edge,y-11,2,22,trim)
		_rect(edge,y+2,2,5,Color("46708b"))
		_rect(edge,y-9,2,3,light)
		if shut > 0:
			var left := x - 11 if dir < 0 else x + 11 - shut
			var seam := left + shut - 1 if dir < 0 else left
			_rect(left,y-12,shut,23,Color("234162"))
			_rect(left,y-11,shut,20,trim)
			_rect(left,y-9,shut,9,Color("24466a"))
			_rect(left,y-8,shut,5,Color("55b7cd"))
			_rect(left,y-8,shut,1,Color("caffff"))
			_rect(left,y+1,shut,4,Color("feebc9"))
			_rect(left,y+9,shut,1,Color("436180"))
			_rect(seam,y-12,1,23,INK)
			if shut >= 5:
				_rect(seam + (1 if dir > 0 else -3),y+2,3,2,Color("547192"))
	_rect(x-6,y-14,12,2,INK)
	_rect(x-4,y-14,8,1,light)
	_rect(x-12,y+11,24,2,INK)
	_rect(x-9,y+11,18,1,light)


func _dock() -> void:
	var flight: Dictionary = view.shuttle
	if shift.level("hangar") == 0 or flight.phase == "away":
		return
	var moving: bool = Game.settings.motion
	var landing := 1.0 - smoothstep(0.0, 1.0, elapsed + _fraction) if moving else 0.0
	var lift := clampf(float(flight.age) / Shuttle.LIFT,0,1) if flight.phase == "lift" else 0.0
	var opening := Shuttle.opening(flight)
	if moving:
		opening *= smoothstep(1.0, DOCK_TIME, elapsed + _fraction)
	var center := decor.pad + Vector2(0,-4)
	center -= Vector2(199.0 * landing * landing, 112.0 * landing)
	if moving:
		# Rise clear of the berth before accelerating toward the sky. Even on
		# the Polar Dawn, do not cut across the second, higher parking bay.
		center += Vector2(45.0 * lift * lift, -237.0 * lift * (.18 + .82 * lift))
	var variant := 1 if decor.hull == 1 else 0 if decor.hull == 4 else int(Game.s.day) % 2
	var trim := Color("ed88b4") if variant else Color("4ec7cf")
	var thrust := minf(1.0, maxf(landing * 4.0,lift * 6.0)) if moving else 0.0
	var door := center + Vector2(DOOR_OFFSET.x,0)
	_light(decor.pad.x, decor.pad.y + 14, 45, 8, MINT, 0.4)
	if lift > 0.0 and not moving:
		# Reduced motion replaces the long flight path with a soft fade.
		var src := Rect2(192 + variant * 68,192,64,32)
		var target := Rect2(center - Vector2(40,20),Vector2(80,40))
		draw_texture_rect_region(CRAFT,target,src,Color(Color.WHITE,1.0-smoothstep(.0,.9,lift)))
		return
	if thrust > 0:
		_light(center.x,center.y+22,48,20,MINT,.7*thrust)
	if lift > 0 and lift < .35:
		for j in 10:
			var drift := (6 + j * 3) * lift * 4.0
			var x := decor.pad.x + (1 if j%2 else -1) * (16 + drift)
			var y := decor.pad.y + 15.0 - absf(sin(j + lift * 12)) * drift * .26
			_rect(x,y,3+j%4,2,Color("b7f8ff",.78*(1.0-lift/.35)))
	Vista.shuttle(self, center, _draw_gestures, 1, thrust, 2.5, variant)
	_hatch_back(door, opening, trim)
	var crossing: Array = flight.walkers
	for j in crossing.size():
		var actor: Dictionary = crossing[j]
		var final: bool = int(flight.aboard) + j + 1 == int(flight.total)
		_pier_guest(actor.kind, passenger_x(actor, final), -1, _draw_gestures + j)
	if flight.phase == "closing" and not flight.last.is_empty():
		Cast.guest(self, door + Vector2(0,10), _draw_time, flight.last, 1, "idle", 1.0)
	# The inner left cabin masks the passengers as they move into their seats.
	if not crossing.is_empty() and crossing.front().time > Shuttle.WALK + Shuttle.CLIMB:
		var side := Rect2(192 + variant*68,192,20,32)
		draw_texture_rect_region(CRAFT,Rect2(center-Vector2(40,20),Vector2(25,40)),side)
	_hatch_front(door, opening, trim)


func _footlight(x: float, y: float, size: float) -> void:
	# A narrow contact ellipse and the street's softer ambient shadow.
	_light(x, y, 13.0 * size, 3.3 * size, INK, .74)
	draw_set_transform(Vector2(x, y), 0.0, Vector2(1, .145))
	draw_circle(Vector2.ZERO, 5.7 * size, Color("170e29a6"))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _ramp() -> void:
	for actor in departures:
		var age := _draw_time - float(actor.start)
		if age < 0:continue
		var x := _waiting_x() * age
		var y := _step_height(x, false)
		var stature := lerpf(decor.guest_size, 1.76, smoothstep(0., decor.ramp_width, -x))
		_footlight(x, y, stature)
		Cast.guest(self, Vector2(x, y), _draw_gestures, actor.kind, -1, "walk", stature)
	# Advance the line only when a local (not a visitor) starts climbing.
	var step := 0.0
	var last := int(view.index) - 1
	if last >= 0 and not Shift.TRAVELLERS.has(view.queue[last].kind):
		var gap := 3.0 if view.weather == Shift.Weather.RAIN else Shift.ARRIVAL_GAP
		if shift.style_id() == "rush":gap = Shift.Style.RUSH_GAP
		step = smoothstep(gap - 0.64, gap, view.next)
	var outside := 0
	for j in range(int(view.index), view.queue.size()):
		var kind: String = view.queue[j].kind
		if Shift.TRAVELLERS.has(kind):
			continue
		var x := _waiting_x() - 35.0 * (outside + step)
		_footlight(x, decor.pivot.y, 1.76)
		Cast.guest(self, Vector2(x, decor.pivot.y), _draw_gestures + j, kind, 1, "walk" if step > 0 else "idle", 1.76)
		outside += 1
		if outside == 3:
			break
	if shift.level("guard") > 0:
		var guard := move_toward(security, _guard_goal, 1.25 * _fraction)
		var x := lerpf(-decor.ramp_width - 4, -10, guard)
		var action := "walk" if guard > 0 and guard < 1 else "idle"
		var y := _step_height(x, false)
		_footlight(x, y, 1.79)
		if guard > 0.12:
			_light(x, y - 16.0, 26.0, 26.0, MINT, 0.34 * guard)
		Cast.guest(self, Vector2(x, y), _draw_gestures, "guard", 1 if guard > 0 else -1, action, 1.79)
	for i in range(view.slots.size()):
		var guest: Dictionary = view.slots[i]
		if guest.get("state") == "arrive":
			_moving(i, guest, true)


func _sky() -> void:
	# Keep the same planet, horizon and pan used by the surface screen.
	scenery.draw_set_transform((Vector2(0, GROUND - 618) - position) / ZOOM, 0.0, Vector2.ONE * 3.0 / ZOOM)
	Vista.land(scenery, _draw_gestures if Game.settings.motion else 0.0, Game.s.biome, Game.ship_x() * 20.0, 1.0, Game.ship_seed())


func _draw() -> void:
	view = pose()
	Vista.venue(self, decor.pivot, _draw_gestures if Game.settings.motion else 0.0, shift.level("hangar"), shift.level("stove"), _cabin)
	_dock()
	_ramp()
