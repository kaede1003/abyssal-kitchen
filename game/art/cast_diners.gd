extends RefCounted
## Restaurant rigs driven by the 4× painted diner atlas (1 gameplay unit = 4 art px).
## Each actor articulates at head, body, legs/tread, tail, shell/stalks or bell/tentacles
## while honoring the foot anchor (0, 0), facing, tint and action states.

const Rig = preload("res://game/art/cast_rig.gd")
const Layout = preload("res://game/art/cast/hd_layout.gd")
const SHEET: Texture2D = preload("res://game/art/cast/diners_hd.png")

const INK := Color("181228")
const LID_TONES := {
	"moss": Color("f6d5a8"),
	"mole": Color("c78d62"),
	"slug": Color("f58fb0"),
	"lamp": Color("e29c2c"),
	"jelly": Color("8cf2e6"),
	"merchant": Color("1a132b"),
	"pilot": Color("eff6ff"),
	"cook": Color("f09c44"),
	"robot": Color("1c2838"),
}

static var _sheet: Texture2D


static func _atlas() -> Texture2D:
	if _sheet != null:
		return _sheet
	if Vector2i(SHEET.get_size()) == Layout.DINERS_SIZE:
		_sheet = SHEET
	else:
		var source := Image.new()
		if source.load("res://game/art/cast/diners_hd.png") == OK and source.get_size() == Layout.DINERS_SIZE:
			_sheet = ImageTexture.create_from_image(source)
		else:
			_sheet = SHEET
	return _sheet


static func _pivot(parent: Transform2D, piv: Vector2, angle: float = 0.0, scl: Vector2 = Vector2.ONE, shift: Vector2 = Vector2.ZERO) -> Transform2D:
	return parent * Transform2D(angle, piv + shift) * Transform2D(0.0, scl, 0.0, -piv)


static func _part(c: CanvasItem, hd: Transform2D, key: String, xf: Transform2D, tint: Color) -> void:
	var v: Array = Layout.DINER_PARTS[key]
	c.draw_set_transform_matrix(hd * xf)
	c.draw_texture_rect_region(_atlas(), Rect2(v[4], v[5], v[2], v[3]), Rect2(v[0], v[1], v[2], v[3]), tint)


static func _spark(c: CanvasItem, p: Vector2, col: Color, radius: float = 3.0) -> void:
	var q := p.round()
	c.draw_rect(Rect2(q.x - radius, q.y - 1.0, radius * 2.0 + 1.0, 2.0), col)
	c.draw_rect(Rect2(q.x - 1.0, q.y - radius, 2.0, radius * 2.0 + 1.0), col)
	c.draw_rect(Rect2(q - Vector2.ONE, Vector2(2.0, 2.0)), Color("fffff0"))


static func pose(r: Rig, t: float, kind: String, action: String, settle := 0.0) -> void:
	if not Layout.DINER_INFO.has(kind):
		kind = "moss"
	var c := r.canvas
	var hd := r.basis * Transform2D(0.0, Vector2.ONE * (0.25 * r.density), 0.0, Vector2.ZERO)
	var ink := r.ink
	var walk := action == "walk"
	var angry := action == "mad"
	var eat := action == "eat"
	var cooking := action == "cook"
	var seated := 1.0 if action == "sit" or eat else settle if walk else 0.0
	var cycle := t * 11.0
	var bite := smoothstep(-0.65, 0.86, sin(t * 6.7)) if eat else 0.0
	var blink := fposmod(t + float(kind.length()) * 0.36, 3.9) < 0.13 or bite > 0.78
	var info: Array = Layout.DINER_INFO[kind]
	var height: float = float(info[1])

	var bob := sin(t * 3.2) * 1.4
	var lean := sin(t * 3.2) * 0.025
	var shake_x := 0.0
	if walk:
		# Transfer weight between feet, easing into a bent-knee seated pose.
		# Using a smooth two-beat arc avoids a bump at each passing foot.
		bob = lerpf(-4.4 * pow(cos(cycle), 2.0), 6.0 + sin(t * 3.2) * 1.1, seated)
		lean = lerpf(0.06 + sin(cycle) * 0.03, 0.015, seated)
	elif angry:
		bob = -maxf(0.0, sin(t * 17.0)) * 7.2
		lean = 0.05 + 0.07 * cos(t * 17.0)
		shake_x = sin(t * 34.0) * 1.6
	elif cooking:
		bob = sin(t * 6.0) * 2.2
		lean = 0.04 + sin(t * 6.0) * 0.045
	elif seated > 0.0:
		bob = 6.0 + sin(t * 3.2) * 1.1
		lean = 0.05 * bite if eat else 0.015

	var breath := 0.018 * sin(t * 3.1)
	var body_scale := Vector2(1.0 + breath, 1.0 - breath)
	if angry:
		body_scale = Vector2(1.04, 0.97)

	if kind == "slug":
		_slug(c, hd, t, info, ink, blink, walk, angry, eat, seated, bite)
	elif kind == "jelly":
		_jelly(c, hd, t, info, ink, blink, walk, angry, eat, seated, bite)
	else:
		_humanoid(c, hd, t, kind, info, ink, blink, walk, angry, eat, cooking, seated, cycle, bite, bob, lean, shake_x, body_scale)

	if eat:
		_utensils(c, hd, t, bite, kind, bob)
	if cooking:
		_wok(c, hd, t, bob)
	if angry:
		_anger(c, hd, Vector2(-24.0 + shake_x, -height + 8.0 + bob + sin(t * 9.0) * 2.5), ink)

	c.draw_set_transform_matrix(r.basis)


static func _anger(c: CanvasItem, hd: Transform2D, pos: Vector2, ink: Color) -> void:
	c.draw_set_transform_matrix(hd * Transform2D(0.0, pos.round()))
	# Classic four-corner comic anger vein mark (open outer corners, sharp inner elbows)
	var red := Color("f75543") * ink
	var hot := Color("ffcb66") * ink
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var elbow := Vector2(sx * 3.0, sy * 3.0)
			var h_tip := Vector2(sx * 9.5, sy * 2.5)
			var v_tip := Vector2(sx * 2.5, sy * 9.5)
			var pts := PackedVector2Array([h_tip, elbow, v_tip])
			c.draw_polyline(pts, INK * ink, 4.6)
			c.draw_polyline(pts, red, 2.4)
			c.draw_rect(Rect2(elbow - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), hot)


static func _humanoid(c: CanvasItem, hd: Transform2D, t: float, kind: String, info: Array, ink: Color,
		blink: bool, walk: bool, angry: bool, eat: bool, cooking: bool, seated: float,
		cycle: float, bite: float, bob: float, lean: float, shake_x: float, body_scale: Vector2) -> void:
	var neck_y: float = float(info[2])
	var leg_y: float = float(info[3])

	# Lower body / legs or treads
	if kind == "robot":
		var tread_xf := Transform2D(0.0, Vector2(shake_x, 0.0 if not angry else bob * 0.45))
		_part(c, hd, "robot_tread", tread_xf, ink)
		if walk:
			c.draw_set_transform_matrix(hd * tread_xf)
			for i in 4:
				var rx := -16.0 + fposmod(float(i) * 10.0 + t * 28.0, 34.0)
				c.draw_rect(Rect2(rx, -11.0, 3.0, 4.0), Color("8cb6cc", 0.72) * ink)
	else:
		for side in [-1, 1]:
			var lkey := kind + ("_leg_l" if side < 0 else "_leg_r")
			var stride := float(side) * sin(cycle) if walk else 0.0
			var lift := maxf(0.0, float(side) * cos(cycle)) if walk else 0.0
			var l_shift := Vector2(shake_x + stride * 4.5, -lift * 5.2)
			var l_rot := -stride * 0.24
			if seated > 0.0:
				l_shift = l_shift.lerp(Vector2(5.0, -2.5), seated)
				l_rot = lerpf(l_rot, -0.18, seated)
			elif angry:
				l_shift.y += bob * 0.65
			var l_xf := _pivot(Transform2D.IDENTITY, Vector2(float(side) * 6.0, leg_y), l_rot, Vector2.ONE, l_shift)
			_part(c, hd, lkey, l_xf, ink)

	# Torso transform
	var torso_xf := _pivot(Transform2D.IDENTITY, Vector2(0.0, leg_y), lean, body_scale, Vector2(shake_x, bob))

	# Cat cook's wagging striped tail behind the coat
	if kind == "cook":
		var wag := sin(t * (7.5 if cooking else 4.2)) * (0.24 if cooking else 0.16)
		var tail_xf := _pivot(torso_xf, Vector2(-18.0, -20.0), wag)
		_part(c, hd, "cook_tail", tail_xf, ink)

	_part(c, hd, kind + "_body", torso_xf, ink)

	# Head articulates on the neck pivot with slight phase lag & expressiveness
	var head_rot := sin(t * 3.2 - 0.5) * 0.035
	var head_shift := Vector2.ZERO
	var head_scale := Vector2.ONE
	if walk:
		head_rot = lerpf(sin(cycle - 0.6) * 0.045, head_rot, seated)
		head_shift.y = -pow(cos(cycle - 0.35), 2.0) * 1.2 * (1.0 - seated)
	elif eat:
		head_rot = 0.07 * bite
		head_shift = Vector2(1.4 * bite, 2.2 * bite)
		head_scale = Vector2(1.0 + 0.03 * bite, 1.0 - 0.03 * bite)
	elif cooking:
		head_rot = -0.05 * sin(t * 6.0)
	elif angry:
		head_rot = 0.08 * sin(t * 21.0)
		head_scale = Vector2(1.04, 1.03)
	var head_xf := _pivot(torso_xf, Vector2(0.0, neck_y), head_rot, head_scale, head_shift)
	_part(c, hd, kind + "_head", head_xf, ink)

	# Expressive eyes & signature animated glints in head-local 4× pixel coordinates
	c.draw_set_transform_matrix(hd * head_xf)
	_face_fx(c, t, kind, info, ink, blink, angry)


static func _slug(c: CanvasItem, hd: Transform2D, t: float, info: Array, ink: Color,
		blink: bool, walk: bool, angry: bool, eat: bool, seated: float, bite: float) -> void:
	var crawl := lerpf(sin(t * (7.2 if walk else 2.9)), sin(t * 2.9), seated)
	var slide_x := crawl * (4.2 if walk else 0.9)
	var sx := 1.0 + crawl * (0.065 if walk else 0.022)
	var sy := 1.0 - crawl * (0.05 if walk else 0.02)
	var dy := 5.0 * seated
	if angry:
		dy -= maxf(0.0, sin(t * 16.0)) * 5.5
		slide_x += sin(t * 32.0) * 1.6
	var body_xf := _pivot(Transform2D.IDENTITY, Vector2(0.0, 0.0), 0.0, Vector2(sx, sy), Vector2(slide_x, dy))
	var shell_xf := _pivot(body_xf, Vector2(-12.0, -24.0), -crawl * (0.08 if walk else 0.03), Vector2.ONE, Vector2(-crawl * 1.6, 0.0))
	var stalk_rot := sin(t * 3.4) * 0.065 + (0.09 * bite if eat else 0.0)
	var stalk_xf := _pivot(body_xf, Vector2(8.0, -49.0), stalk_rot, Vector2.ONE, Vector2(0.0, 1.5 * bite if eat else 0.0))

	_part(c, hd, "slug_shell", shell_xf, ink)
	_part(c, hd, "slug_body", body_xf, ink)
	_part(c, hd, "slug_stalks", stalk_xf, ink)

	c.draw_set_transform_matrix(hd * stalk_xf)
	var elx: float = float(info[4])
	var erx: float = float(info[5])
	var ey: float = float(info[6])
	for i in 2:
		var ex := elx if i == 0 else erx
		if blink:
			c.draw_rect(Rect2(ex - 4.0, ey - 3.0, 8.0, 6.0), LID_TONES["slug"] * ink)
			c.draw_rect(Rect2(ex - 4.0, ey, 8.0, 2.0), INK * ink)
		if angry:
			var slope := 2.0 if i == 0 else -2.0
			c.draw_line(Vector2(ex - 5.0, ey - 5.0 - slope * 0.5), Vector2(ex + 5.0, ey - 5.0 + slope * 0.5), INK * ink, 3.0)
			c.draw_line(Vector2(ex - 4.0, ey - 5.0 - slope * 0.5), Vector2(ex + 4.0, ey - 5.0 + slope * 0.5), Color("ff5c72") * ink, 1.5)


static func _jelly(c: CanvasItem, hd: Transform2D, t: float, info: Array, ink: Color,
		blink: bool, walk: bool, angry: bool, eat: bool, seated: float, bite: float) -> void:
	var pulse := t * (7.0 if walk else 3.8)
	var float_y := -5.0 + lerpf(sin(pulse), sin(t * 3.8), seated) * 4.5 + 5.0 * seated
	if angry:
		float_y -= maxf(0.0, sin(t * 17.0)) * 5.5
	var sx := 1.0 + 0.048 * cos(pulse)
	var sy := 1.0 - 0.048 * cos(pulse)
	var bell_xf := _pivot(Transform2D.IDENTITY, Vector2(0.0, -50.0), (0.08 if walk else 0.0) + (0.05 * bite if eat else 0.0), Vector2(sx, sy), Vector2(0.0, float_y))

	var tkeys := ["jelly_tent_l", "jelly_tent_m", "jelly_tent_r"]
	var tpivs := [Vector2(-18.0, -35.0), Vector2(0.0, -35.0), Vector2(18.0, -35.0)]
	for i in 3:
		var sway := sin(pulse * 0.9 + float(i) * 1.4) * 0.22 + (0.28 if walk else 0.0)
		var t_xf := _pivot(bell_xf, tpivs[i], sway)
		_part(c, hd, tkeys[i], t_xf, ink)

	_part(c, hd, "jelly_bell", bell_xf, ink)
	c.draw_set_transform_matrix(hd * bell_xf)
	_face_fx(c, t, "jelly", info, ink, blink, angry)
	if cos(pulse * 0.75) > 0.6:
		_spark(c, Vector2(float(info[7]) - 8.0, float(info[8])), Color("f0dafe") * ink, 3.0)


static func _face_fx(c: CanvasItem, t: float, kind: String, info: Array, ink: Color, blink: bool, angry: bool) -> void:
	var elx: float = float(info[4])
	var erx: float = float(info[5])
	var ey: float = float(info[6])
	var fx: float = float(info[7])
	var fy: float = float(info[8])

	# Blink eyelids & angry expressions aligned directly over the painted eyes
	if kind == "lamp":
		if blink:
			c.draw_rect(Rect2(elx - 6.0, ey - 5.0, 12.0, 10.0), Color("e5a32f") * ink)
			c.draw_rect(Rect2(elx - 6.0, ey, 12.0, 2.0), INK * ink)
		if angry:
			c.draw_line(Vector2(elx - 7.0, ey - 7.0), Vector2(elx + 7.0, ey - 2.0), INK * ink, 3.5)
			c.draw_line(Vector2(elx - 6.0, ey - 6.5), Vector2(elx + 6.0, ey - 2.5), Color("28559e") * ink, 1.8)
		# Pulsing golden lantern glow on the angler lure
		var glow_r := 4.5 + sin(t * 5.0) * 1.2
		c.draw_circle(Vector2(fx, fy), glow_r * 1.9, Color("ffdc72", 0.22) * ink)
		if sin(t * 4.5) > 0.65:
			_spark(c, Vector2(fx, fy), Color("ffea89") * ink, 4.0)
		return

	if kind == "guard":
		# Scanning cyan pulse across the armored visor
		var scan := roundf(sin(t * 2.8) * 5.0)
		var glow_col := Color("ff5c54") if angry else Color("7ef5ff")
		c.draw_rect(Rect2(fx - 3.0 + scan, fy - 2.0, 6.0, 3.0), glow_col * ink)
		c.draw_rect(Rect2(fx - 1.0 + scan, fy - 2.0, 2.0, 2.0), Color("ffffff") * ink)
		return

	if kind == "pilot":
		if blink:
			c.draw_rect(Rect2(elx - 3.0, ey - 3.0, 6.0, 6.0), LID_TONES["pilot"] * ink)
			c.draw_rect(Rect2(elx - 3.0, ey, 6.0, 2.0), INK * ink)
		if angry:
			c.draw_line(Vector2(elx - 4.0, ey - 5.0), Vector2(elx + 5.0, ey - 2.0), INK * ink, 2.5)
		if sin(t * 3.1) > 0.65:
			_spark(c, Vector2(fx, fy), Color("ffffff") * ink, 2.5)
		return

	# Standard paired-eye characters: moss, mole, jelly, merchant, cook, robot
	var lid: Color = LID_TONES.get(kind, Color("f6d5a8"))
	for i in 2:
		var ex := elx if i == 0 else erx
		if angry:
			var slope := 2.2 if i == 0 else -2.2
			if kind in ["merchant", "robot"]:
				c.draw_rect(Rect2(ex - 2.5, ey - 2.5, 5.0, 5.0), Color("ff5247") * ink)
				c.draw_rect(Rect2(ex - 1.0, ey - 1.0, 2.0, 2.0), Color("ffea89") * ink)
			c.draw_line(Vector2(ex - 4.5, ey - 4.5 - slope * 0.5), Vector2(ex + 4.5, ey - 4.5 + slope * 0.5), INK * ink, 3.0)
			if kind in ["merchant", "robot"]:
				c.draw_line(Vector2(ex - 3.5, ey - 4.5 - slope * 0.5), Vector2(ex + 3.5, ey - 4.5 + slope * 0.5), Color("ff6552") * ink, 1.4)
		elif blink:
			c.draw_rect(Rect2(ex - 3.0, ey - 3.0, 6.0, 6.0), lid * ink)
			var lash := Color("72ece1") if kind == "robot" else (Color("ffc645") if kind == "merchant" else INK)
			c.draw_rect(Rect2(ex - 3.0, ey, 6.0, 2.0), lash * ink)

	# Character-specific subtle ambient glints
	match kind:
		"mole":
			if cos(t * 3.0) > 0.72:
				_spark(c, Vector2(fx, fy), Color("ffea89") * ink, 3.5)
		"merchant":
			if sin(t * 3.4) > 0.78:
				_spark(c, Vector2(fx, fy), Color("72ece1") * ink, 3.5)
		"robot":
			var bulb := Color("ffea89") if cos(t * 4.0) > 0.45 else Color("ff5543")
			c.draw_rect(Rect2(fx - 2.0, fy - 2.0, 4.0, 4.0), bulb * ink)


static func _wok(c: CanvasItem, hd: Transform2D, t: float, bob: float) -> void:
	var toss := sin(t * 6.0)
	var pan_xf := Transform2D(0.18 * toss, Vector2(36.0, -30.0 + bob + toss * 3.5))
	_part(c, hd, "prop_wok", pan_xf, Color.WHITE)
	c.draw_set_transform_matrix(hd * pan_xf)
	var veg_colors := [Color("88dc65"), Color("ff9038"), Color("f75543")]
	for i in 3:
		var arc := maxf(0.0, -toss) * (10.0 + float(i) * 4.0)
		var q := Vector2(-2.0 + float(i) * 8.0, -9.0 - arc).round()
		c.draw_rect(Rect2(q - Vector2.ONE, Vector2(7.0, 7.0)), INK)
		c.draw_rect(Rect2(q, Vector2(5.0, 5.0)), veg_colors[i])
		c.draw_rect(Rect2(q, Vector2(2.0, 2.0)), Color("fff6cf"))


static func _utensils(c: CanvasItem, hd: Transform2D, t: float, bite: float, kind: String, bob: float) -> void:
	c.draw_set_transform_matrix(hd)
	var jaw_y := -30.0 if kind == "slug" else -42.0
	var hand := Vector2(14.0 + 3.0 * bite, jaw_y + 16.0 - 8.0 * bite + bob * 0.5)
	var tip := Vector2(36.0 - 11.0 * bite, jaw_y + 10.0 - 10.0 * bite + bob * 0.5)
	# Crisp outlined wooden chopsticks angled cleanly toward the morsel
	c.draw_line(hand + Vector2(0.0, 2.0), tip + Vector2(0.0, 1.0), INK, 4.2)
	c.draw_line(hand + Vector2(0.0, 2.0), tip + Vector2(0.0, 1.0), Color("c99668"), 2.0)
	c.draw_line(hand + Vector2(0.0, -5.0), tip + Vector2(0.0, -2.5), INK, 4.2)
	c.draw_line(hand + Vector2(0.0, -5.0), tip + Vector2(0.0, -2.5), Color("ffebc2"), 2.0)
	if sin(t * 6.7) < 0.85:
		var m := (tip - Vector2(3.0, 5.0)).round()
		c.draw_rect(Rect2(m - Vector2.ONE, Vector2(10.0, 8.0)), INK)
		c.draw_rect(Rect2(m, Vector2(8.0, 6.0)), Color("f76443"))
		c.draw_rect(Rect2(m + Vector2(1.0, 1.0), Vector2(4.0, 2.0)), Color("ffea89"))
