extends SceneTree
## Run with godot --headless --script tests/caverns.gd
## Append -- --stress for a 1,024-planet sweep and 48 full extractions.

const Cave = preload("res://game/world/caverns.gd")
var failures := 0


func _verify(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 10:
			push_error(message)


func _snapshot(cave: RefCounted) -> int:
	var cells := PackedStringArray()
	for y in range(81):
		for x in range(-48, 49):
			cells.push_back(cave.tile(x, y))
	return hash(cells)


func _progression(cave: RefCounted, planet: int) -> void:
	_verify(cave.gate.x == Cave.vault_column(planet), "Guest directs the player to the wrong vault")
	_verify(cave.vault.y == 52 and abs(cave.vault.x) <= 12, "Vault unreachable with third rope")
	_verify(cave.tile(0, -1) == "air" and cave.solid(0, 81), "Map boundaries")
	_verify(cave.tile(49, 4) == "bedrock" and cave.hardness(-49, 4) < 0, "Map sides")
	for v in range(44, 54):
		for dx in range(-9, 10):
			var x: int = cave.gate.x + dx
			if v == 44 and absi(dx) <= 2:
				_verify(cave.tile(x, v) == "gate" and cave.hardness(x, v) > 0, "Locked entry")
				_verify(cave.tile(x, v - 1) == "air", "Obstructed entry")
			elif v == 44 or v == 53 or absi(dx) == 9:
				_verify(cave.tile(x, v) == "bedrock", "Vault breach")
			else:
				_verify(cave.tile(x, v) == "air", "Arena obstruction")
	for spawn in cave.spawns:
		_verify(cave.tile(spawn.x, spawn.y) == "air", "Spawn in obstacle")
		_verify(cave.solid(spawn.x, spawn.y + 1), "Spawn over gap")
		_verify(abs(spawn.x - cave.gate.x) > 9 or spawn.y < 44 or spawn.y > 52, "Uninvited monster")
	for stop in range(-20, 21, 10):
		var crab := false
		for spawn in cave.spawns:
			if spawn.kind == "crab" and absi(spawn.x - stop) == 3 and spawn.y < 8:
				crab = true
		_verify(crab, "Missing first encounter")
		var items := {}
		for x in range(stop - 3, stop + 4):
			for y in range(19):
				var kind: String = cave.tile(x, y)
				items[kind] = items.get(kind, 0) + 1
		for kind in ["ore", "stone", "cap", "spice", "crystal", "eel", "relic"]:
			_verify(items.has(kind), "No %s near stop %d" % [kind, stop])
		_verify(items.ore >= 4 and items.stone >= 3 and items.cap >= 3, "Starter materials %d at %d" % [planet,stop])
		_verify(cave.tile(stop, 1) == "cap" and cave.tile(stop, 2) == "ore", "Empty starter shaft")


func _persistence() -> void:
	var state := {}
	var c := Cave.new()
	c.setup(117, 2, 1, state)
	# The guaranteed copper sprout can grow on either side of a stop.
	for x in [-2, 0, 2]:
		c.dig(x, 1)
	c.dig(c.gate.x, 44)
	c.dig(c.gate.x + 8, 44)
	c.sync_save()
	var stored: Dictionary = JSON.parse_string(JSON.stringify(state))
	var reload := Cave.new()
	reload.setup(117, 2, 1, stored)
	_verify(_snapshot(reload) == _snapshot(c), "Save roundtrip changed geology")
	_verify(reload.tile(reload.gate.x + 8, 44) == "bedrock", "Impervious wall drilled")
	stored.caches = [{"x": -2, "y": 2}, {"x": 2, "y": 2}]
	reload.setup(117, 2, 2, stored)
	_verify(reload.tile(-2, 1) == "air" and reload.tile(2, 1) == "air", "Cache buried by regrowth")
	stored.caches.clear()
	reload.setup(117, 2, 2, stored)
	_verify(reload.tile(-2, 1) == "air" and reload.tile(2, 1) == "air",
		"Garden regrew during the same dive after cache recovery")
	reload.setup(117, 2, 3, stored)
	_verify(reload.tile(-2, 1) == "ore" or reload.tile(2, 1) == "ore", "Garden failed to renew")
	_verify(reload.tile(0, 1) == "air", "Main shaft closed")
	_verify(reload.tile(reload.gate.x, 44) == "air", "Boss gate resealed")


func _exhaustion(cave: RefCounted, planet: int, biome: int, state: Dictionary) -> void:
	# Continuation after extreme play: mine every harvestable cell on a
	# planet, reload from JSON, then check that all supply loops recover.
	for y in range(Cave.DEPTH + 1):
		for x in range(-Cave.HALF_WIDTH, Cave.HALF_WIDTH + 1):
			cave.dig(x, y)
	cave.sync_save()
	var stored: Dictionary = JSON.parse_string(JSON.stringify(state))
	cave.setup(planet, biome, 4, stored)
	for stop in range(-20, 21, 10):
		var renewed := {}
		for x in range(stop - 3, stop + 4):
			for y in range(28):
				var kind: String = cave.tile(x, y)
				renewed[kind] = renewed.get(kind, 0) + 1
		for item in ["stone", "ore", "crystal", "cap", "spice", "eel", "chip", "relic"]:
			_verify(renewed.has(item), "Renewable source failed: %s at %d on %d" % [item, stop, planet])
		_verify(not cave.solid(stop, 0), "Regrowth blocked the surface winch")
	_verify(cave.tile(cave.gate.x, 44) == "air", "Cleared vault became inaccessible")


func _relief() -> void:
	var cave := Cave.new()
	var state := {}
	cave.setup(8339, 0, 1, state)
	var masks := {}
	var first := -1
	for y in range(81):
		for x in range(-48, 49):
			var column := cave.volume.column(x, y)
			var walkable := not cave.solid(x, y)
			_verify((column & 7) == (0 if walkable else 7), "Front slices disagree with collision")
			masks[column] = true
			if first < 0 and (column & 120) != 0 and cave.hardness(x, y) > 0:
				first = y * Cave.WIDTH + x + Cave.HALF_WIDTH
	_verify(masks.size() > 10 and first >= 0, "Missing variable-depth relief")
	var px := first % Cave.WIDTH - Cave.HALF_WIDTH
	var py := first / Cave.WIDTH
	var mask := cave.volume.column(px, py)
	cave.dig(px, py)
	_verify(cave.volume.column(px, py) == (mask & 120), "Drill damaged rear layers")
	var restored := Cave.new()
	restored.setup(8339, 0, 1, JSON.parse_string(JSON.stringify(state)))
	_verify(restored.volume.column(px, py) == (mask & 120), "Reload changed cut relief")


func _stress() -> void:
	var c := Cave.new()
	var columns := {}
	for i in range(1024):
		var planet := hash(Vector2i(i * 777, i * 311))
		var world := {}
		c.setup(planet, i % 3, 1, world)
		_progression(c, planet)
		columns[c.gate.x] = true
		var hazards := {}
		for y in range(8, 44):
			for x in range(-Cave.HALF_WIDTH, Cave.HALF_WIDTH + 1):
				hazards[c.tile(x, y)] = true
		for fluid in ["lava", "swamp", "water"]:
			_verify(hazards.has(fluid), "Missing %s on %d" % [fluid, planet])
		var clear_lanes:=0
		for x in range(c.gate.x - 2, c.gate.x + 3):
			var unobstructed:=true
			for y in range(44):
				if not c.solid(x, y) or c.hardness(x, y)>0:continue
				unobstructed=false
				# The tutorial shrine is on the far right edge of the
				# westernmost approach. Its door opens via the lever.
				var room:Dictionary=c.sites.rooms[0]
				_verify(c.gate.x==-7 and x==-5 and c.tile(x,y)=="site_door"
					and room.id=="R001" and room.mode=="lever" and Vector2i(x,y) in room.doors
					and c.tile(room.lever.x,room.lever.y)=="air",
					"Indestructible %s before gate on %d at %d,%d" % [c.tile(x,y),planet,x,y])
			if unobstructed:clear_lanes+=1
		_verify(clear_lanes>=4,"At least four direct drill lines into every arena")
		if i < 48:
			_exhaustion(c, planet, i % 3, world)
	_verify(columns.size() == 12, "Not all vault positions appeared")
	print("Caverns stress | 1,024 planets, 5,120 starts, 48 complete extractions")


func _initialize() -> void:
	var unique := {}
	for i in range(32):
		var planet := (i - 10) * 19687
		var c := Cave.new()
		c.setup(planet, i % 3, 1, {})
		_progression(c, planet)
		var layout := _snapshot(c)
		unique[layout] = true
		var initial := c.spawns.duplicate(true)
		c.setup(planet, i % 3, 1, {})
		_verify(_snapshot(c) == layout and c.spawns == initial, "Generation is nondeterministic")
	_verify(unique.size() == 32, "Duplicate worlds")
	_persistence()
	_relief()
	if "--stress" in OS.get_cmdline_user_args():
		_stress()
	else:
		var world := {}
		var strip := Cave.new()
		strip.setup(1407, 2, 1, world)
		_exhaustion(strip, 1407, 2, world)
	print("Caverns | 32 seeds, 160 approaches, save and regrowth | %d errors" % failures)
	quit(1 if failures else 0)
