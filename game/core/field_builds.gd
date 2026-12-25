extends RefCounted
## Recovered diagrams survive the voyage. Equipment is paid for separately,
## mounted once per socket, and can be swapped freely while docked.
const MAINS:=["drum","wedge","wing"]
const AUX:=["lock","shell","flare"]
const IDS:=["drum","wedge","wing","lock","shell","flare"]
const NAMES:=["潮汐鼓","碎层楔","折跃翼","磁锁","星壳","冷焰"]
const COLORS:=[Color("71edec"),Color("ffbb73"),Color("c7a0ff"),Color("99c1ff"),Color("9defac"),Color("ff9883")]
const COSTS:=[
	{"credits":100,"ore":3,"crystal":2},
	{"credits":285,"chip":2,"ore":2},
	{"credits":480,"antitoxin":1,"chip":2},
	{"credits":360,"pearls":1,"relic":1},
	{"credits":340,"pearls":2,"crystal":3},
	{"credits":660,"cinder":1,"chip":2,"yeast":1}]
const NEEDS:=[
	"迷路的灯雀 或 听潮古钟",
	"琥珀鱼龙 或 熔心铸印",
	"浮空籽 或 易碎的冰卵",
	"完成任一巢穴狩猎",
	"完成月翼传粉，带回过月白蚌",
	"完成星镜残片，或带回焰心果并击败焚脉傀儡"]
const ACTIONS:=[
	"冲退四米内的寻常敌人，打断蓄力。岩壁会挡住声浪。",
	"向前凿出三格深的扇面。钻进时沿钻尖方向展开，受破层等级限制。",
	"朝面向疾冲，可在空中使用。岩壁和绳长仍会拦住你。",
	"启动主件时，磁场锁住三米内的寻常敌人，持续 1.6 秒。",
	"启动主件时，展开一秒护壁。能抵挡受击，不能补充氧气。",
	"启动主件时，喷气回满，武器可立即再击。仍需弹药和装填。"]

const CLUE_COSTS:=[
	{"credits":30},
	{"credits":50},
	{"credits":80},
	{"credits":50},
	{"credits":60},
	{"credits":90}]

static func available(s:Dictionary)->bool:
	return s.get("world",{}).get("journey",false)


static func slot(id:String)->String:
	return "primary" if id in MAINS else "aux"


static func known(s:Dictionary,id:String)->bool:
	return available(s) and id in IDS and s.get("field_builds",{}).get("made",{}).has(id)


static func selected(s:Dictionary,key:String)->String:
	var id:String=s.get("field_builds",{}).get(key,"")
	return id if known(s,id) and slot(id)==key else ""


static func clue_cost(id:String)->Dictionary:
	var index:=IDS.find(id)
	return CLUE_COSTS[index].duplicate() if index>=0 else {}


static func clue_revealed(s:Dictionary,id:String)->bool:
	if unlocked(s,id):return true
	return available(s) and id in IDS and s.get("field_builds",{}).get("clues",{}).has(id)


static func reveal_clue(game,id:String)->bool:
	var s:Dictionary=game.s
	if s.phase!="base" or not available(s) or id not in IDS or clue_revealed(s,id):return false
	var bill:=clue_cost(id)
	if bill.is_empty() or not game.pay(bill):return false
	var rig:Dictionary=s.get_or_add("field_builds",{})
	rig.get_or_add("clues",{})[id]=true
	return game._done(NAMES[IDS.find(id)]+"  ·  线索已破译","click")


static func unlocked(s:Dictionary,id:String)->bool:
	if not available(s):return false
	if known(s,id):return true
	var done:Dictionary=s.get("discoveries",{})
	match id:
		"drum":return done.has("event/rescue") or done.has("event/tune")
		"wedge":return done.has("event/fossil") or done.has("event/forge")
		"wing":return done.has("event/jet") or done.has("event/cargo")
		"lock":return done.has("hunt/ram") or done.has("hunt/bell") or done.has("hunt/moth")
		"shell":return done.has("event/pollinate") and done.has("harvest/pearls")
		"flare":return done.has("event/lens") or (done.has("harvest/cinder") and done.has("elite/92"))
	return false


static func make(game,id:String)->bool:
	var s:Dictionary=game.s
	if s.phase!="base" or not unlocked(s,id) or known(s,id):return false
	var index:=IDS.find(id)
	if index<0 or not game.pay(COSTS[index]):return false
	var rig:Dictionary=s.get_or_add("field_builds",{})
	rig.get_or_add("made",{})[id]=true
	rig[slot(id)]=id
	game.log_line("遗物装配 · "+NAMES[index])
	return game._done(NAMES[index]+"  ·  已装配","upgrade")


static func equip(game,id:String)->bool:
	var s:Dictionary=game.s
	if s.phase!="base" or not known(s,id):return false
	var which:=slot(id)
	var live:=selected(s,which)
	s.field_builds[which]="" if live==id else id
	game.save_game()
	return true


static func valid(s:Dictionary)->bool:
	var rig:Variant=s.get("field_builds",{})
	if not rig is Dictionary:return false
	var made:Variant=rig.get("made",{})
	if not made is Dictionary:return false
	for id in made:
		if id not in IDS or not made[id] is bool or not made[id]:return false
	var clues:Variant=rig.get("clues",{})
	if not clues is Dictionary:return false
	for cid in clues:
		if cid not in IDS or not clues[cid] is bool or not clues[cid]:return false
	for key in ["primary","aux"]:
		var name:Variant=rig.get(key,"")
		if not name is String:return false
		if name!="" and (not made.has(name) or slot(name)!=key):return false
	var save:Variant=s.get("dive",{}).get("field_build",{})
	if not save is Dictionary:return false
	if save.is_empty():return true
	if not save.get("cells") is int or save.cells not in range(4):return false
	if not save.get("heading") is int or save.heading not in [-1,1]:return false
	if rig.get("primary","") not in MAINS:return false
	for field in ["cooldown","dash","shield"]:
		var val:Variant=save.get(field)
		if not (val is float or val is int) or not is_finite(val) or val<0 or val>1:return false
	if save.cooldown>.85 or save.dash>.18:return false
	if save.dash>0 and rig.primary!="wing":return false
	if save.shield>0 and rig.get("aux","")!="shell":return false
	return true
