extends RefCounted
## Clean Ship-Apron Camp HUD:
## - No surface combat HUD or ATV telemetry.
## - Displays day/planet/sky clock, objective chip, resources, icon hub dock,
##   live visiting Caravan/Quest NPC arrival strip, jump/talk/dive controls,
##   and apron-only Dive Here / 19:00 Restaurant Open controls.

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
	if not s.protected_sky:
		terms += "\n加装 %d 星币" % int(env.cost)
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
	if next.size() > 3:
		target = camp.open_record.bind(next[3])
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

	# 5. Bottom-center Ship Apron & Visiting Caravans/Quest NPCs Strip
	var bar_x := dock_w + 32.0
	var bar_w := 982.0 - bar_x
	if bar_w >= 260.0:
		Ink.backplate(hud, Rect2(bar_x, 698, bar_w, 90), .84, false)
		var bar := UI.layer(hud, Rect2(bar_x, 698, bar_w, 90))
		var clock_str := SurfaceWorld.time_text(int(surf.minutes))
		Ink.label(bar, clock_str, Rect2(14, 8, 86, 32), 23, Ink.Gold if open_hour else Ink.White)
		# Active visitors summary on the right of the top row
		var vis_list: Array = camp.visitors_mgr.get("visitors", [])
		var active_names: Array[String] = []
		for v in vis_list:
			var st := str(v.get("state", ""))
			if st in ["entering", "greet", "waiting"]:
				var tag := L10n.t(str(v.name))
				if st == "waiting":
					tag += " %ds" % ceili(float(v.get("wait_left", 0.0)))
				active_names.append(tag)
		if active_names.is_empty():
			Ink.label(bar, "飞船停机坪", Rect2(100, 11, bar_w - 116.0, 28), 18, Ink.Aqua, UI.RIGHT)
		else:
			Ink.label(bar, "   /   ".join(active_names), Rect2(100, 12, bar_w - 116.0, 28), 16, Ink.Gold, UI.RIGHT)
		Ink.label(bar, "A/D 移动   空格 跳跃   E 访问来访者   Enter 飞船旁下井", Rect2(14, 52, bar_w - 28.0, 26), 15, Ink.Fog)

	# 5b. Native 1440x810 HD arrival/farewell speech bubbles above visitors (razor-sharp text!)
	if is_instance_valid(camp.view):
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
				var vy: float = (camp.view._gy(float(v.x), seed_id) - (62.0 if st in ["greet", "waiting"] else 46.0)) * 3.0
				var txt := L10n.t(btxt)
				var a := clampf(bt * 1.4, 0.0, 1.0)
				var tw := UI.FONT.get_string_size(txt, 0, -1, 17).x
				var bw := clampf(tw + 32.0, 160.0, 440.0)
				var bh := 38.0
				var bx := clampf(vx - bw * 0.5, 18.0, 1422.0 - bw)
				var by := vy - bh
				var box := UI.box(Color(0.05, 0.09, 0.16, 0.92 * a), Color(0.62, 0.84, 0.95, 0.78 * a), 9, 2)
				box.anti_aliasing = true
				box.corner_detail = 6
				bubble_layer.draw_style_box(box, Rect2(bx, by, bw, bh))
				var tx := clampf(vx, bx + 20.0, bx + bw - 20.0)
				bubble_layer.draw_colored_polygon(
					PackedVector2Array([Vector2(tx - 8.0, by + bh - 1.0), Vector2(tx + 8.0, by + bh - 1.0), Vector2(tx, by + bh + 9.0)]),
					Color(0.05, 0.09, 0.16, 0.92 * a)
				)
				bubble_layer.draw_string(UI.FONT, Vector2(bx + 14.0, by + 26.0), txt, HORIZONTAL_ALIGNMENT_CENTER, bw - 28.0, 17, Color(0.98, 0.95, 0.86, a))
		)

	# 6. Crisp HD interaction prompt pill above the bottom bar
	if is_instance_valid(camp.view) and not camp.view.nearby.is_empty():
		var prompt_txt := SurfaceWorld.prompt_for_visitor(camp.view.nearby)
		if not prompt_txt.is_empty():
			var pw := clampf(UI.FONT.get_string_size(prompt_txt, 0, -1, 20).x + 48.0, 230.0, 460.0)
			var cue_btn := Ink.key(hud, Rect2(720.0 - pw * 0.5, 642, pw, 44), camp.interact_surface, prompt_txt, func(b: Button):
				var st := UI.box(Color("0a182ae6"), Ink.Gold, 10, 2)
				st.anti_aliasing = true
				st.corner_detail = 6
				b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
				Ink.text(b, Vector2(0, 29), prompt_txt, 19, Ink.Gold, b.size.x, UI.CENTER, false)
			)
			cue_btn.name = "SurfacePrompt"

	# 7. Bottom-right primary action cluster (19:00 Restaurant Open + Apron Dive Here)
	Ink.backplate(hud, Rect2(996, 694, 426, 96), .86)
	var open_label := "19:00 营业" if open_hour else "提前营业"
	var open_tip := "19:00 自动开店营业  N\n" + terms if open_hour else "提前营业  N（收摊后直接结束今天）\n" + terms
	if not s.evening:
		Ink.link(hud, Rect2(1010, 708, 152, 68), "dinner", open_label, camp._open_restaurant_check, open_tip, Ink.Aqua if open_hour else Ink.White, 21).name = "OpenShop"
		preload("res://game/screen/first_shift.gd").offer(camp)
		var here_x := roundi(float(surf.player_x))
		var dig_tip := "在飞船周围当前位置（%d m）下井  Enter" % here_x
		Ink.main(hud, Rect2(1174, 705, 234, 74), "drill", "在此下井", camp._primary, dig_tip).name = "DiveBtn"
	else:
		preload("res://game/screen/first_shift.gd").offer(camp)
		var act := "19:00 营业" if s.protected_sky else "舱内营业"
		Ink.main(hud, Rect2(1014, 705, 394, 74), "dinner", act, camp._primary, open_tip).name = "OpenShop"
