extends "res://tests/depth_events.gd"
const Inputs=preload("res://tests/wild_root_inputs.gd")
const Wilds=preload("res://game/world/biosphere.gd")
var planet:=0
var timed:=false


func _resume()->void:
	d.sync_save()
	var before:Dictionary=d.wilds.parts[0].task.duplicate(true)
	check(Wilds.valid(Game.s),"Valid task in save")
	for wrong in [{"returning":true,"choice":1},{"arm":0},{"rise":1},{"flags":9},{"bee":INF},{"upper":1000},{"lower":-1}]:
		var bad:Dictionary=Game.s.duplicate()
		bad.dive=Game.s.dive.duplicate(true)
		bad.dive.wilds["0"].merge(wrong,true)
		check(not Wilds.valid(bad),"Reject broken growth "+str(wrong))
	if not check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Save the living colony"):return
	d.free()
	mount()
	var after:Dictionary=d.wilds.parts[0].task
	for k in before:
		if before[k] is float:check(is_equal_approx(before[k],after[k]),"Resume "+k)
		else:check(before[k]==after[k],"Restore "+k)


func _capture(tag:String)->void:
	if shots.is_empty():return
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(tag+".png"))==OK,"Capture "+tag)


func _route(pick:int)->void:
	Game.new_game("endless" if planet else "story",planet if planet else 42)
	Game.go("base")
	var site:Dictionary=Wilds.manifest(Game.s)[0]
	site.pick=pick
	Game.s.site_x=site.x
	if not check(Game.start_dive(),"Legal well"):return
	mount()
	var v=d.wilds.parts[0]
	check(not v.use(d,v.anchor) and v.tip(d,v.anchor).is_empty(),"No activation through rock")
	for i in 800:
		if d.hp<=0:break
		if not d.cave.solid(site.x,site.y) and d.actor.distance_to(v.anchor)<15.:break
		d.advance(DT,0,true,false,Vector2.DOWN)
	print("ROOT ARRIVE ",planet," ",pick," ",site.variant," ",d.actor," ",d.elapsed," HP ",d.hp)
	key(KEY_E)
	if not check(v.live(),"Start at mushroom bed"):
		d.free()
		return
	check(not v.use(d,v.anchor),"Repeated E cannot grow a crop")
	check(not v.use(d,v.point(v.span(),false)),"No remote harvesting")
	var start:float=d.elapsed
	var saved:=false
	var entries:={}
	var rope:=0.
	var label:=""
	for tick in 1900:
		if not v.live() or d.hp<=0 or not d.card.is_empty():break
		var tag:=str(v.task.phase)+"."+str(v.task.flags)
		if tag!=label or tick%90==0:
			if trace:print("ROOT STEP ",tick," ",tag," pos ",d.actor-v.anchor," vel ",d.vel," jet ",d.jet_fuel," drill ",d.drill_cell," ",v.task," growth ",v.branch,"/",v.crown," ",d.exposure," hp ",d.hp)
			if tag!=label:
				entries[tag]=tick
				check(v.valid(),"Valid state "+tag)
				label=tag
		if not shots.is_empty() and (tick%45==18 or v.task.phase==v.RIPE and entries[tag]==tick):await _capture("seed%d-%03d"%[planet,tick])
		if not timed and not saved and pick==0 and v.task.phase==v.NURSE and v.task.flags==1 and (site.variant!=1 or v.task.bee>30.):
			saved=true
			_resume()
			v=d.wilds.parts[0]
		Inputs.step(d,site)
		rope=maxf(rope,d.rope.length/20.)
	if check(d.hp>0 and v.task.get("returning",false) and v.task.choice==pick,"Finish "+str(v.task)+" "+str(d.actor-v.anchor)):
		print("ROOT ",JSON.stringify({"seed":planet if planet else 42,"variant":site.variant,"choice":pick,"approach":snappedf(start,.001),"active":snappedf(d.elapsed-start,.001),"hp":d.hp,"rope":snappedf(rope,.01),"steps":entries}))
		if not timed and pick==0:check(saved,"Live reload was exercised")
		check(v.valid(),"Valid receipt pending safe surface return")
		var expected:={}
		for id in Wilds.GIFTS[0]:expected[id]=Game.count(id)+Game.count(id,true)+Wilds.GIFTS[0][id]
		d.wilds.land(Game,true)
		check(not Wilds.manifest(Game.s)[0].done,"Clone loses the harvest")
		key(KEY_R)
		key(KEY_ENTER)
		for i in 100:
			if Game.s.phase=="base":break
			d._physics_process(DT)
		check(Game.s.phase=="base" and Wilds.manifest(Game.s)[0].choice==pick,"Receipt")
		d.wilds.land(Game,false)
		for id in expected:check(Game.count(id)==expected[id],"Exactly one gift "+id)
		check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and Wilds.manifest(Game.s)[0].done,"One crop per planet")
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://wild-root-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg=="--timed":timed=true
		if arg.begins_with("--seed="):planet=arg.trim_prefix("--seed=").to_int()
		if arg.begins_with("--only="):only=arg.trim_prefix("--only=")
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	for i in 2:
		if only.is_empty() or only==str(i):await _route(i)
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("WILD ROOT · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
