extends Node
## Real drills, rope, timing and weapon inputs. Advanced equipment isolates
## the interactions from the cost of unlocking the deep strata.
const Pilot=preload("res://tests/depth_events_inputs.gd")
const Events=preload("res://game/world/depth_events.gd")
const Expedition=preload("res://game/world/expedition.gd")
const DT:=1.0/60
var d
var checks:=0
var failures:=0
var shots:=""
var only:=""
var trace:=false
var regional:=false


func check(ok:bool,why:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)
	return ok


func key(code:Key)->void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=code
	d._unhandled_input(e)


func mount()->void:
	d=Expedition.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)


func read_back()->void:
	var before:Dictionary=d.depth_events.task.duplicate(true)
	d.sync_save()
	if not check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Read task save"):return
	d.free()
	mount()
	var after:Dictionary=d.depth_events.task
	if not check(after.size()==before.size(),"Same progress structure"):return
	for k in before:
		if before[k] is float:check(is_equal_approx(before[k],after[k]),"Restore time and motion "+k)
		else:check(after[k]==before[k],"Resume same step "+k)


func photo(name:String)->void:
	if shots.is_empty():return
	for frame in 19:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(name+".png"))==OK,"Photograph "+name)


func approach(item:Dictionary)->bool:
	var target:=Events.cell(item)
	var p:Vector2=d.center_of(target)
	var events=d.depth_events
	check(events.tip(d,p).is_empty() and not events.use(d,p),"A hidden event cannot be used through fog")
	for i in 5400:
		if d.hp<=0:break
		if d.hp<d.hp_max*.4:key(KEY_1)
		if d.oxygen<24:key(KEY_2)
		if not d.cave.solid(item.x,item.y) and d.actor.distance_to(p)<15.0:break
		var shot:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for foe in d.fauna.mobs:
				if not foe.wake or foe.kind=="boss" or foe.elite:continue
				if foe.p.distance_to(d.actor)<36 and d.fauna._target_visible(foe,foe.p):
					shot=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if shot.is_zero_approx() else Vector2.ZERO,shot)
	print("Arrival ",item.id," at ",d.actor," hp ",d.hp," air ",d.oxygen," ",d.exposure," ",d.death_cause)
	if not check(d.actor.distance_to(p)<18 and d.hp>0,"Reach "+item.id+" "+str(target)+" from "+str(d.actor)):return false
	check(events.tip(d,p).contains(item.title),"Visible commission")
	key(KEY_E)
	return check(events.task.get("id","")==item.id,"E starts "+item.id+" near "+str(d.actor))


func example(item:Dictionary,planet:=0)->void:
	if planet:
		Game.new_game("endless",planet)
		print("Regional ",item.title," · ",planet," ",item.clue)
	else:Game.new_game("story",42)
	# Regression for the short M16 layouts retained by old saves.
	Game.s.world.atlas.erase("gulf")
	Game.s.world.atlas.erase("crosscut")
	Game.go("base")
	Game.s.site_x=item.shaft
	Game.s.protection={"bit":8,"lamp":3,"rod":3,"shell":3,"mask":3}
	for id in Game.s.gear:Game.s.gear[id]=4
	check(Game.start_dive(),"Deploy")
	mount()
	if not approach(item):
		d.free()
		return
	var id:String=item.id
	if id=="tune" and not planet:
		key(KEY_E)
		check(d.depth_events.task.stage==0 and d.depth_events.task.get("seals",[]).size()==3,"Central bell pulses guidance without auto-solving seals")
	if id=="cargo":
		for _f in 30:
			if d.depth_events.task.is_empty():break
			d.advance(DT,0,false,false,Vector2.ZERO,Vector2.RIGHT)
		check(d.depth_events.task.is_empty() and not Game.s.world.get("expeditions",{}).has(id),"Fracture is retryable")
		for i in 24:d.advance(DT,0,false,d.actor.y>d.center_of(Events.cell(item)).y+10)
		key(KEY_E)
		if not check(d.depth_events.task.get("id","")==id,"Retry cargo"):
			d.free()
			return
	if id in ["tune","jet","lens"]:read_back()
	var photo_at:={"rescue":27,"tune":60,"fossil":4,"pollinate":57,"forge":10,"jet":21,"cargo":38,"lens":2}
	for n in 1000:
		if d.depth_events.task.is_empty() or d.hp<=0:break
		Pilot.step(d,item)
		if n==photo_at[id]:await photo(id)
		if trace and n%60==0:print(id," ",n," actor ",d.actor," hp ",d.hp," task ",d.depth_events.task)
	var mark:Dictionary=Game.s.world.get("expeditions",{})
	if not check(mark.get(id,-1)==Game.s.day and d.depth_events.task.is_empty(),"Complete "+id+" on site"):
		print("Interrupted ",id," ",d.actor," ",d.depth_events.task," ",d.card)
		d.free()
		return
	check(d.hp>0 and d.depth_events.current.is_empty(),"Clean completion")
	var inventory:Dictionary=Game.s.bag.duplicate(true)
	check(not d.depth_events.use(d,d.center_of(Events.cell(item))) and Game.s.bag==inventory,"No repeat prize")
	read_back()
	check(Game.s.world.expeditions.has(id),"Record persists")
	check(not d.depth_events.use(d,d.center_of(Events.cell(item))) and Game.s.bag==inventory,"No reload prize")
	d.free()


func matrix()->void:
	var guide:={}
	var signatures:={}
	for i in range(1,151):
		var s:={"mode":"endless","seed_id":i,"world":{"journey":true,"law_seed":i}}
		var rows:=Events.entries(s)
		var ids:={}
		var shafts:={}
		for item in rows:
			ids[item.id]=true
			shafts[item.shaft]=true
		check(ids.size()==8 and shafts.size()==8,"Every entry has its own real winch")
		check(rows==Events.entries(s),"Stable set on revisit")
		var signature:=[]
		for item in rows:signature.append([item.id,item.title,item.shaft])
		signatures[hash(signature)]=true
		for pick in rows:
			check(int(pick.kind/2)==int(Events.DEPTHS.find(pick.y)/2),"No deep activity at a shallow winch")
			if pick.native and not guide.has(pick.id):guide[pick.id]=[pick,i]
	check(signatures.size()==150,"Distinct local guides")
	check(guide.size()==6,"All regional variants available at intended depths")
	if regional:
		for id in guide:
			if only.is_empty() or only==id:await example(guide[id][0],guide[id][1])


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://commissions-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg=="--native":regional=true
		if arg.begins_with("--only="):only=arg.trim_prefix("--only=")
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	if not regional:
		Game.new_game("story",42)
		var rows:=Events.entries(Game.s)
		check(rows.size()==8,"Active story chapter")
		for item in rows:
			if only.is_empty() or only==item.id:await example(item)
	await matrix()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("DEPTH EVENTS · %d checks | %d failed"%[checks,failures])
	get_tree().quit(int(failures>0))
