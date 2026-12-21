extends Node
## A complete story using normal inputs, shifts and purchases. No injected
## resources, unlocks, coordinates, damage, stats or campaign progress.
## godot --headless res://tests/voyage_test.tscn [-- --seed=42 --seed=43 --no-bombs]

const HuntPilot = preload("res://tests/hunt_inputs.gd")
const Comic = preload("res://game/screen/comic.gd")
const Camp = preload("res://game/screen/camp.gd")
const Dive = preload("res://game/world/expedition.gd")
const Shift = preload("res://game/food/shift.gd")
const DT := 1.0/60.0
const MAX_DAYS := 12
var errors := 0
var checks := 0
var snapshots := 0
var use_bombs := true
var spent := 0
var bought := {}
var dive
var visited := []
var samples


func _ready() -> void:
	Game.test_mode = true
	Sound.set_levels(0,0,0)
	var seeds := []
	for arg in OS.get_cmdline_user_args():
		if arg=="--no-bombs":
			use_bombs = false
		elif arg.begins_with("--seed="):
			seeds.append(arg.trim_prefix("--seed=").to_int())
		elif arg.begins_with("--samples="):
			samples=Game.Storage.new()
			samples.folder=arg.trim_prefix("--samples=")
			if not samples.folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(samples.folder)!=OK:
				push_error("Expected a writable absolute sample directory")
				get_tree().quit(1)
				return
	if samples and (seeds.size()!=1 or not DirAccess.get_files_at(samples.folder).is_empty()):
		push_error("Capture one complete run in a new, empty sample directory")
		get_tree().quit(1)
		return
	if seeds.is_empty():
		seeds = [42,43,44]
	# Test mode disables autosaves. Explicitly exercise the same on-disk
	# serializer and slot loader, isolated from all player save files.
	var folder := "user://voyage-test-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var original_folder := Game.storage.folder
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("Cannot create private save folder")
		get_tree().quit(1)
		return
	Game.storage.folder = folder
	for planet_seed in seeds:
		_story(planet_seed)
		if is_instance_valid(dive):
			dive.free()
	if samples:
		for number in range(1,4):
			_check(not samples.load_slot(number).is_empty(),"Sample %d can be loaded"%number)
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	Game.storage.folder = original_folder
	print("VOYAGE · %d campaigns | %d checks | %d failed" % [seeds.size(),checks,errors])
	await Sound.shutdown()
	get_tree().quit(1 if errors else 0)


func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		errors += 1
		push_error("Voyage seed %d, day %d, %s: %s" % [Game.s.seed_id, Game.s.day, Game.s.phase, message])
	return ok


func _sample(which:int) -> void:
	if not samples or samples.exists(which):
		return
	_check(samples.write(which,Game.s),"Export checkpoint %d" % which)
	print("  Checkpoint ",which," · ",Game.s.phase," · day ",Game.s.day," · ",Game.s.planet)


func _snapshot() -> bool:
	var before := Game.s.duplicate(true)
	if not _check(Game.storage.write(Game.slot,Game.s,snapshots==0), "Save " + Game.s.phase):
		return false
	if not _check(Game.read_slot(Game.slot) and not Game.storage.recovered,"Read current slot"):
		return false
	snapshots += 1
	for field in ["phase","stock","bag","gear","shop","credits","day","clues","fuel","repaired","stats","boss_dead"]:
		if not _check(Game.s[field]==before[field],"Round-trip " + field):
			return false
	return true


func _press(screen, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	screen._unhandled_input(event)


func _flight() -> void:
	var scene := Comic.new()
	scene.size = Vector2(1440,810)
	add_child(scene)
	if Game.s.phase=="intro":
		_press(scene,KEY_ENTER) # Turn the opening comic page.
	_press(scene,KEY_ENTER) # Use the normal landing/takeoff skip action.
	scene.free()


func _enter() -> void:
	dive = Dive.new()
	dive.size = Vector2(1440,810)
	add_child(dive)
	dive.set_physics_process(false)


func _park_and_depart(x: int) -> bool:
	var camp := Camp.new()
	camp.size = Vector2(1440,810)
	add_child(camp)
	for hop in 4:
		if Game.s.site_x == x:
			break
		_press(camp,KEY_A if Game.s.site_x>x else KEY_D)
		camp.view._process(3.1)
	_press(camp, KEY_ENTER)
	camp.free()
	if not _check(Game.s.phase=="dive" and Game.s.site_x==x,"Reposition and descend"):
		return false
	visited.append(x)
	_enter()
	if Game.s.weapon != "pulse":
		_press(dive,KEY_Q)
	return _check(Game.s.weapon=="pulse","Switch to pulse gun")


func _reserve_core() -> bool:
	# Use the pack's real discard action to leave two units of each capacity.
	var space := func() -> bool:
		return Game.volume()+Game.unit_volume("core")<=Game.attr("volume") and Game.weight()+Game.unit_weight("core")<=Game.attr("weight")
	if space.call():
		return true
	_press(dive,KEY_B)
	for item in ["stone","cap","spice","eel","meat","ore","crystal","chip","relic"]:
		for unit in Game.count(item,true):
			if space.call():
				break
			dive.drop_one(item)
	_press(dive,KEY_B)
	return _check(space.call(),"Free room for the guardian's drop")


func _wall_supply() -> Vector2:
	# The small legacy caves keep their rock distribution. Take visible
	# material within tool reach before drilling through the next floor.
	var crystals:int=int(Game.s.gear.rope<3)+int(Game.s.repaired<2)+2
	var need:={"crystal":crystals,"relic":int(Game.s.repaired<2)}
	var cell:=Dive.tile_at(dive.actor)
	for id in need:
		if Game.count(id)+Game.count(id,true)>=need[id]:continue
		for dy in [0,-1,1,-2,2]:
			for dx in [-1,1,-2,2]:
				var p:=cell+Vector2i(dx,dy)
				if not dive.surveyed(p) or dive.cave.tile(p.x,p.y)!=id:continue
				var cut:Vector2=dive.actor.direction_to(Dive.center_of(p))
				if dive.find_tile(cut)==p:return cut
	return Vector2.ZERO


func _trip(x: int, hunt: bool) -> bool:
	if not _park_and_depart(x):
		return false
	var start: Dictionary = Game.s.stock.duplicate()
	var floor_y := -1
	var blasted := false
	var checkpoint := false
	var gate_ready := false
	var saw_boss := false
	var target_depth := mini(28,int(Game.attr("rope")))
	for tick in 60*55:
		if not dive.card.is_empty() or (Game.s.boss_dead and hunt):
			break
		if dive.hp <= 48 and Game.s.consumables.med>0:
			_press(dive, KEY_1)
		if not checkpoint and Game.s.day==1 and dive.depth>=10:
			var position: Vector2 = dive.actor
			var air: float = dive.oxygen
			dive.sync_save()
			dive.free()
			if not _snapshot():
				return false
			_enter()
			if not _check(dive.actor.is_equal_approx(position) and is_equal_approx(dive.oxygen,air),
					"Rejoin the open shaft at the same position and oxygen"):
				return false
			checkpoint = true
		if dive.grounded and floor_y<0 and dive.depth>=6:
			floor_y = dive.depth
		# Survey the first ledge and blast the nearby vein. A second bomb
		# cracks the relic shelf at about 19 m on the first expedition.
		if use_bombs and not blasted and floor_y>0 and dive.depth>=floor_y+2:
			blasted = true
			if Game.s.consumables.bomb>0:
				_press(dive,KEY_3)
		if use_bombs and Game.s.day==1 and dive.depth==19 and Game.s.consumables.bomb>0:
			_press(dive,KEY_3)
		if not hunt and dive.depth>=target_depth:
			break
		if hunt and not gate_ready and dive.depth>=dive.cave.gate.y:
			var offset: float = Dive.center_of(dive.cave.gate).x - dive.actor.x
			# The arch has five drillable sockets. A landed boulder can
			# divide the approach. Stand inside the span, clear a side block
			# only when necessary, then drill the socket under the player.
			if absf(offset)>44.0:
				var side := 1 if offset>0 else -1
				var breach:Vector2i = dive.find_tile(Vector2(side,0))
				var tool:=Vector2.ZERO
				if breach != dive.NONE and dive.cave.hardness(breach.x,breach.y)>0:
					tool=Vector2(side,0)
				dive.advance(DT,side,false,false,tool)
				continue
			if not _reserve_core():
				return false
			if samples:
				dive.sync_save()
				_sample(3)
			gate_ready = true
		# S drills downward. At a visible threat, release S and hold K.
		# Push through lava immediately instead of standing in it to fight.
		if dive.fauna.boss_active:
			saw_boss=true
			HuntPilot.run(dive,DT)
			continue
		if dive.fauna.combat and dive.exposure!="lava":
			var ray: Vector2 = dive.fauna.assist(Vector2.RIGHT)
			dive.advance(DT,0,false,false,Vector2.ZERO,ray,true)
		else:
			var cut:=_wall_supply() if not hunt and dive.depth>3 else Vector2.ZERO
			dive.advance(DT,0,true,false,Vector2.DOWN if cut.is_zero_approx() else cut)
	if not _check(dive.hp>0 and dive.card.is_empty(),"Survive expedition at %d m (%s)" % [dive.depth,dive.death_cause]):
		return false
	if hunt:
		if not _check(saw_boss and Game.s.boss_dead and Game.count("core",true)==1,
				"Pulse fight and core pickup at %s, gate %s" % [dive.actor,dive.cave.gate]):
			return false
	else:
		if not _check(dive.depth>=target_depth,"Reach planned depth %d, stopped at %s" % [target_depth,dive.actor]):
			return false
	var haul: Dictionary = Game.s.bag.duplicate()
	var summary := "  D%d · x%+d · %d m in %.1f s · HP %d · %s" % [Game.s.day,x,dive.deepest,dive.elapsed,dive.hp,haul]
	_press(dive, KEY_R)
	_press(dive, KEY_ENTER)
	for tick in 50:
		dive._physics_process(DT)
	dive.free()
	print(summary)
	if not _check(Game.s.phase=="base" and Game.s.evening and Game.s.bag.is_empty(),"Return and unpack"):
		return false
	for item in start:
		if not _check(Game.count(item)==start[item]+int(haul.get(item,0)),"Bank each item once: " + item):
			return false
	return true


func _dinner() -> bool:
	if not _check(Game.start_dinner(),"Open dinner"):
		return false
	if Game.s.day==3 and Game.s.shop.hangar>0:
		_sample(2)
	var old_cash: int = Game.s.credits
	var old_clues: int = Game.s.clues
	var old_yeast := Game.count("yeast")
	var night := Shift.new()
	night.select(night.best_dish())
	night.begin()
	var reloaded := false
	for tick in 480:
		if night.d.stage=="report":
			break
		night.choose()
		night.advance(.25)
		if Game.s.day==2 and not reloaded and night.d.report.served==2:
			var time: float = night.d.clock
			if not _snapshot():
				return false
			night = Shift.new()
			if not _check(night.d.report.served==2 and is_equal_approx(night.d.clock,time),"Resume mid-service"):
				return false
			reloaded = true
	var report: Dictionary = night.d.report
	if not _check(night.d.stage=="report" and report.served==report.total,"Finish real dinner service"):
		return false
	_check(Game.s.credits==old_cash+report.earned,"Dinner income booked once")
	_check(Game.count("yeast")==old_yeast+int(report.served/3),"Yeast earned per three guests")
	var learns: bool = old_clues<2 or (old_clues==2 and report.aliens>0)
	_check(Game.s.clues==old_clues+int(learns),"Only successful guest service advances clues")
	if Game.s.clues==3 and old_clues<3:
		_check(Game.s.shop.hangar>0 and report.aliens>0,"Star key from a space guest")
	print("       Dinner · %d served (%d aliens) · +%d · clues %d · %s" % [report.served,report.aliens,report.earned,Game.s.clues,report.dishes])
	Game.finish_dinner(report)
	return _check(Game.s.phase=="base" and not Game.s.evening,"Wake at the next camp")


func _procure(cost: Dictionary) -> bool:
	# Top up common supplies only. Missing salvage needs a further dive.
	var total := int(cost.get("credits",0))
	var missing := {}
	for item in cost:
		var needed := int(cost[item])-Game.count(item)
		if item=="credits" or needed<=0:
			continue
		if not Game.Catalog.can_buy(item):
			return false
		var price: int = Game.Catalog.ITEMS[item][4]
		total += needed*price
		missing[item] = needed
	if total>Game.s.credits:
		return false
	for item in missing:
		for unit in int(missing[item]):
			if not _check(Game.trade(item,true),"Buy "+item):
				return false
			bought[item]=int(bought.get(item,0))+1
			spent += int(Game.Catalog.ITEMS[item][4])
	return true


func _prepare() -> void:
	for id in ["hangar","rope","rope"]:
		if (id=="hangar" and Game.s.shop.hangar>0) or (id=="rope" and Game.s.gear.rope>=3):
			continue
		var cost := Game.upgrade_cost(id)
		if not _procure(cost):
			break
		if _check(Game.upgrade(id),"Pay for "+id):
			spent += int(cost.credits)
	# The final dive can pass through a toxic reaction before the old
	# gate opens. Buy a reserve from actual shift income before descending.
	if Game.s.clues == 3 and Game.s.gear.rope >= 3 and not Game.s.boss_dead:
		var pack_price: int = Game.Catalog.SUPPLIES.med[1]
		while Game.s.consumables.med < 5 and Game.s.credits >= pack_price:
			if not _check(Game.buy_supply("med"), "Pay for a repair pack"):
				break
			bought["med"] = int(bought.get("med", 0)) + 1
			spent += pack_price
	var price: int = Game.Catalog.SUPPLIES.bomb[1]
	if use_bombs and Game.s.consumables.bomb==0 and not Game.s.boss_dead and Game.count("crystal")<3 and Game.s.credits>=price:
		if _check(Game.buy_supply("bomb"),"Restock a blast charge"):
			spent += price


func _repair_and_fly() -> bool:
	while Game.s.repaired<3:
		var before: int = Game.s.repaired
		var cost: Dictionary = Game.Catalog.REPAIRS[before][2]
		if not _procure(cost):
			return false
		if before==2 and samples and "--record" in OS.get_cmdline_user_args():
			# Preserve the instant before the last repair for the video.
			# Only common supplies can come from the restaurant's revenue.
			var final_repair:=Game.Storage.new()
			final_repair.folder=samples.folder.path_join("dock")
			DirAccess.make_dir_recursive_absolute(final_repair.folder)
			_check(final_repair.write(1,Game.s),"Checkpoint before last repair")
		if not _check(Game.repair() and Game.s.repaired==before+1,"Install repairs"):
			return false
		spent += int(cost.get("credits",0))
	_check(Game.count("core")==0 and not Game.can_leave(),"Core consumed, still need propellant")
	if not _check(Game.make_fuel() and Game.make_fuel() and Game.can_leave(),"Turn yeast into launch fuel"):
		return false
	if samples:
		_check(Game.make_fuel(),"Use one more portion of earned yeast to reach the outer orbit")
	if not _snapshot():
		return false
	if not _check(Game.launch() and Game.s.phase=="ending" and Game.s.story_complete,"Reach the story ending"):
		return false
	_flight()
	if not _check(Game.s.phase=="credits","Departure ends at the credits"):
		return false
	Game.finish_credits()
	_sample(1)
	return _check(Game.s.phase=="space" and Game.s.mode=="endless","Credits lead to the endless chart")


func _story(planet_seed: int) -> void:
	snapshots = 0
	spent = 0
	bought.clear()
	visited.clear()
	Game.new_scenario("story",planet_seed)
	var initial_cash: int = Game.s.credits
	_check(Game.s.phase=="intro" and Game.s.clues==0 and Game.s.fuel==0 and Game.s.repaired==0,"Fresh stranded ship")
	print("Voyage %d · %s" % [Game.s.seed_id, Game.s.planet])
	_flight()
	if not _check(Game.s.phase=="base" and not Game.launch(),"Crash landing at an inoperable ship"):
		return
	for day in MAX_DAYS:
		if Game.s.boss_dead and _repair_and_fly():
			break
		if day>0:
			_prepare()
		var hunt: bool = Game.s.clues==3 and Game.s.gear.rope>=3 and not Game.s.boss_dead
		var side := signi(int(Game.s.world.get("gate_x",0))) if Game.s.clues>0 else 0
		var stop := 10*side
		if not hunt:
			for x in [0,-10*side,-20*side,20*side,10*side]:
				if x not in visited:
					stop = x
					break
		if not hunt and stop in visited:
			# Once the five vertical shafts are spent, early service can still
			# finance the remaining materials even with an empty pantry.
			print("  D%d · Early dinner to cover repair costs" % Game.s.day)
		elif not _trip(stop,hunt):
			return
		if Game.s.boss_dead and _repair_and_fly():
			break
		if not _dinner():
			return
	if not _check(Game.s.phase=="space","Finish within %d days, stock %s" % [MAX_DAYS,Game.s.stock]):
		return
	var stats: Dictionary=Game.s.stats
	for item in Game.Catalog.SALVAGE:
		_check(not bought.has(item),"Rare supplies arrived from the field")
	_check(initial_cash+stats.earned==spent+Game.s.credits,"No outside funding or duplicate dinner pay")
	_check(Game.s.shop.hangar>=1 and Game.s.gear.rope>=3,"Hangar and deep winch both installed")
	_check(stats.dives>=4 and stats.nights>=3 and stats.kills>0 and stats.aliens>0,"Completed the exploration, service and battle loops")
	_check(snapshots>=3 and Game.s.achievements.has("departure"),"Saved in the field, at dinner and before launch")
	print("       Departed D%d · %d dinners · %d guests · %d mined · %d kills · bought %s · balance %d" % [Game.s.day,stats.nights,stats.served,stats.mined,stats.kills,bought,Game.s.credits])
