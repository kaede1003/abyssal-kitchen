extends RefCounted
## The two amber jaws point at a live counter. After the armour opens the
## jaws break outward and reveal a mint, four-pointed core. Shape matters
## as much as colour against a bright cave floor.
const INK := Color("160f29")
const PEARL := Color("fffae1")
const GOLD := Color("ffb336")
const OPEN := Color("70ffde")


static func arrow(c: CanvasItem, p: Vector2, dir: float, size: float, tone: Color) -> void:
	var points := PackedVector2Array([
		p - Vector2(dir*size, size), p, p - Vector2(dir*size, -size)])
	c.draw_polyline(points, INK, 3.7)
	c.draw_polyline(points, tone, 1.9)
	c.draw_rect(Rect2(p.round() - Vector2.ONE, Vector2(2, 2)), PEARL)


static func core(c: CanvasItem, p: Vector2, t: float, m: Dictionary, small := false) -> void:
	var active: bool = m.get("opening", 0.) > 0.
	var scale := .74 if small else 1.
	var pulse := sin(t*8.) if Game.settings.get("motion", true) else 0.
	var tone := OPEN if active else GOLD
	var spread := (10. + pulse if active else 7. - pulse)*scale
	for side: float in [-1., 1.]:
		arrow(c, p + Vector2(side*spread, 0), side if active else -side, 4.*scale, tone)
	if not active: return
	var rays := PackedVector2Array()
	for i in 8:
		var radius := 2.2 if i%2 else 7. + pulse
		rays.append(p + Vector2.from_angle(i*TAU/8.)*radius*scale)
	rays.append(rays[0])
	c.draw_colored_polygon(rays.slice(0, 8), PEARL)
	c.draw_polyline(rays, INK, 3.)
	c.draw_polyline(rays, OPEN, 1.4)
