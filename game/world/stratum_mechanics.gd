extends RefCounted
## Unified Stratum Gameplay Mechanics Facade (S1–S5) for Abyssal Kitchen.
## Coordinates S1 Bioluminescence, S2 Subterranean Tides, S3 Acoustic Prisms,
## S4 Magma Ridge & Mag-Rail, and S5 Sanctum Rift mechanics with zero procedural art shapes.

const S1Biolum = preload("res://game/world/s1_biolum.gd")
const S2Tides = preload("res://game/world/s2_tides.gd")
const S3Acoustics = preload("res://game/world/s3_acoustics.gd")
const S4Magrail = preload("res://game/world/s4_magrail.gd")
const S5Sanctum = preload("res://game/world/s5_sanctum.gd")


class Kit extends RefCounted:
	const FONT: Font = preload("res://game/assets/fonts/NotoSC-Bold.otf")
	const TEX_SOFT_GLOW := "res://game/art/v23/vfx/soft_glow.png"
	const TEX_PROMPT_BG := "res://game/art/v23/ui/btn_idle.png"
	static var _tex_cache: Dictionary = {}

	func tex(path: String) -> Texture2D:
		if _tex_cache.has(path):
			return _tex_cache[path]
		var loaded: Texture2D = null
		if ResourceLoader.exists(path, "Texture2D") and (OS.has_feature("standalone") or FileAccess.file_exists(path + ".import")):
			var res = load(path)
			if res is Texture2D:
				loaded = res
		if loaded == null:
			var abs_path := ProjectSettings.globalize_path(path)
			if FileAccess.file_exists(abs_path):
				var img := Image.load_from_file(abs_path)
				if img != null and not img.is_empty():
					loaded = ImageTexture.create_from_image(img)
		_tex_cache[path] = loaded
		return loaded

	func is_on_screen(screen_pos: Vector2, pad := 64.0) -> bool:
		return Rect2(-pad, -pad, 480.0 + pad * 2.0, 270.0 + pad * 2.0).has_point(screen_pos)

	func is_surveyed(dive, cell: Vector2i) -> bool:
		if dive == null:
			return false
		if dive.has_method("surveyed"):
			return bool(dive.surveyed(cell))
		return true

	func draw_glow(c: CanvasItem, screen_pos: Vector2, radius: float, color: Color, alpha: float) -> void:
		if c == null or radius <= 0.1 or alpha <= 0.005:
			return
		var t := tex(TEX_SOFT_GLOW)
		if t == null:
			return
		c.draw_texture_rect(
			t,
			Rect2(screen_pos - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0)),
			false,
			Color(color.r, color.g, color.b, clampf(alpha, 0.0, 1.0))
		)

	func draw_sprite_grounded(c: CanvasItem, path: String, base_pos: Vector2, height: float,
			tint := Color.WHITE, flip_x := false, scale_xy := Vector2.ONE, rot := 0.0) -> void:
		if c == null or height <= 0.1:
			return
		var t := tex(path)
		if t == null:
			return
		var w := height * float(t.get_width()) / maxf(1.0, float(t.get_height()))
		var sx := -scale_xy.x if flip_x else scale_xy.x
		c.draw_set_transform(base_pos, rot, Vector2(sx, scale_xy.y))
		c.draw_texture_rect(t, Rect2(-w * 0.5, -height, w, height), false, tint)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)

	func draw_sprite_centered(c: CanvasItem, path: String, center_pos: Vector2, height: float,
			tint := Color.WHITE, flip_x := false, scale_xy := Vector2.ONE, rot := 0.0) -> void:
		if c == null or height <= 0.1:
			return
		var t := tex(path)
		if t == null:
			return
		var w := height * float(t.get_width()) / maxf(1.0, float(t.get_height()))
		var sx := -scale_xy.x if flip_x else scale_xy.x
		c.draw_set_transform(center_pos, rot, Vector2(sx, scale_xy.y))
		c.draw_texture_rect(t, Rect2(-w * 0.5, -height * 0.5, w, height), false, tint)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)

	func draw_tiled_strip(c: CanvasItem, path: String, a: Vector2, b: Vector2, thickness: float,
			tint := Color.WHITE, scroll := 0.0, fade_end := false) -> void:
		if c == null or thickness <= 0.1:
			return
		var delta := b - a
		var dist := delta.length()
		if dist < 1.0:
			return
		var t := tex(path)
		if t == null:
			return
		var tw := float(t.get_width())
		var th := float(t.get_height())
		if tw <= 1.0 or th <= 1.0:
			return
		var seg_len := thickness * tw / th
		if seg_len <= 1.0:
			return
		var angle := delta.angle()
		c.draw_set_transform(a, angle, Vector2.ONE)
		var pos := 0.0
		var local_off := fposmod(scroll, seg_len)
		var max_segs := clampi(ceili(dist / seg_len) + 8, 128, 512)
		var guard := 0
		while pos < dist - 0.05 and guard < max_segs:
			guard += 1
			var remain := dist - pos
			var step := minf(remain, seg_len - local_off)
			if step < 0.25:
				local_off = 0.0
				step = minf(remain, seg_len)
			var src_x := (local_off / seg_len) * tw
			var overlap := 1.5 if pos + step < dist - 0.05 else 0.0
			var draw_step := step + overlap
			var src_w := clampf((draw_step / seg_len) * tw, 0.5, maxf(0.5, tw - src_x))
			var seg_tint := tint
			var seg_h := thickness
			if fade_end:
				var u := (pos + step * 0.5) / maxf(1.0, dist)
				if u > 0.70:
					var f := clampf(1.0 - (u - 0.70) / 0.30, 0.0, 1.0)
					seg_tint.a *= f * f
					seg_h *= lerpf(0.28, 1.0, f)
			c.draw_texture_rect_region(
				t,
				Rect2(pos, -seg_h * 0.5, draw_step, seg_h),
				Rect2(src_x, 0.0, src_w, th),
				seg_tint
			)
			pos += step
			local_off = 0.0
		c.draw_set_transform_matrix(Transform2D.IDENTITY)

	func _autoload(node_name: String) -> Node:
		var loop := Engine.get_main_loop()
		if loop is SceneTree and loop.root != null:
			return loop.root.get_node_or_null(NodePath(node_name))
		return null

	func game_state() -> Dictionary:
		var g := _autoload("Game")
		if g != null and "s" in g and g.s is Dictionary:
			return g.s
		return {}

	func fx(id: String) -> void:
		var snd := _autoload("Sound")
		if snd != null and snd.has_method("fx"):
			snd.fx(id)

	func tr_text(text: String) -> String:
		var l10n := _autoload("L10n")
		if l10n != null and l10n.has_method("t"):
			return str(l10n.t(text))
		return text

	func shell_level() -> int:
		var st := game_state()
		var prot: Variant = st.get("protection", {})
		if prot is Dictionary:
			return clampi(int(prot.get("shell", 0)), 0, 3)
		return 0

	func draw_prompt(c: CanvasItem, screen_pos: Vector2, text: String, tint := Color("fff1d5")) -> void:
		if c == null or text.is_empty():
			return
		var shown: String = tr_text(text)
		var px := 16
		var sz := FONT.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		var pad_x := 14.0
		var pad_y := 6.0
		var box_w := sz.x + pad_x * 2.0
		var box_h := sz.y + pad_y * 2.0
		# Render in native 1440x810 space (canceling dive_view's 3x scale) so CJK glyphs stay razor-sharp!
		c.draw_set_transform(screen_pos.round(), 0.0, Vector2(1.0 / 3.0, 1.0 / 3.0))
		var bg := tex(TEX_PROMPT_BG)
		if bg != null:
			c.draw_texture_rect(
				bg,
				Rect2(-box_w * 0.5, -box_h * 0.5, box_w, box_h),
				false,
				Color(0.14, 0.20, 0.30, 0.90)
			)
		var text_pos := Vector2(-sz.x * 0.5, sz.y * 0.32)
		c.draw_string_outline(FONT, text_pos, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color("090e1a", 0.94))
		c.draw_string(FONT, text_pos, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)

	func seeded_rng(cave, salt: int) -> RandomNumberGenerator:
		var rng := RandomNumberGenerator.new()
		var base_seed := int(cave.seed_id) if cave != null else 42
		rng.seed = hash(Vector2i(base_seed, salt))
		return rng

	func _in_vault(cave, cx: int, cy: int) -> bool:
		if cave == null:
			return false
		return absi(cx - int(cave.gate.x)) <= 11 and cy >= int(cave.gate.y) - 2 and cy <= int(cave.vault.y) + 3

	func _is_protected(cave, cx: int, cy: int) -> bool:
		if cave == null:
			return true
		if absi(cx) >= int(cave.half_width) - 1 or cy < 3 or cy >= int(cave.depth) - 2:
			return true
		if _in_vault(cave, cx, cy):
			return true
		var k: String = cave.tile(cx, cy)
		if k == "bedrock" or k == "gate" or k.begins_with("site_"):
			return true
		if cave.sites != null and "pieces" in cave.sites and cave.sites.pieces.has(Vector2i(cx, cy)):
			return true
		return false

	func map_cell(cave, tx: int, ty: int, avoid_vault := false) -> Vector2i:
		if cave == null:
			return Vector2i(tx, ty)
		var hw: int = int(cave.half_width)
		var dep: int = int(cave.depth)
		var mx: int = tx
		if hw < 162:
			mx = roundi(float(tx) * float(maxi(12, hw - 8)) / 160.0)
		mx = clampi(mx, -hw + 6, hw - 6)
		var my: int = ty
		if dep < 390:
			my = roundi(float(ty) * float(maxi(20, dep - 8)) / 392.0)
		my = clampi(my, 4, dep - 6)
		if avoid_vault and _in_vault(cave, mx, my):
			var side := -1 if mx <= int(cave.gate.x) else 1
			mx = clampi(int(cave.gate.x) + side * 14, -hw + 6, hw - 6)
		return Vector2i(mx, my)

	func snap_floor(dive, tx: int, ty: int, search_dy := 8) -> Vector2i:
		var cave = dive.cave
		var best := Vector2i(tx, ty)
		var offsets: Array[int] = [0]
		for d in range(1, search_dy + 1):
			offsets.append(-d)
			offsets.append(d)
		for dy in offsets:
			var y: int = clampi(ty + dy, 4, int(cave.depth) - 6)
			if _is_protected(cave, tx, y) or _is_protected(cave, tx, y + 1):
				continue
			var k: String = cave.tile(tx, y)
			if k in ["air", "water"] and cave.solid(tx, y + 1) and cave.tile(tx, y + 1) != "lava":
				return Vector2i(tx, y)
		return best

	func ensure_pedestal(dive, cx: int, cy: int, half_w := 1, depth_rows := 2) -> void:
		if dive == null or dive.cave == null:
			return
		var cave = dive.cave
		if not cave.protected_pedestals.has(Vector2i(cx, cy)):
			dig_safe(dive, cx, cy)
		for dx in range(-half_w, half_w + 1):
			for dy in range(1, depth_rows + 1):
				cave.set_pedestal(cx + dx, cy + dy)

	func ensure_ceiling(dive, cx: int, cy: int, half_w := 1) -> void:
		if dive == null or dive.cave == null:
			return
		var cave = dive.cave
		if not cave.protected_pedestals.has(Vector2i(cx, cy)):
			dig_safe(dive, cx, cy)
		for dx in range(-half_w, half_w + 1):
			cave.set_pedestal(cx + dx, cy - 1)

	func dig_safe(dive, cx: int, cy: int) -> bool:
		if dive == null or dive.cave == null:
			return false
		var cave = dive.cave
		if _is_protected(cave, cx, cy):
			return false
		if not cave.solid(cx, cy):
			return false
		if float(cave.hardness(cx, cy)) < 0.0:
			return false
		cave.dig(cx, cy)
		return true

	func carve_pocket(dive, cx: int, cy: int, rx := 2, up := 2, down := 0) -> void:
		if dive == null or dive.cave == null or not bool(dive.cave.continental):
			return
		for dy in range(-up, down + 1):
			for dx in range(-rx, rx + 1):
				# Soft rounded top corners on wider pockets for natural cavern silhouettes.
				if rx >= 2 and up >= 2 and dy == -up and absi(dx) == rx:
					continue
				dig_safe(dive, cx + dx, cy + dy)

	func reveal_fog(dive, center: Vector2i, radius_tiles: int) -> void:
		if dive == null or dive.cave == null or not ("seen" in dive):
			return
		var cave = dive.cave
		var w: int = int(cave.width)
		var hw: int = int(cave.half_width)
		var dep: int = int(cave.depth)
		var seen: PackedByteArray = dive.seen
		if seen.size() < w * (dep + 1):
			return
		var r2 := radius_tiles * radius_tiles
		var chart: Image = null
		var atlas: ImageTexture = null
		var vis_arr := PackedByteArray()
		if "sight" in dive and dive.sight != null:
			chart = dive.sight._chart
			atlas = dive.sight._atlas
			vis_arr = dive.sight.visible
		var changed := false
		for dy in range(-radius_tiles, radius_tiles + 1):
			var ty: int = center.y + dy
			if ty < 0 or ty > dep:
				continue
			for dx in range(-radius_tiles, radius_tiles + 1):
				if dx * dx + dy * dy > r2:
					continue
				var tx: int = center.x + dx
				if absi(tx) > hw:
					continue
				var idx: int = ty * w + tx + hw
				if idx >= 0 and idx < seen.size() and seen[idx] == 0:
					seen[idx] = 1
					changed = true
					if chart != null:
						var lit_now: bool = idx < vis_arr.size() and vis_arr[idx] != 0
						chart.set_pixel(tx + hw, ty, Color(1, 1, 0) if lit_now else Color(0, 1, 0))
		if changed:
			if atlas != null and chart != null:
				atlas.update(chart)
			if dive.has_method("_record_strata_seen"):
				dive._record_strata_seen()

	func record_discovery(key: String) -> bool:
		var st := game_state()
		if st.is_empty() or key.is_empty():
			return false
		var disc: Dictionary = st.get_or_add("discoveries", {})
		var is_new := not disc.has(key)
		if is_new:
			disc[key] = int(st.get("seed_id", 42))
		var world: Variant = st.get("world", {})
		if world is Dictionary and world.has("atlas") and world.atlas is Dictionary:
			var traces: Dictionary = world.atlas.get_or_add("traces", {})
			if not traces.has(key):
				traces[key] = int(st.get("day", 1))
		return is_new

	func add_o2(dive, amount: float) -> void:
		if dive == null or amount <= 0.0:
			return
		dive.oxygen = minf(float(dive.air_max), float(dive.oxygen) + amount)

	func damage_mob(dive, m: Dictionary, amount: int, hit_pos: Vector2, stun_sec := 0.0, tag := "") -> bool:
		if dive == null or not ("fauna" in dive) or dive.fauna == null or amount <= 0:
			return false
		if int(m.get("hp", 0)) <= 0:
			return false
		var is_boss := str(m.get("kind", "")) == "boss"
		if is_boss and not m.has("field_boss") and not dive.fauna._inside():
			return false
		if m.has("field_boss") and not bool(m.get("wake", false)):
			return false
		dive.fauna._damage(m, amount, false, true, false, hit_pos)
		if stun_sec > 0.0 and not is_boss and int(m.get("hp", 0)) > 0:
			m["stun"] = maxf(float(m.get("stun", 0.0)), stun_sec)
			m["state"] = "stun"
			m["vel"] = Vector2.ZERO
			m["cool"] = maxf(float(m.get("cool", 0.0)), stun_sec + 0.3)
		if not tag.is_empty() and dive.hud != null:
			dive.hud.float_text(hit_pos + Vector2(0.0, -14.0), tag, Color("ffe28a"))
		return true

	func has_ref(arr: Array, target) -> bool:
		for item in arr:
			if is_same(item, target):
				return true
		return false

	func segment_hits_circle(a: Vector2, b: Vector2, center: Vector2, radius: float) -> bool:
		var closest := Geometry2D.get_closest_point_to_segment(center, a, b)
		return closest.distance_squared_to(center) <= radius * radius


var s1 := S1Biolum.new()
var s2 := S2Tides.new()
var s3 := S3Acoustics.new()
var s4 := S4Magrail.new()
var s5 := S5Sanctum.new()
var _kit := Kit.new()
var _ready := false


func setup(dive) -> void:
	_ready = false
	if dive == null or dive.cave == null:
		return
	s1.setup(dive, _kit)
	s2.setup(dive, _kit)
	s3.setup(dive, _kit)
	s4.setup(dive, _kit)
	s5.setup(dive, _kit)
	_ready = bool(dive.cave.continental)


func tick(dive, dt: float) -> void:
	if not _ready or dive == null or dive.cave == null or dt <= 0.0:
		return
	var y_tiles := float(dive.actor.y) / maxf(1.0, float(dive.TILE))
	# Always tick S2 tidal clock so mid-bosses & HUD stay smoothly synchronized!
	s2.tick(dive, dt, _kit)
	if y_tiles <= 78.0 or not s1.spores.is_empty():
		s1.tick(dive, dt, _kit)
	if (y_tiles >= 120.0 and y_tiles <= 260.0) or not s3.beams.is_empty():
		s3.tick(dive, dt, _kit)
	if (y_tiles >= 220.0 and y_tiles <= 340.0) or s4.overheat > 0.0 or s4.riding_cart or not s4.arcs.is_empty():
		s4.tick(dive, dt, _kit)
	if y_tiles >= 295.0 or not s5._resonance_pulses.is_empty():
		s5.tick(dive, dt, _kit)


func use(dive, click_pos := Vector2.INF) -> bool:
	if not _ready or dive == null or dive.cave == null:
		return false
	if s4.use(dive, click_pos, _kit):
		return true
	if s1.use(dive, click_pos, _kit):
		return true
	if s2.use(dive, click_pos, _kit):
		return true
	if s3.use(dive, click_pos, _kit):
		return true
	if s5.use(dive, click_pos, _kit):
		return true
	return false


func on_lamp(dive) -> bool:
	if not _ready or dive == null or dive.cave == null:
		return false
	var hit := false
	if s1.on_lamp(dive, _kit):
		hit = true
	if s3.on_lamp(dive, _kit):
		hit = true
	if s5.on_lamp(dive, _kit):
		hit = true
	return hit


func on_shot_hit(dive, world_pos: Vector2, dir: Vector2) -> bool:
	if not _ready or dive == null or dive.cave == null:
		return false
	var seg_a := world_pos
	var seg_b := world_pos
	if not dir.is_zero_approx():
		var ray := dir.normalized()
		var from_actor := world_pos.distance_squared_to(dive.actor) <= 32.0 * 32.0
		var reach := 195.0 if from_actor else 36.0
		if from_actor and dive.has_method("weapon_stats"):
			var ws: Dictionary = dive.weapon_stats()
			reach = maxf(48.0, float(ws.get("reach", 195.0)))
		var max_step := ceili(reach)
		var stop_dist := reach
		for step in range(4, max_step, 4):
			var c: Vector2i = dive.tile_at(seg_a + ray * float(step))
			if dive.cave.solid(c.x, c.y):
				stop_dist = float(step)
				break
		seg_b = seg_a + ray * stop_dist
	if s1.on_shot_hit(dive, seg_a, seg_b, _kit):
		return true
	if s3.on_shot_hit(dive, seg_a, seg_b, _kit):
		return true
	if s4.on_shot_hit(dive, seg_a, seg_b, _kit):
		return true
	if s5.on_shot_hit(dive, seg_a, seg_b, _kit):
		return true
	return false


func on_drill(dive, world_pos: Vector2, dir: Vector2, _dt: float) -> bool:
	if not _ready or dive == null or dive.cave == null:
		return false
	var seg_b := world_pos + (dir.normalized() * 44.0 if not dir.is_zero_approx() else Vector2.ZERO)
	return s1.on_shot_hit(dive, world_pos, seg_b, _kit)


func rail(dive, drop: float) -> float:
	if not _ready or dive == null:
		return drop
	return s2.rail(dive, drop)


func gravity_scale(world_pos: Vector2) -> float:
	if not _ready:
		return 1.0
	return s5.gravity_scale(world_pos)


func overcharge_mult() -> float:
	if not _ready:
		return 1.0
	return s4.overcharge_mult()


func overheat_ratio() -> float:
	if not _ready:
		return 0.0
	return s4.overheat_ratio()


func is_riding_cart() -> bool:
	if not _ready:
		return false
	return s4.is_riding_cart()


func tide_level() -> float:
	if not _ready:
		return 0.5
	return s2.tide_level()


func is_low_tide() -> bool:
	if not _ready:
		return false
	return s2.is_low_tide()


func water_mitigation(world_pos: Vector2) -> float:
	if not _ready:
		return 0.0
	return s2.water_mitigation(world_pos)


func poison_mitigation(world_pos: Vector2) -> float:
	if not _ready:
		return 0.0
	return s3.poison_mitigation(world_pos)


func altars_lit_count() -> int:
	if not _ready:
		return 0
	return s5.altars_lit_count()


func sanctum_damage_mult(dive) -> float:
	if not _ready:
		return 1.0
	return s5.sanctum_damage_mult(dive)


func sanctum_o2_efficiency(dive) -> float:
	if not _ready:
		return 1.0
	return s5.sanctum_o2_efficiency(dive)


func paint_back(dive, c: CanvasItem, cam: Vector2, t: float) -> void:
	if not _ready or dive == null or c == null:
		return
	var min_row := floori((cam.y - 80.0) / maxf(1.0, float(dive.TILE)))
	var max_row := ceili((cam.y + 350.0) / maxf(1.0, float(dive.TILE)))
	if min_row <= 72:
		s1.paint_back(dive, c, cam, t, _kit)
	if max_row >= 50 and min_row <= 155:
		s2.paint_back(dive, c, cam, t, _kit)
	if max_row >= 130 and min_row <= 255:
		s3.paint_back(dive, c, cam, t, _kit)
	if max_row >= 230 and min_row <= 335:
		s4.paint_back(dive, c, cam, t, _kit)
	if max_row >= 305:
		s5.paint_back(dive, c, cam, t, _kit)


func paint_front(dive, c: CanvasItem, cam: Vector2, t: float) -> void:
	if not _ready or dive == null or c == null:
		return
	var min_row := floori((cam.y - 80.0) / maxf(1.0, float(dive.TILE)))
	var max_row := ceili((cam.y + 350.0) / maxf(1.0, float(dive.TILE)))
	if min_row <= 72 or not s1.spores.is_empty():
		s1.paint_front(dive, c, cam, t, _kit)
	if max_row >= 50 and min_row <= 155:
		s2.paint_front(dive, c, cam, t, _kit)
	if (max_row >= 130 and min_row <= 255) or not s3.beams.is_empty():
		s3.paint_front(dive, c, cam, t, _kit)
	if (max_row >= 230 and min_row <= 335) or s4.riding_cart or s4.overcharge_mult() > 1.01 or not s4.arcs.is_empty():
		s4.paint_front(dive, c, cam, t, _kit)
	if max_row >= 305 or not s5._resonance_pulses.is_empty():
		s5.paint_front(dive, c, cam, t, _kit)


func tip(dive, world_pos: Vector2) -> String:
	if not _ready or dive == null:
		return ""
	var out: String = s1.tip(dive, world_pos, _kit)
	if not out.is_empty():
		return out
	out = s2.tip(dive, world_pos, _kit)
	if not out.is_empty():
		return out
	out = s3.tip(dive, world_pos, _kit)
	if not out.is_empty():
		return out
	out = s4.tip(dive, world_pos, _kit)
	if not out.is_empty():
		return out
	return s5.tip(dive, world_pos, _kit)


func packed() -> Dictionary:
	if not _ready:
		return {}
	return {
		"s1": s1.packed(),
		"s2": s2.packed(),
		"s3": s3.packed(),
		"s4": s4.packed(),
		"s5": s5.packed(),
	}


func restore(data: Dictionary) -> void:
	if data.is_empty():
		return
	if data.get("s1") is Dictionary:
		s1.restore(data.s1)
	if data.get("s2") is Dictionary:
		s2.restore(data.s2)
	if data.get("s3") is Dictionary:
		s3.restore(data.s3)
	if data.get("s4") is Dictionary:
		s4.restore(data.s4)
	if data.get("s5") is Dictionary:
		s5.restore(data.s5)
