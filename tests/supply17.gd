extends Node
## Quote and transaction regressions. Optional read-only extraction of M16
## checkpoints for tools/balance/supply17.py. Nothing here controls a pilot.
const Payout=preload("res://game/core/commissions.gd")
const Rig=preload("res://game/core/rig.gd")
var checks:=0
var errors:=0


func check(ok:bool,reason:String)->bool:
	checks+=1
	if not ok:
		errors+=1
		push_error(reason)
	return ok


func _offers()->Dictionary:
	Game.new_game("story",42)
	Game.go("base")
	var old:Dictionary=Game.s.duplicate(true)
	old.world.atlas.erase("gulf")
	old.world.atlas.erase("crosscut")
	var legacy:=Payout.offers(old)
	var current:=Payout.offers(Game.s)
	check(legacy.size()==23 and current.size()==23,"23 reports in each version")
	var data:={}
	for i in current.size():
		var offer:Dictionary=current[i]
		var row:Array=Payout.REPORTS[i]
		check(legacy[i].items==row[5] and legacy[i].price==row[4],"Keep legacy "+offer.key)
		var sell:=0
		var value:=0
		for id in offer.items:
			var n:int=offer.items[id]
			check(n>0 and n<=Payout.SAMPLE_LIMITS.get(id,n),"Sample limit "+offer.key)
			sell+=n*Game.Catalog.ITEMS[id][3]
			value+=n*Game.Catalog.ITEMS[id][4]
		check(sell<offer.price and offer.price<value,"Cash beats liquidation for "+offer.key)
		data[offer.key]={"old":legacy[i].items,"new":offer.items,"cash":[legacy[i].price,offer.price]}
		Game.s.get_or_add("discoveries",{})[offer.key]=42
		var before:Dictionary=Game.s.stock.duplicate()
		check(Payout.take(Game,offer.key,false),"Accept "+offer.key)
		for id in offer.items:before[id]+=offer.items[id]
		check(Game.s.stock==before and not Payout.take(Game,offer.key,true),"One exact payment "+offer.key)
	check(Payout.offers(old)==legacy,"Quoting new orders never mutates old tables")
	for hunt in ["ram","bell","moth"]:
		old.world.atlas.crosscut=true
		old.world.atlas.wreckage={hunt:true}
		var n:int=["ram","bell","moth"].find(hunt)
		var wanted:={Payout.SALVAGE[n]:1}
		if n<2:wanted.carapace=1
		for order in Payout.offers(old):
			if order.key=="hunt/"+hunt:check(order.items==wanted,"Unchanged ship repair "+hunt)
	Game.new_game("story",42)
	Game.go("base")
	var stock:Dictionary=Game.s.stock.duplicate()
	for offer in current:
		var credits:int=Game.s.credits
		Game.s.get_or_add("discoveries",{})[offer.key]=42
		check(Payout.take(Game,offer.key,true) and Game.s.credits==credits+offer.price,"Exact cash "+offer.key)
		check(not Payout.take(Game,offer.key,false) and stock==Game.s.stock,"No second bundle "+offer.key)
	return data


func _guards()->Dictionary:
	Game.new_game("endless",43)
	Game.go("base")
	var old:Dictionary=Game.s.duplicate(true)
	old.world.atlas.erase("gulf")
	old.world.atlas.erase("crosscut")
	var original:=Payout.field_drop(old,"B014")
	check(original=={"chip":1,"crystal":2} and original==Payout.field_drop(old,"B014"),"Legacy drops")
	check(not old.world.atlas.has("field_guardians"),"No ledger for legacy encounters")
	var drops:=[]
	var stock:Dictionary=Game.s.stock.duplicate()
	for n in range(1,17):
		var key:="B%03d"%(17-n)
		drops.append(Payout.field_drop(Game.s,key))
		if n==5:
			check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Persist field ledger")
			check(Game.move_district(1),"Reach a different district")
		check(Payout.field_drop(Game.s,key).is_empty(),"Repeat never advances "+key)
	check(drops.count({})==8 and drops.count({"crystal":1})==3 and drops.count({"chip":1})==2,"Eight mixed drops")
	check(Game.s.stock==stock and not Game.s.boss_dead,"Only the expedition may bank a drop")
	for wrong in [{"B000":true},{"B017":true},{"B01":true},{"B001":1},{"B001":false},["B001"]]:
		var bad:Dictionary=Game.s.duplicate(true)
		bad.world.atlas.field_guardians=wrong
		check(not Game.storage._valid(bad),"Reject an invalid field ledger")
		check(not Payout.valid({"solar":{"archive":{"1":{"world":bad.world}}}}),"Reject a broken archive")
	return {"old":original,"new":drops}


func _extract(root:String,tag:String)->Array:
	var rows:=[]
	for n in range(1,6):
		var name:=root.path_join(tag+"/checkpoints/morning-%02d.bin"%n)
		var source:=FileAccess.open_compressed(name,FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
		if not check(source!=null,"Read "+name):break
		var run:Dictionary=source.get_var()
		source.close()
		var slot:=FileAccess.open(Game.storage._path(1),FileAccess.WRITE)
		slot.store_buffer(run.save)
		slot.close()
		# Loading through Game.read_slot would merge fleet unlocks between
		# independent runs. Read only the validated payload from the copy.
		var s:Dictionary=Game.storage.load_slot(1)
		if not check(not s.is_empty() and not Game.storage.recovered,"Validate original "+name):break
		s.erase("saved_at")
		var digest:=JSON.stringify(s,"",true,true).sha256_text()
		if not check(run.id==digest and run.stage==n and s.mode=="story" and not s.world.atlas.has("crosscut"),"Unchanged M16 morning %s %s vs %s"%[name,digest,run.id]):break
		rows.append({"day":s.day,"stock":s.stock,"paid":s.get("commissions",{}),"seed":s.world.continent.relief,"digest":digest})
	return rows


func _yields()->Dictionary:
	var data:={"rig":Rig.BILLS,"boost":Rig.BOOST,
		"assays":preload("res://game/world/assay.gd").REAGENT,
		"inlays":preload("res://game/core/inlays.gd").PAY,
		"chapters":preload("res://game/world/chapters.gd").GIFTS,
		"wilds":preload("res://game/world/biosphere.gd").GIFTS,
		"reef":preload("res://game/world/reef.gd").GIFTS,
		"convoy":[preload("res://game/world/convoy.gd").goods([0,0]),preload("res://game/world/convoy.gd").goods([1,0])]}
	Game.new_game("story",42)
	var before:Dictionary=Game.s.stock.duplicate()
	const Strata=preload("res://game/core/crosscut.gd")
	Game.s.world.core_bag={"2":45}
	Strata.bank(Game,true)
	check(Game.s.stock==before,"Do not credit a lost sample")
	Game.s.world.core_bag={"2":45}
	Strata.bank(Game,false)
	var once:Dictionary=Game.s.stock.duplicate()
	Game.s.world.core_bag={"2":49}
	Strata.bank(Game,false)
	check(once==Game.s.stock and once!=before,"One core per band on live return")
	data.cores=[]
	for band in range(Strata.END+1):data.cores.append(Strata.yield_for(band))
	for id in Game.Catalog.SALVAGE:check(once[id]-before[id]==data.cores[2].get(id,0),"Core receipt "+id)
	return data


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://supply17-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	var output:=""
	var legacy:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--supply-out="):output=arg.trim_prefix("--supply-out=")
		if arg.begins_with("--market="):legacy=arg.trim_prefix("--market=")
	var data:={"offers":_offers(),"guards":_guards(),"yields":_yields()}
	if legacy.is_absolute_path():
		for tag in ["base","alt"]:data[tag]=_extract(legacy,tag)
	if not errors and output.is_absolute_path():
		var f:=FileAccess.open(output.path_join("quotes.json"),FileAccess.WRITE)
		check(f!=null and f.store_string(JSON.stringify(data," ",false,true)),"Export actual quotes")
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("SUPPLY17 · ",checks," checks | ",errors," failed")
	get_tree().quit(int(errors>0))
