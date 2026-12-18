extends SceneTree
## godot --headless --script tests/undersky_test.gd
const Cave = preload("res://game/world/caverns.gd")
const Art = preload("res://game/world/cavern_art.gd")
const Atlas = preload("res://game/world/cavern_atlas.gd")
const Habitat = preload("res://game/world/habitats.gd")
const Atmosphere = preload("res://game/world/undersky.gd")
const Veil = preload("res://game/world/undersky_veil.gd")
var failures := 0
var checks := 0


func verify(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		if failures < 8:
			push_error(why)
		failures += 1


func _initialize() -> void:
	var mine := Cave.new()
	mine.setup(42, 0, 3, {})
	var brush := Art.new()
	mine._art = brush
	check_habitats()
	check_patterns(mine, brush)
	check_seams()
	check_cut(mine, brush)
	check_assembly(mine, brush)
	check_water(mine)
	check_chart()
	print("Undersky checks: ", checks, " verdicts, ", failures, " failures.")
	quit(int(failures > 0))


func check_habitats() -> void:
	for seed_id in range(128):
		for sky in range(8):
			for zone in range(1, 17):
				var p := Habitat.anchor(zone, seed_id, sky)
				var found := Habitat.zone_at(p.x, p.y, seed_id, sky)
				verify(found == zone and p.y < Cave.DEPTH and absi(p.x) < Cave.HALF_WIDTH,
						"Unreachable habitat at " + str(p))
			var gate := Cave.vault_column(seed_id)
			verify(Habitat.anchor(14, seed_id, sky).x == gate, "Ancient gate moved")
			verify(Habitat.zone_at(0, 5, seed_id, sky) == 1, "Starter well changed")
			verify(Habitat.zone_at(3, 6, seed_id, sky) == 2, "First cistern changed")
	print("16 habitats × 128 seeds × 8 climates, including the gate and starter cistern.")


func check_patterns(mine, brush) -> void:
	var p := Vector2i(24, 23)
	for kind in Atlas.ORES:
		mine._put(p.x, p.y, kind)
		for mask in range(256):
			for j in range(8):
				var q: Vector2i = p + Art.NEIGHBOURS[j]
				mine._put(q.x, q.y, kind if mask & (1 << j) else "rock")
			var block = brush._make_block(mine, p.x, p.y)
			verify(block.joints == mask, "Wrong neighbourhood on " + str(kind))
			verify(block.deposit == Atlas.ORES.find(kind), "Wrong material species")
			verify(Atlas.interior(block.joints, Vector2(0.5, 0.5)) >= 0.5, "Deposit lost its core")
	print("2,048 real neighbourhoods, including diagonal-only and isolated materials.")


func check_seams() -> void:
	var source: Image = Atlas.OUTCROPS.get_image()
	if not source or source.is_empty():
		source = Image.new()
		verify(source.load("res://game/art/strata/outcrops.png") == OK, "Unreadable atlas")
	verify(source.get_size() == Vector2i(3200, 2880), "Inclusion atlas dimensions")
	if source.get_size() != Vector2i(3200, 2880):
		return
	# Every sample inside the same bed must remain on the same two-dimensional
	# texture, including negative positions and every wrap at the plate edge.
	var size := Atlas.PLATE * Vector2i(Atlas.GRAIN)
	for kind in Atlas.ORES.size():
		for layer in 3:
			var start := Vector2i(kind % 4, kind / 4 * 3 + layer) * size
			var count := 0
			var runs := 0
			var tiny := 0
			var coarse := 0
			var broad := 0
			for y in range(2, size.y, 5):
				var length := 0
				for x in size.x + 1:
					if x < size.x and source.get_pixel(start.x + x, start.y + y).a > 0.5:
						count += 1
						length += 1
					elif length:
						runs += 1
						if length <= 2: tiny += 1
						if length >= 7: coarse += 1
						if length > 20: broad += 1
						length = 0
			var ratio := count * 5.0 / (size.x * size.y)
			verify(ratio > 0.03 and ratio < 0.42, "Mineral or host rock missing")
			if layer == 0:
				verify(tiny >= 500 and count < runs * 3, "Peripheral grains too coarse")
			else:
				verify(coarse >= 90 and count > runs * 3, "Missing exposed larger nodules")
			# All four source texels of each art sample must stay identical
			# horizontally and vertically, even on irregular ink silhouettes.
			var aligned := true
			var tones := {}
			var dark := false
			var light := false
			for j in range(0, size.y, 10):
				for i in range(0, size.x, 14):
					var pos := start + Vector2i(i, j)
					var ink := source.get_pixelv(pos)
					if (ink != source.get_pixelv(pos + Vector2i.RIGHT)
							or ink != source.get_pixelv(pos + Vector2i.DOWN)
							or ink != source.get_pixelv(pos + Vector2i.ONE)):
						aligned = false
					if ink.a > 0.95:
						tones[ink] = true
						dark = dark or ink.v < 0.24
						light = light or ink.v > 0.56
			verify(aligned, "Brush stroke lost the actor's native pixel grid")
			if layer == 0:
				verify(ratio < 0.06, "Dust dominated a mineral bed")
			elif layer == 2:
				verify(broad >= 110, "Lost the broad primary crystal faces")
				verify(tones.size() >= 6 and dark and light, "Missing ink, side light or shaded plane")
			for n in range(-24, 24):
				var origin := Vector2i(n, -n)
				var p := Vector2i(Atlas.source_at(origin, kind, 42, layer).position) - start
				for axis: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
					var q := Vector2i(Atlas.source_at(origin + axis, kind, 42, layer).position) - start
					verify((p + axis * 40) % size == q, "World sample reset on cell boundary")
	# All adjoining masks from the same neighbourhood share one field. A
	# newly exposed or hidden side tapers to zero over several mesh samples.
	for mask in 256:
		var cell_at := Vector2i(-3, 2)
		var cluster := {cell_at: true}
		for i in 8:
			if mask & (1 << i):
				cluster[cell_at + Art.NEIGHBOURS[i]] = true
		for axis: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var next := cell_at + axis
			var other_mask := 0
			for i in 8:
				if cluster.has(next + Art.NEIGHBOURS[i]):
					other_mask |= 1 << i
			var direction := Vector2(axis)
			for i in 11:
				var edge := direction + (Vector2.ONE - direction) * (i / 10.0)
				var a := Atlas.concentration(cell_at, mask, edge, 1, 42)
				if cluster.has(next):
					var b := Atlas.concentration(next, other_mask, edge - direction, 1, 42)
					verify(a.distance_to(b) < 0.0001, "Density jump across cell boundary")
				else:
					verify(a == Vector3.ZERO, "Abrupt square edge on a broken deposit")
	for k in Atlas.ORES.size():
		for x in range(-24, 24):
			var p := Vector2i(x, 11)
			var edge := Atlas.concentration(p, 254, Vector2(0.12, 0.5), k, 42)
			var body := Atlas.concentration(p, 255, Vector2(0.6, 0.5), k, 42)
			verify(edge.x > edge.y and edge.y > edge.z, "Fragments must outlast larger faces")
			verify(body.x > edge.x and body.y > edge.y and body.z > edge.z, "Missing density gradient")
	var known := PackedByteArray()
	known.resize(Cave.WIDTH * (Cave.DEPTH + 1))
	var cell := Vector2i(-4, 24)
	var index := cell.y * Cave.WIDTH + cell.x + Cave.HALF_WIDTH
	known[index] = 1
	verify(Art.chart_links(known, cell, 255) == 0, "Hidden seam leaked")
	known[index + 1] = 1
	verify(Art.chart_links(known, cell, 255) == 2, "Visible east face was not selected")
	print("Three scales of grains, porous cores, tapered edges and 5,632 shared/exposed field samples.")


func check_cut(mine, brush) -> void:
	# Keep the same camera key throughout each cut. Stale cache invalidation
	# cannot be hidden by scrolling or by starting a fresh expedition.
	var p := Vector2i(-25, 25)
	var cam := Vector2(p * 20) - Vector2(240, 135)
	var opposite := [1, 0, 3, 2, 7, 6, 5, 4]
	for kind in Atlas.ORES:
		for y in range(p.y - 2, p.y + 3):
			for x in range(p.x - 2, p.x + 3):
				mine._put(x, y, kind if absi(x - p.x) <= 1 and absi(y - p.y) <= 1 else "rock")
		brush.invalidate(p.x, p.y)
		brush._cache(mine, cam)
		var old := []
		for i in range(8):
			var q: Vector2i = p + Art.NEIGHBOURS[i]
			var block = brush._known[q]
			old.append(block)
			verify((block.joints & (1 << opposite[i])) != 0, "Unset before cut")
		mine.dig(p.x, p.y)
		verify(mine.tile(p.x, p.y) == "air", "Failed dig")
		brush._cache(mine, cam)
		for i in range(8):
			var q: Vector2i = p + Art.NEIGHBOURS[i]
			var block = brush._known[q]
			verify(block != old[i], "Stale diagonal block")
			verify((block.joints & (1 << opposite[i])) == 0, "Fracture still connected")
			verify(mine.tile(q.x, q.y) == kind, "Terrain rendering changed an adjacent resource")
	print("Eight real centre-cell cuts, each refreshed all eight neighbours in place.")


func check_assembly(mine, brush) -> void:
	var p := Vector2i(22, 25)
	var q := Vector2i(23, 25)
	for y in range(p.y - 2, p.y + 3):
		for x in range(p.x - 2, p.x + 3):
			mine._put(x, y, "ore")
	var a = brush._make_block(mine, p.x, p.y)
	var b = brush._make_block(mine, q.x, q.y)
	a.visible_joints = a.joints
	b.visible_joints = b.joints
	var atlas := Atlas.new()
	var pair := atlas._assemble([a, b], 42)
	var ka := Atlas._sample_key(a)
	var kb := Atlas._sample_key(b)
	var first = atlas._samples[ka]
	var old = atlas._samples[kb]
	var twin := atlas._assemble([a, b], 42)
	verify(atlas._samples[ka] == first and atlas._samples[kb] == old, "Stationary grains rebuilt")
	verify(pair.surface_get_array_len(0) == twin.surface_get_array_len(0), "Assembly size changed")
	b.visible_joints &= ~2
	var cut := atlas._assemble([a, b], 42)
	verify(atlas._samples[ka] == first, "Adjacent dig shifted unrelated grains")
	verify(not atlas._samples.has(kb), "Hidden neighbour's field remained cached")
	var broken = atlas._samples[Atlas._sample_key(b)]
	verify(old.uv == broken.uv and old.rgba != broken.rgba, "Broken deposit resampled its neighbours")
	var single := atlas._assemble([a], 42)
	verify(atlas._samples.size() == 1 and atlas._samples[ka] == first, "Old viewport leaked into the next")
	verify(cut.surface_get_array_index_len(0) == single.surface_get_array_index_len(0) * 2, "Stale triangle count")
	atlas._assemble([a], 43)
	verify(atlas._samples[ka] != first, "Sample reused on a new world")
	atlas._assemble([], 43)
	verify(atlas._samples.is_empty(), "Unobserved minerals retained")
	print("Stationary, partial, hidden, offscreen and new-world deposit fields checked.")


func check_chart() -> void:
	var trail := PackedByteArray()
	trail.resize(Cave.WIDTH * (Cave.DEPTH + 1))
	var gate := Vector2i(10, 44)
	var survey := Veil.new()
	for y in range(10, 21):
		for x in range(-4, 8):
			trail[y * Cave.WIDTH + x + Cave.HALF_WIDTH] = 1
	var original := trail.duplicate()
	var reloaded := Marshalls.base64_to_raw(Marshalls.raw_to_base64(trail))
	survey._index(reloaded, Vector2i(-12, 7), gate, false)
	verify(survey._rects.size() > 10, "Missing uncharted falloff")
	verify(survey.known(reloaded, 1, 18, gate, false), "Visited pocket dimmed")
	verify(not survey.known(reloaded, -5, 18, gate, false), "Unvisited bay exposed")
	verify(not survey.known(reloaded, 10, 48, gate, false), "Locked vault exposed")
	for y in range(44, 54):
		for x in range(1, 20):
			verify(survey.known(reloaded, x, y, gate, true), "Boss silhouette occluded")
	verify(reloaded == original and trail == original, "Visual path mutated exploration")
	print("Saved survey reloaded, unseen deposits hidden, every arena cell legible in combat.")

func check_water(mine) -> void:
	var p := Vector2i(14, 14)
	for x in range(12, 19):
		for y in range(12, 17):
			mine._put(x, y, "air")
	var index: int = p.y * Cave.WIDTH + Cave.HALF_WIDTH + p.x
	mine._put(p.x, p.y, "water")
	mine.physics.liquid[index] = 240
	verify(not Atmosphere.pool_habitable(mine, p), "Wildlife was allowed in an isolated jet")
	mine._put(p.x + 1, p.y, "water")
	mine.physics.liquid[index + 1] = 240
	verify(Atmosphere.pool_habitable(mine, p), "Adjacent open water missing")
	verify(Atmosphere.submerged(mine, Vector2(p * 20) + Vector2(19, 12), Vector2(6, 4)), "Wet fish hidden")
	verify(not Atmosphere.submerged(mine, Vector2(p * 20) + Vector2(4, 12), Vector2(6, 4)), "Fish clipped a wall")
	verify(not Atmosphere.submerged(mine, Vector2(p * 20) + Vector2(14, 2), Vector2(6, 4)), "Fish breached free surface")
	mine.physics.liquid[index + 1] = 24
	verify(not Atmosphere.pool_habitable(mine, p), "Thin film counted as habitat")
	var west := Art.Block.new()
	west.kind = "water"
	west.cell = p
	west.above = true
	var east := Art.Block.new()
	east.kind = "water"
	east.cell = p + Vector2i.RIGHT
	east.above = true
	# Keep the original free-pair matrix. Repeat every pair on a physical
	# bed so the production renderer will actually select _profile rather
	# than the free-fall ribbon. Cover the two more viscous liquids as well.
	for mode in ["air","water","swamp","lava"]:
		var floating:bool=mode=="air"
		var liquid:String="water" if floating else mode
		west.kind=liquid
		east.kind=liquid
		for dx in 2:
			mine._put(p.x+dx,p.y,liquid)
			mine._put(p.x+dx,p.y+1,"air" if floating else "rock")
		for a in range(3, 21):
			for b in range(3, 21):
				mine.physics.liquid[index] = a * 12
				mine.physics.liquid[index + 1] = b * 12
				mine.physics._falls.clear()
				var wa=mine.physics.stream(index)
				var ea=mine.physics.stream(index+1)
				verify((wa!=null and wa.falling)==floating and (ea!=null and ea.falling)==floating, "Incorrect physical surface classification")
				west.height = a
				east.height = b
				Art._profile(mine, west)
				Art._profile(mine, east)
				var h0: int = west.section[-1] if west.section.size() else a
				var h1: int = east.section[0] if east.section.size() else b
				verify(absi(h1 - h0) <= 1, "Visible step across a free surface")
				if west.section.size():
					verify(west.section[4] == a and east.section[5] == b, "Surface lost physical centre")
	# The banks must not smear a free-falling column into a platform.
	mine._put(p.x,p.y+1,"air")
	mine.physics.liquid[index]=36
	mine.physics.liquid[index+1]=216
	mine.physics._falls.clear()
	verify(mine.physics.stream(index)!=null and mine.physics.stream(index).falling, "Thin inflow must spill over this lip")
	east.height=18
	Art._profile(mine,east)
	verify(east.section.is_empty(),"A jet painted a false slope on a supported bank")
	for dx in 2:mine._put(p.x+dx,p.y+1,"air")
	mine.physics._falls.clear()
	# Wide bells occupy three columns. Checking only their four corners
	# would let a medusa overlap a central tooth of rock.
	for y in range(13, 15):
		for x in range(13, 16):
			mine._put(x, y, "water")
			mine.physics.liquid[y * Cave.WIDTH + Cave.HALF_WIDTH + x] = 240
	var host := Vector2(p * 20) + Vector2(10, 1)
	verify(Atmosphere.submerged(mine, host, Vector2(12, 16)), "Deep bell missing")
	mine._put(p.x, p.y, "rock")
	verify(not Atmosphere.submerged(mine, host, Vector2(12, 16)), "Bell overlapped a rock tooth")
	print("Water: isolated jets excluded, sprite interiors submerged and 1296 adjacent fill pairs matched.")
