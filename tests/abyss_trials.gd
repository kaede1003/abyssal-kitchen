extends "res://tests/depth_events.gd"
## Field fixtures grant only equipment. Launch at a legal shaft and use
## the same physics for bodies, contacts, line of sight and hazards.
const Trials=preload("res://game/world/abyss_trials.gd")
const ControlPilot=preload("res://tests/abyss_trials_inputs.gd")
var timed:=false
var seeds:=[0]
var tiered:=true


func _survey()->void:
	var configurations:={}
	var smallest:=999
	var largest:=0
	for seed_id in range(1000,1256):
		var world:={"journey":true,"atlas":{"required":false}}
		var state:={"seed_id":seed_id,"world":world}
		var rows:=Trials.manifest(state)
		check(rows.size()==4 and Trials.manifest(state)==rows,"Four reproducible challenges")
		var ports:=[]
		for item:Dictionary in rows:
			ports.append(item.port)
			var map_size:=Trials.Cave.dimensions(Trials.Districts.seed_for(state,item.port),false)
			check(item.x in Trials.Cave.docks(map_size.x/2) and item.y<=map_size.y-5,"Reachable terrain bounds")
			check(item.y>=[60,75,120,135][item.kind],"High-tier tasks never roll in shallow rock")
			smallest=mini(smallest,map_size.y)
			largest=maxi(largest,map_size.y)
		configurations[str(ports)]=true
	check(configurations.size()>128 and smallest==144 and largest==192,"From smallest to deepest endless maps")
	check(Trials.manifest({"world":{}}).is_empty(),"No trials in an old miniature field")


func descend(item:Dictionary)->bool:
	var p:Vector2=d.trials.anchor
	check(not d.trials.use(d,p) and d.trials.tip(d,p).is_empty(),"Cannot contact through fog")
	for i in 6000:
		if d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		if not d.cave.solid(item.x,item.y) and d.actor.distance_to(p)<15:break
		var shot:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for foe in d.fauna.mobs:
				if not foe.wake or foe.kind=="boss" or foe.elite:continue
				if foe.p.distance_to(d.actor)<36 and d.fauna._target_visible(foe,foe.p):
					shot=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if shot.is_zero_approx() else Vector2.ZERO,shot)
	print("Reach ",item.id," ",d.actor," ",p," hp ",d.hp," air ",d.oxygen," t ",d.elapsed)
	if not check(d.actor.distance_to(p)<18. and d.hp>0,"Reach "+item.id+" via normal movement"):return false
	check(d.trials.tip(d,p).contains(item.title),"Visible site")
	key(KEY_E)
	return check(d.trials.task.get("id")==item.id,"Activate "+item.id)


func _again()->void:
	var state:Dictionary=d.trials.packed()
	d.sync_save()
	check(Trials.valid(Game.s),"Legal phase can be saved")
	var broken:Dictionary=Game.s.duplicate(true)
	broken.dive.trials.returning=not state.returning
	check(not Game.storage._valid(broken),"No skipping the final interaction")
	broken=Game.s.duplicate(true)
	broken.dive.trials.branches[0]=[0,9000]
	check(not Game.storage._valid(broken),"Out-of-bounds branch rejected")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Read from disk")
	d.free()
	mount()
	var next:Dictionary=d.trials.task
	check(next.keys().size()==state.size(),"Same recorder")
	for k in state.keys():
		if state[k] is float:check(is_equal_approx(next[k],state[k]),"Preserve "+k)
		else:check(next[k]==state[k],"Restore "+k)


func _misfire(item:Dictionary)->void:
	var rig=d.trials
	check(not rig.use(d,rig.anchor+Vector2.RIGHT*40),"Pointer must hit a visible interactive")
	check(not rig.use(d),"Cannot complete by spamming E")
	match item.id:
		"bellows":
			d.advance(DT)
			check(rig.task.stage==0,"Stationary does not charge a piston")
		"skiff":
			d.advance(DT,0,false,false,Vector2.ZERO,Vector2.RIGHT)
			d.advance(DT,0,false,false,Vector2.ZERO,Vector2.UP)
			check(d.strike_cooldown>0 and rig.task.stage==0,"Aiming after discharge cannot hit the mine")
		"seam":
			d.advance(DT,0,false,false,Vector2.LEFT*rig.side())
			check(rig.task.stage==0 and rig.task.charge==0,"Reject wrong-side contact")
		"whale":
			d.advance(DT,0,false,false,Vector2.ZERO,Vector2.RIGHT)
			check(rig.task.is_empty(),"A shot frightens the calf")
			for n in 20:
				d.advance(DT,0,d.actor.y<rig.anchor.y-10,d.actor.y>rig.anchor.y+10)
			key(KEY_E)
			check(rig.active(),"Immediate retry without a new shift")


func route(i:int,seed_id:int)->void:
	if seed_id:Game.new_game("endless",seed_id)
	else:Game.new_game("story",42)
	Game.go("base")
	Game.s.repaired=[1,1,2,3][i]
	var kit:int=[2,2,3,3][i] if tiered else 3
	Game.s.protection={"bit":[3,4,6,8][i] if tiered else 8,"lamp":kit,"rod":kit,"shell":kit,"mask":kit,"jet":kit}
	for k in Game.s.gear:Game.s.gear[k]=[3,3,4,4][i] if tiered else 4
	var rank:int=[2,2,3,4][i] if tiered else 4
	Game.s.gear.drill=rank
	Expedition.Arsenal.fit(Game.s,"pulse",[] if tiered else ["ward","overdrive"],rank)
	var item:Dictionary=Trials.manifest(Game.s)[i]
	check(not item.done,"Unrecorded on arrival")
	if not check(Game.move_district(item.port),"Berth "+str(item.port)):return
	Game.s.site_x=item.x
	check(Game.start_dive(),"Launch")
	mount()
	if descend(item):
		if not timed:
			_misfire(item)
			_again()
		var start:float=d.elapsed
		var frames:=0
		var stage:=-1
		for tick in 1500:
			if d.hp<=0 or not d.trials.active():break
			if trace and tick%60==0:print(tick," phase ",d.trials.task.stage," offset ",d.actor-d.trials.anchor," vel ",d.vel," jet ",d.jet_fuel)
			if stage!=d.trials.task.stage:
				stage=d.trials.task.stage
				if trace:print("Stage ",stage," at ",tick," destination ",d.trials.marker()-d.trials.anchor)
				if not timed and stage==Trials.HUB[i]:_again()
				if not shots.is_empty() and stage in [0,Trials.HUB[i]]:
					await RenderingServer.frame_post_draw
					check(get_viewport().get_texture().get_image().save_png(shots.path_join(item.id+str(stage)+".png"))==OK,"Snapshot")
			ControlPilot.step(d,item)
			frames+=1
		var elapsed:float=d.elapsed
		if check(d.trials.task.get("returning",false),"Execute "+item.id+" "+str(d.trials.task)):
			if not timed:
				_again()
				d.trials.land(Game,true)
				check(not Game.s.world.atlas.get("trials",{}).has(item.id),"Fatal return forfeits reward")
			var before:=Game.count(item.prize)+Game.count(item.prize,true)
			var air:float=d.oxygen
			var hp:float=d.hp
			key(KEY_R)
			key(KEY_ENTER)
			var fly:=0
			for t in 120:
				if Game.s.phase=="base":break
				d._physics_process(DT)
				fly+=1
			check(Game.s.phase=="base" and Game.s.world.atlas.get("trials",{}).has(item.id),"Record mission")
			d.trials.land(Game,false)
			check(Game.count(item.prize)==before+item.amount,"Bank once")
			check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and Trials.manifest(Game.s)[i].done,"Read permanent proof")
			print("TICKS ",seed_id," ",item.id," ",item.port," ",item.x," ",item.y," ",int(tiered)," ",roundi(start/DT)," ",frames," ",fly," ",roundi(elapsed/DT)+fly," ",roundi(hp)," ",roundi(air))
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://trials-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg=="--trace":trace=true
		if arg=="--timed":timed=true
		if arg=="--max":tiered=false
		if arg.begins_with("--seed="):seeds=[arg.trim_prefix("--seed=").to_int()]
		if arg.begins_with("--only="):only=arg.trim_prefix("--only=")
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	if not timed:_survey()
	for seed_id in seeds:
		for i in 4:
			if only.is_empty() or only==Trials.IDS[i]:await route(i,seed_id)
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("ABYSS TRIALS · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
