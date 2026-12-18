extends Control
const Shift=preload("res://game/food/shift.gd")
const Guests=preload("res://game/food/regulars.gd")
const Dinner=preload("res://game/food/dinner.gd")
const Camp=preload("res://game/screen/camp.gd")
var checks:=0
var failed:=0
var folder:=""


func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(label)


func restore()->void:
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Physical save survives")


func night(kind:String,fresh:bool,chapter:int)->void:
	var wish:=Guests.request(kind)
	var dish:String=wish[0]
	check(Game.start_dive(),"Leave")
	if fresh and wish[1]!="":
		check(Game.carry(wish[1])==1,"A single sample is sufficient")
	Game.finish_dive(false,7)
	for id in Game.recipes()[dish].cost:Game.give(id,9)
	if not fresh and wish[1]!="":Game.give(wish[1])
	check(Game.start_dinner(),"Return with cargo")
	var shift:=Shift.new()
	check(shift.select(dish),"Available signature")
	var aboard:=0
	for actor in shift.d.queue:
		if actor.kind in Shift.TRAVELLERS:aboard+=1
	check(shift.begin(),"Start restaurant")
	check(not Guests.invite(kind),"Seat cannot be swapped after opening")
	check(shift.d.slots[0].kind==kind and shift.d.queue[0].kind==kind,"Booked first place")
	var restored:=0
	for i in 1200:
		shift.choose()
		shift.advance(.12)
		if (restored==0 and shift.active("chef")>=0) or (restored==1 and shift.d.report.served>=1):
			restore()
			shift=Shift.new()
			restored+=1
		if shift.d.stage=="report":break
	var r:Dictionary=shift.d.report
	check(shift.d.stage=="report" and restored==2,"Finish with mid-cook and post-payment restores")
	check(r.aliens==aboard,"Alien bookings remain intact")
	check(Guests.rank(kind)==chapter,"Wish result "+kind+" "+str(chapter))
	check(r.get("letters",[]).count(kind)==int(fresh),"Only one letter, no stale ingredient loophole")
	Game.finish_dinner(r)


func shot(id:String)->void:
	if folder.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(folder.path_join(id+".png"))==OK,"Photo")


func key(code:Key)->void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	get_viewport().push_input(event,true)
	await get_tree().process_frame


func pages()->void:
	var camp:=Camp.new()
	add_child(camp)
	await shot("morning")
	await key(KEY_J)
	check(camp.modal_id=="guestbook","Open at breakfast")
	if not is_instance_valid(camp.overlay):return
	await key(KEY_2)
	await key(KEY_ENTER)
	check(Guests.pinned()=="mole","Reserve an actual seat through the book")
	await shot("request")
	await key(KEY_J)
	check(camp.modal_id.is_empty(),"J closes notebook without opening another modal")
	camp.free()
	Game.start_dinner()
	var dining:=Dinner.new()
	add_child(dining)
	await shot("preparation")
	await key(KEY_J)
	check(is_instance_valid(dining.guestbook),"Open before service")
	if not is_instance_valid(dining.guestbook):return
	await key(KEY_1)
	await key(KEY_R)
	check(is_instance_valid(dining.guestbook.comic),"Read a completed story")
	await key(KEY_SPACE)
	check(dining.stage=="prep","Comic does not serve or start a meal")
	await key(KEY_J)
	check(not is_instance_valid(dining.guestbook),"Close guest book")
	await key(KEY_ENTER)
	check(dining.stage=="service" and dining.shift.d.tea==1,"Unfinished guest has no tea bonus")
	dining.free()


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://guestbook-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			folder=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(folder)
	for kind:String in Guests.IDS:
		Game.new_game("story")
		Game.go("base")
		Game.s.shop.hangar=1
		Game.s.shop.stove=2
		check(Guests.invite(kind),"Invite from surface")
		restore()
		night(kind,true,1)
		night(kind,false,1)
		night(kind,true,2)
		night(kind,true,3)
		restore()
		check(Guests.memory(kind).visits==4 and Guests.rank(kind)==3,"Four nights, three stamps")
		print(kind," · ",Guests.memory(kind))
		Game.start_dinner()
		var shift:=Shift.new()
		shift.begin()
		restore()
		shift=Shift.new()
		check(shift.d.tea==2 and not shift.begin() and shift.d.tea==2,"Gift once, including after reload")
	Game.new_scenario("story",42)
	Game.go("base")
	check(not Guests.invite("moss"),"Old small basin has no outstanding wish")
	Game.new_game("story")
	Game.go("base")
	Game.s.regulars={"moss":{"visits":5,"last_dish":"rice","chapter":3}}
	await pages()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	print("REGULARS · %d checks | %d failed"%[checks,failed])
	get_tree().quit(int(failed>0))
