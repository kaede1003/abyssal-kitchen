extends "res://tests/local_meals_test.gd"
## Exercise the complete payment path through the normal shift machinery.

func _prep(yeast: int, staff:=0, guards:=0, emergency:=false):
	begin()
	Game.s.shop.cook=staff
	Game.s.shop.guard=guards
	Game.s.climate=Shift.Weather.TIDE if emergency else Shift.Weather.CLEAR
	Game.s.protected_sky=not emergency
	Game.give("yeast",yeast)
	Game.give("cap",15)
	check(Game.start_dinner(),"Open prep")
	var shift:=Shift.new()
	check(shift.select("soup"),"Choose a signature")
	return shift


func _close(shift, serve:=true) -> Dictionary:
	for i in 1300:
		if serve:shift.choose()
		shift.advance(.1)
		if shift.d.stage=="report":break
	var r:Dictionary=shift.d.report
	check(shift.d.stage=="report" and r.lost+r.served==r.total,"Resolve every booked seat")
	check(r.earned==r.base+r.tips,"Service bonuses already counted")
	return r


func _limits() -> void:
	Game.new_scenario("story",42)
	Game.go("base")
	Game.give("yeast",4)
	check(Game.start_dinner(),"Legacy prep")
	var shift:=Shift.new()
	check(not shift.select_style("rush") and shift.style_id()=="normal","Small basins retain the old service")
	check(shift.begin() and Game.count("yeast")==4,"No payment on the old menu")
	shift=_prep(0)
	check(not shift.select_style("missing"),"Only known styles")
	var queue:Array=shift.d.queue.duplicate(true)
	for id in ["chef","rush"]:
		check(shift.select_style(id),"Inspect an unaffordable style")
		check(shift.style_issue().contains("星酵") and shift.style_tip(id).contains(shift.style_issue()),"Display missing stock")
		check(not shift.begin() and shift.d.stage=="prep" and shift.d.queue==queue,"A rejected opening changes no bookings")
	check(shift.select_style("normal") and shift.style_issue().is_empty() and shift.begin(),"Switch back to a free service")
	shift=_prep(3,0,0,true)
	check(shift.select_style("rush") and shift.guest_total()==3 and not shift.begin(),"Emergency restrictions override rush bookings")
	check(shift.select_style("chef") and shift.select("bread"),"Preview the tasting menu")
	check(not shift.begin() and shift.style_issue().contains("招牌") and Game.count("yeast")==3,"No premium for a bread-only night")
	check(shift.select("soup"),"A real main course qualifies")
	Game.give("yeast",-2)
	check(not shift.begin() and Game.count("yeast")==1,"Recheck stock at the bell")
	Game.give("yeast")
	check(shift.begin() and _close(shift).served==3,"Remain within the emergency quota")


func _charge() -> void:
	var shift:Shift=_prep(5)
	check(shift.select_style("chef") and shift.select_style("rush"),"Preview both")
	check(shift.guest_total()==9 and shift.d.report.total==6 and Game.count("yeast")==5,"Preview never commits bookings or payment")
	reload()
	check(not shift.begin(),"A stale menu cannot spend the reloaded pantry")
	shift=Shift.new()
	check(shift.style_id()=="rush" and shift.begin(),"Resume prep, then open")
	check(not shift.begin() and not shift.select_style("normal") and Game.count("yeast")==2,"Paid once and locked")
	reload()
	shift=Shift.new()
	check(not shift.begin() and shift.guest_total()==9 and Game.count("yeast")==2,"A mid-rush save never rebills or rebooks")
	var r:=_close(shift,false)
	check(r.get("style_cost")==3 and not r.get("style_sales",0) and r.served==0,"An empty till still costs yeast")
	Game.finish_dinner(r)
	check(Game.start_dinner(),"Next evening")
	shift=Shift.new()
	check(shift.style_id()=="normal" and shift.guest_total()==6,"One-night opt-in")


func _chef() -> void:
	for staff in 3:
		var shift:Shift=_prep(2,staff)
		Game.give("P021")
		check(shift.select_style("chef") and shift.begin(),"Open chef service")
		for i in 30:
			shift.advance(.1)
			if shift.choose():break
		var chef:Dictionary=shift.d.slots[shift.active("chef")]
		check(is_equal_approx(chef.duration,2.1*(1.2-.1*staff)),"Kitchen staff offset plating time")
		var cash:int=Game.s.credits
		var r:=_close(shift)
		var price:int=shift.price("soup",true)
		var tip:int=roundi((price+24)*.30)+(r.served-1)*roundi(price*.20)
		check(r.style=="chef" and r.style_bonus==tip and r.bonus_sales==24,"Only the paired plate pays the higher tip")
		check(Game.s.credits==cash+r.earned and r.style_cost==2 and Game.count("yeast")==0,"No hidden income or yeast")
	# One raw premium, one side and one main. All three are consumed but
	# the premium rate is applied once. Backup bread earns no chef reward.
	begin()
	Game.s.shop.stove=1
	Game.give("yeast",2)
	Game.give("eel")
	Game.give("P021")
	land({"pearls":1})
	check(Game.start_dinner(),"Deep menu")
	var shift:=Shift.new()
	check(shift.select("rice") and shift.select_style("chef"),"Premium signature")
	shift.toggle_policy()
	check(shift.begin(),"Open a limited tasting menu")
	var r:=_close(shift)
	check(r.style_bonus==roundi((shift.price("rice",true,true)+24)*.30) and r.dishes.bread==5,"No stacking on one plate or premium bread")
	check(Game.count("yeast")==r.yeast and r.yeast==2,"Freshness and deep brew remain gross awards")


func _rush() -> void:
	for guards in 3:
		begin()
		Game.s.day=2
		Game.s.shop.guard=guards
		Game.s.shop.hangar=1
		Game.give("yeast",3)
		Game.give("cap",15)
		land({"cap":3})
		check(Game.start_dinner(),"Merchant evening")
		var shift:=Shift.new()
		var before:Array=shift.d.queue.duplicate(true)
		check(shift.select_style("rush") and shift.begin(),"Open rush service")
		check(shift.d.queue.size()==before.size()+3 and shift.d.queue[1].kind=="merchant","Preserve bookings and append local commuters")
		check(shift.d.next==1.0 and shift.d.queue.back().limit==6.0+guards,"Shorter gap and guard assistance")
		check(shift.d.queue.front().limit==snappedf(before.front().limit*.75+guards,.1),"All original guests feel the rush")
		var served:Array=[]
		var collect:=func(guest:Dictionary,_local:bool,_snack:String):
			if guest.get("commuter",false):served.append(guest.paid)
		shift.served.connect(collect)
		for i in 1000:
			shift.choose()
			shift.advance(.1)
			if not served.is_empty():break
		check(served.size()==1,"First extra payment")
		reload()
		shift=Shift.new()
		shift.served.connect(collect)
		var r:=_close(shift)
		check(r.style_extra==3 and served.size()==3 and r.style_sales==served.reduce(func(a,b):return a+b,0),"Only extra guests count as rush sales")
		check(r.market and r.aliens>0 and shift.d.shuttle.phase=="away","Merchant and dock still work")
		check(r.yeast==3 and Game.count("yeast")==3,"Gross production remains tied to fresh dishes")


func _compare() -> void:
	# Identical bookings, crew and stocked pantry. A side with every main
	# should make a carefully plated dinner competitive with selling more.
	for paired in [false,true]:
		var income:={}
		for id in Shift.Style.IDS:
			begin()
			Game.s.climate=Shift.Weather.CLEAR
			for key in ["stove","seats","hangar","cook","guard"]:Game.s.shop[key]=2
			for item in Game.recipes().feast.cost:Game.give(item,16)
			if paired:Game.give("P021",16)
			Game.give("yeast",3)
			check(Game.start_dinner(),"Prepare the comparison menu")
			var shift:=Shift.new()
			check(shift.select("feast") and shift.select_style(id) and shift.begin(),"Open "+id)
			var r:=_close(shift)
			check(r.served==(15 if id=="rush" else 12) and r.yeast==0,"Only rush increases covers, pantry stock never brews")
			income[id]=r.earned
		check(mini(income.rush,income.chef)>income.normal,"Both paid styles can improve sales")
		check((income.chef>income.rush)==paired,"Different menus reward different strategies")
		print("Paired ",paired," · ",income)


func _ready() -> void:
	Game.test_mode=true
	Game.storage.folder="user://style-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	_limits()
	_charge()
	_chef()
	_rush()
	_compare()
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("SERVICE STYLE · %d checks | %d failed" % [checks,failures])
	get_tree().quit(int(failures>0))
