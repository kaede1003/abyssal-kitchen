extends Node
## The same proof must survive disk, a nested district and a rewind.
const Samples=preload("res://game/world/assay.gd")
const Cave=preload("res://game/world/caverns.gd")
var tests:=0
var failed:=0


func check(ok:bool,note:String)->void:
	tests+=1
	if not ok:
		failed+=1
		push_error(note)


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://sample-test-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for mode in ["story","endless"]:
		Game.new_game(mode,87654)
		Game.go("base")
		var s:=Game.s
		check(s.seed_id==(42 if mode=="story" else 87654),"Quest identity")
		check(s.world.continent.relief==87654,"Geological identity")
		check(Game.storage.write(1,s,true) and Game.read_slot(1) and Game.s.world.continent.relief==87654,"Read relief")
		var c:=Cave.new()
		c.setup(Game.cave_seed(),Game.s.biome,1,Game.s.world)
		var key:=c.relief_seed
		var checksum:=hash(c._grid)
		var cell:=Vector2i(0,2)
		c.dig(cell.x,cell.y)
		c.sync_save()
		check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Recover surveyed shaft")
		c.setup(Game.cave_seed(),Game.s.biome,1,Game.s.world)
		check(c.relief_seed==key and c.tile(0,2)=="air","Dug cell remains open")
		Game.s.repaired=2
		check(Game.move_district(1) and Game.s.world.continent.relief==87654,"Same geology on a new coast")
		c.setup(Game.cave_seed(),Game.s.biome,1,Game.s.world)
		check(c.relief_seed!=key and hash(c._grid)!=checksum,"Distinct underground district")
		check(Game.move_district(0),"Return across archive")
		c.setup(Game.cave_seed(),Game.s.biome,1,Game.s.world)
		check(c.relief_seed==key and c.tile(0,2)=="air","Dug cell after return")
	Game.new_game("story",42)
	var s:=Game.s
	var initial:=Game.Catalog.GEAR.rope[2][0].duplicate()
	check(Game.upgrade_cost("rope").stone==initial.stone+1,"Workshop fittings")
	var stock:int=Game.count("stone")
	s.world.field_samples={"1":["stone",7]}
	s.bag={"stone":1}
	check(Samples.valid(s.world),"Valid sample")
	Samples.bank(Game,true)
	check(not s.world.has("field_samples") and not s.world.atlas.has("assays") and Game.count("stone")==stock,"Clone loss")
	s.world.field_samples={"1":["stone",7]}
	s.bag={}
	Samples.bank(Game,false)
	check(s.world.atlas.assays.is_empty() and Game.count("stone")==stock,"Discarded rock")
	for n in 2:
		s.world.field_samples={"1":["stone",7]}
		s.bag={"stone":1}
		Samples.bank(Game,false)
		check(s.world.atlas.assays.size()==1 and Game.count("stone")==stock+1,"Single award")
	var price:=Game.upgrade_cost("rope")
	check(price.credits<initial.credits and price.stone==initial.stone and Game.Catalog.GEAR.rope[2][0]==initial,"Discount has no global side effect")
	s.gear.rope=3
	s.world.atlas.assays.merge({"2":["ore",12],"3":["stone",20]})
	check(Game.upgrade_cost("rope").crystal==4,"Three shallow finds are insufficient")
	s.world.atlas.assays["10"]=["crystal",87]
	check(Game.upgrade_cost("rope").crystal==3,"Deep sample")
	for bad in [{"0":["chip",40]},{"90":["ore",26]},{"7":["ore",-2]},{"2":["core",80]},{"1":[42,4]},["ore"]]:
		s.world.field_samples=bad
		check(not Samples.valid(s.world),"Reject malformed sample")
	s.world.erase("field_samples")
	s.world.continent.erase("relief")
	s.gear.rope=1
	check(Game.upgrade_cost("rope")==initial,"Legacy cost")
	for code in L10n.CODES:
		L10n._activate(code)
		for source in ["矿样","矿样 ×3  ·  52 m+","本地工艺  −8%","手钻取样  ·  带回工坊"]:
			var label:=L10n.t(source)
			check(not label.is_empty() and (code=="zh_CN" or label!=source) and not label.contains("%d"),code+" "+label)
	await Sound.shutdown()
	print("ASSAY ",tests," checks · ",failed," failed")
	get_tree().quit(int(failed!=0))
