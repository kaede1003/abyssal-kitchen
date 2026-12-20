extends RefCounted
## The navigation mounts and the two ends of the meter stay clear of each
## other. Plate lamps report real parts, never a second pool of hit points.
const Dial = preload("res://game/world/dive_instruments.gd")
const Trim = preload("res://game/world/dive_enamel.gd")
const Atlas = preload("res://game/field/artwork.gd")
const Cast = preload("res://game/art/cast.gd")
const UI = preload("res://game/ui/ui.gd")
const Stage = preload("res://game/world/warden_stage.gd")
const Dens = preload("res://game/world/den_frames.gd")
const DEN_INDEX := {"ram":0, "bell":1, "moth":2}
const LEFT := 475
const RIGHT := 1007
const Y := 767
const WIDTH := RIGHT - LEFT
const OPEN := Color("7effda")
const AMBER := Color("ffcd70")
const INK := Color("0a0e1f")


static func identity(m: Dictionary) -> String:
	if m.has("hunt"): return m.hunt
	if m.get("elite", 0) > 0: return m.kind
	return m.get("warden", "B014")


static func _portrait(c: CanvasItem, m: Dictionary, key: String, tint: Color, late: bool) -> void:
	var at := Vector2(436, 752)
	var box := Rect2(at - Vector2.ONE * 37, Vector2.ONE * 74)
	Dial.cut(c, box, INK, 19)
	Dial.cut(c, box.grow(-3), tint.darkened(.38), 17)
	Dial.cut(c, box.grow(-5), Color("151b32"), 16)
	Dial.shadow(c, at, Vector2(78, 78), Color(tint, .28))
	if m.get("elite", 0) > 0:
		Cast.beast(c, at + Vector2.DOWN * 18, 0, key, 1, "idle", 2.4)
	elif DEN_INDEX.has(key):
		var frame:=11+(Dens.BANK if m.get("feral",late) else 0)
		var size:=Vector2(Dens.CELL)*.383
		c.draw_texture_rect_region(Dens.page(DEN_INDEX[key]),Rect2(at-size*.5,size),Rect2(Dens.region(frame)))
	elif key=="crown":
		preload("res://game/world/sky_frames.gd").owl_portrait(c,at,m.get("plumage",0),m.get("crest",true))
	elif key=="reef_king":
		c.draw_set_transform(at+Vector2(6,6),0.,Vector2.ONE*.78)
		preload("res://game/art/side/siege/siege_frames.gd").draw(c,Vector2.ZERO,1,6)
		c.draw_set_transform(Vector2.ZERO)
	elif key == "intercept":
		c.draw_set_transform(at, 0, Vector2.ONE * 1.08)
		preload("res://game/world/intercept_run_art.gd")._shrimp(c, Vector2(0, 6), 0, 0, false, late, 0)
		c.draw_set_transform(Vector2.ZERO)
	elif key == "forge":
		c.draw_set_transform(at + Vector2(7, 0), 0, Vector2.ONE * 1.17)
		preload("res://game/world/forge_chapter_art.gd")._shell(c, m, 0, 0)
		c.draw_set_transform(Vector2.ZERO)
	else:
		var picture := Atlas.texture(key)
		if picture:
			var size := Vector2(80, 70) if late else Vector2(72, 63)
			c.draw_texture_rect(picture, Rect2((at - size * .5).round(), size), false)
	for side in [-1, 1]:
		var tip := at + Vector2(0, side * 35)
		Dial.cut(c, Rect2(tip - Vector2(11, 4), Vector2(22, 8)), INK, 3)
		c.draw_rect(Rect2(tip - Vector2(7, 2), Vector2(14, 4)), tint)
		if late:
			for dx in [-14, 14]:
				c.draw_rect(Rect2(tip + Vector2(dx - 2, -2), Vector2(4, 4)), tint)


static func _read(c: CanvasItem, at: Vector2, label: String, width: int, size: int, hue: Color, align: int) -> void:
	var px := L10n.fit(UI.FONT, L10n.t(label), width, size, 12)
	Dial.readout(c, at, label, px, hue, align)


static func _parts(c: CanvasItem, m: Dictionary, tint: Color) -> void:
	var parts: Array = m.get("plates", m.get("plates_den", m.get("fins", [])))
	if parts.is_empty(): return
	var max_hp := int(m.get("plate_hp", 88 if m.has("fins") else 60))
	for i in parts.size():
		var at := Vector2(LEFT + 2 + 24 * i, Y + 17)
		var ratio := clampf(float(parts[i]) / max_hp, 0, 1)
		Dial.cut(c, Rect2(at - Vector2(2, 2), Vector2(23, 10)), INK, 3)
		c.draw_rect(Rect2(at, Vector2(19, 6)), Color("324057"))
		if ratio > 0:
			c.draw_rect(Rect2(at, Vector2(ceilf(19 * ratio), 6)), OPEN if m.get("lock", -1) == i and m.get("phase") == "stagger" else tint)


static func _header(c: CanvasItem, m: Dictionary, title: String) -> void:
	if m.has("hunt"): title = m.hunt_title
	_read(c, Vector2(LEFT, 730), title, WIDTH, 26 if Game.settings.get("large_text",false) else 22, Dial.WHITE, HORIZONTAL_ALIGNMENT_LEFT)


static func paint(c: CanvasItem, m: Dictionary, title: String, fraction: float, trail: float, hot: bool) -> void:
	var key := identity(m)
	var gate := key.begins_with("B")
	var ward: bool = m.get("ward", 0) == 1
	var late := fraction <= .5
	var accent := Stage.tint(int(key.substr(1))) if gate else AMBER
	if hot: accent = Dial.WHITE
	if m.get("opening", 0.0) > 0: accent = OPEN
	Dial.shadow(c, Vector2(727, 751), Vector2(925, 113), Color("070a1ce0"))
	_header(c, m, title)
	var track := Rect2(LEFT, Y - 11, WIDTH, 22)
	Dial.cut(c, track.grow(7), INK, 8)
	Dial.cut(c, track.grow(4), accent.darkened(.2), 6)
	Dial.cut(c, track.grow(2), INK, 4)
	c.draw_rect(track, Color("351e34"))
	if trail > fraction:
		c.draw_rect(Rect2(track.position, Vector2(roundf(WIDTH * trail), 22)), Color("ffda8d"))
	var filled := maxf(1, roundf(WIDTH * fraction))
	var tone := Color("ee9c25") if ward else (Color("ea3951") if late else Color("de4254"))
	c.draw_rect(Rect2(track.position, Vector2(filled, 22)), tone.darkened(.35))
	c.draw_rect(Rect2(track.position, Vector2(filled, 16)), tone)
	c.draw_rect(Rect2(track.position + Vector2.DOWN * 2, Vector2(filled, 3)), tone.lightened(.4))
	c.draw_rect(Rect2(LEFT + filled - 1, Y - 11, 2, 22), Color("ffefbaa6"))
	if gate and not m.has("plates"):
		# The half-health seal has a mechanical consequence. Keep the
		# pointer clear of the centered HP figures.
		Dial.cut(c, Rect2(LEFT + WIDTH * .5 - 6, Y - 20, 12, 10), INK, 4)
		Dial.cut(c, Rect2(LEFT + WIDTH * .5 - 4, Y - 18, 8, 7), AMBER if not late or ward else OPEN, 3)
	var tip := Vector2(RIGHT + 14, Y)
	for inset in [0, 3, 6]:
		var r: float = 15 - inset
		Dial.cut(c, Rect2(tip - Vector2.ONE * r, Vector2.ONE * 2 * r), INK if inset != 3 else accent, r - 1)
	Dial.cut(c, Rect2(tip - Vector2(5, 7), Vector2(10, 14)), accent, 4)
	c.draw_rect(Rect2(tip - Vector2(2, 4), Vector2(3, 4)), Dial.WHITE)
	Dial.caption(c, track.get_center(), "%d / %d" % [m.hp, m.total], 21 if Game.settings.get("large_text", false) else 17, Color.WHITE, 4)
	_parts(c, m, accent)
	_portrait(c, m, key, accent, late)
