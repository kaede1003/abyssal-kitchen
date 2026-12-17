extends RefCounted
## Shared visual and collection boundaries for the 80 m planet. Coordinates
## are tile indices relative to the centre winch, with depth positive down.
## A landmark is a direction to search in, never a promised open tile.

const NAMES := [
	"", "荧苔浅层", "斑斓沉积岩", "赤砂荒漠", "巨树雨林", "喀斯特暗河",
	"珊瑚潮窟", "悬浮孢林", "霜镜冻土", "纯液深海", "鸣晶矿洞", "腐化之地",
	"蚀骨毒沼", "磁暴矿脊", "古械断层", "熔岩地狱", "星核裂隙",
]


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
	return "%s · 深 %d m" % [side, p.y]
