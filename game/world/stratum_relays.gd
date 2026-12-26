extends RefCounted
## 15 Underground Stratum Anchor Relays (3 per stratum across West / Center / East wings).
## Activating a relay permanently unlocks it as a Camp fast-drop point, refills oxygen,
## restores +25% max HP once per relay per dive, and locally re-anchors the diver's tether
## so horizontal 1,000 m wing exploration pays out fresh cable from the underground pylon.

const TEX_DORMANT: Texture2D = preload("res://game/art/v23/mechanisms/relay_dormant.png")
const TEX_ACTIVE: Texture2D = preload("res://game/art/v23/mechanisms/relay_active.png")
const TEX_GLOW: Texture2D = preload("res://game/art/v23/vfx/soft_glow.png")
const TEX_BUBBLE: Texture2D = preload("res://game/art/v23/vfx/boss_o2_bubble.png")

const INTERACT_RANGE := 34.0
const SPRITE_HEIGHT := 42.0
const SCREEN := Rect2(-48, -56, 576, 382)
const FLUIDS := ["water", "swamp", "lava"]

const STRATUM_NAMES := {
	1: "表层荧苔层",
	2: "暗河潮窟层",
	3: "毒沼晶窟层",
	4: "熔脊古械层",
	5: "圣殿裂隙层",
}

const SITES := [
	{"id": "s1_w", "stratum": 1, "wing": "西翼", "x": -136, "y": 30},
	{"id": "s1_c", "stratum": 1, "wing": "中枢", "x": 0,    "y": 30},
	{"id": "s1_e", "stratum": 1, "wing": "东翼", "x": 136,  "y": 30},
	{"id": "s2_w", "stratum": 2, "wing": "西翼", "x": -140, "y": 100},
	{"id": "s2_c", "stratum": 2, "wing": "中枢", "x": 0,    "y": 100},
	{"id": "s2_e", "stratum": 2, "wing": "东翼", "x": 140,  "y": 100},
	{"id": "s3_w", "stratum": 3, "wing": "西翼", "x": -144, "y": 190},
	{"id": "s3_c", "stratum": 3, "wing": "中枢", "x": 0,    "y": 190},
	{"id": "s3_e", "stratum": 3, "wing": "东翼", "x": 144,  "y": 190},
	{"id": "s4_w", "stratum": 4, "wing": "西翼", "x": -144, "y": 280},
	{"id": "s4_c", "stratum": 4, "wing": "中枢", "x": 0,    "y": 280},
	{"id": "s4_e", "stratum": 4, "wing": "东翼", "x": 144,  "y": 280},
	{"id": "s5_w", "stratum": 5, "wing": "西翼", "x": -132, "y": 352},
	{"id": "s5_c", "stratum": 5, "wing": "中枢", "x": 0,    "y": 352},
	{"id": "s5_e", "stratum": 5, "wing": "东翼", "x": 132,  "y": 352},
]

var nodes: Array[Dictionary] = []
var _by_id: Dictionary = {}
var _healed_this_dive: Dictionary = {}
var _near_id: String = ""
var _pulse_flash: Dictionary = {}


static func resolved_cell(spec: Dictionary, half_width: int, depth: int) -> Vector2i:
	var tx := clampi(int(spec.x), -half_width + 6, half_width - 6)
	var ty := int(spec.y)
	if depth != 400:
		ty = roundi(float(ty) * float(depth) / 400.0)
	ty = clampi(ty, 8, maxi(8, depth - 26))
	return Vector2i(tx, ty)


static func spec_by_id(id: String) -> Dictionary:
	for spec in SITES:
		if str(spec.id) == id:
			return spec
	return {}


static func is_unlocked(s: Dictionary, id: String) -> bool:
	if s.is_empty() or id.is_empty():
		return false
	var world: Variant = s.get("world", {})
	if world is Dictionary:
		var relays: Variant = world.get("relays", {})
		if relays is Dictionary and bool(relays.get(id, false)):
			return true
	var disc: Variant = s.get("discoveries", {})
	return disc is Dictionary and bool(disc.get("relay/" + id, false))


static func unlocked_list(s: Dictionary) -> Array:
	var out: Array = []
	for spec in SITES:
		var id := str(spec.id)
		if is_unlocked(s, id):
			out.append(id)
	return out


static func count_unlocked(s: Dictionary) -> int:
	return unlocked_list(s).size()


static func stratum_has_relay(s: Dictionary, stratum_id: int) -> bool:
	for spec in SITES:
		if int(spec.stratum) == stratum_id and is_unlocked(s, str(spec.id)):
			return true
	return false


static func short_label(id: String) -> String:
	var spec := spec_by_id(id)
	if spec.is_empty():
		return "地表井口"
	var x := int(spec.x)
	var hm := roundi(absf(float(x)) * 2.5)
	var offset_txt := "0m" if hm == 0 else (("%s%dm" % ["西" if x < 0 else "东", hm]))
	return "S%d %s (%s)" % [int(spec.stratum), str(spec.wing), offset_txt]


static func full_title(spec: Dictionary) -> String:
	var sid := int(spec.get("stratum", 1))
	return "S%d %s · %s锚点" % [sid, str(STRATUM_NAMES.get(sid, "")), str(spec.get("wing", ""))]


func _is_breathable_floor(cave, cell: Vector2i) -> bool:
	if absi(cell.x) >= cave.half_width - 2 or cell.y < 4 or cell.y >= cave.depth - 2:
		return false
	if cave.tile(cell.x, cell.y) != "air" or cave.tile(cell.x, cell.y - 1) != "air":
		return false
	if not cave.solid(cell.x, cell.y + 1):
		return false
	if cave.tile(cell.x, cell.y + 1) in FLUIDS:
		return false
	for dx in range(-1, 2):
		for dy in range(-2, 1):
			if cave.tile(cell.x + dx, cell.y + dy) in FLUIDS:
				return false
	return true


func _ensure_sanctuary_pocket(cave, cell: Vector2i) -> void:
	# Guarantee a clean 3x3 open air pocket with solid rock floor underneath so
	# even pre-existing saves or cave-ins never bury or suspend a relay pylon.
	for dx in range(-2, 3):
		for dy in range(-3, 3):
			var tx := cell.x + dx
			var ty := cell.y + dy
			if absi(tx) >= cave.half_width or ty < 2 or ty >= cave.depth:
				continue
			if cave.tile(tx, ty) in FLUIDS:
				cave._put(tx, ty, "rock")
				var fidx: int = ty * cave.width + cave.half_width + tx
				if cave.physics != null:
					cave.physics.liquid.erase(fidx)
					cave.physics._awake.erase(fidx)
	for dx in range(-1, 2):
		for dy in range(-2, 1):
			var tx := cell.x + dx
			var ty := cell.y + dy
			if absi(tx) >= cave.half_width or ty < 2 or ty >= cave.depth:
				continue
			var cur: String = cave.tile(tx, ty)
			if cur != "bedrock" and cur != "gate" and not cur.begins_with("site_"):
				var idx: int = ty * cave.width + cave.half_width + tx
				cave._put(tx, ty, "air")
				if cave.volume != null:
					cave.volume.cut(idx)
				if cave.physics != null:
					cave.physics.placed.erase(idx)
					cave.physics.falling.erase(idx)
					cave.physics.liquid.erase(idx)
					cave.physics._wake(idx)
				cave._changed(idx)
		var fx := cell.x + dx
		var fy := cell.y + 1
		if absi(fx) < cave.half_width and fy < cave.depth:
			if not cave.solid(fx, fy) or cave.tile(fx, fy) in FLUIDS:
				var fidx2: int = fy * cave.width + cave.half_width + fx
				cave._put(fx, fy, "rock")
				if cave.volume != null:
					cave.volume.place(fidx2)
				if cave.physics != null:
					cave.physics.mount[fidx2] = true
					cave.physics.liquid.erase(fidx2)
				cave._changed(fidx2)


func prepare(dive) -> void:
	nodes.clear()
	_by_id.clear()
	if dive == null or dive.cave == null or not dive.cave.continental:
		return
	var cave = dive.cave
	for spec in SITES:
		var target := resolved_cell(spec, cave.half_width, cave.depth)
		var chosen := target
		var found := _is_breathable_floor(cave, target)
		if not found:
			for dy in [0, 1, -1, 2, -2]:
				for dx in [0, -1, 1]:
					var cand := target + Vector2i(dx, dy)
					if _is_breathable_floor(cave, cand):
						chosen = cand
						found = true
						break
				if found:
					break
		if not found:
			_ensure_sanctuary_pocket(cave, chosen)
		else:
			# Ensure immediate 3x2 breathing headroom around the pylon is unobstructed.
			if cave.solid(chosen.x, chosen.y - 2) or cave.tile(chosen.x, chosen.y - 1) != "air":
				_ensure_sanctuary_pocket(cave, chosen)
		for dx in [-1, 0, 1]:
			cave.set_pedestal(chosen.x + dx, chosen.y + 1)
		var floor_y := float(chosen.y + 1) * float(dive.TILE)
		var anchor_pos := Vector2((float(chosen.x) + 0.5) * float(dive.TILE), floor_y - float(dive.FOOT.y))
		var entry := {
			"id": str(spec.id),
			"stratum": int(spec.stratum),
			"wing": str(spec.wing),
			"cell": chosen,
			"pos": anchor_pos,
			"floor_y": floor_y,
			"depth_m": int(chosen.y) * 5,
			"horiz_m": roundi(absf(float(chosen.x)) * 2.5),
		}
		nodes.append(entry)
		_by_id[entry.id] = entry


func setup(dive, saved: Dictionary = {}) -> void:
	if nodes.is_empty():
		prepare(dive)
	_healed_this_dive.clear()
	_near_id = ""
	_pulse_flash.clear()
	if dive == null or nodes.is_empty():
		return
	var saved_healed: Variant = saved.get("relay_healed", [])
	if saved_healed is Array:
		for rid in saved_healed:
			_healed_this_dive[str(rid)] = true
	# Fresh dive fast-drop into the player's selected unlocked underground relay.
	if saved.is_empty():
		var drop_id := str(Game.s.get("world", {}).get("drop_relay", ""))
		if not drop_id.is_empty() and is_unlocked(Game.s, drop_id) and _by_id.has(drop_id):
			var node: Dictionary = _by_id[drop_id]
			dive.rope.reanchor(node.pos, drop_id)
			dive._braked = false
			dive.oxygen = dive.air_max
			if dive.has_method("hint"):
				dive.hint("速降部署 · %s" % short_label(drop_id), 2.8)


func packed_healed() -> Array:
	return _healed_this_dive.keys()


func node_by_id(id: String) -> Dictionary:
	return _by_id.get(id, {})


func tick(dive, dt: float) -> void:
	_near_id = ""
	if dive == null or nodes.is_empty():
		return
	for k in _pulse_flash.keys():
		var left := float(_pulse_flash[k]) - dt
		if left <= 0.0:
			_pulse_flash.erase(k)
		else:
			_pulse_flash[k] = left
	var best_d := INTERACT_RANGE
	for node in nodes:
		var d: float = dive.actor.distance_to(node.pos)
		if d <= best_d and dive.surveyed(node.cell):
			best_d = d
			_near_id = str(node.id)


func _hit_relay(dive, click_pos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INTERACT_RANGE
	for node in nodes:
		if not dive.surveyed(node.cell):
			continue
		var dist_actor: float = dive.actor.distance_to(node.pos)
		if dist_actor > INTERACT_RANGE:
			continue
		if click_pos.is_finite():
			var hit_box := Rect2(float(node.pos.x) - 18.0, float(node.floor_y) - 46.0, 36.0, 48.0)
			if not hit_box.has_point(click_pos):
				continue
		if dist_actor <= best_d:
			best_d = dist_actor
			best = node
	return best


func use(dive, click_pos := Vector2.INF) -> bool:
	if dive == null or nodes.is_empty() or dive.hp <= 0.0 or dive.recovering:
		return false
	var node := _hit_relay(dive, click_pos)
	if node.is_empty():
		return false
	var id := str(node.id)
	var was_unlocked := is_unlocked(Game.s, id)
	var world: Dictionary = Game.s.get_or_add("world", {})
	var relays_map: Dictionary = world.get_or_add("relays", {})
	relays_map[id] = true
	var disc: Dictionary = Game.s.get_or_add("discoveries", {})
	disc["relay/" + id] = maxi(1, int(Game.s.get("day", 1)))
	if not was_unlocked:
		Sound.fx("clue")
	else:
		Sound.fx("open")
	dive.oxygen = dive.air_max
	var healed := 0
	if not _healed_this_dive.has(id):
		_healed_this_dive[id] = true
		var gain := minf(dive.hp_max - dive.hp, ceilf(dive.hp_max * 0.25))
		if gain > 0.0:
			dive.hp = minf(dive.hp_max, dive.hp + gain)
			healed = roundi(gain)
	dive.rope.reanchor(node.pos, id)
	dive._braked = false
	_pulse_flash[id] = 0.75
	if dive.view != null:
		dive.rope.hose.advance(dive.rope, 0.0, dive.facing, dive.climbing, dive.suspended)
		dive.view.ring(node.pos + Vector2(0.0, -14.0), Color("70f4de"), 32.0, 0.42)
		dive.view.burst(node.pos + Vector2(0.0, -18.0), Color("96ffea"), 14, 52.0)
	var toast := "锚点激活 · 绳索已重锚 · 氧气补满" if not was_unlocked else "绳索已重锚 · 氧气补满"
	if healed > 0:
		toast += " · 耐久+%d" % healed
	dive.hint(toast, 3.0 if not was_unlocked else 2.4)
	if dive.hud != null:
		var pop := "锚点激活 · 氧气补满" if not was_unlocked else "绳索重锚 · 氧气补满"
		if healed > 0:
			pop += " · 生命+%d" % healed
		dive.hud.float_text(node.pos + Vector2(0.0, -24.0), pop, Color("7cf7e4"))
	dive.sync_save()
	Game.save_game()
	return true


func tip(dive, p: Vector2) -> String:
	if dive == null or nodes.is_empty():
		return ""
	for node in nodes:
		if not dive.surveyed(node.cell):
			continue
		var hit_box := Rect2(float(node.pos.x) - 18.0, float(node.floor_y) - 46.0, 36.0, 48.0)
		if not hit_box.has_point(p):
			continue
		var id := str(node.id)
		var unlocked := is_unlocked(Game.s, id)
		var anchored: bool = dive.rope != null and dive.rope.relay_id == id
		var status := "已激活 · 当前牵引锚点" if anchored else ("已激活 · 支持地表速降" if unlocked else "未激活 · 休眠地层锚点")
		var action := "靠近按 E / 左键重锚绳索并补满氧气" if unlocked else "靠近按 E / 左键激活锚点、重锚绳索并补满氧气"
		return "%s\n%s\n%s" % [full_title(node), status, action]
	return ""


func paint(dive, c: CanvasItem, cam: Vector2, t: float) -> void:
	if dive == null or nodes.is_empty():
		return
	for node in nodes:
		var base := Vector2(float(node.pos.x), float(node.floor_y)) - cam
		if not SCREEN.has_point(base):
			continue
		if not dive.surveyed(node.cell):
			continue
		var id := str(node.id)
		var unlocked := is_unlocked(Game.s, id)
		var anchored: bool = dive.rope != null and dive.rope.relay_id == id
		var near: bool = dive.actor.distance_to(node.pos) <= INTERACT_RANGE
		var flash := float(_pulse_flash.get(id, 0.0))
		var tex: Texture2D = TEX_ACTIVE if unlocked else TEX_DORMANT
		if tex == null:
			continue
		var h := SPRITE_HEIGHT
		var aspect := float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
		var w := roundf(h * aspect)
		var rect := Rect2(roundf(base.x - w * 0.5), roundf(base.y - h + 2.5), w, h)
		var crystal_at := Vector2(base.x, base.y - h * 0.72)

		# 1. Soft atmospheric glow strictly via verified soft_glow.png
		if unlocked:
			var pulse := 0.5 + 0.5 * sin(t * (3.6 if anchored else 2.3) + float(node.stratum) * 1.1)
			var glow_r := (24.0 if anchored else 19.0) + 3.5 * pulse + flash * 16.0
			var glow_col := Color("6cf7e2", (0.44 if anchored else 0.30) + 0.14 * pulse + flash * 0.35)
			c.draw_texture_rect(TEX_GLOW, Rect2(crystal_at - Vector2(glow_r, glow_r), Vector2(glow_r * 2.0, glow_r * 2.0)), false, glow_col)
			if anchored:
				var gold_r := 13.5 + 2.0 * pulse
				c.draw_texture_rect(TEX_GLOW, Rect2(crystal_at - Vector2(gold_r, gold_r), Vector2(gold_r * 2.0, gold_r * 2.0)), false, Color("ffe28a", 0.28 + 0.14 * pulse))
		else:
			var dim_pulse := 0.5 + 0.5 * sin(t * 1.8 + float(node.cell.x) * 0.1)
			var dim_r := 14.0 + (4.0 if near else 0.0)
			c.draw_texture_rect(TEX_GLOW, Rect2(crystal_at - Vector2(dim_r, dim_r), Vector2(dim_r * 2.0, dim_r * 2.0)), false, Color("ffc870", (0.24 if near else 0.11) + 0.08 * dim_pulse))

		# 2. Relay pylon PNG strictly via relay_dormant.png / relay_active.png
		var tint := Color(1.08, 1.08, 1.08, 1.0) if near else Color.WHITE
		c.draw_texture_rect(tex, rect, false, tint)

		# 3. Rising oxygen bubbles strictly via verified boss_o2_bubble.png when active
		if unlocked:
			for b_idx in 3:
				var phase := fposmod(t * (0.38 + 0.07 * float(b_idx)) + float(b_idx) * 0.33 + float(node.stratum) * 0.19, 1.0)
				var sway := sin(t * 2.6 + float(b_idx) * 2.1) * (4.0 + 2.0 * phase)
				var bp := crystal_at + Vector2((float(b_idx - 1) * 4.5) + sway, -2.0 - phase * 24.0)
				var b_alpha := sin(phase * PI) * (0.85 if anchored else 0.65)
				var b_sz := (4.8 + 2.4 * (1.0 - phase)) * (1.15 if anchored else 1.0)
				c.draw_texture_rect(TEX_BUBBLE, Rect2(bp - Vector2(b_sz * 0.5, b_sz * 0.5), Vector2(b_sz, b_sz)), false, Color(1.0, 1.0, 1.0, b_alpha))


static func _keycap_box(bg: Color, rim: Color, radius: int, border: int) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = rim
	st.set_corner_radius_all(radius)
	st.set_border_width_all(border)
	st.anti_aliasing = true
	return st


func paint_prompt(dive, c: CanvasItem, t: float, font: Font = null) -> void:
	# Native 1440x810 crisp tactile [E] keycap cue floating cleanly above the nearby relay pylon.
	if dive == null or nodes.is_empty() or _near_id.is_empty() or dive.recovering or not dive.card.is_empty():
		return
	if not _by_id.has(_near_id):
		return
	var node: Dictionary = _by_id[_near_id]
	if dive.actor.distance_to(node.pos) > INTERACT_RANGE:
		return
	var world_top := Vector2(float(node.pos.x), float(node.floor_y) - SPRITE_HEIGHT - 12.0)
	var center: Vector2 = (world_top - dive.view.cam) * 3.0
	if not Rect2(24, 24, 1392, 762).has_point(center):
		return
	var bob := sin(t * 4.4) * 2.4 if Game.settings.get("motion", true) else 0.0
	var pulse := 0.5 + 0.5 * sin(t * 4.4) if Game.settings.get("motion", true) else 0.5
	var p := (center + Vector2(0.0, bob)).round()
	var unlocked := is_unlocked(Game.s, _near_id)
	var glow_col := Color("6cf7e2", 0.24 + 0.14 * pulse) if unlocked else Color("ffd46e", 0.26 + 0.14 * pulse)
	c.draw_texture_rect(TEX_GLOW, Rect2(p - Vector2(30, 30), Vector2(60, 60)), false, glow_col)

	var cap_w := 32.0
	var cap_h := 30.0
	var skirt_rect := Rect2(p.x - cap_w * 0.5, p.y - cap_h * 0.5 + 2.0, cap_w, cap_h + 3.0)
	c.draw_style_box(_keycap_box(Color("16695e") if unlocked else Color("82572d"), Color("1c120a"), 7, 2), skirt_rect)

	var face_rect := Rect2(p.x - cap_w * 0.5, p.y - cap_h * 0.5 - 1.5, cap_w, cap_h)
	var face_bg := Color("f8ecd2").lerp(Color("fff6e2"), pulse * 0.4)
	c.draw_style_box(_keycap_box(face_bg, Color("2b1b0e"), 7, 2), face_rect)

	var draw_font := font if font != null else ThemeDB.fallback_font
	var baseline_y := face_rect.position.y + face_rect.size.y * 0.5 + 7.0
	c.draw_string(draw_font, Vector2(face_rect.position.x, baseline_y), "E", HORIZONTAL_ALIGNMENT_CENTER, face_rect.size.x, 20, Color("2b1b0e"))
