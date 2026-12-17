## Small software rasterizer used only when rebuilding the original pixel scenery.
## Colors are RGB integers unless a translucent Color is explicitly passed.
extends RefCounted

var image: Image
var origin := Vector2i.ZERO
var wrap := false
var rng := RandomNumberGenerator.new()

func blank(w: int, h: int, ox: int = 0, oy: int = 0, repeat_x: bool = false) -> void:
	image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	origin = Vector2i(ox, oy)
	wrap = repeat_x

func randomize_from(n: int) -> void:
	rng.seed = n

func r(a: int, b: int) -> int:
	return rng.randi_range(a, b)

func chance(probability: float) -> bool:
	return rng.randf() < probability

func choose(options: Array):
	return options[r(0, options.size() - 1)]

func rgb(ink, alpha: float = 1.0) -> Color:
	if ink is Color:
		return Color(ink, ink.a * alpha)
	return Color.hex((ink << 8) | roundi(alpha * 255))

func mix(a, b, ratio: float) -> Color:
	return rgb(a).lerp(rgb(b), clampf(ratio, 0, 1))

func gradient(stops: Array, ratio: float) -> Color:
	if ratio <= stops[0]:
		return rgb(stops[1])
	for i in range(2, stops.size(), 2):
		if ratio <= stops[i]:
			return mix(stops[i - 1], stops[i + 1], inverse_lerp(stops[i - 2], stops[i], ratio))
	return rgb(stops[-1])

func pixel(x: int, y: int, ink) -> void:
	x += origin.x
	y += origin.y
	if y < 0 or y >= image.get_height():
		return
	if wrap:
		x = posmod(x, image.get_width())
	elif x < 0 or x >= image.get_width():
		return
	var c: Color = rgb(ink)
	if c.a < 1:
		c = image.get_pixel(x, y).blend(c)
	image.set_pixel(x, y, c)

func rect(x: int, y: int, w: int, h: int, ink) -> void:
	if w < 1 or h < 1:
		return
	var c: Color = rgb(ink)
	if c.a < 1:
		for j in range(y, y + h):
			for i in range(x, x + w):
				pixel(i, j, c)
		return
	var left := posmod(x + origin.x, image.get_width()) if wrap else x + origin.x
	var top := y + origin.y
	image.fill_rect(Rect2i(left, top, w, h), c)
	if wrap and left + w > image.get_width():
		image.fill_rect(Rect2i(0, top, w - image.get_width() + left, h), c)

func line(x0: int, y0: int, x1: int, y1: int, ink) -> void:
	var length := maxi(absi(x1 - x0), absi(y1 - y0))
	if length == 0:
		pixel(x0, y0, ink)
		return
	for i in range(length + 1):
		var f := float(i) / length
		pixel(roundi(lerpf(x0, x1, f)), roundi(lerpf(y0, y1, f)), ink)

func path(points: Array, ink, close: bool = false) -> void:
	for i in range(2, points.size(), 2):
		line(points[i - 2], points[i - 1], points[i], points[i + 1], ink)
	if close:
		line(points[-2], points[-1], points[0], points[1], ink)

func poly(points: Array, ink) -> void:
	var top: int = points[1]
	var bottom := top
	for i in range(1, points.size(), 2):
		top = mini(top, points[i])
		bottom = maxi(bottom, points[i])
	var edges: Array[int] = []
	for y in range(top, bottom + 1):
		edges.clear()
		for i in range(0, points.size(), 2):
			var a: int = points[i - 1]
			var b: int = points[i + 1]
			if (a <= y and y < b) or (b <= y and y < a):
				edges.append(roundi(lerpf(points[i - 2], points[i], inverse_lerp(a, b, y))))
		edges.sort()
		for i in range(0, edges.size(), 2):
			rect(edges[i], y, edges[i + 1] - edges[i] + 1, 1, ink)
	path(points, ink, true)

func oval(x: int, y: int, rx: int, ry: int, ink) -> void:
	if ry <= 0:
		rect(x - rx, y, 2 * rx + 1, 1, ink)
		return
	for i in range(-ry, ry + 1):
		var d := float(i) / (ry + .18)
		var width := roundi(rx * sqrt(maxf(1 - d * d, 0)))
		rect(x - width, y + i, 2 * width + 1, 1, ink)

func disc(x: int, y: int, radius: int, ink) -> void:
	oval(x, y, radius, radius, ink)

func glow(x: int, y: int, rx: int, ry: int, ink, alpha: float, power: float = 1.5) -> void:
	var c := rgb(ink)
	for iy in range(-ry, ry + 1):
		var dy := float(iy) / ry
		var dx := roundi(sqrt(maxf(0, 1.0 - dy * dy)) * rx)
		for ix in range(-dx, dx + 1):
			var d := Vector2(float(ix) / rx, dy).length()
			pixel(x + ix, y + iy, Color(c, alpha * pow(maxf(0, 1 - d), power)))

func bevel(x: int, y: int, w: int, h: int, fill, light, shade) -> void:
	rect(x, y, w, h, fill)
	rect(x, y, w, 1, light)
	rect(x, y + 1, 1, h - 1, light)
	rect(x + w - 1, y + 1, 1, h - 1, shade)
	rect(x + 1, y + h - 1, w - 2, 1, shade)
