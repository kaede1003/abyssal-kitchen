extends SceneTree
## godot --headless --script res://tests/cast_check.gd
## Check both artwork grids and exercise every action on a live canvas.

const Cast = preload("res://game/art/cast.gd")
const Rig = preload("res://game/art/cast_rig.gd")
const Gallery = preload("res://tests/cast_gallery.gd")


class Probe extends Node2D:
	var runs := 0
	var poses := 0
	var elapsed := 0

	func _draw() -> void:
		var start := Time.get_ticks_usec()
		var t := runs * 0.071
		var facing := 1 if runs % 2 == 0 else -1
		var size := 1.0 if runs % 4 < 2 else 2.0
		var p := Vector2(80, 80)
		for gear in ["none", "blade", "pulse", "drill"]:
			for action in Gallery.CHEF:
				Cast.chef(self, p, t, facing, action, gear, size, sin(t * 4.1) * PI / 2)
				poses += 1
		for kind in Gallery.GUESTS:
			for action in Gallery.GUEST_ACTIONS:
				Cast.guest(self, p, t, kind, facing, action, size)
				poses += 1
		Cast.guest(self, p, t, "cook", facing, "cook", size)
		poses += 1
		for kind in Gallery.BEASTS:
			for action in Gallery.BEAST_ACTIONS:
				Cast.beast(self, p, t, kind, facing, action, size)
				poses += 1
		for id in Rig.Icons.DATA:
			Cast.item(self, p, id, size)
			poses += 1
		elapsed += Time.get_ticks_usec() - start
		runs += 1


func _initialize() -> void:
	call_deferred("_run")


func _validate(key: String, rows: Array, width: int, height: int) -> bool:
	if rows.size() != height or rows.is_empty():
		push_error("Unexpected height for " + key)
		return false
	for row: String in rows:
		if row.length() != width:
			push_error("Unexpected width for " + key)
			return false
		for pixel in row:
			if not Rig.COLORS.has(pixel):
				push_error("Unknown pigment in " + key)
				return false
	return true


func _run() -> void:
	var tiles: Dictionary = Rig.Sprites.DATA.duplicate()
	tiles.merge(Rig.Icons.DATA)
	if tiles.size() != Rig.Detail.DATA.size() or tiles.size() != Rig.Sprites.DATA.size() + Rig.Icons.DATA.size():
		push_error("Each tile must have one unambiguous ID and one detailed alternate")
		quit(1)
		return
	for id in tiles:
		var rows: Array = tiles[id]
		var w: int = 12 if Rig.Icons.DATA.has(id) else rows[0].length()
		var h: int = 12 if Rig.Icons.DATA.has(id) else rows.size()
		if not _validate(id, rows, w, h) or not _validate(id, Rig.Detail.DATA.get(id, []), w * 2, h * 2):
			quit(1)
			return
		for density in [1, 2]:
			if Rig.texture(id, density).get_size() != Vector2(w * density, h * density):
				push_error("Unexpected raster dimensions for " + id)
				quit(1)
				return
	for target in Cast.ICON_ALIASES.values():
		if not Rig.Icons.DATA.has(target):
			push_error("Missing alias target " + target)
			quit(1)
			return
	var probe := Probe.new()
	root.add_child(probe)
	for frame in 48:
		probe.queue_redraw()
		await process_frame
	await process_frame
	var expected := 4 * Gallery.CHEF.size() + Rig.Icons.DATA.size()
	expected += Gallery.GUESTS.size() * Gallery.GUEST_ACTIONS.size() + 1
	expected += Gallery.BEASTS.size() * Gallery.BEAST_ACTIONS.size()
	if probe.runs != 48 or probe.poses != probe.runs * expected:
		push_error("Canvas did not render the requested pose sweep")
		quit(1)
		return
	print("Cast passed • %d compact/detailed tile pairs • %d poses • %.1f µs/pose including cache warmup" % [tiles.size(), probe.poses, float(probe.elapsed) / probe.poses])
	probe.queue_free()
	quit(0)
