extends RefCounted
## A 4-corner survey fade is indexed by the existing saved chart. No separate
## version of exploration is generated here. Deep runs stay lit on a return
## journey, but the area beyond the chart remains physically occluded.
const SHEET = preload("res://game/art/strata/fog.png")
const Atlas = preload("res://game/world/cavern_atlas.gd")
const SIZE := Vector2(20, 20)
const PATCH := Vector2(40, 40)
var bounds := Rect2i(-48, 0, 97, 81)
var _cache := Vector2i(-1000, -1000)
var _focus := Vector2i(-1000, -1000)
var _battle := false
var _rects: Array[Rect2] = []
var _source: Array[Rect2] = []


func known(seen: PackedByteArray, x: int, y: int, gate: Vector2i, battle: bool) -> bool:
	if y <= 0:
		return true
	if battle and absi(x - gate.x) <= 10 and y >= gate.y - 1 and y <= gate.y + 10:
		return true
	if not bounds.has_point(Vector2i(x, y)):
		return false
	return seen[y * bounds.size.x + x - bounds.position.x] != 0


func _index(seen: PackedByteArray, start: Vector2i, gate: Vector2i, battle: bool) -> void:
	_rects.clear()
	_source.clear()
	for y in range(maxi(0, start.y), start.y + 16):
		var nw := known(seen, start.x, y, gate, battle)
		var sw := known(seen, start.x, y + 1, gate, battle)
		for x in range(start.x, start.x + 26):
			var ne := known(seen, x + 1, y, gate, battle)
			var se := known(seen, x + 1, y + 1, gate, battle)
			var bits := int(nw) + int(ne) * 2 + int(sw) * 4 + int(se) * 8
			nw = ne
			sw = se
			if bits == 15:
				continue
			var variant := posmod(x, 4) + posmod(y, 4) * 4
			_rects.append(Rect2(Vector2(x + 0.5, y + 0.5) * SIZE, SIZE))
			_source.append(Rect2(Vector2(bits, variant) * PATCH + Atlas.BIAS, PATCH))


func paint(c: CanvasItem, cam: Vector2, mine, player: Vector2) -> void:
	# The actor publishes its live chart through the expedition view.
	# Art galleries intentionally render a panorama in the absence of a run.
	var run: Variant = c.get("dive") if "dive" in c else null
	if not is_instance_valid(run) or not "seen" in run:
		return
	bounds=Rect2i(-mine.half_width,0,mine.width,mine.depth+1)
	var seen: PackedByteArray = run.seen
	if seen.size() != bounds.size.x * bounds.size.y:
		return
	var gate: Vector2i = mine.gate
	var focus := Vector2i(((player - Vector2(0, 9)) / SIZE).floor())
	var battle := (absi(focus.x - gate.x) <= 9 and focus.y >= gate.y and focus.y <= gate.y + 9)
	if "fauna" in run and run.fauna and run.fauna.boss_active:
		battle = true
	var postprocessed: bool = "sight" in run and run.sight.project(cam)
	var start := Vector2i((cam / SIZE).floor()) - Vector2i.ONE
	if not postprocessed and (start != _cache or focus != _focus or battle != _battle):
		_index(seen, start, gate, battle)
		_focus = focus
		_cache = start
		_battle = battle
	# The ambient light falls off continuously past the first sunlit shafts.
	# The field is transparent on the chef, preserving all action silhouettes.
	if Atlas.shade and player.y > 68 and not battle:
		var darkness := smoothstep(68.0, 1580.0, player.y)
		var radius := Vector2(360, 301).lerp(Vector2(249, 209), darkness)
		var p := (player - cam - Vector2(0, 10)).round()
		c.draw_texture_rect(Atlas.shade, Rect2(p - radius, radius * 2), false,
				Color(0.019, 0.025, 0.088, darkness * 0.34))
	if postprocessed:
		return
	for i in _rects.size():
		var at := _rects[i]
		at.position -= cam
		c.draw_texture_rect_region(SHEET, at, _source[i])
