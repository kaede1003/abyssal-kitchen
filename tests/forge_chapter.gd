extends "res://tests/depth_events.gd"
const ControlPilot=preload("res://tests/forge_chapter_inputs.gd")
const Chapters=preload("res://game/world/chapters.gd")
var seed_id:=0
var grade:=3
var high:=false
var idle:=false
var snaps:={}
var retreat:=false
var frames:=""
var frame_index:=0


func capture()->void:
	await RenderingServer.frame_post_draw
	var path:=frames.path_join("%05d.jpg"%frame_index)
	check(get_viewport().get_texture().get_image().save_jpg(path,.97)==OK,"Duel capture")
	frame_index+=1


func photo(label:String)->void:
	if shots.is_empty():return
	for frame in 3:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(label+".png"))==OK,"Photograph "+label)


func fire()->void:
	if seed_id:Game.new_game("endless",seed_id)
	else:Game.new_game("story")
	Game.go("base")
	Game.s.repaired=2
	Game.s.protection={"bit":5 if grade==3 else 7,"mask":3,"lamp":3,"rod":3,"shell":3}
	for k in Game.s.gear:Game.s.gear[k]=grade
	Game.Arsenal.fit(Game.s,"pulse",[],3)
	var row:Dictionary=Chapters.manifest(Game.s)[4]
	check(Game.move_district(row.port),"Reach field")
	Game.s.site_x=row.x
	check(Game.start_dive(),"Legal winch")
	mount()
	var marker:Vector2=d.saga.parts[4].anchor
	check(not d.saga.use(d,marker),"Cannot wake through fog")
	for i in 4600:
		if d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		if not d.cave.solid(row.x,row.y) and d.actor.distance_to(marker)<15:break
		var aim:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for foe in d.fauna.mobs:
				if foe.kind!="boss" and foe.wake and foe.p.distance_to(d.actor)<40 and d.fauna._target_visible(foe,foe.p):
					aim=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if aim.is_zero_approx() else Vector2.ZERO,aim)
	print("SHAFT ",seed_id," ",grade," ",d.actor," to ",marker," jump ",d.elapsed," hp ",d.hp," oxygen ",d.oxygen)
	if trace:
		for j in range(row.y-5,row.y+4):
			var line:=""
			for i in range(row.x-7,row.x+8):line+=str({"air":" ","water":"~","rock":"#"}.get(d.cave.tile(i,j),"o"))
			print(j," |",line,"|")
	if not check(d.hp>0 and d.actor.distance_to(marker)<15,"Reach station"):return
	check(not d.saga.use(d,marker+Vector2(40,0)),"Click presses the dial")
	check(d.saga.tip(d,marker).contains(row.title),"Hover")
	if not shots.is_empty():await photo("dial")
	if not frames.is_empty():
		for i in 15:await capture()
	key(KEY_E)
	if not check(d.fauna.dens.ringing(),"Wake boss"):return
	if trace:print("BOSS ",d.fauna.dens.active)
	if retreat:
		for tick in 240:
			if not d.fauna.dens.ringing():break
			d.advance(DT,0,false,true)
		if not check(not d.fauna.dens.ringing() and d.saga.parts[4].task.is_empty(),"Retreat resets the chapter"):return
		for tick in 240:
			if d.actor.distance_to(marker)<15:break
			d.advance(DT,0,true)
		key(KEY_E)
		if not check(d.fauna.dens.ringing() and d.fauna.dens.active.hp==d.fauna.dens.active.total,"Retry at full health"):return
	var start:float=d.elapsed
	var hp:float=d.hp
	var core_before:int=Game.count("carapace")
	var phases:={}
	var counter:=false
	var hits:=0
	var shots_taken:=0
	var meter:=true
	for tick in 1800:
		if d.hp<=0 or not d.fauna.dens.ringing():break
		var m:Dictionary=d.fauna.dens.active
		if trace and tick%15==0:print(tick," ",m.phase," ",d.actor-marker," m ",m.p-marker," lock ",m.target-marker," hp ",m.hp," fins ",m.fins," hero ",d.hp," ",m.timer)
		if tick>0 and not (d.hud._has_boss() and is_same(d.hud._opponent,m)):meter=false
		if not phases.has(m.phase):
			print("PHASE ",tick," ",m.phase)
			phases[m.phase]=1
		if not shots.is_empty() and not snaps.has(m.phase) and m.timer<m.duration*(.68 if m.phase=="stagger" else .55):
			snaps[m.phase]=true
			await photo(m.phase)
		var old:int=m.hp
		var prior:float=d.strike_cooldown
		if idle:d.advance(DT,0,false,false,Vector2.ZERO,d.fauna.assist(Vector2.RIGHT),true)
		else:ControlPilot.fight(d,high)
		if d.strike_cooldown>prior:shots_taken+=1
		if m.hp<old:hits+=1
		if not frames.is_empty() and tick%2==0:await capture()
		if frames.is_empty() and not idle and not counter and m.phase=="stagger" and m.hp<old:
			counter=true
			var hp_left:int=m.hp
			var lane:Vector2=m.target
			d.sync_save()
			check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Resume real battle")
			d.free()
			mount()
			if not check(d.fauna.dens.ringing(),"Boss persisted"):return
			m=d.fauna.dens.active
			check(m.phase=="stagger" and m.hp==hp_left and m.target.distance_to(lane)<.002,"Resume damaged part and tell")
			d.hud.tick(0.)
	print("DUEL ",seed_id," tier ",grade," idle ",idle," high ",high," arena ",snappedf(d.elapsed-start,.001)," dive ",snappedf(d.elapsed,.001)," lost ",hp-d.hp," hit ",hits," shots ",shots_taken," remaining ",d.fauna.dens.active.get("hp",0))
	var task:Dictionary=d.saga.parts[4].task
	check(meter,"Always show one health bar through dodge, reel and release")
	if idle:
		check(d.hp<hp and d.fauna.dens.ringing() and not task.get("returning",false),"Standing still cannot win")
		return
	if not check(d.hp>0 and not d.fauna.dens.ringing() and task.get("returning",false),"Win by firing"):return
	check(phases.has_all(["wind","stagger","cross","blast","echo","heart"]) and hits>0,"All combat phases")
	check(Game.count("carapace")==core_before,"No early delivery")
	check(task.choice==(0 if high else 1),"Kill height selects temper")
	if not shots.is_empty():
		for tick in 12:d.advance(DT)
		await photo("break")
	if not frames.is_empty():
		for i in 60:
			d.advance(DT)
			if i%2==0:await capture()
	d.saga.land(Game,true)
	check(not Game.s.world.atlas.get("chapters",{}).has("4"),"Death never awards")
	key(KEY_R)
	key(KEY_ENTER)
	for i in 90:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	check(Game.s.phase=="base" and Game.s.world.atlas.get("chapters",{}).has("4"),"Keep after recall")
	check(Game.count("carapace")==core_before+1,"Single core")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Save complete")


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://forge-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	var args:=OS.get_cmdline_user_args()
	for param in args:
		if param.begins_with("--frames=") and DisplayServer.get_name()!="headless":
			frames=param.trim_prefix("--frames=")
			DirAccess.make_dir_recursive_absolute(frames)
		if param.begins_with("--seed="):seed_id=param.trim_prefix("--seed=").to_int()
		if param.begins_with("--grade="):grade=param.trim_prefix("--grade=").to_int()
		if param.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=param.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	trace="--trace" in args
	high="--high" in args
	idle="--idle" in args
	retreat="--retreat" in args
	await fire()
	if is_instance_valid(d):d.free()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("FORGE · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
