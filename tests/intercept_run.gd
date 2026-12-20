extends "res://tests/depth_events.gd"
## Isolate one live leg. No arena edits, position corrections or direct
## damage calls. Stage progress is the same ledger the full pilot uses.
const Fighter=preload("res://tests/intercept_run_inputs.gd")
var seed_id:=0
var plan:=0
var idle:=false
var taken:={}
var checkpoint:=""
var selection:=-1


func _record(label:String)->void:
	if shots.is_empty() or taken.has(label):return
	taken[label]=true
	for i in 4:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(label+".png"))==OK,"Frame "+label)


func _flight()->void:
	if seed_id:Game.new_game("endless",seed_id)
	else:Game.new_game("story")
	Game.go("base")
	Game.s.repaired=2
	Game.s.protection={"bit":7,"mask":3,"lamp":3,"rod":3,"shell":3}
	for k in Game.s.gear:Game.s.gear[k]=4
	Game.Arsenal.fit(Game.s,"pulse",[],3)
	var branch:=plan&1
	var cargo:=(plan>>1)&1
	var route:=(plan>>2)&1
	var dock:=(plan>>3)&1
	if not check(Game.move_district(Game.Convoy.PORT),"Move to rail station"):return
	var atlas:Dictionary=Game.s.world.atlas
	for i in [5,6]:
		atlas.get_or_add("chapters",{})[str(i)]={"day":1,"choice":route}
		Game.Keepsakes.learn(Game.s,i,route)
	atlas.convoy={"map":route,"rail":route,"steps":[cargo,dock]}
	var site:Dictionary=Game.Convoy.manifest(Game.s)[2]
	Game.s.site_x=site.x
	if not check(Game.start_dive(),"Depart on the right shaft"):return
	mount()
	if not check(d.convoy.stage==2 and d.convoy.part!=null,"Ready for chase"):return
	var marker:Vector2=d.convoy.part.anchor
	check(not d.convoy.use(d,marker),"Hidden dock cannot activate")
	for i in 5400:
		if d.hp<=0 or not d.card.is_empty():break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<24 and Game.s.consumables.air>0:key(KEY_2)
		if not d.cave.solid(site.x,site.y) and d.actor.distance_to(marker)<15:break
		var aim:=Vector2.ZERO
		if d.fauna.combat and i%160<60:
			for foe in d.fauna.mobs:
				if foe.kind!="boss" and foe.wake and foe.p.distance_to(d.actor)<40 and d.fauna._target_visible(foe,foe.p):
					aim=d.actor.direction_to(foe.p)
					break
		d.advance(DT,0,true,false,Vector2.DOWN if aim.is_zero_approx() else Vector2.ZERO,aim)
	print("SHAFT ",seed_id," plan ",plan," ",d.actor," to ",marker," time ",d.elapsed," hp ",d.hp," oxygen ",d.oxygen)
	if trace:
		for j in range(site.y-8,site.y+3):
			var line:=""
			for i in range(site.x-7,site.x+8):line+="#" if d.cave.solid(i,j) else (" " if d.cave.tile(i,j)=="air" else "~")
			print(j," |",line,"|")
	if not check(d.hp>0 and d.actor.distance_to(marker)<15,"Reach challenge"):return
	check(d.convoy.tip(d,marker).contains(site.title),"Visible hint")
	if not checkpoint.is_empty():return
	key(KEY_E)
	if not check(d.convoy.part.active(),"Dock active"):return
	var first:Dictionary=d.convoy.part.task.duplicate(true)
	var dir:Vector2=d.actor.direction_to(d.convoy.part.spike())
	d.convoy.on_shot(d,-dir,190.)
	d.convoy.on_shot(d,dir,4.)
	check(d.convoy.part.task==first,"Wrong direction or truncated primary cannot intercept")
	var start:float=d.elapsed
	var hp:float=d.hp
	var hits:=0
	var pings:=0
	var count:=0
	var resumed:=false
	var meter:=true
	var aid:=false
	var grounded:=false
	for tick in 1800:
		if d.hp<=0 or d.convoy.stage!=2 or not d.convoy.part.active():break
		var leg=d.convoy.part
		var m:Dictionary=leg.task
		if trace and tick%15==0:print(tick," ",m.phase," ",d.actor-marker," shrimp ",leg.head()-marker," lock ",m.target," hp ",m.hp," armor ",m.plating," watch ",m.left," ",m.clock)
		if tick>0 and (not d.hud._has_boss() or d.hud._opponent.get("hunt")!="intercept"):meter=false
		if m.assist:aid=true
		if not shots.is_empty() and m.clock>.23 and not taken.has(m.phase):await _record(m.phase)
		if not shots.is_empty() and leg.coil_window():await _record("coil")
		if m.get("grounded",false) and m.phase=="roll" and not grounded:
			grounded=true
			check(leg.valid() and m.duration>=2.14+leg.COIL_BONUS,"Grounded sail extends the opening")
			d.sync_save()
			check(Game.storage.write(2,Game.s,true),"Save grounded sail")
		if not shots.is_empty() and grounded and m.phase=="roll" and m.clock>.30:await _record("grounded")
		var before:int=m.hp
		var darts:int=m.left
		var prior:float=d.strike_cooldown
		if idle:
			var at:Vector2=leg.spike() if m.phase=="watch" else leg.spot(1)
			d.advance(DT,0,false,false,Vector2.ZERO,d.actor.direction_to(at))
		else:Fighter.step(d,site,branch)
		if d.strike_cooldown>prior:count+=1
		if m.hp<before:hits+=1
		if m.left<darts:pings+=1
		if not idle and not resumed and hits>0 and d.convoy.stage==2:
			resumed=true
			d.sync_save()
			if not check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"Valid mid-chase save"):return
			d.free()
			mount()
			d.hud.tick(0.)
			check(d.convoy.part.task==m,"Restore time, target, remaining HP and counters")
			if not shots.is_empty():await _record("hit")
	print("CHASE ",seed_id," plan ",plan," idle ",idle," battle ",snappedf(d.elapsed-start,.001)," dive ",snappedf(d.elapsed,.001)," lost ",hp-d.hp," confirmed ",hits," shots ",count," spikes ",pings," remaining ",d.convoy.part.task.get("hp",-1))
	check(meter,"One bottom bar during the whole encounter")
	if idle:
		check(d.hp<hp and d.convoy.stage==2,"Stationary auto-fire cannot solve chase")
		return
	if not check(d.convoy.stage==3 and d.hp>0,"Survive"):return
	if plan==0 and seed_id==0:check(grounded,"Intercept in the golden coil on the second lunge")
	check(d.convoy.part.task.choice==branch,"Final target selected the branch")
	check(aid and pings>=1+route and hits>0,"Correct escort bonus, intercept and actual shots")
	d.convoy.land(Game,true)
	check(not Game.Convoy.logbook(Game.s).has("paid"),"No payout on death")
	key(KEY_R)
	key(KEY_ENTER)
	for i in 90:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	check(Game.s.phase=="base" and Game.Convoy.logbook(Game.s).get("paid",false),"Safe return pays")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Validate final save")


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://intercept-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	var args:=OS.get_cmdline_user_args()
	for p in args:
		if p.begins_with("--duel="):checkpoint=p.trim_prefix("--duel=")
		if p.begins_with("--case="):selection=p.trim_prefix("--case=").to_int()
		if p.begins_with("--seed="):seed_id=p.trim_prefix("--seed=").to_int()
		if p.begins_with("--plan="):plan=p.trim_prefix("--plan=").to_int()
		if p.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=p.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	trace="--trace" in args
	idle="--idle" in args
	if checkpoint.is_empty() or not FileAccess.file_exists(checkpoint):await _flight()
	if failures==0 and not checkpoint.is_empty():await preload("res://tests/intercept_run_duel.gd").run(self,checkpoint,selection)
	if is_instance_valid(d):d.free()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("INTERCEPT · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
