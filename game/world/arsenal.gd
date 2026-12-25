extends RefCounted
## Inventory and deterministic combat values shared by the dive, workbench
## and balance lab. An absent optional gear entry has rank zero (blueprint).
## Two weapons can be carried. Both share the installed pair of modules.
const Gems = preload("res://game/world/gems.gd")
const Catalog = preload("res://game/core/catalog.gd")
const Magazines = preload("res://game/world/magazines.gd")
const WEAPONS := ["blade","pulse","scatter","lance","arc"]
const PARTS := ["overdrive","focus","siphon","ward"]
const LABELS := {
	"blade":"热能刃", "pulse":"脉冲枪", "scatter":"霰星铳", "lance":"贯星矛", "arc":"引雷器",
	"overdrive":"疾速齿轮", "focus":"聚焦透镜", "siphon":"汲能泵", "ward":"缓冲甲片"
}
const DESCRIPTIONS := {
	"blade":"横扫身前一片。迎着守卫的蓄力挥刃，可格挡。\n在敌人出手前点按反击。",
	"pulse":"无限供能。井下 V 换激光球，触敌分射。",
	"scatter":"近身齐射。井下 V 换爆星榴弹，抛射炸群。",
	"lance":"消耗穿甲钉。远距离直线贯穿敌群。",
	"arc":"连锁闪电。井下 V 换流光鞭，按住右键甩动。",
	"overdrive":"缩短两次攻击的间隔，两把武器都生效。",
	"focus":"延长攻击距离，也能收拢霰星铳的弹道。",
	"siphon":"击伤敌人时修复机体，单次齐射只触发一次。",
	"ward":"受击时吸收部分伤害，缺氧时仍需补充氧气。"
}
const TINT := {
	"blade":Color("ffad54"),"pulse":Color("51edff"),"scatter":Color("ff735f"),
	"lance":Color("b6ff84"),"arc":Color("d2a6ff"),"overdrive":Color("ff994b"),
	"focus":Color("6cd4ff"),"siphon":Color("74ffc7"),"ward":Color("ffc867")
}
const POWER := {
	"blade": Catalog.ATTRS.blade, "pulse": Catalog.ATTRS.pulse,
	"scatter":[5,8,11,15,20], "lance":[27,43,61,81,106], "arc":[11,17,25,34,46]
}
const MODES := {"scatter":"爆星榴弹","pulse":"激光球","arc":"流光鞭"}
const BASE := {
	"blade":{"cooldown":.36,"reach":36.0,"ranged":false},
	"pulse":{"cooldown":.24,"reach":197.0,"ranged":true},
	"scatter":{"cooldown":.57,"reach":92.0,"ranged":true,"count":5,"spread":.34},
	"lance":{"cooldown":.8,"reach":292.0,"ranged":true,"pierce":2},
	"arc":{"cooldown":.42,"reach":134.0,"ranged":true,"count":3}
}
const BONUSES := {
	"overdrive":[.16,.20,.24,.28], "focus":[.20,.28,.36,.44],
	"siphon":[1,2,3,4], "ward":[.14,.20,.26,.32]
}
const REPAIR_DELAY := 1.35
const CHAIN_DISTANCE := 78.0
const COSTS := {
	"scatter":[{"credits":28,"stone":1},{"credits":62,"ore":2},{"credits":126,"crystal":1,"stone":2},{"credits":210,"chip":1,"ore":3}],
	"lance":[{"credits":62,"ore":2},{"credits":82,"ore":3,"stone":2},{"credits":149,"crystal":2},{"credits":240,"chip":1,"crystal":3}],
	"arc":[{"credits":83,"crystal":1},{"credits":90,"ore":2,"crystal":1},{"credits":157,"crystal":3},{"credits":235,"chip":1,"crystal":3}],
	"overdrive":[{"credits":18,"cap":1},{"credits":45,"ore":1},{"credits":92,"ore":2},{"credits":162,"chip":1}],
	"focus":[{"credits":17,"stone":1},{"credits":42,"stone":2},{"credits":95,"crystal":1},{"credits":159,"chip":1}],
	"siphon":[{"credits":29,"meat":1},{"credits":56,"meat":2},{"credits":92,"spice":1},{"credits":170,"chip":1}],
	"ward":[{"credits":26,"ore":1},{"credits":45,"stone":2},{"credits":94,"ore":3},{"credits":155,"chip":1}]
}


static func level(state: Dictionary, id: String) -> int:
	return int(state.get("gear",{}).get(id,0))


static func cost(state: Dictionary, id: String) -> Dictionary:
	var rank := level(state,id)
	if rank>=4:return {}
	if id in COSTS:
		var bill:Dictionary=COSTS[id][rank].duplicate()
		# Only the optional final module rank uses a hunter core. Keep the
		# number of materials unchanged so every cost remains visible.
		if rank==3 and id in PARTS and state.get("world",{}).has("continent"):
			bill.erase("chip")
			bill.carapace=1
		return bill
	if id in ["blade","pulse"] and rank>0:return Catalog.GEAR[id][2][rank-1].duplicate()
	return {}


static func spare(state: Dictionary) -> String:
	var current: String = state.get("weapon","blade")
	var reserve: String = state.get("sidearm","")
	if reserve!=current and reserve in WEAPONS and level(state,reserve)>0:
		return reserve
	return "pulse" if current=="blade" else "blade"


static func swap(state: Dictionary) -> void:
	var old: String = state.weapon
	state.weapon = spare(state)
	state.sidearm = old


static func valid(state: Dictionary) -> bool:
	if not Gems.valid(state):return false
	if state.has("magazines") and not Magazines.valid(state.magazines):return false
	for id in COSTS:
		var rank: Variant = state.gear.get(id,0)
		if not rank is int or rank<0 or rank>4:return false
	var weapon: Variant = state.get("weapon")
	if weapon not in WEAPONS or level(state,weapon)<=0:return false
	var reserve: Variant = state.sidearm if state.has("sidearm") else spare(state)
	if reserve not in WEAPONS or level(state,reserve)<=0:return false
	var slots: Variant = state.get("modules",[])
	if not slots is Array or slots.size()>2:return false
	var visited := {}
	for slot in slots:
		if slot not in PARTS or visited.has(slot) or level(state,slot)<=0:return false
		visited[slot]=true
	return true


static func equip(state: Dictionary, id: String, secondary := false) -> bool:
	if id not in WEAPONS or level(state,id)==0:return false
	var reserve := spare(state)
	if (secondary and id==state.weapon) or (not secondary and id==reserve):
		swap(state)
	elif secondary:
		state.sidearm=id
	else:
		state.sidearm=reserve
		state.weapon=id
	return true


static func toggle(state: Dictionary, id: String) -> bool:
	if id not in PARTS or level(state,id)==0:return false
	var parts: Array=state.get("modules",[])
	if id in parts:
		parts.erase(id)
	elif parts.size()<2:
		parts.append(id)
	else:
		return false
	state.modules=parts
	return true


## Explicit fixture setup for simulations. Player-facing code only uses
## equip/toggle, which require gear that has already been built.
static func fit(state: Dictionary, weapon: String, parts: Array, level: int=1) -> bool:
	if weapon not in WEAPONS or parts.size()>2 or level<1 or level>4:return false
	for id in parts:
		if id not in PARTS or parts.count(id)!=1:return false
	if not state.has("gear"):state.gear={}
	for starter in ["blade","pulse"]:
		if not state.gear.has(starter):state.gear[starter]=1
	state.gear[weapon]=level
	state.weapon=weapon
	state.sidearm="pulse" if weapon=="blade" else "blade"
	state.modules=parts.duplicate()
	for id in parts:state.gear[id]=level
	return true


static func _alternate(gun:Dictionary)->void:
	# Base attack intervals already include the player's modules and gem tax.
	# The slower modes exchange single-target damage per second for area.
	gun.mode=MODES[gun.id]
	gun.count=1
	gun.spread=0.0
	match gun.id:
		"scatter":
			gun.cooldown*=1.30
			gun.reach*=1.38
			gun.power=roundi(gun.power*3.2)
		"pulse":
			gun.cooldown*=2.4
			gun.power=roundi(gun.power*1.55)
		"arc":
			gun.cooldown*=1.14
			gun.reach*=.90


## Power per projectile, interval in seconds, reach in world pixels,
## spread as a half angle in radians, pierce as extra enemies after the
## first. Tweaks are absolute values after modifiers and never enter saves.
static func profile(state: Dictionary, id: String="", tweaks: Dictionary={}, alternate:=false) -> Dictionary:
	if id.is_empty():id=state.get("weapon","blade")
	if id not in WEAPONS:id="blade"
	var rank:=clampi(level(state,id),1,POWER[id].size())
	var data:Dictionary=BASE[id].duplicate()
	data.merge({"id":id,"level":rank,"power":POWER[id][rank-1],"count":1,"spread":0.0,
		"pierce":0,"guard":0.0,"heal":0.0,"chain_distance":CHAIN_DISTANCE,"chain_scale":.70})
	for part in state.get("modules",[]):
		if part not in PARTS:continue
		var stage:=level(state,part)
		if stage<=0 or stage>4:continue
		var benefit:=float(BONUSES[part][stage-1])
		match part:
			"overdrive": data.cooldown*=1.0-benefit
			"focus":
				data.reach*=1.0+benefit
				data.spread*=1.0-benefit
			"siphon": data.heal=benefit
			"ward": data.guard=benefit
	data.gems=Gems.installed(state,id)
	data.gem_chain=Gems.compile_chain(id,data.gems)
	data.cooldown*=Gems.tax(data.gems)
	data.count+=int(data.gem_chain.count_add)
	data.spread+=float(data.gem_chain.spread_add)
	data.pierce+=int(data.gem_chain.pierce_add)
	data.reach*=float(data.gem_chain.reach_mult)
	data.power=roundi(float(data.power)*float(data.gem_chain.dmg_mult))
	if alternate and MODES.has(id):_alternate(data)
	for field in ["power","cooldown","reach","count","spread","pierce","heal","guard","chain_distance","chain_scale"]:
		if tweaks.has(field) and (tweaks[field] is int or tweaks[field] is float) and is_finite(tweaks[field]):
			data[field]=tweaks[field]
	data.power=clampi(roundi(data.power),1,9999)
	data.cooldown=clampf(data.cooldown,.05,20.0)
	data.reach=clampf(data.reach,1.0,650.0)
	data.count=clampi(roundi(data.count),1,16)
	data.spread=clampf(data.spread,0.0,PI*.5)
	data.pierce=clampi(roundi(data.pierce),0,15)
	data.heal=clampf(data.heal,0.0,150.0)
	data.guard=clampf(data.guard,0.0,.95)
	data.chain_distance=clampf(data.chain_distance,0.0,300.0)
	data.chain_scale=clampf(data.chain_scale,.05,1.0)
	return data
