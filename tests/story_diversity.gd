extends "res://tests/story_campaign.gd"
## Same shopping list, survival rules, service rotation and cash reserve.
## This pilot checks optional discoveries before spending a day on supplies.
## Its only income comes from the restaurant and redeemed field reports.

func _campaign()->bool:
	if not _check(not relic_route,"Relic route uses story_campaign"):return false
	kitchen_route=true
	return await super._campaign()


func _spread_upgrades()->bool:
	# This strategy already looks for a new field task to fund each order.
	return false


func _field_contracts()->bool:
	# Use the cook's own adaptive commission policy instead of the
	# fixed sequence of the default survey.
	return false


func _reef_plan()->Array:
	return [-1,1,1,0]


func _wild_plan()->Dictionary:
	return {2:1,3:0} if wilds else {}


func _plan()->Array:
	# The cook restores the rail line instead of collecting a second deep
	# inlay. Include its actual receipt in the audit even on a short run.
	return range(8) if chapters else [6]


func _on_trial(_index:int)->bool:
	return all_trials


func _hunt(goal:int)->bool:
	if Game.s.mode=="story" and Game.s.day==1 and goal==0:
		return await _sortie(0) and await _dinner("dawn")
	return await super._hunt(goal)


func _commission_income()->int:
	var n:=0
	for offer in Game.Commissions.offers(Game.s):
		if Game.s.get("commissions",{}).get(offer.key)=="cash":n+=offer.price
	return n


func _reports(cost:Dictionary)->bool:
	for offer in Game.Commissions.offers(Game.s):
		if not offer.ready:continue
		var saving:=0
		for id in offer.items:
			var missing:=maxi(0,int(cost.get(id,0))-Game.count(id))
			saving+=mini(missing,offer.items[id])*int(Game.Catalog.ITEMS[id][4])
		# Inspect the recipe chain before spending the one-time choice.
		# A full kit can consume more than twenty modules. The harvest and
		# machine parts must come from real expeditions, even with spare cash.
		var reserve:={"crystal":11,"chip":7,"relic":2}
		var needed:=false
		for id in reserve:
			if offer.items.has(id) and Game.count(id)<maxi(reserve[id],cost.get(id,0)):
				needed=true
		var cash:bool=not needed and offer.price>=saving
		var before:int=Game.s.credits
		var stock:Dictionary=Game.s.stock.duplicate()
		if film.enabled and Game.s.get("commissions",{}).size()<2:
			var camp=film.mount(Camp)
			_press(camp,KEY_P)
			if not _check(camp.modal_id=="journey","Open field reports"):
				camp.free()
				return false
			camp.overlay._open(4)
			var row:int=camp.overlay.rows.find_custom(func(r):return r.key==offer.key)
			if not _check(row>=0,"Locate "+offer.key):
				camp.free()
				return false
			camp.overlay._choose(row)
			film.mark("bounty "+offer.key)
			await film.hold(2.6)
			_press(camp.overlay,KEY_R if cash else KEY_X)
			await film.hold(1.35)
			camp.free()
			if not _check(Game.s.get("commissions",{}).has(offer.key),"Bank "+offer.key):return false
		elif not _check(Game.Commissions.take(Game,offer.key,cash),"Accept "+offer.key):return false
		if not _check(not Game.Commissions.take(Game,offer.key,not cash),"Reject second payment"):return false
		if not _check(Game.s.credits==before+(offer.price if cash else 0),"Cash reconciles"):return false
		for id in offer.items:
			if not _check(Game.count(id)==int(stock.get(id,0))+(0 if cash else offer.items[id]),"Supply receipt "+id):return false
		print("Report ",offer.key," day ",Game.s.day," · ",offer.price if cash else offer.items)
	return true


func _destination()->int:
	for goal in [23,36,51,68,107,118]:
		if Game.s.get("discoveries",{}).has("event/"+EVENTS[goal]):continue
		if goal>=107 and Kit.level(Game.s,"bit")<6:continue
		if Kit.depth_limit(Game.s)>goal and Game.attr("rope")>=goal+1:return goal
	return 0


func _upgrade(id:String,rank:int)->bool:
	if id=="bit" and rank==7 and not Kit.requirement(Game.s,id).is_empty():
		if not await _hunt(107):return false
		if not _check(Kit.requirement(Game.s,id).is_empty(),"Ice egg escort unlocks tier seven"):return false
	return await super._upgrade(id,rank)


func _epilogue()->bool:
	if not chapters and not Game.s.world.atlas.get("chapters",{}).has("6"):
		if not await _chapter(6):return false
	return await super._epilogue()


func _provision(cost:Dictionary)->bool:
	if not _check(not cost.is_empty(),"Missing recipe"):return false
	var float_cash:int=[46,180,515][Game.s.shop.stove]
	if not await _reports(cost):return false
	while _price(cost)<0 or Game.s.credits<_price(cost)+float_cash:
		if not _check(Game.s.day<=MAX_DAYS,"Campaign budget"):return false
		var target:=_destination()
		if not _check(target>0 or _price(cost)>=0,"Missing field reward for "+str(cost)+" from "+str(Game.s.stock)):return false
		if not await _hunt(target):return false
		if not await _reports(cost):return false
	return _buy(cost)


func _jump()->bool:
	if not _check(days_mined<10 and Game.s.world.expeditions.size()>=5,"Fewer than ten supply dives and five distinct field interactions"):return false
	if not _check(Orders.pages(Game.s).has_all(["dawn","shell","ember"]),"Three different private suppers"):return false
	return await super._jump()
