extends "res://tests/depth_events.gd"
const Story=preload("res://game/world/trench_chapter.gd")
const Driver=preload("res://tests/trench_chapter_inputs.gd")
const IDX:=7

func desc(site:Dictionary)->bool:
	var p:Vector2=d.center_of(Vector2i(site.x,site.y))
	for i in 7200:
		if d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		if not d.cave.solid(site.x,site.y) and d.actor.distance_to(p)<15:break
		var shot:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for foe in d.fauna.mobs:
				if not foe.wake or foe.kind=="boss" or foe.elite:continue
				if foe.p.distance_to(d.actor)<36 and d.fauna._target_visible(foe,foe.p):
					shot=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if shot.is_zero_approx() else Vector2.ZERO,shot)
		if trace and i%300==0:print("DIVE ",i," ",d.actor," ",d.exposure," ",d.oxygen," ",d.hp)
	print("REACH ",site.port," ",site.x," ",site.y," ",d.actor," hp ",d.hp," air ",d.oxygen," t ",d.elapsed)
	return check(d.actor.distance_to(p)<18. and d.hp>0,"Reach the original stove through ordinary terrain")

func _reload()->bool:
	d.sync_save()
	var before:Dictionary=d.saga.parts[IDX].task.duplicate(true)
	if not check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Persist live gear puzzle"):return false
	d.free()
	mount()
	return check(d.saga.parts[IDX].task==before,"Restored lights, packet and stove")


func _branch(site:Dictionary,choice:int)->void:
	var rig=d.saga.parts[IDX]
	var base:float=d.elapsed
	if not check(rig.tip(d,rig.anchor).contains(site.title),"Find submerged mechanical kitchen"):return
	check(rig.tip(d,rig.booth()).contains(site.title),"Mechanical owl links to the stove")
	check(not rig.use(d,rig.anchor+Vector2(96,0)),"No distant click")
	key(KEY_E)
	if not check(rig.task.has("stars") and rig.task.stars!=15,"Power the chronometer"):return
	var initial:Dictionary=rig.task.duplicate(true)
	key(KEY_E)
	rig.on_shot(d,Vector2.DOWN)
	rig.on_drill(d,Vector2.RIGHT,DT)
	check(rig.task==initial,"No solution by spamming the stove or firing through the lock")
	check(not Game.s.world.atlas.get("chapters",{}).has("7"),"No reward yet")
	if not _reload():return
	rig=d.saga.parts[IDX]
	var bad:=Game.s.duplicate(true)
	bad.dive.chapters["7"].stars=16
	check(not Game.storage._valid(bad),"Invalid state cannot be loaded")
	bad=Game.s.duplicate(true)
	bad.dive.chapters["7"].packet=1
	check(not Game.storage._valid(bad),"Skip the recipe")
	site=site.duplicate()
	site.choice=choice
	var visited:={}
	var restored:=false
	for i in 1500:
		rig=d.saga.parts[IDX]
		if rig.task.get("returning",false) or d.hp<=0:break
		if trace and i%30==0:print(choice," FRAME ",i," ",rig.task," pos ",rig.anchor-d.actor," vel ",d.vel)
		if not restored and (rig.task.stir==2 or (choice==0 and rig.task.packet==0)):
			if not _reload():return
			restored=true
			rig=d.saga.parts[IDX]
		if not shots.is_empty():
			var tag:=""
			if i==1:tag="arrival"
			elif i==49:tag="puzzle"
			elif rig.task.stars==15:tag="star"
			if rig.task.packet>=0:tag="prepared"
			elif rig.task.stir>0:tag="cook"
			elif rig.task.caught and rig.anchor.y-d.actor.y<35:tag="catch"
			if not tag.is_empty() and not visited.has(tag):
				visited[tag]=true
				await photo("branch-%d-"%choice+tag)
		Driver.step(d,site)
	if not check(rig.task.get("returning",false) and rig.task.get("choice")==choice and restored,"Select outcome %d and prepare at stove"%choice):return
	check(not d.saga.use(d),"Returning blocks additional sends")
	var elapsed:float=d.elapsed
	if not _reload():return
	d.saga.land(Game,true)
	check(not Game.s.world.atlas.get("chapters",{}).has("7"),"A fatal ascent cannot collect the reward")
	bad=Game.s.duplicate(true)
	bad.dive.chapters["7"].choice=1-choice
	check(not Game.storage._valid(bad),"Cannot change packet after sending")
	var before:=Game.count("yeast")+Game.count("yeast",true)
	var hp:float=d.hp
	var oxygen:float=d.oxygen
	key(KEY_R)
	key(KEY_ENTER)
	var back:=0
	for t in 100:
		if Game.s.phase=="base":break
		d._physics_process(DT)
		back+=1
	if not check(Game.s.phase=="base" and Game.s.world.atlas.get("chapters",{}).has("7"),"Bank at surface"):return
	check(Game.s.world.atlas.chapters["7"].choice==choice,"Carry selected memory to ship")
	check(Game.s.souvenirs.found["7"]==1<<choice,"The selected inscription is on the lunchbox")
	var earned:=Game.count("yeast")
	d.saga.land(Game,false)
	check(Game.count("yeast")==earned and earned==before+Game.Chapters.GIFTS[IDX][choice].yeast,"Credit once only")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and d.saga.manifest(Game.s)[IDX].done,"Persistent story branch")
	print("TRENCH_TIME ",site.port," ",site.x," ",site.y," ",choice," ",base," ",elapsed-base," ",back*DT," ",hp," ",oxygen)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://trench-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	var planet:=0
	var snap:=""
	var keep:=false
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg.begins_with("--planet="):planet=arg.trim_prefix("--planet=").to_int()
		if arg.begins_with("--load="):snap=arg.trim_prefix("--load=")
		if arg=="--keep":keep=true
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	for bits in 16:
		check(Driver.plan(bits)>=0,"A solution exists after every possible switch interaction")
	Game.new_game("endless" if planet else "story",planet)
	# Preserve the M16 straight-shaft save and its original controls.
	# The alternate layouts and blind inputs run in terminal_crosscut.
	Game.s.world.atlas.erase("gulf")
	Game.s.world.atlas.erase("crosscut")
	Game.go("base")
	Game.s.repaired=3
	Game.s.protection={"bit":8,"lamp":3,"rod":3,"mask":3,"shell":3}
	for k in Game.s.gear:Game.s.gear[k]=4
	Expedition.Arsenal.fit(Game.s,"pulse",[],3)
	var site:Dictionary=preload("res://game/world/chapters.gd").manifest(Game.s)[IDX]
	check(Game.move_district(site.port),"Berth")
	Game.s.site_x=site.x
	check(Game.start_dive(),"Launch")
	mount()
	check(d.saga.parts.has(IDX) and d.saga.tip(d,d.saga.parts[IDX].anchor).is_empty(),"Hidden before exploration")
	if not snap.is_empty() or desc(site):
		if snap.is_empty():
			d.sync_save()
			check(Game.storage.write(2,Game.s,true),"Cache first approach to compare both choices")
		else:check(DirAccess.copy_absolute(snap,ProjectSettings.globalize_path(Game.storage._path(2)))==OK,"Recorded dive")
		if keep:print("SLOT ",ProjectSettings.globalize_path(Game.storage._path(2)))
		for branch in 2:
			d.free()
			if not check(Game.read_slot(2) and not Game.storage.recovered,"Return to actual checkpoint"):break
			mount()
			await _branch(site,branch)
	if is_instance_valid(d):d.free()
	if not keep:
		for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
		DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("TRENCH · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
