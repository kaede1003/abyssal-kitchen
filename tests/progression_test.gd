extends Node
## Economy regressions supply common ingredients, then exercise the same
## one-time loot, pricing, purchases and save transactions as play.
const Elite=preload("res://game/world/dive_elites.gd")
const Outfit=preload("res://game/core/outfit.gd")
const Camp=preload("res://game/screen/camp.gd")
const Cave=preload("res://game/world/caverns.gd")
var errors:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		push_error(label)
		errors+=1

func morning()->void:
	check(Game.start_dinner(),"Dinner")
	Game.finish_dinner({"served":3,"dishes":{"bread":3}})

func hunt(depth:int)->void:
	check(Outfit.depth_limit(Game.s)>depth and Game.attr("rope")>depth,"Reachable before upgrade")
	# This purchase fixture assumes a wall sample on each hunting trip.
	Game.s.world.atlas.get_or_add("cores",{})[str(depth/20)]=depth
	var n:=Game.count("carapace")
	Elite.reward({"elite":depth})
	check(Game.count("carapace")==n+1,"Earn a core")
	Elite.reward({"elite":depth})
	check(Game.count("carapace")==n+1,"No duplicate")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Disk round trip")
	Elite.reward({"elite":depth})
	check(Game.count("carapace")==n+1,"No duplicate on reload")

func shot(name_:String)->void:
	if not "--shots" in OS.get_cmdline_user_args():return
	for i in 14:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS").path_join(name_+".png"))

func _ready()->void:
	Game.storage.folder="user://progression-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Game.test_mode=true
	for repair_first in [true,false]:
		Game.new_game("story",123456)
		Game.go("base")
		check(Game.s.seed_id==42 and Game.gate_depth()==376,"Fixed story world")
		for id in ["stone","ore","crystal","chip","relic"]:Game.give(id,80)
		Game.give("credits",20000)
		check(not Game.repair(),"No boss materials")
		for id in ["servo","gyro","igniter","carapace","antitoxin","pearls","cinder"]:
			check(not Game.trade(id,true) and not Game.trade(id,false),"Exclusive "+id)
		check(Game.upgrade("rope") and Outfit.purchase("bit"),"First descent")
		check(not Outfit.purchase("bit"),"Core required")
		hunt(26)
		if repair_first and "--shots" in OS.get_cmdline_user_args():
			var camp:=Camp.new()
			add_child(camp)
			await shot("camp")
			camp.open_book(3)
			await shot("repair")
			camp.close_modal()
			camp.open_book(2,"antitoxin")
			await shot("cargo")
			camp.close_modal()
			camp.open_device("protection")
			await shot("outfit")
			camp.free()
		if repair_first:
			check(Game.repair() and Game.attr("oxygen")==185 and not Outfit.purchase("bit"),"Hull wins the first core")
		else:
			check(Outfit.purchase("bit") and not Game.repair() and Outfit.depth_limit(Game.s)==124,"Bit wins the first core")
		check(Game.count("carapace")==0,"Shared stock")
		morning()
		hunt(26)
		check(Game.count("servo")==int(not repair_first),"Unique mission item")
		check(Outfit.purchase("bit") if repair_first else Game.repair(),"Other path recovers")
		check(Outfit.purchase("bit") and Game.upgrade("rope"),"63m")
		hunt(58)
		check(Outfit.purchase("bit") and not Outfit.purchase("bit"),"Need amber")
		morning()
		hunt(58)
		check(Game.repair() and Game.attr("drill")>1,"Navigation calibrated")
		check(Outfit.purchase("mask") and Outfit.depth_limit(Game.s)>72,"Mask before amber")
		Game.give("antitoxin")
		check(Outfit.purchase("bit") and Game.count("antitoxin")==0,"Use amber")
		hunt(92)
		check(Outfit.purchase("bit") and Game.upgrade("rope"),"132m")
		morning()
		hunt(92)
		Game.s.get_or_add("discoveries",{})["event/cargo"]=42
		check(Outfit.purchase("bit") and Outfit.depth_limit(Game.s)>Game.gate_depth(),"Gate reachable")
		check(not Game.repair(),"Final encounter required")
		Game.s.boss_dead=true
		Game.give("core")
		Game.s.clues=3
		Game.s.fuel=12
		check(Game.repair() and not Game.can_leave() and not Game.launch(),"New campaign still needs the coastal network")
		# Preserve pre-network saves at the end of the original M4 route.
		Game.s.world.erase("atlas")
		check(Game.can_leave() and Game.launch(),"Original repaired campaign can depart")
		Game.finish_takeoff()
		Game.finish_credits()
		check(Game.fly_to(2) and Game.advance_flight(9) and Game.land(2),"New planet")
		check(not Game.s.world.continent.story and Outfit.level(Game.s,"bit")==7,"New terrain, same equipment")
		check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Archive and active planet")
	Game.new_game("story")
	Game.go("base")
	Game.give("credits",10000)
	for id in ["ore","crystal","stone","chip"]:Game.give(id,12)
	Game.s.gear.rope=2
	Game.s.protection.bit=1
	hunt(26)
	for i in 4:check(Game.upgrade("ward"),"Optional armor module rank "+str(i+1))
	check(Game.count("carapace")==0 and not Game.repair() and not Outfit.purchase("bit"),"Combat module competes with bit and hull")
	morning()
	hunt(26)
	check(Game.repair(),"Can recover after combat investment")
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("PROGRESSION · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
