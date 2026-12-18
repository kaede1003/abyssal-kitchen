extends "res://tests/local_meals_test.gd"
## Travel the six directed lanes in one campaign and serve every return dish.
## Seed each specimen through the expedition's bag. Fuel tanks are refilled to
## isolate the ship ledger, not to measure the number of shifts to take off.
const Trade=preload("res://game/core/freight.gd")
const Nav=preload("res://game/core/navigation.gd")
const Camp=preload("res://game/screen/camp.gd")
const UI=preload("res://game/ui/ui.gd")
var folder:=""

func _fly(zone:int,gate:=false)->void:
	Game.s.fuel=Game.s.max_fuel
	Game.s.shop.stove=1
	var sale:=Game.sale_value()
	var money:int=Game.s.credits
	var ticket:Dictionary=Trade.active(Game.s).duplicate(true)
	check(sale>0 and Game.launch(),"Launch with a store to sell")
	Game.finish_takeoff()
	if gate:
		var system:int=Game.s.solar.id
		check(Game.fly_to(Nav.GATE),"Jump gate")
		reload()
		check(Game.advance_flight(12) and system!=Game.s.solar.id,"Replace local chart")
		check(ticket==Trade.active(Game.s),"Jump retains the crate")
	var route:=-1
	# Prefer a previously visited port of the requested type.
	for planet in Game.s.routes:
		if planet.biome==zone and (route<0 or planet.seen):
			route=planet.orbit
	check(route>=0,"Receiving port exists")
	if Game.s.flight.at!=route:
		check(Game.fly_to(route),"Fly to receiver")
		reload()
		check(Game.advance_flight(11),"Arrive in orbit")
	check(not Trade.deliver(Game,ticket.id),"No payout in orbit")
	var known:bool=Game.s.routes[route].seen
	check(Game.land(route),"Land")
	check(Game.s.biome==zone and ticket==Trade.active(Game.s),"Correct landing, no implicit settlement")
	check(Game.s.shop.stove==0 and Game.s.credits==money+sale,"Only restaurant proceeds have arrived")
	check(not Trade.deliver(Game,ticket.id),"No payout during landing")
	reload()
	Game.go("base")
	print("Port ",Game.s.planet," revisit ",known," ticket ",ticket.id)

func _book(lane:int)->int:
	check(lane in Trade.offers(Game.s) and Trade.accept(Game,lane),"Choose a specific lane")
	var id:int=Trade.active(Game.s).id
	check(not Trade.accept(Game,lane),"Only one shipment")
	return id

func _prepare(lane:int,ticket:int)->void:
	var raw:=Trade.cargo(lane)
	Game.give(raw)
	var before:=Game.count(raw)
	check(not Trade.pack(Game,ticket),"Cannot use old cargo")
	land({raw:1})
	check(not Trade.pack(Game,ticket+1),"Stale ticket cannot claim this sample")
	check(Trade.pack(Game,ticket),"Seal this day's regional cargo")
	check(not Trade.pack(Game,ticket),"Seal once")
	check(Game.count(raw)==before and Game.local_food_count(raw)==0,"One debit and no double local use")
	check(not Trade.deliver(Game,ticket),"Cannot deliver at home")
	reload()
	check(Trade.active(Game.s).sealed,"Persist the crate")

func _routes()->void:
	begin("endless",42)
	for lane:int in [0,3,4,1,5,2,0]:
		var id:=_book(lane)
		_prepare(lane,id)
		var earned:=Trade.cards(Game.s).has(str(lane))
		if id==1:
			_fly(2)
			check(not Trade.deliver(Game,id),"Wrong planet type")
		_fly(Trade.target(lane),id==4)
		check(Trade.ready(Game.s),"Confirmation now possible")
		var prior:int=Game.s.credits
		var plate:=Trade.gift(lane)
		check(Game.count(plate)==0 and not Trade.deliver(Game,id-1),"No automatic reward for docking")
		check(Trade.deliver(Game,id),"Captain confirms delivery")
		check(not Trade.deliver(Game,id) and not Trade.withdraw(Game,id),"Double-click protection")
		reload()
		check(Game.s.credits==prior+Trade.reward(lane),"Exactly one cash settlement")
		check(Game.count(plate)==(0 if earned else 1),"Only the first crossing earns a dish")
		check(Trade.cards(Game.s)[str(lane)].count==(2 if earned else 1),"Crossing recorded")
		if not earned:
			check(Game.s.book.seen.has(plate) and Game.field_offer().id==plate,"Reward is a real collectible garnish")
			Game.give("cap",4)
			Game.s.climate=0
			Game.s.protected_sky=true
			var bill:=dinner("soup",id==1)
			check(bill.get("garnishes",{}).get(plate,0)==1 and Game.count(plate)==0,"A diner actually bought "+plate)
			check(bill.bonus_sales>=int(Game.Records.row(plate).sell),"Garnish paid full listed price")
	check(Trade.cards(Game.s).size()==6 and Game.s.stats.freight_orders==7,"All six stamps and one repeat")

func _bounds()->void:
	begin()
	check(not Trade.accessible(Game.s) and not Trade.accept(Game,0),"No shipping during the repair story")
	begin("endless",42)
	Game.s.world.continent.erase("routes")
	check(not Trade.accessible(Game.s),"Legacy charts do not promise local supplies")
	begin("endless",42)
	check(not Trade.accept(Game,3),"No pickup in a different biome")
	var id:=_book(0)
	land({"D021":1},true)
	check(not Trade.pack(Game,id),"Cloning cannot duplicate a sample")
	check(Trade.withdraw(Game,id) and Game.count("D021")==0,"Unsealed cancellation returns nothing")
	dinner()
	id=_book(1)
	land({"D021":1})
	check(Trade.pack(Game,id) and Trade.withdraw(Game,id),"Unseal into regular pantry")
	check(not Trade.withdraw(Game,id) and Game.count("D021")==1 and Game.local_food_count("D021")==0,"No second refund or fresh tag")
	id=_book(0)
	check(not Trade.pack(Game,id),"Refund is not fresh")
	var malformed:Dictionary=Game.s.duplicate(true)
	malformed.freight.active.lane=-1
	check(not Trade.valid(malformed) and not Trade.accessible(malformed),"Corrupt order is never payable")

func _key(code:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	get_viewport().push_input(e,true)

func _capture(label:String)->void:
	if folder.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,"Photo "+label)

func _open()->Control:
	var camp:=Camp.new()
	camp.theme=UI.make_theme()
	UI.place(self,camp,UI.RECT)
	if camp.modal_id=="haul":camp.close_modal()
	camp.open_book(4)
	return camp

func _interface()->void:
	begin("endless",42)
	land({"D021":1})
	var camp:=_open()
	var button:Button=camp.overlay.find_child("Freight",true,false)
	check(button!=null,"Journal entry")
	if not button:
		camp.free()
		return
	await _capture("journal")
	button.pressed.emit()
	var board=camp.overlay.confirm
	check(board!=null and board.lane==0 and board.plan=="accept","Choose between two local offers")
	_key(KEY_RIGHT)
	check(board.lane==1,"Select ice world")
	await _capture("choose")
	_key(KEY_ENTER)
	check(board.plan=="pack" and Game.count("D021")==1,"Order accepted, no automatic debit")
	_key(KEY_ENTER)
	check(not Trade.active(Game.s).sealed,"Reject the double press")
	board._process(.3)
	await _capture("packing")
	_key(KEY_ENTER)
	check(Trade.active(Game.s).sealed and board.confirm.disabled and Game.count("D021")==0,"Ready for transit")
	var id:int=Trade.active(Game.s).id
	check(camp.overlay.handle_back() and camp.overlay.frame.visible,"Back to journal")
	camp.free()
	_fly(2)
	camp=_open()
	_key(KEY_F)
	board=camp.overlay.confirm
	check(board!=null and board.order==id and board.plan=="check","Ready after real landing")
	if board:
		var initial:int=Game.s.credits
		_key(KEY_ENTER)
		check(board.plan=="deliver" and Game.s.credits==initial,"Review before payment")
		await _capture("confirm")
		board._process(.3)
		_key(KEY_ENTER)
		check(Trade.active(Game.s).is_empty() and Game.s.credits==initial+Trade.reward(1),"Paid once")
		check(Game.count("P079")==1 and board.stamps[1].material==null,"Correct dish inked")
		await _capture("signed")
	camp.free()

func _ready()->void:
	Game.test_mode=true
	Game.settings.autopause=false
	Game.settings.motion=false
	Game.storage.folder="user://freight-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	if DisplayServer.get_name()!="headless":folder=OS.get_environment("FREIGHT_SHOTS")
	if not folder.is_empty():DirAccess.make_dir_recursive_absolute(folder)
	_bounds()
	_routes()
	await _interface()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("FREIGHT · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
