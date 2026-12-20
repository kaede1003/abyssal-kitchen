extends "res://tests/depth_events.gd"
## First-repair equipment and ordinary winch controls. Only progression
## before this dive is a fixture. Captures branch timings and live saves.
const Steps=preload("res://tests/wild_shoal_inputs.gd")
const Bio=preload("res://game/world/biosphere.gd")
var seed_id:=0
var timed:=false
var first_only:=false
var observed:={}


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://shoal-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg=="--timed":timed=true
		if arg=="--first":first_only=true
		if arg=="--hunter":
			for star in range(42,78):
				if Bio.variant_for({"seed_id":star,"world":{"atlas":{"required":false}}},1)==2:
					seed_id=star
					break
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
	print("SHOAL · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))


func _reach()->bool:
	Game.new_game("endless" if seed_id else "story",seed_id)
	Game.go("base")
	Game.s.repaired=1
	Game.s.protection={"bit":2,"mask":1,"rod":0,"lamp":1,"shell":0}
	for k in Game.s.gear:Game.s.gear[k]=2
	Expedition.Arsenal.fit(Game.s,"pulse",[],1)
	var site:Dictionary=Bio.manifest(Game.s)[1]
	if not check(Game.move_district(site.port),"Travel"):return false
	Game.s.site_x=site.x
	if not check(Game.start_dive(),"Dive"):return false
	mount()
	var p:Vector2=d.wilds.parts[1].anchor
	check(not d.wilds.use(d,p) and d.wilds.tip(d,p)=="","Hidden before descent")
	for i in 3600:
		if d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if not d.cave.solid(site.x,site.y) and d.actor.distance_to(p)<15:break
		var shot:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for m in d.fauna.mobs:
				if m.kind!="boss" and m.wake and m.p.distance_to(d.actor)<40 and d.fauna._target_visible(m,m.p):
					shot=d.actor.direction_to(m.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if shot.is_zero_approx() else Vector2.ZERO,shot)
	print("REACH ",seed_id," variant ",site.variant," ",d.actor," hp ",d.hp," t ",d.elapsed)
	if not check(d.actor.distance_to(p)<15. and d.hp>0,"Reach 38 m from winch"):return false
	d.sync_save()
	return check(Game.storage.write(2,Game.s,true),"Keep actual approach")


func _restore()->bool:
	d.sync_save()
	var current:Dictionary=d.wilds.parts[1].task.duplicate(true)
	if not check(Bio.valid(Game.s),"Valid fish positions"):return false
	for delta in [{"phase":14},{"west":0},{"height":12},{"side":2},{"banked":8},{"swimmers":[[-3,0]]},{"hunter":-1.}]:
		var s:=Game.s.duplicate()
		s.dive=Game.s.dive.duplicate(true)
		s.dive.wilds["1"]=current.merged(delta,true)
		check(not Bio.valid(s),"Reject invalid task "+str(delta))
	if not check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Persist progress"):return false
	d.free()
	mount()
	var after:Dictionary=d.wilds.parts[1].task
	if not check(after.size()==current.size() and after.phase==current.phase and current.swimmers.size()==after.swimmers.size(),"Restore migration"):return false
	for i in current.swimmers.size():
		for k in 2:check(is_equal_approx(current.swimmers[i][k],after.swimmers[i][k]),"Same individual motion")
	return true


func _run(pick:int)->void:
	if not check(Game.read_slot(2) and not Game.storage.recovered,"Restore arrival"):return
	mount()
	var rig=d.wilds.parts[1]
	var row:Dictionary=rig.site.duplicate()
	row.pick=pick
	check(d.wilds.tip(d,rig.anchor).contains(row.title),"Hover instruction")
	check(not d.wilds.use(d,rig.anchor+Vector2.RIGHT*44),"No remote click")
	key(KEY_E)
	if not check(rig.live(),"Activate"):return
	key(KEY_E)
	key(KEY_L)
	check(rig.task.banked==0 and rig.task.side==0 and not rig.task.returning,"Cannot bypass both nests")
	print("PLAN ",rig.task)
	var start:float=d.elapsed
	var visited:={}
	var reloads:={}
	for i in 2500:
		if not rig.live() or d.hp<=0 or not d.card.is_empty():break
		var t:Dictionary=rig.task
		var state:=str(t.phase)+":"+str(t.banked)+":"+str(t.side)
		if not visited.has(state):visited[state]=i
		if trace and i%60==0:print("SHOAL STEP ",i," ",state," pos ",d.actor-rig.anchor," v ",d.vel," fish ",rig.head()," hunter ",t.hunter," hp ",d.hp," cut ",d.drill_cell," jet ",d.jet_fuel," rope ",d.rope.length*.05," block ",rig.blocked(d,1)," near ",rig.near(d,rig.nest(1)))
		if not timed and not t.swimmers.is_empty() and not reloads.has(t.phase) and rig.head()>25.:
			reloads[t.phase]=true
			if not _restore():return
			rig=d.wilds.parts[1]
		if not shots.is_empty():
			var label:=""
			if i==0:label="arrival"
			if t.hunter>0:label="hunter"
			if rig.head()>50.:label="swim-"+str(t.phase)+"-"+str(t.banked)
			if t.phase==rig.HARBOUR:label="shoal"
			if label!="" and not observed.has(label):
				observed[label]=true
				await photo(label)
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		Steps.step(d,row)
	if not check(rig.task.returning and rig.task.get("choice")==pick and d.hp>0,"Guide both shoals home "+str([rig.task,d.actor,d.hp])):return
	if not timed:
		check(reloads.size()==2,"Restore tributary and dive fish")
		if not _restore():return
		d.wilds.land(Game,true)
		check(not Bio.manifest(Game.s)[1].done,"Death forfeits catch")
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
	check(Game.s.phase=="base" and Bio.manifest(Game.s)[1].choice==pick,"Correct receipt")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and Bio.manifest(Game.s)[1].done,"Return persistent")
	print("SHOAL RESULT ",seed_id," ",row.variant," ",pick," ",roundi(start/DT)," ",roundi((peak-start)/DT)," ",back," ",snappedf(peak+back*DT,.01)," ",roundi(hp)," ",roundi(air)," ",visited)


func photo(name:String)->void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(name+".png"))==OK,"Capture "+name)
