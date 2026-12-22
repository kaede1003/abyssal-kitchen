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
const TITLE_HERO: Texture2D = preload("res://game/art/v23/stages/title_hero.jpg")
const CAMP_BG: Texture2D = preload("res://game/art/v23/stages/camp_apron_bg.jpg")
const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")
const TEX_MOON: Texture2D = preload("res://game/art/v23/vfx/moon.png")
const TEX_SUN: Texture2D = preload("res://game/art/v23/vfx/sun.png")
const TEX_LANTERNS := [
	preload("res://game/art/v23/vfx/lantern_0.png"),
	preload("res://game/art/v23/vfx/lantern_1.png"),
	preload("res://game/art/v23/vfx/lantern_2.png"),
	preload("res://game/art/v23/vfx/lantern_3.png"),
]

const TILE_PX := 12.0
const CHEF_SCALE := 1.24
const HOP := Mooring.DURATION

var t := 0.0
var title := false
var title_biome := 0
var title_hull := 0
var title_look := 0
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
		var style := clampi(title_hull, 0, 4)
		cabin = Interior.new(style, Interior.BASE_SEATS[style], 1)
		dusk = 0.78
		return
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	cam_x = 0.0
	camera = 0.0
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
			cam_x = 0.0
			camera = 0.0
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
		cam_x = 0.0
		camera = 0.0
		dusk = lerpf(dusk, _target_dusk(surf), clampf(dt * 4.0, 0.0, 1.0))
	queue_redraw()


func _settle() -> void:
	transit = null
	pending_direction = 0
	cam_x = 0.0
	camera = 0.0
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
	cam_x = 0.0
	camera = 0.0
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
	return 216.0 + SurfaceWorld.elevation(wx, seed_id)


func _draw_soft_glow(pos: Vector2, radius: float, col: Color, alpha: float) -> void:
	if alpha <= 0.005 or radius <= 0.5:
		return
	var sz := Vector2(radius * 2.0, radius * 2.0)
	draw_texture_rect(SOFT_GLOW, Rect2(pos - Vector2(radius, radius), sz), false, Color(col, clampf(alpha * 0.85, 0.0, 1.0)))


func _biome_sky_tint(biome: int, night_f: float) -> Color:
	var day_c := Color("fff5e8")
	var dusk_c := Color("ffd4b2")
	var night_c := Color("6272aa")
	match biome:
		1: # Emerald Spore Marsh
			day_c = Color("c8f2de")
			dusk_c = Color("a2dac8")
			night_c = Color("466b78")
		2: # Frost Crystal Tundra
			day_c = Color("d8ecff")
			dusk_c = Color("b2d0f4")
			night_c = Color("4c649c")
	if night_f < 0.5:
		return day_c.lerp(dusk_c, night_f * 2.0)
	return dusk_c.lerp(night_c, (night_f - 0.5) * 2.0)


func _draw() -> void:
	if title:
		_draw_title()
		return
	var seed_id := scenery_seed()
	var biome: int = Game.s.biome
	var surf := SurfaceWorld.ensure(Game.s, seed_id)

	# Full orthographic steel girder landing pad locked firmly to the ship (ZERO sliding!)
	var sky_tint := _biome_sky_tint(biome, dusk)
	draw_texture_rect(CAMP_BG, Rect2(0.0, 0.0, 480.0, 270.0), false, sky_tint)
	# Gentle twinkling stars in upper night sky
	if Game.settings.motion:
		for i in 14:
			var fi := float(i)
			var sx := fposmod(fi * 37.0 + 17.0, 480.0)
			var sy := fposmod(fi * 23.0 + 9.0, 95.0)
			var sa := (0.25 + 0.58 * dusk) * (0.4 + 0.6 * sin(t * 2.4 + fi * 1.7))
			draw_circle(Vector2(sx, sy), 0.9 if i % 3 else 1.3, Color("fffbe6", sa))
	_draw_apron_ground(seed_id, biome)
	_draw_ship_and_pad(seed_id, biome)
	_draw_visitors(surf, seed_id)
	_draw_player(surf, seed_id)
	_draw_dust(seed_id)
	_draw_ambient_motes()
	if transit and transit.opacity > 0.0:
		draw_rect(Rect2(0, 0, 480, 270), Color(0.014, 0.02, 0.05, transit.opacity))


func _draw_title() -> void:
	# Living Night Market Showcase on the last-played planet's biome with smooth Day/Night cycle!
	# Starts right in rich glowing Night Market dusk (night_f≈0.82), gently cycling through night -> dawn -> day -> dusk!
	var anim_t := t if Game.settings.motion else 0.0
	var day_phase := fposmod(anim_t / 38.0 + 0.34, 1.0)
	var night_f := clampf(0.5 - 0.5 * cos(day_phase * TAU), 0.0, 1.0)
	var sky_tint := _biome_sky_tint(title_biome, night_f)
	draw_texture_rect(CAMP_BG, Rect2(0.0, 0.0, 480.0, 270.0), false, sky_tint)

	# Formal Hi-Bit Crescent Moon & Radiant Sun arcing smoothly across the planetary sky
	var orb_u := fposmod(day_phase + 0.25, 1.0)
	var is_moon := night_f > 0.52
	var arc_x := lerpf(185.0, 445.0, orb_u)
	var arc_y := 106.0 - sin(orb_u * PI) * 72.0
	if is_moon:
		var moon_a := clampf((night_f - 0.42) * 1.45, 0.0, 0.98)
		_draw_soft_glow(Vector2(arc_x, arc_y), 34.0, Color("9ce8ff"), moon_a * 0.48)
		var mh := 26.0
		var mw := mh * (float(TEX_MOON.get_width()) / maxf(1.0, float(TEX_MOON.get_height())))
		draw_texture_rect(TEX_MOON, Rect2(arc_x - mw * 0.5, arc_y - mh * 0.5, mw, mh), false, Color(1.0, 1.0, 1.0, moon_a))
	else:
		var sun_a := clampf((0.62 - night_f) * 1.6, 0.0, 1.0)
		var sun_col := Color("ffe699") if title_biome != 2 else Color("d4f2ff")
		_draw_soft_glow(Vector2(arc_x, arc_y), 42.0, sun_col, sun_a * 0.56)
		var sh := 30.0
		var sw := sh * (float(TEX_SUN.get_width()) / maxf(1.0, float(TEX_SUN.get_height())))
		draw_texture_rect(TEX_SUN, Rect2(arc_x - sw * 0.5, arc_y - sh * 0.5, sw, sh), false, Color(1.0, 1.0, 1.0, sun_a))

	# Biome-specific atmospheric magic (twinkling stars, emerald spores, or frost auroras & snow)
	for i in 22:
		var fi := float(i)
		var sx := fposmod(fi * 31.0 + 23.0, 480.0)
		var sy := fposmod(fi * 17.0 + 8.0, 108.0)
		var sa := clampf(night_f * 1.15 - 0.15, 0.0, 0.92) * (0.45 + 0.55 * sin(anim_t * 2.2 + fi * 1.5))
		if sa > 0.05:
			draw_circle(Vector2(sx, sy), 0.85 if i % 3 else 1.25, Color("fffbe6", sa))
	if title_biome == 1:
		for i in 14:
			var fi := float(i)
			var mx := fposmod(190.0 + fi * 22.0 + sin(anim_t * 0.7 + fi) * 12.0, 480.0)
			var my := 196.0 - fposmod(anim_t * 7.0 + fi * 13.0, 96.0)
			var ma := (0.35 + 0.45 * night_f) * (0.5 + 0.5 * sin(anim_t * 3.0 + fi))
			draw_circle(Vector2(mx, my), 1.4, Color("7cffcf", ma))
	elif title_biome == 2:
		for i in 16:
			var fi := float(i)
			var fx := fposmod(fi * 33.0 - anim_t * (6.0 + float(i % 3) * 2.0), 480.0)
			var fy := fposmod(fi * 19.0 + anim_t * (10.0 + float(i % 4) * 2.0), 216.0)
			draw_circle(Vector2(fx, fy), 1.0, Color("e6f6ff", 0.55))

	# Parked Starliner Diner centered on the right half (x=312) so left side frames logo cleanly!
	var pad_y := 216.0
	var ship_x := 312.0
	var lantern_a := 0.35 + 0.65 * night_f
	_draw_soft_glow(Vector2(ship_x, 200.0), 82.0, Color("ffbe62"), 0.18 + 0.32 * night_f)

	# Draw the player's Starliner Diner first, then drape ornate Hi-Bit Night-Market lanterns overhead!
	Hulls.new(self, Vector2(ship_x, pad_y), anim_t, 1, 0.68, clampi(title_hull, 0, 4)).draw(1, 2, 1.0, 0.0, false, Callable(), 5, false)

	var pole_l := Vector2(180.0, pad_y)
	var pole_r := Vector2(446.0, pad_y)
	for pole: Vector2 in [pole_l, pole_r]:
		draw_rect(Rect2(pole.x - 1.6, pole.y - 68.0, 3.2, 68.0), Color("2a201c"))
		draw_rect(Rect2(pole.x - 0.8, pole.y - 68.0, 1.2, 68.0), Color("5a4434"))
		draw_circle(Vector2(pole.x, pole.y - 69.0), 2.4, Color("f0be6a"))
	var cable := PackedVector2Array()
	for k in 17:
		var u := float(k) / 16.0
		var cx := lerpf(pole_l.x, pole_r.x, u)
		var cy := pad_y - 68.0 + sin(u * PI) * 14.0 + sin(anim_t * 1.8 + u * 4.0) * 0.7
		cable.append(Vector2(cx, cy))
	draw_polyline(cable, Color("2e2420", 0.88), 1.1, true)
	var lantern_cols := [Color("ff9e4c"), Color("ffd86e"), Color("ff7864"), Color("7ceef0")]
	for k in range(1, 16, 2):
		var lp: Vector2 = cable[k]
		var idx := (k / 2) % TEX_LANTERNS.size()
		var ltex: Texture2D = TEX_LANTERNS[idx]
		var lc: Color = lantern_cols[idx]
		var sway_ang := sin(anim_t * 2.2 + float(k) * 0.9) * 0.08
		var lh := 15.5
		var lw := lh * (float(ltex.get_width()) / maxf(1.0, float(ltex.get_height())))
		_draw_soft_glow(lp + Vector2(sin(sway_ang) * 7.0, 8.0), 17.0, lc, 0.24 + 0.42 * lantern_a)
		draw_set_transform(lp, sway_ang, Vector2.ONE)
		draw_texture_rect(ltex, Rect2(-lw * 0.5, -0.5, lw, lh), false, Color(1.0, 1.0, 1.0, 0.96))
	draw_set_transform_matrix(Transform2D.IDENTITY)

	# Living Night Market cast: strolling/chatting Live2D Visitors + lively Chef grounded cleanly on deck!
	var walk1_u := fposmod(anim_t * 0.048 + 0.15, 1.0)
	var w1_going_right := walk1_u < 0.5
	var w1_x := lerpf(192.0, 300.0, walk1_u * 2.0) if w1_going_right else lerpf(300.0, 192.0, (walk1_u - 0.5) * 2.0)
	draw_rect(Rect2(w1_x - 8.5, pad_y - 0.8, 17.0, 2.0), Color("0a0e1b99"))
	VisitorLive2D.draw_visitor(self, "caravan_trader", Vector2(w1_x, pad_y + 0.4), 31.0, 1 if w1_going_right else -1, "walk", anim_t, 0.4, 0.0, night_f * 0.5, Color.WHITE, Game.settings.motion)
	draw_rect(Rect2(364.0 - 8.5, pad_y - 0.8, 17.0, 2.0), Color("0a0e1b99"))
	VisitorLive2D.draw_visitor(self, "quest_critic", Vector2(364.0, pad_y + 0.4), 30.0, -1, "talk", anim_t, 1.2, -0.4, night_f * 0.5, Color.WHITE, Game.settings.motion)
	var jf_x := 412.0 + sin(anim_t * 0.65) * 14.0
	draw_rect(Rect2(jf_x - 7.5, pad_y - 0.8, 15.0, 1.8), Color("0a0e1b78"))
	VisitorLive2D.draw_visitor(self, "caravan_jelly", Vector2(jf_x, pad_y + 0.4), 30.0, -1 if cos(anim_t * 0.65) < 0.0 else 1, "greet", anim_t, 2.1, -0.2, night_f * 0.4, Color.WHITE, Game.settings.motion)
	draw_rect(Rect2(226.0 - 8.5, pad_y - 0.8, 17.0, 2.0), Color("0a0e1b99"))
	VisitorLive2D.draw_visitor(self, "quest_scholar", Vector2(226.0, pad_y + 0.4), 29.0, 1, "idle", anim_t, 3.0, 0.5, night_f * 0.5, Color.WHITE, Game.settings.motion)
	# Live2D Chef bustling cheerfully between the diner window and greeting guests!
	var chef_cycle := fposmod(anim_t, 12.0)
	var chef_x := 318.0
	var chef_act := "wave"
	var chef_face := 1
	var chef_phase := -1.0
	if chef_cycle < 3.5:
		var u := chef_cycle / 3.5
		chef_x = lerpf(288.0, 336.0, u)
		chef_act = "walk"
		chef_face = 1
		chef_phase = fposmod(u * 2.4, 1.0)
	elif chef_cycle < 6.0:
		chef_x = 336.0
		chef_act = "wave"
		chef_face = 1
	elif chef_cycle < 9.5:
		var u := (chef_cycle - 6.0) / 3.5
		chef_x = lerpf(336.0, 288.0, u)
		chef_act = "walk"
		chef_face = -1
		chef_phase = fposmod(u * 2.4, 1.0)
	else:
		chef_x = 288.0
		chef_act = "stand"
		chef_face = 1
	draw_rect(Rect2(chef_x - 8.0, pad_y - 0.8, 16.0, 2.0), Color("0a0e1baa"))
	Cast.Robot.draw(self, Vector2(chef_x, pad_y), anim_t, chef_face, chef_act, "none", 1.12, 0.0, title_look, -1.0, chef_phase)

	# Warm drifting night-market fireflies / aroma motes
	if Game.settings.motion:
		for i in 12:
			var fi := float(i)
			var mx := 170.0 + fposmod(fi * 27.0 + anim_t * (3.0 + float(i % 3)), 300.0)
			var my := 130.0 + fposmod(fi * 17.0 + sin(anim_t * 1.5 + fi) * 10.0, 82.0)
			var ma := (0.22 + 0.52 * night_f) * absf(sin(anim_t * 2.1 + fi * 1.4))
			draw_circle(Vector2(mx, my), 0.9 if i % 2 else 1.25, Color("ffeec2" if i % 3 else "8cf5ec", ma))


func _draw_apron_ground(_seed_id: int, _biome: int) -> void:
	# Flush subtle guide LED pulses embedded right into camp_apron_bg.jpg's girder deck (y=216)
	var pad_y := 216.0
	for k in range(-5, 6):
		var lx := _sx(float(k) * 2.35)
		if lx < 76.0 or lx > 404.0:
			continue
		var pulse := 0.45 + 0.45 * sin(t * 2.5 + float(k) * 0.55)
		var col := Color("7ef5e8") if absi(k) < 4 else Color("ffd072")
		draw_rect(Rect2(lx - 1.5, pad_y - 0.5, 3.0, 1.0), Color(col, pulse * (0.58 + 0.35 * dusk)))


func _draw_ship_and_pad(seed_id: int, _biome: int) -> void:
	var ship_sx := _sx(0.0)
	var base := Vector2(ship_sx, 216.0)
	# Warm golden under-ship ambiance pooling gently onto the girder deck
	_draw_soft_glow(Vector2(ship_sx, 204.0), 54.0, Color("ffbe68"), 0.18 + 0.28 * dusk)
	# Minimal brass-capped edge beacons mounted squarely ON the girder pad corners (x=72, x=408)!
	for side in [-1, 1]:
		var px := _sx(float(side) * SurfaceWorld.APRON_LIMIT)
		var py := _gy(float(side) * SurfaceWorld.APRON_LIMIT, seed_id)
		var pulse := 0.55 + 0.40 * sin(t * 3.0 + float(side))
		draw_rect(Rect2(px - 1.5, py - 5.5, 3.0, 5.5), Color("36281c"))
		_draw_soft_glow(Vector2(px, py - 6.0), 8.0, Color("7cf2e2"), pulse * (0.45 + 0.32 * dusk))
		draw_circle(Vector2(px, py - 6.0), 1.3, Color(Color("d8fff8"), pulse))
	var style := Hulls.selected()
	var seats: int = Interior.BASE_SEATS[style] + int(Game.s.shop.seats)
	var hangar: int = maxi(1 if style == 4 else 0, Game.s.shop.hangar)
	Hulls.new(self, base, t, 1, 0.72, style).draw(hangar, Game.s.shop.stove, 1.0, 0.0, false, Callable(), seats, false)
	if not Game.s.get("exhibit", "").is_empty():
		_showcase(Game.s.exhibit, Vector2(ship_sx - 148.0, 216.0))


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
		# Soft grounded oval contact shadow directly under planted boots (zero hover, zero blocky bar!)
		draw_set_transform(Vector2(vx, vy + 0.5), 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, 9.5, Color("070c1878"), true, -1, true)
		draw_circle(Vector2.ZERO, 6.0, Color("04071099"), true, -1, true)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		VisitorLive2D.draw_visitor(
			self, str(v.id), Vector2(vx, vy + 0.5), 34.5,
			facing, action, t, float(v.phase), look_x, dusk, Color.WHITE, Game.settings.motion
		)


func _draw_player(surf: Dictionary, seed_id: int) -> void:
	var px := _sx(float(surf.player_x))
	var py := _gy(float(surf.player_x), seed_id)
	var facing := int(surf.get("facing", 1))
	var sh_sc := clampf(1.0 - jump_y / 44.0, 0.42, 1.0)
	draw_set_transform(Vector2(px, py + 0.2), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 9.0 * sh_sc, Color("070c1882"), true, -1, true)
	draw_circle(Vector2.ZERO, 5.5 * sh_sc, Color("040710aa"), true, -1, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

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
	var tool := "none"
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
