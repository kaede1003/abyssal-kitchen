extends RefCounted
## Exercise the real generated hall, tether, tunnel persistence and foe codec
## without waiting on a campaign, digging animation or a combat autopilot.


static func enter(d) -> bool:
	var shaft: int = d.tile_at(d.rope.anchor).x
	var target := Vector2i.ZERO
	var cost := INF
	for room in d.cave.sites.rooms:
		var floor_row: int = room.origin.y + int(room.area.size.y) - 2
		if room.micro or floor_row < 80 or room.origin.y >= d.cave.ceiling - 10:
			continue
		if str(room.get("destiny", "boss")) not in ["boss", "warp"]:
			continue
		var door: Vector2i = room.origin + Vector2i(room.dir, maxi(2, int(room.area.size.y) - 3))
		var span := absi(shaft - door.x) + door.y
		if span < cost:
			cost = span
			target = door
	if not target.y:
		return false
	# Record a real, continuous cable down the initial well and through
	# the approach. Do not teleport the diver back into the room on reload.
	for y in range(0, target.y + 1):
		if d.cave.solid(shaft, y):
			d.cave.dig(shaft, y)
	for x in range(mini(shaft, target.x), maxi(shaft, target.x) + 1):
		if d.cave.solid(x, target.y):
			d.cave.dig(x, target.y)
	var bend: Vector2 = d.center_of(Vector2i(shaft, target.y))
	var perch: Vector2 = d.center_of(target)
	d.rope.setup(d.cave, d.rope.anchor, Game.attr("rope"),
			[[bend.x, bend.y], [perch.x, perch.y]], d.rope.reserve > 0.)
	d._update_position()
	d.view._focus = d.view._target()
	d.view.cam = d.view._focus.round()
	return d.actor == perch and d.fauna.free_guard.shrine(d).is_finite()
