extends RefCounted
## Cached nebula and a parallax star field. Coordinates are 1440 × 810.
static var sky: Texture2D
static var star_glow: Texture2D

static func _glow() -> Texture2D:
	if star_glow != null:
		return star_glow
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var d := Vector2(x - 23.5, y - 23.5).length() / 23.5
			var a := pow(maxf(0.0, 1.0 - d), 2.8)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	star_glow = ImageTexture.create_from_image(img)
	return star_glow

static func nebula() -> Texture2D:
	if sky != null:
		return sky
	var w := 960
	var h := 540
	var tex := Image.create(w, h, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = 808
	noise.fractal_octaves = 5
	noise.frequency = 0.0085
	var wisp := FastNoiseLite.new()
	wisp.seed = 1919
	wisp.fractal_octaves = 3
	wisp.frequency = 0.022
	for x in range(w):
		var fx := float(x) * 0.5
		var grad_x := clampf((fx - 150.0) / 180.0, 0.0, 1.0)
		for y in range(h):
			var fy := float(y) * 0.5
			var n := noise.get_noise_2d(float(x), float(y) * 1.65)
			var wv := wisp.get_noise_2d(float(x) * 1.2 + n * 28.0, float(y) * 1.9)
			var s: float = (fx * 0.43 + fy - 224.0) / 84.0
			var u := clampf(1.0 - absf(s) + n * 0.64 + wv * 0.14, 0.0, 1.0)
			var a := Color("060c1d").lerp(Color("241f46"), clampf(0.10 + n * 0.34 + u, 0.0, 1.0))
			var b := Color("1f5d7a").lerp(Color("7d427d"), grad_x)
			var col := a.lerp(b, u * u * clampf(n * 0.40 + 0.46 + wv * 0.12, 0.0, 1.0))
			if u > 0.62 and wv > 0.18:
				var rib := clampf((u - 0.62) * (wv - 0.18) * 1.85, 0.0, 0.35)
				col = col.lerp(Color("c984b8").lerp(Color("6ce2f0"), 1.0 - grad_x), rib)
			tex.set_pixel(x, y, col)
	sky = ImageTexture.create_from_image(tex)
	return sky

# Only the stars' brightness and horizontal drift depend on time. Store
# the original doubles for subpixel parallax: an unrounded x in a Vector2
# can move a star a full pixel when the view crosses a rounding boundary.
const DUST:=1650
const NEAR:=420
const LAMPS:=[Color("e8fdff"),Color("d8ddfc"),Color("fad29c"),Color("95d2e4")]
static var _dust_x:=PackedFloat64Array()
static var _dust:Array[Rect2]=[]
static var _near_x:=PackedFloat64Array()
static var _near:Array[Rect2]=[]


static func _star_layout()->void:
	if not _dust.is_empty():return
	for j in DUST:
		var px:=122.1683*j+sin(j*73.12)*120.0
		var py:=fposmod(92.171*j+cos(j*44.79)*156.0,810.0)
		_dust_x.append(px)
		_dust.append(Rect2(floorf(fposmod(px,1440.0)),floorf(py),1.35,1.35))
	for i in NEAR:
		var size:=1.0+float(i%3)*.75
		var y:=floorf(fposmod(i*153.112-sin(i*61.12)*124.0,810.0))
		_near_x.append(i*73.449-sin(i*18.81)*90.0)
		_near.append(Rect2(0.0,y,size,size))


static func stars(c: CanvasItem, t: float, travel: float = 0.0) -> void:
	c.draw_texture_rect(nebula(), Rect2(0, 0, 1440, 810), false)
	var halo := _glow()
	_star_layout()
	for j in DUST:
		var rect:=_dust[j]
		if travel!=0.0:rect.position.x=floorf(fposmod(_dust_x[j]-travel*.1,1440.0))
		var wave:=sin(j*1.79+t*.25)
		var a:=.12+.24*wave*wave
		var tint := Color(0.68, 0.84, 1.0, a) if j % 3 else Color(1.0, 0.80, 0.48, a)
		c.draw_rect(rect,tint)
	for i in NEAR:
		var rect:=_near[i]
		var size:=rect.size.x
		rect.position.x=floorf(fposmod(_near_x[i]-t*size*3.0-travel*size,1440.0))
		var bright := 0.52 + 0.34 * sin(i * 1.8 + t * 0.7)
		var tint:=Color(LAMPS[i%4],bright)
		c.draw_rect(rect,tint)
		if i % 24 == 7:
			var center := rect.position+Vector2.ONE
			c.draw_texture_rect(halo, Rect2(center - Vector2(11, 11), Vector2(22, 22)), false, Color(tint, bright * 0.45))
			c.draw_line(center - Vector2(7, 0), center + Vector2(7, 0), Color(tint, bright * 0.85), 1.2, true)
			c.draw_line(center - Vector2(0, 7), center + Vector2(0, 7), Color(tint, bright * 0.85), 1.2, true)
			c.draw_circle(center, 1.8, Color("fff7dc", bright))
