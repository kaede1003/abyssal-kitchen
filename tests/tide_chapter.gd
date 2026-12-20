extends "res://tests/depth_events.gd"
const Drive=preload("res://tests/tide_chapter_inputs.gd")
const Chapters=preload("res://game/world/chapters.gd")
var seeds:=[0]
var timed:=false


func image(tag:String)->void:
	if shots.is_empty():return
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(tag+".png"))==OK,"Game capture "+tag)


func _recover(i:int)->void:
	var before:Dictionary=d.saga.parts[i].task.duplicate(true)
	d.sync_save()
	check(Chapters.valid(Game.s),"Well-formed mid-scene save")
	var wrong:=Game.s.duplicate()
	wrong.dive=Game.s.dive.duplicate(true)
	var damaged:Dictionary=wrong.dive.chapters[str(i)]
	damaged.returning=true
	check(not Chapters.valid(wrong),"Cannot award an unfinished scene")
	damaged.returning=false
	if i:damaged.mask=8
	else:damaged.drop=-4.
	check(not Chapters.valid(wrong),"Reject invalid pressure or pollen location")
	if not check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Read physical save from disk"):return
	d.free()
	mount()
	var restored:Dictionary=d.saga.parts[i].task
	if not check(before.size()==restored.size(),"Resume inventory of scene progress"):return
	for field in before:
		if before[field] is float:check(is_equal_approx(before[field],restored[field]),"Restored motion "+field)
		else:check(before[field]==restored[field],"Restored "+field)


func _reward(i:int,pick:int)->Dictionary:
	var items:Dictionary=Chapters.GIFTS[i][pick]
	var expected:={}
	for id in items:expected[id]=Game.count(id)+Game.count(id,true)+items[id]
	return expected


func route(i:int,pick:int,star:int)->void:
	if star:Game.new_game("endless",star)
	else:Game.new_game("story",42)
	Game.go("base")
	if i:
		Game.s.gear.rope=2
		Game.s.protection.bit=1
		# All story routes have bought the first jet by the kiln.
		Game.s.protection.jet=1
	var item:Dictionary=Chapters.manifest(Game.s)[i]
	item.pick=pick
	Game.s.site_x=item.x
	check(Game.start_dive(),"Launch")
	mount()
	if Game.s.weapon!="pulse":key(KEY_Q)
	var m=d.saga.parts[i]
	check(m.tip(d,m.anchor).is_empty() and not m.use(d,m.anchor),"Can't activate through fog")
	for t in 2000:
		if d.hp<=0:break
		if not d.cave.solid(item.x,item.y) and d.actor.distance_to(m.anchor)<15.:break
		d.advance(DT,0,true,false,Vector2.DOWN)
	if not check(d.hp>0 and m.close(d,m.anchor),"Reach "+str(m.anchor)+" from "+str(d.actor)):
		d.free()
		return
	var time:float=d.elapsed
	key(KEY_E)
	if not check(m.live(),"Start "+item.title):
		d.free()
		return
	var exercise:bool=not timed and star==0 and pick==0
	if exercise:
		check(m.tip(d,m.anchor).contains(m.site.title),"Hover while in view")
		check(not m.use(d,m.anchor) and m.task.phase==0,"No award by tapping E again")
		d.advance(DT,0,false,false,Vector2.RIGHT)
		check(m.task.phase==0,"Drilling away from the objective achieves nothing")
		check(m.valid(),"Fresh state accepted")
	var saved:=false
	var prior:=""
	var peak:=0.0
	for tick in 1800:
		if not m.live() or d.hp<=0:break
		var tag:=str(m.task.phase)+"-"+str(m.task.get("mask",m.task.get("cargo",0)))
		if trace and (prior!=tag or tick%60==0):
			print("STEP ",tick," ",tag," at ",d.actor-m.anchor," vel ",d.vel," f ",d.jet_fuel," rope ",d.rope.length/20," aim ",d.aim," drill ",d.drill_cell," ",m.task)
		if not shots.is_empty() and (prior!=tag or tick%90==0):await image("scene-%d-%d-%d"%[i,pick,tick])
		if exercise and not saved and m.task.phase==1:
			saved=true
			_recover(i)
			m=d.saga.parts[i]
			if i:
				key(KEY_E)
				check(m.task.mask==6 and m.task.phase==1,"Far blade and centre blade rotate together")
				key(KEY_E)
				check(m.task.mask==0 and m.task.phase==1,"Reversing the lever restores the original pattern")
			else:
				# Fall with the drill held to miss the pollen. A retry
				# must be possible without recalling or loading another day.
				for t in 90:
					if m.task.phase!=1:break
					d.advance(DT,0,true,false,Vector2.DOWN)
				check(m.task.phase==0 and m.task.cargo<0 and m.valid(),"Missed pollen resets in the same shaft")
		prior=tag
		# After missing the pollen, the return path crosses a flooded
		# lip. Swim-jump out instead of spending the starter tank there.
		if exercise and not i and m.task.cargo==0 and d.wet() and d.actor.y>=m.anchor.y and d.vel.y>=0.:
			key(KEY_SPACE)
		Drive.step(d,item)
		peak=maxf(peak,d.rope.length/20.)
	if check(m.task.get("returning",false) and m.task.choice==pick,"Completed at "+str(d.actor)+" hp "+str(d.hp)+" "+str(m.task)):
		var expected:=_reward(i,pick)
		if exercise:
			check(saved and m.valid(),"Resume to finish")
			d.sync_save()
			check(Chapters.valid(Game.s),"Finished scene pending safe extraction")
			var stock:Dictionary=Game.s.stock.duplicate()
			d.saga.land(Game,true)
			check(stock==Game.s.stock and not Chapters.manifest(Game.s)[i].done,"No bank when the expedition falls")
		var elapsed:float=d.elapsed
		key(KEY_R)
		key(KEY_ENTER)
		var delay:=0
		for t in 90:
			if Game.s.phase=="base":break
			d._physics_process(DT)
			delay+=1
		print("TIDE ",star," ",i," ",pick," ",snappedf(time,.01)," ",snappedf(elapsed-time,.01)," ",delay," ",snappedf(elapsed+DT*delay,.01)," ",snappedf(peak,.1)," ",d.hp)
		check(Game.s.phase=="base" and Chapters.manifest(Game.s)[i].done and Chapters.manifest(Game.s)[i].choice==pick,"Bank "+item.title)
		d.saga.land(Game,false)
		for id in expected:check(Game.count(id)==expected[id],"Reward delivered once "+id)
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://shallow-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg=="--timed":timed=true
		if arg.begins_with("--seed="):seeds=[arg.trim_prefix("--seed=").to_int()]
		if arg.begins_with("--only="):only=arg.trim_prefix("--only=")
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	for seed_id in seeds:
		for i in 2:
			if only!="" and only!=str(i):continue
			for k in 2:await route(i,k,seed_id)
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("TIDE CHAPTERS · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
