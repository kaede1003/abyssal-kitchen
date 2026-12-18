extends RefCounted
## One continuous rock substrate, a shared edge atlas and a sheet of joined
## mineral inclusions. No inventory icons are used for in-ground resources.

# At 3× display scale one physical sample lands exactly on an atlas
# boundary every three pixels. A 1/64-texel bias makes the tie deterministic
# across camera translations, without shifting a visible game pixel.
const BIAS := Vector2(0.015625, 0.015625)
const CONTACT = preload("res://game/art/strata/contact.png")
const MATRIX = preload("res://game/art/strata/matrix.png")
const OUTCROPS = preload("res://game/art/strata/outcrops.png")
const TERRAIN := [
	Color("758198"), Color("739991"), Color("be8777"), Color("e08a65"), Color("739576"),
	Color("567b9c"), Color("65769a"), Color("91649c"), Color("829ece"), Color("496aa8"),
	Color("755daa"), Color("8d5479"), Color("637f77"), Color("626990"), Color("946881"),
	Color("a25f68"), Color("7463b8")
]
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
			# Chiselled coves and beveled flutes. Fine metal catches light
			# on the same side as each column's recessed lamp.
			for ledge in [2,8,36,42,119,129,139,149]:
				var half:=12 if ledge<120 else 14
				_fine((x+10-half)*2,ledge*2,4*half,1,stone[3].lerp(brass[1],.47))
				_fine((x+10-half)*2,ledge*2+1,4*half,1,stone[4])
			for j in [3,5,13,16]:
				var glow:=stone[3].lerp(brass[1],.16 if j in [3,13] else .06)
				_fine((x+j)*2,30,1,40,glow)
				_fine((x+j)*2,94,1,142,glow)
				_fine((x+j)*2+1,94,1,142,stone[5])
			for j in range(11):
				var n:=absi(5-j)
				_fine((x+10)*2-5+n,8+j,11-n*2,1,brass[3])
				if n<4:_fine((x+10)*2-3+n,8+j,7-n*2,1,stone[5])
			_fine((x+10)*2,12,1,3,brass[1])
			for j in range(5):
				for rank in [-1,1]:
					_r(x+10+(5-j)*rank,60+j,1,1,brass[2])
					_r(x+10+(5-j)*rank,51-j,1,1,brass[3])
		# Continuous paired chains with tiny suspended weights.
		for segment in 2:
			for i in 79:
				var x:int=340+side*(132+78*segment+i)
				var y:=38+roundi(19.0*sin(i*PI/78))
				_fine(x,y,1,3,stone[5])
				_fine(x,y,1,1,brass[2] if i%5<2 else brass[4])
				if i in [19,39,59]:
					var drop:=10 if i!=39 else 16
					_fine(x,y+2,1,drop,brass[3])
					_fine(x-1,y+drop,3,3,brass[1])
					_fine(x,y+drop,1,2,brass[0])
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
	for i in range(16):
		var x := _grain.randi_range(2, 31)
		var y := _grain.randi_range(2, 37)
		var n := _grain.randi_range(2, 7)
		var base := _img.get_pixelv(_origin * DETAIL + Vector2i(x, y))
		_fine(x, y, n, 1, base.lerp(p[3], 0.28))
		_fine(x + 1, y + 1, maxi(1, n / 2), 1, base.lerp(p[6], 0.52))
		if i % 3 == 0:
			_fine(x - 1, y, 1, 1, p[2].lerp(base, 0.35))
		if i % 5 == 0:
			_fine(x + n / 2, y - 1, 1, 1, p[1].lerp(base, 0.55))
	if variant % 3 == 2:
		var x := _grain.randi_range(12, 24)
		var y := _grain.randi_range(3, 16)
		var dx := -1 if variant % 2 else 1
		for i in range(5 + variant % 3):
			_fine(x, y, 1, 4, p[6])
			_fine(mini(x, x + 2 * dx), y + 3, 3, 1, p[6])
			_fine(mini(x, x + 2 * dx) + 1, y + 2, 2, 1, p[3].lerp(p[4], 0.45))
			x += 2 * dx
			y += 3


func _face_grain(p: Array[Color], direction: int) -> void:
	if direction == 0:
		_fine(0, 0, 40, 1, p[0])
		_fine(0, 1, 40, 1, p[1].lerp(p[0], 0.35))
		for i in range(12):
			var x := _grain.randi_range(1, 36)
			var y := _grain.randi_range(2, 9)
			_fine(x, y, _grain.randi_range(1, 3), 1, p[0] if i % 4 == 0 else (p[1] if i % 2 else p[3]))
			if i % 3 == 0:
				_fine(x, y + 1, 2, 1, p[5])
	elif direction < 3:
		var x := 0 if direction == 1 else 39
		var inner := 1 if direction == 1 else 38
		var c := p[1] if direction == 1 else p[2]
		for i in range(7):
			var ry := _grain.randi_range(0, 33)
			_fine(x, ry, 1, 4, c)
			_fine(inner, ry + 1, 1, 2, p[3] if direction == 1 else p[5])
	else:
		for i in range(10):
			var rx := _grain.randi_range(0, 34)
			var ry := _grain.randi_range(33, 38)
			_fine(rx, ry, _grain.randi_range(2, 5), 1, p[5] if i % 2 else p[6])

const PORTS := [
	Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN,
	Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)
]
const GRAIN := Vector2(40, 40)
const PLATE := Vector2i(20, 12)
const SUBDIV := 5
var _bed: ArrayMesh
var _pattern := PackedInt32Array()


static func source_at(cell: Vector2i, kind: int, seed_id: int, layer: int) -> Rect2:
	# Plates wrap at both edges. Every adjoining cell uses the next
	# piece of the same field, including at negative world coordinates.
	var x := posmod(cell.x + hash(Vector2i(seed_id, kind + 71)), PLATE.x)
	var y := posmod(cell.y + hash(Vector2i(kind + 43, seed_id)), PLATE.y)
	var base := Vector2i(kind % 4, kind / 4 * 3 + layer) * PLATE
	return Rect2(Vector2(base + Vector2i(x, y)) * GRAIN + BIAS, GRAIN)


static func interior(links: int, uv: Vector2) -> float:
	# Distance to the nearest exposed edge or inward notch of the whole
	# deposit. The same distance is obtained from either side of a cell
	# boundary. Diagonal-only contact leaves enough mother rock showing.
	var d := 1.0
	if not links & 1: d = minf(d, uv.x)
	if not links & 2: d = minf(d, 1.0 - uv.x)
	if not links & 4: d = minf(d, uv.y)
	if not links & 8: d = minf(d, 1.0 - uv.y)
	if not links & 16: d = minf(d, uv.length())
	if not links & 32: d = minf(d, uv.distance_to(Vector2.RIGHT))
	if not links & 64: d = minf(d, uv.distance_to(Vector2.DOWN))
	if not links & 128: d = minf(d, uv.distance_to(Vector2.ONE))
	return d


static func concentration(cell: Vector2i, links: int, uv: Vector2, kind: int, seed_id: int) -> Vector3:
	var p := Vector2(cell) + uv
	var depth := interior(links, uv)
	depth *= 1.0 + 0.23 * sin(0.81 * p.x + 2.1 * p.y + seed_id % 11) + 0.14 * sin(4.2 * p.x - 1.9 * p.y + kind)
	# Small fragments reach the rim, while larger exposed faces are
	# confined to deeper pockets. Thinner organic mats retain their caps.
	var core := 0.52 if kind >= 2 else 0.69
	return Vector3(smoothstep(0.0, 0.23, depth) * 0.73, smoothstep(0.05, 0.43, depth),
			smoothstep(0.09, core, depth))


static func material_band(c: CanvasItem, box: Rect2, kind: int, joints: int,
		cell: Vector2i, seed_id: int) -> void:
	# Small-scale chart. Use the same rock sample as the expedition.
	var tint := concentration(cell, joints, Vector2(0.5, 0.5), kind, seed_id)
	for layer in 3:
		c.draw_texture_rect_region(OUTCROPS, box, source_at(cell, kind, seed_id, layer),
				Color(1, 1, 1, tint[layer]))


static func _sample_key(b) -> int:
	# Nine horizontal bits cover the widest continental seed. Reserve three
	# for the resource species and eight for its visible neighbourhood.
	return (b.cell.y * 512 + b.cell.x + 256) * 2048 + b.deposit * 256 + b.visible_joints


func ore_field(c: CanvasItem, cam: Vector2, minerals: Array, seed_id: int) -> void:
	var key := PackedInt32Array([seed_id])
	for b in minerals:
		key.append(_sample_key(b))
	if key != _pattern:
		_pattern = key
		_bed = _assemble(minerals, seed_id)
	if _bed != null:
		c.draw_mesh(_bed, OUTCROPS, Transform2D(0.0, -cam))


# All layers of a cell share the same footprint. Retain only the previous
# viewport's samples so a one-cell pan rebuilds the entering strip.
class Inclusion:
	var xy := PackedVector2Array()
	var uv: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	var rgba: Array[PackedColorArray] = [PackedColorArray(), PackedColorArray(), PackedColorArray()]


var _samples: Dictionary = {}
var _indices := PackedInt32Array()
var _world_seed := 0


func _inclusion(b, seed_id: int) -> Inclusion:
	var patch := Inclusion.new()
	var cell: Vector2i = b.cell
	var kind: int = b.deposit
	var start := source_at(cell, kind, seed_id, 0).position
	var scale := OUTCROPS.get_size()
	for y in SUBDIV + 1:
		for x in SUBDIV + 1:
			var f := Vector2(x, y) / SUBDIV
			var cover := concentration(cell, b.visible_joints, f, kind, seed_id)
			patch.xy.append(b.origin + f * 20)
			for layer in 3:
				var pos := start + (f + Vector2(0, layer * PLATE.y)) * GRAIN
				patch.uv[layer].append(pos / scale)
				patch.rgba[layer].append(Color(1, 1, 1, cover[layer]))
	return patch


func _triangles(count: int) -> PackedInt32Array:
	var side := SUBDIV + 1
	var length := SUBDIV * SUBDIV * 6
	var old := _indices.size() / length
	# Keep the largest requested index pattern. Offsets only depend on the
	# number of cells, never on which minerals have been discovered.
	if old < count:
		_indices.resize(count * length)
		var pos := old * length
		for n in range(old, count):
			for y in SUBDIV:
				for x in SUBDIV:
					var i := n * side * side + y * side + x
					_indices[pos] = i
					_indices[pos + 1] = i + 1
					_indices[pos + 2] = i + side + 1
					_indices[pos + 3] = i
					_indices[pos + 4] = i + side + 1
					_indices[pos + 5] = i + side
					pos += 6
	if count * length == _indices.size():
		return _indices
	return _indices.slice(0, count * length)


func _assemble(minerals: Array, seed_id: int) -> ArrayMesh:
	if minerals.is_empty():
		_samples.clear()
		return null
	if _world_seed != seed_id:
		_samples.clear()
		_world_seed = seed_id
	# Cells whose visible neighbourhood changed receive a new field.
	# Unchanged cells keep all original grain positions after a cut.
	var current: Dictionary = {}
	var patches: Array[Inclusion] = []
	for b in minerals:
		var key := _sample_key(b)
		var patch: Inclusion = _samples.get(key)
		if patch == null:
			patch = _inclusion(b, seed_id)
		current[key] = patch
		patches.append(patch)
	_samples = current
	var xy := PackedVector2Array()
	var uv := PackedVector2Array()
	var rgba := PackedColorArray()
	for layer in 3:
		for patch in patches:
			xy.append_array(patch.xy)
			uv.append_array(patch.uv[layer])
			rgba.append_array(patch.rgba[layer])
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = xy
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_COLOR] = rgba
	data[Mesh.ARRAY_INDEX] = _triangles(minerals.size() * 3)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh


static func pressure_rock(column: int, seed_id: int) -> Rect2:
	# A pressure stone only moves vertically. Its grain therefore remains
	# the same from the first warning to impact, even after a save/reload.
	var variant := posmod(9 * column + 5 * seed_id, 16)
	return Rect2(Vector2(variant * 40, 640) + BIAS, GRAIN)
