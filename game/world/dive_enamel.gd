extends RefCounted
## Small enamel fittings in HUD pixels. Bevels and luminous edges repeat the
## brass and blue glass of the dive suit without covering the whole corner.
const Dial = preload("res://game/world/dive_instruments.gd")
const Cast = preload("res://game/art/cast.gd")
const INK := Color("080f21")
const BRASS := Color("f1ab53")
const GOLD := Color("ffe6a1")
const GLASS := Color("1b304afa")
const EDGE := Color("557994")


static func tile(c: CanvasItem, at: Vector2, selected: bool, hot: bool, small := false) -> void:
	var edge := Dial.CYAN if hot else (BRASS if selected else EDGE)
	var radius := 26.0 if small else (32.0 if selected else 30.0)
	var box := Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2)
	var inset := 5.0 if selected or hot else 4.0
	Dial.cut(c, Rect2(box.position + Vector2.DOWN * 3, box.size), Color("030819ab"), 8)
	Dial.cut(c, box, INK, 8)
	Dial.cut(c, box.grow(-2), edge, 7)
	Dial.cut(c, box.grow(-inset), Color("653a28") if selected else GLASS, 5)
	var sheen := box.grow(-inset)
	sheen.size.y *= .56
	Dial.cut(c, sheen, Color("ffb5333b") if selected else Color("a3d6ff17"), 5)
	c.draw_rect(Rect2(box.position + Vector2(9, 2), Vector2(radius * 2 - 18, 2)), edge.lightened(.36))
	if selected:
		for side in [-1, 1]:
			c.draw_rect(Rect2(at + Vector2(side * 28 - 2, -5), Vector2(4, 10)), GOLD)
		c.draw_rect(Rect2(at + Vector2(-12, 27), Vector2(24, 3)), GOLD)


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
	# A segmented diving cylinder with a distinct valve remains legible
	# when oxygen and health are both in the red.
	Dial.oxygen(c, pos + Vector2(11, 7))
	var start := pos + Vector2(29, 0)
	Dial.cut(c, Rect2(start - Vector2(4, 4), Vector2(204, 22)), INK, 5)
	Dial.cut(c, Rect2(start - Vector2(2, 2), Vector2(200, 18)), Color("517688"), 4)
	Dial.scale_bar(c, Rect2(start, Vector2(196, 14)), ratio, tint, 10)
	c.draw_rect(Rect2(start + Vector2(199, 3), Vector2(4, 8)), INK)
	c.draw_rect(Rect2(start + Vector2(199, 4), Vector2(2, 6)), BRASS)


static func minimap(c: CanvasItem, area: Rect2, over: bool) -> void:
	var line := Dial.CYAN if over else Color("6694a8")
	Dial.cut(c, area.grow(6), INK, 8)
	Dial.cut(c, area.grow(4), line, 7)
	Dial.cut(c, area.grow(2), Color("0d1c32"), 6)
	for x in [area.position.x, area.end.x]:
		for y in [area.position.y, area.end.y]:
			var dx := 1 if x == area.position.x else -1
			var dy := 1 if y == area.position.y else -1
			c.draw_rect(Rect2(Vector2(x - 2 + 5 * dx, y - 3 * dy - 1), Vector2(6, 2)), BRASS)
			c.draw_rect(Rect2(Vector2(x - 3 * dx - 1, y - 2 + 5 * dy), Vector2(2, 6)), BRASS)
