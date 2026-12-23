extends Control
## Ornate Steampunk Brass Animated Day/Night Celestial Dial & Time-Control Astrolabe (v2.3 Art Redesign).
## Composites the 3 hand-painted pixel-art layers (dial_sky_wheel.png rotating 360 deg clipped cleanly
## inside the semicircular brass arch, dial_bezel.png filigree frame with sunburst/crescent corner
## emblems & bottom medallions, and dial_needle.png pivoting brass indicator) with interactive
## glowing Pause / > / >> controls and crisp engraved clock readout.
signal pause_toggled(paused: bool)
signal speed_changed(rate: int)
signal menu_requested

const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const PlanetSky = preload("res://game/core/planet_sky.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")

const BEZEL_TEX: Texture2D = preload("res://game/art/ui/dial_bezel.png")
const SKY_WHEEL_TEX: Texture2D = preload("res://game/art/ui/dial_sky_wheel.png")
const NEEDLE_TEX: Texture2D = preload("res://game/art/ui/dial_needle.png")

# Exact pixel metrics from dial_meta.json scaled cleanly to HUD space (0.78x -> 250x145px at 1440x810)
const SCALE := 0.78
const DIAL_W := 320.0 * SCALE
const DIAL_H := 186.0 * SCALE
const PIVOT := Vector2(160.0 * SCALE, 132.0 * SCALE)
const ARCH_R := 91.0 * SCALE
const BTN_R := 18.0

var mode := "camp" # "camp", "dinner", or "dive"
var show_speed := true
var sim_paused := false
var time_speed := 1
var clock_minutes := 480.0
var is_evening := false
var anim_t := 0.0

var _btn_pause: Button
var _btn_1x: Button
var _btn_2x: Button


func setup(dial_mode: String = "camp", allow_speed: bool = true, paused: bool = false, speed: int = 1) -> void:
	mode = dial_mode
	show_speed = allow_speed
	sim_paused = paused
	time_speed = 2 if speed >= 2 else 1


func set_state(paused: bool, speed: int, minutes: float = -1.0, evening: bool = false) -> void:
	sim_paused = paused
	time_speed = 2 if speed >= 2 else 1
	if minutes >= 0.0:
		clock_minutes = clampf(minutes, 0.0, 1439.0)
	is_evening = evening
	queue_redraw()
	for b in [_btn_pause, _btn_1x, _btn_2x]:
		if is_instance_valid(b):
			b.queue_redraw()


func _ready() -> void:
	name = "CelestialDial"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	size = Vector2(DIAL_W, DIAL_H)
	position = Vector2((1440.0 - DIAL_W) * 0.5, -1.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mode != "dinner":
		_sample_sky_minutes()
	_build_buttons()


func _medallion_rect(frac_x: float) -> Rect2:
	var c := Vector2(DIAL_W * frac_x, DIAL_H * 0.858)
	return Rect2(c - Vector2(BTN_R, BTN_R), Vector2(BTN_R * 2.0, BTN_R * 2.0))


func _build_buttons() -> void:
	if show_speed:
		_btn_pause = Ink.key(self, _medallion_rect(0.342), _on_pause_click, "暂停 / 继续时间", _draw_pause_btn)
		_btn_pause.name = "DialPause"
		_btn_1x = Ink.key(self, _medallion_rect(0.500), _on_speed_click.bind(1), "快进  >", _draw_speed_btn.bind(1))
		_btn_1x.name = "DialSpeed1x"
		_btn_2x = Ink.key(self, _medallion_rect(0.658), _on_speed_click.bind(2), "快快进  >>", _draw_speed_btn.bind(2))
		_btn_2x.name = "DialSpeed2x"
	else:
		_btn_pause = Ink.key(self, _medallion_rect(0.500), _on_pause_click, "暂停菜单  Esc", _draw_pause_btn)
		_btn_pause.name = "DialPause"


func _on_pause_click() -> void:
	if not show_speed:
		menu_requested.emit()
		return
	sim_paused = not sim_paused
	pause_toggled.emit(sim_paused)
	queue_redraw()
	for b in [_btn_pause, _btn_1x, _btn_2x]:
		if is_instance_valid(b):
			b.queue_redraw()


func _on_speed_click(rate: int) -> void:
	var target_speed := 2 if rate >= 2 else 1
	var was_paused := sim_paused
	time_speed = target_speed
	sim_paused = false
	speed_changed.emit(target_speed)
	if was_paused:
		pause_toggled.emit(false)
	queue_redraw()
	for b in [_btn_pause, _btn_1x, _btn_2x]:
		if is_instance_valid(b):
			b.queue_redraw()


func _sample_sky_minutes() -> void:
	var sky := PlanetSky.sample(Game.s)
	clock_minutes = float(posmod(floori(float(sky.get("phase", 0.275)) * 1440.0 + 0.000001), 1440))
	is_evening = float(sky.get("night", 0.0)) >= 0.5 or bool(Game.s.get("evening", false))


func _process(dt: float) -> void:
	anim_t += dt
	if mode == "camp":
		_sample_sky_minutes()
	elif mode == "dinner":
		is_evening = true
		var prog := 0.0
		if Game.s.has("dinner") and Game.s.dinner is Dictionary:
			var rep: Dictionary = Game.s.dinner.get("report", {})
			var tot := maxf(1.0, float(rep.get("total", 6)))
			prog = clampf(float(rep.get("served", 0) + rep.get("lost", 0)) / tot, 0.0, 1.0)
		clock_minutes = 1140.0 + prog * 240.0 # 19:00 -> 23:00 starry dinner arc
	else:
		_sample_sky_minutes()
	queue_redraw()


func _draw_pause_btn(b: Button) -> void:
	var c := b.size * 0.5
	var hot := b.is_hovered()
	var active := sim_paused and show_speed
	if not show_speed or active or hot:
		var fill := Color("4a2716f2") if active else (Color("18324ce8") if hot else Color("0d1c2ef2"))
		var rim := Color("ffd478") if active else (Ink.Gold if hot else Color("c9984ccc"))
		b.draw_circle(c, 13.5, fill)
		b.draw_arc(c, 14.0, 0.0, TAU, 28, rim, 2.0 if (active or hot) else 1.4, true)
		if active or hot:
			b.draw_circle(c, 17.5, Color(rim, 0.16))
		var col := Color("ffe9a6") if active else (Ink.Gold if hot else Color("e5c17d"))
		if active:
			var tri := PackedVector2Array([Vector2(c.x - 4.0, c.y - 5.5), Vector2(c.x + 6.0, c.y), Vector2(c.x - 4.0, c.y + 5.5)])
			b.draw_colored_polygon(tri, col)
		else:
			b.draw_rect(Rect2(c.x - 4.8, c.y - 5.5, 3.2, 11.0), col)
			b.draw_rect(Rect2(c.x + 1.6, c.y - 5.5, 3.2, 11.0), col)


func _draw_speed_btn(b: Button, rate: int) -> void:
	var c := b.size * 0.5
	var hot := b.is_hovered()
	var active := (not sim_paused) and time_speed == rate
	# The bezel artwork has "1x / 2x" engraved in these sockets; enamel
	# over them so the player only ever sees the > / >> glyphs.
	b.draw_circle(c, 14.6, Color("1f3343"))
	b.draw_circle(c + Vector2(0, -1.2), 12.4, Color("26404f"))
	b.draw_arc(c, 14.6, 0.0, TAU, 32, Color("0e1a24"), 1.4, true)
	if active or hot:
		var fill := Color("1c425ce8") if active else Color("17314ad8")
		var rim := Ink.Gold if active else Ink.Aqua
		b.draw_circle(c, 13.5, fill)
		b.draw_arc(c, 14.2, 0.0, TAU, 28, rim, 2.1, true)
		b.draw_circle(c, 17.5, Color(rim, 0.17))
	var col := Ink.Gold if active else (Ink.Aqua if hot else Color("e5c17dcc"))
	draw_play_glyph(b, c, rate, col)


## ">" (快进) / ">>" (快快进) glyph. No multiplier numbers anywhere.
static func draw_play_glyph(ci: CanvasItem, c: Vector2, count: int, col: Color, s := 1.0) -> void:
	var w := 7.0 * s
	var h := 6.0 * s
	var gap := 1.0 * s
	var total := w * count + gap * (count - 1)
	var x0 := c.x - total * 0.5
	for i in count:
		var x := x0 + float(i) * (w + gap)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x, c.y - h), Vector2(x + w, c.y), Vector2(x, c.y + h)]), col)


func _draw_sky_disc(rot_rad: float) -> void:
	# Single GPU draw_polygon clipped cleanly to the upper semicircular arch with rotated UVs!
	var steps := 44
	var r := ARCH_R + 1.5
	var uv_scale := 0.435 / r
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var center_uv := Vector2(0.5, 0.5)
	var base_pt := PIVOT + Vector2(0.0, 2.0)
	pts.append(base_pt)
	uvs.append(center_uv)
	cols.append(Color.WHITE)
	for i in range(steps + 1):
		var a := lerpf(-PI, 0.0, float(i) / float(steps))
		var v := Vector2(cos(a), sin(a)) * r
		pts.append(PIVOT + v)
		var vr := v.rotated(-rot_rad)
		uvs.append(center_uv + vr * uv_scale)
		cols.append(Color.WHITE)
	draw_polygon(pts, cols, uvs, SKY_WHEEL_TEX)
	# Subtle arched interior rim shadow so the sky disc feels recessed behind crystal glass
	draw_arc(PIVOT, ARCH_R - 1.5, -PI, 0.0, 44, Color("070c1a66"), 3.2, true)
	# Soft curved glass specular crescent
	draw_arc(PIVOT, ARCH_R - 8.5, -PI * 0.78, -PI * 0.34, 24, Color("fff7e026"), 2.0, true)


func _draw() -> void:
	var h := fposmod(clock_minutes / 60.0, 24.0)
	# 12:00 noon -> 0.0 (Sun at zenith); 06:00 -> -PI/2 (Sun rising left); 00:00 -> PI (Moon at zenith)
	var sky_rot := (h - 12.0) * (TAU / 24.0)

	# 1. Clean upper-arch semicircular drop shadow (never protrudes below the flat bottom brass bar!)
	var sh_pts := PackedVector2Array([PIVOT + Vector2(-ARCH_R - 8.0, 6.0)])
	for i in range(33):
		var a := lerpf(-PI, 0.0, float(i) / 32.0)
		sh_pts.append(PIVOT + Vector2(cos(a), sin(a)) * (ARCH_R + 7.0) + Vector2(0.0, 4.0))
	sh_pts.append(PIVOT + Vector2(ARCH_R + 8.0, 6.0))
	draw_colored_polygon(sh_pts, Color("02060f48"))
	draw_rect(Rect2(24.0, 0.0, DIAL_W - 48.0, 12.0), Color("050a1458"))

	# 2. Rotating 360-degree painted pixel sky wheel clipped cleanly to the semicircular arch
	_draw_sky_disc(sky_rot)

	# 3. Animated tapered brass needle tracking active celestial arc (Sun by day, Moon by night)
	var is_day := h >= 6.0 and h < 18.0
	var arc_u := (h - 6.0) / 12.0 if is_day else fposmod(h - 18.0, 24.0) / 12.0
	var needle_ang := lerpf(-1.26, 1.26, clampf(arc_u, 0.0, 1.0))
	if Game.settings.motion:
		needle_ang += sin(anim_t * 2.2) * 0.012
	var nw := 18.0 * SCALE
	var nh := 95.0 * SCALE
	draw_set_transform(PIVOT, needle_ang)
	draw_texture_rect(NEEDLE_TEX, Rect2(-nw * 0.5, -nh * 0.90, nw, nh), false)
	draw_set_transform(Vector2.ZERO, 0.0)

	# 4. Exact hand-painted ornate filigree brass bezel (sunburst + crescent + ticks + medallions)
	draw_texture_rect(BEZEL_TEX, Rect2(Vector2.ZERO, Vector2(DIAL_W, DIAL_H)), false)

	# 5. In Dive mode (show_speed == false), replace the unused left/right speed glyphs with matching brass rivets
	if not show_speed:
		for frac_x in [0.342, 0.658]:
			var mc := Vector2(DIAL_W * frac_x, DIAL_H * 0.858)
			draw_circle(mc, 13.5, Color("182233"))
			draw_arc(mc, 13.5, 0.0, TAU, 24, Color("a97d42cc"), 1.6, true)
			draw_circle(mc, 4.2, Color("5a3b20"))
			draw_circle(mc, 3.0, Color("d49d52"))
			draw_circle(mc + Vector2(-0.9, -0.9), 1.0, Color("fff0bd"))

	# 6. Crisp miniature engraved digital clock pill tucked neatly above the brass hub
	var time_str := SurfaceWorld.time_text(int(clock_minutes))
	var pill_w := 56.0
	var pill_h := 17.0
	var pill_r := Rect2(PIVOT.x - pill_w * 0.5, PIVOT.y - 34.0, pill_w, pill_h)
	var pill_st := UI.box(Color("081322d8"), Color("e2b05ecc") if not sim_paused else Color("ff9f60ee"), 6, 1)
	pill_st.anti_aliasing = true
	draw_style_box(pill_st, pill_r)
	var tcol := Color("ffbe68") if sim_paused else (Ink.Gold if is_evening else Ink.White)
	Ink.text(self, Vector2(pill_r.position.x, pill_r.position.y + 13.0), time_str, 12, tcol, pill_w, UI.CENTER, false)
