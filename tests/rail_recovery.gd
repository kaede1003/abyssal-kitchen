extends "res://tests/vault_chapter.gd"
## Replay two routes from one morning after actually boarding and switching
## a train. Only the old behaviour clears the latch before lowering the rope.
const Rail=preload("res://game/world/rail_recovery.gd")
const INDEX:=6
var site:Dictionary
var direction:int
var times:={}


func _prepare()->bool:
	Game.new_game("story",42)
	Game.go("base")
	Game.s.repaired=2
	Game.s.protection={"bit":7,"lamp":3,"rod":3,"shell":3,"mask":3}
	for id in Game.s.gear:Game.s.gear[id]=4
	Expedition.Arsenal.fit(Game.s,"pulse",[],3)
	site=Scenes.manifest(Game.s)[INDEX]
	if not check(Game.move_district(site.port),"Move to the western railhead"):return false
	Game.s.site_x=site.x
	direction=1 if choice else -1
	return true


func _board(tag:String)->bool:
	if not check(Game.start_dive(),"Lower the winch"):return false
	mount()
	var rig=d.saga.parts[INDEX]
	if not await descend(rig):return false
	var expected:int=Vault.SIGNAL if tag=="resume" else Vault.CHOOSE
	if not check(rig.task.stage==expected and rig.task.travel==0. and rig.task.charge==0.,"Train starts at a stationary post"):return false
	times[tag]={"approach":d.elapsed,"arrival_hp":d.hp,"arrival_air":d.oxygen}
	return true


func _drive(tag:String)->bool:
	var rig=d.saga.parts[INDEX]
	var seen:={}
	for i in 3600:
		if d.hp<=0 or not d.card.is_empty() or not rig.running():break
		var phase:int=rig.task.stage
		if trace and (not seen.has(phase) or i%240==0):
			print("RAIL ",tag," ",i," ",d.actor-rig.anchor," hp ",d.hp," ",rig.task)
		seen[phase]=true
		if tag=="first" and phase==Vault.SIGNAL:break
		if d.hp<d.hp_max*.45 and Game.s.consumables.med>0:key(KEY_1)
		if d.oxygen<26 and Game.s.consumables.air>0:key(KEY_2)
		# Unlike ordinary arrivals, the resumed pilot is one deck below
		# the lit alcove. Reel to it before trying to sight the signal.
		if tag=="resume" and phase==Vault.SIGNAL and d.actor.y>rig.top().y+7.:
			d.advance(DT,0,false,true)
		else:Inputs.step(d,site,choice)
	var record:Dictionary=times[tag]
	record.active=d.elapsed-record.approach
	record.total=d.elapsed
	record.end_hp=d.hp
	record.end_air=d.oxygen
	for k in record:record[k]=snappedf(record[k],.001)
	print("RAIL RESULT ",tag," ",JSON.stringify(record))
	if not check(d.hp>0 and rig.task.way==direction,"Preserve initial destination"):return false
	if tag=="first":return check(rig.task.stage==Vault.SIGNAL and seen.size()==7,"Reach all steps through the raised switch")
	check(seen.has(Vault.CHOOSE)==(tag=="retry"),"No repeated brake track on resumed service")
	return check(rig.task.get("returning",false) and rig.task.choice==choice,"Hand over the live ember at the upper terminus")


func _recall()->bool:
	key(KEY_R)
	key(KEY_ENTER)
	for t in 100:
		if Game.s.phase=="base":break
		d._physics_process(DT)
	return check(Game.s.phase=="base" and Game.s.evening,"Safe return through the actual recall card")


func _save()->bool:
	d.sync_save()
	return check(Game.storage.write(3,Game.s,true),"Record the separate test branch")


func _restore()->bool:
	d.free()
	if not check(Game.read_slot(3) and not Game.storage.recovered,"Restore before the failure branch"):return false
	mount()
	return true


func _fatal_branch()->bool:
	if not _save():return false
	var rig=d.saga.parts[INDEX]
	for n in 240:
		if rig.task.stage==Vault.INBOUND and rig.task.travel>5. and d.invincible<=0.:break
		Inputs.step(d,site,choice)
	check(rig.task.stage==Vault.INBOUND and rig.task.travel>0.,"Interrupted during a real upper-track run")
	var old:Dictionary=Game.s.stock.duplicate(true)
	d.hurt(1000.,d.actor,"Test collapse")
	d.advance(DT)
	if not check(d.card=="death","Clone recovery screen"):return false
	key(KEY_ENTER)
	check(Game.s.debrief.dead and Game.s.stock==old,"No delivery on cloning")
	check(Rail.direction(Game.s.world)==direction and not Scenes.manifest(Game.s)[INDEX].done,"Only the latched direction remains")
	check(Game.storage._valid(Game.s),"Receipt after cloning can be saved")
	return _restore()


func _reset_branch()->bool:
	var rig=d.saga.parts[INDEX]
	if not _save():return false
	check(not rig.use(d,rig.reroute()),"Cannot restart from the central station")
	key(KEY_E)
	check(rig.task.stage==Vault.SIGNAL,"Repeated E at the hub never cancels the route")
	var broken:=Game.s.duplicate(true)
	broken.dive.chapters["6"].way=-direction
	check(not Scenes.valid(broken),"Stored route and live train agree")
	for n in 200:
		if rig.near(d,rig.reroute(),16.):break
		Inputs.walk(d,rig.reroute())
	check(rig.tip(d,rig.reroute()).contains("重新发车"),"The red handle advertises the restart")
	key(KEY_E)
	if not check(rig.task.stage==Vault.CHOOSE and Rail.direction(Game.s.world)==0,"Explicit restart releases the switch"):return false
	for n in 200:
		if rig.task.stage!=Vault.CHOOSE:break
		Inputs.step(d,site,1-choice)
	check(rig.task.stage==Vault.OUTBOUND and rig.task.way==-direction,"Can choose the opposite branch after reset")
	return _restore()


func _next_day()->bool:
	if not _recall():return false
	d.free()
	check(Rail.direction(Game.s.world)==direction,"Switch retained across voluntary retreat")
	check(not Scenes.manifest(Game.s)[INDEX].done and not Game.Keepsakes.owned(Game.s,INDEX),"No early reward")
	if not check(Game.start_dinner(),"Can run supper after leaving the station"):return false
	Game.finish_dinner({})
	for malformed in [0,2,true,"1",{"travel":7}]:
		var world:Dictionary=Game.s.world.duplicate(true)
		world.atlas[Rail.KEY]=malformed
		check(not Rail.valid(world),"Reject invalid route or motion")
	return check(Game.storage.write(2,Game.s,true),"Store the next morning")


func _replay(tag:String)->bool:
	if not check(Game.read_slot(2) and not Game.storage.recovered and Game.s.day==2,"Identical second morning"):return false
	# Disable only the new latch. The pilot must use the same mined shaft.
	if tag=="retry":Game.s.world.atlas.erase(Rail.KEY)
	if not await _board(tag):return false
	if tag=="resume":
		var rig=d.saga.parts[INDEX]
		check(rig.task.way==direction and rig.cart()==rig.top(),"Start at the upper post, never halfway through a cut")
		if not timed and not _reset_branch():return false
	if not _drive(tag):return false
	var expected:={}
	var reward:Dictionary=Scenes.GIFTS[INDEX][choice]
	for k in reward:expected[k]=Game.count(k)+Game.count(k,true)+reward[k]
	if not _recall():return false
	d.saga.land(Game,false)
	check(Scenes.manifest(Game.s)[INDEX].choice==choice and Game.Keepsakes.owned(Game.s,INDEX),"Correct branch and mounted drill wing")
	check(Rail.direction(Game.s.world)==0 and Game.storage._valid(Game.s),"No checkpoint after banking")
	for id in expected:check(Game.count(id)==expected[id],"Paid once "+id)
	var bad:Dictionary=Game.s.world.duplicate(true)
	bad.atlas[Rail.KEY]=direction
	check(not Rail.valid(bad),"Cannot replay a completed chapter")
	d.free()
	return true


func _test()->void:
	if not _prepare() or not await _board("first") or not _drive("first"):return
	if not timed and not _fatal_branch():return
	if not _next_day():return
	# Preserve an independent slot for the resumed arm; automatic saves
	# from the control arm may replace its own active slot.
	var morning:=Game.s.duplicate(true)
	if not await _replay("retry"):return
	if not check(Game.storage.write(2,morning,true),"Restore the original morning"):return
	if not await _replay("resume"):return
	check(is_equal_approx(times.retry.approach,times.resume.approach),"No shortcuts in the shaft")
	check(times.retry.active>times.resume.active,"Only previously completed physical work was saved")
	print("M10_RAIL ",JSON.stringify({"seed":42,"choice":choice,"first":times.first,"retry":times.retry,"resume":times.resume}))


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://rail-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	trace="--trace" in OS.get_cmdline_user_args()
	timed="--timed" in OS.get_cmdline_user_args()
	choice=int("--right" in OS.get_cmdline_user_args())
	await _test()
	if is_instance_valid(d):d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("RAIL RECOVERY · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
