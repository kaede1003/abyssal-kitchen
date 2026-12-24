extends SceneTree
## Drive the camp's real workshop and signal routes with viewport-local input.
## godot --headless --script res://tests/workshop_test.gd
var game
var camp
var store
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = root.get_node("Game")
	game.test_mode = true
	game.settings.motion = false
	game.settings.hints = true
	game.settings.autopause = false
	root.get_node("Sound").set_levels(0,0,0)
	game.s = game._initial("story",42)
	game.s.phase = "base"
	camp = load("res://game/screen/camp.gd").new()
	camp.size = Vector2(1440,810)
	camp.theme = load("res://game/ui/ui.gd").make_theme()
	root.add_child(camp)
	await process_frame
	_open(0)
	await process_frame
	_navigation()
	_trade()
	_upgrades()
	_quests()
	_flights()
	camp.free()
	await root.get_node("Sound").shutdown()
	print("WORKSHOP · %d checks | %d failed" % [checks,failures])
	quit(1 if failures else 0)


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(text)


func _open(number: int, id := "") -> void:
	camp.open_book(number,id)
	store = camp.overlay
	_check(camp.modal_id=="workshop","Mounted workshop")
	_check(not camp.hud.visible,"Only the active HUD is visible")


func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	root.push_input(key,true)


func _button(key: String) -> Button:
	var host: Control = store.confirm if is_instance_valid(store.confirm) else store.frame
	var btn: Button = host.find_child(key,true,false)
	_check(btn!=null,"Missing button "+key)
	return btn


func _click(key: String) -> void:
	var btn := _button(key)
	if not btn: return
	_check(btn.visible and not btn.disabled,"Available control "+key)
	_pointer(btn)


func _pointer(btn: Button) -> void:
	var box := btn.get_global_rect()
	_check(Rect2(0,0,1440,810).encloses(box),"Control outside visible area "+btn.name)
	var p := box.get_center()
	var move := InputEventMouseMotion.new()
	move.position = p
	move.global_position = p
	root.push_input(move,true)
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		click.pressed = down
		click.position = p
		click.global_position = p
		root.push_input(click,true)


func _navigation() -> void:
	for i in 5:
		_click("Tab_%d" % i)
		_check(store.page==i,"Tab %d" % i)
	_key(KEY_RIGHT)
	_check(store.page==0,"Right wraps")
	_key(KEY_UP)
	_check(store.pick[0]=="pulse","Previous item wraps")
	_key(KEY_DOWN)
	_check(store.pick[0]=="rope","Next item wraps")
	_check(_button("Upgrade").disabled,"Insufficient materials lock")
	_key(KEY_Q)
	_check(game.s.weapon=="pulse","Weapon key")
	_click("Swap")
	_check(game.s.weapon=="blade","Weapon button")
	_click("Profile")
	_check(camp.modal_id=="chef","C and 1 lead to different tools")
	_pointer(camp.overlay.panel.buttons.go_gear)
	store = camp.overlay
	_check(camp.modal_id=="workshop" and store.page==0,"Return from profile to upgrades")
	_key(KEY_TAB)
	_check(not is_instance_valid(camp.overlay) and camp.hud.visible,"Tab restores the live camp")
	_open(0)
	_click("Key_close")
	_check(not is_instance_valid(camp.overlay) and camp.hud.visible,"Close button restores the camp")
	_open(0)
	_click("Restock")
	_check(store.page==2 and store.pick[2]=="stone","Buy missing ingredients")


func _trade() -> void:
	var s: Dictionary = game.s
	var balance: int = s.credits
	var before: int = game.count("stone")
	_click("TradeBuy")
	_check(game.count("stone")==before+1 and s.credits==balance-15,"Purchase a single unit")
	_click("TradeSell")
	_check(game.count("stone")==before and s.credits==balance-12,"Sell a single unit")
	_click("Entry_relic")
	_check(not store.frame.find_child("TradeBuy",true,false) and _button("TradeSell").disabled,"No purchase offer for a relic")
	_click("Supplies")
	_check(_button("Supply_market").disabled,"Merchant is away")
	var kits: int = s.consumables.med
	_click("Supply_med")
	_check(s.consumables.med==kits+1 and s.credits==balance-30,"Supply purchase and updated price")
	_check(_button("Supply_med").disabled,"Supply locks when out of money")
	_key(KEY_2)
	_check(store.page==2 and is_instance_valid(store.confirm),"Popup blocks tab shortcuts")
	_check(camp.handle_back() and not is_instance_valid(store.confirm),"Back dismisses only the station")
	s.credits = 25000
	s.market = true
	s.market_left = 2
	s.consumables.med = 9
	store.select(2,"market")
	_check(_button("Supply_med").disabled,"Nine-item cap")
	for id in ["air","bomb"]:
		var count: int = s.consumables[id]
		_click("Supply_"+id)
		_check(s.consumables[id]==count+1,"Bought "+id)
	_click("Supply_market")
	_check(s.market_left==1 and s.fuel==1,"Black market fuel")
	_click("Supply_market")
	_check(_button("Supply_market").disabled and s.fuel==2,"Limited trader stock")
	_click("Back")
	_check(not is_instance_valid(store.confirm),"Return to trading")
	for item in ["crystal","chip","relic"]:
		_click("Entry_"+item)
		var cash:int=s.credits
		_check(not store.frame.find_child("TradeBuy",true,false) and store.frame.find_child("SellOnly_"+item,true,false)!=null,"No cash route for "+item)
		_check(not game.trade(item,true,5) and s.credits==cash,"Reject bulk orders even with cash")
		game.give(item)
		store.select(2,item)
		_click("TradeSell")
		_check(game.count(item)==0 and s.credits==cash+game.Catalog.ITEMS[item][3],"Keep ordinary resale price")
	_click("Entry_core")
	_click("Dock")
	_check(store.page==3 and _button("Refine_core").disabled,"Reserve the story core")
	_check(_button("Repair").disabled,"Not enough materials to repair")


func _upgrades() -> void:
	var s: Dictionary = game.s
	for id in s.stock: s.stock[id] = 200
	for section in 2:
		_key(KEY_1+section)
		_check(store.page==section,"Open upgrade category")
		var levels: Dictionary = s.gear if section==0 else s.shop
		var target := 4 if section==0 else 2
		for id in levels:
			_click("Entry_"+id)
			_check(store.pick[section]==id,"Pick "+id)
			for i in range(int(levels[id]),target):
				var price: Dictionary = game.upgrade_cost(id)
				var coins: int = s.credits
				_click("Upgrade")
				_check(levels[id]==i+1 and s.credits==coins-price.credits,"Upgrade "+id)
			_check(_button("Upgrade").disabled,"Maximum level "+id)
	for hull in 5:
		game.Records.hull_info(s,hull)
		_check(store._attribute_text("seats",s.shop.seats)=="%d 席" % (s.base_seats+s.shop.seats),"Ship seats")
		var mass: String = store._attribute_text("pack",s.gear.pack).split(" ")[0]
		_check(is_equal_approx(mass.to_float(),game.attr("weight")),"Ship carry bonus")
		var speed: String = store._attribute_text("drill",s.gear.drill).trim_prefix("×")
		_check(is_equal_approx(speed.to_float(),game.attr("drill")),"Ship drill bonus")


func _quests() -> void:
	var s: Dictionary = game.s
	s.new_quest = true
	s.quest = {"item":"cap","qty":2,"reward":85,"client":"远航客"}
	var before: int = s.credits
	var caps: int = game.count("cap")
	_key(KEY_5)
	_check(not s.new_quest,"Acknowledge unread quest")
	_click("Deliver")
	_check(s.quest.is_empty() and s.credits==before+85 and game.count("cap")==caps-2,"Contract delivery")
	for i in 8: game.log_line("测试记录 %d" % i)
	_click("Journal_log")
	var log_scroll := store.find_child("LogScroll", true, false) as ScrollContainer
	_check(log_scroll != null and _button("Prev") == null and _button("Next") == null,"Logs use ScrollContainer without pager")
	_click("Journal_trophies")
	for id in game.Catalog.REWARDS:
		_click("Award_"+id)
		_check(store.award==id,"Inspect medal "+id)
	_click("Medals")
	_check(camp.modal_id=="medals","Detailed collection via the story medals")
	camp.close_modal()
	_open(3)


func _flights() -> void:
	var s: Dictionary = game.s
	s.fuel = 0
	s.repaired = 0
	for i in 3:
		_check(_button("Refine_core").disabled,"Story core reserved before repair")
		_click("Repair")
		_check(s.repaired==i+1,"Repair step "+str(i))
	_click("Refine_yeast")
	_click("Refine_core")
	_check(s.fuel==8,"Fuel recipes")
	s.fuel = s.max_fuel-1
	_click("Refine_yeast")
	_check(s.fuel==s.max_fuel and _button("Refine_yeast").disabled,"Clamp fuel to ship capacity")
	_check(_button("Leave").disabled,"Boss and clues required in story")
	s.boss_dead = true
	s.clues = 3
	s.world.lost = [{}]
	store.select(3)
	_click("Leave")
	_check(is_instance_valid(store.confirm) and s.phase=="base","No launch without confirmation")
	_click("Cancel")
	_check(not is_instance_valid(store.confirm) and s.phase=="base","Cancel returns to dock")
	_click("Leave")
	_click("Launch")
	_check(s.phase=="ending" and s.prepaid==3 and s.story_complete,"Confirmed departure")
