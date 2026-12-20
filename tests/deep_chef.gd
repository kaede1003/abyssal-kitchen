extends "res://tests/local_meals_test.gd"
## Scripted pantry and catch fixtures. Every order still passes through
## the real booking, ingredient allocation, cooking, flight and settlement.
const Chef=Shift.Chef
const Dinner=preload("res://game/food/dinner.gd")
const UI=preload("res://game/ui/ui.gd")
var photos:=""
var checkpoints:=0


func provision(mode:="story",seed_id:=42)->void:
	begin(mode,seed_id)
	Game.s.shop.stove=2
	Game.s.shop.hangar=1
	Game.s.protected_sky=true
	Game.s.guards[str(Game.s.climate)]=true
	for food in ["cap","meat","spice","eel"]:Game.give(food,18)


func sample_for(j:int)->String:
	if not j in [0,3,5]:return ""
	for row in Game.Records.db().items:
		if Chef._sample_ok(Game.s,j,row.id):return row.id
	return ""


func _resume()->Shift:
	reload()
	check(Game.last_save_ok,"Save accepted")
	checkpoints+=1
	return Shift.new()


func fulfill(j:int)->void:
	var id:String=Chef.IDS[j]
	var sample:=sample_for(j)
	var bed:String=Chef.BEDS[j]
	var cargo:={}
	if sample!="":cargo[sample]=1
	if bed!="":cargo[bed]=1
	for food in ["cap","meat","spice","eel"]:Game.give(food,18)
	land(cargo)
	check(Game.start_dinner(),"Seat guest")
	var shift:=Shift.new()
	var entry:Dictionary=Chef.entries(Game.s)[j]
	var old:Dictionary={}
	for item in cargo:old[item]=Game.count(item)
	check(shift.reserve_course(id) and shift.d.special==entry.dish,"Book "+entry.title)
	check(not Chef.pages(Game.s).has(id),"An unserved order gives no reward")
	for item in cargo:check(Game.count(item)==old[item],"Reservation cannot spend "+item)
	shift=_resume()
	var income:int=Game.s.credits
	check(shift.begin() and not shift.reserve_course(""),"No changes in service")
	var lead:Dictionary=shift.d.slots[0]
	check(lead.kind==entry.guest and lead.dish==entry.dish and lead.chef_order.id==id,"Correct private table")
	var covered:=0
	for i in 1000:
		shift.choose()
		shift.advance(.08)
		var seat:Dictionary=shift.d.slots[0]
		if covered<3 and seat.get("state","")==["cook","fly","eat"][covered]:
			check(Chef.pages(Game.s).has(id)==(covered==2),"Only delivered food enters the album")
			for item in cargo:check(Game.count(item)==old[item]-1,"Only one extra consumed at cooking")
			shift=_resume()
			covered+=1
		if shift.d.stage=="report":break
	check(covered==3 and shift.d.stage=="report","Normal finish after 3 transitions")
	var r:Dictionary=shift.d.report
	check(r.get("course")==id and r.get("course_surcharge")==Chef.EXTRA[j],"The till recorded one commission")
	check(r.earned==Game.s.credits-income and r.earned==r.base+r.tips,"Exact reconciliation")
	var forged:=Game.s.duplicate(true)
	forged.dinner.report.erase("course_surcharge")
	check(not Chef.valid(forged),"Reject incomplete recipe receipts")
	check(r.aliens>0 and shift.d.shuttle.aboard==shift.d.shuttle.total,"The pier still works")
	check(Chef.pages(Game.s).has(id) and Chef.pages(Game.s)[id].sample==sample,"Persisted specimen")
	check(Chef.equip(Game,id),"Only one lunch travels with the chef")
	check(Chef.album(Game.s).active==id,"Correct lunch")
	Game.finish_dinner(r)
	check(Game.s.discoveries.has("dish/"+id),"The order grants an exploration record")
	print(id," (",sample,") paid ",r.get("course_surcharge",0)," after ",covered+1," saves")


func test_album()->void:
	provision()
	for j in Chef.IDS.size():fulfill(j)
	check(Chef.pages(Game.s).size()==6,"Collected all six")
	check(Chef.evidence(Game.s),"Ember is a story lead")
	var lunch:=Chef.album(Game.s)
	var tags:Dictionary=Game.s.world.atlas.cookbook
	for j in Chef.IDS.size():
		lunch.active=Chef.IDS[j]
		var changes:=0
		for key in ["volume","weight","drill","hp","oxygen"]:
			if Chef.value(Game.s,key,10.0)>10.0:changes+=1
		check(changes==(2 if j==5 else 1),"No lunches stack")
	check(Game.start_dinner(),"Can inspect at the next prep")
	var shift:=Shift.new()
	check(not shift.reserve_course("dawn"),"No repeat first sale")
	check(Chef.equip(Game,"") and Chef.value(Game.s,"hp",40)==40,"Unequip")
	for invalid in [{"story":1,"pages":{}},{"story":true,"pages":{"nova":{}}},{"story":false,"pages":{},"active":"shell"}]:
		Game.s.world.atlas.cookbook=invalid
		check(not Chef.valid(Game.s),"Corrupt recipe album")
	Game.s.world.atlas.cookbook=tags
	Game.s.dinner.private_order={"id":"dawn","sample":"D141"}
	check(not Chef.valid(Game.s),"Reject wrong habitat")
	Game.s.dinner.erase("private_order")
	Game.s.repaired=1
	Game.go("base")
	check(Game.move_district(1) and Chef.pages(Game.s).size()==6,"Local book follows all berths")
	Game.s.world.atlas={}
	check(Chef.pages(Game.s).is_empty(),"New planet gets its own album")


func test_arbitrage()->void:
	provision()
	Game.give("pearls",3)
	land({"ore":1})
	Game.start_dinner()
	var shift:=Shift.new()
	check(not shift.reserve_course("shell"),"Old pearls cannot become today's order")
	provision()
	land({"pearls":1})
	Game.start_dinner()
	shift=Shift.new()
	check(shift.reserve_course("shell") and shift.select("bread") and not shift.d.has("private_order"),"A menu change cancels reservation")
	check(shift.reserve_course("shell") and shift.reserve_course("") and not shift.d.has("private_order"),"Can release a seat")
	check(shift.reserve_course("shell"),"Book again")
	Game.pay({"pearls":1})
	check(not shift.begin(),"A missing ingredient blocks the stove")
	provision()
	land({"D001":1,"D091":1})
	Game.start_dinner()
	shift=Shift.new()
	check(not shift.reserve_course("prism","D001") and shift.reserve_course("prism","D091"),"Correct habitat")
	check(shift.begin(),"Seat but neglect the request")
	for i in 1000:
		shift.advance(.12)
		if shift.d.stage=="report":break
	check(Game.count("D091")==1 and Chef.pages(Game.s).is_empty(),"An angry guest takes no sample")
	provision()
	Game.s.shop.hangar=0
	land({"D141":1,"pearls":1})
	Game.start_dinner()
	shift=Shift.new()
	check(not shift.reserve_course("star"),"Last order requires a shuttle")
	provision()
	land({"D001":1,"D002":1})
	Game.start_dinner()
	shift=Shift.new()
	check(shift.reserve_course("dawn","D002"),"Pick a different garnish")
	check(shift.begin(),"Dawn service")
	for i in 1000:
		shift.choose()
		shift.advance(.10)
		if shift.d.stage=="report":break
	check(Game.count("D001")==1 and Game.count("D002")==0,"Only the chosen specimen is charged")
	check(Chef.pages(Game.s).dawn.sample=="D002","The selected sample goes in the book")


func variations()->void:
	var signatures:={}
	for n in range(500,596):
		var state:={"seed_id":n,"mode":"endless","world":{"journey":true,"atlas":{}}}
		var rows:=Chef.entries(state)
		signatures[str(rows)]=true
		for row in rows:
			check(not row.done and row.guest in Shift.GUESTS and row.dish in Shift.DISHES,"Plausible guest and dish")
	check(signatures.size()>72,"Vary guest and diet by planet")
	print("Planet menus · ",signatures.size()," distinct signatures")
	provision("endless",51)
	for j in [0,3,5]:fulfill(j)


func snap(tag:String)->void:
	if photos.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(photos.path_join(tag+".png"))==OK,"Photo "+tag)


func press(node:Control,k:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	node._unhandled_input(e)


func menu()->void:
	provision()
	land({"D001":1,"D002":1,"cinder":1})
	Game.start_dinner()
	var room:=Dinner.new()
	room.theme=UI.make_theme()
	add_child(room)
	room.set_process(false)
	room._process(.2)
	await snap("prep")
	press(room,KEY_K)
	press(room,KEY_1)
	press(room,KEY_RIGHT)
	check(room.chef_menu.sample=="D002","Choose garnish with arrows")
	await snap("sample")
	press(room,KEY_5)
	await snap("book")
	press(room,KEY_ENTER)
	check(room.shift.d.private_order.id=="ember" and not is_instance_valid(room.chef_menu),"Book using real controls")
	press(room,KEY_ENTER)
	for i in 1200:
		if room.stage=="report":break
		press(room,KEY_SPACE)
		room._process(.1)
		if i==17:await snap("service")
	check(room.stage=="report" and room.shift.d.report.get("course")=="ember","Serve and collect")
	await snap("receipt")
	press(room,KEY_UP)
	await snap("received")
	var before:=Game.attr("drill")
	press(room,KEY_ENTER)
	check(Game.attr("drill")>before and Chef.album(Game.s).active=="ember","Equip lunch from receipt")
	room._process(.25)
	press(room,KEY_ENTER)
	check(Game.s.phase=="base","Continue next morning")
	room.free()


func _flight(seed_id:int,planetary:bool)->void:
	# Seed 48 uses the starting ship, no stock handouts and the original
	# winch. Deep samples isolate ecosystem-to-table wiring with an
	# advanced stove, a reserved pearl and a probe next to a wild species.
	if planetary:
		provision("endless",seed_id)
		Game.give("pearls")
	else:begin("endless",seed_id)
	var j:=5 if planetary else 0
	var id:String=Chef.IDS[j]
	var found:=""
	check(Game.start_dive(),"Deploy at discovery site")
	var d=preload("res://game/world/expedition.gd").new()
	add_child(d)
	d.set_physics_process(false)
	var target_y:=0
	if planetary:
		for m in d.life.actors:
			if not Chef._sample_ok(Game.s,j,m.raw) or not d.rope.fits(d.center_of(m.home)):continue
			target_y=m.home.y
			d.rope.setup(d.cave,d.center_of(m.home),Game.attr("rope"),[])
			d.vel=Vector2.ZERO
			d._braked=false
			d._update_position()
			break
	for i in 280:
		d.advance(1.0/60,0,not planetary,false,Vector2.ZERO if planetary else Vector2.DOWN)
		for m in d.life.actors:
			if not m.awake or not Chef._sample_ok(Game.s,j,m.raw):continue
			if d.life.use(d,d.tile_at(m.p)) and Game.count(m.raw,true)>0:
				found=m.raw
				break
		if found!="":break
		if not planetary and d.depth>16:break
	print("Wild catch · ",seed_id," · ",found," · depth ",d.depth," probe requested ",target_y," · air ",d.oxygen)
	check(found!="","Natural field target was actually collected at "+str(seed_id))
	if found.is_empty():
		d.free()
		return
	press(d,KEY_R)
	press(d,KEY_ENTER)
	for i in 60:
		if Game.s.phase=="base":break
		d._physics_process(1.0/60)
	d.free()
	check(Game.s.phase=="base" and Game.local_food_count(found)>0,"Return with a fresh sample")
	check(Game.start_dinner(),"Open the real restaurant")
	var shift:=Shift.new()
	if not shift.reserve_course(id,found):
		check(false,"Booking failed "+Chef.issue(shift,j,found))
		return
	check(shift.begin(),"Book and open")
	for i in 1100:
		if shift.d.stage=="report":break
		shift.choose()
		shift.advance(.1)
	check(shift.d.report.get("course")==id and Chef.pages(Game.s).get(id,{}).get("sample","")==found,"Pay using a real specimen")
	Game.finish_dinner(shift.d.report)
	check(Game.s.day==2 and Game.s.discoveries.has("dish/"+id),"Turn a natural meal into a discovery")


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://chef-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			photos=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(photos)
	test_album()
	test_arbitrage()
	variations()
	_flight(48,false)
	for n in [51,46,56]:_flight(n,true)
	await menu()
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("DEEP CHEF · %d saves · %d checks | %d failed"%[checkpoints,checks,failures])
	get_tree().quit(int(failures>0))
