extends Node
## Full continental campaign from a stock robot and ship. The pilot knows
## the terrain. It buys staples and earns rare parts from expeditions
## and their one-time contracts. No state is injected.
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
## checkpoint folders separate for each route. Three life pods sit along
## the normal path. --all-hands continues to the fourth on the far coast.
## The relic route takes the field trials instead. --all-trials includes
## the fourth deep trial. Flags must match when resuming a checkpoint.
## --chapters exercises the M8 stations on the same eight-band chart.
## --chapters --convoy adds one continuous three-stop voyage after the rail.
## The kitchen route keeps its separate supper story instead.
## Add --crossroads to --chapters --convoy to exercise the M10 branches.
## Add --wilds to those three flags for M11. The individual departures
## are saved under CHECKPOINT_FOLDER/wilds for wild_watch.tscn.
## Add --reef for the M12 routes at boundary 7. The three reef
## departures are saved under CHECKPOINT_FOLDER/reef for reef_watch.tscn.
## --from=7 --from-reef-city uses the paid lower-shaft morning for the
## selected M12 route. Continue with the normal story boundaries 8..10.
## Compare the standard route at boundary 7 with and without --crossroads.
## The relic route starts its paid loadout change at boundary 6. Resume it
## there if switching from an older run, or keep its own boundary 7.
## --frontload with --chapters buys all early upgrades before exploration.
## --classic (the default) follows the field contracts and railway.
## Full M16 collector route: --chapters --convoy --crossroads --wilds
## --all-hands --reef --inlays --geology=42.
## For --chapters use morning boundaries 0..10: checkpoints 1–4 as
## above, 5 ray, 6 observatory, 7 rail, 8 guardian, 9 trench, 10 flight.
## The upper boundary is exclusive. Without a range, the whole run is recorded.
## For a short encoder smoke test only, omit the checkpoint and add --preview=10.

const Comic = preload("res://game/screen/comic.gd")
const Camp = preload("res://game/screen/camp.gd")
const Dive = preload("res://game/world/expedition.gd")
const Shift = preload("res://game/food/shift.gd")
const Kit = preload("res://game/core/outfit.gd")
const Pilot = preload("res://tests/hunt_inputs.gd")
const GateTiming=preload("res://tests/gate_timing.gd")
const Inlays=preload("res://game/core/inlays.gd")
const RuinPilot=preload("res://tests/ruin_pilot.gd")
const Strata=preload("res://game/core/crosscut.gd")
const FieldPilot=preload("res://tests/forage17/runner.gd")
const TunnelPilot=preload("res://tests/blind17/runner.gd")
const Sales=preload("res://game/world/bazaar.gd")
const SurfaceWorld=preload("res://game/world/surface_world.gd")
var prospect:Dictionary={}
var relic_halls:bool="--inlays" in OS.get_cmdline_user_args()
const DT := 1.0/60
const WELLS := [0,10,-10,20,60,-40,100,-100,120,-120,-80]
# The field and restaurant routes have already visited both 10 m shafts
# for the rescue and the orchard. Start with fresh ground when restocking.
const FRESH_WELLS := [0,20,-100,120,-120,100,-80,60,-40,10,-10]
const OBJECTIVES := {26:-20,48:-40,58:40,72:80,92:-60,115:-80}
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
const TrialInputs=preload("res://tests/abyss_trials_inputs.gd")
const Boats=preload("res://game/world/lifeboats.gd")
const Trials=preload("res://game/world/abyss_trials.gd")
const ChapterInputs:=[
	preload("res://tests/tide_chapter_inputs.gd"),
	preload("res://tests/canopy_chapter_inputs.gd"),
	preload("res://tests/forge_chapter_inputs.gd"),
	preload("res://tests/vault_chapter_inputs.gd"),
	preload("res://tests/trench_chapter_inputs.gd")]
const CHAPTER_DRIVERS:=[0,0,1,1,2,3,3,4]
const ReefInputs=preload("res://tests/reef_campaign.gd")
const WildInputs=preload("res://tests/wild_campaign.gd")
const ConvoyInputs=preload("res://tests/convoy_campaign.gd")
var chapters:=false
var convoy:=false
var crossroads:=false
var wilds:=false
var reef:=false
var reef_resume:=false
var _tasting:=-1
var all_hands:=false
var all_trials:=false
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

func _reef_plan()->Array:
	if kitchen_route:return [1,-1,0,1]
	return [1,1,1,1] if relic_route else [0,0,0,0]


func _wild_plan()->Dictionary:
	if not wilds:return {}
	if kitchen_route:return {0:1,1:1,2:1,3:1}
	if relic_route:return {0:0,1:1}
	return {0:0,1:0,2:0,3:0}


func _wild(index:int)->bool:
	return await WildInputs.visit(self,index,_wild_plan().get(index,-1))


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
	var x:=clampi(shaft,-int(SurfaceWorld.limit(Game.s)),int(SurfaceWorld.limit(Game.s)))
	if Game.s.site_x!=x or absf(float(SurfaceWorld.ensure(Game.s,Game.cave_seed()).player_x)-float(x))>0.5:
		var rover:=SurfaceWorld.ensure_rover(Game.s)
		camp.view.move_to(x)
		if rover.owned and rover.mounted and not rover.broken:
			rover.x=float(x)
		if not film.enabled:
			camp.view._process(.2)
		else:
			var n:=film.total(1.35 if _unique else .6)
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
	for id in ["discoveries","commissions","field_builds","crew","souvenirs","reef_arm"]:
		if not _check(before.get(id,{})==Game.s.get(id,{}),"Preserve evidence "+id):return false
	for id in ["phase","mode","day","seed_id","visited","credits","stock","gear","protection","shop","repaired","clues","fuel","boss_dead","stats"]:
		if not _check(Game.s[id]==before[id],"Preserve "+id):return false
	if not _check(Game.s.world.get("continent")==before.world.get("continent"),"Map identity survives save"):return false
	if not _check(Game.s.world.get("atlas",{})==before.world.get("atlas",{}),"District archive and signals survive save"):return false
	if not _check(Game.s.world.get("landing_catch",{})==before.world.get("landing_catch",{}),"Fresh food provenance survives save"):return false
	return _check(Game.s.world.get("elites")==before.world.get("elites"),"Preserve claimed guardian rewards")

func _surface_shop_for(item:String)->int:
	if item in Sales.SURFACE_GOODS[10]:return 0
	if item in Sales.SURFACE_GOODS[11]:return 1
	return -1

func _surface_quote(item:String)->Dictionary:
	var idx:=_surface_shop_for(item)
	if idx<0:return {}
	var surf:=SurfaceWorld.ensure(Game.s,Game.cave_seed())
	if idx>=surf.shops.size():return {}
	return Sales.quote(null,surf.shops[idx],item)

func _price(cost:Dictionary)->int:
	var total:=int(cost.get("credits",0))
	for item in cost:
		if item=="credits":continue
		var missing:=maxi(0,int(cost[item])-Game.count(item))
		if missing==0:continue
		var q:=_surface_quote(item)
		if q.is_empty() or int(q.get("left",0))<missing:return -1
		var price:=int(q.get("cost",0))
		if price<=0:return -1
		total+=price*missing
	return total

func _buy_available(cost:Dictionary)->void:
	var surf:=SurfaceWorld.ensure(Game.s,Game.cave_seed())
	for item in cost:
		if item=="credits":continue
		var missing:=maxi(0,int(cost[item])-Game.count(item))
		if missing<=0:continue
		var idx:=_surface_shop_for(item)
		if idx<0 or idx>=surf.shops.size():continue
		var st:Dictionary=surf.shops[idx]
		var q:=Sales.quote(null,st,item)
		var can:=mini(missing,int(q.get("left",0)))
		var unit_cost:=int(q.get("cost",0))
		if can<=0 or unit_cost<=0:continue
		can=mini(can,int(Game.s.credits)/unit_cost)
		if can<=0:continue
		_note("merchant",[idx,item,can])
		for _i in can:
			if Sales.buy(null,st,item):
				bought[item]=int(bought.get(item,0))+1
				spent+=unit_cost

func _buy(cost:Dictionary)->bool:
	var surf:=SurfaceWorld.ensure(Game.s,Game.cave_seed())
	for item in cost:
		if item=="credits":continue
		var missing:=maxi(0,int(cost[item])-Game.count(item))
		if missing==0:continue
		var idx:=_surface_shop_for(item)
		if not _check(idx>=0 and idx<surf.shops.size(),"Surface merchant sells "+item):return false
		var st:Dictionary=surf.shops[idx]
		var q:=Sales.quote(null,st,item)
		if not _check(int(q.get("left",0))>=missing,"Finite stock covers "+item):return false
		var unit_cost:=int(q.get("cost",0))
		_note("merchant",[idx,item,missing])
		for _i in missing:
			if not _check(Sales.buy(null,st,item),"Surface merchant purchase "+item):return false
			bought[item]=int(bought.get(item,0))+1
			spent+=unit_cost
	return true

# Local catches first. Supplement with finite surface merchant stock if affordable
# and let the automated restaurant pick the highest-value fresh dish.
func _menu()->String:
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
	var want:Dictionary={}
	for item in recipes[special].cost:
		var need:int=mini(2,int(recipes[special].cost[item])*2)
		if Game.count(item)<need:want[item]=need
	if not want.is_empty():
		_buy_available(want)
	if Game.count("cap")<3 and Game.s.credits>=45:
		_buy_available({"cap":3})
	if Game.count("meat")<2 and Game.s.credits>=80:
		_buy_available({"meat":2})
	return special

func _start_shift(shift:Shift)->void:
	shift.begin()


func _service_tick(shift:Shift,_index:int)->void:
	shift.choose()
	shift.advance(.2)


func _dinner(course:="")->bool:
	if not _check(Game.s.phase=="base" and Game.s.evening,"Dinner follows a real dive"):return false
	if film.enabled and not film.done():
		film.mark("haul")
		var arrival=film.mount(Camp)
		await film.hold(1.15 if _unique else .39)
		arrival.free()
	var special:bool=film.enabled and "--with-bento" in OS.get_cmdline_user_args() and Game.Convoy.logbook(Game.s).get("day",-1)==Game.s.day
	if special:
		var order:={"cap":1,"eel":1}
		order[Shift.Bento.ingredient(Game.Convoy.logbook(Game.s))]=1
		_buy_available(order)
	var choice:=_menu()
	if failed>0:return false
	# Return beside the ship before opening 19:00 automated dinner service
	var surf:=SurfaceWorld.ensure(Game.s,Game.cave_seed())
	surf.player_x=0.0
	var rover:=SurfaceWorld.ensure_rover(Game.s)
	rover.mounted=false
	var old_cash:int=Game.s.credits
	var clues:int=Game.s.clues
	var yeast:=Game.count("yeast")
	var local:int=Game.local_food_count()
	if not _check(Game.start_dinner(),"Begin dinner"):return false
	_note("dinner",[choice,course,_tasting])
	var room
	var shift:Shift
	if film.enabled:
		film.mark("service")
		room=film.mount(preload("res://game/food/dinner.gd"))
		shift=room.shift
	else:
		shift=Shift.new()
		if not course.is_empty() and not _check(shift.reserve_course(course),"Reserve "+course):return false
		if _tasting>=0 and not _check(shift.taste(_tasting) and shift.d.get("tasting",[]).has(_tasting),"Reserve the harvest"):return false
		_start_shift(shift)
	for j in 900:
		if film.enabled:
			room._process(.2)
			if j%maxi(1,roundi(film.tempo*(1 if _unique else 4)))==0:await film.sample()
		else:
			_service_tick(shift,j)
		if shift.d.stage=="report":break
	if not _check(shift.d.stage=="report","Complete dinner service"):return false
	if special and not _check(shift.d.report.has("bento_extra"),"Serve one night supper"):return false
	shift_time+=shift.d.clock
	var report:Dictionary=shift.d.report
	_note("report",[report])
	if _tasting>=0:
		var extra:int=report.get("tasting",{}).get(str(_tasting),0)
		if not _check(extra==Shift.Tasting.EXTRA[_tasting] and Shift.Tasting.stock(Game.s,_tasting)==0,"Serve and charge for one tasting"):return false
		if not _check(Shift.Tasting.pages(Game.s).get(str(_tasting))==Game.s.day,"Record the harvest on its own evening"):return false
		print("Tasting ",_tasting+1," · ",Shift.Tasting.TITLE[_tasting]," · day ",Game.s.day," · extra ",extra)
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
	print("D",Game.s.day," · ",Game.s.planet," · ",Game.s.site_x," · ",report.dishes," local ",local," served ",report.served," earned ",report.earned," cash ",Game.s.credits," clues ",Game.s.clues," yeast ",report.yeast," · service s ",snappedf(shift.d.clock,.01)," · local sold ",fresh," · district ",Game.s.world.district)
	if film.enabled:
		room._process(.24)
		film.mark("bill")
		await film.hold(4.0 if special else (1.5 if _unique else .47))
		_press(room,KEY_ENTER)
		room.free()
	else:Game.finish_dinner(report)
	if not course.is_empty():
		if not _check(report.get("course","")==course and Game.s.get("discoveries",{}).has("dish/"+course),"Receive payment for "+course):return false
		print("Guest supper ",course," · ",report.dishes," · day ",Game.s.day-1)
	return _check(Game.s.phase=="base" and not Game.s.evening,"Next morning")

func _salvage(cost:Dictionary)->bool:
	# Redeem an already completed assignment only when its materials
	# actually cover a shortage. Never turn cash into a field-only part.
	while _price(cost)<0:
		var best:={}
		var score:=0
		for offer in Game.Commissions.offers(Game.s):
			if not offer.ready:continue
			var saving:=0
			for id in offer.items:
				if id not in Game.Catalog.SALVAGE and _surface_shop_for(id)<0:continue
				var missing:=maxi(0,int(cost.get(id,0))-Game.count(id))
				saving+=mini(missing,offer.items[id])*int(Game.Catalog.ITEMS[id][4])
			if saving>score:
				best=offer
				score=saving
		if best.is_empty():
			print("DEFICIT ",cost," vs ",Game.s.stock," day ",Game.s.day)
			return false
		_note("materials",[best.key])
		if not Game.Commissions.take(Game,best.key,false):return false
		print("FIELD REPORT ",best.key," day ",Game.s.day," · ",best.items)
	return true


func _ruins(shaft:int,ids:Array)->bool:
	if not relic_halls:return true
	var titles:=PackedStringArray()
	for id in ids:titles.append(Inlays.TASK[(id+1)/2])
	var station:={"title":"遗迹 · "+"、".join(titles),"x":shaft,"ruins":ids}
	return await _sortie(500+ids[0],station) and await _dinner()


func _survey(band:int=-1,cost:Dictionary={})->bool:
	var limit:=mini(Kit.depth_limit(Game.s)-5,int(Game.attr("rope")*.68))
	if band<0:
		for i in range(limit/20,-1,-1):
			if not Game.s.world.atlas.get("cores",{}).has(str(i)):
				band=i
				break
	if band>=5 and not Game.s.world.atlas.get("cores",{}).has("5") and limit>=120:
		# A long line permits a staircase across multiple layers in one outing.
		prospect={"depth":mini(limit,146)}
	elif band>=0:
		prospect={"depth":mini(limit,maxi(6,band*20+3)),"span":Strata.span(band)}
	else:
		prospect={"depth":maxi(6,limit-days_mined%4*4)}
		for id in Game.Catalog.SALVAGE:
			var need:=int(cost.get(id,0))-Game.count(id)
			if need>0:prospect[id]=need
	return await _hunt(0)


func _provision(cost:Dictionary)->bool:
	var attempts:=0
	while _price(cost)<0:
		for id in cost:
			if id!="credits" and Game.count(id)<cost[id] and id not in Game.Catalog.SALVAGE and _surface_shop_for(id)<0:
				return _check(false,"Need quest item "+id)
		# Buy whatever finite stock surface merchants carry today before heading down for more.
		_buy_available(cost)
		if _price(cost)>=0:break
		if Strata.enabled(Game.s):
			var new_field:=false
			var limit:=mini(Kit.depth_limit(Game.s)-5,int(Game.attr("rope")*.68))
			for i in range(limit/20+1):
				if not Game.s.world.atlas.get("cores",{}).has(str(i)):new_field=true
			if (not new_field or attempts>0) and _salvage(cost):break
		elif _salvage(cost):
			break
		print("Shortfall ",cost," day ",Game.s.day," vs ",Game.s.stock)
		if attempts>=12 or not await _survey(-1,cost):return false
		attempts+=1
	if not _check(not cost.is_empty() and _price(cost)>=0,"Required material from field/merchants: "+str(cost)):return false
	# Keep enough cash for dinner & upgrades.
	var float_cash:int=[40,120,260][Game.s.shop.stove]
	while Game.s.credits<_price(cost)+float_cash:
		if not _check(Game.s.day<=MAX_DAYS,"Campaign budget"):return false
		if not await _sortie(0) or not await _dinner():return false
		if _price(cost)<0:
			_buy_available(cost)
			if _price(cost)<0 and not await _provision(cost):return false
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
		if id=="bit":
			var tries:=0
			while Strata.missing(Game.s,level+1)>=0:
				if tries>=5 or not await _survey(Strata.missing(Game.s,level+1)):return false
				tries+=1
		if kit and not _check(Kit.requirement(Game.s,id).is_empty(),"Research gate for "+id+" "+Kit.requirement(Game.s,id)):return false
		if not await _provision(cost):return false
		# A new core or assay can change the quote during the outing.
		if not kit:cost=Game.upgrade_cost(id)
		var before:=Game.count("carapace")
		_note("upgrade",[id,kit])
		var bench=await _workbench(1 if id in Game.Catalog.SHOP else 0,id,kit)
		if not _check(Kit.purchase(id) if kit else Game.upgrade(id),"Upgrade "+id):return false
		if not _check(before-Game.count("carapace")==int(cost.get("carapace",0)),"Investment in "+id):return false
		await _receipt(bench)
		spent+=int(cost.get("credits",0))
		if id in ["jet","mask","oxygen","armor","rope","bit","drill"]:
			print("Gear ",id," · rank ",level+1," · day ",Game.s.day," · cost ",cost," · balance ",Game.s.credits)
	return true

func _fix()->bool:
	var stage:int=Game.s.repaired
	var cost:Dictionary=Game.repair_job(stage)[2]
	if not await _provision(cost):return false
	var before:=Game.count("carapace")
	_note("repair")
	var bench=await _workbench(3)
	if not _check(Game.repair() and Game.s.repaired==stage+1 and Game.count("carapace")==before-1,"Install repair and pay core"):return false
	spent+=int(cost.get("credits",0))
	await _receipt(bench)
	print("Repair ",stage+1," on day ",Game.s.day," cost ",cost)
	return true

# Optional observer for story_trace. The timing and film pilots leave
# this hook empty and retain the same costs, controls and checkpoint IDs.
func _note(_name:String,_args:Array=[])->void:
	pass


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
	_note("camp",[shaft])
	await _drive(camp,shaft)
	if film.enabled:await film.hold(.7 if _unique else .2)
	_press(camp,KEY_ENTER)
	camp.free()
	if not _check(Game.s.site_x==shaft and Game.s.phase=="dive","Drive to "+str(shaft)+" and dive"):return false
	_note("dive")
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
	if unit.has("snare"):dir=1 if delta.x>=0. else -1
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

func _reach(d,item:Dictionary,station:bool)->bool:
	var id:String=item.id
	var cell:=Vector2i(item.x,item.y)
	var p:Vector2=d.center_of(cell)
	var wedge:=relic_route and id=="forge"
	var branch:=preload("res://tests/branch_pilot.gd").new()
	if relic_halls and Inlays.tuned(Game.s,10) and cell.y>110:branch.seek_sample=true
	for i in (4800 if station else 4200):
		if d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:d.use_supply("med")
		if d.oxygen<24 and Game.s.consumables.air>0:d.use_supply("air")
		if not wedge and not item.get("reef",false) and branch.steer(d,cell.y):continue
		if item.get("reef",false) and not d.reef.parts[item.index].task.is_empty():
			return _check(d.actor.distance_to(p)<=42.,"Approach the reef before activation")
		if item.get("wild",false) and not d.wilds.parts[item.index].task.is_empty():
			return _check(d.actor.distance_to(p)<=42.,"Approach the habitat before activation")
		if not d.cave.solid(item.x,item.y) and d.actor.distance_to(p)<15.0:break
		var shot:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for foe in d.fauna.mobs:
				if not foe.wake or foe.kind=="boss" or (not station and foe.elite):continue
				if foe.p.distance_to(d.actor)<(40 if station else 36) and d.fauna._target_visible(foe,foe.p):
					shot=d.actor.direction_to(foe.p)
					break
		var steer:=0
		if item.get("reef",false) and absf(d.actor.x-p.x)>5.:steer=signi(roundi(p.x-d.actor.x))
		d.advance(DT,steer,true,false,Vector2.DOWN if shot.is_zero_approx() else Vector2.ZERO,shot)
		if wedge and d.depth>=10 and d.drill_cell!=d.NONE and d.field_build.cells==3:
			_press(d,KEY_Z)
			if d.field_build.cells==2:
				film.mark("wedge strike")
				print("Wedge strike at ",d.actor)
				await film.hold(.55)
		if film.due(DT,1.65):await film.sample()
	if wedge and not _check(d.field_build.cells==2,"A real strike used one charge"):return false
	return _check(d.actor.distance_to(p)<18 and d.hp>0,"Reach %s at %s from %s, HP %.1f"%[id,p,d.actor,d.hp])


func _field_event(d,item:Dictionary)->bool:
	if not await _reach(d,item,false):return false
	var id:String=item.id
	var cell:=Vector2i(item.x,item.y)
	film.mark("commission "+id)
	_press(d,KEY_E)
	if not _check(d.depth_events.task.get("id","")==id,"Start "+id+" at "+str(d.actor)):return false
	await film.hold(.76)
	for i in 1200:
		if d.hp<=0 or d.depth_events.task.is_empty():break
		if i in [240,540,1020] and id=="fossil":
			print("Fossil approach ",d.actor," stage ",d.depth_events.task.stage," to ",d.depth_events.fossil()," · tool ",d.drill_cell," hp ",d.hp," material ",d._drill_material)
		DepthInputs.step(d,item)
		if film.due(DT):await film.sample()
	print("Delivery ",id," · ",cell," to ",d.actor," · day ",Game.s.day)
	return _check(Game.s.world.get("expeditions",{}).get(id,0)==Game.s.day and d.hp>0,"Complete "+id+" at "+str(d.actor))

func _on_trial(index:int)->bool:
	return all_trials or (not all_hands and (relic_route or (kitchen_route and index==1)))


func _crossing(index:int)->bool:
	var choice:=_on_trial(index)
	var rows:=Trials.manifest(Game.s) if choice else Boats.manifest(Game.s)
	if not _check(rows.size()==4 and not rows[index].done,"New coastal target"):return false
	if index<3 and not _check(not Game.Journey.solved(Game.s,Game.Journey.TRACKS.size()+index),"Unique bearing"):return false
	var station:Dictionary=rows[index].duplicate()
	station.trial=choice
	station.index=index
	if not choice:station.id=Boats.IDS[index]
	var port:int=station.port
	if not _check(port<=Regions.unlocked(Game.s) and Game.attr("rope")>station.y and Kit.depth_limit(Game.s)>=station.y,"Can equip for "+station.id):return false
	if port!=Game.s.world.district and not _check(Game.move_district(port),"Move to "+Regions.NAMES[port]):return false
	if not await _sortie(station.y,station):return false
	if not _check((Trials.manifest(Game.s) if choice else Boats.manifest(Game.s))[index].done,"Recovered "+station.id):return false
	if index<3:
		var track:=Game.Journey.TRACKS.size()+index
		if not _check(Game.Journey.solved(Game.s,track) and Game.Journey.bearing_recorded(Game.s,track),"Black box confirms "+station.id):return false
	if not await _dinner():return false
	if port and not _check(Game.move_district(0),"Return to the landing slope"):return false
	return _save()


func _steer_to(d,goal:Vector2)->void:
	var offset:Vector2=goal-d.actor
	var steer:=signi(roundi(offset.x)) if absf(offset.x)>4 else 0
	var reel:=offset.y< -12 and absf(offset.x)<12
	var cut:=Vector2(steer,0) if steer else (Vector2.DOWN if offset.y>15 else Vector2.ZERO)
	if offset.y< -14 and not reel:d.jet_tap()
	d.advance(DT,steer,offset.y>16,reel,cut)


func _beacon_step(d,goal:Vector2,tick:int)->void:
	# Pulling a bent line under a side overhang walks the operator away
	# from the beacon. Aim through the lip and use legs or a short burst.
	var v:Vector2=goal-d.actor
	var side:=signi(roundi(v.x)) if absf(v.x)>5. else 0
	var cut:=v.normalized()
	var climb:=v.y< -10.
	if absf(v.x)>30. and absf(v.y)<20.:cut=Vector2(side,0)
	if climb and d.jet_fuel<.12 and d.grounded:
		if v.y> -56.:_press(d,KEY_SPACE)
		else:
			d.advance(DT,0,false,false,cut)
			return
	if climb and d.wet() and d.vel.y> -40. and tick%12==0:_press(d,KEY_SPACE)
	var reel:bool=climb and d.jet_fuel<.08 and not d.wet() and v.y< -56. and not d.grounded
	d.jet_held=climb and not reel and d.jet_fuel>0. and d.vel.y> -100.
	d.advance(DT,side,v.y>14.,reel,cut)
	d.jet_held=false


func _field_contracts()->bool:
	# The short survey has no chapter payouts. Buy only common supplies,
	# fund each crossing with distinct assignments and restore one railway.
	return not chapters and not relic_halls


func _plan()->Array:
	if not chapters:return [6] if _field_contracts() else []
	if kitchen_route:return [0,1,2,3,7]
	if relic_route:return [0,1,4,5,6]
	return range(8)


# A chapter consumes one real day, including the evening service.
# Track progression by immutable station number, not by depth: two
# different events may occupy the same depth in different districts.
func _chapter(index:int)->bool:
	if index not in _plan():return true
	var rows:=Game.Chapters.manifest(Game.s)
	if not _check(rows.size()==8 and not rows[index].done,"Unclaimed station "+str(index+1)):return false
	var site:Dictionary=rows[index].duplicate(true)
	site.id="chapter_"+str(index+1)
	# In the all-crew reel intentionally catch the yeast and cook the
	# final supper. The kitchen can also transmit the alarm at the ring.
	var supper:=kitchen_route or (all_hands and Strata.enabled(Game.s))
	site.choice=int((index==7 and supper) or (index in [5,6] and convoy and relic_route))
	var port:int=site.port
	if not _check(port<=Regions.unlocked(Game.s) and Game.attr("rope")>site.y and Kit.depth_limit(Game.s)>site.y,"Equipped for "+site.title):return false
	if port!=Game.s.world.district and not _check(Game.move_district(port),"Berth in "+Regions.NAMES[port]):return false
	if not await _sortie(201+index,site):return false
	var result:Dictionary=Game.s.world.atlas.get("chapters",{}).get(str(index),{})
	if not _check(result.get("day")==Game.s.day and result.get("choice") in [0,1],"Bank "+site.title):return false
	if not _check(Game.s.get("souvenirs",{}).get("found",{}).get(str(index))==(1<<result.choice),"Unlock the chosen inscription"):return false
	if index in [5,6,7] and not _check(result.choice==site.choice,"Record the chosen route for "+site.title):return false
	print("Chapter ",index+1," · ",site.title," · day ",Game.s.day," · choice ",result.choice," · ",Game.Chapters.GIFTS[index][result.choice])
	if not await _dinner():return false
	if port and not _check(Game.move_district(0),"Return from "+site.title):return false
	return _save()


func _play_chapter(d,site:Dictionary)->bool:
	if not _check(d.saga.parts.has(site.index),"Chapter mounted in the live district"):return false
	if not await _reach(d,site,true):return false
	var scene=d.saga.parts[site.index]
	var elapsed:float=d.elapsed
	film.mark("chapter "+str(site.index+1))
	_press(d,KEY_E)
	if not _check(not scene.task.is_empty(),"Activate "+site.title+" from "+str(d.actor)):return false
	await film.hold(.9)
	for i in 6000:
		if scene.task.get("returning",false) or scene.task.is_empty() or d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.42 and Game.s.consumables.med>0:d.use_supply("med")
		if d.oxygen<24 and Game.s.consumables.air>0:d.use_supply("air")
		if i%180==0 and "--trace" in OS.get_cmdline_user_args():
			print("Trace ",site.title," · ",i," · ",d.actor," hp ",d.hp," jet ",d.jet_fuel," · ",scene.task)
		var driver=ChapterInputs[CHAPTER_DRIVERS[site.index]]
		if site.index in [5,6]:driver.step(d,site,site.choice)
		else:driver.step(d,site)
		if film.due(DT):await film.sample()
	if not _check(scene.task.get("returning",false) and d.hp>0,"Complete "+site.title+" at "+str(d.actor)+" · "+str(scene.task)):return false
	print("Field time ",site.index+1," · day ",Game.s.day," · approach ",snappedf(elapsed,.001)," · active ",snappedf(d.elapsed-elapsed,.001))
	return true


func _operate(d,site:Dictionary)->bool:
	var p:Vector2=d.center_of(Vector2i(site.x,site.y))
	if not await _reach(d,site,true):return false
	film.mark(("trial " if site.trial else "rescue ")+site.id)
	_press(d,KEY_E)
	var pod=d.lifeboat
	if site.trial:
		if not _check(d.trials.task.get("id","")==site.id,"Start "+site.id):return false
	elif not _check(pod.phase==1,"Open pod for "+site.id):return false
	await film.hold(.8)
	for tick in 2400:
		if d.hp<=0 or not d.card.is_empty():break
		if site.trial:
			if d.trials.task.get("returning",false) or d.trials.task.is_empty():break
			if tick%120==0 and "--trace" in OS.get_cmdline_user_args():
				print("Trial ",site.id," step ",tick," stage ",d.trials.task.stage," hero ",d.actor," target ",d.trials.marker()," depth ",d.depth," jet ",d.jet_fuel," exposure ",d.exposure)
			TrialInputs.step(d,site)
		else:
			if pod.returning:break
			match site.index:
				0:
					if d.oxygen<46:d.use_supply("air")
					var before:float=d.oxygen
					_press(d,KEY_E)
					if not _check(is_equal_approx(before-d.oxygen,35.),"Donate oxygen"):return false
				1:
					if not pod.lifted:d.jet_tap()
					d.advance(DT,0,pod.lifted)
				2:
					if absf(p.y-d.actor.y)>18:_steer_to(d,p)
					else:d.advance(DT,0,false,false,Vector2.ZERO,Vector2.UP)
				3:
					if tick%120==0 and "--trace" in OS.get_cmdline_user_args():
						print("Beacon ",tick," ",pod.phase," ",d.actor," target ",pod.marker()," jet ",d.jet_fuel," wet ",d.wet()," floor ",d.grounded," drill ",d.drill_cell)
					if d.actor.distance_to(pod.marker())<25:_press(d,KEY_E)
					_beacon_step(d,pod.marker(),tick)
		if film.due(DT):await film.sample()
	var ready:bool=d.trials.task.get("returning",false) if site.trial else pod.returning
	print("Coast ",site.id," · sector ",site.port," well ",site.x," · day ",Game.s.day," · ",d.actor," clearance ",ready)
	return _check(ready and d.hp>0,"Finish "+site.id+" and return alive")


func _make_room(d)->bool:
	d.show_card("pack")
	if not _check(d.card=="pack","Open pack before making room"):return false
	if _unique:await film.hold(.76)
	for id in Game.s.bag.keys():
		for n in Game.count(id,true):
			if Game.volume()<=18 and Game.weight()<=25:break
			d.drop_one(id,false)
	d.handle_back()
	return true


func _sortie(goal:int,station:Dictionary={})->bool:
	if not film.error.is_empty():return false
	_unique=not _shown.has(goal) or Game.s.mode=="endless" or Game.s.day<=3
	_shown[goal]=true
	var event:=_task(goal) if goal in EVENTS else {}
	if goal in EVENTS and not _check(not event.is_empty(),"Find station "+EVENTS[goal]):return false
	var foraging:=goal==0
	var shaft:int=0
	if foraging:
		var wells:=FRESH_WELLS if wilds and _spread_upgrades() and not relic_route else WELLS
		shaft=wells[days_mined%wells.size()] if Game.s.mode=="story" else 20
		days_mined+=1
	else:
		if not station.is_empty():shaft=station.x
		elif not event.is_empty():shaft=event.shaft
		elif goal==144:
			shaft=Dive.Caverns.vault_column(Game.cave_seed(),true)
			print("Vault shaft ",shaft," · ",Game.s.planet)
		else:shaft=OBJECTIVES[goal]
	var surf_s:=SurfaceWorld.ensure(Game.s,Game.cave_seed())
	var peddler:Dictionary=surf_s.shops[0]
	for sup_id in ["med","air"]:
		var target_n:=7 if sup_id=="med" else (3 if (not foraging and goal>=80) or Game.s.day>=25 else 1)
		var want_n:=maxi(0,target_n-int(Game.s.consumables.get(sup_id,0)))
		var sq:=Sales.quote(null,peddler,sup_id)
		var buy_n:=mini(want_n,int(sq.get("left",0)))
		var ucost:=int(sq.get("cost",0))
		if buy_n>0 and ucost>0 and Game.s.credits>=ucost+(60 if foraging else 0):
			buy_n=mini(buy_n,int(Game.s.credits-(60 if foraging else 0))/ucost)
			if buy_n>0:
				_note("merchant",[0,sup_id,buy_n])
				for _si in buy_n:
					if Sales.buy(null,peddler,sup_id):
						spent+=ucost
	if foraging and Game.s.consumables.bomb==0 and Game.s.credits>=60:
		var surf_b:=SurfaceWorld.ensure(Game.s,Game.cave_seed())
		var mystic_b:Dictionary=surf_b.shops[1]
		var bq:=Sales.quote(null,mystic_b,"bomb")
		if int(bq.get("left",0))>0 and int(bq.get("cost",0))<=Game.s.credits:
			_note("merchant",[1,"bomb",1])
			if Sales.buy(null,mystic_b,"bomb"):
				spent+=int(bq.get("cost",0))
	var before:=Game.count("carapace")
	_note("goal",[goal,station,event])
	if not await _enter(shaft):return false
	film.mark("dive "+str(goal))
	var d=dive
	if relic_halls and goal==115:
		if not _check(RuinPilot.new().play(d,[17],true),"Find the whale filter on the way to ember fruit"):return false
	var lateral:bool=Strata.enabled(Game.s) and (goal in [107,118,206,207,208] or station.get("id","") in ["captain","lookout"])
	var field:=foraging and Strata.enabled(Game.s)
	if field:
		var request:=prospect if not prospect.is_empty() else {"depth":6,"span":6}
		if prospect.is_empty() and Game.s.world.atlas.get("cores",{}).has("0"):
			request={"depth":mini(76,Kit.depth_limit(Game.s)-2)}
		var pilot:=FieldPilot.new()
		pilot.begin(d,request)
		while pilot.step(d):pass
		print("SURVEY ",shaft," · ",request," · ",pilot.policy.stop," · ",Game.s.world.get("core_bag",{}))
		prospect={}
	elif lateral:
		var pilot:=TunnelPilot.new()
		var ok:=pilot.run(d,goal,station.get("choice",0))
		if not _check(ok,"Traverse "+str(goal)+" "+pilot.result+" "+str(d.actor)+" HP="+str(roundi(d.hp))+" O2="+str(roundi(d.oxygen))+" med="+str(Game.s.consumables.med)+" air="+str(Game.s.consumables.air)):return false
	elif station.has("ruins"):
		if not _check(RuinPilot.new().play(d,station.ruins),"Complete "+station.title):return false
		for number in station.ruins:
			if not _check(Inlays.pending(Game.s,(number+1)/2),"Secured pattern "+str(number)):return false
	elif goal>=ReefInputs.FIRST:
		if not await ReefInputs.play(self,d,station):return false
	elif goal>=WildInputs.FIRST:
		if not await WildInputs.play(self,d,station):return false
	elif goal==ConvoyInputs.GOAL:
		if not await ConvoyInputs.play(self,d,station):return false
	elif goal>=201:
		if not await _play_chapter(d,station):return false
	elif not station.is_empty() and not await _operate(d,station):return false
	if not lateral and not event.is_empty() and not await _field_event(d,event):return false
	var unit:Dictionary={}
	if goal in Game.PARTS:
		for m in d.fauna.mobs:
			if m.elite==goal:unit=m
		if not _check(not unit.is_empty(),"Find regional hunt at "+str(goal)):return false
	var boss:=goal==144
	var fight:GateTiming
	var sorted:=false
	var depth_limit:=mini(Kit.depth_limit(Game.s)-1,16+9*mini(3,(days_mined-1)/WELLS.size()))
	var branch:=preload("res://tests/branch_pilot.gd").new()
	var blasted:=false
	var stuck:=0
	var best:=0
	for i in (Pilot.Gate.LIMIT if boss else 5400):
		if field or not event.is_empty() or not station.is_empty():break
		if film.enabled and film.due(DT,1. if d.fauna.boss_active else (1.35 if _unique else 3.6)):
			await film.sample(1,d.fauna.boss_active)
		if d.hp<=0 or not d.card.is_empty() or (boss and Game.s.boss_dead):break
		if foraging and branch.steer(d,depth_limit+2,true):continue
		if foraging:
			if i%16==0 and d.life:d.interact_life()
			if d.depth>=depth_limit-3 and not blasted and Game.s.consumables.bomb>0:
				_press(d,KEY_3)
				blasted=true
			# A previous assignment may already have opened this shaft.
			# Probe below the empty section, keeping the same safety limits.
			if d.hp<=d.hp_max*.45 or i>=1180 or stuck>195:break
			if d.depth>=depth_limit and (not chapters or not Game.s.bag.is_empty() or d.depth>=Kit.depth_limit(Game.s)-1):break
			if d.depth>best:
				stuck=0
				best=d.depth
			else:stuck+=1
		elif Game.s.world.elites.get(str(goal),0)==Game.s.day:break
		if d.hp<d.hp_max*.48 and Game.s.consumables.med>0:d.use_supply("med")
		if d.oxygen<24 and Game.s.consumables.air>0:d.use_supply("air")
		if not foraging and not sorted and d.depth>=goal-15:
			if not await _make_room(d):return false
			sorted=true
		if goal in BEDS:
			var bed:Vector2i=d.harvest.beds[BEDS[goal]]
			var item:String=d.harvest.IDS[BEDS[goal]]
			var offset:Vector2=d.center_of(bed)-d.actor
			if offset.length()<=35 and d.interact_bed(bed) and Game.count(item,true)>0:break
			if d.actor.y<d.TILE*(goal-2.5) or (absf(offset.x)<16. and offset.y>14.):d.advance(DT,0,true,false,Vector2.DOWN)
			else:
				var dx:=signi(roundi(offset.x)) if absf(offset.x)>12 else 0
				d.advance(DT,dx,false,offset.y < -20,Vector2(dx,0))
			continue
		if d.fauna.boss_active:
			if boss and not fight:fight=GateTiming.new(d)
			if fight:fight.before(d)
			Pilot.run(d,DT)
			if fight:
				fight.after(d)
				if i%3600==0:print("Gate progress ",fight.boss.hp," · hp ",roundi(d.hp)," · effective ",snappedf(fight.effective,.01))
		elif not foraging and not boss and d.depth>=goal-3:
			_elite_step(d,unit)
		else:
			_shaft_step(d)

	if fight:
		print("Gate battle · day ",Game.s.day," · ",JSON.stringify(fight.report(d)))
		if not _check(fight.hits>0 and fight.damage==fight.initial-fight.boss.hp,"Real gate hits match health"):return false
		if fight.boss.has("gate_pool") and fight.initial==fight.boss.total and not _check(fight.effective>=60.,"Confirmed single-sortie gate boss combat"):return false
	depth_time+=d.elapsed
	if not _check(d.hp>0 and d.card.is_empty(),"Survive "+str(goal)+" at "+str(d.actor)+" "+d.death_cause):return false
	var earned:bool=goal in [26,58,92]
	if earned:
		if not _check(Game.s.world.elites.get(str(goal),0)==Game.s.day and Game.count("carapace")==before+1,"Kill and collect "+str(goal)):return false
		cores+=1
	elif boss:
		if not _check(Game.s.boss_dead and Game.count("core",true)>0,"Collect the gate guardian's flame at %s from %s, boss dead %s"%[d.cave.gate,d.actor,Game.s.boss_dead]):return false
	elif goal in BEDS:
		if not _check(Game.count(d.harvest.IDS[BEDS[goal]],true)>0,"Collect item at "+str(goal)+" from "+str(d.actor)):return false
		if goal==72 and not _check(Kit.level(Game.s,"mask")>0,"Filter in use"):return false
	else:
		if not _check(d.deepest>3,"A real outing"):return false
	var core_bag:Dictionary=Game.s.world.get("core_bag",{}).duplicate()
	var chapter_stock:Dictionary=Game.s.stock.duplicate() if goal>=201 else {}
	var previous_samples:Dictionary=Game.s.world.atlas.get("assays",{}).duplicate() if goal>=201 else {}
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
	_note("banked",[haul,d.hp,d.elapsed,d.deepest])
	d.free()
	if not _check(Game.s.phase=="base" and Game.s.evening and Game.s.debrief.haul==haul,"Bank this trip"):return false
	if station.has("ruins"):
		for number in station.ruins:
			if not _check(Inlays.has(Game.s,(number+1)/2),"Fitted "+str(number)):return false
	elif goal>=201:
		var goods:Dictionary
		if goal>=ReefInputs.FIRST:
			goods=ReefInputs.receipt(self,station)
			if goods.is_empty():return false
		elif goal>=WildInputs.FIRST:
			goods=WildInputs.receipt(self,station)
			if goods.is_empty():return false
		elif goal==ConvoyInputs.GOAL:
			goods=ConvoyInputs.receipt(self,station)
			if goods.is_empty():return false
		else:
			var entry:Dictionary=Game.s.world.atlas.get("chapters",{}).get(str(station.index),{})
			if not _check(not entry.is_empty(),"Chapter receipt "+station.title):return false
			goods=Game.Chapters.GIFTS[station.index][entry.choice]
		# Account for the refinery separately even if the chapter and a newly
		# banked wall sample both deliver the same kind of crystal.
		var payouts:=goods.duplicate()
		for key in core_bag:
			var yield_stock:=Strata.yield_for(int(key))
			for id in yield_stock:payouts[id]=int(payouts.get(id,0))+yield_stock[id]
		for zone in Game.s.world.atlas.get("assays",{}):
			if previous_samples.has(zone):continue
			var id:String=preload("res://game/world/assay.gd").REAGENT[int(zone)]
			payouts[id]=int(payouts.get(id,0))+1
		for item in payouts:
			if not _check(Game.count(item)==int(chapter_stock.get(item,0))+int(haul.get(item,0))+int(payouts[item]),"Delivery "+item+" exactly once"):return false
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

func _check_bearings()->bool:
	if not ReefInputs.verify(self) or not WildInputs.verify(self):return false
	if not _check(Game.Convoy.logbook(Game.s).get("paid",false)==ConvoyInputs.enabled(self),"Only the chosen voyage is paid"):return false
	var receipts:Dictionary=Game.s.world.atlas.get("chapters",{})
	if not _check(receipts.size()==_plan().size(),"No skipped or repeated chapters"):return false
	for index in _plan():
		if not _check(receipts.has(str(index)),"Missing station "+str(index+1)):return false
	var bonus:=int(receipts.has("4"))+int(Game.s.world.get("hunt_marks",{}).has("moth"))
	if reef:bonus+=int(Game.Reef.GIFTS[3][_reef_plan()[3]].get("carapace",0))
	# First reaching restoration tier three awards one core per district.
	# Include only recorded, paid supper receipts, never current survey potential.
	for rank in Game.s.world.atlas.stars.values():
		if int(rank)>=3:bonus+=1
	var invested:=int(crossroads and relic_route)
	if invested and not _check(Game.s.modules.has("ward") and Game.Arsenal.level(Game.s,"ward")==4 and Game.Keepsakes.slot(Game.s)==5,"Both protective items still equipped"):return false
	return _check(cores==3 and Game.s.world.elites.size()==3 and Game.count("carapace")==bonus-invested and Game.s.repaired==3,"Balance three repairs and any spare ray core")


func _jump()->bool:
	if not _check_bearings():return false
	if not _check(Regions.count(Game.s)==0 and Game.s.world.district==0,"No outside lamps, launch at landing slope"):return false
	var ports:Dictionary={}
	for i in (4 if all_hands or all_trials else 3):
		var site=(Trials.manifest(Game.s) if _on_trial(i) else Boats.manifest(Game.s))[i]
		if not _check(site.done,"Recovered "+site.title):return false
		if site.port:ports[str(site.port)]=true
	for site in Game.Chapters.manifest(Game.s):
		if site.done and site.port:ports[str(site.port)]=true
	if reef:ports[str(Game.Reef.PORT)]=true
	if ConvoyInputs.enabled(self):ports[str(Game.Convoy.PORT)]=true
	for site in Game.Biosphere.manifest(Game.s):
		if site.done and site.port:ports[str(site.port)]=true
	if not _check(Game.s.world.atlas.hold.size()==ports.size() and Game.s.world.atlas.hold.has_all(ports.keys()),"No unplanned sectors"):return false
	if all_hands and not _check(Boats.full(Game.s),"Full crew on launch"):return false
	print("Branch permits · districts ",ports.size()," · crew ",Game.s.get("crew",{})," · trials ",Game.s.world.atlas.get("trials",{}))
	if not _check(Game.s.world.get("hearths",{}).is_empty() and not Regions.needs_route(Game.s),"Route opens without repeating stove challenges"):return false
	if not _check(Game.s.world.atlas.bearings.size()==3 and Game.Journey.missing(Game.s)<0,"Full survey before takeoff"):return false
	for evidence in _signals():
		if not _check(Game.s.get("discoveries",{}).has(evidence),"Investigate "+evidence):return false
	if relic_halls and not _check(Game.s.world.atlas.inlays.size()==16,"Sixteen habitat rewards before departure"):return false
	if not _check(Game.s.clues==3 and Game.s.stats.aliens>0,"Three clues and guests from orbit"):return false
	if not _check(Game.s.stats.dives==Game.s.stats.nights and Game.s.stats.dives>=11,"Each dinner has an expedition"):return false
	var grants:=0
	for job in Game.Records.db().jobs:
		if job.type=="访古" and Game.s.book.seen.has(job.id):grants+=int(job.credit)
	grants+=_commission_income()
	var surface_bounty:int=int(Game.s.get("surface",{}).get("bounty",0))
	if surface_bounty==0 and Game.s.get("surface",{}).get("talked",{}).size()>0:
		surface_bounty=12
	grants+=surface_bounty
	print("Commissions ",grants," plain supply dives ",days_mined," objective dives ",Game.s.stats.dives-days_mined," · ",Game.s.get("discoveries",{}))
	if not _check(Game.s.credits==initial+sales+grants-spent and sales==Game.s.stats.earned,"No outside capital"):return false
	if not _check(dishes.size()>=5 and dishes.get("bread",0)*2<Game.s.stats.served,"A varied menu without relying on emergency bread"):return false
	if not _check(deep_brew>=2,"Serve both specialties"):return false
	print("Local dishes ",local_meals," deep yeast ",deep_brew," supply days ",local_days)
	print("STORY days ",Game.s.day," dives ",Game.s.stats.dives," nights ",Game.s.stats.nights," earned ",sales," spent ",spent," meals ",dishes," mined ",harvested," purchases ",bought," dinner s ",snappedf(shift_time,.1)," dive s ",snappedf(depth_time,.1))
	_note("fuel")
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
	_note("launch")
	if not _check(Game.launch() and Game.s.phase=="ending" and Game.s.story_complete,"Lift off"):return false
	await _cutscene()
	if not _check(Game.s.phase=="credits","Story ending"):return false
	_note("credits")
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
	var keepsakes:Dictionary=Game.s.get("souvenirs",{}).duplicate(true)
	_note("space")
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
	if not _check(Game.s.world.atlas.get("chapters",{}).is_empty() and Game.Convoy.logbook(Game.s).is_empty() and Game.s.get("souvenirs",{})==keepsakes,"Keep equipment, reset local chapter receipts"):return false
	if not _check(Game.s.world.atlas.get("wilds",{}).is_empty() and Game.Biosphere.slot(Game.s)==-1 and Shift.Tasting.pages(Game.s).is_empty(),"Habitat records stay on their planet"):return false
	if reef:
		var build:=_reef_plan()
		if not _check(Game.s.world.atlas.get("reef",{}).is_empty() and Game.Reef.loadout(Game.s)==Vector2i(build[0],build[1]),"Keep the gun but leave local reef receipts behind"):return false
	if not _save() or not await _hunt(0) or not _save():return false
	_note("end")
	if film.enabled:
		film.mark("new morning")
		var camp=film.mount(Camp)
		for i in 49:await film.sample()
		camp.free()
	print("ENDLESS ",Game.s.planet," day ",Game.s.day," served ",Game.s.report.served," saves ",saves)
	return _check(Game.s.day==2 and Game.s.report.served>0 and Game.s.phase=="base","Continue morning on second world")

func _surface_showcase()->bool:
	# Day 1 surface exploration: talk to local resident & chop down a stylized breakable tree/shroom
	var camp:=Camp.new()
	camp.size=Vector2(1440,810)
	add_child(camp)
	var layout:=SurfaceWorld.build_layout(Game.cave_seed(),SurfaceWorld.limit(Game.s))
	if not layout.residents.is_empty():
		_note("talk")
		camp.view.move_to(roundi(float(layout.residents[0].x)))
		_check(camp.interact_surface(),"Talk to surface resident")
		camp._close_dialogue()
	var prop:Dictionary={}
	for fp in layout.flora:
		if str(fp.kind) in ["tree","giant_shroom"] and not SurfaceWorld.is_flora_broken(Game.s,str(fp.id)):
			prop=fp
			break
	if not prop.is_empty():
		_note("chop")
		camp.view.move_to(roundi(float(prop.x))-1)
		_check(camp.chop_nearest_tree() and camp.chop_nearest_tree(),"Chop stylized breakable surface tree")
	# Engage and defeat the nearest territorial surface beast outside the ship safe zone
	camp.combat.ensure_foes(Game.cave_seed(),SurfaceWorld.limit(Game.s))
	var foe:Dictionary={}
	var best_d:=9999.0
	for f in camp.combat.foes:
		if bool(f.alive) and absf(float(f.wx))<best_d:
			best_d=absf(float(f.wx))
			foe=f
	if not foe.is_empty():
		_note("surface_hunt")
		var stand_x:int=roundi(float(foe.wx)-(2.2 if float(foe.wx)>0.0 else -2.2))
		camp.view.move_to(stand_x)
		camp.rebuild()
		for _i in 24:
			if not bool(foe.alive):break
			var cur_px:float=float(SurfaceWorld.ensure(Game.s,Game.cave_seed()).player_x)
			if absf(float(foe.wx)-cur_px)>2.4:
				camp.view.move_to(roundi(float(foe.wx)-(1.8 if float(foe.wx)>0.0 else -1.8)))
			camp.combat.attack_cd=0.0
			camp.combat.attack(camp,float(foe.wx))
			camp.combat.tick(camp,0.12)
		_check(not bool(foe.alive),"Defeat surface territorial beast in field combat")
	camp.free()
	return failed==0

func _craft_and_mount_rover()->bool:
	if not SurfaceWorld.rover_unlocked(Game.s):return true
	var rover:=SurfaceWorld.ensure_rover(Game.s)
	if rover.owned:return true
	var cost:Dictionary=SurfaceWorld.ROVER_CRAFT_COST.duplicate()
	if not await _provision(cost):return false
	_note("rover_craft")
	if not _check(Game.craft_rover(),"Craft single-unit ATV in Dock"):return false
	spent+=int(cost.get("credits",0))
	_note("rover_mount")
	var camp:=Camp.new()
	camp.size=Vector2(1440,810)
	add_child(camp)
	camp.view.move_to(roundi(float(SurfaceWorld.ensure_rover(Game.s).x)))
	_check(camp.toggle_rover(),"Mount ATV on surface")
	camp.free()
	return failed==0

func _landing()->bool:
	if film.enabled:await _opener()
	else:
		var geology:=42
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--geology="):geology=clampi(int(arg.trim_prefix("--geology=")),1,99999999)
		Game.new_game("story",geology)
	initial=Game.s.credits
	if not _check(Game.s.world.atlas.get("star_fix",false),"New crash must chart the three bearings"):return false
	if not _check(Game.s.phase=="intro" and Game.s.world.continent.story and Game.s.clues==0 and Game.s.repaired==0,"Start fresh"):return false
	await _cutscene()
	if not _check(Game.s.phase=="base" and not Game.launch(),"Stranded"):return false
	if not _check(Kit.level(Game.s,"jet")==0 and Kit.level(Game.s,"mask")==0,"No initial propulsion or filter upgrades"):return false
	if not _surface_showcase():return false
	if not await _hunt(0):return false
	if not await _ruins(20,[2]):return false
	if film.preview>0 and film.done():return true
	if chapters:
		if not await _chapter(0):return false
	elif not await _hunt(0):return false
	if film.preview>0:return _check(film.done(),"Preview must fit inside the opening days")
	return true

# In the absence of commission income, pay for equipment as it becomes
# useful. Compare with --frontload, which buys the identical shopping
# list before most outings. Neither schedule spends the menu reserve.
func _spread_upgrades()->bool:
	return chapters and "--frontload" not in OS.get_cmdline_user_args()


func _rescue()->bool:
	if not relic_route and not await _hunt(12):return false
	if not relic_route and not await _upgrade("jet",1):return false
	if not await _wild(0):return false
	if relic_route and 0 in _wild_plan() and not await _upgrade("jet",1):return false
	if _spread_upgrades():
		if not await _upgrade("rope",2) or not await _upgrade("bit",1):return false
		if relic_route and (not await _hunt(23) or not await _upgrade("jet",1)):return false
		for id in ["hangar","stove","seats","guard"]:
			if not await _upgrade(id,1):return false
		if not await _craft_and_mount_rover():return false
		if not await _chapter(1):return false
		if not await _ruins(40,[6]):return false
		for id in ["armor","oxygen","pack"]:
			if not await _upgrade(id,2):return false
	else:
		for id in ["hangar","stove","seats","guard","rope","armor","oxygen","pack","bit"]:
			if not await _upgrade(id,1 if id in ["hangar","stove","seats","guard","bit"] else 2):return false
		if not await _craft_and_mount_rover():return false
		if relic_route and (not await _hunt(23) or not await _upgrade("jet",1)):return false
		if not await _chapter(1):return false
	return await _hunt(26) and await _fix()


func _wet_kit()->bool:
	return await _upgrade("mask",2) and await _upgrade("jet",2)


func _contract_water()->bool:
	# Reach the next commission before fitting optional gear. The 23 m
	# bell supplies the module for the second bit. The fossil and clam
	# cover life support. Pollination yields relics for flight and repairs.
	if not relic_route and not await _hunt(23):return false
	if not await _upgrade("bit",2) or not await _hunt(36):return false
	if not await _upgrade("stove",2) or not await _upgrade("seats",2) or not await _upgrade("guard",2):return false
	if not await _upgrade("bit",3) or not await _upgrade("rope",3):return false
	for id in ["oxygen","armor","pack"]:
		if not await _upgrade(id,3):return false
	if not await _upgrade("drill",2) or not await _upgrade("pulse",2):return false
	if not await _crossing(0) or not await _hunt(48):return false
	if not await _wet_kit() or not await _hunt(51):return false
	for id in ["rod","lamp","shell"]:
		if not await _upgrade(id,2):return false
	return await _hunt(58) and await _fix()


func _water()->bool:
	if not await _upgrade("mask",1):return false
	if _field_contracts():return await _contract_water()
	if _spread_upgrades():
		if not await _upgrade("bit",2):return false
		if not await _ruins(80,[4,8]):return false
		# A fast cutter is optional for this crossing. If it would require
		# another shift, earn the missing copper on the shoal first.
		var early:bool=1 in _wild_plan() and Game.s.credits<_price(Game.upgrade_cost("drill"))+180
		if early and not await _wild(1):return false
		if not await _upgrade("drill",2):return false
		if not early and not await _wild(1):return false
		if 1 in _wild_plan() and not Strata.enabled(Game.s) and not await _wet_kit():return false
		if not _on_trial(0) and not await _crossing(0):return false
		if not kitchen_route and not await _hunt(36):return false
		for id in ["stove","seats","pulse"]:
			if not await _upgrade(id,2):return false
		if not await _upgrade("bit",3) or not await _upgrade("rope",3):return false
		if not await _ruins(60,[10]) or not await _ruins(100,[12]):return false
		if not await _upgrade("lamp",1) or not await _chapter(2):return false
		if not await _hunt(48) or not await _wet_kit():return false
		for id in ["oxygen","armor","pack"]:
			if not await _upgrade(id,3):return false
		if _on_trial(0) and not await _crossing(0):return false
		for id in ["rod","lamp","shell"]:
			if not await _upgrade(id,2):return false
	else:
		if not await _upgrade("stove",2) or not await _upgrade("seats",2):return false
		if not await _upgrade("bit",3):return false
		for id in ["rope","oxygen","armor","pack"]:
			if not await _upgrade(id,3):return false
		for id in ["drill","pulse","rod","lamp","shell"]:
			if not await _upgrade(id,2):return false
		if not await _wild(1):return false
		if 1 in _wild_plan() and not await _wet_kit():return false
		if not await _chapter(2) or not await _crossing(0):return false
		if not kitchen_route and not await _hunt(36):return false
		if not await _hunt(48) or not await _wet_kit():return false
	return await _hunt(58) and await _fix()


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
	if not await _upgrade("bit",4):return false
	if _field_contracts():
		if relic_route and not await _wedge():return false
		if not await _hunt(68):return false
	var postpone:=Strata.enabled(Game.s) and _spread_upgrades() and not relic_halls
	if not postpone and not await _upgrade("drill",3):return false
	if not await _ruins(100,[14]) or not await _ruins(20,[24]):return false
	if not await _wild(2):return false
	if postpone and not await _upgrade("drill",3):return false
	if not await _hunt(72) or not await _upgrade("mask",3) or not await _upgrade("bit",5):return false
	if postpone and not await _chapter(3):return false
	if not _check(Game.count("antitoxin")==0,"Amber consumed in drill"):return false
	for id in ["pulse","rod","lamp","shell"]:
		if not await _upgrade(id,3):return false
	if not postpone and not await _chapter(3):return false
	if not await _crossing(1):return false
	if _field_contracts():return await _hunt(86)
	if relic_route:
		if not await _wedge():return false
		return await _hunt(68)
	return await _hunt(86)

# Use only the ray's extra core. The three elite cores still have to be
# paid into the hull, and the upgrade must not create a supply outing.
func _brace_for_rail()->bool:
	if not (crossroads and relic_route):return true
	var morning:int=Game.s.day
	var cash:int=Game.s.credits
	var cores_before:=Game.count("carapace")
	if not _check(cores_before==2 and Game.s.world.atlas.chapters.has("4"),"Spare ray core with one repair outstanding"):return false
	if not _check(Game.Keepsakes.mount(Game,5) and Game.Keepsakes.slot(Game.s)==5,"Fit the recovered lunar damper"):return false
	for rank in range(1,5):
		var cost:=Game.upgrade_cost("ward")
		var quote:=_price(cost)
		if not _check(quote>0 and Game.s.credits>=quote+515,"Keep dinner money without a resupply trip"):return false
		if not _buy(cost):return false
		if not _check(Game.upgrade("ward") and Game.Arsenal.level(Game.s,"ward")==rank,"Buy the next guard plate"):return false
		spent+=int(cost.credits)
	if not _check(Game.Arsenal.toggle(Game.s,"ward") and Game.s.modules.has("ward"),"Mount guard plate on the real armory"):return false
	if not _check(Game.s.day==morning and Game.count("carapace")==cores_before-1,"Pay one spare core without advancing the day"):return false
	print("Rail kit · day ",morning," · damper 5 · guard ",Game.Arsenal.profile(Game.s).guard," · cost ",cash-Game.s.credits," · cores ",cores_before," to ",Game.count("carapace"))
	return _save()


func _deep_gear()->bool:
	if not await _hunt(92):return false
	# The relic pilot waits for the ray's spare modules before buying
	# the final thruster. The other pilots can install it immediately.
	if not (convoy and relic_route) and not await _upgrade("jet",3):return false
	if 3 in _wild_plan() and (not await _upgrade("rope",4) or not await _wild(3)):return false
	# The ray lies above the sixth bit's gate. Its two modules and the
	# observatory's spare parts can pay for the final crossing gear.
	if convoy and relic_route:return await _upgrade("rope",4)
	return await _outfit_crossing()


func _focus(zone:int)->bool:
	if not relic_halls:return true
	_note("tune",[str(zone)])
	return _check(Inlays.tune(Game,zone) and Inlays.tuned(Game.s,zone),"Tune "+Inlays.NAMES[zone])


func _outfit_crossing()->bool:
	if not await _upgrade("bit",6) or not await _upgrade("rope",4) or not await _upgrade("armor",4) or not await _upgrade("drill",4):return false
	if _field_contracts() or (Strata.enabled(Game.s) and not relic_halls):
		if not await _hunt(118 if relic_route else 107):return false
	if not _focus(5):return false
	if not await _ruins(40,[16,22,26]):return false
	if not await _upgrade("bit",7):return false
	if (_field_contracts() or (Strata.enabled(Game.s) and not relic_halls)) and not await _hunt(107 if relic_route else 118):return false
	if not await _ruins(100,[20]):return false
	if not await _ruins(-80,[27]):return false
	if not await _ruins(20,[30,32]):return false
	var split:=Strata.enabled(Game.s) and not relic_halls and chapters and not relic_route
	for id in ["rope","oxygen","armor","drill","pack"]:
		if id=="armor" and split and not await _crossing(2):return false
		if id=="pack" and split:continue
		if not await _upgrade(id,4):return false
	return split or await _crossing(2)

# The reactor, return trip and oxygen research retain first call on
# supplies. Fit affordable permanent stages before spending on charges.
func _fittings(charge:=-1)->bool:
	if not Strata.enabled(Game.s):return true
	var keep:=4 if Kit.level(Game.s,"bit")<8 else 1
	for stage in [1,2]:
		for i in [0,1,2]:
			if not Game.Rig.ready(Game.s,i) or Game.Rig.rank(Game.s,i)+1!=stage:continue
			var bill:=Game.Rig.cost(Game.s,i)
			if Game.count("chip")<bill.chip+keep or Game.count("relic")<bill.relic+1 or Game.s.credits<bill.credits+1800:continue
			_note("rig",[str(i),false])
			if not _check(Game.Rig.build(Game,i),"Install "+Game.Rig.NAMES[i]):return false
			spent+=bill.credits
			print("RIG ",Game.s.day," · ",Game.Rig.NAMES[i]," ",stage," · ",bill)
	if charge>=0 and Game.Rig.rank(Game.s,charge)>0 and Game.Rig.power(Game.s)==-1 and Game.count("chip")>=keep+2 and Game.count("relic")>=2 and Game.count("crystal")>=11:
		_note("rig",[str(charge),true])
		if not _check(Game.Rig.boost(Game,charge),"Charge "+Game.Rig.NAMES[charge]):return false
		print("BOOST ",Game.s.day," · ",Game.Rig.NAMES[charge])
	return true


func _guardian()->bool:
	if not kitchen_route and not _field_contracts() and (not Strata.enabled(Game.s) or relic_halls) and not await _hunt(118 if relic_route else 107):return false
	if not await _hunt(115):return false
	if not await _hunt(144) or not await _fix():return false
	if not _check(Regions.home_clear(Game.s) and not Regions.needs_route(Game.s),"Ready after black-box repairs and three bearings"):return false
	return true

func _epilogue()->bool:
	if _field_contracts() and not await _chapter(6):return false
	if not await _upgrade("bit",8) or not _fittings(0) or not await _chapter(7):return false
	if (all_hands or all_trials) and (not _fittings(1) or not await _crossing(3)):return false
	if not _fittings() or not await _reserve() or not await _research():return false
	return _save()

func _campaign()->bool:
	if reef_resume:
		if not _check(reef and sections.first==7 and not sections.folder.is_empty(),"Start from the lower reef departure at boundary 7"):return false
	elif sections.first and not _check(sections.resume(self),"Load the recorded morning"):return false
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
				if not await _deep_gear():return false
				if chapters:
					if not await _chapter(4):return false
					if Strata.enabled(Game.s) and not relic_halls and not relic_route and not await _upgrade("pack",4):return false
					if convoy and relic_route and (not await _upgrade("jet",3) or not await _upgrade("bit",6)):return false
			5,6:
				if chapters:
					if stage==6 and not await _brace_for_rail():return false
					if not _fittings() or not await _chapter(stage):return false
					if stage==5 and not relic_route and not _focus(10):return false
					if stage==5 and convoy and relic_route and not await _outfit_crossing():return false
				elif stage==5:
					if not await _guardian() or not await _epilogue():return false
				else:
					if not await _jump():return false
			7:
				if not _fittings(2) or not await ReefInputs.voyage(self):return false
				if not _fittings() or not await ConvoyInputs.voyage(self) or not _fittings(2) or not await _guardian():return false
			8:
				if not await _epilogue():return false
			9:
				if not await _jump():return false
		if not _save():return false
		if not _check(sections.boundary(self,stage+1),"Same slot at stage "+str(stage+1)):return false
	return true

func _ready()->void:
	chapters="--chapters" in OS.get_cmdline_user_args()
	convoy="--convoy" in OS.get_cmdline_user_args()
	crossroads="--crossroads" in OS.get_cmdline_user_args()
	wilds="--wilds" in OS.get_cmdline_user_args()
	reef="--reef" in OS.get_cmdline_user_args()
	reef_resume="--from-reef-city" in OS.get_cmdline_user_args()
	all_hands="--all-hands" in OS.get_cmdline_user_args()
	all_trials="--all-trials" in OS.get_cmdline_user_args()
	kitchen_route="--kitchen-route" in OS.get_cmdline_user_args()
	relic_route="--relic-route" in OS.get_cmdline_user_args()
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	var original:=Game.storage.folder
	var previous:=Game.storage.previous
	Game.storage.previous=""
	Game.storage.folder="user://story-campaign-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var options:=(not reef or wilds) and (not wilds or crossroads) and (not crossroads or convoy) and (not convoy or chapters) and not (chapters and "--classic" in OS.get_cmdline_user_args())
	var passed:=_check(options and not (relic_route and kitchen_route) and not (all_hands and all_trials),"Choose one compatible route") and film.open(self) and sections.configure(film.recording,chapters)
	if passed:passed=await _campaign()
	if not await film.close():_check(false,film.error)
	if not passed and not failed:_check(false,"Campaign did not finish")
	if is_instance_valid(dive):dive.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	Game.storage.folder=original
	Game.storage.previous=previous
	await Sound.shutdown()
	print(("STORY PREVIEW" if film.preview or sections.first or sections.last!=sections.end else "STORY CAMPAIGN")+" · %d checks | %d failed"%[checks,failed])
	get_tree().quit(int(failed>0))
