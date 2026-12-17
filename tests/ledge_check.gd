extends SceneTree
## godot --headless --script res://tests/ledge_check.gd
const Cave = preload("res://game/world/caverns.gd")
const Art = preload("res://game/world/cavern_art.gd")
const Ledge = preload("res://game/world/ledge.gd")
var checks := 0
var failures := 0
var stems := 0
var faces := 0
var shapes := {}


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 8:
			push_error(what)


func _initialize() -> void:
	_check(Ledge.SCARPS.get_size() == Vector2(1600,752), "Bad strip UVs")
	_check(Ledge.SPRIGS.get_size() == Vector2(560,1280), "Bad flora UVs")
	for id in [42,179,853,17201]:
		_test(id)
	_check(shapes.size() == 14, "Unreachable understory silhouette")
	_check(stems > 100 and stems * 3 < faces, "Ground cover obscures paths")
	print("Ledge art: ",checks," checks, ",shapes.size()," shapes, ",stems," / ",faces," exposed edges, ",failures," failures")
	quit(int(failures > 0))


func _test(id: int) -> void:
	var mine := Cave.new()
	mine.setup(id,id%3,1,{})
	var art := Art.new()
	var first := Vector2i(-1000,0)
	mine._art = art
	art._cache(mine,Vector2(-240,0))
	_check_geometry(art)
	var greens := art._ledges._ecotone(Vector2i(0,4))
	var amber := art._ledges._ecotone(Vector2i(6,4))
	var bridge := art._ledges._ecotone(Vector2i(3,4))
	_check(greens.g > greens.r and amber.r > amber.g,"Lost biome colours")
	_check(bridge.r < amber.r and bridge.r > greens.r and bridge.g > amber.g,"Unblended boundary")
	for y in range(0,80):
		for x in range(-47,48):
			var b := art._make_block(mine,x,y)
			if not b or not b.kind in ["rock","cap","stone","ore","chip","crystal","spice","eel","relic"]:
				continue
			faces += int(b.above) + int(b.below)
			if b.upper_growth >= 0:
				_check(mine.tile(x,y-1)=="air" and b.above,"Root behind a solid or liquid")
				shapes[b.upper_growth] = true
				stems += 1
			if b.lower_growth >= 0:
				_check(mine.tile(x,y+1)=="air" and mine.tile(x,y+2)=="air" and b.below,"Runner without clearance")
				shapes[b.lower_growth] = true
				stems += 1
				if first.x == -1000 and mine.hardness(x,y) >= 0.0 and y > 0:
					first = Vector2i(x,y)
			if y < 8 and x >= 3 and x <= 7:
				_check(b.upper_growth < 0 and b.lower_growth < 0,"Cistern stem collision")
	_check(first.x != -1000,"Missing harvestable overhang")
	if first.x == -1000:
		return
	var cam := Vector2(first * 20) - Vector2(220,120)
	art._cache(mine,cam)
	_check_geometry(art)
	var target = art._known.get(first)
	_check(target != null and target.lower_growth >= 0,"Out-of-date canopy before a cut")
	mine.dig(first.x,first.y)
	art._cache(mine,cam)
	_check_geometry(art)
	target = art._known.get(first)
	_check(target == null or target.lower_growth < 0,"Floating plant after removing its anchor")
	_check(mine.tile(3,6)=="rock" and mine.tile(6,6)=="dense","Cistern was disturbed")

func _check_geometry(art) -> void:
	var ledge: Ledge = art._ledges
	var bounds := Rect2(Vector2.ZERO, Ledge.SIZE + Ledge.BIAS * 2.0)
	_check(ledge._uv.size() == ledge._xy.size() and not ledge._uv.is_empty(), "Missing cliff vertices")
	var complete := true
	var coherent := true
	for i in range(0, ledge._uv.size(), 4):
		for j in 4:
			var u := ledge._uv[i + j] * Ledge.SIZE
			var v := ledge._uv[i + (j + 1) % 4] * Ledge.SIZE
			var a := ledge._xy[i + j]
			var b := ledge._xy[i + (j + 1) % 4]
			complete = complete and bounds.has_point(u)
			# End cuts must shorten geometry and source by the same amount.
			coherent = coherent and absf(u.distance_to(v) - 2.0 * a.distance_to(b)) < .002
	_check(complete, "Source outside the bank sheet")
	_check(coherent, "A terrace corner stretches the rock texture")
	for side: int in [Ledge.LEFT, Ledge.RIGHT, Ledge.BELOW]:
		var axis := Vector2i.RIGHT if side == Ledge.BELOW else Vector2i.DOWN
		var welded := true
		for cell: Vector2i in ledge._faces:
			if not (ledge._faces[cell] & side):
				continue
			var cut := ledge._trim(cell, side)
			var front: bool = (ledge._faces.get(cell - axis, 0) & side) != 0
			var back: bool = (ledge._faces.get(cell + axis, 0) & side) != 0
			welded = welded and (front == is_zero_approx(cut.x + cut.z))
			welded = welded and (back == is_zero_approx(cut.y + cut.w))
		_check(welded, "Detached corner or visible edge seam")
