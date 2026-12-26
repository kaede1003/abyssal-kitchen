extends Node
## Integrated checks use the live expedition's drill, bag, bomb, winch,
## monster-facing API, daylight return and the actual disk save serializer.
const Dive=preload("res://game/world/expedition.gd")
const DT:=1.0/60
var d
var errors:=0
var checks:=0


func check(ok:bool, label:String) -> void:
	checks+=1
	if not ok:
		push_error(label)
		errors+=1


func _enter() -> void:
	d = Dive.new()
	d.size = Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)


func _start() -> void:
	Game.new_scenario("story",42)
	Game.go("base")
	check(Game.start_dive(),"First dive")
	_enter()


func _mass() -> Dictionary:
	var amount := {"water":0,"lava":0,"swamp":0}
	for i in d.cave.physics.liquid:
		amount[d.cave._grid[i]] += int(d.cave.physics.liquid[i])
	var spent:Dictionary=d.cave.physics.reaction.measures
	amount.water+=spent.tainted+spent.boiled
	amount.swamp+=spent.toxic_vapour-spent.tainted
	amount.lava+=spent.cooled
	return amount


func _reload() -> void:
	d.sync_save()
	var before := JSON.stringify(Game.s.world.strata,"",true,true)
	var position: Vector2 = d.actor
	check(Game.storage.write(1,Game.s,true),"Save mid-landslide on disk")
	d.free()
	check(Game.read_slot(1),"Read slot")
	_enter()
	check(JSON.stringify(Game.s.world.strata,"",true,true)==before,"Exact physical snapshot after disk round trip")
	check(position.distance_to(d.actor)<0.1,"Actor and tether survive reload")


func _drill() -> void:
	_start()
	var before := _mass()
	for i in 120:
		d.advance(DT,0,true,false,Vector2.DOWN)
		if d.depth>=6 and d.grounded:break
	check(d.depth==7 and Game.count("cap",true)==1 and Game.count("ore",true)==1,"Original shaft route and dedicated resources preserved")
	for i in 105:d.advance(DT,0,false,false,Vector2.ZERO,d.fauna.assist(Vector2.LEFT),true)
	for i in 36:
		d.advance(DT,1)
		if d.actor.x>=47:break
	for i in 25:d.advance(DT)
	check(d.tile_at(d.actor)==Vector2i(2,6) and d.find_tile(Vector2.RIGHT)==Vector2i(3,6),"Support is within normal reach")
	var cargo: Dictionary = Game.s.bag.duplicate()
	for i in 48:
		d.advance(DT,0,false,false,Vector2.RIGHT)
		if not d.cave.solid(3,6):break
	for i in 20:d.advance(DT)
	check(d.cave.physics.falling.size()==10,"Live drill triggers falling cup")
	check(Game.s.bag==cargo,"Loose geological material never enters cargo")
	_reload()
	for i in 110:d.advance(DT)
	check(d.cave.tile(6,9)=="dense" and d.cave.tile(6,6)=="air","Dense stone becomes a step")
	check(_mass()==before,"Water, swamp and lava conserved during live drop")
	check(d.cave.fluid_at(Vector2(130,190))=="air","Stone excludes water")
	var returns: Dictionary = Game.s.bag.duplicate()
	check(d.break_support(Vector2i(6,10)),"Creature can break the shelf")
	check(not d.break_support(Vector2i(4,14)) and not d.break_support(d.cave.gate),"Monster cannot break bedrock or seal")
	check(not d.break_support(Vector2i(0,7)),"Monster cannot harvest stone deposits")
	check(returns==Game.s.bag,"Creature excavation has no resource callback")
	for i in 12:d.advance(DT)
	d._finish(false)
	d.free()
	check(Game.start_dinner(),"Entrepreneur returns during the second drop")
	Game.finish_dinner({"served":1})
	check(Game.start_dive(),"New morning")
	_enter()
	for i in 132:d.advance(DT)
	check(d.cave.tile(6,13)=="dense" and d.cave.tile(6,9)!="dense","In-flight rock continues exactly once next day")
	check(_mass()==before,"All liquid volumes survive the next day")
	d.free()


func _loot() -> void:
	_start()
	d._excavate(Vector2i(6,6),false)
	check(Game.s.bag.is_empty() and d.caches.is_empty(),"Dense basalt produces no loot")
	d._excavate(Vector2i(3,6),false)
	check(Game.s.bag.is_empty() and d.caches.is_empty(),"Sedimentary supports produce no loot")
	d._excavate(Vector2i(0,7),false)
	check(Game.count("stone",true)==1,"Only a dedicated slab vein yields stone")
	d.free()
	_start()
	# Keep this blast in the natural starting gallery, clear of veins.
	d.use_supply("bomb")
	check(d.active_bombs.size() == 1 and Game.s.bag.is_empty(), "Bomb starts a countdown fuse instead of exploding immediately")
	var land_cell: Vector2i = d.tile_at(d.active_bombs[0].p)
	var blocks := 0
	for _i in 220:
		if d.active_bombs.is_empty():
			break
		land_cell = d.tile_at(d.active_bombs[0].p)
		if float(d.active_bombs[0].fuse) <= DT * 1.5:
			blocks = 0
			for x in range(-2, 3):
				for y in range(-2, 3):
					if absi(x) + absi(y) <= 3 and d.cave.tile(land_cell.x + x, land_cell.y + y) in d.cave.DEPOSITS:
						blocks += 1
		d.advance(DT)
	check(d.active_bombs.is_empty(), "Countdown bomb detonates cleanly when fuse expires")
	var taken := 0
	for item in Game.s.bag:
		taken += int(Game.s.bag[item])
	check(taken == blocks, "Bomb only pays the deposits in its direct footprint")
	d.free()


func _protection() -> void:
	_start()
	# The cutter opens a real shaft. Inject a landed boulder in the one
	# passage shared by the rescue cache and the loaded winch.
	for i in 95:
		d.advance(DT,0,true,false,Vector2.DOWN)
		if d.depth>=6 and d.grounded:break
	var cell:=Vector2i(0,2)
	d._store(d.center_of(cell),"stock",{"stone":1})
	d.cave.physics.install(d.cave,cell.y*d.cave.WIDTH+d.cave.HALF_WIDTH,"dense")
	d._secure_occupants()
	check(d.rope.fits(d.actor) and d.rope.length<=d.rope.max_length,"Blocked cable reroutes to a reachable patch")
	check(not d.cave.solid(d.caches[0].x,d.caches[0].y) and d.caches[0].items.stone==1,"Blocked cache remains accessible and singular")
	for i in 120:d.advance(DT,0,false,true)
	check(d.rope.length<.02,"Winch still works")
	d.free()


func _ready() -> void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var previous: String = Game.storage.folder
	var isolated := "user://physics-%s-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(isolated)
	Game.storage.folder=isolated
	_drill()
	_loot()
	_protection()
	Game.storage.folder=previous
	for file in DirAccess.get_files_at(isolated):DirAccess.remove_absolute(isolated.path_join(file))
	DirAccess.remove_absolute(isolated)
	await Sound.shutdown()
	print("TIDES DIVE · %d checks | %d failed"%[checks,errors])
	get_tree().quit(1 if errors else 0)
