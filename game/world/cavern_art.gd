extends RefCounted
## Cave visuals in native 480×270 art pixels. The foreground pass is drawn
## over the characters, keeping the waterline visible when submerged.

const Bloom=preload("res://game/world/cavern_bloom.gd")
const Sculpt=preload("res://game/world/cavern_sculpt.gd")
const Loose=preload("res://game/world/loose_strata.gd")
const Atlas = preload("res://game/world/cavern_atlas.gd")
const Depth = preload("res://game/world/cavern_depth.gd")
const Vista = preload("res://game/art/vista.gd")
const Habitats = preload("res://game/world/habitats.gd")
const Cascade = preload("res://game/world/cascade.gd")
const CURRENTS = preload("res://game/art/strata/currents.png")
const Finish=preload("res://game/world/cavern_finish.gd")
const Weathering=preload("res://game/world/weathering.gd")
const Ledge = preload("res://game/world/ledge.gd")
const V23_TILES: Texture2D = preload("res://game/art/v23/tiles/abyss_tileset.png")
const V37_BOUNDARY_PATHS := [
	"res://game/art/v37/tiles/boundary_s1_s2.png",
	"res://game/art/v37/tiles/boundary_s2_s3.png",
	"res://game/art/v37/tiles/boundary_s3_s4.png",
	"res://game/art/v37/tiles/boundary_s4_s5.png",
]
const V37_BOUNDARY_SEAM_COLORS := [
	Color("6ff7ea"),
	Color("8cf7ff"),
	Color("ffb048"),
	Color("ffe088"),
]
const V37_BOUNDARY_ROWS := {
	48: true, 49: true, 60: true, 61: true, 84: true, 85: true,
	124: true, 125: true, 140: true, 141: true, 168: true, 169: true,
	220: true, 221: true, 240: true, 241: true, 276: true, 277: true,
	280: true, 281: true, 320: true, 321: true, 336: true, 337: true,
}
static var _v37_tex_cache: Dictionary = {}
const NEIGHBOURS := Atlas.PORTS
const CANOPY := [0, 3, 0, 0, 1, 4, 4, 5, 2, 4, 8, 8, 5, 4, 7, 6, 8]
const INSET := Vector2(40, 40)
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

var _sculpt:=Sculpt.new()
var _atlas := Atlas.new()
var _sanctum:=preload("res://game/world/gate_backdrop.gd").new()
var _ledges := Ledge.new()
var _flora
var _depth := Depth.new()
var revision := 0
var _sky_key := -1
var _seed_key := -1
var _width := 97
var _tints := {}
var _mantle: ArrayMesh
var _patina: ArrayMesh
var _cache_key := Vector2i(-1000, 0)
var _active := Rect2i()
var _known := {}
var _lights: Array[Block] = []
var _land: Array[Block] = []
var _water: Array[Block] = []
var _rear: Array[Block] = []
var _vis_fill: Dictionary = {}
var _last_t := -1.0
var _frame_dt := 0.0
var _active_cap := -1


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
	var joints := 0
	var visible_joints := 0
	var matrix := Rect2()
	var section := PackedByteArray()
	var habitat := 0
	var fluid := false
	var cascade: Cascade
	var height := TILE
	var cell: Vector2i
	var socket := false
	var cracked := false
	var back := 0
	var facet := Rect2()


func render(mine, c: CanvasItem, cam: Vector2, player: Vector2, t: float) -> void:
	_frame_dt = clampf(t - _last_t, 0.0, 0.1) if _last_t >= 0.0 and t >= _last_t else 0.0
	_last_t = t
	_depth.paint(c, cam, mine, player, t)
	var clock:=t if _depth.atmosphere.motion else 0.0
	if _sculpt.configure(_depth.atmosphere.theme,_depth.atmosphere.district):
		_ledges.district(_sculpt.theme,_sculpt.district)
		_cache_key=Vector2i(-1000,0)
		_vis_fill.clear()
	_haze(c, cam, clock, mine.biome)
	if cam.y < 0:
		c.draw_set_transform(Vector2(0, -206 - cam.y))
		Vista.land(c, t, mine.biome, cam.x, 0.0, mine.seed_id, false)
		c.draw_set_transform(Vector2.ZERO)
	var dive: Variant = c.get("dive") if "dive" in c else null
	_active_cap = -1
	if is_instance_valid(dive) and "field_kit" in dive and dive.field_kit != null and dive.combat_tuning.is_empty():
		var kit_cap := int(dive.field_kit.cap)
		if kit_cap > 0 and kit_cap < mine.depth:
			_active_cap = kit_cap
	_flora = dive.flora if is_instance_valid(dive) and "flora" in dive else null
	if _ledges.live_cover != (_flora != null):
		_ledges.live_cover = _flora != null
		_cache_key = Vector2i(-1000, 0)
	# Bake this world's landmark with the initial geological atlas. No
	# generation when the pilot crosses the gate or starts the fight.
	if _sky_key<0:_sanctum.prepare(mine,dive)
	_cache(mine, cam)
	_relief(c, cam)
	for block in _land:
		if _flora and block.cell.y > 0 and block.lower_growth != 5:
			continue
		var at := block.origin - cam
		if block.upper_growth >= 0 and (not _flora or block.cell.y == 0):
			Ledge.sprig(c, at, block, block.upper_growth, t)
		if block.lower_growth >= 0:
			Ledge.sprig(c, at + Vector2(0, 20), block, block.lower_growth, t)
	if mine.get("sites") != null:
		_silhouette(c, mine.sites, cam)
		mine.sites.backdrop(c,cam,t)
	var arch:=Vector2(mine.gate*20)+Vector2(-160,20)-cam
	var near_gate:=Rect2(-354,-168,850,492).has_point(arch)
	if near_gate:
		_sanctum.prepare(mine,dive)
		_sanctum.draw(c,arch,mine.gate.x<0,clock)
	if cam.y < 204:
		_daylight(mine, c, cam, clock)
	for pool in _water:
		var fill: float = mine.fluid_level(pool.cell.x, pool.cell.y)
		var fill_above: float = mine.fluid_level(pool.cell.x, pool.cell.y - 1) if mine.tile(pool.cell.x, pool.cell.y - 1) == pool.kind else 0.0
		var same_sides: bool = mine.tile(pool.cell.x - 1, pool.cell.y) == pool.kind and mine.tile(pool.cell.x + 1, pool.cell.y) == pool.kind
		pool.above = fill_above <= 0.06
		pool.cascade=mine.physics.stream(pool.cell.y*mine.width+mine.half_width+pool.cell.x)
		var solid_sheet: bool = fill >= 0.72 and fill_above > 0.25 and same_sides
		var draw_fill := fill
		if not (pool.cascade and pool.cascade.falling) or solid_sheet:
			var prev_fill: float = _vis_fill.get(pool.cell, fill)
			if absf(fill - prev_fill) > 0.42 or _frame_dt <= 0.0:
				draw_fill = fill
			else:
				draw_fill = lerpf(prev_fill, fill, 1.0 - exp(-_frame_dt * 14.0))
			_vis_fill[pool.cell] = draw_fill
		else:
			_vis_fill.erase(pool.cell)
		pool.height = clampi(roundi(draw_fill * TILE), 1, TILE)
		if pool.cascade and pool.cascade.falling and not solid_sheet:
			pool.height=0
		else:
			pool.above=pool.above or (pool.cascade!=null and not solid_sheet)
			# Bridge sub-pixel pressure vacancies inside an otherwise full pool.
			if not pool.above and pool.height>=TILE-2:pool.height=TILE
			_profile(mine, pool)
			_liquid(c, pool.origin - cam, pool, t, mine)
		if pool.cascade and not solid_sheet:
			pool.cascade.draw(c,pool.origin-cam,int(pool.origin.y),LIQUID[pool.kind],pool.kind,false)
	_depth.atmosphere.shoal(c, cam, mine, _water, t)
	if near_gate:_sanctum.outlets(c,mine,cam,clock)
	if _flora:
		_flora.paint(c, cam, t)
	# Render every underground block with crisp 64x64 Hi-Bit tiles from abyss_tileset.png
	# biome-tinted across depth strata (matching 08_biomes_tileset_strata.jpg & 16_real_dig_explore_mockup.jpg).
	for block in _land:
		var at := block.origin - cam
		if block.kind in ["icicle", "spire"]:
			Loose.draw(c, at, block.kind, block.variation, block.cell.x, block.cell.y, block.above, block.below, false, 0.0, mine)
		else:
			_v23_tile_draw(c, at, block, clock)
			if block.kind == "gate":
				Finish.border(c, at, block, mine, t if _depth.atmosphere.motion else 0.0)
			else:
				_terrain_edges(c, at, block)
				Bloom.motif(c, block, at, _sculpt.theme, _sculpt.district, clock)
				if block.cracked:
					_fault(c, at, t)
				elif block.socket:
					_mount(c, at)
	var known := PackedByteArray()
	var lit := PackedByteArray()
	if is_instance_valid(dive) and "seen" in dive:
		known = dive.seen
		if "sight" in dive:
			lit = dive.sight.visible
	var minerals: Array[Block] = []
	for block in _land:
		if block.deposit < 0 or not charted(known, block.cell, _width):
			continue
		block.visible_joints = chart_links(known, block.cell, block.joints, _width)
		minerals.append(block)
	for pool in _water:
		_meniscus(c, mine, pool, cam, t)
	if mine.get("sites") != null:
		mine.sites.paint(c,cam,t)
	_falling(mine, c, cam, t)
	var pos := (player - cam).round() - Vector2(0, 10)
	var lamp_in_frame := Rect2(0,0,480,270).has_point(pos)
	if not lamp_in_frame:
		pos=Vector2(240,135)
	var blind := clampf((cam.y + pos.y + 10) / 480.0, 0, 1)
	if blind > 0.0:
		var lamp_lv := 0
		if is_instance_valid(dive) and "field_kit" in dive and dive.field_kit != null:
			lamp_lv = clampi(int(dive.field_kit.lamp), 0, 3)
		c.draw_texture_rect(Atlas.shade, Rect2(pos - Vector2(540, 540), Vector2(1080, 1080)),
				false, Color(0.014, 0.020, 0.064, (0.48 if lamp_lv == 0 else 0.28) * blind))
		if lamp_in_frame and lamp_lv > 0:
			var flicker := 0.016 * sin(t * 3.2)
			var rad := 92.0 + float(lamp_lv) * 34.0
			_glow(c, pos, rad, Color("ffcf7d"), 0.14 + float(lamp_lv) * 0.04 + flicker)
			_glow(c, pos, rad * 0.48, Color("fff3cc"), 0.09 + float(lamp_lv) * 0.03 + flicker * 0.7)
	_emit(c, cam, clock, lit)
	if _flora and _flora.has_method("illuminate"):_flora.illuminate(c,cam,clock)
	_dust(mine, c, cam, clock)


func foreground(_mine, c: CanvasItem, cam: Vector2, _player: Vector2, t: float) -> void:
	if _flora:
		_flora.foreground(c, cam, t)
	for pool in _water:
		if pool.cascade:
			pool.cascade.draw(c,pool.origin-cam,int(pool.origin.y),LIQUID[pool.kind],pool.kind,true)
		if pool.height <= 2:
			continue
		var p := pool.origin - cam + Vector2(0, TILE - pool.height)
		var palette: Array = LIQUID[pool.kind]
		var opaque := 0.21 if pool.kind == "lava" else 0.16
		var width := 2 if pool.section.size() else TILE
		for dx in range(0, TILE, width):
			var depth := int(pool.section[dx / 2]) if width == 2 else pool.height
			var top := p + Vector2(dx, pool.height - depth)
			_r(c, top, 0, 0, width, depth, Color(palette[2], opaque))
			if pool.above:
				c.draw_rect(Rect2(top, Vector2(width,.5)), Color(palette[0], 0.56))
		if pool.above:
			var u := 6 + roundi(5 * sin(t * 2.9 + pool.origin.x)) if width == TILE else 8
			c.draw_rect(Rect2(p + Vector2(u, 0.5), Vector2(5, 1.0)), Color(palette[0], 0.78))
			c.draw_rect(Rect2(p + Vector2(u + 1, 0.25), Vector2(2, 0.75)), Color("ffffff", 0.62 if pool.kind != "swamp" else 0.35))
			if pool.height > 6 and width == TILE:
				c.draw_rect(Rect2(p + Vector2(14 - u, 4.5), Vector2(4.5, 0.6)), Color(palette[0], 0.42))
				c.draw_rect(Rect2(p + Vector2(3 + (u % 11), 8.0), Vector2(3.0, 0.5)), Color(palette[1], 0.28))
	if _mine.get("sites") != null:
		_mine.sites.spill(c,cam,t)
	_depth.veil(c, cam, _mine, _player)


func _r(c: CanvasItem, p: Vector2, x: int, y: int, w: int, h: int, color: Color) -> void:
	c.draw_rect(Rect2(p + Vector2(x, y), Vector2(w, h)), color)


func _piece(c: CanvasItem, p: Vector2, column: int, row: int, tint: Color = Color.WHITE) -> void:
	c.draw_texture_rect_region(Atlas.sheet, Rect2(p, BLOCK), Rect2(Vector2(column, row) * TILE * Atlas.DETAIL + Atlas.BIAS, BLOCK * Atlas.DETAIL), tint)


func _zone(x: int, y: int, biome: int) -> int:
	if y < 2:
		return biome
	return CANOPY[_ledges.label(Vector2i(x, y))]


func invalidate(x: int, y: int) -> void:
	revision += 1
	# Corner seams also change when diagonal material disappears.
	# A stream flowing at the far edge of the planet can evict old cached
	# cells, but must not rebuild both meshes in a stationary viewport.
	if _active.has_point(Vector2i(x,y)):
		_cache_key = Vector2i(-1000, 0)
	for d: Vector2i in NEIGHBOURS:
		_known.erase(Vector2i(x, y) + d)
	for dx in [-2, -1, 1, 2]:
		_known.erase(Vector2i(x + dx, y))
	for v in range(y - 2, y + 3):
		_known.erase(Vector2i(x, v))


func _cache(mine, cam: Vector2) -> void:
	# Rebuild this compact slice only on entering a new tile or excavating.
	var key := Vector2i((cam / TILE).floor())
	if _sky_key != _depth.atmosphere.climate or _seed_key != mine.seed_id or _width != mine.width:
		_sky_key = _depth.atmosphere.climate
		_seed_key = mine.seed_id
		_width = mine.width
		_known.clear()
		_tints.clear()
	elif key == _cache_key:
		return
	# The world may contain hundreds of columns. Keep a warm border
	# around the active slice rather than preserving every explored cell.
	if _known.size() > 3072 or _tints.size() > 4096:
		var keep := Rect2i(key - Vector2i(12, 10), Vector2i(51, 37))
		for pos: Vector2i in _known.keys():
			if not keep.has_point(pos):
				_known.erase(pos)
		for pos: Vector2i in _tints.keys():
			if not keep.has_point(pos):
				_tints.erase(pos)
	_cache_key = key
	_active = Rect2i(key - Vector2i(3,4), Vector2i(31,23))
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
				_lights.append(block)
			else:
				_land.append(block)
				if block.kind == "gate" or (block.deposit >= 0 and block.kind != "stone"):
					_lights.append(block)


	_ground(mine.seed_id)


func _vertex_tint(corner: Vector2i, _seed_id := -1) -> Color:
	if _tints.has(corner):
		return _tints[corner]
	# Use the same colour at a shared corner, irrespective of which block
	# is painted first. The tint varies without changing the rock texture.
	var tone := Color(0, 0, 0, 0)
	for u in range(-2, 2):
		for v in range(-2, 2):
			var z := _ledges.label(corner + Vector2i(u,v))
			tone += Atlas.TERRAIN[z]
	tone = Color((tone / 16.0).lightened(0.12), 1.0)
	_tints[corner] = tone
	return tone


func _ground(seed_id: int) -> void:
	_ledges.rebuild(_land, seed_id, _sky_key)
	_sculpt.rebuild(_land,seed_id)
	# A single flat indexed 2D draw for the visible geology. The geometry
	# is rebuilt only for the camera's new tile or an edited cell.
	var xy := PackedVector2Array()
	var uv := PackedVector2Array()
	var wash := PackedVector2Array()
	var rgba := PackedColorArray()
	var ids := PackedInt32Array()
	var texture_size := Atlas.MATRIX.get_size()
	for b in _land:
		if b.matrix.size.x == 0:
			continue
		var i := xy.size()
		var s:=Vector2(posmod(b.cell.x,8),posmod(b.cell.y,6))
		var shape:=Sculpt.polygon(b)
		for pt:Vector2 in shape:
			var corner:=b.cell+Vector2i((pt/TILE).round())
			xy.append(b.origin+pt)
			uv.append((b.matrix.position+pt*Atlas.DETAIL+Atlas.BIAS)/texture_size)
			wash.append((s+pt/TILE+Atlas.BIAS*.025)/Vector2(8,6))
			rgba.append(_sculpt.light(corner,_vertex_tint(corner)))
		for j in range(2,shape.size()):
			ids.append(i)
			ids.append(i+j-1)
			ids.append(i+j)
	_mantle = null
	_patina = null
	if xy.is_empty():
		return
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = xy
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_COLOR] = rgba
	data[Mesh.ARRAY_INDEX] = ids
	_mantle = ArrayMesh.new()
	_mantle.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	data[Mesh.ARRAY_TEX_UV] = wash
	_patina = ArrayMesh.new()
	_patina.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)


func _make_block(mine, x: int, y: int) -> Block:
	var kind: String = mine.tile(x, y)
	if kind.begins_with("site_"):
		return null
	var shadow := 0
	if kind in ["air","icicle","spire"] or LIQUID.has(kind):
		for i in NEIGHBOURS.size():
			var q: Vector2i = Vector2i(x, y) + NEIGHBOURS[i]
			if mine.solid(q.x, q.y) and mine.tile(q.x,q.y) not in ["icicle","spire"]:
				shadow |= 1 << i
		if not shadow and kind == "air":
			return null
	var b := Block.new()
	b.cell = Vector2i(x, y)
	b.socket = mine.physics.mount.has(y * mine.width + mine.half_width + x)
	b.cracked = x == 3 and y == 6 and kind == "rock" and mine.tile(4, 6) == "rock"
	var h := absi(hash(Vector3i(x, y, mine.seed_id)))
	b.origin = Vector2(x * TILE, y * TILE)
	b.variation = h
	b.kind = kind
	b.back = shadow
	if kind == "air":
		return b
	b.habitat = Habitats.zone_at(x, y, mine.seed_id, _depth.atmosphere.climate)
	b.zone = mine.biome if y == 0 else CANOPY[b.habitat]
	if LIQUID.has(kind):
		b.above = mine.tile(x, y - 1) != kind
		b.fluid = true
		return b
	b.above = not mine.solid(x, y - 1)
	b.left = not mine.solid(x - 1, y)
	b.right = not mine.solid(x + 1, y)
	b.below = not mine.solid(x, y + 1)
	if kind not in ["gate","bedrock","icicle","spire"]:
		b.deposit = Atlas.ORES.find(kind)
		_substrate(mine, b)
		Ledge.exposure(mine, b)
	var mask := int(b.above) + 2 * int(b.right)
	if mask > 0 and y == 0:
		var tex_x := ((mask - 1) * 4 + h % 4) * Atlas.FACET
		var tex_y := Atlas.FACET_TOP + b.zone * Atlas.FACET
		b.facet = Rect2(tex_x, tex_y, Atlas.FACET, Atlas.FACET)
	return b


func _silhouette(c: CanvasItem, sites, cam: Vector2) -> void:
	# Clear a little contrast around interactive masonry, especially where
	# distant vegetation or a bright shaft might compete with the controls.
	for room in sites.rooms:
		var area: Rect2i = room.area
		var bounds := Rect2(Vector2(area.position) * TILE - cam, Vector2(area.size) * TILE)
		if bounds.grow(42).intersects(Rect2(0, 0, 480, 270)):
			var glow := bounds.grow(59.0 if room.micro else 86.0)
			c.draw_texture_rect(Atlas.halo, glow, false, Color("081328ab"))


func _relief(c: CanvasItem, cam: Vector2) -> void:
	# Euclidean distance to adjacent walls, including diagonals. Mapping
	# each cavity exactly once prevents doubled-dark bands in a tight turn.
	for b in _rear:
		var contact := Rect2(Vector2(b.back % 16, b.back / 16) * INSET + Atlas.BIAS, INSET)
		c.draw_texture_rect_region(Atlas.CONTACT, Rect2(b.origin - cam, BLOCK), contact)


static func charted(known: PackedByteArray, cell: Vector2i, width := 97) -> bool:
	# An editor panorama can explicitly omit the expedition's chart.
	if known.is_empty():
		return true
	var half_width := width / 2
	if absi(cell.x) > half_width or cell.y < 0:
		return false
	var index := cell.y * width + cell.x + half_width
	return index < known.size() and known[index] != 0


static func chart_links(known: PackedByteArray, p: Vector2i, raw: int, width := 97) -> int:
	# A blind end must not point towards a resource behind unexplored stone.
	if not raw or known.is_empty():
		return raw
	var joints := 0
	for i in range(8):
		if raw & (1 << i) and charted(known, p + NEIGHBOURS[i], width):
			joints |= 1 << i
	return joints


func _substrate(mine, b: Block) -> void:
	# Cell position samples one unbroken, periodically tiled rock field.
	var x := b.cell.x
	var y := b.cell.y
	var offset := Vector2(posmod(x + mine.seed_id, 32), posmod(y + mine.seed_id / 37, 24))
	b.matrix = Rect2(offset * INSET, INSET)
	if b.deposit < 0:
		return
	# Physical adjacency is cached separately from the expedition chart.
	# Discovery can change continuously without rebuilding solid geometry.
	for index in NEIGHBOURS.size():
		var q: Vector2i = b.cell + NEIGHBOURS[index]
		if mine.tile(q.x, q.y) == b.kind:
			b.joints |= 1 << index


func _v23_tile_spec(kind: String, cy: int, variation: int, above: bool) -> Array:
	var col := 1
	var row := 0
	var tint := Color.WHITE
	# Depth/biome strata palette inspired by 08_biomes_tileset_strata.jpg
	if cy >= 46:
		tint = Color("ffd8cc") # Magma Core strata
	elif cy >= 28:
		tint = Color("d8ecff") # Crystal strata
	elif cy >= 12:
		tint = Color("d9f8ec") # Fungal strata
	else:
		tint = Color("fff4e4") # Warm sandstone shallows

	match kind:
		"ore":
			col = 0; row = 1; tint = Color.WHITE
		"spice":
			col = 1; row = 1; tint = Color.WHITE
		"crystal", "chip":
			col = 2; row = 1; tint = Color.WHITE
		"obsidian":
			col = 3; row = 1; tint = Color.WHITE
		"sand":
			col = 1; row = 0; tint = Color("ffe6b8")
		"cap":
			col = 1; row = 2; tint = Color.WHITE
		"relic":
			col = 0; row = 2; tint = Color.WHITE
		"dense":
			col = 3; row = 0; tint = tint.lerp(Color("88aac8"), 0.55)
		"bedrock":
			col = 3; row = 0; tint = Color("5e6d84")
		"gate":
			col = 3; row = 3; tint = Color.WHITE
		"rock", "stone":
			if cy == 0 and above:
				col = 0; row = 0
			elif cy >= 12 and cy < 32 and above:
				col = 2; row = 0
			else:
				var var_pick := variation % 3
				if cy >= 32:
					col = 3 if var_pick == 0 else 2
					row = 0
				elif cy >= 12:
					col = 2 if var_pick != 0 else 3
					row = 0
				else:
					col = 1 if var_pick != 2 else 3
					row = 0
		_:
			col = 1; row = 0
	return [Rect2(float(col) * 64.0, float(row) * 64.0, 64.0, 64.0), tint]


static func boundary_tier_for_depth(cy: int) -> int:
	if cy < 104:
		return 0
	if cy < 196:
		return 1
	if cy < 300:
		return 2
	return 3


static func _v37_boundary_tex(tier: int) -> Texture2D:
	var idx := clampi(tier, 0, V37_BOUNDARY_PATHS.size() - 1)
	if _v37_tex_cache.has(idx):
		return _v37_tex_cache[idx]
	var path: String = V37_BOUNDARY_PATHS[idx]
	var loaded: Texture2D = null
	if ResourceLoader.exists(path, "Texture2D") and (OS.has_feature("standalone") or FileAccess.file_exists(path + ".import")):
		var res = load(path)
		if res is Texture2D:
			loaded = res
	if loaded == null:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				loaded = ImageTexture.create_from_image(img)
	_v37_tex_cache[idx] = loaded
	return loaded


func _v23_tile_draw(c: CanvasItem, p: Vector2, b: Block, t := 0.0) -> void:
	var cy := b.cell.y
	var is_locked := _active_cap > 0 and cy >= _active_cap and cy <= _active_cap + 2
	var is_band := V37_BOUNDARY_ROWS.has(cy)
	var tier := boundary_tier_for_depth(cy)
	if b.kind in ["rock", "stone", "dense", "sand"] and (is_locked or is_band):
		var btex := _v37_boundary_tex(tier)
		if btex != null:
			var half_w := float(btex.get_width()) * 0.5
			var half_h := float(btex.get_height()) * 0.5
			var sx := float(posmod(b.cell.x, 2)) * half_w
			var sy := float(posmod(cy, 2)) * half_h
			var tint := Color.WHITE if is_locked else Color(0.92, 0.94, 0.96, 1.0)
			c.draw_texture_rect_region(btex, Rect2(p, BLOCK), Rect2(sx, sy, half_w, half_h), tint)
			if is_locked and cy == _active_cap and b.above:
				var seam_col: Color = V37_BOUNDARY_SEAM_COLORS[tier]
				var shimmer := 0.52 + 0.34 * sin(t * 2.8 + float(b.cell.x) * 0.72)
				c.draw_rect(Rect2(p + Vector2(0.0, 0.0), Vector2(20.0, 1.5)), Color(seam_col.r, seam_col.g, seam_col.b, shimmer))
				c.draw_rect(Rect2(p + Vector2(0.0, 1.5), Vector2(20.0, 1.0)), Color("090f1d", 0.52))
			return
	var spec := _v23_tile_spec(b.kind, cy, b.variation, b.above)
	c.draw_texture_rect_region(V23_TILES, Rect2(p, BLOCK), spec[0], spec[1])
	# If an ore/crystal tile sits directly on the currently pressure-locked cap row,
	# show a subtle stratum-colored armored lock rim along its top lip so the lock is unmistakable.
	if is_locked and cy == _active_cap and b.above and b.kind not in ["gate", "bedrock"]:
		var seam_col: Color = V37_BOUNDARY_SEAM_COLORS[tier]
		var shimmer := 0.48 + 0.32 * sin(t * 2.8 + float(b.cell.x) * 0.72)
		c.draw_rect(Rect2(p + Vector2(0.0, 0.0), Vector2(20.0, 1.5)), Color(seam_col.r, seam_col.g, seam_col.b, shimmer))
		c.draw_rect(Rect2(p + Vector2(0.0, 1.5), Vector2(20.0, 1.0)), Color("090f1d", 0.48))


func _terrain_edges(c: CanvasItem, p: Vector2, b: Block) -> void:
	if b.above and b.kind != "obsidian":
		c.draw_rect(Rect2(p + Vector2(0, 0), Vector2(20, 1)), Color("fff4d4", 0.36))
	if b.left and b.kind != "obsidian":
		c.draw_rect(Rect2(p + Vector2(0, 1), Vector2(1, 18)), Color("d8ecff", 0.22))
	if b.right:
		c.draw_rect(Rect2(p + Vector2(19, 1), Vector2(1, 18)), Color("090e1c", 0.45))
	if b.below:
		c.draw_rect(Rect2(p + Vector2(0, 19), Vector2(20, 1)), Color("070c18", 0.55))


func _terrain(c: CanvasItem, p: Vector2, b: Block, _mine) -> void:
	if b.kind in ["sand","icicle","spire"]:
		Loose.draw(c,p,b.kind,b.variation,b.cell.x,b.cell.y,b.above,b.below,false,0.0,_mine)
		return
	if b.above and b.cell.y == 0:
		_piece(c, p, 16 + (b.variation >> 6) % 4, b.zone)
	elif b.above and b.kind not in ["obsidian", "dense"]:
		var top_col: Color = Atlas.TERRAIN[b.habitat].lightened(0.38)
		c.draw_rect(Rect2(p + Vector2(1, 0), Vector2(18, 1)), Color(top_col, 0.42))
		c.draw_rect(Rect2(p + Vector2(2, 1), Vector2(16, 1)), Color(top_col.darkened(0.18), 0.24))
	if b.left and b.kind != "obsidian":
		c.draw_rect(Rect2(p + Vector2(0, 1), Vector2(1, 18)), Color(Atlas.TERRAIN[b.habitat].lightened(0.24), 0.28))
	if b.right and b.kind != "obsidian":
		c.draw_rect(Rect2(p + Vector2(19, 1), Vector2(1, 18)), Color("090e1c66"))
	if b.below and b.kind != "obsidian":
		c.draw_rect(Rect2(p + Vector2(0, 19), Vector2(20, 1)), Color("070c1878"))
	if b.kind=="obsidian":
		_glass(c,p,b)
	if b.kind == "dense":
		_basalt(c, p, b.cell, b.habitat, b.variation)


func _glass(c:CanvasItem,p:Vector2,b:Block)->void:
	# Splintered volcanic glass, polished only on the exposed edge.
	c.draw_rect(Rect2(p,BLOCK),Color("140e2ebd"))
	var sheen:=Color("9bafe6")
	for j in 3:
		var u:=(b.variation>>(3*j))%5
		var x:=j*6+u
		var h:=4+((b.variation>>(j*5))%6)
		for k in h:
			var span:=mini(4,mini(k+1,h-k))
			var at:=p+Vector2(mini(20-span,x+(h-k)/3),3+k+u)
			c.draw_rect(Rect2(at,Vector2(span,1)),Color("30244b"))
			c.draw_rect(Rect2(at,Vector2(1,1)),Color(sheen,.82-k*.065))
	if b.above:
		_r(c,p,0,0,20,2,Color("544080"))
		_r(c,p,(b.variation%10),0,7,1,sheen)
	if b.left:_r(c,p,0,2,1,17,Color("5e557f"))
	if b.right:_r(c,p,19,2,1,18,Color("100d26"))


func _meniscus(c: CanvasItem, mine, pool: Block, cam: Vector2, t: float) -> void:
	if pool.height < 4:
		return
	var x := pool.cell.x
	var y := pool.cell.y
	var pos := pool.origin - cam + Vector2(0, TILE - pool.height)
	var palette: Array = LIQUID[pool.kind]
	var tint := Color.WHITE.lerp(palette[1],0.60)
	var sparkle := 0.62 + 0.18 * sin(t * 2.2 + pool.variation % 61)
	# Shore contact is computed from the current fill, so glints disappear
	# during the same frame as a breached wall or a drained pool.
	for side: int in [-1, 1]:
		if not mine.solid(x + side, y):
			continue
		Ledge.seep(c, pos, pool.cell, pool.height, side, tint, t, pool.above)
		var offset := 0 if side < 0 else 20
		var at := pos + Vector2(offset, 0)
		var inward := -side
		var width := 3 if side < 0 else 2
		var edge := 0 if side < 0 else -width
		_r(c, at, edge, 1, width, pool.height - 1, Color("07122736"))
		if pool.above and mine.tile(x + side, y - 1) != pool.kind:
			_r(c, at, mini(0, 4 * inward), 0, 4, 1, Color(palette[0], sparkle))
			_r(c, at, mini(0, 2 * inward), -1, 2, 1, Color(palette[1], sparkle))
			_r(c, at, mini(-1, 3 * side), 1, 4, 1, Color(palette[1], 0.51))
			_glow(c, at, 13, palette[1], 0.19)
	if mine.solid(x, y + 1):
		Ledge.seep(c, pos, pool.cell, pool.height, 0, tint)
		_r(c, pos, 0, pool.height - 1, 20, 3, Color(palette[2], 0.2))
		var k := roundi(9 + 6 * sin(t * 1.38 + pool.variation % 71))
		_r(c, pos, k, pool.height, 5, 1, Color(palette[1], 0.39))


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
			var color:=Color("ffe1a0")
			if _sculpt.district and _sculpt.theme:color=color.lerp(Sculpt.TINT[_sculpt.theme],.55)
			_glow(c, p + Vector2(10, height - 4), 48, color, 0.22)
			Bloom.halo(c,p+Vector2(10,height-3),Vector2(44,7),color,.22)


func _haze(c: CanvasItem, cam: Vector2, t: float, _biome: int) -> void:
	for i in range(4):
		var x := fposmod(83 + 223 * i - cam.x * 0.38 + 19 * sin(t * 0.32 + i), 720) - 120
		var y := fposmod(37 + 121 * i - cam.y * 0.55 + 6 * sin(t * 0.21 + 7 * i), 376) - 53
		var col := Color(_depth.atmosphere.tint_at(cam + Vector2(x,y)), 0.105)
		var p := Vector2(x, y).round() - Vector2(137, 40)
		c.draw_texture_rect(Atlas.halo, Rect2(p, Vector2(274, 80)), false, col)


static func _profile(mine, pool: Block) -> void:
	# Blend neighbouring free surfaces at their shared edge while retaining
	# the physical fill at the centre of every cell. All three liquids use
	# the same offsets for the rear fill, surface glints and foreground wash.
	pool.section.clear()
	if not pool.above or pool.height < 3:
		return
	var y := pool.cell.y
	var row:int=y*mine.width+mine.half_width
	var current=mine.physics.stream(row+pool.cell.x)
	var falling:bool=current!=null and current.falling
	var sides := Vector2i(pool.height, pool.height)
	for i in 2:
		var x := pool.cell.x + i * 2 - 1
		if mine.tile(x, y) != pool.kind:
			continue
		# Interpolate within a common sheet. Crossing a bank-to-jet
		# boundary instead would paint an unsupported horizontal lip.
		var edge=mine.physics.stream(row+x)
		if falling!=(edge!=null and edge.falling):continue
		var h := roundi(mine.fluid_level(x, y) * TILE)
		if h > 2 and abs(h - pool.height) > 1:
			sides[i] = roundi((pool.height + h) * 0.5)
	if sides.x == pool.height and sides.y == pool.height:
		return
	pool.section.resize(10)
	for i in range(5):
		var w := smoothstep(0.0, 1.0, float(4 - i) / 4)
		pool.section[i] = roundi(lerpf(pool.height, sides.x, w))
		pool.section[9 - i] = roundi(lerpf(pool.height, sides.y, w))


func _liquid(c: CanvasItem, p: Vector2, pool: Block, t: float, mine) -> void:
	var kind := pool.kind
	var h := pool.variation
	var top := pool.above
	var height := pool.height
	var palette: Array = LIQUID[kind]
	var is_lava := kind == "lava"
	p.y += TILE - height
	if height <= 2:
		# Small residual drops cannot form an isolated flat plate.
		if not pool.cascade and mine.fluid_level(pool.cell.x,pool.cell.y)<.035:
			_r(c,p,2+h%11,0,3+h%4,1,Color(palette[1],.38))
		else:
			_r(c,p,0,0,TILE,height,Color(palette[2],.72))
			_r(c,p,0,0,TILE,1,Color(palette[1],.74 if height==1 else .86))
		return
	# Sample one continuous current in world coordinates. Liquid depth,
	# surface foam and caustics follow the actual height of the water table.
	var head := 0
	if not top:
		for v in range(1,4):
			var y:=pool.cell.y-v
			if mine.tile(pool.cell.x,y)!=kind:break
			var fill:=roundi(mine.fluid_level(pool.cell.x,y)*TILE)
			if fill<=2:break
			head+=fill
	var speed:=3.1 if is_lava else 1.8 if kind=="swamp" else -5.6
	var sx:=posmod(pool.cell.x*40+roundi(t*speed),512)
	var row:=160 if is_lava else 320 if kind=="swamp" else 0
	var width := 2 if pool.section.size() else TILE
	for dx in range(0, TILE, width):
		var amount := int(pool.section[dx / 2]) if width == 2 else height
		var at := p + Vector2(dx, height - amount)
		var sample:=Rect2(Vector2(sx+dx*2,row+2*head)+Atlas.BIAS,Vector2(width*2,amount*2))
		c.draw_texture_rect_region(CURRENTS, Rect2(at, Vector2(width,amount)),sample)
		if kind == "water" and amount >= 3:
			var wy := 192.0 + (64.0 * (1.0 - float(amount) / float(TILE)) if top else 26.0)
			var wsrc := Rect2(128.0 + float(dx) * 3.2, clampf(wy, 192.0, 240.0), float(width) * 3.2, minf(64.0, 256.0 - clampf(wy, 192.0, 240.0)))
			c.draw_texture_rect_region(V23_TILES, Rect2(at, Vector2(width, amount)), wsrc, Color(1.0, 1.0, 1.0, 0.56))
	if top:
		var swell := posmod(int(t * 8) + h, 15) if width == TILE else 8
		c.draw_rect(Rect2(p+Vector2(swell,-.5),Vector2(2+h%3,.5)),Color(palette[0],.75))
		if is_lava:
			for i in range(2):
				var phase := fposmod(h % 97 + 13 * t + i * 11, 23)
				_r(c, p, (h + 7 * i) % 17, -int(phase), 1 + i, 2, Color(palette[0], 1 - phase / 23))
		elif kind=="swamp":
			# Slow sulphur bubbles break the surface and release sickly wisps.
			var phase :=fposmod(t*.7+(h%107)*.11,1.0)
			var root:=p+Vector2(3+h%13,0)
			_glow(c,root+Vector2(3*sin(t+h%29),-phase*23),12,Color("b3f75a"),.19*sin(phase*PI))
			if phase<.42:
				var radius:=1+roundi(phase*5)
				c.draw_arc(root,radius,PI,TAU,6,Color("dcf99d"),.6)
			elif phase<.65:
				for dir in [-1,1]:
					c.draw_rect(Rect2(root+Vector2(4*dir,(.42-phase)*17),Vector2(1,.7)),Color("caf176"))
	var level := int(fposmod(h % 60 - t * 12.0, height - 1.0))
	var u := clampi(int((h % 13) + 3 * sin(t * 2 + h % 37)) + 2, 0, 17)
	if width == TILE or level > height - pool.section[u / 2]:
		_r(c, p, u, level, 1 + h % 2, 2, Color(palette[1], 0.62))
	if is_lava and height>=8:
		var light:=p+Vector2(10+6*sin(t+h%3),height*.24)
		_glow(c,light,14,Color("ffd557"),.11+.075*sin(t*2.1+h%91))


func _glow(c: CanvasItem, p: Vector2, radius: int, col: Color, a: float) -> void:
	var r := Vector2(radius, radius)
	c.draw_texture_rect_region(Atlas.halo, Rect2(p - r, r * 2),
			Rect2(Atlas.BIAS, Atlas.halo.get_size()), Color(col, a))


func _emit(c: CanvasItem, cam: Vector2, t: float, lit: PackedByteArray) -> void:
	for point in _lights:
		if not charted(lit, point.cell, _width):
			continue
		if point.fluid and (point.height <= 2 or not point.above):
			continue
		var p := point.origin - cam + Vector2(10, TILE + 1 - point.height if point.fluid else 10)
		var kind := point.kind
		var col: Color = Atlas.LIGHT[kind]
		var pulse := sin(t * 2.4 + point.variation % 128)
		if kind == "lava":
			_glow(c, p, 54, col, 0.44 + pulse * 0.09)
		elif kind == "water" or kind == "swamp":
			_glow(c, p, 26, col, 0.22)
		else:
			var intensity := 0.135 if kind in ["ore", "spice", "relic"] else 0.22
			if point.visible_joints and kind != "gate":
				intensity *= 0.72
			_glow(c, p, 31, col, intensity + pulse * 0.055)
			if pulse > 0.94 and kind in ["crystal", "ore", "relic", "cap"]:
				var ox := (point.variation % 7) - 3
				var oy := ((point.variation >> 3) % 7) - 3
				_r(c, p, ox - 2, oy, 5, 1, col.lightened(0.35))
				_r(c, p, ox, oy - 2, 1, 5, col.lightened(0.35))
				_r(c, p, ox, oy, 1, 1, Color.WHITE)


func _dust(mine, c: CanvasItem, cam: Vector2, t: float) -> void:
	for i in range(19):
		var speed := float(5 + i % 9)
		var x := fposmod(83.0 * i - cam.x * 0.7 + 4 * sin(t * 1.2 + i), 480)
		var y := fposmod(47.0 * i - cam.y * 0.8 - t * speed, 270)
		if y + cam.y < 8 or mine.solid(floori((x + cam.x) / TILE), floori((y + cam.y) / TILE)):
			continue
		var row := _zone(floori((x + cam.x) / TILE), floori((y + cam.y) / TILE), mine.biome)
		var col: Color = MOTES[row]
		var a := 0.36 + 0.33 * sin(t * 1.7 + i * 1.8)
		var p := Vector2(x, y).round()
		_r(c, p, 0, 0, 1 + int(i % 5 == 1), 1, Color(col, a))
		if i % 6 == 1:
			_glow(c, p, 7, col, a * 0.26)


# Iron-rich layers share a world-space phase. Broken lenses and sparse
# highlights follow the bedding even when adjacent basalt tiles fall.
func _basalt(c: CanvasItem, p: Vector2, cell: Vector2i, habitat: int, h: int, flying:=false) -> void:
	var blue:Color=Atlas.TERRAIN[habitat].lerp(Color("6387a0"),.56)
	var dark:=Color("0a1121a8")
	var shift:=_depth.atmosphere.seed_id%67
	for j in 10:
		if flying and j not in range(2,8):continue
		var x:=cell.x*20+j*2+shift
		var phase:=floori(2.6*sin(x*.088)+1.8*sin(x*.17)-x*.27)
		for band in 2:
			var y:=posmod(phase-cell.y*20+band*8,17)
			var stripe:=floori((cell.y*20+y-phase)/17.0)
			var length:=3+posmod(stripe*5+band,3)
			var thickness:=mini(length,20-y)
			if thickness<=0:continue
			_r(c,p,j*2,y,2,thickness,dark)
			var polish:=sin(.115*x+stripe*2.3+band*.6)
			if polish>-.5 and thickness>=2:
				_r(c,p,j*2,y+1,2,1,Color(blue,.38+.27*polish))
			if polish>.85 and thickness>=3:
				_r(c,p,j*2,y+1,2,1,Color("c6d7e3ac"))
	for i in 3:
		var dx:=4+(h>>(i*3))%11
		var dy:=2+(h>>(9+i*3))%15
		_r(c,p,dx,dy,2,1,Color(blue,.59))
		_r(c,p,dx+1,dy-1,1,1,Color("9eb5ca80"))


func _fault(c: CanvasItem, p: Vector2, t: float) -> void:
	var glow := 0.56 + 0.35 * sin(4 * t)
	_glow(c, p + Vector2(10, 9), 21, Color("ffaf59"), glow * 0.48)
	for j in range(10):
		var x: int = [12, 11, 9, 7, 6, 10, 12, 10, 9, 8][j]
		_r(c, p, x - 2, j * 2, 5, 2, Color("381f37"))
		_r(c, p, x, j * 2, 2, 2, Color("ff7846"))
		_r(c, p, x, j * 2, 1, 2, Color(Color("fff2a2"), glow))
	for j in range(4):
		_r(c, p, 11 + 2 * j, 9 - j, 2, 1, Color("ffb753"))
		_r(c, p, 7 - 2 * j, 9 + j, 2, 1, Color("ffd676"))


func _mount(c: CanvasItem, p: Vector2) -> void:
	_r(c, p, 3, 3, 5, 4, Color("30213b"))
	_r(c, p, 4, 2, 3, 6, Color("30213b"))
	_r(c, p, 4, 3, 3, 3, Color("966541"))
	_r(c, p, 4, 3, 2, 1, Color("eac287"))
	_r(c, p, 5, 4, 1, 2, Color("321e39"))


func _joined(moving:Dictionary,i:int,offset:int)->bool:
	return moving.has(i) and absi(int(moving[i].offset)-offset)<6


func _falling(mine, c: CanvasItem, cam: Vector2, t: float) -> void:
	var moving:Dictionary=mine.physics.falling
	var width:int=mine.width
	for i:int in moving:
		var b:Dictionary=moving[i]
		var x:int=i%width-mine.half_width
		var y:=i/width
		var p:=Vector2(x*TILE,y*TILE+roundf(b.offset/12.0))-cam
		if p.x < -24 or p.x > 486 or p.y < -24 or p.y > 274:continue
		var sy:int=b.from/width
		var h:=absi(hash(Vector3i(x,sy,mine.seed_id)))
		var above:=_joined(moving,i-width,b.offset)
		var below:=_joined(moving,i+width,b.offset)
		var left:=i%width>0 and _joined(moving,i-1,b.offset)
		var right:=i%width<width-1 and _joined(moving,i+1,b.offset)
		if b.delay>0:p.x+=1 if b.delay%4<2 else -1
		if b.kind in ["icicle","spire"]:
			Loose.draw(c,p,b.kind,h,x,sy,not above,not below,true,t)
			continue
		var spec := _v23_tile_spec(b.kind, sy, h, not above)
		var src: Rect2 = spec[0]
		var tint: Color = spec[1]
		if not below:
			c.draw_rect(Rect2(p + Vector2(1, 19), Vector2(18, 3)), Color("050a14", 0.36))
		c.draw_texture_rect_region(V23_TILES, Rect2(p, BLOCK), src, tint)
		if not above and b.kind != "obsidian":
			c.draw_rect(Rect2(p + Vector2(0, 0), Vector2(20, 1)), Color("fff4d4", 0.36))
		if not left and b.kind != "obsidian":
			c.draw_rect(Rect2(p + Vector2(0, 1), Vector2(1, 18)), Color("d8ecff", 0.22))
		if not right:
			c.draw_rect(Rect2(p + Vector2(19, 1), Vector2(1, 18)), Color("090e1c", 0.45))
		if not below:
			c.draw_rect(Rect2(p + Vector2(0, 19), Vector2(20, 1)), Color("070c18", 0.55))
		if not above:
			if b.speed > 10:
				var dust_col := tint.lightened(0.22)
				for k in 3:
					var l := 3 + posmod(h + k * 71 + int(t * 48), 11)
					_r(c, p, k * 6 + 3, -l, 1, 2, Color(dust_col, 0.72))
			if b.delay > 1 and h % 3 == 0:
				_fault(c, p, t)
