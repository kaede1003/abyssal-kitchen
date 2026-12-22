extends Control
const S = preload("res://tests/combat_lab/skin.gd")
const UI = S.UI
const Rules = S.Rules
const Gear = Rules.Arsenal
const Gems=Gear.Gems
const TABS := ["装配", "目标", "道具", "特效", "宝石"]
var desk
var page := 0
var body: Control
var draft: Dictionary
var profile: Dictionary


func attach(host) -> void:
	desk = host
	S.Breeze.backplate(self, Rect2(Vector2.ZERO, size), .86)
	body = UI.layer(self, Rect2(18, 13, size.x - 36, size.y - 26))
	refresh()

func refresh() -> void:
	if not is_inside_tree(): return
	draft = desk.draft
	profile = Rules.profile(draft)
	UI.clear(body)
	for i in TABS.size():
		S.word(body, Rect2(i * 76, 0, 73, 43), TABS[i], jump_to.bind(i), "", i == page, 21)
		if i == page: UI.swatch(body, Rect2(i * 76 + 16, 41, 42, 3), S.GOLD)
	S.divider(body, 55)
	match page:
		0: _gear()
		1: _target()
		2: _items()
		3: _fx()
		4: _gems()
	S.divider(body, 532)
	_footer()


func jump_to(index: int) -> void:
	page = index
	refresh()


func change(key: String, value: Variant, group := "", redraw := true) -> void:
	if group.is_empty():
		if key == "weapon" and value == draft.weapon: return
		draft[key] = value
	else:
		draft[group][key] = value
	if key in ["weapon","alternate"]:
		draft.tuning.clear()
		if key=="weapon":draft.alternate=false
		if key=="weapon" and value=="lance":draft.rounds=mini(draft.rounds,27)
	if key == "cover" and value: draft.distance = maxf(3.5, draft.distance)
	if key == "target" and value not in Rules.FOES: draft.count = 1
	desk.edited()
	if redraw: refresh.call_deferred()


func num(x: int, y: int, label: String, key: String, group := "", width := 184) -> void:
	var local := group == "tuning"
	var bounds: Array = Rules.LIMITS.get(key, [])
	var value: float = draft.get(key, 0)
	var help: String = S.HINT.get(key, label)
	if key=="rounds":
		if draft.weapon=="lance":bounds=[-1,27,1]
		help="含弹匣的总量，-1 为出厂配额，0 为空枪"
	if group == "supplies":
		value = draft.supplies[key]
		bounds = [0, 99, 1]
		help = "本轮开始时携带的数量"
	elif group == "fx":
		value = draft.fx[key]
		bounds = Rules.VISUAL[key]
	elif local:
		value = profile[key]
		bounds = Rules.TUNING[key]
	if key == "count" and group.is_empty(): help = "普通目标可同时放置 1–5 只"
	var update := func(v):
		change(key, v, group, key in ["level", "armor"] or local)
	S.number(body, Rect2(x, y, width, 37), label, value, bounds, update, help, local and key in draft.tuning, key == "health")


func _title(y: int, label: String) -> void:
	UI.label(body, label, Rect2(3, y, 240, 34), 18, S.MINT)


func _gear() -> void:
	for i in Gear.WEAPONS.size():
		var id: String = Gear.WEAPONS[i]
		S.pick(body, Rect2(76 * i, 68, 73, 83), id, id == draft.weapon,
			change.bind("weapon", id), Gear.LABELS[id], Gear.DESCRIPTIONS[id], "tool")
	num(0, 166, "等级", "level")
	num(195, 166, "护甲", "armor")
	_title(216, "配件    %d / 2" % draft.parts.size())
	if not draft.parts.is_empty():
		S.word(body, Rect2(285, 215, 94, 34), "卸下全部", change.bind("parts", []), "", false, 16)
	for i in Gear.PARTS.size():
		var id: String = Gear.PARTS[i]
		S.pick(body, Rect2(195 * (i % 2), 254 + (i / 2) * 46, 184, 43), id, id in draft.parts,
			_module.bind(id), Gear.LABELS[id], Gear.DESCRIPTIONS[id], "module")
	_title(349, "攻击参数")
	if draft.weapon in Gear.MODES:
		var name_alt:String=Gear.MODES[draft.weapon]
		S.word(body,Rect2(111,348,144,34),name_alt+"    V",change.bind("alternate",not draft.alternate),
			"切换至"+(Gear.LABELS[draft.weapon] if draft.alternate else name_alt)+"，切换时清除覆盖参数",draft.alternate,17)
	S.word(body, Rect2(266, 348, 113, 34), "还原默认", change.bind("tuning", {}), "清除全部武器和防护覆盖值", false, 16)
	num(0, 389, "威力", "power", "tuning")
	num(195, 389, "间隔", "cooldown", "tuning")
	num(0, 437, "射程", "reach", "tuning")
	if draft.alternate:
		var details:={"pulse":"击中或到达射程后，分射两束激光。", "scatter":"弧线投掷，溅射随距离衰减。", "arc":"按住右键甩动，每次放电最多击中三人。"}
		UI.label(body,details[draft.weapon],Rect2(3,485,376,36),17,S.MINT)
	elif draft.weapon == "arc":
		num(195, 437, "目标", "count", "tuning")
		num(0, 485, "跳距", "chain_distance", "tuning")
		num(195, 485, "保留", "chain_scale", "tuning")
	elif draft.weapon != "blade":
		num(195, 437, "贯穿", "pierce", "tuning")
		if draft.weapon == "scatter":
			num(0, 485, "弹数", "count", "tuning")
			num(195, 485, "半角", "spread", "tuning")


func _gems()->void:
	var pair:Array=draft.gems
	_title(69,"镶嵌    %d / 2"%pair.size())
	S.word(body,Rect2(205,66,84,36),"反转",change.bind("gems",[pair.back(),pair.front()] if pair.size()==2 else pair.duplicate()),"交换触发与效果",pair.size()==2,17)
	S.word(body,Rect2(292,66,84,36),"取下",change.bind("gems",[]),"清空两孔",false,17)
	for i in Gems.LEGACY_IDS.size():
		var id:String=Gems.LEGACY_IDS[i]
		var spot:=Vector2(i%2*192,118+i/2*53)
		S.Breeze.key(body,Rect2(spot,Vector2(185,46)),_gem.bind(id),Gems.DESCRIPTIONS[id],func(b):
			var ink:Color=Gems.TINT[id]
			if b.is_hovered() or id in pair:b.draw_rect(Rect2(0,0,185,46),Color(ink,.16))
			Gems.icon(b,Vector2(26,24),id,40)
			S.text(b,54,30,Gems.LABELS[id],19,ink)
			if id in pair:S.text(b,145,30,str(1+pair.find(id)),20,S.GOLD)
		)
	S.divider(body,290)
	if not pair.is_empty():
		var text:String=Gems.requirement(draft.weapon,pair.front())+"  →  "+Gems.ACTION[pair.back()]
		UI.label(body,text,Rect2(5,300,368,47),22,Gems.TINT[pair.back()])
		UI.label(body,"追加 %d%% · 攻击间隔 %.2f 秒"%[Gems.bonus(pair),profile.cooldown],Rect2(5,348,369,38),19,S.WHITE)
		UI.label(body,Gems.detail(pair),Rect2(5,391,370,38),18,S.GOLD)
	else:
		UI.label(body,"首颗决定触发，次颗决定效果",Rect2(5,342,370,42),20,S.DIM)
	var telemetry:=UI.label(body,"",Rect2(5,458,370,48),18,S.MINT)
	telemetry.name="GemMetrics"
	refresh_counts()

func _gem(id:String)->void:
	var pair:Array=draft.gems.duplicate()
	if id in pair:pair.erase(id)
	else:
		if pair.size()==2:pair.pop_back()
		pair.append(id)
	change("gems",pair)

func _module(id: String) -> void:
	var parts: Array = draft.parts.duplicate()
	if id in parts: parts.erase(id)
	elif parts.size() < 2: parts.append(id)
	else:
		desk.notify("最多两个配件，请先卸下一件")
		return
	change("parts", parts)


func _target() -> void:
	var id: String = draft.target
	var boss := id.begins_with("B")
	UI.label(body, S.target_name(id), Rect2(2, 65, 245, 40), 21, S.WHITE)
	S.word(body, Rect2(247, 67, 62, 37), "生物", change.bind("target", "golem"), "", not boss, 18)
	S.word(body, Rect2(315, 67, 64, 37), "首领", change.bind("target", "B014"), "", boss, 18)
	if boss:
		for i in 16:
			var code := "B%03d" % (i + 1)
			S.pick(body, Rect2((i % 4) * 95, 111 + (i / 4) * 56, 92, 55), code, id == code,
				change.bind("target", code), "", code + "  " + S.target_name(code), "boss")
	else:
		for i in Rules.FOES.size():
			var code: String = Rules.FOES[i]
			S.pick(body, Rect2(i * 76, 116, 74, 82), code, id == code,
				change.bind("target", code), S.target_name(code), S.target_name(code), "beast")
		for i in Rules.ELITES.size():
			var code: String = Rules.ELITES.keys()[i]
			S.word(body, Rect2(i * 127, 216, 124, 41), S.target_name(code), change.bind("target", code),
				"精英    %s   %d 米" % [code, Rules.ELITES[code]], code == id, 17)
		if id in Rules.FOES:
			num(0, 281, "数量", "count")
			UI.label(body, "基础生命    %d" % S.Fauna.STATS[id][1], Rect2(197, 281, 178, 37), 18, S.MINT)
		else:
			var base: int = S.Fauna.Elites.HOMES[Rules.ELITES[id]][4]
			UI.label(body, "精英    ×1          基础生命    %d" % base, Rect2(3, 281, 376, 37), 18, S.MINT)
	num(0, 345, "生命", "health")
	num(195, 345, "间距", "distance")
	num(0, 391, "伤害", "damage_scale")
	num(195, 391, "攻速", "attack_speed")
	num(0, 437, "移速", "speed_scale")
	S.word(body, Rect2(195, 437, 184, 37), "硬掩体    " + ("开" if draft.cover else "关"),
		change.bind("cover", not draft.cover), "在两方出生点间生成五格高的基岩墙", draft.cover, 18)
	S.word(body, Rect2(0, 483, 184, 38), "实战", change.bind("still", false),
		"让敌人在场地中行动、蓄力和进攻", not draft.still)
	S.word(body, Rect2(195, 483, 184, 38), "站桩", change.bind("still", true),
		"固定目标，保留护甲与碰撞。首领的共鸣阶段会锁血", draft.still)


func _items() -> void:
	var labels := ["医疗包", "氧气罐", "爆破弹"]
	_title(70, "随身库存")
	if draft.weapon in Gear.Magazines.ORDERS:num(195,68,"弹药","rounds")
	for i in Rules.ITEMS.size():
		var id: String = Rules.ITEMS[i]
		var y := 113 + 54 * i
		UI.icon(body, id, Vector2(20, y + 18), 2.8)
		num(46, y, labels[i], id, "supplies", 206)
		S.word(body, Rect2(264, y, 115, 37), "使用", desk.consume.bind(id), "本轮使用   %d" % (i + 1), false, 18)
	S.divider(body, 280)
	_title(292, "出生状态    %")
	num(0, 334, "生命", "hp_pct")
	num(195, 334, "氧气", "air_pct")
	_title(384, "自动补给阈值    %")
	num(0, 421, "修复", "med_threshold")
	num(195, 421, "补氧", "air_threshold")
	num(0, 478, "汲能", "heal", "tuning")
	num(195, 478, "减伤", "guard", "tuning")


func _fx() -> void:
	_title(69, "画面倍率")
	S.word(body, Rect2(269, 69, 110, 34), "还原默认", change.bind("fx", Rules.FX.duplicate()), "", false, 16)
	var fields := ["shake", "sparks", "beam_width", "duration"]
	var labels := ["镜头震动", "粒子数量", "光束宽度", "特效寿命"]
	for i in fields.size():
		var key: String = fields[i]
		num(0, 116 + 55 * i, labels[i], key, "fx", 379)
	S.divider(body, 343)
	_title(356, "调试显示")
	S.word(body, Rect2(0, 401, 184, 41), "伤害飘字    " + ("开" if draft.fx.numbers else "关"),
		change.bind("numbers", not draft.fx.numbers, "fx"), "控制受击、格挡和修复数字", draft.fx.numbers, 18)
	S.word(body, Rect2(195, 401, 184, 41), "碰撞体    " + ("开" if desk.outlines else "关"),
		func():
			desk.outlines = not desk.outlines
			desk.redraw()
			refresh.call_deferred(),
		"青圈可伤，橙圈护甲或不可达，虚线为当前瞄准方向", desk.outlines, 18)
	var line := UI.label(body, "", Rect2(2, 467, 375, 42), 17, S.DIM)
	line.name = "Telemetry"
	refresh_counts()

func refresh_counts() -> void:
	if page==4 and body.has_node("GemMetrics"):
		body.get_node("GemMetrics").text="实测    %d 次    伤害 %d    修复 %d"%[desk.trial.gem_procs,desk.trial.gem_damage,roundi(desk.trial.gem_healed)]
	if page != 3 or not body.has_node("Telemetry"): return
	var v = desk.trial.view
	body.get_node("Telemetry").text = "累计粒子   %d      峰值   %d      闪光   %d" % [v.emitted, v.peak, v.flashes]

func _footer() -> void:
	_title(541, "驾驶")
	for i in Rules.PILOTS.size():
		S.word(body, Rect2(63 * i, 580, 61, 38), S.PILOT_NAMES[i], change.bind("pilot", Rules.PILOTS[i]),
			S.PILOT_HINTS[i], draft.pilot == Rules.PILOTS[i], 18)
	num(0, 633, "种子", "seed", "", 197)
	num(207, 633, "时长", "seconds", "", 172)
