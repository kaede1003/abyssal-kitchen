extends "res://game/world/field_group.gd"
## Two field workshops feed one shared district. Only the choices carried
## by a living diver can change this expedition. Only a landing banks them.
const Ports=preload("res://game/core/districts.gd")
const Cave=preload("res://game/world/caverns.gd")
const Scripts:=[preload("res://game/world/reef_kelp.gd"),preload("res://game/world/reef_kiln.gd"),
	preload("res://game/world/reef_city.gd"),preload("res://game/world/reef_king.gd"),preload("res://game/world/reef_nest.gd")]
const PORT:=8
const KEYS:=["kelp","kiln","city","king"]
const X:=[-60,60,80,80]
const NAMES:=["盐藻牧场","熔瓷窑港","千门沉城","负城巨螯","晶翼巢"]
const CHOICES:=[["软藻","刺种"],["釉镜","鸣腔"],["救潮灵","取王印"],["蜕壳放生","破核取材"],["收取晶翅"]]
const COLORS:=[Color("92edb4"),Color("ffb673"),Color("72dfe5"),Color("ff8c82")]
const ICONS:=["eel","cinder","relic","carapace"]
const HINTS:=[
	"E 在青藻或棘藻架网，钻开螺巢。顺潮用 L 闪停，逆潮射壳入网。",
	"钻开熔封，直射泉阀。E 扳闸或踩风箱至橙区，横钻压镜，上钻开腔，L 淬火。",
	"西藻门、东瓷门择一。补齐配重，沿亮纹寻路。西棺救潮灵，东龛取王印，回井交付。",
	"接潮灵送螯前，或按序击双钟。断螯避扫，诱导落空后攻胸甲。闪避与命中可补氧。钻青锁放生，击红核取材。"]
const SALTS:=[2006,2011,2014,2019]
const GIFTS:=[
	[{"crystal":2,"chip":1,"eel":3},{"crystal":2,"chip":1,"spice":4}],
	[{"crystal":2,"chip":1,"cap":3},{"crystal":2,"chip":1,"meat":3}],
	[{"pearls":2,"yeast":2},{"relic":2,"crystal":2}],
	[{"cinder":2,"yeast":3},{"carapace":1,"chip":2}],
	[{"crystal":2,"chip":1}]]
var gun:=preload("res://game/world/reef_gun.gd").new()
const EMPTY:=Vector2i(-1,-1)


static func loadout(s:Dictionary)->Vector2i:
	var arm:Dictionary=s.get("reef_arm",{})
	return Vector2i(arm.get("core",-1),arm.get("circuit",-1))


static func built(s:Dictionary,socket:int,pick:int)->bool:
	return pick in [0,1] and (int(s.get("reef_arm",{}).get("built",0)) & (1<<(socket*2+pick)))!=0


# A single recovered wing can replace one missed blueprint, but never
# supplies a workshop the player has not explored on the same planet.
static func reverse(s:Dictionary,socket:int,pick:int)->bool:
	if socket not in [0,1] or pick not in [0,1] or built(s,socket,pick):return false
	var atlas:Dictionary=s.world.get("atlas",{})
	var ledger:Dictionary=atlas.get("reef",{})
	return not atlas.has("imprint") and ledger.has("4") and ledger.get(str(socket),{}).get("choice",-1)==1-pick


static func available(s:Dictionary,socket:int,pick:int)->bool:
	if socket not in [0,1] or pick not in [-1,0,1]:return false
	if pick==-1 or built(s,socket,pick) or reverse(s,socket,pick):return true
	return s.world.get("atlas",{}).get("reef",{}).get(str(socket),{}).get("choice",-1)==pick


static func cost(s:Dictionary,target:Vector2i)->Dictionary:
	var bill:={}
	if target.x>=0 and not built(s,0,target.x):bill.crystal=2
	if target.y>=0 and not built(s,1,target.y):bill.chip=1
	for i in 2:
		if reverse(s,i,target[i]):bill.carapace=int(bill.get("carapace",0))+1
	return bill


static func fit(game,target:Vector2i)->bool:
	var s:Dictionary=game.s
	if s.phase!="base" or loadout(s)==target:return false
	for i in 2:
		if not available(s,i,target[i]):return false
	var bill:=cost(s,target)
	if bill.get("carapace",0)>1 or not game.pay(bill):return false
	for i in 2:
		if reverse(s,i,target[i]):s.world.atlas.imprint=2*i+target[i]
	var bits:int=s.get("reef_arm",{}).get("built",0)
	for i in 2:
		if target[i]>=0:bits|=1<<(2*i+target[i])
	s.reef_arm={"built":bits,"core":target.x,"circuit":target.y}
	return game._done("潮铳已装配" if target!=EMPTY else "潮铳已卸下","servo")


static func manifest(s:Dictionary,pending:Dictionary={})->Array:
	var w:Dictionary=s.world
	if not w.get("journey",false) or not w.has("atlas"):return []
	var ledger:Dictionary=w.atlas.get("reef",{})
	var result:=[]
	var depth:=Cave.dimensions(Ports.seed_for(s,PORT),false).y
	var levels:=[252,286,mini(324,depth-36),mini(362,depth-14)]
	var choices:={}
	for i in 4:
		var hand:Dictionary=pending.get(str(i),{})
		choices[KEYS[i]]=hand.choice if hand.get("returning",false) else ledger.get(str(i),{}).get("choice",-1)
	for i in 4:
		var choice:int=choices[KEYS[i]]
		var open:bool=i<2 or (choices.kelp>=0 or choices.kiln>=0 if i==2 else choices.city>=0)
		var row:={"index":i,"port":PORT,"id":"reef_"+str(i),"x":X[i],"y":levels[i],"title":NAMES[i],
			"choices":CHOICES[i],"icon":ICONS[i],"hint":HINTS[i],"choice":choice,"done":choice!=-1,"open":open,
			"variant":0 if w.atlas.required else posmod(hash(Vector2i(s.seed_id,SALTS[i])),2)}
		row.merge(choices)
		result.append(row)
	return result


static func nest(s:Dictionary)->Dictionary:
	var rows:=manifest(s)
	if rows.is_empty():return {}
	var row:Dictionary=rows[2].duplicate()
	row.merge({"index":4,"title":NAMES[4],"id":"reef_4","x":80,"y":228,"icon":"crystal",
		"choices":CHOICES[4],"hint":"按 E 惊巢。击退首群后向上收绳 4 米，横钻金色孵化囊。清场后回巢向上钻断晶丝，按 E 收翅。"},true)
	row.choice=s.world.atlas.get("reef",{}).get("4",{}).get("choice",-1)
	row.done=row.choice>=0
	return row


static func _ledger(w:Dictionary,day:int,arm:Dictionary)->bool:
	var ledger:Variant=w.get("atlas",{}).get("reef",{})
	if not ledger is Dictionary:return false
	var clear:Variant=w.get("atlas",{}).get("nest_cleared",0)
	if not clear is int or clear not in range(32):return false
	var mark:Variant=w.get("atlas",{}).get("imprint",-1)
	if not mark is int or mark not in [-1,0,1,2,3]:return false
	if mark>=0:
		if not ledger.has("4") or not (arm.get("built",0)&(1<<mark)):return false
		var workshop:Variant=ledger.get(str(int(mark)/2))
		if not workshop is Dictionary or workshop.get("choice",-1)!=1-mark%2:return false
	if ledger.is_empty():return clear==0
	if clear and not (ledger.has("0") or ledger.has("1")):return false
	if not w.get("journey",false):return false
	for key in ledger:
		if key not in ["0","1","2","3","4"]:return false
		var row:Variant=ledger[key]
		if not row is Dictionary or row.size()!=2:return false
		if not row.get("day") is int or row.day<1 or row.day>day:return false
		if not row.get("choice") is int or row.choice not in [0,1]:return false
	if ledger.has("4") and (clear!=31 or ledger["4"].choice!=0 or mini(ledger.get("0",{}).get("day",day+1),ledger.get("1",{}).get("day",day+1))>=ledger["4"].day):return false
	if ledger.has("2") and mini(ledger.get("0",{}).get("day",day+1),ledger.get("1",{}).get("day",day+1))>ledger["2"].day:return false
	return not ledger.has("3") or ledger.get("2",{}).get("day",day+1)<=ledger["3"].day


static func valid(s:Dictionary)->bool:
	var arm:Variant=s.get("reef_arm",{})
	if not arm is Dictionary:return false
	if not arm.is_empty():
		if arm.size()!=3 or not arm.get("built") is int or arm.built not in range(1,16):return false
		for i in 2:
			var pick:Variant=arm.get("core" if i==0 else "circuit")
			if not pick is int or (pick!=-1 and not built(s,i,pick)):return false
	if not _ledger(s.world,s.day,arm):return false
	for berth in s.get("solar",{}).get("archive",{}).values():
		if not _ledger(berth.get("world",{}),berth.get("day",0),arm):return false
	var saved:Variant=s.dive.get("reef",{})
	if not saved is Dictionary:return false
	if not Scripts[4].valid_save(s):return false
	if saved.is_empty():return true
	if s.phase!="dive" or s.world.get("district",-1)!=PORT:return false
	# Replay in dependency order. A choice presented to its own actor
	# must never stand in for a preceding, validated interaction.
	var passed:={}
	var rows:=manifest(s)
	if rows.is_empty():return false
	for i in Scripts.size():
		var key:=str(i)
		if not saved.has(key):continue
		var task:Variant=saved[key]
		if not task is Dictionary or not task.get("returning") is bool:return false
		if task.returning and (not task.get("choice") is int or task.choice not in [0,1]):return false
		if i==4 and task.returning and task.choice!=0:return false
		var row:Dictionary=nest(s) if i==4 else manifest(s,passed)[i]
		if not row.open or row.done:return false
		var part=Scripts[i].new()
		part.site=row
		part.task=task
		if not part.valid():return false
		passed[key]=task
	return passed.size()==saved.size()


func setup(d,saved:Dictionary)->void:
	parts.clear()
	if Game.s.world.get("district",-1)!=PORT:return
	var rows:=manifest(Game.s,saved)
	if rows.is_empty():return
	rows.append(nest(Game.s))
	for row in rows:
		if not row.open or (row.done and not saved.has(str(row.index))):continue
		_attach(d,row,saved.get(str(row.index),{}))


func _attach(d,row:Dictionary,task:Dictionary)->void:
	var part=Scripts[row.index].new()
	part.site=row
	part.anchor=d.center_of(Vector2i(row.x,row.y))
	part.task=task.duplicate(true)
	parts[row.index]=part
	part.setup(d)


func tick(d,dt:float)->void:
	gun.tick(d,dt)
	super.tick(d,dt)


# Both eastern anchors are twenty tiles apart. Carrying a fresh part
# there opens the doors on this dive. The same receipt also drives a
# reload between stations, and never pays out until a safe return.
func transfer(d,index:int)->void:
	if index>=3 or not parts.has(index) or not parts[index].task.get("returning",false):return
	var next:=2 if index<2 else 3
	var row:Dictionary=manifest(Game.s,packed())[next]
	if not row.open or row.done:return
	if not parts.has(next):
		_attach(d,row,{})
	elif next==2:
		parts[2].site=row
		if not parts[2].task.is_empty() and parts[2].dual():parts[2].task.weight=2


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	super.foreground(d,c,cam,t)
	gun.paint(d,c,cam,t)


func on_blade(d,direction:Vector2,travel:float)->void:
	for part in parts.values():
		if not part.task.get("returning",false) and part.has_method("on_blade"):
			part.on_blade(d,direction,travel)


func performance():
	if parts.has(3) and parts[3].cinema():return parts[3]
	return null


func meter()->Dictionary:
	if parts.has(3) and parts[3].has_method("meter"):return parts[3].meter()
	return {}


func land(game,dead:bool)->void:
	var s:Dictionary=game.s
	if s.phase!="dive" or s.world.get("district",-1)!=PORT:return
	if parts.has(4):parts[4].bank(game)
	if dead:return
	for i in Scripts.size():
		if not parts.has(i) or not parts[i].task.get("returning",false):continue
		var book:Dictionary=s.world.atlas.get_or_add("reef",{})
		if book.has(str(i)):continue
		var choice:int=parts[i].task.choice
		book[str(i)]={"day":s.day,"choice":choice}
		for item in GIFTS[i][choice]:game.give(item,GIFTS[i][choice][item])
		game.log_line(NAMES[i]+" · "+CHOICES[i][choice])
		game.notice(NAMES[i]+" · "+game.cost_text(GIFTS[i][choice]))
