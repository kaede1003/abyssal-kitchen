extends "res://tests/story_campaign.gd"
## Three fresh endless crews in independent slots. The pilot drives the
## existing winch and harvest inputs, then the actual dinner and orbit UI.
## Pass -- --shots=/absolute/directory to capture the map and restaurant.
const Chart=preload("res://game/screen/chart.gd")
const Dinner=preload("res://game/food/dinner.gd")
const SEEDS:=[51,46,56]
const LOADOUTS:=["standard","light","heavy"]
const CLOCK:=0.2
var pictures:=""
var starting_seed:=0
var mode:=""
var charge_count:=0
var earned_fuel:=0
var screenshots:=0
var shift_rewards:=0
var equipped:={}


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for value in OS.get_cmdline_user_args():
		if value.begins_with("--shots="):pictures=value.trim_prefix("--shots=")
	if not pictures.is_empty():
		if not pictures.is_absolute_path() or DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(pictures)!=OK:
			push_error("Screenshot mode requires a display and a writable absolute folder")
			await Sound.shutdown()
			get_tree().quit(1)
			return
	var old:=Game.storage.folder
	Game.storage.folder="user://endless-campaign-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var completed:=0
	for biome in SEEDS.size():
		if failed:break
		if await _journey(biome):completed+=1
		if is_instance_valid(dive):dive.free()
	_check(completed==3,"Complete all three biome campaigns")
	for file in DirAccess.get_files_at(Game.storage.folder):
		DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	Game.storage.folder=old
	await Sound.shutdown()
	print("ENDLESS CAMPAIGN"," · ",completed," fresh pilots | ",checks," checks | ",screenshots," images | ",failed," failed")
	get_tree().quit(int(failed>0))


func _photo(label:String)->void:
	if pictures.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	var file:=pictures.path_join("%d-%s.jpg"%[starting_seed,label])
	_check(image.save_jpg(file,.91)==OK,"Write "+file)
	screenshots+=1


func _enter(_requested:int)->bool:
	# Alternate landing sites for clean shafts. Every move goes through
	# the camp. Destroyed starter deposits do not respawn on reload.
	return await super._enter(WELLS[(Game.s.day-1)%WELLS.size()])


func _run_service(label:String)->bool:
	var credits:int=Game.s.credits
	var yeast:=Game.count("yeast")
	var restricted:bool=not Game.s.protected_sky
	var treasure:bool=Game.s.debrief.haul.get("relic",0)>0 or Game.s.debrief.haul.get("chip",0)>0
	if not _check(Game.start_dinner(),"Open restaurant"):return false
	var dinner:=Dinner.new()
	add_child(dinner)
	dinner.set_process(false)
	_press(dinner,KEY_SPACE)
	for i in 400:
		if dinner.stage=="report":break
		if i==34 and label!="":await _photo(label)
		_press(dinner,KEY_SPACE)
		dinner._process(CLOCK)
	var bill:Dictionary=dinner.shift.d.report
	if not _check(dinner.stage=="report" and bill.served>0 and bill.served+bill.lost==bill.total,"Complete service"):
		dinner.free()
		return false
	dinner._process(.24)
	_press(dinner,KEY_ENTER)
	dinner.free()
	if not _check(Game.s.phase=="base" and Game.s.credits==credits+int(bill.earned),"Settle shift once"):return false
	if not _check(_retained(),"Kit modifiers survive a day boundary"):return false
	var expected:=0
	if mode=="light":
		expected=Game.Forage.PICKER*mini(3,bill.get("local_meals",0))
	elif mode=="heavy" and treasure and bill.served>=3:
		expected=Game.Forage.CASE
	if not _check(bill.get("kit_bonus",0)==expected,"Loadout bonus matches today's recovered inventory"):return false
	shift_rewards+=expected
	if not _check(Game.count("yeast")==yeast+int(bill.yeast),"New local dishes supply fuel"):return false
	if restricted and not _check(bill.total==3 and bill.aliens==0,"Bad weather limits visitors"):return false
	if not restricted and not _check(bill.total>=6,"Shield restores dinner capacity"):return false
	print("  Service ",Game.s.planet," D",Game.s.day-1," guest ",bill.served," local ",bill.get("local_meals",0)," cash ",Game.s.credits," yeast ",bill.yeast," restricted ",restricted)
	return true


func _station(home:bool)->bool:
	var installed:=false
	var served_with_shield:=false
	var visits:=0
	for i in 9:
		if not await _sortie(0):return false
		visits+=1
		var chapter:=""
		if i==0:chapter="first" if home else "destination"
		elif installed and not served_with_shield and home:chapter="shielded"
		if not await _run_service(chapter):return false
		if Game.s.protected_sky:
			served_with_shield=true
		else:
			var cost:int=Game.Records.db().skies[Game.s.climate].cost
			if Game.s.credits>=cost:
				var cash:int=Game.s.credits
				if not _check(Game.install_guard() and Game.s.credits==cash-cost and Game.s.protected_sky,"Pay exact local shield cost"):return false
				installed=true
				print("  Shield ",Game.s.climate," paid ",cost)
				if not _save():return false
		if not served_with_shield:continue
		if home and Game.s.shop.seats==0:
			var cost:=Game.upgrade_cost("seats")
			if _price(cost)>Game.s.credits:continue
			if not _buy(cost) or not _check(Game.upgrade("seats"),"Install seats before selling"):return false
		while Game.s.fuel<Game.minimum_fuel() and Game.count("yeast")>0:
			var old:int=Game.s.fuel
			if not _check(Game.make_fuel("yeast") and Game.s.fuel>old,"Refine local fuel"):return false
			earned_fuel+=Game.s.fuel-old
		if Game.can_leave():break
	if home and not _check(installed and visits>=2,"Buy home protection with earned credits"):return false
	return _check(Game.can_leave() and served_with_shield,"Full-capacity restaurant and launch-ready fuel")


func _flight_to(index:int,outbound:bool)->bool:
	if not _check(Game.launch(),"Paid departure"):return false
	_cinematic()
	if not _check(Game.s.phase=="space","Flight deck"):return false
	var chart:=Chart.new()
	chart.size=Vector2(1440,810)
	add_child(chart)
	chart.set_process(false)
	var tank:int=Game.s.fuel
	var charge:=Game.Nav.charge(Game.s,index)
	var target:int=Game.s.routes[index].seed_id
	_press(chart,KEY_1+index)
	if not _check(Game.s.flight.target==index and Game.s.fuel==tank-charge and charge>0,"Pay route once"):return false
	charge_count+=charge
	if not _check(not Game.land(index),"Cannot land before arrival"):return false
	for tick in 35:chart._process(DT)
	if not _save():return false
	var saved_fuel:int=Game.s.fuel
	for tick in 400:
		if not Game.Nav.busy(Game.s):break
		chart._process(DT)
	if not _check(Game.s.phase=="space" and Game.s.flight.at==index and Game.s.fuel==saved_fuel,"Resume paid route and await command"):return false
	if outbound:await _photo("orbit")
	var cash:int=Game.s.credits
	var sale:=Game.sale_value()
	_press(chart,KEY_L)
	chart.free()
	if not _check(Game.s.phase=="landing" and Game.s.seed_id==target,"Explicit landing"):return false
	if not _check(Game.s.credits==cash+sale and Game.s.shop.seats==0,"Old restaurant transferred"):return false
	_cinematic()
	if not _check(Game.s.phase=="base" and not Game.s.world.continent.story,"Endless destination"):return false
	if not _check(not Game.local_haul(),"No fresh food from a different location"):return false
	return _save()


func _attributes()->Dictionary:
	return {"weight":Game.attr("weight"),"volume":Game.attr("volume"),"oxygen":Game.attr("oxygen"),"drill":Game.attr("drill")}


func _equip()->bool:
	var standard:=_attributes()
	if not _check(Game.s.get("kit","")=="standard","Regular kit at launch"):return false
	var cash:int=Game.s.credits
	var camp:=Camp.new()
	camp.size=Vector2(1440,810)
	add_child(camp)
	_press(camp,KEY_C)
	if not _check(is_instance_valid(camp.overlay) and camp.overlay.page=="chef","Open equipment in camp"):
		camp.free()
		return false
	if mode!="standard":
		var key:=InputEventKey.new()
		key.keycode=KEY_RIGHT if mode=="light" else KEY_LEFT
		key.pressed=true
		camp.overlay.panel._unhandled_key_input(key)
	if not pictures.is_empty():
		for i in 16:await get_tree().process_frame
		await _photo("kit-"+mode)
	camp.free()
	if not _check(Game.s.credits==cash and Game.s.kit==mode,"Apply requested kit in camp"):return false
	equipped=_attributes()
	match mode:
		"light":
			return _check(equipped.weight<standard.weight and equipped.volume<standard.volume,"Light rig trades cargo space")
		"heavy":
			return _check(equipped.weight>standard.weight and equipped.drill>standard.drill and equipped.oxygen<standard.oxygen,"Heavy rig trades air for speed and weight")
	return _check(equipped==standard,"Baseline kit unchanged")


func _retained()->bool:
	return Game.s.get("kit","")==mode and _attributes()==equipped


func _journey(biome:int)->bool:
	starting_seed=SEEDS[biome]
	mode=LOADOUTS[biome]
	days_mined=0
	charge_count=0
	earned_fuel=0
	shift_rewards=0
	saves=0
	Game.new_game("endless",starting_seed,biome+1)
	if not _check(Game.s.biome==biome and Game.s.fuel==0 and Game.s.mode=="endless" and not Game.launch(),"Empty tank on correct biome"):return false
	if not await _equip():return false
	print("World ",biome," · ",starting_seed," · ",Game.s.planet," · size ",Dive.Caverns.dimensions(starting_seed,false)," · ",Game.s.get("kit","standard"))
	if not await _station(true):return false
	var day:int=Game.s.day
	var previous:Dictionary=Game.s.world.tunnels.duplicate(true)
	var memory:String=Game.s.world.seen
	var clues:int=Game.s.clues
	var sky:int=Game.s.climate
	if not _check(not previous.is_empty() and not memory.is_empty(),"Persistent tunnels and explored map"):return false
	if not await _flight_to(2,true):return false
	if not _check(_retained(),"Physical kit retained on new planet"):return false
	if not _check(Game.s.day==1 and Game.s.visited==2 and not Game.s.world.has("tunnels"),"First landing starts a clean planet"):return false
	if not await _station(false):return false
	if not await _flight_to(Game.Nav.ORIGIN,false):return false
	if not _check(Game.s.seed_id==starting_seed and Game.s.day==day+1 and Game.s.clues==clues,"Return to original local clock and intelligence"):return false
	if not _check(Game.s.world.tunnels==previous and Game.s.world.seen==memory,"Original dig sites and fog retained"):return false
	if not _check(Game.s.protected_sky and Game.s.climate==sky,"Retain purchased protection"):return false
	if not _check(Game.s.fuel==earned_fuel-charge_count,"Fuel conservation across both journeys"):return false
	if not _check(_retained(),"Original kit retained after return"):return false
	if not await _sortie(0) or not await _run_service("homecoming"):return false
	if not _check(Game.s.visited==3 and Game.s.stats.nights==Game.s.stats.dives,"One expedition per shift, with return visit"):return false
	if not _check((mode=="standard")== (shift_rewards==0),"Both special rigs earned actual bonuses"):return false
	print("RETURN ",Game.s.planet," visits ",Game.s.visited," nights ",Game.s.stats.nights," dives ",Game.s.stats.dives," fuel earned ",earned_fuel," spent ",charge_count," kit bonus ",shift_rewards," prior saves ",saves)
	return _save()
