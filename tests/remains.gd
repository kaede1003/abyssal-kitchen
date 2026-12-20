extends Node
## Production Expedition + death simulation. The combat lab only replaces
## initial placement, inputs, test HUD and writes to the user's campaign.
const Trial=preload("res://tests/combat_lab/trial.gd")
var checks:=0
var failures:=0
var proof:=""


func _check(value:bool,note:String)->void:
	checks+=1
	if not value:
		push_error(note)
		failures+=1


func _arena(foe:String,basin:="air")->Trial:
	var d:=Trial.new()
	var native:bool=foe in Trial.Fauna.Native.KINDS or foe=="hound"
	d.configure({"target":"crab" if native else foe,"weapon":"lance","level":4,"count":1,
		"distance":4.5,"seconds":8,"pilot":"manual","armor":4})
	add_child(d)
	if native:
		# These are normally activated by wildlife slots rather than
		# the range selector. Install a real slot in the same cave.
		Game.s.world.life={"taken":{},"roster":[]}
		d.fauna.mobs.clear()
		var slot:={"x":2,"y":28}
		if foe=="hound":Trial.Fauna.Hound.install(d,slot)
		else:Trial.Fauna.Native.install(d,slot,foe)
		d.foe=d.fauna.mobs[0]
		d.foe.wake=true
		d.cfg.still=true
	if foe=="bat":
		d.foe.p+=Vector2(0,-36)
		d.foe.home=d.foe.p
		d.foe.target=d.foe.p
	if basin!="air":
		for y in range(29,32):
			for x in range(0,11):
				d.cave._put(x,y,"bedrock" if y==31 or x==0 or x==10 else basin)
		d.cave.volume=Trial.Caverns.Relief.new(d.cave._grid,Trial.Caverns.WIDTH,d.cave.gate,d.cfg.seed)
		d.cave.physics=Trial.Caverns.Strata.new()
		d.cave.physics.native_roots(d.cave)
		d.cave.physics.setup(d.cave,{})
	return d


func _fire(d:Trial)->void:
	d.step({} if d.frame<12 else {"shot":d.actor.direction_to(d.foe.p),"assist":true})


func _case(foe:String,basin:="air",motion:=true)->void:
	Game.settings.motion=motion
	var d:=_arena(foe,basin)
	var sim=d.fauna.aftermath.remains
	var id:String=d.fauna.LOOT[d.foe.kind]
	var before:=Game.count(id,true)
	var living:Array=d.fauna.packed()
	var count:=living.size()
	_check(count>1 if foe=="skater" else count==1,"Skaters arrive in a group. Others are solitary.")
	var label:="%s in %s, motion %s "%[foe,basin,str(motion)]
	while d.outcome.is_empty():_fire(d)
	_check(d.outcome=="clear" and d.meter.kills==count,label+"live kill")
	_check(sim.bodies.size()==count,label+"one death pose per creature")
	_check(d.fauna.packed().is_empty(),label+"nothing to hit or restore")
	_check(Game.count(id,true)==before+1,label+"immediate drop")
	if sim.bodies.is_empty():
		d.free()
		return
	var body:Dictionary=sim.bodies[0]
	var loot:Dictionary=Game.s.bag.duplicate()
	if foe=="crab" and basin=="air":
		var loaded:=Trial.Fauna.new()
		loaded.setup(d,living,true)
		_check(loaded.mobs.size()==1 and loaded.aftermath.remains.bodies.is_empty(),"pre-kill snapshot loads intact")
		for i in 2:
			loaded=Trial.Fauna.new()
			loaded.setup(d,d.fauna.packed(),true)
			_check(loaded.mobs.is_empty() and loaded.aftermath.remains.bodies.is_empty() and Game.s.bag==loot,"dead bodies stay absent on reload")
	d.fauna._defeat(d.foe)
	_check(Game.s.bag==loot and sim.bodies.size()==count,label+"no replayed loot")
	_check(d.foe.kind==body.kind and int(d.foe.elite)==body.elite,label+"original species")
	if not motion:_check(body.v.is_zero_approx(),label+"no recoil")
	for tick in 210:
		d.advance(Trial.DT)
		if tick==(46 if not motion else 63):
			_check(sim.bodies.size()==count and body.p.is_finite(),label+"persistent after hit FX")
			if motion and not d.foe.elite:_check(body.p.x>body.origin.x,label+"knockback")
			if basin=="air":_check(body.ground and body.touch>0.,label+"floor")
		if tick==49 and not proof.is_empty():
			d.scale=Vector2.ONE*2.22
			d.position=Vector2(720,435)-Vector2(255,194)*3.*d.scale
			await RenderingServer.frame_post_draw
			var frame:=get_viewport().get_texture().get_image()
			var path:=proof.path_join("%s-%s-%s.png"%[foe,basin,motion])
			_check(frame.save_png(path)==OK,"review frame "+path)
		if tick==80 and basin=="water":
			if foe=="bat":_check(absf(body.p.y-580.)<6.,label+"buoyancy")
			else:_check(body.p.y>590.,label+"sinking")
		if tick==146 and d.foe.elite:_check(not sim.bodies.is_empty(),label+"elite lasts longer")
	if basin!="air":_check(body.splash>0.,label+"surface entry")
	if basin in ["swamp","lava"]:_check(body.life<2.36,label+"acid / heat")
	if not motion:_check(body.life<=1.05 and body.p.x==body.origin.x,label+"shortened, no flight")
	_check(sim.bodies.is_empty(),label+"expired")
	_check(Game.s.bag==loot,label+"no second payout after erosion")
	print("REMAINS ",label," kill tick ",d.frame," land ",snappedf(body.touch,.01)," splash ",snappedf(body.splash,.01)," ttl ",snappedf(body.life,.01)," final ",body.p)
	d.free()


func _full_pack()->void:
	Game.settings.motion=true
	var d:=_arena("crab")
	var carried:=Game.carry("meat",100)
	while d.outcome.is_empty():_fire(d)
	_check(d.caches.size()==1 and d.caches[0].items=={"meat":1},"Full bag leaves exactly one drop on kill")
	var caches:Array=d.caches.duplicate(true)
	d.fauna._defeat(d.foe)
	for i in 161:d.advance(Trial.DT)
	_check(d.caches==caches and d.fauna.aftermath.remains.bodies.is_empty(),"Caches stay still after the body rolls and expires")
	Game.s.bag.meat-=1
	for i in 120:
		d.advance(Trial.DT,1)
		if d._closest_cache()>=0:break
	d.collect_cache()
	_check(d.caches.is_empty() and Game.count("meat",true)==carried,"Walk up and recover the cached meat once")
	d.free()


func _cap()->void:
	Game.settings.motion=true
	var d:=_arena("E026")
	var sim=d.fauna.aftermath.remains
	sim.spawn(d,d.foe,d.actor,false)
	var original:Dictionary=sim.bodies.front()
	var m:Dictionary=d.fauna.add("mole",d.room)
	for i in 64:sim.spawn(d,m,d.actor,true)
	_check(sim.bodies.size()==sim.MAX_BODIES and sim.bodies.front()==original,"retain elite under pressure")
	_check(sim.bodies.back().v.y>0.,"crushed bodies driven down")
	var slots:=Node2D.new()
	d.add_child(slots)
	sim.display(slots,Vector2(-240,370))
	_check(slots.get_child_count()==sim.MAX_BODIES,"bounded visible models")
	sim.display(slots,Vector2(800,370))
	_check(not slots.get_child(0).visible and slots.get_child(0).event.is_empty(),"offscreen culling")
	sim.display(slots,Vector2(-240,370))
	_check(slots.get_child_count()==sim.MAX_BODIES,"reuse render pool")
	d.fauna.clear_aftermath()
	_check(sim.bodies.is_empty(),"reset with encounter")
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof=") and DisplayServer.get_name()!="headless":
			proof=arg.trim_prefix("--proof=")
			DirAccess.make_dir_recursive_absolute(proof)
	for kind in ["crab","golem","bat","slime","mole","E026","E058","E092","fruit_ape","sun_tail","skater","hound"]:await _case(kind)
	await _case("bat","water")
	await _case("golem","water")
	await _case("crab","swamp")
	await _case("golem","lava")
	await _case("crab","air",false)
	_full_pack()
	_cap()
	print("REMAINS CONTRACT ",checks," checks | ",failures," failed")
	await Sound.shutdown()
	get_tree().quit(int(failures!=0))
