extends Control
## The camp owns the surrounding scene. These pages present the warm hand-drawn
## parchment sketchbook workbench across Character, Diner Blueprint, Warehouse,
## Dock, and Voyage Journal.
signal closed
signal navigate(section: String)
signal report_requested(key: String)

const Salvage = preload("res://game/screen/material_source.gd")
const Ink = preload("res://game/ui/breeze.gd")
const L = preload("res://game/ui/ledger.gd")
const Dial = preload("res://game/ui/instruments.gd")
const UI = preload("res://game/ui/ui.gd")
const C = preload("res://game/core/catalog.gd")
const Cave = preload("res://game/world/caverns.gd")
const Cast = preload("res://game/art/cast.gd")
const Robot = preload("res://game/art/robot.gd")
const ChefLive2D = preload("res://game/art/chef_live2d.gd")
const Hulls = preload("res://game/art/hulls.gd")
const Outfit = preload("res://game/core/outfit.gd")
const Districts = preload("res://game/core/districts.gd")
const Gear = preload("res://game/world/arsenal.gd")
const Gems = Gear.Gems
const Freight = preload("res://game/core/freight.gd")
const Research = preload("res://game/core/research.gd")
const Strata = preload("res://game/core/strata.gd")
const Demo = preload("res://game/core/demo.gd")

const TEX_PARCH_PANEL: Texture2D = preload("res://game/art/v23/ui/parchment_panel.png")
const TEX_PARCH_CARD: Texture2D = preload("res://game/art/v23/ui/parchment_card.png")
const TEX_SHIP_CUTAWAY: Texture2D = preload("res://game/art/v23/diner/ship_interior_cutaway.png")
const SOFT_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")
const SPARK_MOTE: Texture2D = preload("res://game/art/v34/splash/primora_spark_mote.png")
const TEX_STORY_BANNERS := [
	preload("res://game/art/v23/ui/story_banner_ch1.png"),
	preload("res://game/art/v23/ui/story_banner_ch2.png"),
	preload("res://game/art/v23/ui/story_banner_ch3.png"),
	preload("res://game/art/v23/ui/story_banner_ch4.png"),
]
const S3_CRYSTAL_BANNER_PATH := "res://game/art/v23/ui/story_banner_s3_crystal.png"
static var _s3_crystal_banner: Texture2D = null


static func _draw_tex_clipped(c: CanvasItem, tex: Texture2D, dest: Rect2, clip: Rect2, mod: Color) -> void:
	var vis := dest.intersection(clip)
	if vis.size.x <= 0.1 or vis.size.y <= 0.1 or dest.size.x <= 0.1 or dest.size.y <= 0.1:
		return
	var tsz := tex.get_size()
	var u0 := (vis.position.x - dest.position.x) / dest.size.x
	var v0 := (vis.position.y - dest.position.y) / dest.size.y
	var uw := vis.size.x / dest.size.x
	var vh := vis.size.y / dest.size.y
	c.draw_texture_rect_region(tex, vis, Rect2(u0 * tsz.x, v0 * tsz.y, uw * tsz.x, vh * tsz.y), mod)


static func _story_banner_tex(idx: int) -> Texture2D:
	if idx == 2:
		if _s3_crystal_banner == null:
			if ResourceLoader.exists(S3_CRYSTAL_BANNER_PATH):
				_s3_crystal_banner = load(S3_CRYSTAL_BANNER_PATH) as Texture2D
			elif FileAccess.file_exists(S3_CRYSTAL_BANNER_PATH):
				var img := Image.load_from_file(ProjectSettings.globalize_path(S3_CRYSTAL_BANNER_PATH))
				if img != null and not img.is_empty():
					_s3_crystal_banner = ImageTexture.create_from_image(img)
		if _s3_crystal_banner != null:
			return _s3_crystal_banner
		return TEX_STORY_BANNERS[1]
	match idx:
		0: return TEX_STORY_BANNERS[0]
		1: return TEX_STORY_BANNERS[1]
		3: return TEX_STORY_BANNERS[2]
		4: return TEX_STORY_BANNERS[3]
		_: return TEX_STORY_BANNERS[0]

# Warm hand-drawn parchment sketchbook palette (ZERO dark-navy boxes!)
const PARCH_LIGHT := Color("f8efd9")
const PARCH_MID := Color("f2e4c6")
const PARCH_DARK := Color("e6d4ae")
const PARCH_DEEP := Color("d7be92")
const SEPIA_RIM := Color("6e4e2d")
const SEPIA_SOFT := Color("9c794e")
const SEPIA_FAINT := Color("b9996d")
const INK_DARK := Color("2b1b0e")
const INK_WALNUT := Color("61482f")
const INK_OCHRE := Color("9a520d")
const INK_TEAL := Color("16695e")
const INK_CRIMSON := Color("b42c22")
const CREAM_TEXT := Color("fff8e7")
const GOLD_BTN := Color("e6a93c")
const GOLD_BTN_HOT := Color("f4c15b")
const GOLD_BTN_PRESS := Color("cb8e26")
const GOLD_BTN_RIM := Color("7d4c14")

const NAV := ["角色", "餐厅", "仓库", "船坞", "日志"]
const SYMBOLS := ["cook", "stove", "pack", "repair", "journal"]
const SUBPAGES := ["quest", "log"]
const EDGE := 68
const RIGHT := 973
const WIDTH := 400


static func _parch_box(bg: Color, rim: Color, radius := 8, width := 1, bottom_edge := 0) -> StyleBoxFlat:
	var st := UI.box(bg, rim, radius, width, bottom_edge)
	st.shadow_color = Color("4a3118", 0.22)
	return st


static func _draw_dashed_line(c: CanvasItem, a: Vector2, b: Vector2, col: Color, width := 1.6, dash := 7.0, gap := 4.5) -> void:
	var diff := b - a
	var total := diff.length()
	if total <= 0.5:
		return
	var dir := diff / total
	var d := 0.0
	while d < total:
		var seg_end := minf(d + dash, total)
		c.draw_line(a + dir * d, a + dir * seg_end, col, width, true)
		d += dash + gap


static func _draw_dashed_rect(c: CanvasItem, r: Rect2, col: Color, width := 1.6, dash := 7.0, gap := 4.5) -> void:
	var tl := r.position
	var tr := Vector2(r.end.x, r.position.y)
	var br := r.end
	var bl := Vector2(r.position.x, r.end.y)
	_draw_dashed_line(c, tl, tr, col, width, dash, gap)
	_draw_dashed_line(c, tr, br, col, width, dash, gap)
	_draw_dashed_line(c, br, bl, col, width, dash, gap)
	_draw_dashed_line(c, bl, tl, col, width, dash, gap)


static func _parch_pill(c: CanvasItem, r: Rect2, caption: String, tint_col: Color, fs := 13, fill_mix := 0.14) -> void:
	var bg := PARCH_LIGHT.lerp(tint_col, fill_mix)
	var st := _parch_box(bg, Color(tint_col, 0.72), int(minf(r.size.y * 0.45, 10.0)), 1)
	c.draw_style_box(st, r)
	Ink.text(c, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + float(fs) * 0.34), caption, fs, tint_col, r.size.x, UI.CENTER, false)


class ChefStage extends Control:
	var _time := 0.0
	var _wave_t := 0.0

	func trigger_wave() -> void:
		_wave_t = 1.8

	func _process(delta: float) -> void:
		if not Game.settings.motion:
			return
		_time += delta
		if _wave_t > 0.0:
			_wave_t = maxf(0.0, _wave_t - delta)
		queue_redraw()

	func _draw() -> void:
		var cx := size.x * 0.5
		var floor_y := size.y - 36.0
		# Warm parchment hand-sketched sepia elliptical shadow rings
		draw_set_transform(Vector2(cx, floor_y + 5.0), 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, 134.0, Color("c4a678", 0.28), true, -1, true)
		draw_arc(Vector2.ZERO, 130.0, 0.0, TAU, 64, Color("8a653c", 0.58), 2.4, true)
		draw_arc(Vector2.ZERO, 100.0, 0.0, TAU, 52, Color("b48c58", 0.46), 1.6, true)
		draw_circle(Vector2.ZERO, 58.0, Color("5e3e20", 0.24), true, -1, true)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var look := Robot.current_look(self)
		var act := "wave" if _wave_t > 0.0 else "idle"
		var u := clampf(1.0 - _wave_t / 1.8, 0.0, 1.0) if _wave_t > 0.0 else -1.0
		Robot.draw(self, Vector2(cx, floor_y), _time, 1, act, "none", 9.4, 0.0, look, -1.0, u)


class DinerBlueprintCanvas extends Control:
	signal room_clicked(id: String)

	const HULL_RECT := Rect2(34, 152, 820, 377)
	const ZONES := {
		"hangar": Rect2(0.16, 0.06, 0.19, 0.36),
		"stove":  Rect2(0.30, 0.22, 0.24, 0.58),
		"cook":   Rect2(0.55, 0.22, 0.17, 0.58),
		"guard":  Rect2(0.08, 0.42, 0.17, 0.38),
		"seats":  Rect2(0.70, 0.26, 0.24, 0.54),
	}
	const PINS := {
		"hangar": Vector2(0.25, 0.22),
		"stove":  Vector2(0.44, 0.48),
		"cook":   Vector2(0.63, 0.45),
		"guard":  Vector2(0.16, 0.64),
		"seats":  Vector2(0.81, 0.62),
	}
	const LAMPS := [
		Vector2(0.42, 0.34),
		Vector2(0.65, 0.34),
		Vector2(0.76, 0.36),
		Vector2(0.80, 0.36),
	]
	const STEAM_PTS := [
		Vector2(0.42, 0.58),
		Vector2(0.48, 0.58),
	]
	const STARS := [
		Vector2(0.755, 0.42), Vector2(0.795, 0.47), Vector2(0.835, 0.40),
		Vector2(0.875, 0.45), Vector2(0.905, 0.41), Vector2(0.860, 0.52),
		Vector2(0.920, 0.49),
	]

	var chosen := "hangar"
	var levels := {}
	var callout_rects := {}
	var _time := 0.0

	func _process(delta: float) -> void:
		if not Game.settings.motion:
			return
		_time += delta
		queue_redraw()

	func _zone_rect(id: String) -> Rect2:
		var nz: Rect2 = ZONES[id]
		return Rect2(
			HULL_RECT.position.x + nz.position.x * HULL_RECT.size.x,
			HULL_RECT.position.y + nz.position.y * HULL_RECT.size.y,
			nz.size.x * HULL_RECT.size.x,
			nz.size.y * HULL_RECT.size.y
		)

	func _pin_pos(id: String) -> Vector2:
		var np: Vector2 = PINS[id]
		return HULL_RECT.position + Vector2(np.x * HULL_RECT.size.x, np.y * HULL_RECT.size.y)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var p: Vector2 = event.position
			for id in ["hangar", "guard", "stove", "cook", "seats"]:
				if _zone_rect(id).has_point(p):
					Sound.fx("click")
					room_clicked.emit(id)
					accept_event()
					return

	func _draw() -> void:
		# 1. Architectural parchment drafting grid & corner registration marks
		var grid_r := Rect2(16, 14, size.x - 32, size.y - 28)
		var gx := grid_r.position.x + 28.0
		while gx < grid_r.end.x - 8.0:
			draw_line(Vector2(gx, grid_r.position.y + 38.0), Vector2(gx, grid_r.end.y - 8.0), Color(SEPIA_SOFT, 0.11), 1.0)
			gx += 32.0
		var gy := grid_r.position.y + 44.0
		while gy < grid_r.end.y - 8.0:
			draw_line(Vector2(grid_r.position.x + 8.0, gy), Vector2(grid_r.end.x - 8.0, gy), Color(SEPIA_SOFT, 0.11), 1.0)
			gy += 32.0

		# Title header (inset clear of ornate parchment corner filigree leaves)
		Ink.text(self, Vector2(90, 38), "飞船内部餐馆 · 设施改造图", 20, INK_DARK, 360, HORIZONTAL_ALIGNMENT_LEFT, false)
		draw_rect(Rect2(56, 48, size.x - 112, 1.5), Color(SEPIA_SOFT, 0.45))

		# Subtle parchment floor shadow under cutaway hull
		draw_set_transform(Vector2(HULL_RECT.get_center().x, HULL_RECT.end.y - 6.0), 0.0, Vector2(1.0, 0.11))
		draw_circle(Vector2.ZERO, 370.0, Color("6e4e2d", 0.14), true, -1, true)
		draw_set_transform_matrix(Transform2D.IDENTITY)

		# 2. Razor-sharp formal cutaway ship interior art
		draw_texture_rect(TEX_SHIP_CUTAWAY, HULL_RECT, false)

		# 3. Lively subtle interior animations (lantern glow, wok flames & rising steam, stars, radar)
		var stove_lv := int(levels.get("stove", 0))
		var guard_lv := int(levels.get("guard", 0))

		# Twinkling starlight inside the right curved panoramic window
		for si in STARS.size():
			var sp := HULL_RECT.position + Vector2(STARS[si].x * HULL_RECT.size.x, STARS[si].y * HULL_RECT.size.y)
			var tw := 0.35 + 0.65 * (0.5 + 0.5 * sin(_time * (2.1 + float(si) * 0.43) + float(si) * 1.7))
			var arm := 2.4 + 2.2 * tw
			var scol := Color("fff6db", 0.42 + 0.48 * tw)
			draw_line(sp - Vector2(arm, 0), sp + Vector2(arm, 0), scol, 1.2, true)
			draw_line(sp - Vector2(0, arm), sp + Vector2(0, arm), scol, 1.2, true)
			draw_circle(sp, 1.3, Color("ffffff", 0.55 + 0.4 * tw))

		# Warm flickering lantern halos at the 4 hanging lamps
		for li in LAMPS.size():
			var lp := HULL_RECT.position + Vector2(LAMPS[li].x * HULL_RECT.size.x, LAMPS[li].y * HULL_RECT.size.y)
			var flick := 0.88 + 0.12 * sin(_time * 4.3 + float(li) * 2.1) + 0.06 * sin(_time * 9.7 + float(li))
			draw_circle(lp, 26.0 * flick, Color("ffcf6e", 0.14 * flick))
			draw_circle(lp, 14.0 * flick, Color("ffe39c", 0.24 * flick))
			draw_circle(lp, 5.5, Color("fff7dc", 0.45 * flick))

		# Rising translucent steam wisps + burner flame flicker at the 2 woks
		var flame_scale := 0.72 if stove_lv == 0 else (1.0 if stove_lv == 1 else 1.28)
		for wi in STEAM_PTS.size():
			var base := HULL_RECT.position + Vector2(STEAM_PTS[wi].x * HULL_RECT.size.x, STEAM_PTS[wi].y * HULL_RECT.size.y)
			# Burner flame flicker under wok
			var f_pos := base + Vector2(0.0, 14.0)
			var f_flick := 0.85 + 0.22 * sin(_time * 12.0 + float(wi) * 2.7)
			draw_circle(f_pos, 10.5 * flame_scale * f_flick, Color("ff8a2b", 0.26))
			draw_circle(f_pos + Vector2(0.0, -1.0), 5.8 * flame_scale * f_flick, Color("ffd66b", 0.46))
			# 3 rising sinusoidal steam wisps
			for k in 3:
				var phase := fposmod(_time * 0.46 + float(k) * 0.33 + float(wi) * 0.19, 1.0)
				var alpha := sin(phase * PI) * (0.28 if stove_lv == 0 else 0.44)
				var sway := sin(_time * 2.6 + float(k) * 2.1 + float(wi)) * (3.5 + phase * 5.0)
				var wpos := base + Vector2(sway + float(k - 1) * 5.0, -4.0 - phase * 30.0)
				draw_circle(wpos, 3.2 + phase * 4.8, Color("fff8e8", alpha))

		# Security monitor subtle radar scan pulse when guard >= 1
		if guard_lv >= 1:
			var mon := HULL_RECT.position + Vector2(0.160 * HULL_RECT.size.x, 0.612 * HULL_RECT.size.y)
			var scan_r := 4.0 + 7.5 * fposmod(_time * 0.9, 1.0)
			var scan_a := (1.0 - fposmod(_time * 0.9, 1.0)) * 0.55
			draw_circle(mon, 2.2, Color("56e8a4", 0.85))
			draw_arc(mon, scan_r, 0.0, TAU, 20, Color("56e8a4", scan_a), 1.4, true)

		# 4. Un-upgraded Ghost Silhouettes (虚影) & Selected Room Spotlight
		for id: String in ["hangar", "stove", "cook", "guard", "seats"]:
			var lv := int(levels.get(id, 0))
			var zr := _zone_rect(id)
			var is_sel: bool = (id == chosen)
			if lv == 0:
				var pulse := 0.5 + 0.5 * sin(_time * 2.2)
				var veil := Color("f2e4c6", 0.50 + 0.06 * pulse)
				draw_style_box(_box(veil, Color.TRANSPARENT, 8, 0), zr)
				_dashed_rect(zr.grow(-2.0), Color(SEPIA_RIM, 0.72), 1.6, 7.0, 4.5)
				Cast.item(self, zr.get_center() + Vector2(0, -8), id, 3.1, Color("5e4022", 0.42 + 0.10 * pulse))
				var ghost_lbl := "待雇佣" if id in ["cook", "guard"] else "待改造"
				var tag_r := Rect2(zr.get_center().x - 28.0, zr.get_center().y + 14.0, 56.0, 19.0)
				draw_style_box(_box(Color("f8efd9", 0.88), Color(SEPIA_SOFT, 0.7), 5, 1), tag_r)
				Ink.text(self, Vector2(tag_r.position.x, tag_r.position.y + 13.5), ghost_lbl, 11, INK_WALNUT, tag_r.size.x, UI.CENTER, false)
			if is_sel:
				draw_style_box(_box(Color("f4b84a", 0.13), Color("c47514", 0.90), 9, 2), zr.grow(1.5))

		# 5. Crisp Orthogonal Architectural Leader Lines (拉条线) + Brass Rivet Pins
		for id: String in ["hangar", "stove", "cook", "guard", "seats"]:
			if not callout_rects.has(id):
				continue
			var cr: Rect2 = callout_rects[id]
			var pin := _pin_pos(id)
			var is_top := cr.position.y < HULL_RECT.position.y
			var anchor := Vector2(cr.get_center().x, cr.end.y if is_top else cr.position.y)
			var mid_y := (cr.end.y + 13.0) if is_top else (cr.position.y - 16.0)
			var pts := PackedVector2Array([
				anchor,
				Vector2(anchor.x, mid_y),
				Vector2(pin.x, mid_y),
				pin,
			])
			var is_sel: bool = (id == chosen)
			var halo_col := Color("fff8e7", 0.80) if is_sel else Color("f8efd9", 0.68)
			var line_col := Color("b86714") if is_sel else SEPIA_RIM
			draw_polyline(pts, halo_col, 4.6 if is_sel else 3.4, true)
			draw_polyline(pts, line_col, 2.4 if is_sel else 1.6, true)

			# Small anchor rivet on button edge
			draw_circle(anchor, 3.2, line_col)
			# Brass rivet pin on ship cutaway room
			if is_sel:
				var ring_r := 9.5 + 2.5 * sin(_time * 4.0)
				draw_arc(pin, ring_r, 0.0, TAU, 24, Color("d4851c", 0.72), 1.8, true)
			draw_circle(pin, 6.2 if is_sel else 4.8, INK_DARK)
			draw_circle(pin, 4.4 if is_sel else 3.3, Color("f0b442") if is_sel else Color("c79558"))
			draw_circle(pin + Vector2(-1.2, -1.2), 1.3, CREAM_TEXT)

	func _box(bg: Color, rim: Color, radius := 8, width := 1) -> StyleBoxFlat:
		var st := UI.box(bg, rim, radius, width)
		st.shadow_color = Color("4a3118", 0.22)
		return st

	func _dashed_line(a: Vector2, b: Vector2, col: Color, width := 1.6, dash := 7.0, gap := 4.5) -> void:
		var diff := b - a
		var total := diff.length()
		if total <= 0.5:
			return
		var dir := diff / total
		var d := 0.0
		while d < total:
			draw_line(a + dir * d, a + dir * minf(d + dash, total), col, width, true)
			d += dash + gap

	func _dashed_rect(r: Rect2, col: Color, width := 1.6, dash := 7.0, gap := 4.5) -> void:
		var tl := r.position
		var tr := Vector2(r.end.x, r.position.y)
		var br := r.end
		var bl := Vector2(r.position.x, r.end.y)
		_dashed_line(tl, tr, col, width, dash, gap)
		_dashed_line(tr, br, col, width, dash, gap)
		_dashed_line(br, bl, col, width, dash, gap)
		_dashed_line(bl, tl, col, width, dash, gap)


var frame: Control
var page := 0
var pick := ["rope", "hangar", "cap", "", "quest"]
var confirm: Control
var _fuel_modal: Control
var _log_scroll: ScrollContainer
var _log_scroll_tween: Tween
var award := ""
var _camp_hud: Control
var _fx_clock := 1.35
var _story_stack: Control = null


func _ready() -> void:
	size = UI.RECT.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var camp := get_parent()
	if camp and "hud" in camp and camp.hud is Control and camp.hud.visible:
		_camp_hud = camp.hud
		_camp_hud.hide()


func _process(dt: float) -> void:
	if page == 0 and is_instance_valid(_story_stack):
		if Game.settings.motion:
			_fx_clock += dt
			_story_stack.queue_redraw()


func _exit_tree() -> void:
	if is_instance_valid(_camp_hud):
		_camp_hud.show()


func _close_fuel_modal() -> void:
	if is_instance_valid(_fuel_modal):
		remove_child(_fuel_modal)
		_fuel_modal.queue_free()
		_fuel_modal = null


func handle_back() -> bool:
	if is_instance_valid(_fuel_modal):
		_close_fuel_modal()
		return true
	if not is_instance_valid(confirm):
		return false
	remove_child(confirm)
	confirm.queue_free()
	confirm = null
	frame.show()
	return true


func key_pressed(code: Key) -> void:
	if is_instance_valid(_fuel_modal):
		if code == KEY_ESCAPE or code == KEY_ENTER or code == KEY_SPACE:
			_close_fuel_modal()
		return
	if is_instance_valid(confirm):
		return
	if code >= KEY_1 and code <= KEY_5:
		select(code - KEY_1)
	elif code == KEY_LEFT or code == KEY_RIGHT:
		select(posmod(page + (1 if code == KEY_RIGHT else -1), 5))
	elif code == KEY_TAB:
		closed.emit()
	elif code == KEY_C and page == 0:
		_open("chef")
	elif code == KEY_O and page == 0:
		_open("outfit")
	elif code == KEY_Q and page == 0:
		_swap()
	elif code == KEY_X and page == 0:
		_open("chef")
	elif code == KEY_U and Outfit.enabled(Game.s):
		_open("protection")
	elif code == KEY_6 and bool(Game.s.world.get("journey", false)):
		_open("life_support")
	elif code == KEY_T and Research.available(Game.s):
		_open("research")
	elif code == KEY_M and page == 3 and Game.s.world.has("atlas"):
		_open("district")
	elif code == KEY_F and page == 4:
		_freight()
	elif code in [KEY_PAGEUP, KEY_PAGEDOWN, KEY_UP, KEY_DOWN] and page == 4 and pick[4] == "log":
		var step := 384 if code in [KEY_PAGEUP, KEY_PAGEDOWN] else 64
		_scroll_logs(-step if code in [KEY_PAGEUP, KEY_UP] else step)
	elif code in [KEY_UP, KEY_DOWN]:
		var items: Array = [[], C.SHOP.keys(), _owned_item_ids(), [], SUBPAGES][page]
		if not items.is_empty():
			var i := items.find(pick[page])
			_pick(items[posmod(i + (1 if code == KEY_DOWN else -1), items.size())])


func open(tab_id: String = "equipment") -> void:
	match tab_id:
		"equipment", "character", "role", "profile": select(0)
		"diner", "shop", "restaurant": select(1)
		"warehouse", "stock", "cargo": select(2)
		"dock", "ship", "repair": select(3)
		"journal", "log", "quest": select(4)
		"protection": _open("protection")
		"life_support", "battle", "combat": _open("life_support")
		_: select(0)


func select(index: int, section: String = "") -> void:
	var direction := signi(index - page)
	var first := not is_instance_valid(frame)
	_close_fuel_modal()
	if is_instance_valid(confirm):
		handle_back()
	page = clampi(index, 0, NAV.size() - 1)
	if not section.is_empty() and section != "market":
		var items: Array = [C.GEAR.keys(), C.SHOP.keys(), _owned_item_ids(), [], SUBPAGES][page]
		if section in items:
			pick[page] = section
	if page == 4:
		Game.s.new_quest = false
	_refresh(Vector2(0, 14) if first else Vector2(direction * 23, 0))


func _open(dest: String) -> void:
	navigate.emit(dest)


func _open_weapon_gems(wid: String = "") -> void:
	var camp := get_parent()
	_open("chef")
	if is_instance_valid(camp) and "overlay" in camp and is_instance_valid(camp.overlay) and "panel" in camp.overlay and is_instance_valid(camp.overlay.panel):
		var eq: Control = camp.overlay.panel
		if eq.has_method("_set_mode"):
			eq._set_mode(1)
		if not wid.is_empty() and eq.has_method("_choose_arm"):
			eq._choose_arm(wid)


func _pick(id: String) -> void:
	var delta := SUBPAGES.find(id) - SUBPAGES.find(pick[page]) if page == 4 else 0
	pick[page] = id
	_refresh(Vector2(signi(delta) * 16, 0))


func _submit(ok: bool) -> void:
	if not ok:
		Game.notice("材料不足或已达上限")
		Sound.fx("deny")
	_refresh()


func _refresh(offset := Vector2.ZERO) -> void:
	_close_fuel_modal()
	_log_scroll = null
	_story_stack = null
	if is_instance_valid(_log_scroll_tween):
		_log_scroll_tween.kill()
		_log_scroll_tween = null
	if is_instance_valid(frame):
		remove_child(frame)
		frame.queue_free()
	frame = UI.layer(self)
	var logs: bool = page == 4 and pick[4] == "log"
	if logs:
		L.shade(frame, 1630, 480, 0.53)
	else:
		L.shade(frame, 945 if page in [2, 3, 4] else 828, 878, 0.14)

	# Warm parchment sketchbook backplates for top bar & tab layouts
	Ink.backplate(frame, Rect2(40, 22, 1360, 86), 0.94, false)
	if page == 0:
		Ink.backplate(frame, Rect2(40, 120, 444, 666), 0.94)
		Ink.backplate(frame, Rect2(498, 120, 432, 666), 0.93)
		Ink.backplate(frame, Rect2(944, 120, 456, 666), 0.94)
	elif page == 1:
		Ink.backplate(frame, Rect2(40, 120, 888, 666), 0.94)
		Ink.backplate(frame, Rect2(944, 120, 456, 666), 0.94)
	elif page == 2:
		Ink.backplate(frame, Rect2(40, 120, 886, 666), 0.94)
		Ink.backplate(frame, Rect2(944, 120, 456, 666), 0.94)
	elif page == 3:
		Ink.backplate(frame, Rect2(40, 120, 560, 666), 0.94)
		Ink.backplate(frame, Rect2(616, 120, 784, 666), 0.94)
	else:
		Ink.backplate(frame, Rect2(40, 118, 1360, 68), 0.94, false)
		if logs:
			Ink.backplate(frame, Rect2(40, 196, 1360, 590), 0.94)
		else:
			Ink.backplate(frame, Rect2(40, 196, 886, 590), 0.94)
			Ink.backplate(frame, Rect2(944, 196, 456, 590), 0.94)

	var has_prot := Outfit.enabled(Game.s)
	var has_battle := bool(Game.s.world.get("journey", false))
	var total_tabs := NAV.size() + int(has_prot) + int(has_battle)
	var step := 172 if total_tabs >= 7 else (176 if total_tabs == 6 else 186)
	var tab_w := 162 if total_tabs >= 7 else (166 if total_tabs == 6 else 174)
	for i in NAV.size():
		var b := L.tab(frame, Rect2(EDGE - 12 + i * step, 31, tab_w, 68), SYMBOLS[i], NAV[i], select.bind(i), "%s    %d" % [NAV[i], i + 1], page == i)
		b.name = "Tab_%d" % i
		b.mark = (i == 4 and Game.s.new_quest) or (i == 3 and Game.can_leave() and page != 3)
	var slot_i := NAV.size()
	if has_prot:
		var pb := L.tab(frame, Rect2(EDGE - 12 + slot_i * step, 31, tab_w, 68), "armor", "防护", _open.bind("protection"), "深井防护    U", false)
		pb.name = "Tab_5"
		slot_i += 1
	if has_battle:
		var bb := L.tab(frame, Rect2(EDGE - 12 + slot_i * step, 31, tab_w, 68), "blade", "战备", _open.bind("life_support"), "长途战备    6", false)
		bb.name = "Tab_6"
	Dial.key(frame, "close", Rect2(1320, 29, 70, 72), closed.emit, "关闭    Esc", "", "plain", 1.35)

	var content := UI.layer(frame)
	content.name = "Content"
	match page:
		0: _character_profile(content)
		1: _upgrades(content)
		2: _warehouse(content)
		3: _dock(content)
		4: _journal(content)
	if offset != Vector2.ZERO:
		L.appear(content, offset)
	if is_instance_valid(confirm):
		frame.hide()


func _attribute_text(id: String, level: int) -> String:
	if id == "rope":
		return "%d 米" % Game.depth_meters(Game.rope_range(level))
	if id == "oxygen":
		return "%d 秒" % int(Game.gear_value("oxygen", level))
	if id == "pack":
		return "%s kg / %d 格" % [L.number(Game.gear_value("weight", level)), int(Game.gear_value("volume", level))]
	if id == "seats":
		return "%d 席" % (level + Game.s.base_seats)
	if id == "drill":
		return "×" + L.number(Game.gear_value("drill", level))
	if id == "stove" and level == 0:
		return "基础"
	if id in C.SHOP:
		if level == 0:
			return "未雇佣" if id in ["guard", "cook"] else "未安装"
		return "%d 级" % level
	var property := "hp" if id == "armor" else id
	var units := {"rope": " 米", "oxygen": " 秒", "armor": " 耐久", "pulse": " 攻击", "blade": " 攻击"}
	var arr: Array = C.ATTRS[property]
	return str(arr[clampi(level - 1, 0, arr.size() - 1)]) + units[id]


func _chef_rank(s: Dictionary) -> String:
	var medals: int = s.get("book", {}).get("earned", {}).size()
	if medals >= 60 or int(s.get("visited", 1)) >= 5:
		return "星海传奇主厨"
	if bool(s.get("story_complete", false)) or int(s.get("repaired", 0)) >= 3:
		return "深渊星港大厨"
	if int(s.get("repaired", 0)) >= 1 or int(s.get("rep", 0)) >= 40:
		return "资深深井主厨"
	return "星港见习主厨"


func _exploration_progress(s: Dictionary) -> int:
	if s.get("world", {}).has("continent"):
		return Strata.overall_pct(s)
	var db: Dictionary = Game.Records.db()
	var total_codex := 0
	for grp in ["monsters", "items", "places", "ruins", "bosses", "jobs"]:
		total_codex += (db.get(grp, []) as Array).size()
	var seen_n: int = s.get("book", {}).get("seen", {}).size()
	var medal_n: int = s.get("book", {}).get("earned", {}).size()
	var max_d := 80.0
	var deepest := clampf(float(s.get("stats", {}).get("deepest", 0)) / max_d, 0.0, 1.0)
	var codex_r := clampf(float(seen_n) / float(maxi(1, total_codex)), 0.0, 1.0)
	var medal_r := clampf(float(medal_n) / 96.0, 0.0, 1.0)
	var area_r := clampf(float(s.get("repaired", 0)) / 3.0, 0.0, 1.0)
	return clampi(roundi((codex_r * 0.35 + medal_r * 0.30 + deepest * 0.20 + area_r * 0.15) * 100.0), 0, 100)


func _story_chapters(s: Dictionary) -> Array:
	var rope_lv := int(s.get("gear", {}).get("rope", 1))
	var bit_lv := Outfit.level(s, "bit")
	var deepest_m := Game.depth_meters(int(s.get("stats", {}).get("deepest", 0)))
	var boss_dead := bool(s.get("boss_dead", false))
	var repaired := int(s.get("repaired", 0))
	var story_done := bool(s.get("story_complete", false)) or str(s.get("mode", "story")) == "endless"

	var groups := [
		{"sid": 1, "num": "S1", "title": "表层荧苔", "banner": 0, "tint": Color.WHITE, "open_depth": 0,
			"qids": ["story_s1_lightroot", "story_s1_survey", "story_rope_lv2"]},
		{"sid": 2, "num": "S2", "title": "暗河潮窟", "banner": 1, "tint": Color.WHITE, "open_depth": 260,
			"qids": ["story_s2_sluice", "story_s2_caverns", "story_rope_lv3"]},
		{"sid": 3, "num": "S3", "title": "毒沼晶窟", "banner": 2, "tint": Color.WHITE, "open_depth": 650,
			"qids": ["story_s3_prism", "story_s3_moth", "story_rope_lv4"]},
		{"sid": 4, "num": "S4", "title": "熔脊古械", "banner": 3, "tint": Color.WHITE, "open_depth": 1150,
			"qids": ["story_s4_magrail", "story_s4_arachnid", "story_s4_sanctum"]},
		{"sid": 5, "num": "S5", "title": "圣殿星海", "banner": 4, "tint": Color.WHITE, "open_depth": 1560,
			"qids": ["story_s5_altars", "story_s5_guardian", "story_s5_banquet"]},
	]
	var out: Array = []
	var prev_done := true
	for g in groups:
		var sid: int = int(g.sid)
		var demo_locked := Demo.is_stratum_locked(sid)
		var pct: int = 0 if demo_locked else clampi(Strata.stratum_pct(s, sid), 0, 100)
		var ratio: float = float(pct) / 100.0
		var qids: Array = g.qids
		var q_done := 0
		if not demo_locked:
			for qid: String in qids:
				var spec: Dictionary = C.STORY_QUESTS.get(qid, {})
				var gear_id := str(spec.get("gear", ""))
				var target_lv := int(spec.get("target_level", 0))
				var done := story_done or Game.story_quest_done(qid) or (target_lv > 0 and gear_id == "rope" and rope_lv >= target_lv) or (target_lv > 0 and gear_id == "bit" and bit_lv >= target_lv)
				if done:
					q_done += 1
		var is_done := (not demo_locked) and pct >= 100
		var is_open := (not demo_locked) and ((sid == 1) or prev_done or story_done or deepest_m >= int(g.open_depth) or pct > 0 or (sid == 5 and (boss_dead or repaired >= 3)))
		out.append({
			"sid": sid,
			"num": str(g.num),
			"title": str(g.title),
			"pct": pct,
			"ratio": ratio,
			"state": "demo_locked" if demo_locked else ("done" if is_done else ("active" if is_open else "locked")),
			"banner": int(g.banner),
			"tint": g.tint,
			"q_done": q_done,
			"q_total": 0 if demo_locked else qids.size(),
		})
		prev_done = is_done
	return out


# ==============================================================================
# TAB 0: 角色 (图3 + 图4)
# ==============================================================================
func _character_profile(host: Control) -> void:
	var s := Game.s
	Gems._ensure()
	var look := clampi(int(s.get("look", 0)), 0, Robot.LOOKS - 1)
	var rank_title := _chef_rank(s)
	var exp_pct := _exploration_progress(s)
	var deepest_m := Game.depth_meters(int(s.get("stats", {}).get("deepest", 0)))
	var chapters := _story_chapters(s)
	var total_q_done := 0
	var total_q_all := 0
	var banner_texs: Array[Texture2D] = []
	for ch in chapters:
		total_q_done += int(ch.q_done)
		total_q_all += int(ch.q_total)
		banner_texs.append(_story_banner_tex(int(ch.banner)))

	# === Column 1 (Left, 444x666): Compact Identity Header + S1-S5 Stratum Progress Banners ===
	var left := UI.layer(host, Rect2(40, 120, 444, 666))
	left.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	left.draw.connect(func():
		# Compact Identity Header ONLY (inset clear of top botanical corner filigree!)
		var p_center := Vector2(62.0, 54.0)
		left.draw_circle(p_center, 27.5, PARCH_LIGHT, true, -1, true)
		left.draw_arc(p_center, 27.5, 0.0, TAU, 40, SEPIA_RIM, 1.8, true)
		ChefLive2D.draw_portrait(left, p_center, 24.5, look, INK_OCHRE, 1.9)
		Ink.text(left, Vector2(98, 60), "主厨机器人", 21, INK_DARK, 136, HORIZONTAL_ALIGNMENT_LEFT, false)
		_parch_pill(left, Rect2(240, 40, 152, 28), rank_title, INK_OCHRE, 13, 0.15)
		left.draw_rect(Rect2(28, 90, 388, 1.5), Color(SEPIA_SOFT, 0.55))

		# Exploration Progress Header + Crisp Sepia Progress Bar
		Ink.text(left, Vector2(34, 118), "探索进度", 17, INK_TEAL, 96, HORIZONTAL_ALIGNMENT_LEFT, false)
		Ink.text(left, Vector2(130, 118), "主线 %d/%d  ·  %dm  ·  %d%%" % [total_q_done, total_q_all, deepest_m, exp_pct], 13, INK_OCHRE, 280, UI.RIGHT, false)
		var bar := Rect2(32, 128, 380, 10)
		left.draw_style_box(_parch_box(PARCH_DARK, SEPIA_RIM, 5, 1), bar)
		if exp_pct > 0:
			var fill_w := maxf(6.0, (bar.size.x - 4.0) * float(exp_pct) / 100.0)
			left.draw_style_box(_parch_box(INK_TEAL, Color.TRANSPARENT, 3, 0), Rect2(bar.position.x + 2.0, bar.position.y + 2.0, fill_w, bar.size.y - 4.0))
	)

	# S1-S5 Stratum Banner Stack — all 5 strata fit cleanly with single unified percentage!
	var ch_scroll := ScrollContainer.new()
	ch_scroll.name = "StoryChaptersScroll"
	ch_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ch_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	ch_scroll.follow_focus = false
	UI.place(left, ch_scroll, Rect2(26, 146, 392, 488), Control.MOUSE_FILTER_PASS)
	_style_log_scrollbar(ch_scroll)

	var card_h := 90.0
	var card_gap := 7.0
	var stack := Control.new()
	stack.name = "StoryChaptersCanvas"
	stack.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	stack.mouse_filter = Control.MOUSE_FILTER_PASS
	stack.custom_minimum_size = Vector2(390.0, float(chapters.size()) * (card_h + card_gap) - card_gap + 4.0)
	ch_scroll.add_child(stack)
	_story_stack = stack
	stack.draw.connect(func():
		var fx_t: float = _fx_clock if Game.settings.motion else 1.35
		for ci in chapters.size():
			var ch: Dictionary = chapters[ci]
			var st_kind: String = ch.state
			var is_done := st_kind == "done"
			var is_active := st_kind == "active"
			var is_demo_locked := st_kind == "demo_locked"
			var is_locked := st_kind == "locked" or is_demo_locked
			var pct: int = clampi(int(ch.get("pct", 0)), 0, 100)
			var ratio: float = float(pct) / 100.0
			var cy := 2.0 + float(ci) * (card_h + card_gap)
			var card_r := Rect2(2.0, cy, 386.0, card_h)
			var rim_col := INK_TEAL if is_done else (INK_OCHRE if is_active else SEPIA_SOFT)
			var card_bg := PARCH_LIGHT if not is_locked else PARCH_MID
			stack.draw_style_box(_parch_box(card_bg, rim_col, 8, 2 if (is_active or is_done) else 1), card_r)

			# Banner Progress Bar: dimmed unlit full artwork + full-brightness lit left region driven by ratio
			var art_r := Rect2(6.0, cy + 4.0, 378.0, 56.0)
			var tex: Texture2D = banner_texs[ci]
			var tsz := tex.get_size()
			var base_tint: Color = ch.tint
			var dim_mod := (Color(0.46, 0.41, 0.35, 0.90) if is_locked else Color(0.54, 0.49, 0.42, 1.0)) * base_tint
			stack.draw_texture_rect(tex, art_r, false, dim_mod)
			stack.draw_rect(art_r, Color("1f150c", 0.38 if not is_locked else 0.46))

			if ratio > 0.0:
				var lit_w := clampf(art_r.size.x * ratio, 0.0, art_r.size.x)
				stack.draw_texture_rect_region(tex, Rect2(art_r.position.x, art_r.position.y, lit_w, art_r.size.y), Rect2(0.0, 0.0, tsz.x * ratio, tsz.y), Color(1.06, 1.04, 1.0, 1.0) * base_tint)
				stack.draw_rect(Rect2(art_r.position.x, art_r.position.y, lit_w, 2.5), Color("fff5d6", 0.24))
				if ratio < 0.995:
					var fx := art_r.position.x + lit_w
					var pulse := 0.5 + 0.5 * sin(fx_t * 3.1 + float(ci) * 1.15)
					# Warm luminous vertical glow strip hugging the progress frontier (strictly clipped to art_r)
					_draw_tex_clipped(stack, SOFT_GLOW, Rect2(fx - 17.0, art_r.position.y - 10.0, 40.0, art_r.size.y + 20.0), art_r, Color("ffc85c", 0.38 + 0.10 * pulse))
					_draw_tex_clipped(stack, SOFT_GLOW, Rect2(fx - 6.5, art_r.position.y - 4.0, 15.0, art_r.size.y + 8.0), art_r, Color("fff3c6", 0.66 + 0.14 * pulse))
					stack.draw_rect(Rect2(maxf(art_r.position.x, fx - 5.5), art_r.position.y, minf(5.5, lit_w), art_r.size.y), Color("ffe084", 0.16 + 0.06 * pulse))
					stack.draw_line(Vector2(fx, art_r.position.y + 1.0), Vector2(fx, art_r.end.y - 1.0), Color("fff4c4", 0.88 + 0.12 * pulse), 1.8, true)
					# 14 deterministic animated sparkle motes scattering rightward into the unlit banner
					var max_scatter := maxf(4.0, art_r.end.x - 6.0 - fx)
					for mi in 14:
						var fmi := float(mi)
						var spd := 0.34 + float((mi * 7 + ci * 3) % 5) * 0.11
						var u := fposmod(fx_t * spd + fmi / 14.0 + float(ci) * 0.21, 1.0)
						var env := sin(u * PI)
						var reach := 12.0 + float((mi * 13 + ci * 5) % 33)
						var drift_x := minf(max_scatter, 1.5 + reach * pow(u, 0.78))
						var mx := clampf(fx + drift_x, art_r.position.x + 5.0, art_r.end.x - 6.0)
						var base_y := art_r.position.y + 6.0 + fposmod(fmi * 17.3 + float(ci) * 11.7, art_r.size.y - 12.0)
						var wave_y := sin(u * TAU * (0.75 + float(mi % 3) * 0.25) + fmi * 2.1 + float(ci)) * (3.0 + u * 4.2)
						var my := clampf(base_y + wave_y, art_r.position.y + 6.0, art_r.end.y - 6.0)
						var mote_sz := (5.0 + float((mi * 5 + ci) % 6) * 1.25) * (0.48 + 0.72 * env)
						var alpha := pow(env, 0.70) * (1.0 - 0.26 * u) * (0.98 if mi % 3 == 0 else 0.86)
						var mcol := Color("ffe38a")
						if mi % 5 == 4 and ratio >= 0.35:
							mcol = Color("8ff2e4")
						elif mi % 3 == 0:
							mcol = Color("fff7d6")
						if mi % 2 == 0:
							var hr := mote_sz * 1.12
							_draw_tex_clipped(stack, SOFT_GLOW, Rect2(mx - hr, my - hr, hr * 2.0, hr * 2.0), art_r, Color(mcol, alpha * 0.56))
						var rot := fx_t * (1.35 if mi % 2 == 0 else -1.15) + fmi * 0.85
						stack.draw_set_transform(Vector2(mx, my), rot, Vector2.ONE)
						stack.draw_texture_rect(SPARK_MOTE, Rect2(-mote_sz * 0.5, -mote_sz * 0.5, mote_sz, mote_sz), false, Color(mcol, alpha))
						stack.draw_set_transform_matrix(Transform2D.IDENTITY)

			for vi in 4:
				var vx := art_r.end.x - 92.0 + float(vi) * 23.0
				var va := lerpf(0.08, 0.54, float(vi) / 3.0)
				stack.draw_rect(Rect2(vx, art_r.position.y, 23.5, art_r.size.y), Color("1a1008", va))

			stack.draw_rect(art_r, Color(SEPIA_RIM, 0.72), false, 1.2)

			# Subtle Stratum Tag in Top-Left corner of banner
			var num_r := Rect2(art_r.position.x + 6.0, art_r.position.y + 6.0, 32.0, 18.0)
			stack.draw_style_box(_parch_box(Color("2b1b0e", 0.78 if not is_locked else 0.50), Color("d6a45c", 0.85), 5, 1), num_r)
			Ink.text(stack, Vector2(num_r.position.x, num_r.position.y + 13.0), str(ch.num), 11, CREAM_TEXT, num_r.size.x, UI.CENTER, false)

			# Single unified rightmost percentage or Full-Game seal overlay on banner
			if is_demo_locked:
				var demo_txt := "正式版开放"
				var demo_pos := Vector2(art_r.end.x - 120.0, art_r.position.y + 35.0).round()
				stack.draw_string_outline(UI.FONT, demo_pos, demo_txt, UI.RIGHT, 112.0, 17, 4, Color("1a0f06f0"))
				stack.draw_string(UI.FONT, demo_pos, demo_txt, UI.RIGHT, 112.0, 17, Color("f6d591"))
			else:
				var pct_txt := "%d%%" % pct
				var pct_pos := Vector2(art_r.end.x - 92.0, art_r.position.y + 37.0).round()
				var pct_col := Color("96f2df") if is_done else (Color("fff7df") if pct > 0 else Color("dfd3bc", 0.88))
				stack.draw_string_outline(UI.FONT, pct_pos, pct_txt, UI.RIGHT, 84.0, 22, 5, Color("1a0f06f0"))
				stack.draw_string(UI.FONT, pct_pos, pct_txt, UI.RIGHT, 84.0, 22, pct_col)
				stack.draw_string(UI.FONT, pct_pos + Vector2(0.8, 0.0), pct_txt, UI.RIGHT, 84.0, 22, pct_col)

			# Clean Bottom Header Ribbon: Stratum Name + Unified Progress Bar + Status Badge
			var rib_r := Rect2(6.0, cy + 61.0, 378.0, 25.0)
			stack.draw_rect(rib_r, PARCH_LIGHT if not is_locked else PARCH_DARK)
			Ink.text(stack, Vector2(12.0, cy + 79.0), str(ch.title), 14, INK_DARK if not is_locked else INK_WALNUT, 106.0, HORIZONTAL_ALIGNMENT_LEFT, false)
			var pbar_r := Rect2(120.0, cy + 70.0, 190.0, 8.0)
			stack.draw_style_box(_parch_box(PARCH_DARK, Color(SEPIA_RIM, 0.75), 4, 1), pbar_r)
			if pct > 0:
				var pfill_w := clampf(maxf(5.0, (pbar_r.size.x - 2.0) * ratio), 0.0, pbar_r.size.x - 2.0)
				var pfill_col := INK_TEAL if is_done else INK_OCHRE
				stack.draw_style_box(_parch_box(pfill_col, Color.TRANSPARENT, 3, 0), Rect2(pbar_r.position.x + 1.0, pbar_r.position.y + 1.0, pfill_w, pbar_r.size.y - 2.0))
				if pct < 100:
					var ptip_x := pbar_r.position.x + 1.0 + pfill_w
					var ptip_y := pbar_r.position.y + pbar_r.size.y * 0.5
					var p_pulse := 0.5 + 0.5 * sin(fx_t * 3.6 + float(ci) * 1.3)
					stack.draw_texture_rect(SOFT_GLOW, Rect2(ptip_x - 8.5, ptip_y - 8.5, 17.0, 17.0), false, Color("ffd46e", 0.56 + 0.16 * p_pulse))
					stack.draw_texture_rect(SOFT_GLOW, Rect2(ptip_x - 3.5, ptip_y - 3.5, 7.0, 7.0), false, Color("fff8dc", 0.88))
					var p_max_dx := maxf(2.0, pbar_r.end.x - 2.0 - ptip_x)
					for pi in 4:
						var fpi := float(pi)
						var pu := fposmod(fx_t * (0.58 + fpi * 0.13) + fpi * 0.25 + float(ci) * 0.31, 1.0)
						var penv := sin(pu * PI)
						var px := ptip_x + minf(p_max_dx, 2.0 + (8.0 + float((pi * 5) % 10)) * pow(pu, 0.82))
						var py := clampf(ptip_y + sin(pu * PI * 1.4 + fpi * 2.2) * (2.6 + pu * 3.2), rib_r.position.y + 3.0, rib_r.end.y - 3.0)
						var psz := (3.6 + float(pi % 2) * 1.2) * (0.5 + 0.65 * penv)
						var pcol := Color("fff7d6") if pi % 2 == 0 else (Color("8ff2e4") if (pi == 3 and ratio >= 0.45) else Color("ffe38a"))
						stack.draw_set_transform(Vector2(px, py), fx_t * 1.6 + fpi, Vector2.ONE)
						stack.draw_texture_rect(SPARK_MOTE, Rect2(-psz * 0.5, -psz * 0.5, psz, psz), false, Color(pcol, penv * 0.92))
						stack.draw_set_transform_matrix(Transform2D.IDENTITY)
			var badge_txt := "正式版" if is_demo_locked else ("已完成" if is_done else ("进行中" if is_active else "未解锁"))
			var badge_col := INK_OCHRE if is_demo_locked else (INK_TEAL if is_done else (INK_OCHRE if is_active else SEPIA_SOFT))
			_parch_pill(stack, Rect2(318.0, cy + 63.5, 62.0, 20.0), badge_txt, badge_col, 11, 0.16)
	)

	# === Column 2 (Center, 432x666): Live Animated Chef Showcase ===
	var center_hdr := UI.layer(host, Rect2(498, 120, 432, 64))
	center_hdr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	center_hdr.draw.connect(func():
		Ink.text(center_hdr, Vector2(56, 38), "主厨形象档案", 22, INK_DARK, 320, UI.CENTER, false)
		center_hdr.draw_rect(Rect2(56, 52, 320, 1.5), Color(SEPIA_SOFT, 0.50))
	)
	var stage := ChefStage.new()
	stage.name = "ChefLiveStage"
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var crisp := ShaderMaterial.new()
	crisp.shader = preload("res://game/art/pixel_crisp.gdshader")
	stage.material = crisp
	UI.place(host, stage, Rect2(498, 180, 432, 404))
	stage.trigger_wave()

	L.link(host, "Outfit", Rect2(546, 614, 336, 58), "cook", "更换造型", _open.bind("outfit"), "前往造型工坊更换机壳、帽子与表情    O", Ink.Gold, 21)

	# === Column 3 (Right, 456x666): Main & Spare Long Horizontal Weapon Bars + Gem Sockets (图3) ===
	var main_w := str(s.weapon)
	var spare_w := Gear.spare(s)
	var right := UI.layer(host, Rect2(944, 120, 456, 666))
	right.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	right.draw.connect(func():
		# Inset clear of ornate parchment top-left / top-right corner filigree leaves
		Ink.text(right, Vector2(84, 40), "主厨武装", 21, INK_DARK, 160, HORIZONTAL_ALIGNMENT_LEFT, false)
		Ink.text(right, Vector2(246, 40), "武器与宝石", 14, INK_WALNUT, 126, UI.RIGHT, false)
		right.draw_rect(Rect2(56, 56, 344, 1.5), Color(SEPIA_SOFT, 0.55))

		# Clean decorative separator above CTA (ZERO web-style hints or crossed-out boxes)
		right.draw_rect(Rect2(28, 396, 400, 1.5), Color(SEPIA_SOFT, 0.45))
	)

	var weapon_slots := [
		{"id": main_w, "tag": "主武", "col": INK_TEAL, "btn_name": "WeaponBar_main"},
		{"id": spare_w, "tag": "副武", "col": INK_OCHRE, "btn_name": "WeaponBar_spare"},
	]
	for wi in weapon_slots.size():
		var info: Dictionary = weapon_slots[wi]
		var wid: String = info.id
		var w_tag: String = info.tag
		var w_col: Color = info.col
		var w_gems: Array = Gems.installed(s, wid)
		var w_max := Gems.max_slots(wid)
		var w_atk := int(round(Game.attr(wid)))
		var w_lv := Gear.level(s, wid)
		var bar_r := Rect2(972.0, 198.0 + float(wi) * 150.0, 400.0, 134.0)
		var bar_tip := "%s（%s  Lv.%d  攻击 %d）\n宝石槽 %d/%d · 点击前往武器与宝石装配" % [Game.item_name(wid), w_tag, w_lv, w_atk, w_gems.size(), w_max]
		var wb := Ink.key(host, bar_r, _open_weapon_gems.bind(wid), bar_tip, func(b: Button):
			var hot: bool = b.is_hovered() and not b.disabled
			var dy := 1.5 if b.button_pressed else (-1.0 if hot else 0.0)
			var card := Rect2(0, dy, b.size.x, b.size.y - 2.0)
			var bg := PARCH_LIGHT if hot else PARCH_MID
			var rim := INK_OCHRE if hot else SEPIA_RIM
			b.draw_style_box(_parch_box(bg, rim, 10, 2 if hot else 1), card)
			b.draw_rect(Rect2(6, 6 + dy, b.size.x - 12, b.size.y - 14), Color(SEPIA_SOFT, 0.28), false, 1.0)

			# LEFT half: Formal Weapon Icon Medallion + Name + Tag + ATK
			var med_c := Vector2(44.0, 66.0 + dy)
			b.draw_circle(med_c, 29.0, PARCH_DARK, true, -1, true)
			b.draw_arc(med_c, 29.0, 0.0, TAU, 36, w_col if hot else SEPIA_RIM, 1.8, true)
			Cast.item(b, med_c, wid, 3.15)

			Ink.text(b, Vector2(82.0, 42.0 + dy), Game.item_name(wid), 17, INK_DARK, 100.0, HORIZONTAL_ALIGNMENT_LEFT, false)
			_parch_pill(b, Rect2(82.0, 54.0 + dy, 46.0, 21.0), w_tag, w_col, 12, 0.16)
			Ink.text(b, Vector2(134.0, 69.0 + dy), "Lv.%d" % w_lv, 13, INK_WALNUT, 48.0, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(b, Vector2(82.0, 104.0 + dy), "攻击 %d" % w_atk, 15, INK_OCHRE, 100.0, HORIZONTAL_ALIGNMENT_LEFT, false)

			# Vertical Sepia Separator
			b.draw_line(Vector2(188.0, 18.0 + dy), Vector2(188.0, b.size.y - 18.0 + dy), Color(SEPIA_SOFT, 0.48), 1.2)

			# RIGHT half: Horizontal Row of Circular Gem Sockets
			Ink.text(b, Vector2(198.0, 31.0 + dy), "宝石槽  %d / %d" % [w_gems.size(), w_max], 13, INK_WALNUT, 130.0, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(b, Vector2(332.0, 31.0 + dy), "装配 ›", 12, INK_OCHRE if hot else INK_WALNUT, 56.0, UI.RIGHT, false)

			var r_sock := 14.5 if w_max >= 5 else 16.5
			var pitch := 36.5 if w_max >= 5 else (42.5 if w_max == 4 else 50.0)
			var total_w := float(w_max - 1) * pitch
			var sx := 198.0 + (190.0 - total_w) * 0.5
			var gy := 68.0 + dy
			for gi in w_max:
				var gc := Vector2(sx + float(gi) * pitch, gy)
				if gi < w_gems.size():
					var gid: String = w_gems[gi]
					b.draw_circle(gc, r_sock, PARCH_LIGHT, true, -1, true)
					b.draw_arc(gc, r_sock, 0.0, TAU, 28, Gems.tint(gid).darkened(0.22), 2.2, true)
					Gems.icon(b, gc, gid, r_sock * 1.48)
				else:
					b.draw_circle(gc, r_sock, PARCH_DARK, true, -1, true)
					b.draw_arc(gc, r_sock - 2.0, PI * 1.05, PI * 1.95, 16, Color("a98c62", 0.45), 1.4, true)
					b.draw_arc(gc, r_sock, 0.0, TAU, 28, SEPIA_SOFT, 1.5, true)
					b.draw_circle(gc, 2.0, Color(SEPIA_SOFT, 0.45))

			var combo_txt := Gems.combo_summary(w_gems) if not w_gems.is_empty() else ""
			if not combo_txt.is_empty():
				Ink.text(b, Vector2(198.0, 112.0 + dy), combo_txt, 12, INK_TEAL, 190.0, HORIZONTAL_ALIGNMENT_LEFT, false)
		)
		wb.name = info.btn_name

	# Prominent Golden CTA Button: Equipment & Gems (clean inset clear of bottom filigree)
	var stats_tip := "耐久 %d    供氧 %d 秒    绳长 %d 米\n载重 %s kg    容积 %d 格    主武 %s" % [
		int(round(Game.attr("hp"))), int(Game.attr("oxygen")), Game.depth_meters(int(Game.attr("rope"))),
		L.number(Game.attr("weight")), int(Game.attr("volume")), Game.item_name(main_w)]
	L.action(host, "Profile", Rect2(972, 588, 400, 70), "drill", "主厨装备与宝石", _open.bind("chef"), "强化核心装备、切换武器与镶嵌宝石    C\n" + stats_tip, true)


# ==============================================================================
# TAB 1: 餐厅 (图5 — Interactive Animated Ship Interior Cutaway Blueprint!)
# ==============================================================================
func _upgrades(host: Control) -> void:
	var s := Game.s
	var levels: Dictionary = s.shop
	var chosen: String = pick[page]
	if not C.SHOP.has(chosen):
		chosen = C.SHOP.keys()[0]
		pick[page] = chosen

	# Local callout button rectangles inside the 888x666 blueprint canvas (zero overlap with hull or filigree!)
	var callouts := {
		"hangar": Rect2(48, 60, 244, 68),
		"stove":  Rect2(322, 60, 244, 68),
		"cook":   Rect2(596, 60, 244, 68),
		"guard":  Rect2(64, 554, 256, 68),
		"seats":  Rect2(568, 554, 256, 68),
	}

	var canvas := DinerBlueprintCanvas.new()
	canvas.name = "DinerBlueprint"
	canvas.chosen = chosen
	canvas.levels = levels.duplicate()
	canvas.callout_rects = callouts
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	canvas.room_clicked.connect(_pick)
	UI.place(host, canvas, Rect2(40, 120, 888, 666), Control.MOUSE_FILTER_PASS)

	# 5 Interactive Callout Buttons connected by architectural leader lines
	for id: String in ["hangar", "stove", "cook", "guard", "seats"]:
		var local_r: Rect2 = callouts[id]
		var world_r := Rect2(Vector2(40, 120) + local_r.position, local_r.size)
		var level := int(levels.get(id, 0))
		var max_lv := (C.SHOP[id][2] as Array).size()
		var cost := Game.upgrade_cost(id)
		var is_max := cost.is_empty()
		var possible := Game.has(cost) and not is_max
		var is_sel: bool = (id == chosen)

		var badge := _attribute_text(id, level)
		var tip := Game.item_name(id) + "    " + badge
		if id == "hangar" and s.get("loaned_hangar", false):
			badge = "随舰 1 级"
			tip += "\n机库随舰提供，换舰后不保留。"
		if is_max:
			badge = "已满级"
			tip += "    已达满级"
		elif possible:
			tip += "\n" + ("材料齐备，再次点击即可升级" if is_sel else "材料齐备，点击查看并升级")
		else:
			tip += "\n还缺  " + Game.cost_text(cost, true)

		var btn := Ink.key(host, world_r, _facility_click.bind(id), tip, func(b: Button):
			var hot: bool = b.is_hovered() and not b.disabled
			var dy := 1.5 if b.button_pressed else (-1.0 if hot else 0.0)
			var card := Rect2(0, dy, b.size.x, b.size.y - 2.0)
			var bg := PARCH_LIGHT if (is_sel or hot) else PARCH_MID
			var rim := Color("b86714") if is_sel else (SEPIA_RIM if hot else SEPIA_SOFT)
			b.draw_style_box(_parch_box(bg, rim, 9, 2 if is_sel else 1), card)
			if is_sel:
				b.draw_rect(Rect2(4, 9 + dy, 3.5, b.size.y - 20.0), Color("b86714"))

			# Left Icon Medallion
			var ic := Vector2(32.0, 33.0 + dy)
			b.draw_circle(ic, 21.0, PARCH_DARK if level == 0 else PARCH_LIGHT, true, -1, true)
			b.draw_arc(ic, 21.0, 0.0, TAU, 28, rim, 1.4, true)
			Cast.item(b, ic, id, 2.75 if (is_sel or hot) else 2.55)

			# Facility Name + Compact Rank Badge
			Ink.text(b, Vector2(62.0, 26.0 + dy), Game.item_name(id), 17, INK_DARK, 90.0, HORIZONTAL_ALIGNMENT_LEFT, false)
			var lv_col := INK_TEAL if is_max else (INK_OCHRE if level > 0 else INK_WALNUT)
			Ink.text(b, Vector2(142.0, 25.5 + dy), badge, 13, lv_col, b.size.x - 154.0, UI.RIGHT, false)

			# Level Progress Pips (ONLY while NOT max level! Hidden once max!)
			if not is_max:
				var pip_w := 32.0
				var pip_h := 9.0
				var pip_gap := 6.0
				for k in max_lv:
					var pr := Rect2(62.0 + float(k) * (pip_w + pip_gap), 42.0 + dy, pip_w, pip_h)
					var filled := k < level
					b.draw_style_box(_parch_box(INK_TEAL if filled else PARCH_DARK, SEPIA_RIM, 3, 1), pr)
				if possible:
					var px := 62.0 + float(max_lv) * (pip_w + pip_gap) + 6.0
					b.draw_circle(Vector2(px + 4.0, 46.5 + dy), 4.0, INK_TEAL)
					Ink.text(b, Vector2(px + 12.0, 51.0 + dy), "可升级", 12, INK_TEAL, b.size.x - px - 20.0, HORIZONTAL_ALIGNMENT_LEFT, false)
				else:
					var px := 62.0 + float(max_lv) * (pip_w + pip_gap) + 6.0
					Ink.text(b, Vector2(px, 51.0 + dy), "%d / %d" % [level, max_lv], 12, INK_WALNUT, b.size.x - px - 12.0, UI.RIGHT, false)
			else:
				# Max level: NO progress pips — clean sealed emblem only!
				_parch_pill(b, Rect2(62.0, 39.0 + dy, 88.0, 20.0), "设施已满级", INK_TEAL, 11, 0.14)
		)
		btn.name = "Facility_" + id

	_upgrade_detail(host, chosen, int(levels[chosen]))


func _facility_click(id: String) -> void:
	if pick[page] == id:
		var cost := Game.upgrade_cost(id)
		if cost.is_empty():
			Game.notice(Game.item_name(id) + "已达满级")
			return
		if Game.has(cost):
			_upgrade(id)
			return
		Game.notice("还缺  " + Game.cost_text(cost, true))
		Sound.fx("deny")
		return
	_pick(id)


func _upgrade_detail(host: Control, chosen: String, level: int) -> void:
	var cost := Game.upgrade_cost(chosen)
	var can := Game.has(cost) and not cost.is_empty()
	var desc: String = C.SHOP[chosen][1][mini(level, 1)]
	var heading := Game.item_name(chosen)
	var rank := "%d 级" % level if level else _attribute_text(chosen, 0)
	if cost.is_empty():
		rank = "已达满级"
	L.display(host, Vector2(RIGHT + 72, 224), chosen)
	L.label(host, heading, RIGHT + 152, 174, 240, 58, 34)
	L.label(host, rank, RIGHT + 154, 228, 228, 40, 21, Ink.Gold)
	var note := L.para(host, desc, Rect2(RIGHT + 6, 294, WIDTH - 12, 74), 21, Ink.Fog)
	UI.tip(note, "升级使用随船仓库中的物资")
	var current := _attribute_text(chosen, level)
	var future := _attribute_text(chosen, level + 1) if not cost.is_empty() else ""
	var fs := 24
	L.label(host, current, RIGHT + 6, 374, 178, 48, fs)
	if not future.is_empty():
		var arrow := UI.layer(host, Rect2(RIGHT + 174, 374, 48, 48))
		arrow.draw.connect(Dial.mark.bind(arrow, "right", Vector2(24, 24), Ink.Fog, 0.88))
		L.label(host, future, RIGHT + 212, 374, WIDTH - 218, 48, fs, Ink.Aqua, UI.RIGHT)
	L.rule(host, RIGHT + 6, 440, WIDTH - 12)
	if not cost.is_empty():
		_costs(host, cost, 470)
	var verb := "升级" if level > 0 else "安装"
	if chosen == "stove":
		verb = "升级"
	if chosen == "seats":
		verb = "增设"
	if chosen in ["cook", "guard"] and level == 0:
		verb = "雇佣"
	if cost.is_empty():
		L.label(host, "改装已完成", RIGHT + 6, 485, WIDTH - 12, 50, 23, Ink.Aqua)
	var hint := "已达满级" if cost.is_empty() else (verb + heading if can else "还缺  " + Game.cost_text(cost, true))
	# Clean single full-width Upgrade button inset clear of bottom filigree (NO Restock / 仓库 button!)
	L.action(host, "Upgrade", Rect2(RIGHT + 14, 672, WIDTH - 28, 68), chosen, verb if not cost.is_empty() else "已满级", _upgrade.bind(chosen), hint, can)


func _costs(host: Control, cost: Dictionary, y: int) -> void:
	for i in cost.size():
		var id: String = cost.keys()[i]
		var have := Game.count(id)
		var tone := Ink.Aqua if have >= cost[id] else Ink.Pink
		var py := y + i * 54
		var icon := UI.icon(host, id, Vector2(RIGHT + 24, py + 23), 2.8)
		if id in C.SALVAGE:
			UI.tip(icon, Salvage.hint(id))
		L.label(host, Game.item_name(id), RIGHT + 60, py, 154, 46, 21, Ink.Fog)
		var quantity := L.label(host, "%d  /  %d" % [have, cost[id]], RIGHT + 186, py, WIDTH - 196, 46, 22, tone, UI.RIGHT)
		UI.tip(quantity, "仓库库存    /    本次需要")


func _upgrade(id: String) -> void:
	_submit(Game.upgrade(id))


func _armory() -> void:
	_open("chef")


func _swap() -> void:
	Game.Arsenal.swap(Game.s)
	Game.notice("已装备" + Game.item_name(Game.s.weapon))
	Game.save_game()
	_refresh()


# ==============================================================================
# TAB 2: 仓库 (图6 + 图7 — Owned-Only 5x4 Grid + Clean Inspection, ZERO Sell UI!)
# ==============================================================================
func _owned_item_ids() -> Array[String]:
	var owned: Array[String] = []
	for id in C.ITEMS.keys():
		if Game.count(id) > 0:
			owned.append(id)
	return owned


func _warehouse(host: Control) -> void:
	var owned_ids := _owned_item_ids()
	var key: String = pick[page]
	if owned_ids.is_empty():
		key = ""
	elif key not in owned_ids:
		key = owned_ids[0]
		pick[page] = key

	# Header + 5x4 Blank Empty Slot Recesses (20-slot grid inset clear of all 4 filigree corners!)
	var grid_bg := UI.layer(host, Rect2(40, 120, 886, 666))
	grid_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	grid_bg.draw.connect(func():
		Ink.text(grid_bg, Vector2(90, 38), "随船仓库", 21, INK_DARK, 240, HORIZONTAL_ALIGNMENT_LEFT, false)
		Ink.text(grid_bg, Vector2(552, 38), "已收纳  %d / 20" % owned_ids.size(), 15, INK_WALNUT, 244, UI.RIGHT, false)
		grid_bg.draw_rect(Rect2(56, 50, 774, 1.5), Color(SEPIA_SOFT, 0.50))

		# Blank recessed parchment slots for all empty positions (owned_ids.size() .. 19)
		for idx in range(owned_ids.size(), 20):
			var col := idx % 5
			var row := idx / 5
			var sr := Rect2(47.0 + float(col) * 160.0, 68.0 + float(row) * 136.0, 152.0, 124.0)
			grid_bg.draw_style_box(_parch_box(Color("e6d4ae", 0.58), Color(SEPIA_SOFT, 0.36), 10, 1), sr)
			grid_bg.draw_rect(sr.grow(-6.0), Color(SEPIA_FAINT, 0.28), false, 1.0)
	)

	# Clickable Owned Item Cards (slots 0 .. owned_ids.size() - 1)
	for i in owned_ids.size():
		var id: String = owned_ids[i]
		var n := Game.count(id)
		var col := i % 5
		var row := i / 5
		var sr := Rect2(87.0 + float(col) * 160.0, 188.0 + float(row) * 136.0, 152.0, 124.0)
		var is_sel := (key == id)
		var item_btn := Ink.key(host, sr, _pick.bind(id), Game.item_tip(id), func(b: Button):
			var hot: bool = b.is_hovered()
			var dy := 1.5 if b.button_pressed else (-2.0 if hot else 0.0)
			var card := Rect2(0, dy, b.size.x, b.size.y - 2.0)
			var bg := PARCH_LIGHT if (is_sel or hot) else PARCH_MID
			var rim := Color("b86714") if is_sel else (SEPIA_RIM if hot else SEPIA_SOFT)
			b.draw_style_box(_parch_box(bg, rim, 10, 2 if is_sel else 1), card)
			b.draw_circle(Vector2(b.size.x * 0.5, 50.0 + dy), 28.0, Color(PARCH_DARK, 0.65), true, -1, true)
			Cast.item(b, Vector2(b.size.x * 0.5, 50.0 + dy), id, 4.3 if (is_sel or hot) else 3.9)
			_parch_pill(b, Rect2(b.size.x - 50.0, 7.0 + dy, 43.0, 21.0), "×%d" % n, INK_OCHRE, 12, 0.16)
			Ink.text(b, Vector2(8.0, b.size.y - 16.0 + dy), Game.item_name(id), 16, INK_DARK if (is_sel or hot) else INK_WALNUT, b.size.x - 16.0, UI.CENTER, false)
			if is_sel:
				b.draw_rect(Rect2(40.0, b.size.y - 6.5 + dy, 72.0, 3.0), Color("b86714"))
		)
		item_btn.name = "Entry_" + id

	# Right Inspection Panel (ZERO sell stepper, ZERO sell button, ZERO consumables bar!)
	if key.is_empty():
		var empty_panel := UI.layer(host, Rect2(944, 120, 456, 666))
		empty_panel.draw.connect(func():
			var c := Vector2(228.0, 260.0)
			empty_panel.draw_circle(c, 52.0, PARCH_DARK, true, -1, true)
			empty_panel.draw_arc(c, 52.0, 0.0, TAU, 40, SEPIA_SOFT, 1.8, true)
			Cast.item(empty_panel, c, "pack", 5.2, Color(SEPIA_RIM, 0.68))
			Ink.text(empty_panel, Vector2(24, 354), "仓库暂无物资", 24, INK_DARK, 408, UI.CENTER, false)
		)
		return

	var item: Array = C.ITEMS[key]
	L.display(host, Vector2(RIGHT + 72, 224), key)
	L.label(host, item[0], RIGHT + 152, 174, 240, 58, 34)
	L.label(host, "库存  ×%d" % Game.count(key), RIGHT + 154, 228, 228, 40, 22, Ink.Gold)
	L.para(host, Game.item_tip(key).replace("。", "。\n").strip_edges(), Rect2(RIGHT + 6, 300, WIDTH - 12, 92), 21)
	L.label(host, "单重  %s kg" % L.number(item[1]), RIGHT + 6, 400, WIDTH - 12, 44, 21, Ink.Aqua)
	L.rule(host, RIGHT + 6, 460, WIDTH - 12)

	if key in ["carapace", "antitoxin"] and Game.s.world.has("continent"):
		L.link(host, "DeepRig", Rect2(RIGHT, 480, WIDTH, 60), "armor", "深井防护", _open.bind("protection"), "升级深层抗压罩与井下防护    U")
		if key == "carapace":
			L.link(host, "Dock", Rect2(RIGHT, 552, WIDTH, 60), "repair", "修理飞船", select.bind(3), "与深层抗压罩共用首领甲核")
	elif key in ["pearls", "cinder"]:
		var spec_card := UI.layer(host, Rect2(RIGHT, 480, WIDTH, 54))
		spec_card.draw.connect(func():
			spec_card.draw_style_box(_parch_box(PARCH_LIGHT, SEPIA_SOFT, 9, 1), Rect2(Vector2.ZERO, spec_card.size))
			Ink.text(spec_card, Vector2(16, 34), "晚餐自动配菜", 17, INK_TEAL, WIDTH - 32, HORIZONTAL_ALIGNMENT_LEFT, false)
		)
	elif key in ["yeast", "core", "servo", "gyro", "igniter"]:
		L.link(host, "Dock", Rect2(RIGHT, 486, WIDTH, 64), "repair", "前往船坞", select.bind(3), "在船坞维修飞船或补充燃料")
	else:
		var is_food := key in ["cap", "meat", "spice", "eel"]
		var usage_title := "晚市料理食材" if is_food else "工坊与舰船材料"
		var info_card := UI.layer(host, Rect2(RIGHT, 482, WIDTH, 54))
		info_card.draw.connect(func():
			info_card.draw_style_box(_parch_box(PARCH_LIGHT, SEPIA_SOFT, 9, 1), Rect2(Vector2.ZERO, info_card.size))
			Ink.text(info_card, Vector2(16, 34), usage_title, 17, INK_OCHRE if not is_food else INK_TEAL, WIDTH - 32, HORIZONTAL_ALIGNMENT_LEFT, false)
		)


func _popup(title: String, width: float, animate: bool, right := 332.0) -> void:
	if is_instance_valid(confirm):
		remove_child(confirm)
		confirm.queue_free()
	frame.hide()
	confirm = UI.layer(self, UI.RECT, true)
	confirm.name = "Choice"
	L.shade(confirm, width, right, 0.12)
	L.link(confirm, "Back", Rect2(EDGE, 32, 228, 69), "", title, handle_back, "返回    Esc", Ink.Fog, 23)
	Dial.key(confirm, "close", Rect2(1320, 29, 70, 72), handle_back, "取消    Esc", "", "plain", 1.35)
	if animate:
		L.appear(confirm, Vector2(-12, 0))


# ==============================================================================
# TAB 3: 船坞 (图10 — 2-Column Layout, Discrete Fuel Cells + '+' Shortage Modal,
#               Unified Bottom Yellow Launch Button)
# ==============================================================================
func _dock_blocker_status(s: Dictionary) -> String:
	if Game.can_leave():
		return "航行条件已全部就绪 · 随时可以起飞"
	if int(s.repaired) < 3:
		return "还有 %d 项船体维修待完成" % (3 - int(s.repaired))
	if str(s.mode) == "story" and not Game.Districts.home_clear(s):
		return "着陆坡古门守卫尚未击败"
	if Game.Districts.needs_route(s):
		return "黑匣子线索：" + Game.Journey.TITLES[Game.Journey.missing(s)]
	if str(s.mode) == "story" and int(s.clues) < 3:
		return "还缺 %d 条古门情报" % (3 - int(s.clues))
	return "还缺 %d 格航行燃料" % maxi(0, Game.minimum_fuel() - int(s.fuel))


func _dock(host: Control) -> void:
	var s := Game.s

	# === Left Column (40..600, 560x666): Ship Repair Jobs + Hangar Shortcut ONLY ===
	var active_bg := UI.layer(host, Rect2(40, 120, 560, 666))
	active_bg.draw.connect(func():
		active_bg.draw_rect(Rect2(28, 90, 504, 1.5), Color(SEPIA_SOFT, 0.50))
		if int(s.repaired) < C.REPAIRS.size():
			var ay := 102.0 + float(int(s.repaired)) * 134.0
			active_bg.draw_style_box(_parch_box(PARCH_LIGHT, Color("b86714"), 10, 1), Rect2(26, ay, 508, 118))
	)

	L.label(host, s.ship_name, 126, 148, 388, 54, 30)

	for i in C.REPAIRS.size():
		var job: Array = Game.repair_job(i)
		var done: bool = i < int(s.repaired)
		var active: bool = i == int(s.repaired)
		var y := 230 + i * 134
		var icon := UI.icon(host, ["armor", "relic", "core"][i], Vector2(96, y + 26), 3.35)
		if not active:
			icon.modulate = Color("a28b6f")
		UI.tip(icon, job[1])
		L.label(host, job[0], 136, y, 178, 46, 22, Ink.White if active else Ink.Fog)
		var missing := Game.cost_text(job[2], true)
		var note: String = job[1].get_slice("\n", 1 if job[1].contains("\n") else 0) if done else Game.cost_text(job[2])
		if active and not missing.is_empty():
			note = "还缺  " + missing
		if s.world.has("continent") and str(s.mode) == "story" and not done:
			note = note.replace(" ×1", "").replace("   ", "  ")
			if active:
				L.label(host, ["供氧 +35s", "钻速 +15%", "启航"][i], 318, y + 2, 118, 42, 17, Ink.Aqua, UI.CENTER)
		var details := L.para(host, note, Rect2(76, y + 48, 486, 54), 17, Ink.Pink if active and not missing.is_empty() else Ink.Fog)
		UI.tip(details, job[1])
		if active:
			L.link(host, "Repair", Rect2(442, y - 4, 124, 54), "repair", "维修", _fix, job[1], Ink.Gold, 21, missing.is_empty())
		else:
			L.label(host, "已修复" if done else "待修复", 436, y, 128, 46, 19, Ink.Aqua if done else Ink.Fog, UI.RIGHT)
		if i + 1 < C.REPAIRS.size():
			L.rule(host, 76, y + 116, 488)

	# Bottom-left shortcuts: Hangar + 舰载工艺 (relocated from 角色)
	if Research.available(s):
		L.link(host, "Hangar", Rect2(76, 678, 236, 64), "ship", "换舰与防护", _open.bind("hangar"), "前往停机坪    V")
		L.link(host, "Research", Rect2(328, 678, 236, 64), "chip", "舰载工艺", _open.bind("research"), "舰载工艺    T", Ink.Aqua)
	else:
		L.link(host, "Hangar", Rect2(96, 678, 250, 64), "ship", "换舰与防护", _open.bind("hangar"), "前往停机坪    V")

	# === Right Column (616..1400, 784x666): Ship Preview, Hull Repairs, Fuel Cells & Launch CTA ===
	var box := Rect2(616, 120, 784, 666)
	var ship_tex: Texture2D = Hulls.V23_SHIPS[Hulls.selected()]
	var ready := Game.can_leave()
	var min_fuel := Game.minimum_fuel()
	var status_line := _dock_blocker_status(s)

	var stage := UI.layer(host, box)
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	stage.draw.connect(func():
		var cx := box.size.x * 0.5
		Ink.text(stage, Vector2(64, 62), s.ship_name, 26, INK_DARK, box.size.x - 128, UI.CENTER, false)
		Ink.text(stage, Vector2(64, 88), "%s  ·  第 %d 站" % [s.planet, int(s.visited)], 15, INK_WALNUT, box.size.x - 128, UI.CENTER, false)

		# Warm Parchment Drafting Pad & Ship Hull Illustration
		stage.draw_set_transform(Vector2(cx, 304.0), 0.0, Vector2(1.0, 0.16))
		stage.draw_circle(Vector2.ZERO, 210.0, Color("c4a678", 0.28), true, -1, true)
		stage.draw_arc(Vector2.ZERO, 206.0, 0.0, TAU, 72, INK_TEAL if ready else INK_OCHRE, 2.6, true)
		stage.draw_arc(Vector2.ZERO, 166.0, 0.0, TAU, 56, Color(SEPIA_SOFT, 0.45), 1.4, true)
		stage.draw_set_transform_matrix(Transform2D.IDENTITY)

		var dst := Rect2(108, 102, box.size.x - 216, 222)
		var sz := ship_tex.get_size()
		var sc := minf(dst.size.x / sz.x, dst.size.y / sz.y)
		var draw_sz := sz * sc
		stage.draw_texture_rect(ship_tex, Rect2(dst.get_center() - draw_sz * 0.5, draw_sz), false)

		stage.draw_rect(Rect2(44, 340, box.size.x - 88, 1.5), Color(SEPIA_SOFT, 0.50))

		# Row 1: 船体修复 X / 3 (3 discrete segmented cells)
		var r1_y := 366.0
		Ink.text(stage, Vector2(48, r1_y + 18), "船体修复", 18, INK_WALNUT, 160, HORIZONTAL_ALIGNMENT_LEFT, false)
		Ink.text(stage, Vector2(540, r1_y + 18), "%d / 3" % int(s.repaired), 18, INK_TEAL if int(s.repaired) >= 3 else INK_OCHRE, 196, UI.RIGHT, false)
		var seg3_gap := 10.0
		var seg3_w := (688.0 - seg3_gap * 2.0) / 3.0
		for k in 3:
			var sr := Rect2(48.0 + float(k) * (seg3_w + seg3_gap), r1_y + 30.0, seg3_w, 20.0)
			var filled := k < int(s.repaired)
			stage.draw_style_box(_parch_box(INK_TEAL if filled else PARCH_DARK, SEPIA_RIM if filled else SEPIA_SOFT, 4, 1), sr)

		# Row 2: 航行燃料 X / max_fuel — DISCRETE FUEL CELLS + '+' Button beside
		var r2_y := 450.0
		Ink.text(stage, Vector2(48, r2_y + 18), "航行燃料", 18, INK_WALNUT, 160, HORIZONTAL_ALIGNMENT_LEFT, false)
		var fuel_ok := int(s.fuel) >= min_fuel
		Ink.text(stage, Vector2(460, r2_y + 18), "%d / %d" % [int(s.fuel), int(s.max_fuel)], 18, INK_TEAL if fuel_ok else INK_OCHRE, 214, UI.RIGHT, false)

		var max_f := maxi(1, int(s.max_fuel))
		var bar_w := 626.0
		var f_gap := 4.0 if max_f <= 16 else 2.5
		var cell_w := (bar_w - f_gap * float(max_f - 1)) / float(max_f)
		var cell_y := r2_y + 30.0
		var cell_h := 28.0
		for fi in max_f:
			var cr := Rect2(48.0 + float(fi) * (cell_w + f_gap), cell_y, cell_w, cell_h)
			var filled := fi < int(s.fuel)
			var f_fill := Color("1f7d6e") if fuel_ok else Color("d68c24")
			stage.draw_style_box(_parch_box(f_fill if filled else PARCH_DARK, SEPIA_RIM if filled else SEPIA_SOFT, 4, 1), cr)
			if filled:
				stage.draw_rect(Rect2(cr.position.x + 2.0, cr.position.y + 2.0, cr.size.x - 4.0, 3.0), Color("fff7dc", 0.35))
	)

	# Tactile '+' Refuel Button directly beside the discrete fuel cells!
	var can_quick_fuel := (
		int(s.fuel) < int(s.max_fuel) and (
			Game.count("yeast") > 0
			or (int(s.repaired) >= 3 and Game.count("core") > 0)
			or (bool(s.get("market", false)) and int(s.get("market_left", 0)) > 0 and int(s.credits) >= 45)
		)
	)
	var fuel_full := int(s.fuel) >= int(s.max_fuel)
	var plus_tip := "油箱已满" if fuel_full else ("点击补充燃料（星酵 +2 / 地心焰 +6 / 黑市 +1）" if can_quick_fuel else "点击查看所需燃料材料与获取途径")
	var plus_btn := Ink.key(host, Rect2(616 + 688, 120 + 470, 48, 48), _buy_fuel_plus, plus_tip, func(b: Button):
		var hot: bool = b.is_hovered()
		var dy := 1.5 if b.button_pressed else (-1.0 if hot else 0.0)
		var card := Rect2(0, dy, b.size.x, b.size.y - 2.0)
		var bg := PARCH_DARK if fuel_full else (GOLD_BTN_HOT if (hot and can_quick_fuel) else (GOLD_BTN if can_quick_fuel else (PARCH_LIGHT if hot else PARCH_MID)))
		var rim := SEPIA_SOFT if fuel_full else (GOLD_BTN_RIM if can_quick_fuel else SEPIA_RIM)
		b.draw_style_box(_parch_box(bg, rim, 9, 2 if (can_quick_fuel or hot) else 1, 0 if fuel_full else (1 if b.button_pressed else 2)), card)
		var gcol := SEPIA_SOFT if fuel_full else INK_DARK
		Ink.text(b, Vector2(0, b.size.y * 0.5 + 10.0 + dy), "+", 30, gcol, b.size.x, UI.CENTER, false)
	)
	plus_btn.name = "BuyFuelPlus"

	# Single Unified Bottom Yellow Launch Button (整备检查中 muted -> 起飞启航 bright golden-ochre!)
	var demo_mode := Demo.is_demo()
	var btn_enabled := true if demo_mode else ready
	var leave_caption := "试玩说明 · 愿望单" if demo_mode else (("起飞启航" if str(s.mode) == "story" else "打开星图") if ready else "整备检查中")
	var leave_tip := "星海多星球航行将于正式版开放 · 点击查看试玩版终章与愿望单" if demo_mode else ("查看转让与航行费用，准备起飞" if ready else status_line)
	var leave_cb: Callable = func(): Game.menu_requested.emit("demo_finale") if demo_mode else _leave()
	var leave_btn := Ink.key(host, Rect2(616 + 152, 120 + 558, 480, 66), leave_cb if btn_enabled else Callable(), leave_tip, func(b: Button):
		var hot: bool = b.is_hovered() and not b.disabled
		var pressed: bool = b.button_pressed and not b.disabled
		var dy := 2.0 if pressed else 0.0
		var r := Rect2(0, 0, b.size.x, b.size.y)
		if btn_enabled:
			var bg := GOLD_BTN_PRESS if pressed else (GOLD_BTN_HOT if hot else GOLD_BTN)
			var rim := Color("9a5f14") if hot else GOLD_BTN_RIM
			b.draw_style_box(_parch_box(bg, rim, 11, 2, 1 if pressed else 3), r)
			if not pressed:
				b.draw_line(Vector2(14, 3), Vector2(b.size.x - 14, 3), Color("fff7d8", 0.55), 1.4)
			Cast.item(b, Vector2(142.0 if demo_mode else 174.0, b.size.y * 0.5 + dy), "ship", 3.15 if hot else 3.0)
			Ink.text(b, Vector2(174.0 if demo_mode else 206.0, b.size.y * 0.5 + 8.5 + dy), leave_caption, 23 if demo_mode else 24, INK_DARK, 270.0 if demo_mode else 220.0, HORIZONTAL_ALIGNMENT_LEFT, false)
		else:
			b.draw_style_box(_parch_box(Color("e6d4ae"), Color("a48559"), 11, 1), Rect2(0, 2, b.size.x, b.size.y - 4))
			Ink.text(b, Vector2(0, b.size.y * 0.5 + 8.0), leave_caption, 22, Color("7b5f3e"), b.size.x, UI.CENTER, false)
	)
	leave_btn.name = "Leave"
	leave_btn.disabled = not btn_enabled
	if not btn_enabled:
		leave_btn.mouse_default_cursor_shape = Control.CURSOR_ARROW


func _buy_fuel_plus() -> void:
	var s := Game.s
	if int(s.fuel) >= int(s.max_fuel):
		Game.notice("油箱已满")
		Sound.fx("deny")
		return
	if Game.make_fuel("yeast"):
		_refresh()
		return
	if int(s.repaired) >= 3 and Game.make_fuel("core"):
		_refresh()
		return
	if bool(s.get("market", false)) and int(s.get("market_left", 0)) > 0 and Game.make_fuel("market"):
		_refresh()
		return
	Sound.fx("deny")
	_open_fuel_shortage_modal()


func _open_fuel_shortage_modal() -> void:
	_close_fuel_modal()
	var s := Game.s
	var root := UI.layer(self, UI.RECT, true)
	root.name = "FuelShortageModal"
	_fuel_modal = root

	# Warm sepia backdrop scrim (clicking outside closes cleanly)
	var backdrop := Ink.key(root, UI.RECT, _close_fuel_modal, "", func(b: Button):
		b.draw_rect(Rect2(Vector2.ZERO, b.size), Color("24160a", 0.54))
	)
	backdrop.mouse_default_cursor_shape = Control.CURSOR_ARROW

	var dlg_r := Rect2(410, 194, 620, 422)
	var dlg := UI.layer(root, dlg_r, true)
	dlg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var panel_sb := UI.nine_slice(TEX_PARCH_PANEL, 52.0)

	var yeast_n := Game.count("yeast")
	var core_n := Game.count("core")
	var rep_done := int(s.repaired) >= 3
	var market_open := bool(s.get("market", false))
	var market_left := int(s.get("market_left", 0))
	var creds := int(s.credits)

	dlg.draw.connect(func():
		dlg.draw_style_box(panel_sb, Rect2(Vector2.ZERO, dlg.size))
		Ink.text(dlg, Vector2(40, 62), "燃料补给材料不足", 25, INK_DARK, dlg.size.x - 80, UI.CENTER, false)
		dlg.draw_rect(Rect2(44, 82, dlg.size.x - 88, 1.5), Color(SEPIA_SOFT, 0.55))

		var rows := [
			{
				"icon": "yeast",
				"title": "星酵  %d / 1" % yeast_n,
				"gain": "+2 格燃料",
				"ok": yeast_n >= 1,
			},
			{
				"icon": "core",
				"title": "地心焰  %d / 1" % core_n,
				"gain": "+6 格燃料",
				"ok": core_n >= 1 and rep_done,
			},
			{
				"icon": "coin",
				"title": "星币  %d / 45" % creds,
				"gain": "+1 格燃料",
				"ok": market_open and market_left > 0 and creds >= 45,
			},
		]
		for ri in rows.size():
			var row: Dictionary = rows[ri]
			var rr := Rect2(44.0, 98.0 + float(ri) * 74.0, dlg.size.x - 88.0, 64.0)
			dlg.draw_style_box(_parch_box(PARCH_LIGHT, SEPIA_SOFT, 9, 1), rr)
			var ic := Vector2(rr.position.x + 34.0, rr.get_center().y)
			dlg.draw_circle(ic, 21.0, PARCH_DARK, true, -1, true)
			dlg.draw_arc(ic, 21.0, 0.0, TAU, 28, SEPIA_RIM, 1.3, true)
			Cast.item(dlg, ic, row.icon, 2.7)

			var title_col := INK_TEAL if bool(row.ok) else INK_CRIMSON
			Ink.text(dlg, Vector2(rr.position.x + 68.0, rr.get_center().y + 6.5), row.title, 19, title_col, 320.0, HORIZONTAL_ALIGNMENT_LEFT, false)
			_parch_pill(dlg, Rect2(rr.end.x - 108.0, rr.get_center().y - 12.0, 94.0, 24.0), row.gain, INK_OCHRE, 12, 0.16)
	)

	var close_btn := Ink.key(dlg, Rect2(200, 338, 220, 52), _close_fuel_modal, "关闭提示    Esc", func(b: Button):
		var hot: bool = b.is_hovered()
		var dy := 1.5 if b.button_pressed else 0.0
		b.draw_style_box(_parch_box(GOLD_BTN_HOT if hot else GOLD_BTN, GOLD_BTN_RIM, 10, 2, 1 if b.button_pressed else 3), Rect2(0, 0, b.size.x, b.size.y))
		Ink.text(b, Vector2(0, b.size.y * 0.5 + 8.0 + dy), "知道了", 21, INK_DARK, b.size.x, UI.CENTER, false)
	)
	close_btn.name = "FuelModalClose"
	L.appear(dlg, Vector2(0, 12))


func _refine(id: String) -> void:
	_submit(Game.make_fuel(id))


func _fix() -> void:
	_submit(Game.repair())


func _leave() -> void:
	if not Game.can_leave():
		return
	_popup("‹    维修船坞", 1126, true)
	var s := Game.s
	L.label(confirm, s.ship_name, EDGE, 135, 399, 52, 23, Ink.Aqua)
	L.label(confirm, "离开%s吗？" % s.planet, EDGE, 191, 695, 80, 40)
	var story: bool = s.mode == "story"
	var terms := "预付 3 格燃料。故事结束后进入无尽航行。" if story else "升空不耗油。前往另一颗行星时结算航费。"
	L.para(confirm, terms, Rect2(EDGE, 280, 543, 86), 23)
	L.rule(confirm, EDGE, 385, 518)
	L.label(confirm, "下次着陆时转让旧店", EDGE, 408, 265, 54, 23, Ink.Fog)
	L.label(confirm, "+%d 星币" % Game.sale_value(), EDGE + 245, 407, 266, 54, 26, Ink.Gold, UI.RIGHT)
	L.label(confirm, "随船保留", EDGE, 467, 224, 52, 23, Ink.Fog)
	L.label(confirm, "装备、库存、星币", EDGE + 133, 467, 378, 52, 23, Ink.White, UI.RIGHT)
	var lost: Array = s.world.get("lost", [])
	if not lost.is_empty():
		L.label(confirm, "还有 %d 个遗失包没有取回。" % lost.size(), EDGE, 552, 572, 42, 21, Ink.Pink)
	L.label(confirm, "未完成的本地委托会取消。", EDGE, 598, 575, 42, 21, Ink.Gold)
	L.link(confirm, "Cancel", Rect2(EDGE, 692, 189, 73), "", "取消", handle_back, "返回船坞    Esc", Ink.White, 23)
	L.action(confirm, "Launch", Rect2(300, 692, 287, 73), "ship", "起飞启航", Game.launch, "确认离开" + s.planet)


func _freight() -> void:
	if is_instance_valid(confirm) or not Freight.accessible(Game.s):
		return
	var board := preload("res://game/screen/freight_board.gd").new()
	frame.hide()
	confirm = board
	board.closed.connect(handle_back)
	board.changed.connect(_refresh)
	UI.place(self, board, UI.RECT, Control.MOUSE_FILTER_STOP)
	L.appear(board, Vector2(0, 12))


# ==============================================================================
# TAB 4: 日志
# ==============================================================================
func _journal(host: Control) -> void:
	var active: String = pick[4]
	if active not in SUBPAGES:
		active = "quest"
		pick[4] = active
	var names := ["委托与情报", "航行记录"]
	var sub_w := [204, 184]
	var sx := 56.0
	for i in SUBPAGES.size():
		var key: String = SUBPAGES[i]
		var button := L.tab(host, Rect2(sx, 124, sub_w[i], 56), ["signal", "journal"][i], names[i], _pick.bind(key), names[i], active == key, 20)
		button.name = "Journal_" + key
		sx += sub_w[i] + 12.0
	if Freight.accessible(Game.s):
		var label := "星港货单"
		if Freight.ready(Game.s):
			label = "货单待签收"
		elif Freight.can_pack(Game):
			label = "货单待封装"
		L.link(host, "Freight", Rect2(sx + 8.0, 124, 206, 56), "ship", label, _freight, "跨星送货与食谱收藏    F", Ink.Gold, 20)
	L.label(host, "星球种子  %08d" % Game.s.seed_id, RIGHT, 126, WIDTH, 52, 19, Ink.Fog, UI.RIGHT)
	match active:
		"quest": _quest(host)
		"log": _logs(host)


func _quest(host: Control) -> void:
	var s := Game.s
	L.label(host, "古门情报", EDGE, 218, 320, 54, 30)
	L.label(host, "%d / %d" % [s.clues, 3], 720, 218, 176, 54, 25, Ink.Aqua, UI.RIGHT)
	for i in 3:
		var y := 296 + 110 * i
		var found: bool = i < s.clues
		var hint: String = Game.clue_text(i + 1) if found else ["今晚服务 3 位食客。", "再开一晚店，打听守卫的弱点。", "安装机库后，服务至少 3 位食客，其中要有星际客人。"][i]
		if not found and s.world.has("continent") and i > 0:
			hint = "招待三人，上桌一份当日鲜味。" if i == 1 else "用当日收获招待三人，其中至少一位是星际客人。"
		L.label(host, "%02d" % [i + 1], EDGE, y + 8, 68, 48, 24, Ink.Gold if found else L.BLUE)
		L.para(host, hint, Rect2(EDGE + 68, y - 2, 740, 78), 21, Ink.White if found else Ink.Fog)
		if i < 2:
			L.rule(host, EDGE + 68, y + 92, 740)
	var place := "当地食客也许知道飞船需要什么。"
	if s.clues > 0:
		place = "横坐标 %+d    古门深度 %d m" % [Cave.vault_column(Game.cave_seed(), s.world.has("continent")), Game.depth_meters(Game.gate_depth())]
	L.label(host, place, EDGE, 656, 780, 48, 21, Ink.Aqua)
	if s.boss_dead:
		L.label(host, "古门守卫已击败", EDGE, 712, 420, 44, 21, Ink.Gold)
	L.label(host, "食客委托", RIGHT, 218, WIDTH, 54, 30)
	if s.quest.is_empty():
		L.display(host, Vector2(RIGHT + WIDTH / 2, 428), "journal")
		L.label(host, "暂无委托", RIGHT, 522, WIDTH, 48, 22, Ink.Fog, UI.CENTER)
		return
	var key: String = s.quest.item
	L.label(host, "委托人  " + s.quest.client, RIGHT, 296, WIDTH, 48, 21, Ink.Fog)
	UI.icon(host, key, Vector2(RIGHT + 36, 426), 5.2)
	L.label(host, "交付 %d 份%s" % [s.quest.qty, Game.item_name(key)], RIGHT + 104, 376, 285, 48, 24)
	L.label(host, "已有 %d 份" % Game.count(key), RIGHT + 105, 430, 288, 40, 20, Ink.Fog)
	L.rule(host, RIGHT, 516, WIDTH)
	L.label(host, "赏金 %d 星币   口碑 +3" % s.quest.reward, RIGHT, 536, WIDTH, 50, 21, Ink.Gold)
	L.action(host, "Deliver", Rect2(1102, 692, 272, 72), key, "交付物资", _deliver, "从仓库交付委托物资", Game.count(key) >= s.quest.qty)


func _deliver() -> void:
	_submit(Game.deliver())


func _scroll_logs(delta: int) -> void:
	if not is_instance_valid(_log_scroll):
		return
	var vbar := _log_scroll.get_v_scroll_bar()
	var max_val := int(maxf(0.0, vbar.max_value - vbar.page)) if vbar else 0
	var target := clampi(_log_scroll.scroll_vertical + delta, 0, max_val)
	if target == _log_scroll.scroll_vertical:
		return
	if is_instance_valid(_log_scroll_tween):
		_log_scroll_tween.kill()
		_log_scroll_tween = null
	if Game.settings.motion and not Game.test_mode:
		_log_scroll_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_log_scroll_tween.tween_property(_log_scroll, "scroll_vertical", target, 0.14)
	else:
		_log_scroll.scroll_vertical = target


func _style_log_scrollbar(scroll: ScrollContainer) -> void:
	var vbar := scroll.get_v_scroll_bar()
	if not is_instance_valid(vbar):
		return
	vbar.custom_minimum_size = Vector2(10, 0)
	vbar.add_theme_stylebox_override("scroll", UI.box(Color("e6d4aecc"), Color("9c794e66"), 5, 1))
	vbar.add_theme_stylebox_override("scroll_focus", StyleBoxEmpty.new())
	vbar.add_theme_stylebox_override("grabber", UI.box(Color("b08a56"), Color("7d5830aa"), 5, 1))
	vbar.add_theme_stylebox_override("grabber_highlight", UI.box(Color("9a520d"), Color("6e4214"), 5, 1))
	vbar.add_theme_stylebox_override("grabber_pressed", UI.box(Color("7d4c14"), Color("4a2a12"), 5, 1))


func _logs(host: Control) -> void:
	var entries: Array = Game.s.log
	if entries.is_empty():
		_log_scroll = null
		L.display(host, Vector2(720, 420), "journal")
		L.label(host, "暂无航行记录", 420, 510, 600, 56, 24, Ink.Fog, UI.CENTER)
		return
	var scroll := ScrollContainer.new()
	scroll.name = "LogScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = false
	UI.place(host, scroll, Rect2(48, 212, 1344, 468), Control.MOUSE_FILTER_PASS)
	_style_log_scrollbar(scroll)
	var list := VBoxContainer.new()
	list.name = "LogList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 0)
	scroll.add_child(list)
	for i in entries.size():
		var event: Dictionary = entries[i]
		var row := Panel.new()
		row.custom_minimum_size = Vector2(0, 64)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		var st := StyleBoxFlat.new()
		st.bg_color = Color("f8efd9a8") if i % 2 == 0 else Color("efe0c09c")
		st.border_width_bottom = 1 if i < entries.size() - 1 else 0
		st.border_color = Color("9c794e55")
		row.add_theme_stylebox_override("panel", st)
		list.add_child(row)
		var tag := L.label(row, "%s  第 %d 天" % [event.planet, event.day], 20, 0, 304, 64, 19, L.BLUE)
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var message := L.label(row, str(event.text), 336, 4, 964, 56, 20)
		message.set_anchors_preset(Control.PRESET_FULL_RECT)
		message.offset_left = 336
		message.offset_right = -24
		message.offset_top = 4
		message.offset_bottom = -4
		message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		message.clip_text = true
		message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		UI.tip(message, str(event.text))
	_log_scroll = scroll
	L.rule(host, EDGE, 688, 1304)
	var s := Game.s
	var summary := "停靠 %d 站    最深 %d 米    招待 %d 位食客" % [s.visited, Game.depth_meters(int(s.stats.get("deepest", 0))), s.stats.get("served", 0)]
	L.label(host, summary, EDGE, 696, 1260, 56, 21, Ink.Fog)


func _trophies(host: Control) -> void:
	var awarded: Dictionary = Game.s.achievements
	var keys := C.REWARDS.keys()
	if not C.REWARDS.has(award):
		award = awarded.keys()[0] if not awarded.is_empty() and awarded.keys()[0] in keys else keys[0]
	L.label(host, "旅程纪念", EDGE, 216, 328, 50, 28)
	for i in keys.size():
		var id: String = keys[i]
		var gift: Array = C.REWARDS[id]
		var earned := awarded.has(id)
		var info := "%s  %s\n%s" % [gift[0], "第 %d 天" % awarded[id] if earned else "未点亮", gift[1]]
		L.token(host, Rect2(68 + 164 * (i % 5), 286 + 152 * (i / 5), 152, 136), gift[2], gift[0], -1, id == award, earned, _view_badge.bind(id), info).name = "Award_" + id
	var selected: Array = C.REWARDS[award]
	L.display(host, Vector2(RIGHT + WIDTH / 2, 318), selected[2])
	L.label(host, selected[0], RIGHT, 410, WIDTH, 52, 28, Ink.Gold, UI.CENTER)
	L.label(host, selected[1], RIGHT, 482, WIDTH, 54, 20, Ink.White, UI.CENTER)
	var status := "第 %d 天获得" % awarded[award] if awarded.has(award) else "未点亮"
	L.label(host, status, RIGHT, 546, WIDTH, 46, 20, Ink.Aqua if awarded.has(award) else L.BLUE, UI.CENTER)
	var progress := "星港勋章  %d / 96" % Game.s.book.earned.size()
	L.link(host, "Medals", Rect2(RIGHT + 46, 690, 348, 66), "achievement", progress, _open.bind("medals"), "收藏与成就    H", Ink.Aqua, 22)


func _view_badge(id: String) -> void:
	award = id
	_refresh()
