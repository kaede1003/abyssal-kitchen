extends RefCounted
## Cave visuals in native 480×270 art pixels. The foreground pass is drawn
## over the characters, keeping the waterline visible when submerged.

const Atlas = preload("res://game/world/cavern_atlas.gd")
const Depth = preload("res://game/world/cavern_depth.gd")
const Vista = preload("res://game/art/vista.gd")
const TILE := 20
const BLOCK := Vector2(20, 20)
const LIQUID := {
	"water": [Color("b2fff6"), Color("58d4ef"), Color("178dc8"), Color("135894")],
	"swamp": [Color("edff8d"), Color("a4e251"), Color("498354"), Color("205051")],
	"lava": [Color("fff4a1"), Color("ffbc44"), Color("f56027"), Color("a12a34")],
}
const MOTES := [
	Color("ffdc8c"), Color("dbffb6"), Color("e8faff"), Color("78fdd6"),
	Color("77e4ff"), Color("d0fa78"), Color("ff9555"), Color("ffd088"), Color("ffc2fb"),
]

var _atlas := Atlas.new()
var _depth := Depth.new()
var _cache_key := Vector2i(-1000, 0)
var _known := {}
var _lights: Array[Block] = []
var _land: Array[Block] = []
var _water: Array[Block] = []
var _rear: Array[Block] = []


class Block:
	var origin: Vector2
	var kind: String
	var zone: int
	var variation: int
	var above: bool
	var left: bool
	var right: bool
	var below: bool
	var upper_growth := -1
	var lower_growth := -1
	var deposit := -1
	var fluid := false
	var back := 0
	var facet := Rect2()


func render(mine, c: CanvasItem, cam: Vector2, player: Vector2, t: float) -> void:
	_depth.paint(c, cam)
	_haze(c, cam, t, mine.biome)
	if cam.y < 0:
		c.draw_set_transform(Vector2(0, -206 - cam.y))
		Vista.land(c, t, mine.biome, cam.x, 0.0, mine.seed_id, false)
		c.draw_set_transform(Vector2.ZERO)
	_cache(mine, cam)
	_relief(c, cam)
	var altar := Vector2(mine.gate * TILE) + Vector2(10, 96) - cam
	if absf(altar.x - 240) < 440 and absf(altar.y - 135) < 245:
		_sanctum(c, altar, t)
	if cam.y < 204:
		_daylight(mine, c, cam, t)
	for block in _land:
		var at := block.origin - cam
		if block.upper_growth >= 0:
			_fringe(c, at + Vector2(-8, -56), block.zone, block.upper_growth)
		if block.lower_growth >= 0:
			_fringe(c, at + Vector2(-10, 20), block.zone, block.lower_growth)
	for pool in _water:
		_liquid(c, pool.origin - cam, pool.kind, pool.variation, t, pool.above)
	for block in _land:
		if block.facet.size.x > 0:
			var at := block.origin - cam - Vector2(0, Atlas.FACET - TILE)
			c.draw_texture_rect_region(Atlas.sheet, Rect2(at, block.facet.size), Rect2(block.facet.position * Atlas.DETAIL, block.facet.size * Atlas.DETAIL))
	for block in _land:
		var at := block.origin - cam
		if block.kind == "bedrock" or block.kind == "gate":
			_slab(c, at, block.kind, block.variation)
		else:
			_terrain(c, at, block)
	var pos := (player - cam).round() - Vector2(0, 10)
	var blind := clampf(player.y / 330.0, 0, 1)
	if blind > 0.0:
		c.draw_texture_rect(Atlas.shade, Rect2(pos - Vector2(540, 540), Vector2(1080, 1080)),
				false, Color(0.024, 0.036, 0.115, 0.66 * blind))
		_glow(c, pos, 82, Color("ffce84"), 0.14 + 0.012 * sin(t * 3))
		# Exposed mineral facets stay legible in the lantern's falloff.
		for block in _land:
			if block.deposit >= 0:
				var at := block.origin - cam
				var d := pos.distance_to(at + Vector2(10, 10))
				var reflectance := 0.48 if block.deposit < 2 else 0.27
				var strength := clampf((d - 64) / 151, 0, 1) * reflectance * blind
				if strength > 0.02:
					_piece(c, at, block.deposit * 4 + block.variation % 4, 9, Color(1, 1, 1, strength))
	_emit(c, cam, t)
	_dust(mine, c, cam, t)


func foreground(_mine, c: CanvasItem, cam: Vector2, _player: Vector2, t: float) -> void:
	for pool in _water:
		var p := pool.origin - cam
		var palette: Array = LIQUID[pool.kind]
		var opaque := 0.44 if pool.kind == "lava" else 0.25
		_r(c, p, 0, 0, 20, 20, Color(palette[2], opaque))
		if pool.above:
			_r(c, p, 0, 0, 20, 1, Color(palette[0], 0.84))
			var drift := roundf(5 * sin(t * 2.9 + pool.origin.x))
			c.draw_rect(Rect2(p + Vector2(6 + drift, 1.5), Vector2(6, 0.5)), Color(palette[0], 0.8))
			c.draw_rect(Rect2(p + Vector2(7 - drift, 4.5), Vector2(4, 0.5)), Color(palette[0], 0.46))


func _r(c: CanvasItem, p: Vector2, x: int, y: int, w: int, h: int, color: Color) -> void:
	c.draw_rect(Rect2(p + Vector2(x, y), Vector2(w, h)), color)


func _piece(c: CanvasItem, p: Vector2, column: int, row: int, tint: Color = Color.WHITE) -> void:
	c.draw_texture_rect_region(Atlas.sheet, Rect2(p, BLOCK), Rect2(Vector2(column, row) * TILE * Atlas.DETAIL, BLOCK * Atlas.DETAIL), tint)


func _zone(y: int, biome: int) -> int:
	if y < 2:
		return biome
	if y < 9:
		return 3
	if y < 20:
		return 4
	if y < 32:
		return 5
	if y < 44:
		return 6
	if y < 56:
		return 7
	return 8


func invalidate(x: int, y: int) -> void:
	# A removed voxel can expose four faces and two vertical plant sites.
	_cache_key = Vector2i(-1000, 0)
	for dx in [-2, -1, 1, 2]:
		_known.erase(Vector2i(x + dx, y))
	for v in range(y - 2, y + 3):
		_known.erase(Vector2i(x, v))


func _cache(mine, cam: Vector2) -> void:
	# Rebuild this compact slice only on entering a new tile or excavating.
	var key := Vector2i((cam / TILE).floor())
	if key == _cache_key:
		return
	_cache_key = key
	_land.clear()
	_rear.clear()
	_water.clear()
	_lights.clear()
	for y in range(maxi(0, key.y - 2), key.y + 17):
		for x in range(key.x - 1, key.x + 26):
			var cell := Vector2i(x, y)
			if not _known.has(cell):
				_known[cell] = _make_block(mine, x, y)
			var block: Block = _known[cell]
			if block == null:
				continue
			if block.back:
				_rear.append(block)
			if block.kind == "air":
				continue
			if block.fluid:
				_water.append(block)
				if block.above:
					_lights.append(block)
			else:
				_land.append(block)
				if block.kind == "gate" or (block.deposit >= 0 and block.kind != "stone"):
					_lights.append(block)


func _make_block(mine, x: int, y: int) -> Block:
	var kind: String = mine.tile(x, y)
	var mask3d: int = mine.volume.column(x, y)
	if kind == "air" and not mask3d:
		return null
	var b := Block.new()
	var h := absi(hash(Vector3i(x, y, mine.seed_id)))
	b.origin = Vector2(x * TILE, y * TILE)
	b.variation = h
	b.kind = kind
	b.zone = _zone(y + (1 if y > 2 and h % 6 == 0 else 0), mine.biome)
	if LIQUID.has(kind):
		b.above = mine.tile(x, y - 1) != kind
		b.fluid = true
		return b
	b.above = not mine.solid(x, y - 1)
	b.left = not mine.solid(x - 1, y)
	b.right = not mine.solid(x + 1, y)
	b.below = not mine.solid(x, y + 1)
	# Do not cover the open portion of a narrow one-block passage.
	var pocket := kind == "air" and not b.above and not b.right
	var narrow: bool = (b.right and mine.solid(x + 2, y)) or (b.above and mine.solid(x, y - 2))
	if pocket or (kind != "air" and (b.above or b.right) and not narrow):
		for z in range(6, 2, -1):
			if mask3d & (1 << z):
				b.back = z
				break
	if kind == "air":
		return b
	if kind != "gate" and kind != "bedrock":
		b.deposit = Atlas.ORES.find(kind)
		if b.above and h % 5 != 1 and mine.tile(x, y - 1) == "air":
			var tall: bool = y > 0 and mine.tile(x, y - 2) == "air"
			var group := 0
			if tall and h % 7 in [1, 4]:
				group = 4
			elif tall and h % 3 == 1:
				group = 12
			b.upper_growth = group + (h >> 7) % 4
		if b.below and mine.tile(x, y + 1) == "air" and mine.tile(x, y + 2) == "air":
			if (h % 4 in [1, 2] and y < 42) or (h % 4 == 1 and y > 53):
				b.lower_growth = 8 + (h >> 4) % 4
	var mask := int(b.above) + 2 * int(b.right)
	if mask > 0:
		var tex_x := ((mask - 1) * 4 + h % 4) * Atlas.FACET
		var tex_y := Atlas.FACET_TOP + b.zone * Atlas.FACET
		b.facet = Rect2(tex_x, tex_y, Atlas.FACET, Atlas.FACET)
	return b


func _relief(c: CanvasItem, cam: Vector2) -> void:
	# Orthographic rear extrusions use the last occupied slice of a
	# column. Fresh drill cuts instead expose their cool, dim rear wall.
	for block in _rear:
		var offset := (block.back - 3) * 2
		if block.kind == "air":
			var at := block.origin - cam + Vector2(1, -1) * (offset + 6)
			_piece(c, at, (block.variation >> 9) % 16, block.zone, Color("4b4e759d"))
		elif offset > 0:
			var at := block.origin - cam + Vector2(1, -1) * offset - Vector2(0, 6)
			var source := Rect2(block.facet.position * Atlas.DETAIL, block.facet.size * Atlas.DETAIL)
			c.draw_texture_rect_region(Atlas.sheet, Rect2(at, block.facet.size), source, Color("8279a3"))


func _terrain(c: CanvasItem, p: Vector2, b: Block) -> void:
	var row := b.zone
	var h := b.variation
	var tint := Color.WHITE if b.above or b.left or b.right or b.below else Color("c4c3d4")
	_piece(c, p, h % 16, row, tint)
	if b.below:
		_piece(c, p, 28 + h % 4, row)
	if b.left:
		_piece(c, p, 20 + (h >> 2) % 4, row)
	if b.right:
		_piece(c, p, 24 + (h >> 4) % 4, row)
	if b.above:
		_piece(c, p, 16 + (h >> 6) % 4, row)
	if b.deposit >= 0:
		_piece(c, p, b.deposit * 4 + h % 4, 9)


func _fringe(c: CanvasItem, p: Vector2, zone: int, index: int) -> void:
	var start := Vector2(index * 40, Atlas.FRINGE_TOP + zone * 52)
	var region := Rect2(start, Atlas.FRINGE_SIZE)
	c.draw_texture_rect_region(Atlas.sheet, Rect2(p, region.size), Rect2(start * Atlas.DETAIL, region.size * Atlas.DETAIL))


func _daylight(mine, c: CanvasItem, cam: Vector2, t: float) -> void:
	# An opening admits light only as far as the next solid voxel.
	for x in range(_cache_key.x - 1, _cache_key.x + 26):
		if mine.solid(x, 0):
			continue
		var h := 1
		while h < 11 and not mine.solid(x, h):
			h += 1
		var height := mini(h * TILE, 204)
		var p := Vector2(x * TILE, 0) - cam
		var region := Rect2(0, 0, 72, height)
		c.draw_texture_rect_region(Atlas.beam, Rect2(p - Vector2(26, 0), region.size), Rect2(Vector2.ZERO, region.size * Atlas.DETAIL))
		for i in range(5):
			var y := fposmod(29 * i + 13 * t + x, height)
			var u := 10 + 8 * sin(t * 1.5 + 9 * i)
			_r(c, p, int(u), int(y), 1, 1, Color("ffefadac"))
		if height <= 180:
			_glow(c, p + Vector2(10, height - 4), 39, Color("ffe1a0"), 0.15)


func _haze(c: CanvasItem, cam: Vector2, t: float, biome: int) -> void:
	for i in range(4):
		var x := fposmod(83 + 223 * i - cam.x * 0.38 + 19 * sin(t * 0.32 + i), 720) - 120
		var y := fposmod(37 + 121 * i - cam.y * 0.55 + 6 * sin(t * 0.21 + 7 * i), 376) - 53
		var row := _zone(floori((cam.y + y) / TILE), biome)
		var col := Color(MOTES[row], 0.13)
		var p := Vector2(x, y).round() - Vector2(137, 40)
		c.draw_texture_rect(Atlas.halo, Rect2(p, Vector2(274, 80)), false, col)


func _slab(c: CanvasItem, p: Vector2, kind: String, h: int) -> void:
	if kind == "gate":
		_piece(c, p, 4 + h % 4, 10)
	else:
		_piece(c, p, h % 4, 10)


func _liquid(c: CanvasItem, p: Vector2, kind: String, h: int, t: float, top: bool) -> void:
	var palette: Array = LIQUID[kind]
	var is_lava := kind == "lava"
	_r(c, p, 0, 0, 20, 20, Color(palette[3], 0.96 if is_lava else 0.72))
	if top:
		_r(c, p, 0, 0, 20, 7, palette[2])
		_r(c, p, 0, 0, 20, 3, palette[1])
		_r(c, p, 0, 0, 20, 1, palette[0])
		if is_lava:
			for i in range(2):
				var phase := fposmod(h % 97 + 13 * t + i * 11, 23)
				_r(c, p, (h + 7 * i) % 17, -int(phase), 1 + i, 2, Color(palette[0], 1 - phase / 23))
	var level := int(fposmod(h % 60 - t * 12.0, 17.0))
	var u := int((h % 13) + 3 * sin(t * 2 + h % 37)) + 2
	_r(c, p, clampi(u, 0, 17), level, 2, 2, Color(palette[1], 0.68))
	if is_lava:
		_r(c, p, 4, 14, 15, 2, Color(palette[2], 0.65))
		_r(c, p, 11, 12, 8, 2, Color(palette[2], 0.41))


func _glow(c: CanvasItem, p: Vector2, radius: int, col: Color, a: float) -> void:
	var r := Vector2(radius, radius)
	c.draw_texture_rect(Atlas.halo, Rect2(p - r, r * 2), false, Color(col, a))


func _emit(c: CanvasItem, cam: Vector2, t: float) -> void:
	for point in _lights:
		var p := point.origin - cam + Vector2(10, 1 if point.fluid else 10)
		var kind := point.kind
		var col: Color = Atlas.LIGHT[kind]
		var pulse := sin(t * 2.4 + point.variation % 128)
		if kind == "lava":
			_glow(c, p, 49, col, 0.39 + pulse * 0.08)
		elif kind == "water" or kind == "swamp":
			_glow(c, p, 23, col, 0.18)
		else:
			var intensity := 0.11 if kind in ["ore", "spice"] else 0.23
			_glow(c, p, 19, col, intensity + pulse * 0.06)
			if pulse > 0.96:
				_r(c, p, -3, -4, 3, 1, col)
				_r(c, p, -2, -5, 1, 3, col)
				_r(c, p, -2, -4, 1, 1, Color.WHITE)


func _dust(mine, c: CanvasItem, cam: Vector2, t: float) -> void:
	for i in range(48):
		var speed := float(5 + i % 9)
		var x := fposmod(83.0 * i - cam.x * 0.7 + 4 * sin(t * 1.2 + i), 480)
		var y := fposmod(47.0 * i - cam.y * 0.8 - t * speed, 270)
		if y + cam.y < 8:
			continue
		var row := _zone(floori((y + cam.y) / TILE), mine.biome)
		var col: Color = MOTES[row]
		var a := 0.36 + 0.33 * sin(t * 1.7 + i * 1.8)
		var p := Vector2(x, y).round()
		_r(c, p, 0, 0, 1 + int(i % 5 == 1), 1, Color(col, a))
		if i % 6 == 1:
			_glow(c, p, 7, col, a * 0.26)


func _sanctum(c: CanvasItem, p: Vector2, t: float) -> void:
	c.draw_texture_rect(Atlas.vault, Rect2(p - Vector2(170, 76), Vector2(340, 160)), false)
	for side in [-1, 1]:
		for column in range(3):
			var x: int = (66 + column * 39) * side
			_glow(c, p + Vector2(x, -21), 28, Color("ff7a38"), 0.34)
	for j in range(8):
		var q := p + (Vector2.from_angle(TAU * j / 8) * 60).round()
		_glow(c, q, 17, Color("e47734"), 0.44 + sin(t * 2 + j) * 0.18)
	var moon := p + Vector2(cos(t * 0.6) * 40, sin(t * 0.6) * 13).rotated(-0.44).round()
	_r(c, moon, -1, -1, 3, 3, Color("db914b"))
	_glow(c, moon, 13, Color("ffc76f"), 0.45)
	_glow(c, p, 81, Color("f35434"), 0.20 + 0.05 * sin(t * 2))
