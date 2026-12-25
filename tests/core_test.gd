extends Node

const UI = preload("res://game/ui/ui.gd")
var errors := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		push_error(message)
		errors+=1

func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0,0,0)
	Game.new_scenario("story",287)
	check(Game.s.phase=="intro" and Game.s.repaired==0, "Story opening")
	check("lighthouse_port" in Game.dlc.packs, "Built-in extension")
	check(not Game.dlc.install({"api":1,"id":"bad","contracts":[{"client":"x","item":"core","qty":1,"reward":99999}]}),"Reject invalid DLC")
	check(Game.dlc.install({"api":1,"id":"training","planets":[{"prefix":"青屿","biome":2}]}),"Add planet prefix")
	check(not Game.dlc.install({"api":1,"id":"training","planets":[{"prefix":"新","biome":0}]}),"Reject duplicate DLC ids")
	check(Game.carry("stone",999)==16 and Game.weight()==32.0 and Game.volume()==16,"Mass limit")
	check(Game.carry("spice")==0,"No mass overflow")
	Game.s.bag.clear()
	check(Game.carry("cap",999)==24 and Game.weight()==12.0,"Independent volume limit")
	var before: Dictionary = Game.s.stock.duplicate(true)
	check(not Game.pay({"cap":1,"core":1}) and Game.s.stock==before,"No partial payment")
	check(not Game.pay({"credits":-1}) and not Game.pay({"cap":0.5}),"No negative or fractional price")
	Game.go("base")
	check(Game.start_dive() and not Game.start_dive(),"No repeated entry")
	Game.carry("ore",3)
	Game.finish_dive(true,5)
	check(Game.s.evening and Game.count("ore")==0 and Game.s.bag.is_empty(),"No cloned loot")
	check(not Game.start_dive(),"One dive per day")
	check(Game.start_dinner(),"Can cook after death")
	Game.finish_dinner({"served":2})
	Game.finish_dinner({})
	check(Game.s.day==2 and Game.s.total_days==2,"Idempotent night")
	check(not Game.launch(),"Story departure gating")
	test_flight()
	test_saves()
	print("CORE · %d checks | %d failed" % [checks,errors])
	get_tree().quit(1 if errors else 0)

func test_flight() -> void:
	for key in Game.Catalog.ITEMS:
		Game.give(key,128)
	Game.give("credits",20000)
	for group in ["gear","shop"]:
		for id in Game.s[group]:
			var n := 0
			while Game.upgrade(id):
				n+=1
				if n>4:
					break
			check(n==(4 if group=="gear" else 2), "Upgrade all "+id)
	check(is_equal_approx(Game.attr("drill"),4.1) and Game.attr("hp")==260 and Game.attr("rope")==112,"Equipment stats")
	check(Game.offer_quest() and Game.deliver() and not Game.deliver(),"Quest cannot be redeemed twice")
	check(Game.trade("stone",false) and not Game.trade("ore",true) and not Game.trade("core",true),"Trading")
	check(not Game.make_fuel("core") and not Game.make_fuel("market"),"Do not spend first core before repairs")
	for i in range(3):
		check(Game.add_clue() and Game.repair(), "Clues and repairs %d" % i)
	check(not Game.repair() and not Game.add_clue(),"Capped progress")
	Game.s.boss_dead = true
	check(not Game.launch() and Game.make_fuel() and Game.make_fuel() and Game.launch(),"Fuel requirement")
	check(Game.s.phase=="ending" and Game.s.fuel==1,"Launch reserves minimum fare")
	Game.finish_takeoff()
	check(Game.s.phase=="credits","Credits after launch")
	Game.finish_credits()
	check(not Game.land(2) and not Game.fly_to(4),"No remote landing or fuel overdraft")
	check(not Game.return_to_surface(), "Story departure is final")
	check(Game.fly_to(0),"One click starts flight")
	var before: Vector2=Game.Nav.position(Game.s,0)
	check(not Game.advance_flight(1.0) and not Game.land(0),"Cannot land mid-course")
	check(not Game.fly_to(0) and not Game.fly_to(2),"Double click cannot charge twice")
	check(before.distance_to(Game.Nav.position(Game.s,0))>1.0, "Planets move")
	var db:=Game.Storage.new()
	db.folder="user://flight-test-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(db.folder)
	check(db.write(1,Game.s,true),"Save in flight")
	Game.s=db.load_slot(1)
	check(Game.s.flight.target==0 and Game.s.flight.elapsed==1.0 and Game.s.fuel==1,"Resume underway")
	check(Game.advance_flight(9.0) and Game.s.flight.at==0 and Game.s.fuel==1,"Reach orbit, no double charge")
	DirAccess.remove_absolute(db._path(1))
	DirAccess.remove_absolute(db.folder)
	var expected: int = Game.s.credits+Game.sale_value()
	Game.s.world.lost = [{"day":1,"x":0,"y":3}]
	check(Game.land(0) and Game.s.mode=="endless" and Game.s.visited==2,"Story continues")
	check(Game.s.credits==expected and Game.s.shop.hangar==0 and Game.s.gear.rope==5,"Sale and permanent progression")
	check(Game.s.day==1 and Game.s.world.is_empty() and Game.s.routes.size()==5,"New ground, same system")
	for i in range(24):
		Game.go("base")
		Game.give("yeast",3)
		for j in range(3):
			Game.make_fuel()
		check(Game.launch(),"Launching station %d"%i)
		Game.finish_takeoff()
		if i==0:
			check(Game.return_to_surface() and Game.launch(),"Free cancellation before departure")
			Game.finish_takeoff()
		var index:=int(Game.s.solar.home+1)%5
		if i%6==5:
			var old: int=Game.s.solar.id
			check(Game.fly_to(5) and Game.advance_flight(9.0) and Game.s.solar.id!=old,"New system through gate")
			index=Game.s.flight.at
		else:
			check(Game.fly_to(index) and Game.advance_flight(6.0),"Visit planet %d"%i)
		check(Game.land(index),"Endless landing %d"%i)
		if i==0:
			check(Game.s.world.get("lost",[]).size()==1 and Game.s.boss_dead,"Revisiting retains old mine, loot and boss")
	check(Game.s.visited==26 and Game.s.fuel<=12 and Game.s.fuel>=0,"Travel loop")
	Game.new_scenario("endless",283)
	check(Game.s.phase=="base" and Game.s.repaired==3 and Game.s.fuel==0,"Standalone endless")
	Game.s.fuel=3
	check(Game.launch(),"Minimum fuel reached")
	Game.finish_takeoff()
	check(Game.fly_to(0) and Game.s.fuel==0 and Game.advance_flight(8) and Game.land(0),"Can land on an empty tank")
	Game.go("base")
	Game.s.market = true
	Game.s.market_left = 2
	Game.s.credits = 500
	check(Game.make_fuel("market") and Game.make_fuel("market") and not Game.make_fuel("market"),"Limited market")

func test_saves() -> void:
	var db := Game.Storage.new()
	db.folder = "user://test-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(db.folder)
	Game.s.credits=80
	Game.s.dive={"x":0.375,"p":[-5,0.25]}
	check(db.write(2, Game.s),"First write")
	Game.s.credits=151
	check(db.write(2, Game.s),"Rotate")
	var saved := db.load_slot(2)
	check(saved==Game.s and not db.recovered,"Round trip")
	check(saved.gear.rope is int and saved.dive.p[1] is float,"Restore numeric types")
	var file := FileAccess.open(db._path(2),FileAccess.WRITE)
	file.store_string("power-loss")
	file.close()
	var recovered := db.load_slot(2)
	check(recovered.get("credits")==80 and db.recovered,"Corrupt primary recovery")
	check(db.write(2,Game.s) and db.load_slot(2)==Game.s,"Save after recovery")
	check(db.write(2,Game.s,true) and not FileAccess.file_exists(db._path(2)+".bak"),"Explicit replacement removes old backup")
	check(db.load_slot(1).is_empty(),"Separate slots")
	check(db.write(1,Game.s),"First temporary campaign")
	var first:=db._path(1)
	check(DirAccess.rename_absolute(first,first+".tmp")==OK,"Simulate interruption before first commit")
	check(db.load_slot(1).get("credits")==151 and db.recovered,"Read first pending campaign")
	Game.s.credits=177
	check(db.write(1,Game.s) and db._read_file(first+".bak").get("credits")==151,"Keep sole pending save during retry")
	# M1 profile migration is read-only, even if the first local write failed.
	var local:=Game.Storage.new()
	local.previous=db.folder
	local.folder=db.folder.path_join("new")
	DirAccess.make_dir_recursive_absolute(local.folder)
	var incomplete:=FileAccess.open(local._path(1)+".tmp",FileAccess.WRITE)
	incomplete.store_string("interrupted migration")
	incomplete.close()
	check(local.load_slot(1).get("credits")==177,"An incomplete import cannot hide the earlier campaign")
	Game.s.credits=208
	check(local.write(1,Game.s) and local.load_slot(1).credits==208 and db.load_slot(1).credits==177,"Independent migrated and original files")
	for f in DirAccess.get_files_at(local.folder):
		DirAccess.remove_absolute(local.folder.path_join(f))
	DirAccess.remove_absolute(local.folder)
	for f in DirAccess.get_files_at(db.folder):
		DirAccess.remove_absolute(db.folder.path_join(f))
	DirAccess.remove_absolute(db.folder)
