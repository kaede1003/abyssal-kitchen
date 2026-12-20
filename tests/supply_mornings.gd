extends "res://tests/story_campaign.gd"
## --supply-root=/absolute/campaigns [--supply-route=kitchen] [--supply-export=/tmp/copies]
## The source contains c-{normal,kitchen,active,relic}/morning-07.bin.
## Only copies in the private test slot are spent. No goals, discoveries,
## stock, currency, gear, hero health or excavation state are injected.
const Support=preload("res://game/core/life_support.gd")
const Slots=preload("res://tests/story_mornings.gd")
const FOCUS:={"normal":2,"kitchen":1,"active":1,"relic":0}
var route:=""
var folder:=""
var output:=""
var paid:=0
var extras:=0


func _campaign()->bool:
	var only:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--supply-root="):folder=arg.trim_prefix("--supply-root=")
		if arg.begins_with("--supply-route="):only=arg.trim_prefix("--supply-route=")
		if arg.begins_with("--supply-export="):output=arg.trim_prefix("--supply-export=")
	if not _check(folder.is_absolute_path() and (only.is_empty() or only in FOCUS),"Choose verified campaign mornings"):return false
	if not output.is_empty() and not _check(output.is_absolute_path() and DirAccess.make_dir_recursive_absolute(output)==OK,"Create the optional export directory"):return false
	for tag:String in FOCUS:
		if only!="" and tag!=only:continue
		route=tag
		kitchen_route=tag in ["active","kitchen"]
		relic_route=tag=="relic"
		if not await _branch():return false
	return true


func _load_morning(n:int)->bool:
	var slot=Slots.new()
	slot.first=n
	slot.folder=folder.path_join("c-"+route)
	if not _check(slot.resume(self),"Read the original "+route+" morning "+str(n)):return false
	return _check(Support.slot(Game.s)==-1 and _ranks()==[0,0,0] and not Game.s.boss_dead,"An unchanged pre-gate campaign")


func _ranks()->Array:
	return [Support.rank(Game.s,0),Support.rank(Game.s,1),Support.rank(Game.s,2)]


func _proof(i:int,rank:int)->String:
	for key in Support.PATHS[i][rank-1]:
		if Game.s.get("discoveries",{}).has(key):return key
	return ""


func _reject(i:int)->bool:
	var previous:Dictionary=Game.s.duplicate(true)
	return _check(not Support.build(Game,i) and Game.s==previous,"Deny a missing blueprint or excess rank without spending")


func _persist()->bool:
	var book:Dictionary=Game.s.get("support",{}).duplicate()
	return _save() and _check(book==Game.s.get("support",{}) and Support.valid(Game.s),"Restore blueprints and the equipped socket")


func _make(i:int)->bool:
	var s:Dictionary=Game.s
	var lv:=Support.rank(s,i)+1
	var key:=_proof(i,lv)
	if not _check(key!="" and Support.need(s,i).is_empty(),"Earn a blueprint for "+Support.NAMES[i]):return false
	var bill:=Support.cost(s,i)
	var shortage:={}
	var before:Dictionary=s.stock.duplicate()
	var balance:int=s.credits
	var day:int=s.day
	for item in bill:
		if item=="credits":continue
		var missing:=maxi(0,bill[item]-Game.count(item))
		if missing:shortage[item]=missing
	var charge:=_price(bill)
	if not shortage.is_empty() and not _reject(i):return false
	if not _check(charge>0 and balance>=charge,"Real trade and construction are affordable"):return false
	if not _buy(bill) or not _check(Support.build(Game,i),"Build using purchased or collected materials"):return false
	spent+=int(bill.credits)
	paid+=charge
	extras+=charge-int(bill.credits)
	if not _check(s.credits==balance-charge and s.day==day and Support.rank(s,i)==lv and Support.slot(s)==i,"Pay once and mount"):return false
	for item in bill:
		if item=="credits":continue
		if not _check(Game.count(item)==before.get(item,0)+shortage.get(item,0)-bill[item],"Reconcile "+item):return false
	print("SUPPLY BUILD ",JSON.stringify({"route":route,"day":day,"id":i,"rank":lv,"evidence":key,"before":balance,
		"recipe":bill,"short":shortage,"trade":charge-int(bill.credits),"paid":charge,"after":s.credits}))
	if lv==2 and not _reject(i):return false
	return _persist()


func _loadout(primary:int)->bool:
	# The optional exported slot remains on the surface. Test the actual
	# apparatus in a separate dive without touching that saved morning.
	if not await _enter(Game.s.site_x):return false
	var gear=dive.support
	if not _check(gear.kit==primary and gear.level==2 and not Support.equip(Game,-1),"Mount the selected level on the expedition"):return false
	if not _check(gear.state.charges==(5 if primary==1 else 0),"Starting meal charges match the active build"):return false
	dive.sync_save()
	if not _check(Game.storage.write(2,Game.s,true),"Write the in-dive socket"):return false
	var snapshot:Dictionary=Game.storage.load_slot(2)
	if not _check(not snapshot.is_empty() and not Game.storage.recovered and Support.valid(snapshot) and snapshot.dive.has("support"),"Load the in-dive slot"):return false
	var restored=Support.new()
	restored.setup(snapshot,snapshot.dive.support)
	if not _check(restored.level==gear.level and restored.kit==gear.kit and restored.state.size()==gear.state.size(),"Read the installed support"):return false
	# Integral JSON numbers load as ints. Compare timers numerically.
	for id in gear.state:
		var value:Variant=restored.state[id]
		var equal:bool=is_equal_approx(value,gear.state[id]) if id in ["heat","cool"] else value==gear.state[id]
		if not _check(equal,"Restore charge state "+id):return false
	print("SUPPLY DIVE ",JSON.stringify({"route":route,"id":gear.kit,"rank":gear.level,"charges":gear.state.charges}))
	dive.free()
	return true


func _branch()->bool:
	if not _load_morning(1):return false
	for i in 3:
		if not _check(not Support.equip(Game,i),"No starting module") or not _reject(i):return false
	if not _load_morning(7):return false
	paid=0
	extras=0
	var day:int=Game.s.day
	var balance:int=Game.s.credits
	var repair:int=Game.s.repaired
	var spare:int=Game.count("carapace")
	var start_spent:=spent
	var start_sales:=sales
	var primary:int=FOCUS[route]
	print("SUPPLY OPEN ",JSON.stringify({"route":route,"day":day,"credits":balance,"stock":Game.s.stock,"known":Game.s.discoveries.keys()}))
	if not _make(primary):return false
	if kitchen_route:
		if not _check(_proof(1,2)=="","No second recipe before serving") or not _reject(1):return false
		if not await _hunt(115) or not _persist():return false
		if not _check(Game.s.day==day+1 and _proof(1,2)=="dish/ember" and not Game.s.boss_dead,"Actual firefruit hunt and private order before the gate"):return false
	if not _make(primary):return false
	var first_bill:=paid
	for i in 3:
		if i==primary:continue
		if _proof(i,1)=="":
			if not _reject(i) or not _check(not Support.equip(Game,i),"Unfound path stays unavailable"):return false
			continue
		if not _make(i):return false
		if route=="active" and i==0:
			if not _reject(i) or not await _hunt(118) or not _persist():return false
			if not _check(_proof(i,2)=="event/lens","Recover the star mirror before upgrading"):return false
		if _proof(i,2)=="":
			if not _reject(i):return false
		elif not _make(i):return false
	var levels:=_ranks()
	var expected:Dictionary={"normal":[1,0,2],"kitchen":[0,2,2],"active":[2,2,2],"relic":[2,0,2]}
	if not _check(levels==expected[route],"All earned paths match this route"):return false
	var stock:Dictionary=Game.s.stock.duplicate()
	var money:int=Game.s.credits
	for i in 3:
		if not levels[i]:continue
		if not _check(Support.equip(Game,-1) and Support.slot(Game.s)==-1,"Disconnect the previous support"):return false
		if not _check(Support.equip(Game,i) and not Support.equip(Game,i) and Support.slot(Game.s)==i,"Select one support once"):return false
		if not _persist():return false
	if Support.slot(Game.s)!=primary and not _check(Support.equip(Game,primary),"Restore the chosen build"):return false
	if not _persist():return false
	if not _check(stock==Game.s.stock and money==Game.s.credits and levels==_ranks(),"Free switching keeps both levels and stock"):return false
	if not _check(Game.s.repaired==repair and Game.count("carapace")==spare and not Game.s.boss_dead,"Keep hull resources and the live guardian"):return false
	if not _check(money==balance+(sales-start_sales)-(spent-start_spent),"Whole-route bills and service reconcile"):return false
	if output!="" and not _check(DirAccess.copy_absolute(ProjectSettings.globalize_path(Game.storage._path(Game.slot)),output.path_join(route+".sav"))==OK,"Export the funded test copy"):return false
	print("SUPPLY ROUTE ",JSON.stringify({"route":route,"start":day,"finish":Game.s.day,"initial":balance,
		"levels":levels,"slot":Support.slot(Game.s),"primary_paid":first_bill,"total_paid":paid,"trade":extras,
		"sales":sales-start_sales,"other_spending":spent-start_spent-paid,"credits":money,"cores":spare}))
	return await _loadout(primary)
