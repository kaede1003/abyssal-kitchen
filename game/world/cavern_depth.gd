extends RefCounted
## Painted-once parallax murals. Each layer has its own camera velocity in
## both axes. The chambers and foreground vegetation vary with the planet.
const WIDTH := 640
const DETAIL := 2
const FAR := Vector2(0.23, 0.67)
const MID := Vector2(0.52, 0.88)
const STOPS := [
	[-220, "17162d"], [0, "151939"], [98, "1c4b60"], [166, "33747a"],
	[218, "123352"], [311, "206a8e"], [375, "104966"], [428, "17364b"],
	[511, "2e7864"], [604, "223d50"], [652, "442443"], [734, "883048"],
	[808, "e06044"], [862, "612c4c"], [918, "35305b"], [1004, "505979"],
	[1096, "292653"], [1188, "212354"], [1320, "724488"], [1490, "3f336e"],
	[1610, "211d48"], [1940, "0f1027"],
]
static var _far: Texture2D
static var _mid: Texture2D

var _img: Image
var _rng := RandomNumberGenerator.new()
var _ratio: float


func _init() -> void:
	if _far:
		return
	_rng.seed = 53112
	_ratio = FAR.y
	_img = Image.create(WIDTH * DETAIL, _y(1900) * DETAIL, false, Image.FORMAT_RGBA8)
	_sky()
	_spires()
	_mines()
	_aqueducts()
	_fungi()
	_furnace()
	_temples()
	_fracture()
	_far = ImageTexture.create_from_image(_img)
	_ratio = MID.y
	_img = Image.create(WIDTH * DETAIL, _y(1900) * DETAIL, false, Image.FORMAT_RGBA8)
	_relief()
	_mid = ImageTexture.create_from_image(_img)
	_img = null


func paint(c: CanvasItem, cam: Vector2) -> void:
	_scroll(c, cam, FAR, _far)
	_scroll(c, cam, MID, _mid)


func _scroll(c: CanvasItem, cam: Vector2, scale: Vector2, texture: Texture2D) -> void:
	var origin := ((cam + Vector2(240, 135)) * scale).round() + Vector2(80, 37)
	origin.x = fposmod(origin.x, WIDTH)
	var w := minf(WIDTH - origin.x, 480.0)
	var size := Vector2(w, 270)
	c.draw_texture_rect_region(texture, Rect2(Vector2.ZERO, size), Rect2(origin * DETAIL, size * DETAIL))
	if w < 480:
		size.x = 480 - w
		c.draw_texture_rect_region(texture, Rect2(Vector2(w, 0), size), Rect2(Vector2(0, origin.y * DETAIL), size * DETAIL))


func _y(y: float) -> int:
	return roundi(y * _ratio) + 172


func _r(x: int, y: int, w: int, h: int, col: Color) -> void:
	if w < 1 or h < 1:
		return
	x = posmod(x, WIDTH)
	_img.fill_rect(Rect2i(x * DETAIL, y * DETAIL, w * DETAIL, h * DETAIL), col)
	if x + w > WIDTH:
		_img.fill_rect(Rect2i(0, y * DETAIL, (x + w - WIDTH) * DETAIL, h * DETAIL), col)


func _fine(x: int, y: int, w: int, h: int, col: Color) -> void:
	x = posmod(x, WIDTH * DETAIL)
	_img.fill_rect(Rect2i(x, y, w, h), col)
	if x + w > WIDTH * DETAIL:
		_img.fill_rect(Rect2i(0, y, x + w - WIDTH * DETAIL, h), col)


func _sky() -> void:
	for i in range(STOPS.size() - 1):
		var start := _y(STOPS[i][0])
		var end := _y(STOPS[i + 1][0])
		var a := Color(STOPS[i][1])
		var b := Color(STOPS[i + 1][1])
		for y in range(start, end, 3):
			var col := a.lerp(b, float(y - start) / (end - start))
			_r(0, y, WIDTH, 3, col)
			for u in range(3):
				_r(_rng.randi_range(0, WIDTH), y, _rng.randi_range(8, 64), 1, col.lightened(0.014))
	# Thin shafts filtering into the upper galleries.
	for region in [[-60, 177, "70ebce"], [153, 367, "43c5fc"], [374, 557, "a8df92"]]:
		var top := _y(region[0])
		var base := _y(region[1])
		for i in range(7):
			var x := _rng.randi_range(0, WIDTH)
			var width := _rng.randi_range(6, 43)
			for h in range(0, base - top, 4):
				var u := posmod(x - h / 4, WIDTH)
				var col := _img.get_pixel(u * DETAIL, (top + h) * DETAIL)
				var tint := Color(region[2])
				_r(u, top + h, width, 4, col.lerp(tint, 0.065))
				_r(u - 4, top + h, 2, 4, col.lerp(tint, 0.10))


func _spires() -> void:
	for row in [[182, "1b4156", "275366"], [375, "154260", "1b5575"],
			[578, "1a4650", "235955"], [821, "692842", "883346"],
			[1073, "302e56", "393c60"], [1370, "373265", "503b77"], [1620, "24244e", "352861"]]:
		var base := _y(row[0])
		var dark := Color(row[1])
		var lit := Color(row[2])
		for i in range(32):
			var x := _rng.randi_range(0, WIDTH)
			var w := _rng.randi_range(5, 15)
			var h := _rng.randi_range(23, 86)
			for j in range(0, h, 5):
				var a := w - w * j / h
				_r(x - a, base - j, a * 2, 5, dark)
				_r(x, base - j, a, 5, lit)
				if j % 10 == 0:
					_r(x + a - 1, base - j, 1, 5, lit.lightened(0.06))
		for x in range(0, WIDTH, 16):
			_r(x, base - _rng.randi_range(0, 11), 16, 18, dark)


func _mines() -> void:
	# A silhouette of a long-abandoned cable tram over the first grotto.
	var shadow := Color("133045")
	var trim := Color("315a67")
	var lamps := Color("f9a25c")
	var h := _y(125)
	# Old stepped pithead buildings rise from the canyon floor. Small
	# windows are cool except for the two lamps on the upper cable.
	for row in range(7):
		var x := 19 + 90 * row
		var y := h - _rng.randi_range(2, 18)
		_r(x, y, 22, 29, Color("18374c"))
		_r(x + 2, y, 14, 26, Color("204657"))
		_r(x + 4, y - 5, 13, 7, Color("193748"))
		_r(x + 8, y - 17, 4, 13, Color("173247"))
		_r(x + 7, y - 18, 6, 2, Color("2e5662"))
		_r(x - 1, y + 2, 24, 2, shadow)
		for i in range(5):
			_r(x + 2 + i * 3, y + 6, 2, 2, Color("9a775e") if i == 3 else trim)
		_r(x - 5, y + 12, 34, 13, shadow)
		_r(x - 6, y + 10, 36, 3, trim)
	for post in range(4):
		var x := post * 160 + 52
		_r(x, h - 43, 4, 69, shadow)
		_r(x + 10, h - 43, 4, 70, shadow)
		_r(x + 1, h - 42, 1, 66, trim)
		for j in range(6):
			for u in range(0, 8, 2):
				var start := u if j % 2 != 0 else 6 - u
				_r(x + 3 + u, h - 36 + start + 10 * j, 2, 3, shadow)
			_r(x + 3, h - 36 + 10 * j, 8, 1, shadow)
		_r(x - 6, h - 45, 26, 4, shadow)
		_r(x - 5, h - 45, 23, 1, trim)
		_r(x + 3, h - 50, 8, 5, shadow)
		_r(x + 4, h - 49, 3, 2, lamps)
		_fine(2 * x + 3, 2 * h - 81, 1, 76, Color("476978"))
		_fine(2 * x + 14, 2 * h - 106, 1, 6, trim)
		_fine(2 * x + 14, 2 * h - 107, 2, 2, lamps.darkened(0.3))
		for j in range(12):
			_fine(2 * x + 20, 2 * h - 79 + 8 * j, 4, 1, trim)
		for u in range(0, 160, 2):
			var sag := int(14.0 * sin(PI * u / 160.0))
			_r(x + u, h - 43 + sag, 2, 1, shadow)
			_fine((x + u) * 2, (h - 42 + sag) * 2, 4, 1, trim)
			if u % 32 == 2:
				_fine((x + u) * 2, (h - 42 + sag) * 2, 1, 4, shadow)
				_fine((x + u) * 2 - 1, (h - 42 + sag) * 2 + 3, 3, 1, Color("c47d52"))
		if post % 2 == 0:
			var cabin := x + 77
			_r(cabin, h - 29, 2, 6, shadow)
			_r(cabin - 6, h - 24, 14, 8, shadow)
			_r(cabin - 4, h - 22, 6, 3, lamps.darkened(0.24))
			_r(cabin - 1, h - 22, 1, 3, shadow)
			_r(cabin - 5, h - 16, 12, 2, shadow)
			_r(cabin - 5, h - 25, 12, 1, trim)
			_r(cabin + 4, h - 22, 2, 3, trim)
			_r(cabin - 3, h - 17, 6, 1, trim)
		else:
			_r(x + 95, h - 31, 1, 15, shadow)
			_r(x + 94, h - 17, 3, 3, lamps)
			_r(x + 93, h - 18, 5, 1, shadow)


func _aqueducts() -> void:
	var h := _y(278)
	for i in range(8):
		var x := i * 80 + 10
		var dark := Color("153453")
		var face := Color("235676")
		_r(x - 12, h, 75, 6, dark)
		_r(x - 12, h, 75, 1, face)
		_r(x, h, 13, 72, dark)
		_r(x + 10, h + 2, 4, 70, face)
		for j in range(6):
			_fine(2 * (x + 12), 2 * (h + 9 * j), 2, 11, Color("31708b"))
			_fine(2 * (x + 1), 2 * (h + 9 * j + 4), 1, 8, Color("29637d"))
		_r(x - 5, h - 7, 20, 10, dark)
		_r(x - 7, h - 9, 24, 3, face)
		_r(x - 2, h - 14, 6, 5, dark)
		for j in range(7):
			_r(x + 2, h + 7 + j * 8, 9, 1, face)
			_r(x + 6 + (j % 2) * 2, h + 8 + j * 8, 1, 4, face)
		_r(x - 2, h + 19, 18, 5, dark)
		_r(x - 2, h + 19, 18, 1, face)
		_r(x - 6, h + 37, 24, 3, dark)
		for j in range(4):
			_r(x - 20 + j * 4, h + 5 + j * 3, 20 - 4 * j, 3, dark)
			_r(x + 12, h + 5 + j * 3, 20 - 4 * j, 3, dark)
		if i % 3 != 0:
			var u := x + 32
			_r(x + 22, h - 1, 27, 2, Color("3091ad"))
			_r(x + 21, h - 3, 29, 2, Color("276887"))
			_r(u, h + 1, 9, 65, Color("2b779d"))
			_r(u + 2, h, 3, 57, Color("47a8c2"))
			_r(u + 7, h + 6, 2, 45, Color("235d83"))
			_fine(u * 2 + 3, h * 2, 1, 85, Color("67b8cc"))
			_fine(u * 2 + 11, h * 2 + 6, 1, 64, Color("55acca"))
			_r(u - 2, h, 14, 1, Color("60bdc8"))
			_r(u - 1, h + 32, 1, 7, Color("66c2d3"))
			for j in range(12):
				_r(u + _rng.randi_range(-7, 12), h + _rng.randi_range(39, 59), 1, 2, Color("4799b0"))


func _fungi() -> void:
	var h := _y(535)
	for i in range(17):
		var x := i * 37
		var size := _rng.randi_range(1, 3)
		var y := h + _rng.randi_range(-8, 23) - size * 16
		var stalk := Color("174857")
		var lamp := Color("bd7da0") if i % 3 else Color("86d996")
		_r(x - size, y, size * 3, h + 20 - y, stalk)
		_r(x - size, y + 3, size, h + 12 - y, Color("398272"))
		for j in range(5):
			var w := (8 - j) * size
			_r(x - w, y - j * size, w * 2, size, Color("254b5e"))
			_r(x - w, y - j * size, size, size, Color("507179"))
		_r(x - 6 * size, y + 1, 12 * size, 2, lamp.darkened(0.27))
		for gill in range(6):
			var u := x * 2 + (gill - 3) * 3 * size
			_fine(u, y * 2 - 4, 2, 2, lamp.darkened(0.45))
			_fine(u + 2, y * 2 + 3, 1, 4, lamp.darkened(0.15))
		_r(x - 4 * size, y + 1, 7 * size, 1, lamp)
		_r(x - 3 * size, y - 4 * size, 6 * size, 1, lamp.darkened(0.45))
		_r(x - 6 * size, y - 2 * size, 1, size, lamp.darkened(0.36))
		for lip in range(-5, 6, 2):
			_r(x + lip * size, y + 3, 1, 2, lamp.darkened(0.42))
		if i % 3 == 1:
			for j in range(5):
				_r(x + 2 * size, y + 9 + j * 3, 2 + j, 2, Color("336858"))
		for q in range(4):
			_r(x + _rng.randi_range(-4, 4) * size, y - _rng.randi_range(1, 3) * size, size, 1, lamp)
		if size > 1:
			_r(x + size * 4, y + 3, 1, 14, Color("62ab83"))
			_r(x + size * 4 - 1, y + 17, 3, 4, lamp)


func _furnace() -> void:
	# A smelter in the distance. Molten mineral spills down elevated
	# channels while slender chimneys trail off into the ceiling.
	var dark := Color("44203b")
	var deep := Color("341b34")
	var warm := Color("713043")
	var edge := Color("a43c40")
	var h := _y(780)
	for i in range(10):
		var x := i * 64 + _rng.randi_range(-9, 9)
		var y := h - _rng.randi_range(45, 109)
		var w := _rng.randi_range(5, 18)
		_r(x - w, y, w * 2, h - y + 20, dark)
		_r(x - w + 2, y, w / 2, h - y, warm)
		for j in range(4):
			_r(x - w - j * 2, y + j * 18, w * 2 + j * 4, 5, deep)
			_r(x - w - j * 2, y + j * 18, w * 2 + j * 4, 1, warm)
		if i % 3 == 1:
			# Fissures run the full height of a column and pool beneath it.
			var top := y + 3
			_r(x, top, 7, h - top + 16, Color("b03e44"))
			_r(x + 2, top + 2, 2, h - top + 13, Color("fa784c"))
			_r(x + 5, top, 1, h - top + 8, Color("e04b35"))
			_r(x - 2, top, 11, 2, Color("fb974a"))
			for j in range(4):
				_r(x + 1, top + _rng.randi_range(2, h - top), 3, 5, Color("ffac5a"))
		else:
			_r(x - 3, y - 12, 7, 14, dark)
			_r(x - 5, y - 14, 11, 2, warm)
			_r(x - 3, y - 8, 7, 1, edge)
			for j in range(2):
				_r(x - 3 + j * 6, y + 8, 2, 6, Color("df5b39"))
		if i % 2:
			for u in range(0, 80, 2):
				var sag := int(11.0 * sin(PI * u / 80.0))
				_r(x + u, h - 35 + sag, 2, 1, deep)
	_r(0, h + 4, WIDTH, 10, deep)
	_r(0, h + 3, WIDTH, 1, edge)
	for j in range(64):
		_fine(j * 20, 2 * h - 6, 2, 12, dark)
		_fine(j * 20, 2 * h - 5, 20, 1, dark)
		_fine(j * 20, 2 * h + 2, 20, 1, dark)
		_fine(j * 20 + 1, 2 * h + 12, 17, 2, warm)
		if j % 5 == 2:
			_fine(j * 20 - 1, 2 * h - 7, 4, 3, Color("d47847"))
	for j in range(80):
		var x := _rng.randi_range(0, WIDTH)
		var y := h - _rng.randi_range(4, 66)
		_r(x, y, 1, 1, Color("f08a4f") if j % 8 == 0 else Color("ae4e49"))


func _temples() -> void:
	var base := _y(1050)
	for i in range(10):
		var x := i * 64 + 12
		var y := base - _rng.randi_range(40, 99)
		var dark := Color("232849")
		_r(x, y, 16, base - y, dark)
		_r(x + 2, y + 1, 2, base - y - 1, Color("4a4764"))
		_r(x + 9, y, 4, base - y, Color("333150"))
		_r(x - 4, y, 24, 8, dark)
		_r(x - 2, y, 20, 2, Color("9d7473"))
		for j in range(4):
			_r(x + j * 2, y - (j + 1) * 3, 16 - 4 * j, 3, dark)
		_r(x + 7, y - 8, 2, 5, Color("e8b276"))
		_r(x + 7, y + 13, 2, 12, Color("4c918f"))


func _fracture() -> void:
	# A broken, moon-sized geode glimpsed in the deepest part of the rift.
	var cy := _y(1270)
	var cx := 281
	for y in range(-144, 145):
		var w := int(sqrt(144.0 * 144 - y * y))
		var light := Color("b174cf").lerp(Color("493975"), float(y + 144) / 288.0)
		_fine(2 * cx - w, 2 * cy + y, w * 2, 1, light)
		var scale := int(w * 1.22)
		_fine(2 * cx + w - scale, 2 * cy + y, scale, 1, light.lerp(Color("282555"), 0.57))
		if y % 12 == 0:
			_fine(2 * cx - int(w * 0.77), 2 * cy + y, int(w * 0.31), 2, light.darkened(0.10))
		_fine(2 * cx - w, 2 * cy + y, 2, 1, Color("e493f2"))
	for j in range(32):
		var x := _rng.randi_range(cx - 46, cx + 32)
		var y := cy + _rng.randi_range(-52, 43)
		_r(x, y, _rng.randi_range(3, 19), _rng.randi_range(2, 6), Color("775093"))
		_r(x + 2, y + 4, 5, 3, Color("593875"))
	for j in range(720):
		var angle := float(j) / 720 * TAU
		var point := Vector2(cos(angle) * 228, sin(angle) * 44).rotated(-0.32)
		if point.y > -point.x * 0.32 or point.length() > 143:
			_fine(2 * cx + int(point.x), 2 * cy + int(point.y), 3, 3, Color("9876c8"))
			_fine(2 * cx + int(point.x), 2 * cy + int(point.y) + 4, 2, 1, Color("cd8fcb"))
			_fine(2 * cx + int(point.x), 2 * cy + int(point.y) + 8, 2, 2, Color("ad8acf"))
	for i in range(500):
		var x := _rng.randi_range(0, WIDTH)
		var y := _y(_rng.randi_range(1145, 1640))
		_r(x, y, 1, 1, Color("eec3ff") if i % 10 == 0 else Color("8871bd"))
		if i % 33 == 0:
			_r(x - 1, y, 3, 1, Color("c297d7"))
			_r(x, y - 2, 1, 5, Color("c297d7"))
	for i in range(30):
		var x := _rng.randi_range(0, WIDTH)
		var y := _y(_rng.randi_range(1170, 1580))
		var h := _rng.randi_range(9, 30)
		for j in range(0, h, 2):
			var u := int(j * 0.4)
			var w := mini(j + 1, mini(h - j, h / 3))
			_r(x - u - w, y + j, w, 2, Color("513b87"))
			_r(x - u, y + j, w, 2, Color("382a63"))
			_r(x - u - w, y + j, 1, 2, Color("c38bdf"))


func _relief() -> void:
	for row in [[185, "11253c", "17374e"], [392, "10233e", "14304b"],
			[618, "14283d", "1b3a51"], [843, "311934", "55203b"],
			[1094, "181933", "272344"], [1399, "191835", "2d2053"], [1620, "151530", "202048"]]:
		var base := _y(row[0])
		var dark := Color(row[1])
		var light := Color(row[2])
		for x in range(0, WIDTH, 12):
			var h := _rng.randi_range(7, 24) + int(9.0 * sin(x * 0.04))
			_r(x, base - h, 12, h + 6, dark)
			_r(x, base - h, 12, 3, light)
		for j in range(9):
			var x := _rng.randi_range(0, WIDTH)
			var h := _rng.randi_range(26, 93)
			for q in range(0, h, 8):
				var w := maxi(1, int(11 * (1.0 - float(q) / h)))
				_r(x - w, base - q, w * 2, 8, dark)
				_r(x - w, base - q, w / 2, 8, light)
			_r(x - 2, base - h - 1, 4, 3, light.lightened(0.08))
	for j in range(13):
		var x := _rng.randi_range(0, WIDTH)
		var v := _y(_rng.randi_range(20, 1490))
		if v > _y(1110):
			continue
		for k in range(10):
			_r(x + k, v + k * 8, 3, 8, Color("101c3394"))
			_r(x + k + 4, v + k * 8, 1, 8, Color("101c336f"))
