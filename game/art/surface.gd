extends Node2D
## Planetary surface renderer: preserves the title showcase while rendering the
## Terraria-inspired planetary surface with blended biome contours, reflective
## oasis spore ponds, 28+ hand-painted flora/landmark/creature sprites, ambient
## biome particles, dynamic dusk lighting, finite-stock merchants, and HD ATV.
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

# Breakable tall biome flora: [intact_tex, broken_stump_tex, intact_h, broken_h]
const FLORA_TEX := {
	"tree": [
		preload("res://game/art/surface/tree_intact.png"),
		preload("res://game/art/surface/tree_broken.png"),
		45.0, 18.0
	],
	"wind_tree": [
		preload("res://game/art/surface/wind_tree_intact.png"),
		preload("res://game/art/surface/wind_tree_broken.png"),
		44.0, 17.0
	],
	"giant_shroom": [
		preload("res://game/art/surface/shroom_intact.png"),
		preload("res://game/art/surface/shroom_broken.png"),
		38.0, 16.0
	],
	"cactus": [
		preload("res://game/art/surface/cactus_intact.png"),
		preload("res://game/art/surface/cactus_broken.png"),
		34.0, 16.0
	],
	"crystal_spire": [
		preload("res://game/art/surface/crystal_intact.png"),
		preload("res://game/art/surface/crystal_broken.png"),
		36.0, 16.0
	]
}

# Hand-painted ecological props & landmarks: [tex, display_h, sway_factor, glow_kind]
const PROP_TEX := {
	"fern": [preload("res://game/art/surface/prop_fern.png"), 16.5, 1.0, ""],
	"spore_bulb": [preload("res://game/art/surface/prop_spore_bulb.png"), 21.5, 0.9, "spore"],
	"flower": [preload("res://game/art/surface/prop_flower.png"), 15.0, 0.85, ""],
	"moss_log": [preload("res://game/art/surface/prop_moss_log.png"), 19.0, 0.0, ""],
	"crystal_shrub": [preload("res://game/art/surface/prop_crystal_shrub.png"), 19.0, 0.25, "crystal"],
	"pillar": [preload("res://game/art/surface/prop_pillar.png"), 34.0, 0.0, "rune"],
	"crystal_arch": [preload("res://game/art/surface/prop_crystal_arch.png"), 44.0, 0.0, "crystal"],
	"mesa_bush": [preload("res://game/art/surface/prop_mesa_bush.png"), 16.5, 0.45, ""],
	"dry_grass": [preload("res://game/art/surface/prop_mesa_bush.png"), 13.5, 0.85, ""],
	"vent": [preload("res://game/art/surface/prop_vent.png"), 22.0, 0.0, "vent"],
	"rock_arch": [preload("res://game/art/surface/prop_rock_arch.png"), 46.0, 0.0, ""],
	"reed": [preload("res://game/art/surface/prop_reed.png"), 22.0, 1.25, ""],
	"lantern_post": [preload("res://game/art/surface/prop_lantern_post.png"), 36.0, 0.0, "lantern"],
	"banner": [preload("res://game/art/surface/prop_banner.png"), 36.0, 0.35, ""],
	"cairn": [preload("res://game/art/surface/prop_cairn.png"), 18.0, 0.0, ""]
}

const HAZARD_TEX := {
	"canyon": [preload("res://game/art/surface/hazard_canyon.png"), 19.5],
	"crystal": [preload("res://game/art/surface/hazard_crystal.png"), 20.5]
}

# Hand-painted surface creatures: [tex, display_h, shadow_w, glow_color_hex]
const WILDLIFE_TEX := {
	"frog": [preload("res://game/art/surface/critter_frog.png"), 14.5, 12.0, "74ffd6"],
	"deer": [preload("res://game/art/surface/critter_deer.png"), 29.5, 19.0, "88ffe0"],
	"bird": [preload("res://game/art/surface/critter_bird.png"), 16.5, 10.0, "8ee8ff"],
	"mouse": [preload("res://game/art/surface/critter_mouse.png"), 15.0, 11.0, "ffd684"],
	"moth": [preload("res://game/art/surface/critter_moth.png"), 16.5, 9.0, "8effe4"],
	"scarab": [preload("res://game/art/surface/critter_scarab.png"), 14.5, 13.0, "ffe16b"],
	"crab": [preload("res://game/art/surface/beast_crab.png"), 21.0, 20.0, "ff7e52"],
	"lizard": [preload("res://game/art/surface/beast_lizard.png"), 19.0, 22.0, "ff9e4a"],
	"beetle": [preload("res://game/art/surface/beast_beetle.png"), 21.5, 22.0, "6ee2ff"],
	"stalker": [preload("res://game/art/surface/beast_stalker.png"), 25.5, 24.0, "c79eff"]
}

# Brand-new hand-painted Surface NPC archetypes: [tex, display_h, glow_kind]
const NPC_TEX := {
	"moss_picker": [preload("res://game/art/surface/npc_moss_picker.png"), 29.0, "lantern"],
	"surveyor": [preload("res://game/art/surface/npc_surveyor.png"), 29.0, ""],
	"scholar": [preload("res://game/art/surface/npc_scholar.png"), 29.5, "rune"],
	"keeper": [preload("res://game/art/surface/npc_keeper.png"), 31.5, "lantern"],
	"mechanic": [preload("res://game/art/surface/npc_mechanic.png"), 28.5, ""],
	"diner": [preload("res://game/art/surface/npc_diner.png"), 28.0, ""],
	"peddler": [preload("res://game/art/surface/npc_peddler.png"), 30.0, ""],
	"courier": [preload("res://game/art/surface/npc_courier.png"), 28.5, ""]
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
var combat = null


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
		"wind_tree":
			palette = [Color("56897a"), Color("8ab398"), Color("855138"), Color("e8bf72")]
		"giant_shroom":
			palette = [Color("37c7a5"), Color("7ce8d0"), Color("ffe58f"), Color("dcd0b4")]
		"cactus":
			palette = [Color("4ea374"), Color("7fd68d"), Color("ff935c"), Color("a84d3a")]
		"crystal_spire":
			palette = [Color("66d4ff"), Color("b8f4ff"), Color("567dff"), Color("d4eeff")]
	var count := 18 if broken else 9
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


func _is_full_world() -> bool:
	return SurfaceWorld.limit(Game.s) > 60.0


func _gy(wx: float, seed_id: int) -> float:
	return 206.0 + SurfaceWorld.elevation(wx, seed_id, _is_full_world())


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
	_draw_landform_contours(seed_id, biome, layout.get("pools", []))
	_draw_flora_layer(layout.flora, surf, seed_id, "back")
	_draw_falling_flora(seed_id)
	_draw_ship_apron(seed_id, biome)
	_draw_surface_merchants(surf.shops, seed_id)
	_draw_flora_layer(layout.flora, surf, seed_id, "mid")
	_draw_hazards(layout.hazards, seed_id)
	_draw_residents(layout.residents, layout.get("strollers", []), surf, seed_id)
	_draw_wildlife(layout.wildlife, surf, seed_id)
	_draw_rover(rover, surf, seed_id)
	_draw_player(surf, rover, seed_id)
	_draw_flora_layer(layout.flora, surf, seed_id, "front")
	_draw_combat_fx(seed_id)
	_draw_ambient_biome_motes(seed_id)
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


func _blended_turf_color(wx: float) -> Color:
	var c_crystal := Color("59a8de")
	var c_oasis := Color("3eb884")
	var c_apron := Color("7d899d")
	var c_canyon := Color("d67244")
	var c_outpost := Color("cca060")
	var col := c_apron
	if wx < -12.0:
		var t_ap := smoothstep(-10.5, -16.0, wx)
		var t_cr := smoothstep(-52.0, -64.0, wx)
		col = c_apron.lerp(c_oasis, t_ap).lerp(c_crystal, t_cr)
	elif wx > 12.0:
		var t_ap := smoothstep(10.5, 16.0, wx)
		var t_ou := smoothstep(52.0, 64.0, wx)
		col = c_apron.lerp(c_canyon, t_ap).lerp(c_outpost, t_ou)
	if dusk > 0.05:
		col = col.lerp(col.darkened(0.36), dusk)
	return col


func _draw_landform_contours(seed_id: int, biome: int, pools: Array) -> void:
	var pts := PackedVector2Array()
	var top_pts := PackedVector2Array()
	var step := 8
	for sx in range(0, 481 + step, step):
		var wx := cam_x + (float(sx) - 240.0) / TILE_PX
		var gy := _gy(wx, seed_id)
		top_pts.append(Vector2(sx, gy))
		pts.append(Vector2(sx, gy))
	pts.append(Vector2(490, 272))
	pts.append(Vector2(-10, 272))
	var base_soil: Color = [Color("3a2634"), Color("1e353d"), Color("282f4c")][posmod(biome, 3)]
	var deep_soil: Color = base_soil.darkened(0.34)
	draw_colored_polygon(pts, Color(base_soil, 0.94))
	# Strata bands beneath the contoured surface
	var lower := PackedVector2Array()
	for p in top_pts:
		lower.append(Vector2(p.x, p.y + 11.0))
	lower.append(Vector2(490, 272))
	lower.append(Vector2(-10, 272))
	draw_colored_polygon(lower, Color(deep_soil, 0.88))

	# Terraria-style reflective bioluminescent oasis pools nestled in valley basins
	for pool in pools:
		var px := float(pool.x)
		var hw := float(pool.half_w)
		var left_sx := _sx(px - hw)
		var right_sx := _sx(px + hw)
		if right_sx < -20.0 or left_sx > 500.0:
			continue
		var water_y := 206.0 + float(pool.surface_h)
		var poly := PackedVector2Array()
		poly.append(Vector2(left_sx, water_y))
		poly.append(Vector2(right_sx, water_y))
		var segs := 10
		for k in range(segs, -1, -1):
			var wx := lerpf(px - hw, px + hw, float(k) / float(segs))
			poly.append(Vector2(_sx(wx), maxf(water_y + 1.2, _gy(wx, seed_id) + 0.8)))
		var water_col := Color("1f7d82cc").lerp(Color("165a6bdd"), dusk * 0.6)
		draw_colored_polygon(poly, water_col)
		# Bioluminescent surface shimmer & animated wave ripples
		var sheen := Color("88fff0").lerp(Color("5ef0ff"), dusk * 0.5)
		draw_line(Vector2(left_sx + 1.0, water_y), Vector2(right_sx - 1.0, water_y), Color(sheen, 0.72), 1.4)
		for r_i in 3:
			var u := fposmod(t * 0.35 + float(r_i) * 0.33 + px * 0.1, 1.0)
			var rx := lerpf(left_sx + 8.0, right_sx - 8.0, u)
			var rw := 6.0 + sin(t * 2.5 + float(r_i)) * 2.5
			draw_line(Vector2(rx - rw * 0.5, water_y + 1.6 + float(r_i % 2)), Vector2(rx + rw * 0.5, water_y + 1.6 + float(r_i % 2)), Color(sheen, 0.35), 1.0)

	# Smooth ecotone-blended turf / mineral crust segments along the top ridge
	for i in range(top_pts.size() - 1):
		var a := top_pts[i]
		var b := top_pts[i + 1]
		var wx := cam_x + ((a.x + b.x) * 0.5 - 240.0) / TILE_PX
		var rim_col := _blended_turf_color(wx)
		draw_line(a, b, rim_col, 3.2)
		draw_line(a + Vector2(0, 2.6), b + Vector2(0, 2.6), rim_col.darkened(0.46), 1.8)
		# Subtle sunlit top highlight on turf edge
		draw_line(a + Vector2(0, -1.0), b + Vector2(0, -1.0), Color(rim_col.lightened(0.28), 0.38), 1.0)


func _draw_ship_apron(seed_id: int, biome: int) -> void:
	var ship_sx := _sx(0.0)
	if ship_sx < -220.0 or ship_sx > 700.0:
		return
	var base := Vector2(ship_sx, 206.0)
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
		var bob := sin(t * 2.5 + float(st.x)) * 1.4 if Game.settings.motion else 0.0
		var badge := Vector2(mx, my - 56.0 + bob)
		draw_circle(badge, 5.5, Color("141d2ee8"))
		draw_circle(badge, 3.8, Color("ffd488") if sk == 4 else Color("c998ff"))


func _draw_npc_actor(npc: Dictionary, surf: Dictionary, seed_id: int, main_resident: bool, bubbles_drawn: Array) -> void:
	var px := float(surf.get("player_x", 0.0))
	var pose := SurfaceWorld.npc_pose(npc, t if Game.settings.motion else 0.0, px)
	var wx := float(pose.x)
	var nx := _sx(wx)
	if nx < -48.0 or nx > 528.0:
		return
	var ny := _gy(wx, seed_id)
	var actor_pose := str(pose.pose)
	var ph := float(npc.get("phase", 0.0))
	var dir := int(pose.dir)
	var spr_key := str(npc.get("sprite", "diner"))
	var entry: Array = NPC_TEX.get(spr_key, NPC_TEX["diner"])
	var tex: Texture2D = entry[0]
	var base_h := float(entry[1]) * (1.0 if main_resident else 0.94)
	var glow_kind := str(entry[2])
	var w := base_h * float(tex.get_width()) / maxf(1.0, float(tex.get_height()))

	# Expressive animated stride gait when walking vs calm breathing bob when idle
	var bob := 0.0
	var tilt := 0.0
	var sx := 1.0
	var sy := 1.0
	if Game.settings.motion:
		if actor_pose == "walk":
			var step := sin(t * 9.5 + ph)
			bob = absf(step) * 2.1
			tilt = step * 0.065
			sx = 1.0 + 0.03 * absf(step)
			sy = 1.0 - 0.03 * absf(step)
		else:
			var breath := sin(t * 2.8 + ph)
			sy = 1.0 + 0.02 * breath
			sx = 1.0 - 0.015 * breath

	# Contact shadow
	draw_rect(Rect2(nx - w * 0.34, ny - 0.8, w * 0.68, 2.2), Color("0a0e1b99"))

	# Subtle warm lantern glow (moss_picker, keeper) or cyan rune glow (scholar)
	if glow_kind == "lantern":
		var ga := (0.14 + 0.30 * dusk) * (0.88 + 0.12 * sin(t * 4.5 + ph))
		var lx := nx + float(dir) * w * 0.34
		var ly := ny - base_h * (0.72 if spr_key == "keeper" else 0.32) - bob
		_draw_soft_glow(Vector2(lx, ly), 15.0 + 7.0 * dusk, Color("ffbe5c"), ga * 0.55)
	elif glow_kind == "rune":
		var ra := (0.12 + 0.24 * dusk) * (0.85 + 0.15 * sin(t * 3.4 + ph))
		_draw_soft_glow(Vector2(nx + float(dir) * w * 0.24, ny - base_h * 0.56 - bob), 11.0, Color("6ee8ff"), ra * 0.55)

	var tint := Color.WHITE
	if not main_resident and (int(abs(roundi(ph * 10.0))) % 2 == 1):
		tint = Color("f4f1ea")
	if dusk > 0.08:
		tint = tint.lerp(Color("c6d2e8"), dusk * 0.42)

	draw_set_transform(Vector2(nx, ny + 1.8 - bob), tilt, Vector2(float(dir) * sx, sy))
	draw_texture_rect(tex, Rect2(-w * 0.5, -base_h, w, base_h), false, tint)
	draw_set_transform(Vector2.ZERO)

	# Cozy ambient chatter bubble or resident talk icon
	var chat_txt := str(pose.bubble)
	if not chat_txt.is_empty() and bubbles_drawn.size() < 2 and nx > 45.0 and nx < 435.0:
		bubbles_drawn.append(nx)
		var f := UI.FONT
		var tw := clampf(f.get_string_size(chat_txt, 0, -1, 7).x + 10.0, 26.0, 96.0)
		var bx := clampf(nx, tw * 0.5 + 4.0, 476.0 - tw * 0.5)
		var by := ny - base_h - 6.0 + (sin(t * 2.4 + ph) * 0.9 if Game.settings.motion else 0.0)
		draw_rect(Rect2(bx - tw * 0.5, by - 9.0, tw, 12.0), Color("0d1c2ee0"))
		draw_rect(Rect2(bx - tw * 0.5, by - 9.0, tw, 12.0), Color("7ae6db88") if main_resident else Color("f0cb7e77"), false, 0.8)
		draw_string(f, Vector2(bx - tw * 0.5 + 4.0, by - 0.5), chat_txt, HORIZONTAL_ALIGNMENT_CENTER, tw - 8.0, 7, Color("f6f1df"))
	elif main_resident:
		var ibob := sin(t * 2.2 + float(npc.x)) * 1.2 if Game.settings.motion else 0.0
		var bx := nx
		var by := ny - base_h - 5.0 + ibob
		draw_rect(Rect2(bx - 6, by - 4, 12, 7), Color("102236dd"))
		draw_rect(Rect2(bx - 6, by - 4, 12, 7), Color("8ae8dfaa"), false, 0.9)
		for d in 3:
			draw_rect(Rect2(bx - 3 + d * 3, by - 1, 1.5, 1.5), Color("ffd488"))


func _draw_residents(residents: Array, strollers: Array, surf: Dictionary, seed_id: int) -> void:
	var bubbles_drawn: Array = []
	for st_npc in strollers:
		_draw_npc_actor(st_npc, surf, seed_id, false, bubbles_drawn)
	for npc in residents:
		_draw_npc_actor(npc, surf, seed_id, true, bubbles_drawn)


func _draw_hazards(hazards: Array, seed_id: int) -> void:
	for hz in hazards:
		var hx := _sx(float(hz.x))
		if hx < -48.0 or hx > 528.0:
			continue
		var hy := _gy(float(hz.x), seed_id)
		var variant := str(hz.get("variant", "crystal" if str(hz.get("zone", "")) == "crystal" else "canyon"))
		var entry: Array = HAZARD_TEX.get(variant, HAZARD_TEX["canyon"])
		var tex: Texture2D = entry[0]
		var base_h := float(entry[1])
		var w := base_h * float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
		var tint := Color.WHITE.lerp(Color("c6d4ea"), dusk * 0.35)
		draw_rect(Rect2(hx - w * 0.42, hy - 0.5, w * 0.84, 2.5), Color("090d1a88"))
		if variant == "crystal":
			var pulse := 0.20 + 0.14 * sin(t * 3.2 + float(hz.x))
			_draw_soft_glow(Vector2(hx, hy - base_h * 0.48), 18.0, Color("6ce8ff"), pulse * 0.65)
		draw_texture_rect(tex, Rect2(hx - w * 0.5, hy + 2.5 - base_h, w, base_h), false, tint)


func _draw_soft_glow(pos: Vector2, radius: float, col: Color, alpha: float) -> void:
	if alpha <= 0.005 or radius <= 0.5:
		return
	draw_circle(pos, radius, Color(col, alpha * 0.16))
	draw_circle(pos, radius * 0.72, Color(col, alpha * 0.24))
	draw_circle(pos, radius * 0.46, Color(col.lightened(0.18), alpha * 0.34))
	draw_circle(pos, radius * 0.24, Color(col.lightened(0.42), alpha * 0.46))


func _draw_wildlife(wildlife: Array, surf: Dictionary, seed_id: int) -> void:
	var px := float(surf.get("player_x", 0.0))
	var use_live_foes: bool = combat != null and not combat.foes.is_empty()
	# 1. Docile & rare critters (never harmed in combat)
	for w in wildlife:
		var hostile := bool(w.get("hostile", false))
		if hostile and use_live_foes:
			continue
		var pose := SurfaceWorld.creature_pose(w, t if Game.settings.motion else 0.0, dusk)
		var wx := float(pose.x)
		var sx := _sx(wx)
		if sx < -44.0 or sx > 524.0:
			continue
		var sy := _gy(wx, seed_id)
		var kind := str(w.kind)
		var entry: Array = WILDLIFE_TEX.get(kind, WILDLIFE_TEX["frog"])
		var tex: Texture2D = entry[0]
		var base_h := float(entry[1])
		var shadow_w := float(entry[2])
		var glow_col := Color(str(entry[3]))
		var aspect := float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
		var disp_w := base_h * aspect
		var y_off := float(pose.y_off)
		var dir := int(pose.dir)
		var alpha := float(pose.alpha)
		var rare := bool(w.get("rare", false))
		var forageable: bool = (not hostile) and (not bool(surf.get("foraged", {}).has(w.id)))

		var sh_scale := clampf(1.0 - y_off / 48.0, 0.35, 1.0)
		draw_rect(
			Rect2(sx - shadow_w * 0.5 * sh_scale, sy - 0.8, shadow_w * sh_scale, 2.2),
			Color(0.05, 0.07, 0.13, 0.52 * sh_scale * alpha)
		)
		var anchor := Vector2(sx, sy + 1.8 - y_off)
		if kind == "moth":
			var glow_a := (0.14 + 0.24 * dusk) * (0.8 + 0.2 * sin(t * 5.0 + float(w.phase)))
			_draw_soft_glow(anchor - Vector2(0, base_h * 0.45), 16.0, glow_col, glow_a * 0.72)
		elif rare:
			var sp := 0.22 + 0.16 * sin(t * 6.0 + float(w.phase))
			_draw_soft_glow(anchor - Vector2(0, base_h * 0.45), 16.0, Color("ffe27a"), sp * 0.75)

		var tint := Color(1.0, 1.0, 1.0, alpha)
		if dusk > 0.08 and kind != "moth" and not rare:
			tint = tint.lerp(Color(0.76, 0.82, 0.94, alpha), dusk * 0.55)

		draw_set_transform(anchor, float(pose.rot), Vector2(float(dir) * float(pose.sx), float(pose.sy)))
		draw_texture_rect(tex, Rect2(-disp_w * 0.5, -base_h, disp_w, base_h), false, tint)
		draw_set_transform(Vector2.ZERO)

		if rare and Game.settings.motion:
			for k in 3:
				var a_ang := t * 2.4 + float(k) * 2.094 + float(w.phase)
				var sp_p := anchor + Vector2(cos(a_ang) * 9.5, -base_h * 0.55 + sin(a_ang * 1.3) * 5.0)
				var sa := 0.5 + 0.5 * sin(t * 8.0 + float(k) * 1.7)
				draw_rect(Rect2(sp_p.x - 1.0, sp_p.y - 1.0, 2.0, 2.0), Color(Color("fff3a8"), sa))
		elif forageable:
			var sp_a := 0.42 + 0.42 * sin(t * 4.2 + float(w.phase))
			var sp_y := anchor.y - base_h - 3.5 + sin(t * 3.0 + float(w.phase)) * 1.2
			draw_circle(Vector2(sx, sp_y), 1.6, Color(glow_col, sp_a * alpha))

	# 2. Live combat hostile surface creatures (with telegraph aura, hit-flash & floating HP bar!)
	if not use_live_foes:
		return
	for f in combat.foes:
		if not bool(f.alive):
			continue
		var wx := float(f.wx)
		var sx := _sx(wx)
		if sx < -48.0 or sx > 528.0:
			continue
		var sy := _gy(wx, seed_id)
		var kind := str(f.kind)
		var entry: Array = WILDLIFE_TEX.get(kind, WILDLIFE_TEX["crab"])
		var tex: Texture2D = entry[0]
		var base_h := float(entry[1])
		var shadow_w := float(entry[2])
		var glow_col := Color(str(entry[3]))
		var aspect := float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
		var disp_w := base_h * aspect
		var y_off := float(f.y_off)
		var dir := int(f.dir)
		var state := str(f.state)
		var flash := float(f.hit_flash)

		draw_rect(Rect2(sx - shadow_w * 0.5, sy - 0.8, shadow_w, 2.2), Color(0.05, 0.07, 0.13, 0.58))
		var anchor := Vector2(sx, sy + 1.8 - y_off)

		# Windup telegraph glow or aggro warning ring
		if state == "windup":
			var tele := 0.35 + 0.25 * sin(t * 24.0)
			_draw_soft_glow(anchor - Vector2(0, base_h * 0.48), 20.0, Color("ff684a"), tele * 0.85)
		elif state in ["chase", "lunge"] or absf(px - wx) < 11.0:
			var warn := 0.16 + 0.12 * sin(t * 7.5 + float(f.phase))
			_draw_soft_glow(anchor - Vector2(0, base_h * 0.48), 16.0, glow_col, warn * 0.7)

		var tint := Color.WHITE
		if dusk > 0.08:
			tint = tint.lerp(Color(0.78, 0.84, 0.96, 1.0), dusk * 0.48)
		if flash > 0.0:
			tint = tint.lerp(Color(1.65, 1.45, 1.35, 1.0), clampf(flash * 5.0, 0.0, 1.0))

		var rot := (float(dir) * 0.14) if state == "lunge" else (sin(t * 10.0 + float(f.phase)) * 0.05)
		var scx := 1.08 if state == "windup" else 1.0
		var scy := 0.92 if state == "windup" else 1.0
		draw_set_transform(anchor, rot, Vector2(float(dir) * scx, scy))
		draw_texture_rect(tex, Rect2(-disp_w * 0.5, -base_h, disp_w, base_h), false, tint)
		draw_set_transform(Vector2.ZERO)

		# Floating HP bar whenever damaged or actively engaged in combat!
		var hp_val := float(f.hp)
		var hp_max := maxf(1.0, float(f.hp_max))
		if hp_val < hp_max or state in ["chase", "windup", "lunge"]:
			var bw := 24.0
			var bx := sx - bw * 0.5
			var by := anchor.y - base_h - 6.0
			var pct := clampf(hp_val / hp_max, 0.0, 1.0)
			draw_rect(Rect2(bx - 1.0, by - 1.0, bw + 2.0, 4.5), Color("0a111ee6"))
			draw_rect(Rect2(bx, by, bw * pct, 2.5), Color("ff6552") if pct > 0.35 else Color("ffbe4f"))
			draw_rect(Rect2(bx - 1.0, by - 1.0, bw + 2.0, 4.5), Color("ffa88c88"), false, 0.7)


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
		rot = clampf(sway * 0.015, -0.055, 0.055) + ox * 0.03
	# Ground contact shadow
	draw_rect(Rect2(fx - w * 0.34, fy - 0.5, w * 0.68, 2.4), Color("0a0f1c88"))
	# Bioluminescent soft canopy glow on giant shrooms & crystal spires at dusk
	if not broken and (kind == "giant_shroom" or kind == "crystal_spire"):
		var glow_col := Color("62ffd8") if kind == "giant_shroom" else Color("68d8ff")
		var ga := (0.09 + 0.16 * dusk) * (0.85 + 0.15 * sin(t * 2.5 + float(prop.phase)))
		_draw_soft_glow(Vector2(fx, fy - base_h * 0.62), base_h * 0.64, glow_col, ga * 0.72)
	var tint := Color.WHITE
	if int(prop.get("tint", 0)) == 2 and not broken:
		tint = Color("eef7e8") if kind in ["tree", "wind_tree"] else Color("e8f4ff")
	if dusk > 0.05:
		tint = tint.lerp(tint.darkened(0.24), dusk * 0.65)
	if flash > 0.0:
		tint = tint.lerp(Color(1.45, 1.38, 1.15, 1.0), clampf(flash * 4.5, 0.0, 1.0))
	draw_set_transform(Vector2(fx + ox, fy + 2.5), rot, Vector2(flip_x, 1.0))
	draw_texture_rect(tex, Rect2(-w * 0.5, -base_h, w, base_h), false, tint)
	draw_set_transform(Vector2.ZERO)
	# Small damage indicator bar when partially chopped (1/2 hits)
	if not broken:
		var hits := int(surf.get("flora_hits", {}).get(fid, 0))
		if hits > 0:
			var max_hp := maxi(1, int(SurfaceWorld.flora_info(kind).get("hp", 2)))
			var ratio := clampf(1.0 - float(hits) / float(max_hp), 0.0, 1.0)
			draw_rect(Rect2(fx - 9.0, fy - base_h - 4.0, 18.0, 2.6), Color("101724dd"))
			draw_rect(Rect2(fx - 8.2, fy - base_h - 3.3, 16.4 * ratio, 1.2), Color("ffd470"))


func _draw_stylized_prop(prop: Dictionary, fx: float, fy: float, sc: float, sway: float, is_front: bool) -> void:
	var kind := str(prop.kind)
	if not PROP_TEX.has(kind):
		return
	var entry: Array = PROP_TEX[kind]
	var tex: Texture2D = entry[0]
	var base_h := float(entry[1]) * sc
	var sway_fac := float(entry[2])
	var glow_kind := str(entry[3])
	var w := base_h * float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
	var flip_x := -1.0 if (int(prop.get("tint", 0)) % 2 == 1 and kind != "lantern_post") else 1.0
	var rot := clampf(sway * 0.022 * sway_fac, -0.09, 0.09)

	# Ground shadow (softer for foreground grass tufts)
	draw_rect(Rect2(fx - w * 0.36, fy - 0.5, w * 0.72, 2.0), Color(0.04, 0.06, 0.12, 0.34 if is_front else 0.52))

	# Dynamic biome emissive halos & live FX behind/around props
	match glow_kind:
		"lantern":
			var lx := fx + w * 0.22 * flip_x
			var ly := fy - base_h * 0.56
			var warm_a := (0.18 + 0.36 * dusk) * (0.9 + 0.1 * sin(t * 4.5 + float(prop.phase)))
			_draw_soft_glow(Vector2(lx, ly), 24.0 + 10.0 * dusk, Color("ffbe5e"), warm_a * 0.72)
		"spore":
			var sa := (0.14 + 0.26 * dusk) * (0.82 + 0.18 * sin(t * 3.1 + float(prop.phase)))
			_draw_soft_glow(Vector2(fx, fy - base_h * 0.62), 16.0 * sc, Color("74ffe2"), sa * 0.68)
		"crystal", "rune":
			var ca := (0.12 + 0.22 * dusk) * (0.84 + 0.16 * sin(t * 2.8 + float(prop.phase)))
			_draw_soft_glow(Vector2(fx, fy - base_h * 0.50), base_h * 0.52, Color("6cdcff"), ca * 0.68)

	var tint := Color.WHITE
	if kind == "dry_grass":
		tint = Color("e2bf85")
	elif int(prop.get("tint", 0)) == 2:
		tint = Color("f2f7ee")
	if dusk > 0.05 and glow_kind != "lantern":
		tint = tint.lerp(tint.darkened(0.24), dusk * 0.62)

	draw_set_transform(Vector2(fx, fy + 2.2), rot, Vector2(flip_x, 1.0))
	draw_texture_rect(tex, Rect2(-w * 0.5, -base_h, w, base_h), false, tint)
	draw_set_transform(Vector2.ZERO)

	# Live rising steam plumes on Redrock Canyon geothermal fumarole vents!
	if glow_kind == "vent" and Game.settings.motion:
		for k in 3:
			var u := fposmod(t * 0.62 + float(k) * 0.33 + float(prop.phase), 1.0)
			var vx := fx + sin(t * 2.2 + float(prop.phase) + float(k)) * (2.2 + u * 3.0)
			var vy := fy - base_h * 0.88 - u * 16.0 * sc
			draw_circle(Vector2(vx, vy), 2.2 + u * 3.8, Color(Color("ffe2cc"), (1.0 - u) * 0.30))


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


func _draw_ambient_biome_motes(seed_id: int) -> void:
	if not Game.settings.motion:
		return
	# Terraria-style drifting atmospheric particles matched to the current camera biome!
	var z := SurfaceWorld.zone_at(cam_x)
	var zid := str(z.id)
	var count := 16 if zid in ["oasis", "crystal"] else 12
	for i in count:
		var fi := float(i)
		var seed_off := float(posmod(seed_id * 13 + i * 97, 480))
		match zid:
			"oasis", "apron":
				# Floating golden-seafoam fireflies & spore pollen (brighter at dusk!)
				var sx := fposmod(seed_off + sin(t * 0.6 + fi * 1.3) * 24.0 - camera * 0.45, 480.0)
				var sy := 154.0 + fposmod(fi * 31.0 - t * 6.5, 58.0)
				var glow := (0.28 + 0.52 * dusk) * (0.5 + 0.5 * sin(t * 4.2 + fi * 2.1))
				var col := Color("a8ffdf") if i % 2 == 0 else Color("ffe37a")
				draw_circle(Vector2(sx, sy), 2.4 if dusk > 0.3 else 1.5, Color(col, glow * 0.38))
				draw_rect(Rect2(sx - 0.8, sy - 0.8, 1.6, 1.6), Color(col, glow))
			"crystal":
				# Rising crystalline prism sparkles
				var sx := fposmod(seed_off - camera * 0.5, 480.0)
				var sy := 148.0 + fposmod(fi * 37.0 - t * 11.0, 62.0)
				var a := (0.35 + 0.40 * dusk) * (0.5 + 0.5 * sin(t * 5.8 + fi))
				draw_rect(Rect2(sx - 1.0, sy - 1.0, 2.0, 2.0), Color(Color("94f2ff"), a))
			"canyon":
				# Drifting sunlit desert sand motes
				var sx := fposmod(seed_off + t * 18.0 - camera * 0.6, 480.0)
				var sy := 162.0 + fposmod(fi * 23.0 + sin(t * 1.7 + fi) * 6.0, 48.0)
				draw_rect(Rect2(sx, sy, 2.2, 1.0), Color(Color("f5bd89"), 0.28 * (1.0 - dusk * 0.5)))
			"outpost":
				# Sweeping wind streaks & warm lantern embers
				var sx := fposmod(seed_off - t * 34.0 - camera * 0.65, 480.0)
				var sy := 145.0 + fposmod(fi * 29.0, 62.0)
				var a := 0.22 + 0.14 * sin(t * 3.0 + fi)
				draw_line(Vector2(sx, sy), Vector2(sx + 10.0, sy - 1.2), Color(Color("e6d4ff"), a), 1.0)


func _draw_flora_layer(flora: Array, surf: Dictionary, seed_id: int, target_layer: String) -> void:
	var is_front := target_layer == "front"
	for prop in flora:
		var layer := str(prop.get("layer", "back"))
		if layer != target_layer:
			continue
		var fx := _sx(float(prop.x))
		if fx < -74.0 or fx > 554.0:
			continue
		var fy := _gy(float(prop.x), seed_id) + (3.2 if is_front else (-0.8 if target_layer == "back" else 0.8))
		var sc := float(prop.scale)
		var sway := sin(t * 1.9 + float(prop.phase)) * 1.6 * sc if Game.settings.motion else 0.0
		var kind := str(prop.kind)
		if FLORA_TEX.has(kind):
			_draw_stylized_flora(prop, surf, fx, fy, sc, sway)
		else:
			_draw_stylized_prop(prop, fx, fy, sc, sway, is_front)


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
	draw_rect(Rect2(rx - 20, ry - 1, 40, 3), Color("090d1aa8"))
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
	if mounted and moving and not broken and Game.settings.motion:
		for i in 3:
			var u := fposmod(t * 3.0 + i * 0.33, 1.0)
			var dx := rx - float(facing) * (16.0 + u * 18.0)
			var dy := ry - 2.0 - u * 6.0
			draw_circle(Vector2(dx, dy), 2.0 + u * 2.5, Color(Color("d9c29e"), (1.0 - u) * 0.42))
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
	var jump_h := float(combat.jump_y) if combat != null else 0.0
	var in_wild := not SurfaceWorld.near_ship(Game.s)
	if not Game.s.evening:
		var pulse := 0.55 + 0.35 * sin(t * 4.0)
		draw_rect(Rect2(px - 8, py + 1, 16, 2), Color(Color("7cf2e2"), pulse * 0.72))
		draw_rect(Rect2(px - 1, py + 3, 2, 4), Color(Color("ffd488"), pulse * 0.85))
	if rover.get("owned", false) and rover.get("mounted", false) and not rover.get("broken", false):
		return
	var sh_sc := clampf(1.0 - jump_h / 46.0, 0.45, 1.0)
	draw_rect(Rect2(px - 8.0 * sh_sc, py - 1.0, 16.0 * sh_sc, 2.0), Color("161224aa"))
	# Brief blink during post-hit invulnerability
	if combat != null and float(combat.invuln_t) > 0.0 and int(floor(t * 24.0)) % 2 == 0:
		return
	var pose := "walk" if moving else "idle"
	var tool := "none" if Game.s.evening else "drill"
	if in_wild:
		tool = str(Game.s.get("weapon", "blade"))
	var kick := (-float(facing) * 2.2) if (combat != null and float(combat.muzzle_t) > 0.0) else 0.0
	Cast.chef(self, Vector2(px + kick, py - jump_h), t, facing, pose, tool)
	if combat != null and float(combat.muzzle_t) > 0.0 and tool != "blade":
		var mp := Vector2(px + float(facing) * 11.0, py - 11.0 - jump_h)
		draw_circle(mp, 4.5, Color("fff3b0aa"))
		draw_circle(mp, 2.2, Color("ffffff"))


func _draw_combat_fx(seed_id: int) -> void:
	if combat == null:
		return
	# 1. Melee thermal blade slash arcs
	for sl in combat.slashes:
		var sx := _sx(float(sl.wx))
		if sx < -60.0 or sx > 540.0:
			continue
		var sy := _gy(float(sl.wx), seed_id) + float(sl.oy)
		var u := clampf(float(sl.t) / maxf(0.01, float(sl.dur)), 0.0, 1.0)
		var a := 1.0 - u
		var dir := float(sl.dir)
		var rad := float(sl.radius) * (0.75 + 0.35 * u)
		var start_a := (-1.1 if dir > 0.0 else PI - 1.1)
		var end_a := (1.1 if dir > 0.0 else PI + 1.1)
		var col: Color = sl.col
		draw_arc(Vector2(sx, sy), rad, start_a, end_a, 14, Color(col, a * 0.85), 4.5 * (1.0 - u * 0.5))
		draw_arc(Vector2(sx, sy), rad * 0.86, start_a + 0.12, end_a - 0.12, 12, Color(Color("fff6d4"), a * 0.9), 2.0)

	# 2. Ranged projectiles (pulse / scatter / lance)
	for sh in combat.shots:
		var sx := _sx(float(sh.wx))
		if sx < -30.0 or sx > 510.0:
			continue
		var sy := _gy(float(sh.wx), seed_id) + float(sh.oy)
		var col: Color = sh.col
		var dir := signf(float(sh.vx))
		match str(sh.kind):
			"lance":
				draw_line(Vector2(sx - dir * 18.0, sy), Vector2(sx + dir * 6.0, sy), Color(col, 0.42), 5.0)
				draw_line(Vector2(sx - dir * 16.0, sy), Vector2(sx + dir * 6.0, sy), Color(col, 0.95), 2.4)
				draw_line(Vector2(sx - dir * 12.0, sy), Vector2(sx + dir * 6.0, sy), Color.WHITE, 1.1)
			"scatter":
				draw_circle(Vector2(sx, sy), 3.4, Color(col, 0.38))
				draw_circle(Vector2(sx, sy), 1.8, Color("fff2c4"))
			_:
				draw_line(Vector2(sx - dir * 10.0, sy), Vector2(sx + dir * 3.0, sy), Color(col, 0.38), 4.2)
				draw_line(Vector2(sx - dir * 8.0, sy), Vector2(sx + dir * 3.0, sy), col, 2.2)
				draw_circle(Vector2(sx + dir * 2.0, sy), 1.8, Color.WHITE)

	# 3. Chain-lightning arcs
	for b in combat.bolts:
		var x0 := _sx(float(b.x0))
		var x1 := _sx(float(b.x1))
		var y0 := _gy(float(b.x0), seed_id) + float(b.y0)
		var y1 := _gy(float(b.x1), seed_id) + float(b.y1)
		var a := 1.0 - clampf(float(b.t) / maxf(0.01, float(b.dur)), 0.0, 1.0)
		var col: Color = b.col
		var pts := PackedVector2Array()
		for k in 6:
			var f := float(k) / 5.0
			var j := (sin(t * 90.0 + float(k) * 4.3) * 4.5) if (k > 0 and k < 5) else 0.0
			pts.append(Vector2(lerpf(x0, x1, f), lerpf(y0, y1, f) + j))
		draw_polyline(pts, Color(col, a * 0.45), 4.0)
		draw_polyline(pts, Color(col, a * 0.95), 2.0)
		draw_polyline(pts, Color(1.0, 1.0, 1.0, a), 0.9)

	# 4. Impact & bomb shockwave rings
	for rg in combat.rings:
		var sx := _sx(float(rg.wx))
		if sx < -80.0 or sx > 560.0:
			continue
		var sy := _gy(float(rg.wx), seed_id) + float(rg.oy)
		var u := clampf(float(rg.t) / maxf(0.01, float(rg.dur)), 0.0, 1.0)
		var rad := lerpf(float(rg.r), float(rg.max_r), 1.0 - (1.0 - u) * (1.0 - u))
		var col: Color = rg.col
		draw_circle(Vector2(sx, sy), rad, Color(col, (1.0 - u) * 0.16))
		draw_arc(Vector2(sx, sy), rad, 0.0, TAU, 24, Color(col, (1.0 - u) * 0.85), 2.2)

	# 5. Combat hit sparks
	for sp in combat.sparks:
		var sx := _sx(float(sp.wx))
		if sx < -20.0 or sx > 500.0:
			continue
		var sy := _gy(float(sp.wx), seed_id) + float(sp.oy)
		var a := 1.0 - clampf(float(sp.t) / maxf(0.01, float(sp.life)), 0.0, 1.0)
		var sz := float(sp.size)
		draw_rect(Rect2(sx - sz * 0.5, sy - sz * 0.5, sz, sz), Color(sp.col, a))

	# 6. Floating damage & loot popups
	var font := UI.FONT
	for fl in combat.floats:
		var sx := _sx(float(fl.wx))
		if sx < -40.0 or sx > 520.0:
			continue
		var u := clampf(float(fl.t) / maxf(0.01, float(fl.dur)), 0.0, 1.0)
		var sy := _gy(float(fl.wx), seed_id) + float(fl.oy) - u * 18.0
		var a := 1.0 - maxf(0.0, (u - 0.55) / 0.45)
		var txt := str(fl.text)
		draw_string(font, Vector2(sx - 48.0, sy + 0.8), txt, HORIZONTAL_ALIGNMENT_CENTER, 96.0, 8, Color(0.04, 0.06, 0.12, a * 0.85))
		draw_string(font, Vector2(sx - 48.0, sy), txt, HORIZONTAL_ALIGNMENT_CENTER, 96.0, 8, Color(fl.col, a))


func _draw_world_cue(_surf: Dictionary, _seed_id: int) -> void:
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
