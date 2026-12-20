extends RefCounted
## The four excursions share the regular campaign's district, stock, cash,
## selection and dinner controls. The driver owns inputs only.
const INPUTS:=[
	preload("res://tests/wild_root_inputs.gd"),
	preload("res://tests/wild_shoal_inputs.gd"),
	preload("res://tests/wild_drift_inputs.gd"),
	preload("res://tests/wild_crown_inputs.gd")]
const Kit=preload("res://game/core/outfit.gd")
const Ports=preload("res://game/core/districts.gd")
const Tasting=preload("res://game/food/wild_tasting.gd")
const Mornings=preload("res://tests/story_mornings.gd")
const FIRST:=211
const DT:=1./60.


static func snapshots(pilot):
	var slots=Mornings.new()
	slots.log_prefix="WILD "
	if not pilot.sections.folder.is_empty():slots.folder=pilot.sections.folder.path_join("wilds")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--wild-slots="):slots.folder=arg.trim_prefix("--wild-slots=")
	return slots


static func visit(pilot,index:int,pick:int,watch:=false)->bool:
	if pick<0:return true
	var rows:=Game.Biosphere.manifest(Game.s)
	if not pilot._check(rows.size()==4 and not rows[index].done,"New habitat "+str(index)):return false
	var site:Dictionary=rows[index].duplicate()
	site.id="wild_"+str(index)
	site.wild=true
	site.pick=pick
	var port:int=site.port
	if not pilot._check(port<=Ports.unlocked(Game.s) and Game.attr("rope")>site.y and Kit.depth_limit(Game.s)>site.y,"Equipped for "+site.title):return false
	if not watch:
		if not pilot._save():return false
		var slots=snapshots(pilot)
		if not slots.folder.is_empty():
			if not slots.folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(slots.folder)!=OK:return false
			slots.compare=pilot.sections.compare
			slots.append=pilot.sections.append
			if not pilot._check(slots.boundary(pilot,index+1),"Keep habitat morning"):return false
	if port!=Game.s.world.district and not pilot._check(Game.move_district(port),"Berth in "+Ports.NAMES[port]):return false
	if not await pilot._sortie(FIRST+index,site):return false
	if watch and pilot.dive_only:return true
	if pick==0:
		if not pilot._check(Game.Biosphere.mount(Game,index) and Game.Biosphere.slot(Game.s)==index,"Mount "+Game.Biosphere.NAMES[index]):return false
	else:pilot._tasting=index
	if not await pilot._dinner():return false
	pilot._tasting=-1
	if port and not pilot._check(Game.move_district(0),"Return from "+site.title):return false
	return pilot._save()


static func play(pilot,d,site:Dictionary)->bool:
	if not pilot._check(d.wilds.parts.has(site.index),"Live ecology in the selected district"):return false
	var part=d.wilds.parts[site.index]
	if not await pilot._reach(d,site,true):return false
	var arrived:float=d.elapsed
	pilot.film.mark("wild "+str(site.index+1))
	if part.task.is_empty():pilot._press(d,KEY_E)
	if not pilot._check(not part.task.is_empty(),"Start "+site.title+" from "+str(d.actor)):return false
	await pilot.film.hold(.8)
	var trace:bool="--trace" in OS.get_cmdline_user_args()
	for tick in 9000:
		if part.task.get("returning",false) or part.task.is_empty() or d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:d.use_supply("med")
		if d.oxygen<24 and Game.s.consumables.air>0:d.use_supply("air")
		if trace and tick%180==0:print("Trace ",site.title," · ",tick," · ",d.actor," hp ",d.hp," jet ",d.jet_fuel," · ",part.task)
		INPUTS[site.index].step(d,site)
		if pilot.film.due(DT):await pilot.film.sample()
	if not pilot._check(part.task.get("returning",false) and part.task.choice==site.pick and d.hp>0,"Finish "+site.title+" at "+str(d.actor)+" · "+str(part.task)):return false
	print("Field time ",11+site.index," · day ",Game.s.day," · approach ",snappedf(arrived,.001)," · active ",snappedf(d.elapsed-arrived,.001))
	return true


static func receipt(pilot,site:Dictionary)->Dictionary:
	var entry:Dictionary=Game.s.world.atlas.get("wilds",{}).get(str(site.index),{})
	if not pilot._check(entry.get("day")==Game.s.day and entry.get("choice")==site.pick,"Habitat recovered "+site.title):return {}
	if not pilot._check(Tasting.stock(Game.s,site.index)==site.pick,"Harvest is available only on the tasting route"):return {}
	var goods:Dictionary=Game.Biosphere.GIFTS[site.index]
	print("Wild ",site.index+1," · ",site.title," · day ",Game.s.day," · choice ",site.pick," · ",goods)
	return goods


static func verify(pilot)->bool:
	var plan:Dictionary=pilot._wild_plan()
	var book:Dictionary=Game.s.world.atlas.get("wilds",{})
	var pages:=Tasting.pages(Game.s)
	if not pilot._check(book.size()==plan.size(),"All chosen habitats and no extras"):return false
	var last:=-1
	for i in plan:
		var entry:Dictionary=book.get(str(i),{})
		if not pilot._check(entry.get("choice")==plan[i],"Habitat decision "+str(i)):return false
		if plan[i]==0:last=i
		elif not pilot._check(pages.get(str(i))==entry.day,"Tasting served at the same dinner"):return false
	return pilot._check(Game.Biosphere.slot(Game.s)==last and pages.size()==plan.values().count(1),"Only earned styles and companions")
