extends Control
## Cockpit instruments and belt, in desktop coordinates. The world remains
## interactive beneath SurveyTip. Shortcuts live exclusively in tooltips.

const UI = preload("res://game/ui/ui.gd")
const Cast = preload("res://game/art/cast.gd")
const Dial = preload("res://game/world/dive_instruments.gd")
const Journal = preload("res://game/world/dive_journal.gd")
const LIFE := Rect2(23, 22, 262, 78)
const DEPTH := Rect2(1122, 23, 255, 75)
const BELT := Rect2(465, 721, 516, 66)
const WINCH := Vector2(1375, 60)
const WEAPON := Vector2(491, 753)
const SUPPLY := ["med", "air", "bomb"]
const AQUA := Color("69d3fb")
const ALERT := Color("ff7057")
const BRASS := Color("ac673c")

var dive
var _rail: Control
var _dialogs: Control
var _regions := {}
var _active := ""
var _notes: Array = []
var _sample := 0.0


# Real engine hover delay, pointer tracking and accessibility settings. No
# controls are drawn simply because the diver is near an interactable tile.
class SurveyTip extends Control:
	var dive

	func _make_custom_tooltip(for_text: String) -> Object:
		return UI.Hover.new(self,for_text,true,(dive.actor-dive.view.cam)*3.0)

	func _get_tooltip(at: Vector2) -> String:
		if not Game.settings.hints or not dive.card.is_empty() or dive.recovering:
			return ""
		if not dive._cursor_valid or dive._left_held or dive._right_held:
			return ""
		if dive.firing > 0.0 or dive.drill_cell != dive.NONE:
			return ""
		var p: Vector2 = at / 3.0 + dive.view.cam
		for cache in dive.caches:
			if p.distance_squared_to(dive.cache_pos(cache)) < 196.0:
				var label := "遗失包" if cache.kind == "lost" else "物资箱"
				return label + "   ·   E 拾取\n" + Game.cost_text(cache.items)
		if Rect2(dive.actor - Vector2(10, 17), Vector2(20, 27)).has_point(p):
			return "A / D 移动     空格跳跃\nS 下钻     W 收绳     F 悬停"
		for foe in dive.fauna.mobs:
			var boss: bool = foe.kind == "boss"
			if p.distance_squared_to(foe.p) < (900.0 if boss else 132.0):
				var name_text: String = dive.fauna.STATS[foe.kind][0]
				var action := "蓄力时用脉冲枪击穿甲壳" if boss else "右键攻击     K 自动锁定"
				return "%s    %d / %d\n%s" % [name_text, foe.hp, foe.total, action]
		var tile: Vector2i = dive.tile_at(p)
		var kind: String = dive.cave.tile(tile.x, tile.y)
		match kind:
			"air": return ""
			"lava": return "熔岩  ·  高温灼伤"
			"swamp": return "沼泽  ·  减速"
			"water": return "暗河  ·  加倍耗氧"
			"bedrock": return "基岩  ·  无法开凿"
			"gate":
				return "古门封印   %d / 3" % int(Game.s.clues) if int(Game.s.clues) < 3 else "古门  ·  左键开启"
		return dive.tile_title(kind) + "   ·   左键凿岩\nS 向下钻探     J + 方向键定向开凿"


func setup(screen) -> void:
	dive = screen
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rail = UI.layer(self)
	var survey := SurveyTip.new()
	survey.dive = dive
	UI.place(_rail, survey, UI.RECT, Control.MOUSE_FILTER_PASS)
	_target("health", Rect2(23, 22, 262, 39))
	_target("air_stat", Rect2(23, 61, 262, 39))
	_target("position", Rect2(1122, 24, 207, 74), dive.toggle_card.bind("map"))
	_target("rope", Rect2(1331, 16, 89, 90), dive.toggle_hover)
	_target("weapon", Rect2(453, 714, 77, 79), dive.swap_weapon)
	for i in SUPPLY.size():
		_target(SUPPLY[i], Rect2(532 + i * 55, 721, 55, 66), dive.use_supply.bind(SUPPLY[i]))
	_target("pack", Rect2(700, 721, 78, 66), dive.toggle_card.bind("pack"))
	_target("map", Rect2(779, 721, 65, 66), dive.toggle_card.bind("map"))
	_target("return", Rect2(846, 721, 135, 66), dive.toggle_card.bind("return"))
	_target("boss", Rect2(500, 19, 440, 62))
	_dialogs = UI.layer(self, UI.RECT, true)
	_dialogs.hide()
	tick(0.0)


func _target(id: String, area: Rect2, action := Callable()) -> void:
	var target: Control
	if action.is_valid():
		target = UI.button(_rail, "", area, action, "bare")
	else:
		target = UI.layer(_rail, area, true)
	target.mouse_entered.connect(_over.bind(id))
	target.mouse_exited.connect(_over.bind(""))
	_regions[id] = target


func _over(id: String) -> void:
	_active = id
	queue_redraw()


func _tooltips() -> void:
	if not Game.settings.hints:
		for target in _regions.values():
			target.tooltip_text = ""
		return
	_regions.health.tooltip_text = "生命    %d / %d\nA / D 移动    空格跳跃    S 下钻" % [ceili(dive.hp), int(dive.hp_max)]
	_regions.air_stat.tooltip_text = "氧气    %d / %d 秒\n2 使用氧气罐" % [ceili(dive.oxygen), int(dive.air_max)]
	_regions.position.tooltip_text = "M 洞穴地图   ·   横坐标 %+d" % dive.tile_at(dive.actor).x
	_regions.rope.tooltip_text = "牵引绳    %.1f / %d 米\nW 收绳    F 悬停或松开" % [dive.rope.length / 20.0, int(Game.attr("rope"))]
	_regions.weapon.tooltip_text = Game.item_name(Game.s.weapon) + "    ·    Q 切换\n右键攻击    K 自动锁定\n左键凿岩    J 定向开凿"
	_regions.med.tooltip_text = "1   医疗包    ·    恢复 55% 生命"
	_regions.air.tooltip_text = "2   氧气罐    ·    补充 60% 氧气"
	_regions.bomb.tooltip_text = "3   爆破弹    ·    炸开附近岩层"
	_regions.pack.tooltip_text = "Tab 背包    ·    E 拾取\n负重 %s / %d 千克     容量 %d / %d 格" % [
		str(Game.weight()), int(Game.attr("weight")), Game.volume(), int(Game.attr("volume"))]
	_regions.map.tooltip_text = "M 洞穴地图    ·    古门与回收信标"
	_regions["return"].tooltip_text = "R 收绳返航    ·    结束当天探索"
	_regions.boss.tooltip_text = "脉冲枪在守卫蓄力时造成三倍伤害。"


func _has_boss() -> bool:
	return dive.fauna.boss_active and not dive.fauna.guardian.is_empty()


func tick(dt: float) -> void:
	for i in range(_notes.size() - 1, -1, -1):
		_notes[i].age += dt
		if _notes[i].age >= 1.04:
			_notes.remove_at(i)
	_sample -= dt
	if _sample <= 0.0:
		_sample = 0.16
		_regions.boss.visible = _has_boss()
		_tooltips()
	queue_redraw()


func _draw() -> void:
	if not dive or not dive.card.is_empty():
		return
	_floaters()
	_vitals()
	_bearing()
	_equipment()
	if _has_boss():
		_guardian()
	_status()


func _vitals() -> void:
	Dial.plate(self, LIFE)
	var urgent: bool = dive.hp <= dive.hp_max * 0.2
	var out: bool = dive.oxygen <= 25.0
	var hp_color := ALERT if urgent else Color("ff7964")
	var oxygen_color := ALERT if out else AQUA
	Cast.item(self, Vector2(49, 46), "heart", 2.25)
	Cast.item(self, Vector2(49, 77), "oxygen", 2.25)
	Dial.scale_bar(self, Rect2(73, 40, 132, 13), dive.hp / dive.hp_max, hp_color)
	Dial.scale_bar(self, Rect2(73, 71, 132, 13), dive.oxygen / dive.air_max, oxygen_color)
	Dial.caption(self, Vector2(242, 45), str(ceili(dive.hp)), 21, ALERT if urgent else Dial.PAPER)
	Dial.caption(self, Vector2(242, 76), "%d秒" % ceili(dive.oxygen), 18, ALERT if out else UI.SKY)
	if _active in ["health", "air_stat"]:
		draw_rect(Rect2(27, 35 if _active == "health" else 65, 3, 21), Dial.WARM)


func _bearing() -> void:
	var x: int = dive.tile_at(dive.actor).x
	var title: String = dive.cave.layer_name(dive.depth) if dive.depth > 0 else "地表井口"
	var heading := "原点" if x == 0 else (("西 %d 米" if x < 0 else "东 %d 米") % absi(x))
	var ratio: float = dive.rope.length / dive.rope.max_length
	var color := ALERT if ratio >= 0.97 else (Dial.SEA if dive.suspended else Dial.WARM)
	Dial.plate(self, DEPTH)
	Dial.caption(self, Vector2(1188, 47), title, 20, Dial.WARM if _active == "position" else Dial.PAPER)
	Dial.caption(self, Vector2(1188, 76), heading, 16, Dial.FOG)
	draw_rect(Rect2(1241, 37, 2, 46), Dial.CHROME)
	Dial.caption(self, Vector2(1288, 46), "%d 米" % dive.depth, 23)
	Dial.caption(self, Vector2(1288, 75), "%.1f/%d" % [dive.rope.length / 20.0, int(Game.attr("rope"))], 17, color)
	# The spool itself is a radial cable gauge. Mint means the brake is set.
	draw_circle(WINCH + Vector2(0, 3), 44, Color("030819ac"))
	draw_circle(WINCH, 44, Dial.BLACK)
	draw_circle(WINCH, 42, Dial.LIP if _active == "rope" else Dial.CHROME)
	draw_circle(WINCH, 39, Dial.GLASS)
	for i in 20:
		var axis := Vector2.from_angle(PI * 0.75 + i * PI * 1.5 / 19.0)
		var length := 27 if i % 5 == 0 or i == 19 else 30
		var tint := color if i < ceili(ratio * 20) else Color("455366")
		draw_line(WINCH + axis * length, WINCH + axis * 35, tint, 4)
	Cast.item(self, WINCH, "rope", 3.4)
	if dive.suspended:
		for dx in [-4, 2]:
			draw_rect(Rect2(WINCH + Vector2(dx, 25), Vector2(3, 8)), color)
	else:
		Dial.pin(self, WINCH + Vector2(0, 30))


func _divider(x: int) -> void:
	draw_rect(Rect2(x, 732, 2, 43), Dial.BLACK)
	draw_rect(Rect2(x + 2, 732, 1, 43), Dial.CHROME)


func _equipment() -> void:
	Dial.plate(self, BELT, Color("171e2afc"), Color("5d6370"), 14)
	var gold := Color("ffe59c") if _active == "weapon" else Dial.WARM
	draw_circle(WEAPON + Vector2(0, 2), 40, Dial.BLACK)
	draw_circle(WEAPON, 38, BRASS)
	draw_circle(WEAPON, 36, gold)
	draw_circle(WEAPON, 33, Dial.BLACK)
	draw_circle(WEAPON, 29, Color("393341") if _active == "weapon" else Color("242a3a"))
	Cast.item(self, WEAPON, Game.s.weapon, 4.0)
	if dive.strike_cooldown > 0:
		var rate := 0.24 if Game.s.weapon == "pulse" else 0.36
		var arc := clampf(dive.strike_cooldown / rate, 0.0, 1.0)
		draw_arc(WEAPON, 31, -PI / 2, -PI / 2 + TAU * arc, 30, UI.MINT, 3)
	for i in SUPPLY.size():
		var id: String = SUPPLY[i]
		var p := Vector2(556 + i * 55, 751)
		_lamp(p, id)
		var count := int(Game.s.consumables.get(id, 0))
		Cast.item(self, p, id, 3.0)
		if count == 0:
			draw_rect(Rect2(p - Vector2(18, 18), Vector2(36, 36)), Color("111a2bac"))
		Dial.caption(self, p + Vector2(17, 15), str(count), 18, UI.SKY if count else ALERT, 5)
	_divider(695)
	_lamp(Vector2(736, 752), "pack")
	Cast.item(self, Vector2(727, 753), "pack", 3.4)
	for i in 2:
		var ratio := Game.weight() / Game.attr("weight") if i == 0 else Game.volume() / Game.attr("volume")
		var tint := Dial.WARM if i == 0 else Dial.SEA
		var x := 752 + i * 9
		draw_rect(Rect2(x, 737, 7, 34), Dial.BLACK)
		var h := roundf(30.0 * ratio)
		draw_rect(Rect2(x + 1, 739, 5, 30), Dial.CHROME)
		draw_rect(Rect2(x + 1, 769 - h, 5, h), ALERT if ratio >= 1.0 else tint)
	_lamp(Vector2(809, 752), "map")
	Cast.item(self, Vector2(809, 753), "map", 3.35)
	for cache in dive.caches:
		if cache.kind == "lost" or cache.items.has("core"):
			draw_rect(Rect2(823, 732, 10, 10), Dial.BLACK)
			draw_rect(Rect2(825, 734, 6, 6), Dial.WARM if cache.items.has("core") else ALERT)
			break
	var button := Rect2(846, 728, 128, 52)
	Dial.cut(self, button, BRASS, 9)
	button.size.y -= 4
	Dial.cut(self, button, Color("ffe7a1") if _active == "return" else Dial.WARM, 9)
	Cast.item(self, Vector2(874, 752), "ship", 2.9)
	Dial.caption(self, Vector2(931, 751), "返航", 21, Color("351e21"))


func _lamp(p: Vector2, id: String) -> void:
	if _active == id:
		Dial.cut(self, Rect2(p - Vector2(24, 23), Vector2(48, 48)), Color("554536"), 7)
		draw_rect(Rect2(p + Vector2(-13, 25), Vector2(26, 3)), Dial.WARM)


func _guardian() -> void:
	var actor: Dictionary = dive.fauna.guardian
	var tint := Dial.SEA if actor.state == "charge" else ALERT
	Dial.plate(self, Rect2(504, 20, 432, 57), Color("231d2bfa"), Color("85564e"))
	Cast.item(self, Vector2(535, 48), "core", 2.65)
	Dial.caption(self, Vector2(604, 47), "古门守卫", 20)
	Dial.scale_bar(self, Rect2(668, 41, 244, 16), float(actor.hp) / actor.total, tint, 20)


func _status() -> void:
	var line := ""
	var tint := ALERT
	if dive.recovering:
		line = "返航中"
		tint = Dial.SEA
	elif dive.exposure == "lava":
		line = "高温灼伤"
	elif dive.oxygen < 25:
		line = "缺氧"
	elif dive.hp <= dive.hp_max * 0.2:
		line = "生命垂危"
	elif dive.hint_time > 0.0:
		line = dive.hint_text
		tint = Dial.PAPER
	elif dive.rope.max_length - dive.rope.length < 2.0:
		line = "牵引绳已绷紧"
		tint = Dial.WARM
	if not line.is_empty():
		Dial.caption(self, Vector2(720, 681), line, 21, tint, 7)


func float_text(p: Vector2, text: String, color: Color, pickup: bool = false) -> void:
	if pickup and absf(p.x - dive.actor.x) < 21.0:
		p.x = dive.actor.x + (32.0 if dive.actor.x - dive.view.cam.x < 380.0 else -32.0)
	for note in _notes:
		if absf(note.p.x - p.x) < 41.0 and absf(note.p.y - p.y) < 35.0:
			note.p.y -= 8
	if _notes.size() >= 9:
		_notes.pop_front()
	_notes.append({"p": p, "text": text, "age": 0.0, "color": color})


func _floaters() -> void:
	for note in _notes:
		var p: Vector2 = (note.p - dive.view.cam) * 3.0 - Vector2(0, 49.0 + 63.0 * note.age)
		var alpha := clampf((1.04 - note.age) / 0.3, 0.0, 1.0)
		var width := UI.FONT.get_string_size(note.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		var start := (p + Vector2(-width * 0.5, 7)).round()
		draw_string_outline(UI.FONT, start, note.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, 6, Color(Dial.BLACK, alpha))
		draw_string(UI.FONT, start, note.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(note.color, alpha))


func rebuild_card() -> void:
	UI.clear(_dialogs)
	var active: bool = not dive.card.is_empty()
	_dialogs.visible = active
	_rail.visible = not active
	_active = ""
	queue_redraw()
	if active:
		Journal.open(_dialogs, dive)
	else:
		_sample = 0.0
		tick(0.0)
