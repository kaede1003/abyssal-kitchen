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
const APRON_BEACON: Texture2D = preload("res://game/art/v23/props/apron_beacon.png")
const TEX_LANTERNS := [
	preload("res://game/art/v23/vfx/lantern_0.png"),
	preload("res://game/art/v23/vfx/lantern_1.png"),
	preload("res://game/art/v23/vfx/lantern_2.png"),
	preload("res://game/art/v23/vfx/lantern_3.png"),
]
const EMBER_TEXS := [
	preload("res://game/art/v41/vfx/ember_spark_0.png"),
	preload("res://game/art/v41/vfx/ember_spark_1.png"),
	preload("res://game/art/v41/vfx/ember_spark_2.png"),
	preload("res://game/art/v41/vfx/ember_spark_3.png"),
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
var camp_dummies = null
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
var _rain_amt := -1.0

const VITRINE_BACK_PATH := "res://game/art/v38/props/camp_vitrine_back.png"
const VITRINE_GLASS_PATH := "res://game/art/v38/props/camp_vitrine_glass.png"
static var _opt_tex_cache: Dictionary = {}


static func _load_optional_tex(path: String) -> Texture2D:
	if _opt_tex_cache.has(path):
		return _opt_tex_cache[path]
	var loaded: Texture2D = null
	if ResourceLoader.exists(path, "Texture2D") and (OS.has_feature("standalone") or FileAccess.file_exists(path + ".import")):
		var res = load(path)
		if res is Texture2D:
			loaded = res
	if loaded == null:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				loaded = ImageTexture.create_from_image(img)
	_opt_tex_cache[path] = loaded
	return loaded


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


func _target_dusk(_surf: Dictionary) -> float:
	var sky := Game.PlanetSky.sample(Game.s)
	return clampf(float(sky.night) + float(sky.sunset) * 0.42 + float(sky.dawn) * 0.25, 0.0, 1.0)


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
	_step_rain(dt)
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


func _camp_sky_tint(biome: int, sky: Dictionary, weather_lvl: int) -> Color:
	var night_f := clampf(float(sky.get("night", 0.0)), 0.0, 1.0)
	var dawn_f := clampf(float(sky.get("dawn", 0.0)), 0.0, 1.0)
	var sunset_f := clampf(float(sky.get("sunset", 0.0)), 0.0, 1.0)
	var base := _biome_sky_tint(biome, night_f)
	if dawn_f > 0.01:
		base = base.lerp(Color("ffd6b8"), dawn_f * 0.52)
	if sunset_f > 0.01:
		base = base.lerp(Color("ffad78"), sunset_f * 0.62)
	if weather_lvl > 0:
		var cid := int(sky.get("id", 0))
		var overcast := Color("687c99")
		match cid:
			1: overcast = Color("c99866") # sandstorm amber
			2: overcast = Color("5a848c") # rainforest rain
			3: overcast = Color("869eb8") # snowstorm slate
			5: overcast = Color("5a528a") # violet thunderhead
			6: overcast = Color("587a5e") # spore miasma
			7: overcast = Color("884c3e") # ash & ember haze
		base = base.lerp(overcast, 0.14 * float(weather_lvl))
	return base


func _draw_camp_celestials(sky: Dictionary, biome: int, weather_lvl: int, anim_t: float) -> void:
	var phase := float(sky.get("phase", 0.35))
	var night_f := clampf(float(sky.get("night", 0.0)), 0.0, 1.0)
	var dawn_f := clampf(float(sky.get("dawn", 0.0)), 0.0, 1.0)
	var sunset_f := clampf(float(sky.get("sunset", 0.0)), 0.0, 1.0)
	var cloud_veil := 1.0 - float(weather_lvl) * 0.24

	# Smooth feathered Dawn / Sunset horizon glow + Night indigo canopy (ZERO hard horizontal seams!)
	if dawn_f > 0.02:
		for s_idx in 3:
			var gx := 90.0 + float(s_idx) * 150.0
			draw_texture_rect(SOFT_GLOW, Rect2(gx - 140.0, 56.0, 280.0, 140.0), false, Color("ffb480", dawn_f * 0.24 * cloud_veil))
	if sunset_f > 0.02:
		for s_idx in 3:
			var gx := 90.0 + float(s_idx) * 150.0
			draw_texture_rect(SOFT_GLOW, Rect2(gx - 150.0, 52.0, 300.0, 146.0), false, Color("ff7e48", sunset_f * 0.28 * cloud_veil))
	if night_f > 0.04:
		for band in 8:
			var ba := (1.0 - float(band) / 8.0) * night_f * 0.30
			draw_rect(Rect2(0.0, float(band) * 24.0, 480.0, 24.5), Color("0a1332", ba))

	# Twinkling stars across the upper planetary sky at twilight & night
	var star_vis := clampf(night_f * 1.15 - 0.08, 0.0, 0.95) * cloud_veil
	if star_vis > 0.03:
		for i in 26:
			var fi := float(i)
			var sx := fposmod(fi * 37.0 + 19.0, 480.0)
			var sy := fposmod(fi * 23.0 + 9.0, 102.0)
			var tw := 0.45 + 0.55 * sin(anim_t * 2.4 + fi * 1.7)
			draw_circle(Vector2(sx, sy), 0.85 if i % 3 else 1.25, Color("fffbe6", star_vis * tw))

	# Arcing Sun (05:15..18:45) and Crescent Moon (18:15..05:45) locked to PlanetSky phase!
	var sun_u := (phase - 0.22) / 0.56
	if sun_u >= 0.0 and sun_u <= 1.0:
		var sx := lerpf(42.0, 438.0, sun_u)
		var sy := 112.0 - sin(sun_u * PI) * 76.0
		var sun_a := sin(sun_u * PI) * clampf(1.25 - night_f, 0.0, 1.0) * cloud_veil
		var sun_col := Color("ffbf70") if (dawn_f > 0.35 or sunset_f > 0.35) else (Color("d4f2ff") if biome == 2 else Color("ffe89e"))
		_draw_soft_glow(Vector2(sx, sy), 42.0, sun_col, sun_a * 0.55)
		var sh := 28.0
		var sw := sh * (float(TEX_SUN.get_width()) / maxf(1.0, float(TEX_SUN.get_height())))
		draw_texture_rect(TEX_SUN, Rect2(sx - sw * 0.5, sy - sh * 0.5, sw, sh), false, Color(1.0, 1.0, 1.0, clampf(sun_a * 1.15, 0.0, 0.98)))

	var moon_phase := fposmod(phase + 0.5, 1.0)
	var moon_u := (moon_phase - 0.22) / 0.56
	if moon_u >= 0.0 and moon_u <= 1.0:
		var mx := lerpf(48.0, 432.0, moon_u)
		var my := 112.0 - sin(moon_u * PI) * 74.0
		var moon_a := sin(moon_u * PI) * clampf(night_f * 1.35 + 0.12, 0.0, 0.98) * cloud_veil
		_draw_soft_glow(Vector2(mx, my), 34.0, Color("9ce8ff"), moon_a * 0.46)
		var mh := 24.0
		var mw := mh * (float(TEX_MOON.get_width()) / maxf(1.0, float(TEX_MOON.get_height())))
		draw_texture_rect(TEX_MOON, Rect2(mx - mw * 0.5, my - mh * 0.5, mw, mh), false, Color(1.0, 1.0, 1.0, moon_a))


func _draw_sky_clouds(sky: Dictionary, weather_lvl: int, anim_t: float) -> void:
	var cid := int(sky.get("id", 0))
	var wind := float(sky.get("wind", 0.25))
	var night_f := clampf(float(sky.get("night", 0.0)), 0.0, 1.0)
	var sunset_f := clampf(float(sky.get("sunset", 0.0)), 0.0, 1.0)
	var count := 4 if weather_lvl == 0 else (9 if weather_lvl == 1 else 14)
	var col_top := Color("f0f4fc") if weather_lvl == 0 else (Color("b2c2d6") if weather_lvl == 1 else Color("687c99"))
	if cid == 1:
		col_top = Color("dfa974")
	elif cid == 5 and weather_lvl >= 1:
		col_top = Color("7662a4")
	elif cid == 6 and weather_lvl >= 1:
		col_top = Color("729c76")
	elif cid == 7 and weather_lvl >= 1:
		col_top = Color("86564c")
	if sunset_f > 0.1:
		col_top = col_top.lerp(Color("ffad78"), sunset_f * 0.52)
	if night_f > 0.1:
		col_top = col_top.lerp(Color("283658"), night_f * 0.62)
	var col_bot := col_top.darkened(0.32)
	var alpha_base := 0.22 if weather_lvl == 0 else (0.48 if weather_lvl == 1 else 0.76)
	var drift_speed := (6.5 + absf(wind) * 16.0) * (-1.0 if wind < -0.05 else 1.0)
	# Soft overcast storm ceiling gradient during level 2 rain/storms
	if weather_lvl >= 2:
		for band in 5:
			var ba := (1.0 - float(band) / 5.0) * 0.42
			draw_rect(Rect2(0.0, float(band) * 14.0, 480.0, 14.5), Color(col_bot, ba))
	# Formal Hi-Bit volumetric painted cloud sprites (SMOKE_TEXS) layered with soft shading — ZERO vector ovals!
	for i in count:
		var fi := float(i)
		var span := 620.0
		var cx := fposmod(fi * (span / float(count)) + anim_t * drift_speed * (0.65 + float(i % 3) * 0.22) + 48.0, span) - 70.0
		var cy := 10.0 + float((i * 19) % 36) + (6.0 if weather_lvl == 2 else 0.0)
		var cw := 78.0 + float((i * 17) % 44) + float(weather_lvl) * 24.0
		var ch := cw * (0.40 + float(i % 3) * 0.05)
		var tex_a: Texture2D = Hulls.SMOKE_TEXS[i % Hulls.SMOKE_TEXS.size()]
		var tex_b: Texture2D = Hulls.SMOKE_TEXS[(i + 2) % Hulls.SMOKE_TEXS.size()]
		# Shaded belly puff + sunlit crown puff
		draw_texture_rect(tex_b, Rect2(cx - cw * 0.46, cy - ch * 0.34 + 3.0, cw * 0.96, ch * 0.90), false, Color(col_bot, alpha_base * 0.72))
		draw_texture_rect(tex_a, Rect2(cx - cw * 0.50, cy - ch * 0.50, cw, ch), false, Color(col_top, alpha_base))


## Continuous rain amount target (0..1) for this climate and weather force.
## Drizzle climates (2) start early; plateau/monsoon/storm fronts only in heavy weather.
static func rain_target(cid: int, force: float) -> float:
	match cid:
		2:
			return smoothstep(0.30, 0.82, force)
		0, 4, 5:
			return smoothstep(0.58, 0.95, force)
	return 0.0


func _step_rain(dt: float) -> void:
	if title:
		return
	var sky := Game.PlanetSky.sample(Game.s)
	var target := rain_target(int(sky.get("id", 0)), float(sky.get("force", 0.0)))
	# Real-time easing (~7 s full fade) so a front never cuts in or out abruptly:
	# heavy rain thins to a drizzle, then the last drops stop.
	if _rain_amt < 0.0:
		_rain_amt = target # entering the scene mid-shower shows the current rain at once
		return
	var rate := 0.16 if target > _rain_amt else 0.13
	_rain_amt = move_toward(_rain_amt, target, dt * rate)


func _draw_camp_weather(sky: Dictionary, weather_lvl: int, anim_t: float, pad_y: float) -> void:
	var amt := maxf(_rain_amt, 0.0) if Game.settings.motion else rain_target(int(sky.get("id", 0)), float(sky.get("force", 0.0)))
	if weather_lvl <= 0 and amt < 0.01:
		return
	var cid := int(sky.get("id", 0))
	var wind := float(sky.get("wind", 0.35))
	var gust_x := wind * (24.0 + float(weather_lvl) * 18.0)
	var is_rain := amt >= 0.01 and cid in [0, 2, 4, 5]

	# 1. Atmospheric overcast haze / wet pad sheen (fades with the rain amount)
	if is_rain:
		var haze_col := Color("4a6282") if cid != 5 else Color("4a3c74")
		draw_rect(Rect2(0.0, 0.0, 480.0, 270.0), Color(haze_col, 0.19 * amt))
		# Wet reflective sheen across steel landing pad girder deck
		draw_rect(Rect2(60.0, pad_y - 0.5, 360.0, 2.2), Color("b8e4ff", (0.14 + 0.06 * sin(anim_t * 3.0)) * amt))

		# Gravity-dominant rain: drops fall almost straight down and the wind
		# only tilts them a little. Streak direction == motion direction.
		var rain_col := Color("b8e6ff") if cid != 5 else Color("d8c4ff")
		if cid == 2:
			rain_col = Color("a6f2e8")
		var tilt := clampf(wind * 0.16, -0.17, 0.17) # dx/dy, at most ~10 degrees
		var drops_far := roundi(78.0 * amt)
		var drops_near := roundi(54.0 * amt)
		var heavy := smoothstep(0.35, 1.0, amt)
		var span_y := pad_y + 30.0
		for i in drops_far:
			var fi := float(i)
			var fall_spd := 230.0 + float((i * 17) % 55)
			var travel := fi * 29.0 + anim_t * fall_spd
			var py := fposmod(travel, span_y) - 14.0
			var px := fposmod(fi * 53.0 + travel * tilt, 510.0) - 15.0
			var ln := (6.0 + float(i % 4) * 1.6) * (0.65 + 0.35 * heavy)
			draw_line(Vector2(px, py), Vector2(px + ln * tilt, py + ln), Color(rain_col, 0.34 * (0.55 + 0.45 * amt)), 0.7, true)
		for i in drops_near:
			var fi := float(i)
			var fall_spd := 300.0 + float((i * 23) % 75)
			var travel := fi * 37.0 + anim_t * fall_spd + 11.0
			var py := fposmod(travel, span_y + 6.0) - 18.0
			var px := fposmod(fi * 67.0 + travel * tilt + 19.0, 520.0) - 20.0
			var ln := (9.0 + float(i % 5) * 2.0) * (0.6 + 0.4 * heavy)
			draw_line(Vector2(px, py), Vector2(px + ln * tilt, py + ln), Color(rain_col.lightened(0.28), 0.62 * (0.5 + 0.5 * amt)), 1.05, true)

		# Raindrop splash rings & micro-rebound droplets popping along the landing pad
		var splashes := roundi(26.0 * amt)
		for i in splashes:
			var fi := float(i)
			var u := fposmod(anim_t * (2.6 + float(i % 4) * 0.45) + fi * 0.17, 1.0)
			var sx := 32.0 + fposmod(fi * 41.0 + floorf(anim_t * 2.0 + fi) * 73.0, 416.0)
			var sy := pad_y + float((i % 3) - 1) * 1.2
			var rad := 1.4 + u * 5.2 * (0.6 + 0.4 * amt)
			var sa := (1.0 - u) * 0.72 * (0.5 + 0.5 * amt)
			draw_set_transform(Vector2(sx, sy), 0.0, Vector2(1.0, 0.34))
			draw_arc(Vector2.ZERO, rad, 0.0, TAU, 16, Color(rain_col.lightened(0.35), sa), 1.0, true)
			draw_set_transform_matrix(Transform2D.IDENTITY)
			if u < 0.55:
				var hop := sin((u / 0.55) * PI) * 4.2
				draw_circle(Vector2(sx - rad * 0.55, sy - hop), 0.75, Color(rain_col.lightened(0.45), sa))
				draw_circle(Vector2(sx + rad * 0.55, sy - hop * 0.85), 0.7, Color(rain_col.lightened(0.45), sa))

	# 2. Thunderstorms (Climate 5): periodic jagged lightning bolts & cloud-rim flash
	if cid == 5 and weather_lvl >= 2:
		var bolt_phase := fposmod(anim_t * 0.42, 1.0)
		if bolt_phase < 0.11:
			var flash := sin((bolt_phase / 0.11) * PI)
			draw_rect(Rect2(0.0, 0.0, 480.0, 270.0), Color("e6d4ff", flash * 0.24))
			var bx := 96.0 + fposmod(floorf(anim_t * 0.42) * 137.0, 290.0)
			var pts := PackedVector2Array([
				Vector2(bx, 6.0), Vector2(bx - 12.0, 42.0), Vector2(bx + 7.0, 74.0),
				Vector2(bx - 16.0, 118.0), Vector2(bx + 4.0, 152.0)
			])
			draw_polyline(pts, Color("c49eff", flash * 0.65), 3.6, true)
			draw_polyline(pts, Color("ffffff", flash * 0.96), 1.4, true)

	# 3. Sandstorms (Climate 1): sweeping ochre wind streaks & tumbling grit
	if cid == 1:
		draw_rect(Rect2(0.0, 0.0, 480.0, 270.0), Color("d99852", 0.12 * float(weather_lvl)))
		var dir := -1.0 if wind < 0.0 else 1.0
		var streaks := 24 if weather_lvl == 1 else 48
		for i in streaks:
			var fi := float(i)
			var spd := (140.0 + float((i * 19) % 90)) * dir
			var sx := fposmod(fi * 43.0 + anim_t * spd, 520.0) - 20.0
			var sy := fposmod(fi * 27.0 + sin(anim_t * 2.0 + fi) * 8.0, 240.0)
			var ln := 18.0 + float(i % 5) * 7.0
			draw_line(Vector2(sx, sy), Vector2(sx + ln * dir, sy + 2.8), Color("f5cb86", 0.26 + 0.18 * float(weather_lvl)), 1.0, true)

	# 4. Snow & Whiteout Blizzard (Climate 3)
	if cid == 3:
		draw_rect(Rect2(0.0, 0.0, 480.0, 270.0), Color("d4ecff", 0.08 * float(weather_lvl)))
		var flakes := 38 if weather_lvl == 1 else 78
		for i in flakes:
			var fi := float(i)
			var fx := fposmod(fi * 37.0 + anim_t * (gust_x * 1.15 + sin(anim_t * 1.8 + fi) * 14.0), 496.0) - 8.0
			var fy := fposmod(fi * 29.0 + anim_t * (28.0 + float((i * 11) % 34)), pad_y + 12.0) - 6.0
			var r := 0.9 if i % 3 else 1.65
			draw_circle(Vector2(fx, fy), r, Color("eef9ff", 0.58 + 0.28 * float(i % 2)))

	# 5. Tide Spray & Mist (Climate 4)
	if cid == 4:
		var mist := 22 if weather_lvl == 1 else 40
		for i in mist:
			var fi := float(i)
			var sx := fposmod(fi * 41.0 + anim_t * (55.0 + float(i % 4) * 16.0), 500.0) - 10.0
			var sy := 155.0 + fposmod(fi * 17.0 + sin(anim_t * 2.2 + fi) * 10.0, 72.0)
			draw_circle(Vector2(sx, sy), 1.3 + float(i % 3) * 0.5, Color("a8f4f2", 0.34 + 0.14 * float(weather_lvl)))

	# 6. Spore Miasma (Climate 6)
	if cid == 6:
		draw_rect(Rect2(0.0, 120.0, 480.0, 150.0), Color("4ea860", 0.10 * float(weather_lvl)))
		var spores := 28 if weather_lvl == 1 else 54
		for i in spores:
			var fi := float(i)
			var sx := fposmod(fi * 39.0 + anim_t * (12.0 + wind * 22.0) + sin(anim_t * 1.6 + fi) * 12.0, 490.0) - 5.0
			var sy := pad_y + 8.0 - fposmod(fi * 23.0 + anim_t * (16.0 + float(i % 5) * 4.0), 175.0)
			var pulse := 0.45 + 0.55 * sin(anim_t * 3.2 + fi * 1.4)
			var col := Color("9eff7a") if i % 2 == 0 else Color("68f2c2")
			_draw_soft_glow(Vector2(sx, sy), 4.5, col, 0.28 * pulse)
			draw_circle(Vector2(sx, sy), 1.15, Color(col.lightened(0.35), 0.78 * pulse))

	# 7. Volcanic Ash & Blazing Ember Rain (Climate 7)
	if cid == 7:
		draw_rect(Rect2(0.0, 0.0, 480.0, 270.0), Color("8a3420", 0.09 * float(weather_lvl)))
		var cnt := 30 if weather_lvl == 1 else 56
		for i in cnt:
			var fi := float(i)
			var ex := fposmod(fi * 43.0 + anim_t * (gust_x * 0.9 - 14.0), 500.0) - 10.0
			var ey := fposmod(fi * 29.0 + anim_t * (38.0 + float((i * 13) % 48)), pad_y + 10.0) - 8.0
			var ep := Vector2(ex, ey)
			if weather_lvl >= 2 and i % 2 == 0:
				var etex: Texture2D = EMBER_TEXS[2 if i % 4 == 0 else (0 if i % 6 == 2 else 3)]
				var esz := 7.0 + float(i % 3) * 2.2
				draw_texture_rect(etex, Rect2(ep - Vector2(esz * 0.5, esz * 0.5), Vector2(esz, esz)), false, Color("ffcf80", 0.92))
			else:
				var atex: Texture2D = EMBER_TEXS[1]
				var asz := 4.0 + float(i % 2) * 1.4
				draw_texture_rect(atex, Rect2(ep - Vector2(asz * 0.5, asz * 0.5), Vector2(asz, asz)), false, Color("b4a6a2", 0.52))


func _draw() -> void:
	if title:
		_draw_title()
		return
	var seed_id := scenery_seed()
	var biome: int = Game.s.biome
	# Always read surface state with Game.cave_seed() (NEVER ship_seed/scenery_seed),
	# otherwise story mode on District > 0 resets surf.player_x = 0.0 every single frame!
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	var sky := Game.PlanetSky.sample(Game.s)
	var force := float(sky.get("force", 0.0))
	var weather_lvl := 0 if force < 0.30 else (1 if force < 0.67 else 2)
	var anim_t := t if Game.settings.motion else 0.0
	dusk = clampf(float(sky.get("night", 0.0)) + float(sky.get("sunset", 0.0)) * 0.42 + float(sky.get("dawn", 0.0)) * 0.25, 0.0, 1.0)

	# 1. Orthographic steel girder landing pad tinted continuously by live PlanetSky day/night & weather!
	var sky_tint := _camp_sky_tint(biome, sky, weather_lvl)
	draw_texture_rect(CAMP_BG, Rect2(0.0, 0.0, 480.0, 270.0), false, sky_tint)
	# 2. Arcing Sun, Crescent Moon, Stars, Dawn/Sunset horizon glow, and drifting Cloud Banks
	_draw_camp_celestials(sky, biome, weather_lvl, anim_t)
	_draw_sky_clouds(sky, weather_lvl, anim_t)
	# 3. Ground apron, Starliner Diner, Training Dummies, Visitors, Chef, combat VFX, and footstep dust
	_draw_apron_ground(seed_id, biome)
	_draw_ship_and_pad(seed_id, biome)
	if camp_dummies != null:
		camp_dummies.draw_dummies(self, dusk, anim_t)
	_draw_visitors(surf, seed_id)
	_draw_player(surf, seed_id)
	if camp_dummies != null:
		camp_dummies.draw_vfx(self)
	_draw_dust(seed_id)
	_draw_ambient_motes()
	# 4. Foreground planetary Weather VFX (slanted rain + pad splashes, snow, sandstorm, lightning, spores, embers)
	_draw_camp_weather(sky, weather_lvl, anim_t, 216.0)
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
	var w1_u_leg := walk1_u * 2.0 if w1_going_right else (walk1_u - 0.5) * 2.0
	var w1_x := lerpf(192.0, 300.0, w1_u_leg) if w1_going_right else lerpf(300.0, 192.0, w1_u_leg)
	var w1_phase := fposmod(108.0 * w1_u_leg / VisitorLive2D.stride_px(31.0), 1.0)
	var jf_x := 412.0 + sin(anim_t * 0.65) * 14.0
	for sh in [
		[w1_x, 8.5, Color("0a0e1b99")],
		[364.0, 8.5, Color("0a0e1b99")],
		[jf_x, 7.5, Color("0a0e1b78")],
		[226.0, 8.5, Color("0a0e1b99")],
	]:
		draw_set_transform(Vector2(float(sh[0]), pad_y + 0.3), 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, float(sh[1]), Color("070c186e"), true, -1, true)
		draw_circle(Vector2.ZERO, float(sh[1]) * 0.64, sh[2], true, -1, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	VisitorLive2D.draw_visitor(self, "caravan_trader", Vector2(w1_x, pad_y + 0.4), 31.0, 1 if w1_going_right else -1, "walk", anim_t, 0.4, 0.0, night_f * 0.5, Color.WHITE, Game.settings.motion, w1_phase)
	VisitorLive2D.draw_visitor(self, "quest_critic", Vector2(364.0, pad_y + 0.4), 30.0, -1, "talk", anim_t, 1.2, -0.4, night_f * 0.5, Color.WHITE, Game.settings.motion)
	VisitorLive2D.draw_visitor(self, "caravan_jelly", Vector2(jf_x, pad_y + 0.4), 30.0, -1 if cos(anim_t * 0.65) < 0.0 else 1, "greet", anim_t, 2.1, -0.2, night_f * 0.4, Color.WHITE, Game.settings.motion)
	VisitorLive2D.draw_visitor(self, "quest_scholar", Vector2(226.0, pad_y + 0.4), 29.0, 1, "idle", anim_t, 3.0, 0.5, night_f * 0.5, Color.WHITE, Game.settings.motion)
	# Live2D Chef bustling cheerfully between the diner window and greeting guests (exact 1:1 stride lock!)
	var chef_cycle := fposmod(anim_t, 12.0)
	var chef_x := 318.0
	var chef_act := "wave"
	var chef_face := 1
	var chef_phase := -1.0
	var chef_stride := Cast.Robot.WALK_CYCLE_PX * 1.12
	if chef_cycle < 3.5:
		var u := chef_cycle / 3.5
		chef_x = lerpf(288.0, 336.0, u)
		chef_act = "walk"
		chef_face = 1
		chef_phase = fposmod(48.0 * u / chef_stride, 1.0)
	elif chef_cycle < 6.0:
		chef_x = 336.0
		chef_act = "wave"
		chef_face = 1
	elif chef_cycle < 9.5:
		var u := (chef_cycle - 6.0) / 3.5
		chef_x = lerpf(336.0, 288.0, u)
		chef_act = "walk"
		chef_face = -1
		chef_phase = fposmod(48.0 * u / chef_stride, 1.0)
	else:
		chef_x = 288.0
		chef_act = "stand"
		chef_face = 1
	draw_set_transform(Vector2(chef_x, pad_y + 0.3), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 8.6, Color("070c1878"), true, -1, true)
	draw_circle(Vector2.ZERO, 5.4, Color("040710aa"), true, -1, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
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
	# Warm golden under-ship ambiance pooling gently onto the girder deck with calm idle breathing
	var idle_breath := (0.92 + 0.08 * sin(t * 1.55)) if Game.settings.motion else 1.0
	_draw_soft_glow(Vector2(ship_sx, 204.0), 54.0 * idle_breath, Color("ffbe68"), (0.18 + 0.28 * dusk) * idle_breath)
	# Formal riveted brass landing-pad corner beacon lanterns grounded squarely on the girder corners (x=72, x=408).
	var b_h := 20.0
	var b_w := b_h * (float(APRON_BEACON.get_width()) / maxf(1.0, float(APRON_BEACON.get_height())))
	for side in [-1, 1]:
		var px := _sx(float(side) * SurfaceWorld.APRON_LIMIT)
		var py := _gy(float(side) * SurfaceWorld.APRON_LIMIT, seed_id)
		var pulse := 0.65 + 0.30 * sin(t * 2.8 + float(side))
		draw_set_transform(Vector2(px, py + 0.4), 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, 6.2, Color("070c1878"), true, -1, true)
		draw_circle(Vector2.ZERO, 4.0, Color("04071099"), true, -1, true)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_texture_rect(APRON_BEACON, Rect2(px - b_w * 0.5, py - b_h + 0.5, b_w, b_h), false)
		var globe := Vector2(px, py - b_h * (1.0 - 0.344) + 0.5)
		_draw_soft_glow(globe, 12.5, Color("ffe39e").lerp(Color("7cf2e2"), 0.42), pulse * (0.34 + 0.36 * dusk))
		_draw_soft_glow(globe, 5.2, Color("fff8de"), pulse * (0.42 + 0.26 * dusk))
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
	var visitors: Array = visitors_mgr.get("visitors", []).duplicate()
	# Render departing ("leaving") visitors cleanly behind the standing queue, then left-to-right by X
	visitors.sort_custom(func(a, b):
		var la := 0 if str(a.get("state", "")) == "leaving" else 1
		var lb := 0 if str(b.get("state", "")) == "leaving" else 1
		if la != lb:
			return la < lb
		return float(a.get("x", 0.0)) < float(b.get("x", 0.0))
	)
	var v_stride := VisitorLive2D.stride_px(34.5)
	for v in visitors:
		var vx := _sx(float(v.x))
		if vx < -48.0 or vx > 528.0:
			continue
		var vy := _gy(float(v.x), seed_id)
		var action := SurfaceWorld.visitor_action(v, talking_uid)
		var look_x := clampf((player_x - float(v.x)) / 7.5, -1.0, 1.0)
		var facing := int(v.facing)
		var v_phase := fposmod(float(v.get("walk_dist", 0.0)) * TILE_PX / v_stride, 1.0)
		# Soft grounded oval contact shadow directly under planted boots (zero hover, zero blocky bar!)
		draw_set_transform(Vector2(vx, vy + 0.5), 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, 9.5, Color("070c1878"), true, -1, true)
		draw_circle(Vector2.ZERO, 6.0, Color("04071099"), true, -1, true)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		VisitorLive2D.draw_visitor(
			self, str(v.id), Vector2(vx, vy + 0.5), 34.5,
			facing, action, t, float(v.phase), look_x, dusk, Color.WHITE, Game.settings.motion, v_phase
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
	var aim_rad := 0.0
	var swing_u := -1.0
	if camp_dummies != null:
		var ov: Dictionary = camp_dummies.chef_pose_override()
		var face_locked := bool(ov.get("face_locked", false))
		if face_locked:
			facing = int(ov.get("facing", facing))
		if bool(ov.get("active", false)):
			tool = str(ov.get("weapon", "blade"))
			aim_rad = float(ov.get("aim", 0.0))
			swing_u = float(ov.get("swing", -1.0))
			if str(ov.get("action", "")) == "shoot":
				pose = "shoot"
			elif face_locked:
				pose = "aim"
			elif pose == "idle":
				pose = "aim"
	# Pass world position directly to Cast.Robot.draw (Robot.draw sets its own canvas matrix!)
	if tool != "none":
		Cast.Robot.draw(self, Vector2(px, py - jump_y), t, facing, pose, tool, CHEF_SCALE, aim_rad, Cast.Robot.current_look(self), swing_u, clip_phase)
	else:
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
	draw_set_transform(p + Vector2(0.0, 0.4), 0.0, Vector2(1.0, 0.22))
	draw_circle(Vector2.ZERO, 17.5, Color("070c1878"), true, -1, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var v_back := _load_optional_tex(VITRINE_BACK_PATH)
	var v_glass := _load_optional_tex(VITRINE_GLASS_PATH)
	if v_back != null and v_glass != null:
		var vh := 38.0
		var vw := minf(36.0, vh * (float(v_back.get_width()) / maxf(1.0, float(v_back.get_height()))))
		var vrect := Rect2(p.x - vw * 0.5, p.y - vh + 0.5, vw, vh)
		draw_texture_rect(v_back, vrect, false)
		_draw_soft_glow(p - Vector2(0.0, vh * 0.54), 15.0, Color("ffd994"), 0.22 + 0.14 * dusk)
		draw_texture_rect(texture, Rect2(p - Vector2(10.5, vh * 0.54 + 10.5), Vector2(21.0, 21.0)), false)
		draw_texture_rect(v_glass, vrect, false)
		return
	# Dark-outlined riveted gunmetal pedestal & warm brass vitrine frame
	draw_rect(Rect2(p - Vector2(16, 4), Vector2(32, 4)), Color("1d171c"))
	draw_rect(Rect2(p - Vector2(15, 3), Vector2(30, 2)), Color("4a4a52"))
	draw_rect(Rect2(p - Vector2(14, 36), Vector2(28, 32)), Color("231918"))
	draw_rect(Rect2(p - Vector2(13, 35), Vector2(26, 30)), Color("8f5b33"))
	draw_rect(Rect2(p - Vector2(12, 33), Vector2(24, 25)), Color("1c3442"))
	_draw_soft_glow(p - Vector2(0, 20), 15.0, Color("ffd994"), 0.22 + 0.14 * dusk)
	draw_texture_rect(texture, Rect2(p - Vector2(11, 31), Vector2(22, 22)), false)
	draw_line(p - Vector2(11, 23), p - Vector2(3, 31), Color("d4fffa66"), 1.2, true)
	draw_line(p - Vector2(11, 27), p - Vector2(7, 31), Color("ffffff44"), 0.8, true)
	# Molded brass cap, bottom trim, and recessed copper rivets
	draw_rect(Rect2(p - Vector2(15, 37), Vector2(30, 3)), Color("231918"))
	draw_rect(Rect2(p - Vector2(14, 36), Vector2(28, 1.5)), Color("e6ae63"))
	draw_rect(Rect2(p - Vector2(13, 8), Vector2(26, 2.5)), Color("c07c43"))
	for rx in [-11.0, 0.0, 11.0]:
		draw_circle(p + Vector2(rx, -6.7), 0.7, Color("f6d496"))
	draw_rect(Rect2(p - Vector2(6, 3), Vector2(12, 1.2)), Color("7ee8dc"))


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
