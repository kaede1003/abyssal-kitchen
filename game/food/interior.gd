extends RefCounted
## 224 × 74 art pixels behind the open side of the ship. Walls and counter
## are baked separately so the cast can move between them.

const W := 224
const H := 74
const INK := Color("17172e")
const NAVY := Color("24304b")
const BRASS := Color("b65b38")
const GOLD := Color("ffc468")
const CREAM := Color("fff2d1")
const CORAL := Color("f25b48")
const CYAN := Color("68f5ef")
const SHADE := Color("412032")

static var _rooms := {}

var art: Image
var cabin: Texture2D
var counter: Texture2D
var halo: Texture2D


## Surface and service share exactly the same walls. Keep only the baked
## textures, not the generating instance. A negative width mirrors the cabin.
static func still(c: CanvasItem, area: Rect2, biome: int = 0, seats: int = 3, stove: int = 0) -> void:
	var key := Vector3i(posmod(biome, 3), clampi(seats, 3, 5), clampi(stove, 0, 2))
	if not _rooms.has(key):
		var room = new(key.x, key.y, key.z)
		_rooms[key] = [room.cabin, room.counter, room.halo]
	var textures: Array = _rooms[key]
	walls(c, area, textures[0], textures[2])
	c.draw_texture_rect(textures[1], Rect2(area.abs().position, area.size), false)


static func walls(c: CanvasItem, area: Rect2, wall: Texture2D, light: Texture2D) -> void:
	# Signed area points from the first source pixel to the opposite corner.
	# Godot flips negative-width textures while keeping the destination's left edge.
	c.draw_texture_rect(wall, Rect2(area.abs().position, area.size), false)
	for x in [27, 81, 135]:
		_glow(c, area, light, Vector2(x, 10), Vector2(28, 19), Color(GOLD, 0.6))
		_glow(c, area, light, Vector2(x, 26), Vector2(30, 38), Color(GOLD, 0.22))
		_glow(c, area, light, Vector2(x, 52), Vector2(24, 17), Color(CORAL, 0.21))
	_glow(c, area, light, Vector2(194, 16), Vector2(22, 20), Color(CORAL, 0.35))
	_glow(c, area, light, Vector2(192, 28), Vector2(40, 24), Color(GOLD, 0.35))


static func _glow(c: CanvasItem, area: Rect2, light: Texture2D, center: Vector2, radius: Vector2, tint: Color) -> void:
	var factor := area.size / Vector2(W, H)
	var r := radius * factor.abs()
	var p := area.position + center * factor
	c.draw_texture_rect(light, Rect2(p - r, r * 2), false, tint)


func _init(theme: int, seats: int, stove: int) -> void:
	art = Image.create(W, H, false, Image.FORMAT_RGBA8)
	_windows(theme)
	_gallery()
	_ceiling()
	for i in range(seats):
		_stool(seat_x(i, seats))
	cabin = ImageTexture.create_from_image(art)
	art = Image.create(W, H, false, Image.FORMAT_RGBA8)
	_counter(seats, stove)
	counter = ImageTexture.create_from_image(art)
	art = Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in range(48):
		for x in range(48):
			var d := Vector2(x - 23.5, y - 23.5).length() / 24.0
			art.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - d, 0.0, 1.0), 2.3)))
	halo = ImageTexture.create_from_image(art)
	art = null


static func seat_x(i: int, seats: int) -> int:
	return roundi(4.0 + (159.0 / seats) * (i + 0.5))


func _r(x: int, y: int, w: int, h: int, color: Color) -> void:
	if w > 0 and h > 0:
		art.fill_rect(Rect2i(x, y, w, h), color)


func _p(x: int, y: int, color: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		art.set_pixel(x, y, color)


func _window(x: int, y: int, w: int, h: int, b: int, color: Color) -> void:
	for j in range(h):
		var cut := maxi(0, b - mini(j, h - 1 - j))
		_r(x + cut, y + j, w - 2 * cut, 1, color)


func _windows(theme: int) -> void:
	art.fill(INK)
	_r(0, 3, 165, 55, Color("512838"))
	_r(0, 48, 165, 7, Color("a64432"))
	_r(0, 48, 165, 2, Color("e87c3d"))
	_r(0, 52, 165, 1, Color("74333a"))
	var color: Color = [Color("6e497c"), Color("276175"), Color("435690")][theme % 3]
	for x in [3, 57, 111]:
		_window(x, 5, 51, 43, 8, Color("bd5733"))
		_window(x + 1, 5, 49, 42, 8, Color("fb9850"))
		_window(x + 2, 6, 47, 40, 7, Color("7b3234"))
		_window(x + 3, 7, 45, 38, 6, NAVY)
		_window(x + 5, 9, 41, 34, 5, Color("364066"))
		_window(x + 5, 14, 41, 29, 5, color.lerp(CORAL, 0.27))
		for j in range(23):
			var x1: int = x + 5 + j * 2
			var h := 2 + posmod(j * 19 + x, 7)
			if x1 < x + 42:
				_r(x1, 39 - h, 2, h + 1, color)
				_r(x1, 40 - h, 1, 1, GOLD if j % 4 == 0 else CYAN)
			if 1 < j and j < 17:
				_p(x1, 14 + posmod(j * 19, 14), CREAM if j % 3 == 0 else color)
		for j in range(23):
			_r(x + 31 - j / 2, 12 + j, 2, 1, Color("975c74") if theme == 0 else Color("497c94"))
			_p(x + 35 - j / 2, 12 + j, Color("8490aa"))
		for side in [0, 1]:
			_r(x + side * 49, 20, 2, 12, INK)
			_r(x + side * 49, 22, 2, 7, CYAN)
		_r(x + 15, 44, 20, 1, CYAN)
	for x in [55, 109, 162]:
		_r(x - 1, 4, 4, 44, INK)
		_r(x, 4, 2, 44, BRASS)
		_r(x, 22, 2, 9, SHADE)
		_r(x, 23, 1, 6, GOLD)
	_r(0, 55, 164, 12, Color("733445"))


func _spice(x: int, y: int, c: Color) -> void:
	_r(x + 1, y - 8, 3, 8, BRASS)
	_r(x, y - 6, 5, 6, c)
	_r(x + 1, y - 5, 1, 4, c.lightened(0.45))
	_r(x, y - 4, 4, 2, CREAM)
	_r(x + 1, y - 8, 3, 1, GOLD)


func _gallery() -> void:
	_r(163, 0, 61, H, INK)
	_r(165, 3, 57, 52, Color("71363a"))
	_r(166, 24, 55, 1, Color("ef833a"))
	_r(166, 25, 55, 2, Color("fff6b2"))
	for i in range(5):
		_r(166 + i * 11, 28, 10, 28, Color("8a3e34"))
		_r(166 + i * 11, 40, 10, 1, BRASS)
		_r(168 + i * 11, 31, 2, 7, Color("bc5432"))
	_r(179, 4, 30, 19, INK)
	_r(181, 4, 26, 18, Color("3e2039"))
	# Neon soup planet over the galley.
	for j in range(6):
		_r(186 + j / 2, 13 + j, 16 - 2 * (j / 2), 1, CORAL)
	_r(186, 13, 16, 1, GOLD)
	_r(190, 19, 8, 1, CREAM)
	for j in range(23):
		_r(183 + j, 18 - j / 4, 1, 2, GOLD)
		_p(183 + j, 18 - j / 4, CREAM)
	for x in [190, 194, 198]:
		for j in range(5):
			_p(x + roundi(sin(j * 1.5)), j + 7, CREAM)
	for x in [165, 209]:
		_r(x, 5, 13, 18, SHADE)
		_spice(x + 1, 12, Color("cb3530"))
		_spice(x + 7, 12, Color("41ae85"))
		_r(x, 12, 13, 2, BRASS)
		_spice(x + 1, 22, Color("eb8e39"))
		_spice(x + 7, 22, Color("9755be"))
	for j in range(3):
		_r(209, 48 - j * 3, 12, 2, Color("d68b5a"))
		_r(208, 47 - j * 3, 14, 1, CREAM)


func _ceiling() -> void:
	_r(0, 0, W, 4, INK)
	_r(0, 1, W, 2, BRASS)
	for x in [27, 81, 135]:
		_r(x - 1, 1, 3, 6, INK)
		for j in range(4):
			_r(x - 4 - j, j + 5, 9 + j * 2, 1, Color("af3c32"))
			_r(x - 4 - j, j + 5, 3, 1, CORAL)
		_r(x - 8, 9, 17, 1, INK)
		_r(x - 6, 10, 13, 1, GOLD)
		_r(x - 4, 11, 9, 1, CREAM)
		for dx in [-17, 16]:
			_r(x + dx, 1, 4, 3, NAVY)
			_r(x + dx + 1, 4, 2, 3, CYAN if dx > 0 else GOLD)


func _stool(x: int) -> void:
	_r(x - 10, 45, 20, 19, INK)
	_r(x - 9, 44, 18, 2, INK)
	_r(x - 8, 45, 16, 14, Color("b34033"))
	_r(x - 7, 45, 14, 1, CORAL)
	_r(x - 6, 47, 12, 11, Color("7c3035"))


func _counter(seats: int, stove: int) -> void:
	_r(2, 54, 222, 20, INK)
	_r(3, 55, 220, 5, Color("d7783b"))
	_r(3, 55, 220, 1, GOLD)
	_r(3, 59, 220, 1, Color("ff993f"))
	_r(3, 61, 220, 12, Color("7a2f35"))
	_r(3, 61, 220, 1, CORAL)
	_r(3, 72, 220, 1, Color("ac4934"))
	for i in range(seats):
		var x := seat_x(i, seats)
		var radius := floori(73.0 / seats)
		_r(x - 11, 56, 22, 3, Color("faae57"))
		_r(x - 9, 56, 18, 2, CREAM)
		_r(x + 6, 56, 4, 1, BRASS)
		_r(x - radius, 63, radius * 2, 8, SHADE)
		_r(x - radius + 1, 64, radius * 2 - 2, 6, NAVY)
		for dx in [-radius + 2, radius - 4]:
			_r(x + dx, 65, 2, 4, Color("475676"))
			_r(x + dx, 65, 2, 1, GOLD)
		if i < seats - 1:
			var divider := roundi((seat_x(i + 1, seats) + x) * 0.5)
			_spice(divider - 2, 58, Color("c73738"))
	_r(164, 62, 59, 10, INK)
	_r(166, 62, 54, 9, Color("524151"))
	for x in [170, 177, 184]:
		_r(x - 2, 64, 5, 5, INK)
		_r(x - 1, 64, 3, 3, BRASS)
		_p(x, 64, CREAM)
	_r(191, 64, 26, 5, INK)
	for i in range(3):
		_r(193 + i * 8, 65, 6, 3, Color("176069") if i > stove else CYAN)
	_r(164, 52, 15, 6, INK)
	for i in range(3):
		_r(165 + i * 5, 54, 3, 1, CORAL)
	_r(165, 57, 13, 1, BRASS)
	_spice(216, 58, Color("e8aa46"))
