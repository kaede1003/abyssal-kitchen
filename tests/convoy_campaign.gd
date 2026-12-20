extends RefCounted
## A single district, shaft, oxygen supply, medkit pool, haul and dinner.
## Each leg uses the same inputs as its standalone mechanics tests. All
## timing comes from the expedition clock, separate from recording holds.
const DRIVERS:=[
	preload("res://tests/beacon_run_inputs.gd"),
	preload("res://tests/tow_run_inputs.gd"),
	preload("res://tests/intercept_run_inputs.gd")]
const EchoInputs=preload("res://tests/echo_path_inputs.gd")
const Kit=preload("res://game/core/outfit.gd")
const GOAL:=209
const DT:=1.0/60


static func enabled(pilot)->bool:
	return pilot.convoy and 6 in pilot._plan()


static func voyage(pilot)->bool:
	if not enabled(pilot):return true
	var rows:=Game.Convoy.manifest(Game.s)
	if not pilot._check(rows.size()==3 and Game.s.world.atlas.get("convoy",{}).is_empty(),"New three-stop route"):return false
	var site:Dictionary=rows.front().duplicate()
	var port:int=site.port
	var route:=int(pilot.relic_route)
	if not pilot._check(site.map==route and site.rail==route,"Use recorded observatory and rail choices"):return false
	if not pilot._check(port<=Game.Convoy.Ports.unlocked(Game.s) and Game.attr("rope")>rows.back().y and Kit.depth_limit(Game.s)>rows.back().y,"Equip for the final stop"):return false
	if not pilot._check(Game.move_district(port),"Move to "+Game.Convoy.Ports.NAMES[port]):return false
	# The commission pilot shares the supper pilot's kitchen controls but
	# travels via the observatory. The supper-only branch never comes here.
	site.picks=[1,0,1] if pilot.relic_route else ([1,1,1] if pilot.kitchen_route else [0,0,0])
	if pilot.crossroads and not pilot.kitchen_route:site.picks[2]=2
	var health:=Game.attr("hp")
	var air:=Game.attr("oxygen")
	if not await pilot._sortie(GOAL,site):return false
	var book:=Game.Convoy.logbook(Game.s)
	if not pilot._check(book.day==Game.s.day and book.paid,"Same day delivery"):return false
	if not pilot._check(Game.attr("hp")==health+Game.Convoy.bonus(Game.s,"hp") and Game.attr("oxygen")==air+Game.Convoy.bonus(Game.s,"oxygen"),"Local benefit changes the live loadout"):return false
	if not await pilot._dinner():return false
	var note:Dictionary=Game.Convoy.logbook(Game.s).get("note",{})
	if not pilot._check(not note.is_empty(),"Meet the messenger during this service"):return false
	print("Convoy letter · ",note)
	if not pilot._check(Game.move_district(0),"Return from the night train"):return false
	return pilot._save()


static func play(pilot,d,trip:Dictionary)->bool:
	var approach:=0.
	var active:=0.
	var trace:bool="--trace" in OS.get_cmdline_user_args()
	for leg in DRIVERS.size():
		if not pilot._check(d.convoy.stage==leg and d.convoy.part!=null,"Visit each stop in order"):return false
		var part=d.convoy.part
		var site:Dictionary=part.site
		if not pilot._check(site.index==leg and site.port==trip.port and site.x==trip.x,"Stay in the same shaft"):return false
		if leg>0 and not pilot._check(site.cargo==trip.picks[0],"Carry the selected load"):return false
		if leg>1 and not pilot._check(site.dock==trip.picks[1],"Keep the selected berth"):return false
		var start:float=d.elapsed
		d.jet_held=false
		if not await pilot._reach(d,site,true):return false
		var arrived:float=d.elapsed
		var detour:bool=leg==2 and trip.picks[leg]==2
		pilot.film.mark("echo path" if detour else "convoy "+str(leg+1))
		if detour and pilot.film.enabled:
			pilot.film.mark("junction")
			await pilot.film.hold(2.4)
		pilot._press(d,KEY_L if detour else KEY_E)
		if detour:
			if not pilot._check(d.convoy.detour,"Choose the echo path at the live interchange"):return false
			part=d.convoy.part
			site=part.site
		if not pilot._check(not part.task.is_empty(),"Activate "+site.title+" at "+str(d.actor)):return false
		await pilot.film.hold(.8)
		for tick in 9000:
			if d.convoy.stage!=leg or d.hp<=0 or not d.card.is_empty() or part.task.is_empty():break
			if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:d.use_supply("med")
			if d.oxygen<24 and Game.s.consumables.air>0:d.use_supply("air")
			if trace and tick%180==0:print("Trace ",site.title," · ",tick," · ",d.actor," hp ",d.hp," jet ",d.jet_fuel," · ",part.task)
			if part.task.get("returning",false):d.advance(DT)
			elif detour:EchoInputs.step(d,site)
			else:DRIVERS[leg].step(d,site,trip.picks[leg])
			if pilot.film.due(DT):await pilot.film.sample()
		if not pilot._check(d.convoy.stage==leg+1 and d.hp>0,"Finish "+site.title+" at "+str(d.actor)+" · "+str(part.task)):return false
		approach+=arrived-start
		active+=d.elapsed-arrived
		print("Convoy leg ",leg," · approach ",snappedf(arrived-start,.001)," · active ",snappedf(d.elapsed-arrived,.001)," · hp ",roundi(d.hp)," · air ",snappedf(d.oxygen,.1))
	print("Field time 9 · day ",Game.s.day," · approach ",snappedf(approach,.001)," · active ",snappedf(active,.001))
	return pilot._check(absf(d.elapsed-approach-active)<.001,"Every second accounted for")


static func receipt(pilot,site:Dictionary)->Dictionary:
	var row:Dictionary=Game.s.world.atlas.get("convoy",{})
	if not pilot._check(row.get("paid",false) and row.get("steps",[]).size()==3,"Three stops, one payment"):return {}
	if not pilot._check(row.map==site.map and row.rail==site.rail and row.steps.slice(0,2)==site.picks.slice(0,2),"Committed convoy decisions"):return {}
	if not pilot._check((row.steps[2]==2)==(site.picks[2]==2),"Bank the chosen detour or battle"):return {}
	var goods:=Game.Convoy.goods(row.steps)
	print("Convoy · day ",Game.s.day," · map ",row.map," · rail ",row.rail," · steps ",row.steps," · ",goods)
	return goods
