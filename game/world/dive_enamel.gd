extends RefCounted
## Small enamel fittings in HUD pixels. Terraria-style faceted hearts,
## segmented diving cylinder O2 bar, and crisp single-rim matte HUD sockets.
const Dial = preload("res://game/world/dive_instruments.gd")
const Cast = preload("res://game/art/cast.gd")
const INK := Color("07101d")
const BRASS := Color("eab258")
const BRASS_DIM := Color("435b76")
const GOLD := Color("ffe9a6")
const GLASS := Color("0d1828e8")
const EDGE := Color("5e7b98")


static func tile(c: CanvasItem, at: Vector2, selected: bool, hot: bool, small := false) -> void:
	var radius := 26.0 if small else (32.0 if selected else 30.0)
	var box := Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	var rim := Dial.CYAN if hot else (BRASS if selected else BRASS_DIM)
	var fill := Color("241e18f0") if selected else GLASS
	Dial.cut(c, Rect2(box.position + Vector2.DOWN * 2.5, box.size), Color("03081498"), 8)
	Dial.cut(c, box, rim, 8)
	Dial.cut(c, box.grow(-1.6), fill, 7)
	var sheen := box.grow(-2.5)
	sheen.size.y *= 0.42
	Dial.cut(c, sheen, Color("ffd78a26") if selected else Color("b4dcff12"), 6)
	if selected:
		c.draw_rect(Rect2(at + Vector2(-12, radius - 3.0), Vector2(24, 2.5)), GOLD)


static func hearts(c: CanvasItem, pos: Vector2, ratio: float, recent: float, danger: bool) -> void:
	# Clip the same faceted sprite at its fill boundary. A partial heart corresponds
	# to the exact fraction left, even after a hull upgrade.
	var source: Rect2 = Cast.IconAtlas.REGIONS.heart
	var sheet := Cast._icon_sheet()
	for i in 10:
		var at := pos + Vector2(i * 23, 0)
		var dest := Rect2(at, Vector2(24, 24))
		var fill := clampf(ratio * 10.0 - i, 0, 1)
		var tail := clampf(recent * 10.0 - i, 0, 1)
		c.draw_texture_rect_region(sheet, Rect2(at + Vector2.DOWN * 2, dest.size), source, INK)
		if fill < 1.0:
			c.draw_texture_rect_region(sheet, dest, source, Color("534563"))
		if tail > fill:
			c.draw_texture_rect_region(sheet, Rect2(at, Vector2(24 * tail, 24)), Rect2(source.position, Vector2(48 * tail, 48)), Color(.74, .62, .79, .52))
		if fill > 0.0:
			if danger:
				Dial.shadow(c, dest.get_center(), Vector2(40, 38), Color("ff4c4070"))
			c.draw_texture_rect_region(sheet, Rect2(at, Vector2(24 * fill, 24)), Rect2(source.position, Vector2(48 * fill, 48)))


static func oxygen(c: CanvasItem, pos: Vector2, ratio: float, tint: Color) -> void:
	# Segmented diving cylinder with distinct end valve, crisp over any biome.
	Dial.oxygen(c, pos + Vector2(11, 7))
	var start := pos + Vector2(29, 0)
	Dial.cut(c, Rect2(start - Vector2(3, 3), Vector2(202, 20)), INK, 5)
	Dial.cut(c, Rect2(start - Vector2(1.5, 1.5), Vector2(199, 17)), BRASS_DIM, 4)
	Dial.scale_bar(c, Rect2(start, Vector2(196, 14)), ratio, tint, 10)
	c.draw_rect(Rect2(start + Vector2(199, 3), Vector2(5, 8)), INK)
	c.draw_rect(Rect2(start + Vector2(199, 4), Vector2(3, 6)), BRASS)
	c.draw_rect(Rect2(start + Vector2(200, 4), Vector2(1, 3)), GOLD)


static func minimap(c: CanvasItem, area: Rect2, over: bool) -> void:
	var line := Dial.CYAN if over else BRASS_DIM
	Dial.cut(c, Rect2(area.position + Vector2(-4, -2), area.size + Vector2(8, 8)), Color("03081490"), 8)
	Dial.cut(c, area.grow(3.5), line, 7)
	Dial.cut(c, area.grow(1.5), Color("091424"), 6)

