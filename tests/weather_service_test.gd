extends Node
## Fixed campaign seeds, real service, disk round trips and actual ship sales.
## Only the cargo and fixtures in the weather/repair matrix are supplied.
const Shift=preload("res://game/food/shift.gd")
const Weather=Shift.Weather
const Workshop=preload("res://game/screen/workshop.gd")
var failed:=0
var checks:=0


func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		push_error(note)
		failed+=1


func disk()->void:
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Load the active save")


func seed_for(climate:int)->int:
	for n in range(10000,10040):
		if Game.Records.travel_climate(n,n%3)==climate:return n
	return -1


func serve(shift:Shift)->Dictionary:
	var before:int=Game.s.credits
	var peak:=0
	var cook:=[]
	if shift.d.stage=="prep":shift.begin()
	for i in 600:
		if shift.d.stage=="report":break
		shift.choose()
		for g in shift.d.slots:
			if g.get("state")=="cook" and float(g.time)==0.0:
				cook.append(g.duration)
		peak=maxi(peak,shift.d.slots.size()-shift.d.slots.count({}))
		shift.advance(.125)
	var report:Dictionary=shift.d.report
	check(shift.d.stage=="report","Finish all arrivals and departures")
	check(Game.s.credits-before==report.earned,"No duplicate payment")
	Game.finish_dinner(report)
	return {"peak":peak,"cook":cook,"report":report}


func weather()->void:
	for sky in 8:
		var seed_id:=seed_for(sky)
		check(seed_id>0,"Climate has a known seed")
		Game.new_game("endless",seed_id)
		Game.s.shop.hangar=2
		Game.s.credits=0
		Game.s.stock.cap=0
		check(Game.start_dinner(),"Dinner accessible in all climates")
		var shift:=Shift.new()
		check(Game.s.climate==sky,"Expected local climate")
		check(shift.select("bread"),"Empty pantry bread")
		var label:=Weather.caption(sky,false)
		check(not label.is_empty(),"Forecast")
		if sky==Weather.CLEAR:
			check(shift.d.shuttle.total>0 and shift.d.queue.size()==8,"Clear skies")
			continue
		check(shift.d.weather==sky and not Game.s.protected_sky,label)
		check(shift.d.shuttle.total==0 and shift.d.queue.size()==3,label+" no visitors")
		var patience:float=shift.d.queue[2].limit
		shift.begin()
		check(is_equal_approx(shift.d.next,3.0 if sky==Weather.RAIN else Shift.ARRIVAL_GAP),"Gangplank")
		disk()
		shift=Shift.new()
		var result:=serve(shift)
		check(result.report.served==3 and result.report.aliens==0,label+" serve locals")
		check(result.peak== (1 if sky==Weather.FOG else 2 if sky==Weather.TIDE else 3),label+" peak")
		check(result.report.earned>=12,"Emergency income")
		var duration:float=Shift.COOK_TIME.bread
		if sky==Weather.SAND:duration*=1.2
		check(is_equal_approx(result.cook[0],duration+(2.0 if sky==Weather.THUNDER else 0.0)),label+" preheat")
		check(is_equal_approx(result.cook[1],duration),label+" next order")
		var price:=int(Game.Records.db().skies[sky].cost)
		var nights:=1
		# No resources, market, designer credit or non-standard revenue.
		while Game.s.credits<price and nights<20:
			check(Game.start_dinner(),"Emergency evening")
			shift=Shift.new()
			shift.select("bread")
			serve(shift)
			nights+=1
		var credits:int=Game.s.credits
		check(Game.install_guard() and Game.s.credits==credits-price,"Protection at full price")
		check(not Game.install_guard() and Game.s.credits==credits-price,"Cannot buy twice")
		disk()
		check(Game.s.protected_sky and Game.start_dinner(),"Installed protection is saved")
		shift=Shift.new()
		check(shift.d.queue.size()==8 and shift.d.shuttle.total>0,label+" open")
		check(shift.d.weather==Weather.CLEAR,label+" normal conditions")
		if sky==Weather.HEAT:
			check(patience>=9.0 and patience<=11.0,"Reduced patience")
			check(shift.d.queue[2].limit>=11.0,"Patience restored")
		result=serve(shift)
		check(result.report.aliens>0,"Ships dock and launch after protection")
		print("Sky ",sky," · emergency nights to afford module ",nights)


func severe_weather()->void:
	# Even a portable hangar cannot bypass the frozen airlock.
	Game.fleet["F05"]=true
	Game.new_game("endless",10001,1,0,4)
	check(Game.s.climate==Weather.ICE and Game.s.loaned_hangar,"Seed 10001 with polar hangar")
	Game.s.clues=2
	check(Game.start_dive() and Game.carry("cap")==1,"Bring a local mushroom")
	Game.finish_dive(false,5)
	Game.start_dinner()
	var shift:=Shift.new()
	shift.select("soup")
	var result:=serve(shift)
	check(result.report.aliens==0 and Game.s.clues==2,"No clue from missing travellers")
	check(result.report.yeast>=1,"Harvest can make fuel while the hangar is closed")
	# Prior version had booked passengers for a closed bay. Existing payments
	# must not be undone. Replace unarrived passengers only.
	Game.s.protected_sky=true
	Game.start_dinner()
	shift=Shift.new()
	shift.begin()
	check(shift.d.shuttle.total>1,"Old save contains a pending visitor")
	shift.d.erase("weather")
	Game.s.protected_sky=false
	disk()
	shift=Shift.new()
	check(shift.d.shuttle.total==1,"Boarded visitor retained, other arrivals cancelled")
	result=serve(shift)
	check(result.report.aliens==1,"Legacy dinner resolves and shuttle leaves once")


func first_order()->void:
	for sky in [Weather.CLEAR,Weather.ICE]:
		Game.new_game("endless",seed_for(sky))
		if sky==Weather.ICE:
			Game.give("credits",120)
			check(Game.install_guard(),"Defrost for soup")
		Game.start_dinner()
		var shift:=Shift.new()
		shift.select("soup")
		shift.begin()
		var first_tip:=0
		for i in 300:
			shift.choose()
			shift.advance(.125)
			if shift.d.report.served==1 and not first_tip:
				first_tip=int(shift.d.report.tips)
				check(first_tip==2+(2 if sky==Weather.CLEAR else 3),"First dish bonus")
				disk()
				shift=Shift.new()
			if shift.d.report.served==2:
				check(shift.d.report.tips==first_tip+2,"Second dish gets normal tips after load")
				break
		check(shift.d.report.served==2,"Two soups served")

func repair_path()->void:
	Game.new_game("story")
	Game.go("base")
	var work:=Workshop.new()
	Game.s.gear.oxygen=4
	Game.s.gear.drill=4
	check(Game.earned_repairs()==0,"Unrepaired story")
	for stage in 3:
		var cost:Dictionary=Game.repair_job(stage)[2]
		for part in cost:Game.give(part,cost[part])
		check(Game.repair() and Game.earned_repairs()==stage+1,"Repair recorded")
		disk()
	Game.s.clues=3
	Game.s.boss_dead=true
	Game.s.fuel=12
	check(not Game.can_leave(),"Story cannot leave before restoring beacons")
	# This migration test follows a completed pre-network campaign.
	Game.s.world.erase("atlas")
	check(Game.launch(),"Takeoff")
	Game.finish_takeoff()
	Game.s.erase("story_complete")
	disk()
	check(Game.s.story_complete,"Prior save at the credits retains departure")
	Game.finish_credits()
	for i in 3:
		check(Game.attr("oxygen")==345 and is_equal_approx(Game.attr("drill"),3.45),"Credits keep drill and oxygen")
		check(work._attribute_text("oxygen",4)=="345 秒" and work._attribute_text("drill",4)=="×3.45","Workshop matches gameplay")
		if i==0:
			check(Game.fly_to(2) and Game.advance_flight(12.) and Game.land(2),"Across first planet sale")
			Game.go("base")
		elif i==1:
			Game.s.erase("story_complete")
		disk()
	check(Game.s.story_complete,"Legacy departure restored")
	Game.new_game("endless",10001)
	Game.s.erase("story_complete")
	disk()
	check(Game.earned_repairs()==0 and Game.attr("oxygen")==150 and Game.attr("drill")==1,"Direct endless and fleet licences do not grant repairs")
	Game.new_scenario("story",42)
	Game.s.repaired=3
	check(Game.attr("oxygen")==150 and Game.attr("drill")==1,"Small caves retain original stats")
	work.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://weather-service-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	weather()
	severe_weather()
	first_order()
	repair_path()
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("WEATHER SERVICE · %d checks | %d failed"%[checks,failed])
	get_tree().quit(int(failed>0))
