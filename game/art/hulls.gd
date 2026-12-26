extends RefCounted
## Five side-view ships. Portraits are the eight approved poses. Gameplay uses
## a separate set with 24 stages, empty booths, working engines and two apron
## layouts. Holding only the active gameplay atlas keeps texture use bounded.
const Interior = preload("res://game/food/interior.gd")
const Craft = preload("res://game/art/vista_craft.gd")
const WAKE = preload("res://game/art/hulls/wake.png")
const GALLERY := [
	preload("res://game/art/hulls/F01.png"), preload("res://game/art/hulls/F02.png"),
	preload("res://game/art/hulls/F03.png"), preload("res://game/art/hulls/F04.png"),
	preload("res://game/art/hulls/F05.png")
]
const V23_SHIPS := [
	preload("res://game/art/v23/ships/ship_0.png"), preload("res://game/art/v23/ships/ship_1.png"),
	preload("res://game/art/v23/ships/ship_2.png"), preload("res://game/art/v23/ships/ship_3.png"),
	preload("res://game/art/v23/ships/ship_4.png")
]
const V23_SHIPS_FLY := [
	preload("res://game/art/v23/ships/ship_0_fly.png"), preload("res://game/art/v23/ships/ship_1_fly.png"),
	preload("res://game/art/v23/ships/ship_2_fly.png"), preload("res://game/art/v23/ships/ship_3_fly.png"),
	preload("res://game/art/v23/ships/ship_4_fly.png")
]
const V23_SHIPS_GEAR := [
	preload("res://game/art/v23/ships/ship_0_gear.png"), preload("res://game/art/v23/ships/ship_1_gear.png"),
	preload("res://game/art/v23/ships/ship_2_gear.png"), preload("res://game/art/v23/ships/ship_3_gear.png"),
	preload("res://game/art/v23/ships/ship_4_gear.png")
]
const V23_SHIPS_BAY := [
	preload("res://game/art/v23/ships/ship_0_bay.png"), preload("res://game/art/v23/ships/ship_1_bay.png"),
	preload("res://game/art/v23/ships/ship_2_bay.png"), preload("res://game/art/v23/ships/ship_3_bay.png"),
	preload("res://game/art/v23/ships/ship_4_bay.png")
]
# Pixel-measured belly bay pivot V and upward retraction travel (fraction of ship_h)
const V23_GEAR_BAY_V := [0.7305, 0.8047, 0.7051, 0.7773, 0.832]
const V23_GEAR_TRAVEL := [0.0568, 0.0391, 0.072, 0.0391, 0.0391]
const CELL := Vector2(576, 256)
const ANCHOR := Vector2(340, 238)
const LAST := 23
const OPEN_ORIGIN := Vector2(2880, 768)
const CENTERS := [Vector2(340, 128), Vector2(306, 121), Vector2(318, 119), Vector2(304, 119), Vector2(325, 112)]
const TRAILS := [
	[Vector4(150, 102, 98, 12), Vector4(150, 125, 98, 12)],
	[Vector4(110, 111, 86, 17)],
	[Vector4(91, 75, 61, 14), Vector4(91, 112, 61, 14)],
	[Vector4(125, 119, 74, 8), Vector4(125, 139, 74, 8)],
	[Vector4(106, 89, 80, 8), Vector4(106, 103, 80, 8), Vector4(133, 153, 79, 14)]
]
const LIFT := [
	Vector4(294, 357, 199, 13), Vector4(232, 427, 200, 13), Vector4(274, 343, 195, 18),
	Vector4(291, 361, 205, 12), Vector4(275, 380, 196, 16)
]
const GLASS := [Vector2(396, 78), Vector2(492, 92), Vector2(389, 68), Vector2(460, 87), Vector2(440, 87)]
const LIGHTS := [Vector2(500, 151), Vector2(452, 144), Vector2(402, 144), Vector2(462, 147), Vector2(485, 141)]
const INK := Color("0a142b")
const CREAM := Color("fff2d1")
const GOLD := Color("ffc468")
const MINT := Color("68f5ef")
const CORAL := Color("ff6342")
static var _active := -1
static var _sheet: Texture2D

var c: CanvasItem
var p: Vector2
var t: float
var f: int
var unit: float
var hull: int
var atlas: Texture2D


static func selected() -> int:
	# The standalone art review can also use this script with no autoload.
	var tree := Engine.get_main_loop() as SceneTree
	var game := tree.root.get_node_or_null("Game") if tree != null else null
	if game == null:
		return 0
	var run: Dictionary = game.s
	return clampi(int(run.get("hull", 0)), 0, 4)


static func cabin(style: int) -> Rect2:
	return Interior.CABINS[clampi(style, 0, 4)]


static func preview(canvas: CanvasItem, style: int, area: Rect2, _deployment := 1.0) -> void:
	var index := clampi(style, 0, 4)
	var tex: Texture2D = V23_SHIPS[index]
	var sz := tex.get_size()
	var factor := minf(area.size.x / sz.x, area.size.y / sz.y)
	if factor <= 0.0:
		return
	var span := sz * factor
	canvas.draw_texture_rect(tex, Rect2((area.get_center() - span * 0.5).round(), span), false)


static func _texture(style: int) -> Texture2D:
	if _active != style or _sheet == null:
		_sheet = load("res://game/art/hulls/F%02d-live.png" % (style + 1))
		_active = style
	return _sheet


static func counter(canvas: CanvasItem, style: int, area: Rect2) -> void:
	# Restore the matching apron over moving feet, retaining the canopy,
	# glasswork and plating unique to this ship.
	var room := cabin(style)
	var top: int = Interior.DECK[style]
	var dest := area
	dest.position.y += top * area.size.y / room.size.y
	dest.size.y -= dest.position.y - area.position.y
	room.position += OPEN_ORIGIN + Vector2(0, top)
	room.size.y -= top
	canvas.draw_texture_rect_region(_texture(style), Rect2(dest.abs().position, dest.size), room)


func _init(canvas: CanvasItem, base: Vector2, time: float, facing: int, scale_factor: float, style: int) -> void:
	c = canvas
	p = base
	t = time
	f = -1 if facing < 0 else 1
	unit = scale_factor
	hull = clampi(style, 0, 4)
	atlas = _texture(hull)


func _at(x: float, y: float) -> Vector2:
	return p + (Vector2(x, y) - ANCHOR) * Vector2(f, 1) * unit


func _part(texture: Texture2D, src: Rect2, x: float, y: float, w: float, h: float, color := Color.WHITE) -> void:
	var start := _at(x + w if f < 0 else x, y)
	c.draw_texture_rect_region(texture, Rect2(start, Vector2(w * f, h) * unit), src, color)


func _tile(x: float, y: float, w: float, h: float, color: Color) -> void:
	c.draw_rect(Rect2(_at(x + w if f < 0 else x, y), Vector2(w, h) * unit), color)


func _shine(x: float, y: float, r: int, color: Color) -> void:
	_tile(x - r, y, r * 2 + 1, 1, color)
	_tile(x, y - r, 1, r * 2 + 1, color)
	_tile(x, y, 1, 1, CREAM)


const EXHAUST_H := [
	preload("res://game/art/v23/vfx/exhaust_h_0.png"),
	preload("res://game/art/v23/vfx/exhaust_h_1.png"),
]
const EXHAUST_V := [
	preload("res://game/art/v23/vfx/exhaust_v_0.png"),
	preload("res://game/art/v23/vfx/exhaust_v_1.png"),
]
const EMBER_TEXS := [
	preload("res://game/art/v41/vfx/ember_spark_0.png"),
	preload("res://game/art/v41/vfx/ember_spark_1.png"),
	preload("res://game/art/v41/vfx/ember_spark_2.png"),
	preload("res://game/art/v41/vfx/ember_spark_3.png"),
]
# Exact pixel-measured thruster coordinates [u, v, diameter_ratio] on ship_0..4.png (1024x512)
const V23_NOZZLES := [
	[[0.043, 0.469, 0.116], [0.043, 0.645, 0.116]],                         # 0: 胡椒号 (twin rear bells)
	[[0.078, 0.630, 0.068], [0.070, 0.696, 0.086], [0.085, 0.764, 0.066]],  # 1: 银鳍号 (sleek triple ion nacelles)
	[[0.039, 0.402, 0.130], [0.114, 0.668, 0.116]],                         # 2: 炉心号 (twin heavy forge engines)
	[[0.043, 0.613, 0.104], [0.057, 0.746, 0.104]],                         # 3: 星帆号 (twin starlight nacelles)
	[[0.061, 0.523, 0.104], [0.043, 0.656, 0.132], [0.061, 0.789, 0.104]],  # 4: 深渊巨鲸号 (triple dreadnought drives)
]
const V23_VTOL := [
	[[0.356, 0.754, 0.066], [0.627, 0.758, 0.066]], # 0: 胡椒号
	[[0.340, 0.855, 0.058], [0.680, 0.855, 0.058]], # 1: 银鳍号
	[[0.420, 0.773, 0.072], [0.676, 0.773, 0.072]], # 2: 炉心号
	[[0.376, 0.791, 0.064], [0.679, 0.785, 0.064]], # 3: 星帆号
	[[0.415, 0.828, 0.070], [0.701, 0.824, 0.070]], # 4: 深渊巨鲸号
]
# [outer_glow_color, plume_tint, spark_color, smoke_color]
const V23_PLUME_PAL := [
	[Color("ff9e44"), Color("ffffff"), Color("ffe37a"), Color("ffd4b0")], # 0: warm plasma-gold
	[Color("44dcff"), Color("dcf8ff"), Color("9efcff"), Color("c8ecff")], # 1: ice-cyan ion
	[Color("ff6a26"), Color("fff0dc"), Color("ffcf5c"), Color("ffb996")], # 2: furnace amber
	[Color("4cf0d8"), Color("e6fffb"), Color("ffe88c"), Color("d0f5f0")], # 3: solar-teal
	[Color("48b2ff"), Color("e2f4ff"), Color("ffd46c"), Color("bfd8f5")], # 4: hyperdrive azure
]


func _engines(power: float, gear: float, damaged: bool, vertical: bool,
		ship_x: float, ship_y: float, ship_w: float, ship_h: float) -> void:
	var pal: Array = V23_PLUME_PAL[hull]
	var glow_col: Color = pal[0]
	var plume_tint: Color = pal[1]
	var spark_col: Color = pal[2]
	var smoke_col: Color = pal[3]
	var burn := power * (0.58 + 0.28 * sin(t * 18.0) if damaged else 1.0)
	var frame := posmod(floori(t * 14.0), 2)
	var h_tex: Texture2D = EXHAUST_H[frame]
	var h_alt: Texture2D = EXHAUST_H[1 - frame]
	var v_tex: Texture2D = EXHAUST_V[frame]
	var nozzles: Array = V23_NOZZLES[hull]

	# === A. Rear Main Thrusters (5 volumetric particle layers aligned to exact nozzle bells) ===
	for ni in nozzles.size():
		var nz: Array = nozzles[ni]
		var nx := ship_x + ship_w * float(nz[0])
		var ny := ship_y + ship_h * float(nz[1])
		var diam := ship_h * float(nz[2])
		var jitter := 0.90 + 0.14 * sin(t * 23.0 + float(ni) * 2.1)
		var plume_h := diam * lerpf(1.25, 1.78, burn) * (0.94 + 0.08 * cos(t * 19.0 + float(ni)))
		var plume_w := plume_h * 2.08 * lerpf(0.72, 1.24, burn) * jitter

		# Layer 1: Wide outer nozzle bloom & plasma heat-haze halo
		var bloom_p := _at(nx - plume_w * 0.16, ny)
		var bloom_rx := plume_w * 0.58 * unit
		var bloom_ry := plume_h * 0.82 * unit
		c.draw_texture_rect(SOFT_GLOW, Rect2(bloom_p - Vector2(bloom_rx, bloom_ry), Vector2(bloom_rx * 2.0, bloom_ry * 2.0)), false, Color(glow_col, 0.36 * burn))

		# Layer 2: Multi-layered billowing exhaust vapor clouds streaming rearward
		for si in 6:
			var age := fposmod(t * 2.4 + float(si) / 6.0 + float(ni) * 0.29, 1.0)
			var sx := nx - plume_w * (0.28 + age * 1.18)
			var sy := ny + sin(age * 7.5 + float(si) * 2.1 + float(ni)) * diam * (0.28 + age * 0.55)
			var sw := diam * (0.68 + age * 1.65)
			var stex: Texture2D = SMOKE_TEXS[(si + ni) % SMOKE_TEXS.size()]
			var sh := sw * (float(stex.get_height()) / maxf(1.0, float(stex.get_width())))
			var sp := _at(sx, sy)
			var ssz := Vector2(sw, sh) * unit
			var sa := sin(pow(age, 0.65) * PI) * 0.34 * burn
			c.draw_texture_rect(stex, Rect2(sp - ssz * 0.5, ssz), false, Color(smoke_col.lerp(glow_col, (1.0 - age) * 0.45), sa))

		# Layer 3: Primary crisp Hi-Bit shock-diamond jet plume anchored flush to nozzle rim
		var tuck := diam * 0.24
		_part(h_tex, Rect2(Vector2.ZERO, h_tex.get_size()), nx - plume_w + tuck, ny - plume_h * 0.5, plume_w, plume_h, Color(plume_tint, 0.96))

		# Layer 4: Tighter white-hot inner plasma core & nozzle mouth flare
		var core_w := plume_w * 0.66
		var core_h := plume_h * 0.66
		_part(h_alt, Rect2(Vector2.ZERO, h_alt.get_size()), nx - core_w + tuck * 0.85, ny - core_h * 0.5, core_w, core_h, Color(1.0, 1.0, 1.0, 0.72 * burn))
		var mouth_p := _at(nx + tuck * 0.15, ny)
		var mr := diam * 0.56 * unit
		c.draw_texture_rect(SOFT_GLOW, Rect2(mouth_p - Vector2(mr, mr), Vector2(mr * 2.0, mr * 2.0)), false, Color("e6ffff", 0.55 * burn))

		# Layer 5: High-velocity streaking ion/ember sparks shooting aft (commercial ember sprites!)
		for ki in 7:
			var ku := fposmod(t * 3.6 + float(ki) / 7.0 + float(ni) * 0.43, 1.0)
			var spread := sin(float(ki) * 3.7 + float(ni) * 1.9)
			var kx := nx - plume_w * (0.14 + ku * 1.48)
			var ky := ny + spread * diam * (0.20 + ku * 0.72)
			var ka := (1.0 - ku) * 0.94 * burn
			var kcol := Color(spark_col if ki % 2 == 0 else Color("a8faff"), ka)
			var p0 := _at(kx, ky)
			var etex: Texture2D = EMBER_TEXS[2 if ki % 2 == 0 else 3]
			var esz := maxf(3.0, (9.5 - ku * 4.8) * unit)
			c.draw_texture_rect(etex, Rect2(p0 - Vector2(esz * 0.5, esz * 0.5), Vector2(esz, esz)), false, kcol)

	# === B. Ventral VTOL Lift Thrusters (aligned to exact belly ports during retract/hover/takeoff) ===
	if not vertical:
		return
	var vtols: Array = V23_VTOL[hull]
	for vi in vtols.size():
		var vt: Array = vtols[vi]
		var vx := ship_x + ship_w * float(vt[0])
		var vy := ship_y + ship_h * float(vt[1])
		var v_diam := ship_w * float(vt[2])
		var v_jit := 0.92 + 0.12 * sin(t * 25.0 + float(vi) * 2.7)
		var vw := v_diam * lerpf(1.05, 1.42, burn)
		var vh := minf(vw * 2.15 * lerpf(0.65, 1.18, burn) * v_jit, maxf(16.0, (ANCHOR.y + 38.0 - vy) * (1.0 - gear * 0.45)))

		# VTOL outer aura
		var vb_p := _at(vx, vy + vh * 0.25)
		var vb_r := Vector2(vw * 0.95, vh * 0.72) * unit
		c.draw_texture_rect(SOFT_GLOW, Rect2(vb_p - vb_r, vb_r * 2.0), false, Color(glow_col, 0.34 * burn))

		# VTOL billowing ground-wash vapor puffs spreading laterally across the pad!
		for si in 5:
			var age := fposmod(t * 2.6 + float(si) / 5.0 + float(vi) * 0.33, 1.0)
			var side := -1.0 if (si + vi) % 2 == 0 else 1.0
			var sx := vx + side * age * v_diam * 1.85
			var sy := vy + vh * (0.45 + age * 0.62) - age * 3.0
			var sw := v_diam * (0.52 + age * 1.15)
			var stex: Texture2D = SMOKE_TEXS[(si + vi * 2) % SMOKE_TEXS.size()]
			var sh := sw * (float(stex.get_height()) / maxf(1.0, float(stex.get_width())))
			var sp := _at(sx, sy)
			var ssz := Vector2(sw, sh) * unit
			var sa := sin(pow(age, 0.6) * PI) * 0.30 * burn
			c.draw_texture_rect(stex, Rect2(sp - ssz * 0.5, ssz), false, Color(smoke_col, sa))

		# Crisp Hi-Bit vertical VTOL plume seated cleanly at belly port
		_part(v_tex, Rect2(Vector2.ZERO, v_tex.get_size()), vx - vw * 0.5, vy - v_diam * 0.18, vw, vh, Color(plume_tint, 0.94))
		# Bright belly mouth core glow
		var vm_p := _at(vx, vy + 1.0)
		var vmr := v_diam * 0.50 * unit
		c.draw_texture_rect(SOFT_GLOW, Rect2(vm_p - Vector2(vmr, vmr), Vector2(vmr * 2.0, vmr * 2.0)), false, Color("eaffff", 0.50 * burn))

		# Downward + ground-rebound spark particles (commercial ember sprites)
		for ki in 5:
			var ku := fposmod(t * 3.4 + float(ki) / 5.0 + float(vi) * 0.51, 1.0)
			var sp_dir := sin(float(ki) * 2.9 + float(vi))
			var kx := vx + sp_dir * v_diam * (0.22 + ku * 1.25)
			var ky := vy + ku * vh * 1.08
			var ka := (1.0 - ku) * 0.90 * burn
			var vp := _at(kx, ky)
			var etex: Texture2D = EMBER_TEXS[(ki + vi) % EMBER_TEXS.size()]
			var esz := maxf(2.6, (7.6 - ku * 3.6) * unit)
			c.draw_texture_rect(etex, Rect2(vp - Vector2(esz * 0.5, esz * 0.5), Vector2(esz, esz)), false, Color(spark_col, ka))


func _smoke(ship_x: float, ship_y: float, ship_w: float, ship_h: float) -> void:
	var nz: Array = V23_NOZZLES[hull][0]
	var nx := ship_x + ship_w * float(nz[0])
	var ny := ship_y + ship_h * float(nz[1])
	for i in 6:
		var age := fposmod(t * .81 + i / 6.0, 1.0)
		var width := 20.0 + roundf(age * 62.0)
		var sx := nx - roundf(age * 195.0)
		var sy := ny - roundf(age * (68.0 + sin(t * 2.0) * 24.0))
		var stex: Texture2D = SMOKE_TEXS[i % SMOKE_TEXS.size()]
		var sh := width * (float(stex.get_height()) / maxf(1.0, float(stex.get_width())))
		var sp := _at(sx, sy)
		var ssz := Vector2(width, sh) * unit
		c.draw_texture_rect(stex, Rect2(sp - ssz * 0.5, ssz), false, Color(0.55, 0.52, 0.58, (1.0 - age) * 0.72))
	for i in 12:
		var age := fposmod(t * 1.72 + i / 12.0, 1.0)
		var sx := nx - age * (74.0 + 20.0 * (i % 6))
		var sy := ny + sin(i * 2.1) * age * 62.0 - age * 22.0
		var ep := _at(sx, sy)
		var etex: Texture2D = EMBER_TEXS[i % EMBER_TEXS.size()]
		var esz := maxf(3.0, (9.2 - age * 4.4) * unit)
		c.draw_texture_rect(etex, Rect2(ep - Vector2(esz * 0.5, esz * 0.5), Vector2(esz, esz)), false, Color(1.0, 0.72 + 0.24 * age, 0.45, (1.0 - age) * 0.96))


func _surface_details(damaged: bool, open: float) -> void:
	var glass: Vector2 = GLASS[hull]
	var light: Vector2 = LIGHTS[hull]
	var pulse := .5 + .4 * sin(t * 3)
	_part(Craft.ATLAS, Rect2(133 if damaged else 169, 304, 32, 32), light.x - 16, light.y - 16, 32, 32, Color(1, 1, 1, pulse))
	if damaged:
		for segment in [Vector4(0,-8,-8,0), Vector4(-8,0,2,8), Vector4(-8,0,-18,-5)]:
			var a := glass + Vector2(segment.x, segment.y)
			var b := glass + Vector2(segment.z, segment.w)
			c.draw_line(_at(a.x, a.y), _at(b.x, b.y), CREAM, maxf(.5, 2 * unit))
	elif hull != 3:
		var glint := fposmod(t + hull * .6, 7.4)
		if glint < 1.3:
			var x := glass.x - 19 + roundf(glint * 32)
			c.draw_line(_at(x,glass.y-5), _at(x-10,glass.y+6), Color("d5ffff88"), 2.5 * unit)
	if open <= .4:
		return
	match hull:
		0:
			if sin(t * 3) > 0:
				_shine(294,55,3, GOLD)
		1:
			for j in range(5):
				var age := fposmod(t * .38 + j / 5.0, 1.0)
				var x := 366 + j * 5 + roundi(sin(t * 3 + j) * 4)
				var y := 44 - roundi(age * 38)
				var tint := Color(MINT, 1.0 - age)
				_tile(x, y, 2, 1, tint)
				_tile(x - 1, y + 1, 1, 2, tint)
				_tile(x + 2, y + 1, 1, 2, tint)
				_tile(x, y + 3, 2, 1, tint)
		2:
			for j in range(9):
				var age := fposmod(t * .7 + j / 9.0, 1.0)
				var x := (117 if j % 2 else 161) + roundi(sin(j * 7 + t) * age * 19)
				_tile(x, 41 - roundi(age * 36), 2, 3, Color(GOLD if j % 3 else CORAL, 1 - age))
		3:
			for pt: Vector3 in [Vector3(224,24,1), Vector3(475,44,-1), Vector3(87,101,1)]:
				var x := pt.x + roundi(10 * sin(t * 2.3 + pt.x))
				var y := pt.y + roundi(5 * cos(t * 3.2 + pt.y))
				var flap := 3 if floori(t * 18) % 2 else 1
				_tile(x-4, y-flap-2, 4, 4, MINT)
				_tile(x+1, y-flap-3, 4, 5, CREAM)
				_tile(x-5, y-2, 11, 5, INK)
				_tile(x-4, y-1, 9, 3, GOLD)
				_tile(x-1, y-2, 2, 5, INK)
				_tile(x + 2 * pt.z, y-1, 1, 2, INK)
		4:
			for q in [Vector2(341,36), Vector2(422,48), Vector2(164,23), Vector2(537,116)]:
				if sin(q.x + t * 3.2) > .58:
					_shine(q.x, q.y, 3, GOLD)


func _dock(level: int, openness: float, live: bool) -> void:
	if level <= 0 or openness < .72:
		return
	var ready := smoothstep(.72, 1, openness)
	# A separate upper lift takes the second shuttle on the Polar Dawn.
	if hull == 4 and level > 1:
		var u := 1.0 - ready
		Craft.tender(c, _at(57 - 270*u*u, 100 - 180*u), t, f, minf(1, u * 3), 2 * unit, 1)
	if live:
		return
	var phase := fposmod(t + 5.8, 16.0)
	var cycle := 1 - smoothstep(0,2.2,phase) + smoothstep(13.8,16,phase)
	var departure := 1.0 - ready
	var berth: Vector2 = Interior.BERTH[hull]
	var x := berth.x - 90 * cycle - 694 * departure * departure
	var y := berth.y - 71 * sqrt(cycle) - 326 * departure
	var thrust := minf(1, maxf(cycle, departure) * 4)
	Craft.tender(c, _at(x,y), t, f, thrust, 2 * unit, 1 if hull == 1 else 0)
	if phase > 2.45 and phase < 13.35 and ready > .995:
		var walk := smoothstep(2.45,5.65,phase) - smoothstep(10.15,13.35,phase)
		if walk < .99:
			var cx := lerpf(berth.x + 40, cabin(hull).position.x - 4, walk)
			var dir := f if phase < 8.0 else -f
			var at := _at(cx - 12 * f, berth.y - 16)
			var step := posmod(floori(t * 9.0), 4)
			c.draw_texture_rect_region(Craft.ATLAS, Rect2(at, Vector2(24 * dir, 32) * unit), Rect2(392 + 28 * step, 0, 24, 32))


const SMOKE_TEXS := [
	preload("res://game/art/v23/vfx/smoke_0.png"),
	preload("res://game/art/v23/vfx/smoke_1.png"),
	preload("res://game/art/v23/vfx/smoke_2.png"),
	preload("res://game/art/v23/vfx/smoke_3.png"),
]
const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")
# Pixel-verified fuselage contour knots [u, v_top, v_bot] strictly inside each defringed ship_0..4.png silhouette
const V23_SHEEN_BAND := [
	[[0.16, 0.36, 0.70], [0.35, 0.35, 0.72], [0.65, 0.35, 0.72], [0.85, 0.39, 0.70], [0.94, 0.52, 0.65]], # 0: 胡椒号
	[[0.15, 0.58, 0.77], [0.35, 0.55, 0.80], [0.58, 0.59, 0.79], [0.80, 0.64, 0.77], [0.93, 0.69, 0.72]], # 1: 银鳍号
	[[0.16, 0.36, 0.70], [0.40, 0.39, 0.71], [0.66, 0.37, 0.73], [0.84, 0.44, 0.72], [0.93, 0.60, 0.73]], # 2: 炉心号
	[[0.16, 0.56, 0.76], [0.38, 0.49, 0.78], [0.62, 0.56, 0.79], [0.82, 0.59, 0.76], [0.93, 0.66, 0.72]], # 3: 星帆号
	[[0.18, 0.48, 0.78], [0.40, 0.46, 0.80], [0.62, 0.54, 0.81], [0.82, 0.53, 0.79], [0.93, 0.55, 0.61]], # 4: 深渊巨鲸号
]
# Exact pixel-measured cockpit canopy glass bounds [u0, v0, u1, v1] on ship_0..4.png
const V23_CANOPY := [
	[0.795, 0.355, 0.895, 0.465], # 0: 胡椒号 rounded nose dome
	[0.385, 0.530, 0.595, 0.605], # 1: 银鳍号 sleek interceptor canopy
	[0.822, 0.476, 0.892, 0.522], # 2: 炉心号 amber bridge visor
	[0.755, 0.575, 0.895, 0.660], # 3: 星帆号 golden forward canopy
	[0.330, 0.338, 0.408, 0.382], # 4: 深渊巨鲸号 upper observation dome
]
# Exact pixel-verified tailfin / roof mast navigation beacon LED positions [u, v] on ship_0..4.png
const V23_BEACON := [
	[0.095, 0.140], # 0: 胡椒号 tailfin tip
	[0.072, 0.390], # 1: 银鳍号 swept dorsal fin tip
	[0.175, 0.222], # 2: 炉心号 forge fin tip
	[0.135, 0.448], # 3: 星帆号 tailfin tip
	[0.278, 0.265], # 4: 深渊巨鲸号 dorsal mast antenna tip
]


func _motion_enabled() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var game_node := tree.root.get_node_or_null("Game") if tree else null
	return game_node == null or bool(game_node.settings.motion)


func _sample_fuselage_v(u: float) -> Vector2:
	var knots: Array = V23_SHEEN_BAND[hull]
	var n := knots.size()
	if u <= float(knots[0][0]):
		return Vector2(float(knots[0][1]), float(knots[0][2]))
	if u >= float(knots[n - 1][0]):
		return Vector2(float(knots[n - 1][1]), float(knots[n - 1][2]))
	for i in range(n - 1):
		var u0 := float(knots[i][0])
		var u1 := float(knots[i + 1][0])
		if u >= u0 and u <= u1:
			var frac := (u - u0) / maxf(0.0001, u1 - u0)
			return Vector2(
				lerpf(float(knots[i][1]), float(knots[i + 1][1]), frac),
				lerpf(float(knots[i][2]), float(knots[i + 1][2]), frac)
			)
	return Vector2(0.45, 0.72)


func _draw_hull_sheen_band(ship_x: float, ship_y: float, ship_w: float, ship_h: float,
		center_u: float, half_w_u: float, slant_u: float, col: Color, peak_alpha: float) -> void:
	if peak_alpha <= 0.004:
		return
	var knots: Array = V23_SHEEN_BAND[hull]
	var u_min := float(knots[0][0])
	var u_max := float(knots[knots.size() - 1][0])
	var slices := 6
	for si in slices:
		var f0 := float(si) / float(slices)
		var f1 := float(si + 1) / float(slices)
		var f_mid := (f0 + f1) * 0.5
		# Soft feather along top & bottom edges of fuselage so sheen dissolves organically into hull curvature
		var edge_a := sin(f_mid * PI) * peak_alpha
		if edge_a <= 0.004:
			continue
		var su0 := center_u + (0.5 - f0) * slant_u
		var su1 := center_u + (0.5 - f1) * slant_u
		var ul0 := clampf(su0 - half_w_u, u_min, u_max)
		var ur0 := clampf(su0 + half_w_u, u_min, u_max)
		var ul1 := clampf(su1 - half_w_u, u_min, u_max)
		var ur1 := clampf(su1 + half_w_u, u_min, u_max)
		if (ur0 - ul0) < 0.004 or (ur1 - ul1) < 0.004:
			continue
		var v_l0 := _sample_fuselage_v(ul0)
		var v_r0 := _sample_fuselage_v(ur0)
		var v_l1 := _sample_fuselage_v(ul1)
		var v_r1 := _sample_fuselage_v(ur1)
		var p00 := _at(ship_x + ship_w * ul0, ship_y + ship_h * lerpf(v_l0.x, v_l0.y, f0))
		var p10 := _at(ship_x + ship_w * ur0, ship_y + ship_h * lerpf(v_r0.x, v_r0.y, f0))
		var p11 := _at(ship_x + ship_w * ur1, ship_y + ship_h * lerpf(v_r1.x, v_r1.y, f1))
		var p01 := _at(ship_x + ship_w * ul1, ship_y + ship_h * lerpf(v_l1.x, v_l1.y, f1))
		c.draw_colored_polygon(PackedVector2Array([p00, p10, p11, p01]), Color(col, edge_a))


func _parked_idle_fx(ship_x: float, ship_y: float, ship_w: float, ship_h: float) -> void:
	if not _motion_enabled():
		return
	var warm_hull := hull in [0, 2]

	# 1. Gentle breathing idle pilot glow inside the thruster nozzles (warm amber or cool cyan)
	var pilot_outer := Color("ffab4c") if warm_hull else Color("66eef8")
	var pilot_core := Color("fff1cc") if warm_hull else Color("e6ffff")
	var nozzles: Array = V23_NOZZLES[hull]
	for ni in nozzles.size():
		var nz: Array = nozzles[ni]
		var nx := ship_x + ship_w * float(nz[0])
		var ny := ship_y + ship_h * float(nz[1])
		var diam := ship_h * float(nz[2])
		var breath := 0.56 + 0.44 * sin(t * 2.15 + float(ni) * 1.15 + float(hull) * 0.7)
		var np := _at(nx + diam * 0.04, ny)
		var rx := diam * 0.42 * unit
		var ry := diam * 0.50 * unit
		c.draw_texture_rect(SOFT_GLOW, Rect2(np - Vector2(rx, ry), Vector2(rx * 2.0, ry * 2.0)), false, Color(pilot_outer, 0.25 * breath))
		var crx := rx * 0.48
		var cry := ry * 0.50
		c.draw_texture_rect(SOFT_GLOW, Rect2(np - Vector2(crx, cry), Vector2(crx * 2.0, cry * 2.0)), false, Color(pilot_core, 0.34 * breath))

	# 2. Periodic soft diagonal metallic hull specular sheen / light sweep (流光) every 5.5s
	var sweep_cycle := fposmod(t + float(hull) * 1.15, 5.5)
	if sweep_cycle < 1.45:
		var u_raw := sweep_cycle / 1.45
		var u_ease := smoothstep(0.0, 1.0, u_raw)
		var env := sin(u_raw * PI)
		var sheen_col := Color("fff6e2") if warm_hull else Color("e6fbff")
		var sweep_u := lerpf(0.14, 0.96, u_ease)
		# Soft wide metallic glaze + narrow crisp inner specular glint
		_draw_hull_sheen_band(ship_x, ship_y, ship_w, ship_h, sweep_u, 0.044, 0.075, sheen_col, 0.13 * env)
		_draw_hull_sheen_band(ship_x, ship_y, ship_w, ship_h, sweep_u + 0.008, 0.015, 0.075, Color("ffffff"), 0.22 * env)

	# 3. Subtle warm glass shimmer glint gliding across the cockpit canopy
	var can: Array = V23_CANOPY[hull]
	var cu0 := float(can[0])
	var cv0 := float(can[1])
	var cu1 := float(can[2])
	var cv1 := float(can[3])
	var glint_cycle := fposmod(t + float(hull) * 1.7 + 2.2, 4.8)
	if glint_cycle < 1.15:
		var gu := glint_cycle / 1.15
		var ga := sin(gu * PI)
		var gx := lerpf(cu0 + (cu1 - cu0) * 0.14, cu1 - (cu1 - cu0) * 0.14, smoothstep(0.0, 1.0, gu))
		var g_span := (cu1 - cu0) * 0.16
		var p_top := _at(ship_x + ship_w * minf(cu1, gx + g_span), ship_y + ship_h * cv0)
		var p_bot := _at(ship_x + ship_w * maxf(cu0, gx - g_span), ship_y + ship_h * cv1)
		c.draw_line(p_top, p_bot, Color("fff7df", 0.36 * ga), maxf(1.2, 2.6 * unit), true)
		c.draw_line(p_top, p_bot, Color("ffffff", 0.44 * ga), maxf(0.6, 1.0 * unit), true)
		var gp_mid := p_top.lerp(p_bot, 0.34)
		var gr := 4.5 * unit
		c.draw_texture_rect(SOFT_GLOW, Rect2(gp_mid - Vector2(gr, gr), Vector2(gr * 2.0, gr * 2.0)), false, Color("fff4d4", 0.32 * ga))

	# 4. Tiny realistic blinking navigation beacon LED on the tailfin / roof mast
	var bc: Array = V23_BEACON[hull]
	var bp := _at(ship_x + ship_w * float(bc[0]), ship_y + ship_h * float(bc[1]))
	var b_cycle := fposmod(t + float(hull) * 0.65, 2.6)
	var b_flash := 0.0
	if b_cycle < 0.22:
		b_flash = sin((b_cycle / 0.22) * PI)
	elif b_cycle >= 0.34 and b_cycle < 0.52:
		b_flash = sin(((b_cycle - 0.34) / 0.18) * PI) * 0.72
	var led_a := 0.28 + 0.72 * b_flash
	var led_col := Color("ff7a52") if warm_hull else Color("6df6ff")
	var halo_r := (3.6 + 2.8 * b_flash) * unit
	c.draw_texture_rect(SOFT_GLOW, Rect2(bp - Vector2(halo_r, halo_r), Vector2(halo_r * 2.0, halo_r * 2.0)), false, Color(led_col, 0.42 * led_a))
	c.draw_circle(bp, maxf(0.85, 1.15 * unit), Color(led_col, 0.88 * led_a))
	if b_flash > 0.25:
		c.draw_circle(bp, maxf(0.5, 0.65 * unit), Color("ffffff", 0.92 * b_flash))


func _chimney_smoke(ship_x: float, ship_y: float, ship_w: float, ship_h: float) -> void:
	if not _motion_enabled():
		return
	var stacks: Array[Vector2] = []
	match hull:
		0: # F01 Pepper: curved brass chimney on upper-right roof
			stacks = [
				Vector2(ship_x + ship_w * (342.0 / 512.0), ship_y + ship_h * (52.0 / 256.0)),
			]
		1: # F02 Silverfin: dorsal exhaust dome vent
			stacks = [
				Vector2(ship_x + ship_w * (306.0 / 512.0), ship_y + ship_h * (98.0 / 256.0)),
			]
		2: # F03 Hearthcore: twin industrial dorsal vents
			stacks = [
				Vector2(ship_x + ship_w * (258.0 / 512.0), ship_y + ship_h * (86.0 / 256.0)),
				Vector2(ship_x + ship_w * (314.0 / 512.0), ship_y + ship_h * (86.0 / 256.0)),
			]
		3: # F04 Starsail: forward dorsal lounge vent
			stacks = [
				Vector2(ship_x + ship_w * (358.0 / 512.0), ship_y + ship_h * (128.0 / 256.0)),
			]
		4: # F05 Abyssal Whale: rear dorsal exhaust mast
			stacks = [
				Vector2(ship_x + ship_w * (146.0 / 512.0), ship_y + ship_h * (68.0 / 256.0)),
			]
	var warm_col := Color("ffe8cc") if hull in [0, 2] else Color("dff6ff")
	var shadow_col := Color("8d8aa6") if hull in [0, 2] else Color("7092b0")
	for si in stacks.size():
		var orig: Vector2 = stacks[si]
		# Warm vent aura right at chimney mouth
		var mouth_p := _at(orig.x, orig.y - 2.0)
		var g_r := 14.0 * unit
		c.draw_texture_rect(SOFT_GLOW, Rect2(mouth_p - Vector2(g_r, g_r), Vector2(g_r * 2.0, g_r * 2.0)), false, Color(GOLD if hull in [0, 2] else MINT, 0.22 + 0.08 * sin(t * 3.1 + float(si))))
		# 3-layer volumetric billowing smoke plumes: deep base shadow -> mid creamy plume -> sunlit rising curls
		var puff_count := 7 if hull in [0, 2] else 5
		for layer in 3:
			for i in puff_count:
				var rate := 0.26 + float(layer) * 0.07
				var u := fposmod(t * rate + float(i) / float(puff_count) + float(si) * 0.37 + float(layer) * 0.19, 1.0)
				var drift_x := -u * (52.0 + float(layer) * 14.0 + float(si) * 8.0) + sin(u * 5.2 + float(i) * 1.9 + t * 0.9) * (6.0 * u)
				var rise_y := -u * (54.0 + float(layer) * 16.0) - (1.0 - pow(1.0 - u, 2.0)) * 8.0
				var tex_idx := clampi(floori(u * 4.0) if layer > 0 else mini(3, 1 + floori(u * 3.0)), 0, 3)
				var stex: Texture2D = SMOKE_TEXS[tex_idx]
				var base_w := (14.0 + u * 34.0) * (1.14 if layer == 0 else (1.0 if layer == 1 else 0.78))
				var base_h := base_w * (float(stex.get_height()) / maxf(1.0, float(stex.get_width())))
				var alpha := sin(pow(u, 0.75) * PI) * (0.34 if layer == 0 else (0.56 if layer == 1 else 0.44))
				var col := shadow_col if layer == 0 else (warm_col if layer == 1 else Color("fffaf0"))
				var px := orig.x + drift_x + (3.0 if layer == 0 else (-2.5 if layer == 2 else 0.0))
				var py := orig.y + rise_y + (2.5 if layer == 0 else (-3.0 if layer == 2 else 0.0))
				var draw_pos := _at(px, py)
				var sz := Vector2(base_w, base_h) * unit
				c.draw_texture_rect(stex, Rect2(draw_pos - sz * 0.5, sz), false, Color(col, alpha))
		# Rising warm kitchen embers from chimney mouth (formal commercial ember sprites!)
		for e in 6:
			var eu := fposmod(t * 0.56 + float(e) / 6.0 + float(si) * 0.37, 1.0)
			var ex := orig.x - eu * 30.0 + sin(eu * 8.5 + float(e) * 2.1 + t * 1.1) * (4.0 + eu * 3.5)
			var ey := orig.y - 3.0 - eu * 44.0
			var ep := _at(ex, ey)
			var ea := sin(pow(eu, 0.72) * PI) * 0.94
			var etex: Texture2D = EMBER_TEXS[(e + si) % EMBER_TEXS.size()]
			var esz := maxf(3.2, (7.6 - eu * 3.4) * unit)
			var ecol := Color(1.0, 0.92, 0.76, ea) if e % 2 == 0 else Color(1.0, 0.78, 0.56, ea)
			if e % 2 == 0:
				var hr := esz * 0.85
				c.draw_texture_rect(SOFT_GLOW, Rect2(ep - Vector2(hr, hr), Vector2(hr * 2.0, hr * 2.0)), false, Color(GOLD, ea * 0.24))
			c.draw_texture_rect(etex, Rect2(ep - Vector2(esz * 0.5, esz * 0.5), Vector2(esz, esz)), false, ecol)


func draw(hangar: int, stove: int, deployment: float, thrust: float, damaged: bool,
		restaurant := Callable(), seats := 3, orbital := false) -> void:
	var d := clampf(deployment, 0.0, 1.0)
	var power := clampf(thrust, 0.0, 1.0)
	var grounded := (not orbital) and power < 0.01
	var v23_fly: Texture2D = V23_SHIPS_FLY[hull]
	var v23_land: Texture2D = V23_SHIPS[hull]
	var ship_w := 342.0 if not orbital else 390.0
	var ship_h := ship_w * (float(v23_land.get_height()) / maxf(1.0, float(v23_land.get_width())))
	var ship_x := ANCHOR.x - ship_w * 0.50
	var ship_y := ANCHOR.y - ship_h * (238.0 / 256.0)
	if grounded and d >= .21:
		_tile(150, 234, 344, 7, Color("0a0d1a62"))
		_tile(195, 236, 254, 4, Color("0e11227a"))
	if damaged:
		_smoke(ship_x, ship_y, ship_w, ship_h)
	if power > .01:
		_engines(power, smoothstep(.0,.21,d), damaged, not orbital, ship_x, ship_y, ship_w, ship_h)
	if grounded:
		_chimney_smoke(ship_x, ship_y, ship_w, ship_h)
	if orbital or d <= 0.01:
		_part(v23_fly, Rect2(Vector2.ZERO, v23_fly.get_size()), ship_x, ship_y, ship_w, ship_h)
	else:
		var door_open := smoothstep(0.02, 0.24, d)
		var leg_ext := smoothstep(0.14, 0.96, d)
		if leg_ext > 0.005:
			var v23_gear: Texture2D = V23_SHIPS_GEAR[hull]
			var bay_v: float = float(V23_GEAR_BAY_V[hull])
			var travel_v: float = float(V23_GEAR_TRAVEL[hull])
			var sy := lerpf(0.32, 1.0, leg_ext)
			var lift := (1.0 - leg_ext) * (ship_h * travel_v)
			var bay_y := ship_y + ship_h * bay_v
			var gear_h := ship_h * sy
			var gear_y := bay_y - (bay_y - ship_y) * sy - lift
			_part(v23_gear, Rect2(Vector2.ZERO, v23_gear.get_size()), ship_x, gear_y, ship_w, gear_h)
		_part(v23_fly, Rect2(Vector2.ZERO, v23_fly.get_size()), ship_x, ship_y, ship_w, ship_h)
		if door_open > 0.01:
			var v23_bay: Texture2D = V23_SHIPS_BAY[hull]
			_part(v23_bay, Rect2(Vector2.ZERO, v23_bay.get_size()), ship_x, ship_y, ship_w, ship_h, Color(1.0, 1.0, 1.0, door_open))
	if grounded:
		_parked_idle_fx(ship_x, ship_y, ship_w, ship_h)
	else:
		# Subtle orbital cabin shimmer
		var pulse := 0.55 + 0.35 * sin(t * 2.8 + float(hull))
		_shine(ANCHOR.x + 28.0, ANCHOR.y - ship_h * 0.36, 3, Color(GOLD, pulse * 0.65))
	if restaurant.is_valid():
		var cut := cabin(hull)
		var room := Rect2(_at(cut.position.x, cut.position.y), cut.size * Vector2(f,1) * unit)
		restaurant.call(room)


static func ship(canvas: CanvasItem, center: Vector2, time: float, facing: int, thrust: float, size: float, damaged: bool) -> void:
	if size <= 0.0:
		return
	var style := selected()
	var factor := size / 6.0
	var base: Vector2 = center + (ANCHOR - CENTERS[style]) * Vector2(-1 if facing < 0 else 1, 1) * factor
	new(canvas, base.round(), time, facing, factor, style).draw(0, 0, 0.0, thrust, damaged, Callable(), 3, true)
