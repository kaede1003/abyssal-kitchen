extends RefCounted
## A local recipe album. A booking only sets aside an ingredient. Preparation
## spends it with the main course; only the guest's paid receipt opens a page.
const Catalog=preload("res://game/core/catalog.gd")
const Data=preload("res://game/field/records.gd")
const Habitat=preload("res://game/world/habitats.gd")
const IDS:=["dawn","shell","smoke","prism","ember","star"]
const TITLES:=["初露羹","月港釜饭","琥珀熏串","折光蟹排","火种宴","归星珠饭"]
const RECIPES:=["soup","rice","skewer","grill","feast","rice"]
const DEPTHS:=[20,108,164,224,286,352]
const EXTRA:=[22,32,92,62,68,112]
const GUESTS:=["moss","slug","mole","moss","mole","robot"]
const LOCALS:=["moss","mole","slug"]
const PILOTS:=["robot","lamp","jelly","pilot"]
const BEDS:=["","pearls","antitoxin","","cinder","pearls"]
const BENEFITS:=["多带 4 格物资","氧气上限提高 26 秒","耐久上限提高 16 点","额外负重 9 千克","钻速提高 15%","耐久加 10 点，氧气加 18 秒"]
const REQUESTS:=[
	"想尝一口，早晨的味道。","能把月亮放进饭里吗？","烟火气重一点。","想看看会闪的蟹壳。","炉子别熄，留点火。","出发前，再来一碗。"]
const ANSWERS:=[
	"第一场雨落在汤里了。","海上的月亮回家了。","像极了老街的夜市。","蟹壳上有一道彩虹！","火种就交给你啦。","回程的便当有着落了。"]
const ZONES:=[[1],[],[],[10,11,13],[],[15,16]]
const TASTES:=[
	["初露羹","松雾菌汤","碎星清羹"],["月港釜饭","鸣潮釜饭","半月银鳗饭"],
	["琥珀熏串","落霞熏串","枫烟蟹串"],["折光蟹排","蓝焰蟹排","晶砂炙蟹"],
	["火种宴","赤炉合宴","星火炉宴"],["归星珠饭","远航珠饭","霜月双鲜饭"]]


static func available(s:Dictionary)->bool:
	var w:Dictionary=s.get("world",{})
	return w.get("journey",false)==true and w.has("atlas")


static func album(s:Dictionary)->Dictionary:
	return s.world.atlas.get("cookbook",{}) if available(s) else {}


static func pages(s:Dictionary)->Dictionary:
	return album(s).get("pages",{})


static func evidence(s:Dictionary)->bool:
	return pages(s).has("ember")


static func story(s:Dictionary)->bool:
	return album(s).get("story",s.world.atlas.get("required",s.mode=="story"))


static func _pick(s:Dictionary,j:int,salt:int,n:int)->int:
	return posmod(hash(Vector3i(s.seed_id,j,salt)),n)


static func title(s:Dictionary,j:int)->String:
	return TITLES[j] if story(s) else TASTES[j][_pick(s,j,197,3)]


static func visitor(s:Dictionary,j:int)->String:
	if story(s):return GUESTS[j]
	var options:Array=PILOTS if j==5 else LOCALS
	return options[_pick(s,j,1029,options.size())]


static func regions(s:Dictionary,j:int)->Array:
	if story(s):return ZONES[j]
	var pick:=_pick(s,j,751,3)
	match j:
		0:return [[1,2],[1,3],[1,4]][pick]
		3:return [[8,9],[10,12],[11,13]][pick]
		5:return [[14,15],[14,16],[15,16]][pick]
	return []


static func entries(s:Dictionary)->Array:
	var result:=[]
	if not available(s):return result
	for j in IDS.size():
		var zones:=PackedStringArray()
		for zone in regions(s,j):zones.append(Habitat.NAMES[zone])
		var ask:String
		if not zones.is_empty():
			ask="、".join(zones)+"当日野味任选一份"
			if j==5:ask+="，另加一份月白蚌"
		elif j==2:ask="毒沼琥珀作熏炉材，戴面具采集"
		else:ask="当日采回"+Catalog.ITEMS[BEDS[j]][0]
		var tag:String="机库接驳 · " if j==5 else ""
		var recipe:Dictionary=Catalog.RECIPES[RECIPES[j]]
		result.append({"id":IDS[j],"title":title(s,j),"hint":tag+ask+" · "+recipe.name,
			"done":pages(s).has(IDS[j]),"depth":DEPTHS[j],"guest":visitor(s,j),"dish":RECIPES[j],
			"where":ask,"bonus":BENEFITS[j],"zones":regions(s,j)})
	return result


static func _sample_ok(s:Dictionary,j:int,id:String)->bool:
	if j not in [0,3,5]:return id==""
	if not id.begins_with("D"):return false
	var row:Dictionary=Data.row(id)
	return row.get("kind","")=="食材" and int(row.get("zone",-1)) in regions(s,j)


static func samples(s:Dictionary,j:int)->Array[String]:
	var result:Array[String]=[]
	var catch:Dictionary=s.world.get("landing_catch",{})
	if catch.get("day",-1)!=s.day:return result
	for item:String in catch.get("food",{}):
		if _sample_ok(s,j,item) and catch.food[item]>0 and s.field_stock.get(item,0)>0:
			result.append(item)
	result.sort()
	return result


static func _tag_ok(s:Dictionary,tag:Variant)->bool:
	if not tag is Dictionary:return false
	var j:=IDS.find(tag.get("id",""))
	return j>=0 and tag.get("sample") is String and _sample_ok(s,j,tag.sample)


static func valid(s:Dictionary)->bool:
	var atlas:Variant=s.world.get("atlas",{})
	if not atlas is Dictionary:return false
	if atlas.has("cookbook"):
		var book:Variant=atlas.cookbook
		if not book is Dictionary or not book.get("pages") is Dictionary:return false
		if not book.get("story") is bool or not available(s):return false
		for id in book.pages:
			var row:Variant=book.pages[id]
			if not row is Dictionary or not row.get("day") is int or row.day<1:return false
			if not _tag_ok(s,{"id":id,"sample":row.get("sample")}):return false
		if book.get("active","")!="" and not book.pages.has(book.active):return false
	var dinner:Dictionary=s.dinner
	if not dinner.get("report",{}) is Dictionary:return false
	if not preload("res://game/food/market_tips.gd").valid(s):return false
	var report:Dictionary=dinner.get("report",{})
	if report.has("course")!=report.has("course_surcharge"):return false
	if report.has("course") and not dinner.has("private_order"):return false
	if dinner.has("private_order"):
		if not available(s) or not _tag_ok(s,dinner.private_order):return false
		var id:String=dinner.private_order.id
		if not dinner.has("report") or dinner.get("special")!=RECIPES[IDS.find(id)]:return false
		if report.has("course"):
			if report.course!=id or not pages(s).has(id):return false
			if report.course_surcharge!=EXTRA[IDS.find(id)]:return false
	for group in ["queue","slots"]:
		var queue:Variant=dinner.get(group,[])
		if not queue is Array:return false
		for seat in queue:
			if not seat is Dictionary:return false
			if seat.has("chef_prepared") and (not seat.has("chef_order") or not seat.chef_prepared is bool):return false
			if not seat.has("chef_order"):continue
			if not dinner.has("private_order") or seat.chef_order!=dinner.private_order:return false
			if seat.get("kind")!=visitor(s,IDS.find(seat.chef_order.id)):return false
	return true


static func value(s:Dictionary,key:String,base:float)->float:
	match album(s).get("active",""):
		"dawn":
			if key=="volume":return base+4
		"shell":
			if key=="oxygen":return base+26
		"smoke":
			if key=="hp":return base+16
		"prism":
			if key=="weight":return base+9
		"ember":
			if key=="drill":return snappedf(base*1.15,.01)
		"star":
			if key=="hp":return base+10
			if key=="oxygen":return base+18
	return base


static func equip(game,id:String)->bool:
	var s:Dictionary=game.s
	if not available(s):return false
	if s.phase!="base" and (s.phase!="dinner" or s.dinner.get("stage") not in ["prep","report"]):return false
	if not id.is_empty() and not pages(s).has(id):return false
	var book:=album(s)
	if book.is_empty():return false
	book.active=id
	game.save_game()
	return true


static func issue(shift,j:int,sample:String)->String:
	var s:Dictionary=Game.s
	if not available(s) or j<0 or j>=IDS.size():return "暂未开放"
	if pages(s).has(IDS[j]):return "已收录"
	if j==5 and (shift.level("hangar")<1 or shift.d.weather!=0):return "需要畅通的机库"
	var dish:String=RECIPES[j]
	var recipe:Dictionary=shift.recipes[dish]
	if shift.level("stove")<int(recipe.level):return "需要 %d 级炉灶"%recipe.level
	if j in [0,3,5] and sample not in samples(s,j):return "缺当日野味"
	if j in [1,4] and Game.local_food_count(BEDS[j])<1:return "缺今日"+Game.item_name(BEDS[j])
	if not BEDS[j].is_empty() and Game.count(BEDS[j])<1:return "缺"+Game.item_name(BEDS[j])
	if shift.servings(dish)<1:return "缺"+Game.cost_text(recipe.cost,true)
	return ""


static func reserve(shift,id:String,sample:="")->bool:
	if not is_same(shift.d,Game.s.dinner) or shift.d.stage!="prep" or not available(Game.s):return false
	if id.is_empty():
		shift.d.erase("private_order")
		return true
	var j:=IDS.find(id)
	if j<0:return false
	if sample.is_empty() and j in [0,3,5]:
		var choices:=samples(Game.s,j)
		if not choices.is_empty():sample=choices[0]
	if not issue(shift,j,sample).is_empty() or not _sample_ok(Game.s,j,sample):return false
	if not shift.select(RECIPES[j]):return false
	shift.d.private_order={"id":id,"sample":sample}
	return true


static func deliver(d:Dictionary,guest:Dictionary)->int:
	if not guest.has("chef_order") or not guest.get("chef_prepared",false):return 0
	var tag:Dictionary=guest.chef_order
	var j:=IDS.find(tag.id)
	if j<0 or guest.dish!=RECIPES[j] or pages(Game.s).has(tag.id):return 0
	var atlas:Dictionary=Game.s.world.atlas
	var local_story:=story(Game.s)
	var book:Dictionary=atlas.get_or_add("cookbook",{"pages":{},"active":"","story":local_story})
	book.pages[tag.id]={"day":Game.s.day,"sample":tag.sample}
	d.report.course=tag.id
	d.report.course_surcharge=EXTRA[j]
	Game.log_line(title(Game.s,j)+" · "+ANSWERS[j])
	return EXTRA[j]


static func seat(d:Dictionary)->void:
	if not d.has("private_order"):return
	var tag:Dictionary=d.private_order
	var j:=IDS.find(tag.id)
	var wanted:=visitor(Game.s,j)
	# Swap within the appropriate passenger pool. The dock manifest is
	# rebuilt after this, with exactly the same passenger count as before.
	for i in d.queue.size():
		var g:Dictionary=d.queue[i]
		if g.kind not in (PILOTS if j==5 else LOCALS):continue
		if i==0 and d.has("invited") and wanted!=g.kind:continue
		g.kind=wanted
		g.chef_order=tag.duplicate()
		d.queue.remove_at(i)
		d.queue.push_front(g)
		return


static func valid_booking(shift)->bool:
	if not shift.d.has("private_order"):return true
	var tag:Dictionary=shift.d.private_order
	var j:=IDS.find(tag.id)
	return shift.d.special==RECIPES[j] and issue(shift,j,tag.sample).is_empty()


static func ingredient(g:Dictionary)->String:
	var j:=IDS.find(g.chef_order.id)
	return BEDS[j] if not BEDS[j].is_empty() else g.chef_order.sample


static func chargeable(g:Dictionary,cost:Dictionary)->bool:
	var tag:Dictionary=g.chef_order
	var j:=IDS.find(tag.id)
	if g.dish!=RECIPES[j] or g.ingredient!=ingredient(g):return false
	if j in [1,4] and Game.local_food_count(BEDS[j])==0:return false
	if not tag.sample.is_empty():
		if Game.local_food_count(tag.sample)==0:return false
		cost[tag.sample]=1
	return true
