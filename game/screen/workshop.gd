extends Control
## The camp owns the surrounding scene. These pages show its live ship
## through the center of the workbench, with a single control on each item.
signal closed
signal navigate(section: String)
signal report_requested(key: String)
const Salvage=preload("res://game/screen/material_source.gd")
const Ink = preload("res://game/ui/breeze.gd")
const L = preload("res://game/ui/ledger.gd")
const Dial = preload("res://game/ui/instruments.gd")
const UI = preload("res://game/ui/ui.gd")
const C = preload("res://game/core/catalog.gd")
const Cave = preload("res://game/world/caverns.gd")
const Cast = preload("res://game/art/cast.gd")
const Robot = preload("res://game/art/robot.gd")
const Outfit = preload("res://game/core/outfit.gd")
const Districts = preload("res://game/core/districts.gd")
const Keepsakes = preload("res://game/core/keepsakes.gd")
const FieldBuilds = preload("res://game/core/field_builds.gd")
const DeepChef = preload("res://game/core/deep_chef.gd")
const Gear = preload("res://game/world/arsenal.gd")
const Gems = Gear.Gems
const Freight=preload("res://game/core/freight.gd")
const Research=preload("res://game/core/research.gd")
const RigBench=preload("res://game/screen/rig_bench.gd")
const NAV := ["角色","餐厅","仓库","船坞","日志"]
const SYMBOLS := ["cook","stove","pack","repair","journal"]
const SUBPAGES := ["quest","log"]
const COAT_NAMES := ["日落橘", "潮汐蓝", "树莓粉", "薄雾紫", "苔叶绿", "蜂蜜黄"]
const HAT_NAMES := ["主厨高帽", "深潜铜盔", "维京角巾", "星舰船长帽"]
const EYE_NAMES := ["微笑", "眯眼笑", "专注", "星眸"]
const PROT_SHORT := {"bit":"抗压罩","mask":"面具","rod":"避雷针","lamp":"探灯","shell":"隔热甲","jet":"喷气"}
const EDGE := 68
const RIGHT := 973
const WIDTH := 400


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
		var floor_y := size.y - 38.0
		draw_set_transform(Vector2(cx, floor_y + 5.0), 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, 132.0, Color("071526e8"), true, -1, true)
		draw_arc(Vector2.ZERO, 128.0, 0.0, TAU, 64, Color("5edec866"), 3.0, true)
		draw_arc(Vector2.ZERO, 94.0, 0.0, TAU, 48, Color("f0be6a44"), 2.0, true)
		draw_circle(Vector2.ZERO, 52.0, Color("040a14bb"), true, -1, true)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var look := Robot.current_look(self)
		var act := "wave" if _wave_t > 0.0 else "idle"
		var u := clampf(1.0 - _wave_t / 1.8, 0.0, 1.0) if _wave_t > 0.0 else -1.0
		Robot.draw(self, Vector2(cx, floor_y), _time, 1, act, "none", 9.2, 0.0, look, -1.0, u)

var frame: Control
var page := 0
var pick := ["rope","hangar","cap","","quest"]
var confirm: Control
var log_page := 0
var award := ""
var sell_qty := 1
var _camp_hud: Control


func _ready() -> void:
	size = UI.RECT.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var camp := get_parent()
	if camp and "hud" in camp and camp.hud is Control and camp.hud.visible:
		_camp_hud = camp.hud
		_camp_hud.hide()


func _exit_tree() -> void:
	if is_instance_valid(_camp_hud):
		_camp_hud.show()


func handle_back() -> bool:
	if not is_instance_valid(confirm):
		return false
	var rig:=confirm is RigBench
	remove_child(confirm)
	confirm.queue_free()
	confirm = null
	frame.show()
	if rig:_refresh()
	return true


func key_pressed(code: Key) -> void:
	if is_instance_valid(confirm):
		if confirm is RigBench:confirm.key_pressed(code)
		return
	if code>=KEY_1 and code<=KEY_5:
		select(code-KEY_1)
	elif code==KEY_LEFT or code==KEY_RIGHT:
		select(posmod(page+(1 if code==KEY_RIGHT else -1),5))
	elif code==KEY_TAB:
		closed.emit()
	elif code==KEY_C and page==0:
		_open("chef")
	elif code==KEY_O and page==0:
		_open("outfit")
	elif code==KEY_Q and page==0:
		_swap()
	elif code==KEY_X and page==0:
		_open("chef")
	elif code==KEY_U and Outfit.enabled(Game.s):
		_open("protection")
	elif code==KEY_T and page==0 and Research.available(Game.s):
		_open("research")
	elif code==KEY_G and page==0:
		_rig()
	elif code==KEY_M and page==3 and Game.s.world.has("atlas"):
		_open("district")
	elif code==KEY_F and page==4:
		_freight()
	elif code in [KEY_PAGEUP,KEY_PAGEDOWN] and page==4 and pick[4]=="log":
		_page(-1 if code==KEY_PAGEUP else 1)
	elif code in [KEY_UP,KEY_DOWN]:
		var items: Array = [[],C.SHOP.keys(),C.ITEMS.keys(),[],SUBPAGES][page]
		if not items.is_empty():
			var i := items.find(pick[page])
			_pick(items[posmod(i+(1 if code==KEY_DOWN else -1),items.size())])


func open(tab_id: String = "equipment") -> void:
	match tab_id:
		"equipment", "character", "role", "profile": select(0)
		"diner", "shop", "restaurant": select(1)
		"warehouse", "stock", "cargo": select(2)
		"dock", "ship", "repair": select(3)
		"journal", "log", "quest": select(4)
		"protection": _open("protection")
		_: select(0)


func select(index: int, section: String="") -> void:
	var direction := signi(index-page)
	var first := not is_instance_valid(frame)
	if is_instance_valid(confirm):
		handle_back()
	page = clampi(index,0,NAV.size()-1)
	if not section.is_empty() and section!="market":
		var items: Array = [C.GEAR.keys(),C.SHOP.keys(),C.ITEMS.keys(),[],SUBPAGES][page]
		if section in items:
			pick[page] = section
	if page==4:
		Game.s.new_quest = false
	_refresh(Vector2(0,14) if first else Vector2(direction*23,0))


func _open(dest: String) -> void:
	navigate.emit(dest)


func _pick(id: String) -> void:
	var delta := SUBPAGES.find(id)-SUBPAGES.find(pick[page]) if page==4 else 0
	pick[page] = id
	sell_qty = 1
	_refresh(Vector2(signi(delta)*16,0))


func _submit(ok: bool) -> void:
	if not ok:
		Game.notice("材料不足或已达上限")
		Sound.fx("deny")
	_refresh()


func _credits(host: Control) -> void:
	UI.icon(host,"coin",Vector2(1141,67),3.25)
	L.label(host,str(Game.s.credits),1173,36,141,59,25,Ink.Gold)


func _refresh(offset := Vector2.ZERO) -> void:
	if is_instance_valid(frame):
		remove_child(frame)
		frame.queue_free()
	frame = UI.layer(self)
	var logs: bool = page==4 and pick[4]=="log"
	if logs:
		L.shade(frame,1630,480,.53)
	else:
		L.shade(frame,945 if page in [2,3,4] else 828,878,.14)
	# Clean single-rim matte console plates around top bar and content regions
	Ink.backplate(frame,Rect2(40,22,1360,86),.92,false)
	if page==0:
		Ink.backplate(frame,Rect2(40,120,444,666),.92)
		Ink.backplate(frame,Rect2(498,120,432,666),.90)
		Ink.backplate(frame,Rect2(944,120,456,666),.92)
	elif page==4:
		Ink.backplate(frame,Rect2(40,118,1360,68),.92,false)
		if logs:
			Ink.backplate(frame,Rect2(40,196,1360,590),.92)
		else:
			Ink.backplate(frame,Rect2(40,196,886,590),.92)
			Ink.backplate(frame,Rect2(944,196,456,590),.92)
	elif page==2:
		Ink.backplate(frame,Rect2(40,120,886,666),.92)
		Ink.backplate(frame,Rect2(944,120,456,666),.92)
	elif page==3:
		Ink.backplate(frame,Rect2(40,120,520,666),.92)
		Ink.backplate(frame,Rect2(576,120,352,666),.90)
		Ink.backplate(frame,Rect2(944,120,456,666),.92)
	else:
		Ink.backplate(frame,Rect2(40,120,434,548),.92)
		Ink.backplate(frame,Rect2(490,120,438,548),.90)
		Ink.backplate(frame,Rect2(944,120,456,666),.92)
		Ink.backplate(frame,Rect2(40,680,886,106),.90,false)
	var has_prot:=Outfit.enabled(Game.s)
	var step:=164 if has_prot else 186
	var tab_w:=154 if has_prot else 174
	for i in NAV.size():
		var b := L.tab(frame,Rect2(EDGE-12+i*step,31,tab_w,68),SYMBOLS[i],NAV[i],select.bind(i),"%s    %d" % [NAV[i],i+1],page==i)
		b.name = "Tab_%d" % i
		b.mark = (i==4 and Game.s.new_quest) or (i==3 and Game.can_leave() and page!=3)
	if has_prot:
		var pb := L.tab(frame,Rect2(EDGE-12+5*step,31,tab_w,68),"armor","防护",_open.bind("protection"),"深井防护    U",false)
		pb.name = "Tab_5"
	_credits(frame)
	Dial.key(frame,"close",Rect2(1320,29,70,72),closed.emit,"关闭    Esc", "", "plain",1.35)
	var content := UI.layer(frame)
	content.name = "Content"
	match page:
		0: _character_profile(content)
		1: _upgrades(content)
		2: _warehouse(content)
		3: _dock(content)
		4: _journal(content)
	if offset!=Vector2.ZERO:
		L.appear(content,offset)
	if is_instance_valid(confirm):
		frame.hide()


func _attribute_text(id: String, level: int) -> String:
	if id=="rope":return "%d 米"%Game.depth_meters(Game.rope_range(level))
	if id=="oxygen":return "%d 秒"%int(Game.gear_value("oxygen",level))
	if id=="pack":
		return "%s kg / %d 格" % [L.number(Game.gear_value("weight",level)),int(Game.gear_value("volume",level))]
	if id=="seats":
		return "%d 席" % (level+Game.s.base_seats)
	if id=="drill":
		return "×"+L.number(Game.gear_value("drill",level))
	if id=="stove" and level==0:
		return "基础"
	if id in C.SHOP:
		if level==0: return "未雇佣" if id in ["guard","cook"] else "未安装"
		return "%d 级" % level
	var property := "hp" if id=="armor" else id
	var units := {"rope":" 米","oxygen":" 秒","armor":" 耐久","pulse":" 攻击","blade":" 攻击"}
	return str(C.ATTRS[property][level-1])+units[id]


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
	var db: Dictionary = Game.Records.db()
	var total_codex := 0
	for grp in ["monsters", "items", "places", "ruins", "bosses", "jobs"]:
		total_codex += (db.get(grp, []) as Array).size()
	var seen_n: int = s.get("book", {}).get("seen", {}).size()
	var medal_n: int = s.get("book", {}).get("earned", {}).size()
	var max_d := 460.0 if s.get("world", {}).has("continent") else 80.0
	var deepest := clampf(float(s.get("stats", {}).get("deepest", 0)) / max_d, 0.0, 1.0)
	var codex_r := clampf(float(seen_n) / float(maxi(1, total_codex)), 0.0, 1.0)
	var medal_r := clampf(float(medal_n) / 96.0, 0.0, 1.0)
	var area_r := clampf(float(Districts.count(s)) / 23.0, 0.0, 1.0) if s.get("world", {}).has("atlas") else clampf(float(s.get("repaired", 0)) / 3.0, 0.0, 1.0)
	return clampi(roundi((codex_r * 0.35 + medal_r * 0.30 + deepest * 0.20 + area_r * 0.15) * 100.0), 0, 100)


func _current_objective(s: Dictionary) -> Array[String]:
	if Game.can_leave():
		return ["启航就绪", "前往「船坞」核对航线与燃料，随时起飞前往下一站。"]
	if str(s.get("mode", "story")) == "endless":
		return ["巡回餐厅 · 第 %d 站" % int(s.get("visited", 1)), "带回当日鲜货经营晚市赚取星酵，继续探索深渊星港。"]
	var clues: int = int(s.get("clues", 0))
	if clues == 0:
		return ["第一顿晚餐 · 打听古门线索", "下井采掘灯菇与铜矿，晚市招待 3 位食客打听情报。"]
	if clues == 2 and int(s.get("shop", {}).get("hangar", 0)) == 0:
		return ["扩建星港机库 (情报 2/3)", "前往「餐厅」建造机库接待星际来客，获取最后一条情报。"]
	if clues < 3:
		return ["搜集古门情报 (%d / 3)" % clues, "带回当日食材开张营业，通过满意食客获取余下情报。"]
	if not bool(s.get("boss_dead", false)):
		return ["深入古门 · 击败守卫", "强化核心装备与深层抗压罩，深入古门夺取地心焰。"]
	var rep_n: int = int(s.get("repaired", 0))
	if rep_n < 3:
		return ["修复飞船 (%d / 3)" % rep_n, "前往「船坞」完成剩余舰体密封、航电校准与引擎维修。"]
	return ["筹备星际燃料 (%d / %d)" % [int(s.get("fuel", 0)), Game.minimum_fuel()], "招待食客获取星酵，在「船坞」提炼足够的起飞燃料。"]


func _draw_wrapped(canvas: CanvasItem, pos: Vector2, line: String, sz: int, col: Color, max_w: float, max_lines := 2, line_h := 19.0) -> void:
	var text := L10n.t(line).strip_edges()
	if text.is_empty():
		return
	var lines: Array[String] = []
	var cur := ""
	for i in text.length():
		var ch := text.substr(i, 1)
		if ch == "\n":
			lines.append(cur)
			cur = ""
			if lines.size() >= max_lines:
				break
			continue
		var cand := cur + ch
		if not cur.is_empty() and UI.FONT.get_string_size(cand, 0, -1, sz).x > max_w:
			lines.append(cur)
			if lines.size() >= max_lines:
				cur = ""
				break
			cur = ch
		else:
			cur = cand
	if not cur.is_empty() and lines.size() < max_lines:
		lines.append(cur)
	for li in lines.size():
		Ink.text(canvas, pos + Vector2(0.0, float(li) * line_h), lines[li], sz, col, max_w, HORIZONTAL_ALIGNMENT_LEFT, false)


func _character_profile(host: Control) -> void:
	var s := Game.s
	Gems._ensure()
	var look := clampi(int(s.get("look", 0)), 0, Robot.LOOKS - 1)
	var coat_name: String = COAT_NAMES[clampi(look / 16, 0, COAT_NAMES.size() - 1)]
	var hat_name: String = HAT_NAMES[clampi((look / 4) % 4, 0, HAT_NAMES.size() - 1)]
	var eye_name: String = EYE_NAMES[clampi(look % 4, 0, EYE_NAMES.size() - 1)]
	var rank_title := _chef_rank(s)
	var exp_pct := _exploration_progress(s)
	var obj := _current_objective(s)
	var dist_name := ""
	if s.get("world", {}).has("atlas"):
		dist_name = Districts.NAMES[clampi(int(s.world.get("district", 0)), 0, Districts.NAMES.size() - 1)]
	var ks := Keepsakes.slot(s)
	var fb_main := FieldBuilds.selected(s, "primary")
	var fb_aux := FieldBuilds.selected(s, "aux")
	var active_dish: String = str(DeepChef.album(s).get("active", ""))
	var dish_idx := DeepChef.IDS.find(active_dish)

	# === Column 1 (Left): Chef Identity & Rank Card ===
	var left := UI.layer(host, Rect2(40, 120, 444, 666))
	left.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	left.draw.connect(func():
		# Identity header
		left.draw_circle(Vector2(48, 56), 27.0, Color("0c1a2c"), true, -1, true)
		left.draw_arc(Vector2(48, 56), 27.0, 0.0, TAU, 36, Ink.Gold, 1.8, true)
		Cast.item(left, Vector2(48, 56), "cook", 3.1)
		Ink.text(left, Vector2(86, 48), "主厨机器人", 24, Ink.White, 168)
		Ink.pill(left, Rect2(262, 24, 162, 28), rank_title, Ink.Gold, 14)
		Ink.text(left, Vector2(86, 74), "%s  ·  第 %d 站  ·  第 %d 天" % [s.ship_name, int(s.visited), int(s.day)], 15, Ink.Aqua, 338)
		var loc := ("%s  ·  %s" % [s.planet, dist_name]) if not dist_name.is_empty() else str(s.planet)
		Ink.text(left, Vector2(86, 98), loc, 15, Ink.Fog, 338)
		left.draw_rect(Rect2(20, 114, 404, 1), Color("2b445e"))

		# Reputation / Credits / Fuel micro-cards
		var meters := [
			["star", "餐馆口碑", "%d / 100" % int(s.rep), Ink.Gold],
			["coin", "持有星币", str(int(s.credits)), Ink.Gold],
			["fuel", "航行燃料", "%d / %d" % [int(s.fuel), int(s.max_fuel)], Ink.Aqua],
		]
		for mi in meters.size():
			var m_icon: String = meters[mi][0]
			var m_lbl: String = meters[mi][1]
			var m_val: String = meters[mi][2]
			var m_col: Color = meters[mi][3]
			var mr := Rect2(20.0 + float(mi) * 138.0, 126.0, 128.0, 64.0)
			left.draw_style_box(UI.box(Color("0b1727"), Color("28425c"), 8, 1), mr)
			Cast.item(left, mr.position + Vector2(20, 22), m_icon, 2.0)
			Ink.text(left, mr.position + Vector2(36, 28), m_lbl, 13, Ink.Fog, 86, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(left, mr.position + Vector2(8, 54), m_val, 18, m_col, mr.size.x - 16, UI.CENTER, false)

		# Exploration Progress % + Current Objective Card
		var prog_rect := Rect2(20, 202, 404, 166)
		left.draw_style_box(UI.box(Color("0b1727"), Color("2a455f"), 9, 1), prog_rect)
		Ink.text(left, Vector2(34, 228), "探索进度", 16, Ink.Aqua, 110)
		var deepest_m := Game.depth_meters(int(s.get("stats", {}).get("deepest", 0)))
		Ink.text(left, Vector2(146, 228), "最深 %d m  ·  %d%%" % [deepest_m, exp_pct], 16, Ink.Gold, 264, UI.RIGHT)
		var bar := Rect2(34, 240, 376, 12)
		left.draw_style_box(UI.box(Color("07111d"), Color("324f6b"), 5, 1), bar)
		if exp_pct > 0:
			left.draw_rect(Rect2(bar.position.x + 2.0, bar.position.y + 2.0, maxf(4.0, (bar.size.x - 4.0) * float(exp_pct) / 100.0), bar.size.y - 4.0), Ink.Aqua)
		left.draw_rect(Rect2(34, 264, 376, 1), Color("243c54"))
		Ink.text(left, Vector2(34, 288), "当前主线目标" if str(s.mode) == "story" else "当前航行目标", 14, Ink.Gold, 190)
		Ink.pill(left, Rect2(316, 270, 94, 22), "剧情模式" if str(s.mode) == "story" else "无尽航行", Ink.Aqua if str(s.mode) == "story" else Ink.Gold, 13)
		Ink.text(left, Vector2(34, 314), obj[0], 17, Ink.White, 376)
		_draw_wrapped(left, Vector2(34, 338), obj[1], 13, Ink.Fog, 376, 2, 18.0)

		# Active Passives: Relic/Keepsake & Private Dish
		Ink.text(left, Vector2(20, 396), "生效中的遗物与私房菜被动", 16, Ink.Aqua, 404)

		# Card A: Equipped Relic / Keepsake
		var rel_rect := Rect2(20, 408, 404, 114)
		var has_rel := ks >= 0 or not fb_main.is_empty() or not fb_aux.is_empty()
		left.draw_style_box(UI.box(Color("0d1c2e") if has_rel else Color("0a1423"), Color("b88b45") if has_rel else Color("253a52"), 9, 1), rel_rect)
		if ks >= 0:
			Cast.item(left, Vector2(52, 444), Keepsakes.ICONS[ks], 2.9)
			Ink.text(left, Vector2(82, 442), Keepsakes.NAMES[ks], 18, Ink.Gold, 180)
			Ink.pill(left, Rect2(326, 422, 86, 24), "已改装" if Keepsakes.tuned(s, ks) else "航记纪念", Ink.Gold, 13)
			var eff_line: String = Keepsakes.EFFECTS[ks][1 if Keepsakes.tuned(s, ks) else 0]
			if not fb_main.is_empty():
				var fb_i := FieldBuilds.IDS.find(fb_main)
				if fb_i >= 0:
					eff_line += "（遗物：" + FieldBuilds.NAMES[fb_i] + "）"
			_draw_wrapped(left, Vector2(34, 480), eff_line, 14, Ink.White, 376, 2, 20.0)
		elif not fb_main.is_empty() or not fb_aux.is_empty():
			var names_fb: Array[String] = []
			var eff_fb := ""
			for fbid in [fb_main, fb_aux]:
				if fbid.is_empty():
					continue
				var fbi := FieldBuilds.IDS.find(fbid)
				if fbi >= 0:
					names_fb.append(FieldBuilds.NAMES[fbi])
					if eff_fb.is_empty():
						eff_fb = FieldBuilds.ACTIONS[fbi]
			Cast.item(left, Vector2(52, 444), "relic", 2.9)
			Ink.text(left, Vector2(82, 442), " · ".join(names_fb), 18, Ink.Gold, 224)
			Ink.pill(left, Rect2(326, 422, 86, 24), "遗物装备", Ink.Gold, 13)
			_draw_wrapped(left, Vector2(34, 480), eff_fb, 14, Ink.White, 376, 2, 20.0)
		else:
			Cast.item(left, Vector2(52, 444), "relic", 2.6, Color("8da4ba88"))
			Ink.text(left, Vector2(82, 444), "未装配航记遗物", 17, Ink.Fog, 220)
			Ink.pill(left, Rect2(338, 422, 74, 24), "空闲", Ink.Fog, 13)
			_draw_wrapped(left, Vector2(34, 480), "在「探索 → 深井章节 / 遗物工坊」解锁并装配常驻探险被动。", 13, Color("88a2ba"), 376, 2, 19.0)

		# Card B: Active Private Dish Passive
		var dish_rect := Rect2(20, 534, 404, 114)
		var has_dish := dish_idx >= 0
		left.draw_style_box(UI.box(Color("0c1e2e") if has_dish else Color("0a1423"), Color("4caea4") if has_dish else Color("253a52"), 9, 1), dish_rect)
		if has_dish:
			Cast.item(left, Vector2(52, 570), DeepChef.RECIPES[dish_idx], 3.0)
			Ink.text(left, Vector2(82, 568), DeepChef.title(s, dish_idx), 18, Ink.Aqua, 210)
			Ink.pill(left, Rect2(318, 548, 94, 24), "随行私房菜", Ink.Aqua, 13)
			_draw_wrapped(left, Vector2(34, 606), "生效增益：" + DeepChef.BENEFITS[dish_idx], 14, Ink.White, 376, 2, 20.0)
		else:
			Cast.item(left, Vector2(52, 570), "dinner", 2.6, Color("8da4ba88"))
			Ink.text(left, Vector2(82, 570), "未携带随行私房菜", 17, Ink.Fog, 220)
			Ink.pill(left, Rect2(338, 548, 74, 24), "未生效", Ink.Fog, 13)
			_draw_wrapped(left, Vector2(34, 606), "晚市完成访客私房菜订单并收录后，可在此展示生效中的随行餐被动。", 13, Color("88a2ba"), 376, 2, 19.0)
	)

	# === Column 2 (Center): Live Animated ChefLive2D Showcase ===
	var center_hdr := UI.layer(host, Rect2(498, 120, 432, 86))
	center_hdr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	center_hdr.draw.connect(func():
		Ink.text(center_hdr, Vector2(18, 38), "主厨形象档案", 22, Ink.Aqua, 396, UI.CENTER)
		Ink.pill(center_hdr, Rect2(36, 50, 360, 28), "%s  ·  %s  ·  %s" % [coat_name, hat_name, eye_name], Ink.Gold, 14)
	)
	var stage := ChefStage.new()
	stage.name = "ChefLiveStage"
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var crisp := ShaderMaterial.new()
	crisp.shader = preload("res://game/art/pixel_crisp.gdshader")
	stage.material = crisp
	UI.place(host, stage, Rect2(498, 206, 432, 396))
	stage.trigger_wave()

	L.link(host, "Outfit", Rect2(538, 616, 352, 58), "cook", "更换造型", _open.bind("outfit"), "前往造型工坊更换机壳、帽子与表情    O", Ink.Gold, 21)

	var extra_links: Array = []
	if Research.available(s):
		extra_links.append(["Research", "chip", "舰载工艺", _open.bind("research"), "工艺研究    T", Ink.Aqua])
	if RigBench.Rig.enabled(s):
		extra_links.append(["RigBench", "relic", "深井改装", _rig, "深井改装    G", Ink.Gold])
	if extra_links.size() == 2:
		L.link(host, extra_links[0][0], Rect2(516, 690, 192, 60), extra_links[0][1], extra_links[0][2], extra_links[0][3], extra_links[0][4], extra_links[0][5], 19)
		L.link(host, extra_links[1][0], Rect2(720, 690, 192, 60), extra_links[1][1], extra_links[1][2], extra_links[1][3], extra_links[1][4], extra_links[1][5], 19)
	elif extra_links.size() == 1:
		L.link(host, extra_links[0][0], Rect2(538, 690, 352, 60), extra_links[0][1], extra_links[0][2], extra_links[0][3], extra_links[0][4], extra_links[0][5], 20)
	else:
		var foot_note := UI.layer(host, Rect2(498, 692, 432, 60))
		foot_note.draw.connect(func():
			Ink.text(foot_note, Vector2(20, 36), "当前造型 #%02d / 96  ·  随时免费更换外观" % (look + 1), 15, Ink.Fog, 392, UI.CENTER, false)
		)

	# === Column 3 (Right): Read-Only Core Capability Summary + Gem/Protection Overview + Action Links ===
	var main_w := str(s.weapon)
	var spare_w := Gear.spare(s)
	var fitted := Gems.installed(s, main_w)
	var max_s := Gems.max_slots(main_w)
	var has_prot := Outfit.enabled(s)
	var cap_m := Game.depth_meters(Outfit.depth_limit(s))
	var right := UI.layer(host, Rect2(944, 120, 456, 666))
	right.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	right.draw.connect(func():
		Ink.text(right, Vector2(20, 38), "核心能力总览", 22, Ink.White, 250)
		Ink.text(right, Vector2(276, 38), "只读概览", 15, Ink.Fog, 160, UI.RIGHT)
		right.draw_rect(Rect2(20, 52, 416, 1), Color("2b445e"))

		# Compact 2x3 core stats (read-only, zero duplicate upgrade buttons!)
		var specs := [
			["armor", "耐久", str(int(round(Game.attr("hp"))))],
			["oxygen", "供氧", "%d 秒" % int(Game.attr("oxygen"))],
			["rope", "绳长", "%d 米" % Game.depth_meters(int(Game.attr("rope")))],
			["drill", "钻速", "×" + L.number(Game.attr("drill"))],
			["pack", "载重", "%s kg" % L.number(Game.attr("weight"))],
			["pack", "容积", "%d 格" % int(Game.attr("volume"))],
		]
		for k in specs.size():
			var s_icon: String = specs[k][0]
			var s_lbl: String = specs[k][1]
			var s_val: String = specs[k][2]
			var col := k % 2
			var row := k / 2
			var cr := Rect2(20.0 + float(col) * 214.0, 64.0 + float(row) * 44.0, 202.0, 38.0)
			right.draw_style_box(UI.box(Color("0b1727"), Color("263f57"), 7, 1), cr)
			Cast.item(right, cr.position + Vector2(20, 19), s_icon, 1.85)
			Ink.text(right, cr.position + Vector2(38, 25), s_lbl, 15, Ink.Fog, 64, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.text(right, cr.position + Vector2(102, 25), s_val, 16, Ink.White, 90, UI.RIGHT, false)

		# Main & Spare Weapon Read-Only Summary Cards
		var weps := [
			[main_w, "主武", Ink.Aqua, int(round(Game.attr(main_w)))],
			[spare_w, "副武", Ink.Gold, int(round(Game.attr(spare_w)))],
		]
		for wi in 2:
			var w_id: String = weps[wi][0]
			var w_tag: String = weps[wi][1]
			var w_col: Color = weps[wi][2]
			var w_atk: int = int(weps[wi][3])
			var wr := Rect2(20.0 + float(wi) * 214.0, 202.0, 202.0, 62.0)
			right.draw_style_box(UI.box(Color("0c1a2c"), Color(w_col, 0.55), 8, 1), wr)
			Cast.item(right, wr.position + Vector2(28, 31), w_id, 2.75)
			Ink.text(right, wr.position + Vector2(56, 26), Game.item_name(w_id), 16, Ink.White, 92, HORIZONTAL_ALIGNMENT_LEFT, false)
			Ink.pill(right, Rect2(wr.position.x + 148, wr.position.y + 8, 46, 20), w_tag, w_col, 12)
			Ink.text(right, wr.position + Vector2(56, 50), "攻击 %d" % w_atk, 14, Ink.Gold if wi == 0 else Ink.Fog, 136, HORIZONTAL_ALIGNMENT_LEFT, false)

		right.draw_rect(Rect2(20, 276, 416, 1), Color("28415a"))

		# Equipped Gems & Combat Modules Overview
		var gem_rect := Rect2(20, 288, 416, 86)
		right.draw_style_box(UI.box(Color("0b1727"), Color("29425c"), 9, 1), gem_rect)
		Ink.text(right, Vector2(34, 312), "主武宝石与配件", 15, Ink.Gold, 160)
		Ink.text(right, Vector2(198, 312), "宝石 %d/%d  ·  配件 %d/2" % [fitted.size(), max_s, s.modules.size()], 14, Ink.Aqua, 224, UI.RIGHT)
		for gi in max_s:
			var gc := Vector2(48.0 + float(gi) * 38.0, 348.0)
			var has_g := gi < fitted.size()
			right.draw_circle(gc, 14.0, Color("112438") if has_g else Color("08121f"), true, -1, true)
			right.draw_arc(gc, 14.0, 0.0, TAU, 24, Gems.tint(fitted[gi]) if has_g else Color("35526d"), 1.6, true)
			if has_g:
				Gems.icon(right, gc, fitted[gi], 22.0)
		var combo_txt := Gems.combo_summary(fitted) if not fitted.is_empty() else "尚未镶嵌宝石"
		var gx_start := 48.0 + float(max_s) * 38.0 + 4.0
		Ink.text(right, Vector2(gx_start, 353), combo_txt, 14, Ink.White if not fitted.is_empty() else Ink.Fog, 422.0 - gx_start, HORIZONTAL_ALIGNMENT_LEFT, false)

		# Deep Protection Overview
		var prot_rect := Rect2(20, 384, 416, 98)
		right.draw_style_box(UI.box(Color("0b1727"), Color("29425c"), 9, 1), prot_rect)
		Ink.text(right, Vector2(34, 408), "深井防护配置", 15, Ink.Aqua, 160)
		Ink.text(right, Vector2(198, 408), ("抗压上限 %d m" % cap_m) if has_prot else "未进入深井大陆", 14, Ink.Gold if has_prot else Ink.Fog, 224, UI.RIGHT)
		for pi in Outfit.IDS.size():
			var pid: String = Outfit.IDS[pi]
			var plv := Outfit.level(s, pid)
			var pcol := pi % 3
			var prow := pi / 3
			var pr := Rect2(32.0 + float(pcol) * 132.0, 418.0 + float(prow) * 30.0, 124.0, 24.0)
			var active_p := plv > 0
			right.draw_style_box(UI.box(Color("132a3e") if active_p else Color("08121f"), Color("5ab8be") if active_p else Color("23374d"), 5, 1), pr)
			Ink.text(right, pr.position + Vector2(6, 17), "%s %d级" % [PROT_SHORT[pid], plv], 13, Ink.White if active_p else Ink.Fog, pr.size.x - 12, UI.CENTER, false)

		right.draw_rect(Rect2(20, 492, 416, 1), Color("28415a"))
	)

	# Prominent action buttons: Equipment & Gems + Deep Protection (ZERO duplicate upgrade buttons!)
	var stats_tip := "耐久 %d    供氧 %d 秒    绳长 %d 米\n载重 %s kg    容积 %d 格    主武 %s" % [
		int(round(Game.attr("hp"))), int(Game.attr("oxygen")), Game.depth_meters(int(Game.attr("rope"))),
		L.number(Game.attr("weight")), int(Game.attr("volume")), Game.item_name(main_w)]
	L.action(host, "Profile", Rect2(964, 622, 416, 66), "drill", "主厨装备与宝石", _open.bind("chef"), "强化核心装备、切换武器与镶嵌宝石    C\n" + stats_tip, true)
	if has_prot:
		L.link(host, "ProtectionLink", Rect2(964, 700, 416, 62), "armor", "深井防护 · 抗压罩与装备", _open.bind("protection"), "升级深层抗压罩、面具、喷气背包等深井防护    U", Ink.Aqua, 20)
	else:
		L.link(host, "ProtectionLink", Rect2(964, 700, 416, 62), "pack", "随身背包与补给", _open.bind("pack"), "查看随身背包与补给    B", Ink.Aqua, 20)


func _showcase_center(host: Control, chosen: String) -> void:
	var s := Game.s
	var box := Rect2(490, 120, 438, 548)
	var stage := UI.layer(host, box)
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var Hulls_ref = preload("res://game/art/hulls.gd")
	var ship_tex: Texture2D = Hulls_ref.V23_SHIPS[Hulls_ref.selected()]
	stage.draw.connect(func():
		var cx := box.size.x * 0.5
		Ink.text(stage, Vector2(20, 38), "%s    第 %d 站" % [s.ship_name, s.visited], 21, Ink.Aqua, box.size.x - 40, UI.CENTER)
		# Subtle deck pad & crisp full spaceship render
		stage.draw_set_transform(Vector2(cx, 286.0), 0.0, Vector2(1.0, 0.18))
		stage.draw_circle(Vector2.ZERO, 165.0, Color("071526e0"), true, -1, true)
		stage.draw_arc(Vector2.ZERO, 160.0, 0.0, TAU, 64, Color("f0be6a55"), 3.0, true)
		stage.draw_set_transform_matrix(Transform2D.IDENTITY)
		var dst := Rect2(22, 92, box.size.x - 44, 198)
		var sz := ship_tex.get_size()
		var sc := minf(dst.size.x / sz.x, dst.size.y / sz.y)
		var draw_sz := sz * sc
		stage.draw_texture_rect(ship_tex, Rect2(dst.get_center() - draw_sz * 0.5, draw_sz), false)
		stage.draw_rect(Rect2(24, 344, box.size.x - 48, 1), Color("2f4b66"))
	)
	var seats: int = s.base_seats + int(s.shop.seats)
	var shop_specs := [
		["seats", "客席", "%d 席" % seats],
		["stove", "炉灶", _attribute_text("stove", int(s.shop.stove))],
		["hangar", "机库", _attribute_text("hangar", int(s.shop.hangar))],
		["cook", "帮厨", _attribute_text("cook", int(s.shop.cook))],
		["guard", "保安", _attribute_text("guard", int(s.shop.guard))],
		["coin", "口碑", "%d / 100" % int(s.rep)],
	]
	for k in shop_specs.size():
		var col := k % 2
		var row := k / 2
		var sx := 512 + col * 202
		var sy := 482 + row * 52
		UI.icon(host, shop_specs[k][0], Vector2(sx + 18, sy + 20), 2.2)
		L.label(host, shop_specs[k][1], sx + 44, sy + 2, 68, 36, 18, Ink.Fog)
		L.label(host, shop_specs[k][2], sx + 106, sy + 2, 82, 36, 19, Ink.Gold if shop_specs[k][0] == chosen else Ink.White, UI.RIGHT)


func _upgrades(host: Control) -> void:
	var group: Dictionary = C.SHOP
	var levels: Dictionary = Game.s.shop
	var step := 92
	var chosen: String = pick[page]
	var s := Game.s
	for i in group.size():
		var id: String = group.keys()[i]
		var level: int = levels[id]
		var cost := Game.upgrade_cost(id)
		var possible := Game.has(cost) and not cost.is_empty()
		var badge := _attribute_text(id,level)
		var tip := Game.item_name(id)+"    "+_attribute_text(id,level)
		if id=="hangar" and s.get("loaned_hangar",false):
			badge = "随舰 1 级"
			tip += "\n机库随舰提供，换舰后不保留。"
		if cost.is_empty():
			tip += "    已达满级"
		elif possible:
			tip += "\n材料齐备，可以升级"
		else:
			tip += "\n还缺  "+Game.cost_text(cost,true)
		L.row(host,Rect2(EDGE-12,144+i*step,382,step-4),id,Game.item_name(id),badge,chosen==id,possible,false,_pick.bind(id),tip)
	_showcase_center(host, chosen)
	_upgrade_detail(host,chosen,int(levels[chosen]))
	var seats: int = s.base_seats+s.shop.seats
	var summary := "%d 席    机库 %d 级    厨师 %d 级    保安 %d 级" % [seats,s.shop.hangar,s.shop.cook,s.shop.guard]
	L.link(host,"Ship",Rect2(60,700,336,64),"ship","%s  第 %d 站" % [s.ship_name,s.visited],_open.bind("hangar"),"查看舰队与防护",Ink.Aqua,20)
	L.label(host,summary,416,708,494,48,19,Ink.Fog)


func _upgrade_detail(host: Control, chosen: String, level: int) -> void:
	var cost := Game.upgrade_cost(chosen)
	var can := Game.has(cost) and not cost.is_empty()
	var desc: String = C.SHOP[chosen][1][mini(level,1)]
	var heading := Game.item_name(chosen)
	var rank := "%d 级" % level if level else _attribute_text(chosen,0)
	if cost.is_empty():
		rank = "已达满级"
	L.display(host,Vector2(RIGHT+61,208),chosen)
	L.label(host,heading,RIGHT+148,159,260,60,36)
	L.label(host,rank,RIGHT+150,214,233,42,21,Ink.Gold)
	var note := L.para(host,desc,Rect2(RIGHT,279,WIDTH,78),22,Ink.Fog)
	UI.tip(note,"升级使用随船仓库中的物资")
	var current := _attribute_text(chosen,level)
	var future := _attribute_text(chosen,level+1) if not cost.is_empty() else ""
	var fs := 25
	L.label(host,current,RIGHT,361,183,50,fs)
	if not future.is_empty():
		var arrow := UI.layer(host,Rect2(RIGHT+171,361,49,50))
		arrow.draw.connect(Dial.mark.bind(arrow,"right",Vector2(24,25),Ink.Fog,.88))
		L.label(host,future,RIGHT+210,361,WIDTH-210,50,fs,Ink.Aqua,UI.RIGHT)
	L.rule(host,RIGHT,432,WIDTH)
	if not cost.is_empty():
		_costs(host,cost,470)
	var verb := "升级" if level>0 else "安装"
	if chosen=="stove": verb = "升级"
	if chosen=="seats": verb = "增设"
	if chosen in ["cook","guard"] and level==0: verb = "雇佣"
	if cost.is_empty():
		L.label(host,"改装已完成",RIGHT,485,WIDTH,50,23,Ink.Aqua)
	elif not can:
		var missing := ""
		for key in cost:
			if key!="credits" and cost[key]>Game.count(key):
				missing = key
				break
		L.link(host,"Restock",Rect2(RIGHT,693,146,65),"pack","仓库",select.bind(2,missing),"还缺  "+Game.cost_text(cost,true))
	var hint := "已达满级" if cost.is_empty() else (verb+heading if can else "还缺  "+Game.cost_text(cost,true))
	L.action(host,"Upgrade",Rect2(1128,692,246,73),chosen,verb if not cost.is_empty() else "已满级",_upgrade.bind(chosen),hint,can)


func _costs(host: Control, cost: Dictionary, y: int) -> void:
	for i in cost.size():
		var id: String = cost.keys()[i]
		var have := Game.count(id)
		var tone := Ink.Aqua if have>=cost[id] else Ink.Pink
		var py := y+i*56
		var icon:=UI.icon(host,id,Vector2(RIGHT+20,py+23),2.86)
		if id in C.SALVAGE:UI.tip(icon,Salvage.hint(id))
		L.label(host,Game.item_name(id),RIGHT+57,py,159,47,21,Ink.Fog)
		var quantity := L.label(host,"%d  /  %d" % [have,cost[id]],RIGHT+182,py,WIDTH-182,47,23,tone,UI.RIGHT)
		UI.tip(quantity,"仓库库存    /    本次需要")


func _upgrade(id: String) -> void:
	_submit(Game.upgrade(id))


func _rig()->void:
	if is_instance_valid(confirm) or not RigBench.Rig.enabled(Game.s):return
	var bench:=RigBench.new()
	confirm=bench
	frame.hide()
	bench.closed.connect(handle_back)
	UI.place(self,bench,UI.RECT,Control.MOUSE_FILTER_STOP)
	Sound.fx("open")


func _armory() -> void:
	_open("chef")


func _swap() -> void:
	Game.Arsenal.swap(Game.s)
	Game.notice("已装备"+Game.item_name(Game.s.weapon))
	Game.save_game()
	_refresh()


func _warehouse(host: Control) -> void:
	var key: String = pick[page]
	var keys:=C.ITEMS.keys()
	# Full 5-column grid filling the left+center 886px console cleanly — zero empty center void!
	for i in keys.size():
		var id: String = keys[i]
		var n := Game.count(id)
		var col := i % 5
		var row := i / 5
		L.token(host,Rect2(56+170*col,138+136*row,160,126),id,Game.item_name(id),n,key==id,n>0,_pick.bind(id),Game.item_tip(id))
	var item: Array = C.ITEMS[key]
	L.display(host,Vector2(RIGHT+61,208),key)
	L.label(host,item[0],RIGHT+148,159,260,60,36)
	L.label(host,"库存  ×%d" % Game.count(key),RIGHT+150,214,233,42,22,Ink.Gold)
	L.para(host,Game.item_tip(key).replace("。","。\n").strip_edges(),Rect2(RIGHT,290,WIDTH,85),21)
	L.label(host,"单重  %s kg" % L.number(item[1]),RIGHT,384,WIDTH,47,21,L.BLUE)
	L.rule(host,RIGHT,454,WIDTH)
	if item[3]>0:
		var stock_n := Game.count(key)
		var available: bool = stock_n > 0
		var max_q := maxi(1, stock_n)
		sell_qty = clampi(sell_qty, 1, max_q)
		var qty := sell_qty if available else 1
		var price: int = item[3]
		# Adjustable sell quantity stepper row: [-]  数量 X / N  [+]  [最大]
		var step_y := 476.0
		var step_h := 44.0
		_qty_btn(host, "SellMinus", Rect2(RIGHT, step_y, 58, step_h), "−", _step_sell.bind(-1, max_q), "减少数量", available and sell_qty > 1)
		var read_box := Rect2(RIGHT + 66, step_y, 134, step_h)
		var read_layer := UI.layer(host, read_box)
		read_layer.draw.connect(func():
			read_layer.draw_style_box(UI.box(Color("0a1728e0"), Color("385670"), 8, 1), Rect2(Vector2.ZERO, read_box.size))
			Ink.text(read_layer, Vector2(0, 30), "%d / %d" % [qty if available else 0, stock_n], 20, Ink.Gold if available else Ink.Fog, read_box.size.x, UI.CENTER, false)
		)
		_qty_btn(host, "SellPlus", Rect2(RIGHT + 208, step_y, 58, step_h), "+", _step_sell.bind(1, max_q), "增加数量", available and sell_qty < stock_n)
		_qty_btn(host, "SellMax", Rect2(RIGHT + 274, step_y, WIDTH - 274, step_h), "最大", _set_sell_qty.bind(stock_n), "全部卖出", available and sell_qty < stock_n)
		var caption := "卖出 %d 份" % qty
		var hint: String = (caption + " " + item[0]) if available else ("仓库中没有" + item[0])
		if key in C.SALVAGE:hint+="\n售出后无法买回。"
		_price(host,"TradeSell",Rect2(RIGHT,536,WIDTH,61),caption,price * qty,_trade.bind(key,false,qty),hint,available,true)
		L.para(host,"材料通过井下探索、地表与井下商人、商店及贩卖机获取。",Rect2(RIGHT,612,WIDTH,66),18,Ink.Fog)
	elif key in ["carapace","antitoxin"] and Game.s.world.has("continent"):
		L.link(host,"DeepRig",Rect2(RIGHT,475,WIDTH,59),"armor","深井防护",_open.bind("protection"),"升级深层抗压罩与井下防护    U")
		if key=="carapace":L.link(host,"Dock",Rect2(RIGHT,545,WIDTH,59),"repair","修理飞船",select.bind(3),"与深层抗压罩共用首领甲核")
	elif key in ["pearls","cinder"]:
		L.label(host,"晚餐自动配菜",RIGHT,489,WIDTH,65,23,Ink.Aqua)
	else:
		L.link(host,"Dock",Rect2(RIGHT,489,WIDTH,65),"repair","前往船坞",select.bind(3),"在船坞维修或提炼燃料")
	var stock: Dictionary = Game.s.consumables
	for i in C.SUPPLIES.size():
		var supply: String = C.SUPPLIES.keys()[i]
		var icon := UI.icon(host,supply,Vector2(EDGE+8+168*i,730),3)
		UI.tip(icon,Game.item_name(supply))
		L.label(host,"×%d" % stock[supply],EDGE+36+168*i,700,82,60,21)


func _qty_btn(host: Control, key: String, rect: Rect2, label: String, call: Callable, tip: String, active: bool) -> void:
	var b := Ink.key(host, rect, call, tip, func(button):
		var hot: bool = button.is_hovered() and not button.disabled
		var shift := 1.5 if button.button_pressed else 0.0
		var bg := Color("1a324ae8") if hot else (Color("0d1e32c8") if not button.disabled else Color("0a152490"))
		var rim := Ink.Gold if hot else (Color("48697c") if not button.disabled else Color("24364a80"))
		button.draw_style_box(UI.box(bg, rim, 8, 1), Rect2(0, shift, rect.size.x, rect.size.y))
		var col := Ink.Gold if hot else (Ink.White if not button.disabled else Color("586c82"))
		Ink.text(button, Vector2(0, rect.size.y * 0.5 + 7.5 + shift), label, 20, col, rect.size.x, UI.CENTER, false)
	)
	b.name = key
	L.enable(b, active)


func _step_sell(delta: int, max_q: int) -> void:
	sell_qty = clampi(sell_qty + delta, 1, maxi(1, max_q))
	_refresh()


func _set_sell_qty(qty: int) -> void:
	sell_qty = maxi(1, qty)
	_refresh()


func _price(host: Control, key: String, rect: Rect2, caption: String, amount: int, call: Callable,
		tip: String, active: bool, selling := false) -> void:
	var b := Ink.key(host,rect,call,tip,func(button):
		var hot: bool = button.is_hovered() and not button.disabled
		var shift := 2 if button.button_pressed else (-1 if hot else 0)
		var card := Rect2(0,4,rect.size.x,rect.size.y-8)
		var bg := Color("1c354ee8") if hot else Color("0d1e32b8")
		var rim := Ink.Gold if hot else (Ink.Aqua if selling and not button.disabled else Color("48697c66"))
		var st := UI.box(bg,rim,10,2 if hot else 1)
		st.anti_aliasing = true
		st.corner_detail = 6
		button.draw_style_box(st,card)
		var y := rect.size.y*.5+shift
		var tint := Ink.Gold if hot else Ink.Aqua if selling else Ink.White
		Ink.text(button,Vector2(18,y+8),caption,22,tint,185)
		Cast.item(button,Vector2(rect.size.x-120,y),"coin",2.6)
		Ink.text(button,Vector2(rect.size.x-100,y+8),("+" if selling else "−")+str(amount),22,Ink.Gold,84,UI.RIGHT)
	)
	b.name = key
	L.enable(b,active)


func _trade(id: String, buy: bool, amount: int = 1) -> void:
	if buy:
		_submit(false)
		return
	var ok := Game.trade(id, false, maxi(1, amount))
	if ok:
		sell_qty = clampi(sell_qty, 1, maxi(1, Game.count(id)))
	_submit(ok)


func _popup(title: String, width: float, animate: bool, right:=332.0) -> void:
	if is_instance_valid(confirm):
		remove_child(confirm)
		confirm.queue_free()
	frame.hide()
	confirm = UI.layer(self,UI.RECT,true)
	confirm.name = "Choice"
	L.shade(confirm,width,right,.12)
	L.link(confirm,"Back",Rect2(EDGE,32,228,69),"",title,handle_back,"返回    Esc",Ink.Fog,23)
	Dial.key(confirm,"close",Rect2(1320,29,70,72),handle_back,"取消    Esc","","plain",1.35)
	if animate:
		L.appear(confirm,Vector2(-12,0))


func _dock_center_ship(host: Control) -> void:
	var s := Game.s
	var box := Rect2(576, 120, 352, 666)
	var Hulls_ref = preload("res://game/art/hulls.gd")
	var ship_tex: Texture2D = Hulls_ref.V23_SHIPS[Hulls_ref.selected()]
	var stage := UI.layer(host, box)
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var ready := Game.can_leave()
	var rep_ratio := clampf(float(s.repaired) / 3.0, 0.0, 1.0)
	var fuel_ratio := clampf(float(s.fuel) / float(maxi(1, s.max_fuel)), 0.0, 1.0)
	var clue_ratio := clampf(float(s.clues) / 3.0, 0.0, 1.0)
	stage.draw.connect(func():
		var cx := box.size.x * 0.5
		Ink.text(stage, Vector2(18, 42), s.ship_name, 22, Ink.Aqua, box.size.x - 36, UI.CENTER)
		Ink.text(stage, Vector2(18, 68), "%s    第 %d 站" % [s.planet, s.visited], 16, Ink.Fog, box.size.x - 36, UI.CENTER)
		# Crisp landing pad halo + redesigned Spaceship
		stage.draw_set_transform(Vector2(cx, 286.0), 0.0, Vector2(1.0, 0.18))
		stage.draw_circle(Vector2.ZERO, 138.0, Color("071526e0"), true, -1, true)
		stage.draw_arc(Vector2.ZERO, 134.0, 0.0, TAU, 64, Color("5edec866") if ready else Color("f0be6a55"), 3.0, true)
		stage.draw_set_transform_matrix(Transform2D.IDENTITY)
		var dst := Rect2(18, 108, box.size.x - 36, 180)
		var sz := ship_tex.get_size()
		var sc := minf(dst.size.x / sz.x, dst.size.y / sz.y)
		var draw_sz := sz * sc
		stage.draw_texture_rect(ship_tex, Rect2(dst.get_center() - draw_sz * 0.5, draw_sz), false)
		stage.draw_rect(Rect2(24, 340, box.size.x - 48, 1), Color("2f4b66"))
		# Stylized readiness gauge rows
		var rows := [
			["船体修复", "%d / 3" % int(s.repaired), rep_ratio, Ink.Aqua if s.repaired >= 3 else Ink.Gold],
			["航行燃料", "%d / %d" % [int(s.fuel), int(s.max_fuel)], fuel_ratio, Ink.Aqua if s.fuel >= Game.minimum_fuel() else Ink.Gold],
		]
		if s.mode == "story":
			rows.append(["古门情报", "%d / 3" % int(s.clues), clue_ratio, Ink.Aqua if s.clues >= 3 else Ink.Gold])
		else:
			rows.append(["餐馆口碑", "%d / 100" % int(s.rep), clampf(float(s.rep) / 100.0, 0.0, 1.0), Ink.Gold])
		for k in rows.size():
			var ry := 372.0 + float(k) * 68.0
			Ink.text(stage, Vector2(28, ry + 18), rows[k][0], 18, Ink.Fog, 140.0)
			Ink.text(stage, Vector2(160, ry + 18), rows[k][1], 18, rows[k][3], box.size.x - 188.0, UI.RIGHT)
			var bar := Rect2(28, ry + 32, box.size.x - 56, 12)
			stage.draw_rect(bar, Color("0b1829"))
			stage.draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(rows[k][2]), bar.size.y)), rows[k][3])
			stage.draw_rect(bar, Color("3c5a75"), false, 1.0)
		# Departure status pill at bottom
		var pill := Rect2(44, 594, box.size.x - 88, 46)
		var st := UI.box(Color("0e2b2a") if ready else Color("172336"), Ink.Aqua if ready else Ink.Brass, 10, 1)
		stage.draw_style_box(st, pill)
		Ink.text(stage, Vector2(pill.position.x, pill.position.y + 30), "航行就绪" if ready else "整备检查中", 18, Ink.Aqua if ready else Ink.Gold, pill.size.x, UI.CENTER)
	)


func _dock(host: Control) -> void:
	var s := Game.s
	L.label(host,s.ship_name,EDGE,154,347,66,35)
	L.label(host,"%d / 3" % s.repaired,EDGE+308,157,115,61,27,Ink.Aqua,UI.RIGHT)
	for i in C.REPAIRS.size():
		var job: Array = Game.repair_job(i)
		var done: bool = i<s.repaired
		var active: bool = i==s.repaired
		var y := 248+i*126
		var icon := UI.icon(host,["armor","relic","core"][i],Vector2(EDGE+24,y+25),3.6)
		if not active: icon.modulate = Color("a9bed2")
		UI.tip(icon,job[1])
		L.label(host,job[0],EDGE+72,y,229,50,24,Ink.White if active else Ink.Fog)
		var missing := Game.cost_text(job[2],true)
		var note: String = job[1].get_slice("\n",1 if job[1].contains("\n") else 0) if done else Game.cost_text(job[2])
		if active and not missing.is_empty():
			note = "还缺  "+missing
		if s.world.has("continent") and s.mode=="story" and not done:
			note=note.replace(" ×1","").replace("   ","  ")
			if active:
				L.label(host,["供氧 +35s","钻速 +15%","启航"][i],EDGE+214,y,100,50,19,Ink.Aqua)
		var details := L.para(host,note,Rect2(EDGE+3,y+46,456,64),18,Ink.Pink if active and not missing.is_empty() else Ink.Fog)
		UI.tip(details,job[1])
		if active:
			L.link(host,"Repair",Rect2(EDGE+327,y-4,132,57),"repair","维修",_fix,job[1],Ink.Gold,23,missing.is_empty())
		else:
			L.label(host,"已修复" if done else "待修复",EDGE+298,y,123,50,20,Ink.Aqua if done else L.BLUE,UI.RIGHT)
		if i+1<C.REPAIRS.size():
			L.rule(host,EDGE,y+111,454)
	L.link(host,"Hangar",Rect2(EDGE,691,225,71),"ship","换舰与防护",_open.bind("hangar"),"前往停机坪    V")
	L.link(host,"Restock",Rect2(325,691,179,71),"pack","材料补给",select.bind(2),"随船仓库    3",Ink.Fog,21)
	_dock_center_ship(host)
	L.label(host,"星际燃料",RIGHT,154,257,66,31)
	L.label(host,"%d / %d" % [s.fuel,s.max_fuel],RIGHT+228,155,WIDTH-228,66,27,Ink.Gold,UI.RIGHT)
	var pitch: float = float(WIDTH)/s.max_fuel
	for i in range(s.max_fuel):
		var tint := Ink.Aqua if i<s.fuel else Color("53657a")
		UI.swatch(host,Rect2(RIGHT+i*pitch,241,pitch-4,13),tint)
	var reserve := "最低航耗   %d 格" % Game.minimum_fuel()
	L.label(host,reserve,RIGHT,269,WIDTH,46,20,Ink.Fog)
	for i in 2:
		var y := 347+i*94
		var id: String = ["yeast","core"][i]
		UI.icon(host,id,Vector2(RIGHT+24,y+30),3.28)
		L.label(host,"%s  ×%d" % [Game.item_name(id),Game.count(id)],RIGHT+60,y,178,58,22)
		var allowed: bool = id=="yeast" or s.repaired>=3
		var gain := mini(2 if id=="yeast" else 6,s.max_fuel-s.fuel)
		var caption := ("提炼  +%d 格" % gain if gain>0 else "油箱已满") if allowed else "留作维修"
		var can: bool = allowed and gain>0 and Game.count(id)>0
		var hint := "消耗一份"+Game.item_name(id) if allowed else "先用地心焰修复引擎"
		L.link(host,"Refine_"+id,Rect2(RIGHT+245,y,WIDTH-233,58),"",caption,_refine.bind(id),hint,Ink.Aqua,21,can)
		L.rule(host,RIGHT,y+72,WIDTH)
	var ready := Game.can_leave()
	var status := "一切就绪"
	if not ready:
		if s.repaired<3:
			status = "还有 %d 项待修复" % (3-s.repaired)
		elif s.mode=="story" and not Game.Districts.home_clear(s):
			status="着陆坡古门守卫还在"
		elif Game.Districts.needs_route(s):
			status="黑匣子 "+Game.Journey.TITLES[Game.Journey.missing(s)]
		elif s.mode=="story" and s.clues<3:
			status = "还缺 %d 条古门情报" % (3-s.clues)
		else:
			status = "还缺 %d 格燃料" % (Game.minimum_fuel()-s.fuel)
	L.label(host,status,RIGHT,574,WIDTH,50,22,Ink.Aqua if ready else Ink.Gold,UI.RIGHT)
	var source := "每服务 3 位满意食客可得 1 份星酵，也能在黑市购入燃料。"
	if s.world.has("continent"):
		source = "招待三人并端上一份当日鲜味，可得一份星酵。带货返航后也可以找灰帽商人。"
	if Game.Districts.needs_route(s) and s.repaired==3:
		source=Game.Journey.HINTS[Game.Journey.missing(s)]+"   地表按 P 查看线索。"
		L.link(host,"Journey",Rect2(RIGHT+212,624,194,56),"repair","黑匣子",_open.bind("journey"),source,Ink.Gold,21)
	if s.world.has("atlas"):
		L.link(host,"Beacons",Rect2(RIGHT,624,210,56),"signal","航灯记录",_open.bind("district"),"打开深井记录（查看 24 区进度与井口）  M",Ink.Aqua,21)
	var hint := "查看转让与航行费用" if ready else source
	L.action(host,"Leave",Rect2(1092,692,282,73),"ship","起飞启航" if s.mode=="story" else "打开星图",_leave,hint,ready)


func _refine(id: String) -> void:
	_submit(Game.make_fuel(id))


func _fix() -> void:
	_submit(Game.repair())


func _leave() -> void:
	if not Game.can_leave():
		return
	_popup("‹    维修船坞",1126,true)
	var s := Game.s
	L.label(confirm,s.ship_name,EDGE,135,399,52,23,Ink.Aqua)
	L.label(confirm,"离开%s吗？" % s.planet,EDGE,191,695,80,40)
	var story: bool = s.mode=="story"
	var terms := "预付 3 格燃料。故事结束后进入无尽航行。" if story else "升空不耗油。前往另一颗行星时结算航费。"
	L.para(confirm,terms,Rect2(EDGE,280,543,86),23)
	L.rule(confirm,EDGE,385,518)
	L.label(confirm,"下次着陆时转让旧店",EDGE,408,265,54,23,Ink.Fog)
	L.label(confirm,"+%d 星币" % Game.sale_value(),EDGE+245,407,266,54,26,Ink.Gold,UI.RIGHT)
	L.label(confirm,"随船保留",EDGE,467,224,52,23,Ink.Fog)
	L.label(confirm,"装备、库存、星币",EDGE+133,467,378,52,23,Ink.White,UI.RIGHT)
	var lost: Array = s.world.get("lost",[])
	if not lost.is_empty():
		L.label(confirm,"还有 %d 个遗失包没有取回。" % lost.size(),EDGE,552,572,42,21,Ink.Pink)
	L.label(confirm,"未完成的本地委托会取消。",EDGE,598,575,42,21,Ink.Gold)
	L.link(confirm,"Cancel",Rect2(EDGE,692,189,73),"","取消",handle_back,"返回船坞    Esc",Ink.White,23)
	L.action(confirm,"Launch",Rect2(300,692,287,73),"ship","起飞启航",Game.launch,"确认离开"+s.planet)


func _freight()->void:
	if is_instance_valid(confirm) or not Freight.accessible(Game.s):return
	var board:=preload("res://game/screen/freight_board.gd").new()
	frame.hide()
	confirm=board
	board.closed.connect(handle_back)
	board.changed.connect(_refresh)
	UI.place(self,board,UI.RECT,Control.MOUSE_FILTER_STOP)
	L.appear(board,Vector2(0,12))


func _journal(host: Control) -> void:
	var active: String = pick[4]
	if active not in SUBPAGES:
		active = "quest"
		pick[4] = active
	var names := ["委托与情报","航行记录"]
	var sub_w := [204, 184]
	var sx := 56.0
	for i in SUBPAGES.size():
		var key: String = SUBPAGES[i]
		var button := L.tab(host,Rect2(sx,124,sub_w[i],56),["signal","journal"][i],names[i],_pick.bind(key),names[i],active==key,20)
		button.name = "Journal_"+key
		sx += sub_w[i] + 12.0
	if Freight.accessible(Game.s):
		var label:="星港货单"
		if Freight.ready(Game.s):label="货单待签收"
		elif Freight.can_pack(Game):label="货单待封装"
		L.link(host,"Freight",Rect2(sx + 8.0,124,206,56),"ship",label,_freight,"跨星送货与食谱收藏    F",Ink.Gold,20)
	L.label(host,"星球种子  %08d" % Game.s.seed_id,RIGHT,126,WIDTH,52,19,Ink.Fog,UI.RIGHT)
	match active:
		"quest": _quest(host)
		"log": _logs(host)


func _quest(host: Control) -> void:
	var s := Game.s
	L.label(host,"古门情报",EDGE,218,320,54,30)
	L.label(host,"%d / %d" % [s.clues,3],720,218,176,54,25,Ink.Aqua,UI.RIGHT)
	for i in 3:
		var y := 296+110*i
		var found: bool = i<s.clues
		var hint: String = Game.clue_text(i+1) if found else ["今晚服务 3 位食客。","再开一晚店，打听守卫的弱点。","安装机库后，服务至少 3 位食客，其中要有星际客人。"][i]
		if not found and s.world.has("continent") and i>0:
			hint="招待三人，上桌一份当日鲜味。" if i==1 else "用当日收获招待三人，其中至少一位是星际客人。"
		L.label(host,"%02d" % [i+1],EDGE,y+8,68,48,24,Ink.Gold if found else L.BLUE)
		L.para(host,hint,Rect2(EDGE+68,y-2,740,78),21,Ink.White if found else Ink.Fog)
		if i<2: L.rule(host,EDGE+68,y+92,740)
	var place := "当地食客也许知道飞船需要什么。"
	if s.clues>0:
		place = "横坐标 %+d    古门深度 %d m" % [Cave.vault_column(Game.cave_seed(),s.world.has("continent")),Game.depth_meters(Game.gate_depth())]
	L.label(host,place,EDGE,656,780,48,21,Ink.Aqua)
	if s.boss_dead:
		L.label(host,"古门守卫已击败",EDGE,712,420,44,21,Ink.Gold)
	L.label(host,"食客委托",RIGHT,218,WIDTH,54,30)
	if s.quest.is_empty():
		L.display(host,Vector2(RIGHT+WIDTH/2,428),"journal")
		L.label(host,"暂无委托",RIGHT,522,WIDTH,48,22,Ink.Fog,UI.CENTER)
		return
	var key: String = s.quest.item
	L.label(host,"委托人  "+s.quest.client,RIGHT,296,WIDTH,48,21,Ink.Fog)
	UI.icon(host,key,Vector2(RIGHT+36,426),5.2)
	L.label(host,"交付 %d 份%s" % [s.quest.qty,Game.item_name(key)],RIGHT+104,376,285,48,24)
	L.label(host,"已有 %d 份" % Game.count(key),RIGHT+105,430,288,40,20,Ink.Fog)
	L.rule(host,RIGHT,516,WIDTH)
	L.label(host,"赏金 %d 星币   口碑 +3" % s.quest.reward,RIGHT,536,WIDTH,50,21,Ink.Gold)
	L.action(host,"Deliver",Rect2(1102,692,272,72),key,"交付物资",_deliver,"从仓库交付委托物资",Game.count(key)>=s.quest.qty)


func _deliver() -> void:
	_submit(Game.deliver())


func _logs(host: Control) -> void:
	var entries: Array = Game.s.log
	if entries.is_empty():
		L.display(host,Vector2(720,420),"journal")
		L.label(host,"暂无航行记录",420,510,600,56,24,Ink.Fog,UI.CENTER)
		return
	log_page = clampi(log_page,0,(entries.size()-1)/6)
	for i in 6:
		var idx := 6*log_page+i
		if idx>=entries.size(): break
		var event: Dictionary = entries[idx]
		var y := 224+70*i
		L.label(host,"%s  第 %d 天" % [event.planet,event.day],EDGE,y,315,52,20,L.BLUE)
		var message := L.label(host,event.text,392,y,959,52,21)
		UI.tip(message,event.text)
		if i<5: L.rule(host,EDGE,y+62,1296)
	var s := Game.s
	var summary := "停靠 %d 站    最深 %d 米    招待 %d 位食客" % [s.visited,Game.depth_meters(int(s.stats.get("deepest",0))),s.stats.get("served",0)]
	L.label(host,summary,EDGE,696,820,60,21,Ink.Fog)
	_pager(host,log_page,ceili(entries.size()/6.0))


func _trophies(host: Control) -> void:
	var awarded: Dictionary = Game.s.achievements
	var keys := C.REWARDS.keys()
	if not C.REWARDS.has(award):
		award = awarded.keys()[0] if not awarded.is_empty() and awarded.keys()[0] in keys else keys[0]
	L.label(host,"旅程纪念",EDGE,216,328,50,28)
	for i in keys.size():
		var id: String = keys[i]
		var gift: Array = C.REWARDS[id]
		var earned := awarded.has(id)
		var info := "%s  %s\n%s" % [gift[0],"第 %d 天" % awarded[id] if earned else "未点亮",gift[1]]
		L.token(host,Rect2(68+164*(i%5),286+152*(i/5),152,136),gift[2],gift[0],-1,id==award,earned,_view_badge.bind(id),info).name = "Award_"+id
	var selected: Array = C.REWARDS[award]
	L.display(host,Vector2(RIGHT+WIDTH/2,318),selected[2])
	L.label(host,selected[0],RIGHT,410,WIDTH,52,28,Ink.Gold,UI.CENTER)
	L.label(host,selected[1],RIGHT,482,WIDTH,54,20,Ink.White,UI.CENTER)
	var status := "第 %d 天获得" % awarded[award] if awarded.has(award) else "未点亮"
	L.label(host,status,RIGHT,546,WIDTH,46,20,Ink.Aqua if awarded.has(award) else L.BLUE,UI.CENTER)
	var progress := "星港勋章  %d / 96" % Game.s.book.earned.size()
	L.link(host,"Medals",Rect2(RIGHT+46,690,348,66),"achievement",progress,_open.bind("medals"),"收藏与成就    H",Ink.Aqua,22)


func _view_badge(id: String) -> void:
	award = id
	_refresh()


func _pager(host: Control, n: int, total: int) -> void:
	if total<=1: return
	L.link(host,"Prev",Rect2(1009,692,116,60),"","上一页",_page.bind(-1),"上一页    PgUp",Ink.Fog,20,n>0)
	L.label(host,"%d / %d" % [n+1,total],1116,692,121,60,22,Ink.Gold,UI.CENTER)
	L.link(host,"Next",Rect2(1295,692,109,60),"","下一页",_page.bind(1),"下一页    PgDn",Ink.Fog,20,n+1<total)


func _page(delta: int) -> void:
	log_page += delta
	_refresh(Vector2(0,delta*12))
