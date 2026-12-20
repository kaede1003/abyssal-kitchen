extends "res://tests/market_tips.gd"
## Real guests, no extra seats. The only fixture is a completed rescue: this
## test starts at dinner, independently of the physical three-leg tests.
const Letter=preload("res://game/food/convoy_letter.gd")


func dock(steps:Array)->void:
	Game.s.world.atlas.convoy={"map":0,"rail":0,"day":Game.s.day,"paid":true,"steps":steps.duplicate()}


func match_service(special:bool,code:int,feed:bool)->Array:
	begin("endless",51)
	Game.s.shop.hangar=2 if code&1 else 0
	Game.s.shop.guard=1 if code&2 else 0
	Game.s.protected_sky=code<6
	Game.s.climate=0 if code<6 else Shift.Weather.FOG
	Game.s.stock.cap=20
	if special:dock([code&1,(code>>1)&1,code>>2])
	check(Game.start_dinner(),"Begin comparison")
	var shift:=Shift.new()
	check(shift.select("soup") and shift.begin(),"Identical soup menu")
	var seen:=0
	var previous:=0
	for i in 1600:
		if shift.d.stage=="report":break
		if previous!=shift.d.index:
			for g in shift.d.slots:
				if g.get("state")=="arrive" and g.get("courier",false) and g.time<=.051:seen+=1
			previous=shift.d.index
		if feed:shift.choose()
		shift.advance(.05)
	check(seen==int(special) and shift.d.stage=="report","Exactly one ordinary carrier per paid route")
	if special:
		var book:=Letter.today(Game.s)
		check(book.has("note") and book.note.served==feed and Letter.valid(book),"Correct side of transaction")
		check(("幼鲸" in Letter.text(book))==bool(code&1),"Cargo reflected")
		check(("东泊" in Letter.text(book))==bool(code&2),"Destination reflected")
		check(("不再跳" in Letter.text(book))==bool(code&4),"Encounter reflected")
		check(("栈道下摆尾" in Letter.text(book))==bool(code&8),"Echo path keeps the tail intact")
	return [shift.d,Game.s.credits,Game.s.stock,Game.s.rep,Game.s.stats,Game.s.get("regulars",{})]


func travel(index:int)->bool:
	Game.s.fuel=12
	Game.s.repaired=3
	if not check_gate(Game.launch(),"Launch despite missed supper"):return false
	Game.finish_takeoff()
	if not check_gate(Game.fly_to(index) and Game.advance_flight(7.) and Game.land(index),"Dock on another planet"):return false
	Game.go("base")
	return true


func check_gate(ok:bool,why:String)->bool:
	check(ok,why)
	return ok


func _revisit()->void:
	var original:=Letter.text(Game.s.world.atlas.convoy)
	if not travel(2):return
	check(Letter.today(Game.s).is_empty(),"No carryover")
	dock([1,1,1])
	dinner("bread")
	var other:=Letter.text(Game.s.world.atlas.convoy)
	check(not other.is_empty() and other!=original,"Different letter on next planet")
	reload()
	if not travel(1):return
	check(Letter.text(Game.s.world.atlas.convoy)==original,"First letter still on its planet")
	check(Letter.text(Game.s.solar.archive["2"].world.atlas.convoy)==other,"Other letter archived independently")
	var bad:=Game.s.duplicate(true)
	bad.solar.archive["2"].world.atlas.convoy.note.served=7
	check(not Game.storage._valid(bad),"Reject altered archived notes too")


func rescued_order()->void:
	# Fog restricts service to one seat. The third diner is impatient.
	# The invitation and the regular merchant must keep their bookings.
	begin("endless",51)
	dinner("bread")
	Game.s.shop.guard=1
	Game.s.climate=Shift.Weather.FOG
	Game.s.protected_sky=false
	dock([0,1,0])
	check(Game.start_dinner(),"Second evening")
	var shift:=Shift.new()
	check(Shift.Regulars.invite(shift.d.queue[0].kind),"Invite the first local")
	check(shift.select("bread") and shift.begin(),"Open in fog")
	var saved:=false
	for i in 900:
		if shift.d.stage=="report":break
		var guest:Dictionary=shift.d.slots[0]
		if guest.get("state")=="wait" and not guest.get("courier",false):shift.choose(0)
		elif guest.get("state")=="wait" and guest.saved:
			check(guest.get("courier",false) and shift.d.index==3,"One stool, three different bookings")
			check(not Letter.today(Game.s).has("note"),"Security is not a failed order")
			saved=shift.choose(0)
		shift.advance(.05)
	check(saved and Letter.today(Game.s).get("note",{}).get("served",false),"A calmed visitor can still send thanks")


func scene(feed:bool)->void:
	begin("endless",51)
	Game.s.shop.hangar=1
	Game.s.stock.cap=16
	Game.s.climate=0
	Game.s.protected_sky=true
	var tag:="whale" if feed else "pod"
	dock([1,0,0] if feed else [0,1,1])
	check(Game.start_dinner(),"Open restaurant aboard ship")
	var screen:=mount()
	key(screen,KEY_1)
	key(screen,KEY_ENTER)
	var carrier:=""
	var meal:=""
	var active:=false
	var settled:=false
	for frame in 1400:
		if screen.stage=="report":break
		screen._process(.05)
		for i in screen.shift.d.slots.size():
			var guest:Dictionary=screen.shift.d.slots[i]
			if guest.is_empty():continue
			if not guest.get("courier",false):
				if guest.state=="wait":key(screen,KEY_1+i)
				continue
			if guest.state=="wait":
				if not active:
					active=true
					meal=guest.dish
					carrier=guest.kind
					check(carrier in Shift.TRAVELLERS,"Actual shuttle passenger")
					check(not Letter.today(Game.s).has("note"),"Nothing written before the order")
					screen._refresh()
					check("夜航专列" in screen.cards[i].button.tooltip_text,"Messenger identified at order")
					await take(tag+"-order")
					screen.free()
					reload()
					screen=mount()
					check(screen.shift.d.slots[i].get("courier",false),"Resume messenger on same stool")
				if feed:key(screen,KEY_1+i)
			if not settled and guest.state in ["eat","mad","leave"] and guest.time>.22:
				settled=true
				var book:=Letter.today(Game.s)
				check(book.get("note")=={"guest":carrier,"dish":meal,"served":feed},"Receipt identifies real guest and plate")
				screen._refresh()
				await take(tag+"-reaction")
				screen.free()
				reload()
				screen=mount()
				check(Letter.text(Letter.today(Game.s))==Letter.text(book),"Resume after the outcome")
	check(settled and screen.stage=="report" and screen.layer.has_node("ConvoyPost"),"Letter pinned on actual receipt")
	check(screen.shift.d.report.lost==int(not feed),"Only the intentionally missed order is lost")
	await take(tag+"-receipt")
	screen.free()
	reload()
	screen=mount()
	check(screen.layer.has_node("ConvoyPost"),"Receipt survives reload")
	var bad:=Game.s.duplicate(true)
	bad.world.atlas.convoy.note.guest="no-such-guest"
	check(not Game.storage._valid(bad),"Reject a bogus signature")
	screen._process(.25)
	key(screen,KEY_ENTER)
	screen.free()
	check(Game.s.phase=="base" and Letter.today(Game.s).is_empty(),"Letter never schedules an extra night")
	var previous:=Letter.text(Game.s.world.atlas.convoy)
	dinner("bread")
	check(Letter.text(Game.s.world.atlas.convoy)==previous,"Dinner tomorrow cannot change the rescue memory")
	if not feed:_revisit()


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://convoy-dinner-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	Game.settings.hints=true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			captures=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(captures)
	for kind in Shift.GUESTS:check(Letter.Names[kind]==Shift.GUESTS[kind][0],"Guest names match "+kind)
	for code in 12:
		for feed in [false,true]:
			check(match_service(false,code,feed)==match_service(true,code,feed),"Same ledger, guests, food, prices and time for route "+str(code))
	rescued_order()
	await scene(true)
	await scene(false)
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("CONVOY DINNER · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
