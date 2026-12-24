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
const SPACING := [246, 238, 232, 208, 177]
const CENTER_X := 561
static var _glow: GradientTexture2D
var stage: String
var seats: int


func _init(phase: String, count := 3) -> void:
	stage = phase
	seats = clampi(count, 2, 6)
	size = UI.RECT.size
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


static func spacing(n: int) -> int:
	return SPACING[clampi(n, 2, 6) - 2]


static func center(i: int, n: int) -> int:
	return roundi(CENTER_X + (i - (n - 1) * .5) * spacing(n))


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


func _plank() -> void:
	# Caramel light catches just the front edge of the board beneath the plates.
	glow(self,Vector2(563,674),Vector2(715,46),Color("e39b5046"))
	rounded(self,Rect2(40,668,1042,14),Color("512939da"),5)
	rounded(self,Rect2(40,667,1042,9),Color("9a553e"),4)
	rounded(self,Rect2(42,667,1038,3),Color("efb16e"),2)
	for j in 6:
		var x := 126 + j * 174
		tile(self,x-45,667,90,1,Color("ffe5a8"))
		tile(self,x-50,674,27,1,Color("e09753"))
		tile(self,x+32,672,37,1,Color("d17945"))


func _rail() -> void:
	var x := center(0,seats) - mini(112,spacing(seats)/2)
	var end := center(seats-1,seats) + mini(112,spacing(seats)/2)
	var span := end - x
	glow(self, Vector2(CENTER_X,612),Vector2(span*.7,37),Color("fa944a3a"))
	rounded(self,Rect2(x,609,span,12),Color("180e20ac"),5)
	rounded(self,Rect2(x,604,span,11),Color("9a4e39"),5)
	rounded(self,Rect2(x,604,span,7),HONEY,4)
	tile(self,x+3,605,span-6,2,Color("ffe9ab"))
	for edge in [x,end]:
		rounded(self,Rect2(edge-5,600,11,18),Color("a15437"),3)
		rounded(self,Rect2(edge-4,600,9,13),HONEY,3)
		tile(self,edge-3,602,7,2,MILK)


func _bill() -> void:
	paper(self,Rect2(51,599,1046,186),1243)
	for y in range(614,778,19):
		draw_circle(Vector2(66,y),3.2,Color("6637479c"),true,-1,true)
	dashed(self,401,616,150,true)
	dashed(self,592,616,150,true)
	dashed(self,617,708,451)


func _draw() -> void:
	match stage:
		"prep": _plank()
		"service": _rail()
		"report": _bill()
