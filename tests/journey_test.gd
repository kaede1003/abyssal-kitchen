extends Node
const Ship=preload("res://game/screen/camp.gd")
const J=preload("res://game/core/journey.gd")
const Outfit=preload("res://game/core/outfit.gd")
const UI=preload("res://game/ui/ui.gd")
var checks:=0
var errors:=0
var folder:=""


func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(why)


func _fresh()->void:
	Game.new_game("story")
	Game.go("base")
	Game.s.boss_dead=true
	Game.s.clues=3
	Game.s.fuel=8
	Game.s.repaired=3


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


func _stories()->void:
	_fresh()
	for i in 23:Game.s.world.atlas.done[str(i+1)]=1
	check(not Game.can_leave(),"Optional signals cannot complete story")
	var old:=Game.s.duplicate(true)
	old.world.erase("journey")
	J.migrate(old)
	check(J.missing(old)==-1,"Existing travel clearance survives migration")
	old.world.erase("journey")
	old.world.atlas.done={"0":1,"1":1,"3":1,"5":1}
	J.migrate(old)
	check(J.missing(old)==1,"Migrated credit discounts home and preserves partial progress")
	_fresh()
	for i in J.TRACKS.size():
		check(J.missing(Game.s)==i,"Track "+str(i))
		if i>0:check(Game.move_district(i),"Cross-field discovery")
		var w:Dictionary=Game.s.world
		if i<4:w.expeditions={J.EVENTS[i*2]:Game.s.day}
		else:w.hunt_marks={"ram":Game.s.day}
		J.collect(Game)
		var n:int=Game.s.discoveries.size()
		J.collect(Game)
		check(Game.s.discoveries.size()==n,"Same mark never duplicates")
		check(J.solved(Game.s,i),"Any one lead decodes a signal")
		_reload()
	check(not Game.can_leave() and J.missing(Game.s)==5,"Current story needs a bearing in all three strata")
	var historic:=Game.s.duplicate(true)
	historic.world.atlas.erase("star_fix")
	J.migrate(historic)
	check(J.missing(historic)==-1 and not Game.Districts.needs_route(historic),"M6 clearance unchanged")
	for mask in 8:
		Game.s.crew={}
		Game.s.world.atlas.trials={}
		Game.s.world.atlas.erase("bearings")
		for level in 3:
			check(J.missing(Game.s)==level+5 and not Game.can_leave(),"One fix at each depth")
			if mask & (1<<level):Game.s.crew[J.CREW[level]]=1
			else:Game.s.world.atlas.trials[J.OPERATIONS[level]]=1
			J.collect(Game)
		check(Game.can_leave() and Game.s.world.atlas.bearings.size()==3,"Crew or field route "+str(mask))
		_reload()
	check(Game.can_leave() and Game.Districts.count(Game.s)==0,"All traces without a single light")
	check(Game.Research.progress(Game.s)==10,"Discoveries fund research without lights")
	check(Game.launch(),"Fire without a compulsory round")
	Game.finish_takeoff()
	Game.finish_credits()
	check(Game.fly_to(4) and Game.advance_flight(10.) and Game.land(4),"New planet")
	Game.go("base")
	check(Game.s.world.law_seed==Game.s.seed_id and Game.s.world.atlas.get("traces",{}).is_empty(),"Local archive resets")
	check(Game.s.discoveries.has("event/rescue") and Game.Research.progress(Game.s)==10,"Discoveries cross stars")
	check(Game.move_district(5) and Game.s.world.law_seed==Game.s.seed_id,"Physical law identity survives movement")
	_reload()
	_fresh()
	# Hold the geology prerequisite constant while choosing chip vs shell.
	Game.s.world.atlas.cores={"1":26,"2":58}
	for i in [2,4,6]:
		Game.s.protection={"bit":i-1}
		var id:String=J.TRACKS[J.DRILLS[i]][0]
		check(Outfit.cost(Game.s,"bit").has("carapace"),"No substitution before discovery")
		Game.s.get_or_add("discoveries",{})[id]=42
		var bill:=Outfit.cost(Game.s,"bit")
		var normal:=Outfit.cost(Game.s,"bit",true)
		check(not bill.has("carapace") and normal.carapace==1 and bill.chip==normal.get("chip",0)+1,"Alternate cost, including existing chip fee")
		Game.give("carapace")
		for k in bill:Game.give(k,bill[k])
		var stock:=Game.count("carapace")
		check(Outfit.purchase("bit") and Game.count("carapace")==stock,"Choice preserved")
	var bad:=Game.s.duplicate(true)
	bad.world.expeditions={"ram":1}
	check(not Game.storage._valid(bad),"Reject a hunt in the wrong ledger")
	bad=Game.s.duplicate(true)
	bad.discoveries={"event/rescue":"tomorrow"}
	check(not Game.storage._valid(bad),"Reject invalid provenance")
	bad=Game.s.duplicate(true)
	bad.world.atlas.traces=[]
	check(not Game.storage._valid(bad),"Reject invalid record")
	for fake in ["event/INVALID","hunt/unknown","ruin/R000","guardian/B017","dish/bonus","law/6","law/01"]:
		bad=Game.s.duplicate(true)
		bad.discoveries={fake:42}
		check(not Game.storage._valid(bad),"Reject invented knowledge "+fake)
	bad=Game.s.duplicate(true)
	bad.world.atlas.legacy_credit=5
	check(not Game.storage._valid(bad),"No grandfathering without the old lights")
	bad=Game.s.duplicate(true)
	bad.world.district=23
	bad.phase="dive"
	bad.dive.lifeboat={"phase":3,"spent":0,"rising":false,"return":true,"next":0}
	check(not Game.storage._valid(bad),"No captain before crew")
	bad.crew={"doctor":1,"engineer":2,"lookout":3}
	check(Game.storage._valid(bad),"Proper evacuation with crew")
	bad.dive.lifeboat.phase=0
	check(not Game.storage._valid(bad),"No evacuation without relay steps")
	bad=Game.s.duplicate(true)
	bad.world.atlas.wreckage={"ram":true}
	bad.world.atlas.erase("traces")
	check(not Game.storage._valid(bad),"No salvage without a verified landing-field record")
	for order in Game.Commissions.offers(Game.s):
		var price:=0
		var sell:=0
		for item in order["items"]:
			price+=Game.Catalog.ITEMS[item][4]*order["items"][item]
			sell+=Game.Catalog.ITEMS[item][3]*order["items"][item]
		check(order.price>sell and order.price<price,"Both payment options useful "+order.key)

	Game.new_game("story")
	Game.go("base")
	Game.s.repaired=1
	check(Game.move_district(1),"Reach shuffled dens")
	Game.s.world.hunt_marks={"moth":1}
	J.collect(Game)
	check(not Game.s.world.atlas.has("wreckage"),"Outer dens cannot award a deep engine part early")
	check(Game.Commissions.take(Game,"hunt/moth",false) and not Game.count("igniter"),"Outer den trade stays ordinary")
	check(Game.move_district(0),"Return to the wreck")
	Game.s.world.hunt_marks={"ram":1,"bell":1,"moth":1}
	J.collect(Game)
	check(Game.Commissions.wreck_part(Game.s,"ram")=="" and Game.Commissions.wreck_part(Game.s,"moth")=="","Exclude fitted and paid parts")
	Game.give("gyro")
	check(Game.Commissions.wreck_part(Game.s,"bell")=="","No duplicate carried part")
	Game.give("gyro",-1)
	check(Game.Commissions.take(Game,"hunt/bell",true) and Game.count("gyro")==0,"Cash forfeits the alternative")
	Game.elite_loot(58)
	check(Game.count("gyro")==1,"Can still obtain the part via combat")

	_fresh()
	Game.s.discoveries={}
	for track in J.TRACKS:
		for key in track:Game.s.discoveries[key]=42
	check(Game.Research.progress(Game.s)==24,"A full story collection supports tier seven")
	for k in 2:Game.s.discoveries["law/"+str(k)]=51
	check(Game.Research.progress(Game.s)==30,"Two native field discoveries on one planet")
	Game.s.discoveries["law/3"]=56
	check(Game.Research.progress(Game.s)==33 and Game.Districts.count(Game.s)==0,"Tier eight with varied geology and no lamps")


func _menu()->void:
	Game.new_game("story")
	Game.go("base")
	var camp:=Ship.new()
	camp.theme=UI.make_theme()
	camp.size=UI.RECT.size
	add_child(camp)
	await _photo("camp")
	_key(camp,KEY_P)
	check(camp.modal_id=="journey","Open the recorder")
	await _photo("recorder")
	camp.overlay._choose(5)
	await _photo("bearings")
	_key(camp.overlay,KEY_X)
	check(camp.overlay.page==6 and camp.overlay.rows.size()==5,"Field incidents and the local treasure")
	await _photo("survey")
	_key(camp.overlay,KEY_ENTER)
	check(is_instance_valid(camp.overlay) and Game.s.world.district==0,"Do not bypass district access")
	camp.overlay._open(0)
	var page=camp.overlay
	_key(page,KEY_ENTER)
	check(page.page==1 and page.rows.size()==8,"Pick mission")
	_key(page,KEY_DOWN)
	await _photo("mission")
	_key(page,KEY_ENTER)
	check(Game.s.site_x==-40 and not is_instance_valid(camp.overlay),"Use a real winch")
	_key(camp,KEY_P)
	page=camp.overlay
	_key(page,KEY_LEFT)
	check(page.rows.size()==4,"Rescue records")
	page._choose(3)
	await _photo("crew")
	_key(page,KEY_LEFT)
	check(page.rows.size()==23 and not Game.Commissions.pending(Game.s),"No purchases before a report")
	Game.s.discoveries={"event/rescue":42,"event/jet":42}
	camp.close_modal()
	check(camp.hud.has_node("Awards"),"Outstanding payments have a direct shortcut")
	await _photo("claim")
	_key(camp,KEY_R)
	page=camp.overlay
	check(page.page==4 and page.rows[0].ready and Game.s.get("commissions",{}).is_empty(),"Opening rewards never spends a choice")
	await _photo("rewards")
	var cash:int=Game.s.credits
	_key(page,KEY_R)
	check(Game.s.credits>cash and not Game.Commissions.take(Game,page.rows[0].key,false),"One cash payment")
	_key(page,KEY_DOWN)
	var ore:=Game.count("ore")
	_key(page,KEY_X)
	check(Game.count("ore")>ore and not Game.Commissions.take(Game,page.rows[1].key,true),"Alternate supply grant")
	check(not Game.Commissions.pending(Game.s),"Reports paid")
	_reload()
	check(not Game.Commissions.pending(Game.s),"No resubmission on load")
	_key(page,KEY_LEFT)
	await _photo("banquet")
	_key(page,KEY_Z)
	check(camp.modal_id=="field_build","Open relic bench")
	camp.close_modal()
	Game.s.protection={"bit":1}
	_key(camp,KEY_U)
	camp.overlay.key_pressed(KEY_X)
	check(camp.overlay.use_core,"Visit the other drill recipe")
	await _photo("blueprint")
	camp.free()
	Game.new_game("endless",51)
	Game.go("base")
	camp=Ship.new()
	camp.size=UI.RECT.size
	camp.theme=UI.make_theme()
	add_child(camp)
	_key(camp,KEY_P)
	check(camp.overlay.local.size()>0 and camp.overlay.rows.size()==3,"Endless forecast")
	await _photo("planet")
	_key(camp.overlay,KEY_RIGHT)
	check(camp.overlay.page==7 and camp.overlay.rows.size()==3,"Local stories")
	await _photo("letters")
	_key(camp.overlay,KEY_DOWN)
	await _photo("letter2")
	camp.free()


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://journey-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			folder=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(folder)
	_stories()
	await _menu()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("JOURNEY · ",checks," checks | ",errors," failed")
	get_tree().quit(int(errors>0))
