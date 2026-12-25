extends Control
## Cockpit instruments and belt, in desktop coordinates. The world remains
## interactive beneath SurveyTip. Return has a dedicated labelled control.

const UI = preload("res://game/ui/ui.gd")
const Cast = preload("res://game/art/cast.gd")
const Dial = preload("res://game/world/dive_instruments.gd")
const Journal = preload("res://game/world/dive_journal.gd")
const Overlay = preload("res://game/field/overlay.gd")
const Enamel = preload("res://game/world/dive_enamel.gd")
const Lesson = preload("res://game/world/dive_lesson.gd")
const ShellDock = preload("res://game/world/shell_dock.gd")
const BossDial = preload("res://game/world/encounter_meter.gd")
const Strata = preload("res://game/core/strata.gd")
const WINCH := Vector2(1170, 72)
const MINI := Rect2(1224, 16, 194, 108)
const HEALTH := Rect2(100, 16, 296, 34)
const AIR := Rect2(100, 56, 296, 32)
const MAGAZINE := Rect2(100, 102, 168, 36)
const BOSS := Rect2(394, 709, 652, 84)
const FACE := Vector2(54, 54)
const MEDALS := Vector2(1150, 758)
const LoadMeter = preload("res://game/world/dive_load_meter.gd")
const MAP := Vector2(52, 758)
const TOOLS := ["drill", "weapon", "med", "air", "bomb"]
# Hold J to drill, Q swaps the weapon exactly as clicking its slot does.
const SHORTCUTS := ["J", "Q", "1", "2", "3"]
const SUPPLY := ["med", "air", "bomb"]
const ALERT := Color("ff817e")

var dive
var _rail: Control
var _dialogs: Control
var _regions := {}
var _active := ""
var _pocket := Journal.Pocket.new()
var _notes: Array = []
var _sample := 0.0
var _hand := "drill"
var _last_weapon := ""
var _in_battle := false
var _opponent:Dictionary={}
var _trailing := 0.0
var _health_tail := 0.0
var _battle_key := ""
var _volley_index := 0
var _lesson := Lesson.new()
var _shell_time:=0.


# Round controls use their drawn footprint. Their corners remain interactive
# with the world underneath, including when the active tool is raised.
class RoundTarget extends Button:
	var radius := 0.0
	var belt_slot := false
	var owner_dive

	func _make_custom_tooltip(for_text:String)->Object:
		if not belt_slot or not is_instance_valid(owner_dive):return null
		var focus:Vector2=(owner_dive.actor-owner_dive.view.cam)*3.0
		return UI.Hover.new(self,L10n.t(for_text),true,focus)

	func _has_point(at: Vector2) -> bool:
		var offset := at - Vector2(radius, radius)
		if belt_slot:
			# Key and stack corners belong to this control, never the rock behind it.
			var edge:=offset.abs()
			return edge.x<=radius and edge.y<=radius and edge.x+edge.y<=radius*2.-6.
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
		if "relays" in dive and dive.relays != null:
			var relay_tip: String = str(dive.relays.tip(dive, p))
			if not relay_tip.is_empty():return relay_tip
		if "mechanisms" in dive and dive.mechanisms != null:
			var mech_tip: String = str(dive.mechanisms.tip(dive, p))
			if not mech_tip.is_empty():return mech_tip
		if "current" in dive:
			var wind:=preload("res://game/world/wind_art.gd").tip(dive,p)
			if not wind.is_empty():return wind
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
			return "A / D 移动     空格跳跃\nJ / 左键 钻探     W / F 喷气上升 · R 返航"
		for foe in dive.fauna.mobs:
			var boss: bool = foe.kind == "boss"
			if foe.has("field_boss"):
				if foe.field_lost > 0.: continue
				for part in dive.fauna._targets(foe, false):
					if p.distance_to(Vector2(part.x,part.y)) <= part.z:
						return "%s    %d / %d" % [foe.field_title, foe.hp, foe.total]
				continue
			if foe.has("familiar") and p.distance_to(foe.p) < 10.:
				return dive.fauna.Skills.NAMES[foe.familiar]
			if boss and not dive.fauna.boss_active and not foe.has("gate_pool"): continue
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
				if boss and not dive.fauna.boss_active: return dive.fauna.gate_hint()
				if foe.has("keeper"):return dive.fauna.keepers.hint(foe)
				if foe.has("hunt"):return foe.hunt_title
				var name_text: String = dive.fauna.boss_name() if boss else dive.fauna.STATS[foe.kind][0]
				if foe.get("elite",0)>0:
					name_text=dive.fauna.Elites.HOMES[foe.elite][2]
				if section>=0:name_text+=" · 节甲"
				if section==-1:name_text+=" · 颅甲" if foe.plates.count(0)<6 else " · 头部"
				return "%s    %d / %d" % [name_text,foe.hp,foe.total]
		var tile: Vector2i = dive.tile_at(p)
		if "ambience" in dive:
			var vent_tip:String=dive.ambience.tip(dive,tile)
			if not vent_tip.is_empty():return vent_tip
		if "shops" in dive:
			var shop_tip:String=dive.shops.tip(dive,tile)
			if not shop_tip.is_empty():return shop_tip
		if "harvest" in dive and not dive.harvest.tip(tile).is_empty():return dive.harvest.tip(tile)
		if "free_guard" in dive.fauna:
			var rtip: String = dive.fauna.free_guard.rift_tip(dive, tile)
			if not rtip.is_empty(): return rtip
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
				return "岩层受阻  ·  需升级深层抗压罩"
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
		if preload("res://game/world/assay.gd").district_sample(dive,tile,kind)>0:
			return dive.tile_title(kind)+cutting+"\n"+L10n.t("手钻取样  ·  带回工坊")
		return dive.tile_title(kind)+cutting + "   ·   左键凿岩\nJ + S 向下钻探     J + 方向键定向开凿"


func setup(screen) -> void:
	dive = screen
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rail = UI.layer(self)
	var survey := SurveyTip.new()
	survey.dive = dive
	UI.place(_rail, survey, UI.RECT, Control.MOUSE_FILTER_PASS)
	_last_weapon = Game.s.weapon
	_target("health", HEALTH)
	if "support" in dive and dive.support.kit>=0:_target("aux",Rect2(100,102,233,39))
	_target("air_stat", AIR)
	_round("chef", FACE, 42, dive.toggle_card.bind("chef"))
	_target("position", Rect2(1218, 134, 204, 42), dive.toggle_card.bind("map"))
	_target("minimap", MINI.grow(6), dive.toggle_card.bind("map"))
	_round("rope", WINCH, 39, dive.jet_tap)
	_round("map", MAP, 30, dive.toggle_card.bind("map"))
	_target("return", Lesson.HOME, dive.toggle_card.bind("return"))
	_regions["return"].accessibility_name = "返航"
	_round("medals", MEDALS, 30, dive.toggle_card.bind("medals"))
	_target("pack", LoadMeter.AREA, dive.toggle_card.bind("pack"))
	_regions.pack.accessibility_name = "背包"
	for i in TOOLS.size():
		var id: String = TOOLS[i]
		var activate: Callable
		if id == "drill":
			activate = _select_drill
		elif id == "weapon":
			activate = _swap
		else:
			activate = dive.use_supply.bind(id)
		_round(id, _tool_at(i), 32, activate)
	_target("magazine", MAGAZINE, dive.reload_weapon)
	_target("boss", BOSS)
	if "free_guard" in dive.fauna and dive.fauna.free_guard.enabled:
		_target("conch", Rect2(100, 148, 79, 46), dive.summon_guard)
		_target("conch_target", Rect2(181, 148, 204, 46), dive.cycle_guard)
	var compass := preload("res://game/ui/dive_compass.gd").new()
	compass.setup(dive)
	compass.menu_requested.connect(func(): Game.menu_requested.emit("pause"))
	_rail.add_child(compass)
	compass.attach_edge_indicator(_rail)
	_dialogs = UI.layer(self, UI.RECT, true)
	_dialogs.hide()
	tick(0.0)


func _select_drill() -> void:
	_hand = "drill"
	queue_redraw()


func _swap() -> void:
	dive.swap_weapon()
	_hand = "weapon"
	_sample = 0.0
	queue_redraw()


func _tool_at(i: int) -> Vector2:
	return Vector2(576 + 72 * i, 660 if _in_battle else 754)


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


func _round(id: String, center: Vector2, radius: float, action: Callable) -> void:
	var button := RoundTarget.new()
	button.radius = radius
	button.belt_slot = id in TOOLS
	if button.belt_slot:button.owner_dive = dive
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(UI._click.bind(action))
	var area := Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2)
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
	if _regions.has("conch"):
		_regions.conch.tooltip_text = "4  唤潮螺  ·  在地下 %d 米以深的大型遗迹召唤守卫\n手采晶矿或击败精英可补充唤潮螺" % Game.depth_meters(80)
		_regions.conch_target.tooltip_text = "5  切换召唤目标"
	_regions.chef.tooltip_text = "主厨机器人    ·    C 人物装备"
	_regions.medals.tooltip_text = "星港勋章    ·    H 成就"
	_regions.drill.tooltip_text = "冲击钻    ·    按住朝前钻\n鼠标左键凿岩，J 加方向键定向开凿。\n钻速 ×%.2f" % Game.attr("drill")
	if _regions.has("aux"):
		var unit=dive.support
		_regions.aux.tooltip_text=unit.NAMES[unit.kit]+"　"+unit.summary()+"\n"+unit.tip(unit.kit,unit.level)
	_regions.health.tooltip_text = "耐久    %d / %d\nA / D 移动    空格跳跃    J / 左键 钻探" % [ceili(dive.hp), int(dive.hp_max)]
	_regions.air_stat.tooltip_text = "氧气    %d / %d    ·    消耗 ×%.2f\n2 使用氧气罐   ·   靠近造氧口补给" % [ceili(dive.oxygen), int(dive.air_max),dive.ambience.rate]
	var sector_prefix:=""
	if Game.s.world.has("atlas"):
		sector_prefix=Game.Districts.NAMES[int(Game.s.world.district)]+"  ·  "
	var stratum_note := ""
	if dive.depth > 0:
		var dm: int = dive.Caverns.depth_meters(dive.depth, dive.cave.continental)
		var sid := Strata.stratum_for_depth(dm)
		var layer := Strata.layer_info(sid)
		var spct := Strata.stratum_pct(Game.s, sid)
		stratum_note = "\nS%d %s  ·  %s %d%% / 100%%" % [sid, L10n.t(str(layer.name)), L10n.t("探索度"), spct]
	var cell_pos: Vector2i = dive.tile_at(dive.actor)
	var horiz_m: int = dive.Caverns.horizontal_meters(cell_pos.x)
	var horiz_label := "中 0m" if horiz_m == 0 else (("%s %dm" % ["西" if cell_pos.x < 0 else "东", horiz_m]))
	var relay_note := ""
	if dive.rope != null and dive.rope.has_method("is_reanchored") and dive.rope.is_reanchored() and "relays" in dive and dive.relays != null:
		relay_note = "\n牵引锚点: " + str(dive.relays.short_label(dive.rope.relay_id))
	_regions.position.tooltip_text = sector_prefix + ("Tab / M  ·  洞穴图    %s" % horiz_label) + stratum_note + relay_note
	_regions.minimap.tooltip_text = sector_prefix + "Tab / M  ·  洞穴图" + stratum_note + relay_note
	var m_scale := float(dive.Caverns.CONTINENT_METERS_PER_TILE if dive.cave.continental else 1)
	_regions.rope.tooltip_text = "牵引绳    %.1f / %d 米%s\nW / F 喷气上升 · Space 跳跃 · R 返航 · 落地补充\n喷气 %d 级    剩余 %.2f 秒    满载 %.2f 秒" % [(dive.rope.length / 20.0) * m_scale, ceili((dive.rope.max_length / 20.0) * m_scale), relay_note, dive.jet_grade, dive.jet_fuel, dive.JET_CAPACITY]
	var gun:Dictionary=dive.weapon_stats()
	var values:="%d × %d"%[gun.power,gun.count] if gun.id=="scatter" and not gun.has("mode") else str(gun.power)
	var extras:=PackedStringArray()
	for part in Game.s.modules:extras.append(Game.item_name(part))
	_regions.weapon.tooltip_text = "%s    攻击 %s    间隔 %.2f 秒\nQ 换用%s    C 查看配件\n右键攻击    K 自动锁定" % [
		gun.get("mode",Game.item_name(Game.s.weapon)),values,gun.cooldown,Game.item_name(Game.Arsenal.spare(Game.s))]
	if not gun.has("mode"):_regions.weapon.tooltip_text+=preload("res://game/world/reef_gun.gd").suffix(Game.s,gun.id)
	if gun.id=="blade":_regions.weapon.tooltip_text+="\n在敌人出手前点按反击。"
	_regions.weapon.tooltip_text+="\n连续击破三个敌人可补充喷气燃料。"
	if dive.has_method("mode_tip") and not dive.mode_tip().is_empty():
		_regions.weapon.tooltip_text+="\n"+dive.mode_tip()
	var feed:=Game.Arsenal.Magazines.tip(Game.s,gun.id)
	_regions.magazine.tooltip_text=feed
	if not feed.is_empty():_regions.weapon.tooltip_text+="\n"+feed
	if not extras.is_empty():_regions.weapon.tooltip_text+="\n"+"  ·  ".join(extras)
	var stones:=PackedStringArray()
	for gem in gun.get("gems",[]):stones.append(Game.Arsenal.Gems.label(gem))
	if not stones.is_empty():_regions.weapon.tooltip_text+="\n"+" → ".join(stones)
	_regions.med.tooltip_text = "1   医疗包    ·    恢复 55% 生命"
	if dive.cave.continental:
		_regions.med.tooltip_text += "\n冷却剩余 %.1f 秒"%dive.repair_wait if dive.repair_wait>0 else "\n冷却 %.1f 秒"%dive.REPAIR_WAIT
	_regions.air.tooltip_text = "2   氧气罐    ·    补充 60% 氧气"
	_regions.bomb.tooltip_text = "3   爆破弹    ·    炸开附近岩层"
	_regions.pack.tooltip_text = LoadMeter.tip()
	_regions.map.tooltip_text = "Tab / M  ·  洞穴图与回收信标"
	_regions["return"].tooltip_text = "R 收绳返航    ·    结束当天探索"
	_regions.boss.tooltip_text = _title()


func _title()->String:
	if _opponent.has("field_boss"): return _opponent.field_title
	if _opponent.has("hunt"):return _opponent.hunt_title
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
	if "free_guard" in dive.fauna and not dive.fauna.free_guard.active.is_empty():
		return dive.fauna.free_guard.active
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


# Summoning is a deliberate action. A new shell never creates a
# permanent target row or an invisible hit box over the world.
func reveal_guard()->void:
	if not _regions.has("conch") or _in_battle or dive.recovering:return
	_shell_time=3.25
	_guard_tools(0.)
	queue_redraw()


func _guard_tools(dt:float)->void:
	if not _regions.has("conch"):return
	if _in_battle or dive.recovering or not dive.card.is_empty():
		_shell_time=0.
	elif _active not in ["conch","conch_target"]:
		_shell_time=maxf(0.,_shell_time-dt)
	var shown:bool=_shell_time>0. and dive.fauna.free_guard.unlocked()
	var y:=102.
	if _regions.magazine.visible or dive.fauna.rhythm.left>0.:y+=46.
	if _regions.has("aux"):y+=46.
	for id in ["conch","conch_target"]:
		_regions[id].visible=shown
		_regions[id].position.y=y


func tick(dt: float) -> void:
	if "reef" in dive:_rail.visible=dive.card.is_empty() and dive.reef.performance()==null
	var previous := _hand
	var switched: bool = Game.s.weapon != _last_weapon
	if drill_held() or dive.drill_cell != dive.NONE:
		_hand = "drill"
	elif dive.firing > 0.0 or switched:
		_hand = "weapon"
	_last_weapon = Game.s.weapon
	_regions.magazine.visible=Game.Arsenal.Magazines.FEEDS.has(Game.s.weapon)
	if _regions.has("aux"):
		var busy: bool = _regions.magazine.visible or dive.fauna.rhythm.left > 0.
		_regions.aux.position.y = 148.0 if busy else 102.0
	_opponent = _encounter()
	_in_battle = _has_boss()
	for i in TOOLS.size():
		var tid: String = TOOLS[i]
		if _regions.has(tid):
			_regions[tid].position = _tool_at(i) - Vector2.ONE * 32.0
	_lesson.tick(dive,dt,_in_battle)
	_guard_tools(dt)
	# Meter snapshots from the reef/convoy are new dictionaries every
	# frame. Identity must survive a phase change, but never a new foe.
	var key := BossDial.identity(_opponent) if _in_battle else ""
	if key != _battle_key:
		_battle_key = key
		_regions.boss.visible = _in_battle
		_trailing = _fraction() if _in_battle else 0.0
		_sample = 0.0
	if _in_battle:
		var level := _fraction()
		_trailing = maxf(level, _trailing - dt * .29) if Game.settings.motion else level
	var hp := clampf(float(dive.hp) / dive.hp_max, 0, 1)
	_health_tail = maxf(hp, _health_tail - dt * .48) if Game.settings.motion else hp
	if previous != _hand or switched:
		_sample = 0.0
	for i in range(_notes.size() - 1, -1, -1):
		_notes[i].age += dt
		if _notes[i].age >= _notes[i].get("life", 1.04):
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
	if "relays" in dive and dive.relays != null:
		dive.relays.paint_prompt(dive, self, dive.elapsed, UI.FONT)
	_floaters()
	_vitals()
	_rhythm()
	if _regions.has("aux"):_support()
	_bearing()
	_equipment()
	if _regions.has("conch") and _regions.conch.visible:
		ShellDock.paint(self, _regions.conch.position, dive.fauna.free_guard, _active)
	if _has_boss():
		_guardian()
	elif "hearth" in dive:dive.hearth.meter(self)
	_status()
	_lesson.paint(self)


func _support()->void:
	var unit=dive.support
	var s:Dictionary=unit.state
	var pos:Vector2=_regions.aux.position
	var hue:Color=[Color("16695e"),Color("9a520d"),Color("1d7050")][unit.kit]
	Dial.backing(self,Rect2(pos,Vector2(233,39)),12.)
	Cast.item(self,pos+Vector2(25,20),unit.ICONS[unit.kit],1.9)
	var label: String = unit.summary()
	var px := L10n.fit(UI.FONT, L10n.t(label), 107, figure_px(17), 10)
	Dial.readout(self, pos + Vector2(99, 20), label, px, hue)
	var origin:=pos+Vector2(162,20)
	if unit.kit==0:
		var w:float=57.*clampf(s.heat/(3. if unit.level==1 else 2.),0.,1.)
		Dial.capsule(self,origin+Vector2(28.5,0),57.,7.,Color("d4bc92"))
		Dial.capsule(self,origin+Vector2(w*.5,0),w,7.,hue)
	else:
		var n:int=[0,3 if unit.level==1 else 5,4 if unit.level==1 else 3][unit.kit]
		for i in int(n):
			var lit:bool=s.shield or (i<s.charges if unit.kit==1 else i<s.count)
			var at:=origin+Vector2(4.+i*48./(n-1.),0.)
			draw_circle(at,4.4,hue if lit else Color("c9b38b"))
			if lit:draw_circle(at-Vector2(1,1),1.7,Color("fff7e0"))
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
	var tone: Color = Color("b06012") if r.streak >= 2 else Color("16695e")
	var box := Rect2(276 if _regions.magazine.visible else 100, 102, 167, 36)
	var at := box.position + Vector2(0, 18)
	Dial.cut(self, box, Enamel.BRASS_DIM, 7)
	Dial.cut(self, box.grow(-1.5), Color("f4e6c7ee"), 6)
	Dial.caption(self, at + Vector2(33, 0), "连击", 15, Color("2b1b0e"), 0)
	for k in 3:
		var center := at + Vector2(70 + k * 19, 0)
		var lit: bool = k < r.streak
		var b := Rect2(center - Vector2.ONE * 6, Vector2.ONE * 12)
		Dial.cut(self, b, tone if lit else Color("d4bc92"), 5)
		if lit: draw_circle(center, 1.7, Color("fff8de"))
	Dial.glass(self, at + Vector2(123, 0), 35, ratio, tone)


static func figure_px(regular:int)->int:
	return regular+5 if Game.settings.get("large_text",false) else regular


func _vitals() -> void:
	var hp := clampf(float(dive.hp) / dive.hp_max, 0.0, 1.0)
	var scarce := hp <= .2
	var low: bool = dive.oxygen <= 25.0
	Dial.shadow(self, Vector2(246, 52), Vector2(336, 118), Color("160e07b8"))
	Enamel.hearts(self, Vector2(104, 22), hp, _health_tail, scarce)
	Enamel.oxygen(self, Vector2(104, 64), dive.oxygen / dive.air_max, ALERT if low else Dial.CYAN)
	Dial.readout(self, Vector2(388, 34), str(ceili(dive.hp)), figure_px(21), ALERT if scarce else (Dial.CORAL if _active == "health" else Dial.WHITE), HORIZONTAL_ALIGNMENT_RIGHT)
	Dial.readout(self, Vector2(374, 71), str(ceili(dive.oxygen)), figure_px(19), ALERT if low else (Dial.CYAN if _active == "air_stat" else Dial.WHITE), HORIZONTAL_ALIGNMENT_RIGHT)
	Dial.readout(self, Vector2(380, 72), "s", 16, Dial.CYAN)
	Dial.portrait(self, FACE, int(Game.s.get("look", 0)), _active == "chef")


func _draw_relay_minimap_pins() -> void:
	if not ("relays" in dive) or dive.relays == null or dive.relays.nodes.is_empty():
		return
	var field = dive.cave
	if field == null or dive.seen.size() != field.width * (field.depth + 1):
		return
	var pitch := float(Journal.Pocket.PITCH)
	var clip := MINI.grow(-3)
	var at: Vector2 = dive.actor / float(dive.TILE)
	var half := clip.size / (2.0 * pitch)
	var camera := at.clamp(Vector2(-field.half_width, -5) + half, Vector2(field.half_width + 1, field.depth + 1) - half)
	var ship: Vector2i = Journal.Legend.berth(dive)
	if Game.s.mode == "story" and ship.y == 0 and at.y < 2.0:
		var delta: float = ship.x + 0.5 - at.x
		if absf(delta) < 2.0 * half.x - 6.0:
			camera.x += signf(delta) * maxf(0.0, absf(delta) - half.x + 2.5) * (1.0 - smoothstep(0.0, 2.0, at.y))
	var zero: Vector2 = (clip.get_center() - camera * pitch).round()
	var inner := clip.grow(-5)
	for node in dive.relays.nodes:
		var rid := str(node.id)
		if not dive.relays.is_unlocked(Game.s, rid):
			continue
		var anchored: bool = dive.rope != null and dive.rope.relay_id == rid
		var rp: Vector2 = (zero + (Vector2(node.cell) + Vector2(0.5, 0.5)) * pitch).round()
		if inner.has_point(rp):
			var r := 4.4 if anchored else 3.4
			var outer_col := Color("091620")
			var core_col := Color("ffe38a") if anchored else Color("68f3de")
			var pts := PackedVector2Array([
				rp + Vector2(0, -r - 1.2), rp + Vector2(r + 1.2, 0),
				rp + Vector2(0, r + 1.2), rp + Vector2(-r - 1.2, 0),
			])
			draw_colored_polygon(pts, outer_col)
			var inner_pts := PackedVector2Array([
				rp + Vector2(0, -r), rp + Vector2(r, 0),
				rp + Vector2(0, r), rp + Vector2(-r, 0),
			])
			draw_colored_polygon(inner_pts, core_col)
			if anchored:
				draw_arc(rp, 6.2, 0.0, TAU, 16, Color("ffe38a", 0.8), 1.2, true)
		elif anchored:
			var edge := rp.clamp(inner.position, inner.end)
			draw_circle(edge, 3.6, Color("091620"))
			draw_circle(edge, 2.3, Color("ffe38a"))


func _bearing() -> void:
	var cell:Vector2i=dive.tile_at(dive.actor)
	var regions=preload("res://game/world/habitats.gd")
	var title: String = regions.NAMES[regions.zone_at(cell.x,cell.y,Game.cave_seed(),Game.s.climate)] if dive.depth>0 else "地表井口"
	var amount: float = clampf(dive.rope.length / maxf(dive.rope.max_length, 1.0), 0.0, 1.0)
	var color := Color("b42c22") if amount >= 0.97 else (Color("16695e") if dive.suspended else Color("b06012"))
	Enamel.minimap(self, MINI, _active == "minimap")
	_pocket.draw(self, dive, MINI)
	_draw_relay_minimap_pins()
	var plaque := Rect2(1218, 134, 204, 42)
	Dial.cut(self, plaque, Color("16695e") if _active == "position" else Enamel.BRASS_DIM, 7)
	Dial.cut(self, plaque.grow(-1.5), Color("f4e6c7ee"), 6)
	var disp_m: int = dive.Caverns.depth_meters(dive.depth, dive.cave.continental)
	var horiz_m: int = dive.Caverns.horizontal_meters(cell.x)
	var horiz_txt := "中 0m" if horiz_m == 0 else (("%s %dm" % ["西" if cell.x < 0 else "东", horiz_m]))
	if dive.depth > 0:
		var sid := Strata.stratum_for_depth(disp_m)
		var spct := Strata.stratum_pct(Game.s, sid)
		var target_pct := int(Strata.layer_info(sid).target_pct)
		var label_px := L10n.fit(UI.FONT, L10n.t(title), 116, mini(15, figure_px(15)), 10)
		Dial.readout(self, Vector2(1228, 146), title, label_px, Color("2b1b0e") if _active != "position" else Color("16695e"), HORIZONTAL_ALIGNMENT_LEFT)
		var exp_col := Color("16695e") if spct >= target_pct else Color("9a520d")
		var sub_line := "S%d %d%% · %s" % [sid, spct, horiz_txt]
		var sub_px := L10n.fit(UI.FONT, L10n.t(sub_line), 118, 12, 9)
		Dial.readout(self, Vector2(1228, 165), sub_line, sub_px, exp_col, HORIZONTAL_ALIGNMENT_LEFT)
	else:
		var label_px := L10n.fit(UI.FONT, L10n.t(title), 112, mini(16, figure_px(16)), 10)
		Dial.readout(self, Vector2(1228, 147), title, label_px, Color("2b1b0e") if _active != "position" else Color("16695e"), HORIZONTAL_ALIGNMENT_LEFT)
		var sub_px := L10n.fit(UI.FONT, L10n.t(horiz_txt), 112, 12, 9)
		Dial.readout(self, Vector2(1228, 165), horiz_txt, sub_px, Color("6e4e2d"), HORIZONTAL_ALIGNMENT_LEFT)
	Dial.readout(self, Vector2(1394, 155), str(disp_m), figure_px(21), Color("2b1b0e"), HORIZONTAL_ALIGNMENT_RIGHT)
	Dial.readout(self, Vector2(1402, 156), "m", 16, Color("9a520d"))
	draw_circle(WINCH + Vector2(0, 2), 36, Color("1a110970"))
	draw_circle(WINCH, 36, Enamel.BRASS_DIM)
	draw_circle(WINCH, 34, Color("f4e6c7ee"))
	if _active == "rope":
		Dial.shadow(self, WINCH, Vector2(113, 113), Color("d4923842"))
	var start := PI * 0.72
	var arc := PI * 1.56
	draw_arc(WINCH, 30, start, start + arc, 64, Color("d4bc92"), 6.5, true)
	draw_arc(WINCH, 30, start, start + arc * maxf(0.002, amount), maxi(4, ceili(amount * 64)), color, 4.6, true)
	draw_circle(WINCH + Vector2.from_angle(start + amount * arc) * 30.0, 2.6, color)
	Cast.item(self, WINCH, "rope", 3.65 if _active == "rope" else 3.45)
	var fuel:float=dive.jet_fuel/dive.JET_CAPACITY
	var tint:=Color("16695e") if fuel>.23 else Color("b42c22")
	draw_arc(WINCH,23,PI*.18,PI*.82,32,Color("d4bc92"),5.5,true)
	if fuel>0:draw_arc(WINCH,23,PI*.82-PI*.64*fuel,PI*.82,32,tint,3.5,true)
	if fuel<.999 or _active=="rope":
		var label:="喷气   %.2f s"%dive.jet_fuel
		var r:=Rect2(1188,180,228,36)
		Dial.cut(self, r, Enamel.BRASS_DIM, 7)
		Dial.cut(self, r.grow(-1.5), Color("f4e6c7ee"), 6)
		Dial.readout(self,Vector2(1258,198),label,L10n.fit(UI.FONT,L10n.t(label),128,figure_px(16)),tint)
		var x:=1334.
		draw_rect(Rect2(x,195,67,7),Color("d4bc92"))
		draw_rect(Rect2(x,195,67*fuel,7),tint)
		if dive.jet_delay>0. and dive.grounded:draw_rect(Rect2(x,195,2,7),Color("b06012"))


func _tool(id: String, icon: String, at: Vector2, size: float, selected := false) -> void:
	var hot := _active == id
	Enamel.tile(self, at, selected, hot, id not in TOOLS)
	# Preserve the lower-right key cap without hiding the edge of the weapon.
	var center:=at-Vector2(3,3) if id in ["drill","weapon"] else at
	Cast.item(self, center, icon, (size + (2.0 if hot else 0.0)) / 12.0)


func _magazine() -> void:
	var id:String=Game.s.weapon
	if not Game.Arsenal.Magazines.FEEDS.has(id):return
	var slot:Dictionary=Game.s.magazines[id]
	var spec:Dictionary=Game.Arsenal.Magazines.FEEDS[id]
	var tone:Color=Game.Arsenal.TINT[id]
	if tone.get_luminance() > 0.55:
		tone = tone.darkened(0.28)
	var plate:=MAGAZINE
	var x:=int(plate.get_center().x)
	var y:=int(plate.get_center().y)
	Dial.backing(self,plate,14)
	if slot.wait>0:
		var fraction:=clampf(1.0-slot.wait/spec.delay,0,1)
		Dial.capsule(self,Vector2(x-46,y),44,6,Color("d4bc92"))
		if fraction>.05:Dial.capsule(self,Vector2(x-68+22*fraction,y),44*fraction,6,tone)
	else:
		var pitch:float=48.0/spec.size
		for k in spec.size:
			var at:=Vector2(x-70+k*pitch,y-7)
			var tint:=tone if k<slot.loaded else Color("cdb78e")
			draw_rect(Rect2(at,Vector2(pitch-3,15)),tint)
			draw_rect(Rect2(at+Vector2(1,-2),Vector2(pitch-5,2)),tint.lightened(.15))
	var charge:=Game.Arsenal.Magazines.counter(Game.s,id)
	Dial.readout(self,Vector2(x+27,y),charge,L10n.fit(UI.FONT,L10n.t(charge),92,18,10),
		Color("b42c22") if slot.loaded==0 and slot.wait<=0 else Color("2b1b0e"))


func _shortcut(at:Vector2, index:int, selected:bool)->void:
	var center:=at+Vector2(20,20)
	var key_rect:=Rect2(center-Vector2(11,11),Vector2(22,22))
	var tint:=Color("fff6e2")
	Dial.cut(self,key_rect.grow(1.),Color("24170e"),5.)
	Dial.cut(self,key_rect,Color("b06012") if selected else Enamel.BRASS_DIM,4.)
	Dial.cut(self,key_rect.grow(-1.),Color("6b3910") if selected else Color("3b2817"),3.)
	Dial.caption(self,center,SHORTCUTS[index],mini(18,figure_px(16)),tint)


func _equipment() -> void:
	_magazine()
	var dock_y := _tool_at(0).y - 38.0
	var dock_rect := Rect2(534, dock_y, 372, 76)
	Dial.cut(self, Rect2(dock_rect.position + Vector2(0, 2.5), dock_rect.size), Color("1a11097a"), 10)
	Dial.cut(self, dock_rect, Enamel.BRASS_DIM, 10)
	Dial.cut(self, dock_rect.grow(-1.8), Color("f2e4c6ea"), 9)
	for i in TOOLS.size():
		var id: String = TOOLS[i]
		var key: String = Game.s.weapon if id == "weapon" else id
		var at := _tool_at(i)
		_tool(id, key, at, 46 if _hand == id else 41, _hand == id)
		if id in SUPPLY:
			if id=="med" and dive.repair_wait>0.0:
				draw_arc(at,29.0,-PI*.5,-PI*.5+TAU*dive.repair_wait/dive.REPAIR_WAIT,40,Color("b42c22"),3,true)
			var count := int(Game.s.consumables.get(id, 0))
			var number:=str(count)
			var px:=L10n.fit(UI.FONT,number,38,mini(22,figure_px(18)))
			Dial.readout(self,at+Vector2(-25,-18),number,px,Color("2b1b0e") if count>0 else Color("8a7054"),HORIZONTAL_ALIGNMENT_LEFT)
		elif id == "weapon" and dive.strike_cooldown > 0:
			var speed := maxf(.05,dive.strike_interval)
			var fraction := clampf(dive.strike_cooldown / speed, 0.0, 1.0)
			draw_arc(at, 31.0, -PI / 2.0, -PI / 2.0 + TAU * fraction, 48, Color("16695e"), 2.5, true)
		_shortcut(at,i,_hand==id)
	for i in Game.s.modules.size():
		var part:String=Game.s.modules[i]
		var point:=_tool_at(1)+Vector2(22-44*i,-22)
		draw_circle(point,10.5,Color("3b2817"))
		Cast.item(self,point,part,1.52)
		if part=="siphon" and dive.siphon_timer>0:
			draw_arc(point,10,-PI/2,-PI/2+TAU*dive.siphon_timer/Game.Arsenal.REPAIR_DELAY,20,Dial.CYAN,1.7)
	_tool("map", "map", MAP, 43)
	_lesson.home(self, _active == "return", _regions["return"].button_pressed)
	_tool("medals", "achievement", MEDALS, 44)
	LoadMeter.paint(self, _active == "pack", _regions.pack.button_pressed)
	for cache in dive.caches:
		if cache.kind == "lost" or cache.items.has("core"):
			draw_circle(MAP + Vector2(18, -17), 6.0, Color("24170e"))
			draw_circle(MAP + Vector2(18, -17), 4.2, Dial.WARM if cache.items.has("core") else ALERT)
			break


func _guardian() -> void:
	BossDial.paint(self, _opponent, _title(), _fraction(), _trailing, _active == "boss")


func _status() -> void:
	var line := ""
	var tint := ALERT
	if dive.ambience.corrosion>0 and not dive.recovering:
		var burn:="毒水" if dive.ambience.liquid_contact else "毒雾"
		var hue:=Color("3a5d1c")
		var pbox := Rect2(634,102,172,34)
		Dial.cut(self, pbox, Color("5a7a34"), 7)
		Dial.cut(self, pbox.grow(-1.5), Color("f4ebd1ee"), 6)
		var poison:=burn+"  −%d / 秒"%dive.ambience.corrosion
		Dial.readout(self,pbox.get_center(),poison,L10n.fit(UI.FONT,L10n.t(poison),156,figure_px(17)),hue)
	if "mechanisms" in dive and dive.mechanisms != null and not dive.recovering and dive.cave.continental:
		var m_text := ""
		var m_hue := Color("16695e")
		var ov := float(dive.mechanisms.overheat_ratio())
		var gscale := float(dive.mechanisms.gravity_scale(dive.actor))
		var cur_m := Game.depth_meters(dive.depth)
		if dive.mechanisms.is_riding_cart():
			m_text = "古械磁轨巡航 · A/D 疾驰 · E 下车"
			m_hue = Color("9a520d")
		elif ov >= 0.08:
			var pct_ov := roundi(ov * 100.0)
			m_text = ("热能超载 +40%%  %d%%" if dive.mechanisms.overcharge_mult() > 1.05 else "地热蓄能  %d%%") % pct_ov
			m_hue = Color("b42c22") if ov >= 0.85 else Color("9a520d")
		elif cur_m >= 1600:
			var lit := int(dive.mechanisms.altars_lit_count())
			m_text = ("低重力裂隙 · 星锁 %d/4" if gscale < 0.7 else "圣殿星锁  %d / 4") % lit
			m_hue = Color("4f3688")
		elif cur_m >= 300 and cur_m < 700:
			m_text = "暗河退潮 · 伞母虚弱" if dive.mechanisms.is_low_tide() else "暗河涨潮 · 浮台上浮"
			m_hue = Color("16695e")
		if not m_text.is_empty():
			var mbox := Rect2(598, 140 if dive.ambience.corrosion > 0 else 102, 244, 30)
			Dial.cut(self, mbox, m_hue, 7)
			Dial.cut(self, mbox.grow(-1.5), Color("f4ebd1ee"), 6)
			Dial.readout(self, mbox.get_center(), m_text, L10n.fit(UI.FONT, L10n.t(m_text), 224, figure_px(15)), m_hue)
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
		var px := L10n.fit(UI.FONT, L10n.t(line), 670 if _in_battle else 810, figure_px(21))
		var banner_y := 168.0 if _in_battle else (626.0 if _lesson.visible else 676.0)
		Dial.caption(self, Vector2(720, banner_y), line, px, tint, 7)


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
	var side := 1.0 if at.x >= dive.actor.x else -1.0
	var p := at + Vector2(side * 23, -9)
	var label := prefix + str(total)
	if count > 1: label = str(total)
	_append_number(p, label, ink, false, not prefix.is_empty())
	_notes.back().merge({"volley":count, "prefix":prefix, "total":total})


func _append_number(p: Vector2, label: String, ink: Color, incoming: bool, strong: bool) -> void:
	# Deterministic lanes. Presentation must never advance combat RNG or
	# change the aim of the next projectile in a recording.
	var side := -1.0 if p.x < dive.actor.x else 1.0
	if incoming: side = -1.0 if dive.actor.x - dive.view.cam.x > 240.0 else 1.0
	_volley_index = (_volley_index + 1) % 3
	var color := Color("ff6b6b") if incoming else (Color("ffe96e") if strong else Color("ffb55e"))
	if label.contains("+"): color = ink
	var size := 28 if strong or incoming else 23
	if _notes.size() >= 9: _notes.pop_front()
	_notes.append({"p":p, "text":label, "age":0.0, "color":color, "size":size,
		"life":.90 if incoming else .75, "drift":side * (24 + 14 * _volley_index)})


func float_text(p: Vector2, text: String, color: Color, pickup: bool = false) -> void:
	if not pickup:
		var heal := text.begins_with("生命 +") or text.begins_with("氧气 +")
		var special := text.begins_with("击穿 ") or text.begins_with("岩击 ") or text.begins_with("反戈 ")
		if text.is_valid_int() or heal or special:
			_append_number(p, text, color, text.begins_with("-"), special)
			return
	if pickup and absf(p.x - dive.actor.x) < 21.0:
		p.x = dive.actor.x + (32.0 if dive.actor.x - dive.view.cam.x < 380.0 else -32.0)
	if _notes.size() >= 9: _notes.pop_front()
	_notes.append({"p":p, "text":text, "age":0.0, "color":color, "life":1.04})


# One short caption on the pilot side of the fight. A piercing shot
# can earn both milestones in a single frame, alongside several drops.
func combo_notice(text:String,color:Color) -> void:
	for i in range(_notes.size()-1,-1,-1):
		if _notes[i].get("combo",false):_notes.remove_at(i)
	var p:Vector2=dive.actor+Vector2(-19*dive.facing,-26)
	p.x=clampf(p.x,dive.view.cam.x+31,dive.view.cam.x+449)
	float_text(p,text,color)
	_notes.back().combo=true


static func _place_note(rect: Rect2, occupied: Array[Rect2], top: float) -> Rect2:
	# Stack toward the top first. At the ceiling, search below instead.
	var down := false
	for attempt in 2 * (occupied.size() + 1):
		if rect.position.y < top:
			rect.position.y = top
			down = true
		var free := true
		for box in occupied:
			if rect.intersects(box):
				rect.position.y = box.end.y if down else box.position.y - rect.size.y
				free = false
				break
		if free: break
	return rect


func _floaters() -> void:
	# New hits take priority at the impact point. Move older captions up
	# only where the translated bounds would intersect.
	var occupied: Array[Rect2] = []
	var pilot: Vector2 = (dive.actor - dive.view.cam) * 3.0
	occupied.append(Rect2(pilot - Vector2(33, 54), Vector2(66, 85)))
	for i in range(_notes.size() - 1, -1, -1):
		var note: Dictionary = _notes[i]
		var point: Vector2 = (note.p - dive.view.cam) * 3.0
		if not Rect2(-60, -48, 1560, 926).has_point(point): continue
		var u: float = note.age / note.life
		var alpha := 1.0 - smoothstep(.64, 1.0, u)
		var px := figure_px(note.get("size", 19))
		var pop := 1.0
		if note.has("size"):
			if Game.settings.motion:
				point.x += note.drift * (.23 + u)
				point.y -= 35 + 79 * (1.0 - pow(1.0 - u, 2.5))
				var pop_t := clampf(note.age / 0.12, 0.0, 1.0)
				pop = lerpf(1.38, 1.0, 1.0 - pow(1.0 - pop_t, 2.0))
				px = roundi(px * pop)
			else:
				point.x += note.drift * .55
				point.y -= 52
		else:
			point.y -= 44.0 + (53.0 * u if Game.settings.motion else 0.0)
		var translated := L10n.t(note.text)
		var width := UI.FONT.get_string_size(translated, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var half := Vector2(width * .5 + 5, px * .54 + 3)
		point.x = clampf(point.x, half.x + 7, 1433 - half.x)
		var top := 30.0
		if point.x - half.x < 415: top = 196.0 if _regions.has("aux") else 150.0
		if point.x - half.x < 415 and _regions.has("conch") and _regions.conch.visible:
			top = maxf(top, _regions.conch.position.y + 52)
		if point.x + half.x > 1120: top = 224.0 if dive.jet_fuel < dive.JET_CAPACITY else 184.0
		if point.x + half.x > 452 and point.x - half.x < 988: top = maxf(top, 108.0)
		if dive.ambience.corrosion > 0 and not dive.recovering and point.x + half.x > 626 and point.x - half.x < 814: top = maxf(top, 144.0)
		var bottom := 612.0 if _in_battle else 706.0
		if point.x - half.x < 161 or point.x + half.x > 1205: bottom = minf(716, bottom)
		var rect := _place_note(Rect2(point - half, half * 2.0), occupied, top)
		if rect.end.y > bottom: continue
		occupied.append(rect)
		if note.get("volley", 1) > 1:
			# The displayed integer is already the burst total. Small
			# tally marks show the contacts without implying multiplication.
			var n: int = note.volley
			for j in n:
				var x := rect.get_center().x + (j - (n - 1) * .5) * 7
				var y := rect.end.y - 4
				draw_rect(Rect2(x - 3, y, 6, 5), Color(Dial.BLACK, alpha))
				draw_rect(Rect2(x - 2, y + 1, 4, 3), Color(note.color, alpha))
		var start := (rect.get_center() + Vector2(-width * .5, px * .35)).round()
		draw_string_outline(UI.FONT, start, translated, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(Dial.BLACK, alpha))
		draw_string(UI.FONT, start, translated, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(note.color, alpha))


func book_back()->bool:
	if _dialogs.get_child_count()==0:return false
	var book:=_dialogs.get_child(0) as Overlay
	return book!=null and book.page=="book" and book.handle_back()


func rebuild_card() -> void:
	UI.clear(_dialogs)
	var active: bool = not dive.card.is_empty()
	_dialogs.visible = active
	if active:_guard_tools(0.)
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
