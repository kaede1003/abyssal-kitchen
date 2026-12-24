extends RefCounted
## Stylized Abyssal-Starliner Ship-Apron Pre-Dive HUD:
## - Top-center semi-circular Day/Night Celestial Dial with engraved hour ticks & Pause / > / >> controls.
## - Top-left brass porthole Captain & Atmosphere plaque + tucked Objective ribbon.
## - Top-right brass Resource Ledger with compact Manual & Gear Menu buttons.
## - Native 1440x810 HD delicate visitor overhead countdown rings & arrival bubbles.
## - Prominent stylized 5-station Brass Command Console Dock + Ship Operations Launch Deck.

const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const CelestialDial = preload("res://game/ui/celestial_dial.gd")
const SkyMeter = preload("res://game/screen/sky_meter.gd")
const Weather = preload("res://game/food/service_weather.gd")
const Data = preload("res://game/field/records.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const ChefLive2D = preload("res://game/art/chef_live2d.gd")


static func _draw_gear_icon(b: Button, col: Color, hole_bg: Color) -> void:
	var c := b.size * 0.5
	var r_out := 10.5
	var r_in := 7.6
	for i in 8:
		var a := float(i) * TAU / 8.0
		var p0 := c + Vector2(cos(a), sin(a)) * (r_in - 0.5)
		var p1 := c + Vector2(cos(a), sin(a)) * r_out
		b.draw_line(p0, p1, col, 3.2, true)
	b.draw_arc(c, r_in, 0.0, TAU, 24, col, 2.6, true)
	b.draw_circle(c, 3.2, hole_bg)
	b.draw_arc(c, 3.2, 0.0, TAU, 16, col, 1.4, true)


static func _draw_book_icon(b: Button, col: Color) -> void:
	var c := b.size * 0.5
	b.draw_rect(Rect2(c.x - 10.0, c.y - 8.0, 9.0, 16.0), Color(col, 0.16))
	b.draw_rect(Rect2(c.x + 1.0, c.y - 8.0, 9.0, 16.0), Color(col, 0.16))
	b.draw_rect(Rect2(c.x - 10.0, c.y - 8.0, 9.0, 16.0), col, false, 1.8)
	b.draw_rect(Rect2(c.x + 1.0, c.y - 8.0, 9.0, 16.0), col, false, 1.8)
	b.draw_line(Vector2(c.x - 7.5, c.y - 3.5), Vector2(c.x - 3.5, c.y - 3.5), col, 1.3)
	b.draw_line(Vector2(c.x - 7.5, c.y + 1.0), Vector2(c.x - 3.5, c.y + 1.0), col, 1.3)
	b.draw_line(Vector2(c.x + 3.5, c.y - 3.5), Vector2(c.x + 7.5, c.y - 3.5), col, 1.3)
	b.draw_line(Vector2(c.x + 3.5, c.y + 1.0), Vector2(c.x + 7.5, c.y + 1.0), col, 1.3)


static func _draw_mini_tool_btn(b: Button, kind: String) -> void:
	var hot := b.is_hovered()
	var pressed := b.button_pressed
	var bg := Color("d8be92") if pressed else (Color("faf0d6") if hot else Color("e9d7b3"))
	var rim := Color("b06b1cf0") if hot else Color("8a6642b8")
	var st := UI.box(bg, rim, 9, 2 if hot else 1, 1 if pressed else 2)
	st.anti_aliasing = true
	st.corner_detail = 6
	b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
	if not pressed:
		b.draw_line(Vector2(8, 2), Vector2(b.size.x - 8, 2), Color("fffaf07a"), 1.0)
	var col := Color("9a520d") if hot else Color("3b2514")
	if kind == "book":
		_draw_book_icon(b, col)
	else:
		_draw_gear_icon(b, col, bg)


static func _draw_delicate_countdown_ring(layer: Control, camp, v: Dictionary, center: Vector2) -> void:
	var wait_total := maxf(1.0, float(v.get("wait_total", 30.0)))
	var wait_left := clampf(float(v.get("wait_left", wait_total)), 0.0, wait_total)
	var ratio := clampf(wait_left / wait_total, 0.0, 1.0)
	var is_caravan := str(v.role) == "caravan"
	var talking: bool = (not str(camp.active_visitor_uid).is_empty() and str(v.uid) == str(camp.active_visitor_uid))
	var anim_t: float = camp.view.t if is_instance_valid(camp.view) else 0.0
	var bob := sin(anim_t * 2.8 + float(v.phase)) * 2.2 if Game.settings.motion else 0.0
	var c := center + Vector2(0.0, bob)

	# Compact, jewel-fine proportions at native 1440x810 HD resolution
	var r_bezel := 15.5
	var r_arc := 12.2
	var ring_col := Color("f7cb6a") if is_caravan else Color("68ecd4")
	if ratio <= 0.22:
		var urgent := 0.5 + 0.5 * sin(anim_t * 9.0)
		ring_col = Color("ff655c").lerp(Color("ffbe86"), urgent * 0.45)
	elif ratio <= 0.45:
		ring_col = Color("ffaa4f")
	if talking:
		ring_col = Color("fff2b8")

	# Subtle ambient aura & downward antique brass pin stem
	layer.draw_circle(c, r_bezel + 4.5, Color(ring_col, 0.14 if talking else 0.09))
	layer.draw_colored_polygon(
		PackedVector2Array([c + Vector2(-3.2, r_bezel - 1.5), c + Vector2(3.2, r_bezel - 1.5), c + Vector2(0.0, r_bezel + 4.5)]),
		Color("d8a458d0")
	)
	# Warm espresso glass medallion + hairline antique brass bezel
	layer.draw_circle(c, r_bezel, Color("21160ee8"))
	layer.draw_arc(c, r_bezel, 0.0, TAU, 36, Color("d8a458d0"), 1.35, true)
	# Recessed dim track ring
	layer.draw_arc(c, r_arc, 0.0, TAU, 36, Color("523b26c0"), 2.0, true)
	# Crisp clockwise radial countdown arc (draining smoothly from 12 o'clock)
	if ratio > 0.005:
		var a0 := -PI * 0.5
		var a1 := a0 + ratio * TAU
		layer.draw_arc(c, r_arc, a0, a1, 36, ring_col, 2.3, true)
		var tip := c + Vector2(cos(a1), sin(a1)) * r_arc
		layer.draw_circle(tip, 2.0, Color("ffffffef"))

	# Minimal, crystal-clear center micro-emblem
	if is_caravan:
		layer.draw_circle(c, 5.2, Color("c77c20"))
		layer.draw_circle(c, 4.1, Color("ffd96e"))
		layer.draw_rect(Rect2(c.x - 1.0, c.y - 2.4, 2.0, 4.8), Color("8a4d10"))
		layer.draw_circle(c + Vector2(-1.4, -1.5), 1.1, Color("fffbe0"))
	else:
		var quest_ready: bool = (not Game.s.quest.is_empty() and Game.count(str(Game.s.quest.item)) >= int(Game.s.quest.qty))
		if quest_ready:
			var chk := PackedVector2Array([c + Vector2(-3.8, 0.4), c + Vector2(-0.8, 3.4), c + Vector2(4.4, -3.2)])
			layer.draw_polyline(chk, Color("7cffc6"), 2.1, true)
		else:
			layer.draw_rect(Rect2(c.x - 1.2, c.y - 5.2, 2.4, 6.2), Color("fff1b0"))
			layer.draw_circle(c + Vector2(0.0, 3.5), 1.35, Color("fff1b0"))


static func _draw_keycap_e(layer: Control, center: Vector2, anim_t: float) -> void:
	# Tactile 3D-beveled parchment-ivory keyboard [E] keycap floating cleanly above the nearby NPC.
	var bob := sin(anim_t * 4.5) * 2.6 if Game.settings.motion else 0.0
	var pulse := 0.5 + 0.5 * sin(anim_t * 4.5) if Game.settings.motion else 0.5
	var press_depth := pow(maxf(0.0, sin(anim_t * 2.25)), 6.0) * 2.2 if Game.settings.motion else 0.0
	var c := (center + Vector2(0.0, bob)).round()

	# Soft warm golden breathing halo so the keycap reads clearly against any sky or biome
	layer.draw_circle(c, 27.5, Color("ffd46e", 0.14 + 0.10 * pulse))
	layer.draw_circle(c, 21.0, Color("ffe394", 0.18 + 0.12 * pulse))

	# Subtle ground-facing shadow & downward brass pointer chevron toward NPC head
	var cap_w := 34.0
	var cap_h := 32.0
	var base_rect := Rect2(c.x - cap_w * 0.5, c.y - cap_h * 0.5 + 1.0, cap_w, cap_h + 4.0)
	layer.draw_style_box(UI.box(Color("140c065c"), Color.TRANSPARENT, 9, 0), Rect2(base_rect.position + Vector2(0.0, 3.0), base_rect.size))
	var ptr_y := base_rect.end.y - 0.5
	layer.draw_colored_polygon(
		PackedVector2Array([Vector2(c.x - 4.8, ptr_y), Vector2(c.x + 4.8, ptr_y), Vector2(c.x, ptr_y + 5.5)]),
		Color("3b2412")
	)
	layer.draw_colored_polygon(
		PackedVector2Array([Vector2(c.x - 3.3, ptr_y - 0.5), Vector2(c.x + 3.3, ptr_y - 0.5), Vector2(c.x, ptr_y + 4.0)]),
		Color("b07a42")
	)

	# 3D keycap base skirt (warm walnut-brass)
	var skirt_st := UI.box(Color("82572d"), Color("2b1b0e"), 8, 2)
	skirt_st.anti_aliasing = true
	skirt_st.corner_detail = 6
	layer.draw_style_box(skirt_st, base_rect)

	# Top keycap face (parchment-ivory with animated press travel and sepia ink rim)
	var face_rect := Rect2(c.x - cap_w * 0.5, c.y - cap_h * 0.5 - 2.0 + press_depth, cap_w, cap_h)
	var face_bg := Color("f8ecd2").lerp(Color("fff6e2"), pulse * 0.45)
	var face_rim := Color("4a2e16")
	var face_st := UI.box(face_bg, face_rim, 8, 2)
	face_st.anti_aliasing = true
	face_st.corner_detail = 6
	layer.draw_style_box(face_st, face_rect)

	# Delicate inner bevel highlights (bright top rim + warm parchment bottom shade)
	layer.draw_line(
		Vector2(face_rect.position.x + 7.0, face_rect.position.y + 3.0),
		Vector2(face_rect.end.x - 7.0, face_rect.position.y + 3.0),
		Color("ffffffc8"), 1.5, true
	)
	layer.draw_line(
		Vector2(face_rect.position.x + 6.0, face_rect.end.y - 3.0),
		Vector2(face_rect.end.x - 6.0, face_rect.end.y - 3.0),
		Color("cfb282a8"), 1.5, true
	)

	# Centered bold "E" glyph only (no extra caption or box!)
	var baseline_y := face_rect.position.y + face_rect.size.y * 0.5 + 7.5
	layer.draw_string(UI.FONT, Vector2(face_rect.position.x, baseline_y + 1.0), "E", UI.CENTER, face_rect.size.x, 21, Color("fffdf4a8"))
	layer.draw_string(UI.FONT, Vector2(face_rect.position.x, baseline_y), "E", UI.CENTER, face_rect.size.x, 21, Color("2b1b0e"))


static func render(camp) -> void:
	var hud: Control = camp.hud
	var s := Game.s
	var surf := SurfaceWorld.ensure(s, Game.cave_seed())
	var open_hour := SurfaceWorld.is_open_hour(s)
	var env: Dictionary = Data.db().skies[s.get("climate", 0)]
	var Outfit = preload("res://game/core/outfit.gd")
	var Meals = preload("res://game/core/shore_suppers.gd")

	# Soft warm sepia edge framing so the outdoor world harmonizes with warm parchment HUD plates
	Ink.tint(hud, Rect2(0, 0, 1440, 118), Color("1a120a74"))
	Ink.tint(hud, Rect2(0, 630, 1440, 180), Color("1810098c"), true)

	# 1. Native 1440x810 HD Delicate Overhead Countdown Rings, Animated [E] Keycap & Parchment Speech Bubbles
	if is_instance_valid(camp.view):
		var ring_layer := UI.layer(hud, UI.RECT)
		ring_layer.name = "VisitorRings"
		ring_layer.draw.connect(func():
			if not is_instance_valid(camp.view):
				return
			var seed_id: int = camp.view.scenery_seed()
			var prompt_active: bool = (not camp.view.nearby.is_empty() and not is_instance_valid(camp.overlay) and not is_instance_valid(camp.dialogue_box))
			var nearby_uid: String = str(camp.view.nearby.get("uid", "")) if prompt_active else ""
			for v in camp.visitors_mgr.get("visitors", []):
				var st := str(v.get("state", ""))
				if st not in ["greet", "waiting"]:
					continue
				# Replace the countdown ring cleanly with the tactile [E] keycap while player stands next to this NPC
				if prompt_active and not nearby_uid.is_empty() and str(v.get("uid", "")) == nearby_uid:
					continue
				var vx: float = camp.view._sx(float(v.x)) * 3.0
				if vx < -40.0 or vx > 1480.0:
					continue
				var vy: float = (camp.view._gy(float(v.x), seed_id) - 43.0) * 3.0
				_draw_delicate_countdown_ring(ring_layer, camp, v, Vector2(vx, vy))
		)

		var key_layer := UI.layer(hud, UI.RECT)
		key_layer.name = "VisitorKeyPrompt"
		key_layer.draw.connect(func():
			if not is_instance_valid(camp.view):
				return
			if camp.view.nearby.is_empty() or is_instance_valid(camp.overlay) or is_instance_valid(camp.dialogue_box):
				return
			var v: Dictionary = camp.view.nearby
			if str(v.get("state", "")) not in ["greet", "waiting"]:
				return
			var vx: float = camp.view._sx(float(v.x)) * 3.0
			if vx < -40.0 or vx > 1480.0:
				return
			var seed_id: int = camp.view.scenery_seed()
			var vy: float = (camp.view._gy(float(v.x), seed_id) - 43.0) * 3.0
			_draw_keycap_e(key_layer, Vector2(vx, vy), float(camp.view.t))
		)

		var bubble_layer := UI.layer(hud, UI.RECT)
		bubble_layer.name = "VisitorBubbles"
		bubble_layer.draw.connect(func():
			if not is_instance_valid(camp.view):
				return
			var seed_id: int = camp.view.scenery_seed()
			for v in camp.visitors_mgr.get("visitors", []):
				var btxt := str(v.get("bubble", ""))
				var bt := float(v.get("bubble_t", 0.0))
				if btxt.is_empty() or bt <= 0.0:
					continue
				var vx: float = camp.view._sx(float(v.x)) * 3.0
				if vx < -60.0 or vx > 1500.0:
					continue
				var st := str(v.get("state", ""))
				var vy: float = (camp.view._gy(float(v.x), seed_id) - (56.0 if st in ["greet", "waiting"] else 44.0)) * 3.0
				var txt := L10n.t(btxt)
				var a := clampf(bt * 1.4, 0.0, 1.0)
				var tw := UI.FONT.get_string_size(txt, 0, -1, 16).x
				var bw := clampf(tw + 32.0, 148.0, 460.0)
				var bsz := L10n.fit(UI.FONT, txt, bw - 28.0, 16)
				var bh := 36.0
				var bx := clampf(vx - bw * 0.5, 18.0, 1422.0 - bw)
				var by := vy - bh
				var paper_col := Color(0.97, 0.92, 0.82, 0.96 * a)
				var rim_col := Color(0.42, 0.28, 0.15, 0.92 * a)
				var box := UI.box(paper_col, rim_col, 9, 2)
				box.anti_aliasing = true
				box.corner_detail = 6
				bubble_layer.draw_style_box(box, Rect2(bx, by, bw, bh))
				var tx := clampf(vx, bx + 20.0, bx + bw - 20.0)
				bubble_layer.draw_colored_polygon(
					PackedVector2Array([Vector2(tx - 7.0, by + bh - 2.0), Vector2(tx + 7.0, by + bh - 2.0), Vector2(tx, by + bh + 8.0)]),
					paper_col
				)
				bubble_layer.draw_line(Vector2(tx - 7.0, by + bh - 1.0), Vector2(tx, by + bh + 8.0), rim_col, 1.8, true)
				bubble_layer.draw_line(Vector2(tx + 7.0, by + bh - 1.0), Vector2(tx, by + bh + 8.0), rim_col, 1.8, true)
				bubble_layer.draw_string(UI.FONT, Vector2(bx + 14.0, by + 24.0), txt, HORIZONTAL_ALIGNMENT_CENTER, bw - 28.0, bsz, Color(0.17, 0.11, 0.06, a))
		)

	# 2. Top-Center Stylized Semi-Circular Day/Night Celestial Astrolabe (Pause / > / >>)
	var dial := CelestialDial.new()
	dial.setup("camp", true, camp.time_paused, camp.time_speed)
	dial.pause_toggled.connect(camp.set_time_paused)
	dial.speed_changed.connect(camp.set_time_speed)
	hud.add_child(dial)

	# 3. Top-Left Captain & Atmosphere Plaque (Planet & Weather are pure non-clickable telemetry!)
	Ink.backplate(hud, Rect2(18, 14, 412, 86), .94)
	var h: int = int(s.look)
	var face := Ink.key(hud, Rect2(26, 20, 74, 74), camp.open_device.bind("chef"), "主厨机体  C", func(b: Button):
		var c := b.size * 0.5
		var hot := b.is_hovered()
		ChefLive2D.draw_portrait(b, c, 35.0, h, Ink.Gold if hot else Ink.Brass, 2.0, -1.5 if hot else 0.0)
	)
	face.name = "Profile"
	Ink.label(hud, "第 %d 天" % s.day, Rect2(108, 20, 140, 38), 25, Ink.Gold)
	var pname := Game.planet_name()
	var day := UI.layer(hud, Rect2(106, 57, 144, 34))
	day.name = "Planet"
	day.draw.connect(func():
		UI.Cast.item(day, Vector2(18.0, 17.0), "guard" if s.protected_sky else "signal", 2.35)
		Ink.text(day, Vector2(38.0, 23.0), pname, 18, Ink.Fog if s.protected_sky else Ink.Pink, 102.0)
	)
	var terms := Weather.caption(int(env.index), s.protected_sky, s.get("world", {}).has("continent"))
	if not s.protected_sky:
		terms += "\n机库停运  加装 %d 星币" % int(env.cost)
	var meter := SkyMeter.new()
	meter.conditions = "%s  %s\n%s" % [env.name, env.module, terms]
	var forecast := UI.layer(hud, Rect2(256, 16, 168, 82))
	forecast.name = "Atmosphere"
	forecast.draw.connect(func(): meter.draw_meter(forecast))
	forecast.add_child(meter)

	# Tucked Objective Ribbon directly below Top-Left Captain Plaque (routes to true goal screen!)
	var next: Array = camp._goal()
	var obj_w := clampf(UI.FONT.get_string_size(L10n.t(next[1]), 0, -1, 18).x + 68.0, 186.0, 344.0)
	Ink.backplate(hud, Rect2(18, 108, obj_w, 44), .92, false)
	var target: Callable = camp.open_goal.bind(next)
	Ink.link(hud, Rect2(26, 108, obj_w - 14, 44), next[0], next[1], target, next[2], Ink.Gold, 18).name = "GoalChip"
	var chip_x := 26.0 + obj_w
	if not s.quest.is_empty() and Game.count(s.quest.item) >= s.quest.qty and chip_x < 450.0:
		Ink.backplate(hud, Rect2(chip_x, 108, 108, 44), .92, false)
		Ink.link(hud, Rect2(chip_x + 8, 108, 94, 44), "journal", "可交付", camp.open_book.bind(4), Game.quest_text(), Ink.Aqua, 17).name = "QuestChip"

	# 4. Top-Right Resource Ledger (read-only static counters, non-clickable!) + Manual & Gear Menu buttons
	Ink.backplate(hud, Rect2(954, 14, 468, 68), .94)
	var ledger := UI.layer(hud, Rect2(954, 14, 344, 68))
	ledger.name = "ResourceLedger"
	var top := [["coin", str(s.credits)], ["star", str(s.rep)], ["fuel", "%d/%d" % [s.fuel, s.max_fuel]]]
	var rx := [14.0, 144.0, 226.0]
	var rw := [126.0, 78.0, 114.0]
	ledger.draw.connect(func():
		for i in 3:
			var tab: Array = top[i]
			var bx: float = rx[i]
			UI.Cast.item(ledger, Vector2(bx + 18.0, 34.0), tab[0], 2.55)
			Ink.text(ledger, Vector2(bx + 38.0, 42.0), tab[1], 22, Ink.White, rw[i] - 38.0)
	)
	UI.swatch(hud, Rect2(1300, 26, 1, 44), Color("8a664258"))
	Ink.key(hud, Rect2(1310, 24, 48, 48), camp._manual, "随船手册  F1", _draw_mini_tool_btn.bind("book")).name = "ManualBtn"
	Ink.key(hud, Rect2(1364, 24, 48, 48), camp._pause, "系统菜单  Esc", _draw_mini_tool_btn.bind("gear")).name = "MenuBtn"

	# 5. HERO STYLIZED BOTTOM COMMAND CONSOLE (Warm parchment dock with crisp station tiles)
	var has_prot := Outfit.enabled(s)
	var pending_comm := 0
	if s.world.has("journey"):
		for item: Dictionary in Game.Commissions.offers(s):
			if item.ready:
				pending_comm += 1
	var supper_ready := false
	if s.world.has("atlas"):
		var order := Meals.request(s)
		supper_ready = not order.is_empty() and int(order.get("left", 1)) == 0
	var prot_ready := false
	if has_prot:
		for id in Outfit.IDS:
			var bill := Outfit.cost(s, id)
			if not bill.is_empty() and Game.has(bill) and Outfit.requirement(s, id).is_empty():
				prot_ready = true
				break
	var dock_items: Array = [
		{"name": "Workshop", "icon": "drill", "label": "工坊", "key": "Tab", "call": camp.open_book.bind(0), "tip": "工坊与餐厅  Tab", "mark": s.new_quest or Game.can_leave()}
	]
	if has_prot:
		dock_items.append({"name": "Protection", "icon": "armor", "label": "防护", "key": "U", "call": camp.open_device.bind("protection"), "tip": "井下防护  U", "mark": prot_ready})
	dock_items.append({"name": "Hangar", "icon": "ship", "label": "飞船", "key": "V", "call": camp.open_device.bind("hangar"), "tip": "星港船坞  V", "mark": not s.protected_sky})
	dock_items.append({"name": "Pack", "icon": "pack", "label": "背包", "key": "B", "call": camp.open_device.bind("pack"), "tip": "随身背包  B", "mark": false})
	var explore_mark: bool = pending_comm > 0 or supper_ready
	dock_items.append({"name": "Explore", "icon": "compass", "label": "探索", "key": "M", "call": camp.open_device.bind("explore"), "tip": "探索与档案  M", "mark": explore_mark})

	var dock_rect := Rect2(20, 678, 826, 118)
	Ink.backplate(hud, dock_rect, .95)
	var count := dock_items.size()
	var inner_pad := 14.0
	var tile_gap := 10.0
	var tile_w := floorf((dock_rect.size.x - inner_pad * 2.0 - tile_gap * float(count - 1)) / float(count))
	for i in count:
		var item: Dictionary = dock_items[i]
		var tx := dock_rect.position.x + inner_pad + float(i) * (tile_w + tile_gap)
		var b := Ink.tile(hud, Rect2(tx, 691, tile_w, 92), item.icon, item.label, item.call, item.tip, 21)
		b.name = item.name
		b.mark = item.mark
		Ink.label(b, str(item.key), Rect2(9, 4, 44, 20), 12, Ink.Fog, HORIZONTAL_ALIGNMENT_LEFT)

	# 6. Matching Right Launch & Service Operations Console
	var ops_rect := Rect2(862, 678, 558, 118)
	Ink.backplate(hud, ops_rect, .95)
	var open_label := "开店营业" if open_hour else "提前营业"
	var open_tip := "夜宵开店营业  N\n" + terms if open_hour else "提前营业  N（收摊后直接结束今天）\n" + terms
	if not s.evening:
		var open_btn := Ink.key(hud, Rect2(880, 694, 212, 86), camp._open_restaurant_check, open_tip, func(b: Button):
			var pressed := b.button_pressed
			var hot := b.is_hovered()
			var bg := Color("e2be7d") if pressed else (Color("fae2b2") if hot else Color("f3d59c"))
			var rim := Color("c9842c") if hot else Color("a87434")
			var st := UI.box(bg, rim, 10, 2 if hot else 1, 1 if pressed else 2)
			b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
			if not pressed:
				b.draw_line(Vector2(12, 2), Vector2(b.size.x - 12, 2), Color("fff9e899"), 1.0)
			var dy := 1.5 if pressed else 0.0
			Ink.text(b, Vector2(10, 17 + dy), "N", 12, Color("6e4a24cc"), 42, HORIZONTAL_ALIGNMENT_LEFT, false)
			UI.Cast.item(b, Vector2(46, 46 + dy), "dinner", 2.95)
			Ink.text(b, Vector2(68, 53 + dy), open_label, 22, Color("4a280a") if hot else Color("2b1b0e"), 132, UI.CENTER, false)
		)
		open_btn.name = "OpenShop"
		UI.swatch(hud, Rect2(1102, 700, 1, 74), Color("8a664258"))
		preload("res://game/screen/first_shift.gd").offer(camp)
		var here_x := roundi(float(surf.player_x))
		var dig_tip := "在当前位置（%d m）下井  Enter" % here_x
		var dive_btn := Ink.key(hud, Rect2(1114, 694, 288, 86), camp._primary, dig_tip, func(b: Button):
			var pressed := b.button_pressed
			var hot := b.is_hovered()
			var bg := Color("d89235") if pressed else (Color("f6be68") if hot else Color("ecaa4d"))
			var rim := Color("b0691c") if hot else Color("8f5518")
			var st := UI.box(bg, rim, 10, 2 if hot else 1, 1 if pressed else 2)
			b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
			if not pressed:
				b.draw_line(Vector2(12, 2), Vector2(b.size.x - 12, 2), Color("fff6daaa"), 1.0)
			var dy := 1.5 if pressed else 0.0
			Ink.text(b, Vector2(10, 17 + dy), "Enter", 12, Color("522d0ecc"), 54, HORIZONTAL_ALIGNMENT_LEFT, false)
			UI.Cast.item(b, Vector2(56, 46 + dy), "drill", 3.15 if hot else 3.0)
			Ink.text(b, Vector2(82, 54 + dy), "在此下井", 25, Color("1a0d04") if hot else Color("241307"), 186, UI.CENTER, false)
		)
		dive_btn.name = "DiveBtn"
	else:
		preload("res://game/screen/first_shift.gd").offer(camp)
		var act := "开店营业" if s.protected_sky else "舱内营业"
		var open_ev := Ink.key(hud, Rect2(882, 694, 518, 86), camp._primary, open_tip, func(b: Button):
			var pressed := b.button_pressed
			var hot := b.is_hovered()
			var bg := Color("e2be7d") if pressed else (Color("fae2b2") if hot else Color("f3d59c"))
			var rim := Color("c9842c") if hot else Color("a87434")
			var st := UI.box(bg, rim, 10, 2 if hot else 1, 1 if pressed else 2)
			b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
			if not pressed:
				b.draw_line(Vector2(12, 2), Vector2(b.size.x - 12, 2), Color("fff9e899"), 1.0)
			var dy := 1.5 if pressed else 0.0
			Ink.text(b, Vector2(12, 17 + dy), "Enter", 12, Color("6e4a24cc"), 54, HORIZONTAL_ALIGNMENT_LEFT, false)
			UI.Cast.item(b, Vector2(174, 46 + dy), "dinner", 3.1)
			Ink.text(b, Vector2(198, 54 + dy), act, 25, Color("4a280a") if hot else Color("2b1b0e"), 200, UI.CENTER, false)
		)
		open_ev.name = "OpenShop"
