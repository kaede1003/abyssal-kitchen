extends RefCounted
## The same 20-pixel voxel can have four exposed faces as the player mines.
## Paint a small atlas of strata, lips, and mineral clusters once. Keeping all
## tile fragments on one sheet lets Godot batch the visible slice in 2D.

const Ink = preload("res://game/art/cast_rig.gd")
const STRATA := [
	# top glint, exposed top, lip, edge, block face, occlusion, crevice
	["fff0ab", "ffc464", "e48744", "b65b3f", "854047", "653345", "48253c"], # mesa
	["feffb1", "c1e86a", "76bc57", "4a8c63", "326663", "2c4154", "1c293f"], # marsh
	["ffffff", "cbeffc", "96c7eb", "6997ca", "526aa5", "41477b", "2e2c56"], # ice
	["ffc879", "ed935f", "bc6050", "915064", "63354c", "48273e", "2e1d35"], # loam
	["85ffed", "4dc8c9", "3492aa", "386a8b", "2a466b", "1e3455", "132542"], # water
	["ebf98a", "9eda56", "54af78", "3a897f", "2c6069", "23405b", "162641"], # swamp
	["ffce76", "ff744a", "c44c4b", "903c54", "60304d", "40243d", "291934"], # magma
	["f4dc9a", "dba174", "a07677", "786683", "4a4365", "302e4f", "201e39"], # ruins
	["fff0f7", "ee91ff", "ac67d7", "7758af", "4c3d82", "332a5b", "1e1b46"], # rift
]
const VEINS := {
	"stone": ["effcff", "bdd8ed", "839fb6", "536e89", "353c5a"],
	"ore": ["fff7ae", "ffc465", "ff853b", "be4d2c", "612036"],
	"crystal": ["edffff", "89faff", "41c9ff", "2270df", "2d368f"],
}
const ORES := ["stone", "ore", "crystal", "cap", "spice", "eel", "chip", "relic"]
const LIGHT := {
	"stone": Color("c4cee5"), "ore": Color("ff9851"), "cap": Color("69ffcf"),
	"spice": Color("ff644b"), "crystal": Color("35ddff"), "eel": Color("99dcff"),
	"chip": Color("8ff9f0"), "relic": Color("ffca5b"), "lava": Color("ff632f"),
	"gate": Color("ffab4c"), "water": Color("54c8ef"), "swamp": Color("a8ea69")
}
const TILE := 20
const DETAIL := 2
const FACET := 26
const FACET_TOP := 220
const FRINGE_TOP := FACET_TOP + FACET * 9
const FRINGE_SIZE := Vector2(40, 52)

static var sheet: Texture2D
static var halo: Texture2D
static var beam: Texture2D
static var vault: Texture2D
static var shade: Texture2D

var _img: Image
var _rng := RandomNumberGenerator.new()
var _grain := RandomNumberGenerator.new()
var _origin := Vector2i.ZERO


func _init() -> void:
	if sheet:
		return
	_rng.seed = 12901313
	_grain.seed = 3262190
	_img = Image.create(32 * TILE * DETAIL, (FRINGE_TOP + 52 * STRATA.size()) * DETAIL, false, Image.FORMAT_RGBA8)
	for row in STRATA.size():
		var p := _colors(STRATA[row])
		for i in range(16):
			_origin = Vector2i(TILE * i, TILE * row)
			_block(p, i)
			_sediment(p, i)
		for i in range(16):
			_origin = Vector2i(TILE * (16 + i), TILE * row)
			_face(p, i / 4)
			_face_grain(p, i / 4)
		for i in range(12):
			_origin = Vector2i(FACET * i, FACET_TOP + FACET * row)
			_extrusion(p, 1 + i / 4)
	for i in ORES.size():
		for variant in range(4):
			_origin = Vector2i((i * 4 + variant) * TILE, 9 * TILE)
			_deposit(ORES[i], variant)
			if VEINS.has(ORES[i]):
				_polish(20, 20)
	for i in range(8):
		_origin = Vector2i(i * TILE, 10 * TILE)
		_bulkhead(i)
		_polish(20, 20)
	for row in STRATA.size():
		_fringe(row)
	sheet = ImageTexture.create_from_image(_img)
	_sunlight()
	_vault()
	_img = null
	halo = _radial([0.0, 0.19, 0.43, 0.76, 1.0], [1.0, 0.7, 0.29, 0.06, 0.0])
	shade = _radial([0.0, 0.10, 0.17, 0.31, 0.51, 0.71, 1.0], [0.0, 0.03, 0.22, 0.68, 0.92, 1.0, 1.0])


func _radial(stops: Array, values: Array) -> Texture2D:
	var tex := GradientTexture2D.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops)
	var colors := PackedColorArray()
	for a in values:
		colors.append(Color(1, 1, 1, a))
	g.colors = colors
	tex.gradient = g
	tex.width = 192
	tex.height = 192
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


func _colors(hexes: Array) -> Array[Color]:
	var result: Array[Color] = []
	for hex in hexes:
		result.append(Color(hex))
	return result


func _r(x: int, y: int, w: int, h: int, col: Color) -> void:
	if w > 0 and h > 0:
		_img.fill_rect(Rect2i((_origin + Vector2i(x, y)) * DETAIL, Vector2i(w, h) * DETAIL), col)


func _fine(x: int, y: int, w: int, h: int, col: Color) -> void:
	_img.fill_rect(Rect2i(_origin * DETAIL + Vector2i(x, y), Vector2i(w, h)), col)


func _block(p: Array[Color], variant: int) -> void:
	# The horizontal seam doesn't meet its neighbour at the same height.
	# Broken seams allow the eye to follow a gallery instead of a solid grid.
	var split := _rng.randi_range(5, 16)
	var top := p[4].lerp(p[5], _rng.randf_range(0.25, 0.89))
	var foot := p[5].lerp(p[6], _rng.randf_range(0.02, 0.53))
	_r(0, 0, 20, 20, foot)
	_r(0, 0, 20, split, top)
	_r(0, split - 1, 20, 1, foot.lerp(p[6], 0.36))
	var x := _rng.randi_range(3, 15)
	var base := top.lerp(foot, 0.49)
	_r(x, 0, 20 - x, split - 2, base)
	_r(x, 0, 1, split - 2, foot)
	_r(x + 1, 1, 19 - x, 1, top)
	_r(x - 1, split - 2, 3, 1, foot)
	_r(0, split, x, 1, p[4].lerp(top, 0.36))
	_r(x, split + 1, 20 - x, 18 - split, top.lerp(foot, 0.62))
	_r(0, 0, _rng.randi_range(1, 17), 1, base)
	if variant % 4 == 0:
		# Twin facets pressed into the sediment.
		_r(2, 4, 11, 8, p[5])
		_r(4, 3, 10, 7, top)
		_r(4, 3, 10, 1, p[4].lerp(p[3], 0.17))
		_r(3, 4, 1, 6, p[4])
		_r(13, 4, 1, 7, foot)
		_r(5, 10, 7, 1, foot)
	elif variant % 4 == 1:
		# Hairline fractures in compressed basalt.
		var u := _rng.randi_range(4, 11)
		for i in range(3):
			_r(u + i * 2, i * 3, 1, 3, foot)
			_r(u + i * 2, i * 3 + 2, 3, 1, foot)
	for j in range(6):
		var u := _rng.randi_range(0, 16)
		var v := _rng.randi_range(1, 18)
		var shade_col := foot if v < split else top
		_r(u, v, _rng.randi_range(1, 4), _rng.randi_range(1, 2), shade_col)
	if variant % 5 == 1:
		_r(13, 4, 3, 1, p[3].lerp(p[4], 0.3))
		_r(11, 5, 1, 1, p[3])


func _extrusion(p: Array[Color], mask: int) -> void:
	# Orthographic extrusion in six steps. The bright top plane is visibly
	# thicker than the mineral seams and sets the direction of every ledge.
	if mask & 2:
		for i in range(6):
			_r(20 + i, 5 - i, 1, 20, p[4] if i < 3 else p[5])
			_r(20 + i, 22 - i, 1, 3, p[6])
			_r(20 + i, 6 - i, 1, 2, p[3])
		var band := _rng.randi_range(8, 14)
		_r(21, band, 2, 5, p[5])
		_r(23, band - 2, 3, 5, p[6])
		_r(21, band - 1, 2, 1, p[3])
		_r(23, band - 3, 2, 1, p[4])
	if mask & 1:
		for i in range(6):
			_r(6 - i, i, 20, 1, p[1] if i in [1, 2, 4] else p[2])
			_r(6 - i, i, 1, 1, p[3])
		var band := _rng.randi_range(5, 11)
		_r(band + 1, 1, 6, 1, p[0])
		_r(band + 5, 2, 5, 1, p[2])
		_r(band - 2, 3, 3, 1, p[1])
		_r(2, 5, _rng.randi_range(1, 6), 1, p[1])
		_r(17, 4, 3, 1, p[2])


func _face(p: Array[Color], direction: int) -> void:
	# Upper planes catch warm light. Chamfered sides are cooler, with a
	# dark lower edge for the overhang. Rims only appear next to empty space.
	match direction:
		0:
			_r(0, 0, 20, 1, p[0])
			_r(0, 1, 20, 1, p[1])
			_r(0, 2, 20, 1, p[2])
			_r(0, 3, 20, 1, p[3])
			var x := 0
			while x < 20:
				var w := mini(20 - x, _rng.randi_range(3, 10))
				var h := _rng.randi_range(0, 3)
				_r(x, 3, w, h, p[3])
				_r(x, 2, w, h, p[2])
				_r(x, 1, w, 1, p[_rng.randi_range(1, 2)])
				_r(x, 1, 1, 2 + h, p[3])
				_r(x, 4 + h, w - 1, 1, p[5])
				x += w
			_r(1, 1, 5, 1, p[0])
		1:
			_r(0, 0, 1, 20, p[2])
			_r(1, 0, 2, 20, p[3])
			_r(3, 0, 1, 20, p[4])
			var y := _rng.randi_range(4, 14)
			_r(0, y, 3, 1, p[5])
			_r(0, y + 1, 3, 1, p[2])
			_r(3, y + 2, 2, 4, p[3])
			_r(0, 0, 1, 4, p[1])
		2:
			_r(18, 0, 2, 20, p[5])
			_r(19, 0, 1, 20, p[3])
			var y := _rng.randi_range(4, 14)
			_r(16, 0, 2, y, p[5])
			_r(17, y, 3, 1, p[6])
			_r(16, y + 1, 4, 1, p[3])
			_r(19, y + 1, 1, 4, p[2])
		3:
			_r(0, 17, 20, 2, p[5])
			_r(0, 19, 20, 1, p[6])
			for i in range(4):
				var h := _rng.randi_range(1, 4)
				_r(i * 5, 20 - h, _rng.randi_range(2, 5), h, p[6])


func _deposit(kind: String, variant: int) -> void:
	if VEINS.has(kind):
		var p := _colors(VEINS[kind])
		_seam(p, variant)
		match kind:
			"ore":
				_copper(p, variant)
			"stone":
				_slate(p, variant)
			"crystal":
				var tilt := 1 if variant % 2 else -1
				_prism(6, 16, 4, 6 + variant, -2, p)
				_prism(10, 17, 6, 15 - variant, tilt * 2, p)
				_prism(15, 15, 3, 6 + variant, 2, p)
				_r(6, 16, 9, 1, p[4])
				_r(8, 16, 4, 1, p[3])
		return
	_inlay(kind, variant)


func _seam(p: Array[Color], variant: int) -> void:
	# A chipped outcrop touches the surrounding matrix on either side.
	# Dark fractures continue beyond the bright mineral inclusions.
	var angle := 1 if variant % 2 == 0 else -1
	var fracture := Color("141327")
	for i in range(10):
		var x := i * 2
		var y := 9 + (4 - i) * angle + _rng.randi_range(-1, 1)
		var n := _rng.randi_range(2, 4)
		_r(x, y + 1, 2, n + 1, fracture)
		_r(x, y + 1, 2, n - 1, p[4])
		_r(x, y, 2, 1, p[3])
		if i % 4 != 2:
			_r(x, y, 1, 1, p[1])
		if i in [1, 4, 7]:
			_r(x, y - 3, 2, 3, p[4])
			_r(x, y - 3, 1, 2, p[2])
			_r(x - 2, y - 4, 3, 1, p[4])
		if i in [2, 5, 8]:
			_r(x - 1, y + 4, 2, 1, p[3])
			_r(x, y + 4, 1, 1, p[0])


func _copper(p: Array[Color], variant: int) -> void:
	var flip := variant % 2 == 1
	for i in range(4):
		var x := 1 + i * 4
		var y := 11 - i * 2
		if flip:
			y = 5 + i * 2
		if variant >= 2:
			y += [0, -2, 2, 0][i]
		var w := _rng.randi_range(4, 6)
		var h := _rng.randi_range(4, 7)
		_r(x, y, w, h, p[4])
		_r(x + 1, y - 1, w - 2, h + 1, p[3])
		_r(x + 1, y, w - 2, h - 3, p[2])
		_r(x, y + 1, 2, h - 3, p[2])
		_r(x + 1, y - 1, 2, 2, p[1])
		_r(x + 1, y - 1, 2, 1, p[0])
		_r(x + 2, y + 1, 2, 1, p[1])
		_r(x + w - 1, y + 2, 1, h - 2, p[4])
		_r(x, y + h - 1, w, 1, Color("321e35"))
	if variant in [1, 2]:
		_r(7, 5, 6, 5, p[3])
		_r(8, 5, 4, 4, p[2])
		_r(8, 5, 4, 1, p[1])
		_r(7, 6, 2, 2, p[1])
		_r(8, 5, 2, 1, p[0])
	var u := 13 if flip else 3
	_r(u, 5, 3, 2, p[3])
	_r(u, 4, 2, 2, p[1])
	_r(u, 4, 1, 1, p[0])


func _slate(p: Array[Color], variant: int) -> void:
	var steps := [-1, 1, 0, -2]
	for i in range(3):
		var x: int = [3, 2, 5][i] + steps[(variant + i) % 4]
		var y := 5 + i * 4
		var w := _rng.randi_range(10, 13)
		_r(x, y, w, 4, p[4])
		_r(x + 1, y, w - 2, 3, p[2])
		_r(x + 2, y - 1, w - 3, 1, p[1])
		_r(x, y + 1, 3, 1, p[3])
		_r(x + w - 3, y + 1, 2, 2, p[3])
		_r(x + 1, y, 3, 1, p[0])
		_fine(x * 2 + 5, y * 2 - 2, w + 1, 1, p[0])
		_fine(x * 2 + 3, y * 2 + 4, 4, 1, p[1])
		_fine(x * 2 + 9, y * 2 + 3, 5, 1, p[3])
		if i != 1:
			_r(x + 5, y - 1, 1, 2, p[3])
			_r(x + 6, y + 1, 1, 2, p[4])


func _prism(cx: int, base: int, w: int, h: int, lean: int, p: Array[Color]) -> void:
	for i in range(h):
		var x := cx + roundi(float(lean * (h - i)) / h)
		var width := clampi(1 + 2 * i, 1, w)
		var left := x - width / 2
		_r(left - 1, base - h + i, width + 2, 1, p[4])
		_r(left, base - h + i, width, 1, p[2] if i < h - 4 else p[3])
		_r(left, base - h + i, maxi(1, width / 2), 1, p[1] if i < h - 3 else p[2])
		if i < 4:
			_r(left, base - h + i, 1, 1, p[0])
		if i > 1 and i < h - 2:
			_fine(x * 2, 2 * (base - h + i), 1, 2, p[0] if i < 5 else p[1])
			_fine(2 * (left + width) - 1, 2 * (base - h + i), 1, 2, p[3])


func _inlay(kind: String, variant: int) -> void:
	var glow: Color = LIGHT[kind]
	var dark := Color("15132a")
	var socket := dark.lerp(glow, 0.14)
	var u := variant % 3 - 1
	_r(5 + u, 4, 11, 12, socket)
	_r(3 + u, 7, 13, 6, socket)
	_r(7 + u, 3, 4, 1, glow.darkened(0.71))
	_r(5, 16, 9, 1, dark)
	_r(14, 14, 2, 2, glow.darkened(0.68))
	if kind == "relic":
		# Brass detail and stonework around the buried amulet.
		for side in [0, 1]:
			var x: int = 1 + 15 * side
			_r(x, 6, 3, 12, Color("4a3745"))
			_r(x, 6, 1, 9, Color("91614d"))
			_r(x - 1, 5, 5, 2, Color("765440"))
			_r(x - 1, 5, 5, 1, Color("f0bb68"))
			_r(x + 1, 8, 1, 2, Color("76d3c3"))
			_fine(2 * x + 2, 21, 1, 6, Color("ca8d54"))
			_fine(2 * x, 20, 5, 1, Color("85544c"))
		_r(3, 15, 14, 3, Color("68424a"))
		_r(3, 14, 14, 1, Color("ba7d44"))
	if kind == "spice":
		_r(7, 2, 1, 7, Color("489270"))
		_r(5, 4, 3, 2, Color("6bba6b"))
		_r(4, 3, 2, 1, Color("abc853"))
		_r(13, 5, 4, 1, Color("489270"))
	if kind == "chip":
		for i in [7, 10, 14]:
			_r(1, i, 18, 1, Color("7b615e"))
			_r(2, i, 2, 1, Color("ffd386"))
	if kind == "eel":
		_r(3, 6, 14, 8, Color("1b4970"))
		_r(2, 6, 16, 1, Color("328cbb"))
		_r(3, 5, 5, 1, Color("63dbf4"))
	var rows: Array = Ink.Detail.DATA[kind]
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] != ".":
				var xx := x if variant % 2 else row.length() - 1 - x
				_fine(xx + 8 + 2 * u, y + 10, 1, 1, Ink.COLORS[row[x]])
	if kind == "cap":
		_r(6 + 3 * u, 14, 1, 3, Color("67b482"))
		_r(5 + 3 * u, 13, 3, 2, Color("21958c"))
		_r(6 + 3 * u, 12, 2, 1, Color("85f4d1"))
		_r(3, 17, 12, 1, Color("286e68"))
		_r(12, 16, 4, 1, Color("78b48c"))
		_r(14, 15, 2, 2, Color("67c886"))
		_fine(10, 33, 4, 1, Color("c5f0bd"))
	if kind == "relic":
		_r(3, 14, 5, 3, Color("57394b"))
		_r(3, 13, 4, 2, Color("9a695d"))
		_r(10, 16, 5, 2, Color("39283c"))
		_r(12, 15, 6, 1, Color("b6814d"))
	for x in [2, 17]:
		var v := _rng.randi_range(3, 15)
		_r(x, v, 1, 2, glow.darkened(0.38))
		_r(x, v, 1, 1, glow)


func _bulkhead(i: int) -> void:
	var gold := i >= 4
	var p := _colors(["ffe191", "e4974a", "a45430", "502945", "311c37"] if gold else
			["ae9da4", "79697c", "50465f", "302a48", "17172e"])
	_r(0, 0, 20, 20, p[4])
	_r(0, 0, 19, 18, p[2])
	_r(1, 2, 17, 15, p[3])
	_r(0, 0, 19, 1, p[0])
	_r(0, 1, 19, 2, p[1])
	_r(1, 4, 1, 12, p[1])
	_r(3, 16, 15, 1, p[4])
	_r(4, 6, 12, 8, p[4])
	_r(5, 5, 10, 10, p[4])
	if gold:
		_r(6, 9, 8, 2, p[1])
		_r(9, 6, 2, 8, p[1])
		_r(7, 7, 6, 6, p[1])
		_r(8, 8, 4, 4, p[0])
	else:
		_r(5, 7, 10, 6, p[3])
		_r(6, 6, 8, 8, p[3])
		_r(6, 6, 7, 1, p[2])
		_r(7, 8, 6, 2, p[4])
		if i % 2 == 0:
			_r(8, 10, 2, 2, p[4])
		else:
			_r(11, 10, 2, 3, p[4])

func _sunlight() -> void:
	_img = Image.create(72 * DETAIL, 204 * DETAIL, false, Image.FORMAT_RGBA8)
	_origin = Vector2i.ZERO
	for y in range(0, 204, 2):
		var edge := int(y * 0.117)
		var a := pow(1 - float(y) / 204, 1.45) * 0.38
		_r(26 - edge, y, 20 + 2 * edge, 2, Color(1, 0.94, 0.61, a * 0.42))
		_r(27 - edge / 2, y, 18 + edge, 2, Color(1, 0.94, 0.68, a * 0.72))
		_r(29 - edge / 3, y, 4 + edge / 3, 2, Color(1, 0.96, 0.71, a))
		_r(42 + edge / 2, y, 2, 2, Color(1, 0.93, 0.65, a))
	beam = ImageTexture.create_from_image(_img)


func _fringe(zone: int) -> void:
	var p := _colors(STRATA[zone])
	var colors := [
		["ffdf87", "ec9858", "934245", "512d44", "37213a"],
		["edff96", "a2dd68", "52a75c", "266353", "18444a"],
		["d9faff", "a5e6ff", "649bd3", "445985", "2d3055"],
		["adffcc", "54eac0", "2b9e8b", "225a64", "163347"],
		["abfcfa", "5ad7e8", "3496c1", "26517c", "132843"],
		["f8ff9d", "c6e655", "6ba751", "33655e", "163d50"],
		["ffda7a", "ff8a45", "c94743", "743049", "3b203a"],
		["ffd493", "e9995f", "926055", "513448", "2d223d"],
		["f8baff", "da72eb", "984dd8", "60358e", "322454"],
	]
	var gem := _colors(colors[zone])
	for i in range(16):
		_origin = Vector2i(i * 40, FRINGE_TOP + zone * 52)
		if i < 4:
			_herbs(gem, i)
		elif i < 8:
			if zone in [1, 3, 5]:
				_umbrellas(gem, zone)
			else:
				_crags(gem, zone == 6)
		elif i < 12:
			_dangling(gem, p, zone, i)
		else:
			_ridge(p)


func _herbs(p: Array[Color], variant: int) -> void:
	for i in range(6):
		var x := 11 + i * 3
		var h := _rng.randi_range(2, 8)
		var d := 1 if i % 2 else -1
		_r(x, 52 - h, 2, h, p[3])
		_r(x, 52 - h, 1, h / 2 + 1, p[2])
		_r(x + d, 51 - h, 2, 3, p[2])
		_fine(2 * x - d, 2 * (50 - h), 1, 3, p[1])
		if i % 3 == variant:
			_r(x - 1, 50 - h, 4, 2, p[1])
			_r(x, 49 - h, 2, 1, p[0])
	_r(11, 50, 6, 2, p[3])
	_r(14, 49, 3, 2, p[2])


func _umbrellas(p: Array[Color], zone: int) -> void:
	var shade := Color("ca628a") if zone == 5 else p[2]
	for i in range(3):
		var x := [13, 23, 20][i] as int
		var h := _rng.randi_range(15, 23) if i == 1 else _rng.randi_range(6, 12)
		var w := 7 if i == 1 else 4
		_r(x - 1, 52 - h, 4, h, p[4])
		_r(x, 52 - h, 1, h - 2, p[2])
		_r(x - w, 52 - h, 2 * w, 3, p[4])
		_r(x - w + 1, 51 - h, 2 * w - 2, 4, shade)
		_r(x - w + 3, 49 - h, 2 * w - 6, 3, shade)
		_r(x - w + 2, 50 - h, 3, 2, p[1])
		_r(x + 1, 51 - h, 2, 1, p[0])
		_r(x - w + 2, 54 - h, 2 * w - 4, 1, p[0])
		for k in range(-w + 2, w - 1, 2):
			_fine(2 * (x + k), 2 * (54 - h), 1, 3, p[1])
		_fine(2 * x - 2, 2 * (49 - h), 3, 1, p[1])
		_fine(2 * x + 4, 2 * (53 - h), 2, 1, p[0])
	_r(12, 49, 8, 3, p[4])
	_r(23, 47, 6, 5, p[4])
	_r(23, 47, 4, 1, p[2])


func _crags(p: Array[Color], smolder: bool) -> void:
	for i in range(4):
		var x := 10 + 6 * i
		var height := _rng.randi_range(6, 26)
		var lean := _rng.randi_range(-4, 4)
		for j in range(0, height, 2):
			var w := 2 + (height - j) / 4
			var u := x + j * lean / height
			_r(u - w / 2, 50 - j, w, 2, p[4])
			_r(u - w / 2, 50 - j, maxi(1, w / 3), 2, p[3])
			if j > height * 0.58:
				_r(u - w / 2, 50 - j, 1, 2, p[2])
		if smolder:
			_r(x + lean, 51 - height, 1, 2, p[0])
	_r(8, 50, 25, 2, p[4])


func _dangling(p: Array[Color], stone: Array[Color], zone: int, variant: int) -> void:
	# Ceiling stalactites curl into bioluminescent hanging roots in moist strata.
	for i in range(5):
		var x := 10 + i * 4
		var h := _rng.randi_range(3, 10)
		_r(x, 0, 5, h, stone[6])
		_r(x + 1, 0, 2, h + 4, stone[6])
		_r(x, 1, 1, h - 2, stone[5])
	if zone in [1, 3, 4, 5] and variant != 11:
		for j in range(3):
			var x := 13 + j * 7
			var h := _rng.randi_range(15, 42)
			var side := 1 if j % 2 else -1
			_r(x, 3, 2, h, p[4])
			_r(x, 4, 1, h - 1, p[3])
			for y in range(7, h, 5):
				_r(x - 1 + side, y, 4, 2, p[3])
				_r(x - 1 + side * 2, y + 2, 3, 2, p[2])
				_fine(2 * (x + side * 2), 2 * (y + 2), 2, 1, p[1])
				_fine(2 * (x + side * 3), 2 * (y + 3), 1, 3, p[2])
				side *= -1
			_r(x - 1, h + 1, 4, 3, p[2])
			_r(x, h + 3, 2, 2, p[1])
			_r(x, h + 5, 1, 1, p[0])
	else:
		for i in range(3):
			var x := 13 + i * 6
			var h := _rng.randi_range(7, 24)
			_r(x, 3, 4, h / 2, stone[6])
			_r(x + 1, 4, 2, h, stone[6])
			_r(x, h / 2 + 1, 1, h / 2, stone[4])
			if i == 1:
				_r(x + 1, h + 3, 2, 1, p[2])


func _ridge(p: Array[Color]) -> void:
	for i in range(5):
		var x := i * 5 + 8
		var h := _rng.randi_range(3, 15)
		if i == 2:
			h += 9
		var edge: Color = p[5].darkened(0.04)
		var face: Color = p[6].lightened(0.025)
		_r(x - 3, 52 - h, 10, h, face)
		_r(x + 3, 52 - h, 4, h, edge)
		_r(x - 3, 51 - h, 9, 2, p[4].darkened(0.13))
		_r(x - 1, 49 - h, 8, 2, p[5])
		_r(x, 50 - h / 2, 2, 2, p[6])


func _circle(cx: int, cy: int, radius: int, col: Color) -> void:
	var r := radius * DETAIL
	for y in range(-r, r + 1):
		var width := roundi(sqrt(r * r - y * y))
		_fine(cx * DETAIL - width, cy * DETAIL + y, width * 2 + 1, 1, col)


func _vault() -> void:
	_img = Image.create(340 * DETAIL, 160 * DETAIL, false, Image.FORMAT_RGBA8)
	_origin = Vector2i.ZERO
	var stone := _colors(["bb8863", "805859", "513653", "302645", "201d3a", "12142c"])
	var brass := _colors(["ffc66e", "ed9f57", "ab6242", "804043", "4b2b45", "231933"])
	for y in range(0, 160, 2):
		_r(0, y, 340, 2, Color("12112d").lerp(Color("30385a"), sin(PI * y / 160.0)))
	for i in range(490):
		var x := _rng.randi_range(0, 338)
		var y := _rng.randi_range(0, 148)
		_r(x, y, 1, 1, Color("414a71") if i % 10 else Color("72789b"))
	for side in [-1, 1]:
		for column in range(3):
			var x: int = 170 + (66 + column * 39) * side - 10
			_r(x, 0, 20, 160, stone[5])
			_r(x + 2, 0, 17, 160, stone[4])
			_r(x + 1, 0, 3, 160, stone[3])
			_r(x + 6, 0, 2, 160, stone[5])
			_r(x + 15, 0, 3, 160, stone[3])
			_r(x - 4, 0, 28, 10, stone[3])
			_r(x - 5, 9, 30, 3, stone[2])
			_r(x - 3, 12, 26, 3, stone[5])
			_r(x + 8, 17, 4, 13, brass[4])
			_r(x + 9, 18, 1, 10, brass[2])
			_r(x - 3, 36, 26, 8, stone[2])
			_r(x - 4, 35, 28, 2, stone[1])
			_r(x - 5, 42, 30, 2, brass[2])
			_r(x - 1, 44, 22, 3, stone[5])
			_r(x + 9, 50, 2, 59, brass[3])
			_r(x + 6, 49, 8, 13, brass[4])
			_r(x + 8, 51, 4, 8, brass[0])
			_r(x + 6, 59, 8, 1, brass[1])
			for j in range(4):
				var h := 70 + j * 9
				_r(x + 7, h + 2, 6, 3, stone[4])
				_r(x + 6, h + 1, 4, 1, brass[3])
				_r(x + 12, h, 1, 4, brass[3])
			for j in range(4):
				_r(x - 1 - j * 2, 118 + j * 10, 22 + j * 4, 10, stone[4])
				_r(x - 1 - j * 2, 118 + j * 10, 22 + j * 4, 2, stone[2])
				_r(x + 4 - j * 2, 120 + j * 10, 2, 7, stone[3])
		for i in range(15):
			var x: int = 170 + side * (61 + 6 * i)
			var y := 23 + int(8 * sin(i * 0.45))
			_r(x - 3, y, 7, 2, stone[5])
			if i % 4 == 2:
				_r(x, y, 1, 8, brass[3])
				_r(x - 1, y + 7, 3, 3, brass[1])
	# The glyph bands and clockwork are part of the masonry, drawn once.
	var bands := [[65, stone[5]], [62, brass[3]], [61, brass[4]], [58, brass[2]],
			[56, brass[4]], [52, brass[2]], [50, stone[5]], [47, brass[3]], [46, stone[5]]]
	for band in bands:
		_circle(170, 76, band[0], band[1])
	for i in range(120):
		var n := Vector2.from_angle(TAU * i / 120.0)
		var q := Vector2i((n * 54).round()) + Vector2i(170, 76)
		_r(q.x, q.y, 1, 1, brass[1] if i % 5 == 0 else brass[3])
		if i % 5 == 0:
			q = Vector2i((n * 60).round()) + Vector2i(170, 76)
			_r(q.x - 1, q.y - 1, 3, 3, brass[2])
		if i % 15 == 0:
			_circle(q.x, q.y, 5, stone[5])
			_circle(q.x, q.y, 4, brass[2])
			_circle(q.x, q.y, 3, brass[4])
			_circle(q.x, q.y, 2, brass[1])
	for i in range(190):
		var a := _rng.randf_range(0.0, TAU)
		var d := _rng.randf_range(7.0, 45.0)
		_r(170 + int(d * cos(a)), 76 + int(d * sin(a)), 1, 1, stone[1] if i % 8 == 0 else stone[3])
	# A star map engraved in the centre signals where the energy came from.
	for i in range(140):
		var a := TAU * i / 140.0
		var orbit := Vector2(cos(a) * 40, sin(a) * 13).rotated(-0.44)
		_r(170 + int(orbit.x), 76 + int(orbit.y), 2, 1, brass[3])
	_circle(170, 76, 22, brass[3])
	_circle(170, 76, 20, Color("673143"))
	_circle(175, 74, 17, stone[5])
	_circle(173, 75, 16, stone[5])
	for i in range(46):
		var a := TAU * i / 46.0
		_r(170 + int(cos(a) * 33), 76 + int(sin(a) * 33), 1, 1, brass[2])
	for i in range(7):
		var x := 50 + i * 12
		var y := 154 - i * 5
		_r(x, y, 340 - x * 2, 5, stone[5])
		_r(x, y, 340 - x * 2, 1, stone[2])
		_r(x + 2, y + 1, 7, 1, stone[1])
		_r(x + 10, y + 1, 3, 4, stone[3])
		_r(326 - x, y + 1, 3, 4, stone[3])
	for j in range(120):
		var n := Vector2.from_angle(TAU * j / 120)
		var q := Vector2i((n * 97).round()) + Vector2i(340, 152)
		_fine(q.x, q.y, 2 if j % 5 == 0 else 1, 1, brass[2])
	for k in range(50):
		var x := _grain.randi_range(0, 674)
		var y := _grain.randi_range(0, 230)
		_fine(x, y, 2, 1, stone[2])
	vault = ImageTexture.create_from_image(_img)

func _polish(w: int, h: int) -> void:
	# Catch the light on upper and left-facing subpixel edges. Leave the
	# broad colour planes intact so small deposits remain easy to identify.
	var origin := _origin * DETAIL
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var p := origin + Vector2i(x, y) * DETAIL
			var centre := _img.get_pixelv(p + Vector2i.ONE)
			if centre.a == 0.0:
				continue
			var above := _img.get_pixelv(p - Vector2i(0, 1))
			var left := _img.get_pixelv(p - Vector2i(1, 0))
			if above.v < centre.v - 0.1:
				_fine(x * 2, y * 2, 2, 1, centre.lightened(0.18))
			if left.v < centre.v - 0.12:
				_fine(x * 2, y * 2, 1, 2, centre.lightened(0.10))


func _sediment(p: Array[Color], variant: int) -> void:
	for i in range(9):
		var x := _grain.randi_range(2, 30)
		var y := _grain.randi_range(2, 37)
		var n := _grain.randi_range(2, 8)
		var base := _img.get_pixelv(_origin * DETAIL + Vector2i(x, y))
		_fine(x, y, n, 1, base.lerp(p[3], 0.25))
		_fine(x + 1, y + 1, n / 2, 1, base.lerp(p[6], 0.48))
		if i % 3 == 0:
			_fine(x - 1, y, 1, 1, p[3].lerp(base, 0.41))
	if variant % 3 == 2:
		var x := _grain.randi_range(14, 24)
		var y := _grain.randi_range(3, 16)
		var dx := -1 if variant % 2 else 1
		for i in range(4 + variant % 3):
			_fine(x, y, 1, 4, p[6])
			_fine(mini(x, x + 2 * dx), y + 3, 3, 1, p[6])
			_fine(mini(x, x + 2 * dx) + 1, y + 2, 2, 1, p[4])
			x += 2 * dx
			y += 3


func _face_grain(p: Array[Color], direction: int) -> void:
	if direction == 0:
		_fine(0, 0, 40, 1, p[0])
		for i in range(6):
			var x := _grain.randi_range(1, 37)
			var y := _grain.randi_range(2, 8)
			_fine(x, y, 2, 1, p[1] if i % 2 else p[3])
	elif direction < 3:
		var x := 0 if direction == 1 else 39
		var c := p[1] if direction == 1 else p[2]
		for i in range(4):
			_fine(x, _grain.randi_range(0, 32), 1, 4, c)
	else:
		for i in range(6):
			_fine(_grain.randi_range(0, 34), _grain.randi_range(34, 38), 4, 1, p[5])
