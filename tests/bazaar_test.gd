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

func next_day()->void:
	d._finish(false)
	d.free()
	Game.start_dinner()
	Game.finish_dinner({"served":0})
	Game.start_dive()
	enter()

var frames:=0

func _sample(n:=1)->void:
	if folder.is_empty():return
	for repeat in n:
		await RenderingServer.frame_post_draw
		var path:=folder.path_join("buy%03d.png"%frames)
		check(get_viewport().get_texture().get_image().save_png(path)==OK,"Write sale frame")
		frames+=1

# --buy with BUY_DIR set records the east shaft. Simulate 60 Hz using
# real input, capturing every fifth step for 12 fps demonstration.
func _order()->void:
	Game.settings.hints=false
	folder=OS.get_environment("BUY_DIR")
	if not folder.is_empty():DirAccess.make_dir_recursive_absolute(folder)
	Game.new_game("story")
	Game.go("base")
	Game.s.site_x=10
	Game.s.credits=255
	Game.start_dive()
	Game.carry("ore",2)
	enter()
	var site:Dictionary=d.shops.sites[0]
	var target:Vector2=d.center_of(d.shops.center(site))
	check(not Gems.unlocked(Game.s,"ember"),"Initially locked")
	var gate:=Sales.quote(d,site,"ember")
	check(gate.reason.contains("镜钳岩蟹"),"Shows the boss requirement")
	print("Trade preset ",Game.s.credits," ore ",Game.count("ore",true)," at ",site)
	for i in 400:
		if d.hp<=0:break
		var offset:Vector2=target-d.actor
		var sink:bool=d.depth<site.y
		var mine:=Vector2.DOWN if sink else offset.normalized()
		var steer:=0 if sink else int(signf(offset.x))
		d.jet_held=offset.y< -20 and d.vel.y> -30
		d.advance(1.0/60,steer,sink,false,mine)
		if i%5==0:await _sample()
		if d.shops.near(d,site):
			print("Arrived ",i," frames ",frames," ore ",Game.count("ore",true))
			await _sample(5)
			keypress(KEY_E)
			check(d.card=="shop","Reach merchant before unlocking")
			keypress(KEY_UP)
			await photo("locked")
			keypress(KEY_ENTER)
			check(Gems.count(Game.s,"ember")==0 and Game.s.credits==255,"Attempt without victory rejected")
			keypress(KEY_E)
			# Resume the fixture with the 26 m kill already credited.
			d.fauna.Elites.reward({"elite":26})
			keypress(KEY_E)
			break
	check(d.card=="shop","Reach and open shaft vendor")
	if d.card=="shop":
		await _sample(6)
		var old:=Game.count("ore",true)
		keypress(KEY_UP)
		await _sample(12)
		keypress(KEY_ENTER)
		print("Transaction ",frames," credits ",Game.s.credits," ore ",Game.count("ore",true)," gem ",Gems.count(Game.s,"ember"))
		check(Game.s.credits==135 and Game.count("ore",true)==old-2 and Gems.count(Game.s,"ember")==1,"Real order at original price")
		await _sample(20)
		keypress(KEY_E)
		check(d.card.is_empty(),"Back to expedition")
		await _sample(7)
	d.free()
	await Sound.shutdown()
	print("BAZAAR ROUTE · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))

func _ready()->void:
	Game.test_mode=true
	if "--buy" in OS.get_cmdline_user_args():
		await _order()
		return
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
	Game.give("credits",1750)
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
	for i in d.shops.sites.size():
		if i>0:next_day()
		var site:Dictionary=d.shops.sites[i]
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
		check(bill.fee>0 and bill.cost>0,"No free crystals")
		var deed:int=Gems.DEEDS[gem]
		if i%2==0:
			check(not Gems.unlocked(Game.s,gem),"Requires that specific victory")
			Game.carry(bill.token,bill.fee)
			check(not Sales.buy(d,site,gem) and Game.count(bill.token,true)==bill.fee and Game.s.credits==gold,"Correct materials cannot bypass a boss")
			Game.s.bag.clear()
			d.fauna.Elites.reward({"elite":deed})
		check(Gems.unlocked(Game.s,gem),"Victory unlocks this pair of traders")
		Game.give(bill.token,9)
		check(not Sales.buy(d,site,gem) and Game.s.credits==gold,"Use field bag only")
		check(Game.carry(bill.token,bill.fee)==bill.fee,"Fee fits starting bag")
		var cores:=Game.count("carapace")
		check(not Sales.buy(d,site,"core"),"No missing item offered")
		check(Sales.buy(d,site,gem),"Grant "+gem)
		check(Game.s.credits==gold-Gems.PRICE[gem] and Gems.count(Game.s,gem)==1,"Exact currency")
		check(Game.count(bill.token,true)==0 and Game.count("carapace")==cores,"Only quoted items taken")
		check(Gems.price(Game.s,gem)==ceili(1.5*Gems.PRICE[gem]),"Increasing copy cost")
		check(not Sales.buy(d,site,gem) and Gems.count(Game.s,gem)==1,"Daily limit")
		for shop in d.shops.sites:
			var offered:String=Sales.ids(shop).back()
			check(Sales.quote(d,shop,offered).left==0,"All merchants share the cap")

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
	d.sync_save()
	var copy:Dictionary=Game.s.world.shops.duplicate(true)
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Save to disk")
	d.free()
	enter()
	check(Game.s.world.shops==copy,"Reopen with same ledger")
	var shop:Dictionary=d.shops.sites[0]
	at(shop)
	Game.carry("ore",2)
	check(d.shops.use(d,d.shops.center(shop)) and not Sales.buy(d,shop,"ember") and Gems.sold_today(Game.s),"Bought gem stays sold at the next merchant")
	d.show_card("")
	next_day()
	for site in d.shops.sites:
		check(site.day==7 and site.sold.is_empty(),"Day restock")
	shop=d.shops.sites[0]
	at(shop)
	Game.carry("ore",2)
	var before_copy:int=Game.s.credits
	check(d.shops.use(d,d.shops.center(shop)) and Sales.buy(d,shop,"ember"),"Unlocked trade replenishes")
	check(Game.s.credits==before_copy-180 and Gems.count(Game.s,"ember")==2,"Real payment for a second stone")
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
