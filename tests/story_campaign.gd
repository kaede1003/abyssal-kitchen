extends Node
## Full continental campaign from a stock robot and ship. The pilot knows
## the terrain. It buys shortages at listed prices. No state is injected.
## This intentionally takes longer than isolated mechanics tests. Timings
## count simulated dive and service seconds, excluding menus and travel.
## Full verification:
## godot --headless --audio-driver Dummy --fixed-fps 60 res://tests/story_campaign.tscn
## To save the actual morning boundaries, append -- --estimate --checkpoints=/tmp/run
## To record the first chapter from the same run:
## godot --resolution 960x540 --audio-driver Dummy --disable-vsync --fixed-fps 24 \
##   res://tests/story_campaign.tscn -- --movie=/tmp/start.mp4 --tempo=2.15 --stride=2 \
##   --checkpoints=/tmp/run --from=0 --until=1
## 0..2 start at the homeworld, 3..17 are the relays, 18 launches and lands.
## The upper boundary is exclusive. Without a range, the whole run is recorded.
## For a short encoder smoke test only, omit the checkpoint and add --preview=10.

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
const MAX_DAYS := 140
const Regions=preload("res://game/core/districts.gd")
const Regular=preload("res://game/food/regulars.gd")
const Keys=preload("res://tests/district_site_inputs.gd")
const PLANS:=[
	[0,26,48,58],[0,26,48,72],[0,26,72,58],[0,48,58,72],
	[0,26,48,92],[0,26,48,115]]
var reserved:=false
var _district_start:=0
var _shaft:=0
var _origin_cores:=0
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
var sections:=preload("res://tests/story_mornings.gd").new()
var film:=preload("res://tests/story_recorder.gd").new()
var _unique:=false
var _first:=true
var _travelled:=false
var _shown:Dictionary={}

func _opener()->void:
	var title=film.mount(preload("res://game/screen/title.gd"))
	film.mark("title")
	await film.hold(.35 if film.preview else 1.6)
	_press(title,KEY_ENTER)
	film.mark("outfit")
	await film.hold(.36 if film.preview else 1.5)
	title.modal._confirm()
	film.mark("hangar")
	await film.hold(.36 if film.preview else 1.5)
	title.modal._accept()
	title.free()

func _cutscene()->void:
	if not film.enabled:
		_cinematic()
		return
	var phase:String=Game.s.phase
	film.mark(phase)
	var page=film.mount(Comic)
	for i in 600:
		if phase!=Game.s.phase or page.stage=="summary" or (film.preview and i>=15):break
		page._process(1./film.FPS)
		await film.sample(1,true)
	if page.stage=="summary":await film.hold(1.7)
	if phase==Game.s.phase:_press(page,KEY_ENTER)
	if Game.s.phase=="landing":_press(page,KEY_ENTER)
	page.free()

func _album(camp)->void:
	for key in [KEY_C,KEY_B,KEY_G,KEY_H]:
		_press(camp,key)
		film.mark("handbook "+OS.get_keycode_string(key))
		await film.hold(1.55)
		camp.handle_back()

func _drive(camp,shaft:int)->void:
	var distance:=absi(camp.stops().find(shaft)-camp.stops().find(Game.s.site_x))
	var first_move:=not _travelled and distance>0
	for step in distance:
		_press(camp,KEY_D if shaft>Game.s.site_x else KEY_A)
		if not film.enabled:
			camp.view._process(3.1)
			continue
		var n:=film.total(2.2 if first_move else (.9 if _unique else .42)) if distance==1 else maxi(1,roundi(film.total(1.35 if _unique else .6)/float(distance)))
		for i in n:
			camp.view._process(3.01/n)
			await film.sample()
		_travelled=true

# Show the actual workbench on both sides of a transaction. The economic
# commands are identical to the no-video route, including bulk purchases.
func _workbench(page:int,id:String="",kit:bool=false):
	if not film.enabled or film.done():return null
	var camp=film.mount(Camp)
	if kit:
		_press(camp,KEY_U)
		camp.overlay._select(id)
	else:
		camp.open_book(page,id)
	film.mark("workbench "+str(page)+" "+id)
	# Let the page slide in before holding its readable frame.
	for i in 5:await film.sample(1,true)
	await film.hold(.85 if page==3 else .43)
	return camp

func _receipt(camp)->void:
	if not is_instance_valid(camp):return
	camp.overlay._refresh()
	await film.hold(.76 if camp.modal_id=="workshop" and camp.overlay.page==3 else .32)
	camp.free()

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
	if not _check(Game.s.world.get("atlas",{})==before.world.get("atlas",{}),"District archive and signals survive save"):return false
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
	if film.enabled and not film.done():
		film.mark("haul")
		var arrival=film.mount(Camp)
		await film.hold(1.15 if _unique else .39)
		arrival.free()
	var choice:=_menu()
	if failed>0:return false
	var old_cash:int=Game.s.credits
	var clues:int=Game.s.clues
	var yeast:=Game.count("yeast")
	var local:int=Game.local_food_count()
	if not _check(Game.start_dinner(),"Begin dinner"):return false
	var room
	var shift:Shift
	if film.enabled:
		film.mark("menu "+choice)
		room=film.mount(preload("res://game/food/dinner.gd"))
		shift=room.shift
		_press(room,KEY_1+Shift.DISHES.find(choice))
		if shift.d.special!=choice:_press(room,KEY_1+Shift.DISHES.find(shift.best_dish()))
		var prep:=film.total(1.6 if _unique else .52)
		for i in prep:
			room._process(1.48/prep)
			await film.sample()
		_press(room,KEY_ENTER)
		film.mark("service")
	else:
		shift=Shift.new()
		if not shift.select(choice):shift.select(shift.best_dish())
		shift.begin()
	for j in 900:
		if film.enabled:
			_press(room,KEY_SPACE)
			room._process(.2)
			if j%maxi(1,roundi(film.tempo*(1 if _unique else 4)))==0:await film.sample()
		else:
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
	if film.enabled:
		room._process(.24)
		film.mark("bill")
		await film.hold(1.5 if _unique else .47)
		_press(room,KEY_ENTER)
		room.free()
	else:Game.finish_dinner(report)
	return _check(Game.s.phase=="base" and not Game.s.evening,"Next morning")

func _provision(cost:Dictionary)->bool:
	if not _check(not cost.is_empty() and _price(cost)>=0,"Required material from field: "+str(cost)):return false
	# Keep enough cash to buy the missing sides for the next menu. A
	# dinner of only emergency bread cannot support the late-game bills.
	var float_cash:int=[46,180,515][Game.s.shop.stove]
	while Game.s.credits<_price(cost)+float_cash:
		if not _check(Game.s.day<=MAX_DAYS,"Campaign budget"):return false
		if not await _sortie(0) or not await _dinner():return false
	return _buy(cost)

func _upgrade(id:String,rank:int)->bool:
	var kit:=id in Kit.IDS
	for attempt in rank:
		var level:int=Kit.level(Game.s,id) if kit else Game.s.gear.get(id,Game.s.shop.get(id))
		if level>=rank:return true
		var cost:Dictionary=Kit.cost(Game.s,id) if kit else Game.upgrade_cost(id)
		if not await _provision(cost):return false
		var before:=Game.count("carapace")
		var bench=await _workbench(1 if id in Game.Catalog.SHOP else 0,id,kit)
		if not _check(Kit.purchase(id) if kit else Game.upgrade(id),"Upgrade "+id):return false
		if not _check(before-Game.count("carapace")==int(cost.get("carapace",0)),"Investment in "+id):return false
		await _receipt(bench)
		spent+=int(cost.get("credits",0))
	return true

func _fix()->bool:
	var stage:int=Game.s.repaired
	var cost:Dictionary=Game.repair_job(stage)[2]
	if not await _provision(cost):return false
	var before:=Game.count("carapace")
	var bench=await _workbench(3)
	if not _check(Game.repair() and Game.s.repaired==stage+1 and Game.count("carapace")==before-1,"Install repair and pay core"):return false
	spent+=int(cost.get("credits",0))
	await _receipt(bench)
	print("Repair ",stage+1," on day ",Game.s.day," cost ",cost)
	return true

func _enter(shaft:int)->bool:
	var camp:=Camp.new()
	camp.size=Vector2(1440,810)
	add_child(camp)
	if film.enabled:
		camp.view.set_process(false)
		film.mark("camp "+str(shaft))
		if _first:
			await film.hold(1.2)
			_first=false
		if Game.s.day==3 and Game.s.mode=="story":
			await _album(camp)
	await _drive(camp,shaft)
	if film.enabled:await film.hold(.7 if _unique else .2)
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

# The six marked objectives are never spawned by the pilot. An actual
# route seed moves their approach shafts on every outlying field.
func _local_shaft(goal:int)->int:
	if goal==0:return _shaft
	if goal==1:return 20
	var chart:=Game.local_chart()
	var pos:Vector2i=chart.beds[BEDS[goal]] if goal in BEDS else chart.hunts[Regions.DEPTHS.find(goal)]
	return roundi(pos.x/20.)*20

func _solve(d)->bool:
	var hall:Dictionary={}
	for room in d.cave.sites.rooms:
		if room.id=="R002":hall=room
	if not _check(hall.get("mode")=="district" and hall.origin.x==23,"Find the east relay"):return false
	var entry:Vector2=d.center_of(hall.entry)
	film.mark("relay "+str(hall.station.type))
	for i in 420:
		if d.hp<=0:return false
		if d.actor.y>=entry.y-24:break
		d.advance(DT,0,true,false,Vector2.DOWN)
		if film.due(DT):await film.sample()
	# Cut through the renewable bank in front of the entrance urn.
	for tick in 240:
		if d.actor.x>entry.x-32:break
		d.advance(DT,1,false,false,Vector2.RIGHT)
		if film.due(DT):await film.sample()
	for tick in 460:
		if d.hp<=0:return false
		if Keys.step(d,hall,tick):break
		if film.due(DT):await film.sample()
	print("Relay ",hall.station.type," at ",d.actor," entrance ",entry," · ",hall.state)
	return _check(hall.state.open and hall.state.looted,"Follow the real switches and open the chest")

func _sortie(goal:int)->bool:
	if not film.error.is_empty():return false
	_unique=not _shown.has(goal) or Game.s.mode=="endless" or Game.s.day<=3
	_shown[goal]=true
	var far:=int(Game.s.world.get("district",0))>0
	var foraging:=goal==0
	var shaft:int=0
	if foraging:
		shaft=WELLS[days_mined%WELLS.size()] if Game.s.mode=="story" else 0
		days_mined+=1
	else:
		shaft=_local_shaft(goal) if far else OBJECTIVES[goal]
		var price:int=Game.Catalog.SUPPLIES.med[1]
		while Game.s.consumables.med<3 and Game.s.credits>=price:
			if not _check(Game.buy_supply("med"),"Buy medkit"):return false
			spent+=price
	if foraging and Game.s.consumables.bomb==0 and Game.s.credits>=60:
		if not _check(Game.buy_supply("bomb"),"Buy a charge for the next seam"):return false
		spent+=Game.Catalog.SUPPLIES.bomb[1]
	if far and foraging:shaft=_shaft
	var before:=Game.count("carapace")
	if not await _enter(shaft):return false
	film.mark("dive "+str(goal))
	var d=dive
	if goal==1:
		if not await _solve(d):return false
	var unit:Dictionary={}
	if goal in Game.PARTS:
		for m in d.fauna.mobs:
			if m.elite==goal:unit=m
		if not _check(not unit.is_empty(),"Find regional hunt at "+str(goal)):return false
	var boss:=goal==144
	var sorted:=false
	var depth_limit:=mini(Kit.depth_limit(Game.s)-1,16+9*mini(3,(days_mined-1)/WELLS.size()))
	if far:depth_limit=16
	var blasted:=false
	var stuck:=0
	var best:=0
	for i in (2700 if far else 5400):
		if goal==1:break
		if far and i%360==359:print("Aim ",goal," at ",d.actor," depth ",d.depth," hp ",d.hp," ",d.exposure)
		if film.enabled and film.due(DT,1. if d.fauna.boss_active else (1.35 if _unique else 3.6)):
			await film.sample(1,d.fauna.boss_active)
		if d.hp<=0 or not d.card.is_empty() or (boss and Game.s.boss_dead):break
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
			if _unique:await film.hold(.76)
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
				var sink:bool=far and offset.y>14
				var aim:=offset.normalized() if far else Vector2(dx,0)
				d.advance(DT,dx,sink,offset.y < -20,aim)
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
	if film.enabled:
		await film.hold(.35 if _unique else .12)
		if far and goal==48 and Game.s.world.district==1:
			_press(d,KEY_TAB)
			film.mark("underground map")
			await film.hold(3.4)
			_press(d,KEY_TAB)
	_press(d,KEY_R)
	if film.enabled:await film.hold(.45 if _unique else .12)
	_press(d,KEY_ENTER)
	for i in 90:
		d._physics_process(DT)
		if Game.s.phase=="base":break
		if film.due(DT,2.):await film.sample()
	d.free()
	if not _check(Game.s.phase=="base" and Game.s.evening and Game.s.debrief.haul==haul,"Bank this trip"):return false
	if not far and (Game.s.day<=3 or not foraging or Game.s.mode=="endless"):
		if not _save():return false
	return true

func _hunt(goal:int)->bool:
	return await _sortie(goal) and await _dinner()

func _reserve()->bool:
	var camp=film.mount(Camp)
	_press(camp,KEY_J)
	_press(camp.overlay,KEY_1+Regular.IDS.find("moss"))
	film.mark("reserve moss")
	await film.hold(.92)
	_press(camp.overlay,KEY_ENTER)
	await film.hold(.92)
	camp.free()
	reserved=Regular.pinned()=="moss"
	return _check(reserved,"Invite a regular through the guestbook")

func _research()->bool:
	var camp=film.mount(Camp)
	_press(camp,KEY_T)
	_press(camp.overlay,KEY_2)
	var lab=preload("res://game/core/research.gd")
	var price:Dictionary=lab.quote(Game.s,"oxygen")
	if not _buy(price):return false
	film.mark("research")
	await film.hold(1.25)
	_press(camp.overlay,KEY_ENTER)
	await film.hold(.8)
	camp.free()
	spent+=price.credits
	return _check(lab.active(Game.s,"oxygen"),"Install a researched life support unit")

func _draw_region(i:int)->bool:
	var camp=film.mount(Camp)
	camp.view.set_process(false)
	if film.enabled and i in [1,15]:
		_press(camp,KEY_M)
		film.mark("relay log")
		await film.hold(2.55)
		if i==15:
			_press(camp.overlay,KEY_RIGHT)
			await film.hold(2.55)
			_press(camp.overlay,KEY_RIGHT)
			await film.hold(2.55)
		camp.handle_back()
	_press(camp,KEY_E)
	var frames:=film.total(2.6 if i==1 else .58)
	for step in frames:
		camp.view._process(3.01/frames)
		await film.sample()
	camp.free()
	if not _check(Game.s.world.district==i and Game.s.site_x==0 and Game.s.seed_id==42 and Game.cave_seed()==Regions.seed_for(Game.s,i),"Arrive at the requested district on the same planet"):return false
	film.mark("district "+Regions.NAMES[i])
	print("REGION ",i," · ",Regions.NAMES[i]," · day ",Game.s.day," · seed ",Game.cave_seed()," · routes ",Game.local_chart())
	return true

func _districts()->bool:
	if not _check(Regions.home_clear(Game.s) and Regions.needs_route(Game.s) and not Game.can_leave(),"Home repaired, no early departure"):return false
	_origin_cores=cores
	if not _check(cores==6 and Game.count("carapace")==0,"Six cores spent on repairs and drill"):return false
	if not await _upgrade("bit",8):return false
	if not await _reserve():return false
	if not await _research():return false
	if not _save():return false
	_district_start=Game.s.day
	return true

func _beacon(i:int)->bool:
	if not await _draw_region(i):return false
	var planned:Array=PLANS[(i-1)%PLANS.size()]
	if i in [1,3]:
		# The introductory relay is shallower than 14 m. Visit four other shafts.
		planned=[1,0,26,48]
	_shaft=0
	for goal in planned:
		if not await _hunt(goal):return false
	var report:=Regions.survey(Game.s)
	# Two discoveries can share a winch. Complete the four soundings
	# at adjacent untouched shafts, using today's catch for dinner.
	for x in [10,-10,20,-20]:
		if report.tier>0:break
		if report.seats.has(str(x)):continue
		_shaft=x
		if not await _hunt(0):return false
		report=Regions.survey(Game.s)
	print("BEACON ",i," · ",report.proof," · ",report.seats," · ",report.food," · frames ",film.frames)
	if not _check(report.n>=3 and report.seats.size()>=4 and not report.food.is_empty() and Game.s.world.atlas.done.has(str(i)) and Regions.count(Game.s)==i,"Survey and light "+str(i)):return false
	if i<Regions.TARGET and not _check(Regions.needs_route(Game.s),"More signals needed"):return false
	return i<Regions.TARGET or _check(not Regions.needs_route(Game.s) and Regions.count(Game.s)==Regions.TARGET,"Activate the route")

func _jump()->bool:
	# A cave-in can defeat an extra elite while approaching a harvest bed.
	# This itinerary never hunts a given rank twice on an outlying field.
	# Reconcile inventory against actual victories and the shipyard receipts.
	var recovered:=0
	for region in range(1,Regions.TARGET+1):
		var field:Dictionary=Game.s.world
		if region!=Game.s.world.district:
			var saved:=Regions._unpack(Game.s.world.atlas.hold[str(region)],Game.storage)
			if not _check(saved.has("field"),"Read regional victory ledger"):return false
			field=saved.field
		recovered+=field.get("elites",{}).size()
	if not _check(_origin_cores==6 and recovered>=cores-_origin_cores and Game.count("carapace")==recovered and Game.s.repaired==3,"Six home carapaces spent, all regional drops accounted for"):return false
	if not _check(Game.s.clues==3 and Game.s.stats.aliens>0,"Three clues and guests from orbit"):return false
	if not _check(Game.s.stats.dives==Game.s.stats.nights and Game.s.stats.dives>=11,"Each dinner has an expedition"):return false
	var grants:=0
	for job in Game.Records.db().jobs:
		if job.type=="访古" and Game.s.book.seen.has(job.id):grants+=int(job.credit)
	print("Salvage ",recovered," planned ",cores-_origin_cores," ruin commissions ",grants)
	if not _check(Game.s.credits==initial+sales+grants-spent and sales==Game.s.stats.earned,"No outside capital"):return false
	if not _check(dishes.size()>=5 and dishes.get("bread",0)*2<Game.s.stats.served,"A varied menu without relying on emergency bread"):return false
	if not _check(deep_brew>=2,"Serve both specialties"):return false
	print("Local dishes ",local_meals," deep yeast ",deep_brew," supply days ",local_days)
	print("STORY days ",Game.s.day," dives ",Game.s.stats.dives," nights ",Game.s.stats.nights," earned ",sales," spent ",spent," meals ",dishes," mined ",harvested," purchases ",bought," dinner s ",snappedf(shift_time,.1)," dive s ",snappedf(depth_time,.1))
	var bench=await _workbench(3)
	for i in 3:
		if not _check(Game.make_fuel("yeast"),"Brew earned fuel"):return false
		if bench:
			bench.overlay._refresh()
			await film.hold(.65)
	if bench:
		bench.overlay._leave()
		for i in 6:await film.sample()
		await film.hold(1.5)
		bench.free()
	if not _check(Game.launch() and Game.s.phase=="ending" and Game.s.story_complete,"Lift off"):return false
	await _cutscene()
	if not _check(Game.s.phase=="credits","Story ending"):return false
	if film.enabled:
		film.mark("credits")
		var roll=film.mount(preload("res://game/screen/credits.gd"))
		for i in 100:
			roll._process(1./film.FPS)
			await film.sample()
		_press(roll,KEY_ENTER)
		roll.free()
	else:Game.finish_credits()
	if not _check(Game.s.mode=="endless" and Game.s.phase=="space","Transfer to endless"):return false
	if not _save():return false
	var prior:int=Game.s.seed_id
	if film.enabled:
		film.mark("orbit")
		var chart=film.mount(preload("res://game/screen/chart.gd"))
		_press(chart,KEY_LEFT)
		_press(chart,KEY_LEFT)
		for i in 32:
			chart._tick(1./film.FPS)
			await film.sample()
		_press(chart,KEY_5)
		if not _check(Game.s.flight.target==4,"Start orbit transfer"):return false
		for step in 160:
			chart._tick(1./film.FPS)
			await film.sample()
			if Game.s.flight.at==4:break
		await film.hold(1.55)
		_press(chart,KEY_L)
		chart.free()
	else:
		if not _check(Game.fly_to(4),"Start orbit transfer"):return false
		for step in 600:
			if Game.advance_flight(DT):break
		Game.land(4)
	if not _check(Game.s.phase=="landing" and Game.s.seed_id!=prior,"Land on a new planet"):return false
	await _cutscene()
	if not _check(Game.s.mode=="endless" and Game.s.visited==2 and Game.s.phase=="base" and not Game.s.world.continent.story,"Second map ready"):return false
	if not _check(Game.s.shop.hangar==0 and Game.s.shop.stove==0 and Game.s.gear.rope==4,"Local shop sold, crew equipment retained"):return false
	if not _save() or not await _hunt(0) or not _save():return false
	if film.enabled:
		film.mark("new morning")
		var camp=film.mount(Camp)
		for i in 49:await film.sample()
		camp.free()
	print("ENDLESS ",Game.s.planet," day ",Game.s.day," served ",Game.s.report.served," saves ",saves)
	return _check(Game.s.day==2 and Game.s.report.served>0 and Game.s.phase=="base","Continue morning on second world")

func _landing()->bool:
	if film.enabled:await _opener()
	else:Game.new_game("story")
	initial=Game.s.credits
	if not _check(Game.s.phase=="intro" and Game.s.world.continent.story and Game.s.clues==0 and Game.s.repaired==0,"Start fresh"):return false
	await _cutscene()
	if not _check(Game.s.phase=="base" and not Game.launch(),"Stranded"):return false
	if not await _hunt(0):return false
	if film.preview>0 and film.done():return true
	if not await _hunt(0):return false
	if film.preview>0:return _check(film.done(),"Preview must fit inside the opening days")
	for id in ["hangar","stove","seats","rope","armor","oxygen","pack","bit"]:
		if not await _upgrade(id,1 if id in ["hangar","stove","seats","bit"] else 2):return false
	if not await _hunt(26) or not await _fix():return false
	return true

func _water()->bool:
	if not await _upgrade("stove",2) or not await _upgrade("seats",2):return false
	if not await _hunt(26) or not await _upgrade("bit",3):return false
	for id in ["rope","oxygen","armor","pack"]:
		if not await _upgrade(id,3):return false
	for id in ["drill","pulse","mask","rod","lamp","shell"]:
		if not await _upgrade(id,2):return false
	if not await _hunt(48):return false
	if not await _hunt(58) or not await _fix():return false
	return true

func _fire()->bool:
	if not await _hunt(26) or not await _upgrade("bit",4) or not await _upgrade("drill",3):return false
	if not await _hunt(72) or not await _upgrade("bit",5):return false
	if not _check(Game.count("antitoxin")==0,"Amber consumed in drill"):return false
	for id in ["pulse","mask","rod","lamp","shell"]:
		if not await _upgrade(id,3):return false
	if not await _hunt(92) or not await _upgrade("bit",6):return false
	if not await _hunt(26) or not await _upgrade("bit",7):return false
	for id in ["rope","oxygen","armor","drill","pack"]:
		if not await _upgrade(id,4):return false
	if not await _hunt(115):return false
	if not await _hunt(144) or not await _fix():return false
	return await _districts()

func _campaign()->bool:
	if sections.first and not _check(sections.resume(self),"Load the recorded morning"):return false
	for stage in range(sections.first,sections.last):
		match stage:
			0:
				if not await _landing():return false
				if film.preview:return true
			1:
				if not await _water():return false
			2:
				if not await _fire():return false
			18:
				if not await _jump():return false
			_:
				if not await _beacon(stage-2):return false
		if not _save():return false
		if not _check(sections.boundary(self,stage+1),"Same slot at stage "+str(stage+1)):return false
	return true

func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var original:=Game.storage.folder
	var previous:=Game.storage.previous
	Game.storage.previous=""
	Game.storage.folder="user://story-campaign-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var passed:=film.open(self) and sections.configure(film.recording)
	if passed:passed=await _campaign()
	if not await film.close():_check(false,film.error)
	if not passed and not failed:_check(false,"Campaign did not finish")
	if is_instance_valid(dive):dive.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	Game.storage.folder=original
	Game.storage.previous=previous
	await Sound.shutdown()
	print(("STORY PREVIEW" if film.preview or sections.first or sections.last!=sections.END else "STORY CAMPAIGN")+" · %d checks | %d failed"%[checks,failed])
	get_tree().quit(int(failed>0))
