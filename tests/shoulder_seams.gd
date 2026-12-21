extends Node
## An offline geology audit only. Nothing here is imported by the pilot.
## --csv=... exports counts per habitat for the paired blind-test districts.
const Cave = preload("res://game/world/caverns.gd")
const Shoulders = preload("res://game/world/shoulder_seams.gd")
const Wind = preload("res://game/world/wind_hollows.gd")
const Districts = preload("res://game/core/districts.gd")
const Habitats = preload("res://game/world/habitats.gd")
const PORTS := {18:[45,"B012"], 23:[46,"B016"], 13:[29,"B014"], 15:[30,"B016"]}
enum { SHAFT_CELLS, OLD_SHAFT, NEW_SHAFT, OLD_FACE, OPEN_FACE, NEW_FACE, OPEN_WIND, NEW_WIND, MOVED, SUPPLY }
var output: FileAccess
var failed := 0
var checks := 0
var totals := PackedInt32Array()


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		if failed <= 12:
			push_error(why)


func _pair(port: int, relief: int) -> void:
	var c := Cave.new()
	var key := Districts.seed_for({"seed_id":42}, port)
	var state := {"continent":Districts.Route.chart(false), "district":port, "journey":true,
			"atlas":{"required":true, "crosscut":true}}
	state.continent.relief = relief
	var fresh := state.duplicate(true)
	c.setup(key, 0, PORTS[port][0], state, PORTS[port][1])
	var old := c._grid.duplicate()
	var cycles := c._gardens.duplicate()
	Shoulders.distribute(c, state)
	check(old == c._grid and cycles == c._gardens, "Existing charts must not migrate")
	fresh.atlas.gulf = true
	c.hollows = Wind.generate(c, fresh)
	var exposed := c._grid.duplicate()
	Shoulders.distribute(c, fresh)
	var test := Cave.new()
	test.setup(key, 0, PORTS[port][0], fresh, PORTS[port][1])
	check(c._grid == test._grid and c._gardens == test._gardens, "Integrated generation mismatch")
	if port == 18 and relief == 107:
		_harvest(test, old, fresh, PORTS[port][1])
	var axes := [1, -1, c.width, -c.width]
	var breeze := {}
	for path: Dictionary in c.hollows:
		for p: Vector2i in path.cells:
			var i := c.width * p.y + c.half_width + p.x
			check(c._grid[i] == "air", "Blocked wind route")
			if absi(p.x - path.well) >= 5:
				breeze[i] = true
				for step: int in axes:
					if exposed[i + step] == "air":
						breeze[i + step] = true
	var rows := {}
	for zone in range(1, 17):
		var row := PackedInt32Array()
		row.resize(SUPPLY + Cave.DEPOSITS.size())
		rows[zone] = row
	var inventory := {}
	var after := {}
	for x in range(-c.half_width, c.half_width + 1):
		var near := c.width
		for well in c.stops:
			near = mini(near, absi(well - x))
		for y in range(1, c.depth):
			var i := c.width * y + c.half_width + x
			var before := old[i]
			var current := c._grid[i]
			var was := before in Cave.DEPOSITS
			var has := current in Cave.DEPOSITS
			if near and not was and not has and exposed[i] == current:
				continue
			var zone := Habitats.zone_at(x, y, key, 0)
			var row: PackedInt32Array = rows[zone]
			if near == 0:
				row[SHAFT_CELLS] += 1
				row[OLD_SHAFT] += int(was)
				row[NEW_SHAFT] += int(has)
			if was:
				var tag := Vector4i(zone, y, Cave.DEPOSITS.find(before), cycles.get(i, 0))
				inventory[tag] = inventory.get(tag, 0) + 1
			if has:
				var tag := Vector4i(zone, y, Cave.DEPOSITS.find(current), c._gardens.get(i, 0))
				after[tag] = after.get(tag, 0) + 1
				row[SUPPLY + tag.z] += 1
			if exposed[i] != current:
				var p := Vector2i(x, y)
				check((was and current == "rock") or (has and exposed[i] == "rock" and near >= 3),
						"Only swap resources and side rock")
				check(not c.mainland._samples.has(p) and not c.mainland._supports.has(p) and
						not c.sites.pieces.has(p) and c.mainland._free_box(Rect2i(x, y, 1, 1)),
						"Disturbed a staged bed, support or monument")
				check(y >= 5 and (y >= 20 or absi(x) > 12), "Lost starter reserves")
				row[MOVED] += int(has)
				for step: int in axes:
					if was and old[i + step] == before:
						check(c._grid[i + step] == "rock", "Split an established lens")
			if near < 4:
				continue
			var was_open := false
			var now_open := false
			var windy := false
			for step: int in axes:
				was_open = was_open or old[i + step] == "air"
				now_open = now_open or exposed[i + step] == "air"
				windy = windy or breeze.has(i + step)
			row[OLD_FACE] += int(was_open and was)
			row[OPEN_FACE] += int(now_open and was)
			row[NEW_FACE] += int(now_open and has)
			row[OPEN_WIND] += int(windy and was)
			row[NEW_WIND] += int(windy and has)
	check(inventory == after and cycles.size() == c._gardens.size(), "Stock or renewal rates changed")
	for zone in rows:
		var row: PackedInt32Array = rows[zone]
		check(row[OLD_SHAFT] >= row[NEW_SHAFT], "Added straight-down rewards")
		check(row[NEW_FACE] > 0, "No exposed side resources in " + Habitats.NAMES[zone])
		if output:
			output.store_csv_line(PackedStringArray([relief, port, Habitats.NAMES[zone]] + Array(row)))
		for i in row.size():
			totals[i] += row[i]
	print("Pair: ", relief, " / ", port, "  checks ", checks, "  failed ", failed)


func _harvest(c, old: PackedStringArray, world: Dictionary, warden: String) -> void:
	for i: int in c._gardens:
		if old[i] != "rock" or c._grid[i] not in ["spice", "cap"]:
			continue
		var x: int = i % c.width - c.half_width
		var y: int = i / c.width
		var crop: String = c._grid[i]
		c.dig(x, y)
		c.sync_save()
		var saved := Cave.new()
		saved.setup(c.seed_id, 0, c.day, world, warden)
		check(saved.tile(x, y) == "air", "Moved crop reappeared after a same-day reload")
		var later := Cave.new()
		later.setup(c.seed_id, 0, c.day + c._gardens[i], world, warden)
		check(later.tile(x, y) == crop, "Moved crop failed to regrow")
		return
	check(false, "No renewable pocket to test")


func _still_air() -> void:
	# Isolate ordinary shelves on a planet with its own environmental laws.
	var c := Cave.new()
	var world := {"continent":Districts.Route.chart(false), "journey":true, "law_seed":923,
			"district":12, "atlas":{"required":false, "crosscut":true}}
	world.continent.relief = 923
	c.setup(Districts.seed_for({"seed_id":923}, 12), 1, 1, world)
	var old := c._grid.duplicate()
	world.atlas.gulf = true
	Shoulders.distribute(c, world)
	check(c.hollows.is_empty() and old != c._grid, "No windless shelf deposits")
	for site in c.law_sites:
		for p: Vector2i in [site.cell, site.anchor]:
			check(old[p.y * c.width + c.half_width + p.x] == c.tile(p.x, p.y), "Damaged law site")


func _ready() -> void:
	totals.resize(SUPPLY + Cave.DEPOSITS.size())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--csv="):
			output = FileAccess.open(arg.trim_prefix("--csv="), FileAccess.WRITE)
			if not output:
				push_error("Cannot write " + arg)
				get_tree().quit(1)
				return
			output.store_csv_line(PackedStringArray(["relief","port","habitat","shaft_cells",
					"shaft_before","shaft_after","side_before","side_wind_only","side_after",
					"wind_face_before_move","wind_face_after_move","moved"] + Cave.DEPOSITS))
	_still_air()
	for relief in [107, 923, 3793, 7617]:
		for port in PORTS:
			_pair(port, relief)
	if output:
		output.close()
	check(totals[NEW_SHAFT] < totals[OLD_SHAFT], "No density reduction")
	check(totals[NEW_FACE] > totals[OPEN_FACE], "No extra exposed deposits")
	check(totals[NEW_WIND] > totals[OPEN_WIND], "No extra wind gallery deposits")
	print("SHOULDER SEAMS ", totals, " checks ", checks, " failed ", failed)
	get_tree().quit(int(failed > 0))
