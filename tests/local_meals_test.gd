extends Node
## Check both sides of the supply chain, including the point of interruption
## between charging a pantry and settling its customer.
const Shift = preload("res://game/food/shift.gd")
const Sales = preload("res://game/world/bazaar.gd")
var failures:=0
var checks:=0

func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		push_error(why)
		failures+=1

func begin(mode:="story",planet:=42)->void:
	Game.new_game(mode,planet)
	Game.go("base")

func land(items:Dictionary,dead:=false)->void:
	check(Game.start_dive(),"Morning deployment")
	for id in items:check(Game.carry(id,items[id])==items[id],"Cargo fits")
	Game.finish_dive(dead,12)

func reload()->void:
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Ledger survives disk")

func dinner(dish:="",resume:=false,serve:=true)->Dictionary:
	check(Game.start_dinner(),"Open")
	var shift:=Shift.new()
	if not dish.is_empty():check(shift.select(dish),"Special available "+dish)
	var initial:=Game.count("yeast")
	var saved:=0
	shift.begin()
	for i in 1000:
		if serve:shift.choose()
		shift.advance(.1)
		if resume and ((saved==0 and shift.active("chef")>=0) or (saved==1 and shift.d.report.served>=3)):
			reload()
			shift=Shift.new()
			saved+=1
		if shift.d.stage=="report":break
	if resume:check(saved==2,"Reopen before and after the first yeast award")
	var r:Dictionary=shift.d.report
	check(shift.d.stage=="report","Reach closing")
	check(Game.count("yeast")==initial+r.yeast,"No ghost payments")
	Game.finish_dinner(r)
	check(not Game.local_haul(),"Food is still in stock but yesterday's freshness expired")
	return r

const SurfaceWorld = preload("res://game/world/surface_world.gd")

func _skips()->void:
	begin()
	var first:=dinner()
	var second:=dinner()
	check(first.clue==1 and second.clue==0 and Game.s.clues==1,"Only the first clue is a free introduction")
	check(not second.market and not Game.make_fuel("market"),"No contract with a merchant on a skipped day")
	check(not Game.trade("ore",true) and not Game.trade("stone",true),"Direct warehouse supply purchases are disabled")
	var peddler:Dictionary=SurfaceWorld.ensure(Game.s).shops[0]
	check(Sales.buy(null,peddler,"ore") and Sales.buy(null,peddler,"ore") and Sales.buy(null,peddler,"stone") and Game.upgrade("hangar"),"Real surface-merchant-funded hangar")
	var third:=dinner()
	check(third.aliens>0 and third.clue==0,"Visitors alone cannot open the gate")
	var peddler2:Dictionary=SurfaceWorld.ensure(Game.s).shops[0]
	check(Sales.buy(null,peddler2,"cap") and Sales.buy(null,peddler2,"cap") and Sales.buy(null,peddler2,"cap"),"Buy finite commercial batch from surface merchant")
	check(not Sales.buy(null,peddler2,"cap"),"Finite stock does not refresh within the same day")
	var bought:=dinner("soup")
	check(bought.earned>0 and bought.clue==0 and not bought.market,"A profitable, purchased special is not exploration")
	check(Game.count("yeast")==0 and not Game.make_fuel(),"No fuel from four skipped days")
	for seed_id in [2,8,42]:
		begin("endless",seed_id)
		for i in 4:
			var r:=dinner("bread")
			check(r.served>=3 and r.earned>0 and r.yeast==0 and not r.market,"Emergency meals keep the kitchen open")
		check(Game.s.clues==1 and Game.count("yeast")==0 and not Game.can_leave(),"No endless travel from bread alone")

func _table()->void:
	begin()
	dinner()
	land({"cap":1})
	check(Game.local_food_count("cap")==1 and Game.local_food_count()==1,"Only today's portion counts")
	reload()
	var r:=dinner("soup",true)
	check(r.local_meals==1 and r.yeast==1 and r.clue==2,"One fresh dish, several old ones")
	check(Game.s.market and Game.s.market_left==2 and r.market,"Earn tomorrow's merchant by serving them after a haul")
	var mystic:Dictionary=SurfaceWorld.ensure(Game.s).shops[1]
	check(Sales.buy(null,mystic,"market"),"One purchase from surface mystic merchant")
	reload()
	mystic=SurfaceWorld.ensure(Game.s).shops[1]
	check(Sales.buy(null,mystic,"market") and not Sales.buy(null,mystic,"market"),"Exactly two black-market cells")
	Game.s.shop.hangar=1
	land({"meat":4})
	r=dinner("grill")
	check(r.aliens>0 and r.clue==3 and r.local_meals==4 and r.yeast==2,"Third clue and yeast limited by guests")
	land({"cap":2},true)
	r=dinner()
	check(r.yeast==0 and not r.market,"No cargo after death")
	land({"cap":1})
	var trader:Dictionary=SurfaceWorld.ensure(Game.s).shops[0]
	check(Game.trade("cap",false) and Sales.buy(null,trader,"cap"),"Sell then rebuy from surface merchant")
	check(Game.local_food_count()==0 and dinner().yeast==0,"No laundering a sold ingredient")
	land({"ore":1})
	r=dinner("",false,false)
	check(r.served>=3,"Automated service serves guests without manual clicks")
	land({"cap":1})
	r=dinner("bread")
	check(r.yeast==0 and Game.count("cap")>0 and dinner("soup").yeast==0,"Reserved food rolls over as ordinary pantry stock")

func _late_service()->void:
	begin()
	Game.s.clues=2
	Game.s.shop.hangar=1
	land({"meat":1})
	Game.give("cap",2)
	check(Game.start_dinner(),"Late special")
	var shift:=Shift.new()
	check(shift.select("soup"),"Start with four ordinary soups")
	shift.begin()
	var passed:=false
	for i in 1000:
		shift.choose()
		shift.advance(.10)
		if not passed and shift.d.report.served==3:
			check(shift.d.report.yeast==0 and shift.d.report.clue==0,"No advance payment before the fresh course")
			reload()
			shift=Shift.new()
			passed=true
		if shift.d.stage=="report":break
	check(passed and shift.d.report.yeast==1 and shift.d.report.clue==3,"A later fresh order releases one pending reward")
	check(shift.d.informant in Shift.TRAVELLERS,"Remember the visitor who already left")
	Game.finish_dinner(shift.d.report)


func _produce()->void:
	begin()
	Game.s.shop.stove=2
	land({"pearls":2,"eel":2})
	var r:=dinner("rice",true)
	check(r.specialties.rice==2 and r.local_meals==2 and r.deep_brew==1 and r.yeast==3,"Two special plates still grant just one rare bonus")
	land({"cinder":1,"meat":1,"eel":1,"spice":1})
	r=dinner("feast")
	check(r.specialties.feast==1 and r.local_meals==1 and r.yeast==2,"Four fresh ingredients make a single feast")
	begin()
	var first:Dictionary=Game.Records.row("C001")
	land({first.rawId:1})
	check(Game.local_food_count(first.rawId)==1 and Game.local_food_count()==0,"Unprocessed field sample")
	check(Game.process_sample(first.id) and Game.local_food_count(first.outId)==1,"Garnish keeps its origin")
	reload()
	r=dinner("soup",true)
	check(r.local_meals==1 and r.yeast==1 and r.garnishes.get(first.outId)==1,"Fresh garnish paid once")
	Game.new_scenario("story",42)
	Game.go("base")
	check(dinner("bread").yeast==2 and dinner("bread").market,"Legacy basin keeps the old rewards")

func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://fresh-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	_skips()
	_table()
	_late_service()
	_produce()
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("LOCAL MEALS · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
