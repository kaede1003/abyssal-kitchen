extends "res://tests/convoy_dinner.gd"
## The rescue result is a fixture. Order selection, cooking, payment, saving,
## reopening, changing planets and seating still go through the real game.
const Bento=Shift.Bento


func _prepare(cargo:int,route:int)->void:
	begin("endless",51)
	Game.s.shop.stove=1
	Game.s.shop.hangar=1
	Game.s.protected_sky=true
	Game.s.climate=0
	for item in ["cap","eel","spice","pearls"]:Game.s.stock[item]=1
	dock([cargo,1-cargo,route])
	check(Game.start_dinner(),"Open bento test")


func _same(a:Variant,b:Variant,path:="")->bool:
	# Floating point timers are rounded through JSON. No tolerance is
	# applied to order states, ingredient counts or prices.
	if a is float and b is float:return absf(a-b)<1e-10
	if a is Array and b is Array and a.size()==b.size():
		for i in a.size():
			if not _same(a[i],b[i],path+"/"+str(i)):return false
		return true
	if a is Dictionary and b is Dictionary and a.size()==b.size():
		for k in a:
			if not b.has(k) or not _same(a[k],b[k],path+"/"+str(k)):return false
		return true
	if a==b:return true
	print("Different values at ",path,": ",a," and ",b)
	return false


func _twice(screen:Dinner)->Dinner:
	var cash:int=Game.s.credits
	var stock:Dictionary=Game.s.stock.duplicate(true)
	# Loading intentionally normalises whole-number timer floats to ints.
	var before:Dictionary=Game.storage._as_ints(Game.s.dinner.duplicate(true))
	screen.free()
	for i in 2:
		reload()
		check(not Game.storage.recovered and Game.s.stock==stock and Game.s.credits==cash,"No repeated ingredient or cash entry")
		check(_same(before,Game.s.dinner),"Resume the same ledger")
	return mount()


func _book(screen:Dinner)->void:
	var stock:Dictionary=Game.s.stock.duplicate(true)
	check(screen.boat_slip!=null and not screen.boat_slip.disabled,"Boat shown after rescue")
	screen.boat_slip.pressed.emit()
	check(screen.shift.d.has("bento"),"Mouse booking")
	key(screen,KEY_B)
	check(not screen.shift.d.has("bento"),"Cancel before service")
	key(screen,KEY_B)
	check(screen.shift.d.has("bento") and Game.s.stock==stock,"Keyboard reservation charges nothing")
	check(not screen.shift.reserve_course("shell"),"Private dishes use a different first table")


func _serve(cargo:int,encounter:int)->void:
	_prepare(cargo,encounter)
	var screen:=mount()
	key(screen,KEY_6)
	var tag:="echo" if encounter==2 else "pod"
	var seasoning:="pearls" if cargo else "spice"
	var cash:int=Game.s.credits
	var total:int=screen.shift.guest_total()
	_book(screen)
	check(screen.shift.d.special=="bread","Booking leaves signature alone")
	screen=_twice(screen)
	await take(tag+"-menu")
	key(screen,KEY_ENTER)
	var seen:={}
	var paid:=0
	var ticket:=0
	for tick in 1200:
		if screen.stage=="report":break
		screen._process(.05)
		for i in screen.shift.d.slots.size():
			var g:Dictionary=screen.shift.d.slots[i]
			if g.is_empty():continue
			if not g.has("bento"):
				if g.state=="wait":key(screen,KEY_1+i)
				continue
			if g.state=="wait":
				check(g.ingredient==seasoning and screen.cards[i].bento,"Right variant on the order slip")
				check(Game.count(seasoning)==1 and Game.count("cap")==1 and Game.count("eel")==1,"Pending order holds, never spends")
				screen._refresh()
				await take(tag+"-order")
				key(screen,KEY_1+i)
			if g.state in ["cook","fly","eat"] and not seen.has(g.state) and (g.state!="fly" or g.time>=.27):
				seen[g.state]=true
				check(Game.count(seasoning)==0 and Game.count("cap")==0 and Game.count("eel")==0,"One atomic charge")
				check(Game.count("spice" if cargo else "pearls")==1,"Other route ingredient remains in storage")
				if g.state!="eat":
					check(not Bento.route(Game.s).has("bento") and Game.s.credits==cash,"Food in the air cannot be collected yet")
					if g.state=="fly":await take(tag+"-fly")
					var bad:=Game.s.duplicate(true)
					bad.dinner.slots[i].bento="reserved"
					check(not Game.storage._valid(bad),"An uncharged dish cannot be served after load")
				else:
					var bill:Dictionary=screen.shift.d.report
					ticket=g.paid
					paid+=1
					check(bill.bento_extra==Bento.EXTRA and not bill.has("rare_sales"),"Exactly one premium, not also ordinary pearl rice")
					check(ticket-g.bonus==screen.shift.price("rice",false)+Bento.EXTRA,"Tips do not multiply the course surcharge")
					check(Bento.route(Game.s).bento==Game.s.day,"Stamp only on receipt")
					check("夜航船饭" in Letter.text(Bento.route(Game.s)),"Real messenger remembers special meal")
				screen=_twice(screen)
	check(seen.size()==3 and paid==1 and screen.stage=="report","Saw a single order reach the guest")
	var r:Dictionary=screen.shift.d.report
	check(r.served==total and r.earned==Game.s.credits-cash and r.base+r.tips==r.earned,"Original head count and balanced till")
	check(screen.boat_slip.disabled and r.bento_extra==58,"Limited receipt")
	var forged:=Game.s.duplicate(true)
	forged.dinner.report.bento_extra*=2
	check(not Game.storage._valid(forged),"Reject inflated bonus")
	screen=_twice(screen)
	await take(tag+"-receipt")
	print("BENTO ",cargo," route ",encounter," guests ",r.served," ticket ",ticket," extras ",r.bento_extra," total ",r.earned," time ",snappedf(screen.shift.d.clock,.01))
	screen._process(.25)
	key(screen,KEY_ENTER)
	screen.free()
	reload()
	if cargo and travel(2):
		check(not Bento.route(Game.s).has("bento"),"An unvisited planet has no stamp")
		if not travel(1):return
	check(Game.start_dinner(),"Future visit")
	screen=mount()
	check(screen.boat_slip.disabled and not Bento.toggle(screen.shift),"No second commission on this planet")
	screen.free()


func _shortage()->void:
	_prepare(1,2)
	var screen:=mount()
	Game.give("pearls",-1)
	key(screen,KEY_B)
	check(not screen.shift.d.has("bento") and "月白蚌" in Bento.issue(screen.shift),"Missing local ingredient prevents booking")
	Game.give("pearls")
	_book(screen)
	Game.give("cap",-1)
	key(screen,KEY_ENTER)
	check(screen.stage=="prep" and Game.count("eel")==1 and Game.count("pearls")==1,"No partial charge or silent substitution")
	screen._refresh()
	await take("missing")
	key(screen,KEY_B)
	key(screen,KEY_ENTER)
	check(screen.stage=="service","A shortage cannot block a regular night")
	screen.free()


func _miss()->void:
	_prepare(0,1)
	Game.s.shop.guard=2
	var screen:=mount()
	key(screen,KEY_6)
	_book(screen)
	key(screen,KEY_ENTER)
	for i in 1600:
		if screen.stage=="report":break
		screen._process(.05)
		for k in screen.shift.d.slots.size():
			var guest:Dictionary=screen.shift.d.slots[k]
			if guest.get("state")=="wait" and not guest.has("bento"):key(screen,KEY_1+k)
	var book:=Bento.route(Game.s)
	check(screen.shift.d.report.lost==1 and not book.has("bento") and not screen.shift.d.report.has("bento_extra"),"Forgotten special earns no stamp or money")
	check(Game.count("spice")==1 and Game.count("cap")==1 and Game.count("eel")==1,"No charge for a missed order")
	check(not book.note.served and "夜航船饭" in Letter.text(book),"Unserved booking appears on the note")
	screen=_twice(screen)
	screen._process(.25)
	key(screen,KEY_ENTER)
	screen.free()
	check(Game.start_dinner(),"Next night")
	screen=mount()
	_book(screen)
	screen.free()


func _guard()->void:
	_prepare(0,2)
	Game.s.shop.guard=1
	Game.give("meat",2)
	var shift:=Shift.new()
	var regular:String=shift.d.queue[2].kind
	check(Shift.Regulars.invite(regular),"Invite the impatient third diner to the first seat")
	check(shift.select("bread") and Bento.toggle(shift) and shift.begin(),"Protected booking")
	check(shift.d.slots[0].impatient and shift.d.slots[0].kind==regular,"Regular still has the first seat")
	check(shift.servings("skewer")==1 and shift.servings("skewer",true)==0,"A second dish cannot take the reserved pepper")
	var calmed:=false
	for i in 1600:
		if shift.d.stage=="report":break
		for k in shift.d.slots.size():
			var guest:Dictionary=shift.d.slots[k]
			if guest.get("state")!="wait":continue
			if not guest.has("bento"):shift.choose(k)
			elif not calmed and guest.saved:
				check(not Bento.route(Game.s).has("bento") and Game.count("spice")==1,"Intervention neither pays nor cooks")
				calmed=shift.choose(k)
		shift.advance(.05)
	check(calmed and shift.d.report.get("bento_extra")==58 and Game.count("spice")==0,"Guard can rescue the order exactly once")


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://convoy-bento-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	Game.settings.hints=true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			captures=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(captures)
	await _shortage()
	_miss()
	_guard()
	await _serve(0,0)
	await _serve(1,2)
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("CONVOY BENTO · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
