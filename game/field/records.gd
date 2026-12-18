extends RefCounted
## Pure queries on the commercial collection data, also used for world spawn rolls.
static var _catalog:Dictionary={}
static var _index:Dictionary={}

static func db()->Dictionary:
	if _catalog.is_empty():
		_catalog=JSON.parse_string(FileAccess.get_file_as_string("res://game/field/atlas.json"))
		for group in ["monsters","items","places","ruins","bosses","ships","skies","zones","jobs","medals"]:
			for entry in _catalog[group]:
				_index[str(entry.id)]=entry
	return _catalog

static func row(id:String)->Dictionary:
	if _catalog.is_empty():
		db()
	return _index.get(id,{})

# The price, quest rotation and DLC order can change between visits. None
# should make an identical delivery into a new commission.
static func order_key(order:Dictionary)->String:
	return JSON.stringify([order.client,order.item,int(order.qty)])

static func deliveries(s:Dictionary)->Dictionary:
	if not s.book.get("deliveries") is Dictionary:s.book.deliveries={}
	return s.book.deliveries

static func migrate_surveys(s:Dictionary)->void:
	# Previously every specimen also inked its local node. A sample in
	# the field ledger or a mineral ever collected proves a real survey.
	# Restore these even after selling the sample or losing the pack.
	var known:Dictionary=s.book.seen
	var samples:Dictionary=s.world.get("samples",{}).duplicate()
	for prior in s.get("solar",{}).get("archive",{}).values():
		samples.merge(prior.get("world",{}).get("samples",{}))
	for site in db().places:
		if samples.has(site.id) or known.has(site.oreId):
			award(s,site.id)
		elif known.erase(site.id):
			# Old unlocked notes remain readable, without granting credit.
			if not s.book.get("encounters") is Dictionary:s.book.encounters={}
			s.book.encounters[site.id]=true

static func profiles(s:Dictionary)->Dictionary:
	var scores:Dictionary={}
	var ledger:Dictionary=s.get("book",{})
	var seen:Dictionary=ledger.get("seen",{})
	var results:Dictionary={"seen":0,"recipes":0,"crafted":0,"items":0,"landmarks":0,"jobs":s.get("book",{}).get("deliveries",{}).size()}
	for key in seen:
		var item:=row(key)
		if item.is_empty():
			continue
		var prop:=""
		match str(key)[0]:
			"C":
				prop="field"
				results.seen+=1
			"P":
				if item.kind=="料理":
					prop="menu"
					results.recipes+=1
				else:
					results.crafted+=1
			"R":
				prop="ruin"
				results[item.culture]=int(results.get(item.culture,0))+1
			"T":
				results.landmarks+=1
			"Q":
				# Journal deliveries have stable IDs and are claimable once.
				# Automatic callbacks on opening a chest are not deliveries.
				if item.type!="访古":results.jobs+=1
		if item.has("group") and item.has("sell"):
			results.items+=1
		if not prop.is_empty():
			var name_key:=prop+"Z%02d"%int(item.zone)
			results[name_key]=int(results.get(name_key,0))+1
	for m in db().medals:
		var count := 0
		match m.metric:
			"ship":
				count=int(ledger.get("fleet",{}).has(m.link))
			"weather","boss":
				count=int(seen.has(m.link))
			"culture":
				count=int(results.get(m.link,0))
			"field","menu","ruin":
				count=int(results.get(m.metric+m.link,0))
			_:
				count=int(results.get(m.metric,0))
		scores[m.id]=mini(count,int(m.count))
	return scores

static func book()->Dictionary:
	return {"seen":{},"stars":{},"fleet":{"F01":true},"earned":{}}

static func field_item(id:String)->bool:
	return id.length()==4 and id[0] in ["O","D","P"] and not row(id).is_empty()

static func travel_climate(seed_id:int,biome:int)->int:
	var all:Array=[[0,1,5,7],[2,4,6],[3,4,5]][biome]
	return int(all[posmod(seed_id/3,all.size())])

static func award(s:Dictionary, id:String)->bool:
	var known:Dictionary=s.book.seen
	if known.has(id) or row(id).is_empty():return false
	known[id]=s.total_days
	return true

static func unlocks(s:Dictionary)->Array:
	var water:=0
	var plants:=0
	var reef:=false
	var seen:Dictionary=s.book.seen
	for k in seen:
		if k.begins_with("C") and row(k).get("body","")=="水生":
			water+=1
		if k.begins_with("P") and row("C"+k.substr(1)).get("body","")=="植物":
			plants+=1
		if k.begins_with("R") and int(row(k).get("zone",0)) in [5,6,9]:
			reef=true
	return [true,water>=3 and reef,seen.has("K014"),plants>=4 and seen.has("P031"),s.story_complete and s.mode=="endless"]

static func gear_of(i:int)->Dictionary:
	return db().ships[clampi(i,0,4)]

static func next_guardian(s:Dictionary)->String:
	# Visit each uncharted arena once before reusing one. The first
	# encounter on an unfamiliar planet prefers a native guardian.
	var unvisited:Array=[]
	var native:Array=[]
	var unresolved:Array=[]
	for b in db().bosses:
		if not s.book.seen.has(b.id):unresolved.append(b.id)
		if s.charted.has(b.id):continue
		unvisited.append(b.id)
		if db().zones[int(b.zone)-1].sky==s.climate:native.append(b.id)
	var result:=native if not native.is_empty() else unvisited if not unvisited.is_empty() else unresolved
	if result.is_empty():return "B%03d"%(1+posmod(int(s.seed_id),16))
	return result[posmod(int(s.seed_id)/13,result.size())]

static func hull_info(s:Dictionary, hull:int) -> void:
	var spec:=gear_of(hull)
	if s.get("loaned_hangar",false) and hull!=4:
		if int(s.shop.hangar)==1:s.shop.hangar=0
		s.loaned_hangar=false
	s.hull=hull
	s.ship_name=spec.name
	s.max_fuel=int(spec.fuel)
	s.base_seats=int(spec.seats)
	s.burn_rate=roundi((float(spec.burn)-1.0)*100.0)
	s.protected_sky=(int(spec.guard)==s.climate or s.guards.has(str(s.climate)))
	if int(spec.hangar)>0:
		if int(s.shop.hangar)==0:s.loaned_hangar=true
		s.shop.hangar=maxi(int(spec.hangar),int(s.shop.hangar))
	if int(spec.guard)>0:
		award(s,"W%03d"%(int(spec.guard)+1))
