extends SceneTree
## Regenerate all 2x cliff and rooted understory artwork offline.
## godot --headless --script res://tests/ledge_bake.gd
const Paint = preload("res://tests/vista_paint.gd")
const PALETTES := [
	# darkest stem, reflected shadow, midrib, leaf, facet, glint, bud, bud highlight
	[0x0e172a,0x132c3d,0x265649,0x388954,0x7bb74e,0xbfdf76,0xe79c53,0xffe7a4],
	[0x14172a,0x322637,0x6f4236,0xb0703b,0xe5a954,0xffdb85,0xe16d58,0xffdc8b],
	[0x141831,0x17273e,0x1b4352,0x256975,0x3ba691,0x7ee7c8,0x59e4d0,0xc2fff0],
	[0x16162d,0x23243e,0x45345c,0x625085,0xa06d98,0xe89fc3,0xf99b70,0xffe39f],
	[0x11182b,0x222c42,0x324869,0x45779d,0x78a6be,0x9ddbeb,0x86e4ff,0xd2feff],
	[0x1e1327,0x371928,0x5a2931,0x963839,0xbd5e38,0xe69344,0xff9b42,0xffda81],
	[0x10172b,0x183040,0x23544e,0x338967,0x69c382,0xb6e79b,0xef9176,0xffdeb2],
	[0x10152a,0x24203c,0x2f3055,0x534884,0x8068aa,0xcbb2ea,0x95d2e9,0xe8fffa]
]
const ROOTS := 8
const SPROUTS := 6
const SZ := Vector2i(40, 80)
const OUT := "res://game/art/strata/"
var p := Paint.new()
var col: Array
var errors := 0

func _initialize() -> void:
	var atlas := Image.create(SZ.x * (ROOTS + SPROUTS), SZ.y * PALETTES.size() * 2, false, Image.FORMAT_RGBA8)
	for band in PALETTES.size():
		col = PALETTES[band]
		for i in ROOTS + SPROUTS:
			p.blank(SZ.x, SZ.y)
			p.randomize_from(4959 + i * 5 + 23 * band)
			if i < ROOTS:
				_hanging(i)
			else:
				_grounded(i - ROOTS)
			_bound_to_rock(i < ROOTS)
			atlas.blit_rect(p.image, Rect2i(Vector2i.ZERO, SZ), Vector2i(i, band) * SZ)
			var gleam := _pollen()
			atlas.blit_rect(gleam, Rect2i(Vector2i.ZERO, SZ), Vector2i(i, band + PALETTES.size()) * SZ)
	errors += int(atlas.save_png(OUT + "understory.png") != OK)
	_bank()
	quit(errors)


func _pollen() -> Image:
	var bloom := Paint.new()
	bloom.blank(SZ.x,SZ.y)
	var heart := p.rgb(col[7])
	var r := p.r(4,7)
	for x in SZ.x:
		for y in SZ.y:
			if p.image.get_pixel(x,y).is_equal_approx(heart):
				bloom.glow(x,y,r,r,col[6],.41)
				bloom.pixel(x,y,0xfffdea)
	return bloom.image


func _bound_to_rock(hanging: bool) -> void:
	# Thin, curved leaves use 8-neighbour pixel connectivity. Remove any
	# lone flecks after clipping to the 1×2-cell clearance of a sprig.
	var found := {}
	var q: Array[Vector2i] = []
	for x in range(SZ.x):
		q.append(Vector2i(x, 0 if hanging else SZ.y - 1))
	var r := Rect2i(Vector2i.ZERO, SZ)
	while q.size() > 0:
		var a: Vector2i = q.pop_back()
		if not r.has_point(a) or found.has(a) or p.image.get_pixelv(a).a < 0.02:
			continue
		found[a] = true
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				q.append(a + Vector2i(dx, dy))
	for x in SZ.x:
		for y in SZ.y:
			if not found.has(Vector2i(x,y)):
				p.image.set_pixel(x, y, Color.TRANSPARENT)
	if found.size() < 50:
		errors += 1
		push_error("Lost root: %d pixels" % found.size())


func _stroke(a: Vector2, b: Vector2, ink) -> void:
	p.line(roundi(a.x), roundi(a.y), roundi(b.x), roundi(b.y), ink)


func _bezier(a: Vector2, via: Vector2, b: Vector2, u: float) -> Vector2:
	return a.lerp(via, u).lerp(via.lerp(b, u), u)


func _stem(a: Vector2, via: Vector2, b: Vector2, thick := true) -> void:
	var start := a
	for i in range(1, 18):
		var v := _bezier(a, via, b, i / 17.0)
		if thick:
			_stroke(start + Vector2.RIGHT, v + Vector2.RIGHT, col[0])
			_stroke(start, v, col[1])
		_stroke(start - Vector2.RIGHT, v - Vector2.RIGHT, col[2 if i < 14 else 3] if thick else col[1])
		start = v


func _plane(base: Vector2, stem: Vector2, normal: Vector2, arc: Vector2, points: Array, ink) -> void:
	var outline: Array = []
	for i in range(0, points.size(), 2):
		var u: float = points[i]
		var v: Vector2 = base + stem * u + normal * points[i+1] + arc * (4.0 * u * (1.0 - u))
		outline.append(roundi(v.x))
		outline.append(roundi(v.y))
	p.poly(outline, ink)


func _leaf(a: Vector2, d: Vector2, w: float, curve: float, lit: int) -> void:
	# The facing facet is one coherent shape. An off-centre rib leaves
	# one dark side in the silhouette even in front of a bright opening.
	var n := d.normalized().orthogonal()
	if n.y > 0:
		n *= -1
	var arc := d.normalized().orthogonal() * curve * .44
	if w < 1.7:
		_plane(a, d, n * 1.9, arc, [0,-.6, .38,-.9, 1,0, .57,1, .24,.8], col[0])
		_plane(a, d, n, arc, [0,0, .28,-.45, .92,0, .52,1], col[lit])
		_stroke(a + d * .36 + arc + n, a + d * .67 + arc + n, col[lit+1])
		return
	n *= w
	_plane(a,d,n,arc,[0,-.14, .23,-.94, .5,-1.12, .78,-.66, 1.09,0,
			.8,.46, .52,1, .24,1.04, .06,.52], col[0])
	_plane(a,d,n,arc,[.06,0, .27,-.61, .51,-.86, .77,-.42, .92,.02,
			.63,.35, .26,.45], col[lit-1])
	_plane(a,d,n,arc,[.10,.01, .21,.64, .47,.76, .73,.37, .96,.02,
			.64,.04, .39,-.17], col[lit])
	_plane(a,d,n,arc,[.24,.56, .33,.76, .52,.70, .7,.4, .54,.4, .37,.42], col[lit+1])
	if w > 3.1:
		_stroke(a + d*.12 + arc*.4, a + d*.42 + arc - n*.12, col[lit])
		_stroke(a + d*.42 + arc - n*.12, a + d*.75 + arc*.72, col[lit+1])


func _seed(a: Vector2, size := 1, lit := true) -> void:
	var x := roundi(a.x)
	var y := roundi(a.y)
	var r := size + 1
	p.oval(x, y, r + 1, r + 2, col[0])
	p.oval(x, y, r, r + 1, col[2])
	p.oval(x, y + 1, r, r, col[6 if lit else 4])
	p.line(x - 1, y - 1, x + 1, y - 1, col[7 if lit else 5])
	p.pixel(x - 1, y, col[7 if lit else 5])
	if size > 1:
		p.path([x-4,y-4,x-1,y-3,x+3,y-5], col[3])
		p.line(x - 3, y - 4, x - 1, y - 3, col[4])
		p.line(x + 2, y + 1, x + 1, y + 2, col[7])


func _frond(a: Vector2, via: Vector2, b: Vector2, n: int, lit: int, lobes: int) -> void:
	_stem(a, via, b)
	n = maxi(3, n - 2)
	for j in n:
		var f := (j + .3) / (n + 1.0)
		var root := _bezier(a, via, b, f)
		var front := _bezier(a, via, b, f + .14)
		var v := (front - root).normalized()
		var reach := lobes * (1.0 - 0.36 * f) * p.r(79, 115) * 0.01
		for side in [-1, 1]:
			if j > 0 and j < n - 1 and p.chance(0.17):
				continue
			_leaf(root + v * (0 if side == 1 else 1.6), (v * 0.76 + v.orthogonal() * side) * reach,
					minf(3.9, reach * 0.47), 1.65 * side, lit)
	_leaf(b - (b - via).normalized() * 1.5, (b - via).normalized() * (lobes - 1), 1.1, 0, lit)


func _droop(x: int, end: int, tilt: int, lit: int, bulbs: bool) -> void:
	var last := Vector2(x, 0)
	var next := p.r(5, 13)
	var side := -1 if p.chance(0.5) else 1
	for y in range(1, end + 1):
		var f := y / float(end)
		var a := Vector2(roundf(x + f * tilt + 2.3 * sin(f * TAU + x)), y)
		_stroke(last + Vector2.RIGHT, a + Vector2.RIGHT, col[0])
		_stroke(last, a, col[2 if f > 0.5 else 1])
		last = a
		if y == next and y < end - 3:
			if y > 18 and bulbs and p.chance(.3):
				_seed(a + Vector2(side, 2), 1, lit >= 3)
			else:
				_leaf(a, Vector2(side * p.r(6, 11), p.r(4, 10)), p.r(35, 51) * .1, side * 2, lit)
			side = -side
			next += p.r(8, 13)
	if bulbs:
		_seed(last, p.r(1,2), lit >= 3)
	else:
		_leaf(last, Vector2(side * 3, 7), 1.75, 2, lit)


func _hanging(i: int) -> void:
	match i:
		0: # Fan of hart's tongue, single slow-growing tassel
			_droop(26, 35, 5, 2, false)
			_frond(Vector2(11,0),Vector2(29,19),Vector2(12,44),8,3,8)
			_droop(22, 63, 4, 3, true)
		1: # Three entwined runners
			_droop(10, 33, 1, 2, false)
			_droop(28, 24, 1, 3, false)
			_droop(23, 49, -8, 3, false)
		2: # Pearl vine
			_droop(22, 60, -9, 2, false)
			_droop(13, 30, 3, 3, true)
			_droop(26, 69, 3, 3, true)
		3: # Clubmoss
			_frond(Vector2(22,0),Vector2(36,10),Vector2(28,27),5,2,7)
			_frond(Vector2(25,0),Vector2(5,27),Vector2(14,37),7,3,6)
		4: # Root beard
			for j in 6:
				var x := 7 + j * 5
				var h := p.r(13,51)
				var tail := Vector2(x + p.r(-5, 4), h)
				_stem(Vector2(x,0),Vector2(x-5,h*.44),tail, j % 2 == 0)
				if j % 2 == 0:
					_leaf(tail - Vector2(1,9),Vector2(-3,8),1.2,-2,3)
					_leaf(tail - Vector2(0,8),Vector2(3,12),1.4,1,2)
				if j == 4:
					_seed(tail, 1)
		5: # Veined calcite with a single glistening drop
			for j in 7:
				var x := 5 + j * 5
				var h := [14,9,27,19,43,24,15][j] as int
				h += p.r(-3, 6)
				var dx := p.r(-2, 1)
				p.poly([x-6,0,x+5,0,x+3,h/2,x+dx,h,x+dx-1,h,x-4,h/3],col[0])
				p.poly([x-4,0,x+4,0,x+1,h/2,x+dx,h-2,x-2,h/3],col[1])
				p.poly([x-3,3,x+2,0,x-1,h*2/3],col[2])
				p.line(x-2,h/3,x+dx,h-2,col[3])
				p.line(x-1,h/2,x+dx,h*2/3,col[4])
				if j == 4:
					p.line(x+dx,h-2,x+dx,h,col[5])
					p.pixel(x+dx,h,col[7])
			return
		6: # Coiled leaf, rich fruiting pendant
			_stem(Vector2(6,0),Vector2(30,24),Vector2(34,0))
			_droop(15, 26, -6, 2, false)
			_frond(Vector2(21,0),Vector2(13,19),Vector2(26,29),5,3,6)
			_seed(Vector2(27,34),2)
			_seed(Vector2(24,31),1,false)
		7: # Slender twisted taproots
			var a := Vector2(6,0)
			for k in 4:
				var x := 9 + k * 6
				var h := p.r(15,48)
				var root := Vector2(x - 4,h)
				_stem(Vector2(x + 1,0),Vector2(x + 9,h/2),root,k%2 == 0)
				_stem(root,root + Vector2(-1,8),root + Vector2(4,11),false)
				a = root
			_seed(a + Vector2(3,10),1,false)
	# A small collar penetrates the underside rather than ending at it.
	for k in 5:
		var x := p.r(8,29)
		_leaf(Vector2(x,0),Vector2(p.r(-10,10),p.r(9,17)),p.r(4,6),2,p.r(2,3))


func _grounded(i: int) -> void:
	var base := Vector2(19,79)
	match i:
		0: # Foxtail fern
			_frond(base, Vector2(15,55),Vector2(4,60),5,2,5)
			_frond(base, Vector2(18,47),Vector2(34,52),6,3,5)
		1: # Bent shoots
			for j in 8:
				var x := 4 + j * 4
				_leaf(Vector2(x,79),Vector2(p.r(-7,7),p.r(-23,-9)),1.6,p.r(-5,5),p.r(2,3))
			for j in 3:
				var tip := Vector2(p.r(8,32),p.r(49,61))
				_stem(base,Vector2(tip.x,69),tip)
				_seed(tip,p.r(1,2))
		2: # Cupped fans
			for j in 6:
				var angle := lerpf(-1.37, 1.36, j / 5.0)
				var v := Vector2.UP.rotated(angle)
				_leaf(base, v * p.r(16,22),p.r(4,6),p.r(-6,6),2 + int(j%3 != 1))
			_leaf(base,Vector2(1,-27),3.6,-6,4)
		3: # Nodules on an arced stalk
			var tip := Vector2(24,50)
			var via := Vector2(31,59)
			_stem(base,via,tip)
			for j in 7:
				var a := _bezier(base,via,tip,(j+3)/10.0)
				_seed(a + Vector2((-1 if j % 2 else 1)*2,-1),1,j >= 4)
			_frond(base,Vector2(15,58),Vector2(7,65),4,3,4)
		4: # Wind-swept grass
			for j in 14:
				var x := p.r(6,36)
				_leaf(Vector2(x,79),Vector2(p.r(-12,-2),p.r(-18,-7)),1.2,p.r(-6,-2),p.r(2,4))
		5: # Dew bells
			_frond(base,Vector2(5,70),Vector2(4,59),3,3,4)
			for x in [12,21,33]:
				var tip := Vector2(x, p.r(51,62))
				_stem(base,tip - Vector2(4,10),tip)
				_seed(tip,2)
	for j in 4:
		_leaf(base+Vector2(p.r(-6,6),0),Vector2(p.r(-12,12),p.r(-12,-6)),2.3,4,p.r(2,4))


# A wide, repeating run avoids one-column stamps. The stone and the
# coloured lichen in each strip have separate plates: the blue ink and
# cool reflected light survive a strong local amber or red terrain tint.
const RUN := 1600
const STONE := [0x101629, 0x182137, 0x22314b, 0x354763, 0x4c637a, 0x718697, 0xadc0c0]
const VEGETAL := [0x162142, 0x274f71, 0x45877c, 0x7bb177, 0xbfd988, 0xf5edb3, 0xffffdb]
var stone := Paint.new()
var dye := Paint.new()


func _bank() -> void:
	var sheet := Image.create(RUN, 752, false, Image.FORMAT_RGBA8)
	p.randomize_from(89236)
	stone.blank(RUN, 48, 0, 0, true)
	dye.blank(RUN, 48, 0, 0, true)
	_terrace()
	for mask in 4:
		_end_caps(sheet, stone.image, 96 * mask, mask)
		_end_caps(sheet, dye.image, 96 * mask + 48, mask)
	stone.blank(RUN, 40, 0, 0, true)
	dye.blank(RUN, 40, 0, 0, true)
	dye.randomize_from(19218)
	_underside()
	_join(sheet, 384)
	stone.blank(RUN, 40, 0, 0, true)
	dye.blank(RUN, 40, 0, 0, true)
	_wall()
	_join(sheet, 464)
	p.blank(RUN, 32, 0, 0, true)
	_filtrate()
	sheet.blit_rect(p.image, Rect2i(0, 0, RUN, 32), Vector2i(0, 544))
	_foam(sheet)
	for i in 25:
		p.blank(64, 64)
		_fold(i)
		sheet.blit_rect(p.image, Rect2i(0, 0, 64, 64), Vector2i(i * 64, 608))
	for i in 40:
		_crown(sheet, i)
	errors += int(sheet.save_png(OUT + "scarps.png") != OK)


func _join(sheet: Image, y: int) -> void:
	sheet.blit_rect(stone.image, Rect2i(0, 0, RUN, 40), Vector2i(0, y))
	sheet.blit_rect(dye.image, Rect2i(0, 0, RUN, 40), Vector2i(0, y + 40))


func _end_caps(sheet: Image, source: Image, y0: int, mask: int) -> void:
	sheet.blit_rect(source, Rect2i(0, 0, RUN, 48), Vector2i(0, y0))
	if mask == 0:
		return
	for x in RUN:
		var d := mini(x % 40 if mask & 1 else 40, 39 - x % 40 if mask & 2 else 40)
		if d >= 9:
			continue
		# The edge of an excavated step is bevelled, all other samples
		# remain at the same coordinates after neighbouring cuts.
		var drop: int = [7, 6, 4, 3, 3, 2, 1, 1, 1][d]
		for y in range(48):
			var c := Color.TRANSPARENT
			if y >= drop:
				c = source.get_pixel(x, y - drop)
				c = c.darkened(.046 * drop)
				if y > 23:
					c.a *= clampf(1.0 - .11 * drop - .06 * (y - 23), 0, 1)
			sheet.set_pixel(x, y0 + y, c)


func _swell(x: int, shift := 0) -> float:
	var u := TAU * posmod(x + shift, RUN) / float(RUN)
	return 1.32 * sin(u * 13) + .74 * sin(u * 28 + .91) + .35 * sin(u * 49)


func _walk(x: int) -> int:
	return 13 + roundi(_swell(x) * .68)


func _mass(x: int, y: int, w: int, h: int, deep: bool) -> void:
	# Split a single wedge along a shale fold. The upper plane breaks
	# back into a darker, differently angled lower plane.
	var a := p.r(3, 8)
	var b := p.r(3, 7)
	var k := p.r(8, 13)
	var root := x + a
	var far := x + w
	var notch := x + roundi(w * k / 24.0)
	var mid := y + h * 2 / 5
	var low := y + h
	var s := 1 if deep else 0
	var step := p.r(1, 5)
	var tip := p.r(3, 6)
	stone.poly([x - 1, y, far, y - 1, far + 2, mid, far - b, low - 2,
			notch, low + 3, root - 3, low, x - 3, mid + 3], stone.rgb(STONE[0], .64))
	stone.poly([x, y, far - 2, y, far, mid + 1, far - b - 2, low - 4,
			notch, low + 1, root - 2, low - 2, x, mid], STONE[2 - s])
	if p.chance(.5):
		stone.poly([x, y, far - 4, y, far - b, mid + 1,
				notch, mid + step, root, mid + 1, x, y + 3], STONE[3 - s])
		stone.poly([root, mid + 1, notch, mid + step, notch - tip, low - 3, root - 1, low - 3], STONE[1])
		stone.path([x, mid, root - 1, low - 2, notch - 5, low], STONE[3 - s])
		stone.path([root + 2, mid + 1, notch - 1, mid + step, far - b, mid + 1], STONE[4 - s])
		stone.line(notch, mid + step + 2, notch - tip, low - 3, STONE[0])
	else:
		stone.poly([x, y + 1, root + tip, y, notch, low - tip, root - 2, low - 3, x + 1, mid], STONE[3 - s])
		stone.poly([notch + 3, mid, far - b, y + 1, far - 1, mid, far - b - 2, low - 4, notch + 5, low], STONE[1])
		stone.path([root, y + 3, root + tip, y + 4, notch - 1, low - tip - 1], STONE[4 - s])
		stone.path([notch, low, far - b - 3, low - 5, far - 2, mid], STONE[3 - s])
	if p.chance(.61):
		stone.path([far - b, y + 2, far - b - 5, mid, notch + 2, mid + 1], STONE[1])
		stone.line(notch, mid + 2, notch + 4, mid + 2, STONE[3 - s])


func _terrace() -> void:
	# Large dark facets give a traversable lip physical thickness. No
	# portions of the lit walk line are stretched or cut to a tile grid.
	var x := 0
	while x < RUN:
		var w := p.r(27, 55)
		var h := clampi(16 + roundi(_swell(x, 45) * 3) + p.r(-3, 4), 13, 23)
		_mass(x, 11, w + 1, h, false)
		x += w
	for u in RUN:
		var y := _walk(u)
		stone.rect(u, y - 5, 1, 13, STONE[0])
		stone.rect(u, y + 8, 1, 1, stone.rgb(STONE[0], .73))
		dye.rect(u, y - 4, 1, 2, VEGETAL[2])
		dye.rect(u, y - 2, 1, 3, VEGETAL[4])
		dye.pixel(u, y, VEGETAL[5])
		dye.rect(u, y + 1, 1, 3, VEGETAL[3])
		dye.rect(u, y + 4, 1, 2, VEGETAL[1])
	x = 0
	while x < RUN:
		var w := p.r(23, 51)
		var y := _walk(x)
		var lip := y + p.r(4, 7)
		var l := p.r(2, 6)
		var r := p.r(4, 9)
		var x1 := x + w
		var x2 := x + w * 2 / 3
		dye.poly([x + 1, y + 1, x1 - 3, y, x1 - 7, lip - 1, x2, lip, x + l + 1, lip - 2], VEGETAL[3])
		dye.poly([x + 2, y + 2, x + l, lip - 1, x2 - 3, lip + 1, x + l, lip + 1], VEGETAL[2])
		dye.poly([x1 - r, y + 2, x1 - 3, y, x1 - 5, lip - 1, x2 + 2, lip], VEGETAL[2])
		dye.path([x - 2, y - 4, x + l, y - 2, x + l + 2, lip - 2,
				x + l + 6, lip + 1], VEGETAL[0])
		dye.line(x + 1, y - 4, x + l + 1, y - 2, VEGETAL[5])
		dye.path([x + l + 2, y - 2, x + l + 4, y + 2, x + l + 9, lip - 2], VEGETAL[4])
		if p.chance(.65):
			dye.poly([x + 2, y - 2, x + 12, y - 6, x2 + 4, y - 5, x2 + 5, y - 2, x + 13, y], VEGETAL[3])
			dye.line(x + 10, y - 5, x2, y - 5, VEGETAL[4])
			dye.line(x + 11, y - 4, x + 18, y - 4, VEGETAL[5])
		dye.path([x + l + 3, y, x2 - 3, y, x2 + 2, _walk(x2) - 1, x1 - 4, _walk(x1) - 1], VEGETAL[5])
		dye.line(x + l + 4, y, x + l + p.r(11, 18), y, VEGETAL[6])
		if p.chance(.7):
			dye.line(x2 + 1, y + 1, x1 - 4, _walk(x1) + 1, VEGETAL[4])
		x += w
	# Soft blue shadows beneath irregular drapes of moss.
	x = 5
	while x < RUN:
		var w := p.r(8, 19)
		var y := _walk(x) + 3
		var bottom := y + p.r(5, 12)
		stone.poly([x - 1, y, x + w + 2, y - 2, x + w - 3, bottom + 1, x + 2, bottom + 3], STONE[0])
		dye.poly([x, y - 2, x + w, y - 3, x + w - 2, y + 3, x + 4, bottom, x + 1, bottom - 3], VEGETAL[1])
		dye.poly([x, y - 2, x + w - 3, y - 3, x + w - 5, y + 2, x + 5, y + 5, x, y + 4], VEGETAL[3])
		dye.path([x + 2, y, x + 4, y + 3, x + 5, bottom - 2], VEGETAL[2])
		dye.path([x + 1, y - 2, x + 3, y, x + 7, y - 1], VEGETAL[5])
		dye.line(x + w - 4, y - 2, x + w - 6, y + 1, VEGETAL[4])
		if p.chance(.41):
			dye.poly([x + 4, y + 3, x + 9, y + 6, x + 8, bottom + 3, x + 5, bottom], VEGETAL[2])
			dye.line(x + 6, y + 5, x + 8, bottom, VEGETAL[3])
		x += p.r(37, 86)
	# Some barer ledges show short, interlocking tips of lichen.
	x = 12
	while x < RUN:
		var y := _walk(x)
		var w := p.r(8,17)
		stone.poly([x,y-4,x+4,y-7,x+w,y-6,x+w+4,y-1,x,y+1],STONE[0])
		dye.poly([x+1,y-4,x+4,y-6,x+w-2,y-5,x+w,y-2,x+3,y],VEGETAL[3])
		dye.path([x+2,y-4,x+6,y-5,x+w-3,y-5],VEGETAL[5])
		dye.line(x+3,y-2,x+5,y-1,VEGETAL[4])
		dye.pixel(x+w-3,y-3,VEGETAL[2])
		if p.chance(.52):
			dye.poly([x+w-2,y-3,x+w+3,y-6,x+w+7,y-4,x+w+8,y-2,x+w+4,y+1],VEGETAL[3])
			dye.line(x+w,y-4,x+w+4,y-5,VEGETAL[4])
		x += p.r(19, 61)


func _moss(x: int, y: int, side: bool) -> void:
	# A short trail of shade ties the leaves to a moist fissure. A fern,
	# a sprig and a crested patch use different branching and silhouettes.
	var sense := -1 if side else 1
	var shape := p.r(0, 5)
	var end := p.r(12, 23)
	stone.path([x-4, y, x+4, y-2*sense, x+end, y-sense, x+end+5, y], STONE[0])
	dye.path([x-3, y, x+6, y-sense, x+end-3, y-sense], VEGETAL[2])
	var old = p
	var old_col := col
	p = dye
	col = VEGETAL
	match shape:
		0, 1:
			var r := Vector2(x + 7, y)
			_leaf(r, Vector2(-7, sense * 4), 3.6, sense, 2)
			_leaf(r + Vector2(3, 0), Vector2(6, -sense * 6), 3.9, -sense, 2)
			_leaf(r, Vector2(8, sense * 6), 3.8, -2 * sense, 3)
			if shape == 1:
				_leaf(r+Vector2(7,1),Vector2(11,2*sense),3.2,sense,2)
		2:
			p.path([x,y,x+5,y-2*sense,x+12,y-5*sense,x+19,y-sense], VEGETAL[1])
			for j in 3:
				var a := Vector2(x+6+j*4, y-2*sense)
				_leaf(a, Vector2(4, (6-j)*sense), 2.5, -sense, 2+j%2)
		3:
			var a := Vector2(x+4, y)
			_leaf(a, Vector2(2,-6*sense),2.7,2,2)
			_leaf(a, Vector2(7,sense*2),3.2,-2,3)
			p.path([x+8,y,x+13,y+3*sense,x+20,y+2*sense], VEGETAL[1])
			_leaf(a+Vector2(12,2*sense), Vector2(8,3*sense), 2.8, -2, 3)
		_:
			var n := p.r(3, 5)
			for j in n:
				var x0 := x + 4*j
				var y0 := y + p.r(-2, 1)
				var w := p.r(6, 11)
				var bottom := y0 + sense * p.r(3, 7)
				var tip := x0+p.r(2, 6) if not side else x0+w
				var k := p.r(2, 3)
				stone.poly([x0-1,y0-sense,x0+3,y0-4*sense,x0+w,y0-2*sense,
						x0+w+1,y0+sense,tip+1,bottom+sense,tip-2,bottom+sense,x0-1,y0+2*sense],STONE[0])
				p.poly([x0,y0,x0+4,y0-3*sense,x0+w-1,y0-sense,
						x0+w-1,y0+sense,tip,bottom,tip-2,bottom-2*sense,x0+1,y0+2*sense],VEGETAL[1])
				p.poly([x0,y0,x0+4,y0-3*sense,x0+w-2,y0-sense,
						x0+4,y0+sense,x0+2,y0+2*sense],VEGETAL[k])
				p.line(x0+2,y0-sense,x0+5,y0-2*sense,VEGETAL[k+1])
				if j%3 == 1:
					p.line(tip-2,bottom-3*sense,tip,bottom-sense,VEGETAL[2])
	p = old
	col = old_col


func _underside() -> void:
	# Leave large areas transparent. The parent matrix defines the bulk
	# of the stone, with small raised lips at the ends of broad fractures.
	for x in RUN:
		var band := 28 + roundi(_swell(x,12))
		stone.rect(x, band-4, 1, 6, stone.rgb(STONE[0],.36))
		stone.rect(x, band, 1, 3, stone.rgb(STONE[0],.87))
	var x := 0
	while x < RUN:
		var w := p.r(35,85)
		var y := 27 + roundi(_swell(x,12))
		var m := x + w*p.r(4,7)/10
		var b := x + w-2
		var d := p.r(3,8)
		var t := p.r(4,11)
		stone.poly([x,y-2,x+d,y-t,m,y-4,b,y-2,b-5,y+3,m+3,y+5,x+4,y+3],stone.rgb(STONE[0],.56))
		stone.poly([x+3,y-2,x+d,y-t,m-4,y-4,m+3,y+1,x+9,y+1],stone.rgb(STONE[2],.64))
		stone.poly([x+d-3,y-3,m-6,y-3,m+7,y+1,b-6,y-1,m+2,y+3,x+7,y+1],stone.rgb(STONE[2],.79))
		stone.path([x+2,y-4,x+d,y-t,m-5,y-4],stone.rgb(STONE[3],.5))
		stone.path([x+d,y-2,m-3,y,m+4,y+1],stone.rgb(STONE[3],.84))
		stone.line(m+5,y+1,b-5,y-1,stone.rgb(STONE[4],.56))
		if p.chance(.68):
			dye.path([x+7,y,x+d+7,y+2,m,y+2],dye.rgb(VEGETAL[3],.63))
		if p.chance(.48):
			var r := p.r(5,10)
			stone.poly([m,y,m+4,y-r,b,y-r+2,b+2,y+2,m+4,y+5],stone.rgb(STONE[0],.65))
			stone.poly([m+1,y,m+4,y-r+2,b-3,y-r+3,b-5,y,m+4,y+2],stone.rgb(STONE[2],.79))
			stone.path([m+5,y-r+2,b-3,y-r+3,b,y-4],stone.rgb(STONE[3],.52))
			stone.path([m+2,y,m+4,y+2,m+10,y+2],STONE[3])
		x += w
	x = 24
	while x < RUN:
		_moss(x,27+roundi(_swell(x,12)),false)
		x += p.r(126,287)


func _wall() -> void:
	# Irregular light catches and recesses, with exposed matrix between
	# them. No continuous vertical highlight, even in long straight shafts.
	for x in RUN:
		var edge := 7 + roundi(_swell(x)*1.4)
		stone.rect(x,edge-2,1,4,stone.rgb(STONE[0],.83))
		stone.rect(x,edge+1,1,5,stone.rgb(STONE[0],.29))
	var x := 0
	while x < RUN:
		var w := p.r(20,63)
		var y := 6 + roundi(_swell(x)*1.3)
		var h := p.r(9,18)
		var a := x + p.r(3,8)
		var e := x + w
		var k := x + w*p.r(4,8)/10
		var r := p.r(3,6)
		stone.poly([x,y+3,a,y-2,k,y-1,e,y+4,e-4,y+8,k,y+6,a+5,y+h],stone.rgb(STONE[0],.55))
		stone.poly([x+1,y+4,a,y-1,k,y,e-4,y+3,k,y+3,a+2,y+h-5],stone.rgb(STONE[2],.75))
		stone.poly([a,y,a+7,y,k,y+3,a+1,y+5],stone.rgb(STONE[3],.67))
		stone.path([x+1,y+5,a,y,k-4,y+1],stone.rgb(STONE[4],.66))
		stone.path([x+2,y+7,a+3,y+4,k-4,y+3],stone.rgb(STONE[1],.75))
		if p.chance(.72):
			dye.path([x+1,y+5,a,y,a+r,y],dye.rgb(VEGETAL[4],.75))
			dye.line(a+2,y+1,a+7,y+1,dye.rgb(VEGETAL[3],.52))
		if p.chance(.55):
			stone.poly([k-3,y+6,k+5,y+1,e-5,y+3,e+1,y+5,k+4,y+11],stone.rgb(STONE[0],.72))
			stone.poly([k+1,y+6,k+6,y+2,e-5,y+3,e-3,y+5,k+4,y+9],stone.rgb(STONE[2],.84))
			stone.line(k+5,y+2,e-6,y+3,STONE[3])
		x += w
	x = p.r(2,20)
	while x < RUN:
		_moss(x,9+roundi(_swell(x)),true)
		x += p.r(142,283)


func _filtrate() -> void:
	# A thin dark contact, a reflected caustic and tapered, broken pools.
	for x in RUN:
		var back := 7 + roundi(_swell(x,39))
		var width := 17 + roundi(_swell(x,54) * 2)
		for y in range(back - 1, width + 1):
			p.pixel(x, y, p.rgb(0x39537a, .56 * (1.0 - smoothstep(back, width + 1, y))))
		p.rect(x, back - 3, 1, 2, p.rgb(0x142942, .63))
		p.pixel(x, back - 1, p.rgb(0x98c5dc, .57))
	var x := 0
	while x < RUN:
		var end := x + p.r(9, 21)
		var y := 7 + roundi(_swell(x,39))
		p.poly([x, y, end - 5, y - 2, end, y, end - 3, y + 2, x + 3, y + 2], p.rgb(0xadd7eb,.36))
		p.path([x, y, x + 4, y - 1, end - 6, y - 1], p.rgb(0xe8fffb,.66))
		if p.chance(.55):
			p.line(x + 2, y + 3, x + 7, y + 7, p.rgb(0x90c0dd,.41))
		x += p.r(16, 35)


func _foam(sheet: Image) -> void:
	# Four frames per shore. The waterline remains attached at x=8, y=10.
	for variant in 8:
		for frame in 4:
			p.blank(40, 32)
			var y := 10
			var a := 1 + (frame + variant) % 3
			var c := 14 + (variant * 3 + frame) % 10
			p.oval(10, y + 1, 10, 3, p.rgb(0x4687b2,.46))
			p.poly([2, y, 6, y-3, 10, y-3, 14, y-1, c, y, c-6, y+2, 9, y+2], p.rgb(0x8ad7e7,.74))
			p.path([3, y-1, 6, y-a, 9, y-3, 12, y, 15, y-1, c, y], p.rgb(0xd2fffc,.94))
			p.line(c+3,y,c+7,y,0xe4fff4)
			p.line(7,y-a,9,y-a,0xfffcdd)
			if variant % 3 == 0:
				p.line(4,y+2,9,y+2,p.rgb(0x7dd1da,.86))
			if frame < 3 and variant % 2 == 1:
				var bubble := Vector2i(11 + 3 * (variant % 3) + frame, 8 - frame * 2)
				p.disc(bubble.x,bubble.y,1,p.rgb(0xe8ffff,.9))
			if frame == 2:
				p.line(13,y+3,19,y+3,p.rgb(0xc6fffe,.69))
			sheet.blit_rect(p.image, Rect2i(0,0,40,32), Vector2i((variant*4+frame)*40,576))


func _crown(sheet: Image, i: int) -> void:
	p.blank(40,40)
	col = VEGETAL + [0xfff8dc]
	p.randomize_from(7906 + i * 23)
	var base := Vector2(p.r(16,24),18)
	if i < 18:
		var side := -1 if (i / 6) % 2 else 1
		match i % 6:
			0:
				_leaf(base, Vector2(-8*side,-3), 3.0, 1, 2)
				_leaf(base, Vector2(9*side,-12), 4.4, -2, 4)
				_leaf(base, Vector2(8*side,4), 3.2, 2, 3)
			1:
				_leaf(base, Vector2(-12*side,-5), 3.4, 4, 3)
				_leaf(base, Vector2(-4*side,-9), 4.6, -3, 4)
				_leaf(base, Vector2(7*side,-3), 2.7, -1, 3)
				_leaf(base, Vector2(-8*side,6), 3.5, 2, 3)
			2:
				_leaf(base + Vector2(-5,0), Vector2(-9,-6), 3.8, -2, 3)
				_leaf(base - Vector2(4,0), Vector2(-3,-9), 3.6, 1, 4)
				_leaf(base, Vector2(3,10), 4.2, 2, 3)
				_leaf(base + Vector2(8,0), Vector2(5,-5), 2.7, -2, 3)
			3:
				_leaf(base, Vector2(-4,-5), 3, 3, 4)
				_leaf(base-Vector2(2,0), Vector2(-8,4), 3.8, 1, 3)
				_leaf(base, Vector2(5,8), 4.2, 1, 3)
				_leaf(base+Vector2(7,0), Vector2(8,4), 3.0, 1, 2)
			4:
				_leaf(base-Vector2(4,0), Vector2(-7,-6), 3.1, -2, 2)
				_leaf(base, Vector2(12,-8), 4.6, -4, 3)
				_leaf(base, Vector2(-4,8), 3.2, 2, 3)
				_leaf(base+Vector2(8,0), Vector2(6,3), 2.7, 0, 2)
			5:
				for j in 5:
					var at := Vector2(7 + j * 5, 18)
					_leaf(at, Vector2(p.r(-7,-3),p.r(-12,-5)), p.r(14,24)*.1, p.r(-5,1), p.r(3,4))
	elif i < 28:
		for j in 4:
			var x := 7 + 7*j
			var y := 8 + p.r(1,8)
			p.poly([x-4,19,x-3,y+4,x+1,y,x+5,y+2,x+7,17,x+4,20],VEGETAL[1])
			p.poly([x-3,17,x-2,y+4,x+1,y+1,x+4,y+3,x+5,17],VEGETAL[3])
			p.path([x-2,y+5,x+1,y+1,x+4,y+3],VEGETAL[5])
	else:
		for j in 5:
			var x := p.r(9,32)
			_leaf(Vector2(x,18),Vector2(p.r(-7,4),p.r(-13,-5)),1.2,p.r(-4,4),3)
	for j in 3:
		var x := p.r(7,28)
		p.line(x,18,x+4,17,VEGETAL[4])
	p.line(9,18,30,18,VEGETAL[3])
	var mask := Image.create(40,40,false,Image.FORMAT_RGBA8)
	for x in 40:
		for y in 40:
			if p.image.get_pixel(x,y).a < .5:
				continue
			for delta in [Vector2i.ZERO,Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
				var pt: Vector2i = Vector2i(x,y) + delta
				if Rect2i(0,0,40,40).has_point(pt):
					mask.set_pixelv(pt,stone.rgb(STONE[0]))
	sheet.blit_rect(mask,Rect2i(0,0,40,40),Vector2i(i*40,672))
	sheet.blit_rect(p.image,Rect2i(0,0,40,40),Vector2i(i*40,712))

func _fold(i: int) -> void:
	# Eroded ledges carry the chevron strata out into the host rock.
	p.glow(32,32,30,28,0x081523,.8,.93)
	for side in [-1,1]:
		for j in 3:
			var x: int = 32 + side * p.r(8,11)
			var y := 24 + j * 8 + (i + j) % 3
			var w := p.r(10,18)
			var ridge := p.r(-5,0)
			var s1: int = x + w * side
			var s2: int = x + (w-6) * side
			p.poly([x,y-2,s2,y+ridge-1,s1,y+ridge,x+side*8,y+4,x,y+4],p.rgb(0x0b1322,.53))
			p.poly([x,y-2,s2,y+ridge-1,s1,y+ridge,x,y+2],p.rgb(0x4f718d,.22))
			p.line(x,y,s2,y+ridge-1,p.rgb(0x94b3c2,.34))
			p.line(s2,y+ridge-1,s1,y+ridge,p.rgb(0x93a6be,.17))
			if j == (i+1)%3:
				p.line(s2,y+ridge,s1-2*side,y+ridge-3,p.rgb(0x293b53,.67))
				p.line(s1-2*side,y+ridge-3,s1+3*side,y+ridge-5,p.rgb(0x212e45,.44))
