extends Control
## Cockpit instruments and belt, in desktop coordinates. The world remains
## interactive beneath SurveyTip. Shortcuts live exclusively in tooltips.

const UI = preload("res://game/ui/ui.gd")
const Cast = preload("res://game/art/cast.gd")
const Dial = preload("res://game/world/dive_instruments.gd")
const Journal = preload("res://game/world/dive_journal.gd")
const Overlay = preload("res://game/field/overlay.gd")
const WINCH := Vector2(1366, 62)
const MINI := Rect2(1193, 119, 213, 117)
const VITALS := Rect2(18, 14, 389, 99)
const NAVIGATOR := Rect2(1178, 14, 244, 236)
const BELT := Rect2(515, 700, 414, 93)
const MAGAZINE := Rect2(561, 652, 160, 43)
const NAV_KEYS := Rect2(18, 706, 181, 87)
const CARGO := Rect2(1178, 706, 244, 87)
const BOSS := Rect2(231, 713, 920, 78)
const RAID_BELT := Rect2(515,14,414,93)
const RAID_MAGAZINE := Rect2(945,38,160,43)
const FACE := Vector2(70, 60)
const MEDALS := Vector2(1230, 754)
const BAG := Vector2(1310, 754)
const MAP := Vector2(68, 751)
const HOME := Vector2(150, 751)
const TOOLS := ["drill", "weapon", "med", "air", "bomb"]
const SUPPLY := ["med", "air", "bomb"]
const ALERT := Color("ff817e")

var dive
var _rail: Control
var _dialogs: Control
var _regions := {}
var _active := ""
var _notes: Array = []
var _sample := 0.0
var _hand := "drill"
var _last_weapon := ""
var _in_battle := false
var _opponent:Dictionary={}
var _trailing := 0.0


# Round controls use their drawn footprint. Their corners remain interactive
# with the world underneath, including when the active tool is raised.
class RoundTarget extends Button:
	var radius := 0.0
	var lower_label := false

	func _has_point(at: Vector2) -> bool:
		var offset := at - Vector2(radius, radius)
		if lower_label and offset.x > 0.0 and offset.x < 96.0 and absf(offset.y) < 18.0:
			return true
		return offset.length_squared() <= radius * radius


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
		if not dive.surveyed(dive.tile_at(p)):return ""
		if "lifeboat" in dive:
			var sos:=str(dive.lifeboat.tip(dive,p))
			if not sos.is_empty():return sos
		if "reflector" in dive:
			var gate_hint:=str(dive.reflector.tip(dive,p))
			if not gate_hint.is_empty():return gate_hint
		if "convoy" in dive:
			var signal_tip:=str(dive.convoy.tip(dive,p))
			if not signal_tip.is_empty():return signal_tip
		if "reef" in dive:
			var sea_tip:=str(dive.reef.tip(dive,p))
			if not sea_tip.is_empty():return sea_tip
		if "wilds" in dive:
			var life_tip:=str(dive.wilds.tip(dive,p))
			if not life_tip.is_empty():return life_tip
		if "saga" in dive:
			var chapter_tip:=str(dive.saga.tip(dive,p))
			if not chapter_tip.is_empty():return chapter_tip
		if "trek" in dive:
			var cache_tip:=str(dive.trek.tip(dive,p))
			if not cache_tip.is_empty():return cache_tip
		if "trials" in dive:
			var trial_tip:=str(dive.trials.tip(dive,p))
			if not trial_tip.is_empty():return trial_tip
		if "field_build" in dive:
			var gear_tip:=str(dive.field_build.tip(dive,p))
			if not gear_tip.is_empty():return gear_tip
		if "depth_events" in dive:
			var event_tip:=str(dive.depth_events.tip(dive,p))
			if not event_tip.is_empty():return event_tip
		if "dens" in dive.fauna:
			var den:=str(dive.fauna.dens.tip(dive.fauna,p))
			if not den.is_empty():return den
		if "hearth" in dive:
			var stoke:=str(dive.hearth.tip(dive,p))
			if not stoke.is_empty():return stoke
		for cache in dive.caches:
			if p.distance_squared_to(dive.cache_pos(cache)) < 196.0:
				var label := "遗失包" if cache.kind == "lost" else ("落果" if cache.kind=="fruit" else "物资箱")
				return label + "   ·   E 拾取\n" + Game.cost_text(cache.items)
		if Rect2(dive.actor - Vector2(10, 17), Vector2(20, 27)).has_point(p):
			return "A / D 移动     空格跳跃\nS 下钻     W 收绳     按住 F 喷气"
		for foe in dive.fauna.mobs:
			var boss: bool = foe.kind == "boss"
			if boss and not dive.fauna.boss_active: continue
			if not boss and not foe.has("hunt") and p.distance_squared_to(foe.p)>324: continue
			var near:=false
			var section:=-2
			for hitbox in dive.fauna._targets(foe,false):
				var point:=Vector2(hitbox.x,hitbox.y)
				if p.distance_squared_to(point)>hitbox.z*hitbox.z: continue
				if not dive.fauna._target_visible(foe,point): continue
				near=true
				if foe.has("plates"):section=dive.fauna.wyrm.section(point)
				break
			if near:
				if foe.has("hunt"):return foe.hunt_title+" · "+foe.trait_name+"\n"+foe.hunt_hint
				var name_text: String = dive.fauna.boss_name() if boss else dive.fauna.STATS[foe.kind][0]
				if foe.get("elite",0)>0:
					name_text=dive.fauna.Elites.HOMES[foe.elite][2]
				if section>=0:
					return "%s · 节甲\n%s"%[name_text,dive.fauna.boss_hint()]
				if section==-1:
					name_text+=" · 颅甲" if foe.plates.count(0)<6 else " · 头部"
				var action := "右键攻击     K 自动锁定"
				match foe.kind:
					"boss": action = dive.fauna.boss_hint()
					"hound": action = dive.fauna.Hound.HINT
					"sun_tail","fruit_ape","skater": action = dive.fauna.Native.INFO[foe.kind]
					"mole": action = "听见钻声会掘开脆岩，致密岩能挡住它。"
					"crab": action = "涨水时逃往高处，逃跑时受双倍伤害。"
					"bat": action = "翅膀沾水会坠地，此时受双倍伤害。"
					"golem": action = "引水冷却或排空熔岩，破甲后受双倍伤害。"
				match int(foe.get("elite",0)):
					26: action="钳击向两边扫过地面，收绳越过波峰。"
					58: action="地刺会锁住三处落点，撤向空隙或攀高。"
					92: action="炉心喷出三束射线。避开标线，引水冷却。"
				if foe.get("elite",0)>0:
					if foe.has("snare"):action+="\n"+dive.fauna.Elites.Anchor.NOTE
					if dive.fauna.Elites.Forms.applies(foe):action+="\n绕开金甲，趁青环亮起反击。"
					var zone:int=dive.fauna.Elites.Salvo.biome()
					if zone>=0:action+="\n"+dive.fauna.Elites.Salvo.HINTS[zone]
				var tactics:=preload("res://game/world/district_hunters.gd").hint(foe)
				if not tactics.is_empty():action+="\n"+tactics
				if boss or foe.get("elite",0)>0:return name_text+"\n"+action
				return "%s    %d / %d\n%s" % [name_text, foe.hp, foe.total, action]
		var tile: Vector2i = dive.tile_at(p)
		if "ambience" in dive:
			var vent_tip:String=dive.ambience.tip(dive,tile)
			if not vent_tip.is_empty():return vent_tip
		if "shops" in dive:
			var shop:Dictionary=dive.shops.find(dive,tile)
			if not shop.is_empty():return shop.name+"   ·   E 交易"
		if "harvest" in dive and not dive.harvest.tip(tile).is_empty():return dive.harvest.tip(tile)
		if dive.cave.get("sites") != null:
			var note: String = dive.cave.sites.tip(tile)
			if not note.is_empty():
				return note
		if dive.life:
			var hint:String=dive.life.tip(tile)
			if not hint.is_empty():return hint
		if "flora" in dive and dive.flora:
			var plant: String=dive.flora.tip(tile)
			if not plant.is_empty():return plant
		var kind: String = dive.cave.tile(tile.x, tile.y)
		var cutting:=""
		if "impact" in dive and dive.cave.hardness(tile.x,tile.y)>0:
			if dive.impact.locked(dive,tile) and kind!="gate":
				return "岩层受阻  ·  需升级破层钻头"
			cutting="    %.2f 秒"%dive.impact.seconds(dive,tile,dive.actor.direction_to(p))
		match kind:
			"air": return ""
			"lava": return "熔岩  ·  高温灼伤"
			"swamp": return "沼泽  ·  减速"
			"water": return "暗河  ·  同深度耗氧 ×%.2f"%(dive.water_rate() if dive.has_method("water_rate") else 2.)
			"sand": return "松沙  ·  下方失撑会塌落，受埋后可钻开"+cutting
			"icicle","spire": return "垂晶与冰锥  ·  破裂后尖片会坠落"+cutting
			"obsidian": return "黑曜石  ·  熔岩遇水凝成的硬质岩壳"+cutting
			"dense": return "致密岩  ·  坠地后保持完整\n可作踏脚石、挡水。凿断底部会再下落"+cutting
			"rock":
				if tile == Vector2i(3, 6) and dive.cave.solid(4, 6):
					return "承重裂岩  ·  左键凿断\n储水岩槽会坠落，注意避让"
				return "碎岩  ·  失去支撑会坠落撞碎\n左键凿岩，不占背包"+cutting
			"bedrock": return "基岩  ·  无法开凿"
			"gate":
				return "古门封印   %d / 3" % int(Game.s.clues) if int(Game.s.clues) < 3 else "古门  ·  左键开启"
		return dive.tile_title(kind)+cutting + "   ·   左键凿岩\nS 向下钻探     J + 方向键定向开凿"


func setup(screen) -> void:
	dive = screen
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rail = UI.layer(self)
	var survey := SurveyTip.new()
	survey.dive = dive
	UI.place(_rail, survey, UI.RECT, Control.MOUSE_FILTER_PASS)
	_last_weapon = Game.s.weapon
	_target("health", Rect2(119, 19, 284, 44))
	if "support" in dive and dive.support.kit>=0:_target("aux",Rect2(22,122,233,39))
	_target("air_stat", Rect2(119, 63, 284, 45))
	_round("chef", FACE, 50, dive.toggle_card.bind("chef"))
	_target("position", Rect2(1183, 18, 140, 90), dive.toggle_card.bind("map"))
	_target("minimap", MINI.grow(6), dive.toggle_card.bind("map"))
	_round("rope", WINCH, 40, dive.jet_tap)
	_round("map", MAP, 35, dive.toggle_card.bind("map"))
	_round("return", HOME, 35, dive.toggle_card.bind("return"))
	_round("medals", MEDALS, 36, dive.toggle_card.bind("medals"))
	_round("pack", BAG, 38, dive.toggle_card.bind("pack"), true)
	for i in TOOLS.size():
		var id: String = TOOLS[i]
		var activate: Callable
		if id == "drill":
			activate = _select_drill
		elif id == "weapon":
			activate = _swap
		else:
			activate = dive.use_supply.bind(id)
		_round(id, _tool_at(i), 37, activate)
	_target("magazine", MAGAZINE, dive.reload_weapon)
	_target("boss", BOSS)
	_dialogs = UI.layer(self, UI.RECT, true)
	_dialogs.hide()
	tick(0.0)


func _select_drill() -> void:
	_hand = "drill"
	_align_tools()


func _swap() -> void:
	dive.swap_weapon()
	_hand = "weapon"
	_align_tools()


func _tool_at(i: int) -> Vector2:
	var belt:=RAID_BELT if _in_battle else BELT
	return belt.position + Vector2(47 + 79 * i, 46 - (6 if TOOLS[i] == _hand else 0))


func _align_tools() -> void:
	for i in TOOLS.size():
		var key: String = TOOLS[i]
		var target: RoundTarget = _regions[key]
		target.position = _tool_at(i) - Vector2.ONE * target.radius
	queue_redraw()


func _register(id: String, target: Control) -> void:
	target.mouse_entered.connect(_over.bind(id))
	target.mouse_exited.connect(_over.bind(""))
	_regions[id] = target


func _target(id: String, area: Rect2, action := Callable()) -> void:
	var target: Control
	if action.is_valid():
		target = UI.button(_rail, "", area, action, "bare")
	else:
		target = UI.layer(_rail, area, true)
	_register(id, target)


func _round(id: String, center: Vector2, radius: float, action: Callable, label := false) -> void:
	var button := RoundTarget.new()
	button.radius = radius
	button.lower_label = label
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(UI._click.bind(action))
	var area := Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2)
	if label:
		area.size.x += 54
	UI.place(_rail, button, area, Control.MOUSE_FILTER_STOP)
	_register(id, button)


func _over(id: String) -> void:
	_active = id
	queue_redraw()


func _tooltips() -> void:
	if not Game.settings.hints:
		for target in _regions.values():
			target.tooltip_text = ""
		return
	_regions.chef.tooltip_text = "主厨机器人    ·    C 人物装备"
	_regions.medals.tooltip_text = "星港勋章    ·    H 成就"
	_regions.drill.tooltip_text = "冲击钻    ·    按住朝前钻\n鼠标左键凿岩，J 加方向键定向开凿。"
	if _regions.has("aux"):
		var unit=dive.support
		_regions.aux.tooltip_text=unit.NAMES[unit.kit]+"　"+unit.summary()+"\n"+unit.tip(unit.kit,unit.level)
	_regions.health.tooltip_text = "耐久    %d / %d\nA / D 移动    空格跳跃    S 下钻" % [ceili(dive.hp), int(dive.hp_max)]
	_regions.air_stat.tooltip_text = "氧气    %d / %d    ·    消耗 ×%.2f\n2 使用氧气罐   ·   靠近造氧口补给" % [ceili(dive.oxygen), int(dive.air_max),dive.ambience.rate]
	var sector_prefix:=""
	if Game.s.world.has("atlas"):
		sector_prefix=Game.Districts.NAMES[int(Game.s.world.district)]+"  ·  "
	_regions.position.tooltip_text = sector_prefix + "Tab / M  ·  洞穴图    横坐标 %+d" % dive.tile_at(dive.actor).x
	_regions.minimap.tooltip_text = sector_prefix + "Tab / M  ·  洞穴图"
	_regions.rope.tooltip_text = "牵引绳    %.1f / %d 米\nW 收绳    按住 F 喷气 · 落地补充\n喷气 %d 级    剩余 %.2f 秒    满载 %.2f 秒" % [dive.rope.length / 20.0, int(Game.attr("rope")),dive.jet_grade,dive.jet_fuel,dive.JET_CAPACITY]
	var gun:Dictionary=dive.weapon_stats()
	var values:="%d × %d"%[gun.power,gun.count] if gun.id=="scatter" and not gun.has("mode") else str(gun.power)
	var extras:=PackedStringArray()
	for part in Game.s.modules:extras.append(Game.item_name(part))
	_regions.weapon.tooltip_text = "%s    攻击 %s    间隔 %.2f 秒\nQ 换用%s    C 查看配件\n右键攻击    K 自动锁定" % [
		gun.get("mode",Game.item_name(Game.s.weapon)),values,gun.cooldown,Game.item_name(Game.Arsenal.spare(Game.s))]
	if not gun.has("mode"):_regions.weapon.tooltip_text+=preload("res://game/world/reef_gun.gd").suffix(Game.s,gun.id)
	if gun.id=="blade":_regions.weapon.tooltip_text+="\n瞄准蓄力将满的敌人，金光亮时点按反击。"
	_regions.weapon.tooltip_text+="\n连续击破三个敌人可补充喷气燃料。"
	if dive.has_method("mode_tip") and not dive.mode_tip().is_empty():
		_regions.weapon.tooltip_text+="\n"+dive.mode_tip()
	var feed:=Game.Arsenal.Magazines.tip(Game.s,gun.id)
	_regions.magazine.tooltip_text=feed
	if not feed.is_empty():_regions.weapon.tooltip_text+="\n"+feed
	if not extras.is_empty():_regions.weapon.tooltip_text+="\n"+"  ·  ".join(extras)
	var stones:=PackedStringArray()
	for gem in gun.get("gems",[]):stones.append(Game.Arsenal.Gems.LABELS[gem])
	if not stones.is_empty():_regions.weapon.tooltip_text+="\n"+" → ".join(stones)
	_regions.med.tooltip_text = "1   医疗包    ·    恢复 55% 生命"
	if dive.cave.continental:
		_regions.med.tooltip_text += "\n冷却剩余 %.1f 秒"%dive.repair_wait if dive.repair_wait>0 else "\n冷却 %.1f 秒"%dive.REPAIR_WAIT
	_regions.air.tooltip_text = "2   氧气罐    ·    补充 60% 氧气"
	_regions.bomb.tooltip_text = "3   爆破弹    ·    炸开附近岩层"
	_regions.pack.tooltip_text = "B 背包    ·    E 拾取\n负重 %s / %d 千克     容量 %d / %d 格" % [
		str(Game.weight()), int(Game.attr("weight")), Game.volume(), int(Game.attr("volume"))]
	_regions.map.tooltip_text = "Tab / M  ·  洞穴图与回收信标"
	_regions["return"].tooltip_text = "R 收绳返航    ·    结束当天探索"
	if _opponent.has("hunt"):
		_regions.boss.tooltip_text=_title()+"\n"+_opponent.hunt_hint
		return
	_regions.boss.tooltip_text = _title() if _opponent.get("elite",0)>0 else _title()+"\n"+dive.fauna.boss_hint()
	if _opponent.has("snare"):_regions.boss.tooltip_text+="\n"+dive.fauna.Elites.Anchor.NOTE


func _title()->String:
	if _opponent.has("hunt"):return _opponent.hunt_title+" · "+_opponent.trait_name
	var rank:=int(_opponent.get("elite",0))
	return dive.fauna.Elites.HOMES[rank][2] if rank>0 else dive.fauna.boss_name()


func _encounter()->Dictionary:
	if "reef" in dive:
		var crab:Dictionary=dive.reef.meter()
		if not crab.is_empty():return crab
	if "wilds" in dive:
		var hunter:Dictionary=dive.wilds.meter()
		if not hunter.is_empty():return hunter
	if "convoy" in dive:
		var raider:Dictionary=dive.convoy.meter()
		if not raider.is_empty():return raider
	if dive.fauna.boss_active and not dive.fauna.guardian.is_empty():
		return dive.fauna.guardian
	if "dens" in dive.fauna and dive.fauna.hunting():
		var den:Dictionary=dive.fauna.dens.active
		# The bell is player-activated. Reeling above its wave must not move the hotbar.
		if den.get("hunt")=="forge" or dive.fauna._target_exposed(den,den.p):return den
	# The three regional hunts use the same meter. A sleeping encounter or
	# a monster behind fog must not steal input or disclose its identity.
	for foe in dive.fauna.mobs:
		if foe.get("elite",0)<=0 or not foe.wake or foe.hp<=0:continue
		var p:Vector2=foe.p-dive.view.cam
		if Rect2(0,0,480,270).has_point(p) and dive.surveyed(dive.tile_at(foe.p)):
			return foe
	return {}


func _has_boss() -> bool:
	return not _opponent.is_empty() and _opponent.hp>0


func _fraction() -> float:
	var m:Dictionary=_opponent
	return clampf(float(m.hp)/maxi(1,m.total),0.0,1.0)


func tick(dt: float) -> void:
	if "reef" in dive:_rail.visible=dive.card.is_empty() and dive.reef.performance()==null
	var previous := _hand
	if drill_held() or dive.drill_cell != dive.NONE:
		_hand = "drill"
	elif dive.firing > 0.0 or Game.s.weapon != _last_weapon:
		_hand = "weapon"
	_last_weapon = Game.s.weapon
	_regions.magazine.visible=Game.Arsenal.Magazines.FEEDS.has(Game.s.weapon)
	if _regions.has("aux"):
		var busy:bool=dive.ambience.corrosion>0 or dive.fauna.rhythm.left>0.
		_regions.aux.position.y=162. if busy else 122.
	_opponent=_encounter()
	var switch_layout:=_has_boss()!=_in_battle
	if switch_layout:
		_in_battle=not _in_battle
		_regions.boss.visible=_in_battle
		_regions.magazine.position=(RAID_MAGAZINE if _in_battle else MAGAZINE).position
		_trailing=_fraction() if _in_battle else 0.0
		_sample=0.0
	if _in_battle:
		var level:=_fraction()
		_trailing=maxf(level,_trailing-dt*.29) if Game.settings.motion else level
	if previous != _hand or switch_layout:
		_align_tools()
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
	if "reef" in dive and dive.reef.performance()!=null:
		dive.reef.performance().foreground(dive,self,dive.view.cam,dive.elapsed)
		return
	_floaters()
	_vitals()
	_rhythm()
	if _regions.has("aux"):_support()
	_bearing()
	_equipment()
	if _has_boss():
		_guardian()
	elif "hearth" in dive:dive.hearth.meter(self)
	_status()


func _support()->void:
	var unit=dive.support
	var s:Dictionary=unit.state
	var pos:Vector2=_regions.aux.position
	var hue:Color=[Dial.CYAN,Dial.WARM,Dial.SEA][unit.kit]
	Dial.backing(self,Rect2(pos,Vector2(233,39)),12.)
	Cast.item(self,pos+Vector2(25,20),unit.ICONS[unit.kit],1.9)
	Dial.readout(self,pos+Vector2(97,20),unit.summary(),figure_px(17),hue)
	var origin:=pos+Vector2(162,20)
	if unit.kit==0:
		var w:float=57.*clampf(s.heat/(3. if unit.level==1 else 2.),0.,1.)
		Dial.capsule(self,origin+Vector2(28.5,0),57.,7.,Dial.CHROME)
		Dial.capsule(self,origin+Vector2(w*.5,0),w,7.,hue)
	else:
		var n:int=[0,3 if unit.level==1 else 5,4 if unit.level==1 else 3][unit.kit]
		for i in int(n):
			var lit:bool=s.shield or (i<s.charges if unit.kit==1 else i<s.count)
			var at:=origin+Vector2(4.+i*48./(n-1.),0.)
			draw_circle(at,4.4,hue if lit else Dial.CHROME)
			if lit:draw_circle(at-Vector2(1,1),1.7,Dial.WHITE)
		if s.cool>0:draw_line(origin+Vector2.DOWN*10,origin+Vector2(57.*s.cool/18.,10),hue,2.)
	if unit.flash>0 and Game.settings.motion:
		draw_arc(pos+Vector2(25,20),15.,0.,TAU,28,Color(hue,minf(unit.flash*2.,1.)),2.)


func _rhythm() -> void:
	if not dive or not dive.fauna or not dive.fauna.rhythm:
		return
	var r = dive.fauna.rhythm
	if r.streak <= 0 or r.left <= 0.0:
		return
	var ratio := clampf(r.left / r.GRACE, 0.0, 1.0)
	var tone: Color = r.FINISH if r.streak >= 2 else r.COUNTER
	var box := Rect2(22, 121, 176, 30)
	draw_style_box(UI.box(Color("081526e2"), Color(tone, 0.78), 10, 1), box)
	Dial.caption(self, Vector2(52, 134), "连击", 14, Color("cde2ec"), 2)
	for k in 3:
		var c := Vector2(88 + k * 21, 134)
		var lit: bool = k < r.streak
		var d := 5.5 if lit else 4.2
		var pts := PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)])
		draw_colored_polygon(pts, tone if lit else Color("33495e"))
		if lit:
			draw_circle(c, 1.7, Color("fff8de"))
	var bar_bg := Rect2(146, 131, 42, 6)
	draw_rect(bar_bg, Color("1c2c40"))
	draw_rect(Rect2(bar_bg.position, Vector2(maxf(2.0, bar_bg.size.x * ratio), bar_bg.size.y)), tone)


static func figure_px(regular:int)->int:
	return regular+5 if Game.settings.get("large_text",false) else regular


func _vitals() -> void:
	Dial.backing(self, VITALS)
	Dial.portrait(self, FACE, int(Game.s.get("look", 0)), _active == "chef")
	var scarce: bool = dive.hp <= dive.hp_max * 0.2
	var low: bool = dive.oxygen <= 25.0
	Dial.heart(self, Vector2(140, 43))
	Dial.oxygen(self, Vector2(140, 84))
	Dial.glass(self, Vector2(159, 43), 148, dive.hp / dive.hp_max, Dial.CORAL, _active == "health")
	Dial.glass(self, Vector2(159, 84), 148, dive.oxygen / dive.air_max, ALERT if low else Dial.CYAN, _active == "air_stat")
	Dial.readout(self, Vector2(374, 43), str(ceili(dive.hp)), figure_px(28), ALERT if scarce else Dial.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	Dial.readout(self, Vector2(374, 84), str(ceili(dive.oxygen)), figure_px(28), ALERT if low else Dial.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	Dial.readout(self, Vector2(385, 88), "s", 18, Dial.CYAN)


func _bearing() -> void:
	var cell:Vector2i=dive.tile_at(dive.actor)
	var regions=preload("res://game/world/habitats.gd")
	var title: String = regions.NAMES[regions.zone_at(cell.x,cell.y,Game.cave_seed(),Game.s.climate)] if dive.depth>0 else "地表井口"
	var amount: float = clampf(dive.rope.length / maxf(dive.rope.max_length, 1.0), 0.0, 1.0)
	var color := ALERT if amount >= 0.97 else (Dial.SEA if dive.suspended else Color("ffcb73"))
	Dial.backing(self, NAVIGATOR)
	Journal.minimap(self, dive, MINI)
	var label_px:=L10n.fit(UI.FONT,L10n.t(title),120,22,10)
	Dial.readout(self, Vector2(1308, 44), title, label_px, Color("ceebf5") if _active != "position" else Dial.CYAN, HORIZONTAL_ALIGNMENT_RIGHT)
	Dial.readout(self, Vector2(1284, 79), str(dive.depth), figure_px(32), Dial.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	Dial.readout(self, Vector2(1302, 82), "m", 20, Dial.FG)
	if _active == "rope":
		Dial.shadow(self, WINCH, Vector2(113, 113), Color("64e8ed36"))
	var start := PI * 0.72
	var arc := PI * 1.56
	draw_arc(WINCH, 31, start, start + arc, 64, Color("061222a2"), 8.5, true)
	draw_arc(WINCH, 31, start, start + arc, 64, Color("627187"), 4.2, true)
	draw_arc(WINCH, 31, start, start + arc * maxf(0.002, amount), maxi(4, ceili(amount * 64)), color, 4.6, true)
	draw_circle(WINCH + Vector2.from_angle(start + amount * arc) * 31.0, 2.5, color)
	Cast.item(self, WINCH, "rope", 3.65 if _active == "rope" else 3.45)
	var fuel:float=dive.jet_fuel/dive.JET_CAPACITY
	var tint:=Dial.CYAN if fuel>.23 else ALERT
	draw_arc(WINCH,24,PI*.18,PI*.82,32,Color("081021"),6,true)
	if fuel>0:draw_arc(WINCH,24,PI*.82-PI*.64*fuel,PI*.82,32,tint,3.5,true)
	if fuel<.999 or _active=="rope":
		var label:="喷气   %.2f s"%dive.jet_fuel
		var r:=Rect2(1187,257,226,37)
		Dial.backing(self,r,11.)
		Dial.readout(self,Vector2(1257,275),label,L10n.fit(UI.FONT,L10n.t(label),130,figure_px(17)),tint)
		var x:=1334.
		draw_rect(Rect2(x,272,67,7),Color("365167"))
		draw_rect(Rect2(x,272,67*fuel,7),tint)
		if dive.jet_delay>0. and dive.grounded:draw_rect(Rect2(x,272,2,7),Dial.WARM)


func _tool(id: String, icon: String, at: Vector2, size: float, selected := false) -> void:
	var hot := _active == id
	var v := size + (3.0 if hot else 0.0)
	if hot or selected:
		var tint := Color("71e9e542") if hot else Color("ffbf6142")
		Dial.shadow(self, at, Vector2(88, 84), tint)
	Cast.item(self, at, icon, v / 12.0)
	if selected or hot:
		Dial.capsule(self, at + Vector2(0, v * 0.5 + 9), 48 if selected else 19, 4,
			Dial.CYAN if hot else Color("ffe6ad"))


func _magazine() -> void:
	var id:String=Game.s.weapon
	if not Game.Arsenal.Magazines.FEEDS.has(id):return
	var slot:Dictionary=Game.s.magazines[id]
	var spec:Dictionary=Game.Arsenal.Magazines.FEEDS[id]
	var tone:Color=Game.Arsenal.TINT[id]
	var plate:=RAID_MAGAZINE if _in_battle else MAGAZINE
	var x:=int(plate.get_center().x)
	var y:=int(plate.get_center().y)
	Dial.backing(self,plate,14)
	if slot.wait>0:
		var fraction:=clampf(1.0-slot.wait/spec.delay,0,1)
		Dial.capsule(self,Vector2(x-46,y),44,6,Color("33465e"))
		if fraction>.05:Dial.capsule(self,Vector2(x-68+22*fraction,y),44*fraction,6,tone)
	else:
		var pitch:float=48.0/spec.size
		for k in spec.size:
			var at:=Vector2(x-70+k*pitch,y-7)
			var tint:=tone if k<slot.loaded else Color("40536a")
			draw_rect(Rect2(at,Vector2(pitch-3,15)),tint)
			draw_rect(Rect2(at+Vector2(1,-2),Vector2(pitch-5,2)),tint.lightened(.15))
	var charge:=Game.Arsenal.Magazines.counter(Game.s,id)
	Dial.readout(self,Vector2(x+27,y),charge,L10n.fit(UI.FONT,L10n.t(charge),92,18,10),
		ALERT if slot.loaded==0 and slot.wait<=0 else Dial.WHITE)


func _equipment() -> void:
	_magazine()
	Dial.backing(self, RAID_BELT if _in_battle else BELT, 21)
	Dial.backing(self, NAV_KEYS)
	Dial.backing(self, CARGO)
	for i in TOOLS.size():
		var id: String = TOOLS[i]
		var key: String = Game.s.weapon if id == "weapon" else id
		var at := _tool_at(i)
		_tool(id, key, at, 54 if _hand == id else 45, _hand == id)
		if id in SUPPLY:
			if id=="med" and dive.repair_wait>0.0:
				draw_arc(at,29.0,-PI*.5,-PI*.5+TAU*dive.repair_wait/dive.REPAIR_WAIT,40,ALERT,3,true)
			var count := int(Game.s.consumables.get(id, 0))
			Dial.readout(self, at + Vector2(24, 20), str(count), 23, Dial.WHITE if count > 0 else Color("b5bdc4"))
		elif id == "weapon" and dive.strike_cooldown > 0:
			var speed := maxf(.05,dive.strike_interval)
			var fraction := clampf(dive.strike_cooldown / speed, 0.0, 1.0)
			draw_arc(at, 31.0, -PI / 2.0, -PI / 2.0 + TAU * fraction, 48, Dial.CYAN, 2.5, true)
	for i in Game.s.modules.size():
		var part:String=Game.s.modules[i]
		var point:=_tool_at(1)+Vector2(26-52*i,-24)
		draw_circle(point,10.5,Dial.BLACK)
		Cast.item(self,point,part,1.52)
		if part=="siphon" and dive.siphon_timer>0:
			draw_arc(point,10,-PI/2,-PI/2+TAU*dive.siphon_timer/Game.Arsenal.REPAIR_DELAY,20,Dial.CYAN,1.7)
	_tool("map", "map", MAP, 43)
	_tool("return", "ship", HOME, 45)
	_tool("medals", "achievement", MEDALS, 44)
	_tool("pack", "pack", BAG, 45)
	for cache in dive.caches:
		if cache.kind == "lost" or cache.items.has("core"):
			draw_circle(MAP + Vector2(18, -17), 6.0, Dial.BLACK)
			draw_circle(MAP + Vector2(18, -17), 4.2, Dial.WARM if cache.items.has("core") else ALERT)
			break
	var weight: float = Game.weight() / Game.attr("weight")
	var volume: int = Game.volume()
	var capacity: int = int(Game.attr("volume"))
	var full: bool = weight >= 1.0 or volume >= capacity
	if weight >= 0.75:
		draw_arc(BAG, 33, -0.98 * PI, -0.98 * PI + 0.96 * PI * weight, 32, ALERT if full else Dial.WARM, 3, true)
	Dial.readout(self, Vector2(1374, 754), str(volume), 24, ALERT if full else Dial.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	Dial.readout(self, Vector2(1376, 755), "/%d" % capacity, 19, Dial.FG, HORIZONTAL_ALIGNMENT_LEFT)


func _guardian() -> void:
	# Single continuous pool, including every attached plate and the skull.
	# A short amber afterimage communicates the size of the last hit.
	var m:Dictionary=_opponent
	var ward:bool=m.get("ward",0)==1
	var gold:=Color("ffc471") if ward else Color("dea578")
	var width:=BOSS.size.x-64
	var mid:=BOSS.get_center()+Vector2(0,16)
	var end:=Vector2(width*.5,0)
	var hot:=_active=="boss"
	var height:=18.0 if hot else 16.0
	Dial.shadow(self,mid-Vector2(0,9),Vector2(BOSS.size.x+144,119),Color("050d1ad8"))
	Dial.capsule(self,mid+Vector2.DOWN*2,width+12,height+15,Color("050b17"))
	Dial.capsule(self,mid,width+8,height+8,gold)
	Dial.capsule(self,mid,width+5,height+5,Dial.BLACK)
	Dial.capsule(self,mid,width,height,Color("331e31"))
	var tone:=Color("f8b949") if ward else Color("ec505e")
	var filled:=width*_fraction()
	var trail:=width*_trailing
	if trail>filled+.4:
		Dial.capsule(self,mid-end+Vector2(trail*.5,0),trail,height,Color("ffda91"))
	if filled>.5:
		var p:=mid-end+Vector2(filled*.5,0)
		Dial.capsule(self,p,filled,height,tone.darkened(.26))
		Dial.capsule(self,p-Vector2(0,1),filled,height-3,tone)
		if filled>13:
			Dial.capsule(self,p-Vector2(0,4),filled-9,3,tone.lightened(.42))
			Dial.shadow(self,mid-end+Vector2(filled-6,0),Vector2(40,37),Color("ffdc9597"))
	var label:=mid-Vector2(0,35)
	var title:=_title()
	Dial.readout(self,label,title,25,Dial.WHITE)
	var inset:=UI.FONT.get_string_size(L10n.t(title),HORIZONTAL_ALIGNMENT_LEFT,-1,25).x*.5+21
	for side in [-1,1]:
		var dx:=Vector2(side,0)
		var jewel:=mid+dx*(width*.5+4)
		var corners:=PackedVector2Array([Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT])
		draw_colored_polygon(Transform2D(0,Vector2(17,17),0,jewel)*corners,Dial.BLACK)
		draw_colored_polygon(Transform2D(0,Vector2(14,14),0,jewel)*corners,gold)
		draw_colored_polygon(Transform2D(0,Vector2(10,10),0,jewel)*corners,Color("652638"))
		draw_colored_polygon(Transform2D(0,Vector2(6,7),0,jewel)*corners,Color("ffde9a") if ward else Color("ff786b"))
		draw_line(jewel-Vector2(0,4),jewel+Vector2(0,1),Dial.WHITE,2)
		var barb:=label+dx*inset
		draw_colored_polygon(PackedVector2Array([barb-dx*6,barb+Vector2.UP*4,barb+dx*6,barb+Vector2.DOWN*4]),gold)
		draw_line(barb+dx*9,barb+dx*58,Color(gold,.72),1.6)


func _status() -> void:
	var line := ""
	var tint := ALERT
	if dive.ambience.corrosion>0 and not dive.recovering:
		var burn:="毒水" if dive.ambience.liquid_contact else "毒雾"
		var hue:=Color("d8ef81")
		Dial.backing(self,Rect2(208,120,196,36),12.)
		var poison:=burn+"  −%d / 秒"%dive.ambience.corrosion
		Dial.readout(self,Vector2(306,137),poison,L10n.fit(UI.FONT,L10n.t(poison),182,figure_px(19)),hue)
	if dive.recovering:
		line = "返航中"
		tint = Dial.SEA
	elif dive.life and dive.life.arm_lock()>0.0:
		line = "机械臂锁止  %.1f s"%dive.life.arm_lock()
	elif dive.exposure == "lava":
		line = "高温灼伤"
	elif dive.ambience.filling:
		line = "正在补氧"
		tint = Dial.SEA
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
		Dial.caption(self, Vector2(720, 141 if _in_battle else (619 if _regions.magazine.visible else 666)), line, L10n.fit(UI.FONT,L10n.t(line),810,figure_px(21)), tint, 7)


# Keep the face, the cable and telegraphs visible at automatic fire rates.
# A short burst has one running total. Breaking a plate, blocking or picking
# up the core still gets a separate caption through float_text.
func guardian_hit(at:Vector2,value:int,prefix:String,ink:Color)->void:
	var total:=value
	var count:=1
	for i in range(_notes.size()-1,-1,-1):
		var old:Dictionary=_notes[i]
		if not old.has("volley"):continue
		if old.age<.29 and old.volley<4 and old.prefix==prefix:
			total+=int(old.total)
			count+=int(old.volley)
		_notes.remove_at(i)
	var sign_x:=1. if at.x>=dive.actor.x else -1.
	var p:=at+Vector2(sign_x*39.,-12.)
	var label:=prefix+str(total)
	if count>1:label="连击 "+str(total)
	if _notes.size()>=9:_notes.pop_front()
	_notes.append({"p":p,"text":label,"age":0.,"color":ink,
		"volley":count,"prefix":prefix,"total":total})


func float_text(p: Vector2, text: String, color: Color, pickup: bool = false) -> void:
	if pickup and absf(p.x - dive.actor.x) < 21.0:
		p.x = dive.actor.x + (32.0 if dive.actor.x - dive.view.cam.x < 380.0 else -32.0)
	for note in _notes:
		if absf(note.p.x - p.x) < 41.0 and absf(note.p.y - p.y) < 35.0:
			note.p.y -= 8
	if _notes.size() >= 9:
		_notes.pop_front()
	_notes.append({"p": p, "text": text, "age": 0.0, "color": color})


# One short caption on the pilot side of the fight. A piercing shot
# can earn both milestones in a single frame, alongside several drops.
func combo_notice(text:String,color:Color) -> void:
	for i in range(_notes.size()-1,-1,-1):
		if _notes[i].get("combo",false):_notes.remove_at(i)
	var p:Vector2=dive.actor+Vector2(-19*dive.facing,-26)
	p.x=clampf(p.x,dive.view.cam.x+31,dive.view.cam.x+449)
	float_text(p,text,color)
	_notes.back().combo=true


func _floaters() -> void:
	for note in _notes:
		var p: Vector2 = (note.p - dive.view.cam) * 3.0 - Vector2(0, 49.0 + 63.0 * note.age)
		var alpha := clampf((1.04 - note.age) / 0.3, 0.0, 1.0)
		if note.has("volley"):
			if note.age>=.58:continue
			p.x=clampf(p.x,85.,1355.)
			p.y=clampf(p.y,165.,657.)
			alpha=1.-smoothstep(.29,.58,note.age)
		var translated:=L10n.t(note.text)
		var width := UI.FONT.get_string_size(translated, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		var start := (p + Vector2(-width * 0.5, 7)).round()
		draw_string_outline(UI.FONT, start, translated, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, 6, Color(Dial.BLACK, alpha))
		draw_string(UI.FONT, start, translated, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(note.color, alpha))


func book_back()->bool:
	if _dialogs.get_child_count()==0:return false
	var book:=_dialogs.get_child(0) as Overlay
	return book!=null and book.page=="book" and book.handle_back()


func rebuild_card() -> void:
	UI.clear(_dialogs)
	var active: bool = not dive.card.is_empty()
	_dialogs.visible = active
	_rail.visible = not active
	_active = ""
	queue_redraw()
	if active:
		if dive.card=="shop":
			var counter:=preload("res://game/screen/market.gd").new()
			counter.setup(dive,dive.shops.current)
			UI.place(_dialogs,counter,UI.RECT,Control.MOUSE_FILTER_STOP)
		elif dive.card in ["pack", "chef", "medals", "book"]:
			var overlay := Overlay.new()
			overlay.setup(dive, dive.card)
			UI.place(_dialogs, overlay, UI.RECT, Control.MOUSE_FILTER_STOP)
		else:
			Journal.open(_dialogs, dive)
	else:
		_sample = 0.0
		tick(0.0)


func drill_held() -> bool:
	return _active == "drill" and _regions.has("drill") and _regions.drill.is_pressed() and dive.card.is_empty()
