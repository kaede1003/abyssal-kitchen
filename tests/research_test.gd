extends "res://tests/local_meals_test.gd"
## Isolated fixtures model surveys, native stock and alternative late-game
## restaurants. Commerce, kitchen shifts and hardware act on the live save.
const Lab=preload("res://game/core/research.gd")
const Board=preload("res://game/screen/research_board.gd")
const Camp=preload("res://game/screen/camp.gd")
const Dinner=preload("res://game/food/dinner.gd")
const UI=preload("res://game/ui/ui.gd")
var photos:=""


func _photo(label: String) -> void:
	if photos.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(photos.path_join(label+".png"))==OK,"Photograph "+label)


func _press(node: Node, code: Key) -> void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=code
	node._unhandled_input(e)


func _open_survey() -> void:
	begin("endless",51)
	Game.s.protected_sky=true
	Game.s.climate=0
	check(Lab.available(Game.s) and Lab.progress(Game.s)==0,"First expedition has no research")
	var stock:Dictionary=Game.s.stock.duplicate()
	check(not Lab.develop(Game,"oxygen",0) and stock==Game.s.stock,"Cannot research before exploration")
	# Prime only the survey inputs. The last sounding and local food are
	# banked on return and the district stamp is granted by night service.
	Game.s.world.soundings={"-20":14,"-40":20,"20":30}
	Game.s.world.elites={"26":1,"58":1,"92":1}
	check(Game.start_dive() and Game.carry("cap",2)==2 and Game.carry("D001")==1,"Bring two portions and a research sample")
	Game.finish_dive(false,16)
	var r:=dinner("soup")
	check(r.local_meals>0 and Lab.progress(Game.s)==1 and Game.s.research.stars["51"]==1,"Explore, cook, light a beacon")
	Lab.record(Game.s)
	check(Lab.progress(Game.s)==1,"Do not recount a lit district")


func _board() -> void:
	_open_survey()
	Game.give("yeast",4)
	Game.give("credits",300)
	var camp:=Camp.new()
	camp.size=UI.RECT.size
	camp.theme=UI.make_theme()
	add_child(camp)
	_press(camp,KEY_1)
	check(camp.overlay.frame.find_child("Research",true,false)!=null,"Discoverable from the equipment workshop")
	_press(camp,KEY_T)
	if not camp.overlay is Board:
		check(false,"Open research from the workshop")
		camp.free()
		return
	var screen:Board=camp.overlay
	check(screen.panel.get_node("Develop").disabled,"Standard bill needs ore")
	var cash_before:int=Game.s.credits
	check(not Lab.develop(Game,"torque",0) and not Lab.develop(Game,"oxygen",0,"D021")
		and Game.s.credits==cash_before,"Missing materials and wrong habitats never spend credits")
	await _photo("workbench")
	_press(screen,KEY_E)
	check(screen.sample=="D001" and not screen.panel.get_node("Develop").disabled,"Offer a local substitution")
	_press(screen,KEY_RIGHT)
	_press(screen,KEY_LEFT)
	check(screen.selected==0 and screen.sample=="","Switching branches resets any optional substitution")
	_press(screen,KEY_E)
	await _photo("native")
	var cash:int=Game.s.credits
	var yeast:=Game.count("yeast")
	var drill:=Game.attr("drill")
	_press(screen,KEY_ENTER)
	check(Game.count("D001")==0 and Game.s.credits==cash-72 and Game.count("yeast")==yeast-1,"Substitution charges exactly once")
	check(Lab.active(Game.s,"torque") and Game.attr("drill")>drill,"Research applies to the drill")
	check(not Lab.develop(Game,"torque",0),"Reject stale button actions")
	_press(screen,KEY_T)
	check(not is_instance_valid(camp.overlay),"Return to camp")
	camp.free()
	reload()
	check(Lab.active(Game.s,"torque") and Game.attr("drill")>drill,"Keep the installed circuit")
	Game.give("ore",2)
	var base:=Game.attr("oxygen")
	check(Lab.develop(Game,"oxygen",0) and Game.attr("oxygen")==base+7 and Game.attr("drill")==drill,"Replacing a rig removes the former bonus")
	check(Game.choose_kit("heavy") and Game.attr("oxygen")==roundf(base*.85)+7,"Kit tradeoffs apply before research")
	check(Lab.equip(Game,"torque") and Game.attr("oxygen")==roundf(base*.85),"Free swap back")
	check(Game.start_dive(),"Launch")
	check(not Lab.equip(Game,"oxygen") and not Lab.develop(Game,"griddle",0),"No mid-dive changes")


func _charted(n: int) -> void:
	for i in n:Game.s.world.atlas.done[str(i)]=Game.s.day
	Lab.record(Game.s)


func _late() -> void:
	begin("endless",51)
	_charted(24)
	Game.give("yeast",260)
	Game.give("credits",75000)
	for material in Lab.MATERIAL:Game.give(material[0],material[1]*4)
	var balance:int=Game.s.credits
	for id in Lab.IDS:
		for n in 7:check(Lab.develop(Game,id,n),"Research level %d"%[n+1])
		check(not Lab.develop(Game,id,7),"Final level requires more than one planet")
	var stats:Dictionary=Game.s.research.duplicate(true)
	check(Game.move_district(1) and Lab.progress(Game.s)==24,"Other districts share achievements")
	check(Lab.quote(Game.s,"oxygen","D001").is_empty() or Game.s.world.theme==1,"No foreign sample discount")
	check(Game.make_fuel() and Game.make_fuel() and Game.launch(),"Earned ship upgrades accompany the pilot")
	Game.finish_takeoff()
	check(Game.fly_to(2) and Game.advance_flight(9.0) and Game.land(2),"Carry research across space")
	Game.go("base")
	reload()
	check(Game.s.research==stats and Lab.progress(Game.s)==24,"A new star does not reset research")
	_charted(8)
	for id in Lab.IDS:
		check(Lab.develop(Game,id,7) and Lab.rank(Game.s,id)==8,"Cross-planet mastery")
		check(not Lab.develop(Game,id,8) and Lab.quote(Game.s,id).is_empty(),"Respect level cap")
	var full_cost:=balance-int(Game.s.credits)
	print("Research costs · all four lines ",full_cost," coins and ",4*Lab.YEAST.reduce(func(a,b):return a+b,0)," yeast")
	check(full_cost==4*Lab.CREDITS.reduce(func(a,b):return a+b,0),"All-tier cost ledger")
	check(Game.count("yeast")==260-2-4*Lab.YEAST.reduce(func(a,b):return a+b,0),"All-tier yeast ledger")
	check(Lab.active(Game.s,"oxygen") and Lab.active(Game.s,"banquet"),"Two independent circuits")
	var screen:=Board.new()
	screen.theme=UI.make_theme()
	UI.place(self,screen,UI.RECT)
	_press(screen,KEY_4)
	await _photo("mastery")
	screen.free()
	Game.s.climate=0
	Game.s.protected_sky=true
	Game.s.shop.stove=2
	Game.s.shop.seats=2
	Game.give("meat",12)
	Game.give("spice",12)
	Game.give("eel",12)
	land({"cinder":4})
	var bill:=dinner("feast",true)
	check(bill.research_orders==3 and bill.research_tips==120 and bill.local_meals==4,"Deep bonus caps at three fresh servings across saves")
	Game.give("cinder",2)
	bill=dinner("feast")
	check(not bill.has("research_tips"),"Pantry-only meals cannot mint research tips")
	check(Lab.equip(Game,"griddle"),"Switch to the fast galley")
	land({"cap":8})
	bill=dinner("soup",true)
	check(bill.research_orders==6 and bill.research_tips==144,"Simple dishes get more paid covers")
	Game.give("cap",3)
	Game.give("credits",4)
	land({"D001":1})
	check(Game.process_sample("C001"),"Prepare a fresh side")
	bill=dinner("soup")
	check(bill.local_meals==1 and not bill.has("research_orders"),"A fresh garnish alone cannot trigger the main-course reward")
	_projection()
	await _receipt()


func _receipt() -> void:
	check(Game.choose_kit("light"),"Use the gathering rig with a researched galley")
	land({"cap":3})
	check(Game.start_dinner(),"Show the real galley receipt")
	var dinner_ui:=Dinner.new()
	dinner_ui.theme=UI.make_theme()
	add_child(dinner_ui)
	dinner_ui.set_process(false)
	check(dinner_ui.shift.select("soup") and dinner_ui.shift.select_style("chef"),"Combine research and chef service")
	var old:int=Game.s.credits
	dinner_ui._begin()
	for i in 900:
		if dinner_ui.stage=="report":break
		dinner_ui._choose()
		dinner_ui._process(.1)
	var r:Dictionary=dinner_ui.shift.d.report
	check(r.get("style_bonus",0)>0 and r.get("research_tips",0)==72 and r.get("kit_bonus",0)==24,
		"Chef, research and gathering tips stay independent")
	check(r.earned==r.base+r.tips and Game.s.credits==old+r.earned,"Every bonus pays exactly once")
	check(dinner_ui.bonus_line.text.contains("鲜味铁板") and dinner_ui.bonus_line.text.contains("采鲜小费"),
		"Both bonuses appear on the receipt")
	await _photo("receipt")
	dinner_ui.free()


func _projection() -> void:
	# Compare gross sales minus actual wholesale spend at ten covers. Keep
	# regular shifts and the same reputation, with no tips from research.
	var net:={}
	var output:={}
	for menu in ["soup","feast","cinder"]:
		var dish: String = "soup" if menu=="soup" else "feast"
		for id in ["cap","meat","spice","eel","cinder"]:Game.s.stock[id]=0
		Game.s.rep=10
		Lab.equip(Game,"banquet" if menu=="soup" else "griddle")
		var before: int = Game.s.credits
		if menu=="soup":land({"cap":2})
		if menu=="cinder":land({"cinder":1})
		for item in Game.recipes()[dish].cost:
			check(Game.trade(item,true,10-Game.count(item)),"Provision "+item)
		var r:=dinner(dish)
		net[menu]=int(Game.s.credits)-before
		output[menu]=r.yeast
		check(r.served==10 and r.get("research_tips",0)==0,"Comparable base receipts")
	check(output.feast==0 and output.cinder>0 and net.cinder>net.feast,"The premium route needs fresh catches")
	# Four service nights per district, matching a four-shaft survey.
	# Excludes drilling supplies, major purchases and recipe materials.
	var credits: int = 2*net.soup+net.feast+net.cinder
	var yeast: int = 2*output.soup+output.feast+output.cinder
	print("Ten-cover net after groceries ",net," · gross yeast ",output)
	print("Mixed shifts per district · ",credits," coins and ",yeast," yeast")
	var pair_cost: int=2*Lab.CREDITS.reduce(func(a,b):return a+b,0)
	var pair_yeast: int=2*Lab.YEAST.reduce(func(a,b):return a+b,0)
	check(credits*32>pair_cost and yeast*32>pair_yeast,"Two maximum-level circuits fit a 32-district sample budget")


func _legacy() -> void:
	Game.new_scenario("story",42)
	Game.go("base")
	check(not Lab.available(Game.s) and not Lab.develop(Game,"torque",0),"Legacy small map")
	begin()
	Game.s.world.erase("atlas")
	check(Game.attr("drill")==1.0 and not Lab.equip(Game,"torque"),"Existing continental saves stay unchanged")


func _supply() -> void:
	begin()
	Game.s.shop.stove=2
	Game.give("credits",8000)
	for item in ["meat","eel","spice"]:check(Game.trade(item,true,40),"Wholesale "+item)
	for price in [100,100,90,80]:
		var report:=dinner("feast",true)
		check(report.dishes.feast==6 and report.base==price*6,"Commercial special sold at "+str(price))
		check(report.get("local_meals",0)==0 and report.yeast==0,"No accidental fresh award")
	Game.give("cinder")
	check(Game.start_dinner(),"Preview the capped adjustment")
	var screen:=Dinner.new()
	screen.theme=UI.make_theme()
	add_child(screen)
	screen.set_process(false)
	var shift:Shift=screen.shift
	var entry=screen.menu[Shift.DISHES.find("feast")]
	check(shift.price("feast",true)==72 and entry.button.tooltip_text.contains("招牌 72 星币"),"Preview reflects checkout")
	check(shift.price("feast",true,true)==175 and entry.price.text=="175","Real rare additions keep the full price")
	check(shift.price("skewer",true)==42 and shift.price("rice",true)==42,"Tier one prices do not fall below wholesale")
	check(shift.price("soup",true)==23 and shift.price("bread",true)==4 and shift.price("grill",true)==29,"Starter menu unaffected")
	screen._begin()
	for i in 800:
		if screen.stage=="report":break
		screen._choose()
		screen._process(.1)
	check(shift.d.report.base==175+5*72 and shift.d.report.rare_sales==75,"Normal and rare bills reconcile")
	screen.free()
	Game.finish_dinner(shift.d.report)
	check(Game.start_dive(),"Immediate return")
	Game.finish_dive(false,0)
	check(dinner("feast").base==6*72,"A visit to the shaft entrance cannot reset prices")
	check(Game.start_dive(),"A real excursion")
	Game.finish_dive(false,14)
	check(not Game.s.world.atlas.has("idle_nights"),"No counter left after a survey")
	check(Game.trade("meat",true,6) and Game.trade("eel",true,6) and Game.trade("spice",true,6),"Fresh stock")
	check(dinner("feast").base==6*100,"Successful return restores the regular price")
	for i in 3:dinner("bread")
	Game.s.stock.cap=0
	land({"cap":1})
	check(not Game.s.world.atlas.has("idle_nights"),"A shallow fresh catch resets even an empty pantry")
	dinner("soup")
	for depth in [3,8,13]:
		check(Game.start_dive(),"Start short dry return")
		Game.finish_dive(false,depth)
		check(Game.s.world.atlas.get("idle_nights",0)==[3,8,13].find(depth)+1,"Empty short dives count even after fresh stock")
		dinner("bread")
	check(Lab.discount(Game.s)==10,"Three short returns do not evade the supply penalty")
	check(Game.start_dive(),"Start failed trip")
	Game.finish_dive(true,55)
	check(Lab.discount(Game.s)==20,"A deep death does not restore normal prices")
	begin("endless",51)
	for i in 3:dinner("bread")
	check(Game.move_district(1) and Lab.discount(Game.s)==10,"Changing districts cannot reset a planet's counter")


func _ready() -> void:
	Game.test_mode=true
	Game.storage.folder="user://research-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	if DisplayServer.get_name()!="headless":photos=OS.get_environment("LAB_SHOTS")
	await _board()
	await _late()
	_legacy()
	_supply()
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("RESEARCH · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
