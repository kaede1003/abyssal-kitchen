extends RefCounted
## All positions in native, unscaled cabin pixels. The empty walls and front
## of each counter are painted into the matching F01–F05 deployment atlas.
## Furniture, crew and guests are separate layers, shared by title and service.

const CABINS := [
	Rect2(202, 106, 224, 74), Rect2(200, 104, 215, 73), Rect2(173, 107, 183, 65),
	Rect2(189, 106, 229, 71), Rect2(196, 112, 260, 65)
]
const BASE_SEATS := [3, 3, 2, 3, 4]
const GALLEY := [194, 32, 151, 121, 230]
const STAIR := [51, 52, 47, 49, 47]
const DECK := [54, 53, 46, 52, 47]
const BERTH := [Vector2(92,164), Vector2(83,161), Vector2(73,156), Vector2(72,162), Vector2(106,161)]
# Counter stools follow the windows at base capacity. The second hull cooks
# at the left end. The orchard kitchen divides a pair of dining bays.
const PLACES := [
	[[48, 117], [31, 84, 137], [24, 64, 103, 143], [19, 51, 83, 115, 147], [16, 42, 68, 94, 120, 146]],
	[[94, 174], [84, 137, 187], [77, 116, 155, 194], [74, 105, 136, 167, 198], [72, 98, 124, 150, 176, 202]],
	[[31, 88], [21, 60, 99], [16, 45, 74, 103], [14, 37, 60, 83, 106], [13, 32, 51, 70, 89, 108]],
	[[41, 188], [27, 70, 188], [26, 70, 172, 206], [16, 47, 78, 171, 205], [16, 47, 78, 165, 191, 216]],
	[[49, 143], [28, 96, 164], [26, 72, 119, 166], [21, 59, 97, 135, 173], [18, 50, 82, 114, 146, 178]]
]
const TRIM := [Color("ff8850"), Color("69ffdf"), Color("ffb727"), Color("ffca43"), Color("e5b558")]
const SEAT := [Color("b34033"), Color("147f8e"), Color("98482b"), Color("308655"), Color("6556b0")]
const PANEL := [Color("34233a"), Color("0b2947"), Color("212838"), Color("583039"), Color("1b2049")]
const INK := Color("10172c")
const CREAM := Color("fff2d1")

var hull: int
var amount: int
var stove: int
var area: Rect2
var deck: int
var floor_y: int
var table_y: int
var order_y: int
var direction: int
var chef_x: int
var cook_x: int
var fire_x: int
var tray_x: int
var guest_size: float
var ramp_width: int
var pad: Vector2
var pivot: Vector2
var halo: Texture2D
static var _halo: Texture2D


func _init(style: int, seats: int, level: int, assistant := false) -> void:
	hull = clampi(style, 0, 4)
	amount = clampi(seats, 2, 6)
	area = CABINS[hull]
	deck = DECK[hull]
	stove = clampi(level, 0, 2)
	floor_y = deck + 8
	table_y = roundi(area.size.y) - 7
	direction = 1 if hull == 1 else -1
	var center: int = GALLEY[hull]
	chef_x = center + direction * 11 if assistant else center
	cook_x = center - direction * 15
	fire_x = center + direction * 22
	tray_x = cook_x - direction * 4
	ramp_width = STAIR[hull]
	pad = BERTH[hull] - area.position
	pivot = Vector2(340, 238) - area.position
	var gap := 100
	for i in range(1, amount):
		gap = mini(gap, seat(i) - seat(i - 1))
	guest_size = minf(1.80, (gap - 1) / 17.75)
	order_y = maxi(2, floor_y - ceili(22.5 * guest_size) - 13)
	halo = _light_texture()


static func _light_texture() -> Texture2D:
	if _halo == null:
		var light := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in range(128):
			for x in range(128):
				var d := Vector2(x - 63.5, y - 63.5).length() / 64.0
				light.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - d, 0.0, 1.0), 2.3)))
		_halo = ImageTexture.create_from_image(light)
	return _halo


static func seat_x(i: int, seats: int, style := 0) -> int:
	return PLACES[clampi(style, 0, 4)][clampi(seats, 2, 6) - 2][i]


func seat(i: int) -> int:
	return seat_x(i, amount, hull)


static func _bar(c: CanvasItem, p: Vector2, scale: Vector2, x: int, y: int, w: int, h: int, color: Color) -> void:
	c.draw_rect(Rect2(p + Vector2(x, y) * scale, Vector2(w, h) * scale).abs(), color)


static func chairs(c: CanvasItem, rect: Rect2, style: int, seats: int) -> void:
	var scale: Vector2 = rect.size / CABINS[style].size
	var p := rect.position
	var y: int = DECK[style] - 11
	for i in range(seats):
		var x := seat_x(i, seats, style)
		_bar(c, p, scale, x - 10, y + 2, 21, 10, INK)
		_bar(c, p, scale, x - 8, y, 17, 4, INK)
		_bar(c, p, scale, x - 9, y + 3, 19, 8, SEAT[style])
		_bar(c, p, scale, x - 7, y + 1, 15, 2, TRIM[style])
		_bar(c, p, scale, x - 6, y + 1, 11, 1, CREAM)
		_bar(c, p, scale, x - 6, y + 4, 13, 6, PANEL[style])
		_bar(c, p, scale, x - 5, y + 5, 11, 5, SEAT[style].darkened(.16))
		_bar(c, p, scale, x - 8, y + 4, 1, 1, CREAM)
		_bar(c, p, scale, x + 8, y + 4, 1, 1, CREAM)


static func settings(c: CanvasItem, rect: Rect2, style: int, seats: int, heat: int, tags := false) -> void:
	var scale: Vector2 = rect.size / CABINS[style].size
	var p := rect.position
	var y: int = DECK[style]
	for i in range(seats):
		var x := seat_x(i, seats, style)
		_bar(c, p, scale, x - 10, y + 2, 21, 3, TRIM[style])
		_bar(c, p, scale, x - 8, y + 2, 17, 2, CREAM)
		_bar(c, p, scale, x + 5, y + 2, 4, 1, SEAT[style])
		if tags:
			var label_y := roundi(rect.size.y / scale.y) - 7
			_bar(c, p, scale, x - 8, label_y - 5, 17, 11, INK)
			_bar(c, p, scale, x - 7, label_y - 6, 15, 12, PANEL[style])
			for side in [-1, 1]:
				_bar(c, p, scale, x + side * 7, label_y - 2, 1, 4, TRIM[style])
	var center: int = GALLEY[style]
	for i in range(3):
		_bar(c, p, scale, center - 10 + i * 7, y + 10, 7, 5, INK)
		_bar(c, p, scale, center - 9 + i * 7, y + 11, 5, 3, TRIM[style] if i <= heat else Color("334060"))


## Compatibility for tools still drawing the original Pepper assembly.
static func still(c: CanvasItem, rect: Rect2, _biome := 0, seats := 3, stove_level := 0) -> void:
	var atlas: Texture2D = load("res://game/art/hulls/F01-live.png")
	var src: Rect2 = CABINS[0]
	src.position += Vector2(2880, 768)
	c.draw_texture_rect_region(atlas, Rect2(rect.abs().position, rect.size), src)
	chairs(c, rect, 0, clampi(seats, 2, 6))
	settings(c, rect, 0, clampi(seats, 2, 6), stove_level)
