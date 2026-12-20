extends RefCounted
## M12. One or both upper wings fund a loadout. The lower two chambers
## share a single physical dive, one bag, one recall and one dinner.
const INPUTS:=[
	preload("res://tests/reef_kelp_inputs.gd"),
	preload("res://tests/reef_kiln_inputs.gd"),
	preload("res://tests/reef_city_inputs.gd"),
	preload("res://tests/reef_king_inputs.gd")]
const Kit=preload("res://game/core/outfit.gd")
const Ports=preload("res://game/core/districts.gd")
const Mornings=preload("res://tests/story_mornings.gd")
const FIRST:=221
const DT:=1./60.


static func snapshots(pilot):
	var slots=Mornings.new()
	slots.log_prefix="REEF "
	if not pilot.sections.folder.is_empty():slots.folder=pilot.sections.folder.path_join("reef")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--reef-slots="):slots.folder=arg.trim_prefix("--reef-slots=")
	return slots


static func voyage(pilot)->bool:
	if not pilot.reef:return true
	var picks:Array=pilot._reef_plan()
	if pilot.reef_resume:
		var slots=snapshots(pilot)
		slots.first=3
		if not pilot._check(slots.resume(pilot),"Restore the paid lower-shaft morning"):return false
		var selected:=Vector2i(picks[0],picks[1])
		if not pilot._check(Game.Reef.loadout(Game.s)==selected and Game.Reef.cost(Game.s,selected).is_empty(),"Resume with the original paid build"):return false
		return await visit(pilot,2,picks)
	var reefs:=Game.Reef.manifest(Game.s)
	if not pilot._check(reefs.size()==4 and reefs[0].open and reefs[1].open and not reefs[2].open and not reefs[3].open,"Start above the sealed city"):return false
	for i in 2:
		if picks[i]<0:continue
		if not await visit(pilot,i,picks):return false
		if not pilot._check(Game.Reef.manifest(Game.s)[2].open,"Each wing unlocks the city"):return false
	var kit:=Vector2i(picks[0],picks[1])
	var cost:=Game.Reef.cost(Game.s,kit)
	var before:Dictionary=Game.s.stock.duplicate()
	var cash:int=Game.s.credits
	if not pilot._check(not cost.is_empty() and Game.Reef.fit(Game,kit) and Game.Reef.loadout(Game.s)==kit,"Install the earned parts"):return false
	for item in cost:
		if item=="credits":continue
		if not pilot._check(int(before.get(item,0))-Game.count(item)==cost[item],"Pay for "+item+" exactly once"):return false
	if not pilot._check(cash-Game.s.credits==cost.get("credits",0) and Game.Reef.cost(Game.s,kit).is_empty(),"One research fee"):return false
	pilot.spent+=cash-Game.s.credits
	print("Reef kit · day ",Game.s.day," · fit ",picks.slice(0,2)," · paid ",cost)
	return await visit(pilot,2,picks)


static func visit(pilot,index:int,picks:Array,watch:=false,city_only:=false)->bool:
	var rows:=Game.Reef.manifest(Game.s)
	if not pilot._check(rows.size()==4 and rows[index].open and not rows[index].done,"New reef area "+str(index)):return false
	var site:Dictionary=rows[index].duplicate()
	site.picks=picks
	site.last=3 if index==2 and not city_only else index
	var port:int=site.port
	var depth:int=rows[site.last].y
	if not pilot._check(port<=Ports.unlocked(Game.s) and Game.attr("rope")>depth and Kit.depth_limit(Game.s)>depth,"Equipped for "+site.title):return false
	if not watch and not pilot.reef_resume:
		if not pilot._save():return false
		var slots=snapshots(pilot)
		if not slots.folder.is_empty():
			if not slots.folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(slots.folder)!=OK:return false
			slots.compare=pilot.sections.compare
			slots.append=pilot.sections.append
			if not pilot._check(slots.boundary(pilot,index+1),"Keep reef morning"):return false
	if port!=Game.s.world.district and not pilot._check(Game.move_district(port),"Berth in "+Ports.NAMES[port]):return false
	if not await pilot._sortie(FIRST+index,site):return false
	if watch and pilot.dive_only:return true
	if not await pilot._dinner():return false
	if port and not pilot._check(Game.move_district(0),"Return from "+site.title):return false
	return pilot._save()


static func play(pilot,d,trip:Dictionary)->bool:
	var active:=0.
	var approach:=0.
	var trace:bool="--trace" in OS.get_cmdline_user_args()
	var day:int=Game.s.day
	var recorded:Dictionary=Game.s.world.atlas.get("reef",{}).duplicate(true)
	if trip.index==3 and not pilot._check(not d.reef.parts.has(2) and recorded["2"].day<day,"A second dive cannot run the cleared city again"):return false
	for leg in range(trip.index,trip.last+1):
		if not pilot._check(d.reef.parts.has(leg),"Reachable reef "+str(leg)):return false
		var part=d.reef.parts[leg]
		var site:Dictionary=part.site.duplicate()
		site.reef=true
		site.pick=trip.picks[leg]
		if not pilot._check(site.index==leg and site.port==trip.port and site.x==trip.x,"Stay in the same shaft"):return false
		if leg==2 and not pilot._check([site.kelp,site.kiln]==trip.picks.slice(0,2) and not d.reef.parts.has(3),"Enter by the chosen wing"):return false
		if leg==3 and not pilot._check(site.city==trip.picks[2],"Carry the city decision to the guardian"):return false
		var start:float=d.elapsed
		d.jet_held=false
		if not await pilot._reach(d,site,true):return false
		var arrived:float=d.elapsed
		pilot.film.mark("reef "+str(leg+1))
		if not pilot._check(not part.task.is_empty(),"Start "+site.title+" from "+str(d.actor)):return false
		await pilot.film.hold(.65)
		for tick in (200000 if leg==3 else 9000):
			if part.task.get("returning",false) or part.task.is_empty() or d.hp<=0 or not d.card.is_empty():break
			if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:d.use_supply("med")
			if d.oxygen<24 and Game.s.consumables.air>0:d.use_supply("air")
			if trace and tick%180==0:print("Trace ",site.title," · ",tick," · ",d.actor," hp ",d.hp," jet ",d.jet_fuel," · ",part.task)
			INPUTS[leg].step(d,site)
			if pilot.film.due(DT):await pilot.film.sample()
		if not pilot._check(part.task.get("returning",false) and part.task.choice==site.pick and d.hp>0,"Finish "+site.title+" at "+str(d.actor)+" · "+str(part.task)):return false
		if not pilot._check(Game.s.day==day and Game.s.phase=="dive" and Game.s.world.atlas.get("reef",{})==recorded,"No reef credit before recall"):return false
		approach+=arrived-start
		active+=d.elapsed-arrived
		print("Reef leg ",leg," · day ",day," · approach ",snappedf(arrived-start,.001)," · active ",snappedf(d.elapsed-arrived,.001)," · hp ",roundi(d.hp)," · air ",snappedf(d.oxygen,.1))
	print("Field time ",21+trip.index," · day ",day," · approach ",snappedf(approach,.001)," · active ",snappedf(active,.001))
	return pilot._check(absf(d.elapsed-approach-active)<.001,"Account for the whole reef dive")


static func receipt(pilot,trip:Dictionary)->Dictionary:
	var book:Dictionary=Game.s.world.atlas.get("reef",{})
	var rows:=Game.Reef.manifest(Game.s)
	var total:={}
	# The common return ledger checks stock + haul + award for each key.
	# Include the previous city's items with zero to reject a repeat payout.
	if trip.index==3:
		for item in Game.Reef.GIFTS[2][trip.picks[2]]:total[item]=0
	for i in range(trip.index,trip.last+1):
		var entry:Dictionary=book.get(str(i),{})
		if not pilot._check(entry.get("day")==Game.s.day and entry.get("choice")==trip.picks[i],"Deliver "+rows[i].title):return {}
		var goods:Dictionary=Game.Reef.GIFTS[i][entry.choice]
		for item in goods:total[item]=total.get(item,0)+goods[item]
		print("Reef ",i+1," · ",rows[i].title," · day ",Game.s.day," · choice ",entry.choice," · ",goods)
	return total


static func verify(pilot)->bool:
	var book:Dictionary=Game.s.world.atlas.get("reef",{})
	if not pilot.reef:return pilot._check(book.is_empty(),"No accidental reef rewards")
	var picks:Array=pilot._reef_plan()
	if not pilot._check(book.size()==4-picks.count(-1),"Only the chosen wings"):return false
	for i in 4:
		if not pilot._check(book.get(str(i),{}).get("choice",-1)==picks[i],"Reef ending "+str(i)):return false
	return pilot._check(book["2"].day==book["3"].day and Game.Reef.loadout(Game.s)==Vector2i(picks[0],picks[1]),"One city dive and a persistent build")
