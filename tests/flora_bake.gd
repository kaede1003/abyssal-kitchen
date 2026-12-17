extends SceneTree
## Bake the 9 joint poses of each brush specimen. A single material atlas
## is shared by every cave. Run with --headless --script tests/flora_bake.gd
const Brush = preload("res://tests/vista_paint.gd")
const SIZE := Vector2i(56, 48)
const FOOT := Vector2(28, 44)
const PALETTE := [
	# ink, back shade, stalk, leaf, sun, dew, deep petal, petal, light, pollen
	[0x101727,0x173339,0x23614f,0x4b9a53,0x94ce58,0xdded87,0x963f41,0xef6e45,0xffbf64,0xfff1ad],
	[0x161728,0x322838,0x79513c,0xaa773c,0xf1b248,0xffde82,0xa82f4b,0xe85254,0xff966a,0xfff1b0],
	[0x0f172b,0x173449,0x20625d,0x339c77,0x72d697,0xc0eb9d,0x683757,0xd15c88,0xf6ab9a,0xffeda5],
	[0x10182c,0x192a46,0x245467,0x388b96,0x70d8c0,0xc3ffdc,0x315393,0x428ed2,0x7af5ea,0xecffff],
	[0x16152d,0x31234a,0x514277,0x8061a1,0xc79ad9,0xffd4dc,0x853b79,0xdf63ac,0xff9fbd,0xffeba4],
	[0x15152b,0x25293e,0x394866,0x5a8098,0x9bc1c4,0xcaf0ec,0x715066,0xda7057,0xffae69,0xffeaa8]
]
var b := Brush.new()
var p: Array
var flex := 0.0
var errors := 0


func _initialize() -> void:
	var atlas := Image.create(SIZE.x * 36, SIZE.y * 5 * PALETTE.size(), false, Image.FORMAT_RGBA8)
	for band in PALETTE.size():
		p = PALETTE[band]
		for form in 20:
			for pose in 9:
				b.blank(SIZE.x, SIZE.y)
				b.randomize_from(132879 + form * 73)
				flex = float(pose - 4) / 4.0
				if form < 5:
					_grass(form)
				elif form < 8:
					_fern(form - 5)
				elif form < 12:
					_flower(form - 8)
				elif form < 16:
					_cap(form - 12)
				elif form < 18:
					_rosette(form - 16)
				else:
					_reeds(form - 18)
				_trim()
				var cell := Vector2i((form % 4) * 9 + pose, band * 5 + form / 4)
				atlas.blit_rect(b.image, Rect2i(Vector2i.ZERO, SIZE), cell * SIZE)
	errors += int(atlas.save_png("res://game/art/strata/bloom.png") != OK)
	print("Baked ", 20 * 9 * PALETTE.size(), " flora poses, ", errors, " failures")
	quit(errors)


func _trim() -> void:
	# There should be at least one opaque foot in every pose. All stems
	# embed into the darker mass painted around the root at y=44.
	var anchored := false
	for x in range(12,45):
		if b.image.get_pixel(x, 44).a >= .99:
			anchored = true
			break
	if not anchored:
		errors += 1


func _line(a: Vector2, z: Vector2, ink) -> void:
	b.line(roundi(a.x), roundi(a.y), roundi(z.x), roundi(z.y), ink)


func _shape(points: Array, ink) -> void:
	var pixel: Array = []
	for pos: Vector2 in points:
		pixel.append(roundi(pos.x))
		pixel.append(roundi(pos.y))
	b.poly(pixel, ink)


func _turn(origin: Vector2, length: float, angle: float, stride: float) -> Vector2:
	# A circular arc of fixed length. Flexing increases the curvature,
	# never the length of the stalk or the size of the flower.
	if absf(angle) < .001:
		return origin + Vector2(0, -length * stride)
	var a := angle * stride
	return origin + (length / angle) * Vector2(1.0 - cos(a), -sin(a))


func _blade(origin: Vector2, length: float, width: float, angle: float, tone: int, spring := 1.0) -> void:
	var a := clampf(angle + flex * spring * 1.84, -2.25, 2.25)
	var stalk := _turn(origin, length, a, .29)
	var middle := _turn(origin, length, a, .58)
	var high := _turn(origin, length, a, .79)
	var tip := _turn(origin, length, a, 1.0)
	var q := Vector2.RIGHT.rotated(.29 * a) * width
	var r := Vector2.RIGHT.rotated(.58 * a) * width * .86
	var s := Vector2.RIGHT.rotated(.79 * a) * width * .5
	_shape([origin, stalk-q, middle-r, high-s, tip, high+s, middle+r, stalk+q], p[0])
	_shape([origin, stalk-q*.65, middle-r*.72, high-s*.66, tip.lerp(high,.24),
			high+s*.32, middle+r*.60, stalk+q*.62], p[tone-1])
	_shape([stalk-q*.53, middle-r*.72, high-s*.42, tip.lerp(high,.29), high,
			middle+r*.20, stalk], p[tone])
	if width > 2:
		_line(middle-r*.56, high-s*.46, p[tone+1])
		if width > 3:
			_line(stalk, middle, p[tone])
	else:
		_line(high, tip.lerp(high,.33), p[tone+1])


func _stem(root: Vector2, height: int, angle: float, width := 1.5) -> Vector2:
	var old := root
	for j in range(1, 8):
		var tip := _turn(root, height, angle, float(j)/7.0)
		for k in range(-ceili(width), ceili(width)+1):
			var offset := Vector2(k,0)
			_line(old+offset, tip+offset, p[0 if absi(k) >= width else (3 if k < 0 else 2)])
		old = tip
	return old


func _base(span := 14) -> void:
	b.oval(28,44,span,2,p[0])
	b.oval(28,43,span-2,2,p[1])


func _grass(style: int) -> void:
	var span: int = [15,17,13,17,14][style]
	var max_h: int = [25,31,22,32,27][style]
	_base(span+1)
	for i in range(8):
		var x := roundi(lerpf(-span,span,i/7.0))
		var h := b.r(12,max_h) - absi(x)/4
		var a := x * .055 + b.r(-44,44)*.012
		_blade(FOOT+Vector2(x,0), h, b.r(17,31)*.1, a, 2)
	for i in 6:
		var x := roundi(lerpf(-span+3,span-3,i/5.0))
		var angle := x * .065 + b.r(-46,41)*.013
		_blade(FOOT+Vector2(x,0), b.r(15,max_h), b.r(19,36)*.1, angle, 3 + int(i % 4 == 1))
	if style in [1,4]:
		var a := .41 + flex*1.41
		var v := _stem(FOOT + Vector2(4,0), max_h, a, 1.0)
		var u := Vector2.UP.rotated(a)
		_line(v-u, v+u*5, p[3])
		_line(v, v+u*4, p[5])
		_line(v+Vector2(1,0), v+u*3+Vector2(1,0), p[4])
	for j in 4:
		_blade(FOOT + Vector2(j*6-9,0), b.r(8,14), 2.8, b.r(-11,11)*.1, 3, .66)


func _fern(style: int) -> void:
	_base(13)
	for i in 6:
		var at := FOOT + Vector2((i-2)*3,0)
		_blade(at,b.r(15,25),b.r(32,49)*.1, (i-2)*.65,2)
	var theta := [-1.45,.45,1.2][style] as float
	var angle := clampf(theta+flex*1.19,-1.8,1.8)
	var root := FOOT - Vector2(signf(theta)*4,0)
	var height := 31 if style == 1 else 29
	_stem(root, height, angle)
	for i in 5:
		var t := float(i+1)/6.0
		var base := _turn(root,height,angle,t)
		var axis := Vector2.UP.rotated(angle*t)
		for side: int in [-1,1]:
			var normal := axis.orthogonal()*side
			var tip := base + (axis*.61+normal)*(9.3-i*.88)
			var mid := base.lerp(tip,.51)
			_shape([base,mid+axis*3,tip,mid-axis*2.7], p[0])
			_shape([base+axis,mid+axis*2,tip.lerp(mid,.19),mid-axis],p[3])
			_line(mid+axis,tip.lerp(mid,.35),p[4])
	for j in 4:
		_blade(FOOT + Vector2(j*5-8,0),b.r(13,19),4.0,(j-1.5)*.78,3,.84)


func _blossom(at: Vector2, angle: float, style: int, size: float) -> void:
	var n := 6 if style % 2 else 5
	var center := at.round()
	for j in n:
		var a := TAU * j/n + angle*.58
		var petal := Vector2.UP.rotated(a) * size
		var s := petal.orthogonal() * .49
		var end := center + petal
		_shape([center, end-petal*.28+s, end+petal*.24, end-petal*.28-s],p[0])
		_shape([center, end-petal*.31+s*.68, end, end-petal*.24-s*.65],p[6])
		_shape([center+petal*.24, end-petal*.29+s*.53, end, end-petal*.21-s*.37],p[7])
		_line(end-petal*.31+s*.42,end,p[8])
	b.disc(roundi(at.x), roundi(at.y), 2, p[6])
	b.disc(roundi(at.x), roundi(at.y)-1, 1, p[9])


func _flower(style: int) -> void:
	_base()
	for j in 6:
		_blade(FOOT+Vector2(-9+j*4,0), b.r(14,22), 3.9, (j-2.5)*.63, 2)
	var n := 3 if style % 2 else 2
	for i in n:
		var x: int = [-7,3,10][i]
		var a := clampf(x*.045+flex*1.07,-1.2,1.2)
		var h: int = [22,31,16][i]
		var tip := _stem(FOOT+Vector2(x,0),h,a)
		_blossom(tip,a,style,[5,7,4][i])
	for i in 4:
		_blade(FOOT + Vector2(i*5-8,0),b.r(10,19),4.5,(i-1.5)*1.2,3,.67)


func _umbrella(at: Vector2, h: int, radius: int, angle: float, shape: int) -> void:
	var center := _stem(at,h,angle,2.1)
	var u := Vector2.RIGHT.rotated(angle*.7) * radius
	var v := Vector2.UP.rotated(angle*.7) * radius * (1.25 if shape == 2 else .85)
	var l := center-u
	var r := center+u
	_shape([at-Vector2(2,0),center-u*.24,center+u*.23,at+Vector2(2,0)],0xb88676)
	_line(at-Vector2(1,0),center-u*.10,0xffdfae)
	_shape([l-v*.1,l+v*.45,center-u*.56+v*.99,center+u*.18+v*1.12,
			r-u*.14+v*.57,r+v*.08,center+u*.54-v*.22,center-u*.36-v*.29],p[0])
	_shape([l+u*.12,center-u*.28+v*.16,r-u*.12,center+u*.55-v*.14,center-u*.38-v*.14], 0xeeb993)
	for j in [-.6,-.2,.25,.59]:
		_line(center+u*j,center+u*j*.5-v*.17,0xffeabc)
	_shape([l+u*.09,l+u*.10+v*.41,center-u*.49+v*.92,center+u*.15+v,
			r-u*.19+v*.5,r-u*.10+v*.05,center+v*.19],p[6])
	_shape([l+u*.11+v*.23,center-u*.50+v*.86,center+u*.19+v*.91,
			center+u*.57+v*.68,center+u*.61+v*.33,center+v*.28],p[7])
	_shape([center-u*.7+v*.52,center-u*.44+v*.82,center+v*.88,center-u*.12+v*.67],p[8])
	if radius > 7:
		_line(center-u*.63+v*.66,center-u*.47+v*.82,p[9])
		_line(center+u*.28+v*.58,center+u*.39+v*.62,p[8])
		_line(center-u*.15+v*.41,center-u*.02+v*.47,p[9])


func _cap(style: int) -> void:
	_base(13)
	var tilt := flex*.58
	_umbrella(FOOT-Vector2(6,0),22 if style%2 else 19,11,tilt-.26,style)
	_umbrella(FOOT+Vector2(7,0),13 if style%2 else 16,8,tilt+.34,(style+2)%4)
	if style >= 2:
		_umbrella(FOOT+Vector2(1,0),8,6,tilt,style)
	for j in 5:
		_blade(FOOT + Vector2(j*6-12,0),b.r(6,11),2.5,b.r(-13,13)*.1,3,.63)


func _rosette(style: int) -> void:
	_base(15)
	for i in 7:
		var angle := (i-3)*.65
		_blade(FOOT+Vector2(i*2-6,0), b.r(18,26), 4.1, angle, 2+i%2)
	for j in 5:
		_blade(FOOT+Vector2((j-2)*4,0), 14+(j%2)*5, 4.2, (j-2)*.88,3+int(j==style),.76)


func _reeds(style: int) -> void:
	_base()
	for i in 8:
		_blade(FOOT+Vector2(i*4-14,0),b.r(13,26),2.1,b.r(-8,8)*.13,2+i%2)
	for j in 4:
		var a := clampf((j-1.5)*.31+flex*1.54,-1.78,1.78)
		var head := _stem(FOOT+Vector2(-9+j*6,0),b.r(13,26),a)
		var axis := Vector2.UP.rotated(a)
		var n := axis.orthogonal()
		_shape([head,head+n*2+axis*2,head+n*2+axis*6,head+axis*8,
				head-n*2+axis*5,head-n*2+axis*2],p[0])
		_line(head+axis*2,head+axis*6,p[7 if style else 4])
		_line(head+axis*4+n,head+axis*6+n,p[9 if style else 5])
