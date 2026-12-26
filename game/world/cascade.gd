extends RefCounted
## Cross sections of falling parcels, in native pixels. The simulation and
## both draw passes query the same silhouette. Standing fluid still uses
## the ordinary bottom-up fill, including the thin film under a jet.
const SIZE := 20
const TEX_STREAM: Texture2D = preload("res://game/art/v41/vfx/fluid_cascade_stream.png")
const TEX_SPLASH: Texture2D = preload("res://game/art/v41/vfx/fluid_splash_mist.png")
const TEX_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")

var falling := false
var landing := false
var start := 0
var end := SIZE
var upper := Vector2.ZERO
var lower := Vector2.ZERO
var left_lip := 0
var right_lip := 0
var left_fall := false
var right_fall := false
var lip_head := false
var free_head := false
var free_tip := false
var spray := false
var throat := false
var detached := false
var scatter := 0.0
var deflect := 0
var inlet := 0
var phase := 0
var cell_x := 0
var strength := 0.0
var clock := 0.0


static func _radius(units: int) -> float:
	return clampf(units / 24.0, 0.8, 8.0)


static func _edge(x: int, y: int, speed: float, radius: float) -> Vector2:
	# Identical world samples on the exit and entry side of each seam.
	var pulse := speed - y * .089 + x * 3.61
	var center := SIZE * .5 + sin(pulse) * .74 + cos(pulse * .53) * .54
	var width := radius * (1.0 + .084 * sin(pulse * 1.9))
	return Vector2(center - width, center + width)


func fit(s, i: int, airborne: bool, tick: float) -> void:
	var stride: int = s._width
	var x := i % stride - stride / 2
	var y := i / stride * SIZE
	var above := i - stride
	var below := i + stride
	var kind: String = s._grid[i]
	var units: int = s.liquid[i]
	var up: int = s.liquid.get(above, 0) if above >= 0 and s._grid[above] == kind else 0
	var down: int = s.liquid.get(below, 0) if below < s._grid.size() and s._grid[below] == kind else 0
	cell_x = x
	phase = posmod(139 * x, 79)
	clock = tick / 60.0
	var speed := clock * (12.3 if kind == "water" else 7.7 if kind == "swamp" else 5.6)
	var travel := clampf((fmod(tick, 3.0) + 1.0) / 3.0, 0.0, 1.0)
	falling = airborne
	landing = not airborne
	if up and s._jet(above):
		var prior = s.stream(above)
		if prior and prior.lip_head and prior.deflect and not prior.free_tip:
			inlet = prior.deflect
			upper = prior.lower
	if landing:
		# Extend a stream up to the moving, physical pool surface.
		end = SIZE - roundi(units / 12.0)
		if not inlet:
			upper = _edge(x, y, speed, _radius(up))
		strength = clampf(up / 100.0, .12, 1.0)
		lower = upper + Vector2(-3.0, 3.0) * strength
		return
	strength = clampf(units / 100.0, .12, 1.0)
	var radius := _radius(units)
	if not inlet:
		upper = _edge(x, y, speed, (_radius(up) + radius) * .5 if up else radius)
	lower = _edge(x, y + SIZE, speed, (_radius(down) + radius) * .5 if down and s._jet(below) else radius)
	# Include the spillway entrance as long as a standing bank feeds it.
	# Also detect horizontally adjacent falling water sheets so multi-tile
	# waterfalls merge smoothly instead of fracturing into isolated blobs.
	if i % stride > 0 and s._grid[i - 1] == kind and s.liquid.has(i - 1):
		if s._jet(i - 1):
			left_fall = true
		else:
			left_lip = ceili(int(s.liquid[i - 1]) / 12.0)
	if i % stride < stride - 1 and s._grid[i + 1] == kind and s.liquid.has(i + 1):
		if s._jet(i + 1):
			right_fall = true
		else:
			right_lip = ceili(int(s.liquid[i + 1]) / 12.0)
	if not up:
		if left_lip or right_lip:
			lip_head = true
			start = SIZE - maxi(left_lip, right_lip)
			if (left_lip > 0) != (right_lip > 0):
				deflect = 1 if left_lip else -1
				var entry := clampf((SIZE - start) * .22 + radius * .64, 1.0, 4.5)
				lower = Vector2(0.0, entry * 2.0) if deflect == 1 else Vector2(SIZE - entry * 2.0, float(SIZE))
		else:
			free_head = true
			start = roundi(lerpf(0.0, 10.0, travel) * (1.0 - units / 240.0))
	if up and not s._jet(above):
		throat = true
		upper = Vector2(0.0, float(SIZE))
	# A disconnected slug is a falling droplet, not a hose hanging
	# from the ceiling. Break thin tails into beads in world-space.
	detached = free_head and not down
	var origin := i
	while origin >= stride and s._grid[origin - stride] == kind and s._jet(origin - stride):
		origin -= stride
	spray = units < 35 and not (left_lip or right_lip or throat or left_fall or right_fall) and (origin < stride or s._grid[origin - stride] != kind) and (free_head or origin != i)
	scatter = clock * 360.0 - phase - y
	if s.falling.has(below):
		end += roundi(float(s.falling[below].offset) / s.SUB)
		free_tip = true
	elif not down and s._accepts(below, kind):
		free_tip = true
		# Elongate falling parcels naturally so they never flatten into chunky horizontal clouds.
		var min_end := start + (9 if units >= 80 else 5)
		end = mini(SIZE, maxi(min_end, roundi(SIZE * lerpf(0.55, 1.0, travel))))


func section(row: int) -> Vector2i:
	if row < start or row >= end:
		return Vector2i.ZERO
	var v := float(row - start) / maxi(1, end - start - 1)
	var edges := upper.lerp(lower, 1.0 - pow(1.0 - v, 2.5) if throat else v)
	if landing:
		edges = upper.lerp(lower, v * v * v)
	elif inlet:
		edges = upper.lerp(lower, 1.0 - pow(1.0 - v, 2.0))
	if deflect != 0:
		var span := lerpf(minf(3.0, lower.y - lower.x), lower.y - lower.x, sqrt(v))
		edges = Vector2(0.0, span) if deflect > 0 else Vector2(float(SIZE) - span, float(SIZE))
	if spray and row > 0 and row < SIZE - 1:
		var bead := fposmod(scatter - row, 10.0)
		if bead > 4.3:
			return Vector2i.ZERO
		var axis := roundi((edges.x + edges.y) * .5 + sin((scatter - row) * .32) * .78)
		return Vector2i(axis - 1, axis + int(bead > 1.0 and bead < 3.6))
	if (left_lip or right_lip) and not throat and not deflect and (v > 0.0 or lip_head):
		# Ease towards vertical at the foot of the lip.
		if left_lip and row >= SIZE - left_lip:
			edges.x *= smoothstep(.50, 1.0, v)
			if lip_head and not right_lip:
				edges.y = lerpf(1.0, edges.y, sqrt(v))
		if right_lip and row >= SIZE - right_lip:
			edges.y = lerpf(float(SIZE), edges.y, smoothstep(.50, 1.0, v))
			if lip_head and not left_lip:
				edges.x = lerpf(float(SIZE - 1), edges.x, sqrt(v))
	var rounding := 1.0
	if free_head:
		rounding *= lerpf(.28, 1.0, smoothstep(0.0, .62, v))
	if detached:
		rounding *= lerpf(1.0, .52, smoothstep(.62, 1.0, v))
	if free_tip:
		rounding *= lerpf(1.0, .24, smoothstep(.74, 1.0, v))
	var center := (edges.x + edges.y) * .5
	var r := maxf(.52, (edges.y - edges.x) * .5 * rounding)
	# Keep standalone detached droplets sleek & vertically tapered rather than wide flat clouds.
	if free_head and free_tip and not left_fall and not right_fall:
		r = minf(r, maxf(1.25, float(end - start) * 0.36))
	var a := clampi(roundi(center - r), 0, SIZE - 1)
	return Vector2i(a, clampi(roundi(center + r), a + 1, SIZE))


func touches(x: float, y: float) -> bool:
	var span := section(floori(y))
	return x >= span.x and x < span.y


static func _draw_stream_slice(c: CanvasItem, dst: Rect2, src_x: float, src_w: float,
		v_start: float, v_len: float, tint: Color) -> void:
	if dst.size.x <= 0.1 or dst.size.y <= 0.1 or tint.a <= 0.005:
		return
	var th := float(TEX_STREAM.get_height())
	var y0 := fposmod(v_start, th)
	var rem_v := clampf(v_len, 1.0, th)
	if y0 + rem_v <= th:
		c.draw_texture_rect_region(TEX_STREAM, dst, Rect2(src_x, y0, src_w, rem_v), tint)
	else:
		var part1 := th - y0
		var frac := part1 / rem_v
		var h1 := dst.size.y * frac
		c.draw_texture_rect_region(TEX_STREAM, Rect2(dst.position, Vector2(dst.size.x, h1)), Rect2(src_x, y0, src_w, part1), tint)
		c.draw_texture_rect_region(TEX_STREAM, Rect2(dst.position + Vector2(0.0, h1), Vector2(dst.size.x, dst.size.y - h1)), Rect2(src_x, 0.0, src_w, rem_v - part1), tint)


func draw(c: CanvasItem, p: Vector2, y_world: int, palette: Array, kind: String, front: bool) -> void:
	if end <= start:
		return
	var light: Color = palette[0]
	var mid: Color = palette[1]
	var body: Color = palette[2]
	var shade: Color = palette[3]
	var flow_rate := 124.0 if kind == "water" else (74.0 if kind == "swamp" else 46.0)
	var body_tint := Color("7be6ff") if kind == "water" else (Color("78f06a") if kind == "swamp" else Color("ff8e3a"))
	var foam_tint := Color("e6fcff") if kind == "water" else (Color("dbffb0") if kind == "swamp" else Color("ffea90"))
	var sheet := left_fall or right_fall
	var tw := float(TEX_STREAM.get_width())
	# Connected multi-tile waterfalls sample the dense inner stream core across adjacent cells
	# so there are zero vertical gaps or cloud silhouettes; standalone jets show both painterly edges.
	var src_x := (12.0 + float(posmod(cell_x, 3)) * 18.0) if sheet else 4.0
	var src_w := 36.0 if sheet else (tw - 8.0)
	var scroll_v := clock * flow_rate
	var band := 4
	var row := start
	while row < end:
		var r1 := mini(end, row + band)
		var span := section((row + r1) / 2)
		var w := span.y - span.x
		if w <= 0:
			row = r1
			continue
		var x0 := -0.5 if left_fall else float(span.x)
		var x1 := float(SIZE) + 0.5 if right_fall else float(span.y)
		var draw_w := maxf(1.5, x1 - x0)
		var draw_h := float(r1 - row) + (0.5 if r1 < end else 0.0)
		var dst := Rect2(p + Vector2(x0, float(row)), Vector2(draw_w, draw_h))
		var v_len := draw_h * 2.4
		var v_pos := float(y_world + row) * 2.4 - scroll_v + float(phase) * 2.5
		if front:
			var foam_a := (0.30 + 0.18 * strength) * (0.85 if sheet else 1.0)
			_draw_stream_slice(c, dst, src_x, src_w, v_pos * 1.18 - clock * flow_rate * 0.35, v_len, Color(foam_tint, foam_a))
		else:
			var veil := smoothstep(0.0, 7.0, float(row)) if throat else 1.0
			var deep_col := shade.lerp(body, 0.55)
			_draw_stream_slice(c, dst, src_x, src_w, v_pos * 0.85, v_len, Color(deep_col, 0.72 * veil))
			_draw_stream_slice(c, dst, src_x, src_w, v_pos, v_len, Color(body_tint.lerp(mid, 0.25), (0.68 + 0.24 * strength) * veil))
		row = r1
	if not front and kind != "water":
		var mid_span := section((start + end) / 2)
		if mid_span.y > mid_span.x:
			var gp := p + Vector2((mid_span.x + mid_span.y) * 0.5, (start + end) * 0.5)
			var gr := 12.0 + strength * 6.0
			c.draw_texture_rect(TEX_GLOW, Rect2(gp - Vector2(gr, gr), Vector2(gr * 2.0, gr * 2.0)), false, Color(light, 0.16 * strength))
	# Soft organic mist tail beneath free-falling tips (replaces legacy 3-pixel raindrop dots)
	if front and free_tip and not landing:
		var edge := section(maxi(start, end - 1))
		if edge.y > edge.x:
			var cx := (0.0 if left_fall else float(edge.x)) * 0.5 + (float(SIZE) if right_fall else float(edge.y)) * 0.5
			var tw_mist := clampf((float(SIZE) if sheet else float(edge.y - edge.x)) * 1.25, 6.0, 22.0)
			var th_mist := tw_mist * (float(TEX_SPLASH.get_height()) / maxf(1.0, float(TEX_SPLASH.get_width()))) * 0.75
			var pulse := 0.85 + 0.15 * sin(clock * 11.0 + float(phase))
			var mp := p + Vector2(cx, float(end) - th_mist * 0.35)
			c.draw_texture_rect(TEX_SPLASH, Rect2(mp - Vector2(tw_mist * 0.5, 0.0), Vector2(tw_mist, th_mist)), false, Color(foam_tint, 0.32 * pulse * strength))
	# Painterly foaming splash crown at physical pool landing waterline
	if front and landing and end > 0:
		var point := p + Vector2((lower.x + lower.y) * .5, float(end))
		var pulse_a := fposmod(clock * (3.1 if kind == "water" else 2.2) + float(phase) * 0.13, 1.0)
		var pulse_b := fposmod(pulse_a + 0.5, 1.0)
		var sp_aspect := float(TEX_SPLASH.get_height()) / maxf(1.0, float(TEX_SPLASH.get_width()))
		var glow_r := (9.0 + 7.0 * strength)
		c.draw_texture_rect(TEX_GLOW, Rect2(point - Vector2(glow_r, glow_r * 0.7), Vector2(glow_r * 2.0, glow_r * 1.4)), false, Color(light, 0.24 * strength))
		for u_val in [pulse_a, pulse_b]:
			var u: float = float(u_val)
			var sw := (13.0 + 13.0 * strength) * (0.72 + 0.48 * u)
			var sh := sw * sp_aspect * (1.12 - 0.32 * u)
			var sa := sin(u * PI) * (0.68 + 0.24 * strength)
			c.draw_texture_rect(TEX_SPLASH, Rect2(point + Vector2(-sw * 0.5, -sh * 0.82), Vector2(sw, sh)), false, Color(foam_tint, sa))

