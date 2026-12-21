extends Node2D
## Planetary surface renderer: preserves the title showcase while powering the
## free-roam planetary surface with diverse landforms, vegetation, residents,
## roaming creatures, finite-stock surface merchants, and the HD ATV.
signal instruments(alpha: float)

const Mooring = preload("res://game/art/mooring.gd")
const Vista = preload("res://game/art/vista.gd")
const Cast = preload("res://game/art/cast.gd")
const Hulls = preload("res://game/art/hulls.gd")
const Interior = preload("res://game/food/interior.gd")
const ShopArt = preload("res://game/art/shop_art.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const UI = preload("res://game/ui/ui.gd")
const CRISP_SHADER = preload("res://game/art/pixel_crisp.gdshader")
const ATV_INTACT := preload("res://game/art/surface/atv_intact.png")
const ATV_BROKEN := preload("res://game/art/surface/atv_broken.png")
const FLORA_TEX := {
	"tree": [
		preload("res://game/art/surface/tree_intact.png"),
		preload("res://game/art/surface/tree_broken.png"),
		42.0, 18.0
	],
	"giant_shroom": [
		preload("res://game/art/surface/shroom_intact.png"),
		preload("res://game/art/surface/shroom_broken.png"),
		36.0, 16.0
	],
	"cactus": [
		preload("res://game/art/surface/cactus_intact.png"),
		preload("res://game/art/surface/cactus_broken.png"),
		32.0, 16.0
	],
	"crystal_spire": [
		preload("res://game/art/surface/crystal_intact.png"),
		preload("res://game/art/surface/crystal_broken.png"),
		34.0, 16.0
	]
}
const TILE_PX := 16.0
const HOP := Mooring.DURATION

var t := 0.0
var title := false
var dusk := 0.0
var camera := 0.0
var cam_x := 0.0
var moving := false
var move_dir := 0
var nearby: Dictionary = {}
var transit: Mooring
var pending_direction := 0
var worker_site := 0
var worker_field := 0
var homebound := false
var cabin: Interior
var _shop_art := ShopArt.new()
var _hurt_flash := 0.0
var _flora_fx: Dictionary = {}
var _falling: Array[Dictionary] = []
var _particles: Array[Dictionary] = []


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
	cam_x = float(surf.player_x)
	camera = cam_x * TILE_PX
	worker_site = Game.s.site_x
	worker_field = Game.cave_seed()
	dusk = _target_dusk(surf)


func _target_dusk(surf: Dictionary) -> float:
	if Game.s.evening:
		return 1.0
	var mins := float(surf.get("minutes", SurfaceWorld.DAWN_MINUTES))
	return clampf((mins - 960.0) / 180.0, 0.0, 1.0)


func flash_hit() -> void:
	_hurt_flash = 0.42


func trigger_flora_hit(prop: Dictionary, dir: float, broken: bool) -> void:
	var fid := str(prop.get("id", ""))
	var kind := str(prop.get("kind", "tree"))
	var wx := float(prop.get("x", 0.0))
	var sc := float(prop.get("scale", 1.0))
	var d := 1.0 if dir >= 0.0 else -1.0
	if not fid.is_empty():
		_flora_fx[fid] = {"shake": 0.30, "flash": 0.22, "dir": d}
	if broken:
		_falling.append({
			"x": wx, "kind": kind, "scale": sc, "tint": int(prop.get("tint", 0)),
			"dir": d, "t": 0.0, "dur": 0.68
		})
	var palette: Array = [Color("5ea35c"), Color("88c96e"), Color("8c593b"), Color("ffd470")]
	match kind:
		"giant_shroom":
			palette = [Color("37c7a5"), Color("7ce8d0"), Color("ffe58f"), Color("dcd0b4")]
		"cactus":
			palette = [Color("4ea374"), Color("7fd68d"), Color("ff935c"), Color("a84d3a")]
		"crystal_spire":
			palette = [Color("66d4ff"), Color("b8f4ff"), Color("567dff"), Color("d4eeff")]
	var count := 16 if broken else 8
	for i in count:
		var ang := -PI * 0.5 + (float(i) / float(count) - 0.5) * 2.2 + d * 0.35
		var spd := (28.0 + float((i * 19) % 34)) * (1.25 if broken else 0.85)
		_particles.append({
			"wx": wx + (float((i * 7) % 11) - 5.0) * 0.06,
			"oy": -10.0 - float((i * 13) % 22) * sc,
			"vx": cos(ang) * spd * 0.07,
			"vy": sin(ang) * spd,
			"size": 1.6 + float(i % 3) * 0.7,
			"col": palette[i % palette.size()],
			"t": 0.0, "life": 0.52 + float(i % 4) * 0.14
		})


func _step_flora_fx(dt: float) -> void:
	var done_fx: Array = []
	for fid in _flora_fx:
		var fx: Dictionary = _flora_fx[fid]
		fx.shake = maxf(0.0, float(fx.shake) - dt)
		fx.flash = maxf(0.0, float(fx.flash) - dt)
		if float(fx.shake) <= 0.0 and float(fx.flash) <= 0.0:
			done_fx.append(fid)
	for fid in done_fx:
		_flora_fx.erase(fid)
	var i := _falling.size() - 1
	while i >= 0:
		var f: Dictionary = _falling[i]
		f.t = float(f.t) + dt
		if float(f.t) >= float(f.dur):
			_falling.remove_at(i)
		i -= 1
	i = _particles.size() - 1
	while i >= 0:
		var p: Dictionary = _particles[i]
		p.t = float(p.t) + dt
		if float(p.t) >= float(p.life):
			_particles.remove_at(i)
		else:
			p.wx = float(p.wx) + float(p.vx) * dt
			p.vy = float(p.vy) + 125.0 * dt
			p.oy = minf(1.0, float(p.oy) + float(p.vy) * dt)
		i -= 1


func _process(dt: float) -> void:
	_step_flora_fx(dt)
	if not Game.settings.motion:
		if transit:
			_settle()
		if not title:
			var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
			cam_x = float(surf.player_x)
			camera = cam_x * TILE_PX
			dusk = _target_dusk(surf)
		queue_redraw()
		return
	t += dt
	if _hurt_flash > 0.0:
		_hurt_flash = maxf(0.0, _hurt_flash - dt)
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
		var target_x := float(surf.player_x)
		cam_x = lerpf(cam_x, target_x, clampf(dt * 9.5, 0.0, 1.0))
		camera = cam_x * TILE_PX
		dusk = lerpf(dusk, _target_dusk(surf), clampf(dt * 4.0, 0.0, 1.0))
	queue_redraw()


func _settle() -> void:
	transit = null
	pending_direction = 0
	var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
	cam_x = float(surf.player_x)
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
	var lim := SurfaceWorld.limit(Game.s)
	surf.player_x = clampf(float(x), -lim, lim)
	Game.s.site_x = clampi(x, -int(lim), int(lim))
	cam_x = float(surf.player_x)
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


func _draw() -> void:
	if title:
		_draw_title()
		return
	var seed_id := scenery_seed()
	var biome: int = Game.s.biome
	var surf := SurfaceWorld.ensure(Game.s, seed_id)
	var rover := SurfaceWorld.ensure_rover(Game.s)
	var lim := SurfaceWorld.limit(Game.s)
	var layout := SurfaceWorld.build_layout(seed_id, lim)

	Vista.land(self, t, biome, camera, dusk, seed_id)
	_draw_landform_contours(seed_id, biome)
	_draw_flora_layer(layout.flora, surf, seed_id, false)
	_draw_falling_flora(seed_id)
	_draw_ship_apron(seed_id, biome)
	_draw_surface_merchants(surf.shops, seed_id)
	_draw_hazards(layout.hazards, seed_id)
	_draw_residents(layout.residents, seed_id)
	_draw_wildlife(layout.wildlife, surf, seed_id)
	_draw_rover(rover, surf, seed_id)
	_draw_player(surf, rover, seed_id)
	_draw_flora_layer(layout.flora, surf, seed_id, true)
	_draw_flora_particles(seed_id)
	_draw_world_cue(surf, seed_id)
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


func _draw_landform_contours(seed_id: int, biome: int) -> void:
	var pts := PackedVector2Array()
	var top_pts := PackedVector2Array()
	var step := 10
	for sx in range(0, 481 + step, step):
		var wx := cam_x + (float(sx) - 240.0) / TILE_PX
		var gy := _gy(wx, seed_id)
		top_pts.append(Vector2(sx, gy))
		pts.append(Vector2(sx, gy))
	pts.append(Vector2(490, 272))
	pts.append(Vector2(-10, 272))
	var base_soil: Color = [Color("3a2634"), Color("1e353d"), Color("282f4c")][posmod(biome, 3)]
	var deep_soil: Color = base_soil.darkened(0.32)
	draw_colored_polygon(pts, Color(base_soil, 0.92))
	# Strata bands beneath the contoured surface
	var lower := PackedVector2Array()
	for p in top_pts:
		lower.append(Vector2(p.x, p.y + 11.0))
	lower.append(Vector2(490, 272))
	lower.append(Vector2(-10, 272))
	draw_colored_polygon(lower, Color(deep_soil, 0.85))
	# Zone-specific turf / mineral crust segments along the top ridge
	for i in range(top_pts.size() - 1):
		var a := top_pts[i]
		var b := top_pts[i + 1]
		var wx := cam_x + ((a.x + b.x) * 0.5 - 240.0) / TILE_PX
		var z := SurfaceWorld.zone_at(wx)
		var rim_col := Color("b8986c")
		match z.id:
			"crystal": rim_col = Color("64a8d9")
			"oasis": rim_col = Color("43b889")
			"apron": rim_col = Color("7b8699")
			"canyon": rim_col = Color("d87447")
			"outpost": rim_col = Color("c99e63")
		if dusk > 0.1:
			rim_col = rim_col.lerp(rim_col.darkened(0.36), dusk)
		draw_line(a, b, rim_col, 3.0)
		draw_line(a + Vector2(0, 2.5), b + Vector2(0, 2.5), rim_col.darkened(0.45), 1.6)
		# Spore pools in oasis depressions
		if z.id == "oasis" and a.y > 209.5:
			draw_line(Vector2(a.x, a.y + 1.0), Vector2(b.x, b.y + 1.0), Color("6bf0d4aa"), 2.0)


func _draw_ship_apron(seed_id: int, biome: int) -> void:
	var ship_sx := _sx(0.0)
	if ship_sx < -220.0 or ship_sx > 700.0:
		return
	var base := Vector2(ship_sx, 206.0)
	# Landing pad apron markers at -12 and +12 (restaurant opening zone boundary)
	for side in [-1, 1]:
		var px := _sx(float(side) * SurfaceWorld.SHIP_OPEN_DIST)
		if px > -12.0 and px < 492.0:
			var py := _gy(float(side) * SurfaceWorld.SHIP_OPEN_DIST, seed_id)
			draw_rect(Rect2(px - 2, py - 11, 4, 11), Color("364257"))
			draw_rect(Rect2(px - 1, py - 10, 2, 9), Color("70839b"))
			var pulse := 0.55 + 0.45 * sin(t * 3.5 + side)
			draw_circle(Vector2(px, py - 12), 2.0, Color(Color("7cf2e2"), pulse))
	var style := Hulls.selected()
	var seats: int = Interior.BASE_SEATS[style] + int(Game.s.shop.seats)
	var hangar: int = maxi(1 if style == 4 else 0, Game.s.shop.hangar)
	Vista.lander(self, base, t, 1, hangar, Game.s.shop.stove, 1.0, 0.0, false, biome, seats, false)
	if not Game.s.get("exhibit", "").is_empty():
		_showcase(Game.s.exhibit, Vector2(ship_sx - 148.0, 206.0))
	if Game.s.market:
		Cast.guest(self, Vector2(ship_sx + 74.0, 206.0), t + 1.7, "merchant", -1)
	elif Game.s.evening:
		Cast.guest(self, Vector2(ship_sx + 102.0, 206.0), t + 2.0, "mole", -1)


func _draw_surface_merchants(shops: Array, seed_id: int) -> void:
	for st in shops:
		var mx := _sx(float(st.x))
		if mx < -80.0 or mx > 560.0:
			continue
		var my := _gy(float(st.x), seed_id)
		var sk := 4 if int(st.kind) == 10 else 6
		var hue: Color = ShopArt.PAINT[sk]
		for k in 5:
			draw_circle(Vector2(mx, my - 22.0), 34.0 - k * 5.0, Color(hue, 0.045))
		_shop_art.draw(self, Vector2(mx, my + 2.0), sk, t if Game.settings.motion else 0.0, 0.36)
		# Floating merchant badge
		var bob := sin(t * 2.5 + float(st.x)) * 1.4 if Game.settings.motion else 0.0
		var badge := Vector2(mx, my - 56.0 + bob)
		draw_circle(badge, 5.5, Color("141d2ee8"))
		draw_circle(badge, 3.8, Color("ffd488") if sk == 4 else Color("c998ff"))


func _draw_residents(residents: Array, seed_id: int) -> void:
	for npc in residents:
		var nx := _sx(float(npc.x))
		if nx < -40.0 or nx > 520.0:
			continue
		var ny := _gy(float(npc.x), seed_id)
		draw_rect(Rect2(nx - 7, ny - 1, 14, 2), Color("11152499"))
		Cast.guest(self, Vector2(nx, ny), t + float(npc.x) * 0.1, str(npc.kind), int(npc.facing), "idle", 0.98)
		# Friendly conversation dot bubble above resident
		var bob := sin(t * 2.2 + float(npc.x)) * 1.2 if Game.settings.motion else 0.0
		var bx := nx
		var by := ny - 28.0 + bob
		draw_rect(Rect2(bx - 6, by - 4, 12, 7), Color("102236dd"))
		draw_rect(Rect2(bx - 6, by - 4, 12, 7), Color("8ae8dfaa"), false, 0.9)
		for d in 3:
			draw_rect(Rect2(bx - 3 + d * 3, by - 1, 1.5, 1.5), Color("ffd488"))


func _draw_hazards(hazards: Array, seed_id: int) -> void:
	for hz in hazards:
		var hx := _sx(float(hz.x))
		if hx < -30.0 or hx > 510.0:
			continue
		var hy := _gy(float(hz.x), seed_id)
		var col := Color("765249")
		var tip := Color("f08a65")
		if str(hz.zone) == "crystal":
			col = Color("435e8f")
			tip = Color("7ce8ff")
		elif str(hz.zone) == "oasis":
			col = Color("4d5f58")
			tip = Color("9be87a")
		# Jagged rock / crystal hazard spikes
		draw_colored_polygon(PackedVector2Array([
			Vector2(hx - 10, hy + 2), Vector2(hx - 6, hy - 9), Vector2(hx - 1, hy - 4),
			Vector2(hx + 3, hy - 12), Vector2(hx + 10, hy + 2)
		]), col.darkened(0.3))
		draw_colored_polygon(PackedVector2Array([
			Vector2(hx - 8, hy + 1), Vector2(hx - 5, hy - 8), Vector2(hx, hy - 3),
			Vector2(hx + 3, hy - 10), Vector2(hx + 8, hy + 1)
		]), col)
		draw_line(Vector2(hx + 3, hy - 10), Vector2(hx + 1, hy - 2), tip, 1.2)


func _draw_wildlife(wildlife: Array, surf: Dictionary, seed_id: int) -> void:
	for w in wildlife:
		var wx := SurfaceWorld.creature_x(w, t)
		var sx := _sx(wx)
		if sx < -30.0 or sx > 510.0:
			continue
		var sy := _gy(wx, seed_id)
		var dir := SurfaceWorld.creature_dir(w, t)
		var hop := absf(sin(t * 5.2 + float(w.phase))) * (3.5 if str(w.kind) == "frog" else 1.2)
		draw_rect(Rect2(sx - 6, sy - 1, 12, 2), Color("0d122088"))
		var p := Vector2(sx, sy - hop)
		match str(w.kind):
			"frog":
				draw_circle(p + Vector2(0, -4), 4.5, Color("3bc99c"))
				draw_circle(p + Vector2(dir * 2.5, -7), 2.0, Color("ffe27a"))
				draw_rect(Rect2(p.x + dir * 2.5, p.y - 7.5, 1, 1), Color("161c2a"))
			"deer":
				draw_rect(Rect2(p.x - 5, p.y - 10, 10, 6), Color("c4966e"))
				draw_rect(Rect2(p.x - 4, p.y - 4, 2, 4), Color("8c6244"))
				draw_rect(Rect2(p.x + 2, p.y - 4, 2, 4), Color("8c6244"))
				draw_circle(p + Vector2(dir * 5.5, -12), 3.0, Color("d8ab82"))
				draw_line(p + Vector2(dir * 5.5, -15), p + Vector2(dir * 8.0, -19), Color("79e2c7"), 1.2)
				draw_line(p + Vector2(dir * 5.0, -15), p + Vector2(dir * 3.5, -18.5), Color("79e2c7"), 1.2)
			"bird":
				var fly := sin(t * 6.5 + float(w.phase)) * 4.0
				var bp := Vector2(sx, sy - 16.0 + fly)
				draw_circle(bp, 3.2, Color("74d4ff"))
				draw_line(bp, bp + Vector2(-dir * 5.0, -2.5 * sin(t * 14.0)), Color("c9f6ff"), 1.6)
				draw_rect(Rect2(bp.x + dir * 2.5, bp.y - 1, 2.2, 1.2), Color("ffd46b"))
			"crab":
				draw_circle(p + Vector2(0, -5), 5.8, Color("d85a3a"))
				draw_circle(p + Vector2(0, -6.5), 4.2, Color("f07c4e"))
				draw_circle(p + Vector2(dir * 6.5, -7.5), 2.5, Color("e84a36"))
				draw_circle(p + Vector2(-dir * 5.5, -6.5), 2.0, Color("e84a36"))
				draw_rect(Rect2(p.x + dir * 2, p.y - 8, 1.5, 1.5), Color("fff09e"))
			"lizard":
				draw_rect(Rect2(p.x - 6, p.y - 5, 12, 4), Color("c97b3e"))
				draw_line(p + Vector2(-dir * 6, -3), p + Vector2(-dir * 11, -5 + sin(t * 8.0) * 1.5), Color("a65929"), 1.6)
				draw_circle(p + Vector2(dir * 6, -5.5), 2.5, Color("e0934f"))
				draw_rect(Rect2(p.x + dir * 6.5, p.y - 6.5, 1.2, 1.2), Color("ff5c4a"))
			"beetle":
				draw_circle(p + Vector2(0, -5), 5.2, Color("4d5ec2"))
				draw_circle(p + Vector2(0, -6.2), 3.6, Color("6ec2ff"))
				draw_line(p + Vector2(dir * 4, -7), p + Vector2(dir * 8, -11), Color("b8f0ff"), 1.5)
		if not w.hostile and not surf.foraged.has(w.id):
			var sp_a := 0.45 + 0.45 * sin(t * 4.5 + float(w.phase))
			draw_circle(p + Vector2(0, -14), 1.6, Color(Color("9effdc"), sp_a))


func _draw_stylized_flora(prop: Dictionary, surf: Dictionary, fx: float, fy: float, sc: float, sway: float) -> void:
	var kind := str(prop.kind)
	var entry: Array = FLORA_TEX[kind]
	var fid := str(prop.get("id", ""))
	var broken := bool(surf.get("chopped", {}).get(fid, false))
	var tex: Texture2D = entry[1] if broken else entry[0]
	var base_h := float(entry[3] if broken else entry[2]) * sc
	var w := base_h * float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
	var flip_x := -1.0 if (int(prop.get("tint", 0)) % 2 == 1) else 1.0
	var fx_state: Dictionary = _flora_fx.get(fid, {})
	var shake := float(fx_state.get("shake", 0.0))
	var flash := float(fx_state.get("flash", 0.0))
	var ox := sin(shake * 56.0) * shake * 7.5 if shake > 0.0 else 0.0
	var rot := 0.0
	if not broken:
		rot = clampf(sway * 0.014, -0.05, 0.05) + ox * 0.03
	# Subtle ground contact shadow
	draw_rect(Rect2(fx - w * 0.34, fy - 0.5, w * 0.68, 2.4), Color("0a0f1c88"))
	var tint := Color.WHITE
	if int(prop.get("tint", 0)) == 2 and not broken:
		tint = Color("f0f6ec") if kind == "tree" else Color("e8f4ff")
	if dusk > 0.05:
		tint = tint.lerp(tint.darkened(0.22), dusk * 0.65)
	if flash > 0.0:
		tint = tint.lerp(Color(1.45, 1.38, 1.15, 1.0), clampf(flash * 4.5, 0.0, 1.0))
	draw_set_transform(Vector2(fx + ox, fy + 2.5), rot, Vector2(flip_x, 1.0))
	draw_texture_rect(tex, Rect2(-w * 0.5, -base_h, w, base_h), false, tint)
	draw_set_transform(Vector2.ZERO)
	# Small damage indicator bar when partially chopped (e.g. 1/2 hits)
	if not broken:
		var hits := int(surf.get("flora_hits", {}).get(fid, 0))
		if hits > 0:
			var max_hp := maxi(1, int(SurfaceWorld.flora_info(kind).get("hp", 2)))
			var ratio := clampf(1.0 - float(hits) / float(max_hp), 0.0, 1.0)
			draw_rect(Rect2(fx - 9.0, fy - base_h - 4.0, 18.0, 2.6), Color("101724dd"))
			draw_rect(Rect2(fx - 8.2, fy - base_h - 3.3, 16.4 * ratio, 1.2), Color("ffd470"))


func _draw_falling_flora(seed_id: int) -> void:
	for f in _falling:
		var kind := str(f.kind)
		if not FLORA_TEX.has(kind):
			continue
		var entry: Array = FLORA_TEX[kind]
		var tex: Texture2D = entry[0]
		var sc := float(f.scale)
		var base_h := float(entry[2]) * sc
		var w := base_h * float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
		var fx := _sx(float(f.x))
		if fx < -70.0 or fx > 550.0:
			continue
		var fy := _gy(float(f.x), seed_id) + 1.5
		var u := clampf(float(f.t) / maxf(0.01, float(f.dur)), 0.0, 1.0)
		var rot := float(f.dir) * (u * u) * 1.48
		var alpha := clampf(1.0 - maxf(0.0, (u - 0.55) / 0.45), 0.0, 1.0)
		var flip_x := -1.0 if (int(f.tint) % 2 == 1) else 1.0
		draw_set_transform(Vector2(fx, fy - 4.0), rot, Vector2(flip_x, 1.0))
		draw_texture_rect(tex, Rect2(-w * 0.5, -base_h, w, base_h), false, Color(1.0, 1.0, 1.0, alpha))
		draw_set_transform(Vector2.ZERO)


func _draw_flora_particles(seed_id: int) -> void:
	for p in _particles:
		var sx := _sx(float(p.wx))
		if sx < -20.0 or sx > 500.0:
			continue
		var sy := _gy(float(p.wx), seed_id) + float(p.oy)
		var a := clampf(1.0 - float(p.t) / maxf(0.01, float(p.life)), 0.0, 1.0)
		var col: Color = p.col
		var sz := float(p.size)
		draw_rect(Rect2(sx - sz * 0.5, sy - sz * 0.5, sz, sz), Color(col, a))


func _draw_flora_layer(flora: Array, surf: Dictionary, seed_id: int, foreground: bool) -> void:
	for i in flora.size():
		var prop: Dictionary = flora[i]
		var kind := str(prop.kind)
		var is_low := kind in ["fern", "flower", "dry_grass", "spore_bulb", "mesa_bush"]
		var is_fg := is_low and (i % 3 == 0)
		if is_fg != foreground:
			continue
		var fx := _sx(float(prop.x))
		if fx < -56.0 or fx > 536.0:
			continue
		var fy := _gy(float(prop.x), seed_id) + (3.0 if foreground else -1.0)
		var sc := float(prop.scale)
		var sway := sin(t * 1.9 + float(prop.phase)) * 1.5 * sc if Game.settings.motion else 0.0
		var tint := int(prop.tint)
		if FLORA_TEX.has(kind):
			_draw_stylized_flora(prop, surf, fx, fy, sc, sway)
			continue
		match kind:
			"fern":
				var fcol: Color = [Color("2f9e73"), Color("42bd88"), Color("58c99f")][tint]
				for k in [-1, 0, 1]:
					draw_line(Vector2(fx, fy), Vector2(fx + k * 5.5 * sc + sway, fy - (8.0 - absi(k) * 2.0) * sc), fcol, 1.8)
			"spore_bulb":
				draw_line(Vector2(fx, fy), Vector2(fx + sway, fy - 11.0 * sc), Color("3c826b"), 1.5)
				var glow_a := 0.55 + 0.35 * sin(t * 3.0 + float(prop.phase))
				draw_circle(Vector2(fx + sway, fy - 12.0 * sc), 4.5 * sc, Color(Color("78ffe4"), glow_a * 0.32))
				draw_circle(Vector2(fx + sway, fy - 12.0 * sc), 2.4 * sc, Color("b8fff0"))
			"flower":
				var bl: Color = [Color("ff9e7d"), Color("ffe37a"), Color("a4e8ff")][tint]
				draw_line(Vector2(fx, fy), Vector2(fx + sway * 0.6, fy - 6.0 * sc), Color("3c8c64"), 1.2)
				draw_circle(Vector2(fx + sway * 0.6, fy - 6.5 * sc), 2.0, bl)
			"mesa_bush", "dry_grass":
				var col := Color("a87448") if kind == "dry_grass" else Color("6f8a52")
				for k in [-2, -1, 0, 1, 2]:
					draw_line(Vector2(fx + k * 1.4, fy), Vector2(fx + k * 3.0 + sway, fy - (5.5 + float(2 - absi(k))) * sc), col, 1.3)
			"vent":
				draw_colored_polygon(PackedVector2Array([
					Vector2(fx - 6, fy + 1), Vector2(fx - 3, fy - 11 * sc),
					Vector2(fx + 3, fy - 11 * sc), Vector2(fx + 6, fy + 1)
				]), Color("63433b"))
				var puff := fposmod(t * 0.8 + float(prop.phase), 1.0)
				draw_circle(Vector2(fx + sin(t * 2.0 + float(prop.phase)) * 2.0, fy - 12 * sc - puff * 12.0), 2.5 + puff * 3.0, Color(Color("ffe0cc"), (1.0 - puff) * 0.32))
			"rock_arch":
				draw_arc(Vector2(fx, fy + 2), 14.0 * sc, PI, TAU, 10, Color("8a4d3c"), 4.2 * sc)
				draw_arc(Vector2(fx, fy + 2), 14.0 * sc, PI + 0.15, TAU - 0.15, 10, Color("b86a4c"), 1.6 * sc)
			"crystal_shrub":
				var cr := Color("7be6ff")
				for k in [-1, 0, 1]:
					draw_line(Vector2(fx, fy), Vector2(fx + k * 4.5 * sc, fy - 9.0 * sc), Color("3c5b82"), 1.4)
					draw_circle(Vector2(fx + k * 4.5 * sc, fy - 9.5 * sc), 1.8, cr)
			"pillar":
				draw_rect(Rect2(fx - 4 * sc, fy - 22 * sc, 8 * sc, 23 * sc), Color("4f5973"))
				draw_rect(Rect2(fx - 5 * sc, fy - 23 * sc, 10 * sc, 3 * sc), Color("707d99"))
				draw_rect(Rect2(fx - 3 * sc, fy - 14 * sc, 6 * sc, 2 * sc), Color("78e8ffaa"))
			"reed":
				for k in [-1, 0, 1]:
					draw_line(Vector2(fx + k * 2.5, fy), Vector2(fx + k * 3.0 + sway * 1.4, fy - 15.0 * sc), Color("588f7a"), 1.3)
					draw_circle(Vector2(fx + k * 3.0 + sway * 1.4, fy - 15.5 * sc), 1.3, Color("ffe59c"))
			"lantern_post":
				draw_rect(Rect2(fx - 1, fy - 21 * sc, 2, 22 * sc), Color("5b3f36"))
				draw_rect(Rect2(fx - 1, fy - 21 * sc, 7 * sc, 1.5), Color("755143"))
				var lx := fx + 5.5 * sc + sway * 0.4
				var ly := fy - 17.0 * sc
				draw_circle(Vector2(lx, ly), 6.0, Color("ffbc5c33"))
				draw_rect(Rect2(lx - 1.5, ly - 2, 3, 4), Color("ffda7a"))
			"banner":
				draw_rect(Rect2(fx - 1, fy - 22 * sc, 2, 23 * sc), Color("61586c"))
				var flag_col: Color = [Color("e4694b"), Color("49b8a8"), Color("e8b252")][tint]
				draw_colored_polygon(PackedVector2Array([
					Vector2(fx + 1, fy - 21 * sc), Vector2(fx + 12 * sc + sway, fy - 18 * sc),
					Vector2(fx + 1, fy - 14 * sc)
				]), flag_col)
			"cairn":
				draw_circle(Vector2(fx, fy - 2), 4.0 * sc, Color("706978"))
				draw_circle(Vector2(fx, fy - 6 * sc), 2.8 * sc, Color("8a8292"))
				draw_circle(Vector2(fx, fy - 9 * sc), 1.8 * sc, Color("a8a0b0"))


func _draw_rover(rover: Dictionary, surf: Dictionary, seed_id: int) -> void:
	if not rover.get("owned", false):
		return
	var rx := _sx(float(rover.x))
	if rx < -80.0 or rx > 560.0:
		return
	var ry := _gy(float(rover.x), seed_id)
	var broken := bool(rover.get("broken", false))
	var mounted := bool(rover.get("mounted", false))
	var facing := int(surf.get("facing", 1))
	var bounce := (sin(t * 24.0) * 1.0) if (mounted and moving and Game.settings.motion) else 0.0
	var tex: Texture2D = ATV_BROKEN if broken else ATV_INTACT
	var w := 46.0
	var h := w * float(tex.get_height()) / maxf(1.0, float(tex.get_width()))
	# Ground shadow
	draw_rect(Rect2(rx - 20, ry - 1, 40, 3), Color("090d1aa8"))
	# Dusk headlight cone when intact & mounted
	if not broken and mounted and float(rover.fuel) > 0.0:
		var dir := float(facing)
		var lamp := Vector2(rx + dir * 20.0, ry - 10.0 + bounce)
		draw_colored_polygon(PackedVector2Array([
			lamp,
			lamp + Vector2(dir * 56.0, -10.0),
			lamp + Vector2(dir * 56.0, 12.0)
		]), Color(1.0, 0.93, 0.65, 0.14 + 0.12 * dusk))
	var flip_x := -1.0 if facing < 0 else 1.0
	draw_set_transform(Vector2(rx, ry + 1.5 + bounce), 0.0, Vector2(flip_x, 1.0))
	var tint := Color("ff9e94") if _hurt_flash > 0.0 else Color.WHITE
	draw_texture_rect(tex, Rect2(-w * 0.5, -h, w, h), false, tint)
	draw_set_transform(Vector2.ZERO)
	# Tire dust when moving
	if mounted and moving and not broken and Game.settings.motion:
		for i in 3:
			var u := fposmod(t * 3.0 + i * 0.33, 1.0)
			var dx := rx - float(facing) * (16.0 + u * 18.0)
			var dy := ry - 2.0 - u * 6.0
			draw_circle(Vector2(dx, dy), 2.0 + u * 2.5, Color(Color("d9c29e"), (1.0 - u) * 0.42))
	# Wrecked smoke & short-circuit sparks
	if broken:
		for i in 4:
			var u := fposmod(t * 0.65 + i * 0.25, 1.0)
			var sx := rx + (i - 1.5) * 4.5 + sin(t * 2.2 + i) * 3.0 * u
			var sy := ry - 14.0 - u * 24.0
			draw_circle(Vector2(sx, sy), 2.5 + u * 4.5, Color(Color("221c2c"), (1.0 - u) * 0.55))
		if fposmod(t * 2.6, 1.0) < 0.25:
			draw_circle(Vector2(rx + 4, ry - 12), 4.0, Color("7ef0ff77"))
			draw_rect(Rect2(rx + 3, ry - 13, 2, 2), Color("fff7b0"))


func _draw_player(surf: Dictionary, rover: Dictionary, seed_id: int) -> void:
	var px := _sx(float(surf.player_x))
	var py := _gy(float(surf.player_x), seed_id)
	var facing := int(surf.get("facing", 1))
	# Portable drill target reticle under player when daytime
	if not Game.s.evening:
		var pulse := 0.55 + 0.35 * sin(t * 4.0)
		draw_rect(Rect2(px - 8, py + 1, 16, 2), Color(Color("7cf2e2"), pulse * 0.72))
		draw_rect(Rect2(px - 1, py + 3, 2, 4), Color(Color("ffd488"), pulse * 0.85))
	if rover.get("owned", false) and rover.get("mounted", false) and not rover.get("broken", false):
		return
	draw_rect(Rect2(px - 8, py - 1, 16, 2), Color("161224aa"))
	var pose := "walk" if moving else "idle"
	var tool := "none" if Game.s.evening else "drill"
	Cast.chef(self, Vector2(px, py), t, facing, pose, tool)


func _draw_world_cue(_surf: Dictionary, _seed_id: int) -> void:
	# Rendered at native 1440x810 resolution on GroundHUD for crisp typography.
	pass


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
