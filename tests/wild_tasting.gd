extends "res://tests/convoy_bento.gd"
## The harvest is a post-expedition fixture. The menu, physical restaurant
## interactions, staff, reservations, receipts and archives run as shipped.
const Menu=Shift.Tasting


func _harvest(all_four:=true)->void:
	begin("endless",51)
	Game.s.shop.seats=1
	Game.s.day=4
	Game.s.total_days=4
	Game.s.climate=0
	Game.s.protected_sky=true
	Game.s.stock.cap=24
	Game.s.world.atlas.wilds={}
	for i in 4:
		Game.s.world.atlas.wilds[str(i)]={"day":i+1,"choice":int(all_four or i==2)}


func _all_four()->void:
	_harvest()
	check(Game.start_dinner(),"Real menu")
	var screen:=mount()
	var order:=[2,0,3,1]
	key(screen,KEY_6)
	screen.tray.buttons[1].pressed.emit()
	check(screen.shift.d.tasting==[1],"Click to add a single side")
	key(screen,KEY_8)
	check(not screen.shift.d.has("tasting"),"Unbook without spending")
	for i in order:key(screen,Menu.KEYS[i])
	check(screen.shift.d.get("tasting")==order,"Respect selected order even when it differs from depth")
	check(screen.shift.d.special=="bread","No automatic meal changes")
	await take("tray")
	screen=_twice(screen)
	var bad:=Game.s.duplicate(true)
	bad.dinner.tasting=[0,0]
	check(not Game.storage._valid(bad),"Cannot book the same ingredient twice")
	var cash:int=Game.s.credits
	var n:int=screen.shift.guest_total()
	key(screen,KEY_ENTER)
	var seen:={}
	var airborne:=false
	var restored:=false
	for frame in 1500:
		if screen.stage=="report":break
		screen._process(.05)
		var g:Dictionary=screen.shift.d.slots[0]
		if not airborne and g.get("state")=="fly" and g.time>=.22:
			airborne=true
			check(Menu.stock(Game.s,2)==1,"The preserve remains in reserve until served")
			await take("flight")
			screen=_twice(screen)
		if not restored and Menu.pages(Game.s).has("2"):
			restored=true
			check(Menu.stock(Game.s,2)==0 and screen.shift.d.report.tasting["2"]==40,"Record at the till")
			screen=_twice(screen)
		for i in screen.shift.d.slots.size():
			var guest:Dictionary=screen.shift.d.slots[i]
			if guest.get("state")!="wait":continue
			if guest.has("tasting") and not seen.has(guest.tasting):
				seen[guest.tasting]=true
				check(guest.tasting==order[i],"Side follows arrival order")
			key(screen,KEY_1+i)
	check(airborne and restored and seen.size()==4,"All four sides at real seats")
	check(screen.stage=="report" and screen.shift.d.report.served==n,"No extra guest, complete shift")
	var bill:Dictionary=screen.shift.d.report
	check(bill.base==n*4+138 and Game.s.credits==cash+bill.earned,"No multiplied gratuity on the fixed 138 total")
	for i in 4:
		check(Menu.stock(Game.s,i)==0 and Menu.pages(Game.s).get(str(i))==4,"Finite inventory")
		check(bill.tasting[str(i)]==Menu.EXTRA[i],"Right fixed amount")
	bad=Game.s.duplicate(true)
	bad.dinner.report.tasting["1"]+=1
	check(not Game.storage._valid(bad),"Reject altered earnings")
	check(Menu.active(Game.s)==-1,"No automatic perk")
	key(screen,KEY_8)
	check(Menu.active(Game.s)==1,"Equip a learned technique for future nights")
	screen=_twice(screen)
	await take("collection")
	print("TASTING covers ",n," extra ",138," base ",bill.base," tips ",bill.tips," clock ",snappedf(screen.shift.d.clock,.01))
	screen._process(.25)
	key(screen,KEY_ENTER)
	screen.free()
	reload()
	check(Menu.active(Game.s)==1 and Menu.pages(Game.s).size()==4,"Saved cookbook")
	_compare()
	if not travel(2):return
	check(Menu.pages(Game.s).is_empty() and Menu.active(Game.s)<0,"No imported advantage")
	bad=Game.s.duplicate(true)
	bad.solar.archive["1"].world.atlas.tasting.pages["0"]=0
	check(not Game.storage._valid(bad),"Archived technique cannot predate the harvest")
	reload()
	if not travel(1):return
	check(Menu.pages(Game.s).size()==4 and Menu.active(Game.s)==1,"Homecoming restores techniques")


func _compare()->void:
	var source:=Game.s.duplicate(true)
	var standard:=0
	for mode in range(-1,4):
		Game.s=source.duplicate(true)
		check(Game.start_dinner(),"One template, five different strategies")
		var shift:=Shift.new()
		check(shift.taste(1) and Menu.active(Game.s)==-1,"Unequip the current technique")
		if mode>=0:check(shift.taste(mode) and Menu.active(Game.s)==mode,"Select exactly one technique")
		check(not shift.d.has("tasting"),"A consumed plate cannot be sold again")
		check(shift.select("soup") and shift.begin(),"Same signature and manifest")
		check(not shift.taste(0),"Cannot exchange the technique during service")
		shift.advance(5.8)
		var hurried:Dictionary=shift.d.slots[2]
		check(is_equal_approx(hurried.limit-shift.d.queue[2].limit,2. if mode==2 else 0.),"Extra patience only for urgent guests")
		var wait:float=shift.d.slots[0].wait
		check(shift.tea() and is_equal_approx(shift.d.slots[0].wait-wait,11. if mode==0 else 8.),"Tea duration")
		var cooked:=0
		for frame in 1400:
			if shift.d.stage=="report":break
			if shift.active("chef")==-1 and shift.choose():
				var guest:Dictionary=shift.d.slots[shift.active("chef")]
				var duration:float=Shift.COOK_TIME.soup*(.8 if mode==1 and cooked<2 else 1.)
				check(is_equal_approx(guest.duration,duration),"Only two accelerated chef plates")
				cooked+=1
				if cooked==1:
					reload()
					shift=Shift.new()
			shift.advance(.05)
		var bill:Dictionary=shift.d.report
		if mode==-1:standard=bill.earned
		check(bill.get("sear_tip",0)==(12 if mode==3 else 0),"Single searing tip")
		check(not bill.has("tasting"),"Never repeat a finite sale")
		if mode==3:check(bill.earned==standard+12,"Exactly 12 additional coins")
		print("METHOD ",mode," · served ",bill.served," · earned ",bill.earned," · service s ",snappedf(shift.d.clock,.01))
		reload()
	Game.s=source


func _miss_and_mix()->void:
	_harvest(false)
	dock([1,0,2])
	Game.s.shop.stove=1
	Game.s.shop.guard=1
	for id in ["pearls","eel"]:Game.s.stock[id]=1
	check(Game.start_dinner(),"Open with only salt")
	var screen:=mount()
	key(screen,KEY_7)
	check(not screen.shift.d.has("tasting") and not screen.shift.taste(0),"Conservation is not a harvest")
	key(screen,KEY_9)
	await take("single")
	key(screen,KEY_ENTER)
	screen.shift.advance(220.)
	check(screen.shift.d.stage=="report" and Menu.stock(Game.s,2)==1,"Patience failure preserves the ingredient")
	Game.finish_dinner(screen.shift.d.report)
	screen.free()
	reload()
	check(Game.start_dinner(),"A later night")
	var shift:=Shift.new()
	check(shift.select("bread") and Bento.toggle(shift) and shift.taste(2),"One seat can carry both the boat and the jelly")
	check(shift.begin(),"Start both courses")
	for frame in 700:
		if shift.d.stage=="report":break
		shift.choose()
		shift.advance(.1)
	check(shift.d.report.get("bento_extra")==58 and shift.d.report.get("tasting",{}).get("2")==40,"Independent charges")
	check(Menu.stock(Game.s,2)==0 and Menu.pages(Game.s)["2"]==5,"Delayed service records the right night")
	reload()
	var bad:=Game.s.duplicate(true)
	bad.world.atlas.tasting.active=0
	check(not Game.storage._valid(bad),"Only learned techniques")
	bad=Game.s.duplicate(true)
	bad.world.atlas.wilds["2"].choice=0
	check(not Game.storage._valid(bad),"Cannot keep both branch rewards")


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://wild-tasting-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	Game.settings.hints=true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			captures=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(captures)
	await _all_four()
	await _miss_and_mix()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("TASTING · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
