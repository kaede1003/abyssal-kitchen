extends Control
## A brass rail, serving board and paper receipt rest on the same ground
## as the ship. Side instruments share the standard bridge backplate.
const UI = preload("res://game/ui/ui.gd")
const BLACK := Color("111224")
const WOOD := Color("67373c")
const COPPER := Color("ae5939")
const HONEY := Color("edaa5d")
const BRIGHT := Color("ffcf78")
const GLASS := Color("6be2d2")
const CORAL := Color("ff8c8e")
const MILK := Color("fff5e4")
const FOG := Color("c6cbda")
const DIM := Color("9998a5")
const PAPER := Color("fff1d4")
const PRINT := Color("382536")
const BROWN := Color("79504b")
const OXIDE := Color("b83d48")
const LEAF := Color("12675f")
const DOCK_RECT := Rect2(16, 636, 1408, 160)
const RAIL_X := 28
const RAIL_Y := 646
const RAIL_W := 1084
const RAIL_H := 140
const CONSOLE_RECT := Rect2(1124, 646, 288, 140)
const TICKET_Y := 650
const TICKET_H := 132
const SPACING := [232, 228, 224, 218, 182]
const CENTER_X := 570
static var _glow: GradientTexture2D
var stage: String
var seats: int


func _init(phase: String, count := 3) -> void:
	stage = phase
	seats = clampi(count, 2, 6)
	size = UI.RECT.size
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


static func ticket_width(n: int) -> int:
	return 171 if clampi(n, 2, 6) >= 6 else 204


static func ticket_gap(n: int) -> int:
	match clampi(n, 2, 6):
		2: return 28
		3: return 24
		4: return 20
		5: return 14
		_: return 11


static func ticket_rect(i: int, n: int) -> Rect2:
	var cnt := clampi(n, 2, 6)
	var w := ticket_width(cnt)
	var g := ticket_gap(cnt)
	var total := cnt * w + (cnt - 1) * g
	var x0 := RAIL_X + roundi((RAIL_W - total) * 0.5)
	return Rect2(x0 + i * (w + g), TICKET_Y, w, TICKET_H)


static func prep_card_rect(index: int, page_size := 6) -> Rect2:
	var w := 171
	var g := 11
	var total := page_size * w + (page_size - 1) * g
	var x0 := RAIL_X + roundi((RAIL_W - total) * 0.5)
	return Rect2(x0 + index * (w + g), TICKET_Y, w, TICKET_H)


static func spacing(n: int) -> int:
	return ticket_width(n) + ticket_gap(n)


static func center(i: int, n: int) -> int:
	var r := ticket_rect(i, n)
	return roundi(r.position.x + r.size.x * 0.5)


static func soft(label: Label, opacity := .68) -> Label:
	if label.get_theme_color("font_color").get_luminance() < 0.45:
		return label
	label.add_theme_color_override("font_shadow_color", Color(BLACK, opacity))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 2)
	return label


static func tile(c: CanvasItem, x: float, y: float, w: float, h: float, ink: Color) -> void:
	c.draw_rect(Rect2(roundi(x),roundi(y),roundi(w),roundi(h)),ink)


static func rounded(c: CanvasItem, box: Rect2, tint: Color, radius := 6) -> void:
	var r := minf(radius, minf(box.size.x, box.size.y) * .5)
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.set_corner_radius_all(roundi(r))
	style.corner_detail = 6
	style.anti_aliasing = true
	style.anti_aliasing_size = .8
	c.draw_style_box(style, box)


static func dot(c: CanvasItem, point: Vector2, color: Color, r: int) -> void:
	tile(c, point.x-r, point.y-1, 2*r+2, 2, color)
	tile(c, point.x, point.y-r-1, 2, 2*r+2, color)
	tile(c, point.x, point.y-1, 2, 2, MILK)


static func glow(c: CanvasItem, at: Vector2, radius: Vector2, tint: Color) -> void:
	if _glow == null:
		_glow = GradientTexture2D.new()
		var g := Gradient.new()
		g.colors = PackedColorArray([Color.WHITE, Color(1,1,1,.78), Color(1,1,1,.2), Color(1,1,1,0)])
		g.offsets = PackedFloat32Array([0.0,.36,.76,1.0])
		_glow.width = 256
		_glow.height = 128
		_glow.gradient = g
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(.5,.5)
		_glow.fill_to = Vector2(1,.5)
	c.draw_texture_rect(_glow,Rect2(at-radius,radius*2),false,tint)


static func paper(c: CanvasItem, area: Rect2, key: int, active := false) -> void:
	var x := int(area.position.x)
	var y := int(area.position.y)
	var w := int(area.size.x)
	var h := int(area.size.y)
	var face := Color("fff8e4") if active else PAPER
	rounded(c,Rect2(x+2,y+5,w,h-1),Color("10082165"),5)
	rounded(c,Rect2(x,y,w,h-4),face,5)
	tile(c,x+7,y,w-14,2,Color("fffbea"))
	# A fine cut at the bottom is all that separates a check from its roll.
	for k in range(0,w,10):
		var inset := posmod(k/10*11+key,4)
		var width := mini(10,w-k)
		tile(c,x+k,y+h-11,width,11-inset,face)
		tile(c,x+k,y+h-inset,width,1,Color("efc79e"))
	var rng := RandomNumberGenerator.new()
	rng.seed = key
	for _i in roundi(area.get_area()/670):
		tile(c, x + rng.randi_range(8,w-16), y + rng.randi_range(7,h-12),rng.randi_range(2,6),1,Color("a84e2417"))


static func dashed(c: CanvasItem, x: int, y: int, length: int, vertical := false) -> void:
	for k in range(0,length-2,9):
		tile(c,x if vertical else x+k,y+k if vertical else y,1 if vertical else 5,5 if vertical else 1,Color("bd855765"))


func _divider() -> void:
	tile(self, 1117, 654, 1, 126, Color("8a664266"))
	tile(self, 1118, 654, 1, 126, Color("fff8e4aa"))


func _plank() -> void:
	_divider()
	# Subtle recessed brass shelf trim under the 6 parchment dish cards
	rounded(self, Rect2(34, 783, 1072, 3), Color("8a66423d"), 2)
	tile(self, 36, 783, 1068, 1, Color("fff6e090"))


func _rail() -> void:
	_divider()
	var left_r := ticket_rect(0, seats)
	var right_r := ticket_rect(seats - 1, seats)
	var x := int(left_r.position.x) - 8
	var end := int(right_r.end.x) + 8
	var span := end - x
	# Clean antique brass ticket rail tucked neatly along the top edge of the order rail
	rounded(self, Rect2(x, 646, span, 5), Color("8a623488"), 3)
	tile(self, x + 4, 647, span - 8, 1, Color("ffe5a8c8"))
	for edge in [x, end]:
		draw_circle(Vector2(edge, 648.5), 3.2, Color("7d562d"), true, -1, true)
		draw_circle(Vector2(edge, 648.0), 1.6, Color("f6d58b"), true, -1, true)


func _bill() -> void:
	_divider()
	var box := Rect2(RAIL_X, RAIL_Y, RAIL_W, RAIL_H)
	rounded(self, box, Color("faf1dc88"), 9)
	# Subtle brass hairline rim for the checkout receipt area
	var style := StyleBoxFlat.new()
	style.bg_color = Color.TRANSPARENT
	style.border_color = Color("8a664258")
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.anti_aliasing = true
	draw_style_box(style, box)
	for y in range(660, 778, 18):
		draw_circle(Vector2(42, y), 2.5, Color("8a66424a"), true, -1, true)
	dashed(self, 376, 658, 116, true)
	dashed(self, 558, 658, 116, true)
	dashed(self, 576, 720, 518)


func _draw() -> void:
	match stage:
		"prep": _plank()
		"service": _rail()
		"report": _bill()
