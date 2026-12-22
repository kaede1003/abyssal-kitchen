extends RefCounted
## Stamped metal, enamel scales and recessed indicator lamps for the winch,
## compass and the hinged field log. Coordinates here are UI points.

const UI = preload("res://game/ui/ui.gd")
const BLACK := Color("0b101d")
const CASE := Color("182131f9")
const CHROME := Color("516070")
const LIP := Color("8794a3")
const GLASS := Color("091322")
const WARM := Color("ffba59")
const PAPER := Color("fff1ce")
const SEA := Color("67e9c5")
const FOG := Color("9bafbd")


static func cut(c: CanvasItem, box: Rect2, fill: Color, bevel := 8.0) -> void:
	var a := box.position
	var b := box.end
	var r := minf(bevel, minf(box.size.x, box.size.y) * 0.5)
	c.draw_colored_polygon(PackedVector2Array([
		a + Vector2(r, 0), Vector2(b.x - r, a.y), Vector2(b.x, a.y + r),
		b - Vector2(0, r), b - Vector2(r, 0), Vector2(a.x + r, b.y),
		Vector2(a.x, b.y - r), a + Vector2(0, r),
	]), fill)


static func plate(c: CanvasItem, box: Rect2, fill := CASE, rim := CHROME, bevel := 11.0) -> void:
	var shadow := box
	shadow.position.y += 4
	cut(c, shadow, Color("030816a1"), bevel)
	cut(c, box, BLACK, bevel)
	cut(c, box.grow(-2), rim, bevel - 1)
	cut(c, box.grow(-4), fill, bevel - 2)
	c.draw_rect(Rect2(box.position + Vector2(bevel, 2), Vector2(box.size.x - bevel * 2, 1)), Color("d4dee575"))
	c.draw_rect(Rect2(box.position + Vector2(bevel, box.size.y - 3), Vector2(box.size.x - bevel * 2, 1)), Color("0c182cba"))


static func pin(c: CanvasItem, p: Vector2) -> void:
	c.draw_rect(Rect2(p - Vector2(3, 2), Vector2(6, 5)), BLACK)
	c.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), CHROME)
	c.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 1)), LIP)
	c.draw_rect(Rect2(p - Vector2(1, 0), Vector2(2, 1)), BLACK)


static func scale_bar(c: CanvasItem, area: Rect2, ratio: float, tint: Color, ticks := 12) -> void:
	var pitch := area.size.x / ticks
	var h := area.size.y
	cut(c, area.grow(2), BLACK, 3.0)
	for i in ticks:
		var amount := clampf(ratio * ticks - i, 0.0, 1.0)
		var slot := Rect2((area.position + Vector2(i * pitch, 0)).round(), Vector2(pitch - 2, h))
		c.draw_rect(slot, Color("263243"))
		if amount > 0.0:
			slot.size.x = maxf(1.0, roundf(slot.size.x * amount))
			c.draw_rect(slot, tint.darkened(0.29))
			c.draw_rect(Rect2(slot.position, slot.size - Vector2(0, 2)), tint)
			c.draw_rect(Rect2(slot.position, Vector2(slot.size.x, 2)), tint.lightened(0.25))


static func caption(c: CanvasItem, center: Vector2, text: String, px: int, tint := PAPER, ink := 0) -> void:
	text=L10n.t(text)
	var w := UI.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var start := (center + Vector2(-w * 0.5, px * 0.35)).round()
	if ink > 0:
		c.draw_string_outline(UI.FONT, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink, BLACK)
	c.draw_string(UI.FONT, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


static func stripes(c: CanvasItem, origin: Vector2, n: int, color := WARM) -> void:
	for i in n:
		var p := origin + Vector2(i * 8, 0)
		c.draw_line(p, p + Vector2(4, -7), color, 4)


# Flight overlay. The journal above keeps its own hinges and paper palette.
const WARDROBE = preload("res://game/art/robot/wardrobe.png")
const WHITE := Color("fff5e7")
const CORAL := Color("ff817e")
const CYAN := Color("72e4e4")
const BOTTOM := Color("101d31")
const FG := Color("c4d7de")
static var _fade: Texture2D


static func shadow(c: CanvasItem, center: Vector2, size: Vector2, tint: Color) -> void:
	# One shared, smooth alpha mask. The central plateau keeps the numerals
	# legible in daylight while its edges fade completely into the scenery.
	if _fade == null:
		var img := Image.create(192, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 192:
				var u := absf((x + 0.5) / 96.0 - 1.0)
				var v := absf((y + 0.5) / 64.0 - 1.0)
				var dist := pow(u * u * u + v * v * v, 1.0 / 3.0)
				var alpha := 1.0 - smoothstep(0.36, 1.0, dist)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
		_fade = ImageTexture.create_from_image(img)
	c.draw_texture_rect(_fade, Rect2(center - size * 0.5, size), false, tint)


static func readout(c: CanvasItem, p: Vector2, text: String, px: int, tint := WHITE,
		align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	text=L10n.t(text)
	var width := UI.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var dx := 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (1.0 if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0)
	var start := (p + Vector2(-width * dx, px * 0.35)).round()
	c.draw_string_outline(UI.FONT, start + Vector2(0, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color("08122270"))
	c.draw_string_outline(UI.FONT, start + Vector2(0, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Color("0a132595"))
	c.draw_string(UI.FONT, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


static func portrait(c: CanvasItem, center: Vector2, skin: int, over: bool) -> void:
	# A direct UV crop of the current robot's head. The transparent silhouette
	# comes from the 96-look wardrobe sheet, including each hat and visor.
	var index := clampi(skin, 0, 95)
	var src := Vector2((index % 16) * 128, (index / 16) * 112)
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var profile := PackedVector2Array([Vector2(31, 4), Vector2(89, 4), Vector2(89, 43),
		Vector2(80, 50), Vector2(72, 53), Vector2(54, 53), Vector2(42, 49), Vector2(31, 43)])
	for q in profile:
		points.append(center + (q - Vector2(61, 30)) * (1.46 if over else 1.36))
		uv.append((src + q) / WARDROBE.get_size())
	shadow(c, center + Vector2(0, 5), Vector2(108, 92), Color("0b162998") if not over else Color("66dac756"))
	c.draw_polygon(Transform2D(0.0, Vector2(0, 4)) * points, PackedColorArray([Color("11172da4")]), uv, WARDROBE)
	c.draw_polygon(points, PackedColorArray([Color.WHITE]), uv, WARDROBE)


static func capsule(c: CanvasItem, center: Vector2, width: float, height: float, color: Color) -> void:
	if width < 0.5:
		return
	var r := minf(width, height) * 0.5
	var left := center - Vector2(width * 0.5 - r, 0)
	var right := center + Vector2(width * 0.5 - r, 0)
	if width > 2.0 * r:
		c.draw_rect(Rect2(left.x, center.y - r, width - r * 2, r * 2), color)
	c.draw_circle(left, r, color)
	c.draw_circle(right, r, color)


static func glass(c: CanvasItem, origin: Vector2, width: float, level: float, tint: Color, over := false) -> void:
	var center := origin + Vector2(width * 0.5, 0)
	var filled := roundf(width * clampf(level, 0.0, 1.0))
	var height := 14.0 if over else 12.0
	capsule(c, center + Vector2(0, 1.5), width + 4, height + 5, Color("050c19a8"))
	capsule(c, center, width + 1, height + 1, Color("172638"))
	capsule(c, center, width, height, Color("243449"))
	if filled > 0:
		var position := origin + Vector2(filled * 0.5, 0)
		capsule(c, position, filled, height, tint.darkened(0.24))
		capsule(c, position + Vector2(0, -1), filled, height - 2, tint)
		if filled > 12.0:
			capsule(c, position - Vector2(0, 3), filled - 6, 2.2, tint.lightened(0.36))
		if filled > 6.0 and filled < width - 2.0:
			c.draw_circle(origin + Vector2(filled - 2.0, -0.5), height * 0.34, Color("ffffff85"))
	# Subtle precision quarter ticks inside the gauge tube
	for i in range(1, 4):
		var tx := roundf(origin.x + width * float(i) * 0.25)
		c.draw_line(Vector2(tx, origin.y - height * 0.42), Vector2(tx, origin.y + height * 0.42), Color("09142348"), 1.0)


static func heart(c: CanvasItem, center: Vector2, tint := CORAL) -> void:
	if tint == CORAL:
		preload("res://game/art/cast.gd").item(c, center, "heart", 2.35)
		return
	var origin := center - Vector2(12, 10)
	c.draw_rect(Rect2(origin + Vector2(3, 0), Vector2(6, 3)), tint)
	c.draw_rect(Rect2(origin + Vector2(15, 0), Vector2(6, 3)), tint)
	c.draw_rect(Rect2(origin + Vector2(0, 3), Vector2(24, 8)), tint)
	c.draw_rect(Rect2(origin + Vector2(3, 11), Vector2(18, 3)), tint)
	c.draw_rect(Rect2(origin + Vector2(6, 14), Vector2(12, 3)), tint)
	c.draw_rect(Rect2(origin + Vector2(9, 17), Vector2(6, 3)), tint)
	c.draw_rect(Rect2(origin + Vector2(4, 4), Vector2(4, 4)), Color("ffebdb"))


static func oxygen(c: CanvasItem, center: Vector2) -> void:
	preload("res://game/art/cast.gd").item(c, center, "oxygen", 2.35)


# One translucent surface per instrument group. Reuse the rounded path
# for the fill, single pale outline, and the narrow shadow at its foot.
static var _outlines := {}


static func backing(c: CanvasItem, area: Rect2, radius := 19.0) -> void:
	if not _outlines.has(area):
		var body := PackedVector2Array()
		var top := area.position + Vector2.ONE * radius
		var end := area.end - Vector2.ONE * radius
		var corners := [Vector2(end.x, top.y), end, Vector2(top.x, end.y), top]
		for side in 4:
			for i in 9:
				var phi := (side - 1 + i / 8.0) * (PI * 0.5)
				body.append(corners[side] + Vector2.from_angle(phi) * radius)
		var edge := body.duplicate()
		edge.append(body[0])
		var bottom := body.slice(11, 25)
		var top_arc := PackedVector2Array([Vector2(area.position.x + radius, area.position.y + 1.5), Vector2(area.end.x - radius, area.position.y + 1.5)])
		_outlines[area] = [body, edge, Transform2D(0, Vector2(0, 3.0)) * bottom,
			Transform2D(0, Vector2(0, -1.6)) * bottom, top_arc]
	var shape: Array = _outlines[area]
	c.draw_polyline(shape[2], Color("03081696"), 5.0, true)
	c.draw_colored_polygon(shape[0], Color("081526e2"))
	c.draw_polyline(shape[1], Color("050c19e8"), 3.6, true)
	c.draw_polyline(shape[1], Color("dfa958cc"), 1.8, true)
	c.draw_polyline(shape[4], Color("fff0c458"), 1.4, true)
	c.draw_polyline(shape[3], Color("7bd8e028"), 1.0, true)
