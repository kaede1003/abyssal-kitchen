extends RefCounted
## Freight is ship inventory. Nothing in this ledger belongs to the sold
## restaurant, an orbit number or a star system's local route array.
const Forage=preload("res://game/food/forage_menu.gd")
const Catalog=preload("res://game/core/catalog.gd")
const Data=preload("res://game/field/records.gd")
# Source and destination are biome IDs. The recipient returns a local dish
# on the first crossing. Coins are paid on every confirmed delivery.
const LANES:=[
	[0,1,58,"P038"],[0,2,52,"P079"],
	[1,0,71,"P021"],[1,2,66,"P071"],
	[2,0,78,"P030"],[2,1,82,"P039"]
]
const EMPTY:={"serial":0,"active":{},"cards":{}}

static func origin(lane:int)->int:return LANES[lane][0]
static func target(lane:int)->int:return LANES[lane][1]
static func reward(lane:int)->int:return LANES[lane][2]
static func gift(lane:int)->String:return LANES[lane][3]
static func cargo(lane:int)->String:return Forage.SPECIALS[origin(lane)].item
static func port(kind:int)->String:return Catalog.BIOMES[kind]

static func valid(s:Dictionary)->bool:
	if not s.has("freight"):return true
	var book:Variant=s.freight
	if not book is Dictionary or not book.get("serial") is int or book.serial<0:return false
	if not book.get("cards") is Dictionary or not book.get("active") is Dictionary:return false
	for id in book.cards:
		if not id is String or not id.is_valid_int() or int(id) not in range(LANES.size()) or str(int(id))!=id:return false
		var card:Variant=book.cards[id]
		if not card is Dictionary or not card.get("count") is int or card.count<1:return false
		if not card.get("shipper") is String or not card.get("client") is String:return false
	var job:Dictionary=book.active
	if job.is_empty():return true
	if not job.get("lane") is int or job.lane not in range(LANES.size()):return false
	if not job.get("sealed") is bool or not job.get("id") is int or job.id<=0 or job.id!=book.serial:return false
	if not job.sealed:return true
	return job.get("seed") is int and job.get("shipper") is String and job.get("visit") is int and job.visit>0 and job.visit<=s.visited

static func active(s:Dictionary)->Dictionary:
	return s.get("freight",EMPTY).active if valid(s) else {}

static func cards(s:Dictionary)->Dictionary:
	return s.get("freight",EMPTY).cards if valid(s) else {}

static func accessible(s:Dictionary)->bool:
	if s.get("mode")!="endless" or s.get("phase")!="base" or not valid(s):return false
	return not Forage.native(s).is_empty() or not active(s).is_empty() or not cards(s).is_empty()

static func offers(s:Dictionary)->Array[int]:
	var routes:Array[int]=[]
	if not accessible(s):return routes
	var job:=active(s)
	if not job.is_empty():
		routes.append(job.lane)
	elif not Forage.native(s).is_empty():
		for i in LANES.size():
			if origin(i)==s.biome:routes.append(i)
	return routes

static func ready(s:Dictionary)->bool:
	if not accessible(s):return false
	var job:=active(s)
	return not job.is_empty() and job.sealed and s.visited>job.visit and s.seed_id!=job.seed and s.biome==target(job.lane)

static func can_pack(game)->bool:
	var s:Dictionary=game.s
	if not accessible(s):return false
	var job:=active(s)
	if job.is_empty() or job.sealed or s.biome!=origin(job.lane) or Forage.native(s).is_empty():return false
	return game.local_food_count(cargo(job.lane))>=1

static func _save(game,line:String)->bool:
	game.log_line(line)
	game.save_game()
	return true

static func accept(game,lane:int)->bool:
	var s:Dictionary=game.s
	if not active(s).is_empty() or lane not in offers(s):return false
	if not s.has("freight"):s.freight=EMPTY.duplicate(true)
	var book:Dictionary=s.freight
	book.serial+=1
	book.active={"id":book.serial,"lane":lane,"sealed":false}
	return _save(game,"接下货单，将%s送往%s。"%[game.item_name(cargo(lane)),port(target(lane))])

static func pack(game,ticket:int)->bool:
	if not can_pack(game):return false
	var s:Dictionary=game.s
	var job:=active(s)
	if job.id!=ticket:return false
	var raw:=cargo(job.lane)
	if not game.pay({raw:1}):return false
	if game.count(raw)==0:s.harvest.erase(raw)
	job.sealed=true
	job.seed=s.seed_id
	job.shipper=s.planet
	job.visit=s.visited
	return _save(game,"%s已封装，货箱随船保留。"%game.item_name(raw))

static func withdraw(game,ticket:int)->bool:
	var s:Dictionary=game.s
	if not accessible(s):return false
	var job:=active(s)
	if job.is_empty() or job.id!=ticket:return false
	s.freight.active={}
	if job.sealed:
		# Returned freight is pantry inventory. It cannot reacquire today's
		# harvest tag, even if we are still on the original landing.
		game.give(cargo(job.lane))
		return _save(game,"撤回货单，拆封货物已退回普通库存。")
	return _save(game,"已撤回未装箱的货单。")

static func deliver(game,ticket:int)->bool:
	var s:Dictionary=game.s
	if not ready(s):return false
	var job:=active(s)
	if job.id!=ticket:return false
	var lane:int=job.lane
	var key:=str(lane)
	var stamp:Dictionary=s.freight.cards
	var first:=not stamp.has(key)
	s.freight.active={}
	if first:
		stamp[key]={"shipper":job.shipper,"client":s.planet,"count":1}
		game.give(gift(lane))
	else:
		stamp[key].count+=1
	game.give("credits",reward(lane))
	game.inc("freight_orders")
	game.refresh_collection()
	var note:="%s签收，运费 %d 星币。"%[s.planet,reward(lane)]
	if first:note+="获赠%s。"%game.item_name(gift(lane))
	return _save(game,note)
