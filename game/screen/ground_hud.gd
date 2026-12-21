extends RefCounted
## Minimal surface HUD keeping the planetary panorama clear while surfacing
## current clock, landform zone, ship distance, ATV telemetry, and dig/open actions.
const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const Dial = preload("res://game/ui/instruments.gd")
const SkyMeter = preload("res://game/screen/sky_meter.gd")
const Weather = preload("res://game/food/service_weather.gd")
const Data = preload("res://game/field/records.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const Portrait = preload("res://game/art/robot/wardrobe.png")

static func render(camp) -> void:
	var hud: Control = camp.hud
	var s := Game.s
	var surf := SurfaceWorld.ensure(s, Game.cave_seed())
	var rover := SurfaceWorld.ensure_rover(s)
	var zone := SurfaceWorld.zone_at(float(surf.player_x))
	var near_ship := SurfaceWorld.near_ship(s)
	var dist := SurfaceWorld.ship_distance(s)
	var open_hour := SurfaceWorld.is_open_hour(s)
	var env: Dictionary = Data.db().skies[s.get("climate", 0)]
	var Outfit = preload("res://game/core/outfit.gd")
	var Meals = preload("res://game/core/shore_suppers.gd")
	var Guests = preload("res://game/food/regulars.gd")
	Ink.tint(hud, Rect2(0, 0, 1440, 136), Color("081020d8"))
	Ink.tint(hud, Rect2(0, 626, 1440, 184), Color("070e20ea"), true)

	# 1. Top-left compact status pill (Chef, Day, Planet, Sky Clock)
	Ink.backplate(hud, Rect2(18, 14, 412, 86), .84)
	var h: int = int(s.look)
	var face := Ink.key(hud, Rect2(26, 20, 74, 74), camp.open_device.bind("chef"), "主厨机体  C", func(b):
		var v := Vector2(0, -2 if b.is_hovered() else 0)
		b.draw_texture_rect_region(Portrait, Rect2(Vector2(2, 2) + v, Vector2(70, 68)), Rect2(h % 16 * 128 + 33, h / 16 * 112 + 5, 56, 51))
	)
	face.name = "Profile"
	Ink.label(hud, "第 %d 天" % s.day, Rect2(110, 19, 138, 40), 26)
	var pname := Game.planet_name()
	var day := Ink.link(hud, Rect2(108, 58, 144, 36), "guard" if s.protected_sky else "signal", pname,
		camp.open_device.bind("hangar"), ("故事模式" if s.mode == "story" else "无尽航行") + "\n" + pname,
		Ink.Fog if s.protected_sky else Ink.Pink, 19)
	day.name = "Planet"
	var terms := Weather.caption(int(env.index), s.protected_sky, s.get("world", {}).has("continent"))
	if not s.protected_sky: terms += "\n加装 %d 星币" % int(env.cost)
	var meter := SkyMeter.new()
	meter.conditions = "%s  %s  V\n%s" % [env.name, env.module, terms]
	var forecast := Ink.key(hud, Rect2(256, 16, 168, 82), camp.open_device.bind("hangar"), "", meter.draw_meter)
	forecast.name = "Atmosphere"
	forecast.add_child(meter)

	# 2. Top-center compact objective chip (+ quest ready chip)
	var next: Array = camp._goal()
	var obj_w := clampf(UI.FONT.get_string_size(L10n.t(next[1]), 0, -1, 20).x + 72.0, 190.0, 340.0)
	Ink.backplate(hud, Rect2(444, 18, obj_w, 50), .78)
	var target: Callable = camp.open_device.bind("journey") if next[1].begins_with("黑匣子") else camp.open_book.bind(4)
	if next.size() > 3: target = camp.open_record.bind(next[3])
	Ink.link(hud, Rect2(456, 18, obj_w - 16, 49), next[0], next[1], target, next[2], Ink.Gold, 20).name = "GoalChip"
	var chip_x := 454.0 + obj_w
	if not s.quest.is_empty() and Game.count(s.quest.item) >= s.quest.qty and chip_x < 840.0:
		Ink.backplate(hud, Rect2(chip_x, 18, 112, 50), .78)
		Ink.link(hud, Rect2(chip_x + 10, 18, 98, 49), "journal", "可交付", camp.open_book.bind(4), Game.quest_text(), Ink.Aqua, 19).name = "QuestChip"

	# 3. Top-right resources + Manual + Pause pill
	Ink.backplate(hud, Rect2(918, 14, 504, 64), .84)
	var top := [["coin", str(s.credits), "星币", 2], ["star", str(s.rep), "口碑", 1], ["fuel", "%d/%d" % [s.fuel, s.max_fuel], "星际燃料", 3]]
	var rx := [932, 1076, 1164]
	var rw := [134, 82, 116]
	for i in 3:
		var tab: Array = top[i]
		Ink.link(hud, Rect2(rx[i], 20, rw[i], 52), tab[0], tab[1], camp.open_book.bind(tab[3]), tab[2], Ink.White, 23)
	Dial.key(hud, "book", Rect2(1284, 18, 60, 56), camp._manual, "随船手册  F1", "", "plain", 1.12)
	Dial.key(hud, "pause", Rect2(1352, 18, 60, 56), camp._pause, "暂停  Esc", "", "plain", 1.12)

	# 4. Bottom-left unified icon-first hub dock
	var has_prot := Outfit.enabled(s)
	var pending_comm := 0
	if s.world.has("journey"):
		for item: Dictionary in Game.Commissions.offers(s):
			if item.ready: pending_comm += 1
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
		{"name": "Workshop", "icon": "drill", "label": "工坊", "call": camp.open_book.bind(0), "tip": "工坊与餐厅  Tab\n装备、餐厅、仓库、船坞与日志", "mark": s.new_quest or Game.can_leave()}
	]
	if has_prot:
		dock_items.append({"name": "Protection", "icon": "armor", "label": "防护", "call": camp.open_device.bind("protection"), "tip": "井下防护  U", "mark": prot_ready})
	dock_items.append({"name": "Hangar", "icon": "ship", "label": "飞船", "call": camp.open_device.bind("hangar"), "tip": "星港船坞  V", "mark": not s.protected_sky})
	dock_items.append({"name": "Pack", "icon": "pack", "label": "背包", "call": camp.open_device.bind("pack"), "tip": "随身背包  B", "mark": false})
	var explore_mark: bool = pending_comm > 0 or supper_ready or (Guests.available() and not Guests.pinned().is_empty())
	dock_items.append({"name": "Explore", "icon": "compass", "label": "探索", "call": camp.open_device.bind("explore"), "tip": "探索与档案", "mark": explore_mark})
	var tile_w := 92
	var tile_gap := 4
	var dock_w := dock_items.size() * tile_w + (dock_items.size() - 1) * tile_gap + 22
	Ink.backplate(hud, Rect2(18, 694, dock_w, 96), .86)
	for i in dock_items.size():
		var item: Dictionary = dock_items[i]
		var b := Ink.tile(hud, Rect2(29 + i * (tile_w + tile_gap), 700, tile_w, 84), item.icon, item.label, item.call, item.tip, 19)
		b.name = item.name
		b.mark = item.mark

	# 5. Bottom-center compact Surface Exploration & ATV Telemetry strip
	var bar_x := dock_w + 32.0
	var bar_w := 982.0 - bar_x
	if bar_w >= 260.0:
		var bar := UI.layer(hud, Rect2(bar_x, 698, bar_w, 90))
		Ink.backplate(bar, Rect2(Vector2.ZERO, bar.size), .82, false)
		var clock_str := SurfaceWorld.time_text(int(surf.minutes))
		Ink.label(bar, clock_str, Rect2(14, 8, 86, 32), 23, Ink.Gold if open_hour else Ink.White)
		Ink.label(bar, str(zone.name), Rect2(96, 10, 128, 30), 19, zone.color)
		var ship_tag := "飞船旁" if near_ship else (("← 飞船 %dm" if float(surf.player_x) > 0.0 else "飞船 %dm →") % dist)
		Ink.label(bar, ship_tag, Rect2(bar_w - 146.0, 10, 134.0, 30), 17, Ink.Aqua if near_ship else Ink.Gold, UI.RIGHT)
		if rover.owned:
			var meter_canvas := UI.layer(bar, Rect2(14, 46, bar_w - 28.0, 34))
			meter_canvas.draw.connect(func():
				var w := meter_canvas.size.x
				if rover.broken:
					Ink.pill(meter_canvas, Rect2(0, 2, w, 26), "全地形车已损毁（前往船坞修复/重铸）", Color("f07a72"), 14)
					return
				var tag := "驾驶中 [F 下车]" if rover.mounted else "全地形车 [F]"
				Ink.text(meter_canvas, Vector2(0, 20), tag, 14, Ink.Gold if rover.mounted else Ink.Fog, 126, HORIZONTAL_ALIGNMENT_LEFT, false)
				var hp_pct := clampf(float(rover.hp) / maxf(1.0, float(rover.hp_max)), 0.0, 1.0)
				var fu_pct := clampf(float(rover.fuel) / maxf(1.0, float(rover.fuel_max)), 0.0, 1.0)
				var bx := 130.0
				var bw := maxf(54.0, (w - bx - 16.0) * 0.5)
				# Durability gauge
				meter_canvas.draw_rect(Rect2(bx, 8, bw, 12), Color("0a1424cc"))
				meter_canvas.draw_rect(Rect2(bx + 1, 9, (bw - 2) * hp_pct, 10), Color("5fe3a8") if hp_pct > 0.35 else Color("f07a72"))
				meter_canvas.draw_rect(Rect2(bx, 8, bw, 12), Color("5a849e88"), false, 1.0)
				Ink.text(meter_canvas, Vector2(bx, 20), "耐 %d%%" % roundi(hp_pct * 100.0), 12, Ink.White, bw, UI.CENTER, false)
				# Fuel gauge
				var fx := bx + bw + 12.0
				meter_canvas.draw_rect(Rect2(fx, 8, bw, 12), Color("0a1424cc"))
				meter_canvas.draw_rect(Rect2(fx + 1, 9, (bw - 2) * fu_pct, 10), Color("ffd46b") if fu_pct > 0.25 else Color("f07a72"))
				meter_canvas.draw_rect(Rect2(fx, 8, bw, 12), Color("5a849e88"), false, 1.0)
				Ink.text(meter_canvas, Vector2(fx, 20), "油 %d%%" % roundi(fu_pct * 100.0), 12, Ink.White, bw, UI.CENTER, false)
			)
		else:
			var hint := "A/D 自由探索  E 与居民/商人交互"
			if SurfaceWorld.rover_unlocked(s):
				hint = "A/D 探索  E 交互  船坞可铸造全地形车"
			Ink.label(bar, hint, Rect2(14, 52, bar_w - 28.0, 26), 15, Ink.Fog)

	# 6. Crisp HD interaction prompt pill above the bottom telemetry bar
	if is_instance_valid(camp.view) and not camp.view.nearby.is_empty():
		var prompt_txt := L10n.t(str(camp.view.nearby.get("prompt", "")))
		if not prompt_txt.is_empty():
			var pw := clampf(UI.FONT.get_string_size(prompt_txt, 0, -1, 20).x + 44.0, 220.0, 460.0)
			var cue_btn := Ink.key(hud, Rect2(720.0 - pw * 0.5, 642, pw, 44), camp.interact_surface, prompt_txt, func(b: Button):
				var st := UI.box(Color("0a182ae6"), Ink.Gold, 10, 2)
				st.anti_aliasing = true
				st.corner_detail = 6
				b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
				Ink.text(b, Vector2(0, 29), prompt_txt, 19, Ink.Gold, b.size.x, UI.CENTER, false)
			)
			cue_btn.name = "SurfacePrompt"

	# 7. Bottom-right primary action cluster
	Ink.backplate(hud, Rect2(996, 694, 426, 96), .86)
	var open_label := "19:00 营业" if open_hour else "提前营业"
	if not near_ship:
		open_label = "回船营业"
	var open_tip := ("返回飞船旁即可营业（当前距飞船 %d m）" % dist) if not near_ship else (
		"19:00 自动开店营业  N\n" + terms if open_hour else "提前营业  N（收摊后直接结束今天）\n" + terms)
	if not s.evening:
		Ink.link(hud, Rect2(1010, 708, 152, 68), "dinner", open_label, camp._open_restaurant_check, open_tip, Ink.Aqua if (near_ship and open_hour) else (Ink.White if near_ship else Ink.Fog), 21).name = "OpenShop"
		preload("res://game/screen/first_shift.gd").offer(camp)
		var here_x := roundi(float(surf.player_x))
		var dig_tip := "在当前位置（%s %d m）直接下井  Enter" % [str(zone.name), absi(here_x)]
		Ink.main(hud, Rect2(1174, 705, 234, 74), "drill", "在此下井", camp._primary, dig_tip).name = "DiveBtn"
	else:
		preload("res://game/screen/first_shift.gd").offer(camp)
		var act := ("19:00 营业" if s.protected_sky else "舱内营业") if near_ship else "返回飞船旁"
		Ink.main(hud, Rect2(1014, 705, 394, 74), "dinner" if near_ship else "compass", act, camp._primary, open_tip).name = "OpenShop"
