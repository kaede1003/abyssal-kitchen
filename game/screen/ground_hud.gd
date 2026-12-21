extends RefCounted
## Dual-mode planetary surface HUD:
## - Inside ship safe apron (|x| <= 12m): clean camp/prep dock & restaurant controls.
## - Outside ship safe apron (|x| > 12m): switches automatically to the Surface Combat HUD
##   (HP vitals, weapon/ammo belt, quick medkit/bomb slots, target HP bar, and tactical strip).
const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const Dial = preload("res://game/ui/instruments.gd")
const SkyMeter = preload("res://game/screen/sky_meter.gd")
const Weather = preload("res://game/food/service_weather.gd")
const Data = preload("res://game/field/records.gd")
const SurfaceWorld = preload("res://game/world/surface_world.gd")
const Arsenal = preload("res://game/world/arsenal.gd")
const Cast = preload("res://game/art/cast.gd")
const Portrait = preload("res://game/art/robot/wardrobe.png")

static func render(camp) -> void:
	var s := Game.s
	var near_ship := SurfaceWorld.near_ship(s)
	if not near_ship:
		_render_combat_hud(camp)
	else:
		_render_camp_hud(camp)


static func _render_combat_hud(camp) -> void:
	var hud: Control = camp.hud
	var s := Game.s
	var surf := SurfaceWorld.ensure(s, Game.cave_seed())
	var rover := SurfaceWorld.ensure_rover(s)
	var zone := SurfaceWorld.zone_at(float(surf.player_x))
	var dist := SurfaceWorld.ship_distance(s)
	var open_hour := SurfaceWorld.is_open_hour(s)
	var combat = camp.combat
	var weapon_id := str(s.get("weapon", "blade"))
	var sidearm_id := Arsenal.spare(s)
	var w_rank := Arsenal.level(s, weapon_id)
	var w_name := str(Arsenal.LABELS.get(weapon_id, weapon_id))
	var w_tint: Color = Arsenal.TINT.get(weapon_id, Ink.Gold)
	var mag_txt := Arsenal.Magazines.counter(s, weapon_id)
	var ammo_text := "∞" if mag_txt.is_empty() else mag_txt

	Ink.tint(hud, Rect2(0, 0, 1440, 128), Color("0a0d1acc"))
	Ink.tint(hud, Rect2(0, 650, 1440, 160), Color("070c1ae4"), true)

	# 1. Top-Left Combat Weapon & Supply Belt (Q swap, 1 medkit, 3 bomb)
	Ink.backplate(hud, Rect2(18, 14, 472, 86), .88)
	var wep_btn := Ink.key(hud, Rect2(26, 20, 224, 74), camp._combat_swap_weapon,
		"%s Lv.%d\n右键 / K 攻击  ·  Q 切换副武器 (%s)" % [w_name, w_rank, str(Arsenal.LABELS.get(sidearm_id, sidearm_id))],
		func(b: Button):
			var st := UI.box(Color("102238ee"), w_tint, 10, 2)
			b.draw_style_box(st, Rect2(Vector2.ZERO, b.size))
			Cast.item(b, Vector2(32, 37), weapon_id, 2.45)
			Ink.text(b, Vector2(60, 29), w_name, 19, Ink.White, 156, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(b, Vector2(60, 56), "Lv.%d  %s" % [w_rank, ammo_text], 15, w_tint, 120, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.pill(b, Rect2(186, 44, 30, 22), "Q", Ink.Gold, 12)
	)
	wep_btn.name = "CombatWeapon"

	# Quick Supply Slot [1] Medkit & [3] Bomb
	var supplies: Dictionary = s.get("consumables", {})
	var slot_defs := [
		["med", "1", "医疗包", int(supplies.get("med", 0)), Color("68e8a8")],
		["bomb", "3", "爆破弹", int(supplies.get("bomb", 0)), Color("ffb85c")]
	]
	for i in slot_defs.size():
		var sd: Array = slot_defs[i]
		var sid: String = sd[0]
		var key_lbl: String = sd[1]
		var sname: String = sd[2]
		var qty: int = sd[3]
		var scol: Color = sd[4]
		var sx := 258 + i * 112
		var sb := Ink.key(hud, Rect2(sx, 20, 106, 74), camp._combat_use_supply.bind(sid),
			"%s ×%d  [%s]" % [sname, qty, key_lbl],
			func(b: Button):
				var bc := scol if qty > 0 else Color("4a5a70")
				b.draw_style_box(UI.box(Color("0e1b2ee6"), bc, 10, 1), Rect2(Vector2.ZERO, b.size))
				Cast.item(b, Vector2(24, 39), sid, 2.05)
				Ink.text(b, Vector2(44, 36), "×%d" % qty, 19, Ink.White if qty > 0 else Ink.Fog, 48, HORIZONTAL_ALIGNMENT_LEFT, false)
				Ink.text(b, Vector2(44, 59), sname, 13, scol if qty > 0 else Ink.Fog, 56, HORIZONTAL_ALIGNMENT_LEFT, false)
				Ink.pill(b, Rect2(76, 5, 24, 18), key_lbl, Ink.Gold if qty > 0 else Ink.Fog, 12)
		)
		sb.name = "CombatSupply_" + sid

	# 2. Top-Center Combat Zone Header OR Active Enemy Target Health Bar
	var tgt: Dictionary = combat.active_target() if combat != null else {}
	if not tgt.is_empty():
		Ink.backplate(hud, Rect2(506, 16, 430, 76), .88)
		var bar := UI.layer(hud, Rect2(506, 16, 430, 76))
		bar.name = "CombatTargetBar"
		bar.draw.connect(func():
			var t_hp := float(tgt.hp)
			var t_max := maxf(1.0, float(tgt.hp_max))
			var pct := clampf(t_hp / t_max, 0.0, 1.0)
			Ink.text(bar, Vector2(18, 29), "⚔ " + L10n.t(str(tgt.name)), 20, Color("ff9e7d"), 246, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(bar, Vector2(266, 29), "%d / %d" % [ceili(t_hp), roundi(t_max)], 18, Ink.Gold, 146, UI.RIGHT, false)
			bar.draw_rect(Rect2(18, 42, 394, 18), Color("0a111ee0"))
			bar.draw_rect(Rect2(20, 44, 390.0 * pct, 14), Color("e85d4c"))
			bar.draw_rect(Rect2(20, 44, 390.0 * pct, 5), Color("ff9d82"), true)
			bar.draw_rect(Rect2(18, 42, 394, 18), Color("ff9c7a99"), false, 1.5)
		)
	else:
		Ink.backplate(hud, Rect2(512, 18, 416, 56), .86)
		var zbar := UI.layer(hud, Rect2(512, 18, 416, 56))
		zbar.name = "CombatZoneBanner"
		zbar.draw.connect(func():
			var clock_str := SurfaceWorld.time_text(int(surf.minutes))
			Ink.text(zbar, Vector2(18, 35), "⚔ " + L10n.t("野外作战") + " · " + L10n.t(str(zone.name)), 19, zone.color, 270, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(zbar, Vector2(288, 35), clock_str, 20, Ink.Gold if open_hour else Ink.White, 110, UI.RIGHT, false)
		)

	# 3. Top-Right Combat Vitals (HP Gauge + Chef Portrait + Pack + Pause)
	Ink.backplate(hud, Rect2(952, 14, 470, 86), .88)
	var vitals := UI.layer(hud, Rect2(952, 14, 470, 86))
	vitals.name = "CombatVitals"
	var hp_val := float(combat.hp) if combat != null else 100.0
	var hp_max := maxf(1.0, float(combat.hp_max) if combat != null else 100.0)
	var trail_val := float(combat.trail_hp) if combat != null else hp_val
	var h: int = int(s.look)
	vitals.draw.connect(func():
		var pct := clampf(hp_val / hp_max, 0.0, 1.0)
		var t_pct := clampf(trail_val / hp_max, 0.0, 1.0)
		Ink.text(vitals, Vector2(18, 26), "机体生命", 15, Ink.Fog, 120, HORIZONTAL_ALIGNMENT_LEFT, false)
		Ink.text(vitals, Vector2(130, 26), "%d / %d" % [ceili(hp_val), roundi(hp_max)], 18, Ink.White if pct > 0.3 else Color("ff7a7a"), 134, UI.RIGHT, false)
		vitals.draw_rect(Rect2(18, 34, 246, 20), Color("091220e8"))
		vitals.draw_rect(Rect2(20, 36, 242.0 * t_pct, 16), Color("d96b6b88"))
		var fill_col := Color("59e09b") if pct > 0.45 else (Color("f5b953") if pct > 0.22 else Color("f05b5b"))
		vitals.draw_rect(Rect2(20, 36, 242.0 * pct, 16), fill_col)
		vitals.draw_rect(Rect2(20, 36, 242.0 * pct, 5), fill_col.lightened(0.28))
		vitals.draw_rect(Rect2(18, 34, 246, 20), Color("70a4c4bb"), false, 1.5)
		var ship_tag := ("← %s %dm" if float(surf.player_x) > 0.0 else "%s %dm →") % [L10n.t("飞船安全区"), dist]
		Ink.text(vitals, Vector2(18, 74), ship_tag, 15, Ink.Aqua, 248, HORIZONTAL_ALIGNMENT_LEFT, false)
	)
	var face := Ink.key(hud, Rect2(1228, 20, 62, 68), camp.open_device.bind("chef"), "主厨机体  C", func(b):
		b.draw_texture_rect_region(Portrait, Rect2(Vector2(2, 2), Vector2(58, 62)), Rect2(h % 16 * 128 + 33, h / 16 * 112 + 5, 56, 51))
	)
	face.name = "Profile"
	Dial.key(hud, "pack", Rect2(1296, 22, 56, 56), camp.open_device.bind("pack"), "随身背包  B", "", "plain", 1.05).name = "Pack"
	Dial.key(hud, "pause", Rect2(1358, 22, 56, 56), camp._pause, "暂停  Esc", "", "plain", 1.05)

	# 4. Crisp HD interaction prompt pill above the bottom bar
	_render_prompt_pill(camp, hud)

	# 5. Bottom Compact Combat Controls + ATV Telemetry + Dive Here
	var bar := UI.layer(hud, Rect2(18, 704, 1024, 86))
	Ink.backplate(bar, Rect2(Vector2.ZERO, bar.size), .84, false)
	Ink.label(bar, "A/D 移动   空格 跳跃   右键/K 攻击   Q 切武   R 装填   E 交互/砍树   1 治疗   3 爆破", Rect2(16, 10, 992, 28), 16, Ink.White)
	if rover.owned:
		var meter_canvas := UI.layer(bar, Rect2(16, 44, 992, 34))
		meter_canvas.draw.connect(func():
			var w := meter_canvas.size.x
			if rover.broken:
				Ink.pill(meter_canvas, Rect2(0, 2, 420, 26), "全地形车已损毁（回飞船船坞修复/重铸）", Color("f07a72"), 14)
				return
			var tag := "驾驶中 [F 下车]" if rover.mounted else "全地形车 [F]"
			Ink.text(meter_canvas, Vector2(0, 20), tag, 14, Ink.Gold if rover.mounted else Ink.Fog, 148, HORIZONTAL_ALIGNMENT_LEFT, false)
			var hp_pct := clampf(float(rover.hp) / maxf(1.0, float(rover.hp_max)), 0.0, 1.0)
			var fu_pct := clampf(float(rover.fuel) / maxf(1.0, float(rover.fuel_max)), 0.0, 1.0)
			var bx := 156.0
			var bw := 220.0
			meter_canvas.draw_rect(Rect2(bx, 8, bw, 12), Color("0a1424cc"))
			meter_canvas.draw_rect(Rect2(bx + 1, 9, (bw - 2) * hp_pct, 10), Color("5fe3a8") if hp_pct > 0.35 else Color("f07a72"))
			meter_canvas.draw_rect(Rect2(bx, 8, bw, 12), Color("5a849e88"), false, 1.0)
			Ink.text(meter_canvas, Vector2(bx, 20), "耐 %d%%" % roundi(hp_pct * 100.0), 12, Ink.White, bw, UI.CENTER, false)
			var fx := bx + bw + 18.0
			meter_canvas.draw_rect(Rect2(fx, 8, bw, 12), Color("0a1424cc"))
			meter_canvas.draw_rect(Rect2(fx + 1, 9, (bw - 2) * fu_pct, 10), Color("ffd46b") if fu_pct > 0.25 else Color("f07a72"))
			meter_canvas.draw_rect(Rect2(fx, 8, bw, 12), Color("5a849e88"), false, 1.0)
			Ink.text(meter_canvas, Vector2(fx, 20), "油 %d%%" % roundi(fu_pct * 100.0), 12, Ink.White, bw, UI.CENTER, false)
			Ink.text(meter_canvas, Vector2(fx + bw + 24.0, 20), "星币 %d" % s.credits, 15, Ink.Gold, w - (fx + bw + 24.0), UI.RIGHT, false)
		)
	else:
		Ink.label(bar, "返回飞船 12m 内自动回血并切回营地   ·   星币 %d" % s.credits, Rect2(16, 48, 992, 26), 15, Ink.Aqua)

	# Bottom-right primary action (Dive Here / Return to Ship)
	Ink.backplate(hud, Rect2(1056, 700, 366, 90), .86)
	if not s.evening:
		var here_x := roundi(float(surf.player_x))
		var dig_tip := "在当前位置（%s %d m）直接下井  Enter" % [str(zone.name), absi(here_x)]
		Ink.main(hud, Rect2(1070, 709, 338, 72), "drill", "在此下井", camp._primary, dig_tip).name = "DiveBtn"
	else:
		var open_tip := "返回飞船旁即可营业（当前距飞船 %d m）" % dist
		Ink.main(hud, Rect2(1070, 709, 338, 72), "compass", "返回飞船旁", camp._primary, open_tip).name = "OpenShop"


static func _render_prompt_pill(camp, hud: Control) -> void:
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


static func _render_camp_hud(camp) -> void:
	var hud: Control = camp.hud
	var s := Game.s
	var surf := SurfaceWorld.ensure(s, Game.cave_seed())
	var rover := SurfaceWorld.ensure_rover(s)
	var zone := SurfaceWorld.zone_at(float(surf.player_x))
	var near_ship := true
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
		Ink.label(bar, "飞船安全区", Rect2(bar_w - 146.0, 10, 134.0, 30), 17, Ink.Aqua, UI.RIGHT)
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
				meter_canvas.draw_rect(Rect2(bx, 8, bw, 12), Color("0a1424cc"))
				meter_canvas.draw_rect(Rect2(bx + 1, 9, (bw - 2) * hp_pct, 10), Color("5fe3a8") if hp_pct > 0.35 else Color("f07a72"))
				meter_canvas.draw_rect(Rect2(bx, 8, bw, 12), Color("5a849e88"), false, 1.0)
				Ink.text(meter_canvas, Vector2(bx, 20), "耐 %d%%" % roundi(hp_pct * 100.0), 12, Ink.White, bw, UI.CENTER, false)
				var fx := bx + bw + 12.0
				meter_canvas.draw_rect(Rect2(fx, 8, bw, 12), Color("0a1424cc"))
				meter_canvas.draw_rect(Rect2(fx + 1, 9, (bw - 2) * fu_pct, 10), Color("ffd46b") if fu_pct > 0.25 else Color("f07a72"))
				meter_canvas.draw_rect(Rect2(fx, 8, bw, 12), Color("5a849e88"), false, 1.0)
				Ink.text(meter_canvas, Vector2(fx, 20), "油 %d%%" % roundi(fu_pct * 100.0), 12, Ink.White, bw, UI.CENTER, false)
			)
		else:
			var hint := "A/D 探索（离开飞船切入战斗） E 对话"
			if SurfaceWorld.rover_unlocked(s):
				hint = "A/D 离开飞船即战斗  船坞可铸全地形车"
			Ink.label(bar, hint, Rect2(14, 52, bar_w - 28.0, 26), 15, Ink.Fog)

	# 6. Crisp HD interaction prompt pill above the bottom telemetry bar
	_render_prompt_pill(camp, hud)

	# 7. Bottom-right primary action cluster
	Ink.backplate(hud, Rect2(996, 694, 426, 96), .86)
	var open_label := "19:00 营业" if open_hour else "提前营业"
	var open_tip := "19:00 自动开店营业  N\n" + terms if open_hour else "提前营业  N（收摊后直接结束今天）\n" + terms
	if not s.evening:
		Ink.link(hud, Rect2(1010, 708, 152, 68), "dinner", open_label, camp._open_restaurant_check, open_tip, Ink.Aqua if (near_ship and open_hour) else Ink.White, 21).name = "OpenShop"
		preload("res://game/screen/first_shift.gd").offer(camp)
		var here_x := roundi(float(surf.player_x))
		var dig_tip := "在当前位置（%s %d m）直接下井  Enter" % [str(zone.name), absi(here_x)]
		Ink.main(hud, Rect2(1174, 705, 234, 74), "drill", "在此下井", camp._primary, dig_tip).name = "DiveBtn"
	else:
		preload("res://game/screen/first_shift.gd").offer(camp)
		var act := "19:00 营业" if s.protected_sky else "舱内营业"
		Ink.main(hud, Rect2(1014, 705, 394, 74), "dinner", act, camp._primary, open_tip).name = "OpenShop"
