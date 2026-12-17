extends RefCounted
## The winch follows the shortest clear chain of *body* positions.
## Checking clearance with the diver's full profile guarantees a reversible
## trip even round a sharp corner or across a tunnel only one tile high.

const TILE := 20.0
const HALF := Vector2(5, 9)
const EPS := 0.001
var cave
var center: Vector2
var anchor: Vector2
var max_length: float
var length := 0.0
var taut := false
var bends: Array[Vector2] = []
var _fixed := 0.0
var _reel_origin := Vector2.ZERO
var _reeled := 0.0


func setup(field, origin: Vector2, max_tiles: float, saved: Array) -> void:
	cave = field
	anchor = origin
	max_length = max_tiles * TILE
	center = anchor
	bends = [anchor]
	_fixed = 0.0
	length = 0.0
	for endpoint in saved:
		var point := Vector2(endpoint[0], endpoint[1])
		if not clear(center, point) or not fits(point):
			# If an old save references removed terrain, respawn at the last
			# safe bend. No cargo or expedition progress is deleted.
			break
		_move_to(point)
	polish()


func packed() -> Array:
	var result := []
	for i in range(1, bends.size()):
		result.append([bends[i].x, bends[i].y])
	result.append([center.x, center.y])
	return result


func fits(point: Vector2) -> bool:
	var tl := Vector2i(((point - HALF + Vector2.ONE * EPS) / TILE).floor())
	var br := Vector2i(((point + HALF - Vector2.ONE * EPS) / TILE).floor())
	return not (cave.solid(tl.x, tl.y) or cave.solid(br.x, br.y)
		or cave.solid(tl.x, br.y) or cave.solid(br.x, tl.y))


# Sweep both leading edges over every grid boundary, rather than sampling
# regularly: diagonal corner crossings can be fractions of a pixel wide.
func clear(a: Vector2, b: Vector2, half: Vector2 = HALF) -> bool:
	# Always evaluate in the same direction. Use scalar doubles for the
	# crossing times to avoid accumulating float32 drift at far corners.
	if b.x < a.x or (a.x == b.x and b.y < a.y):
		var previous := a
		a = b
		b = previous
	for axis in 2:
		var delta := b[axis] - a[axis]
		if absf(delta) < EPS:
			continue
		var other := 1 - axis
		var direction := 1 if delta > 0 else -1
		var edge := a[axis] + direction * (half[axis] - EPS)
		var start_tile := floori(edge / TILE)
		var end_tile := floori((edge + delta) / TILE)
		for cell in range(start_tile + direction, end_tile + direction, direction):
			var boundary := (cell + (1 if direction < 0 else 0)) * TILE
			var offset := a[other] + (b[other] - a[other]) * (boundary - edge) / delta
			var lo := floori((offset - half[other] + EPS) / TILE)
			var hi := floori((offset + half[other] - EPS) / TILE)
			for cross in range(lo, hi + 1):
				if cave.solid(cell if axis == 0 else cross, cross if axis == 0 else cell):
					return false
	return true


func _remove_last() -> void:
	var last: Vector2 = bends.pop_back()
	_fixed = maxf(0.0, _fixed - last.distance_to(bends[-1]))


func _move_to(point: Vector2) -> void:
	_reeled = 0.0
	while bends.size() > 1 and clear(bends[-2], point):
		_remove_last()
	if not clear(bends[-1], point):
		_fixed += bends[-1].distance_to(center)
		bends.append(center)
	var remaining := maxf(0.0, max_length - _fixed)
	var leg: Vector2 = point - bends[-1]
	if leg.length() > remaining:
		taut = true
		point = bends[-1] + leg.limit_length(remaining)
		if not fits(point) or not clear(center, point):
			point = center
	center = point
	length = _fixed + center.distance_to(bends[-1])


# Called when excavating. Removing a rock may release several bends at once.
func polish() -> void:
	_reeled = 0.0
	var path := bends.duplicate()
	path.append(center)
	bends = [anchor]
	_fixed = 0.0
	for i in range(1, path.size() - 1):
		if not clear(bends[-1], path[i + 1]):
			_fixed += bends[-1].distance_to(path[i])
			bends.append(path[i])
	length = _fixed + center.distance_to(bends[-1])


# Motion is split into short axis-aligned steps by the fixed-rate simulation.
func move_axis(axis: int, step: float) -> bool:
	if absf(step) < EPS:
		return false
	var point := center
	point[axis] += step
	var hit := not fits(point)
	if hit:
		var side := signf(step)
		var edge := (point[axis] + side * (HALF[axis] - EPS)) / TILE
		point[axis] = (floorf(edge) if step > 0 else ceilf(edge)) * TILE - side * HALF[axis]
	if not center.is_equal_approx(point):
		_move_to(point)
	return hit


func reel(distance: float) -> void:
	while distance > EPS:
		if _reeled == 0.0:
			_reel_origin = center
		var leg := _reel_origin.distance_to(bends[-1])
		_reeled += distance
		if _reeled + EPS < leg:
			center = _reel_origin.lerp(bends[-1], _reeled / leg)
			break
		center = bends[-1]
		distance = _reeled - leg
		_reeled = 0.0
		if bends.size() == 1:
			break
		_remove_last()
	length = _fixed + center.distance_to(bends[-1])
