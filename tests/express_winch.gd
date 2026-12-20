extends "res://tests/beacon_run.gd"
## Drill and deliver over three days. Replay each morning with only the
## governor disconnected in the control arm. No teleport or terrain edits.
const Tow=preload("res://tests/tow_run_inputs.gd")
const Safety=preload("res://tests/express_winch_safety.gd")


func _prepare()->bool:
	Game.new_game("story",42)
	Game.go("base")
	Game.s.repaired=2
	Game.s.protection={"bit":7,"lamp":3,"rod":3,"shell":3,"mask":3}
	for id in Game.s.gear:Game.s.gear[id]=4
	Expedition.Arsenal.fit(Game.s,"pulse",[],3)
	Game.s.world.atlas.chapters={}
	for i in [5,6]:
		Game.s.world.atlas.chapters[str(i)]={"day":1,"choice":1}
		Game.Keepsakes.learn(Game.s,i,1)
	if not check(Game.move_district(Convoy.PORT),"Move to the train"):return false
	Game.s.site_x=Convoy.X
	return true


func _first_day()->bool:
	if not _prepare():return false
	if not check(Game.start_dive(),"New shaft"):return false
	mount()
	var first=d.convoy.part
	check(d.express.limit==0.,"No assisted travel before the first delivery")
	if not await descend(first):return false
	print("WINCH NEW ",snappedf(d.elapsed,.001)," HP ",d.hp)
	for tick in 2500:
		if d.convoy.stage!=0 or d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		Run.step(d,first.site,1)
	if not check(d.convoy.stage==1 and d.hp>0 and d.express.limit==0.,"Real transfer before leaving the shaft "+str(first.task)):return false
	return _rest(1)


func _shipyard()->bool:
	# Continue the actual assisted dive from the first station.
	var dock=d.convoy.part
	for tick in 2400:
		if d.hp<=0 or not d.card.is_empty():break
		if not d.cave.solid(dock.site.x,dock.site.y) and d.actor.distance_to(dock.anchor)<15.:break
		d.advance(DT,0,true,false,Vector2.DOWN)
	if not check(d.hp>0 and d.actor.distance_to(dock.anchor)<15.,"Reach the next station in the same shaft"):return false
	key(KEY_E)
	if not check(dock.live(),"Engage the hoist"):return false
	for tick in 2000:
		if d.convoy.stage!=1 or d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if trace and tick%240==0:print("WINCH TOW ",tick," ",d.actor," ",dock.task)
		Tow.step(d,dock.site,1)
	if not check(d.convoy.stage==2 and d.hp>0,"Reach the eastern berth "+str(dock.task)):return false
	return _rest(2)


func _rest(stage:int)->bool:
	key(KEY_R)
	key(KEY_ENTER)
	for i in 90:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	d.free()
	if not check(Game.s.phase=="base" and Game.s.evening and Convoy.logbook(Game.s).steps==([1] if stage==1 else [1,1]),"Receipt survives recall"):return false
	Game.start_dinner()
	Game.finish_dinner({})
	return check(Game.s.day==stage+1 and Game.storage.write(stage+1,Game.s,true),"Save next morning at the same winch")


func _repeat(stage:int,enable:bool)->float:
	if not check(Game.read_slot(stage+1) and not Game.storage.recovered and Game.start_dive(),"Read the same morning"):return INF
	mount()
	var base:Dictionary=Convoy.manifest(Game.s)[stage-1]
	var goal:=Vector2(base.x+.5,base.y+.5)*20.
	check(d.convoy.stage==stage and d.express.limit>0.,"Return along a previously completed route")
	print("WINCH LIMIT ",d.express.limit/20.)
	if not enable:d.express.limit=0.
	var best:=0.
	var overshoot:=false
	var bad_landing:=false
	var wake:=0
	var wet:=0
	var active:=0
	for i in 2200:
		if d.hp<=0 or not d.card.is_empty() or d.actor.distance_to(goal)<15.:break
		var old:Vector2=d.actor
		var prior:float=d.hp
		var velocity:float=d.vel.y
		if d.fauna.combat:wake+=1
		if d.wet():wet+=1
		d.advance(DT,0,true,false,Vector2.DOWN)
		if d.vel.y>202.:active+=1
		if trace and (i%36==0 or d.hp<prior or (d.vel.y>202.)!=(velocity>202.)):
			print("WINCH STEP ",i," depth ",d.depth," vel ",d.vel," limit ",d.express.limit," hp ",d.hp," attack ",d.fauna.combat," exposure ",d.exposure," fall ",d.fall_distance)
		if d.grounded and d.hp<prior:bad_landing=true
		if d.actor.y-old.y>10. or not d.rope.fits(d.actor):overshoot=true
		best=maxf(best,d.vel.y)
	var duration:float=d.elapsed
	print("WINCH REPEAT ",int(enable)," seconds ",snappedf(duration,.001)," peak ",best," velocity ",d.vel.y," HP ",d.hp," combat ",wake," wet ",wet," boosted ",active)
	check(not overshoot and d.actor.distance_to(goal)<15. and d.hp>0,"Reach the same endpoint without skipping a tile")
	check(d.vel.y<=202. and (best>202.)==enable,"Restore usual velocity before the earlier station")
	if enable:check(not bad_landing,"No additional fall impacts")
	if not enable or stage==2:d.free()
	return duration


func _measure(stage:int)->void:
	var regular:=_repeat(stage,false)
	var express:=_repeat(stage,true)
	check(express<regular,"Same route takes less time with the governor engaged")
	print("M9_REENTRY ",JSON.stringify({"stage":stage,"seed":42,"base":snappedf(regular,.001),"express":snappedf(express,.001)}))


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://winch-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	trace="--trace" in OS.get_cmdline_user_args()
	if "--safety-only" in OS.get_cmdline_user_args():
		if _prepare():Safety.run(self)
	elif await _first_day():
		_measure(1)
		if not failures and _shipyard():_measure(2)
		Safety.run(self)
	if is_instance_valid(d):d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("EXPRESS WINCH · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
