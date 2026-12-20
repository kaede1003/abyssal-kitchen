extends "res://tests/depth_events.gd"
## Set prior equipment only. From the well to the kiln and home, these are
## ordinary movement, aimed tools, shots, lantern and return commands.
const Steps=preload("res://tests/reef_kiln_inputs.gd")
var seed_id:=42
var timed:=false
var first_only:=false
var observed:={}


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://kiln-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg=="--timed":timed=true
		if arg=="--first":first_only=true
		if arg.begins_with("--seed="):seed_id=arg.trim_prefix("--seed=").to_int()
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	if _reach():
		for k in (1 if first_only else 2):
			if is_instance_valid(d):d.free()
			await _run(k)
	if is_instance_valid(d):d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("KILN · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))


func _reach()->bool:
	Game.new_game("story" if seed_id==42 else "endless",seed_id)
	Game.go("base")
	Game.s.repaired=2
	Game.s.protection={"bit":7,"mask":3,"rod":3,"lamp":3,"shell":3,"jet":3}
	for k in Game.s.gear:Game.s.gear[k]=4
	Expedition.Arsenal.fit(Game.s,"pulse",[],3)
	var site:Dictionary=Game.Reef.manifest(Game.s)[1]
	if not check(Game.move_district(site.port),"Travel"):return false
	Game.s.site_x=site.x
	if not check(Game.start_dive(),"Dive"):return false
	mount()
	var rig=d.reef.parts[1]
	check(not d.reef.use(d,rig.anchor) and d.reef.tip(d,rig.anchor)=="","Hidden before descent")
	for i in 4800:
		if d.hp<=0 or not d.card.is_empty() or rig.live():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		var shot:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for m in d.fauna.mobs:
				if m.kind!="boss" and m.wake and m.p.distance_to(d.actor)<40 and d.fauna._target_visible(m,m.p):
					shot=d.actor.direction_to(m.p)
					break
		var steer:=signi(roundi(rig.anchor.x-d.actor.x)) if absf(rig.anchor.x-d.actor.x)>5. else 0
		d.advance(DT,steer,true,false,Vector2.DOWN if shot.is_zero_approx() else Vector2.ZERO,shot)
	print("REACH ",seed_id," variant ",site.variant," ",d.actor," hp ",d.hp," t ",d.elapsed," ",rig.task)
	if not check(rig.live() and d.actor.distance_to(rig.anchor)<33. and d.hp>0,"Reach kiln from winch"):return false
	d.sync_save()
	return check(Game.storage.write(2,Game.s,true),"Keep actual approach")


func _restore()->bool:
	d.sync_save()
	var current:Dictionary=d.reef.parts[1].task.duplicate(true)
	if not check(Game.Reef.valid(Game.s),"Valid kiln state"):return false
	for delta in [{"feed":4},{"variant":1-current.variant},{"hot":-1.},{"cold":5000.},{"shape":1.01},{"low":8},{"flow":1.}]:
		var s:=Game.s.duplicate()
		s.dive=Game.s.dive.duplicate(true)
		s.dive.reef["1"]=current.merged(delta,true)
		check(not Game.Reef.valid(s),"Reject invalid kiln "+str(delta))
	if not check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Persist progress"):return false
	d.free()
	mount()
	var restored:Dictionary=d.reef.parts[1].task
	for k in current:
		if current[k] is float:check(is_equal_approx(current[k],restored[k]),"Continue "+k)
		else:check(current[k]==restored[k],"Keep "+k)
	return true


func _run(pick:int)->void:
	if not check(Game.read_slot(2) and not Game.storage.recovered,"Restore arrival"):return
	mount()
	var rig=d.reef.parts[1]
	var row:Dictionary=rig.site.duplicate()
	row.pick=pick
	if not check(rig.live(),"Activate"):return
	check(not d.reef.use(d,rig.anchor+Vector2.RIGHT*44),"No remote click")
	key(KEY_E)
	key(KEY_L)
	check(not rig.task.valve and rig.task.shape==0. and rig.task.flow==0.,"Cold clay cannot be fired")
	var start:float=d.elapsed
	var visited:={}
	var reloads:={}
	for i in 2500:
		if not rig.live() or d.hp<=0 or not d.card.is_empty():break
		var t:Dictionary=rig.task
		var state:=str(t.feed)+" "+str(rig.primed())+" "+str(rig.workable())+" "+str(t.flow>0.)
		if not visited.has(state):visited[state]=i
		if trace and i%60==0:print("KILN STEP ",i," ",state," pos ",d.actor-rig.anchor," v ",d.vel," hp ",d.hp," cut ",d.drill_cell," jet ",d.jet_fuel," fronts ",t.hot," ",t.cold," heat ",t.heat," shape ",t.shape)
		if not timed:
			var slot:=""
			if t.feed in [1,2] and maxf(t.hot,t.cold)>50.:slot="pipe"
			if absf(t.shape)>.35 and absf(t.shape)<.8:slot="wheel"
			if t.flow>.2:slot="steam"
			if slot!="" and not reloads.has(slot):
				reloads[slot]=true
				if slot=="wheel":
					key(KEY_L)
					check(t.flow==0.,"Cannot temper incomplete clay")
				if not _restore():return
				rig=d.reef.parts[1]
		if not shots.is_empty():
			var label:=""
			if i==0:label="arrival"
			if rig.near(d,rig.head(0),54.) and not rig.opened(0):label="cap"
			if rig.near(d,rig.head(1),70.) and not rig.opened(1):label="lens"
			if t.hot>80. and t.hot<130.:label="pipe"
			if rig.feeding(d) and t.heat>.43:label="forge"
			if absf(t.shape)>.85 and t.flow==0.:label="shape"+str(pick)
			if t.flow>.2:label="steam"+str(pick)
			if label!="" and not observed.has(label):
				observed[label]=true
				await photo(label)
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		Steps.step(d,row)
	if not check(rig.task.returning and rig.task.get("choice")==pick and d.hp>0,"Fire ceramic "+str([rig.task,d.actor,d.hp])):return
	if not shots.is_empty():await photo("result"+str(pick))
	if not timed:
		check(reloads.size()==3,"Save and restore three dynamic phases")
		if not _restore():return
		d.reef.land(Game,true)
		check(not Game.Reef.manifest(Game.s)[1].done,"Death forfeits fired ceramic")
	var peak:float=d.elapsed
	var hp:float=d.hp
	var air:float=d.oxygen
	key(KEY_R)
	key(KEY_ENTER)
	var back:=0
	for i in 100:
		if Game.s.phase=="base":break
		d._physics_process(DT)
		back+=1
	check(Game.s.phase=="base" and Game.Reef.manifest(Game.s)[1].choice==pick,"Correct receipt")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and Game.Reef.manifest(Game.s)[2].open,"Return unlocks city")
	print("KILN RESULT ",seed_id," ",row.variant," ",pick," ",roundi(start/DT)," ",roundi((peak-start)/DT)," ",back," ",snappedf(peak+back*DT,.01)," ",roundi(hp)," ",roundi(air)," ",visited)


func photo(name:String)->void:
	# The test normally advances many physics steps per rendered frame.
	# Allow the standard damage tween to play before a still.
	if is_instance_valid(d.flash) and d.flash.modulate.a>.01:
		for frame in 17:await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(name+".png"))==OK,"Capture "+name)
