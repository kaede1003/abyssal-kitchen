## Shared scenery for the title, surface, expedition, story and flight screens.
## Draw in 480×270 art pixels. The origin and transform of the caller are preserved.
extends RefCounted

const Climate = preload("res://game/art/climate.gd")
const PANORAMAS := [
	preload("res://game/art/vista/land0.png"),
	preload("res://game/art/vista/land1.png"),
	preload("res://game/art/vista/land2.png")
]
const ROW := 980
const PERIOD := 960
const SKY := Rect2(0, 0, 480, 208)
const GIANT := Rect2(480, 0, 224, 136)

static func land(c: CanvasItem, t: float, biome: int = 0, pan: float = 0.0, dusk: float = 0.0, seed_id: int = 42, with_ground: bool = true) -> void:
	var weather := Climate.kind(c)
	if weather >= 0:
		Climate.landscape(c, t, weather, pan, dusk, seed_id, with_ground)
		return
	var zone := posmod(biome, PANORAMAS.size())
	var atlas: Texture2D = PANORAMAS[zone]
	var light := clampf(dusk, 0.0, 1.0)
	var offset := float(posmod(seed_id + 11, 107) - 53)
	_layer(c, atlas, Vector2.ZERO, SKY, light)
	_stars(c, t, seed_id)
	_layer(c, atlas, Vector2(206 + roundf(offset * .4 - pan * .015), -6), GIANT, light)
	_strip(c, atlas, 208, 20, 148, (pan + offset) * .07 - t * 1.8, light)
	_strip(c, atlas, 356, 35, 176, (pan + offset) * .14, light)
	_ripples(c, t, (pan + offset) * .14, light)
	_flock(c, t, pan, zone, seed_id)
	_strip(c, atlas, 532, 35, 176, pan * .32 + offset * .22, light)
	if zone == 1:
		_falls(c, t, pan * .32 + offset * .22)
	_strip(c, atlas, 708, 35, 176, pan * .67 + offset * .43, light)
	if with_ground:
		_strip(c, atlas, 884, 174, 96, pan + offset, light)
	_particles(c, t, zone, pan, seed_id)

static func _layer(c: CanvasItem, atlas: Texture2D, origin: Vector2, source: Rect2, light: float) -> void:
	var dest := Rect2(origin, source.size)
	if light < 1.0:
		c.draw_texture_rect_region(atlas, dest, source)
	if light > 0.0:
		source.position.y += ROW
		c.draw_texture_rect_region(atlas, dest, source, Color(1, 1, 1, light))

static func _strip(c: CanvasItem, atlas: Texture2D, row: int, y: int, height: int, pan: float, light: float) -> void:
	var start := posmod(240 + roundi(pan), PERIOD)
	var w := mini(480, PERIOD - start)
	_layer(c, atlas, Vector2(0, y), Rect2(start, row, w, height), light)
	if w < 480:
		_layer(c, atlas, Vector2(w, y), Rect2(0, row, 480 - w, height), light)

static func _stars(c: CanvasItem, t: float, seed_id: int) -> void:
	for i in range(19):
		var x := posmod(seed_id + i * 97, 480)
		var y := posmod(i * 43 + 11, 76)
		var a := .5 + .5 * sin(t * 1.8 + i * 2.3)
		c.draw_rect(Rect2(x, y, 1, 1), Color(1, .97, .77, .82 * a))
		if a > .83:
			c.draw_rect(Rect2(x - 1, y, 3, 1), Color(1, .95, .75, a - .67))
			c.draw_rect(Rect2(x, y - 1, 1, 3), Color(1, .95, .75, a - .67))
	var phase := fposmod(t + posmod(seed_id, 12), 12.0)
	if phase < 1.4:
		for i in range(17):
			var k := phase - .016 * i
			if k <= 0:
				continue
			var p := Vector2(238 - k * 140, 4 + k * 54).round()
			c.draw_rect(Rect2(p, Vector2(3,1)), Color(1, .86, .64, (1.0 - i / 17.0) * maxf(0, 1 - k * .91)))

static func _particles(c: CanvasItem, t: float, zone: int, pan: float, seed_id: int) -> void:
	var count := 49 if zone == 2 else 21
	for i in range(count):
		var a := t * (.65 + (i % 5) * .12) + i * 17.1
		var opacity := .45 + .4 * sin(a + i * 1.7)
		var x := i * 173 + posmod(seed_id, 487) - pan * (.6 + i % 3 * .2)
		var y: float
		var color: Color
		if zone == 2:
			x += t * 8 + 7 * sin(a)
			y = fposmod(t * (12 + i % 13) + i * 73, 207)
			color = Color(.86, .99, 1, opacity)
		else:
			x += 8 * sin(a) + t * (3 + i % 6)
			y = 128 + i % 7 * 11 + 6 * cos(a)
			color = Color(.75, 1, .58, opacity) if zone == 1 else Color(1, .82, .51, opacity)
		var p := Vector2(roundf(fposmod(x, 480)), roundf(y))
		c.draw_rect(Rect2(p, Vector2(1, 1)), color)
		if zone == 1:
			c.draw_rect(Rect2(p - Vector2.ONE, Vector2(3, 3)), Color(color, opacity * .22))

static func _ripples(c: CanvasItem, t: float, pan: float, light: float) -> void:
	for i in range(15):
		var x := posmod(183 + i * 31 % 78 - roundi(pan), PERIOD)
		if x > 480:
			continue
		var y := 173 + i * 29 % 17
		var a := maxf(0, sin(t * 2.08 + i * 1.93))
		c.draw_rect(Rect2(x, y, 2 + i % 5, 1), Color(1, .96 - light * .29, .64, a * .75))

static func _flock(c: CanvasItem, t: float, pan: float, zone: int, seed_id: int) -> void:
	var center := fposmod(165 + t * 13.0 + posmod(seed_id, 14) * 18.0 - pan * .17, 568)
	var wing := Color("504161") if zone == 0 else Color("28355a")
	for i in range(5):
		var flap := t * 4.8 + i * 2.8
		var x := roundf(center - absi(i - 2) * 8 - (3 if i < 2 else 0))
		var y := 92 + 4 * (i - 2) + roundf(3 * sin(flap * .5) + 6 * cos(center * .026))
		var tip := -1 if sin(flap) > .1 else 1 if sin(flap) < -.55 else 0
		c.draw_rect(Rect2(x, y, 3, 1), wing)
		c.draw_rect(Rect2(x - 1, y + tip, 2, 1), wing)
		c.draw_rect(Rect2(x + 2, y + tip, 2, 1), wing)

static func _falls(c: CanvasItem, t: float, pan: float) -> void:
	for falls in [Vector3i(85, 86, 152), Vector3i(428, 85, 140), Vector3i(563, 65, 135)]:
		var x := posmod(falls.x - roundi(pan), PERIOD)
		if x > 480:
			continue
		for i in range(6):
			var y: int = falls.y + posmod(roundi(t * 45) + i * 17, falls.z - falls.y)
			c.draw_rect(Rect2(x + (i % 3), y, 1, 2 + i % 4), Color("d7fff993"))

## A single articulated ship is used in flight, on the ground, and during
## dinner. The last case uses native (double-density) coordinates so both
## diners and hull details stay sharp without changing anchor semantics.
const Craft = preload("res://game/art/vista_craft.gd")

static func lander(c: CanvasItem, p: Vector2, t: float, facing: int = 1, hangar: int = 0, stove: int = 0, deployment: float = 1.0, thrust: float = 0.0, damaged: bool = false, _biome: int = 0, seats: int = 3, title: bool = false) -> void:
	const Hulls = preload("res://game/art/hulls.gd")
	Hulls.new(c, p, t, facing, .5, Hulls.selected()).draw(hangar, stove, deployment, thrust, damaged, Callable(), seats)
	if not title and not c is Control:
		Climate.shield(c, p, t, .5, deployment)

static func venue(c: CanvasItem, p: Vector2, t: float, hangar: int, stove: int, cabin: Callable) -> void:
	const Hulls = preload("res://game/art/hulls.gd")
	Hulls.new(c, p, t, 1, 1.0, Hulls.selected()).draw(hangar, stove, 1.0, 0.0, false, cabin)
	Climate.shield(c, p, t, 1.0, 1.0)

static func ship(c: CanvasItem, p: Vector2, t: float, facing: int = 1, thrust: float = 1.0, size: float = 1.0, damaged: bool = false) -> void:
	preload("res://game/art/hulls.gd").ship(c, p, t, facing, thrust, size, damaged)

static func shuttle(c: CanvasItem, p: Vector2, t: float, facing: int = 1, thrust: float = .6, size: float = 1.0, variant: int = 0) -> void:
	if size > 0:
		Craft.tender(c, p, t, facing, thrust, size, variant)
