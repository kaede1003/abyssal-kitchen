extends RefCounted
## Orchestrates Story Mode comic cutscenes (ch1_call, ch2_rope_lv2, ch3_ancient_gate, ch4_finale),
## first-time Camp & Dive spotlight tutorials, and Camp Story Commission turn-in UX.

const UI = preload("res://game/ui/ui.gd")
const Ink = preload("res://game/ui/breeze.gd")
const StoryComic = preload("res://game/ui/story_comic.gd")
const TutorialMask = preload("res://game/ui/tutorial_mask.gd")
const Commissions = preload("res://game/core/commissions.gd")
const Strata = preload("res://game/core/strata.gd")
const Demo = preload("res://game/core/demo.gd")


static func suppressed() -> bool:
	return not OS.get_environment("ABYSSAL_SKIP_INTRO").strip_edges().is_empty()


static func comic_seen(comic_id: String) -> bool:
	return comic_id in Game.s.get("comics_seen", [])


static func mark_comic_seen(comic_id: String) -> void:
	var seen: Array = Game.s.get_or_add("comics_seen", [])
	if comic_id not in seen:
		seen.append(comic_id)
		Game.save_game()


static func camp_tutorial_steps() -> Array:
	return [
		{
			"title": "营地移动与来访专员",
			"body": "按 A / D 在飞船停机坪左右移动，空格跳跃。靠近来访商队或委托专员按 E 即可交易或交付主线委托！",
			"target_node": "",
			"target_rect": Rect2(350, 286, 740, 380),
		},
		{
			"title": "在此下井探索",
			"body": "按 Enter 或点击「在此下井」即可在当前位置开井下潜，充分探索地下洞窟、采集矿石与食材提升地层探索度。",
			"target_node": "DiveBtn",
			"target_rect": Rect2(1106, 686, 304, 102),
		},
		{
			"title": "工坊装备与主线蓝图",
			"body": "按 Tab 打开工坊：强化牵引绳、武器并镶嵌元素宝石；完成老友机械师主线委托即可逐级解锁更深抗压罩与牵引绳。",
			"target_node": "Workshop",
			"target_rect": Rect2(26, 683, 167, 108),
		},
		{
			"title": "井下抗压与环境防护",
			"body": "按 U 打开井下防护：打造深层抗压罩抵御深层岩压解锁更深地层，并装配面具、避雷针与隔热甲应对险恶环境。",
			"target_node": "Protection",
			"target_rect": Rect2(187, 683, 167, 108),
		},
		{
			"title": "夜间餐厅营业与菜品熟练度",
			"body": "返航后按 N 或点击「开店营业」招待食客赚取星币与星酵！反复烹饪可提升菜品熟练度 Lv1–Lv5 提高售价与小费。",
			"target_node": "OpenShop",
			"target_rect": Rect2(872, 686, 228, 102),
		},
	]


static func dive_tutorial_steps() -> Array:
	return [
		{
			"title": "井下移动与手动钻挖",
			"body": "按 A / D 左右移动，空格跳跃，W 启动喷气背包；按住 J（或左键）朝方向手动钻挖岩层与闪光矿脉。",
			"target_node": "",
			"target_rect": Rect2(520, 204, 400, 238),
		},
		{
			"title": "战斗、切换与宝石连携",
			"body": "按 K（或右键）使用热能刃或脉冲枪击退洞穴生物，按 Q 切换主副武器，善用宝石连携攻克深层强敌。",
			"target_node": "",
			"target_rect": Rect2(526, 708, 388, 92),
		},
		{
			"title": "氧气警戒与绞盘返航",
			"body": "时刻留意左上角氧气与耐久！背包满载或氧气告急时，随时按住 R 启动绞盘自动返航回船。",
			"target_node": "",
			"target_rect": Rect2(8, 8, 400, 96),
		},
	]


static func show_comic(camp, comic_id: String, on_done: Callable = Callable()) -> Control:
	if not is_instance_valid(camp):
		return null
	if str(Game.s.get("pending_comic", "")) == comic_id:
		Game.s.erase("pending_comic")
	camp._held_left = false
	camp._held_right = false
	camp._teardown_overlay(false)
	camp.nav_stack.clear()
	var comic := StoryComic.new()
	comic.setup(comic_id)
	camp.overlay = comic
	camp.modal_id = "story_comic"
	var host: Node = camp.get_parent()
	if is_instance_valid(host) and host.has_method("clear_active_toast"):
		host.clear_active_toast()
	if is_instance_valid(camp.hud):
		camp.hud.visible = false
	UI.place(camp, comic, UI.RECT, Control.MOUSE_FILTER_STOP)
	comic.finished.connect(func(_cid: String):
		if is_instance_valid(camp):
			camp._teardown_overlay(false)
			camp.modal_id = ""
			camp.rebuild()
		if on_done.is_valid():
			on_done.call()
	, CONNECT_ONE_SHOT)
	Sound.fx("open")
	return comic


static func show_camp_tutorial(camp) -> Control:
	if not is_instance_valid(camp):
		return null
	camp._held_left = false
	camp._held_right = false
	camp._teardown_overlay(false)
	camp.nav_stack.clear()
	var mask := TutorialMask.new()
	mask.setup(camp_tutorial_steps(), camp.hud if is_instance_valid(camp.hud) else camp)
	camp.overlay = mask
	camp.modal_id = "tutorial_mask"
	# Keep Camp HUD visible beneath the spotlight cutout so buttons shine through!
	if is_instance_valid(camp.hud):
		camp.hud.visible = true
	UI.place(camp, mask, UI.RECT, Control.MOUSE_FILTER_STOP)
	mask.completed.connect(func(_skipped: bool):
		Game.s.tutorial_done = true
		Game.save_game()
		if is_instance_valid(camp):
			camp._teardown_overlay(false)
			camp.modal_id = ""
			camp.rebuild()
	, CONNECT_ONE_SHOT)
	return mask


static func maybe_show_dive_tutorial(parent: Control) -> Control:
	if not is_instance_valid(parent) or suppressed():
		return null
	if str(Game.s.get("mode", "")) != "story":
		return null
	if bool(Game.s.get("dive_tutorial_done", false)) or not bool(Game.settings.get("hints", true)):
		return null
	var existing := parent.get_node_or_null("TutorialMask")
	if is_instance_valid(existing):
		return existing
	var mask := TutorialMask.new()
	mask.setup(dive_tutorial_steps(), parent)
	UI.place(parent, mask, UI.RECT, Control.MOUSE_FILTER_STOP)
	mask.completed.connect(func(_skipped: bool):
		Game.s.dive_tutorial_done = true
		Game.save_game()
		if is_instance_valid(mask):
			mask.queue_free()
	, CONNECT_ONE_SHOT)
	return mask


static func maybe_trigger_story_comics(camp) -> bool:
	return check_camp_triggers(camp)


static func check_camp_triggers(camp) -> bool:
	if not is_instance_valid(camp) or is_instance_valid(camp.overlay):
		return false
	if str(Game.s.get("mode", "")) != "story":
		return false
	if suppressed():
		return false

	# 0. Queued comic from story quest turn-in or farewell banquet shift close
	var pending := str(Game.s.get("pending_comic", ""))
	if not pending.is_empty():
		Game.s.erase("pending_comic")
		if not comic_seen(pending):
			show_comic(camp, pending)
			return true

	# 1. Day 1 intro comic -> seamlessly chain into first-time camp spotlight tutorial
	if int(Game.s.get("day", 1)) == 1 and not comic_seen("ch1_call"):
		show_comic(camp, "ch1_call", func():
			if is_instance_valid(camp) and not bool(Game.s.get("tutorial_done", false)) and bool(Game.settings.get("hints", true)) and not suppressed():
				show_camp_tutorial(camp)
		)
		return true

	if int(Game.s.get("day", 1)) == 1 and not bool(Game.s.get("tutorial_done", false)) and bool(Game.settings.get("hints", true)):
		show_camp_tutorial(camp)
		return true

	# 2. Rope Lv2 unlocked comic
	if Game.story_quest_done("story_rope_lv2") and not comic_seen("ch2_rope_lv2"):
		show_comic(camp, "ch2_rope_lv2")
		return true

	# Demo Mode: stop before S3-S5 comics and trigger Demo Finale ceremony when queued
	if Demo.is_demo():
		if bool(Game.s.get("pending_demo_finale", false)) and Demo.can_trigger_finale(Game.s):
			Game.s.erase("pending_demo_finale")
			Game.menu_requested.emit("demo_finale")
			return true
		return false

	# 3. Sanctum Seals comic on story_s4_sanctum completion
	if Game.story_quest_done("story_s4_sanctum") and not comic_seen("ch5_sanctum_seals"):
		show_comic(camp, "ch5_sanctum_seals")
		return true

	# 4. Deep strata Ancient Gate discovery comic (story_s5_altars, story_rope_lv4, or deepest >= 650m)
	var deepest_m := Game.depth_meters(int(Game.s.get("stats", {}).get("deepest", 0)))
	if (Game.story_quest_done("story_s5_altars") or Game.story_quest_done("story_rope_lv4") or deepest_m >= 650) and not comic_seen("ch3_ancient_gate"):
		show_comic(camp, "ch3_ancient_gate")
		return true

	# 5. Finale comic on Sanctum Boss defeat, story_s5_guardian, or full ship repair
	if (Game.story_quest_done("story_s5_guardian") or bool(Game.s.get("boss_dead", false)) or int(Game.s.get("repaired", 0)) >= 3) and not comic_seen("ch4_finale"):
		show_comic(camp, "ch4_finale")
		return true

	# 6. Farewell Banquet epilogue comic on story_s5_banquet or farewell_banquet shift completion
	if (Game.story_quest_done("story_s5_banquet") or bool(Game.s.get("farewell_banquet_done", false))) and not comic_seen("ch6_farewell_banquet"):
		show_comic(camp, "ch6_farewell_banquet")
		return true

	return false


static func try_npc_story_turn_in(camp, visitor: Dictionary) -> bool:
	if str(Game.s.get("mode", "")) != "story":
		return false
	if str(visitor.get("role", "")) != "quest":
		return false
	var ready_qid := Commissions.next_ready_story_quest(Game.s)
	if ready_qid.is_empty():
		return false
	if not Game.deliver_story_quest(ready_qid):
		return false
	if is_instance_valid(camp):
		camp.rebuild()
		var spec: Dictionary = Game.Catalog.STORY_QUESTS.get(ready_qid, {})
		var cid := str(spec.get("comic", ""))
		if not cid.is_empty() and not comic_seen(cid) and not suppressed():
			show_comic(camp, cid)
		elif Demo.is_demo() and bool(Game.s.get("pending_demo_finale", false)):
			check_camp_triggers(camp)
	return true


static func open_story_quest_dialog(camp, qid: String = "") -> Control:
	if not is_instance_valid(camp):
		return null
	var target_id := qid
	if target_id.is_empty():
		var active := Commissions.next_active_story_quest(Game.s)
		if active.is_empty():
			return null
		target_id = str(active.key)
	var offers := Commissions.story_offers(Game.s)
	var entry: Dictionary = {}
	for row in offers:
		if str(row.key) == target_id:
			entry = row
			break
	if entry.is_empty():
		return null

	camp._held_left = false
	camp._held_right = false
	camp._teardown_overlay(false)
	camp.nav_stack.clear()

	var box := UI.layer(camp, UI.RECT, true)
	box.name = "StoryQuestModal"
	camp.overlay = box
	camp.modal_id = "story_quest"
	if is_instance_valid(camp.hud):
		camp.hud.visible = false

	UI.swatch(box, UI.RECT, Color("160e07c4"))
	var panel := UI.layer(box, Rect2(315, 148, 810, 514))
	Ink.backplate(panel, Rect2(Vector2.ZERO, panel.size), 0.96)
	var gear_kind := str(entry.get("gear", ""))
	var icon_id := "armor" if gear_kind == "bit" else ("rope" if gear_kind == "rope" else ("core" if target_id == "story_s5_guardian" else ("star" if target_id == "story_s5_banquet" else "journal")))
	UI.icon(panel, icon_id, Vector2(58, 56), 3.6)
	UI.label(panel, str(entry.title), Rect2(98, 28, 480, 46), 30, Ink.Gold)
	UI.label(panel, str(entry.client), Rect2(582, 36, 192, 36), 18, Ink.Aqua, UI.RIGHT)
	UI.swatch(panel, Rect2(34, 94, 742, 2), Color("7d583066"))
	UI.paragraph(panel, str(entry.desc), Rect2(38, 110, 734, 86), 19, Ink.White)

	# Stratum Exploration % Progress Bar (30%–70% exploration pacing)
	var stratum_id := int(entry.get("stratum", 1))
	var stratum_name := str(entry.get("stratum_name", Strata.layer_info(stratum_id).name))
	var exp_pct := int(entry.get("explore_pct", Strata.stratum_pct(Game.s, stratum_id)))
	var min_exp := int(entry.get("min_explore_pct", 0))
	var exp_ok := bool(entry.get("explore_ok", exp_pct >= min_exp))
	var exp_header := "S%d %s  ·  %s %d%% / %d%%" % [stratum_id, L10n.t(stratum_name), L10n.t("探索度"), exp_pct, min_exp]
	UI.label(panel, exp_header, Rect2(38, 204, 734, 30), 18, Ink.Aqua if exp_ok else Ink.Gold)
	var meter := UI.layer(panel, Rect2(38, 240, 734, 18))
	meter.draw.connect(func():
		var track := Rect2(0, 2, 734, 14)
		meter.draw_style_box(UI.box(Color("e6d4ae"), Color("6e4e2d"), 6, 1), track)
		var fill_w := clampf(float(exp_pct) / 100.0, 0.0, 1.0) * (track.size.x - 4.0)
		if fill_w > 1.0:
			var fcol := Color("16695e") if exp_ok else Color("c47514")
			meter.draw_style_box(UI.box(fcol, Color.TRANSPARENT, 4, 0), Rect2(2, 4, maxf(6.0, fill_w), 10))
		if min_exp > 0 and min_exp < 100:
			var tx := 2.0 + (track.size.x - 4.0) * float(min_exp) / 100.0
			meter.draw_line(Vector2(tx, 0), Vector2(tx, 18), Color("2b1b0e"), 2.0, true)
	)

	var deepest_m := Game.depth_meters(int(Game.s.get("stats", {}).get("deepest", 0)))
	var min_d := int(entry.min_depth_m)
	var depth_line := (L10n.t("探索深度要求") + "：%d m / %d m") % [deepest_m, min_d] if min_d > 0 else (L10n.t("当前最深") + "：%d m") % deepest_m
	UI.label(panel, depth_line, Rect2(38, 274, 734, 34), 18, Ink.Aqua if bool(entry.depth_ok) else Ink.Pink)

	var req_parts := PackedStringArray()
	var cost: Dictionary = entry.cost
	for item_id in cost:
		req_parts.append("%s %d/%d" % [L10n.t(Game.item_name(item_id)), Game.count(item_id), int(cost[item_id])])
	var cost_summary := "   ".join(req_parts) if not req_parts.is_empty() else L10n.t("无需材料（达成剧情条件即可交付）")
	UI.label(panel, L10n.t("需求样本") + "：" + cost_summary, Rect2(38, 314, 734, 34), 18, Ink.Aqua if bool(entry.items_ok) else Ink.Gold)
	var unlock_text := str(entry.get("unlock_label", ""))
	if unlock_text.is_empty():
		unlock_text = "%s Lv%d" % [L10n.t("牵引绳"), int(entry.target_level)]
	else:
		unlock_text = L10n.t(unlock_text)
	var req_disc_line := ""
	if (not bool(entry.get("disc_ok", true)) or not bool(entry.get("repaired_ok", true))) and not str(entry.get("disc_hint", "")).is_empty():
		req_disc_line = "   ·   " + L10n.t(str(entry.get("disc_hint", "")))
	UI.label(panel, L10n.t("解锁奖励") + "：+%d %s   ·   %s%s" % [int(entry.reward_credits), L10n.t("星币"), unlock_text, req_disc_line], Rect2(38, 354, 734, 36), 18, Ink.Pink if not req_disc_line.is_empty() else Ink.Gold)

	var btn_close := UI.button(panel, "稍后再说", Rect2(44, 424, 248, 58), camp.close_modal, "quiet", 20)
	btn_close.name = "StoryQuestCloseBtn"

	var can_turn := bool(entry.ready)
	var comic_id := str(entry.get("comic", ""))
	var turn_caption := "交付并解锁蓝图" if not gear_kind.is_empty() else "交付主线委托"
	var btn_turn := UI.button(panel, turn_caption, Rect2(468, 424, 298, 58), func():
		if Game.deliver_story_quest(target_id):
			camp.close_modal(false)
			if not comic_id.is_empty() and not comic_seen(comic_id) and not suppressed():
				show_comic(camp, comic_id)
			else:
				camp.rebuild()
	, "primary" if can_turn else "quiet", 20)
	btn_turn.name = "StoryQuestTurnInBtn"
	btn_turn.disabled = not can_turn
	Sound.fx("open")
	return box


static func attach_camp_story_chip(camp) -> void:
	if not is_instance_valid(camp) or not is_instance_valid(camp.hud):
		return
	var ready_qid := Commissions.next_ready_story_quest(Game.s)
	if ready_qid.is_empty():
		return
	if is_instance_valid(camp.hud.get_node_or_null("StoryQuestChip")):
		return
	var goal_chip: Node = camp.hud.get_node_or_null("GoalChip")
	var chip_y := 160.0 if is_instance_valid(goal_chip) else 108.0
	var chip_w := 248.0
	Ink.backplate(camp.hud, Rect2(18, chip_y, chip_w, 44), 0.90, false)
	var btn := Ink.link(
		camp.hud,
		Rect2(26, chip_y, chip_w - 14.0, 44),
		"rope",
		"交付主线委托",
		open_story_quest_dialog.bind(camp, ready_qid),
		L10n.t("交付主线委托解锁更深抗压罩与牵引绳蓝图"),
		Ink.Gold,
		18
	)
	btn.name = "StoryQuestChip"
	btn.mark = true
