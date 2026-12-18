extends Node
const Dive=preload("res://game/world/expedition.gd")
const Camp=preload("res://game/screen/camp.gd")
const Market=preload("res://game/screen/market.gd")
const Sales=preload("res://game/world/bazaar.gd")
const Gems=preload("res://game/world/gems.gd")
var d
var folder:=""
var checks:=0
var failures:=0

func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

func photo(tag:String)->void:
	if folder.is_empty():return
	for i in 4:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(tag+".png"))

func enter()->void:
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)

func keypress(code:Key)->void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	get_viewport().push_input(event,true)

func at(site:Dictionary)->void:
	var cell:=Vector2i(site.x,site.y)
	d.rope.setup(d.cave,d.center_of(cell),220,[])
	d._update_position()
	d.view._focus=d.view._target()
	d.view.tick(1.0/60)
	d.hud.tick(1.0/60)

func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=false
	Game.s=Game._initial("story",42)
	var before:=Game.storage.folder
	Game.storage.folder="user://bazaar-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	if DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().is_empty():
		folder=OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(folder)
	Game.new_game("story")
	Game.go("base")
	Game.give("credits",1000)
	var camp:=Camp.new()
	add_child(camp)
	camp.open_book(2,"market")
	check(camp.overlay.confirm is Market,"Ship outfitter")
	await photo("ship")
	camp.free()
	Game.start_dive()
	enter()
	await get_tree().process_frame
	check(d.shops.sites.size()==6,"All six stores")
	var i:=0
	for site in d.shops.sites:
		check(not d.shops.use(d,d.NONE),"No remote trade")
		at(site)
		check(d.shops.near(d,site),"Open ledge "+str(i))
		if i==1 or i==2:
			d.rope.center.x+=22
			if not d.rope.fits(d.actor):d.rope.center.x-=44
			d._update_position()
			d.view.tick(1.0/60)
			await photo("stall"+str(i))
		keypress(KEY_E)
		check(d.card=="shop","Interaction E "+str(i))
		if d.card!="shop":continue
		if i==1:await photo("shop")
		if i==2:await photo("machine")
		if i==4:await photo("fox")
		var gem:String=Sales.ids(site).back()
		var bill:=Sales.quote(d,site,gem)
		var gold:int=Game.s.credits
		if bill.fee:
			Game.give(bill.token,9)
			check(not Sales.buy(d,site,gem) and Game.s.credits==gold,"Use field bag only")
			Game.carry(bill.token,bill.fee)
		check(not Sales.buy(d,site,"core"),"No missing item offered")
		check(Sales.buy(d,site,gem),"Grant "+gem)
		check(Game.s.credits==gold-Gems.PRICE[gem] and Gems.count(Game.s,gem)==1,"Exact currency")
		check(not Sales.buy(d,site,gem) and Gems.count(Game.s,gem)==1,"Daily limit")
		if i==1:
			d.hp-=37
			Game.carry("cap",2)
			check(Sales.buy(d,site,"heal") and d.hp==d.hp_max-2,"Barter medicine")
		if i==2:
			d.oxygen-=65
			check(Sales.buy(d,site,"refill") and d.oxygen==d.air_max-5,"Recharge oxygen")
		if i==3:
			Game.carry("ore",2)
			check(Sales.buy(d,site,"forge"),"Buyback")
		check(d.handle_back() and d.card.is_empty(),"Resume")
		check(not Sales.buy(d,site,gem),"Closed")
		d.rope.setup(d.cave,Vector2(10,-9),220,[])
		d._update_position()
		i+=1
	d.sync_save()
	var copy:Dictionary=Game.s.world.shops.duplicate(true)
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Save to disk")
	d.free()
	enter()
	check(Game.s.world.shops==copy,"Reopen with same ledger")
	var shop:Dictionary=d.shops.sites[0]
	at(shop)
	check(d.shops.use(d,d.shops.center(shop)) and not Sales.buy(d,shop,"ember"),"Bought gem stays sold")
	d.show_card("")
	d._finish(false)
	d.free()
	Game.start_dinner()
	Game.finish_dinner({"served":0})
	Game.start_dive()
	enter()
	for site in d.shops.sites:
		check(site.day==2 and site.sold.is_empty(),"Day restock")
	d.free()
	Game.new_scenario("story",42)
	Game.go("base")
	Game.start_dive()
	enter()
	check(d.shops.sites.is_empty() and not Game.s.world.has("shops"),"Legacy remains a small mine")
	d.free()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	Game.storage.folder=before
	await Sound.shutdown()
	print("BAZAAR · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
