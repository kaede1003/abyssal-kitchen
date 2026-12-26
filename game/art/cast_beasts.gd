extends RefCounted
## Enemy silhouettes are also attack tells, rendered from the 4× painted beast
## atlas. The guardian exposes a cyan reactor on wind-up; the hot diamond in
## its chest is the beam origin.

const Rig = preload("res://game/art/cast_rig.gd")
const Layout = preload("res://game/art/cast/hd_layout.gd")
const SHEET: Texture2D = preload("res://game/art/cast/beasts_hd.png")
const EMBER_TEXS := [
	preload("res://game/art/v41/vfx/ember_spark_0.png"),
	preload("res://game/art/v41/vfx/ember_spark_1.png"),
	preload("res://game/art/v41/vfx/ember_spark_2.png"),
	preload("res://game/art/v41/vfx/ember_spark_3.png"),
]

const INK := Color("141024")
const FAR := Color("c9bcd4")

static var _sheet: Texture2D


static func _atlas() -> Texture2D:
	if _sheet != null:
		return _sheet
	if Vector2i(SHEET.get_size()) == Layout.BEASTS_SIZE:
		_sheet = SHEET
	else:
		var source := Image.new()
		if source.load("res://game/art/cast/beasts_hd.png") == OK and source.get_size() == Layout.BEASTS_SIZE:
			_sheet = ImageTexture.create_from_image(source)
		else:
			_sheet = SHEET
	return _sheet


static func _pivot(parent: Transform2D, piv: Vector2, angle: float = 0.0, scl: Vector2 = Vector2.ONE, shift: Vector2 = Vector2.ZERO) -> Transform2D:
	return parent * Transform2D(angle, piv + shift) * Transform2D(0.0, scl, 0.0, -piv)


static func _part(c: CanvasItem, hd: Transform2D, key: String, xf: Transform2D, tint: Color) -> void:
	var v: Array = Layout.BEAST_PARTS[key]
	c.draw_set_transform_matrix(hd * xf)
	c.draw_texture_rect_region(_atlas(), Rect2(v[4], v[5], v[2], v[3]), Rect2(v[0], v[1], v[2], v[3]), tint)


static func _spark(c: CanvasItem, p: Vector2, col: Color, radius: float = 4.0) -> void:
	var sz := maxf(8.0, radius * 3.4)
	c.draw_texture_rect(EMBER_TEXS[3], Rect2(p - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), false, col)


const MonsterLive2D = preload("res://game/art/monster_live2d.gd")

const V23_CRAB_STRIP: Texture2D = preload("res://game/art/v23/creatures/strip_crab_slam.png")
const V23_MOTH_STRIP: Texture2D = preload("res://game/art/v23/creatures/strip_moth_hover.png")
const V23_SLIME_STRIP: Texture2D = preload("res://game/art/v23/creatures/strip_slime.png")
const V23_GOLEM_STRIP: Texture2D = preload("res://game/art/v23/creatures/strip_golem.png")
const V23_HOUND_STRIP: Texture2D = preload("res://game/art/v23/creatures/strip_hound.png")
const V23_MOLE_STRIP: Texture2D = preload("res://game/art/v23/creatures/strip_mole.png")
const V23_GECKO_STRIP: Texture2D = preload("res://game/art/v23/creatures/strip_gecko.png")

const SPECIES_SIZE := {
	"crab": 27.0,
	"bat": 24.0,
	"moth": 26.0,
	"slime": 32.0,
	"golem": 46.0,
	"hound": 36.0,
	"mole": 34.0,
	"gecko": 24.0,
	"boss": 132.0,
}

const SPECIES_YOFF := {
	"crab": 0.90,
	"bat": 0.84,
	"moth": 0.84,
	"slime": 0.92,
	"golem": 0.92,
	"hound": 0.92,
	"mole": 0.92,
	"gecko": 0.92,
	"boss": 0.95,
}


static func strip_for(kind: String) -> Texture2D:
	match kind:
		"crab": return V23_CRAB_STRIP
		"bat", "moth": return V23_MOTH_STRIP
		"slime": return V23_SLIME_STRIP
		"golem": return V23_GOLEM_STRIP
		"hound": return V23_HOUND_STRIP
		"mole": return V23_MOLE_STRIP
		_: return V23_GECKO_STRIP


static func _strip_frame(kind: String, action: String, t: float) -> int:
	if kind == "crab":
		match action:
			"strike": return 4 + posmod(floori(t * 14.0), 2)
			"windup": return 2 + posmod(floori(t * 10.0), 2)
			"hurt": return 2
			_: return posmod(floori(t * (7.5 if action == "walk" else 2.8)), 2)
	if kind in ["bat", "moth"]:
		return posmod(floori(t * (14.0 if action in ["walk", "strike"] else 9.0)), 6)
	# Dedicated 6-frame strips: 0=idle, 1=walk/move, 2=windup, 3=strike, 4=hurt, 5=defeated
	match action:
		"hurt": return 4
		"strike": return 3
		"windup": return 2
		"walk": return posmod(floori(t * 7.8), 2)
		_: return 0 if fposmod(t * 1.4, 2.0) < 1.35 else 1


static func pose(r: Rig, t: float, kind: String, action: String, tier: int = 0, rare: bool = false) -> void:
	var c := r.canvas
	var foot_pos := r.basis.origin
	var facing := -1 if r.basis.x.x < 0.0 else 1
	var world_scale := absf(r.basis.x.x) * float(r.density)
	var is_elite := world_scale >= 1.45 and world_scale < 2.15 and kind != "boss"
	var h: float
	if world_scale >= 2.15 and kind != "boss":
		# HUD portrait & projector callers (size ~2.4 inside 74x74 frame)
		var base_h := float(SPECIES_SIZE.get(kind, 32.0))
		h = clampf(base_h * 0.56 * world_scale, 48.0, 58.0)
	elif is_elite:
		h = MonsterLive2D.world_height(kind, true, 1.0, tier, rare)
	else:
		h = MonsterLive2D.world_height(kind, false, world_scale, tier, rare)

	var hurt := action == "hurt"
	var ready := action == "windup" or action == "charge"
	var strike := action == "strike" or action == "attack"
	var act := "idle"
	if hurt:
		act = "hit"
	elif ready:
		act = "windup"
	elif strike:
		act = "attack"
	elif action in ["walk", "move"]:
		act = "move"
	elif action == "dead":
		act = "dead"

	var windup_u := (0.68 + 0.32 * (0.5 + 0.5 * sin(t * 7.5))) if ready else 0.0
	var hit_u := 0.85 if hurt else 0.0
	MonsterLive2D.draw_monster(c, kind, foot_pos, h, facing, act, t, 0.0, windup_u, hit_u, r.ink, is_elite)

	if hurt:
		var hd := r.basis * Transform2D(0.0, Vector2.ONE * (0.25 * r.density), 0.0, Vector2.ZERO)
		c.draw_set_transform_matrix(hd)
		r.ink = Color.WHITE
		if kind == "boss":
			_spark(c, Vector2(-48.0, -108.0), Color("fff6d2"), 15.0)
			_spark(c, Vector2(-24.0, -124.0), Color("6ef5ff"), 9.0)
		else:
			_spark(c, Vector2(-18.0, -48.0), Color("ffffff"), 8.5)
			_spark(c, Vector2(10.0, -58.0), Color("ffd86b"), 6.0)
	c.draw_set_transform_matrix(r.basis)


static func _crab(c: CanvasItem, hd: Transform2D, t: float, action: String, ink: Color) -> void:
	var walk := action == "walk"
	var ready := action == "windup"
	var strike := action == "strike"
	var hurt := action == "hurt"
	var piv: Dictionary = Layout.BEAST_PIVOTS["crab"]
	var hop := sin(t * (12.0 if walk else 4.0))
	var dx := -7.0 if ready or hurt else (9.0 if strike else 0.0)
	var dy := 3.5 if ready else (-absf(hop) * 3.2 if walk else hop * 1.4)
	var tilt := (sin(t * 12.0) * 0.055 if walk else 0.0) + (-0.08 if ready else (0.09 if strike else 0.0))
	var sc := Vector2(1.06, 0.94) if ready else (Vector2(0.95, 1.05) if strike else Vector2(1.0 + 0.02 * hop, 1.0 - 0.02 * hop))
	var body_xf := _pivot(Transform2D.IDENTITY, Vector2.ZERO, tilt, sc, Vector2(dx, dy))

	# Claws swing from shoulder sockets behind the front carapace rim.
	# In Y-down coords: +angle rotates claw_l inward/up; -angle rotates claw_l outward/wide.
	var cl_rot := -0.05 + sin(t * 5.0 - 0.6) * 0.14
	var cr_rot := 0.05 - sin(t * 5.0 + 0.6) * 0.14
	var cl_shift := Vector2.ZERO
	var cr_shift := Vector2.ZERO
	if ready:
		var vib := sin(t * 31.0) * 0.08
		cl_rot = -0.34 + vib
		cr_rot = 0.34 - vib
		cl_shift = Vector2(-2.0, -5.0)
		cr_shift = Vector2(2.0, -5.0)
	elif strike:
		cl_rot = 0.32
		cr_rot = -0.32
		cl_shift = Vector2(6.0, 2.0)
		cr_shift = Vector2(4.0, 2.0)

	_part(c, hd, "crab_claw_l", _pivot(body_xf, piv["claw_l"], cl_rot, Vector2.ONE, cl_shift), ink)
	_part(c, hd, "crab_claw_r", _pivot(body_xf, piv["claw_r"], cr_rot, Vector2.ONE, cr_shift), ink)
	_part(c, hd, "crab_body", body_xf, ink)

	c.draw_set_transform_matrix(hd * body_xf)
	if ready:
		# Glowing aggressive eye glint over crab eyestalks
		c.draw_line(Vector2(-13.0, -54.0), Vector2(-5.0, -50.0), Color("ffea89"), 2.4)
		c.draw_line(Vector2(13.0, -54.0), Vector2(5.0, -50.0), Color("ffea89"), 2.4)
	elif strike:
		# Crisp pincer snap slash arc
		c.draw_arc(Vector2(22.0, -44.0), 14.0, -1.1, 0.85, 8, Color("fff0cb", 0.9), 3.0)
		c.draw_arc(Vector2(24.0, -44.0), 11.0, -0.9, 0.7, 8, Color("ffffff", 0.95), 1.6)


static func _bat(c: CanvasItem, hd: Transform2D, t: float, action: String, ink: Color) -> void:
	var fly := action == "walk"
	var ready := action == "windup"
	var attack := action == "strike"
	var piv: Dictionary = Layout.BEAST_PIVOTS["bat"]
	var speed := 16.0 if fly or ready else 9.5
	var beat := sin(t * speed)
	var cos_b := cos(t * speed)
	var lean := -0.11 if ready else (0.19 if attack else 0.03 * cos_b)
	var hover := (-8.0 if ready else (2.0 if attack else -5.0)) + 4.5 * beat
	var body_xf := _pivot(Transform2D.IDENTITY, piv["body"], lean, Vector2.ONE, Vector2(-5.0 if ready else (7.0 if attack else 0.0), hover))

	# In Y-down coords: wing_l points -X so +angle flaps UP, -angle flaps DOWN.
	# wing_r points +X so -angle flaps UP, +angle flaps DOWN.
	var flap := -0.14 + 0.54 * beat
	var fold_x := 0.88 + 0.14 * cos_b
	if ready:
		flap = 0.52 + 0.07 * sin(t * 30.0)
		fold_x = 0.94
	elif attack:
		flap = -0.34
		fold_x = 0.86

	_part(c, hd, "bat_wing_l", _pivot(body_xf, piv["wing_l"], flap, Vector2(fold_x, 1.0)), ink)
	_part(c, hd, "bat_wing_r", _pivot(body_xf, piv["wing_r"], -flap, Vector2(fold_x, 1.0)), ink)
	_part(c, hd, "bat_body", body_xf, ink)

	c.draw_set_transform_matrix(hd * body_xf)
	if ready:
		_spark(c, Vector2(-9.0, -40.0), Color("ffea89"), 4.0)
		_spark(c, Vector2(3.0, -40.0), Color("ffea89"), 4.0)
	elif attack:
		c.draw_rect(Rect2(-8.0, -33.0, 10.0, 4.0), Color("c33a39"))
		c.draw_rect(Rect2(-7.0, -33.0, 2.0, 3.0), Color("ffffff"))
		c.draw_rect(Rect2(-1.0, -33.0, 2.0, 3.0), Color("ffffff"))


static func _slime(c: CanvasItem, hd: Transform2D, t: float, action: String, ink: Color) -> void:
	var moving := action == "walk"
	var ready := action == "windup"
	var attack := action == "strike"
	var hurt := action == "hurt"
	var piv: Dictionary = Layout.BEAST_PIVOTS["slime"]
	var wave := sin(t * (10.0 if moving else 3.8))
	var hop := 0.0
	var sx := 1.0 + wave * 0.055
	var sy := 1.0 - wave * 0.055
	var dx := sin(t * 7.1) * 1.6
	if moving:
		hop = maxf(0.0, wave) * 14.0
		if hop > 1.0:
			sx = 0.88
			sy = 1.14
		else:
			sx = 1.12
			sy = 0.88
	elif ready:
		sx = 1.24 + sin(t * 28.0) * 0.04
		sy = 0.76 - sin(t * 28.0) * 0.03
		dx = sin(t * 32.0) * 2.2
	elif attack:
		hop = 11.0
		dx = 8.0
		sx = 0.86
		sy = 1.18
	elif hurt:
		sx = 1.16
		sy = 0.84

	var body_xf := _pivot(Transform2D.IDENTITY, Vector2.ZERO, 0.0, Vector2(sx, sy), Vector2(dx, -hop))
	var drop_rot := -wave * (0.32 if moving else 0.16) + (0.25 if attack else (-0.22 if ready else 0.0))
	var drop_xf := _pivot(body_xf, piv["drop"], drop_rot)

	_part(c, hd, "slime_drop", drop_xf, ink)
	_part(c, hd, "slime_body", body_xf, ink)

	# Glowing floating slime spores & windup eye flare
	c.draw_set_transform_matrix(hd * body_xf)
	for i in 3:
		var u := fposmod(t * (1.7 if ready else 0.8) + float(i) * 0.37, 1.0)
		var mote := Vector2(-20.0 + float(i) * 20.0 + sin(u * 6.0) * 3.0, -8.0 - u * 26.0).round()
		c.draw_rect(Rect2(mote, Vector2(3.0, 3.0)), Color("d4f881", 0.85 * (1.0 - u)))
	if ready:
		c.draw_rect(Rect2(-16.0, -30.0, 8.0, 4.0), Color("ffea89"))
		c.draw_rect(Rect2(6.0, -30.0, 8.0, 4.0), Color("ffea89"))


static func _golem(c: CanvasItem, hd: Transform2D, t: float, action: String, ink: Color) -> void:
	var walk := action == "walk"
	var ready := action == "windup"
	var strike := action == "strike"
	var piv: Dictionary = Layout.BEAST_PIVOTS["golem"]
	var cycle := t * (9.0 if walk else 3.4)
	var dx := 8.0 if strike else (-4.0 if ready else 0.0)
	var bob := -absf(sin(cycle)) * 3.8 if walk else (4.0 if ready else sin(cycle) * 1.6)
	var tilt := (0.045 * sin(cycle) if walk else 0.0) + (-0.09 if ready else (0.11 if strike else 0.0))
	var body_xf := _pivot(Transform2D.IDENTITY, Vector2.ZERO, tilt, Vector2.ONE, Vector2(dx, bob))

	# Heavy articulated fists: +angle raises arm_l up-outward, -angle raises arm_r up-outward.
	var al_rot := sin(cycle) * (0.28 if walk else 0.08)
	var ar_rot := -sin(cycle) * (0.28 if walk else 0.08)
	var al_shift := Vector2.ZERO
	var ar_shift := Vector2.ZERO
	if ready:
		var vib := sin(t * 28.0) * 0.07
		al_rot = 1.92 + vib
		ar_rot = -1.92 - vib
		al_shift = Vector2(3.0, -4.0)
		ar_shift = Vector2(-3.0, -4.0)
	elif strike:
		al_rot = -0.18
		ar_rot = -0.52
		al_shift = Vector2(2.0, 2.0)
		ar_shift = Vector2(6.0, -2.0)

	var head_rot := -0.08 if ready else (0.08 if strike else sin(cycle - 0.5) * 0.04)
	var head_shift := Vector2(0.0, -2.0 if ready else sin(cycle + 0.4) * 1.4)

	_part(c, hd, "golem_body", body_xf, ink)
	_part(c, hd, "golem_arm_l", _pivot(body_xf, piv["arm_l"], al_rot, Vector2.ONE, al_shift), ink)
	_part(c, hd, "golem_arm_r", _pivot(body_xf, piv["arm_r"], ar_rot, Vector2.ONE, ar_shift), ink)
	_part(c, hd, "golem_head", _pivot(body_xf, piv["head"], head_rot, Vector2.ONE, head_shift), ink)

	# Magma fissure ember venting on windup/strike + chest core pulse
	c.draw_set_transform_matrix(hd * body_xf)
	if ready or strike:
		for j in 3:
			var u := fposmod(t * 2.6 + 0.37 * float(j), 1.0)
			var em := Vector2(-2.0 + sin(5.0 * u + float(j)) * 6.0, -90.0 - u * 18.0)
			var etex: Texture2D = EMBER_TEXS[j % 3]
			var esz := 12.0 - u * 5.0
			c.draw_texture_rect(etex, Rect2(em - Vector2(esz * 0.5, esz * 0.5), Vector2(esz, esz)), false, Color(1.0, 0.88 if u <= 0.45 else 0.72, 0.65, 1.0 - u * 0.65))
	if ready:
		_spark(c, piv["body"], Color("ffea89"), 6.0)


static func _guardian(c: CanvasItem, hd: Transform2D, t: float, action: String, ink: Color) -> void:
	var walk := action == "walk"
	var ready := action == "windup"
	var strike := action == "strike"
	var hurt := action == "hurt"
	var piv: Dictionary = Layout.BEAST_PIVOTS["boss"]
	var beat := t * (6.8 if walk else 2.8)
	var bob := -absf(sin(beat)) * 5.2 if walk else sin(beat) * 2.8
	var tilt := 0.03 * sin(beat)
	if ready:
		bob = -4.0
		tilt = -0.075
	elif strike:
		bob = 4.0
		tilt = 0.085
	elif hurt:
		tilt = -0.11

	var body_xf := _pivot(Transform2D.IDENTITY, Vector2.ZERO, tilt, Vector2.ONE, Vector2(0.0, bob))
	var core: Vector2 = piv["core"]

	# Orbiting obsidian shards & rising cinders behind the titan
	c.draw_set_transform_matrix(hd * body_xf)
	for i in 4:
		var dir := 1.0 if i < 2 else -1.0
		var ox := (54.0 + float(i % 2) * 14.0) * dir + cos(t * 2.5 + float(i) * 1.9) * 6.0
		var oy := -106.0 + float(i % 2) * 24.0 + sin(t * 2.5 + float(i) * 1.9) * 5.0 - (18.0 if ready else 0.0)
		var q := Vector2(ox, oy).round()
		c.draw_rect(Rect2(q - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), INK)
		c.draw_rect(Rect2(q - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color("464264") * ink)
		c.draw_rect(Rect2(q - Vector2(2.0, 2.0), Vector2(3.0, 3.0)), (Color("75d9ff") if ready else Color("ff9038")) * ink)
	for i in 8:
		var u := fposmod(t * (1.35 if strike else 0.62) + float(i) * 0.43, 1.0)
		var off := Vector2(sin(float(i) * 3.71) * 68.0, -34.0 - u * 86.0)
		if ready:
			off *= 1.0 - u * 0.30
		var col := (Color("72ece1") if i % 2 == 0 else Color("75d9ff")) if ready else (Color("ffc645") if i % 2 == 0 else Color("f75543"))
		c.draw_rect(Rect2(off.round(), Vector2(3.0, 5.0 if i % 3 == 0 else 3.0)), col)

	# Massive armored arms: +angle raises arm_l up-outward, -angle raises arm_r up-outward.
	var al_rot := sin(beat) * (0.20 if walk else 0.07)
	var ar_rot := -sin(beat) * (0.20 if walk else 0.07)
	var al_shift := Vector2.ZERO
	var ar_shift := Vector2.ZERO
	if ready:
		var vib := sin(t * 26.0) * 0.05
		al_rot = 1.62 + vib
		ar_rot = -1.62 - vib
		al_shift = Vector2(4.0, -4.0)
		ar_shift = Vector2(-4.0, -4.0)
	elif strike:
		al_rot = -0.08
		ar_rot = -0.45
		al_shift = Vector2(2.0, 3.0)
		ar_shift = Vector2(7.0, -3.0)

	var head_rot := -0.05 if ready else (0.06 if strike else 0.03 * sin(beat + 0.7))
	var head_shift := Vector2(0.0, -3.0 if ready else (3.0 if strike else sin(beat + 0.7) * 1.5))

	_part(c, hd, "boss_body", body_xf, ink)
	_part(c, hd, "boss_arm_l", _pivot(body_xf, piv["arm_l"], al_rot, Vector2.ONE, al_shift), ink)
	_part(c, hd, "boss_arm_r", _pivot(body_xf, piv["arm_r"], ar_rot, Vector2.ONE, ar_shift), ink)
	_part(c, hd, "boss_head", _pivot(body_xf, piv["head"], head_rot, Vector2.ONE, head_shift), ink)

	# Exposed ice-cyan reactor tell on windup; blazing white-gold beam burst on strike!
	if ready:
		var pulse_sc := Vector2.ONE * (1.02 + 0.07 * sin(t * 18.0))
		var core_xf := body_xf * Transform2D(0.0, pulse_sc, 0.0, core)
		_part(c, hd, "boss_core_open", core_xf, ink)
		c.draw_set_transform_matrix(hd * body_xf)
		var radius := 28.0 - float(posmod(floori(t * 15.0), 4)) * 3.5
		for i in 6:
			var ring := core + Vector2(radius, 0.0).rotated(t * 3.0 + float(i) * TAU / 6.0)
			c.draw_rect(Rect2(ring.round() - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color("cefff0"))
		_spark(c, core, Color("75d9ff"), 10.0)
		# Shift guardian eyes to crackling ice-cyan during reactor charge
		c.draw_rect(Rect2(-15.0, -120.0, 9.0, 4.0), Color("72ece1"))
		c.draw_rect(Rect2(5.0, -120.0, 9.0, 4.0), Color("72ece1"))
	elif strike:
		c.draw_set_transform_matrix(hd * body_xf)
		_spark(c, core, Color("ffea89"), 16.0)
		c.draw_rect(Rect2(core + Vector2(6.0, -4.0), Vector2(18.0, 8.0)), Color("fffff0"))
		# Eye flare & impact shocklines
		c.draw_line(Vector2(-18.0, -118.0), Vector2(22.0, -118.0), Color("ffc645"), 3.0)
		_spark(c, Vector2(14.0, -118.0), Color("fff0cb"), 6.0)
