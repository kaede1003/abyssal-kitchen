## Three parallax layers of voxel cliffs, lakes and alien life.
## Art-space x=0..479 is the opening composition. The rest wraps during travel.
extends "res://tests/vista_paint.gd"

# Palettes run from deepest shadow through the face and edge to sunlit rims.
const FAR = [
	[[0x8c5f80,0xa96d83,0xc07b82,0xd88678,0xef9876,0xffb777,0xffcb80],[0x522e63,0x683661,0x8b4066,0xab4b62,0xcd5859,0xea795b,0xffa659]],
	[[0x6c5684,0x835b83,0x9b7284,0xb78787,0xd3a080,0xe9bc82,0xffdf92],[0x312654,0x442d64,0x653770,0x853e75,0xa64e81,0xc75f87,0xe9889d]],
	[[0x5f6594,0x7374a2,0x8c88b0,0xaaa1c3,0xc7c8db,0xe5e2e3,0xfff0d1],[0x343264,0x48417b,0x554687,0x734e91,0x906297,0xc57aa3,0xffa3b1]]
]
const RIDGE = [
	[[0x46335d,0x5c4369,0x804c6b,0xac5363,0xd7685b,0xf5895d,0xffb672],[0x242048,0x332353,0x522c5c,0x78345d,0xa33c54,0xc44950,0xfe7554]],
	[[0x243559,0x2b4d64,0x356572,0x4a8577,0x66a882,0x98c184,0xc1e492],[0x181b42,0x232953,0x2e3665,0x3a5474,0x50797f,0x6aa78d,0xaff8a4]],
	[[0x2e3864,0x404e77,0x4f6597,0x6581b3,0x81a8ca,0xbcdae4,0xffe8cb],[0x202047,0x2c2b57,0x373874,0x504889,0x6f599a,0x9873ac,0xcf8dc1]]
]
const BANK = [
	[[0x172342,0x25335a,0x353c5e,0x523858,0x783d51,0x99514d,0xd76d4d],[0x0e142b,0x181938,0x222043,0x332048,0x502145,0x732940,0xb54245]],
	[[0x0d253e,0x123653,0x14475a,0x195e63,0x267366,0x4b9465,0x8bc876],[0x0d1028,0x151939,0x17264a,0x1d3858,0x215762,0x287462,0x499869]],
	[[0x1b2147,0x202e59,0x29406c,0x355486,0x4876a0,0x789cb9,0xbdddea],[0x111327,0x171939,0x20204a,0x272c59,0x36457a,0x4e6293,0x938ac9]]
]
const LAKE = [
	[[0xffba83,0xc78589,0x866688,0x585882,0xffdc98],[0xef785f,0x9e4369,0x543167,0x2f2958,0xffb16d]],
	[[0xd6d58c,0x86b595,0x488b90,0x26627a,0xffef99],[0xa36895,0x595484,0x335077,0x213265,0xffaea4]],
	[[0xf4d4d5,0xb0b8d5,0x6f97bf,0x5079aa,0xfff4cb],[0xb96ca3,0x75559c,0x4c488b,0x383c75,0xff9eae]]
]

var kind := 0
var night := 0
var noise := FastNoiseLite.new()
var far: Array
var ridge: Array
var bank: Array
var water: Array

func bake(atlas: Image, biome: int, dusk: int) -> void:
	kind = biome
	night = dusk
	far = FAR[kind][night]
	ridge = RIDGE[kind][night]
	bank = BANK[kind][night]
	water = LAKE[kind][night]
	noise.seed = 9412 + kind
	noise.frequency = 1.0
	noise.fractal_octaves = 3
	var row := dusk * 980
	for i in range(3):
		randomize_from(815 + 53 * kind + i * 937)
		blank(960, 176, 240, -35, true)
		if i == 0:
			_horizon()
		elif i == 1:
			_landmarks()
		else:
			_silhouette()
		atlas.blit_rect(image, Rect2i(0, 0, 960, 176), Vector2i(0, row + 356 + 176 * i))
	randomize_from(88751 + kind * 18)
	blank(960, 96, 240, -174, true)
	_floor()
	atlas.blit_rect(image, Rect2i(0, 0, 960, 96), Vector2i(0, row + 884))

func _horizon() -> void:
	# The distant hills are softened with atmospheric scattering.
	if kind == 2:
		for p in [[-211,83,121],[-122,108,128],[-41,71,155],[42,101,150],[92,65,151],[144,91,141],[189,118,109],[244,132,86],[320,111,146],[395,80,152],[439,61,102],[535,101,150],[584,74,139],[671,94,186]]:
			_peak(p[0], p[1], p[2], 177, far)
	else:
		for x in range(-240, 720):
			var m := noise.get_noise_2d(x * .024, 6.0) * 21.0 + noise.get_noise_2d(x * .06, 38.0) * 9.0
			var h := int(154 - 11 * cos(x * .013) - m)
			rect(x, h, 1, 178 - h, far[3])
			rect(x, h, 1, 2, far[4])
		for p in [[-177,126,54],[-129,109,18],[-61,129,67],[18,106,46],[53,92,24],[77,129,24],[129,117,42],[175,135,21],[218,147,38],[281,132,45],[317,116,21],[336,138,33],[382,119,48],[410,96,20],[479,102,72],[517,127,52],[595,124,47],[613,115,23],[673,132,42]]:
			if kind == 0:
				_butte(p[0], p[1], p[2], 172, far, 1)
			else:
				_mushroom(p[0], p[1] - 6, 169, p[2], far, true)
	for x in range(-240, 720):
		var hill := noise.get_noise_2d(x * .018, 21.0) * 13 + noise.get_noise_2d(x * .16, 23.0) * 4
		var y := mini(170, int(159 - hill - cos(x * .019) * 7.5))
		rect(x, y, 1, 174 - y, far[2])
		if chance(.22):
			rect(x, y - 1, r(1, 3), 2, far[2])
	if kind != 0:
		for i in range(340):
			var x := r(-240, 719)
			var y := int(164 - cos(x * .019) * 7.5)
			var h := r(3, 13)
			poly([x - 2,y + 4,x,y - h,x + 2,y + 4], far[1])
	for x in range(-240, 720):
		var t := mini(171, int(167 + noise.get_noise_2d(x / 38.0, 2.9) * 9.0))
		rect(x, t, 1, 174 - t, far[1])
	for i in range(75):
		var x := r(-240, 718)
		var y := r(165, 170)
		if chance(.5):
			rect(x, y, r(3, 10), 1, far[2])
	# The reflection corridor is a brighter visual pause behind the lander.
	for y in range(172, 211):
		var c := gradient([172,water[0],179,water[1],191,water[2],207,water[3]], y)
		rect(-240, y, 960, 1, c)
	for i in range(340):
		var x := r(-240, 712)
		var y := r(173, 203)
		var ink := rgb(water[r(0, 3)], rng.randf_range(.32, .92))
		rect(x, y, r(2, 24), 1, ink)
	for x in [212, 568]:
		for i in range(92):
			var y := r(172, 193)
			var dx := r(-52, 48)
			var u: int = x + dx + roundi(sin(y * .3) * 12)
			var strength := (1 - absf(dx) / 57) * clampf(1 - (y - 176.0) / 22.0, 0, 1)
			rect(u, y, r(2, 19), 1, rgb(water[4], strength))

func _landmarks() -> void:
	match kind:
		0:
			_desert()
		1:
			_marsh()
		2:
			_frost()

func _desert() -> void:
	for p in [[-195,122,83,186],[-151,102,29,176],[-87,128,38,183],[-1,139,84,178],[51,116,49,183],[95,146,25,175],[148,136,32,180],[182,149,19,173],[292,146,42,180],[371,133,53,177],[401,119,26,179],[468,111,47,181],[518,135,32,178],[614,136,64,175],[705,118,33,180]]:
		_butte(p[0], p[1], p[2], p[3], ridge, 1)
	# A surviving section of the old monorail, behind the rock bridge.
	_trestle(-91, 142, 165, 148, ridge)
	_trestle(346, 162, 598, 148, ridge)
	for p in [[-187,134,56,190],[-64,107,75,192],[18,119,81,188],[69,157,58,187],[124,111,27,181],[151,139,17,183],[199,161,16,177],[340,154,64,188],[425,116,25,189],[481,91,57,189],[501,146,80,187],[572,127,21,183],[607,143,43,191],[664,98,39,193]]:
		_butte(p[0], p[1], p[2], p[3], ridge)
	# Natural bridge of golden basalt.
	_arch(415, 472, 101, ridge)
	_butte(414, 105, 26, 185, ridge)
	_butte(407, 137, 22, 188, ridge)
	_butte(388, 161, 28, 189, ridge)
	for p in [[-20,116,46],[54,157,35],[122,109,16],[153,138,13],[410,102,23],[477,89,27],[665,97,24]]:
		_colony(p[0], p[1], p[2], ridge)

func _butte(cx: int, top: int, width: int, foot: int, pal: Array, fade: int = 0) -> void:
	# Voxel sediment. Long vertical sheets are cut by shorter horizontal shelves.
	var left_lit := posmod(cx, 480) > 222
	var height := foot - top
	var seed_x := rng.randf_range(0, 999)
	var broad := width / 2
	var y := top
	while y < foot:
		var band := mini(r(3, 11), foot - y)
		var rim := (y == top) or chance(.27)
		var stratum := choose([0,0,0,0,1,-1]) as int
		var thickness := r(-1, 1)
		for dy in range(band):
			var f := float(y + dy - top) / height
			var chip := r(-1, 1) if dy == 0 else 0
			var radius := broad + thickness + roundi(pow(f, 3.2) * height * .52)
			if f < .14:
				radius += 1
			if f > .65:
				radius -= posmod(radius, 3)
			var dx := roundi(sin(seed_x + f * 2.7) * width * .056)
			for i in range(-radius, radius + 1):
				var x := cx + i + dx
				var k := float(-i if left_lit else i) / maxi(radius, 1)
				var seam := noise.get_noise_2d(seed_x + x * .112, (y + dy) / 18.0)
				var section := k * 1.24 + seam + .19 * sin(x * .43)
				var value := int(floor(2.26 + section + stratum * .53))
				if section > .59:
					value += 1
				if k > .82:
					value += 1
				if f > .68 and k < .8:
					value -= 1
				if dy < 1 and rim:
					value += 1
				if dy == 1 and rim and k < 0:
					value -= 1
				if dy == 0 and y == top:
					value = 6 if k > 0 else 5
				if dy == 0 and absi(i) == radius and chip < 0:
					continue
				pixel(x, y + dy, pal[clampi(value, fade, 6)])
		y += band
	# Capstones and highlights running down the illuminated edge.
	for i in range(maxi(1, width / 6)):
		var x := r(cx - broad + 1, cx + broad - 4)
		var h := r(1, 3)
		var w := r(2, 6)
		rect(x, top - h, w, h + 1, pal[r(3, 4)])
		rect(x, top - h, w, 1, pal[6])
	for i in range(maxi(1, width / 4)):
		var h := r(3, 7)
		var x := r(cx - broad + 1, cx + broad - 2)
		var y0 := r(top + 1, foot - h)
		rect(x, y0, 1, h, rgb(pal[0], .29))
		if chance(.5):
			rect(x + 1, y0 + h, 2, 1, rgb(pal[0], .25))
	rect(cx - broad - height / 3, foot, width + height * 2 / 3, 2, pal[fade])
	rect(cx - broad - height / 3 - 3, foot + 2, width + height * 2 / 3 + 6, 1, rgb(pal[fade], .67))

func _arch(left: int, right: int, y: int, pal: Array) -> void:
	for x in range(left, right + 1):
		var f := float(x - left) / (right - left)
		var curve := sqrt(maxf(0, 1.0 - pow(2.0 * f - 1.0, 2)))
		var top := y - int(curve * 5) - int(f * 5) + int(noise.get_noise_2d(x * .13, 15.7) * 4)
		var bottom := y + 44 - int(curve * 34) - int(f * 3)
		rect(x, top, 1, bottom - top, pal[1])
		rect(x, top, 1, 2 * (bottom - top) / 3, pal[3])
		rect(x, top, 1, 5 + int(noise.get_noise_2d(x * .1, 3.7) * 4), pal[4])
		rect(x, top, 1, 1, pal[6])
		rect(x, bottom - 3, 1, 4, pal[0])
	for i in range(12):
		var x := r(left, right - 4)
		rect(x, y + r(-3, 1), r(1, 6), 1, pal[2])

func _trestle(left: int, y1: int, right: int, y2: int, pal: Array) -> void:
	for dy in range(4):
		line(left, y1 + dy, right, y2 + dy, pal[4 if dy == 0 else 1])
	for x in range(left, right, 19):
		var y := roundi(lerpf(y1, y2, inverse_lerp(left, right, x)))
		rect(x, y + 3, 3, 176 - y, pal[1])
		rect(x, y + 3, 1, 176 - y, pal[2])
		line(x, y + 14, x + 10, y + 3, pal[1])
		line(x, y + 14, x - 10, y + 3, pal[1])
		rect(x, y - 3, 1, 3, pal[1])
		pixel(x, y - 3, 0xffce70)

func _colony(cx: int, y: int, w: int, pal: Array) -> void:
	for i in range(w / 2):
		var x := cx + r(-w / 2, w / 2)
		var h := r(2, 6)
		var span := r(2, 5)
		rect(x, y - h, span, h, pal[1])
		rect(x + span - 1, y - h, 1, h, pal[4])
		rect(x, y - h, span, 1, pal[5])
		if chance(.62):
			rect(x, y - 2, 1, 1, 0xffdf72)
	rect(cx, y - 13, 1, 12, pal[0])
	rect(cx - 1, y - 6, 3, 4, pal[1])
	rect(cx - 2, y - 11, 5, 1, pal[1])
	pixel(cx, y - 13, 0xff633a)
	if night == 1:
		glow(cx, y - 12, 4, 4, 0xff8a47, .41)

func _marsh() -> void:
	for p in [[-157,126,71],[-74,147,62],[24,120,68],[95,144,36],[171,133,36],[211,155,27],[305,140,49],[380,126,51],[455,117,64],[561,151,44],[653,136,46]]:
		_butte(p[0], p[1], p[2], 176, ridge, 1)
		_leaves(p[0], p[1], 9, ridge, false)
	for p in [[-177,79,161,74],[-61,93,177,96],[14,99,169,101],[87,118,182,57],[116,131,175,45],[179,129,178,34],[202,149,177,25],[327,112,175,53],[396,137,181,48],[440,98,181,66],[488,84,172,103],[566,121,176,63],[638,104,169,76],[700,145,179,38]]:
		_mushroom(p[0], p[1], p[2], p[3], ridge, false)
	for p in [[-89,84,63],[98,86,56],[166,97,25],[421,83,46],[556,65,53],[664,107,30]]:
		_isle(p[0], p[1], p[2])
	_waterfall(85, 86, 184, 4)
	_waterfall(428, 84, 178, 3)
	_waterfall(563, 65, 188, 6)
	for p in [[-6,148,84],[72,164,67],[142,158,37],[321,154,78],[390,164,82],[469,146,93],[570,145,51],[636,152,32]]:
		_butte(p[0], p[1], p[2], r(180, 186), ridge)
		for i in range(7):
			_leaves(p[0] + r(-p[2] / 2, p[2] / 2), p[1] + 1, r(4, 12), ridge, chance(.29))
	for p in [[-25,137,179,46],[29,128,173,63],[127,126,169,47],[158,146,181,41],[362,127,172,54],[410,141,179,45],[470,125,159,71],[632,138,179,45]]:
		_mushroom(p[0], p[1], p[2], p[3], ridge, false)
	for p in [[25,146,15],[382,161,25],[101,84,23],[419,81,16],[565,63,18]]:
		_colony(p[0], p[1], p[2], ridge)

func _isle(cx: int, y: int, w: int) -> void:
	for dx in range(-w / 2, w / 2):
		var taper := 1.0 - absf(dx * 2.0 / w)
		var length := maxi(2, roundi((.16 + taper * .46 + noise.get_noise_2d(dx / 4.0, float(y)) * .23) * w))
		var tint := clampi(roundi(1.75 + signf(dx) * .65 + sin(dx * .48)), 0, 3)
		rect(cx + dx, y, 1, length, ridge[tint])
		rect(cx + dx, y, 1, length / 3, ridge[tint + 1])
		rect(cx + dx, y - 1, 1, r(1, 4), ridge[4])
		pixel(cx + dx, y - 2, ridge[6])
		if chance(.13):
			rect(cx + dx, y, 1, length + r(3, 14), ridge[2])
		if chance(.19):
			_leaves(cx + dx, y, r(3, 8), ridge, false)
	for i in range(5):
		var x := cx + r(-w / 2, w / 2)
		var h := y + r(int(w * .51), int(w * .72))
		var size := r(1, 3)
		rect(x, h, size, size, ridge[1])
		pixel(x, h, ridge[4])

func _waterfall(x: int, y1: int, y2: int, w: int) -> void:
	var light := 0xbaffeb if night == 0 else 0x7fffd8
	var dark := 0x37b4aa if night == 0 else 0x2591a1
	rect(x, y1, w + 1, y2 - y1, rgb(dark, .87))
	rect(x, y1, w - 1, y2 - y1, rgb(light, .68))
	for i in range(18):
		rect(x + r(0, w + 1), r(y1, y2 - 9), 1, r(1, 12), rgb(light, .73))
	for i in range(11):
		oval(x + r(-w, 2 * w), y2 + r(-3, 0), r(2, w + 1), r(1, 3), rgb(light, .57))
	for i in range(9):
		rect(x + r(-13, 8), y2 + r(1, 6), r(2, 9), 1, rgb(light, .74))

func _mushroom(cx: int, y: int, foot: int, width: int, pal: Array, distant: bool) -> void:
	var stem := maxi(1, width / 12)
	var breadth := maxi(3, width / 2)
	var thick := mini(maxi(4, width / 4), (foot - y) / 2)
	var cap := y + thick
	var tilt := r(-2, 2)
	var tint: Array = [0x692d5b,0x943b5f,0xbf4c64,0xe06367,0xf58568,0xffb66f,0xffdb80] if night == 0 else [0x3c2658,0x562e63,0x773272,0x9d397c,0xbd5279,0xe3757e,0xffad81]
	var shine := 0xbff77b if night == 0 else 0x90fcae
	var gold := 0xffea93 if night == 0 else 0xcaff8e
	if distant:
		tint = pal
		shine = pal[5]
		gold = pal[6]
	for j in range(cap, foot + 1):
		var f := float(j - cap) / (foot + 1 - cap)
		var dx := roundi(sin(f * 3.6) * tilt * stem * .75)
		var w := roundi(stem * (1 + pow(f, 5.0) + 1.3 * pow(1.0 - f, 8.0)))
		var h := 2 if f < .17 else 1 if f < .39 else 0
		rect(cx + dx - w, j, w * 2 + 1, 1, pal[h])
		rect(cx + dx - w, j, w, 1, pal[h + 2])
		rect(cx + dx - w, j, maxi(1, w / 3), 1, pal[h + 3])
	if not distant:
		for i in range(6):
			var x := cx + r(-breadth * 3 / 4, breadth * 3 / 4)
			var length := r(3, (foot - cap) / 2 + 1)
			rect(x, cap, 1, length, pal[2])
			pixel(x, cap + length, shine)
	for dx in range(-breadth, breadth + 1):
		var f := dx / float(breadth)
		var arc := sqrt(maxf(0, 1.0 - f * f))
		var lift := int(f * tilt)
		var top := cap - roundi(arc * thick + noise.get_noise_2d(cx + dx * .13, y * .01) * .08 * thick) + lift
		var bottom := cap + roundi(arc * thick * .32) + lift
		var rim := cap - int(arc * thick * .17) + lift
		rect(cx + dx, rim, 1, bottom - rim, pal[1])
		rect(cx + dx, rim + 1, 1, mini(bottom - rim, 1 + int(arc * thick * .18)), pal[4])
		if posmod(dx, 3) == 0:
			rect(cx + dx, rim + 1, 1, bottom - rim, pal[1])
		if posmod(dx, 4) != 1:
			rect(cx + dx, bottom - 1, 1, 1, shine)
		for j in range(top, rim + 1):
			var h := float(j - top) / maxi(1, rim - top)
			var strength := 4.5 - h * 3.8 - .91 * f + .73 * noise.get_noise_2d((cx + dx) / 9.0, j / 5.0)
			var shade := clampi(roundi(strength), 0, 6)
			pixel(cx + dx, j, tint[6 if j == top else shade])
		pixel(cx + dx, rim, gold)
	if not distant:
		for i in range(maxi(2, width / 5)):
			var dx := r(-breadth + 2, breadth - 2)
			var f := dx / float(breadth)
			var arc := sqrt(maxf(0, 1.0 - f * f))
			var v := cap - int(thick * rng.randf_range(.37, .8) * arc) + int(f * tilt)
			var w := r(1, maxi(1, width / 32))
			rect(cx + dx - w, v, 2 * w, 1, tint[5])
			pixel(cx + dx, v - 1, gold)
		glow(cx, cap + 2, breadth, maxi(5, thick / 2), shine, .23 if night == 0 else .49)

func _frost() -> void:
	for p in [[-192,83,108],[-86,105,137],[4,78,139],[82,112,166],[127,99,112],[209,154,72],[301,117,107],[375,105,107],[467,92,180],[526,121,190],[627,91,154],[711,123,110]]:
		_peak(p[0], p[1], p[2], 176, ridge)
	for x in range(-240, 720):
		var y := int(167 - 9 * cos(x / 63.0) - noise.get_noise_2d(x / 34.0, 6.2) * 16)
		rect(x, y, 1, 181 - y, ridge[2])
		rect(x, y, 1, 4, ridge[4])
		rect(x, y, 1, 1, ridge[6])
		if chance(.14):
			_fir(x, y + 1, r(5, 17), ridge)
	# High suspension tram line with lit passenger gondolas.
	for pair in [[-103,106,66,118],[66,118,174,143],[174,143,396,120],[396,120,542,100],[542,100,672,127],[672,127,818,106]]:
		_tram(pair[0], pair[1], pair[2], pair[3])
	for p in [[-61,131,64,181],[29,148,95,184],[94,156,53,188],[416,159,72,185],[501,130,63,185],[612,146,83,191]]:
		_butte(p[0], p[1], p[2], p[3], ridge)
		rect(p[0] - p[2] / 2, p[1] - 2, p[2], 3, ridge[6])
		for i in range(8):
			var x: int = p[0] + r(-p[2] / 2, p[2] / 2)
			_fir(x, p[1], r(9, 29), ridge)
	for p in [[165,157,30],[372,151,41],[465,143,38]]:
		_colony(p[0], p[1], p[2], ridge)

func _tram(x0: int, y0: int, x1: int, y1: int) -> void:
	for x in range(x0, x1):
		var f := inverse_lerp(x0, x1, x)
		var y := roundi(lerpf(y0, y1, f) + sin(f * PI) * 15)
		pixel(x, y, ridge[0])
		pixel(x, y + 2, ridge[1])
		if x - x0 == (x1 - x0) / 3:
			rect(x, y, 1, 5, ridge[0])
			bevel(x - 4, y + 5, 9, 7, ridge[1], ridge[4], ridge[0])
			rect(x - 3, y + 6, 6, 2, 0xffc67a)
			rect(x, y + 5, 1, 5, ridge[0])
	rect(x0 - 1, y0, 3, 172 - y0, ridge[0])
	rect(x0 - 5, y0 - 1, 11, 2, ridge[1])
	for i in range(y0 + 4, 166, 6):
		rect(x0 - 3, i, 7, 1, ridge[0])
		line(x0 - 3, i, x0 + 3, i + 6, ridge[0])
	rect(x0, y0 - 6, 1, 5, ridge[0])
	pixel(x0, y0 - 6, 0xff755b)

func _peak(cx: int, y: int, width: int, foot: int, pal: Array) -> void:
	var height := foot - y
	var lit_right := posmod(cx, 480) < 220
	var breadth := width / 2
	var seed_x := rng.randf_range(0, 648)
	for dy in range(height):
		var f := float(dy) / height
		var ridge_x := int((.19 * sin(f * 5.3 + seed_x) + .14) * f * breadth)
		var shelf := minf(1.0, f * 5.0)
		var rx := maxi(1, roundi(breadth * pow(f, .94)) + int(noise.get_noise_2d(seed_x, dy * .11) * 7.0 * shelf))
		var end := roundi(noise.get_noise_2d(seed_x + 18.1, dy * .083) * 6.0 * shelf)
		for dx in range(-rx, maxi(1, rx + end)):
			var u := (dx - ridge_x) / float(rx)
			var ridge_noise := noise.get_noise_2d((dx - ridge_x) / 7.0, dy / 9.0)
			var value := sin(u * 14.0 + seed_x) * .72 + sin((dx - ridge_x) * .07) * .34 + ridge_noise * 1.7
			var illuminated := (dx > ridge_x) == lit_right
			var snowy := f + .22 * ridge_noise + .071 * sin(u * 27.0) < .44
			var k := roundi(1.3 + value) + (2 if illuminated else 0) + (2 if snowy else 0)
			if absi(dx + rx) < 2 or absi(dx - rx - end) < 2:
				k += 1
			pixel(cx + dx, y + dy, pal[clampi(k, 0, 6)])
func _silhouette() -> void:
	var hmap: Array[int] = []
	for x in range(-240, 720):
		var h := mini(202, 197 - int(noise.get_noise_2d(x / 47.0, 31.0) * 13.0) - int(cos(x / 64.0) * 7))
		hmap.append(h)
		rect(x, h, 1, 211 - h, bank[1])
		rect(x, h, 1, 1 + posmod(x, 3), bank[3])
	for i in range(150):
		var x := r(-240, 719)
		var h := r(2, 7)
		var w := r(3, 12)
		var y := hmap[x + 240] - h
		rect(x, y, w, h + 3, bank[2])
		rect(x, y, w, 1, bank[5])
		rect(x, y + 1, w / 3, h - 1, bank[3])
	for i in range(83):
		var x := r(-240, 719)
		var y := hmap[x + 240] + r(1, 5)
		_leaves(x, y, r(3, 9), bank, false)
	match kind:
		0:
			for p in [[-183,26],[-107,35],[-95,19],[1,43],[29,31],[59,12],[82,22],[128,10],[157,18],[288,21],[360,27],[405,14],[447,30],[474,48],[500,24],[592,33],[619,17],[695,29]]:
				_coral(p[0], hmap[p[0] + 240] + 4, p[1])
		1:
			for p in [[-199,58,49],[-92,27,26],[19,42,35],[38,21,29],[78,13,24],[139,23,28],[160,14,15],[277,24,29],[382,17,21],[435,26,32],[465,47,45],[532,28,41],[660,59,61]]:
				_mushroom(p[0], 198 - p[1], 199, p[2], bank, false)
		2:
			for i in range(54):
				var x := r(-240, 719)
				var h := r(6, 21)
				_fir(x, hmap[x + 240] + 4, h, bank)
			for p in [[-208,24],[-133,35],[-91,14],[3,46],[23,25],[88,21],[144,18],[359,29],[412,20],[446,26],[475,49],[588,24],[674,37]]:
				_crystal(p[0], hmap[p[0] + 240] + 6, p[1])
	for x in range(-240, 720, 7):
		var y := r(196, 202)
		var h := r(4, 13)
		rect(x, y, r(7, 17), h, bank[0])
		rect(x, y, 8, 1, bank[2])
		if chance(.83):
			_leaves(x + r(-3, 4), y, r(3, 11), bank, chance(.34))
	for x in range(-240, 720):
		var y := r(200, 204)
		rect(x, y, 1, 209 - y, bank[0])
	for i in range(100):
		var x := r(-240, 719)
		var y := r(203, 205)
		if chance(.7):
			_leaves(x, y, r(3, 8), bank, chance(.27))
		else:
			rect(x, y - 2, r(3, 7), 3, bank[2])
			rect(x, y - 2, 3, 1, bank[5])

func _coral(cx: int, y: int, height: int) -> void:
	var ink := rgb(0xff6547 if night else 0xff8551)
	var rim := rgb(0xffbd69 if night else 0xffd280)
	var leaves := [bank[0],0x173245,0x245558,0x4a7a61,0x769460,bank[5],bank[6]]
	for i in range(3):
		var h := height if i == 0 else r(height / 3, height * 3 / 4)
		var x := cx if i == 0 else cx + (h / 2 if i == 1 else -h / 2)
		var end := x + r(-4, 4)
		var bend := y - h / 2
		var stem := maxi(1, h / 11)
		for j in range(-stem, stem + 1):
			var shade: int = bank[3] if j == stem else bank[0]
			path([cx + j,y,cx + j,bend + 5,x + j,bend,x + j,y - h + 6,end + j,y - h], shade)
		rect(cx - stem, y - 5, 2 * stem, 5, bank[0])
		for j in range(h / 7):
			var u := r(y - h + 3, bend)
			var dx := r(3, 8) * (1 if chance(.5) else -1)
			poly([x,u,x + dx,u - 5,x + dx / 2,u + 1], leaves[r(1, 3)])
		_leaves(end, y - h + 4, 4 + height / 12, leaves, false)
		for j in range(-1, 2):
			var a := end + j * maxi(2, h / 9)
			var b := y - h + 2 * absi(j)
			var tip := maxi(2, h / 7)
			poly([end,b + 3,a - 2,b,a - 1,b - tip,a + 2,b - 1,a + 1,b + 1], 0xb73c4b)
			rect(a - 1, b - tip, 2, tip, ink)
			rect(a - 1, b - tip, 1, maxi(1, tip / 2), rim)
		if night:
			glow(end, y - h, 10, 9, 0xff572f, .43)

func _leaves(x: int, y: int, size: int, pal: Array, flower: bool) -> void:
	var petals: Array = [[0xff754b,0xffc36d],[0xf05f82,0xffdb80],[0x6ddde9,0xc2ffed]][kind]
	for i in range(5):
		var k := r(0, 3)
		var dx := r(-size, size)
		var h := r(2, size)
		if absi(dx) + h > size * 1.5:
			h = roundi(h * .75)
		poly([x - 1,y,x + dx,y - h,x + 1,y], pal[k])
		line(x, y, x + dx, y - h, pal[k + 1])
		if flower and chance(.67):
			rect(x + dx - 1, y - h, 3, 2, petals[0])
			pixel(x + dx, y - h, petals[1])

func _fir(x: int, y: int, h: int, pal: Array) -> void:
	rect(x - 1, y - h, 2, h, pal[0])
	for i in range(3):
		var w := maxi(2, h / 7 + i)
		var bottom := y - 3 - (2 - i) * h / 4
		poly([x,bottom - h / 2,x + w,bottom,x,bottom - 1,x - w,bottom], pal[1])
		poly([x,bottom - h / 2,x + w - 1,bottom - 2,x,bottom - 3,x - w + 1,bottom - 2], pal[4])
		line(x, bottom - h / 2, x - w + 1, bottom - 2, pal[6])

func _crystal(x: int, y: int, h: int) -> void:
	for i in range(4):
		var length := h if i == 0 else r(h / 3, h * 3 / 4)
		var dx := r(-length / 3, length / 3) if i == 0 else r(-length, length)
		var w := maxi(2, length / 6)
		var x0 := x + i * 3 - 6
		var tx := x0 + dx
		var ty := y - length
		poly([x0 - w,y,tx - w,ty + w,tx,ty,tx + w,ty + w,x0 + w,y], bank[3])
		poly([x0 - w,y,tx - w,ty + w,tx,ty,tx,ty + w,x0,y], bank[5])
		poly([tx - w,ty + w,tx,ty,tx + w,ty + w,tx,ty + 2 * w], 0x8ee9f4)
		line(tx - w, ty + w, tx, ty, 0xeafffb)
		line(tx, ty + 2 * w, x0, y, 0x6fc5de)
		if night:
			glow(tx, ty + w, w * 2, w * 2, 0x6bdeff, .5)

func _floor() -> void:
	# Three strata. The warm upper lip is the drivable surface at y=206.
	var top: Array = [
		[[0x5c374c,0x9f4a43,0xd76840,0xf09853,0xffc16c,0xffe097],[0x3f203f,0x712f40,0xa34440,0xd36045,0xf78d59,0xffad68]],
		[[0x154351,0x2f6656,0x529758,0x81bd56,0xb3d75e,0xe0f78c],[0x122f42,0x164654,0x246356,0x3a9062,0x6ebc70,0xb2e572]],
		[[0x34517c,0x5777a0,0x80a5c5,0xa1c7dd,0xd6ecf6,0xf9fff8],[0x252c5d,0x463f76,0x595794,0x847aab,0xb3a4d0,0xe9d1eb]]
	][kind][night]
	var rock: Array = [
		[[0x101830,0x191f39,0x262741,0x372c44,0x4b3449,0x6a404b,0x925047],[0x0b0e23,0x12132e,0x1a1635,0x281b3b,0x35203b,0x512541,0x883044]],
		[[0x0b1930,0x132339,0x1b2b3d,0x253442,0x36424b,0x4d5251,0x676454],[0x090f22,0x10152d,0x151b32,0x202439,0x292d41,0x353b42,0x445545]],
		[[0x121731,0x19213e,0x202d4e,0x2c3b5f,0x3c5178,0x537299,0x7195b5],[0x0b0f21,0x121530,0x181d41,0x222958,0x333974,0x474891,0x6e62a1]]
	][kind][night]
	rect(-240, 206, 960, 64, rock[0])
	var y := 210
	while y < 270:
		var height := r(9, 15)
		var x := -240
		while x < 720:
			var width := mini(r(9, 29), 720 - x)
			var light := clampi(5 - (y - 211) / 9 + r(-1, 1), 1, 5)
			var h := height + r(-1, 1)
			var z := y + r(0, 2)
			var lip := mini(3, width / 3)
			poly([x,z + 2,x + lip,z,x + width - 1,z,x + width - 1,z + h - 3,x + width - lip,z + h - 1,x,z + h - 1], rock[light - 1])
			rect(x + 1, z + 1, width - lip, h - 3, rock[light])
			rect(x + 2, z, width - lip - 1, 1, rock[light + 1])
			rect(x, z + 2, 1, h - 5, rock[light + 1])
			if width > 12:
				var seam := r(x + 2, x + width - 6)
				rect(seam, z + 1, 1, r(1, 5), rock[light - 1])
				rect(seam + 1, z + 3, r(1, 4), 2, rock[light - 1])
				if chance(.65):
					rect(x + 1, z + h - 4, r(2, width - 6), 1, rock[light - 1])
			x += width
		y += height
	for i in range(36):
		var x := r(-233, 714)
		var y0 := r(228, 265)
		var ore := [0xe7774d,0xffb765,0xffdf8a] if chance(.62) else [0x2b7d9e,0x58b6c3,0x95e9d3]
		for j in range(r(2, 5)):
			var cx := x + r(-6, 6)
			var cy := y0 + r(-3, 3)
			var w := r(2, 4)
			rect(cx - 1, cy - 1, w + 2, w + 2, rock[0])
			rect(cx, cy, w, w, mix(ore[0], rock[1], .51))
			rect(cx, cy, w - 1, 1, mix(ore[1], rock[1], .26))
			pixel(cx, cy, ore[2])
	if kind != 2:
		for i in range(36):
			var x := r(-240, 719)
			var h := r(7, 22)
			var ink: int = bank[2] if kind == 1 else rock[1]
			for j in range(h):
				x += choose([-1,0,0,1])
				rect(x, 211 + j, 2, 1, ink)
				if j % 3 == 0:
					rect(x - 1, 211 + j, 1, 2, top[1])
	for x in range(-240, 720, 4):
		var h := r(4, 8)
		rect(x, 206, 4, h + 2, top[0])
		rect(x, 206, 4, h, top[1])
		rect(x, 206, 4, h - 2, top[2])
		rect(x, 206, 4, h / 2, top[3])
		rect(x, 206, 4, 1, top[4])
		if chance(.49):
			rect(x, 206, r(3, 8), 1, top[5])
		if chance(.42):
			rect(x + 1, 208, r(1, 3), 1, top[1])
		if chance(.46):
			rect(x + 2, 210, r(1, 3), 1, top[4])
