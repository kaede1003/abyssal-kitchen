extends Node
## Full continental campaign from a stock robot and ship. The pilot knows
## the terrain. It buys shortages at listed prices. No state is injected.
## This intentionally takes longer than isolated mechanics tests. Timings
## count simulated dive and service seconds, excluding menus and travel.
## Run: godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/story_campaign.tscn

const Comic = preload("res://game/screen/comic.gd")
const Camp = preload("res://game/screen/camp.gd")
const Dive = preload("res://game/world/expedition.gd")
const Shift = preload("res://game/food/shift.gd")
const Kit = preload("res://game/core/outfit.gd")
const Pilot = preload("res://tests/hunt_inputs.gd")
const DT := 1.0/60
const WELLS := [0,10,-10,20,60,-40,100,-100,120,-120,-80]
const OBJECTIVES := {26:-20,48:-40,58:40,72:80,92:-60,115:-80,144:-20}
const BEDS := {48:0,72:1,115:2}
const MAX_DAYS := 85
var days_mined := 0
var shift_time := 0.0
var depth_time := 0.0
var checks := 0
var failed := 0
var cores := 0
var spent := 0
var sales := 0
var dishes := {}
var bought := {}
var harvested := {}
var saves := 0
var initial:=0
var local_meals:=0
var deep_brew:=0
var local_days:=0
var dive

func _check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:
		failed+=1
		push_error("Campaign day %s %s: %s"%[Game.s.day,Game.s.phase,label])
	return ok

func _press(node,key:Key)->void:
	var event:=InputEventKey.new()
	event.pressed=true
	event.keycode=key
	node._unhandled_input(event)

func _cinematic()->void:
	var comic:=Comic.new()
	comic.size=Vector2(1440,810)
	add_child(comic)
	_press(comic,KEY_ENTER)
	if Game.s.phase=="landing":_press(comic,KEY_ENTER)
	comic.free()

func _save()->bool:
	var before:=Game.s.duplicate(true)
	if not _check(Game.storage.write(Game.slot,Game.s,saves==0) and Game.read_slot(Game.slot) and not Game.storage.recovered,"Disk round-trip"):return false
	saves+=1
	for id in ["phase","mode","day","seed_id","visited","credits","stock","gear","protection","shop","repaired","clues","fuel","boss_dead","stats"]:
		if not _check(Game.s[id]==before[id],"Preserve "+id):return false
	if not _check(Game.s.world.get("continent")==before.world.get("continent"),"Map identity survives save"):return false
	if not _check(Game.s.world.get("landing_catch",{})==before.world.get("landing_catch",{}),"Fresh food provenance survives save"):return false
	return _check(Game.s.world.get("elites")==before.world.get("elites"),"Preserve claimed guardian rewards")

func _price(cost:Dictionary)->int:
	var total:=int(cost.get("credits",0))
	for item in cost:
		if item=="credits":continue
		var missing:=maxi(0,int(cost[item])-Game.count(item))
		if missing==0:continue
		var price:int=Game.Catalog.ITEMS[item][4]
		if price<=0:return -1
		total+=price*missing
	return total

func _buy(cost:Dictionary)->bool:
	for item in cost:
		if item=="credits":continue
		var missing:=maxi(0,int(cost[item])-Game.count(item))
		if missing==0:continue
		if not _check(Game.trade(item,true,missing),"Purchase "+item):return false
		bought[item]=int(bought.get(item,0))+missing
		spent+=missing*int(Game.Catalog.ITEMS[item][4])
	return true

# Local catches first. Rotate the special, and budget for a full service
# before buying extra portions. Never buy what the ship already holds.
func _menu()->String:
	var seats:int=6+Game.s.shop.hangar+2*Game.s.shop.seats
	var dishes_open:=["grill","soup"]
	if Game.s.shop.stove>0:dishes_open=["skewer","rice","grill"]
	if Game.s.shop.stove>1:dishes_open=["feast","feast","rice","feast","skewer"]
	var special:String=dishes_open[(Game.s.day-1)%dishes_open.size()]
	if Game.count("pearls")>0 and Game.s.shop.stove>=1:special="rice"
	if Game.count("cinder")>0 and Game.s.shop.stove>=2:special="feast"
	var daily:Dictionary=Game.s.debrief.get("haul",{})
	if Game.s.clues<3:
		if daily.get("meat",0)>0:special="grill"
		elif daily.get("cap",0)>0:special="soup"
	var recipes:=Game.recipes()
	for amount in range(seats-2,0,-1):
		var ingredients:Dictionary={}
		for item in recipes[special].cost:ingredients[item]=amount*recipes[special].cost[item]
		var price:=_price(ingredients)
		if price<0 or price>Game.s.credits:continue
		if not _buy(ingredients):return ""
		var affordable:=int(Game.s.credits)/int(Game.Catalog.ITEMS.cap[4])
		if not _buy({"cap":mini(seats-amount,affordable)}):return ""
		return special
	return "soup"

func _dinner()->bool:
	if not _check(Game.s.phase=="base" and Game.s.evening,"Dinner follows a real dive"):return false
	var choice:=_menu()
	if failed>0:return false
	var old_cash:int=Game.s.credits
	var clues:int=Game.s.clues
	var yeast:=Game.count("yeast")
	var local:int=Game.local_food_count()
	if not _check(Game.start_dinner(),"Begin dinner"):return false
	var shift:=Shift.new()
	if not shift.select(choice):shift.select(shift.best_dish())
	shift.begin()
	for j in 900:
		shift.choose()
		shift.advance(.2)
		if shift.d.stage=="report":break
	if not _check(shift.d.stage=="report","Complete dinner service"):return false
	shift_time+=shift.d.clock
	var report:Dictionary=shift.d.report
	if not _check(report.served>0 and Game.s.credits==old_cash+report.earned,"Restaurant income reconciles"):return false
	if not _check(Game.count("yeast")==yeast+report.yeast,"Fuel precursor from actual sales"):return false
	if clues==2 and Game.s.clues==3 and not _check(report.aliens>0,"Third clue from space guest"):return false
	var fresh:=int(report.get("local_meals",0))
	var deep:=int(report.get("deep_brew",0))
	if Game.s.clues>clues and clues>=1 and not _check(fresh>0,"Clue needs a local dish delivered"):return false
	if not _check(report.yeast==mini(int(report.served)/3,fresh)+deep,"Yeast from served regional menu"):return false
	if report.market and not _check(Game.local_haul(),"Trading unlocked by today's haul"):return false
	local_meals+=fresh
	deep_brew+=deep
	if local>0:local_days+=1
	for id in report.dishes:dishes[id]=int(dishes.get(id,0))+int(report.dishes[id])
	sales+=report.earned
	print("D",Game.s.day," · ",Game.s.planet," · ",Game.s.site_x," · ",report.dishes," local ",local," served ",report.served," earned ",report.earned," cash ",Game.s.credits," clues ",Game.s.clues," yeast ",report.yeast)
	Game.finish_dinner(report)
	return _check(Game.s.phase=="base" and not Game.s.evening,"Next morning")

func _provision(cost:Dictionary)->bool:
	if not _check(not cost.is_empty() and _price(cost)>=0,"Required material from field: "+str(cost)):return false
	# Keep enough cash to buy the missing sides for the next menu. A
	# dinner of only emergency bread cannot support the late-game bills.
	var float_cash:int=[46,180,515][Game.s.shop.stove]
	while Game.s.credits<_price(cost)+float_cash:
		if not _check(Game.s.day<=MAX_DAYS,"Campaign budget"):return false
		if not _sortie(0) or not _dinner():return false
	return _buy(cost)

func _upgrade(id:String,rank:int)->bool:
	var kit:=id in Kit.IDS
	for attempt in rank:
		var level:int=Kit.level(Game.s,id) if kit else Game.s.gear.get(id,Game.s.shop.get(id))
		if level>=rank:return true
		var cost:Dictionary=Kit.cost(Game.s,id) if kit else Game.upgrade_cost(id)
		if not _provision(cost):return false
		var before:=Game.count("carapace")
		if not _check(Kit.purchase(id) if kit else Game.upgrade(id),"Upgrade "+id):return false
		if not _check(before-Game.count("carapace")==int(cost.get("carapace",0)),"Investment in "+id):return false
		spent+=int(cost.get("credits",0))
	return true

func _fix()->bool:
	var stage:int=Game.s.repaired
	var cost:Dictionary=Game.repair_job(stage)[2]
	if not _provision(cost):return false
	var before:=Game.count("carapace")
	if not _check(Game.repair() and Game.s.repaired==stage+1 and Game.count("carapace")==before-1,"Install repair and pay core"):return false
	spent+=int(cost.get("credits",0))
	print("Repair ",stage+1," on day ",Game.s.day," cost ",cost)
	return true

func _enter(shaft:int)->bool:
	var camp:=Camp.new()
	camp.size=Vector2(1440,810)
	add_child(camp)
	for step in camp.stops().size():
		if Game.s.site_x==shaft:break
		_press(camp,KEY_D if shaft>Game.s.site_x else KEY_A)
		camp.view._process(3.1)
	_press(camp,KEY_ENTER)
	camp.free()
	if not _check(Game.s.site_x==shaft and Game.s.phase=="dive","Drive to "+str(shaft)+" and dive"):return false
	dive=Dive.new()
	dive.size=Vector2(1440,810)
	add_child(dive)
	dive.set_physics_process(false)
	if Game.s.weapon!="pulse":_press(dive,KEY_Q)
	return _check(Game.s.weapon=="pulse","Equip pulse gun")

# Share the combat inputs from the continental encounter pilot, keeping
# this test independent of that fixture's inventory and unlock helpers.
func _elite_step(d,unit:Dictionary)->void:
	var at:Vector2=unit.p-Vector2(0,4)
	var delta:Vector2=at-d.actor
	var visible:bool=d.fauna._target_visible(unit,at)
	var dir:=int(signf(delta.x)) if absf(delta.x)>(74 if visible else 8) else 0
	var need_rise:bool=(unit.state=="charge" and unit.pattern=="breaker") or d.exposure=="lava"
	var pull:bool=need_rise and d.actor.y>unit.p.y-51
	var fire:Vector2=delta.normalized() if visible else Vector2.ZERO
	var dig:=delta.normalized() if not visible else Vector2.ZERO
	if not visible and d.grounded and delta.y< -12 and d.find_tile(dig)==d.NONE:
		var jump:=InputEventKey.new()
		jump.keycode=KEY_SPACE
		jump.pressed=true
		d._unhandled_input(jump)
	d.advance(DT,dir,not need_rise and delta.y>22,pull,dig,fire)

func _shaft_step(d)->void:
	var attack:=Vector2.ZERO
	if d.fauna.combat and d.exposure!="lava":
		for foe in d.fauna.mobs:
			if foe.kind=="boss" or foe.elite or not foe.wake:continue
			if foe.p.distance_to(d.actor)<=107 and d.fauna._target_visible(foe,foe.p):
				attack=(foe.p-d.actor).normalized()
				break
	var drill:=Vector2.DOWN if attack.is_zero_approx() else Vector2.ZERO
	d.advance(DT,0,true,false,drill,attack)

func _sortie(goal:int)->bool:
	var foraging:=goal==0
	var shaft:int=0
	if foraging:
		shaft=WELLS[days_mined%WELLS.size()] if Game.s.mode=="story" else 0
		days_mined+=1
	else:
		shaft=OBJECTIVES[goal]
		var price:int=Game.Catalog.SUPPLIES.med[1]
		while Game.s.consumables.med<3 and Game.s.credits>=price:
			if not _check(Game.buy_supply("med"),"Buy medkit"):return false
			spent+=price
	if foraging and Game.s.consumables.bomb==0 and Game.s.credits>=60:
		if not _check(Game.buy_supply("bomb"),"Buy a charge for the next seam"):return false
		spent+=Game.Catalog.SUPPLIES.bomb[1]
	var before:=Game.count("carapace")
	if not _enter(shaft):return false
	var d=dive
	var unit:Dictionary={}
	if goal in Game.PARTS:
		for m in d.fauna.mobs:
			if m.elite==goal:unit=m
		if not _check(not unit.is_empty(),"Find regional hunt at "+str(goal)):return false
	var boss:=goal==144
	var sorted:=false
	var depth_limit:=mini(Kit.depth_limit(Game.s)-1,16+9*mini(3,(days_mined-1)/WELLS.size()))
	var blasted:=false
	var stuck:=0
	var best:=0
	for i in 5400:
		if d.hp<=0 or not d.card.is_empty() or Game.s.boss_dead:break
		if foraging:
			if i%16==0 and d.life:d.life.use(d,d.NONE)
			if d.depth>=depth_limit-3 and not blasted and Game.s.consumables.bomb>0:
				_press(d,KEY_3)
				blasted=true
			if d.depth>=depth_limit or d.hp<=d.hp_max*.45 or i>=660 or stuck>132:break
			if d.depth>best:
				stuck=0
				best=d.depth
			else:stuck+=1
		elif Game.s.world.elites.get(str(goal),0)==Game.s.day:break
		if d.hp<d.hp_max*.48 and Game.s.consumables.med>0:d.use_supply("med")
		if d.oxygen<24 and Game.s.consumables.air>0:d.use_supply("air")
		if not foraging and not sorted and d.depth>=goal-15:
			d.show_card("pack")
			if not _check(d.card=="pack","Open pack before making room"):return false
			for id in Game.s.bag.keys():
				for n in Game.count(id,true):
					if Game.volume()<=18 and Game.weight()<=25:break
					d.drop_one(id,false)
			d.handle_back()
			sorted=true
		if goal in BEDS:
			var bed:Vector2i=d.harvest.beds[BEDS[goal]]
			var item:String=d.harvest.IDS[BEDS[goal]]
			var offset:Vector2=d.center_of(bed)-d.actor
			if offset.length()<=35 and d.harvest.use(d,bed) and Game.count(item,true)>0:break
			if d.actor.y<d.TILE*(goal-2.5):d.advance(DT,0,true,false,Vector2.DOWN)
			else:
				var dx:=signi(roundi(offset.x)) if absf(offset.x)>12 else 0
				d.advance(DT,dx,false,offset.y < -20,Vector2(dx,0))
			continue
		if d.fauna.boss_active:
			Pilot.run(d,DT)
		elif not foraging and not boss and d.depth>=goal-3:
			_elite_step(d,unit)
		else:
			_shaft_step(d)

	depth_time+=d.elapsed
	if not _check(d.hp>0 and d.card.is_empty(),"Survive "+str(goal)+" at "+str(d.actor)+" "+d.death_cause):return false
	var earned:bool=goal in [26,58,92]
	if earned:
		if not _check(Game.s.world.elites.get(str(goal),0)==Game.s.day and Game.count("carapace")==before+1,"Kill and collect "+str(goal)):return false
		cores+=1
	elif boss:
		if not _check(Game.s.boss_dead and Game.count("core",true)>0,"Collect the gate guardian's flame"):return false
	elif goal in BEDS:
		if not _check(Game.count(d.harvest.IDS[BEDS[goal]],true)>0,"Collect item at "+str(goal)+" from "+str(d.actor)):return false
		if goal==72 and not _check(Kit.level(Game.s,"mask")>0,"Filter in use"):return false
	else:
		if not _check(d.deepest>3,"A real outing"):return false
	var haul:Dictionary=Game.s.bag.duplicate()
	for id in haul:harvested[id]=int(harvested.get(id,0))+haul[id]
	print("Dive ",Game.s.day," · goal ",goal," · depth ",d.deepest," · HP ",roundi(d.hp)," t ",snappedf(d.elapsed,.1)," · ",haul)
	_press(d,KEY_R)
	_press(d,KEY_ENTER)
	for i in 90:
		d._physics_process(DT)
		if Game.s.phase=="base":break
	d.free()
	if not _check(Game.s.phase=="base" and Game.s.evening and Game.s.debrief.haul==haul,"Bank this trip"):return false
	if Game.s.day<=3 or not foraging or Game.s.mode=="endless":
		if not _save():return false
	return true

func _hunt(goal:int)->bool:
	return _sortie(goal) and _dinner()

func _jump()->bool:
	if not _check(cores==6 and Game.count("carapace")==0 and Game.s.repaired==3,"Six carapaces, three repairs and three bit upgrades"):return false
	if not _check(Game.s.clues==3 and Game.s.stats.aliens>0,"Three clues and guests from orbit"):return false
	if not _check(Game.s.stats.dives==Game.s.stats.nights and Game.s.stats.dives>=11,"Each dinner has an expedition"):return false
	if not _check(Game.s.credits==initial+sales-spent and sales==Game.s.stats.earned,"No outside capital"):return false
	if not _check(dishes.size()>=5 and dishes.get("bread",0)*2<Game.s.stats.served,"A varied menu without relying on emergency bread"):return false
	if not _check(deep_brew>=2,"Serve both specialties"):return false
	print("Local dishes ",local_meals," deep yeast ",deep_brew," supply days ",local_days)
	print("STORY days ",Game.s.day," dives ",Game.s.stats.dives," nights ",Game.s.stats.nights," earned ",sales," spent ",spent," meals ",dishes," mined ",harvested," purchases ",bought," dinner s ",snappedf(shift_time,.1)," dive s ",snappedf(depth_time,.1))
	for i in 3:
		if not _check(Game.make_fuel("yeast"),"Brew earned fuel"):return false
	if not _check(Game.launch() and Game.s.phase=="ending" and Game.s.story_complete,"Lift off"):return false
	_cinematic()
	if not _check(Game.s.phase=="credits","Story ending"):return false
	Game.finish_credits()
	if not _check(Game.s.mode=="endless" and Game.s.phase=="space","Transfer to endless"):return false
	if not _save():return false
	var prior:int=Game.s.seed_id
	if not _check(Game.fly_to(4),"Start orbit transfer"):return false
	for step in 600:
		if Game.advance_flight(DT):break
	if not _check(Game.land(4) and Game.s.phase=="landing" and Game.s.seed_id!=prior,"Land on a new planet"):return false
	_cinematic()
	if not _check(Game.s.mode=="endless" and Game.s.visited==2 and Game.s.phase=="base" and not Game.s.world.continent.story,"Second map ready"):return false
	if not _check(Game.s.shop.hangar==0 and Game.s.shop.stove==0 and Game.s.gear.rope==4,"Local shop sold, crew equipment retained"):return false
	if not _save() or not _hunt(0) or not _save():return false
	print("ENDLESS ",Game.s.planet," day ",Game.s.day," served ",Game.s.report.served," saves ",saves)
	return _check(Game.s.day==2 and Game.s.report.served>0 and Game.s.phase=="base","Continue morning on second world")

func _campaign()->bool:
	Game.new_game("story")
	initial=Game.s.credits
	if not _check(Game.s.phase=="intro" and Game.s.world.continent.story and Game.s.clues==0 and Game.s.repaired==0,"Start fresh"):return false
	_cinematic()
	if not _check(Game.s.phase=="base" and not Game.launch(),"Stranded"):return false
	if not _hunt(0) or not _hunt(0):return false
	for id in ["hangar","stove","seats","rope","armor","oxygen","pack","bit"]:
		if not _upgrade(id,1 if id in ["hangar","stove","seats","bit"] else 2):return false
	if not _hunt(26) or not _fix():return false
	if not _upgrade("stove",2) or not _upgrade("seats",2):return false
	if not _hunt(26) or not _upgrade("bit",3):return false
	for id in ["rope","oxygen","armor","pack"]:
		if not _upgrade(id,3):return false
	for id in ["drill","pulse","mask","rod","lamp","shell"]:
		if not _upgrade(id,2):return false
	if not _hunt(48):return false
	if not _hunt(58) or not _fix():return false
	if not _hunt(26) or not _upgrade("bit",4) or not _upgrade("drill",3):return false
	if not _hunt(72) or not _upgrade("bit",5):return false
	if not _check(Game.count("antitoxin")==0,"Amber consumed in drill"):return false
	for id in ["pulse","mask","rod","lamp","shell"]:
		if not _upgrade(id,3):return false
	if not _hunt(92) or not _upgrade("bit",6):return false
	if not _hunt(26) or not _upgrade("bit",7):return false
	for id in ["rope","oxygen","armor","drill","pack"]:
		if not _upgrade(id,4):return false
	if not _hunt(115):return false
	if not _hunt(144) or not _fix():return false
	return _jump()

func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var original:=Game.storage.folder
	Game.storage.folder="user://story-campaign-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var passed:=_campaign()
	if not passed and not failed:_check(false,"Campaign did not finish")
	if is_instance_valid(dive):dive.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	Game.storage.folder=original
	await Sound.shutdown()
	print("STORY CAMPAIGN · %d checks | %d failed"%[checks,failed])
	get_tree().quit(int(failed>0))
