extends Node
## The bench runs real input and inventory transactions. A seeded discovery
## ledger and a short controlled tunnel isolate the nine combinations. No
## changes to the game's equipment, damage or collision code for this test.
const Camp=preload("res://game/screen/camp.gd")
const Dive=preload("res://game/world/expedition.gd")
const Parts=preload("res://game/core/field_builds.gd")
const UI=preload("res://game/ui/ui.gd")
const DT:=1.0/60.0
var d
var checks:=0
var failures:=0
var folder:=""


func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)


func press(node:Node,key:Key)->void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=key
	node._unhandled_input(e)


func photo(tag:String)->void:
	if folder.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	check(image.save_png(folder.path_join(tag+".png"))==OK,"Capture "+tag)
	print("Snapshot ",tag," ",image.get_size())


func bank()->void:
	Game.new_game("story",42)
	Game.go("base")
	var s:=Game.s
	check(Parts.available(s),"New world")
	var cash:int=s.credits
	check(not Parts.make(Game,"drum") and Game.s.credits==cash,"Cannot buy a hidden diagram")
	check(not Parts.clue_revealed(Game.s,"drum"),"Clue starts hidden")
	var clue_price:int=int(Parts.clue_cost("drum").get("credits",0))
	Game.give("credits",clue_price)
	var clue_cash:int=Game.s.credits
	check(Parts.reveal_clue(Game,"drum") and Parts.clue_revealed(Game.s,"drum"),"Reveal clue deducts credits")
	check(Game.s.credits==clue_cash-clue_price,"Exact clue credit charge")
	check(not Parts.reveal_clue(Game,"drum") and Game.s.credits==clue_cash-clue_price,"No double clue charge")
	check(Parts.valid(Game.s) and Game.storage._valid(Game.s),"Clues ledger passes save validation")
	var s_bad:=Game.s.duplicate(true)
	s_bad.field_builds.clues={"unknown":true}
	check(not Parts.valid(s_bad),"Reject unknown clue id")
	Game.s.credits=cash
	Game.start_dive()
	Game.s.world.expeditions={"rescue":1}
	Game.finish_dive(false,12)
	check(Parts.unlocked(Game.s,"drum") and not Parts.known(Game.s,"drum"),"Return with first plan")
	check(not Parts.make(Game,"drum") and Game.s.credits==cash,"No partial payment")
	Game.new_scenario("story",42)
	Game.go("base")
	check(not Parts.available(Game.s),"Small maps remain playable")
	Game.new_game("endless",51)
	Game.go("base")
	Game.give("credits",2300)
	for id in ["ore","crystal","pearls","carapace","cinder","antitoxin","relic","chip","yeast"]:Game.give(id,7)
	var camp:=Camp.new()
	camp.theme=UI.make_theme()
	camp.size=UI.RECT.size
	add_child(camp)
	press(camp,KEY_Z)
	check(is_instance_valid(camp.overlay) and camp.modal_id=="field_build","Z opens workshop")
	if not camp.overlay:camp.free();return
	var bench=camp.overlay
	await photo("locked")
	Game.s.discoveries={"event/rescue":42,"event/fossil":42,"event/jet":42,"event/pollinate":42,
		"hunt/bell":42,"harvest/cinder":42,"elite/92":42}
	check(not Parts.unlocked(Game.s,"shell"),"Pollination alone is insufficient")
	Game.s.discoveries["harvest/pearls"]=42
	for i in Parts.IDS.size():
		var id:String=Parts.IDS[i]
		var cost:Dictionary=Parts.COSTS[i]
		var before:={}
		for k in cost:before[k]=Game.count(k)
		check(Parts.unlocked(Game.s,id),"Blueprint "+id)
		bench._process(.4)
		press(bench,KEY_1+i)
		if i==1:await photo("open")
		press(bench,KEY_ENTER)
		check(Parts.known(Game.s,id) and Parts.selected(Game.s,Parts.slot(id))==id,"Manufacture "+id)
		for k in cost:check(Game.count(k)==before[k]-cost[k],"Pay "+k)
		var remaining:int=Game.s.credits
		check(not Parts.make(Game,id) and Game.s.credits==remaining,"No double charge")
	bench._process(.8)
	await photo("paired")
	var count_before:=Game.count("cinder")
	var after:int=Game.s.credits
	press(bench,KEY_ENTER)
	check(Parts.selected(Game.s,"aux")=="" and Parts.known(Game.s,"flare"),"Can unmount a part")
	bench._process(.35)
	press(bench,KEY_ENTER)
	check(Parts.selected(Game.s,"aux")=="flare" and Game.s.credits==after and count_before==Game.count("cinder"),"Remount a part without charge")
	press(bench,KEY_Z)
	check(not is_instance_valid(camp.overlay),"Workshop closes")
	camp.free()
	var copy:Dictionary=Game.s.field_builds.duplicate(true)
	var s2:=Game.s.duplicate(true)
	s2.field_builds.primary="flare"
	check(not Game.storage._valid(s2),"Reject auxiliary in primary slot")
	s2=Game.s.duplicate(true)
	s2.field_builds.made.erase("wing")
	check(not Game.storage._valid(s2),"Reject missing manufactured part")
	Game.s.fuel=11
	check(Game.launch(),"Travel to a second star")
	Game.finish_takeoff()
	check(Game.fly_to(2) and Game.advance_flight(9.) and Game.land(2),"Land")
	Game.go("base")
	check(Game.s.field_builds==copy,"All manufactured parts cross the star map")


func _fit(main:String,side:String)->void:
	for id in [main,side]:
		var slot:=Parts.slot(id)
		if Parts.selected(Game.s,slot)!=id:check(Parts.equip(Game,id),"Equip "+id)
	check(Parts.selected(Game.s,"primary")==main and Parts.selected(Game.s,"aux")==side,"Equipment independent")


func _mount()->void:
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)


func _arena()->void:
	# A span of native cells is made dry and open; collisions still use
	# the normal tether, fog, gear and screen coordinate transforms.
	var field=d.cave
	d.fauna.mobs.clear()
	for y in range(3,12):
		for x in range(-7,8):
			var i:int=y*field.width+x+field.half_width
			field._grid[i]="rock" if y==11 else "air"
			field.physics.liquid.erase(i)
			field._changed(i)
	d.rope.setup(field,Vector2(10,130),Game.attr("rope"),[[10,151]])
	d._braked=false
	d.vel=Vector2.ZERO
	d.facing=1
	d._update_position()
	d._reveal(d.tile_at(d.actor))
	d.view.cam=d.view._target().round()


func _block(x:int,y:int,kind:String)->void:
	var field=d.cave
	field._grid[y*field.width+x+field.half_width]=kind
	field._changed(y*field.width+x+field.half_width)


func _each(main:String,side:String)->void:
	_fit(main,side)
	check(Game.start_dive(),"Dive "+main+side)
	_mount()
	_arena()
	var rig=d.field_build
	check(rig.main==main and rig.aux==side and rig.cells==3,"Full on descent")
	check(not Parts.equip(Game,main),"No mid-dive changes")
	var m:Dictionary=d.fauna.add("crab",Vector2i(-2,7))
	m.state="charge"
	m.timer=.2
	m.wake=true
	var old:Vector2=m.p
	var far:Dictionary=d.fauna.add("bat",Vector2i(-2,5))
	_block(-1,6,"rock")
	var location:Vector2=d.actor
	if main=="wedge":
		for k in range(1,4):
			for v in range(1-k,k):_block(k,7+v,"rock")
		_block(3,6,"site_wall")
	d.jet_fuel=.15
	d.strike_cooldown=.7
	var before:Dictionary=Game.s.get("magazines",{}).duplicate(true)
	var hp:float=d.hp
	press(d,KEY_Z)
	check(rig.cells==2 and not rig.use(d),"One activation then cooldown")
	if main=="drum":
		check(m.state=="stun" and m.p.x<old.x and d.fauna._free(m.p),"Sonic interruption and displacement")
		check(far.stun==0,"No pulse through stone")
	elif main=="wedge":
		check(d.cave.tile(1,7)=="air" and d.cave.tile(2,8)=="air" and d.cave.tile(3,7)=="air","Fan excavation")
		check(d.cave.tile(3,6)=="site_wall","Ruin remains protected")
	else:
		_block(3,7,"rock")
		for i in 12:rig.tick(d,DT)
		check(d.actor.x>location.x+38 and d.actor.x<=55.01 and d.rope.fits(d.actor),"Wing stops at wall")
	match side:
		"lock":
			check(m.stun>1.58 and far.stun==0,"Targeted magnetic pulse")
		"shell":
			d.hurt(20.0,d.actor,"test")
			check(d.hp==hp and rig.shield>0,"One-second shell")
		"flare":
			check(d.jet_fuel==d.JET_CAPACITY and d.strike_cooldown==0.0,"Propulsion and follow-up shot")
			check(Game.s.get("magazines",{})==before,"Reload still required")
	if main=="drum" and side=="shell":await photo("shield")
	d.free()
	# A fresh sortie each time. The newly paid loadout itself is retained.
	Game.go("base")


func _edges()->void:
	_fit("wedge","lock")
	Game.start_dive()
	_mount()
	_arena()
	var rig=d.field_build
	_block(1,7,"gate")
	_block(2,7,"ore")
	check(not rig.use(d) and rig.cells==3 and d.cave.tile(2,7)=="ore","Gate blocks all later cuts")
	_block(1,7,"rock")
	d.field_kit.cap=7
	check(not rig.use(d) and rig.cells==3 and d.cave.tile(1,7)=="rock","Respect depth cap")
	d.field_kit.cap=19
	d.drill_cell=Vector2i(0,8)
	d.aim=Vector2.DOWN
	_block(0,8,"rock")
	var at:Vector2=rig._satellite(d)
	check(rig.tip(d,at).contains("碎层楔") and rig.click(d,at) and d.cave.tile(0,8)=="air","Click along drill direction")
	d.free()
	Game.go("base")
	_fit("wing","shell")
	Game.start_dive()
	_mount()
	_arena()
	rig=d.field_build
	d.rope.max_length=24
	check(rig.use(d),"Start near tether cap")
	for i in 12:rig.tick(d,DT)
	check(d.rope.length<=24.01 and d.actor.x<25.0,"Tether blocks overshoot")
	d.free()
	Game.go("base")
	_fit("drum","flare")
	Game.start_dive()
	_mount()
	_arena()
	check(not d.field_build.use(d) and d.field_build.cells==3,"No waste without targets")
	d.fauna.add("bat",Vector2i(1,7))
	for i in 3:
		check(d.field_build.use(d),"Charge "+str(i))
		for tick in 70:d.field_build.tick(d,DT)
	check(not d.field_build.use(d) and d.field_build.cells==0,"Cannot spend a fourth charge")
	d.free()
	Game.go("base")


func _ingredients()->void:
	Game.new_game("story")
	Game.go("base")
	Game.start_dive()
	Game.s.world.expeditions={"lens":Game.s.day}
	check(Game.carry("cinder")==1,"Carry one flame fruit")
	Game.finish_dive(false,119)
	check(Game.local_food_count("cinder")==1 and Parts.unlocked(Game.s,"flare"),"Today's rare food still counts before crafting")
	for item in ["chip","yeast","credits"]:Game.give(item,Parts.COSTS[5][item])
	var cash:int=Game.s.credits
	check(Parts.make(Game,"flare"),"Reuse only ingredient in auxiliary circuit")
	check(Game.s.credits==cash-660 and Game.local_food_count("cinder")==0 and Game.count("cinder")==0,"Spent fruit leaves the fresh ledger as well as cargo")
	Game.give("cinder")
	check(Game.local_food_count("cinder")==0,"Replacement stock does not mint freshness")


func _save()->void:
	_fit("wedge","shell")
	Game.start_dive()
	_mount()
	for i in 200:
		d.advance(DT,0,true,false,Vector2.DOWN)
		if d.depth>=4 and d.drill_cell!=d.NONE:break
	check(d.field_build.use(d),"Native excavation")
	d.sync_save()
	var stored:Dictionary=d.field_build.packed()
	check(Game.storage.write(1,Game.s,true),"Write real mine")
	var bad:=Game.s.duplicate(true)
	bad.dive.field_build.cells=4
	check(not Game.storage._valid(bad),"Invalid counter")
	bad.dive.field_build.cells=2
	bad.dive.field_build.dash=.1
	check(not Game.storage._valid(bad),"Cannot smuggle a dash onto a wedge")
	bad.dive.field_build.dash=0.0
	bad.dive.field_build.cooldown=-1.0
	check(not Game.storage._valid(bad),"Invalid cooldown")
	bad.dive.field_build.cooldown=.2
	bad.field_builds.made.wedge="paid"
	check(not Game.storage._valid(bad),"Malformed receipt")
	d.free()
	check(Game.read_slot(1),"Read real mine")
	_mount()
	check(d.field_build.packed()==stored and d.field_build.cells==2,"Resume without charge duplication")
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://field-build-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			folder=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(folder)
	await bank()
	for main in Parts.MAINS:
		for side in Parts.AUX:
			await _each(main,side)
	_edges()
	_save()
	_ingredients()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("FIELD BUILDS · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
