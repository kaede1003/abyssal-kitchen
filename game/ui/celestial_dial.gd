extends Control
## Stylized Top-Center Semi-Circular Day/Night Celestial Dial & Time-Control Astrolabe.
## Renders a hanging brass-rimmed semi-circular sky dome with real-time Dawn/Day/Dusk/Night
## gradient, orbiting Sun & Crescent Moon, 24 engraved hour tick marks, live clock readout,
## and integrated tactile Pause / 1x / 2x speed controls.
signal pause_toggled(paused: bool)
signal speed_changed(rate: int)
signal menu_requested

const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const PlanetSky = preload("res://game/core/planet_sky.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")

const DIAL_W := 276.0
const DIAL_H := 118.0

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
	if is_instance_valid(_btn_pause):
		_btn_pause.queue_redraw()
	if is_instance_valid(_btn_1x):
		_btn_1x.queue_redraw()
	if is_instance_valid(_btn_2x):
		_btn_2x.queue_redraw()


func _ready() -> void:
	name = "CelestialDial"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	size = Vector2(DIAL_W, DIAL_H)
	position = Vector2((1440.0 - DIAL_W) * 0.5, 0.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_buttons()


func _build_buttons() -> void:
	var btn_y := 81.0
	if show_speed:
		_btn_pause = Ink.key(self, Rect2(70.0, btn_y, 44.0, 28.0), _on_pause_click, "暂停 / 继续时间", _draw_pause_btn)
		_btn_pause.name = "DialPause"
		_btn_1x = Ink.key(self, Rect2(120.0, btn_y, 42.0, 28.0), _on_speed_click.bind(1), "正常速度 1x", _draw_speed_btn.bind(1))
		_btn_1x.name = "DialSpeed1x"
		_btn_2x = Ink.key(self, Rect2(168.0, btn_y, 42.0, 28.0), _on_speed_click.bind(2), "二倍速快进 2x", _draw_speed_btn.bind(2))
		_btn_2x.name = "DialSpeed2x"
	else:
		_btn_pause = Ink.key(self, Rect2(116.0, btn_y, 44.0, 28.0), _on_pause_click, "暂停菜单  Esc", _draw_pause_btn)
		_btn_pause.name = "DialPause"


func _on_pause_click() -> void:
	if not show_speed:
		menu_requested.emit()
		return
	sim_paused = not sim_paused
	pause_toggled.emit(sim_paused)
	queue_redraw()
	if is_instance_valid(_btn_pause):
		_btn_pause.queue_redraw()


func _on_speed_click(rate: int) -> void:
	time_speed = 2 if rate >= 2 else 1
	if sim_paused:
		sim_paused = false
		pause_toggled.emit(false)
	speed_changed.emit(time_speed)
	queue_redraw()
	for b in [_btn_pause, _btn_1x, _btn_2x]:
		if is_instance_valid(b):
			b.queue_redraw()


func _process(dt: float) -> void:
	anim_t += dt
	if mode == "camp":
		var surf := SurfaceWorld.ensure(Game.s, Game.cave_seed())
		clock_minutes = float(surf.minutes)
		is_evening = bool(Game.s.evening)
	elif mode == "dinner":
		is_evening = true
		var prog := 0.0
		if Game.s.has("dinner") and Game.s.dinner is Dictionary:
			var rep: Dictionary = Game.s.dinner.get("report", {})
			var tot := maxf(1.0, float(rep.get("total", 6)))
			prog = clampf(float(rep.get("served", 0) + rep.get("lost", 0)) / tot, 0.0, 1.0)
		clock_minutes = 1140.0 + prog * 240.0 # 19:00 -> 23:00 starry dinner arc
	else:
		var sky := PlanetSky.sample(Game.s)
		clock_minutes = fposmod(float(sky.get("phase", 0.35)) * 1440.0, 1440.0)
		is_evening = float(sky.get("night", 0.0)) >= 0.5
	queue_redraw()


func _draw_pause_btn(b: Button) -> void:
	var hot := b.is_hovered()
	var active := sim_paused and show_speed
	var bg := Color("4f2c1de8") if active else (Color("1c3a54ee") if hot else Color("0d1c2ee0"))
	var rim := Color("ffbe68") if active else (Ink.Gold if hot else Color("b48c5099"))
	var st := UI.box(bg, rim, 9, 2 if (active or hot) else 1)
	st.anti_aliasing = true
	st.corner_detail = 6
	b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
	var cx := b.size.x * 0.5
	var cy := b.size.y * 0.5
	var col := Color("ffdc8a") if active else (Ink.Gold if hot else Ink.White)
	if active:
		# Play triangle ▶ indicating click to resume
		var tri := PackedVector2Array([Vector2(cx - 4.5, cy - 6.0), Vector2(cx + 6.5, cy), Vector2(cx - 4.5, cy + 6.0)])
		b.draw_colored_polygon(tri, col)
	else:
		# Crisp sculpted pause bars ⏸
		b.draw_rect(Rect2(cx - 5.5, cy - 6.0, 3.5, 12.0), col)
		b.draw_rect(Rect2(cx + 2.0, cy - 6.0, 3.5, 12.0), col)


func _draw_speed_btn(b: Button, rate: int) -> void:
	var hot := b.is_hovered()
	var active := (not sim_paused) and time_speed == rate
	var bg := Color("1f465ee8") if active else (Color("183248e0") if hot else Color("0d1c2ee0"))
	var rim := Ink.Gold if active else (Ink.Aqua if hot else Color("b48c5088"))
	var st := UI.box(bg, rim, 9, 2 if (active or hot) else 1)
	st.anti_aliasing = true
	st.corner_detail = 6
	b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
	Ink.text(b, Vector2(0, 19.5), "%dx" % rate, 15, Ink.Gold if active else (Ink.Aqua if hot else Ink.Fog), b.size.x, UI.CENTER, false)


func _sky_colors(mins: float) -> Array[Color]:
	# Smooth 24-hour planetary celestial gradient: [zenith, mid, horizon]
	var h := mins / 60.0
	if h < 5.5 or h >= 21.0:
		return [Color("091026"), Color("122244"), Color("1c355c")] # Deep starry night
	if h < 8.0:
		var u := (h - 5.5) / 2.5
		return [Color("14234a").lerp(Color("1c5588"), u), Color("4f3c66").lerp(Color("3b89b8"), u), Color("d97a64").lerp(Color("f5be7c"), u)] # Dawn
	if h < 16.5:
		return [Color("1b5285"), Color("3386b8"), Color("78cce2")] # Bright day
	if h < 19.5:
		var u := (h - 16.5) / 3.0
		return [Color("1b5285").lerp(Color("151d42"), u), Color("88506c").lerp(Color("3c2b56"), u), Color("f29a58").lerp(Color("7d3f5e"), u)] # Sunset/Dusk
	var u2 := (h - 19.5) / 1.5
	return [Color("151d42").lerp(Color("091026"), u2), Color("3c2b56").lerp(Color("122244"), u2), Color("7d3f5e").lerp(Color("1c355c"), u2)]


func _semi_fan(center: Vector2, r: float, a0: float, a1: float, steps: int = 36) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(center)
	for i in range(steps + 1):
		var a := lerpf(a0, a1, float(i) / float(steps))
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts


func _draw() -> void:
	var cx := DIAL_W * 0.5
	var cy := 2.0 # Flat top edge flush with top viewport bezel; semi-circle hangs downward!
	var r_outer := 104.0
	var r_sky := 86.0
	var r_inner := 42.0

	# 1. Drop shadow + sculpted outer brass astrolabe semicircle (hanging 0..PI downward!)
	draw_colored_polygon(_semi_fan(Vector2(cx, cy + 4.0), r_outer + 2.0, 0.0, PI, 40), Color("02071288"))
	draw_colored_polygon(_semi_fan(Vector2(cx, cy), r_outer, 0.0, PI, 40), Color("0a1729ee"))

	# Top mounting brass flange bar anchoring the dial to the screen top edge
	draw_rect(Rect2(cx - r_outer - 14.0, 0.0, (r_outer + 14.0) * 2.0, 9.0), Color("112238ee"))
	draw_line(Vector2(cx - r_outer - 14.0, 8.5), Vector2(cx + r_outer + 14.0, 8.5), Color("dfaa5ccc"), 2.0, true)

	# 2. Live Day/Night Semi-Circular Sky Dome (clipped inside r_sky)
	var tick_center := Vector2(cx, cy + 4.0)
	var cols := _sky_colors(clock_minutes)
	draw_colored_polygon(_semi_fan(tick_center, r_sky, 0.0, PI, 40), cols[0])
	draw_colored_polygon(_semi_fan(tick_center, r_sky * 0.78, 0.08, PI - 0.08, 32), cols[1])
	draw_colored_polygon(_semi_fan(tick_center, r_sky * 0.56, 0.16, PI - 0.16, 26), cols[2])

	# Twinkling stars in sky dome during dusk & night
	var h := clock_minutes / 60.0
	var star_alpha := 0.0
	if h >= 18.0 or h < 6.5:
		star_alpha = 0.85 if (h >= 19.5 or h < 5.5) else 0.45
	if star_alpha > 0.01:
		var stars: Array[Vector2] = [
			Vector2(-56, 22), Vector2(-38, 46), Vector2(-14, 58),
			Vector2(18, 54), Vector2(46, 36), Vector2(60, 18), Vector2(-64, 14)
		]
		for i in stars.size():
			var tw := 0.55 + 0.45 * sin(anim_t * 3.2 + float(i) * 1.9)
			var sp: Vector2 = tick_center + stars[i]
			draw_circle(sp, 1.5 if i % 2 == 0 else 1.1, Color(1.0, 0.97, 0.86, star_alpha * tw))

	# 3. Orbiting Sun & Crescent Moon gliding unobstructed between r_inner (42) and r_sky (86) above shelf (y=76)!
	var orbit_r := 57.0
	var sun_u := (h - 6.0) / 12.0 # 0 at 06:00, 0.5 at 12:00, 1.0 at 18:00
	var is_day := h >= 5.5 and h <= 18.5
	if is_day:
		var sun_a := lerpf(PI - 0.16, 0.16, clampf(sun_u, 0.0, 1.0))
		var sun_p := tick_center + Vector2(cos(sun_a), sin(sun_a)) * orbit_r
		draw_circle(sun_p, 15.0, Color("ffcf7426"))
		draw_circle(sun_p, 10.0, Color("ffe08455"))
		for k in 8:
			var ra := anim_t * 0.6 + float(k) * TAU / 8.0
			draw_line(sun_p + Vector2(cos(ra), sin(ra)) * 7.5, sun_p + Vector2(cos(ra), sin(ra)) * 11.2, Color("ffe89ecc"), 1.3, true)
		draw_circle(sun_p, 6.4, Color("ffdc72"))
		draw_circle(sun_p + Vector2(-1.5, -1.5), 2.2, Color("fffbe6"))
	else:
		var night_h := h - 18.0 if h >= 18.0 else h + 6.0
		var moon_u := clampf(night_h / 12.0, 0.0, 1.0)
		var moon_a := lerpf(PI - 0.16, 0.16, moon_u)
		var moon_p := tick_center + Vector2(cos(moon_a), sin(moon_a)) * orbit_r
		draw_circle(moon_p, 14.0, Color("8ae8df22"))
		draw_circle(moon_p, 6.8, Color("d8f7ff"))
		draw_circle(moon_p + Vector2(3.0, -1.6), 5.6, cols[0].lerp(cols[1], 0.4))

	# 4. Engraved Brass Hour Tick Marks (时间刻度) around the entire semicircular bezel!
	for i in range(13):
		var frac := float(i) / 12.0
		var ang := lerpf(PI - 0.06, 0.06, frac)
		var major := (i % 3 == 0)
		var r0 := r_sky - (8.0 if major else 4.5)
		var r1 := r_sky + 1.5
		var tcol := Color("ffd488ee") if major else Color("b48c50aa")
		draw_line(tick_center + Vector2(cos(ang), sin(ang)) * r0, tick_center + Vector2(cos(ang), sin(ang)) * r1, tcol, 1.8 if major else 1.1, true)
	# Subtle golden indicator dot on the bezel rim tracking current day progress
	var prog_u := clampf((clock_minutes - 360.0) / 1080.0, 0.0, 1.0)
	var ind_a := lerpf(PI - 0.08, 0.08, prog_u)
	var ind_p := tick_center + Vector2(cos(ind_a), sin(ind_a)) * (r_sky + 3.5)
	draw_circle(ind_p, 3.6, Color("091524"))
	draw_circle(ind_p, 2.4, Color("ffbe68") if sim_paused else (Ink.Aqua if time_speed >= 2 else Ink.Gold))

	# 5. Inner Semi-Circular Brass Plaque holding crisp clock readout & status pill
	draw_colored_polygon(_semi_fan(tick_center, r_inner, 0.0, PI, 30), Color("0a1829f0"))
	draw_arc(tick_center, r_inner, 0.0, PI, 32, Color("dfaa5cc8"), 1.8, true)
	draw_arc(tick_center, r_sky + 1.0, 0.0, PI, 40, Color("dfaa5ce0"), 2.2, true)
	draw_arc(tick_center, r_outer - 1.0, 0.0, PI, 44, Color("ffbe68ee") if sim_paused else Color("7ab2c4bb"), 2.2, true)

	# Side brass rivets along the bezel
	for side in [-1.0, 1.0]:
		var rp := Vector2(cx + side * (r_outer - 8.0), 16.0)
		draw_circle(rp, 2.5, Color("2e1b10"))
		draw_circle(rp, 1.7, Ink.Brass)

	# Crisp digital clock readout inside the inner brass heart
	var time_str := SurfaceWorld.time_text(int(clock_minutes))
	var time_col := Color("ffbe68") if sim_paused else (Ink.Gold if is_evening else Ink.White)
	Ink.text(self, Vector2(cx - 42.0, 26.0), time_str, 19, time_col, 84.0, UI.CENTER)
	var sub_txt := "已暂停" if (sim_paused and show_speed) else ("2x 快进" if (show_speed and time_speed >= 2) else ("夜色" if is_evening else "白昼"))
	var sub_col := Color("ff9f6e") if (sim_paused and show_speed) else (Ink.Aqua if (show_speed and time_speed >= 2) else Ink.Fog)
	Ink.text(self, Vector2(cx - 40.0, 41.0), sub_txt, 11, sub_col, 80.0, UI.CENTER, false)

	# 6. Lower sculpted brass control shelf housing Pause / 1x / 2x micro-buttons
	var shelf_w := 162.0 if show_speed else 66.0
	var shelf_r := Rect2(cx - shelf_w * 0.5, 76.0, shelf_w, 38.0)
	var shelf_st := UI.box(Color("091627f2"), Color("ffbe68ee") if sim_paused else Color("dfaa5cd0"), 12, 2)
	shelf_st.anti_aliasing = true
	shelf_st.corner_detail = 6
	draw_style_box(shelf_st, shelf_r)
