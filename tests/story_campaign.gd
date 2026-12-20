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
## Boundaries 0..6: opener, hull, water, steam, core, then lift-off and
## the first shift on the next planet. --kitchen-route replaces two field
## challenges with commissioned meals. --relic-route crafts and uses a
## wedge while taking the clock, fossil, forge and mirror trail. Keep
## checkpoint folders separate for each route.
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
const Orders=preload("res://game/core/deep_chef.gd")
const DepthInputs=preload("res://tests/depth_events_inputs.gd")
const EVENTS:={12:"rescue",23:"tune",36:"fossil",51:"pollinate",68:"forge",86:"jet",107:"cargo",118:"lens"}
const FIELD_SIGNALS:=["event/rescue","event/fossil","event/jet","event/cargo"]
const KITCHEN_SIGNALS:=["event/rescue","dish/shell","event/jet","dish/ember"]
const RELIC_SIGNALS:=["event/tune","event/fossil","event/forge","event/lens"]
const Parts=preload("res://game/core/field_builds.gd")
var kitchen_route:=false
var relic_route:=false
var reserved:=false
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

func _signals()->Array:
	if kitchen_route:return KITCHEN_SIGNALS
	return RELIC_SIGNALS if relic_route else FIELD_SIGNALS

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
	_press(camp,KEY_P)
	if not _check(camp.modal_id=="journey","Open flight recorder"):return
	film.mark("journal")
	await film.hold(3.8)
	for section in [[1,"depths"],[2,"hunt"],[4,"commission"],[5,"rescue"]]:
		camp.overlay._open(section[0])
		film.mark("journal "+section[1])
		await film.hold(2.9)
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
	for id in ["discoveries","commissions","field_builds"]:
		if not _check(before.get(id,{})==Game.s.get(id,{}),"Preserve evidence "+id):return false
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

func _dinner(course:="")->bool:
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
		if course.is_empty():
			_press(room,KEY_1+Shift.DISHES.find(choice))
			if shift.d.special!=choice:_press(room,KEY_1+Shift.DISHES.find(shift.best_dish()))
		else:
			film.mark("course "+course)
			_press(room,KEY_K)
			_press(room,KEY_1+Orders.IDS.find(course))
			await film.hold(2.8)
			_press(room,KEY_ENTER)
			if not _check(shift.d.get("private_order",{}).get("id","")==course,"Book "+course+" through dinner UI"):
				room.free()
				return false
		var prep:=film.total(1.6 if _unique else .52)
		for i in prep:
			room._process(1.48/prep)
			await film.sample()
		_press(room,KEY_ENTER)
		film.mark("service")
	else:
		shift=Shift.new()
		if course.is_empty():
			if not shift.select(choice):shift.select(shift.best_dish())
		elif not _check(shift.reserve_course(course),"Reserve "+course):return false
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
	if not course.is_empty():
		if not _check(report.get("course","")==course and Game.s.get("discoveries",{}).has("dish/"+course),"Receive payment for "+course):return false
		print("Guest supper ",course," · ",report.dishes," · day ",Game.s.day-1)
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
		if id=="bit" and level+1 in [2,4,6]:
			var evidence:String=_signals()[(level-1)/2]
			if not _check(Game.s.get("discoveries",{}).has(evidence),"Confirmed discovery "+evidence):return false
			if not _check(not cost.has("carapace") and cost.get("chip",0)>0,"Discovered the alternate drill process"):return false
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

# Walk a real station from the surface. During a movie we observe the same
# fixed-step input stream, including missed beats, recoveries and recoil.
func _task(goal:int)->Dictionary:
	for item:Dictionary in preload("res://game/world/depth_events.gd").entries(Game.s):
		if item.id==EVENTS[goal]:return item
	return {}

func _field_event(d,item:Dictionary)->bool:
	var id:String=item.id
	var cell:=Vector2i(item.x,item.y)
	var p:Vector2=d.center_of(cell)
	var wedge:=relic_route and id=="forge"
	for i in 4200:
		if d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:d.use_supply("med")
		if d.oxygen<24 and Game.s.consumables.air>0:d.use_supply("air")
		if not d.cave.solid(item.x,item.y) and d.actor.distance_to(p)<15.0:break
		var shot:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for foe in d.fauna.mobs:
				if not foe.wake or foe.kind=="boss" or foe.elite:continue
				if foe.p.distance_to(d.actor)<36 and d.fauna._target_visible(foe,foe.p):
					shot=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if shot.is_zero_approx() else Vector2.ZERO,shot)
		if wedge and d.depth>=10 and d.drill_cell!=d.NONE and d.field_build.cells==3:
			_press(d,KEY_Z)
			if d.field_build.cells==2:
				film.mark("wedge strike")
				print("Wedge strike at ",d.actor)
				await film.hold(.55)
		if film.due(DT,1.65):await film.sample()
	if wedge and not _check(d.field_build.cells==2,"A real strike used one charge"):return false
	if not _check(d.actor.distance_to(p)<18 and d.hp>0,"Reach "+id+" at "+str(cell)+" from "+str(d.actor)):return false
	film.mark("commission "+id)
	_press(d,KEY_E)
	if not _check(d.depth_events.task.get("id","")==id,"Start "+id+" at "+str(d.actor)):return false
	await film.hold(.76)
	for i in 1200:
		if d.hp<=0 or d.depth_events.task.is_empty():break
		DepthInputs.step(d,item)
		if film.due(DT):await film.sample()
	print("Delivery ",id," · ",cell," to ",d.actor," · day ",Game.s.day)
	return _check(Game.s.world.get("expeditions",{}).get(id,0)==Game.s.day and d.hp>0,"Complete "+id+" at "+str(d.actor))

func _sortie(goal:int)->bool:
	if not film.error.is_empty():return false
	_unique=not _shown.has(goal) or Game.s.mode=="endless" or Game.s.day<=3
	_shown[goal]=true
	var event:=_task(goal) if goal in EVENTS else {}
	if goal in EVENTS and not _check(not event.is_empty(),"Find station "+EVENTS[goal]):return false
	var foraging:=goal==0
	var shaft:int=0
	if foraging:
		shaft=WELLS[days_mined%WELLS.size()] if Game.s.mode=="story" else 0
		days_mined+=1
	else:
		shaft=event.shaft if not event.is_empty() else OBJECTIVES[goal]
		var price:int=Game.Catalog.SUPPLIES.med[1]
		while Game.s.consumables.med<3 and Game.s.credits>=price:
			if not _check(Game.buy_supply("med"),"Buy medkit"):return false
			spent+=price
	if foraging and Game.s.consumables.bomb==0 and Game.s.credits>=60:
		if not _check(Game.buy_supply("bomb"),"Buy a charge for the next seam"):return false
		spent+=Game.Catalog.SUPPLIES.bomb[1]
	var before:=Game.count("carapace")
	if not await _enter(shaft):return false
	film.mark("dive "+str(goal))
	var d=dive
	if not event.is_empty() and not await _field_event(d,event):return false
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
		if not event.is_empty():break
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
	if film.enabled:
		await film.hold(.35 if _unique else .12)
		if goal==48:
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
	if not event.is_empty() and not _check(Game.s.get("discoveries",{}).has("event/"+event.id),"Bank "+event.id):return false
	if Game.s.day<=3 or not foraging or Game.s.mode=="endless":
		if not _save():return false
	return true

func _hunt(goal:int)->bool:
	var course:=""
	if kitchen_route and goal in [48,115]:course="shell" if goal==48 else "ember"
	return await _sortie(goal) and await _dinner(course)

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

func _commission_income()->int:
	return 0

func _jump()->bool:
	if not _check(cores==3 and Game.s.world.elites.size()==3 and Game.count("carapace")==0 and Game.s.repaired==3,"Three individual carapaces spent on repairs"):return false
	if not _check(Regions.count(Game.s)==0 and Game.s.world.district==0 and Game.s.world.atlas.hold.is_empty(),"No outside lamps or extra fields"):return false
	if not _check(Game.s.world.get("hearths",{}).is_empty() and not Regions.needs_route(Game.s),"Route opens without repeating stove challenges"):return false
	for evidence in _signals():
		if not _check(Game.s.get("discoveries",{}).has(evidence),"Investigate "+evidence):return false
	if not _check(Game.s.clues==3 and Game.s.stats.aliens>0,"Three clues and guests from orbit"):return false
	if not _check(Game.s.stats.dives==Game.s.stats.nights and Game.s.stats.dives>=11,"Each dinner has an expedition"):return false
	var grants:=0
	for job in Game.Records.db().jobs:
		if job.type=="访古" and Game.s.book.seen.has(job.id):grants+=int(job.credit)
	grants+=_commission_income()
	print("Commissions ",grants," plain supply dives ",days_mined," objective dives ",Game.s.stats.dives-days_mined," · ",Game.s.get("discoveries",{}))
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
	return true

func _rescue()->bool:
	if not relic_route and not await _hunt(12):return false
	for id in ["hangar","stove","seats","rope","armor","oxygen","pack","bit"]:
		if not await _upgrade(id,1 if id in ["hangar","stove","seats","bit"] else 2):return false
	if relic_route and not await _hunt(23):return false
	if not await _hunt(26) or not await _fix():return false
	return true

func _water()->bool:
	if not await _upgrade("stove",2) or not await _upgrade("seats",2):return false
	if not await _upgrade("bit",3):return false
	for id in ["rope","oxygen","armor","pack"]:
		if not await _upgrade(id,3):return false
	for id in ["drill","pulse","mask","rod","lamp","shell"]:
		if not await _upgrade(id,2):return false
	if not kitchen_route and not await _hunt(36):return false
	if not await _hunt(48):return false
	if not await _hunt(58) or not await _fix():return false
	return true

func _wedge()->bool:
	var bill:Dictionary=Parts.COSTS[Parts.IDS.find("wedge")]
	if not _check(Parts.unlocked(Game.s,"wedge"),"Fossil unlocks the wedge"):return false
	if not await _provision(bill):return false
	var camp=film.mount(Camp)
	_press(camp,KEY_Z)
	if not _check(camp.modal_id=="field_build","Reach relic bench"):
		camp.free()
		return false
	_press(camp.overlay,KEY_2)
	film.mark("wedge")
	await film.hold(2.6)
	_press(camp.overlay,KEY_ENTER)
	await film.hold(1.2)
	camp.free()
	if not _check(Parts.selected(Game.s,"primary")=="wedge","Build with earned material"):return false
	spent+=bill.credits
	return _save()

func _steam()->bool:
	if not await _upgrade("bit",4) or not await _upgrade("drill",3):return false
	if not await _hunt(72) or not await _upgrade("bit",5):return false
	if not _check(Game.count("antitoxin")==0,"Amber consumed in drill"):return false
	for id in ["pulse","mask","rod","lamp","shell"]:
		if not await _upgrade(id,3):return false
	if relic_route:
		if not await _wedge():return false
		return await _hunt(68)
	return await _hunt(86)

func _fire()->bool:
	if not await _hunt(92) or not await _upgrade("bit",7):return false
	for id in ["rope","oxygen","armor","drill","pack"]:
		if not await _upgrade(id,4):return false
	if not kitchen_route and not await _hunt(118 if relic_route else 107):return false
	if not await _hunt(115):return false
	if not await _hunt(144) or not await _fix():return false
	if not _check(Regions.home_clear(Game.s) and not Regions.needs_route(Game.s),"Ready after four independent clues and the guardian"):return false
	if not await _upgrade("bit",8):return false
	if not await _reserve() or not await _research():return false
	return _save()

func _campaign()->bool:
	if sections.first and not _check(sections.resume(self),"Load the recorded morning"):return false
	for stage in range(sections.first,sections.last):
		match stage:
			0:
				if not await _landing():return false
				if film.preview:return true
			1:
				if not await _rescue():return false
			2:
				if not await _water():return false
			3:
				if not await _steam():return false
			4:
				if not await _fire():return false
			5:
				if not await _jump():return false
		if not _save():return false
		if not _check(sections.boundary(self,stage+1),"Same slot at stage "+str(stage+1)):return false
	return true

func _ready()->void:
	kitchen_route="--kitchen-route" in OS.get_cmdline_user_args()
	relic_route="--relic-route" in OS.get_cmdline_user_args()
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var original:=Game.storage.folder
	var previous:=Game.storage.previous
	Game.storage.previous=""
	Game.storage.folder="user://story-campaign-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var passed:=_check(not (relic_route and kitchen_route),"Choose one alternate route") and film.open(self) and sections.configure(film.recording)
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
