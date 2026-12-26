extends Node
const Ship=preload("res://game/screen/camp.gd")
const Route=preload("res://game/world/convoy.gd")
const Parts=preload("res://game/core/keepsakes.gd")
const UI=preload("res://game/ui/ui.gd")
var checks:=0
var errors:=0
var folder:=""


func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(why)


func _reload()->void:
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Reload same slot")


func _key(c,k:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	c._unhandled_input(e)


func _photo(tag:String)->void:
	if folder.is_empty():return
	for i in 5:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(folder.path_join(tag+".png"))==OK,"Photo "+tag)


func _menu()->void:
	Game.new_game("story")
	Game.go("base")
	var camp:=Ship.new()
	camp.theme=UI.make_theme()
	camp.size=UI.RECT.size
	add_child(camp)
	camp.close_modal()
	camp.open_device("chapters")
	_key(camp.overlay,KEY_9)
	check(camp.modal_id=="chapters","KEY_9 convoy UI shortcut removed from chapter_book")
	camp.open_device("convoy")
	check(camp.modal_id=="convoy" and not camp.overlay.ready_to_depart,"Locked ticket preserved via open_device")
	_key(camp.overlay,KEY_ENTER)
	check(Game.s.world.district==0,"Locked mission cannot move ship")
	await _photo("sealed")
	_key(camp.overlay,KEY_ESCAPE)
	check(camp.modal_id=="chapters","Return to journal")
	camp.close_modal()
	Game.s.repaired=2
	Game.s.gear.rope=4
	Game.s.protection={"bit":5,"lamp":1,"mask":1}
	Game.s.world.atlas.cores={"2":45,"3":65}
	Game.s.stock.carapace=0
	Game.s.stock.chip=0
	Game.s.stock.ore=4
	var price:int=Game.s.credits
	camp.open_device("protection")
	check(camp.overlay.lead.get("index")==4,"A reachable boss can supply the missing core")
	await _photo("route")
	camp.overlay.frame.get_node("Route").pressed.emit()
	check(camp.modal_id=="chapters" and camp.overlay.selected==4 and camp.overlay.preview==1,"Lead goes to the matching parcel")
	check(Game.s.credits==price and Game.s.world.district==0,"Lead spends nothing")
	camp.close_modal()
	Game.s.gear.rope=1
	Game.s.world.atlas.chapters={"5":{"choice":1,"day":1}}
	Parts.learn(Game.s,5,1)
	check(Route.opened(Game.s),"Either signal opens the route")
	var rows:=Route.manifest(Game.s)
	check(rows[0].map==1 and rows[0].rail==0,"Choose optics independently of rail")
	camp.open_device("convoy")
	_key(camp.overlay,KEY_2)
	check(camp.overlay.selected==1 and camp.overlay._part()=="rope","Preview only")
	await _photo("open")
	_key(camp.overlay,KEY_X)
	check(camp.overlay.selected==2 and camp.overlay.peaceful and Route.logbook(Game.s).is_empty(),"Preview the detour without activating")
	await _photo("fork")
	_key(camp.overlay,KEY_X)
	check(not camp.overlay.peaceful and Game.s.credits==price,"Toggle the fight preview")
	check(camp.overlay.ready_to_depart,"Open route is ready to depart")
	camp.close_modal()
	# Receipt fixtures isolate the UI and corrupt-save tests. The live
	# delivery, service and fast return have separate input replays.
	Game.s.world.atlas.convoy={"map":1,"rail":0,"steps":[1]}
	_reload()
	check(Route.logbook(Game.s).steps==[1],"First transfer survives disk")
	camp.open_device("convoy")
	check(camp.overlay.selected==1,"Resume from second stop")
	await _photo("transfer")
	camp.close_modal()
	var max_air:=Game.attr("oxygen")
	var max_hp:=Game.attr("hp")
	check(Route.valid(Game.s),"Valid milestone")
	for bad in [{"map":2},{"steps":[0,1,1]},{"steps":[true]},{"steps":[]},{"steps":[1,1],"paid":true},{"day":1}]:
		var other:=Game.s.duplicate(true)
		other.world.atlas.convoy.merge(bad,true)
		check(not Route.valid(other),"Refuse corrupt receipt "+str(bad))
	var book:=Route.logbook(Game.s)
	book.steps.append(0)
	check(Game.attr("hp")==max_hp and Game.attr("oxygen")==max_air,"No early boon")
	check(Route.goods(book.steps)=={"pearls":3,"eel":4,"ore":5},"Whale and west cargo")
	book.steps.append(0)
	book.day=1
	book.paid=true
	book.note={"guest":"pilot","dish":"rice","served":true}
	check(Game.attr("hp")==max_hp and Game.attr("oxygen")==max_air+20,"Merciful route boon")
	_reload()
	book=Route.logbook(Game.s)
	camp.open_device("convoy")
	check(not camp.overlay.ready_to_depart,"Single payout")
	await _photo("letter")
	camp.overlay.get_node("Board").pressed.emit()
	check(camp.modal_id=="chapters","Cleared route returns to journal")
	camp.close_modal()
	book.steps[2]=1
	check(Game.attr("hp")==max_hp+14 and Game.attr("oxygen")==max_air,"Predator route boon")
	book.steps[2]=2
	book.bento=Game.s.day
	_reload()
	book=Route.logbook(Game.s)
	check(book.steps[2]==2 and Game.attr("hp")==max_hp+7 and Game.attr("oxygen")==max_air+10,"Balanced local detour reward")
	camp.open_device("convoy")
	check(camp.overlay.peaceful and not camp.overlay.ready_to_depart,"Saved detour and recipe remain readable")
	await _photo("echo")
	camp.close_modal()
	for bad in [{"steps":[1,0,3]},{"steps":[1,2,2]},{"steps":[2,0,0]},{"echo":{"arm":-15,"step":2,"rise":4}},{"bento":0},{"bento":Game.s.day+1}]:
		var broken:=Game.s.duplicate(true)
		broken.world.atlas.convoy.merge(bad,true)
		check(not Route.valid(broken),"Reject impossible receipt "+str(bad))
	var clone:=Game.s.duplicate(true)
	clone.solar.archive={"4":{"day":1,"world":clone.world.duplicate(true)}}
	clone.world.atlas.erase("convoy")
	check(Route.valid(clone) and Route.bonus(clone,"hp")==0,"Archived rewards do not leak")
	clone.solar.archive["4"].world.atlas.convoy.note.served=3
	check(not Route.valid(clone),"Damaged archived letter")
	camp.free()


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://train-ticket-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			folder=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(folder)
	await _menu()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("NIGHT TICKET · ",checks," checks | ",errors," failed")
	get_tree().quit(int(errors>0))
