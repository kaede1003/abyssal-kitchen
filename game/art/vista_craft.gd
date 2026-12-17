## Mechanical assembly and motion for the Pepper. Local coordinates are the
## native pixels of the 384×190 starship atlas. (192,190) is ground contact.
extends RefCounted

const ATLAS = preload("res://game/art/vista/spacecraft.png")
const Interior = preload("res://game/food/interior.gd")
const INK := Color("0a142b")
const COOL := Color("68f5ef")
const EDGE := Color("99b0c1")
const STEEL := Color("425878")
const AMBER := Color("ffbd4e")
const CORAL := Color("e6433b")
const IVORY := Color("fff2d1")

var c: CanvasItem
var base: Vector2
var time: float
var f: int
var u: float

func _init(canvas: CanvasItem, p: Vector2, t: float, facing: int, scale_factor: float) -> void:
	c = canvas
	base = p.round()
	time = t
	f = -1 if facing < 0 else 1
	u = scale_factor

func _at(x: float, y: float) -> Vector2:
	return base + Vector2((x - 192) * f, y - 190) * u

func _piece(x: float, y: float, source: Rect2, w: float = 0.0, h: float = 0.0, tint: Color = Color.WHITE) -> void:
	if w <= 0:
		w = source.size.x
	if h <= 0:
		h = source.size.y
	var origin := _at(x + (w if f < 0 else 0.0), y)
	c.draw_texture_rect_region(ATLAS, Rect2(origin, Vector2(w * f, h) * u), source, tint)

func _rect(x: float, y: float, w: float, h: float, ink: Color) -> void:
	c.draw_rect(Rect2(_at(x + (w if f < 0 else 0.0), y), Vector2(w, h) * u), ink)

func _bar(x0: float, y0: float, x1: float, y1: float, w: float, ink: Color) -> void:
	c.draw_line(_at(x0, y0), _at(x1, y1), ink, maxf(.5, w * u), false)

func draw(hangar: int, stove: int, deployment: float, thrust: float, damaged: bool, cabin: Callable = Callable(), biome: int = 0, seats: int = 3) -> void:
	var d := clampf(deployment, 0.0, 1.0)
	var power := clampf(thrust, 0.0, 1.0)
	var gear := smoothstep(.0, .24, d)
	var gate := smoothstep(.28, .47, d)
	var opening := smoothstep(.38, .74, d)
	var marquee := smoothstep(.55, .81, d)
	var pier := smoothstep(.75, .94, d) if hangar > 0 else 0.0
	if d >= .22 and power <= .01:
		_rect(36, 188, 302, 5, Color("110e303e"))
		_rect(64, 189, 248, 3, Color("140f2d4b"))
	if gear > .02:
		_legs(gear)
	if power > .01:
		_thrust(power, damaged, gear)
	if damaged:
		_smoke()
	_piece(0, 0, Rect2(0, 0, 384, 190))
	if not cabin.is_valid() and opening > 0:
		Interior.still(c, Rect2(_at(54, 58), Vector2(224 * f, 74) * u), biome, seats, stove)
		_hotplate()
	# Opposing shutters slide into the armoured hull at a fixed scale.
	var upper := roundi((1.0 - opening) * 39)
	var lower := roundi((1.0 - opening) * 35)
	if upper > 0:
		_piece(54, 58, Rect2(384, 119 - upper, 224, upper))
	if lower > 0:
		_piece(54, 132 - lower, Rect2(384, 119, 224, lower))
	if marquee > .02:
		var h := maxi(1, roundi(52 * marquee))
		_piece(70, 52 - h, Rect2(616, 0, 96, 56), 96, h)
	if pier > .02:
		_pier(pier, hangar)
	if gate > 0:
		_stairs(gate)
	if hangar > 0 and d > .82 and not cabin.is_valid():
		_docking(hangar, smoothstep(.82, 1.0, d))
	_window_lights(damaged)
	if cabin.is_valid():
		cabin.call(Rect2(_at(54, 58), Vector2(224, 74) * u))

func _legs(gear: float) -> void:
	for i in [0, 1]:
		var side := -1 if i == 0 else 1
		var pivot := 123 if i == 0 else 229
		var knee := pivot + roundi(side * gear * 31)
		var foot := pivot + roundi(side * gear * 44)
		var joint_y := roundi(139 + gear * 24)
		var feet_y := roundi(142 + gear * 40)
		_bar(pivot,137,knee,joint_y,21,INK)
		_bar(pivot,137,knee,joint_y,15,STEEL)
		_bar(pivot,135,knee,joint_y - 3,4,EDGE)
		_bar(pivot+side*5,137,knee+side*4,joint_y-1,4,CORAL)
		_bar(pivot+side*2,137,knee+side*2,joint_y-1,2,IVORY)
		_bar(knee,joint_y,foot,feet_y+3,13,INK)
		_bar(knee,joint_y,foot,feet_y+3,8,STEEL)
		_bar(knee - side * 2,joint_y,foot - side * 2,feet_y+3,3,EDGE)
		_bar(pivot - side * 13,146,foot,feet_y,9,INK)
		_bar(pivot - side * 13,146,foot,feet_y,3,EDGE)
		_bar(pivot - side * 13,146,pivot + side * 9,146 + gear * 14,6,CORAL)
		_bar(pivot - side * 13,144,pivot + side * 9,144 + gear * 14,2,IVORY)
		_piece(knee - 9, joint_y - 9, Rect2(104,304,19,19))
		_piece(foot - 16, feet_y, Rect2(68,305,32,8))

func _stairs(gate: float) -> void:
	var h := maxi(1,roundi(83 * gate))
	var w := maxi(1,roundi(63 * gate))
	_piece(61 - w, 107, Rect2(447 - w,160,w,h))
	if gate > .82:
		_rect(33, 98, 18, 33, INK)
		_rect(34, 100, 16, 30, Color("673140"))
		_rect(34, 99, 2, 30, AMBER)
		_rect(49, 99, 2, 30, AMBER)
		_rect(34, 97, 17, 3, IVORY)
		_rect(37, 101, 11, 25, Color("38263b"))
		for i in range(3):
			_rect(37, 128 - 3*i, 11, 1, CORAL)
		_rect(39, 103, 7, 2, COOL)
		_rect(52, 115, 2, 5, COOL)
		_rect(36, 129, 16, 2, AMBER)
		_piece(27, 86, Rect2(133,304,32,32))

func _pier(progress: float, level: int) -> void:
	var span := roundi(166 * progress)
	var edge := 54 - span
	_piece(edge, 128, Rect2(0,192,span,30))
	if progress < .97:
		return
	for x in [edge + 5, -12]:
		_rect(x,120,4,12,INK)
		_rect(x+1,120,2,9,EDGE)
		_rect(x-1,118,6,4,AMBER)
		_piece(x - 14,104,Rect2(133,304,32,32),32,32,Color(1,1,1,.55 + .35 * sin(time * 4)))
	if level > 1:
		_rect(-104,142,87,5,INK)
		_rect(-102,142,12,4,CORAL)
		_rect(-98,143,6,1,IVORY)
		for i in range(6):
			_rect(-83+i*11,143,7,2,COOL)
		for x in [-107, -12]:
			_bar(x,118,x,100,3,INK)
			_bar(x,118,x,100,1,EDGE)
			_rect(x-2,98,5,3,COOL)
			_piece(x-16,83,Rect2(169,304,32,32))

func _docking(level: int, ready: float) -> void:
	# Begin parked, so reduced-motion views and the start of the launch
	# sequence agree. The shuttle leaves before the berth finishes folding.
	var k := fposmod(time + 5.8, 16.0)
	var distance := 1 - smoothstep(0,2.2,k) + smoothstep(13.8,16.0,k)
	var departure := 1.0 - ready
	var center := _at(-56 - 90 * distance - 694 * departure * departure, 116 - 71 * sqrt(distance) - 326 * departure)
	distance = maxf(distance, departure)
	tender(c, center, time, f, minf(1,distance * 4), 2 * u, level - 1)
	if k > 2.45 and k < 13.35 and ready > .995:
		var progress := smoothstep(2.45,5.65,k) - smoothstep(10.15,13.35,k)
		if progress < .99:
			var x := -21 + roundi(progress * 66)
			var frame := posmod(floori(time * 9.0),4)
			var direction := f if k < 8.0 else -f
			var stamp := Rect2(_at(x - 12 * f,100),Vector2(24 * direction,32) * u)
			c.draw_texture_rect_region(ATLAS,stamp,Rect2(392 + 28 * frame,0,24,32))

func _hotplate() -> void:
	_rect(218,101,16,9,INK)
	_rect(219,102,14,6,STEEL)
	_rect(220,102,3,5,EDGE)
	_rect(217,100,18,2,IVORY)
	_rect(224,98,5,2,STEEL)
	for i in range(3):
		var k := fposmod(time * .93 + i / 3.0, 1.0)
		var x := 223 + roundi(sin(k * 7 + time * 1.6)) + i * 2
		_rect(x, 97 - roundi(k * 12), 2, 4, Color(1,.94,.71,.84 * (1.0 - k)))

func _window_lights(damaged: bool) -> void:
	if damaged:
		_bar(236,30,228,35,2,IVORY)
		_bar(228,35,238,44,2,IVORY)
		_bar(228,35,218,30,1,IVORY)
		_piece(284,93,Rect2(133,304,32,32),32,32,Color(1,1,1,.64 + .23 * sin(time * 11)))
	else:
		_piece(283,92,Rect2(169,304,32,32),32,32,Color(1,1,1,.57 + .21 * sin(time * 2)))
		_piece(148,0,Rect2(133,304,32,32),32,32,Color(1,1,1,pow(maxf(0,sin(time*4.5)),3)))
		var glint := fposmod(time,7.4)
		if glint < 1.3:
			var x := 187 + roundi(glint * 51)
			_bar(x,28,x-12,37,3,Color("c0ffe680"))

func _thrust(power: float, damaged: bool, gear: float) -> void:
	var frame := posmod(floori(time * 12), 4)
	var burn := power * (.39 + .24 * sin(time * 18) if damaged else 1.0)
	var width := maxf(2.0, roundf(burn * 96))
	for y in [54,77]:
		_piece(3 - width,y-13,Rect2(frame*64,240,64,32),width,26)
	var lift := maxf(power * gear, clampf(1.0 - absf(power - .34) * 2.2,0,1))
	lift *= minf(1.0, power * 6)
	if damaged:
		lift *= .61 + .29 * sin(time * 20)
	if lift > .08:
		for x in [132,195]:
			var jet_height := minf(57 - 18 * gear, 57 * lift)
			_piece(x,151,Rect2(256+frame*32,240,27,48),27,maxf(1,roundf(jet_height)))

func _smoke() -> void:
	for i in range(6):
		var k := fposmod(time * .85 + i / 6.0, 1.0)
		var w := 31 + roundf(69 * k)
		var x := -1 - roundf(k * 243) - roundf(w / 2)
		var y := 56 - roundf(k * (86 + sin(k * 7 + time * 2) * 34))
		_piece(x,y,Rect2(i%4*16,304,16,16),w,w,Color(1,1,1,1 - k))
	for i in range(13):
		var k := fposmod(time * 1.72 + i / 13.0, 1.0)
		var dx := 9 - k * (79 + 22 * (i % 6))
		var dy := 75 + sin(i * 2.1) * k * 84 - k * 30
		_rect(roundf(dx),roundf(dy),4,4,Color(1,.51 + .35 * k,.18,1 - k))

static func tender(canvas: CanvasItem, p: Vector2, t: float, facing: int, thrust: float, size: float, variant: int) -> void:
	var s := size * .5
	var dir := -1 if facing < 0 else 1
	var dest := Rect2(p.round() - Vector2(32,16)*s,Vector2(64*dir,32)*s)
	var src := Rect2(192 + posmod(variant,2)*68,192,64,32)
	if thrust > 0:
		var frame := posmod(floori(t * 12),4)
		var jet := Rect2(p.round()+Vector2(-28 if dir > 0 else -36,1)*s, Vector2(16*dir,8)*s)
		jet.position.x += (-14 if dir > 0 else 64)*s
		canvas.draw_texture_rect_region(ATLAS, jet, Rect2(frame*64,240,64,32))
		for x in [-16,12]:
			jet = Rect2(p.round()+Vector2(x-4,14)*s,Vector2(9,18*thrust)*s)
			canvas.draw_texture_rect_region(ATLAS,jet,Rect2(256+frame*32,240,27,48))
	canvas.draw_texture_rect_region(ATLAS,dest,src)
