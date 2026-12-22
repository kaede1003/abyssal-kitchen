extends RefCounted
## Small enamel fittings in HUD pixels. Bevels and luminous edges repeat the
## brass and blue glass of the dive suit without covering the whole corner.
const UI = preload("res://game/ui/ui.gd")
const Dial = preload("res://game/world/dive_instruments.gd")
const Cast = preload("res://game/art/cast.gd")
const TEX_TUBE_HP: Texture2D = preload("res://game/art/v23/ui/tube_hp_frame.png")
const TEX_TUBE_O2: Texture2D = preload("res://game/art/v23/ui/tube_o2_frame.png")
const INK := Color("080f1f")
const BRASS := Color("eab258")
const BRASS_DIM := Color("a87e42")
const GOLD := Color("ffe9a6")
const GLASS := Color("13243afa")
const EDGE := Color("7b9eb0")


static func tile(c: CanvasItem, at: Vector2, selected: bool, hot: bool, small := false) -> void:
	var radius := 27.0 if small else (33.0 if selected else 31.0)
	var box := Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	var tex: Texture2D = UI.TEX_SLOT_SEL if (selected or hot) else UI.TEX_SLOT_BRASS
	c.draw_texture_rect(tex, box, false)
	if selected:
		c.draw_rect(Rect2(at + Vector2(-12, radius - 3.0), Vector2(24, 3)), GOLD)


static func hearts(c: CanvasItem, pos: Vector2, ratio: float, recent: float, danger: bool) -> void:
	# Riveted brass glass crimson liquid tube matching 05_ui_dive_hud_mockup.jpg
	var bar_pos := pos + Vector2(30, 0)
	var tube := Rect2(bar_pos, Vector2(264, 32))
	var fill_rect := Rect2(bar_pos + Vector2(12, 7), Vector2(238, 17))
	c.draw_rect(fill_rect, Color("140d1c"))
	var tail_w := roundf(fill_rect.size.x * clampf(recent, 0.0, 1.0))
	if tail_w > 1.0:
		c.draw_rect(Rect2(fill_rect.position, Vector2(tail_w, fill_rect.size.y)), Color("ffb89e", 0.52))
	var w := roundf(fill_rect.size.x * clampf(ratio, 0.0, 1.0))
	if w > 1.0:
		var base_col := Color("ff4848") if danger else Color("df3b44")
		c.draw_rect(Rect2(fill_rect.position, Vector2(w, fill_rect.size.y)), base_col.darkened(0.28))
		c.draw_rect(Rect2(fill_rect.position, Vector2(w, fill_rect.size.y - 3.0)), base_col)
		c.draw_rect(Rect2(fill_rect.position + Vector2(2, 1), Vector2(maxf(0.0, w - 4.0), 4.0)), Color("ff9e96", 0.72))
		if w > 6.0 and ratio < 0.99:
			c.draw_rect(Rect2(fill_rect.position.x + w - 2.0, fill_rect.position.y, 2.0, fill_rect.size.y), Color("fff2e0", 0.75))
	c.draw_texture_rect(TEX_TUBE_HP, tube, false)
	if danger:
		Dial.shadow(c, pos + Vector2(13, 16), Vector2(46, 46), Color("ff4c4070"))
	Cast.item(c, pos + Vector2(12, 16), "heart", 2.2)


static func oxygen(c: CanvasItem, pos: Vector2, ratio: float, tint: Color) -> void:
	# Riveted brass glass cyan liquid tube matching 05_ui_dive_hud_mockup.jpg
	var bar_pos := pos + Vector2(30, 0)
	var tube := Rect2(bar_pos, Vector2(264, 32))
	var fill_rect := Rect2(bar_pos + Vector2(12, 7), Vector2(238, 17))
	c.draw_rect(fill_rect, Color("0a1826"))
	var w := roundf(fill_rect.size.x * clampf(ratio, 0.0, 1.0))
	if w > 1.0:
		c.draw_rect(Rect2(fill_rect.position, Vector2(w, fill_rect.size.y)), tint.darkened(0.32))
		c.draw_rect(Rect2(fill_rect.position, Vector2(w, fill_rect.size.y - 3.0)), tint)
		c.draw_rect(Rect2(fill_rect.position + Vector2(2, 1), Vector2(maxf(0.0, w - 4.0), 4.0)), Color("d8ffff", 0.68))
		if w > 24.0:
			c.draw_circle(fill_rect.position + Vector2(w * 0.35, 10.0), 2.0, Color("e6ffff", 0.60))
			c.draw_circle(fill_rect.position + Vector2(w * 0.72, 8.0), 1.6, Color("e6ffff", 0.55))
		if w > 6.0 and ratio < 0.99:
			c.draw_rect(Rect2(fill_rect.position.x + w - 2.0, fill_rect.position.y, 2.0, fill_rect.size.y), Color("ffffff", 0.75))
	c.draw_texture_rect(TEX_TUBE_O2, tube, false)
	Dial.oxygen(c, pos + Vector2(12, 15))


static func minimap(c: CanvasItem, area: Rect2, over: bool) -> void:
	c.draw_style_box(UI.nine_slice(UI.TEX_FRAME_BRASS, 16.0, Color(1.12, 1.06, 0.96, 1.0) if over else Color.WHITE), area.grow(8))
	Dial.cut(c, area.grow(1), Color("081322"), 4)
