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
	var w := UI.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var start := (center + Vector2(-w * 0.5, px * 0.35)).round()
	if ink > 0:
		c.draw_string_outline(UI.FONT, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink, BLACK)
	c.draw_string(UI.FONT, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


static func stripes(c: CanvasItem, origin: Vector2, n: int, color := WARM) -> void:
	for i in n:
		var p := origin + Vector2(i * 8, 0)
		c.draw_line(p, p + Vector2(4, -7), color, 4)
