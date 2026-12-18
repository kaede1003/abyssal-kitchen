extends "res://tests/local_meals_test.gd"
## Reuse the restaurant acceptance driver. Tests use real inventory
## transactions, order reservations, automatic garnish selection and saves.
const Dinner=preload("res://game/food/dinner.gd")
const Route=preload("res://game/food/forage_menu.gd")
const Sites=preload("res://game/field/planet_sites.gd")
const UI=preload("res://game/ui/ui.gd")
var folder:=""

func _planet(zone:int,kit:="standard")->void:
	begin("endless",42+zone)
	check(Game.s.biome==zone,"Biome comes from this seed")
	check(Route.native(Game.s)==Route.SPECIALS[zone],"A new endless world enables its own menu")
	if kit!="standard":check(Game.choose_kit(kit),"Morning kit selection")
	Game.s.climate=0
	Game.s.protected_sky=true

func _photo(label:String)->void:
	if folder.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,"Photograph "+label)

func _regional(zone:int)->void:
	_planet(zone,"light")
	var spec:Dictionary=Route.SPECIALS[zone]
	var source:String=spec.item
	check(Sites.FOOD[zone]==source and Sites.HARVEST[zone]==Game.item_name(source),"The local puzzle cache and menu use the same ingredient")
	var ordinary:="meat" if zone==0 else "cap"
	var dish:String=spec.dish
	Game.give(source,2)
	Game.s.stock.cap=0
	land({source:1,ordinary:4})
	check(Game.local_food_count()==5,"Native sample appears in the daily delivery tally")
	reload()
	check(Game.start_dinner(),"Prep")
	var screen:=Dinner.new()
	screen.theme=UI.make_theme()
	add_child(screen)
	screen.set_process(false)
	var cooking=screen.shift
	var plates:=[]
	cooking.served.connect(func(guest:Dictionary,fresh:bool,garnish:String):
		plates.append([guest.paid,fresh,garnish,guest.ingredient])
	)
	check(cooking.d.special==dish,"A regional recipe is suggested automatically")
	var entry=screen.menu[Shift.DISHES.find(dish)]
	check(entry.nameplate.text==spec.name and entry.quantity.text=="1份","Menu follows today's single special")
	check(entry.price.text==str(roundi((Game.recipes()[dish].price+spec.extra)*1.25)),"Signature price before service")
	check(cooking.specialty_count(dish)==1,"Old and new ingredients remain distinct")
	await _photo("menu%d"%zone)
	screen._begin()
	var first:=false
	for i in 640:
		if screen.stage=="report":break
		screen._choose()
		screen._process(.1)
		if not first and cooking.active("chef")>=0:
			first=true
			var customer:Dictionary=cooking.d.slots[cooking.active("chef")]
			check(customer.ingredient==source and customer.fresh and not customer.deep,"Premium label and origin locked in during cooking")
			check(Shift.dish_name(dish,source)==spec.name,"Ticket text")
			await _photo("ticket%d"%zone)
	var r:Dictionary=cooking.d.report
	check(plates.size()==r.served and plates[0].slice(1)==[true,"",source],"Exactly one service event per delivered plate")
	var paid:=0
	for plate in plates:paid+=int(plate[0])
	check(paid==r.earned,"Service events reflect the settled prices")
	check(r.get("specialties",{}).get(dish)==1 and Game.count(source)==2,"One regional order and no repeat from older stock")
	check(r.get("kit_bonus")==24 and r.yeast==2 and not r.has("deep_brew"),"Picker reward caps at three; no extra regional yeast")
	check(r.base+r.tips==r.earned and r.local_meals==4,"No double counting")
	check(screen.bonus_line.text.contains("采鲜小费") and screen.bonus_line.text.contains("24"),"Receipt displays the kit component")
	await _photo("bill%d"%zone)
	screen.free()

func _bounds()->void:
	begin()
	check(Game.choose_kit("light"),"Pick a gathering kit")
	land({"cap":1})
	check(not Game.choose_kit("heavy"),"Cannot change to a salvage kit after returning")
	var r:=dinner("soup",true)
	check(r.get("kit_bonus")==8,"Keep the return-day loadout through save and gear changes")
	begin()
	check(Game.choose_kit("heavy"),"Pick a salvage kit")
	land({"relic":1})
	r=dinner("bread",true)
	check(r.get("kit_bonus")==32 and Game.count("relic")==1 and r.yeast==0,"A showcase pays once without spending the treasure")
	land({"chip":1})
	r=dinner("bread",false,false)
	check(not r.has("kit_bonus"),"Unserved orders cannot pay showcase bonuses")
	land({"stone":1})
	r=dinner("bread")
	check(not r.has("kit_bonus"),"Yesterday's treasure cannot pay again")
	_planet(1,"light")
	Game.s.stock.cap=0
	land({"D038":1})
	r=dinner("soup")
	check(Game.count("D038")==0 and r.local_meals==1 and r.get("kit_bonus")==8,"A ship broth pays for the specialty ingredient")
	_planet(2)
	land({"D038":1})
	r=dinner("soup")
	check(Game.count("D038")==1 and r.yeast==0,"An imported item cannot claim another planet's premium")
	_planet(0)
	land({"D021":1,"meat":1})
	check(Game.process_sample("C021"),"Can choose to make a snack")
	r=dinner("grill",true)
	check(not r.has("specialties") and r.garnishes.get("P021")==1,"Sample converted to a garnish cannot also be a regional main")
	_planet(0)
	Game.s.world.continent.erase("routes")
	land({"D021":1,"meat":1})
	r=dinner("grill")
	check(not r.has("specialties") and not r.has("kit_bonus") and Game.count("D021")==1,"Earlier continental saves still use the original recipe")
	begin()
	land({"D021":1,"meat":1})
	r=dinner("grill")
	check(not r.has("specialties"),"Story menus unchanged")
	Game.new_scenario("endless",12)
	Game.go("base")
	Game.s.kit="heavy"
	land({"chip":1})
	r=dinner("bread")
	check(not r.has("kit_bonus") and r.yeast==2,"Legacy basins do not participate")

func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://regional-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	if DisplayServer.get_name()!="headless":folder=OS.get_environment("REGIONAL_PHOTOS")
	for zone in 3:await _regional(zone)
	_bounds()
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("REGIONAL MEALS · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
