extends Node
## No editor state or player save is needed. All destinations are temporary.
const Records=preload("res://game/field/records.gd")
const Art=preload("res://game/field/artwork.gd")
const Guide=preload("res://game/field/guide.gd")
const Camp=preload("res://game/screen/camp.gd")
const Shift=preload("res://game/food/shift.gd")
const Store=preload("res://game/core/storage.gd")
const UI=preload("res://game/ui/ui.gd")
var checks:=0
var errors:=0
var out:=""
var root
var camp

func _ready()->void:
	Game.test_mode=true
	Game.settings.autopause=false
	Game.settings.motion=false
	Game.fleet={"F01":true}
	Game.new_scenario("story",42,1,73,4)
	check(Game.s.look==73 and Game.s.hull==0,"Locked ship cannot be chosen")
	Game.s.phase="base"
	root=Control.new()
	root.theme=UI.make_theme()
	UI.place(self,root,UI.RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out=a.trim_prefix("out=")
			DirAccess.make_dir_recursive_absolute(out)
	if not "discovery" in OS.get_cmdline_user_args():
		_validate()
		_exchange()
		_ship_skills()
		_previous()
		await _walk()
	await _discover()
	await Sound.shutdown()
	print("FIELD GUIDE · %d checks | %d failed"%[checks,errors])
	get_tree().quit(0 if not errors else 1)

func check(ok:bool,title:String)->void:
	checks+=1
	if not ok:
		errors+=1
		if errors<10:push_error(title)

func frame(label:String)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var pic:=get_viewport().get_texture().get_image()
	check(pic.save_png(out.path_join(label+".png"))==OK,label)
	print("Draw ",label)

func _validate()->void:
	var d:=Records.db()
	check(d.monsters.size()==160 and d.bosses.size()==16 and d.items.size()==440,"Collection content count")
	check(d.medals.size()==96 and d.places.size()==48 and d.ruins.size()==32 and d.jobs.size()==128,"Contracts count")
	var used:Dictionary={}
	for m in d.medals:
		check(not used.has(m.icon) and Art.texture(m.icon)!=null,"Pin "+m.id)
		used[m.icon]=true
	for i in d.items:
		var pic:=Art.texture(i.id)
		check(pic and pic.get_width()==64 and pic.get_height()==64, i.id)
	for c in d.monsters:
		var node:=Records.row(c.terrain.node)
		check(c.zone==node.zone and Records.row(c.rawId).name==c.item and Records.row(c.outId).name==c.use,"Linked records for "+c.id)
		check(Art.texture(c.id).get_width()==128 and not c.terrain.signal.is_empty(),"Visual "+c.id)
	for v in d.jobs:
		check(not Records.row(v.target).is_empty(),"Target "+v.id)
	var prior:=Game.s.duplicate(true)
	for k in ["monsters","bosses","places","ruins","items","jobs","skies"]:
		for v in d[k]:Records.award(Game.s,v.id)
	Game.s.story_complete=true
	Game.s.mode="endless"
	Game.refresh_collection()
	check(Game.s.book.earned.size()==96,"All counters reach the design thresholds with a full reference set")
	Game.s=prior
	Game.fleet={"F01":true}

func _exchange()->void:
	Game.s.credits=300
	var purse:int=Game.s.credits
	check(not Game.process_sample("C031") and Game.s.credits==purse,"No free dish")
	Game.s.phase="dive"
	Game.observe("C031")
	check(Game.carry("D031")==1 and is_equal_approx(Game.weight(),.25) and Game.volume()==1,"Fruit has real mass and size")
	check(not Game.process_sample("C031"),"Can only process in the galley")
	Game.finish_dive(false,6)
	check(Game.count("D031")==1 and Game.count("D031",true)==0,"Recovered field samples go into storage")
	check(Game.process_sample("C031") and Game.count("P031")==1 and Game.count("D031")==0,"Harvest turns into a dessert")
	check(not Game.process_sample("C031") and Game.field_offer().name=="琥珀布丁","No duplicate cooking")
	for id in ["C001","C007","C011"]:
		Game.observe(id)
		Game.give(Records.row(id).rawId)
		check(Game.process_sample(id),"Craft "+id)
	check(Game.owned(3),"Four plants including honey unlock the hive")
	Game.give("O001")
	check(not Game.claim_job("Q003"),"Cannot hand in a half order")
	Game.give("O001")
	check(Game.claim_job("Q003") and Game.count("O001")==0,"Two ores consumed")
	check(not Game.claim_job("Q003"),"No double pay")
	for id in ["C041","C043","C046"]:Game.observe(id)
	check(not Game.owned(1),"Three aquatic creatures alone are insufficient")
	Game.record_ruin("R009")
	check(Game.owned(1) and Game.s.book.seen.has("A009"),"Aquatic site + observations unlock tideship")
	var bank:int=Game.s.credits
	Game.record_ruin("R009")
	check(Game.s.credits==bank,"No double bounty")
	Game.record_beast("boss")
	check(Game.owned(2) and Game.s.book.seen.has("K014"),"Boss unlocks the forge")
	Game.s.story_complete=true
	Game.s.phase="credits"
	Game.finish_credits()
	check(Game.owned(4) and Game.s.mode=="endless","Ending unlocks final ship")
	Game.s.phase="base"

func _ship_skills()->void:
	Game.s.fuel=12
	check(not Game.switch_ship(3) and Game.s.fuel==12,"Cannot discard fuel when swapping")
	Game.s.fuel=0
	check(Game.switch_ship(2) and Game.s.max_fuel==14 and is_equal_approx(Game.attr("weight"),37.76) and is_equal_approx(Game.attr("drill"),1.18),"Forge stats")
	var value:=Game.sale_value()
	check(Game.switch_ship(4) and Game.s.shop.hangar==1 and Game.sale_value()==value,"Free hangar cannot be resold")
	check(Game.switch_ship(1) and Game.s.shop.hangar==0,"Free hangar stays with ship")
	Game.s.climate=4
	Records.hull_info(Game.s,Game.s.hull)
	check(Game.s.protected_sky and not Game.install_guard(),"No redundant native shield")
	Game.s.climate=5
	Records.hull_info(Game.s,Game.s.hull)
	Game.s.credits=220
	check(not Game.s.protected_sky and Game.install_guard() and Game.s.credits==55,"Install weather gear")
	check(not Game.install_guard() and Game.s.credits==55,"Only charge once")
	check(Game.switch_ship(0) and Game.s.protected_sky,"Retain purchased modules")
	for hull in 5:
		Game.new_scenario("endless",42,1,17,hull)
		Game.s.climate=6
		Records.hull_info(Game.s,hull)
		Game.s.credits=400
		Game.start_dinner()
		var shift:=Shift.new()
		var min_guests:=int(shift.d.queue.size())
		check(min_guests>=3 and not Game.s.protected_sky,"Climate emergency access")
		check(shift.d.slots.size()==Game.s.base_seats,"Seat layout matches hull")
		Game.s.phase="base"
		Game.s.dinner={}
		check(Game.install_guard(),"Install on every hull")
		Game.start_dinner()
		var full:=Shift.new()
		check(full.d.queue.size()>min_guests,"Restoring protection returns public seats")
		Game.s.phase="base"
		Game.s.dinner={}
		Game.s.burn_debt=99
		Game.s.fuel=Game.minimum_fuel()
		check(Game.launch(),"Minimum fuel starts travel")
		Game.finish_takeoff()
		check(Game.fly_to(0) and Game.advance_flight(11) and Game.land(0) and Game.s.fuel==0,"Minimum fuel is sufficient")
		check(Game.s.look==17 and Game.s.hull==hull,"Robot and ship persist between planets")

func _previous()->void:
	var prior:=Store.new()
	var fresh:=Store.new()
	prior.folder="user://m1raw-%d"%OS.get_process_id()
	fresh.folder="user://m11raw-%d"%OS.get_process_id()
	for f in [prior,fresh]:DirAccess.make_dir_recursive_absolute(f.folder)
	var state:=Game._initial("story",44)
	for k in ["look","book","hull","field_stock","guards","climate","ship_name","base_seats","protected_sky","burn_debt","burn_rate","max_fuel"]:state.erase(k)
	check(prior.write(1,state,true),"Write old save")
	fresh.previous=prior.folder
	check(fresh.exists(1) and fresh.load_slot(1).seed_id==44,"Fallback when target has no newer slot")
	var current:=Game.storage
	Game.storage=fresh
	check(Game.read_slot(1) and Game.s.hull==0 and Game.s.look==0 and Game.s.book.has("seen"),"Upgrade missing fields")
	Game.s.credits+=123
	check(fresh.write(1,Game.s,true) and fresh.load_slot(1).credits==158 and prior.load_slot(1).credits==35,"Original untouched")
	Game.storage=current
	for f in [prior,fresh]:
		DirAccess.remove_absolute(f._path(1))
		DirAccess.remove_absolute(f.folder)

func _walk()->void:
	Game.fleet={"F01":true}
	Game.new_scenario("story",42,1,0)
	Game.s.phase="base"
	camp=Camp.new()
	UI.place(root,camp,UI.RECT)
	await frame("surface")
	for key in ["chef","pack","medals","hangar","book"]:
		camp.open_device(key)
		check(camp.overlay.panel!=null,"Mount "+key)
		await frame(key)
		camp.close_modal()
	camp.open_device("book")
	var g=camp.overlay.panel
	g._select_tab(0)
	g.query.text="C031"
	g._search("C031")
	check(g.matches.is_empty() and g.pick.is_empty(),"Hidden codes cannot be looked up")
	Game.observe("C031")
	g._search("C031")
	check(g.matches.size()==1 and g.pick=="C031","Search after collection")
	g._mark("C031")
	g._open("D031")
	check(g.group==1 and g.pick=="D031","Harvest link")
	g.handle_back()
	check(g.group==0 and g.pick=="C031","Return to filtered specimen")
	g._reset()
	g._filter(2)
	check(g.matches.size()==1,"Favourites")
	g._reset()
	for i in range(6):
		g._select_tab(i)
		await frame("book-"+str(i))
		check(g.matches.size()==[160,440,48,32,16,128][i],"Data shelves")
		for n in range(0,g.matches.size(),20):
			g.page=n/20
			g._refresh()
			check(not g.pick.is_empty(),"Page selection")
	g._select_tab(0)
	g._open("C031")
	Game.observe("C031")
	Game.give("D031")
	g._refresh()
	await frame("honey")
	g._cook("C031")
	check(Game.count("P031")==1,"UI recipe consumes a sample")
	camp.close_modal()
	check(not is_instance_valid(camp.overlay),"Close guide")
	Game.s.debrief={"haul":{},"dead":false,"depth":42}
	for i in range(1,26):Game.s.debrief.haul["D%03d"%i]=1
	camp._debrief()
	camp._flip(1)
	camp._flip(1)
	check(camp.haul_page==2,"Return manifest page reaches 25th sample")
	await frame("haul")
	camp.close_modal()
	check(Game.s.debrief.is_empty() and camp.hud.visible,"Closing haul returns to the same active map")
	camp.free()


# The central story shaft contains the ordinary starter mushroom. Until
# the rock face opens, even the live, nearby actor must remain a silhouette.
func _discover()->void:
	Game.new_game("story")
	Game.go("base")
	var notes=Guide.Records
	check(not notes.encountered("C001"),"No discovery on world creation")
	camp=Camp.new()
	UI.place(root,camp,UI.RECT)
	camp.open_device("book")
	await frame("first-locked")
	camp.free()
	check(Game.start_dive(),"Enter the central well")
	var d:=preload("res://game/world/expedition.gd").new()
	UI.place(root,d,UI.RECT)
	d.set_physics_process(false)
	var dt:=1.0/60
	var collected:=-1
	var acquired:=false
	var film:=not out.is_empty() and DisplayServer.get_name()!="headless"
	for i in 196:
		if not acquired and d.grounded and d.depth>=6:
			acquired=true
			print("First landing ",i," at ",d.actor)
		if not acquired:d.advance(dt,0,true,false,Vector2.DOWN)
		else:d.advance(dt,-1 if d.actor.x>0 else 0)
		if i==0:check(not notes.encountered("C001"),"Rock blocks the first observation")
		if collected<0 and acquired and d.actor.x<=0 and notes.encountered("C001"):
			check(not Game.s.book.seen.has("C001") and not notes.encountered("D001"),"Observation precedes harvest")
			check(not notes.encountered("B014"),"Knowing which planet is home does not reveal its boss")
			var key:=InputEventKey.new()
			key.keycode=KEY_E
			key.pressed=true
			d._unhandled_input(key)
			if Game.count("D001",true)>0:collected=i
		if film and i%3==0:
			await RenderingServer.frame_post_draw
			var picture:=get_viewport().get_texture().get_image()
			check(picture.save_png(out.path_join("down%03d.png"%(i/3)))==OK,"Record descent")
		if collected>=0 and i-collected>=34:break
	print("Collection frame ",collected," last position ",d.actor," / ",Game.s.book.get("encounters"))
	check(collected>=0 and Game.s.book.seen.has("C001") and Game.count("D001",true)==1,"E collects the recorded mushroom")
	d._finish(false)
	d.free()
	camp=Camp.new()
	UI.place(root,camp,UI.RECT)
	camp.open_device("book")
	var guide=camp.overlay.panel
	check(guide.pick=="C001" and not notes.encountered("P001"),"The recipe stays unknown until the first preparation")
	await frame("first-entered")
	guide._cook("C001")
	check(Game.count("P001")==1 and notes.encountered("P001"),"First preparation reveals soup")
	guide._open("P001")
	await frame("first-soup")
	camp.free()
