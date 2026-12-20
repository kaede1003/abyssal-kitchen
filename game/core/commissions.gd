extends RefCounted
## The first verified discovery of a type earns one choice per campaign.
## Tradable supplies cost more than cash and resell for less. Crash debris
## replaces the trade bundle only for missing story parts. It cannot be sold.
const Book=preload("res://game/core/journey.gd")
const SALVAGE:=["servo","gyro","igniter"]
const REPORTS:=[
	["event/rescue","引路的灯雀","救护站","灯雀不肯松开你的帽檐。下次别忘了给它留盏小灯。",115,{"ore":3,"stone":4,"crystal":1}],
	["event/tune","听潮古钟","测潮人","钟声对应着涨潮。今晚渡口可以多开一班船了。",145,{"chip":1,"ore":3,"crystal":1}],
	["event/fossil","琥珀鱼龙","博物馆","这三处骨纹，刚好补全了鱼龙的左鳍。",260,{"crystal":4,"ore":3,"chip":1}],
	["event/pollinate","月翼传粉","温室长","花粉已经结籽。植物舱的孩子都想替新树取名。",325,{"relic":2,"chip":1,"ore":3}],
	["event/forge","熔心铸印","造船坞","这道熔印能让深井钻头少一道淬火工序。",450,{"chip":3,"crystal":4,"ore":4}],
	["event/jet","浮空籽","气象台","浮空籽飘到了破船上方。风口就在那里。",530,{"chip":4,"crystal":5,"ore":3}],
	["event/cargo","冰卵护送","孵化所","壳里传回三下敲击声。小家伙平安。",645,{"ore":7,"crystal":6,"chip":4}],
	["event/lens","星镜残片","夜航员","第一道光从镜中出来，照在老港口的屋顶上。",710,{"ore":8,"crystal":7,"chip":4}],
	["elite/26","镜钳岩蟹","绞盘班","把卸下的钳尖装在绞盘上，终于拉动了那块岩石。",180,{"ore":4,"stone":4,"crystal":2}],
	["elite/58","逐金鼹王","矿务局","巢里那堆闪亮的东西，有一半是失踪的餐叉。",380,{"ore":4,"chip":2,"crystal":4}],
	["elite/92","焚脉傀儡","锻造师","傀儡停机后，地炉第一次没有烧穿铁锅。",580,{"chip":4,"crystal":5,"ore":5}],
	["harvest/pearls","月白蚌","养殖户","见过月白蚌的人都说，壳里藏着两颗月亮。",260,{"ore":4,"crystal":5}],
	["harvest/antitoxin","毒沼琥珀","药剂师","滤罐里也能长出会发亮的花。",435,{"chip":3,"crystal":5}],
	["harvest/cinder","焰心果","深岩果园","果肉做成了酱，余温还能烘干一板种子。",680,{"chip":4,"crystal":6,"ore":6}],
	["hunt/ram","裂角牦王","观兽员","新凿出的角痕，比前一代又高了两指。",335,{"ore":5,"chip":2,"crystal":2}],
	["hunt/bell","月潮伞母","海底电站","沿着潮环铺线，海底电站又亮了。",505,{"relic":2,"chip":2,"crystal":3}],
	["hunt/moth","双秒蝶后","钟表匠","两片翼晶总是差半拍。原来这是它们传信的方式。",770,{"relic":3,"chip":3,"crystal":5}],
	["dish/dawn","浅层试菜","早班厨师","第一锅留给刚下夜班的人。",140,{"ore":2,"crystal":2,"stone":3}],
	["dish/shell","月白蚌试菜","潮港食堂","船还没靠岸，就能闻到开锅的香气。",285,{"crystal":4,"chip":2}],
	["dish/smoke","琥珀试菜","熏炉坊","换了新炉材，隔壁学校都闻到了。",405,{"ore":4,"crystal":4,"chip":2}],
	["dish/prism","矿脊试菜","野炊队","巡山的时候，大家争着背下一餐的食盒。",515,{"ore":6,"crystal":5,"chip":2}],
	["dish/ember","焰心试菜","深井厨房","连看守古门的石像，似乎也悄悄咽了口水。",655,{"chip":4,"crystal":5,"ore":7}],
	["dish/star","星核试菜","星港船队","这是我们吃过离星空最远的晚饭。谢谢主厨。",795,{"chip":5,"relic":2,"crystal":4}]]


static func wreck_part(s:Dictionary,id:String)->String:
	if s.mode!="story" or s.get("commissions",{}).has("hunt/"+id):return ""
	var stage:=Book.HUNTS.find(id)
	if stage<0 or stage<s.repaired or s.stock.get(SALVAGE[stage],0)>0:return ""
	return SALVAGE[stage]


static func offers(s:Dictionary)->Array:
	if not s.get("world",{}).get("journey",false):return []
	var paid:Dictionary=s.get("commissions",{})
	var facts:Dictionary=s.get("discoveries",{})
	var entries:=[]
	for row in REPORTS:
		var id:String=row[0]
		var items:Dictionary=row[5].duplicate()
		if id.begins_with("hunt/"):
			var species:=id.trim_prefix("hunt/")
			var part:=wreck_part(s,species)
			if part!="" and s.world.atlas.get("wreckage",{}).has(species):
				items={part:1}
				# The deepest den already awards a core with the trophy.
				if part!=SALVAGE[2]:items.carapace=1
		entries.append({"key":id,"title":row[1],"from":row[2],"note":row[3],"price":row[4],
			"items":items,"ready":facts.has(id) and not paid.has(id),"claimed":paid.has(id)})
	return entries


static func pending(s:Dictionary)->bool:
	for row in REPORTS:
		if s.get("discoveries",{}).has(row[0]) and not s.get("commissions",{}).has(row[0]):return true
	return false


static func take(game,id:String,cash:bool)->bool:
	var s:Dictionary=game.s
	if s.phase!="base":return false
	for order in offers(s):
		if order.key!=id or not order.ready:continue
		var goods:Dictionary={"credits":order.price} if cash else order.items
		s.get_or_add("commissions",{})[id]="cash" if cash else "gear"
		for item in goods:game.give(item,goods[item])
		var detail:String=order["from"]+" · "+game.cost_text(goods)
		game.log_line(detail)
		return game._done(detail)
	return false


static func valid(s:Dictionary)->bool:
	var paid:Variant=s.get("commissions",{})
	if not paid is Dictionary:return false
	for id in paid:
		if not s.get("discoveries",{}).has(id) or paid[id] not in ["cash","gear"]:return false
		if not REPORTS.any(func(r):return r[0]==id):return false
	return true
