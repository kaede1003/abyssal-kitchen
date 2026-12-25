extends RefCounted
## The winch follows the shortest clear chain of *body* positions.
## Checking clearance with the diver's full profile guarantees a reversible
## trip even round a sharp corner or across a tunnel only one tile high.

const Hose = preload("res://game/world/dive_cable.gd")
const TILE := 20.0
const HALF := Vector2(5, 9)
const EPS := 0.001
var cave
var hose := Hose.new()
var center: Vector2
var _in_sand := false
var anchor: Vector2
var home_anchor: Vector2
var relay_id: String = ""
# The only limit is cable actually paid out along the routed path. The
# auxiliary spool simply adds length; there is no straight-line leash, so a
# diver can walk sideways as far as the spool allows.
var reach: float
var reserve:=0.
var max_length: float:
	get:
		return reach+reserve
var length := 0.0
var taut := false
var bends: Array[Vector2] = []
var _fixed := 0.0
var _reel_origin := Vector2.ZERO
var _reeled := 0.0


func setup(field, origin: Vector2, max_tiles: float, saved: Array, extra_spool:=false,
		anchor_override := Vector2.INF, saved_relay_id: String = "") -> void:
	cave = field
	hose.reset()
	home_anchor = origin
	if anchor_override.is_finite() and not saved_relay_id.is_empty() and fits(anchor_override):
		anchor = anchor_override
		relay_id = saved_relay_id
	else:
		anchor = origin
		relay_id = ""
	reach = max_tiles * TILE
	# v0.26: the rope level alone defines the paid-out length (HUD, workshop
	# and physics agree). The old gulf spool silently added a hidden leash.
	reserve = 0.
	center = anchor
	bends = [anchor]
	_fixed = 0.0
	length = 0.0
	taut = false
	_in_sand=true
	for endpoint in saved:
		var point := Vector2(endpoint[0], endpoint[1])
		if not clear(center, point) or not fits(point):
			# If an old save references removed terrain, respawn at the last
			# safe bend. No cargo or expedition progress is deleted.
			break
		_move_to(point)
	polish()
	_in_sand=false


func reanchor(new_anchor: Vector2, new_relay_id: String = "") -> void:
	anchor = new_anchor
	relay_id = new_relay_id
	bends = [new_anchor]
	_fixed = 0.0
	_reeled = 0.0
	length = 0.0
	taut = false
	hose.reset()
	if not fits(center) or not clear(new_anchor, center) or new_anchor.distance_to(center) > max_length:
		center = new_anchor
	polish()


func is_reanchored() -> bool:
	return not relay_id.is_empty()


func packed() -> Array:
	var result := []
	for i in range(1, bends.size()):
		result.append([bends[i].x, bends[i].y])
	result.append([center.x, center.y])
	return result


func _wall(x:int,y:int,cord:bool)->bool:
	# A cable can remain embedded in recent sand. Movement, rays and
	# projectiles still hit the settled material.
	return cave.solid(x,y) and not (cord and "physics" in cave and cave.physics!=null and cave.tile(x,y)=="sand" and cave.physics.placed.has(y*cave.width+x+cave.half_width))


func fits(point: Vector2) -> bool:
	var tl := Vector2i(((point - HALF + Vector2.ONE * EPS) / TILE).floor())
	var br := Vector2i(((point + HALF - Vector2.ONE * EPS) / TILE).floor())
	return not (_wall(tl.x, tl.y,_in_sand) or _wall(br.x, br.y,_in_sand)
		or _wall(tl.x, br.y,_in_sand) or _wall(br.x, tl.y,_in_sand))


# Sweep both leading edges over every grid boundary, rather than sampling
# regularly: diagonal corner crossings can be fractions of a pixel wide.
func clear(a: Vector2, b: Vector2, half: Vector2 = HALF) -> bool:
	# Always evaluate in the same direction. Use scalar doubles for the
	# crossing times to avoid accumulating float32 drift at far corners.
	if b.x < a.x or (a.x == b.x and b.y < a.y):
		var previous := a
		a = b
		b = previous
	return _sweep(a,b,half,false)==1.0


# Clip in firing order. The earliest contact may be on either axis.
# Stop slightly short of a blocked face so endpoint effects remain visible.
func clip(a:Vector2,b:Vector2,half:Vector2)->Vector2:
	var fraction:=_sweep(a,b,half,true)
	return b if fraction==1.0 else a.lerp(b,fraction)


func _sweep(a:Vector2,b:Vector2,half:Vector2,clip_at_wall:bool)->float:
	var fraction:=1.0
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
				if _wall(cell if axis == 0 else cross, cross if axis == 0 else cell, half==HALF):
					if not clip_at_wall:return 0.
					fraction=minf(fraction,maxf(0.,(boundary-edge-direction*EPS)/delta))
					break
			if fraction<1.0 and (boundary-edge)/delta>=fraction:break
	return fraction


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
	var remaining := maxf(0.0, reach + reserve - _fixed)
	var leg: Vector2 = point - bends[-1]
	if leg.length() > remaining:
		taut = true
		point = bends[-1] + leg.limit_length(remaining)
		# Never yank the diver backwards: if the clamped point is behind
		# where they already stand, simply stop at the current position.
		if not fits(point) or not clear(center, point) or bends[-1].distance_to(point) < bends[-1].distance_to(center) - EPS:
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


# The wind can cut diagonally across an open bend, but the whole body
# still sweeps through terrain. A new obstruction interrupts the glide.
func glide(point:Vector2)->bool:
	if not fits(point) or not clear(center,point):return false
	_move_to(point)
	return not taut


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


# Install a legal return path when a newly landed keystone crosses a bend.
# Keep the diver in place whenever another body-width passage reaches them.
# If sealed in a pocket, the emergency winch catches at the nearest reachable
# open tile instead of clipping the cable or leaving the player in solid rock.
func protect() -> bool:
	_in_sand=true
	var moved:=_restore_path()
	_in_sand=false
	return moved


func _restore_path()->bool:
	var previous := center
	var valid := fits(center)
	if valid:
		for j in range(bends.size()):
			var b: Vector2 = bends[j + 1] if j + 1 < bends.size() else center
			if not fits(b) or not clear(bends[j], b):
				valid = false
				break
	if valid:
		return false
	var start := Vector2i((anchor / TILE).floor())
	var target := Vector2i((center / TILE).floor())
	var queue: Array[Vector2i] = [start]
	var from := {start: start}
	var cost := {start: 0.0}
	var best := start
	var closest := anchor.distance_squared_to(previous)
	var read := 0
	while read < queue.size():
		var cell := queue[read]
		read += 1
		if cell == target:
			best = cell
			break
		for offset in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
			var next: Vector2i = cell + offset
			if next.y < -1 or from.has(next) or _wall(next.x,next.y,true):
				continue
			var reach := float(cost[cell]) + TILE
			if reach > self.reach + reserve + EPS:
				continue
			var p := (Vector2(next) + Vector2(0.5, 0.5)) * TILE
			var distance := p.distance_squared_to(previous)
			if distance < closest:
				closest = distance
				best = next
			from[next] = cell
			cost[next] = reach
			queue.append(next)
	var path: Array[Vector2] = []
	while best != start:
		path.push_back((Vector2(best) + Vector2(0.5, 0.5)) * TILE)
		best = from[best]
	bends = [anchor]
	center = anchor
	_fixed = 0.0
	_reeled = 0.0
	length = 0.0
	taut = false
	for j in range(path.size() - 1, -1, -1):
		_move_to(path[j])
	if fits(previous) and clear(center, previous):
		_move_to(previous)
	polish()
	return previous.distance_squared_to(center) > 0.01


# Only outward motion can do work against a cable at full extension.
# Tangential momentum still carries the diver round the last rock corner.
func limit_velocity(velocity: Vector2) -> Vector2:
	if not taut or bends.is_empty():
		return velocity
	var axis := (center - bends[-1]).normalized()
	if axis.is_zero_approx():
		return Vector2.ZERO
	return (velocity - axis * maxf(0.0, velocity.dot(axis))).limit_length(103.0)
