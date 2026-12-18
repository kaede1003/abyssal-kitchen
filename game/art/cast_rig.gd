extends RefCounted
## Pixel rig. Joints are local Transform2Ds. Keep their fractional positions for
## forward kinematics and snap only at rasterization, including mirrored poses.

const Detail = preload("res://game/art/cast_detail.gd")
const Sprites = preload("res://game/art/cast_sprites.gd")
const Icons = preload("res://game/art/cast_icons.gd")

# Hue-shifted four- and five-step ramps shared by actors and inventory.
const COLORS := {
	".": Color.TRANSPARENT, "#": Color("100f21"), "k": Color("1b1933"),
	"n": Color("2b2846"), "d": Color("3f405e"), "g": Color("58617b"),
	"b": Color("829cb4"), "s": Color("b9d2db"), "w": Color("fffff0"),
	"c": Color("fff0cb"), "e": Color("deb58f"), "t": Color("aa7257"),
	"h": Color("733e3b"), "r": Color("8a293c"), "R": Color("c33a39"),
	"l": Color("f75543"), "L": Color("ff886b"), "o": Color("a4462b"),
	"O": Color("e35f2b"), "T": Color("ff9038"), "q": Color("ffb868"),
	"y": Color("c68338"), "Y": Color("ffc645"), "A": Color("ffea89"),
	"m": Color("155450"), "M": Color("217a66"), "a": Color("36b18b"),
	"G": Color("88dc65"), "F": Color("d4f881"), "u": Color("14324f"),
	"U": Color("175979"), "v": Color("138c99"), "V": Color("29c1bf"),
	"i": Color("72ece1"), "I": Color("cefff0"), "j": Color("243474"),
	"J": Color("325eb4"), "B": Color("4999e5"), "C": Color("75d9ff"),
	"X": Color("daf8ff"), "p": Color("4c285f"), "P": Color("723e91"),
	"x": Color("a764ca"), "H": Color("cb95fc"), "E": Color("f0dafe"),
	"z": Color("8f3262"), "Z": Color("c94879"), "f": Color("f57b9b"),
	"S": Color("ffc1c3"),
}

# One cache per art grid. There are a finite number of possible angles per
# joint and no user-controlled strings in the keys.
static var _textures := {}
static var _rasters := {}
static var _rotated := {}

var density: int

var ink := Color.WHITE
var canvas: CanvasItem
var basis: Transform2D


func _init(c: CanvasItem, at: Vector2, facing: int, size: float) -> void:
	canvas = c
	# A 2× world canvas and a 1.5× portrait both have room for fine edges.
	density = 2 if size >= 1.5 or size * c.get_global_transform().x.length() >= 1.99 else 1
	basis = Transform2D(0.0, Vector2(-size if facing < 0 else size, size) / density, 0.0, (at*3).round()/3.0)
	canvas.draw_set_transform_matrix(basis)


func finish() -> void:
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


static func joint(parent: Transform2D, socket: Vector2, angle: float = 0.0) -> Transform2D:
	return parent * Transform2D(angle, socket)


static func _raster(id: String, grid: int) -> Image:
	var key := id if grid == 1 else id + "@2"
	if _rasters.has(key):
		return _rasters[key]
	var rows: Array = Detail.DATA[id] if grid == 2 else Sprites.DATA.get(id, Icons.DATA.get(id, []))
	assert(not rows.is_empty(), "Missing pixel tile %s" % id)
	var bitmap := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			bitmap.set_pixel(x, y, COLORS[row[x]])
	_rasters[key] = bitmap
	return bitmap


static func texture(id: String, grid: int = 1) -> Texture2D:
	var key := id if grid == 1 else id + "@2"
	if not _textures.has(key):
		_textures[key] = ImageTexture.create_from_image(_raster(id, grid))
	return _textures[key]


func snap(point: Vector2) -> Vector2:
	return (point * density).round() / density


func sprite(id: String, top_left: Vector2, tint: Color = Color.WHITE) -> void:
	canvas.draw_texture(texture(id, density), (top_left * density).round(), ink * tint)


# Rasterize rotated parts on the shared voxel grid. Angled tools never acquire
# subpixel diagonals and each required joint frame incurs this cost only once.
func hinge(id: String, bone: Transform2D, pivot: Vector2, flip: bool = false, tint: Color = Color.WHITE) -> void:
	var n := 32 * density
	var step := posmod(roundi(bone.get_rotation() * n / TAU), n)
	if step == 0 and not flip:
		sprite(id, bone.origin - pivot, tint)
		return
	var key := [id, density, step, flip, pivot]
	if not _rotated.has(key):
		var source := _raster(id, density)
		var bounds := Vector2(source.get_size())
		var pin := pivot * density
		var axis := Transform2D(step * TAU / n, Vector2.ZERO)
		if flip:
			axis.x = -axis.x
		var area := axis * Rect2(-pin, bounds)
		var offset := area.position.floor()
		var extent := Vector2i(area.end.ceil() - offset)
		var frame := Image.create(extent.x, extent.y, false, Image.FORMAT_RGBA8)
		var undo := axis.inverse()
		var start := undo * (offset + Vector2(0.5, 0.5)) + pin
		for y in extent.y:
			var p := start + y * undo.y
			for x in extent.x:
				if p.x >= 0.0 and p.y >= 0.0 and p.x < bounds.x and p.y < bounds.y:
					frame.set_pixel(x, y, source.get_pixel(int(p.x), int(p.y)))
				p += undo.x
		_rotated[key] = [ImageTexture.create_from_image(frame), offset]
	var stamp: Array = _rotated[key]
	canvas.draw_texture(stamp[0], (bone.origin * density).round() + stamp[1], ink * tint)


func rect(at: Vector2, width: int, height: int, color: String) -> void:
	canvas.draw_rect(Rect2((at * density).round(), Vector2(width, height) * density), ink * COLORS[color])


func dot(at: Vector2, color: String) -> void:
	canvas.draw_rect(Rect2((at * density).round(), Vector2.ONE * density), ink * COLORS[color])


func detail(at: Vector2, color: String) -> void:
	if density == 2:
		canvas.draw_rect(Rect2((at * 2).round(), Vector2.ONE), ink * COLORS[color])


# Square-ended pixel brush for connecting bones, cables and feelers.
func stroke(start: Vector2, end: Vector2, width: int, color: String) -> void:
	var a := (start * density).round()
	var b := (end * density).round()
	var delta := b - a
	var steps := maxi(absi(int(delta.x)), absi(int(delta.y)))
	var off := Vector2.ONE * floorf(width * 0.5) * density
	var col: Color = ink * COLORS[color]
	var cell := Vector2.ONE * width * density
	if is_zero_approx(delta.x) or is_zero_approx(delta.y):
		canvas.draw_rect(Rect2(a.min(b) - off, delta.abs() + cell), col)
		return
	for i in steps + 1:
		canvas.draw_rect(Rect2((a + delta * (float(i) / steps)).round() - off, cell), col)


func limb(a: Vector2, b: Vector2, width: int, color: String, rim: String = "") -> void:
	stroke(a, b, width + 2, "#")
	stroke(a, b, width, color)
	if rim != "":
		var off := Vector2(0, -floorf(width * 0.5)) if absf(a.x - b.x) >= absf(a.y - b.y) else Vector2(floorf(width * 0.5), 0)
		stroke(a + off, b + off, 1, rim)


func spark(at: Vector2, color: String, radius: int = 1) -> void:
	rect(at - Vector2(radius, 0), 2 * radius + 1, 1, color)
	rect(at - Vector2(0, radius), 1, 2 * radius + 1, color)
	dot(at, "w")
