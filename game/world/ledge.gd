extends RefCounted
## A plate, wall and soffit share colours at the same world-space corner.
## Rebuild only when the visible cave slice changes. All exposed faces
## and pressure cracks fit into one additional draw call.
const Habitats = preload("res://game/world/habitats.gd")
const SCARPS = preload("res://game/art/strata/scarps.png")
const SPRIGS = preload("res://game/art/strata/understory.png")
const BIAS := Vector2(0.015625,0.015625)
const SIZE := Vector2(1600,752)
const TONE := [
	Color.WHITE,Color("c0ef93"),Color("ffaf70"),Color("ffb754"),Color("85e197"),
	Color("72e1e9"),Color("fa9584"),Color("c58cea"),Color("b6e1ff"),
	Color("57b6ff"),Color("9992ff"),Color("f471aa"),Color("9dcc79"),
	Color("94a9d9"),Color("ce9181"),Color("ff6843"),Color("af83ff"),
]
const LEAF := [0,0,1,1,6,2,3,3,4,4,7,5,6,4,1,5,7]
const TAP := [1,2,3,3,2,1]
const LEFT := 1
const RIGHT := 2
const BELOW := 4
var _faces := {}
var live_cover := false
var _mesh: ArrayMesh
var _xy := PackedVector2Array()
var _uv := PackedVector2Array()
var _rgba := PackedColorArray()
var _ids := PackedInt32Array()
var _palette := {}
var _labels := {}
var _seed := 0
var _sky := -1
var _theme:=0
var _district:=0


func district(zone:int,id:int)->void:
	if zone==_theme and id==_district:return
	_theme=zone
	_district=id
	_palette.clear()


func rebuild(land: Array, seed_id: int, climate: int) -> void:
	if seed_id != _seed or climate != _sky or _labels.size() > 6144:
		_seed = seed_id
		_sky = climate
		_palette.clear()
		_labels.clear()
	_xy.clear()
	_uv.clear()
	_rgba.clear()
	_ids.clear()
	_faces.clear()
	for b in land:
		_faces[b.cell] = int(b.left) * LEFT + int(b.right) * RIGHT + int(b.below) * BELOW
	for b in land:
		if b.matrix.size.x <= 0 or b.kind in ["sand","icicle","spire"]:
			continue
		if b.kind == "dense":
			_pressure(b)
		if b.left or b.right or b.below or (b.above and b.cell.y > 0):
			_face(b)
	_mesh = null
	if _ids.is_empty():
		return
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _xy
	data[Mesh.ARRAY_TEX_UV] = _uv
	data[Mesh.ARRAY_COLOR] = _rgba
	data[Mesh.ARRAY_INDEX] = _ids
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)


func label(pos: Vector2i) -> int:
	if not _labels.has(pos):
		_labels[pos] = Habitats.zone_at(pos.x, pos.y, _seed, _sky)
	return _labels[pos]


func paint(c: CanvasItem, cam: Vector2) -> void:
	if _mesh:
		c.draw_mesh(_mesh, SCARPS, Transform2D(0.0, -cam))


func _ecotone(node: Vector2i) -> Color:
	if _palette.has(node):
		return _palette[node]
	var tint := Color(0,0,0,0)
	# A six-cell triangular filter includes both banks even on a one-tile
	# high step. Warming the green–ochre transition retains golden lichen.
	for dx in 6:
		for dy in 6:
			var pos := node + Vector2i(dx - 3, dy - 3)
			tint += TONE[label(pos)] * (TAP[dx] * TAP[dy])
	tint = Color(tint / 144.0,1.0)
	if _district and _theme:
		var weight:=preload("res://game/world/cavern_sculpt.gd").local_weight(node.y,_district)
		tint=tint.lerp(TONE[_theme],.13+weight*.64)
	var light := 0.94 + 0.055 * sin(.89 * node.x + .6 * node.y) + .035 * sin(.37 * node.x - .94 * node.y)
	tint = Color(tint * light,1.0)
	_palette[node] = tint
	return tint


func _face(b) -> void:
	var p: Vector2 = b.origin
	var cell: Vector2i = b.cell
	var a := _ecotone(cell)
	var e := _ecotone(cell + Vector2i.RIGHT)
	var f := _ecotone(cell + Vector2i.ONE)
	var d := _ecotone(cell + Vector2i.DOWN)
	# The same row/column keeps one phase all the way across the world.
	# A 40-cell run is wider than the complete viewport.
	var u := posmod(cell.x + hash(Vector2i(cell.y, _seed)), 40) * 40
	var v := posmod(cell.y + hash(Vector2i(_seed + 174, cell.x)), 40) * 40
	if b.below:
		_plates(p + Vector2(0, 5), Vector2(20, 0), Vector2(0, 20), Rect2(u, 384, 40, 40),
				d.lerp(Color("8eb6dc"), .42), f.lerp(Color("8eb6dc"), .42), _trim(cell, BELOW))
	if b.left:
		_plates(p - Vector2(3.5, 0), Vector2(0, 20), Vector2(20, 0), Rect2(v, 464, 40, 40),
				a.lerp(Color("86b5da"), .22), d.lerp(Color("86b5da"), .22), _trim(cell, LEFT))
	if b.right:
		_plates(p + Vector2(23.5, 0), Vector2(0, 20), Vector2(-20, 0), Rect2(posmod(v + 280, 1600), 464, 40, 40),
				e.lerp(Color("838dae"), .29), f.lerp(Color("838dae"), .29), _trim(cell, RIGHT))
	if b.above and cell.y > 0:
		var caps := (int(b.left) + 2 * int(b.right)) * 96
		_plates(p - Vector2(0, 7), Vector2(20, 0), Vector2(0, 24), Rect2(u, caps, 40, 48), a, e)
		_crown(b, a, e)


func _trim(cell: Vector2i, side: int) -> Vector4:
	# Clip the inner ends at an exposed corner. Texture coordinates
	# are clipped by exactly the same amount as their matching vertices.
	var axis := Vector2i.RIGHT if side == BELOW else Vector2i.DOWN
	var first := .36 if not (_faces.get(cell - axis, 0) & side) else 0.0
	var last := .36 if not (_faces.get(cell + axis, 0) & side) else 0.0
	return Vector4(first, last, 0, 0) if side == BELOW else Vector4(0, 0, first, last)


func _plates(p: Vector2, u: Vector2, v: Vector2, src: Rect2, a: Color, b: Color, trim := Vector4.ZERO) -> void:
	# Separate cool ink from the warmer, coloured upper planes. Both
	# triangles share their endpoints with the next pair down the wall.
	_quad(p, u, v, src, Color.WHITE.lerp(a, .15), Color.WHITE.lerp(b, .15), trim)
	src.position.y += src.size.y
	_quad(p, u, v, src, a, b, trim)


func _crown(b, a: Color, e: Color) -> void:
	# In an expedition, foreground leaves belong to the harvest ledger.
	# Never bake them into a permanent mesh underneath a cut stem.
	if live_cover:
		return
	var h: int = b.variation
	var cell: Vector2i = b.cell
	# Keep the compulsory fault, keystone and moving ledges clear.
	if b.upper_growth >= 0 or b.cracked or b.socket or b.kind == "dense":
		return
	if cell.y < 8 and cell.x >= 2 and cell.x <= 7:
		return
	var slot := -1
	if b.habitat in [1, 4, 7, 12]:
		if h % 5 <= 1:
			slot = (h >> 9) % 18
	elif b.habitat in [5, 6, 8, 9, 10, 13, 15, 16]:
		if h % 5 == 0:
			slot = 18 + (h >> 8) % 10
	elif h % 4 == 0:
		slot = 28 + (h >> 10) % 12
	if slot >= 0:
		_plates(b.origin - Vector2(0, 8), Vector2(20, 0), Vector2(0, 20), Rect2(slot * 40, 672, 40, 40), a, e)


func _pressure(b) -> void:
	# The fissure skirts stop at each exposed edge. Keep the stone
	# substrate visible under the long mineral folds.
	var x0 := 0 if b.left else -6
	var x1 := 20 if b.right else 26
	var h: int = (b.variation >> 3) % 25
	var source := Rect2(64*h + 12 + x0*2, 620, (x1-x0)*2, 40)
	var tint := Color.WHITE.lerp(TONE[b.habitat],.12)
	_quad(b.origin+Vector2(x0,0),Vector2(x1-x0,0),Vector2(0,20),source,tint,tint)


func _quad(p: Vector2, u: Vector2, v: Vector2, source: Rect2, a: Color, b: Color, trim := Vector4.ZERO) -> void:
	var i := _xy.size()
	_xy.append_array(PackedVector2Array([p + u*trim.x, p + u*(1.0-trim.y),
				p + u*(1.0-trim.w) + v, p + u*trim.z + v]))
	var lo := (source.position + BIAS)/SIZE
	var hi := (source.end + BIAS)/SIZE
	var w := Vector2(hi.x - lo.x, 0)
	_uv.append_array(PackedVector2Array([lo + w*trim.x, Vector2(hi.x,lo.y) - w*trim.y,
				hi - w*trim.w, Vector2(lo.x,hi.y) + w*trim.z]))
	_rgba.append_array(PackedColorArray([a,b,b,a]))
	_ids.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))


static func exposure(mine,b) -> void:
	if b.kind in ["sand","icicle","spire"]:return
	var a: Vector2i = b.cell
	var x := a.x
	var y := a.y
	# Leave landing shafts, the small shrine and the pressure-stone lesson
	# open, even where digging a new hole would expose a suitable root.
	if y < 8 and (absi(x) <= 1 or (x >= -6 and x <= -4) or (x >= 3 and x <= 7)):
		return
	if b.cracked or b.socket or b.kind == "dense" or (not b.above and not b.below):
		return
	for dx: int in [-2,-1,1,2]:
		if b.variation % 101 <= absi(hash(Vector3i(x+dx,y,mine.seed_id))) % 101:
			return
	# Excavating a fresh notch must not grow a mature plant immediately.
	var index: int = y * mine.width + x + mine.half_width
	if b.above and mine.tile(x,y-1)=="air" and int(mine._holes.get(str(index-mine.width),-1)) < mine.day:
		b.upper_growth = 8 + (b.variation >> 6) % 6
	if b.below and mine.tile(x,y+1)=="air" and mine.tile(x,y+2)=="air":
		if int(mine._holes.get(str(index+mine.width),-1)) >= mine.day or int(mine._holes.get(str(index+mine.width*2),-1)) >= mine.day:
			return
		b.lower_growth = _tip(b.variation, b.habitat)


static func _tip(h: int, habitat: int) -> int:
	var i := (h >> 4) % 8
	if habitat in [3,8,10,13,14,15]:
		i = 5 if i % 2 else 7
	elif habitat in [1,4] and i > 6:
		i = 2
	return i


static func runner(x: int, y: int, h: int, habitat: int, seed_id: int) -> int:
	for dx: int in [-2,-1,1,2]:
		if h % 101 <= absi(hash(Vector3i(x+dx,y,seed_id))) % 101:
			return -1
	return _tip(h, habitat)


static func sprig(c: CanvasItem, root: Vector2, b, index: int, t: float, bend := 0.0) -> void:
	var band: int = LEAF[b.habitat]
	if b.habitat in [1,2] and (b.variation >> 11) % 3 != 0:
		band = 6
	var u := 40 * index
	var v := 80 * band
	# Same-size sample grid as the rock. Hide the root by two native
	# pixels inside the solid so a camera snap cannot detach a tendril.
	var box := Rect2(root-Vector2(0,2),Vector2(20,40))
	var region := Rect2(u,v,40,80)
	if index >= 8:
		box = Rect2(root - Vector2(0,18),Vector2(20,20))
		region = Rect2(u,v+40,40,40)
	region.position += BIAS
	_draw_runner(c, box, region, Color("eff8ef"), bend)
	if index in [0,2,4,5,6,9,11,13]:
		var pulse := .58 + .36 * sin(2.5*t + b.variation%73)
		region.position.y += 640
		_draw_runner(c, box, region, Color(Color.WHITE,pulse), bend)


static func _draw_runner(c: CanvasItem, box: Rect2, region: Rect2, tint: Color, bend: float) -> void:
	if absf(bend) < .065:
		c.draw_texture_rect_region(SPRIGS,box,region,tint)
		return
	# The collar stays buried, while the distal joints trail the contact.
	for i in 20:
		var drift := roundf(smoothstep(.08,1.0,i/19.0) * bend * 13) * .5
		var strip := Rect2(box.position + Vector2(drift,i*2), Vector2(20,2))
		c.draw_texture_rect_region(SPRIGS,strip,Rect2(region.position+Vector2(0,i*4),Vector2(40,4)),tint)


static func seep(c: CanvasItem, p: Vector2, a: Vector2i, height: int, side: int,
		tone: Color, t := 0.0, surface := false) -> void:
	# Use the live fill as a mask. Bubble clusters on the two shores face
	# inwards and follow the free surface, never a submerged tile border.
	var u := posmod(a.x if not side else a.y, 40) * 40
	var warm := tone.r > tone.b and tone.r > tone.g
	if warm:
		tone = Color("ff9a48")
	if side == 0:
		var box := Rect2(p + Vector2(0, height - 3.5), Vector2(20, 16))
		var region := Rect2(Vector2(u, 544) + BIAS, Vector2(40, 32))
		c.draw_texture_rect_region(SCARPS, box, region, tone)
		return
	var start := p + Vector2(20 if side == 1 else 0, 0)
	var q := start - Vector2(3.5 * side, 0)
	var v := Vector2(16 * side, 0)
	var w := Vector2(0, height)
	var low := (Vector2(u + 40 - height * 2, 544) + BIAS) / SIZE
	var high := (Vector2(u + 40, 576) + BIAS) / SIZE
	c.draw_polygon(PackedVector2Array([q, q + w, q + w + v, q + v]), PackedColorArray([tone]),
			PackedVector2Array([low, Vector2(high.x,low.y), high, Vector2(low.x,high.y)]), SCARPS)
	if not surface or height < 5:
		return
	var k := posmod(a.x * 7 + a.y * 3 + side, 8)
	var frame := posmod(floori(t * (5.0 if warm else 6.5)) + k, 4)
	var left := start.x - (16 if side > 0 else 4)
	var width := -20 if side > 0 else 20
	var dst := Rect2(left, start.y - 5, width, 16)
	var src := Rect2(Vector2((k * 4 + frame) * 40, 576) + BIAS, Vector2(40, 32))
	c.draw_texture_rect_region(SCARPS, dst, src, tone)
