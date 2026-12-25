extends RefCounted
## Native cave pixels. These instruments are drawn before the survey mask,
## so the warning lights cannot reveal an unexplored room.
const Outfit = preload("res://game/core/outfit.gd")
const CREAM := Color("fff1bd")
const GOLD := Color("ffbf5b")
const MINT := Color("75fbd5")
const LILAC := Color("c5abff")
const CORAL := Color("ff7662")
const LIME := Color("bcf579")
const INK := Color("0e1931")

const TEX_WARN_RING := "res://game/art/v23/vfx/lightning_warning_ring.png"
const TEX_BOLTS := [
	"res://game/art/v23/vfx/lightning_strike_bolt_0.png",
	"res://game/art/v23/vfx/lightning_strike_bolt_1.png",
	"res://game/art/v23/vfx/lightning_strike_bolt_2.png",
]
const TEX_IMPACT_BURST := "res://game/art/v23/vfx/lightning_impact_burst.png"
const TEX_ORB_SPARK := "res://game/art/v23/vfx/lightning_orb_spark.png"
const TEX_HEAT_PLUME := "res://game/art/v23/vfx/heat_shimmer_plume.png"
const TEX_POLLEN_SPORE := "res://game/art/v23/vfx/pollen_spore_glow.png"
const TEX_SMOKE_0 := "res://game/art/v23/vfx/vfx_smoke_cloud_0.png"
const TEX_SHOCK_RING := "res://game/art/v23/vfx/vfx_shockwave_ring.png"
const TEX_SOFT_GLOW := "res://game/art/v23/vfx/soft_glow.png"
const TEX_LOOT_GLOW := "res://game/art/v23/vfx/vfx_loot_orb_glow.png"
const TEX_BRIDGE_DECK := "res://game/art/v37/props/bridge_deck_tile.png"
const TEX_BRIDGE_ANCHOR_L := "res://game/art/v37/props/bridge_anchor_left.png"
const TEX_BRIDGE_ANCHOR_R := "res://game/art/v37/props/bridge_anchor_right.png"
static var _tex_cache: Dictionary = {}


static func _tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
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
	_tex_cache[path] = loaded
	return loaded


static func _draw_tex(c: CanvasItem, path: String, center: Vector2, height: float, tint := Color.WHITE, rot := 0.0, scale_xy := Vector2.ONE, base_anchor := false) -> void:
	var tex := _tex(path)
	if tex == null or height <= 0.1 or tint.a <= 0.005:
		return
	var w := height * float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
	var top_y := -height if base_anchor else -height * 0.5
	c.draw_set_transform(center, rot, scale_xy)
	c.draw_texture_rect(tex, Rect2(-w * 0.5, top_y, w, height), false, tint)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


static func draw(canvas: CanvasItem, dive, cam: Vector2) -> void:
	if not "field_kit" in dive or not dive.field_kit or dive.recovering or not dive.combat_tuning.is_empty():
		return
	var rig: Outfit = dive.field_kit
	var actor: Vector2 = (dive.actor - cam).round()
	var clock := float(dive.elapsed) if Game.settings.motion else 0.0
	if Game.Kit.current(Game.s)=="light":_collect(canvas,dive,cam)
	if rig.cap<dive.cave.depth and absf(float(dive.depth)-rig.cap)<11:
		_barrier(canvas,dive,cam,rig.cap,clock)
	if dive.climbing or dive.fauna.boss_active or rig.exposure.is_empty():
		return
	if rig.intensity<=0:
		# A small steady light acknowledges a fully protected crossing.
		canvas.draw_rect(Rect2(actor+Vector2(-12,2),Vector2(2,3)),MINT)
		return
	match rig.exposure:
		"mask": _pollen(canvas,actor,clock)
		"rod": _storm(canvas,rig,actor,cam,clock)
		"shell": _heat(canvas,rig,actor,clock)


static func _collect(c:CanvasItem,d,cam:Vector2)->void:
	if not d.life or not Game.settings.motion:return
	var duration:=.28
	var t:float=(d.elapsed-d.life.last_pick)/duration
	if t<0.0 or t>=1.0:return
	var item:Vector2=d.life.pick_point
	# Keep the jaws on the same sightline that produced the harvest.
	if not d.rope.clear(d.actor,item,Vector2.ONE*.45):return
	var axis:Vector2=d.actor.direction_to(item)
	var length:float=d.actor.distance_to(item)
	if length<12.0:return
	var a:Vector2=d.actor+axis*8-cam
	var p:Vector2=(a.lerp(item-cam,1.0-smoothstep(.26,1.0,t))).round()
	c.draw_line(a,p,INK,2.8)
	c.draw_line(a,p,Color("56baa4"),1.3)
	for joint in [.3,.64,1.0]:
		var q:=a.lerp(p,joint).round()
		c.draw_rect(Rect2(q-Vector2.ONE*2,Vector2(4,4)),INK)
		c.draw_rect(Rect2(q-Vector2.ONE,Vector2(2,2)),CREAM)
	for sign_ in [-1,1]:
		var n:Vector2=axis.orthogonal()*float(sign_)
		var hinge:Vector2=p+axis*2+n*3
		var tip:Vector2=p+axis*6+n*(1.0+3.0*(1.0-smoothstep(.0,.24,t)))
		var claw:=PackedVector2Array([p,hinge,tip])
		c.draw_polyline(claw,INK,2.8)
		c.draw_polyline(claw,MINT,1.25)
	c.draw_circle(p+axis*4,1.2,GOLD)


static func _barrier(c:CanvasItem,dive,cam:Vector2,row:int,t:float)->void:
	# Solid rock already has a natural silhouette. A riveted steel-and-brass safety
	# catwalk spans only open shafts, anchoring cleanly into adjacent rock walls.
	var y := roundf(row * 20.0 - cam.y)
	var first := floori(cam.x / 20.0) - 1
	var deck_tex := _tex(TEX_BRIDGE_DECK)
	var anch_l := _tex(TEX_BRIDGE_ANCHOR_L)
	var anch_r := _tex(TEX_BRIDGE_ANCHOR_R)
	var glow_tex := _tex(TEX_SOFT_GLOW)
	var orb_tex := _tex(TEX_LOOT_GLOW)
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	var amber_col := GOLD.lerp(CREAM, 0.35 + 0.35 * pulse)
	var deck_h := 10.0
	var deck_y := y - 0.5
	var anch_sz := 15.5
	# Pass 1: seamless riveted girder deck spans + traveling pulse glint
	for x in range(first, first + 27):
		if dive.cave.solid(x, row) or dive.cave.solid(x, row - 1):
			continue
		var px := roundf(float(x) * 20.0 - cam.x)
		if deck_tex != null:
			var half_w := float(deck_tex.get_width()) * 0.5
			var src_x := 0.0 if posmod(x, 2) == 0 else half_w
			var src_rect := Rect2(src_x, 0.0, half_w, float(deck_tex.get_height()))
			c.draw_texture_rect_region(deck_tex, Rect2(px, deck_y, 20.0, deck_h), src_rect, Color.WHITE)
		# Subtle traveling pressure-rail glint along the top safety strip
		if orb_tex != null:
			var wave := fposmod(t * 2.2 - float(x) * 0.35, 3.0)
			if wave < 1.0:
				var gx := px + wave * 20.0
				var ga := sin(wave * PI) * 0.55
				c.draw_texture_rect(orb_tex, Rect2(gx - 4.0, y - 1.5, 8.0, 4.0), false, Color(amber_col.r, amber_col.g, amber_col.b, ga))
	# Pass 2: heavy bolted wall-mount brackets & pulsing amber pressure-lock lamps where deck meets rock
	for x in range(first, first + 27):
		if dive.cave.solid(x, row) or dive.cave.solid(x, row - 1):
			continue
		var px := roundf(float(x) * 20.0 - cam.x)
		if dive.cave.solid(x - 1, row) or dive.cave.solid(x - 1, row - 1):
			if anch_l != null:
				c.draw_texture_rect(anch_l, Rect2(px - 1.5, y - 2.0, anch_sz, anch_sz), false, Color.WHITE)
			var rivet_l := Vector2(px + 4.3, y + 4.0)
			if glow_tex != null:
				var gsz := 11.0 + 3.0 * pulse
				c.draw_texture_rect(glow_tex, Rect2(rivet_l - Vector2.ONE * gsz * 0.5, Vector2.ONE * gsz), false, Color(amber_col.r, amber_col.g, amber_col.b, 0.34 + 0.16 * pulse))
			if orb_tex != null:
				var osz := 4.8 + 1.2 * pulse
				c.draw_texture_rect(orb_tex, Rect2(rivet_l - Vector2.ONE * osz * 0.5, Vector2.ONE * osz), false, Color(amber_col.r, amber_col.g, amber_col.b, 0.80))
		if dive.cave.solid(x + 1, row) or dive.cave.solid(x + 1, row - 1):
			if anch_r != null:
				c.draw_texture_rect(anch_r, Rect2(px + 20.0 - anch_sz + 1.5, y - 2.0, anch_sz, anch_sz), false, Color.WHITE)
			var rivet_r := Vector2(px + 15.7, y + 4.0)
			if glow_tex != null:
				var gsz := 11.0 + 3.0 * pulse
				c.draw_texture_rect(glow_tex, Rect2(rivet_r - Vector2.ONE * gsz * 0.5, Vector2.ONE * gsz), false, Color(amber_col.r, amber_col.g, amber_col.b, 0.34 + 0.16 * pulse))
			if orb_tex != null:
				var osz := 4.8 + 1.2 * pulse
				c.draw_texture_rect(orb_tex, Rect2(rivet_r - Vector2.ONE * osz * 0.5, Vector2.ONE * osz), false, Color(amber_col.r, amber_col.g, amber_col.b, 0.80))


static func _pollen(c: CanvasItem,at: Vector2,t: float) -> void:
	# Layered glowing toxic pollen spores + soft breathing hazard ring (zero draw_rect/draw_circle).
	var ring_pulse := 0.5 + 0.5 * sin(t * 2.4)
	_draw_tex(c, TEX_SHOCK_RING, at, 36.0 + 4.0 * ring_pulse, Color(LIME.r, LIME.g, LIME.b, 0.16 + 0.08 * ring_pulse), t * 0.6)
	for i in 8:
		var u := fposmod(0.24 * t + float(i) * 0.27, 1.0)
		var x := float((i * 37) % 84) - 42.0 + 4.0 * sin(float(i) * 1.4 + t * 2.0)
		if absf(x) < 12.0:
			x += (1.0 if x >= 0.0 else -1.0) * 10.0
		var p := at + Vector2(x, 20.0 - 46.0 * u)
		var opacity := sin(u * PI)
		var sz := 9.0 + 5.5 * sin(u * PI) + float(i % 2) * 2.5
		_draw_tex(c, TEX_POLLEN_SPORE, p, sz, Color(1.0, 1.0, 1.0, 0.85 * opacity), t * 0.8 + float(i))


static func _storm(c: CanvasItem,rig: Outfit,at: Vector2,cam: Vector2,t: float) -> void:
	var target := rig.target - cam
	if rig.flash > 0.0:
		# 4-layer vertical forked lightning strike anchored cleanly onto target.
		var fade := clampf(rig.flash / 0.26, 0.18, 1.0)
		var frame := posmod(int(floor(t * 24.0)) + int(floor((0.26 - rig.flash) * 24.0)), TEX_BOLTS.size())
		var bolt_path: String = TEX_BOLTS[frame]
		var alt_bolt_path: String = TEX_BOLTS[(frame + 1) % TEX_BOLTS.size()]
		var bolt_base := target + Vector2(0.0, 7.0)
		# Layer 1: wide violet corona bolt layer (1.35x, alpha 0.45)
		_draw_tex(c, bolt_path, bolt_base, 88.0, Color(0.76, 0.50, 1.0, 0.45 * fade), 0.0, Vector2(1.35, 1.04), true)
		# Layer 2: animated core bolt (24fps)
		_draw_tex(c, bolt_path, bolt_base, 86.0, Color(1.0, 1.0, 1.0, fade), 0.0, Vector2.ONE, true)
		# Layer 3: offset horizontally-flipped secondary branch bolt (0.72x)
		_draw_tex(c, alt_bolt_path, bolt_base + Vector2(6.0, -5.0), 80.0, Color(0.90, 0.96, 1.0, 0.82 * fade), 0.05, Vector2(-0.72, 0.94), true)
		# Layer 4: ground impact burst + expanding shockwave ring + scorch smoke cloud
		var expand := clampf(1.0 - rig.flash / 0.26, 0.0, 1.0)
		_draw_tex(c, TEX_SMOKE_0, target + Vector2(0.0, -2.0), 28.0 + expand * 18.0, Color(0.28, 0.22, 0.38, 0.62 * fade), t * 1.1)
		_draw_tex(c, TEX_SHOCK_RING, target, 24.0 + expand * 36.0, Color(0.74, 0.94, 1.0, 0.82 * fade), -t * 3.0)
		_draw_tex(c, TEX_IMPACT_BURST, target, 38.0 + 10.0 * (1.0 - expand), Color(1.0, 1.0, 1.0, fade), t * 5.2)
		return
	if not rig.charging():
		# Idle: 2 orbiting crackling orb sparks + subtle violet glow around the rod tip.
		var hub := at + Vector2(12.0, -10.0)
		var pulse := 0.5 + 0.5 * sin(t * 4.5)
		_draw_tex(c, TEX_SOFT_GLOW, hub, 18.0 + 4.0 * pulse, Color(LILAC.r, LILAC.g, LILAC.b, 0.30 + 0.12 * pulse))
		for k in 2:
			var ang := t * 3.2 + float(k) * PI
			var orb_pos := hub + Vector2(cos(ang) * 5.8, sin(ang) * 4.2)
			_draw_tex(c, TEX_ORB_SPARK, orb_pos, 9.5 + 1.5 * sin(t * 9.0 + float(k)), Color(1.0, 1.0, 1.0, 0.92), t * 4.8 + float(k))
		return
	# Warning / Charging: 4-layer storm telegraph (ZERO draw_arc/draw_line/draw_circle!)
	var r := Outfit.STRIKE_RADIUS
	var remaining := maxf(0.0, Outfit.PERIOD - rig.elapsed)
	var progress := clampf(1.0 - remaining / Outfit.WARNING, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(t * 10.0)
	# Layer 1: pulsing dark-violet ionized smoke halo
	_draw_tex(c, TEX_SMOKE_0, target, r * (2.6 + 0.25 * pulse), Color(0.32, 0.16, 0.58, 0.32 + 0.22 * progress), t * 0.9)
	# Layer 2: rotating lightning warning rune ring (r * 2.4)
	_draw_tex(c, TEX_WARN_RING, target, r * 2.4, Color(1.0, 1.0, 1.0, 0.72 + 0.26 * progress), t * (1.8 + 2.6 * progress))
	# Layer 3: contracting shockwave ring shifting lavender -> cyan -> amber-white in final 0.3s
	var ring_col := LILAC.lerp(Color("6ef2ff"), clampf(progress / 0.78, 0.0, 1.0))
	if remaining <= 0.3:
		ring_col = ring_col.lerp(Color("fff0ba"), clampf((0.3 - remaining) / 0.3, 0.0, 1.0))
	var contract_sz := lerpf(r * 2.85, r * 0.68, progress)
	_draw_tex(c, TEX_SHOCK_RING, target, contract_sz, Color(ring_col.r, ring_col.g, ring_col.b, 0.65 + 0.35 * progress), -t * (2.8 + 4.0 * progress))
	# Layer 4: 5 orbiting crackling orb spark motes spiraling inward
	var orbit_r := lerpf(r * 1.38, r * 0.28, progress)
	for k in 5:
		var ang := t * (3.6 + 4.4 * progress) + float(k) * (TAU / 5.0)
		var mote_pos := target + Vector2(cos(ang), sin(ang)) * orbit_r
		_draw_tex(c, TEX_ORB_SPARK, mote_pos, 9.0 + 3.5 * progress, Color(1.0, 1.0, 1.0, 0.85 + 0.15 * pulse), t * 6.0 + float(k))


static func _heat(c: CanvasItem,rig: Outfit,at: Vector2,t: float) -> void:
	# Rising layered heat shimmer plumes on both sides + contracting thermal ring when charging.
	for side in [-1, 1]:
		for i in 3:
			var u := fposmod(t * 0.78 + float(i) / 3.0 + (0.17 if side > 0 else 0.0), 1.0)
			var p := at + Vector2(float(side) * (13.0 + float(i) * 3.2 + sin(t * 6.0 + float(i)) * 2.0), 14.0 - u * 26.0)
			var alpha := sin(u * PI) * 0.88
			var sz := 11.0 + 7.0 * u
			_draw_tex(c, TEX_HEAT_PLUME, p, sz, Color(1.0, 0.90, 0.72, alpha), sin(t * 4.0 + float(i)) * 0.12)
	if rig.charging():
		var remaining := maxf(0.0, Outfit.PERIOD - rig.elapsed)
		var progress := clampf(1.0 - remaining / Outfit.WARNING, 0.0, 1.0)
		var heat_col := CORAL.lerp(Color("ffe69c"), progress * progress)
		var sz := lerpf(48.0, 26.0, progress)
		_draw_tex(c, TEX_SHOCK_RING, at, sz, Color(heat_col.r, heat_col.g, heat_col.b, 0.62 + 0.34 * progress), t * (2.6 + 3.2 * progress))

