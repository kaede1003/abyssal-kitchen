extends Node
## Focused orbit tests, with prepared manifest and fuel. The separate
## endless_campaign scene flies and lands without responding to any offer.
const Chart=preload("res://game/screen/chart.gd")
const Event=preload("res://game/core/route_event.gd")
const Nav=preload("res://game/core/navigation.gd")
var chart:Chart
var checks:=0
var failures:=0
var folder:=""


func check(ok:bool,reason:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		push_error(reason)
	return ok


func _mount()->void:
	if is_instance_valid(chart):chart.free()
	chart=Chart.new()
	chart.size=Vector2(1440,810)
	add_child(chart)
	chart.set_process(false)


func _start()->void:
	Game.new_game("endless",51)
	Game.give("yeast",6)
	for i in 6:check(Game.make_fuel(),"Fill the test rig")
	_orbit()


func _orbit()->void:
	check(Game.launch(),"Launch from camp")
	Game.finish_takeoff()
	_mount()


func _press(code:Key)->void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	chart._unhandled_input(event)


func _reload()->void:
	var balance:int=Game.s.credits
	var stock:Dictionary=Game.s.stock.duplicate()
	var fuel:int=Game.s.fuel
	var previous:=Event.pending(Game.s).duplicate(true)
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Valid disk round trip")
	check(Game.s.credits==balance and Game.s.stock==stock and Game.s.fuel==fuel,"Preserve cargo, cash and fuel")
	check(Event.pending(Game.s)==previous,"Restore exactly the same contact")
	_mount()


func _shot(name:String)->void:
	if folder.is_empty():return
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	check(image.save_jpg(folder.path_join(name+".jpg"),.93)==OK,"Capture "+name)


func _matrix()->void:
	_start()
	for origin in Nav.ORBITS:
		var crews:Dictionary={}
		for port in Nav.ORBITS:
			if origin==port:continue
			var forward:=Event._route(Game.s,origin,port)
			var reverse:=Event._route(Game.s,port,origin)
			check(forward.code==reverse.code and forward.kind==reverse.kind,"Reverse flight never creates a second copy")
			crews[forward.kind]=true
		check(crews.size()==3,"Three distinct opportunities from any fresh port")
	check(Event.preview(Game.s,Nav.GATE).is_empty(),"No signal at the star gate")
	check(Event.preview(Game.s,Nav.ORIGIN).is_empty(),"No self trade")


func _route(kind:int)->Dictionary:
	for target in Nav.ORBITS:
		var offer:=Event.preview(Game.s,target)
		if offer.get("kind")==kind:return offer
	return {}


func _trade(kind:int,index:int)->void:
	_start()
	var e:=_route(kind)
	if not check(not e.is_empty(),"Route exists"):return
	var q:=Event.quote(e,index)
	if q.gain in Game.Catalog.SALVAGE:
		check(not Game.Catalog.can_buy(q.give) and q.give in ["pearls","yeast"],"Orbit offers require a real harvest or fresh meal")
	Game.give(q.give,q.units)
	var alternate:=Event.quote(e,1-index)
	if index==0:Game.give(alternate.give,alternate.units)
	var reserve:=int(Game.count(alternate.give))
	var cost:int=Game.count(q.give)
	var reward:int=Game.count(q.gain)
	var old:int=Game.s.fuel
	var fare:=Nav.charge(Game.s,e.port)
	if index==0 and kind==0:
		chart.using_keys=true
		chart.selected=e.port
		chart._tick(0)
		await _shot("preview")
	_press(KEY_1+int(e.port))
	if not check(chart.radio.visible and Nav.busy(Game.s),"Ticket on successful departure"):return
	chart._tick(.77)
	if index==0 and kind==0:await _shot("transit")
	_reload()
	check(not Event.respond(Game,e.code,index),"No exchange before arrival")
	check(not chart.action.visible and not chart.radio.choices[index].visible,"No premature action")
	check(not Game.land(e.port),"No landing before arrival")
	chart._tick(8.0)
	_reload()
	check(chart.action.visible and chart.radio.visible,"Landing and exchange coexist")
	check(not chart.radio.get_rect().intersects(chart.action.get_rect()),"Keep the landing control clear")
	if index==0:
		check(not chart.radio.choices[0].disabled and not chart.radio.choices[1].disabled,"Allow a real choice when both offers are affordable")
		await _shot("offer%d"%kind)
	check(not Event.respond(Game,e.code+"x",index),"Refuse stale UI tokens")
	check(not Event.respond(Game,e.code,3),"No out-of-range slot")
	check(not Game.fly_to(e.port) and Event.pending(Game.s).code==e.code,"A rejected trip preserves the offer")
	# Exercise the mouse callback as well as the non-numeric keyboard shortcut.
	if index==0:chart.radio.choices[index].pressed.emit()
	else:_press(KEY_E)
	check(Game.count(q.give)==cost-q.units and Game.count(q.gain)==reward+q.amount,"Exact exchange at listed values")
	check(not Event.respond(Game,e.code,1-index) and Game.count(alternate.give)==reserve,"A contact cannot be paid for twice")
	check(Game.s.fuel==old-fare,"No fuel cost beyond the ticket")
	check(not chart.radio.visible and chart.action.visible,"Accept without changing orbit")
	check(Game.s.stats.get("route_trades",0)==1,"One transaction")
	_reload()
	check(not Event.respond(Game,e.code,index) and Game.count(q.gain)==reward+q.amount,"No repeat after save")
	_press(KEY_L)
	check(Game.s.phase=="landing","Normal landing after exchange")
	Game.go("base")
	_orbit()
	check(Event.preview(Game.s,Nav.ORIGIN).is_empty(),"Reverse leg already settled")
	_press(KEY_1+Nav.ORIGIN)
	chart._tick(8.0)
	check(not chart.radio.visible and chart.action.visible,"Return without respawning the award")


func _pass()->void:
	_start()
	var e:=_route(0)
	_press(KEY_1+int(e.port))
	chart._tick(8.0)
	var cash:int=Game.s.credits
	var cargo:Dictionary=Game.s.stock.duplicate()
	check(chart.radio.choices[0].disabled and not Event.respond(Game,e.code,0),"Insufficient materials")
	check(chart.radio.visible and chart.action.visible and Game.s.stock==cargo and Game.s.credits==cash,"Missing cargo never strands the ship")
	_press(KEY_X)
	check(not chart.radio.visible and Game.s.stock==cargo and Game.s.credits==cash,"Explicit skip spends nothing")
	_reload()
	check(not chart.radio.visible,"Skipped contact stays closed")
	_press(KEY_L)
	check(Game.s.phase=="landing","Can land after skip")
	_start()
	_press(KEY_1+int(e.port))
	chart._tick(8.0)
	_press(KEY_L)
	check(Game.s.phase=="landing" and Game.s.solar.contacts.get(e.code)==Event.SKIP,"Direct landing closes contact")
	_start()
	_press(KEY_1+int(e.port))
	chart._tick(8.0)
	_press(KEY_3)
	check(Game.s.solar.contacts.get(e.code)==Event.SKIP and not Event.respond(Game,e.code,0),"Changing planets discards the previous transmission")
	chart._tick(8.0)
	chart._jump()
	chart._tick(8.0)
	check(not chart.radio.visible and Game.s.solar.home==-1,"Jump does not carry old contacts")
	_start()
	check(Nav.start(Game.s,e.port),"Simulate a flight started on an earlier build")
	_reload()
	chart._tick(8.0)
	check(not chart.radio.visible and chart.action.visible,"Older saves still reach orbit")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			folder=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(folder)
	var old:=Game.storage.folder
	Game.storage.folder="user://radio-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	_matrix()
	for kind in 3:
		for index in 2:await _trade(kind,index)
	_pass()
	if is_instance_valid(chart):chart.free()
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	Game.storage.folder=old
	await Sound.shutdown()
	print("ROUTE EVENTS · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
