extends Node2D
## Ship-apron planetary surface renderer:
## - Frames the Pepper landing pad (|x| <= 14m) with dusk/dawn lighting, weather,
##   and cozy boundary lantern/banner props (using only active surface art assets).
## - Renders Alien-Diner-style Live2D Caravans (商队) and Quest NPCs (任务NPC)
##   walking in from off-screen, pausing with an overhead radial countdown ring,
##   reacting to the Chef with Live2D gaze/blink/wave animations, and departing.
## - Renders the jumping Chef robot (no surface combat/attack) with squash-and-stretch
##   and landing dust puffs, plus shaft reticle for apron-only free diving.
signal instruments(alpha: float)

const Mooring = preload("res://game/art/mooring.gd")
const Vista = preload("res://game/art/vista.gd")
const Cast = preload("res://game/art/cast.gd")
const Hulls = preload("res://game/art/hulls.gd")
const Interior = preload("res://game/food/interior.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const VisitorLive2D = preload("res://game/art/visitor_live2d.gd")
const UI = preload("res://game/ui/ui.gd")
const CRISP_SHADER = preload("res://game/art/pixel_crisp.gdshader")

const TILE_PX := 14.0
const CHEF_SCALE := 1.18
const HOP := Mooring.DURATION

var t := 0.0
var title := false
var dusk := 0.0
var camera := 0.0
var cam_x := 0.0
var moving := false
var move_dir := 0
var jump_y := 0.0
var jump_vy := 0.0
var squash_t := 0.0
var squash_kind := 0 # 1 = takeoff stretch, -1 = landing squash
var nearby: Dictionary = {}
var visitors_mgr: Dictionary = {}
var talking_uid := ""
var transit: Mooring
var pending_direction := 0
var worker_site := 0
var worker_field := 0
var homebound := false
var cabin: Interior
var _dust: Array[Dictionary] = []
var _walk_phase := 0.0
var _prev_px := 0.0
var _has_prev_px := false
var _prev_step_half := -1


func _ready() -> void:
	scale = Vector2(3, 3)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new()
	mat.shader = CRISP_SHADER
	material = mat
	if title:
		var style := Hulls.selected()
		cabin = Interior.new(style, Interior.BASE_SEATS[style], 1)
		dusk = 0.0
		return
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	cam_x = clampf(float(surf.player_x) * 0.22, -2.5, 2.5)
	camera = cam_x * TILE_PX
	_prev_px = float(surf.player_x)
	_has_prev_px = true
	worker_site = Game.s.site_x
	worker_field = Game.cave_seed()
	dusk = _target_dusk(surf)


func _target_dusk(surf: Dictionary) -> float:
	if Game.s.evening:
		return 1.0
	var mins := float(surf.get("minutes", SurfaceWorld.DAWN_MINUTES))
	return clampf((mins - 960.0) / 180.0, 0.0, 1.0)


func trigger_jump() -> bool:
	if jump_y > 0.5:
		return false
	jump_vy = 148.0
	squash_t = 0.16
	squash_kind = 1
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	_spawn_dust(float(surf.player_x), 6)
	Sound.fx("select")
	return true


func _spawn_dust(wx: float, count: int) -> void:
	for i in count:
		var spread := (float(i) / maxf(1.0, float(count - 1)) - 0.5) * 2.0
		_dust.append({
			"wx": wx + spread * 0.35,
			"oy": -1.5,
			"vx": spread * (1.2 + float(i % 3) * 0.35),
			"vy": -14.0 - float((i * 7) % 12),
			"size": 1.6 + float(i % 2) * 0.7,
			"t": 0.0,
			"life": 0.34 + float(i % 3) * 0.08
		})


func _spawn_step_dust(wx: float, facing: int) -> void:
	for i in 2:
		_dust.append({
			"wx": wx - float(facing) * (0.18 + float(i) * 0.14),
			"oy": -0.8,
			"vx": -float(facing) * (0.85 + float(i) * 0.45),
			"vy": -8.5 - float(i) * 4.5,
			"size": 1.2 + float(i) * 0.35,
			"t": 0.0,
			"life": 0.24 + float(i) * 0.06
		})


func _step_jump_and_dust(dt: float) -> void:
	if squash_t > 0.0:
		squash_t = maxf(0.0, squash_t - dt)
	if jump_y > 0.0 or jump_vy > 0.0:
		jump_y += jump_vy * dt
		jump_vy -= 420.0 * dt
		if jump_y <= 0.0:
			jump_y = 0.0
			jump_vy = 0.0
			squash_t = 0.18
			squash_kind = -1
			var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
			_spawn_dust(float(surf.player_x), 8)
	var i := _dust.size() - 1
	while i >= 0:
		var d: Dictionary = _dust[i]
		d.t = float(d.t) + dt
		if float(d.t) >= float(d.life):
			_dust.remove_at(i)
		else:
			d.wx = float(d.wx) + float(d.vx) * dt
			d.vy = float(d.vy) + 38.0 * dt
			d.oy = minf(1.0, float(d.oy) + float(d.vy) * dt)
		i -= 1


func _process(dt: float) -> void:
	_step_jump_and_dust(dt)
	if not Game.settings.motion:
		if transit:
			_settle()
		if not title:
			var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
			cam_x = clampf(float(surf.player_x) * 0.22, -2.5, 2.5)
			camera = cam_x * TILE_PX
			dusk = _target_dusk(surf)
		queue_redraw()
		return
	t += dt
	if title:
		queue_redraw()
		return
	if transit:
		transit.advance(dt)
		if not transit.grounded:
			camera = transit.pan
			instruments.emit(transit.hud)
		if transit.time >= HOP - 0.00001:
			worker_site = transit.destination
			worker_field = transit.target
			_settle()
	else:
		var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
		var cur_px := float(surf.player_x)
		if _has_prev_px:
			var dx_px := absf(cur_px - _prev_px) * TILE_PX
			if jump_y <= 0.5 and dx_px > 0.005:
				# Lock walk cycle 1:1 to physical horizontal displacement (zero foot-sliding!)
				var stride_px := Cast.Robot.WALK_CYCLE_PX * CHEF_SCALE
				_walk_phase = fposmod(_walk_phase + dx_px / stride_px, 1.0)
				var step_half := floori(_walk_phase * 2.0)
				if step_half != _prev_step_half:
					_prev_step_half = step_half
					_spawn_step_dust(cur_px, int(surf.get("facing", 1)))
			elif not moving:
				_prev_step_half = -1
		_prev_px = cur_px
		_has_prev_px = true
		var target_cam := clampf(cur_px * 0.22, -2.5, 2.5)
		cam_x = lerpf(cam_x, target_cam, clampf(dt * 6.5, 0.0, 1.0))
		camera = cam_x * TILE_PX
		dusk = lerpf(dusk, _target_dusk(surf), clampf(dt * 4.0, 0.0, 1.0))
	queue_redraw()


func _settle() -> void:
	transit = null
	pending_direction = 0
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	cam_x = clampf(float(surf.player_x) * 0.22, -2.5, 2.5)
	camera = cam_x * TILE_PX
	instruments.emit(1.0)
	queue_redraw()


func transfer(seed_before: int, direction: int) -> void:
	if not Game.settings.motion:
		_settle()
		return
	transit = Mooring.new(Game.s.mode == "story", seed_before, worker_site, Game.cave_seed(), Game.s.site_x, direction)
	Sound.fx("select" if transit.grounded else "servo")


func move_to(x: int) -> void:
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	surf.player_x = clampf(float(x), -SurfaceWorld.APRON_LIMIT, SurfaceWorld.APRON_LIMIT)
	# Preserve programmatic deep-survey shaft x (for underground chapters/replays) while
	# keeping the physical Chef avatar strictly bounded to the ship apron.
	Game.s.site_x = clampi(x, -1024, 1024)
	cam_x = clampf(float(surf.player_x) * 0.22, -2.5, 2.5)
	camera = cam_x * TILE_PX
	Game.save_game()


func worker_x() -> float:
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	return 240.0 + (float(surf.player_x) - cam_x) * TILE_PX


func scenery_seed() -> int:
	if title:
		return 42
	if transit and not transit.grounded:
		return transit.source if transit.time < Mooring.CUT else transit.target
	return Game.ship_seed()


func _sx(wx: float) -> float:
	return 240.0 + (wx - cam_x) * TILE_PX


func _gy(wx: float, seed_id: int) -> float:
	return 206.0 + SurfaceWorld.elevation(wx, seed_id)


func _draw_soft_glow(pos: Vector2, radius: float, col: Color, alpha: float) -> void:
	if alpha <= 0.005 or radius <= 0.5:
		return
	draw_circle(pos, radius, Color(col, alpha * 0.16))
	draw_circle(pos, radius * 0.72, Color(col, alpha * 0.24))
	draw_circle(pos, radius * 0.46, Color(col.lightened(0.18), alpha * 0.34))
	draw_circle(pos, radius * 0.24, Color(col.lightened(0.42), alpha * 0.46))


func _draw() -> void:
	if title:
		_draw_title()
		return
	var seed_id := scenery_seed()
	var biome: int = Game.s.biome
	var surf := SurfaceWorld.ensure(Game.s, seed_id)

	# Keep Vista.land's native hand-painted planetary ground intact for 100% planet cohesion!
	Vista.land(self, t, biome, camera, dusk, seed_id, true)
	_draw_apron_ground(seed_id, biome)
	_draw_ship_and_pad(seed_id, biome)
	_draw_visitors(surf, seed_id)
	_draw_player(surf, seed_id)
	_draw_dust(seed_id)
	_draw_ambient_motes()
	if transit and transit.opacity > 0.0:
		draw_rect(Rect2(0, 0, 480, 270), Color(0.014, 0.02, 0.05, transit.opacity))


func _draw_title() -> void:
	var x := 333
	Vista.land(self, t, 0, 0.0, 0.0, 42)
	var base := Vector2(x, 206.0)
	var style := Hulls.selected()
	var seats: int = Interior.BASE_SEATS[style]
	if cabin.hull != style:
		cabin = Interior.new(style, seats, 1)
	Vista.lander(self, base, t, 1, 2, 1, 1.0, 0.0, false, 0, seats, true)
	var px := x - 106
	draw_rect(Rect2(px - 9, 205, 19, 2), Color("211832bd"))
	_open_house(base)
	Cast.guest(self, Vector2(px, 206), t, "robot", 1)
	Cast.guest(self, Vector2(x + 106, 206), t + 0.4, "moss", -1)


func _draw_apron_ground(_seed_id: int, _biome: int) -> void:
	# Sculpted v2.3 Hi-Bit beveled starship landing pad with riveted brass seams & luminous deck strip
	var pad_l := _sx(-SurfaceWorld.APRON_LIMIT - 0.15)
	var pad_r := _sx(SurfaceWorld.APRON_LIMIT + 0.15)
	var ramp_w := 24.0
	var pad_y := 206.0
	var pad_col := Color("586980").lerp(Color("2e3b52"), dusk * 0.50)
	var brass_trim := Color("dfa856").lerp(Color("8a663c"), dusk * 0.42)
	var gold_hi := Color("ffe59e").lerp(Color("c99858"), dusk * 0.45)

	# 1. Soft feathered contact shadow nesting the pad & ramps into the planetary soil
	draw_colored_polygon(PackedVector2Array([
		Vector2(pad_l - ramp_w - 7.0, pad_y + 4.5),
		Vector2(pad_r + ramp_w + 7.0, pad_y + 4.5),
		Vector2(pad_r + ramp_w - 4.0, pad_y + 9.0),
		Vector2(pad_l - ramp_w + 4.0, pad_y + 9.0)
	]), Color(0.03, 0.05, 0.10, 0.28))
	draw_rect(Rect2(pad_l - ramp_w * 0.7, pad_y + 3.0, (pad_r - pad_l) + ramp_w * 1.4, 3.4), Color(0.03, 0.05, 0.10, 0.38))

	# 2. Sloped tapered access ramps with brass edge ribs blending smoothly into planetary surface
	var left_ramp := PackedVector2Array([
		Vector2(pad_l - ramp_w, pad_y + 4.2),
		Vector2(pad_l, pad_y - 0.6),
		Vector2(pad_l, pad_y + 4.2)
	])
	var right_ramp := PackedVector2Array([
		Vector2(pad_r, pad_y - 0.6),
		Vector2(pad_r + ramp_w, pad_y + 4.2),
		Vector2(pad_r, pad_y + 4.2)
	])
	draw_colored_polygon(left_ramp, pad_col.darkened(0.16))
	draw_colored_polygon(right_ramp, pad_col.darkened(0.16))
	draw_line(Vector2(pad_l - ramp_w, pad_y + 4.2), Vector2(pad_l, pad_y - 0.6), Color(brass_trim, 0.78), 1.1)
	draw_line(Vector2(pad_r, pad_y - 0.6), Vector2(pad_r + ramp_w, pad_y + 4.2), Color(brass_trim, 0.78), 1.1)

	# 3. Main metallic landing deck slab + double brass trim rails
	draw_rect(Rect2(pad_l, pad_y - 0.6, pad_r - pad_l, 3.5), pad_col)
	draw_rect(Rect2(pad_l, pad_y + 2.9, pad_r - pad_l, 1.6), pad_col.darkened(0.45))
	draw_line(Vector2(pad_l, pad_y - 0.6), Vector2(pad_r, pad_y - 0.6), Color(gold_hi, 0.68), 0.9)
	draw_line(Vector2(pad_l, pad_y + 2.7), Vector2(pad_r, pad_y + 2.7), Color(brass_trim, 0.62), 0.8)

	# Riveted deck panel seams, subtle amber hazard dashes near ramps & flush aqua guide LEDs
	for k in range(-6, 7):
		var lx := _sx(float(k) * 2.25)
		if lx < -4.0 or lx > 484.0:
			continue
		draw_line(Vector2(lx, pad_y - 0.4), Vector2(lx, pad_y + 2.7), Color(0.09, 0.13, 0.21, 0.55), 0.8)
		var pulse := 0.48 + 0.40 * sin(t * 2.5 + float(k) * 0.55)
		var col := Color("7ef5e8") if absi(k) < 5 else Color("ffd072")
		draw_rect(Rect2(lx - 1.4, pad_y + 0.7, 2.8, 1.1), Color(col, pulse * (0.68 + 0.30 * dusk)))
		if absi(k) < 6:
			draw_rect(Rect2(lx + 1.0, pad_y + 0.2, 0.9, 0.9), Color(brass_trim, 0.55))


func _draw_ship_and_pad(seed_id: int, biome: int) -> void:
	var ship_sx := _sx(0.0)
	var base := Vector2(ship_sx, 206.0)
	# Warm golden under-ship cabin ambiance pooling softly onto the landing deck
	_draw_soft_glow(Vector2(ship_sx, 201.0), 42.0, Color("ffbe68"), 0.16 + 0.24 * dusk)
	# Sleek brass-capped perimeter deck beacons flush with the ramp shoulders at +-14m
	for side in [-1, 1]:
		var px := _sx(float(side) * SurfaceWorld.APRON_LIMIT)
		var py := _gy(float(side) * SurfaceWorld.APRON_LIMIT, seed_id)
		var s := float(side)
		var anchor := PackedVector2Array([
			Vector2(px - 3.4 * s, py + 0.5),
			Vector2(px + 2.8 * s, py + 0.5),
			Vector2(px + 1.2 * s, py - 5.2),
			Vector2(px - 1.8 * s, py - 5.8)
		])
		draw_colored_polygon(anchor, Color("2e3c52").lerp(Color("1a2434"), dusk * 0.45))
		draw_line(Vector2(px - 1.8 * s, py - 5.8), Vector2(px + 1.2 * s, py - 5.2), Color("f0bd68ee"), 1.0)
		var pulse := 0.55 + 0.40 * sin(t * 3.0 + s)
		_draw_soft_glow(Vector2(px, py - 6.2), 6.2, Color("7cf2e2"), pulse * (0.48 + 0.28 * dusk))
		draw_circle(Vector2(px, py - 6.2), 1.3, Color(Color("d8fff8"), pulse))
	var style := Hulls.selected()
	var seats: int = Interior.BASE_SEATS[style] + int(Game.s.shop.seats)
	var hangar: int = maxi(1 if style == 4 else 0, Game.s.shop.hangar)
	Vista.lander(self, base, t, 1, hangar, Game.s.shop.stove, 1.0, 0.0, false, biome, seats, false)
	if not Game.s.get("exhibit", "").is_empty():
		_showcase(Game.s.exhibit, Vector2(ship_sx - 148.0, 206.0))


func _draw_visitors(surf: Dictionary, seed_id: int) -> void:
	if visitors_mgr.is_empty():
		return
	var player_x := float(surf.get("player_x", 0.0))
	var visitors: Array = visitors_mgr.get("visitors", [])
	for v in visitors:
		var vx := _sx(float(v.x))
		if vx < -48.0 or vx > 528.0:
			continue
		var vy := _gy(float(v.x), seed_id)
		var action := SurfaceWorld.visitor_action(v, talking_uid)
		var look_x := clampf((player_x - float(v.x)) / 7.5, -1.0, 1.0)
		var facing := int(v.facing)
		# Soft ground shadow
		draw_rect(Rect2(vx - 9.5, vy - 0.8, 19.0, 2.2), Color("0a0e1b99"))
		# Live2D multi-part animated alien visitor! (Countdown ring rendered crisp in native 1440x810 HD HUD)
		VisitorLive2D.draw_visitor(
			self, str(v.id), Vector2(vx, vy + 1.5), 34.5,
			facing, action, t, float(v.phase), look_x, dusk, Color.WHITE, Game.settings.motion
		)


func _draw_player(surf: Dictionary, seed_id: int) -> void:
	var px := _sx(float(surf.player_x))
	var py := _gy(float(surf.player_x), seed_id)
	var facing := int(surf.get("facing", 1))
	# Glowing apron-only shaft entry reticle under the Chef's feet
	if not Game.s.evening:
		var pulse := 0.55 + 0.35 * sin(t * 4.0)
		draw_rect(Rect2(px - 8.0, py + 1.0, 16.0, 2.0), Color(Color("7cf2e2"), pulse * 0.72))
		draw_rect(Rect2(px - 1.0, py + 3.0, 2.0, 4.0), Color(Color("ffd488"), pulse * 0.85))
	var sh_sc := clampf(1.0 - jump_y / 44.0, 0.42, 1.0)
	draw_rect(Rect2(px - 8.5 * sh_sc, py - 1.0, 17.0 * sh_sc, 2.2), Color("161224bb"))

	var pose := "idle"
	var clip_phase := -1.0
	if jump_y > 1.0:
		pose = "jump" if jump_vy >= 0.0 else "fall"
	elif squash_t > 0.0 and squash_kind < 0:
		pose = "land"
		clip_phase = clampf((0.18 - squash_t) / 0.18, 0.0, 0.999)
	elif moving:
		pose = "walk"
		clip_phase = _walk_phase
	var tool := "none" if Game.s.evening else "drill"
	# Pass world position directly to Cast.chef (Robot.draw sets its own canvas matrix!)
	Cast.chef(self, Vector2(px, py - jump_y), t, facing, pose, tool, CHEF_SCALE, 0.0, clip_phase)


func _draw_dust(seed_id: int) -> void:
	for d in _dust:
		var sx := _sx(float(d.wx))
		var sy := _gy(float(d.wx), seed_id) + float(d.oy)
		var a := (1.0 - clampf(float(d.t) / maxf(0.01, float(d.life)), 0.0, 1.0)) * 0.65
		var sz := float(d.size)
		draw_circle(Vector2(sx, sy), sz, Color(0.86, 0.82, 0.76, a))


func _draw_ambient_motes() -> void:
	if not Game.settings.motion:
		return
	var col := Color("ffda86") if dusk > 0.35 else Color("9ef5e8")
	for i in 12:
		var fi := float(i)
		var sx := fposmod(fi * 43.0 + t * (4.0 + float(i % 3) * 1.4), 480.0)
		var sy := 148.0 + sin(t * 1.3 + fi * 1.1) * 26.0 + float((i * 19) % 34)
		var a := (0.20 + 0.30 * dusk) * (0.5 + 0.5 * sin(t * 3.1 + fi * 1.7))
		draw_circle(Vector2(sx, sy), 1.5, Color(col, a))


func _showcase(id: String, p: Vector2) -> void:
	var texture := preload("res://game/field/artwork.gd").texture(id)
	if not texture:
		return
	draw_rect(Rect2(p - Vector2(16, 3), Vector2(32, 4)), Color("221c2c"))
	draw_rect(Rect2(p - Vector2(13, 34), Vector2(26, 31)), Color("152a38eb"))
	draw_rect(Rect2(p - Vector2(12, 32), Vector2(24, 24)), Color("2c5160"))
	draw_rect(Rect2(p - Vector2(13, 7), Vector2(26, 2)), Color("c6683b"))
	draw_rect(Rect2(p - Vector2(14, 35), Vector2(28, 2)), Color("f7b761"))
	draw_texture_rect(texture, Rect2(p - Vector2(11, 31), Vector2(22, 22)), false)
	draw_line(p - Vector2(11, 24), p - Vector2(4, 31), Color("bffdfa7f"), 1.0)
	draw_rect(Rect2(p - Vector2(6, 4), Vector2(12, 1)), Color("77e7e0"))


func _open_house(p: Vector2) -> void:
	var origin := p - cabin.pivot * 0.5
	var room := Rect2(origin, cabin.area.size * 0.5)
	var kinds := ["jelly", "mole", "pilot", "slug"]
	var dishes := ["soup", "grill", "skewer", "rice"]
	for i in cabin.amount:
		var seat := origin + Vector2(cabin.seat(i), cabin.floor_y) * 0.5
		Cast.guest(self, seat, t + i, kinds[i], -1 if i % 2 else 1, "eat" if i % 2 else "sit", 0.78)
	var chef := origin + Vector2(cabin.chef_x, cabin.floor_y) * 0.5
	Cast.chef(self, chef, t, cabin.direction, "cook", "none", 0.89)
	Hulls.counter(self, cabin.hull, room)
	Interior.settings(self, room, cabin.hull, cabin.amount, 1)
	for i in cabin.amount:
		var dish := origin + Vector2(cabin.seat(i) + 3, cabin.deck) * 0.5
		Cast.item(self, dish, dishes[i], 0.7)
