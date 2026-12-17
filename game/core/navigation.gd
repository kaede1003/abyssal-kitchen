extends RefCounted
## Persistent system coordinates and flight ledger. The view only projects
## time and orbit indices into screen positions, including during a load.
const Catalog = preload("res://game/core/catalog.gd")
const Records=preload("res://game/field/records.gd")
const STARS := ["琥珀湾","白帆","织火","千灯","寒露","烟紫","晴川","流萤","棱镜","薄荷海","云栖","晚钟"]
const ORBITS := 5
const ORIGIN := 1
const GATE := 5
const AXES := [186.0,282.0,389.0,503.0,614.0]
const RADII := [29.0,45.0,35.0,54.0,40.0]
const PERIODS := [42.0,62.0,87.0,116.0,148.0]
const OFFSETS := [0.3,2.4,4.04,5.62,3.27]

static func setup(s: Dictionary, names: Callable, system_seed: int=0) -> void:
	var travel:=system_seed!=0
	var rng:=RandomNumberGenerator.new()
	var seed_id:=system_seed if travel else int(s.seed_id)
	rng.seed=seed_id*79+216
	var sector:=rng.randi_range(2,97)
	var system_name: String=STARS[rng.randi_range(0,STARS.size()-1)]+"  "+str(sector)
	s.solar={"id":seed_id,"name":system_name,"home":-1 if travel else ORIGIN,"time":0.0,"archive":{}}
	s.routes=[]
	var types: Array=[0,1,1,2,0]
	var offset: int=rng.randi_range(0,2)
	for i in range(ORBITS):
		var local:bool=not travel and i==ORIGIN
		var num:int=s.seed_id if local else rng.randi_range(10000,99999999)
		var biome:int=s.biome if local else (types[i]+offset)%3
		var title:String=s.planet if local else names.call(num,biome)
		var data:={"seed_id":num,"biome":biome,"planet":title, "seen":local, "orbit":i,
			"phase_mrad":roundi((OFFSETS[i]+rng.randf_range(-.12,.12))*1000),"ring":i==3,
			"moon":1 if i in [1,2] else (2 if i==4 else 0),
			"gift":["stone","cap","crystal"][biome], "qty":[4,4,2][biome]}
		data.climate=s.get("climate",0) if local else Records.travel_climate(num,biome)
		if local:data.warden=s.get("warden","B014")
		s.routes.append(data)

static func reset_ship(s: Dictionary) -> void:
	s.flight={"at":s.solar.home,"target":-1,"duration":0.0,"elapsed":0.0,"spent":s.prepaid,"legs":0}

static func position(s: Dictionary, index: int, dt: float=0.0) -> Vector2:
	var a:float=s.routes[index].phase_mrad*.001+TAU*(s.solar.time+dt)/PERIODS[index]
	return Vector2(cos(a),sin(a)*.448).rotated(-.095)*AXES[index]

static func busy(s: Dictionary) -> bool:
	return not s.flight.is_empty() and s.flight.target>=0

static func fare(s: Dictionary, destination: int) -> int:
	if destination==GATE:
		return 5
	if s.flight.is_empty() or destination<0 or destination>=ORBITS or destination==s.flight.at:
		return 0
	var hops:=absi(destination-int(s.flight.at))
	if s.flight.legs==0:
		return mini(5,2+hops)
	return mini(3,hops)

static func charge(s: Dictionary, destination: int) -> int:
	var base:=fare(s,destination)
	if base==0:return 0
	var extra:int=(int(s.get("burn_debt",0))+base*int(s.get("burn_rate",0)))/100
	return maxi(0,base+extra-int(s.prepaid))

static func start(s: Dictionary, index: int) -> bool:
	if s.phase!="space" or busy(s) or index<0 or index>GATE:
		return false
	if index==s.flight.at or (index==s.solar.home and s.flight.legs>0):
		return false
	var cost:=charge(s,index)
	if s.fuel<cost:
		return false
	s.burn_debt=(int(s.get("burn_debt",0))+fare(s,index)*int(s.get("burn_rate",0)))%100
	s.fuel-=cost
	s.flight.spent+=cost
	s.prepaid=0
	s.flight.elapsed=0.0
	s.flight.target=index
	if index==GATE:
		s.flight.duration=3.6
	else:
		var distance:=position(s,index).distance_to(position(s,s.flight.at))
		s.flight.duration=clampf(2.15+distance*.0025,2.3,5.2)
	return true

static func advance(s: Dictionary, dt: float, names: Callable) -> bool:
	if s.phase!="space" or dt<=0.0: return false
	s.solar.time+=dt
	if not busy(s):
		return false
	s.flight.elapsed+=dt
	if s.flight.elapsed<s.flight.duration:
		return false
	var at:int=s.flight.target
	if at==GATE:
		var next:=int((int(s.solar.id)*48271+37)%99989999+10000)
		setup(s,names,next)
		at=ORIGIN
	s.flight.at=at
	s.flight.target=-1
	s.flight.elapsed=0.0
	s.flight.legs+=1
	return true

static func can_land(s: Dictionary, index: int) -> bool:
	return s.phase=="space" and not busy(s) and index>=0 and index<ORBITS and index==s.flight.at and s.flight.legs>0

static func remember(s: Dictionary) -> void:
	if s.solar.home>=0:
		var key:=str(s.solar.home)
		s.solar.archive[key]={"world":s.world,"clues":s.clues,"boss_dead":s.boss_dead,"day":s.day,"warden":s.get("warden","B014")}

static func arrive(s: Dictionary, index: int) -> void:
	var old: Dictionary = s.solar.archive.get(str(index),{})
	s.solar.home = index
	s.solar.archive.erase(str(index))
	s.routes[index].seen=true
	s.day=int(old.get("day",0))+1
	s.opened_day=s.day
	s.world=old.get("world",{})
	s.boss_dead=old.get("boss_dead",false)
	s.warden=old.get("warden",s.routes[index].get("warden","B014"))
	s.clues=old.get("clues",0)
	s.flight={}
