extends RefCounted
## Two local storylines and one orbital epilogue. A small bitset on the
## planet's atlas holds proofs, never references to the current cave or ship.
## The underlying ledgers are updated by the ordinary dive and shift.
const D=preload("res://game/core/districts.gd")
const Laws=preload("res://game/world/planet_laws.gd")
const Routes=preload("res://game/world/planet_routes.gd")
const Cave=preload("res://game/world/caverns.gd")
const Events=preload("res://game/world/depth_events.gd")
const Dens=preload("res://game/world/deep_hunt.gd")
const Relics=preload("res://game/core/field_builds.gd")
const Chef=preload("res://game/core/deep_chef.gd")
const Data=preload("res://game/field/records.gd")
const C=preload("res://game/core/catalog.gd")

const THEMES:=[7,6,4,13,15,3]
const TITLES:=["风筝邮局","潮汐唱片","温室里的雨","雷声照相馆","熔炉的余温","流沙博物馆",
	"失重摇篮","坠星锚","珊瑚肺","碎晶星谱"]
const ICONS:=["pack","pearls","cap","lamp","cinder","relic","ship","armor","oxygen","crystal"]
const PERKS:=[["volume",3,"容量 +3"],["oxygen",12,"供氧 +12 秒"],["hp",6,"耐久 +6"],
	["drill",1.05,"钻速 +5%"],["hp",8,"耐久 +8"],["weight",6,"载重 +6 千克"]]
const REWARDS:=[
	{"chip":3,"crystal":3},{"ore":5,"relic":2},{"chip":2,"ore":4,"crystal":3},
	{"crystal":6,"chip":2},{"chip":2,"relic":2},{"relic":3,"ore":3},
	{"chip":4,"relic":2,"crystal":6}]
const ENDINGS:=[
	"最后一只信鸽钻出蛋壳。邮袋里装着下一季的风。",
	"渔船重新听见海底的歌，终于找回了航道。",
	"雨停了。孩子们把温室里的第一朵花留给了你。",
	"相纸显影了。原来闪电里藏着两只一模一样的蝴蝶。",
	"关了炉火，最后一桌人还在用石板的余温烤果子。",
	"沙海退去，整座展厅亮起了金色的翅膀。",
	"摇篮轻轻浮起。第一窝幼鸟跟着客船飞入了轨道。",
	"地锚沉入岩床。餐桌上的汤终于不再晃了。",
	"珊瑚重新吐出气泡，老潜水员摘下了面罩。",
	"水晶把两种地貌的回声刻在一起。这是本星的第一张乐谱。"]

# [action, argument, local stop, postcard]. Negative stops travel with the
# player. Other stops refer to the chapter's own deterministic port list.
const STEPS:=[
	[
		["ruin","风托浮孢",0,"邮筒空了。旧风车的铃声从回响碑里传来。"],
		["law",0,-1,"从鸽子的高度看，连洞顶也有一条河。"],
		["event","jet",1,"邮差用两枚不同的种子标记往返的风。"],
		["rig","wing",1,"飞行图纸上的虚线，就是风筝失踪的地方。"],
		["event","cargo",2,"邮袋里有什么在轻轻敲壳。"]],
	[
		["event","tune",0,"每到退潮，唱针就会倒着走。"],
		["law",1,-1,"不妨潜入气泡，听一听第二声部。"],
		["bed",0,1,"贝壳里录下了很久以前的潮声。"],
		["dish",1,-1,"船长只记得那天饭里的海潮味。"],
		["hunt","bell",2,"少了一拍。深处的伞母一直抢在潮水前落下。"]],
	[
		["ruin","藤心传种",0,"温室停雨后，藤蔓封住了老水管。"],
		["event","pollinate",0,"花开了，授粉的小客人却一直不敢落下。"],
		["law",2,-1,"菌丝把两块岩板紧紧连在了一起。"],
		["wild",45,1,"看看邻居们把种子藏在了哪里。"],
		["bed",1,2,"琥珀里封存着最后一滴干净的雨。"],
		["dish",2,-1,"点起熏炉，让沉睡的种子闻到春天。"]],
	[
		["ruin","磁极逆转",0,"照相馆底片上，所有人的影子都朝着天。"],
		["law",3,-1,"雷鸣的一瞬间，试着让自己变成闪光灯。"],
		["event","lens",1,"镜子被雷劈成两半，左右却仍连在一起。"],
		["hunt","moth",2,"唯一拍清楚的，是蝶后翅膀上的亮点。"],
		["flare",105,2,"最后一张底片，需要第二次闪光。"]],
	[
		["event","forge",0,"旧铸工想再摸一摸年轻时刻下的印。"],
		["law",4,-1,"炉膛里的火，藏进了黑色的冷岩。"],
		["elite",92,1,"巡炉的傀儡还在原地，一步也不肯让。"],
		["bed",2,2,"火种藏在最烫的果核里。"],
		["dish",4,-1,"用最后一炉火，为退休的矿工们开席。"]],
	[
		["ruin","赤砂封骨",0,"博物馆门口，砂封底下露出一截翅尖。"],
		["law",5,-1,"馆长说，沙子总是先掩埋最沉的东西。"],
		["event","fossil",1,"两只翅膀之间，应该还有一颗心脏。"],
		["rig","wedge",1,"用新凿具给化石床开一道侧窗。"],
		["hunt","ram",2,"撞碎陈列柜的牦王就藏在展厅背后。"]],
	[
		["event","rescue",0,"两张来信拼在一起，露出了半枚小小的爪印。"],
		["pair",88,0,"为失重的幼鸟采一份轻便的野餐。"],
		["guard",0,1,"摇篮卡在了古门后面。"],
		["visit",0,-1,"有人带来了新家的星图。"]],
	[
		["elite",58,0,"地基又沉了半米。当地人说矿脉下面有一条老隧道。"],
		["ballast",90,0,"搬回压舱石，量一量这颗星的重量。"],
		["guard",0,1,"古门下的铁链能把整个港口稳稳拴住。"],
		["visit",1,-1,"第一艘货船想试试新泊位。"]],
	[
		["event","rescue",0,"灯雀在海沟里找到了一个破损的呼吸阀。"],
		["air",112,0,"在氧气还够分给别人的时候回来。"],
		["guard",0,1,"岸上的泵已经启动。去打开最深的出气口。"],
		["visit",2,-1,"老潜水员想请客人们吃些刚出水的鲜货。"]],
	[
		["event","tune",0,"两架老钟给出了不同的音高。"],
		["rig","drum",0,"鼓膜能把晶体的震颤送回地表。"],
		["guard",0,1,"最后一个音符被守卫含在嘴里。"],
		["visit",3,-1,"今晚的客人想听两种不同的餐具声。"]]
]


static func _available(s:Dictionary)->bool:
	var w:Dictionary=s.get("world",{})
	return s.get("mode")=="endless" and w.has("law_seed") and w.has("atlas") and w.get("journey",false)


static func _chapters(seed_id:int)->Array:
	var law:=Laws.profile(seed_id)
	return [law["trait"],law.other,6+law.current]


static func _route(s:Dictionary)->Array:
	# Select themed opening chambers first, then deal distinct ports. A
	# different planet with the same two laws still has a different itinerary.
	var chapters:=_chapters(s.seed_id)
	var free:=range(1,D.TOTAL)
	var route:=[[],[],[]]
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector2i(s.seed_id,22153))
	for i in 2:
		var themed:=free.filter(func(p):return D.theme(s,p)==THEMES[chapters[i]])
		var port:int=themed[rng.randi_range(0,themed.size()-1)]
		route[i].append(port)
		free.erase(port)
	for chapter in route:
		for i in 2:
			chapter.append(free.pop_at(rng.randi_range(0,free.size()-1)))
	return route


static func _full(id:int)->int:
	return (1<<STEPS[id].size())-1


static func _marks(s:Dictionary)->Dictionary:
	return s.world.atlas.get("local_tales",{})


static func _paid(s:Dictionary,id:int)->bool:
	return _marks(s).get(str(id),0)==_full(id)


static func value(s:Dictionary,key:String,base:float)->float:
	if not _available(s):return base
	# Never project bonuses from an archived world onto another planet.
	for raw in _marks(s):
		var id:=int(raw)
		if id<0 or id>=PERKS.size() or key!=PERKS[id][0] or not _paid(s,id):continue
		if key=="drill":base=snappedf(base*float(PERKS[id][1]),.01)
		else:base+=PERKS[id][1]
	return base


static func _valid_world(w:Dictionary)->bool:
	var a:Variant=w.get("atlas",{})
	if not a is Dictionary:return false
	if not a.has("local_tales"):return true
	if not w.get("law_seed") is int or w.law_seed<=0 or not w.get("journey",false):return false
	var book:Variant=a.local_tales
	if not book is Dictionary:return false
	var chapters:=_chapters(w.law_seed)
	for raw in book:
		if not raw is String or not raw.is_valid_int() or str(int(raw))!=raw or int(raw) not in chapters:return false
		if not book[raw] is int or book[raw]<1 or book[raw]>_full(int(raw)):return false
	if book.has(str(chapters[2])):
		# The farewell meal follows the three field conditions. Earlier
		# dinners don't count, even if the eventual guest already visited.
		var mask:int=book[str(chapters[2])]
		if mask&8 and mask!=_full(chapters[2]):return false
		for i in 2:
			if book.get(str(chapters[i]),0)!=_full(chapters[i]):return false
	return true


static func valid(s:Dictionary)->bool:
	if not _valid_world(s.world) or not s.get("solar",{}) is Dictionary:return false
	var archive:Variant=s.get("solar",{}).get("archive",{})
	if not archive is Dictionary:return false
	for berth in archive.values():
		if not berth is Dictionary or not berth.get("world",{}) is Dictionary:return false
		if not _valid_world(berth.get("world",{})):return false
	return true

static func _goods(id:int)->Dictionary:
	return REWARDS[mini(id,6)]


static func _reward(id:int)->String:
	var words:=PackedStringArray()
	var gifts:=_goods(id)
	for item in gifts:words.append(C.ITEMS[item][0]+"×"+str(gifts[item]))
	var label:="  ".join(words)
	if id<6:label+="\n本星"+PERKS[id][2]
	return label


static func _locate(item:Dictionary,cell:Vector2i,stops:Array)->void:
	var nearest:int=0
	for x:int in stops:
		if absi(x-cell.x)<absi(nearest-cell.x):nearest=x
	item.x=nearest
	item.y=cell.y
	item.field+=" · %d 米"%Game.depth_meters(cell.y)


static func _place(cell:Vector2i)->String:
	return "%s%d 格，深 %d 米"%["东" if cell.x>0 else "西",absi(cell.x),Game.depth_meters(cell.y)]


# A retrofitted chart can have too few intact deep rooms. Only once the
# local chart exists can its gate guardian stand in for a missing species.
static func _absent_den(s:Dictionary,id:String)->bool:
	if not s.world.get("sites",{}).has("layout"):return false
	return not Dens.routes(s).any(func(den):return den.id==id)


static func _describe(s:Dictionary,item:Dictionary,ports:Array,task:Array)->void:
	var action:String=task[0]
	var arg:Variant=task[1]
	item.note=task[3]
	var port:int=ports[task[2]] if task[2]>=0 else s.world.district
	var seed_id:=D.seed_for(s,port)
	var size:=Cave.dimensions(seed_id,false)
	var stops:=Cave.docks(size.x/2)
	if task[2]>=0:
		item.port=port
		item.field=D.NAMES[port]
	if action=="hunt" and s.world.district==port and _absent_den(s,arg):
		action="guard"
	match action:
		"law":
			item.hint=Laws.NAMES[arg]+"，"+Laws.CHALLENGES[arg]+"。"
			item.field="任意矿区"
			var mark:Array=s.world.get("law_marks",{}).get(str(arg),[])
			if mark.size()==2:
				var p:=Vector2i(mark[0],mark[1])
				item.port=port
				item.field=D.NAMES[port]
				_locate(item,p,stops)
				item.hint+=_place(p)+"。"
			else:item.hint+="到任一矿区下井后查看采样点。"
		"ruin":
			item.x=20
			item.hint="东 20 井向右，解开「"+arg+"」再开箱。"
		"event":
			var projected:={"seed_id":s.seed_id,"mode":"endless","world":{"district":port,"law_seed":s.seed_id,"journey":true}}
			for ev in Events.entries(projected):
				if ev.id!=arg:continue
				var p:=Events.cell(ev)
				_locate(item,p,stops)
				item.hint=ev.title+" · "+_place(p)+"。"+ev.clue
				break
		"bed","elite":
			var chart:=Routes.prepare(seed_id,size.x,Routes.REVISION)
			var p:Vector2i=chart.beds[arg] if action=="bed" else chart.hunts[Routes.TROPHIES.find(arg)]
			_locate(item,p,stops)
			if action=="bed":item.hint=["带回月白蚌","戴面具采回毒沼琥珀","带回焰心果"][arg]
			else:item.hint="击败"+("逐金鼹王" if arg==58 else "焚脉傀儡")
			item.hint+="。"+_place(p)+"。"
		"dish":
			item.field="餐厅"
			item.hint="备菜时按 K 预约"+Chef.title(s,arg)+"。"+Chef.entries(s)[arg].where+"。"
		"hunt":
			var name_:String=Dens.TITLES[Dens.IDS.find(arg)]
			item.hint="追猎"+name_+"。到本区下井一次，查看巢穴。"
			if s.world.district!=port:return
			for den in Dens.routes(s):
				if den.id!=arg:continue
				var p:=Vector2i(den.x,den.y)
				_locate(item,p,stops)
				item.hint=_place(p)+"。开箱后按 N，击败"+name_+"。"
				break
		"rig","flare":
			var part:String=arg if action=="rig" else "flare"
			var name_:String=Relics.NAMES[Relics.IDS.find(part)]
			item.hint="带"+name_+"下井。此行使用一次，抵达 %d 米后回船。"%Game.depth_meters(_rig_depth(part))
			if part=="drum":item.hint+="对准近处的小怪。"
		"wild","pair":
			item.hint="轻装下到 %d 米，同一趟采回两种野生物的原料。"%Game.depth_meters(arg)
			if action=="pair":item.hint="下到 %d 米，背包里同时带回灯菇和一种野生物原料。"%Game.depth_meters(arg)
		"air":item.hint="到 %d 米后，留出至少 75 秒氧气返航。"%Game.depth_meters(arg)
		"ballast":item.hint="重装下到 %d 米，带回至少 18 千克铜矿与岩板。"%Game.depth_meters(arg)
		"guard":
			var p:=Vector2i(Cave.vault_column(seed_id,true),size.y-24)
			_locate(item,p,stops)
			item.hint="集齐三条情报，击败本区古门守卫。"+_place(p)+"。"
			if task[0]=="hunt":item.hint=L10n.t("没有对应巢穴。集齐三条情报，击败本区古门守卫。")+_place(p)+"。"
		"visit":
			item.field="餐厅"
			item.hint=["同一晚接待星际客人并端上一道鲜货。","接待星际客人，整晚没有食客离席。",
				"今晚用当日鲜味招待至少三位客人。","同一晚卖出两种不同的当日鲜味。"][arg]


static func _rig_depth(part:String)->int:
	return {"wing":86,"wedge":60,"drum":82,"flare":105}[part]


static func entries(s:Dictionary)->Array:
	if not _available(s):return []
	var chapters:=_chapters(s.seed_id)
	var route:=_route(s)
	var items:=[]
	for i in 3:
		var id:int=chapters[i]
		var bits:int=_marks(s).get(str(id),0)
		var locked:bool=i==2 and not (_paid(s,chapters[0]) and _paid(s,chapters[1]))
		var item:={"id":str(id),"title":TITLES[id],"icon":ICONS[id],"done":bits==_full(id),
			"reward":_reward(id),"step":0,"total":STEPS[id].size(),"locked":locked,"field":"本星","hint":"","note":""}
		var first:=-1
		for j in STEPS[id].size():
			if bits&(1<<j):item.step+=1
			elif first<0:first=j
		if locked:
			item.hint="完成两段地方故事，解开"+Laws.ORBITS[id-6]+"的秘密。"
			item.note="两张明信片的背面，拼起来才是一幅完整的图。"
		elif item.done:
			item.note=ENDINGS[id]
			item.hint="回礼已送到船上。"
		else:_describe(s,item,route[i],STEPS[id][first])
		items.append(item)
	return items


static func _wild(s:Dictionary)->int:
	var life:Dictionary=s.world.get("life",{})
	if life.get("day",-1)!=s.day:return 0
	var tally:=0
	for id in life.get("taken",{}):
		var code:String=Data.row(id).get("rawId","")
		if code!="" and s.bag.get(code,0)>0:tally+=1
	return tally


static func _dinner(report:Dictionary,kind:int)->bool:
	var aliens:bool=report.get("aliens",0)>0
	match kind:
		0:return aliens and report.get("local_meals",0)>0
		1:return aliens and report.get("served",0)>=3 and report.get("served") == report.get("total")
		2:return report.get("local_meals",0)>=3
		3:return report.get("local_dishes",{}).size()>=2
	return false


static func _satisfied(s:Dictionary,ports:Array,task:Array,dinner:bool)->bool:
	var w:Dictionary=s.world
	if task[2]>=0 and w.district!=ports[task[2]]:return false
	var action:String=task[0]
	var arg:Variant=task[1]
	var proof:Dictionary=w.atlas.get("traces",{})
	# Planet-wide traces can be collected in any order. A trophy from
	# another planet, or an ingredient bought from the store, is not proof.
	if action=="law":return proof.has("law/"+str(arg))
	if action=="dish":return proof.has("dish/"+Chef.IDS[arg])
	if action=="visit":return dinner and _dinner(s.report,arg)
	if dinner:return false
	var depth:int=s.debrief.depth
	match action:
		"ruin":
			var chamber:Dictionary=w.get("sites",{}).get("progress",{}).get("R002",{})
			return chamber.get("open",false) and chamber.get("looted",false)
		"event":return w.get("expeditions",{}).has(arg)
		"hunt":return w.get("hunt_marks",{}).has(arg) or (s.get("boss_dead",false) and _absent_den(s,arg))
		"elite":return w.get("elites",{}).get(str(arg),0)>0
		"bed":return w.get("salvage",{}).has(Routes.BEDS[arg])
		"guard":return s.boss_dead
		"rig","flare":
			var part:String=arg if action=="rig" else "flare"
			return depth>=_rig_depth(part) and Relics.selected(s,Relics.slot(part))==part and s.dive.get("field_build",{}).get("cells",3)<3
		"wild":return s.kit=="light" and depth>=arg and _wild(s)>=2
		"pair":return depth>=arg and s.bag.get("cap",0)>0 and _wild(s)>=1
		"air":return depth>=arg and s.dive.get("air",0.)>=75.
		"ballast":
			var mass:=0.
			for item in ["ore","stone"]:mass+=s.bag.get(item,0)*C.ITEMS[item][1]
			return s.kit=="heavy" and depth>=arg and mass>=18.
	return false


static func collect(game,dinner:=false)->void:
	var s:Dictionary=game.s
	if not _available(s):return
	if dinner:
		if s.phase!="dinner":return
	elif s.phase!="dive" or s.debrief.get("dead",true):return
	var chapters:=_chapters(s.seed_id)
	var route:=_route(s)
	for i in 3:
		if i==2 and not (_paid(s,chapters[0]) and _paid(s,chapters[1])):return
		var id:int=chapters[i]
		var old:int=_marks(s).get(str(id),0)
		if old==_full(id):continue
		var bits:=old
		for j in STEPS[id].size():
			if bits&(1<<j):continue
			if STEPS[id][j][0]=="visit" and (bits&7)!=7:continue
			if _satisfied(s,route[i],STEPS[id][j],dinner):bits|=1<<j
		if bits==old:continue
		s.world.atlas.get_or_add("local_tales",{})[str(id)]=bits
		if bits!=_full(id):
			game.log_line(TITLES[id]+" · 新线索已收进明信片。")
			continue
		var gifts:=_goods(id)
		for item in gifts:game.give(item,gifts[item])
		game.log_line(TITLES[id]+" · "+game.cost_text(gifts))
		game.notice(TITLES[id]+" · "+(PERKS[id][2] if id<6 else "回礼已送达"))
