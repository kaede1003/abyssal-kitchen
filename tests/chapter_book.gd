extends Node
const Ship=preload("res://game/screen/camp.gd")
const Parts=preload("res://game/core/keepsakes.gd")
const Dive=preload("res://game/world/expedition.gd")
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
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(folder.path_join(tag+".png"))==OK,"Photo "+tag)


func _menu()->void:
	Game.new_game("story")
	Game.go("base")
	var camp:=Ship.new()
	camp.theme=UI.make_theme()
	camp.size=UI.RECT.size
	add_child(camp)
	await _photo("surface")
	_key(camp,KEY_F)
	check(camp.modal_id=="chapters" and camp.overlay.selected==0,"Open first unsolved site")
	var book=camp.overlay
	check(book.rows.size()==8 and book.rows[7].y==169,"Eight story sites")
	await _photo("atlas")
	_key(book,KEY_E)
	check(book.preview==1 and not Parts.owned(Game.s,0),"Reward preview has no side effects")
	Game.s.repaired=1
	Game.s.gear.rope=2
	check(book._next_part(book.rows[2])=="rope" and "3 级绳" in book._route(book.rows[2]),"Account for horizontal mirror path")
	Game.s.gear.rope=1
	Game.s.repaired=0
	_key(book,KEY_2)
	check(book._next_part(book.rows[1])=="rope","Surface guidance accounts for short tether")
	_key(book,KEY_T)
	check(camp.modal_id=="workshop" and Game.s.credits==35,"Go to workshop without buying")
	camp.open_device("chapters")
	book=camp.overlay
	_key(book,KEY_8)
	_key(book,KEY_ENTER)
	check(Game.s.world.district==0 and camp.modal_id=="chapters","Locked berth")
	await _photo("trench")
	_key(book,KEY_1)
	_key(book,KEY_ENTER)
	check(Game.s.site_x==-10 and Game.s.phase=="base" and camp.modal_id=="","Position only the winch")
	camp.free()
	check(not Parts.mount(Game,7) and not Parts.improve(Game,0),"Unlearned attachments")
	# Receipt fixture for workshop presentation only. Each field scene has its own live-input test.
	Game.s.world.atlas.chapters={}
	for i in 8:
		Game.s.world.atlas.chapters[str(i)]={"day":1,"choice":i%2}
		Parts.learn(Game.s,i,i%2)
	check(Game.Chapters.valid(Game.s) and Parts.valid(Game.s),"Receipt and unlock validation")
	var broken:=Game.s.duplicate(true)
	broken.souvenirs.found.erase("2")
	check(not Game.Chapters.valid(broken),"No orphaned completed site")
	broken=Game.s.duplicate(true)
	var dens:=preload("res://game/world/forge_chapter_dens.gd").new()
	var partial:={"mobs":[{"hunt":"forge","phase":"wind","p":Vector2.ONE,"fins":[999,0]}],"dive":{"view":null}}
	dens.setup(partial)
	check(partial.mobs.is_empty() and dens.active.is_empty(),"Invalid boss during view construction")
	broken.solar.archive={"3":{"day":1,"world":Game.s.world.duplicate(true)}}
	broken.solar.archive["3"].world.atlas.chapters["7"].choice=2
	check(not Game.Chapters.valid(broken),"Archive cannot revive a third outcome")
	broken.souvenirs.slot=8
	check(not Parts.valid(broken),"Slot bounds")
	var volume:=Game.attr("volume")
	var weight:=Game.attr("weight")
	camp=Ship.new()
	camp.theme=UI.make_theme()
	camp.size=UI.RECT.size
	add_child(camp)
	_key(camp,KEY_F)
	book=camp.overlay
	_key(book,KEY_X)
	check(Game.attr("volume")==volume+3 and Game.attr("weight")==weight+4,"Pouch applies to both constraints")
	_key(book,KEY_R)
	_key(book,KEY_ENTER)
	check(book.upgrading and not Parts.tuned(Game.s,0),"Shortage keeps confirmation open")
	_key(book,KEY_ESCAPE)
	for id in Parts.COSTS[0]:Game.give(id,Parts.COSTS[0][id])
	var before:int=Game.s.credits
	_key(book,KEY_R)
	await _photo("upgrade")
	check(Game.s.credits==before and book.upgrading,"Preview does not charge")
	_key(book,KEY_ENTER)
	check(not book.upgrading and Game.s.credits==before-90 and Game.attr("volume")==volume+5 and Game.attr("weight")==weight+7,"Charge once and recalculate")
	_key(book,KEY_R)
	check(not book.upgrading and Game.s.credits==before-90,"No repeat purchase")
	_key(book,KEY_8)
	_key(book,KEY_X)
	check(Parts.slot(Game.s)==7 and Game.attr("volume")==volume,"One active attachment")
	await _photo("worn")
	camp.free()
	_reload()
	check(Parts.tuned(Game.s,0) and Parts.slot(Game.s)==7,"Persistence")
	Game.s.consumables.air=2
	check(Game.start_dive() and not Parts.mount(Game,0),"Cannot switch in the field")
	var dive:=Dive.new()
	add_child(dive)
	dive.set_physics_process(false)
	dive.hp=2
	dive.oxygen=5
	dive.use_supply("air")
	check(dive.hp==14 and dive.lunch_used,"Lunchbox on first air tank")
	dive.sync_save()
	dive.free()
	_reload()
	dive=Dive.new()
	add_child(dive)
	dive.set_physics_process(false)
	dive.oxygen=10
	dive.use_supply("air")
	check(dive.hp==14 and Game.s.consumables.air==0,"Reload cannot refresh the lunchbox")
	# Explicit modifier fixtures. Verify the cost preview and live breath rate.
	dive.keepsake=2
	check(is_equal_approx(dive.water_rate(),1.4),"Water reserve")
	dive.tuned=true
	check(is_equal_approx(dive.water_rate(),1.),"Tuned water reserve")
	dive.keepsake=6
	var compared:=false
	for x in range(5,21):
		var cell:=Vector2i(x,6)
		if dive.cave.hardness(x,6)<=0:continue
		var slower:float=dive.impact.seconds(dive,cell,Vector2.DOWN)
		check(is_equal_approx(dive.impact.seconds(dive,cell,Vector2.RIGHT)*1.45,slower),"Only lateral cuts are accelerated")
		compared=true
		break
	check(compared,"Compared a rock")
	dive.free()
	Game.go("credits")
	var credits=preload("res://game/screen/credits.gd").new()
	credits.theme=UI.make_theme()
	add_child(credits)
	credits._process(2.0)
	check(credits.meadow.sky.slides[0][1]=="跨时晚餐","Show the chosen chapter ending on the first sky slide")
	credits.set_process(false)
	await _photo("ending")
	credits.free()


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://journey-"+str(OS.get_process_id())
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
	print("CHAPTER BOOK · ",checks," checks | ",errors," failed")
	get_tree().quit(int(errors>0))
