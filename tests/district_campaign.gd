extends Control
## Boundary cases independent of the real input walkthrough in story_campaign.
## Fixtures deliberately exercise the last stamp, deadlines and archive data.
const D=preload("res://game/core/districts.gd")
const Archive=preload("res://game/core/fire_archive.gd")
const Hearth=preload("res://game/world/hearth.gd")
const Camp=preload("res://game/screen/camp.gd")
const Cave=preload("res://game/world/caverns.gd")
var checks:=0
var errors:=0
var folder:=""


func check(ok:bool,desc:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(desc)


func reload()->void:
	var slot:=Game.slot
	check(Game.storage.write(slot,Game.s,true) and Game.read_slot(slot) and not Game.storage.recovered,"Save active field and archive")


func prepare()->void:
	Game.new_game("story")
	Game.go("base")
	Game.s.clues=3
	Game.s.boss_dead=true
	Game.s.fuel=8
	check(not Game.move_district(1),"Broken hull")
	for rank in range(1,4):
		Game.s.repaired=rank
		check(D.unlocked(Game.s)==8*rank-1,"Repair opens a bank")
		check(not Game.move_district(-1) and not Game.move_district(8*rank),"Reject unreachable index")
	check(not Game.launch(),"A repaired engine alone cannot clear the belt")


func boundaries()->void:
	prepare()
	Game.s.world.sites={"progress":{"R001":{"open":true},"R002":{"looted":true}}}
	check(not D.survey(Game.s).proof[0],"Cross-room auto-open and bypass do not constitute a solution")
	Game.s.world.sites.progress.R001.looted=true
	check(D.survey(Game.s).proof[0],"Open and loot the same room")
	Game.s.world.erase("sites")
	for key in ["0","10","-10","20"]:Game.s.world.get_or_add("soundings",{})[key]=14
	Game.s.world.elites={"26":1,"58":1,"92":1}
	check(D.survey(Game.s).tier==0,"No actual table order")
	Game.s.world.landing_catch={"day":Game.s.day,"food":{"meat":1}}
	D.supper(Game,{"local_meals":1,"local_dishes":{"grill":1}})
	check(D.survey(Game.s).tier==1 and D.count(Game.s)==0,"Home is a research project but not an outer lamp")
	Game.s.world.erase("landing_catch")
	Game.s.world.guardian_hp=0
	Game.s.world.caches=[{"x":5,"y":20,"items":{"ore":3},"kind":"lost"}]
	Game.s.world.tunnels={"288":"air"}
	for i in range(1,16):
		check(Game.move_district(i),"Visit district "+str(i))
		check(Game.s.seed_id==42 and Game.cave_seed()!=42 and not Game.s.boss_dead,"Independent local guardian")
		for x in [-10,0,20,40]:
			Game.s.site_x=x
			D.landed(Game.s,true,46)
			D.landed(Game.s,false,13)
			check(not Game.s.world.has("soundings") or not Game.s.world.soundings.has(str(x)),"No dead or shallow exploits")
			D.landed(Game.s,false,14)
		Game.s.world.elites={"26":1,"58":1}
		Game.s.world.deep_harvest={"pearls":Game.s.day}
		D.landed(Game.s,false,48)
		check(D.survey(Game.s).n==2,"Missing cargo is not a successful recovery")
		Game.s.bag.pearls=1
		D.landed(Game.s,false,48)
		Game.s.bag.clear()
		Game.s.world.landing_catch={"day":Game.s.day,"food":{}}
		var r:={"local_meals":1,"local_dishes":{"rice":1}}
		D.supper(Game,r)
		D.supper(Game,r)
		Game.s.world.erase("landing_catch")
		check(D.count(Game.s)==i and D.home_clear(Game.s),"Exactly one stamp per district")
		check(not Game.can_leave(),"Optional beacons do not substitute for flight data")
	# An existing M5 ship which earned clearance must still be able to depart.
	Game.s.world.erase("journey")
	reload()
	check(Game.move_district(0),"Return to the original winch")
	check(Game.s.boss_dead and Game.s.world.guardian_hp==0,"Home guardian is still dead")
	check(Game.s.world.caches[0].items.ore==3 and Game.s.world.tunnels["288"]=="air","Caches and tunnels survive")
	check(Game.move_district(12) and Game.s.world.salvage.pearls==Game.s.day,"Reopen sleeping field")
	check(Game.can_leave() and Game.launch(),"Ready while abroad")
	Game.finish_takeoff()
	Game.finish_credits()
	check(Game.fly_to(4) and Game.advance_flight(9.) and Game.land(4),"Travel to second planet")
	Game.go("base")
	check(D.count(Game.s)==0 and Game.Research.progress(Game.s)==16,"Fresh planet retains research")
	Game.s.fuel=8
	check(Game.launch(),"Leave without a compulsory rebuild")
	Game.finish_takeoff()
	check(Game.fly_to(Game.Nav.ORIGIN) and Game.advance_flight(9.) and Game.land(Game.Nav.ORIGIN),"Return from orbit")
	Game.go("base")
	check(Game.s.world.district==12 and D.count(Game.s)==15,"Original sector and lights remembered")
	reload()
	check(Game.move_district(0) and Game.s.boss_dead,"Original region accessible after landing")
	Game.s.evening=true
	check(not Game.move_district(1),"Lock berth before service")
	Game.s.evening=false
	var malformed:Dictionary=Game.s.world.atlas.hold["1"]
	var size:int=malformed.size
	malformed.size=0
	check(not Game.move_district(1) and Game.s.world.district==0,"Refuse damaged archive without losing work")
	malformed.size=size
	var poisoned:=JSON.stringify({"field":{"district":1},"boss":false}).to_utf8_buffer()
	Game.s.world.atlas.hold["1"]={"size":poisoned.size(),"data":Marshalls.raw_to_base64(poisoned.compress(FileAccess.COMPRESSION_ZSTD))}
	check(not Game.move_district(1) and Game.s.world.district==0,"Rejected archive lacks guardian identity")
	Game.s.world.atlas.hold["1"]=malformed
	check(Game.move_district(1),"Healthy archive still accessible")


func legacy()->void:
	prepare()
	Game.s.world.erase("atlas")
	Game.s.world.erase("district")
	Game.s.world.erase("theme")
	Game.s.world.tunnels={"875":"air"}
	Game.s.research={"stars":{"654":12},"levels":{"torque":2},"rig":"torque"}
	reload()
	check(not D.needs_route(Game.s) and Game.can_leave(),"Preserve M4 departure permit")
	check(Game.s.world.tunnels.has("875") and Game.attr("drill")>1.15,"Migration keeps old digs and installed engineering")
	check(Game.move_district(1) and Game.move_district(0),"Use new berths on a migrated planet")
	check(Game.s.world.tunnels.has("875") and Game.can_leave(),"No new obligation on return")
	for key in ["hold","pages","done","stars"]:
		var bad:=Game.s.duplicate(true)
		bad.world.atlas[key]=[]
		check(not Game.storage._valid(bad),"Reject invalid "+key)


func catalogue()->void:
	prepare()
	var rewarded:={}
	for i in 24:
		if i>0:check(Game.move_district(i),"Recipe field")
		var w:Dictionary=Game.s.world
		w.hearths={}
		for number in range(1,33):
			var id:="R%03d"%number
			w.hearths[id]=3
			check(Archive.resolve(Game).is_empty(),"An unfinished round pays nothing")
			w.hearths[id]=4
			for gift in Archive.resolve(Game):
				check(Game.Records.row(gift).get("kind")=="料理" and not rewarded.has(gift) and Game.count(gift)==1,"One edible recipe per page")
				rewarded[gift]=true
			check(Archive.resolve(Game).is_empty(),"Cannot redeem twice")
			if i==23 and number==1:check(Archive.ending(Game.s)=="灯下有家","All districts welcome the chef")
		check(Hearth.score(w)==32,"No lost chambers")
		if i%8==7:reload()
	check(rewarded.size()==96 and Game.s.world.atlas.kitchen.count==768 and Archive.ending(Game.s)=="一颗星的团圆饭","All 96 original recipe cards and full ending")
	check(Game.move_district(0) and Archive.resolve(Game).is_empty(),"No double collection on revisit")
	var total_time:=Archive.ALL*Hearth.CYCLE*Hearth.ROUNDS
	print("Optional challenge schedule, not a timed playthrough · ",total_time," seconds · ",rewarded.size()," dishes")


func generation()->void:
	var variants:={}
	for key in range(1000,1256):
		var state:={"mode":"endless","seed_id":key,"world":{"atlas":{}}}
		var regions:={}
		var seeds:={}
		for i in 24:
			var region:=D.theme(state,i)
			var local:=D.seed_for(state,i)
			var dim:=Cave.dimensions(local,false)
			var wells:=Cave.docks(dim.x/2)
			check(not seeds.has(local) and wells.size()>=9 and dim.y<=192,"Real district size and dock budget")
			seeds[local]=true
			regions[region]=true
			var signature:=Hearth.plan(local,i,2,region)
			var distinct:={}
			for step in signature:distinct[step[0]]=true
			check(distinct.size()==4 and signature==Hearth.plan(local,i,2,region),"Deterministic changing trials")
			variants[hash(signature)]=true
		check(regions.size()==16,"No missing habitat")
	check(variants.size()>4000,"Hundreds of route variants")
	print("Seed matrix · 256 planets · 6144 independently sampled districts · ",variants.size()," distinct first eastern sequences")


func picture(id:String)->void:
	if folder.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(folder.path_join(id+".png"))==OK,"Capture")


func menu()->void:
	prepare()
	var c:=Camp.new()
	add_child(c)
	var event:=InputEventKey.new()
	event.keycode=KEY_E
	event.pressed=true
	c._unhandled_input(event)
	check(Game.s.world.district==1,"Surface changes field directly")
	c.view._process(3.1)
	await picture("camp")
	event.keycode=KEY_M
	c._unhandled_input(event)
	check(c.modal_id=="district","Open paper record")
	Game.settings.hints=true
	var cell5:Vector2=c.overlay._sector_rect(5).get_center()
	check(c.overlay._get_tooltip(cell5).contains("黑潮港") and c.overlay._get_tooltip(cell5).contains("前往"),"24-district grid tooltip")
	var left_key:=InputEventKey.new()
	left_key.keycode=KEY_LEFT
	left_key.pressed=true
	c.overlay._unhandled_input(left_key)
	check(c.overlay.chapter==4,"Left key from chapter 0 opens Shore Suppers")
	var one_key:=InputEventKey.new()
	one_key.keycode=KEY_1
	one_key.pressed=true
	c.overlay._unhandled_input(one_key)
	check(c.overlay.chapter==0,"Number key jumps directly to chapter 0")
	var f1=c.overlay.find_child("Filter1",true,false)
	var f2=c.overlay.find_child("Filter2",true,false)
	check(f1!=null and f1.visible and f2!=null and f2.visible,"Beacon filter pills visible on chapter 0")
	c.overlay._set_filter(1)
	check(c.overlay._filter==1 and c.overlay._filter_matches(true,0,false) and not c.overlay._filter_matches(true,1,false),"Unlit filter highlights open unlit districts")
	await picture("page0-filter")
	c.overlay._set_filter(0)
	for i in 5:
		await picture("page"+str(i))
		if i==1:check(not f1.visible,"Filter pills hide outside chapter 0")
		if i==3:
			var tip_col1:String=c.overlay._get_tooltip(Vector2(878,223))
			var tip_col2:String=c.overlay._get_tooltip(Vector2(1130,223))
			check(tip_col1.contains("荧苔浅层") and tip_col2.contains("纯液深海"),"Cookbook two-column tooltips match non-overlapping slots")
		c.overlay._flip()
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=cell5
	c.overlay._gui_input(click)
	check(Game.s.world.district==5 and not is_instance_valid(c.overlay),"Direct relocate from 24-district beacon grid")
	Game.s.repaired=1
	event.keycode=KEY_M
	c._unhandled_input(event)
	click.position=c.overlay._sector_rect(10).get_center()
	c.overlay._gui_input(click)
	check(Game.s.world.district==5 and c.overlay._get_tooltip(click.position).contains("未解锁"),"Reject locked district click")
	Game.s.repaired=3
	Game.s.evening=true
	click.position=c.overlay._sector_rect(0).get_center()
	c.overlay._gui_input(click)
	check(Game.s.world.district==5,"Reject direct relocate during evening")
	Game.s.evening=false
	c.overlay._gui_input(click)
	check(Game.s.world.district==0 and Game.cave_seed()==42,"Return to ground zero via direct relocate")
	# Test live lost-bag snapshot across move() and clickable lost-bag tag on chapter 1.
	check(Game.move_district(5),"Move to district 5 for lost-bag check")
	Game.s.world.lost=[{"x":6,"y":18}]
	check(Game.move_district(1),"Move away snapshots lost bag immediately")
	check(int(Game.s.world.atlas.pages.get("5",{}).get("lost",0))==1,"Live lost-bag count stored on move")
	event.keycode=KEY_M
	c._unhandled_input(event)
	var e_key:=InputEventKey.new()
	e_key.keycode=KEY_E
	e_key.pressed=true
	c.overlay._unhandled_input(e_key)
	check(c.overlay.chapter==1,"E / RB flips to chapter 1")
	await picture("page1-lost")
	var tag0:Vector2=c.overlay._lost_tag_rect(0).get_center()
	check(c.overlay._get_tooltip(tag0).contains("黑潮港") and c.overlay._get_tooltip(tag0).contains("遗失包"),"Lost-bag tag tooltip")
	click.position=tag0
	c.overlay._gui_input(click)
	check(Game.s.world.district==5 and not is_instance_valid(c.overlay),"Clicking lost-bag tag relocates directly to recover pack")
	Game.s.world.lost=[]
	check(Game.move_district(0) and int(Game.s.world.atlas.pages.get("5",{}).get("lost",0))==0,"Cleared lost bag updates snapshot")
	# Test Dock -> Beacons log shortcut and keyboard Up/Down + Space direct relocate.
	c.open_book(3)
	check(c.overlay.frame.find_child("Beacons",true,false)!=null,"Dock exposes Beacons log link")
	await picture("dock-beacons")
	c.overlay.key_pressed(KEY_M)
	check(c.modal_id=="district","M from Dock opens coastal relay log")
	var down_key:=InputEventKey.new()
	down_key.keycode=KEY_DOWN
	down_key.pressed=true
	c.overlay._unhandled_input(down_key)
	var space_key:=InputEventKey.new()
	space_key.keycode=KEY_SPACE
	space_key.pressed=true
	c.overlay._unhandled_input(space_key)
	check(Game.s.world.district==1 and not is_instance_valid(c.overlay),"Up/Down + Space relocates directly from relay log")
	check(Game.move_district(0) and Game.cave_seed()==42,"Back to ground zero")
	c.free()


func lost_grid()->void:
	prepare()
	for idx in D.TOTAL:
		if idx>0:check(Game.move_district(idx),"Visit each recovery site")
		Game.s.world.lost=[{"x":idx,"y":41,"day":Game.s.day}]
	check(Game.move_district(0),"All 24 reports archived")
	var c:=Camp.new()
	add_child(c)
	c.open_device("district")
	c.overlay._goto(1)
	await picture("page1-lost-all")
	var tags:Array[Rect2]=[]
	for idx in D.TOTAL:
		var rect:Rect2=c.overlay._lost_tag_rect(idx)
		check(rect.end.y<603 and rect.end.x<=1260,"Tag clear of page tabs")
		for seen in tags:check(not rect.intersects(seen),"Recovery tags are not overlapping")
		tags.append(rect)
		check(c.overlay._lost_at(rect.get_center())==idx and c.overlay._get_tooltip(rect.get_center()).contains(D.NAMES[idx]),"Visible recovery tag "+str(idx))
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=tags.back().get_center()
	Game.s.repaired=1
	c.overlay._gui_input(click)
	check(Game.s.world.district==0 and c.overlay._get_tooltip(click.position).contains("尚未解锁"),"Last recovery tag respects region locks")
	Game.s.repaired=3
	Game.s.evening=true
	c.overlay._gui_input(click)
	check(Game.s.world.district==0,"No evening recovery flight")
	Game.s.evening=false
	c.overlay._gui_input(click)
	check(Game.s.world.district==23 and Game.s.world.lost[0].x==23 and not is_instance_valid(c.overlay),"Mouse travel to the 24th archived recovery site")
	c.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://atlas-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			folder=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(folder)
	generation()
	boundaries()
	legacy()
	catalogue()
	await menu()
	await lost_grid()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("DISTRICT CAMPAIGN · ",checks," checks | ",errors," failed")
	get_tree().quit(int(errors>0))
