extends RefCounted
## The satchel's amber weight and mint space tracks are independent.
## No averaged fill: reaching either limit can prevent the next pickup.
const Dial = preload("res://game/world/dive_instruments.gd")
const Enamel = preload("res://game/world/dive_enamel.gd")
const Cast = preload("res://game/art/cast.gd")
const AREA := Rect2(1190, 729, 230, 58)
const AMBER := Color("ffb05f")
const MINT := Color("56e0c2")
const WARNING := .8


static func levels() -> Vector2:
	return Vector2(Game.weight() / Game.attr("weight"), Game.volume() / Game.attr("volume")).clampf(0., 1.)


static func tip() -> String:
	# These two templates are also used in the field inventory translations.
	return "B 背包    ·    E 拾取\n负重 %s / %s 千克     容量 %d / %d 格" % [
		String.num(Game.weight(), 2), String.num(Game.attr("weight"), 2), Game.volume(), int(Game.attr("volume"))]


static func paint(c: Control, hot: bool, pressed: bool) -> void:
	var fill := levels()
	var full := fill.x >= 1. or fill.y >= 1.
	var rim := Dial.CYAN if hot else (Dial.CORAL if full else Enamel.BRASS_DIM)
	Dial.cut(c, Rect2(AREA.position + Vector2(0, 2.5), AREA.size), Color("03081490"), 9)
	Dial.cut(c, AREA, rim, 8)
	Dial.cut(c, AREA.grow(-1.5), Color("16121ce8") if full else Color("0b1627e8"), 7)
	var center := AREA.position + Vector2(31, 29)
	Cast.item(c, center + Vector2.DOWN * int(pressed) * 2, "pack", 3.9 if hot else 3.7)
	_track(c, center + Vector2(37,-10), fill.x, true)
	_track(c, center + Vector2(37, 10), fill.y, false)


static func _track(c: Control, p: Vector2, ratio: float, mass: bool) -> void:
	var tint := AMBER if mass else MINT
	var full := ratio >= 1.
	if full:tint = Dial.CORAL
	# A scale weight with a handle, and four little compartment cells.
	if mass:
		c.draw_rect(Rect2(p.x-4, p.y-8, 8, 6), tint)
		c.draw_rect(Rect2(p.x-2, p.y-6, 4, 3), Enamel.GLASS)
		for row in 3:
			c.draw_rect(Rect2(p.x-6-row, p.y-2+row*3, 12+row*2, 3), tint)
		c.draw_rect(Rect2(p.x-4, p.y, 3, 2), Enamel.GOLD)
	else:
		for i in 4:
			c.draw_rect(Rect2(p.x-7+i%2*8, p.y-7+i/2*8, 6, 6), tint)
	var h := 12 if Game.settings.large_text else 10
	Dial.scale_bar(c, Rect2(p.x+16, p.y-h/2, 122, h), ratio, tint, 10)
	# A second, non-colour signal distinguishes a tight fit from a full pack.
	var end := p + Vector2(148, 0)
	if full:
		c.draw_rect(Rect2(end.x-2, end.y-7, 4, 9), Dial.CORAL)
		c.draw_rect(Rect2(end.x-2, end.y+4, 4, 3), Dial.CORAL)
	elif ratio >= WARNING:
		c.draw_polyline(PackedVector2Array([end+Vector2(-3,-5),end+Vector2(2,0),end+Vector2(-3,5)]),Enamel.GOLD,3.)
	else:
		c.draw_rect(Rect2(end.x-2,end.y-2,4,4),Enamel.EDGE)
