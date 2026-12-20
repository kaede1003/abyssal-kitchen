extends "res://tests/chapter_book.gd"
const Reef=preload("res://game/world/reef.gd")
const Gun=preload("res://game/world/reef_gun.gd")


func _rules()->void:
	var ledger:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://docs/balance/m11.json"))
	var combos:={}
	for map in ledger.maps:
		var s:={"seed_id":int(map.seed),"world":{"journey":true,"atlas":{"required":false}}}
		var rows:=Reef.manifest(s)
		var dims:=Reef.Cave.dimensions(Reef.Ports.seed_for(s,8),false)
		var forms:=[]
		for row in rows:
			check(row.y<dims.y-4 and row.variant in [0,1] and Reef.Cave.docks(dims.x/2).has(row.x),"Legal depth and winch")
			forms.append(row.variant)
		check(rows[3].y-rows[2].y==14,"Coupled lower gallery")
		combos[str(forms)]=true
		print("REEF NATIVE ",JSON.stringify({"seed":s.seed_id,"forms":forms,"bed":dims.y,"city":rows[2].y,"king":rows[3].y}))
	print("REEF CONFIGURATIONS ",combos.size())
	check(combos.size()>=9,"Combinations vary across the sampled planets")


func _menu()->void:
	_rules()
	Game.settings.motion=false
	Game.new_game("story")
	Game.go("base")
	var s:Dictionary=Game.s
	check(Reef.valid(s) and Reef.loadout(s)==Reef.EMPTY,"Old save is a bare pulse")
	var camp=Ship.new()
	camp.theme=UI.make_theme()
	camp.size=UI.RECT.size
	add_child(camp)
	await _photo("base")
	_key(camp,KEY_7)
	check(camp.modal_id=="reef" and camp.overlay.rows.size()==4,"Reef on 7")
	var map=camp.overlay
	_key(map,KEY_ENTER)
	check(s.world.district==0 and camp.modal_id=="reef","No early ship travel")
	await _photo("intro")
	_key(map,KEY_Q)
	_key(map,KEY_E)
	_key(map,KEY_X)
	check(Reef.loadout(s)==Reef.EMPTY and Gun.title(map.layout)=="镜藻网","Only a preview")
	_key(map,KEY_8)
	check(camp.modal_id=="wilds","Earlier habitats remain available")
	_key(camp.overlay,KEY_7)
	map=camp.overlay
	s.repaired=2
	_key(map,KEY_3)
	_key(map,KEY_ENTER)
	check(s.world.district==0 and camp.modal_id=="reef","Closed door cannot be used")
	_key(map,KEY_1)
	_key(map,KEY_ENTER)
	check(s.phase=="base" and s.site_x==-60 and s.world.district==8 and camp.modal_id=="","Only relocates the surface winch")
	# Receipts to exercise UI and charges only. Gameplay tests earn them.
	s.world.atlas.reef={"0":{"choice":0,"day":1},"1":{"choice":1,"day":1}}
	check(Reef.valid(s) and Reef.manifest(s)[2].open and not Reef.manifest(s)[3].open,"Only the city is open")
	var target:=Vector2i(0,1)
	s.stock.crystal=2
	s.stock.chip=0
	check(not Reef.fit(Game,target) and Game.count("crystal")==2,"No partial charge")
	s.stock.chip=1
	check(not Reef.fit(Game,Vector2i(1,1)) and Game.count("chip")==1,"Parts require their own choice")
	_key(camp,KEY_7)
	map=camp.overlay
	_key(map,KEY_Q)
	_key(map,KEY_E)
	_key(map,KEY_E)
	check(map.layout==target and Reef.loadout(s)==Reef.EMPTY,"Preview pair without spending")
	await _photo("craft")
	_key(map,KEY_X)
	check(Gun.suffix(s,"pulse").contains("潮汐环") and Gun.suffix(s,"blade")=="","Only pulse indicators change")
	check(Reef.loadout(s)==target and Game.count("chip")==0 and Game.count("crystal")==0,"Craft both in one payment")
	check(Reef.fit(Game,Reef.EMPTY) and Reef.fit(Game,target) and Reef.cost(s,target).is_empty(),"Re-fit without paying again")
	s.world.atlas.reef["2"]={"choice":1,"day":1}
	camp.open_device("reef")
	await _photo("armed")
	camp.free()
	_reload()
	check(Reef.loadout(Game.s)==target and Reef.manifest(Game.s)[3].open,"Reload opens guardian and keeps loadout")
	var broken:Dictionary=Game.s.duplicate(true)
	broken.reef_arm.built=1
	check(not Reef.valid(broken),"No unbuilt circuit")
	broken=Game.s.duplicate(true)
	broken.world.atlas.reef={"3":{"choice":0,"day":1}}
	check(not Reef.valid(broken),"Boss cannot be cleared before city")
	broken=Game.s.duplicate(true)
	broken.solar.archive={"2":{"day":1,"world":Game.s.world.duplicate(true)}}
	broken.solar.archive["2"].world.atlas.reef["2"].choice=3
	check(not Reef.valid(broken),"Archived choice outside range")
	broken=Game.s.duplicate(true)
	broken.phase="dive"
	broken.dive.reef={"2":{"returning":true,"choice":0}}
	check(not Reef.valid(broken),"No replay of a delivered choice")
	# A wing is a single physical craft, not a currency that can be
	# cloned by previewing two alternate parts together.
	var fixture:Dictionary=Game.s
	fixture.day=2
	fixture.world.atlas.reef["4"]={"day":2,"choice":0}
	fixture.world.atlas.nest_cleared=31
	check(Reef.valid(fixture),"One recovered wing")
	Game.give("crystal",3)
	Game.give("chip",2)
	Game.give("carapace",2)
	var start:=Game.count("carapace")
	check(not Reef.fit(Game,Vector2i(1,0)) and Game.count("carapace")==start,"Cannot spend one wing twice")
	camp=Ship.new()
	camp.theme=UI.make_theme()
	camp.size=UI.RECT.size
	add_child(camp)
	_key(camp,KEY_7)
	map=camp.overlay
	_key(map,KEY_5)
	check(map.selected==4,"Optional roost is known")
	_key(map,KEY_Q)
	_key(map,KEY_X)
	check(map.confirming and Game.count("carapace")==start,"Preview preserves boss drops")
	await _photo("imprint")
	_key(map,KEY_ESCAPE)
	check(not map.confirming and not fixture.world.atlas.has("imprint"),"Cancel imprint")
	_key(map,KEY_X)
	_key(map,KEY_X)
	check(Reef.loadout(fixture)==Vector2i(1,1) and Game.count("carapace")==start-1,"Single core charge")
	check(not Reef.fit(Game,Vector2i(1,0)) and Reef.fit(Game,target) and Reef.valid(fixture),"Original still works, no second copy")
	camp.free()
	_reload()
	check(Game.s.world.atlas.imprint==1 and Reef.built(Game.s,0,1),"Stored wing choice")
	print("REEF JOURNAL · ",checks," checks | ",errors," failed")
