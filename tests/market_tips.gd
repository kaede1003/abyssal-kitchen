extends "res://tests/local_meals_test.gd"
## Compare matched nights with actual wholesale purchases, deliveries and
## banking. Isolate the restaurant by supplying fixed ingredient baskets.
const Dinner=preload("res://game/food/dinner.gd")
const UI=preload("res://game/ui/ui.gd")
const BASKETS:={
	"pantry":{},
	"shaft":{"ore":1},
	"shallow":{"meat":1},
	"catch":{"meat":3,"eel":2,"spice":1},
	"ember":{"meat":3,"eel":2,"spice":1,"cinder":1},
}
const NIGHTS:=12
var captures:=""


func setup(stove:=2)->void:
	begin()
	Game.s.climate=0
	Game.s.protected_sky=true
	Game.s.shop.stove=stove
	Game.s.shop.seats=2
	Game.s.credits=9000
	Game.s.rep=100
	Game.s.stock.clear()


func provision(id:String,qty:int)->void:
	for item in Game.recipes()[id].cost:
		var missing:=qty-Game.count(item)
		if missing>0:check(Game.trade(item,true,missing),"Buy "+item)


func trial(kind:String,id:="feast")->Dictionary:
	setup(0 if id=="soup" else 2)
	var start:int=Game.s.credits
	var gross:=0
	var spent:=0
	var crystals:=0
	var covers:=0
	var seconds:=0.
	for day in NIGHTS:
		if kind!="pantry":
			check(Game.start_dive(),"Live haul")
			for item in BASKETS[kind]:
				var n:int=BASKETS[kind][item]
				check(Game.carry(item,n)==n,"Carry "+item)
			Game.finish_dive(false,115 if kind=="ember" else 14)
		var cash:int=Game.s.credits
		provision(id,10)
		spent+=cash-int(Game.s.credits)
		check(Game.start_dinner(),"Start")
		var shift:=Shift.new()
		check(shift.select(id) and shift.begin(),"Stocked all ten plates")
		for i in 800:
			if shift.d.stage=="report":break
			shift.choose()
			shift.advance(.1)
		var r:Dictionary=shift.d.report
		check(shift.d.stage=="report" and r.served==10 and r.dishes.get(id)==10,"Ten paying diners")
		check(r.base+r.tips==r.earned,"No hidden credit")
		gross+=int(r.earned)
		crystals+=int(r.yeast)
		covers+=int(r.served)
		seconds+=shift.d.clock
		Game.finish_dinner(r)
	check(Game.s.credits==start+gross-spent and gross==Game.s.stats.earned,"Budget matches bank")
	print("BENCH ",kind," ",id," covers ",covers," purchases ",spent," earned ",gross," net ",gross-spent," yeast ",crystals," service s ",snappedf(seconds,.1))
	return {"net":gross-spent,"earned":gross,"spent":spent,"yeast":crystals}




func take(tag:String)->void:
	if captures.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(captures.path_join(tag+".png"))==OK,"Screenshot "+tag)


func key(screen:Dinner,id:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=id
	e.pressed=true
	screen._unhandled_input(e)


func mount()->Dinner:
	var screen:=Dinner.new()
	screen.theme=UI.make_theme()
	add_child(screen)
	screen.set_process(false)
	return screen


func pairing()->void:
	setup()
	provision("soup",10)
	check(dinner("soup").get("signature","")=="soup","Record only paid signature")
	reload()
	land({"meat":3,"eel":2,"spice":2,"cap":1,"cinder":2})
	provision("feast",9)
	check(Game.start_dinner(),"Open pairing")
	var shift:=Shift.new()
	check(shift.reserve_course("ember"),"Ember on the same bill")
	var cash:int=Game.s.credits
	var screen:=mount()
	check(screen.shift.d.special=="feast" and screen.shift.companion()=="soup","Non-overlapping pair")
	check("双味席" in screen.reserve.button.tooltip_text,"Hover preview")
	key(screen,KEY_R)
	check(screen.shift.d.reserve and not screen.shift.d.has("duo"),"Bread-only alternative unchanged")
	key(screen,KEY_R)
	check(screen.shift.d.get("duo")=="soup" and not screen.shift.d.reserve and screen.menu[0].companion,"Second guest receives a different dish")
	check("双味席" in screen.reserve.caption.text,"Choice visible")
	check(Game.count("cap")==1 and Game.count("cinder")==2 and Game.s.credits==cash,"Preview cannot consume food")
	await take("duo")
	var bad:=Game.s.duplicate(true)
	bad.dinner.duo="rice"
	check(not Game.storage._valid(bad),"Cannot reuse eel")
	screen.free()
	reload()
	screen=mount()
	check(screen.shift.d.duo=="soup","Paired prep restored")
	key(screen,KEY_ENTER)
	check(screen.stage=="service","Open private dinner with flight")
	for w in [2,3,1,2,3]:
		key(screen,KEY_X)
		check(screen.shift.d.speed==w,"Cycle service speed")
	var resumed:=false
	var during:=false
	var time:=0.
	for i in 1200:
		if screen.stage=="report":break
		if not during:
			var slots:Array=screen.shift.d.slots
			if slots[1].get("state")=="wait":
				check(slots[0].get("dish")=="feast" and slots[1].get("dish")=="soup","Real alternate order")
				key(screen,KEY_2)
				key(screen,KEY_1)
				during=true
		else:
			key(screen,KEY_SPACE)
		screen._process(1./60.)
		time+=1./60.
		if screen.shift.d.report.served==1 and not resumed:
			check(screen.shift.d.report.get("table_bonus",0)==0 and screen.shift.d.report.get("second_taste",false),"Second plate paid first, no advance reward")
			screen.free()
			reload()
			screen=mount()
			check(screen.shift.d.speed==3,"Keep chosen speed")
			resumed=true
	var r:Dictionary=screen.shift.d.report
	check(screen.stage=="report" and resumed and r.served==10 and r.lost==0,"Finish all seats after save")
	check(r.get("dishes",{}).get("soup")==1 and r.dishes.get("feast")==9,"Only one secondary booking")
	check(r.get("picked")==3 and r.get("blends")==2 and r.get("deep_course",false),"First three, first two blends, one rare plate")
	check(r.get("rotation",false) and r.get("table_bonus")==172,"42+48+24+16+42 exactly once")
	check(r.get("course")=="ember" and r.course_surcharge==68,"Private course remains a separate fee")
	check(Game.s.credits==cash+r.earned and r.earned==r.base+r.tips,"Pair tips part of receipt")
	check(Game.count("cap")==0 and Game.count("cinder")==0,"Real inventory")
	check(Shift.Market.valid(Game.s) and is_instance_valid(screen.bonus_line) and "双味席   +42" in screen.bonus_line.tooltip_text and "风味小费 +172" in screen.bonus_line.text,"Pair and itemization")
	print("Dual service input s ",snappedf(time,.01)," simulated ",snappedf(screen.shift.d.clock,.01)," bonus ",r.get("table_bonus",0)," yield ",r.earned)
	await take("paid")
	var balance:int=Game.s.credits
	screen.free()
	reload()
	screen=mount()
	check(screen.stage=="report" and Game.s.credits==balance,"Reload receipt once")
	screen.free()
	Game.finish_dinner(r)
	bad=Game.s.duplicate(true)
	bad.report.table_bonus+=1
	check(not Game.storage._valid(bad),"Reject changed grant")
	bad=Game.s.duplicate(true)
	bad.report.picked=4
	check(not Game.storage._valid(bad),"No fourth grant")
	reload()
	provision("feast",10)
	check(Game.start_dinner(),"Open a stocked menu")
	screen=mount()
	check("55%" in screen.menu[4].button.tooltip_text,"Repeated advanced pantry rate")
	screen.free()


func restrictions()->void:
	setup()
	provision("feast",6)
	Game.give("cap",3)
	check(Game.start_dinner(),"Pantry menu")
	var shift:=Shift.new()
	shift.select("feast")
	shift.toggle_policy()
	shift.toggle_policy()
	check(not shift.d.has("duo") and not shift.d.reserve,"No dual from pantry stock")
	setup()
	land({"meat":1,"cap":1})
	Game.give("spice")
	check(Game.start_dinner(),"Alternate menu")
	shift=Shift.new()
	shift.select("skewer")
	shift.toggle_policy()
	shift.toggle_policy()
	check(shift.d.get("duo")=="soup","Independent food")
	shift.select("soup")
	check(not shift.d.has("duo"),"Changing signature removes pairing")
	shift.toggle_policy()
	shift.toggle_policy()
	check(shift.d.get("duo")=="skewer","Cycle alternative")
	Game.give("meat",-1)
	Game.give("meat")
	check(not shift.begin(),"No substituted purchase after preview")
	shift.toggle_policy()
	check(shift.begin(),"Return to standard service")
	setup(0)
	Game.s.stock={}
	Game.s.credits=0
	var r:=dinner()
	check(r.served>0 and Game.s.credits>0 and not r.has("table_bonus"),"Starter soup and bread keep a bankrupt pilot trading")
	setup()
	land({"meat":1,"cap":1})
	Game.s.stock={"meat":1,"cap":1,"spice":1}
	check(Game.start_dinner(),"Failed shift")
	shift=Shift.new()
	shift.select("skewer")
	shift.toggle_policy()
	shift.toggle_policy()
	check(shift.begin(),"Open a paired menu")
	for i in 1000:
		if shift.d.stage=="report":break
		shift.advance(.1)
	check(shift.d.report.served==0 and not shift.d.report.has("table_bonus") and not shift.d.report.has("signature"),"Unpaid tickets do not persist")


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://market-tips-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	Game.settings.hints=true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			captures=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(captures)
	var money:={}
	for kind in BASKETS:money[kind]=trial(kind)
	var starter:=trial("pantry","soup")
	check(starter.net==1944 and money.pantry.net>starter.net,"Starter trade stays solvent")
	check(money.pantry.net>=1900 and money.pantry.net<2400 and money.shaft.net<5300,"Limit stock arbitrage")
	check(money.shallow.net>money.shaft.net and money.catch.net>=7800 and money.ember.net>money.catch.net,"Active food produces better margins")
	check(money.ember.net<10000 and money.pantry.yeast==0 and money.ember.yeast==48,"Limit inflation and preserve fuel")
	await pairing()
	restrictions()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("MARKET TIPS · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
