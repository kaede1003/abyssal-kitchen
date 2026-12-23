extends RefCounted
## Shared visual and collection boundaries for the expedition. Coordinates
## are tile indices relative to the centre winch, with depth positive down.
## A landmark is a direction to search in, never a promised open tile.

const NAMES := [
	"", "荧苔浅层", "斑斓沉积岩", "赤砂荒漠", "巨树雨林", "喀斯特暗河",
	"珊瑚潮窟", "悬浮孢林", "霜镜冻土", "纯液深海", "鸣晶矿洞", "腐化之地",
	"蚀骨毒沼", "磁暴矿脊", "古械断层", "熔岩地狱", "星核裂隙",
]

# The 16 biomes share one XY grid. The row table follows the same undulating
# boundaries for art, resource identification, roaming life and field notes.
const ORDER := [1, 2, 3, 4, 5, 6, 7, 12, 8, 9, 10, 11, 13, 14, 15, 16]
const Routes = preload("res://game/world/planet_routes.gd")
static var _worlds: Dictionary = {}


static func configure(seed_id: int, width: int, depth: int, story: bool = false, revision: int = 0) -> void:
	if width <= 97:
		_worlds.erase(seed_id)
		return
	if _worlds.has(seed_id):
		var old: Dictionary = _worlds[seed_id]
		if old.width == width and old.depth == depth and old.story == story and old.chart.revision == revision:
			return
	var chart := Routes.prepare(seed_id,width,revision)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(seed_id, 437))
	var order := ORDER.duplicate()
	if not story:
		# Retain a shallow nursery and a deep guardian while shuffling
		# neighbouring bands together within their pressure ranges.
		for pair: Vector2i in [Vector2i(1,3), Vector2i(4,8), Vector2i(9,12)]:
			for i in range(pair.y, pair.x, -1):
				var j := rng.randi_range(pair.x, i)
				var swap: int = order[j]
				order[j] = order[i]
				order[i] = swap
	var starts: Array[int] = [0, 18 if depth >= 240 else 9]
	var top_end: int = starts[1]
	var tail_start: int = (depth - 68) if depth >= 240 else (depth - 31)
	var min_band: int = 16 if depth >= 240 else 8
	for i in range(1, 12):
		var offset := 0 if story else rng.randi_range(-2 if depth >= 240 else -1, 2 if depth >= 240 else 1)
		var low: int = starts.back() + min_band
		var high := tail_start - min_band * (12 - i)
		starts.append(clampi(top_end + roundi((tail_start - top_end) * i / 12.0) + offset, low, high))
	if depth >= 240:
		starts.append_array([depth - 68, depth - 42, depth - 20, depth])
	else:
		starts.append_array([depth - 31, depth - 18, depth - 9, depth])
	var anchors: Array[Vector2i] = []
	anchors.resize(17)
	var rows := PackedByteArray()
	rows.resize(depth + 1)
	for i in 16:
		var x := (20 + 20 * ((i+1)%4)) * (-1 if i % 2 else 1)
		var center := Vector2i(x, (starts[i] + starts[i+1]) / 2)
		if chart.bog.has_point(center):
			center.x = 60 if revision==0 else -center.x
		anchors[order[i]] = center
		for y in range(starts[i], starts[i+1]):
			rows[y] = order[i]
	var slot := posmod(hash(Vector2i(seed_id, 814)), 4)
	var gate := (-1 if slot < 2 else 1) * (10 + 10 * (slot % 2))
	anchors[1] = Vector2i(0, 6)
	anchors[12] = chart.beds[1]
	anchors[14] = Vector2i(gate, depth - 20)
	rows[depth] = rows[depth-1]
	var offsets := PackedInt32Array()
	offsets.resize(width)
	for i in width:
		var x := i - width / 2
		offsets[i] = roundi(1.42 * sin(x*.102 + seed_id % 17) + .82 * cos(x*.27 + seed_id % 31))
	if _worlds.size() >= 16:
		_worlds.erase(_worlds.keys()[0])
	_worlds[seed_id] = {"width":width, "depth":depth, "story":story, "starts":starts,
		"chart":chart, "zones":order, "gate":gate, "anchors":anchors, "rows":rows, "offsets":offsets}


static func layers(seed_id: int) -> Dictionary:
	return _worlds.get(seed_id, {})


static func _wide_zone(x: int, y: int, plan: Dictionary, climate: int) -> int:
	if y <= 8 and absi(x) <= 12:
		return 2 if x >= 3 else 1
	if plan.chart.bog.has_point(Vector2i(x, y)):
		return 12
	if y >= plan.depth - 24 and y <= plan.depth - 13 and absi(x - plan.gate) <= 9:
		return 14
	var sample: int = plan.offsets[clampi(x + int(plan.width) / 2, 0, plan.width - 1)]
	var shift := 1 if climate == 7 else (-1 if climate == 3 else 0)
	return plan.rows[clampi(y + sample + shift, 0, plan.depth)]


static func _vault_x(seed_id: int) -> int:
	# Keep this in step with Caverns.vault_column. Preloading the owner
	# here would give the art path a cyclic script dependency.
	var roll := absi(hash(Vector2i(seed_id, 817))) % 12
	return (7 + roll % 6) * (-1 if roll < 6 else 1)


static func _edge(seed_id: int, climate: int, band: int) -> int:
	# A few columns of variation keep each biota within reach of a fixed
	# landing site, even if every climate is visited on the same planet.
	return absi(hash(Vector3i(seed_id, climate, band))) % 5 - 2


static func zone_at(x: int, y: int, seed_id: int, climate: int) -> int:
	if _worlds.has(seed_id):
		return _wide_zone(x, y, _worlds[seed_id], climate)
	if y < 9:
		if x < -13 + _edge(seed_id, climate, 0) + (2 if climate == 1 else 0):
			return 3
		if x > 14 + _edge(seed_id, climate, 1) - (2 if climate == 2 else 0):
			return 4
		return 2 if x >= 3 else 1
	if y < 20:
		if x < -11 + _edge(seed_id, climate, 2) + (2 if climate == 4 else 0):
			return 6
		if x > 11 + _edge(seed_id, climate, 3) - (2 if climate == 3 else 0):
			return 8
		return 5
	if y < 32:
		if x < -10 + _edge(seed_id, climate, 4) + (2 if climate == 2 else 0):
			return 7
		if x > 10 + _edge(seed_id, climate, 5) - (2 if climate == 6 else 0):
			return 11
		return 12
	if y < 44:
		var width := 10 + _edge(seed_id, climate, 6) - (2 if climate == 7 else 0)
		return 10 if absi(x) <= width else 15
	if y < 56:
		return 14 if absi(x - _vault_x(seed_id)) <= 9 else 13
	return 9 if y < 68 else 16


static func anchor(zone: int, seed_id: int, climate: int) -> Vector2i:
	if _worlds.has(seed_id) and zone > 0 and zone <= 16:
		return _worlds[seed_id].anchors[zone]
	match zone:
		1: return Vector2i(0, 5)
		2: return Vector2i(6, 5)
		3: return Vector2i(-20, 5)
		4: return Vector2i(20, 5)
		5: return Vector2i(0, 14)
		6: return Vector2i(-20, 14)
		7: return Vector2i(-20, 25)
		8: return Vector2i(20, 14)
		9: return Vector2i(0, 61)
		10: return Vector2i(0, 37)
		11: return Vector2i(20, 25)
		12: return Vector2i(0, 25)
		13: return Vector2i(20 if _vault_x(seed_id) < 0 else -20, 48)
		14: return Vector2i(_vault_x(seed_id), 48)
		15: return Vector2i(-20 if _edge(seed_id, climate, 7) < 0 else 20, 37)
		16: return Vector2i(0, 74)
		_: return Vector2i.ZERO


static func hint(zone: int, seed_id: int, climate: int) -> String:
	if zone < 1 or zone >= NAMES.size():
		return "未知区域"
	var p := anchor(zone, seed_id, climate)
	var side := "中央井" if p.x == 0 else "%s %d 格" % ["西" if p.x < 0 else "东", absi(p.x)]
	var meters := p.y * (5 if _worlds.has(seed_id) else 1)
	return "%s · 深 %d m" % [side, meters]
