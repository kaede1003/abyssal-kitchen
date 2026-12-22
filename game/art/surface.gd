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

# Kept apron boundary props only: [tex, display_h, sway_factor, glow_kind]
const PROP_TEX := {
	"lantern_post": [preload("res://game/art/surface/prop_lantern_post.png"), 34.0, 0.0, "lantern"],
	"banner": [preload("res://game/art/surface/prop_banner.png"), 34.0, 0.35, ""],
	"cairn": [preload("res://game/art/surface/prop_cairn.png"), 16.5, 0.0, ""],
	"flower": [preload("res://game/art/surface/prop_flower.png"), 13.5, 0.85, ""],
}

const TILE_PX := 14.0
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
		var target_cam := clampf(float(surf.player_x) * 0.22, -2.5, 2.5)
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
	var layout := SurfaceWorld.build_layout(seed_id)

	Vista.land(self, t, biome, camera, dusk, seed_id)
	_draw_apron_ground(seed_id, biome)
	_draw_ship_and_pad(seed_id, biome)
	_draw_apron_props(layout.props, seed_id)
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


func _draw_apron_ground(seed_id: int, biome: int) -> void:
	var deep_col := Color("1c172b").lerp(Color("110f20"), dusk * 0.5)
	var mid_col := Color("3b2f45").lerp(Color("222036"), dusk * 0.5)
	if biome == 1:
		mid_col = Color("3a3954").lerp(Color("1e2236"), dusk * 0.5)
	var poly := PackedVector2Array()
	var top_pts := PackedVector2Array()
	for i in range(0, 49):
		var sx := float(i) * 10.0
		var wx := cam_x + (sx - 240.0) / TILE_PX
		var gy := _gy(wx, seed_id)
		top_pts.append(Vector2(sx, gy))
		poly.append(Vector2(sx, gy))
	poly.append(Vector2(480.0, 270.0))
	poly.append(Vector2(0.0, 270.0))
	draw_colored_polygon(poly, deep_col)

	var sub_poly := PackedVector2Array()
	for pt in top_pts:
		sub_poly.append(pt)
	for i in range(top_pts.size() - 1, -1, -1):
		sub_poly.append(top_pts[i] + Vector2(0.0, 14.0))
	draw_colored_polygon(sub_poly, mid_col)

	# Paved ship landing pad deck across [-14.2m, +14.2m]
	var pad_l := _sx(-SurfaceWorld.APRON_LIMIT - 0.5)
	var pad_r := _sx(SurfaceWorld.APRON_LIMIT + 0.5)
	var pad_y := 206.0
	var pad_col := Color("6f7f96").lerp(Color("3f4d66"), dusk * 0.45)
	draw_rect(Rect2(pad_l, pad_y - 1.0, pad_r - pad_l, 4.5), pad_col)
	draw_rect(Rect2(pad_l, pad_y + 3.5, pad_r - pad_l, 2.0), pad_col.darkened(0.45))
	draw_line(Vector2(pad_l, pad_y - 1.0), Vector2(pad_r, pad_y - 1.0), Color(pad_col.lightened(0.32), 0.55), 1.0)
	# Subtle landing pad guide lights embedded along the apron edge
	for k in range(-6, 7):
		var lx := _sx(float(k) * 2.2)
		if lx < -4.0 or lx > 484.0:
			continue
		var pulse := 0.45 + 0.40 * sin(t * 2.8 + float(k) * 0.55)
		var col := Color("7cf2e2") if abs(k) < 6 else Color("ffd470")
		draw_rect(Rect2(lx - 1.5, pad_y + 0.5, 3.0, 1.5), Color(col, pulse * (0.65 + 0.35 * dusk)))


func _draw_ship_and_pad(seed_id: int, biome: int) -> void:
	var ship_sx := _sx(0.0)
	var base := Vector2(ship_sx, 206.0)
	# Glowing apron boundary bollards at ±APRON_LIMIT (14m)
	for side in [-1, 1]:
		var px := _sx(float(side) * SurfaceWorld.APRON_LIMIT)
		var py := _gy(float(side) * SurfaceWorld.APRON_LIMIT, seed_id)
		draw_rect(Rect2(px - 2.0, py - 11.0, 4.0, 11.0), Color("364257"))
		draw_rect(Rect2(px - 1.0, py - 10.0, 2.0, 9.0), Color("70839b"))
		var pulse := 0.55 + 0.45 * sin(t * 3.5 + float(side))
		_draw_soft_glow(Vector2(px, py - 12.0), 6.5, Color("7cf2e2"), pulse * 0.65)
		draw_circle(Vector2(px, py - 12.0), 1.8, Color(Color("b6fff4"), pulse))
	var style := Hulls.selected()
	var seats: int = Interior.BASE_SEATS[style] + int(Game.s.shop.seats)
	var hangar: int = maxi(1 if style == 4 else 0, Game.s.shop.hangar)
	Vista.lander(self, base, t, 1, hangar, Game.s.shop.stove, 1.0, 0.0, false, biome, seats, false)
	if not Game.s.get("exhibit", "").is_empty():
		_showcase(Game.s.exhibit, Vector2(ship_sx - 148.0, 206.0))


func _draw_apron_props(props: Array, seed_id: int) -> void:
	var sway_base := sin(t * 1.9) if Game.settings.motion else 0.0
	for prop in props:
		var kind := str(prop.kind)
		if not PROP_TEX.has(kind):
			continue
		var wx := float(prop.x)
		var fx := _sx(wx)
		if fx < -40.0 or fx > 520.0:
			continue
		var fy := _gy(wx, seed_id)
		var entry: Array = PROP_TEX[kind]
		var tex: Texture2D = entry[0]
		var base_h := float(entry[1]) * float(prop.get("scale", 1.0))
		var sway_fac := float(entry[2])
		var glow_kind := str(entry[3])
		var w := base_h * float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
		var flip_x := -1.0 if (int(prop.get("tint", 0)) % 2 == 1 and kind != "lantern_post") else 1.0
		var rot := clampf((sway_base + 0.35 * sin(t * 2.8 + float(prop.phase))) * 0.025 * sway_fac, -0.08, 0.08)

		draw_rect(Rect2(fx - w * 0.34, fy - 0.5, w * 0.68, 2.0), Color("0a0f1c66"))
		if glow_kind == "lantern":
			var lx := fx + w * 0.22 * flip_x
			var ly := fy - base_h * 0.56
			var warm_a := (0.24 + 0.38 * dusk) * (0.9 + 0.1 * sin(t * 4.5 + float(prop.phase)))
			_draw_soft_glow(Vector2(lx, ly), 22.0 + 10.0 * dusk, Color("ffbe5e"), warm_a * 0.72)

		var tint := Color.WHITE
		if dusk > 0.05 and glow_kind != "lantern":
			tint = tint.lerp(tint.darkened(0.24), dusk * 0.58)
		draw_set_transform(Vector2(fx, fy + 2.0), rot, Vector2(flip_x, 1.0))
		draw_texture_rect(tex, Rect2(-w * 0.5, -base_h, w, base_h), false, tint)
		draw_set_transform(Vector2.ZERO)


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
		# Live2D multi-part animated alien visitor!
		VisitorLive2D.draw_visitor(
			self, str(v.id), Vector2(vx, vy + 1.5), 34.5,
			facing, action, t, float(v.phase), look_x, dusk, Color.WHITE, Game.settings.motion
		)
		# Overhead radial countdown ring when waiting beside the ship!
		var st := str(v.state)
		if st in ["greet", "waiting"]:
			_draw_countdown_ring(v, Vector2(vx, vy - 45.0))


func _draw_countdown_ring(v: Dictionary, center: Vector2) -> void:
	var wait_total := maxf(1.0, float(v.get("wait_total", 30.0)))
	var wait_left := clampf(float(v.get("wait_left", wait_total)), 0.0, wait_total)
	var ratio := clampf(wait_left / wait_total, 0.0, 1.0)
	var is_caravan := str(v.role) == "caravan"
	var is_talking := (not talking_uid.is_empty() and str(v.uid) == talking_uid)
	var bob := sin(t * 3.0 + float(v.phase)) * 1.1 if Game.settings.motion else 0.0
	var c := center + Vector2(0.0, bob)

	var r_bg := 8.8
	var r_arc := 7.8
	var ring_col := Color("ffd468") if is_caravan else Color("68f0d4")
	if ratio <= 0.22:
		var urgent := 0.5 + 0.5 * sin(t * 10.0)
		ring_col = Color("ff625c").lerp(Color("ffbe88"), urgent * 0.45)
		r_bg += urgent * 0.65
		r_arc += urgent * 0.65
	elif ratio <= 0.45:
		ring_col = Color("ffae4c")
	if is_talking:
		ring_col = Color("fff0a6")

	# Soft luminous halo + dark circular badge background
	_draw_soft_glow(c, 13.5, ring_col, 0.36 if is_talking else 0.24)
	draw_circle(c, r_bg, Color("0b1526ec"))
	# Dim track ring
	draw_arc(c, r_arc, 0.0, TAU, 32, Color("314661cc"), 2.1, true)
	# Active clockwise radial countdown arc (12 o'clock clockwise, draining down to 0)
	if ratio > 0.005:
		var start_a := -PI * 0.5
		var end_a := start_a + ratio * TAU
		draw_arc(c, r_arc, start_a, end_a, 32, ring_col, 2.3, true)
		# Tiny bright leading dot at the end of the draining arc
		var tip := c + Vector2(cos(end_a), sin(end_a)) * r_arc
		draw_circle(tip, 1.4, Color("ffffff"))

	# Role emblem inside the countdown ring
	if is_caravan:
		# Gleaming golden caravan coin emblem
		draw_circle(c, 3.8, Color("d98c24"))
		draw_circle(c, 3.0, Color("ffdb6e"))
		draw_rect(Rect2(c.x - 0.8, c.y - 1.8, 1.6, 3.6), Color("9a5812"))
		draw_circle(c + Vector2(-1.1, -1.2), 0.9, Color("fffbe0"))
	else:
		# Quest exclamation (!) or ready checkmark (✓) if main quest is deliverable
		var quest_ready: bool = (not Game.s.quest.is_empty() and Game.count(str(Game.s.quest.item)) >= int(Game.s.quest.qty))
		if quest_ready:
			var chk := PackedVector2Array([c + Vector2(-2.6, 0.2), c + Vector2(-0.5, 2.4), c + Vector2(3.0, -2.2)])
			draw_polyline(chk, Color("7cffc4"), 1.8, true)
		else:
			draw_rect(Rect2(c.x - 0.9, c.y - 3.6, 1.8, 4.4), Color("fff0a8"))
			draw_circle(c + Vector2(0.0, 2.5), 1.0, Color("fff0a8"))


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
	if jump_y > 1.0:
		pose = "jump" if jump_vy >= 0.0 else "fall"
	elif squash_t > 0.0 and squash_kind < 0:
		pose = "land"
	elif moving:
		pose = "walk"
	var tool := "none" if Game.s.evening else "drill"
	# Pass world position directly to Cast.chef (Robot.draw sets its own canvas matrix!)
	Cast.chef(self, Vector2(px, py - jump_y), t, facing, pose, tool)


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
