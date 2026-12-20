extends "res://tests/story_diversity.gd"
## Deterministic route search. A scenario may select another seed only
## for a counterfactual crash-map stress test. Shipping story uses 42.
## The simulation counts 60 Hz diving, recall, service at the chosen
## player-facing speed, and scene transitions separately from CPU time.
const SETS:={
	"dash":{"jet":1,"oxygen":2,"armor":3,"mask":2,"lamp":1,"rod":1,"shell":2,"pack":3,"pulse":3},
	"cargo":{"jet":2,"oxygen":2,"armor":3,"mask":2,"lamp":1,"rod":1,"shell":2,"pack":3,"pulse":3},
	"light":{"jet":1,"oxygen":2,"armor":3,"mask":1,"lamp":1,"rod":1,"shell":1,"pack":2,"pulse":3},
	"bare":{"jet":0,"oxygen":1,"armor":2,"mask":1,"lamp":0,"rod":0,"shell":1,"pack":1,"pulse":2},
	"guard":{"jet":3,"oxygen":3,"armor":4,"mask":3,"lamp":2,"rod":2,"shell":3,"pack":3,"pulse":3},
	"full":{}
}
var profile:="cargo"
var star:=42
var speed:=3
var routine:=false
var pairs:=true
var raw_service:=0.0
var service:=0.0
var shifts:=0
var sales_actions:=0
var chart_hops:=0
var purchases:=0
var has_skip:=true
# --early-jet buys at the first rescue. The dash default leaves enough
# cash for the first crossing, then buys the same paid thruster.
var early_jet:=false


func _clock_keys()->Array:
	return ["raw_service","service","shifts","sales_actions","chart_hops","purchases"]


func _campaign()->bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--set="):profile=arg.trim_prefix("--set=")
		if arg.begins_with("--pace="):speed=clampi(arg.trim_prefix("--pace=").to_int(),1,3)
		if arg.begins_with("--crash="):star=clampi(arg.trim_prefix("--crash=").to_int(),1,9999999)
		if arg=="--no-pair":pairs=false
		if arg=="--no-claims":routine=true
		if arg=="--watch":has_skip=false
		if arg=="--early-jet":early_jet=true
	if not _check(SETS.has(profile) and not film.enabled,"Headless timing profile"):return false
	Game.settings.motion=true
	return await super._campaign()


func _landing()->bool:
	if star==42:return await super._landing()
	# Alter the seed before generation, retaining the original hull,
	# starting credits, inventory, shop prices and story world type.
	Game._start_run("story",star,1,0,0,true)
	initial=Game.s.credits
	_cinematic()
	if not _check(Game.s.phase=="base" and Game.s.credits==35,"Fresh stress map"):return false
	return await _hunt(0) and (await _chapter(0) if chapters else await _hunt(0))


# Route variant: defer equipment until the dive that actually needs it.
# Shop for the doctor at 40 m before paying for a second galley expansion.
func _rescue()->bool:
	if profile!="dash":return await super._rescue()
	if not await _hunt(12):return false
	if early_jet and not await _upgrade("jet",1):return false
	for id in ["hangar","stove","rope","bit"]:
		if not await _upgrade(id,2 if id=="rope" else 1):return false
	return await _chapter(1) and await _hunt(26) and await _fix()


func _water()->bool:
	if profile!="dash":return await super._water()
	for pair in [["mask",1],["bit",2],["drill",2],["armor",2],["pack",2]]:
		if not await _upgrade(pair[0],pair[1]):return false
	if not await _crossing(0):return false
	if not early_jet and not await _upgrade("jet",1):return false
	for pair in [["seats",1],["bit",3],["rope",3],["pulse",2],["lamp",1]]:
		if not await _upgrade(pair[0],pair[1]):return false
	if not await _chapter(2) or not await _hunt(48) or not await _wet_kit():return false
	if not await _hunt(58) or not await _fix():return false
	for id in ["stove","seats","oxygen"]:
		if not await _upgrade(id,2):return false
	for id in ["armor","pack"]:
		if not await _upgrade(id,3):return false
	return true


func _upgrade(id:String,rank:int)->bool:
	var cap:int=SETS[profile].get(id,rank)
	# L8 opens the epilogue only. Do not pay for it on a credits run.
	if id=="bit" and not chapters and not all_hands and not all_trials and profile!="full":cap=7
	var target:=mini(rank,cap)
	var lv:=Kit.level(Game.s,id) if id in Kit.IDS else int(Game.s.gear.get(id,Game.s.shop.get(id,0)))
	if target<=lv:return true
	purchases+=target-lv
	return await super._upgrade(id,target)


func _buy(cost:Dictionary)->bool:
	for k in cost:
		if k!="credits" and Game.count(k)<cost[k]:purchases+=1
	return super._buy(cost)


func _drive(camp,shaft:int)->void:
	if shaft!=Game.s.site_x:
		# The same destination is selectable from the log. Camp accepts
		# consecutive keys during the fold, so do not bill one animation
		# per intermediate winch.
		chart_hops+=1
		for i in camp.stops().size():
			if Game.s.site_x==shaft:break
			_press(camp,KEY_D if shaft>Game.s.site_x else KEY_A)
		camp.view._process(camp.view.HOP)


func _start_shift(shift:Shift)->void:
	if pairs and not shift.companion().is_empty():
		shift.toggle_policy()
		shift.toggle_policy()
	var delay:=preload("res://game/food/dining_room.gd").DOCK_TIME if shift.d.shuttle.total>0 else 0.0
	_check(shift.begin(delay),"Accept the prepared menu")


func _service_tick(shift:Shift,index:int)->void:
	# The game binds X to 1/2/3x. Change once every 0.2 s after opening,
	# serve the most urgent guest five times a second. No free orders.
	if index>0 and index<speed:shift.d.speed=int(shift.d.speed)%3+1
	if shift.choose():sales_actions+=1
	for i in 12:
		if shift.d.stage!="service":break
		shift.advance(DT*shift.d.speed)
		service+=DT


func _dinner(course:="")->bool:
	var old:=service
	if not await super._dinner(course):return false
	if Game.s.mode=="story":
		shifts+=1
		raw_service=shift_time
		print("SHIFT_SECONDS ",snappedf(service-old,.001))
	return true


func _reports(cost:Dictionary)->bool:
	if routine:return true
	return await super._reports(cost)


func _destination()->int:
	if routine:return 0
	return super._destination()


func _reserve()->bool:
	return await super._reserve() if profile=="full" else true


func _research()->bool:
	return await super._research() if profile=="full" else true


func _jump()->bool:
	# Lift off at the minimum allowed fuel instead of buying extras.
	var state:=Game.s
	var ledger:={"profile":profile,"seed":star,"speed":speed,"rotating":pairs,"claims":not routine,
		"days":shifts,"dives":state.stats.dives,"supply":days_mined,"dive":depth_time,
		"service":service,"shift":raw_service,"shaft_changes":chart_hops,"bank":state.credits,
		"paid":spent,"sales":sales,"awards":_commission_income(),"upgrades_and_trades":purchases,
		"guests":state.stats.served,"equipment":state.gear.duplicate(),"protection":state.protection.duplicate(),
		"visits":state.world.atlas.hold.size(),"last":state.stats.deepest,"crew":state.get("crew",{}).size()}
	if not _check_bearings():return false
	if not _check(cores==3 and state.repaired==3 and state.boss_dead and state.clues==3,"Full story conditions"):return false
	if not _check(shifts==state.stats.dives and shifts==state.stats.nights and not Regions.needs_route(state),"Continuous run"):return false
	var extra:=0
	for job in Game.Records.db().jobs:
		if job.type=="访古" and state.book.seen.has(job.id):extra+=int(job.credit)
	if not _check(state.credits==initial+sales+extra+_commission_income()-spent,"Reconcile inventory and credits"):return false
	while state.fuel<Game.minimum_fuel():
		if not _check(Game.make_fuel(),"Brew fuel"):return false
	if not _check(Game.launch(),"Paid launch"):return false
	_cinematic()
	if not _check(Game.s.phase=="credits","Reach credits"):return false
	ledger.recall=shifts*.65
	ledger.bill=shifts*.25
	# Main.transition: fade-in + fade-out. Game.new_game -> intro ->
	# base; four transitions per shift; ending -> credits at the end.
	ledger.fades=(shifts*4+4)*.40
	ledger.cinema=0.0 if has_skip else preload("res://game/art/opening.gd").DURATION+preload("res://game/art/flight.gd").DURATION
	ledger.total=depth_time+service+ledger.recall+ledger.bill+ledger.fades+ledger.cinema
	print("CREDIT_CLOCK ",JSON.stringify(ledger))
	Game.finish_credits()
	return _check(Game.s.mode=="endless" and Game.s.phase=="space","Continue to star chart")
