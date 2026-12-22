extends Node
const Rules=preload("res://tests/combat_lab/config.gd")
const Batch=preload("res://tests/combat_lab/batch.gd")
const Deck=preload("res://tests/combat_lab/deck.gd")
const Work=preload("res://game/field/armory.gd")
const UI=preload("res://game/ui/ui.gd")
const G=Rules.Arsenal.Gems
const Cave=preload("res://game/world/caverns.gd")
var checks:=0
var errors:=0
var folder:=""
var frames:=0

func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(why)

func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	if "--film" in OS.get_cmdline_user_args():folder=OS.get_environment("GEM_FILM")
	call_deferred("_run")

func _storage()->void:
	Game.new_game("story")
	Game.go("base")
	var s:=Game.s
	for id in G.IDS:check(G.grant(s,id),"Receive "+id)
	check(not G.grant(s,"invalid") and not G.grant(s,"echo",0) and not G.grant(s,"rift",5),"Reject invalid grants")
	check(not G.set_pair(s,"scatter",["frost"]),"Locked weapon")
	check(not G.set_pair(s,"blade",["frost","frost"]),"Duplicate stone")
	check(G.set_pair(s,"blade",["storm","vine"]),"Equip two")
	check(not G.set_pair(s,"pulse",["vine","frost"]),"No double spending")
	check(G.set_pair(s,"blade",["vine","storm"]),"Reverse in place")
	var db:=Game.Storage.new()
	db.folder="user://gems-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(db.folder)
	s.gems.hits.blade=4
	check(db.write(1,s,true),"Slot with mounted crystals")
	check(db.load_slot(1).gems==s.gems,"Sockets and charge survive slot")
	var wrong:=s.duplicate(true)
	wrong.gems.sockets.pulse=["vine"]
	check(not db.write(1,wrong,true),"Invalid copies rejected")
	wrong=s.duplicate(true)
	wrong.world.gem_seals={"32":["R022","R022"]}
	check(not db.write(1,wrong,true),"Repeated puzzle credit cannot be loaded")
	wrong.world.erase("gem_seals")
	wrong.erase("gems")
	check(db.write(1,wrong,true) and db.load_slot(1).gems==G.fresh(),"Legacy")
	for file in DirAccess.get_files_at(db.folder):DirAccess.remove_absolute(db.folder.path_join(file))
	DirAccess.remove_absolute(db.folder)
	check(G.set_pair(s,"blade",[]),"Take both out")
	check(G.IDS.size()==64,"64 unique composable gems registered")
	for pair in [["ember","ember"],["ember","rift","frost","storm","vine","echo"],["invalid"],{}]:
		check(Rules.validate({"gems":pair})!="","Bad lab pair")
	for a in G.LEGACY_IDS:
		for b in G.LEGACY_IDS:
			if a==b:continue
			check(G.set_pair(s,"pulse",[a,b]),"Ordered pair "+a+b)
			check(Rules.Arsenal.valid(s) and G.bonus([a,b])<=67,"Bounded")
			check(is_equal_approx(Rules.Arsenal.profile(s,"pulse").cooldown,.24*1.12),"Actual rate penalty")
	# Verify per-weapon distinct circular socket capacities (blade:3, pulse:4, scatter:3, lance:4, arc:5) & chain compiler!
	s.gear["arc"]=1
	check(G.set_pair(s,"arc",["twin_fork","seeker_eye","ember","hit_spark","meteor_garnet"]),"Arc mounts 5 unique gems")
	var chain:=G.compile_chain("arc",G.installed(s,"arc"))
	check(chain.count_add>=1 and chain.homing and ("ember" in chain.elements) and ("hit_spark" in chain.triggers),"Compiled 5-gem spell chain")
	check(not G.set_pair(s,"blade",["twin_fork","seeker_eye","ember","hit_spark"]),"Blade rejects 4th gem beyond its 3 sockets")
	G.set_pair(s,"arc",[])
	s.gear["arc"]=0

func _click(btn:Button)->void:
	var at:=btn.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	get_viewport().push_input(motion,true)
	for down in [true,false]:
		var mouse:=InputEventMouseButton.new()
		mouse.button_index=MOUSE_BUTTON_LEFT
		mouse.position=at
		mouse.global_position=at
		mouse.pressed=down
		get_viewport().push_input(mouse,true)

func _shot(n:int)->void:
	if folder.is_empty():return
	var motion:=InputEventMouseMotion.new()
	motion.position=Vector2(45,405)
	motion.global_position=motion.position
	get_viewport().push_input(motion,true)
	for i in n:
		await RenderingServer.frame_post_draw
		var img:=get_viewport().get_texture().get_image()
		check(img.save_png(folder.path_join("gem%04d.png"%frames))==OK,"Save frame")
		frames+=1

func _menu()->void:
	G.set_pair(Game.s,"pulse",[])
	Game.s.weapon="pulse"
	Game.s.sidearm="blade"
	var w:=Work.new()
	w.setup(false)
	UI.place(self,w,UI.RECT,Control.MOUSE_FILTER_STOP)
	await get_tree().process_frame
	await _shot(18)
	_click(w.buttons.Jewels)
	await get_tree().process_frame
	check(is_instance_valid(w.dial),"Open gem bench")
	if not is_instance_valid(w.dial):return
	await _shot(18)
	_click(w.dial._buttons.ember)
	await _shot(33)
	_click(w.dial._buttons.storm)
	await _shot(53)
	check(G.installed(Game.s,"pulse")==["ember","storm"],"Two clicks mount in order")
	_click(w.dial._buttons.Reverse)
	await _shot(46)
	check(G.installed(Game.s,"pulse")==["storm","ember"],"Swap arrow reverses trigger")
	_click(w.dial._buttons.slot0)
	check(G.installed(Game.s,"pulse")==["ember"],"Click slot to release")
	_click(w.dial._buttons.storm)
	_click(w.dial._buttons.Done)
	check(not is_instance_valid(w.dial),"Back to the same weapon")
	await _shot(18)
	w.free()

func _fight(pair:Array,patch:Dictionary={})->Dictionary:
	var row:={"weapon":"pulse","target":"golem","level":3,"count":4,"distance":1.7,"hp_pct":40,
		"seconds":2,"pilot":"hold","still":true,"health":800,"gems":pair}
	row.merge(patch,true)
	check(Rules.validate(row)=="","Legal combat setup")
	var result:=Batch.operate(self,Rules.resolve(row),true)
	check(result.target_start-result.target_left==result.damage and result.gem_damage<=result.damage,"Damage accounted")
	return result

func _seals()->void:
	# Check the production placement algorithm for one instance of
	# each endless size, without rebuilding or drawing the terrain.
	var sizes:={}
	var least:={"32":99,"80":99}
	for n in range(200,1200):
		var size:=Cave.dimensions(n,false)
		if sizes.has(size):continue
		sizes[size]=true
		var c:=Cave.new()
		c.seed_id=n
		c.depth=size.y
		c.half_width=size.x/2
		c.ceiling=c.depth-24
		c.stops=Cave.docks(c.half_width)
		c.gate=Vector2i(Cave.vault_column(n,true),c.ceiling)
		Cave.Habitats.configure(n,size.x,c.depth,false)
		var mainland:=Cave.Land.new(c,Cave.special_sites(n,false))
		var available:={"32":{},"80":{}}
		for room in mainland.halls:
			var key:=G.band(room.y+6)
			if key!="":available[key][room.id]=true
		for key in available:
			least[key]=mini(least[key],available[key].size())
			check(available[key].size()>G.REQUIRED,"Enough halls after skipping one in "+str(size))
		if sizes.size()==35:break
	check(sizes.size()==35,"All 35 endless sizes")
	print("Minimum distinct halls by depth band ",least)
	var prior:={"seed_id":41,"world":{},"gems":G.fresh()}
	var room:={"micro":false,"chest":Vector2i(28,35),"state":{"open":true,"looted":true}}
	for i in 2:
		room.id="R00%d"%(i+2)
		check(G.unseal(prior,room).is_empty(),"Two distinct seals do not grant a stone")
	var copy:Dictionary=prior.duplicate(true)
	var third:Dictionary=prior.duplicate(true)
	room.id="R004"
	var result:=G.unseal(prior,room)
	room.id="R008"
	check(result in G.FIND["32"] and G.unseal(copy,room)==result,"Third room cannot reroll the stone")
	G.grant(third,result)
	check(G.unseal(third,room)!=result,"Prioritise uncollected stones")
	check(G.unseal(copy,room).is_empty(),"A fourth room cannot grant another stone")

func _loot()->void:
	Game.new_game("story")
	Game.go("base")
	Game.start_dive()
	var d:=preload("res://game/world/expedition.gd").new()
	add_child(d)
	d.set_physics_process(false)
	var rooms:Array=d.cave.sites.rooms
	var chest:Dictionary=rooms[0]
	check(Game.s.gems.stock.is_empty(),"No unearned gemstones")
	d.cave.sites._loot(d,chest)
	check(Game.s.gems.stock.is_empty(),"Shallow beginner chest has no gem")
	for key in ["32","80"]:
		var opened:=0
		for room in rooms:
			if G.band(room.chest.y)!=key:continue
			if opened==0:
				d.cave.sites._loot(d,room)
				check(G.seals(Game.s.world,key).is_empty(),"Excavating around a mechanism is not a solve")
				opened+=1
				continue
			var before:Dictionary=Game.s.gems.stock.duplicate()
			d.cave.sites._open(d,room)
			d.cave.sites._loot(d,room)
			if opened==3:
				check(Game.s.gems.stock.size()==before.size()+1,"Guaranteed reward in "+key)
				var earned:=0
				for gem in G.FIND[key]:earned+=G.count(Game.s,gem)
				check(earned==1,"Only a stone for the correct band")
			else:
				check(Game.s.gems.stock==before,"No early/duplicate stone")
			check(G.seals(Game.s.world,key).size()==mini(3,opened),"One stamp per completed room")
			before=Game.s.gems.stock.duplicate()
			d.cave.sites._loot(d,room)
			d.issue_gem(room.chest,room.culture)
			check(Game.s.gems.stock==before and G.seals(Game.s.world,key).size()==mini(3,opened),"Cannot repeat an opened chest")
			opened+=1
		check(opened>4,"Enough chambers even with an early bypass")
	var stock:Dictionary=Game.s.gems.stock.duplicate()
	check(stock.size()==2,"Exactly two rewards on a planet")
	var id:String=stock.keys()[0]
	check(G.set_pair(Game.s,"blade",[id]),"Set the stone from the chest")
	d.sync_save()
	var slot:=Game.Storage.new()
	slot.folder="user://chest-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(slot.folder)
	check(slot.write(1,Game.s,true),"Chest and sockets on disk")
	d.free()
	Game.s=slot.load_slot(1)
	d=preload("res://game/world/expedition.gd").new()
	add_child(d)
	d.set_physics_process(false)
	for room in d.cave.sites.rooms:
		d.cave.sites._loot(d,room)
		d.issue_gem(room.chest,room.culture)
	check(Game.s.gems.stock==stock and G.installed(Game.s,"blade")==[id],"No repeat on real dive save")
	for file in DirAccess.get_files_at(slot.folder):DirAccess.remove_absolute(slot.folder.path_join(file))
	DirAccess.remove_absolute(slot.folder)
	d.free()

func _combat()->void:
	var base:=_fight([])
	check(base.gem_damage==0 and base.gem_procs==0,"Bare weapon")
	for id in G.LEGACY_IDS:
		var report:=_fight(["storm" if id=="ember" else "ember",id])
		check(report.gem_damage>0 and report.gem_procs>0 and report.gem_procs<=report.landed,"Payload "+id)
		if id=="vine":check(report.gem_healed==4,"Siphon clock")
		if id=="storm":check(report.damage>base.damage,"Additional targets")
		print(id,"  ",report.damage," / ",report.gem_damage," procs ",report.gem_procs)
	var combo:=_fight(["twin_fork","ember","meteor_garnet"])
	check(combo.damage>base.damage and combo.gem_damage>0,"3-gem Noita spell chain boosts live combat DPS")
	var warm:=_fight(["ember","frost"])
	var cold:=_fight(["frost","ember"])
	check(warm.gem_procs>0 and cold.gem_procs==0,"Order changes the condition")
	var scatter:=_fight(["echo","storm"],{"weapon":"scatter"})
	check(scatter.gem_procs==scatter.landed/3,"Count volleys, not pellets")
	for patch in [{"cover":true,"distance":5.0},{"pilot":"away"}]:
		var miss:=_fight(["storm","frost"],patch)
		check(miss.gem_procs==0 and miss.damage==0,"Miss has no gem path")
	var desk:=Deck.new()
	desk.size=Vector2(1440,810)
	add_child(desk)
	desk.build(Rules.resolve({}))
	desk._panel.jump_to(4)
	desk._panel._gem("frost")
	desk._panel._gem("echo")
	desk._step_once()
	check(desk.trial.cfg.gems==["frost","echo"],"Lab panel applies pair")
	desk.free()

func _film()->void:
	for target in [["ember","storm"],["storm","ember"],["frost","rift"]]:
		var desk:=Deck.new()
		desk.size=Vector2(1440,810)
		add_child(desk)
		desk.build(Rules.resolve({"target":"golem","weapon":"pulse","level":3,"still":true,"pilot":"hold","gems":target,"count":4,"distance":6.0 if target[0]=="frost" else 2.5,"health":400}))
		desk._panel.jump_to(4)
		desk.set_physics_process(false)
		for f in 44:
			for j in 3:desk._step_once()
			await _shot(1)
		check(desk.trial.gem_damage>0,"Filmed damage")
		desk.free()

func _run()->void:
	_storage()
	await _menu()
	if folder.is_empty():
		_seals()
		_loot()
		_combat()
	elif "--bench-only" not in OS.get_cmdline_user_args():await _film()
	print("GEMS · %d checks | %d failed"%[checks,errors])
	await Sound.shutdown()
	get_tree().quit(int(errors>0))
