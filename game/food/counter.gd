extends Control
## Pixel objects on the serving counter. The board, printed menu and ledger
## are static, while the clips and individual order slips live in ticket.gd.

const UI = preload("res://game/ui/ui.gd")
const BLACK := Color("211622")
const WOOD := Color("532e2c")
const COPPER := Color("b96239")
const HONEY := Color("efaa58")
const BRIGHT := Color("ffe09a")
const PAPER := Color("ffe8bb")
const PRINT := Color("45272a")
const BROWN := Color("81503b")
const FADED := Color("af7c55")
const OXIDE := Color("ae392d")
const LEAF := Color("236649")
const GLASS := Color("69e5c8")
const MILK := Color("ffedce")
var stage: String


func _init(phase: String) -> void:
	stage = phase
	position = Vector2(0, 582)
	size = Vector2(1440, 228)
	mouse_filter = MOUSE_FILTER_IGNORE


static func tile(c: CanvasItem, x: float, y: float, w: float, h: float, ink: Color) -> void:
	c.draw_rect(Rect2(roundi(x), roundi(y), roundi(w), roundi(h)), ink)


static func cut(c: CanvasItem, area: Rect2, ink: Color, notch: int = 6) -> void:
	# Two-pixel bevels rather than antialiased round corners.
	var x := area.position.x
	var y := area.position.y
	var w := area.size.x
	var h := area.size.y
	tile(c, x, y + notch, w, h - 2 * notch, ink)
	for edge in range(0, notch, 2):
		var pad := notch - edge
		tile(c, x + pad, y + edge, w - 2 * pad, 2, ink)
		tile(c, x + pad, y + h - edge - 2, w - 2 * pad, 2, ink)


static func screw(c: CanvasItem, x: int, y: int) -> void:
	tile(c, x - 5, y - 3, 10, 7, BLACK)
	tile(c, x - 3, y - 5, 6, 11, BLACK)
	tile(c, x - 3, y - 3, 6, 6, COPPER)
	tile(c, x - 3, y - 3, 4, 2, BRIGHT)
	tile(c, x - 3, y + 1, 6, 2, HONEY)
	tile(c, x, y - 1, 2, 2, WOOD)


static func brass(c: CanvasItem, x: int, y: int, w: int, h: int) -> void:
	cut(c, Rect2(x, y, w, h), BLACK, 4)
	tile(c, x + 2, y + 3, w - 4, h - 5, Color("8a4232"))
	tile(c, x + 2, y + 2, w - 4, h * 0.44, Color("d28742"))
	tile(c, x + 4, y + 4, w - 8, 3, BRIGHT)
	tile(c, x + 4, y + h - 4, w - 8, 2, COPPER)


static func fleck(c: CanvasItem, r: Rect2, key: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = key
	for i in range(roundi(r.get_area() / 440.0)):
		var x := rng.randi_range(int(r.position.x), int(r.end.x))
		var y := rng.randi_range(int(r.position.y), int(r.end.y))
		tile(c, x, y, rng.randi_range(1, 4) * 2, 2, Color("ae67311a") if i % 3 else Color("ffffff3a"))


static func paper(c: CanvasItem, area: Rect2, key: int, active := false) -> void:
	var x := int(area.position.x)
	var y := int(area.position.y)
	var w := int(area.size.x)
	var h := int(area.size.y)
	var tone := Color("fff3d1") if active else PAPER
	cut(c, Rect2(x + 5, y + 9, w, h), Color("160e20a3"), 4)
	cut(c, area, Color("ac6843"), 6)
	cut(c, area.grow(-2), Color("f2c685"), 4)
	tile(c, x + 4, y + 4, w - 8, h - 12, tone)
	tile(c, x + 6, y + 2, w - 12, 2, Color("fff5d7"))
	tile(c, x + 2, y + 6, 2, h - 18, tone)
	for j in range(4, w - 7, 8):
		var length := posmod(j * 13 + key, 6)
		tile(c, x + j, y + h - 8, 8, 2 + length, tone)
		tile(c, x + j, y + h - 6 + length, 6, 2, Color("dfab73"))
	fleck(c, area.grow(-9), key)


static func perforation(c: CanvasItem, x: int, y: int, length: int) -> void:
	for k in range(0, length - 1, 9):
		tile(c, x, y + k, 2, 5, Color("c78c59"))
		tile(c, x + 2, y + k, 2, 6, Color("fff6d5"))


func _timber() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 18721
	tile(self, 0, 0, 1440, 228, BLACK)
	for plank in range(4):
		var y := 4 + plank * 56
		tile(self, 0, y, 1440, 54, Color("5b322e").darkened(plank * 0.058))
		tile(self, 0, y, 1440, 3, Color("884634"))
		tile(self, 0, y + 50, 1440, 4, Color("3e2130"))
		for j in range(88):
			var x := rng.randi_range(-65, 1425)
			var gy := y + 4 + rng.randi_range(0, 20) * 2
			var line := Color("e0833930") if j % 2 == 0 else Color("230f2035")
			tile(self, x, gy, rng.randi_range(4, 39) * 2, 2, line)
			if j % 9 == 0:
				tile(self, x + 12, gy + 4, 32, 2, line)
		if plank in [0, 3]:
			for x in [23, 1415]:
				screw(self, x, y + 26)
	tile(self, 0, 0, 1440, 6, Color("261321"))
	tile(self, 0, 6, 1440, 3, Color("b0633b"))
	tile(self, 0, 9, 1440, 3, Color("6c332b"))
	tile(self, 0, 216, 1440, 12, Color("261520"))
	tile(self, 0, 214, 1440, 3, Color("aa5137"))
	tile(self, 0, 217, 1440, 3, Color("66322e"))


func _menu() -> void:
	paper(self, Rect2(44, 22, 1052, 178), 142)
	for x in [62, 1078]:
		screw(self, x, 39)
		screw(self, x, 180)
	# Woven menu binding.
	tile(self, 77, 15, 60, 191, Color("6c392e80"))
	tile(self, 73, 14, 60, 188, Color("79272b"))
	tile(self, 77, 14, 52, 182, Color("b23627"))
	tile(self, 81, 14, 4, 180, Color("e06732"))
	for y in range(23, 185, 8):
		tile(self, 123, y, 2, 4, HONEY)
	for i in range(15):
		var h := 13 - absi(i - 7)
		tile(self, 73 + i * 4, 201 - h, 4, h, Color("dc4f30"))
	brass(self, 69, 12, 68, 14)
	for i in range(1, 6):
		perforation(self, 140 + i * 156, 43, 129)


func _rail() -> void:
	# A long copper rail anchored to the wood, with under-slung metal brackets.
	for x in [52, 1078]:
		cut(self, Rect2(x - 21, 9, 42, 65), BLACK)
		cut(self, Rect2(x - 18, 12, 36, 57), Color("70322a"))
		screw(self, x, 21)
		screw(self, x, 59)
	tile(self, 25, 32, 1080, 29, Color("30132287"))
	brass(self, 18, 26, 1094, 22)
	for x in [20, 1090]:
		brass(self, x, 21, 20, 31)
		tile(self, x + 4, 23, 5, 24, HONEY)
	for x in [60, 1060]:
		screw(self, x, 36)


func _bill() -> void:
	paper(self, Rect2(49, 25, 1048, 176), 309)
	paper(self, Rect2(43, 17, 1048, 176), 104)
	for y in range(29, 182, 20):
		tile(self, 57, y, 8, 8, Color("daac73"))
		tile(self, 57, y, 6, 6, WOOD)
	for x in [397, 594]:
		perforation(self, x, 27, 147)
	tile(self, 621, 126, 438, 2, Color("c99665"))


func _draw() -> void:
	_timber()
	match stage:
		"prep": _menu()
		"service": _rail()
		"report": _bill()
