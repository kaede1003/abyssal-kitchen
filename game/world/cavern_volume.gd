extends RefCounted
## Orthographic relief around the traversable XY slice. Seven voxels are
## packed into one byte per (x, y) column. The high bit marks evaluated cells.
## Front occupancy follows cave generation and is used for collision. Drilling
## cuts the three closest sheets. Deeper basalt remains visible in the tunnel.

const LAYERS := 7
const FRONT := 0b111
const BACK := 0b1111000
const GENERATED := 0x80
const VOID := ["air", "lava", "water", "swamp"]

var _seeded: PackedStringArray
var _columns := PackedByteArray()
var _width: int
var _gate: Vector2i
var _porosity := FastNoiseLite.new()


func _init(formation: PackedStringArray, stride: int, gate: Vector2i, world_seed: int) -> void:
	_seeded = formation.duplicate()
	_width = stride
	_gate = gate
	_columns.resize(formation.size())
	_porosity.seed = world_seed
	_porosity.frequency = 0.285
	_porosity.fractal_octaves = 2


func column(x: int, y: int) -> int:
	if absi(x) > _width / 2 or y < 0 or y >= _columns.size() / _width:
		return 0
	var index := y * _width + _width / 2 + x
	if _columns[index] & GENERATED:
		return _columns[index] & (GENERATED - 1)
	var occupied := _seeded[index] not in VOID
	var mask := FRONT if occupied else 0
	# Keep the landing pad and masonry of the guardian room level.
	if y >= 2 and not (absi(x - _gate.x) <= 9 and y >= _gate.y and y <= _gate.y + 9):
		for z in range(3, LAYERS):
			var threshold := -0.38 + 0.107 * (z - 3) if occupied else 0.76 - 0.065 * (z - 3)
			if _porosity.get_noise_3d(x, y, z) > threshold:
				mask |= 1 << z
	_columns[index] = mask | GENERATED
	return mask


func cut(index: int) -> void:
	var mask := column(index % _width - _width / 2, index / _width)
	_columns[index] = (mask & BACK) | GENERATED


func place(index: int) -> void:
	var mask := column(index % _width - _width / 2, index / _width)
	_columns[index] = mask | FRONT | GENERATED
