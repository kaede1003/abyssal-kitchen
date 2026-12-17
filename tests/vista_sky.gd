## Banded gas giants, twin satellites, dusty stratosphere and cloud banks.
extends "res://tests/vista_paint.gd"

const SKY = [
	[
		[0,0x142453, 24,0x214479, 50,0x2673a5, 83,0x4aacbf, 104,0x8ccecc, 134,0xffd698, 168,0xff9164, 208,0xaa637a],
		[0,0x080e2e, 24,0x171a46, 52,0x332962, 83,0x71427f, 111,0xc05c85, 138,0xff9766, 168,0xe65862, 208,0x5b385e],
	], [
		[0,0x20215a, 33,0x584686, 64,0xb36596, 89,0xf29596, 124,0xffdc9d, 166,0xf0ba7f, 208,0xb98286],
		[0,0x0a1038, 34,0x19205d, 58,0x442675, 92,0x8a4588, 126,0xf08394, 169,0x9b5286, 208,0x4e366a],
	], [
		[0,0x19245b, 33,0x324988, 70,0x5f8cb6, 96,0x83c5d4, 132,0xbde5e7, 168,0xffbcbe, 208,0xaa79a4],
		[0,0x070c29, 35,0x121c50, 69,0x343374, 96,0x64538e, 129,0x9676ac, 165,0xd3789d, 208,0x4b5181],
	]
]
const PLANET = [
	[0x482e72,0x884678,0xc0566d,0xe47260,0xff9863,0xffba73,0xffdf9a,0xffefba,0xfffbde],
	[0x2c3466,0x36527b,0x39748e,0x3c9a9a,0x50b6a8,0x8bdbc1,0xb8f5ca,0xe1ffc4,0xffffd9],
	[0x342963,0x634989,0x8670a9,0x958aba,0xa597c6,0xe7b7c3,0xffd2bf,0xffedc9,0xfffbf2]
]
const CLOUD = [
	[[0xffffbe,0xffdc93,0xffad81,0xd78a84,0xaf778d,0x887295], [0xffc471,0xf88562,0xc45165,0x853d69,0x5c3365,0x433166]],
	[[0xfff3ab,0xffce91,0xff9295,0xc96b92,0x935289,0x71397c], [0xffb397,0xe66494,0xa34288,0x652c72,0x3c2c68,0x22255b]],
	[[0xfff8d0,0xffd6ab,0xf6abba,0xbc95be,0x9182bb,0x8a76a9], [0xff91aa,0xe16da7,0xa9549a,0x644d90,0x433274,0x333573]]
]

var kind := 0
var night := 0
var noise := FastNoiseLite.new()

func bake(atlas: Image, biome: int, dusk: int) -> void:
	kind = biome
	night = dusk
	noise.seed = biome + 62
	noise.frequency = 1.0
	noise.fractal_octaves = 3
	var row := dusk * 980
	blank(480, 208)
	_background()
	atlas.blit_rect(image, Rect2i(0, 0, 480, 208), Vector2i(0, row))
	blank(224, 136, 112, 68)
	_planet()
	atlas.blit_rect(image, Rect2i(0, 0, 224, 136), Vector2i(480, row))
	blank(960, 148, 240, -20, true)
	_clouds()
	atlas.blit_rect(image, Rect2i(0, 0, 960, 148), Vector2i(0, row + 208))

func _background() -> void:
	randomize_from(19564 + kind)
	var base: Array = SKY[kind][night]
	var dust_color: int = [0x7b79c8, 0xbf659c, 0x5b9bc8][kind]
	var light_color: int = [0xffe8ac, 0xffea98, 0xd6ffff][kind]
	# The center of the valley draws the eye toward the horizon.
	for y in range(208):
		var c := gradient(base, floorf(y / 2.0) * 2)
		for x in range(480):
			var ink := c
			var grain := noise.get_noise_2d(x / 49.0, y / 24.0)
			var dust := y + x * .32 + grain * 16.0
			var cloud := maxf(0, 1 - absf(dust - 128) / 30)
			var edge := clampf(absf(x - 250.0) / 275, 0, 1)
			var air := Vector2((x - 253) / 187.0, (y - 130) / 105.0).length()
			if cloud > 0:
				var wisps := noise.get_noise_2d(x * .067, y * .09)
				ink = ink.lerp(rgb(dust_color), (.12 + .15 * grain + .13 * wisps) * cloud)
			ink = ink.lerp(rgb(light_color), pow(maxf(0, 1 - air), 1.4) * (.28 if night == 0 else .21))
			ink = ink.lerp(rgb(0x17183f), edge * edge * .32)
			ink = ink.lightened(maxf(0, grain + .05) * .035)
			image.set_pixel(x, y, ink)
	if kind == 2:
		_aurora()
	for i in range(460):
		var x := r(0, 479)
		var y := int(pow(rng.randf(), 1.5) * 130)
		if i < 130:
			y = int(126 - .32 * x) + r(-21, 21)
		var a := rng.randf_range(.11, .75) * clampf(1.1 - y / 125.0, 0, 1)
		if night == 1:
			a *= 1.5
		pixel(x, y, rgb(choose([0xffefde,0xb4e8fc,0xbdb8fa,0xffbd81]), minf(1.0, a)))
	# Selected stars with hard diffraction spikes.
	for point in [[22,40],[78,16],[107,63],[183,33],[212,78],[239,18],[288,51],[339,8],[369,67],[403,22],[452,51],[473,9]]:
		var tint := rgb(choose([0xffe591,0x94ffff,0xffddb9]))
		glow(point[0], point[1], 5, 5, tint, .33)
		rect(point[0], point[1] - 1, 1, 3, rgb(tint, .72))
		rect(point[0] - 1, point[1], 3, 1, rgb(tint, .51))
		pixel(point[0], point[1], 0xfffcee)
	_moon(419, 45, 9)
	_moon(221, 62, 4)
	_moon(120, 49, 6)

func _aurora() -> void:
	for i in range(3):
		var tint: int = [0x68ffcc,0x6fffff,0xed7aff][i]
		for x in range(480):
			var v := sin(.073 * x + i) + .5 * sin(.171 * x) + .33 * sin(.273 * x)
			var base := int(44 + 21 * sin(.021 * x + i * .4) + 7 * cos(.038 * x) + i * 12 + v)
			var k := (.19 + v * .04 + .06 * sin(x * 1.7)) * (1.0 if night == 0 else 1.72)
			for h in range(43):
				pixel(x, base - h, rgb(tint, k * pow(1.0 - h / 43.0, 1.6)))

func _moon(cx: int, cy: int, radius: int) -> void:
	var c := image.get_pixel(cx, cy)
	glow(cx, cy, 2 * radius, 2 * radius, 0xffedc4, .26)
	var lamp := Vector3(-.68, .6, -.3).normalized()
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			var z := radius * radius - x * x - y * y
			if z < 0:
				continue
			var n := Vector3(x, y, sqrt(z)).normalized()
			var light := n.dot(lamp)
			var fill := mix(0x342559, 0xc57f9c, clampf(.3 + light, 0, .9))
			if light > .32:
				fill = mix(0xffaa7a, 0xfff9d0, light)
			if n.z < .36 and light > .04:
				fill = rgb(0xfff7cd)
			pixel(cx + x, cy + y, fill.lerp(c, .26))

func _planet() -> void:
	randomize_from(862 + kind)
	var palette: Array = PLANET[kind]
	var rad: int = [43, 40, 44][kind]
	var slope: float = [-.33, .27, -.15][kind]
	var lamp := Vector3(-.78, .62, .18 if night == 0 else -.22).normalized()
	var atmosphere := rgb(palette[6])
	glow(-6, 2, 86, 67, atmosphere, .27)
	_rings(false, slope)
	for py in range(-rad - 3, rad + 4):
		for px in range(-rad - 3, rad + 4):
			var p := Vector2(px, py) / rad
			var d := p.length()
			if d > 1:
				if d < 1.066:
					var edge := maxf(0, 1 - (d - 1) * 15)
					pixel(px, py, rgb(atmosphere, .39 * edge * (.4 + maxf(-p.x, 0))))
				continue
			var z := sqrt(maxf(0, 1 - d * d))
			var normal := Vector3(p.x, p.y, z)
			var light := normal.dot(lamp)
			var uv := p.rotated(-slope)
			# Foreshortened bands follow the axis of the ring, with one large storm.
			var u := uv.x
			var v := uv.y - .21 * z
			var storm := Vector2((u + .46) * .68, (v - .19) * 1.4).length()
			v += .022 * noise.get_noise_2d(u * 4.0, v * 7.6)
			v += .041 * sin(storm * 48) * maxf(0, 1 - storm * 4)
			var turbulence := noise.get_noise_2d(u * 3.2, v * 39.0)
			var haze := .16 * sin(v * 15.0) + .13 * cos(v * 26.0) + .07 * sin(v * 66) + turbulence * .39
			var albedo := floori(3.2 + haze * 4.6 + v * .35)
			if storm < .094:
				albedo -= 2
			elif storm < .139:
				albedo += 1
			var idx := clampi(albedo + roundi(light * 2.05), 0, 7)
			var c := rgb(palette[idx])
			var dark := mix(palette[0], 0x202452 if night == 0 else 0x151237, .4 + .15 * cos(v * 18))
			var bounce := [0x7a72b0,0x7087a0,0x9964af][kind] as int
			var lit := smoothstep(-.25, .42, light)
			c = dark.lerp(c, floorf(lit * 7) / 7)
			if z < .46:
				c = c.lerp(rgb(bounce), .54 * (1 - z / .46))
			if z < .31 and light > -.12:
				c = c.lerp(rgb(palette[7]), .8 * smoothstep(-.12, .45, light))
			if z < .21 and light > .01:
				c = rgb(palette[8])
			if z < .19 and light < -.4:
				c = mix(c, palette[4], .57)
			# Light cast onto the upper latitudes by the rings.
			if v > .115 and v < .18 and light > .35:
				c = mix(c, palette[0], .32)
			pixel(px, py, c)
	_rings(true, slope)

func _rings(front: bool, slope: float) -> void:
	var bands := [
		[47, 51,0xffc87d,.13], [52,53,0xffdd99,.46], [54,58,0xffc371,.71],
		[59,60,0xffe8a6,.96], [61,62,0xe8a778,.66], [63,66,0xffffc5,.96],
		[67,67,0xffbd62,.81], [68,70,0xff9863,.54], [73,74,0xfff8bd,.87],
		[75,76,0xffdb9d,.44], [80,80,0xfff3c1,.83], [82,85,0xffda82,.12]
	]
	for y in range(-43, 44):
		for x in range(-88, 89):
			var p := Vector2(x, y).rotated(-slope)
			if (p.y > 0) != front:
				continue
			var u := roundi(Vector2(p.x, p.y / .233).length())
			if u < 47 or u > 85:
				continue
			for b in bands:
				if u < b[0] or u > b[1]:
					continue
				var tint := rgb(b[2])
				if kind == 2:
					tint = tint.lerp(rgb(0xa9e8ff), .57)
				if x > 0 and y < 0:
					tint = tint.lerp(rgb(0x9575af), .4)
				if night == 1:
					tint = tint.lerp(rgb(0xea92bc), .28)
				pixel(x, y, rgb(tint, b[3]))
				break
	# Super-fine arcs for the narrow bands.
	for radius in [53, 60, 66, 74, 80]:
		for i in range(285):
			var angle := i * PI / 284
			var p := Vector2(cos(angle) * radius, sin(angle) * radius * .233).rotated(slope)
			if not front:
				p = -p
			var tint := rgb(0xe9f5ff if kind == 2 else 0xfff4c0)
			if night == 1:
				tint = rgb(0xffc2ba)
			pixel(roundi(p.x), roundi(p.y), rgb(tint, .66 if radius == 60 or radius == 66 else .32))

func _clouds() -> void:
	randomize_from(6653 + 13 * kind)
	# Broad high-altitude streamers and a lower layer of warm billows.
	for i in range(46):
		var x := r(-240, 719)
		var y := r(43, 134)
		var ink := rgb(CLOUD[kind][night][r(1, 4)], rng.randf_range(.12, .38))
		rect(x, y, r(8, 36), 1, ink)
		rect(x - 8, y + 1, r(3, 11), 1, ink)
		if chance(.4):
			rect(x + 5, y - 3, r(4, 9), 1, ink)
	for cloud in [[-128,87,140,18],[-67,105,95,28],[23,76,104,14],[112,98,83,12],[188,103,77,9],[346,123,139,18],[426,82,118,17],[515,74,119,28],[611,92,89,20],[680,120,159,28]]:
		_bank(cloud[0], cloud[1], cloud[2], cloud[3], true)
	for cloud in [[-171,136,164,37],[-63,151,188,39],[28,130,167,44],[132,139,171,33],[231,144,112,22],[333,151,155,32],[437,136,185,46],[535,123,146,24],[630,141,173,34],[711,132,124,21]]:
		_bank(cloud[0], cloud[1], cloud[2], cloud[3], false)

func _bank(cx: int, floor_y: int, width: int, height: int, high: bool) -> void:
	var palette: Array = CLOUD[kind][night]
	var lumps := []
	for i in range(17):
		var dx := r(-width / 2, width / 2)
		var scale := 1.0 - absf(dx * 2.0 / width) * .88
		lumps.append([dx, r(width / 14, width / 5), roundi(scale * r(height / 2, height))])
	for x in range(-width / 2, width / 2 + 1):
		var h := 0
		for q in lumps:
			var dx: float = float(x - q[0]) / q[1]
			if absf(dx) <= 1:
				h = maxi(h, roundi(q[2] * sqrt(maxf(0, 1 - dx * dx))))
		if h == 0:
			continue
		h += int(noise.get_noise_2d((cx + x) / 7.0, floor_y * 1.0) * height * .17)
		for y in range(h):
			var body := y / float(height)
			var depth := (h - y) / float(height)
			var luma := 2.5 - body * 2.6 + depth * 2.1
			luma += .87 * noise.get_noise_2d((cx + x) / 18.0, (floor_y - y) / 6.0)
			if y == h - 1:
				luma -= 1.15
			if y < 2:
				luma -= 1.4
			var ink := rgb(palette[clampi(roundi(luma), 0, 5)])
			pixel(cx + x, floor_y - y, rgb(ink, .48 if high else .88))
	for i in range(11):
		var tx := cx + r(-width / 2, width / 2)
		var ty := floor_y + r(-2, 4)
		rect(tx, ty, r(3, width / 4), 1, rgb(palette[r(1,3)], .48 if high else .79))
