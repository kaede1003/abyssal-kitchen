extends "res://tests/depth_events.gd"
const Driver=preload("res://tests/wild_crown_inputs.gd")
var star:=42
var saved_frames:={}
var pair:=true
var pick:=0


func _frame(label:String)->void:
	if shots.is_empty() or saved_frames.has(label):return
	saved_frames[label]=true
	for i in 3:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(label+".png"))==OK,"Capture "+label)


func _hunt(site:Dictionary,branch:int)->void:
	site.pick=branch
	var h=d.wilds.parts[3]
	var start:float=d.elapsed
	var hp:float=d.hp
	var last:=""
	var phases:={}
	var tested:=false
	var hits:=0
	var saved_hive:=false
	for tick in 2100:
		if d.hp<=0 or not h.active():break
		var m:Dictionary=h.task
		if m.phase!=last:
			last=m.phase
			print("PHASE ",last," at ",snappedf(d.elapsed-start,.001)," local ",d.actor-h.base()," hp ",d.hp," enemy ",m.crown+m.sac)
			phases[last]=true
		if trace and tick%30==0:print(tick," ",m.phase," xy ",d.actor-h.base()," side ",m.side," nest ",h.nest()-h.base()," hp ",m.crown," ",m.sac," air ",snappedf(d.oxygen,1.)," drone ",d.hp," vel ",d.vel)
		if not shots.is_empty() and not saved_frames.has(last) and last in ["beetles","pounce","break","quill","sac","feed","carry"] and (m.clock>.27 or last=="carry"):
			await _frame(last)
		var was:int=m.crown+m.sac
		# First branch keeps the sustained-fire route. On the second,
		# leave the nest and physically get between the hunter and bees.
		if branch!=pick and m.phase=="feed" and not saved_hive:
			d.advance(DT,-m.side)
			if m.get("rescued",false):
				saved_hive=true
				check(h.valid() and m.phase=="sac" and m.sac==was,"Guarding the root cancels healing")
				d.sync_save()
				check(Game.storage.write(2,Game.s,true),"Save bee rescue")
		elif m.get("rescued",false):
			# Keep the pilot at the root until the seed pod actually drops.
			d.advance(DT,0,false,false,Vector2.ZERO,d.actor.direction_to(h.weak()))
		else:
			Driver.step(d,site)
		if not shots.is_empty() and m.get("rescued",false) and m.clock>.16:await _frame("rescue")
		if m.crown+m.sac<was:hits+=1
		if branch==pick and not tested and m.phase=="break" and hits>0:
			tested=true
			check(d.hud._has_boss() and d.hud._opponent.get("hunt")=="crown","Single meter")
			var prior:Dictionary=m.duplicate(true)
			d.wilds.on_shot(d,d.actor.direction_to(h.weak()),.01)
			check(m==prior,"A short ray cannot hit")
			d.sync_save()
			if not check(Game.storage.write(2,Game.s,true) and Game.read_slot(2) and not Game.storage.recovered,"Save fight"):return
			d.free()
			mount()
			h=d.wilds.parts[3]
			if not check(h.task.size()==prior.size(),"Same stage fields"):return
			for field in prior:
				var equal:bool=is_equal_approx(h.task[field],prior[field]) if prior[field] is float else h.task[field]==prior[field]
				if not check(equal,"Same stage field "+field+" "+str(h.task[field])+" / "+str(prior[field])):return
	print("CROWN ",star," variant ",site.variant," pick ",branch," elapsed ",snappedf(d.elapsed-start,.001)," site ",snappedf(d.elapsed,.001)," lost ",hp-d.hp," hits ",hits," task ",h.task)
	if not check(h.task.get("returning",false) and h.task.choice==branch and d.hp>0,"Resolved by player"):return
	if branch!=pick:check(saved_hive,"Protect the bees by movement alone")
	check(phases.has_all(["trail","beetles","pounce","break","quill","sac","feed","pod","carry"]),"All physical stages")
	check((site.variant==1)==phases.has("moth") and (site.variant==2)==phases.has("return"),"Planet behavior")
	d.wilds.land(Game,true)
	check(not Game.s.world.atlas.get("wilds",{}).has("3"),"Death forfeits")
	key(KEY_R)
	key(KEY_ENTER)
	for i in 100:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	check(Game.s.phase=="base" and Game.s.world.atlas.get("wilds",{}).get("3",{}).get("choice")==branch,"Safe return")
	check(Game.storage.write(2,Game.s,true) and Game.read_slot(2),"Banked state")


func _launch()->void:
	if star==42:Game.new_game("story")
	else:Game.new_game("endless",star)
	Game.go("base")
	Game.s.repaired=2
	Game.s.protection={"bit":5,"mask":3,"lamp":3,"rod":3,"shell":3,"jet":3}
	for k in Game.s.gear:Game.s.gear[k]=3
	Game.s.gear.rope=4
	Game.Arsenal.fit(Game.s,"pulse",[],3)
	var site:Dictionary=Game.Biosphere.manifest(Game.s)[3]
	if not check(Game.move_district(site.port),"Visit port"):return
	Game.s.site_x=site.x
	if not check(Game.start_dive(),"Winch departs"):return
	mount()
	var h=d.wilds.parts[3]
	if not check(not h.active(),"No remote encounter"):return
	for i in 4800:
		if d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		if h.active():break
		var aim:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for foe in d.fauna.mobs:
				if foe.kind!="boss" and foe.wake and foe.p.distance_to(d.actor)<40 and d.fauna._target_visible(foe,foe.p):
					aim=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if aim.is_zero_approx() else Vector2.ZERO,aim)
	print("SHAFT ",star," ",d.actor," marker ",h.anchor," hp ",d.hp," approach ",d.elapsed," task ",h.task)
	if not check(h.active() and d.hp>0 and d.actor.distance_to(h.anchor)<=30.,"Automatic dock"):return
	d.sync_save()
	if not check(Game.storage.write(1,Game.s,true),"Real fork checkpoint"):return
	await _hunt(site,pick)
	if pair:
		d.free()
		if not check(Game.read_slot(1) and not Game.storage.recovered,"Reload choice"):return
		mount()
		await _hunt(site,1-pick)


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://crown-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):star=arg.trim_prefix("--seed=").to_int()
		if arg=="--trace":trace=true
		if arg=="--single":pair=false
		if arg=="--fresh":pick=1
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	await _launch()
	if is_instance_valid(d):d.free()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("WILD CROWN · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
