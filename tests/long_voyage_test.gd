extends "res://tests/endless_campaign.gd"
## Four working restaurants on one fresh pilot. The fifth leg repeats the
## first contact immediately after returning home, with no new local shop.
const Radio = preload("res://game/core/route_event.gd")
const PORTS := [2,3,4,Game.Nav.ORIGIN,2]
var chart: Chart
var memories := {}
var sales_paid: Array[int] = []
var trade_code := ""


func _save() -> bool:
	var passengers: Dictionary = Game.s.get("regulars",{}).duplicate(true)
	var cargo: Dictionary = Game.s.field_stock.duplicate()
	var contacts: Dictionary = Game.s.solar.get("contacts",{}).duplicate()
	var offer := Radio.pending(Game.s).duplicate()
	if not super._save():return false
	return _check(Game.s.get("regulars",{})==passengers and Game.s.field_stock==cargo
		and Game.s.solar.get("contacts",{})==contacts and Radio.pending(Game.s)==offer,
		"Restore local diners, cargo, settled and active radio tickets")


func _work(leg: int) -> bool:
	if not await _station(leg==0):return false
	# A scientific station on the first leg accepts one serving of yeast.
	# Reserve enough fuel on planet four to fly home and on without trading.
	var target := 8 if leg==3 else 3
	for i in 6:
		while Game.s.fuel<target and Game.count("yeast")>0:
			var old: int = Game.s.fuel
			if not _check(Game.make_fuel() and Game.s.fuel==old+2,"Refine surplus fuel"):return false
			earned_fuel+=2
		if Game.s.fuel>=target and (leg>0 or Game.count("yeast")>0):break
		if not await _sortie(0) or not await _run_service(""):return false
	if not _check(Game.s.fuel>=target and (leg>0 or Game.count("yeast")>0),"Prepare earned fuel and cargo"):return false
	return _check(Game.sale_value()>0 and not Game.s.world.get("tunnels",{}).is_empty()
		and not Game.s.world.get("seen","").is_empty(),"A developed local restaurant and explored shaft")


func _local() -> Dictionary:
	return {"tunnels":Game.s.world.get("tunnels",{}).duplicate(true),"seen":Game.s.world.get("seen",""),
		"clues":Game.s.clues,"day":Game.s.day,"climate":Game.s.climate,"warden":Game.s.warden}


func _mount() -> void:
	if is_instance_valid(chart):chart.free()
	chart=Chart.new()
	chart.size=Vector2(1440,810)
	add_child(chart)
	chart.set_process(false)


func _exchange() -> bool:
	var event := Radio.pending(Game.s)
	if not _check(event.get("ready",false) and chart.radio.visible,"The first station is accepting cargo"):return false
	var offer := Radio.quote(event,0)
	if not _check(offer.cost=={"yeast":1} and offer.reward=={"crystal":2},"Research vessel quote"):return false
	trade_code=event.code
	var before := Game.count("yeast")
	var crystals := Game.count("crystal")
	_press(chart,KEY_Q)
	if not _check(Game.count("yeast")==before-1 and Game.count("crystal")==crystals+2
		and Game.s.stats.get("route_trades",0)==1 and not chart.radio.visible,"Exchange a real local brew for two crystals"):return false
	print("  Trade ",trade_code," · 1 yeast for 2 crystals")
	if not _save():return false
	_mount()
	return _check(not Radio.respond(Game,trade_code,0) and not chart.radio.visible
		and Game.count("yeast")==before-1 and Game.count("crystal")==crystals+2,
		"Reloading cannot duplicate the cargo")


func _land(index: int, leg: int) -> bool:
	var route: Dictionary = Game.s.routes[index]
	var destination: int = route.seed_id
	var first := not memories.has(destination)
	var stock: Dictionary = Game.s.stock.duplicate()
	var cargo: Dictionary = Game.s.field_stock.duplicate()
	var friends: Dictionary = Game.s.regulars.duplicate(true)
	var price := Game.sale_value()
	var cash: int = Game.s.credits
	# Only the first shop installs an additional table. Price it separately
	# from the earned local days and reputation, including on both returns.
	var expected := 10*mini(12,Game.s.day-Game.s.opened_day)+maxi(0,Game.s.rep-10)
	if leg==0:expected+=floori(Game.Catalog.SHOP.seats[2][0].credits*.55)
	if not _check(price==expected,"Sale includes only this stay's investment"):return false
	if not _check(first==(leg<3) and route.seen!=first,"Keep visited planets distinct"):return false
	if not _check((price>0 if leg<4 else price==0),"Only working restaurants have resale value"):return false
	if first:stock[route.gift]+=route.qty
	_press(chart,KEY_L)
	chart.free()
	if not _check(Game.s.phase=="landing" and Game.s.seed_id==destination
		and Game.s.credits==cash+price and Game.s.landing.sale==price,"Pay the exact transfer once"):return false
	sales_paid.append(price)
	if not _save():return false
	if not _check(not Game.land(index) and Game.s.credits==cash+price and Game.s.stock==stock
		and Game.s.field_stock==cargo and Game.s.regulars==friends,"No repeat sale or duplicate welcome gift"):return false
	_cinematic()
	if not _check(Game.s.phase=="base" and Game.s.credits==cash+price and Game.sale_value()==0
		and Game.s.shop.values().count(0)==Game.s.shop.size() and not Game.local_haul() and _retained(),
		"New shop resets while the kit and ship's pantry travel"):return false
	if first:
		if not _check(Game.s.day==1 and not Game.s.world.has("tunnels"),"Fresh planet"):return false
	else:
		var previous: Dictionary = memories[destination].duplicate(true)
		previous.day+=1
		if not _check(_local()==previous and Game.s.protected_sky,"Return to remembered shafts, fog, weather and clues"):return false
	print("  Land ",Game.s.planet," · seed ",destination," · sale ",price," · fuel ",Game.s.fuel," · first ",first)
	return _save()


func _leg(leg: int) -> bool:
	var index: int = PORTS[leg]
	memories[Game.s.seed_id]=_local()
	if not _check(Game.launch(),"Depart the planet"):return false
	_cinematic()
	if not _check(Game.s.phase=="space","Open orbit chart"):return false
	_mount()
	var before: int = Game.s.fuel
	var fare := Game.Nav.charge(Game.s,index)
	var sale := Game.sale_value()
	var cash: int = Game.s.credits
	_press(chart,KEY_1+index)
	if not _check(Game.Nav.busy(Game.s) and Game.s.fuel==before-fare and fare>0,"Pay one fare"):return false
	charge_count+=fare
	chart._process(.5)
	if not _save():return false
	if not _check(not Game.land(index) and Game.s.credits==cash,"No sale in transit"):return false
	for i in 70:
		if not Game.Nav.busy(Game.s):break
		chart._process(.1)
	if not _check(Game.s.flight.at==index and Game.s.fuel==before-fare and Game.sale_value()==sale,"Resume the paid flight"):return false
	if leg==0:
		if not _exchange():return false
	elif leg==4:
		if not _check(not chart.radio.visible and Radio.pending(Game.s).is_empty()
			and Game.s.solar.contacts.get(trade_code)==0,"Repeated route has no second exchange"):return false
	return _land(index,leg)


func _voyage() -> bool:
	starting_seed=51
	mode="light"
	Game.new_game("endless",starting_seed)
	if not _check(Game.s.fuel==0 and Game.count("yeast")==0 and not Game.launch(),"No free fuel"):return false
	if not await _equip():return false
	for leg in PORTS.size():
		if leg<4 and not await _work(leg):return false
		if not _leg(leg):return false
	if not _check(memories.size()==4 and Game.s.visited==6 and Game.s.stats.route_trades==1,"Four planets, two revisits and one trade"):return false
	if not _check(Game.s.fuel==earned_fuel-charge_count and shift_rewards>0,"Fuel ledger and earned gathering premiums"):return false
	if not await _sortie(0) or not await _run_service(""):return false
	if not _check(Game.s.stats.nights==Game.s.stats.dives and Game.s.stats.nights>=5
		and not Game.s.regulars.is_empty(),"Keep playing on the revisited planet"):return false
	return _save()


func _ready() -> void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var old:=Game.storage.folder
	Game.storage.folder="user://long-voyage-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var completed:=await _voyage()
	if is_instance_valid(chart):chart.free()
	if is_instance_valid(dive):dive.free()
	_check(completed,"Finish the itinerary")
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	Game.storage.folder=old
	await Sound.shutdown()
	print("LONG VOYAGE · ",memories.size()," planets | ",Game.s.stats.get("nights",0)," nights | ",saves,
		" saves | sales ",sales_paid," | fuel ",earned_fuel," - ",charge_count," | ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))
