extends "res://tests/depth_events.gd"
## An actual shaft descent and save slot exercise both input paths. The
## sixteen stationary duels then isolate the telegraph and payout rules.
const Capture=preload("res://game/replay/capture.gd")
const Actions=preload("res://game/replay/actions.gd")
var patterns:={}


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=false
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://field-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Game.new_game("endless",43)
	Game.s.protection={"bit":8,"lamp":3,"rod":3,"shell":3,"mask":3}
	for id in Game.s.gear:Game.s.gear[id]=4
	Game.go("base")
	check(Game.start_dive(),"Deploy")
	mount()
	check(not d.summon_guard() and not d.fauna.free_guard.unlocked(),"Surface is safe")
	_quiet("surface")
	for i in 2200:
		if d.depth>=16:break
		d.advance(DT,0,true,false,Vector2.DOWN)
	var g=d.fauna.free_guard
	print("DEPLOY ",d.actor," depth ",d.depth," shells ",g.count()," roster ",g.selection())
	if check(g.count()==1 and g.active.is_empty(),"First shell issued once"):
		key(KEY_4)
		check(g.active.is_empty() and g.count()==1 and d.hint_text==g.SHRINE_HINT,"Shallow conch use is refused")
		check(preload("res://tests/warden_ruin.gd").enter(d),"Enter a generated deep hall")
		_quiet("deep hall")
		_tape()
		for no in range(1,17):
			_duel(no)
		check(patterns.size()==16,"Unique attacks")
		_resupply()
		_travel()
		_quiet("after retreat")
	d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("FREE GUARD · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))


func _click(id:String)->void:
	var target:Control=d.hud._regions[id]
	check(target.is_visible_in_tree(),"Conch button visible "+id)
	_click_control(target)


func _click_control(target:Control)->void:
	var p:=target.get_global_rect().get_center()
	for held in [true,false]:
		var button:=InputEventMouseButton.new()
		button.position=p
		button.global_position=p
		button.pressed=held
		button.button_index=MOUSE_BUTTON_LEFT
		button.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
		get_viewport().push_input(button,true)


func _tape()->void:
	var hud=d.hud
	check(not hud._regions.conch.visible and not hud._regions.conch_target.visible,"Free play has no summoning HUD")
	check(not d.hint_text.contains("选守卫"),"No unsolicited control toast")
	d.show_card("pack")
	var tool=hud.find_child("TideConch",true,false)
	if not check(is_instance_valid(tool),"Find conch in the backpack"):return
	_click_control(tool)
	check(d.card.is_empty() and hud._regions.conch.visible,"Pack opens the selector on demand")
	hud._guard_tools(3.5)
	check(not hud._regions.conch.visible,"Summon controls retract")
	hud.reveal_guard()
	d.sync_save()
	var baseline:Dictionary=Game.s.duplicate(true)
	var capture:=Capture.new()
	if not check(capture.begin("dive"),"Recorder"):return
	Game.replay_sink=capture
	_click("conch_target")
	_click("conch")
	Game.replay_sink=null
	var path:=ProjectSettings.globalize_path(Game.storage.folder.path_join("guard.akrep"))
	if not check(capture.export_to(path,"Field guard"),"Record conch input "+capture.failed):return
	var reader:=Capture.Tape.new()
	if not check(reader.open(path),"Open conch tape"):return
	var queue:Array=reader.get_part(0).events
	reader.close()
	check(queue.size()==2,"No duplicate UI command")
	var g=d.fauna.free_guard
	if not check(g.active.get("warden","")=="B002" and g.count()==0,"Dispatch summons"):return
	var at:Vector2=g.active.p
	d.free()
	Game.s=baseline.duplicate(true)
	mount()
	for row in queue:
		check(Actions.valid("dive",row[1],row[2]),"Decodable input")
		check(Expedition.Track.command(d,row[2]),"Replay dispatch")
	g=d.fauna.free_guard
	check(g.active.get("warden","")=="B002" and g.active.p==at and g.count()==0,"Deterministic replay")
	d.free()
	Game.s=baseline
	mount()


func _duel(no:int)->void:
	var f=d.fauna
	var g=f.free_guard
	var title:String=g.selection()
	var gate_hp:int=f.guardian.hp
	var before:Variant=Game.s.world.get("guardian_body",null)
	if no>1:g.grant(d)
	key(KEY_4)
	if not check(not g.active.is_empty(),"Summon "+title):return
	var m:Dictionary=g.active
	check(m.field_title==title and m.warden=="B%03d"%no and m.called,"Selected species")
	check(d.tile_at(m.p).y>=80 and m.p.distance_to(g.shrine(d))<=d.TILE*12,"Spawn inside the deep ruin")
	check(m.p.distance_to(d.actor)>=80 and f._free(m.p) and f._visible(m.p,d.actor),"Clear arrival")
	check(g.count()==0 and not d.summon_guard(),"Single spend")
	check(f._targets(m,true).is_empty(),"Arrival grace")
	for i in 240:
		f.tick(DT)
		if m.state=="charge":break
	if no==2:
		check(m.wake and m.state=="charge" and m.has("carapace") and m.lanes.is_empty(),"Turtle folds without a forecast")
	elif no in [3,8,13]:
		check(m.wake and m.state=="charge" and m.has("combo") and m.lanes.is_empty(),"Body wind-up "+title)
		if m.has("combo"):
			check(m.combo.style=={3:"shears",8:"frost",13:"talons"}[no] and m.combo.paid==0 and m.timer>.46,
				"Distinct first sequence with a full parry window "+title)
	else:check(m.wake and m.state=="charge" and m.get("tell","")!="","Has counter "+title)
	patterns[m.pattern]=true
	if no in [1,14]:
		var target:Vector2=m.target
		d.sync_save()
		if check(Game.storage.write(2,Game.s,true) and Game.read_slot(2),"Mid-cast save"):
			d.free()
			mount()
			f=d.fauna
			g=f.free_guard
			m=g.active
			check(m.get("state","")=="charge" and m.target==target and g.count()==0,"Resume lock")
			check(f.guardian.hp==gate_hp and not f.guardian.has("field_boss"),"Local gate intact")
	d.invincible=5.
	for i in (ceili((m.timer+m.window+.25)/DT) if no==2 else 185):
		f.tick(DT)
		if m.state=="idle":break
	check(m.state=="idle" and m.hp>0,"Strike resolves "+title)
	var kills:int=Game.s.stats.get("kills",0)
	for i in 9:
		if g.active.is_empty():break
		var hits:Array=f._preferred_targets(m,true)
		if not check(not hits.is_empty(),"Exposed target "+title+" "+str(m.p)):break
		f._damage(m,50000,true,false,false,Vector2(hits[0].x,hits[0].y))
	check(g.active.is_empty() and not f.mobs.has(m),"Defeated "+title)
	f._defeat(m)
	check(Game.s.stats.get("kills",0)==kills+1,"One payout")
	check(not Game.s.boss_dead and f.guardian.hp==gate_hp and Game.s.world.get("guardian_body",null)==before,"No story mutation")
	check(not Game.s.bag.has("core"),"No core")
	key(KEY_5)


func _resupply()->void:
	var f=d.fauna
	var g=f.free_guard
	check(g.count()==0,"Boss loot does not replace the conch")
	var samples:Array[Vector2i]=[]
	for x in range(50,100):
		for y in range(13,65):
			if d.cave.tile(x,y)=="crystal":samples.append(Vector2i(x,y))
			if samples.size()>=2:break
		if samples.size()>=2:break
	if not check(samples.size()==2,"Two real crystal deposits"):return
	d._excavate(samples[0],true)
	check(g.count()==0,"Explosives cannot farm conches")
	d._excavate(samples[1],false)
	d._excavate(samples[1],false)
	check(g.count()==1,"Drilling pays exactly once")
	for m in f.mobs:
		if m.elite>0:
			f._damage(m,50000,false,true)
			break
	check(g.count()==2,"Elite drops a conch")
	var known:PackedByteArray=d.seen.duplicate()
	d.seen.fill(0)
	check(not d.summon_guard() and g.active.is_empty() and g.count()==2,"No space, no spend")
	d.seen=known


func _travel()->void:
	var f=d.fauna
	var g=f.free_guard
	for i in 5:g.grant(d)
	check(g.count()==3 and d.summon_guard() and g.count()==2 and not d.summon_guard() and g.count()==2,"Cap and no double summon")
	if g.active.is_empty():return
	var m:Dictionary=g.active
	var old:Vector2=m.p
	var origin:Vector2=d.actor
	# Take up the real cable through the excavated approach. Keep the
	# pilot below 60 m so the guard has a chance to catch up.
	d.invincible=8.
	for i in 280:
		if origin.distance_to(d.actor)>350.:break
		d.advance(DT,0,false,true)
	for i in 600:
		f.tick(DT)
		if m.p.distance_to(old)>160. and m.p.distance_to(d.actor)<190.:break
	check(m.wake and m.p.distance_to(old)>160. and m.p.distance_to(d.actor)<190. and f._free(m.p),"Pursues across regions")
	for i in 160:
		if m.field_chasing or g.active.is_empty():break
		d.advance(DT,0,false,true)
	key(KEY_4)
	check(g.active.get("field_escape",0.)>0. and g.count()==2,"First press confirms retreat")
	key(KEY_4)
	check(g.active.is_empty() and g.count()==2,"Second press disengages without a refund")


func _quiet(label:String)->void:
	var g=d.fauna.free_guard
	var saved:float=d.elapsed
	var before:int=g.count()
	for i in 80:
		d.elapsed=16.+21*i
		g.tick(d.fauna,DT,false)
		if not g.active.is_empty():break
	d.elapsed=saved
	check(g.active.is_empty() and g.count()==before,"No spontaneous encounter at "+label)
