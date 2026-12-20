extends "res://tests/chapter_book.gd"
const Outfit=preload("res://game/core/outfit.gd")
const Wilds=preload("res://game/world/biosphere.gd")
const Pulse=preload("res://game/world/weapon_fire.gd")


func _geology()->void:
	var ledger:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://docs/balance/m10.json"))
	var codes:={}
	for map in ledger.maps:
		var s:={"seed_id":int(map.seed),"world":{"journey":true,"atlas":{"required":false}}}
		var patterns:=[]
		for row in Wilds.manifest(s):
			check(row.variant in range(3) and row.y<map.height-5 and abs(row.x)<map.width/2-10,"Habitat depth and variation")
			patterns.append(row.variant)
		codes[str(patterns)]=true
		print("NATIVE ",JSON.stringify({"seed":s.seed_id,"forms":patterns}))
	check(codes.size()>15,"Independent local rules across the 35 planet samples")
	print("NATIVE COMBINATIONS ",codes.size())


func _shop()->void:
	var s:Dictionary=Game.s
	Game.give("credits",9000)
	for id in ["ore","crystal","chip","stone","relic"]:Game.give(id,25)
	var gates:={"jet":["event/tune","harvest/pearls","elite/92"],"mask":["elite/26","harvest/pearls","harvest/antitoxin"]}
	for id in gates:
		s.discoveries={}
		for fact in gates[id]:
			var wallet:int=s.credits
			var cargo:Dictionary=s.stock.duplicate()
			check(not Outfit.purchase(id) and wallet==s.credits and cargo==s.stock,"No cash buyout "+fact)
			s.discoveries[fact]=42
			check(Outfit.purchase(id),"Fabrication "+fact)
		check(Outfit.level(s,id)==3 and not Outfit.purchase(id),"Final grade")
	s.discoveries={}
	s.protection={"mask":1,"jet":1}
	s.world.atlas.wilds={"1":{"day":1,"choice":1}}
	check(Outfit.purchase("mask") and Outfit.purchase("jet"),"Fish migration alternate fabrication route")
	check(not Wilds.mount(Game,1),"A harvest cannot be equipped")
	var invalid:Dictionary=s.duplicate(true)
	invalid.world.atlas.symbiont=1
	check(not Wilds.valid(invalid),"A harvest cannot be equipped through a save")
	invalid=s.duplicate(true)
	invalid.solar.archive={"3":{"day":1,"world":s.world.duplicate(true)}}
	invalid.solar.archive["3"].world.atlas.wilds["1"].day=2
	check(not Wilds.valid(invalid),"No future harvest in orbit")


func _access()->void:
	Game.new_game("story")
	Game.go("base")
	var camp=Ship.new()
	camp.theme=UI.make_theme()
	camp.size=UI.RECT.size
	add_child(camp)
	await _photo("camp")
	_key(camp,KEY_F)
	_key(camp.overlay,KEY_0)
	check(camp.modal_id=="wilds","From journals")
	var log=camp.overlay
	for i in 4:
		_key(log,KEY_1+i)
		check(log.rows[log.selected].variant==0 and log.selected==i,"Story site "+str(i))
		await _photo("map"+str(i))
	_key(log,KEY_ENTER)
	check(Game.s.world.district==0 and camp.modal_id=="wilds","No teleport to a locked district")
	_key(log,KEY_1)
	_key(log,KEY_ENTER)
	check(Game.s.site_x==-60 and Game.s.phase=="base" and camp.modal_id=="","Surface movement only")
	_shop()
	Game.s.world.atlas.wilds.merge({"0":{"day":1,"choice":0},"2":{"day":1,"choice":0},"3":{"day":1,"choice":0}})
	_key(camp,KEY_8)
	log=camp.overlay
	_key(log,KEY_X)
	check(Wilds.slot(Game.s)==0,"Symbiosis")
	_key(log,KEY_4)
	_key(log,KEY_X)
	check(Wilds.slot(Game.s)==3,"Replace instead of stacking")
	await _photo("worn")
	_key(log,KEY_F)
	check(camp.modal_id=="chapters","Back to chapters")
	camp.free()
	_reload()
	check(Wilds.slot(Game.s)==3,"Permanent local socket")


func _hit(d,m:Dictionary,ranged:bool)->int:
	var before:int=m.hp
	var shot:Dictionary=d.weapon_stats("pulse" if ranged else "blade")
	Pulse.resolve(d.fauna,shot,[{"m":m,"power":12,"at":m.p,"flash":m.p}],d.actor)
	return before-int(m.hp)


func _field()->void:
	check(Game.start_dive(),"Enter cave")
	var d=Dive.new()
	d.size=UI.RECT.size
	add_child(d)
	d.set_physics_process(false)
	var mate=d.partner
	var mob:Dictionary=d.fauna.add("crab",Vector2i(-60,0))
	mob.hp=180
	var hits:=[_hit(d,mob,true),_hit(d,mob,true),_hit(d,mob,false)]
	mate.tick(d,2.1)
	hits.append(_hit(d,mob,true))
	print("PLUME ",hits)
	check(hits==[12,12,15,12],"Real volley, alternate hand, expire")
	mate.setup(1,{})
	d.jet_fuel=0.
	d.oxygen=d.air_max-50.
	d.intake="swamp"
	d.exposure="swamp"
	mate.tick(d,1.6)
	check(mate.spent==0 and d.jet_fuel==0.,"No charge from toxin")
	d.intake="water"
	d.exposure="water"
	for i in 3:
		d.jet_fuel=0.
		for k in 3:mate.tick(d,.5)
		check(d.jet_fuel==(d.JET_CAPACITY if i<2 else 0.),"Two water charges")
		var pack:Dictionary=mate.packed()
		mate.setup(1,pack)
	check(is_equal_approx(d.oxygen,d.air_max-26.),"No infinite oxygen")
	mate.setup(2,{})
	var seen:PackedByteArray=d.seen.duplicate()
	d.caches.append({"kind":"lost","x":-60,"y":21})
	mate.lamp(d)
	check(mate.destination==d.cache_pos(d.caches.back()) and d.seen==seen,"Sonar does not lift fog")
	mate.setup(0,{})
	var target:=Vector2i(-59,2)
	d.cave._grid[d.cave.half_width+target.x+target.y*d.cave.width]="crystal"
	mate.tick(d,.01)
	check(mate.destination.is_finite() and d.seen==seen,"Mineral bearing does not lift fog")
	d.free()


func _menu()->void:
	_geology()
	await _access()
	_field()
	print("BIOSPHERE · ",checks," checks | ",errors," failed")
