extends RefCounted
## Three parallax planes in one orthographic 2D canvas. The distant plates
## deliberately contain no foreground platforms. Hosts and fireflies are
## projected between that horizon and the actual colliding rock faces.
const Habitat = preload("res://game/world/habitats.gd")
const Atlas = preload("res://game/world/cavern_atlas.gd")
const Horizon = preload("res://game/world/horizon.gd")
const Echoes = preload("res://game/world/echoes.gd")
const WING = preload("res://game/art/strata/mirages.png")
const CAVERN_BG: Texture2D = preload("res://game/art/v23/stages/stage_02_abyss_cavern.jpg")
const VIEW := Vector2(480, 270)
const SPRITE := Vector2(32, 24)
const TINT := [
	Color("72eebd"), Color("69ffb7"), Color("ffa369"), Color("efb682"), Color("a4ffc9"),
	Color("7dffda"), Color("ffba9a"), Color("ffb464"), Color("c6efff"), Color("3addff"),
	Color("7df7ff"), Color("fe647c"), Color("e5fb55"), Color("6ebaff"), Color("ffba52"),
	Color("ff9f46"), Color("dc99ff")
]
const WEATHER := [
	Color("f7ddac"), Color("ff8554"), Color("8bfdbc"), Color("c2e7ff"),
	Color("6adaff"), Color("ac96ff"), Color("bdce49"), Color("ff8243")
]
var horizon := Horizon.new()
var echoes := Echoes.new()
var district := 0
var theme := 0
var climate := 0
var seed_id := 0
var motion := true
var current := 1
var _anchor := PackedVector2Array()
var _bound := false
var _size := Vector2i.ZERO


func _planet(c: CanvasItem, mine) -> void:
	var sky := 0
	if c.is_inside_tree():
		var session := c.get_node_or_null("/root/Game")
		if session and "s" in session:
			var state: Dictionary = session.get("s")
			var world:Dictionary=state.get("world",{})
			district=clampi(int(world.get("district",0)),0,23)
			theme=clampi(int(world.get("theme",0)),0,16)
			horizon.theme=theme
			horizon.district=district
			sky = clampi(int(state.get("climate", 0)), 0, 7)
			var settings: Dictionary = session.get("settings")
			motion = bool(settings.get("motion", true))
	var area := Vector2i(mine.width, mine.depth)
	if _bound and seed_id == mine.seed_id and sky == climate and area == _size:
		return
	_bound = true
	_size = area
	horizon.resize(area)
	seed_id = mine.seed_id
	climate = sky
	_anchor.resize(17)
	for z in range(1, 17):
		_anchor[z] = Vector2(Habitat.anchor(z, seed_id, climate)) * 20.0 + Vector2(10, 10)


func tint_at(world: Vector2) -> Color:
	var weights := horizon.weights(world)
	var hue := Color(0, 0, 0, 0)
	for key: int in weights:
		hue += TINT[key] * float(weights[key])
	return Color(hue,1.0)


static func _depth_darkness(world_y: float, continental: bool, max_depth_tiles: int) -> float:
	if world_y <= 0.0:
		return 0.0
	var meters: float
	if continental:
		meters = world_y * 0.25
	else:
		var total_px := maxf(20.0, float(max_depth_tiles) * 20.0)
		meters = (world_y / total_px) * 1600.0
	if meters <= 300.0:
		return lerpf(0.25, 0.68, pow(clampf(meters / 300.0, 0.0, 1.0), 0.85))
	elif meters <= 700.0:
		return lerpf(0.68, 0.88, clampf((meters - 300.0) / 400.0, 0.0, 1.0))
	return lerpf(0.88, 0.965, pow(clampf((meters - 700.0) / 1300.0, 0.0, 1.0), 0.82))


func paint(c: CanvasItem, cam: Vector2, mine, player: Vector2, t: float) -> void:
	_planet(c, mine)
	var eye := player - Vector2(0, 9)
	if not Rect2(cam,VIEW).has_point(eye):
		eye=cam+VIEW*.5
	current = Habitat.zone_at(floori(eye.x / 20), floori(eye.y / 20), seed_id, climate)
	var center := cam + VIEW * 0.5
	var time := t if motion else 0.0
	horizon.draw(c, cam, eye, _anchor, seed_id, climate)
	var is_cont: bool = bool(mine.continental) if "continental" in mine else false
	var max_d: int = int(mine.depth) if "depth" in mine else 80
	var d_dark := _depth_darkness(maxf(0.0, eye.y), is_cont, max_d)
	# Slow-scrolling Hi-Bit v2.3 cavern parallax backdrop (stage_02_abyss_cavern.jpg),
	# progressively darkened into deep indigo-black as depth increases.
	var bg_tint := tint_at(eye).lerp(Color("a4b8cc"), 0.55).darkened(d_dark * 0.65)
	var bg_alpha := lerpf(0.42, 0.16, d_dark)
	var px := -fposmod(cam.x * 0.18, 480.0)
	var py := -fposmod(cam.y * 0.12, 270.0)
	for ox in [px, px + 480.0]:
		c.draw_texture_rect(CAVERN_BG, Rect2(ox, py * 0.25 - 12.0, 480.0, 310.0), false, Color(bg_tint, bg_alpha))
	echoes.paint(c, center, _anchor, horizon.weights(center), seed_id, time, TINT)
	var bg_veil := clampf(d_dark * smoothstep(20.0, 120.0, eye.y) * 0.62, 0.0, 0.62)
	if bg_veil > 0.01:
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.012, 0.020, 0.044, bg_veil))
	if Atlas.halo and cam.y < 190:
		var sun := clampf(1.0 - maxf(center.y, 0.0) / 220.0, 0.0, 1.0)
		var q := Vector2(54 - fposmod(cam.x * 0.11, 120), -cam.y - 76)
		c.draw_texture_rect(Atlas.halo, Rect2(q, Vector2(439, 258)), false,
				Color(WEATHER[climate], sun * 0.28))
	if Atlas.halo:
		var halo := Vector2(171 + 21 * sin(time * 0.4), 89 + 16 * cos(time * 0.23)).round()
		var halo_fade := maxf(0.05, 1.0 - d_dark * 0.92)
		c.draw_texture_rect(Atlas.halo, Rect2(VIEW * 0.5 - halo, halo * 2), false,
				Color(tint_at(eye), (0.054 + 0.009 * sin(time * 0.9)) * halo_fade))


func motes(c: CanvasItem, cam: Vector2, mine, player: Vector2, t: float) -> void:
	var clock := t if motion else 0.0
	var p := player - cam - Vector2(0, 10)
	var dawn := clampf(1.0 - maxf(0, player.y) / 282.0, 0.0, 1.0)
	# Rooting in air directly above a solid tile means that a drilled-out
	# hanging garden disappears on exactly the same frame as its support.
	var tile := Vector2i((cam / 20).floor())
	var expedition: Variant = c.get("dive") if "dive" in c else null
	var live: bool = is_instance_valid(expedition) and "flora" in expedition and expedition.flora != null
	for y in range(maxi(tile.y, 1), tile.y if live else tile.y + 15):
		for x in range(tile.x, tile.x + 25):
			var n := absi(hash(Vector3i(x, y, seed_id ^ 73981)))
			if n % 6 != 0 or mine.tile(x, y) != "air" or not mine.solid(x, y + 1):
				continue
			var spot := Vector2(x * 20 + 4 + (n >> 2) % 12, y * 20 + 19) - cam
			var z := Habitat.zone_at(x, y, seed_id, climate)
			var frame := posmod(floori(clock * 2.35) + (n >> 10), 4)
			var alpha := 0.72 + 0.19 * sin(clock * 1.71 + n % 97)
			var target := Rect2(spot - Vector2(8, 12), SPRITE * 0.5)
			c.draw_texture_rect_region(WING, target, Rect2(Vector2(frame + 8, z - 1) * SPRITE + Atlas.BIAS, SPRITE),
					Color(1, 1, 1, alpha))
	# World-anchored pin lights. Sparse courier schools avoid the player's
	# immediate outline and sit behind solids and the actual liquid plane.
	var pitch := Vector2(51, 38)
	var first := Vector2i((cam / pitch).floor()) - Vector2i.ONE
	for row in range(first.y, first.y + 10):
		for col in range(first.x, first.x + 13):
			var n := absi(hash(Vector3i(col, row, seed_id ^ 43684)))
			if n % 8 > 1:
				continue
			var a := n % 89 + clock * (0.45 + (n >> 3) % 9 * 0.071)
			var q := Vector2(col, row) * pitch + Vector2(n % 26, (n >> 7) % 27)
			q += Vector2(14 * sin(a) + 3 * cos(a * 2.3), 6 * cos(a * 1.36) + 2 * sin(a * 3.6))
			var screen := (q - cam).round()
			if q.y < 18 or screen.x < -12 or screen.x > 492 or screen.y < -8 or screen.y > 278:
				continue
			if p.distance_squared_to(screen) < 406:
				continue
			var x := floori(q.x / 20)
			var y := floori(q.y / 20)
			if mine.tile(x, y) != "air":
				continue
			var z := Habitat.zone_at(x, y, seed_id, climate)
			if z in [5, 6, 9]:
				# The dry air over a river has tiny pale midges. The fish,
				# shrimp and medusae are emitted only by submerged tiles.
				if n % 2:
					continue
				z = 10
			var frame := posmod(floori(clock * (3.64 + n % 4)) + (n >> 5), 4)
			if cos(a) < 0:
				frame += 4
			var size := Vector2(12, 9) if n % 3 else Vector2(16, 12)
			var alpha := 0.74 + 0.15 * sin(clock * 1.51 + n % 47) - 0.14 * dawn
			c.draw_texture_rect_region(WING, Rect2((screen - size * 0.5).round(), size),
					Rect2(Vector2(frame, z - 1) * SPRITE + Atlas.BIAS, SPRITE), Color(1, 1, 1, alpha))


static func submerged(mine, center: Vector2, half: Vector2) -> bool:
	# Check the highest occupied pixel in every touched cell. A central
	# protrusion can otherwise intersect a large medusa between the corners.
	var top := center - half
	var bottom := center + half
	for y in range(floori(top.y / 20.0), floori(bottom.y / 20.0) + 1):
		for x in range(floori(top.x / 20.0), floori(bottom.x / 20.0) + 1):
			if mine.tile(x, y) != "water" or mine.fluid_level(x, y) <= 0.0:
				return false
			if maxf(top.y, y * 20.0) < (y + 1 - mine.fluid_level(x, y)) * 20.0:
				return false
	return true


static func pool_habitable(mine, cell: Vector2i) -> bool:
	# A standing pool may host wildlife. A one-tile discharge jet or a
	# passing film of water never does.
	if mine.tile(cell.x, cell.y) != "water" or mine.fluid_level(cell.x, cell.y) < 0.70:
		return false
	for x in [cell.x - 1, cell.x + 1]:
		if mine.tile(x, cell.y) == "water" and mine.fluid_level(x, cell.y) >= 0.70:
			return true
	return false


func shoal(c: CanvasItem, cam: Vector2, mine, water: Array, t: float) -> void:
	var clock := t if motion else 0.0
	var run = c.get("dive") if "dive" in c else null
	for pool in water:
		if pool.kind != "water" or pool.height < 13:
			continue
		var n: int = pool.variation
		if n % 5 > 1 or not pool_habitable(mine, pool.cell):
			continue
		var a := n % 31 + clock * (0.52 + 0.063 * (n % 11))
		var p: Vector2 = pool.origin + Vector2(10.0 + 11.0 * sin(a), 13.0 + 1.33 * cos(a * 2.11))
		p = p.round()
		var half := Vector2(6, 4)
		if not submerged(mine, p, half):
			continue
		var z := Habitat.zone_at(pool.cell.x, pool.cell.y, seed_id, climate)
		if z == 9 and n % 2 == 0:
			var high: Vector2 = pool.origin + Vector2(10 + roundf(4 * sin(a)), 1)
			if submerged(mine, high, Vector2(12, 16)):
				var beat := posmod(floori(clock * 2.7) + (n >> 7), 4)
				var rect := Rect2(high - cam - Vector2(12, 16), Vector2(24, 32))
				var src := Rect2(Vector2(beat * 96, 384) + Atlas.BIAS, Vector2(96, 128))
				c.draw_texture_rect_region(WING, rect, src, Color(1, 1, 1, 0.81))
				continue
		if z not in [5, 6, 9]:
			z = 6
		var frame := posmod(floori(clock * 4.2) + (n >> 7), 4) + (4 if cos(a) < 0 else 0)
		if run and "ambience" in run:
			run.ambience.remember(pool.cell,p,t,Rect2(Vector2(frame,z-1)*SPRITE+Atlas.BIAS,SPRITE))
		c.draw_texture_rect_region(WING, Rect2(p - cam - half, half * 2),
				Rect2(Vector2(frame, z - 1) * SPRITE + Atlas.BIAS, SPRITE), Color(1, 1, 1, 0.81))
