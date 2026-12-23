extends RefCounted
## Translate a record into a short observation and the links on its page.
## Collection, banking, contract eligibility and crafting stay in Game.
const Data = preload("res://game/field/records.gd")
const Biome = preload("res://game/world/habitats.gd")
const Cave = preload("res://game/world/caverns.gd")
const Rooms = preload("res://game/field/site_map.gd")
const SAMPLE := "靠近生物按 E 采收，带回地表后在手记中制作。"
const SEAM := "离开竖直主井，钻取与同类相邻的矿脉。\n每种矿材每天可得一份，爆破不产生矿材标本。"
const RELIC := "在遗迹里打开宝箱，访古委托会自动结算。"


const Native=preload("res://game/world/planet_fauna.gd")
const HIDDEN := "？？？"


static func encountered(id: String) -> bool:
	if Game.s.book.seen.has(id):return true
	# A contract must become readable before delivery. Show it once its
	# subject is documented, without awarding completion on the player's behalf.
	if id.begins_with("Q"):
		var target:String=Data.row(id).get("target","")
		return not target.is_empty() and Game.s.book.seen.has(target)
	var notes:Variant=Game.s.book.get("encounters",{})
	return notes is Dictionary and notes.has(id)


static func name_of(e: Dictionary) -> String:
	if not encountered(e.id):return HIDDEN
	return e.get("name",e.get("client",""))


static func anchor(zone: int) -> String:
	if zone==14:
		return "古门下方 · 深 %d m"%Game.depth_meters(Game.gate_depth()+11)
	return Biome.hint(zone,Game.cave_seed(),Game.s.climate)


static func boss_position(e: Dictionary) -> String:
	if e.id != Game.s.warden:return "无尽航行"
	var x := Cave.vault_column(Game.cave_seed(),Game.s.world.has("continent"))
	return "横坐标 %+d · 深 %d m" % [x,Game.depth_meters(Game.gate_depth())]


static func ruin_hint(e: Dictionary) -> String:
	for layout in Game.s.world.get("sites",{}).get("layout",[]):
		if int(layout[0])==int(e.id.substr(1)):
			return "%s %d 格 · 深 %d m" % ["西" if layout[1]<0 else "东",absi(int(layout[1])),Game.depth_meters(int(layout[2])+4)]
	return "随行星分布"


static func mechanism(id: String) -> String:
	var local:Dictionary=Game.s.world.get("sites",{}).get("trail",{}).get(id,{})
	if not local.is_empty():return Rooms.District.NAMES[int(local.type)]
	var region:=Rooms.Planet.mode(Game.s.world,Game.s.biome,int(id.substr(1)))
	if not region.is_empty():return Rooms.Planet.NAMES[Rooms.Planet.IDS.find(region)]
	for key in Rooms.ACTIONS:
		if int(id.substr(1)) in Rooms.ACTIONS[key]:
			return {"weight":"悬岩压板","sluice":"水塞铜轮","step":"踏板光轨","lamps":"门柱引灯"}[key]
	return "陶罐与石龛"


static func _job_for(target: String) -> String:
	for v in Data.db().jobs:
		if v.target==target:return v.id
	return ""


static func _flora(zone: int, terrain: String) -> String:
	for c in Data.db().monsters:
		if c.zone==zone and c.terrain.node==terrain:return c.id
	return "C%03d" % (1+(zone-1)*10)


static func hint(e: Dictionary) -> String:
	if not encountered(e.id):return HIDDEN
	var local:=Native.native(Game.s)
	if local!="" and e.id[0] in ["C","D","P"] and int(e.id.substr(1))==Native.NUM[local]:
		return Native.INFO[local]
	if e.id in ["C108","D108","P108"] and Game.s.world.has("continent"):
		return "咬影犬亮齿时按 L 低照，收绳也能躲开。扑空后伤害翻倍。"
	var kind: String = e.id[0]
	if kind in ["C","D","P"]: return SAMPLE
	if kind in ["O","T"]: return SEAM
	if kind in ["R","A"]: return RELIC
	if kind=="Q":
		match e.type:
			"访古": return RELIC
			"勘测": return SEAM
			"考察": return "记录目标生物并交付它的采收物。\n"+SAMPLE
			"点单": return "在手记里制作成品，再回到本页交付。\n"+SAMPLE
	return ""


static func _item(v: Dictionary,e: Dictionary) -> void:
	v.kind=e.kind
	var source := Data.row(e.source)
	var code: String=e.id[0]
	match code:
		"D","P":
			var c := source if code=="D" else Data.row(source.source)
			v.links=[[c.id,"生物"],[c.rawId,"产物"],[c.outId,"成品"]]
			v.recipe=c.id
			if code=="D":
				v.note_title="采收笔记"
				v.note="每份 %s kg，占 %d 格。\n来自%s。" % [String.num(float(e.mass),2).trim_suffix(".0"),e.size,name_of(c)]
			elif e.kind=="料理":
				v.note_title="上桌笔记"
				v.note="随晚市订单加售。\n每份 %d 星币。" % e.sell
			else:
				v.note_title="舱内陈列"
				v.note="永久收藏，可放进舷梯旁的展柜。"
				v.exhibit=e.id
		"O":
			var species := _flora(int(e.zone),e.source)
			v.links=[[e.source,"地貌"],[species,"附近生物"]]
			v.links.reverse()
			v.links.append([e.id,"矿材"])
			v.note_title="矿脉笔记"
			v.note="主井外的相邻同种矿脉。每日一份，爆破无标本。"
			v.foot="库存 %d  ·  %s kg / %d 格" % [Game.count(e.id),String.num(float(e.mass),2).trim_suffix(".0"),e.size]
			v.visit=e.source
		"A":
			v.note_title="旧事"
			v.note=source.lore if encountered(source.id) else HIDDEN
			v.links=[[e.source,"遗迹"],[e.id,"文物"],[_job_for(e.source),"访古"]]
			v.exhibit=e.id
		"K","X":
			var boss := source if code=="K" else Data.row(source.source)
			v.links=[[boss.id,"首领"],[boss.relicId,"遗物"],[boss.decorId,"陈列品"]]
			v.note_title="旧主"
			v.note=(boss.name+"。"+boss.look+"。") if encountered(boss.id) else HIDDEN
			v.exhibit=e.id
		"W":
			v.site="舰队加装"
			v.location="%d 星币" % e.buy if e.buy else "原装设备"
			v.note_title="防护"
			v.note=e.use
			v.foot=e.detail
			v.hangar=true


static func _job(v: Dictionary,e: Dictionary) -> void:
	var target := Data.row(e.target)
	var actual := target
	v.title=e.client
	v.kind=e.type+"委托"
	v.note_title="委托手札"
	v.job=e.id
	match e.type:
		"访古":
			v.location=ruin_hint(target)
			v.note="遗迹宝箱里的见证。开箱后自动结算。"
			v.links=[[e.target,"遗迹"],[target.artifactId,"文物"]]
			v.visit=e.target
		"勘测":
			v.note="主井外的同种相邻矿脉。每日一份，爆破无标本。"
			v.links=[[target.source,"地貌"],[target.id,"所需矿材"]]
		"考察":
			actual=Data.row(target.rawId)
			v.note="记录%s，再带回它的%s。" % [name_of(target),name_of(actual)]
			v.links=[[e.target,"考察对象"],[target.rawId,"交付物"]]
		"点单":
			var raw := Data.row(target.source)
			v.note="%s带回地表后，可制成%s。" % [name_of(raw),name_of(target)]
			v.links=[[raw.source,"生物"],[raw.id,"原料"],[e.target,"交付物"]]
	v.foot="报酬  %d 星币" % int(e.credit)
	if e.type!="访古":
		v.foot+="    ·    持有 %d / %d" % [Game.count(actual.id),int(e.qty)]
		v.ready=Game.count(actual.id)>=int(e.qty) and (e.type!="考察" or Game.s.book.seen.has(e.target))


static func build(e: Dictionary) -> Dictionary:
	var v: Dictionary = {
		"title":e.get("name",e.get("client","")),"kind":"","site":Biome.NAMES[int(e.zone)],
		"location":anchor(e.zone),"note_title":"观察","note":"","links":[],"foot":"",
		"recipe":"","visit":"","exhibit":"","job":"","ready":false,"hangar":false
	}
	if not encountered(e.id):
		for key in ["title","kind","site","location","note_title","note","foot"]:
			v[key]=HIDDEN
		return v
	match e.id[0]:
		"C":
			v.kind=e.body+" · "+e.grade
			# Other specimens keep their atlas appearance and real collection
			# route, without promising planned combat or puzzle mechanics.
			v.note_title="外观"
			v.note=e.look
			var local:=Native.native(Game.s)
			if local!="" and e.id==Native.SPECIES[local]:
				v.note_title=Native.TITLE[local]
				v.note=Native.INFO[local]
				for slot in Game.s.world.get("life",{}).get("roster",[]):
					if slot.id==e.id:
						v.location="%s %d 格 · 深 %d m"%["西" if slot.x<0 else "东",absi(slot.x),Game.depth_meters(slot.y)]
						break
			if e.id=="C108" and Game.s.world.has("continent"):
				v.note_title="咬合锁臂"
				v.note="亮齿时按 L 低照或收绳。扑空后伤害翻倍，击败可回收齿圈。"
				for slot in Game.s.world.get("life",{}).get("roster",[]):
					if slot.id=="C108":
						v.location="%s %d 格 · 深 %d m"%["西" if slot.x<0 else "东",absi(slot.x),Game.depth_meters(slot.y)]
						break
			v.links=[[e.terrain.node,"地貌"],[e.rawId,"产物"],[e.outId,"成品"]]
			v.recipe=e.id
		"T":
			v.kind="地形"
			v.note_title="采集"
			v.note="主井外的同种相邻矿脉。每日一份，爆破无标本。"
			v.links=[[_flora(e.zone,e.id),"附近生物"],[e.id,"地貌"],[e.oreId,"矿材"]]
			v.visit=e.oreId
			var done: bool = Game.s.world.get("samples",{}).get(e.id,0)==Game.s.day
			v.foot=("今日已采  ·  " if done else "今日未采  ·  ")+e.look
		"R":
			v.kind=e.culture
			v.location=ruin_hint(e)
			v.note_title="旧事" if Game.s.book.seen.has(e.id) else "遗迹"
			v.note=e.lore if Game.s.book.seen.has(e.id) else e.look
			v.links=[[e.id,"遗迹"],[e.artifactId,"文物"],[_job_for(e.id),"访古"]]
			v.foot="机关  ·  "+mechanism(e.id)
			v.visit=e.artifactId
		"B":
			v.kind=e.lane
			v.site="古门" if e.id==Game.s.warden else v.site
			v.location=boss_position(e)
			v.note_title="前兆"
			v.note=e.tell
			v.links=[[e.id,"首领"],[e.relicId,"遗物"],[e.decorId,"陈列品"]]
			v.foot="应对  ·  "+e.counter
			v.visit=e.relicId
		"Q":
			_job(v,e)
		_:
			_item(v,e)
	if e.id=="P108" and Game.s.world.has("continent"):
		v.note_title="关节保护"
		v.note="制成后永久生效。咬影犬造成的锁臂时间缩短至 0.42 秒。"
	return v
