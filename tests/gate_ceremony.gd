extends "res://tests/wyrm_test.gd"
## Art fixture. Switch residents inside the same vault and deliver a terminal
## event on a fixed beat for direct comparisons. hunt_contract and elite_test
## cover the separate hit checks and the uninterrupted playable fights.
const Elites=preload("res://game/world/dive_elites.gd")
const Dens=preload("res://game/world/deep_hunt.gd")
var shots:=""
var captured:=0


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	Game.new_scenario("endless",43)
	Game.s.gear.rope=3
	Game.s.clues=3
	Game.s.warden="B001"
	Game.s.site_x=-10
	Game.go("base")
	check(Game.start_dive(),"Start fixture")
	_mount()
	var vault:Vector2i=d.cave.vault
	_place(vault+Vector2i(1,-1))
	for n in range(1,17):
		await _encounter(n,vault)
	var cell:=Vector2i(-1,6)
	for x in range(-9,9):
		for y in range(2,8):
			d.cave._put(x,y,"bedrock" if y==7 else "air")
	_place(cell+Vector2i(4,0))
	for n in Elites.HOMES:await _encounter(n,cell)
	var f=d.fauna
	var unit:Dictionary=Elites.spawn(f,26,cell)
	f._damage(unit,1,false)
	check(f.aftermath.gates.cues.size()==1,"Ambushing an elite also wakes its den")
	f.clear_aftermath()
	check(f.aftermath.gates.cues.is_empty(),"Reset clears all visual references")
	d.free()
	# The single-basin legacy fixture has no large deep rooms. Exercise
	# the actual survey and its three seals on a continental chart.
	Game.new_game("story",42)
	Game.s.gear.rope=4
	Game.go("base")
	check(Game.start_dive(),"Start deep den fixture")
	_mount()
	for i in 4:await _den(i)
	d.free()
	await Sound.shutdown()
	print("GATE CEREMONY · %d checks | %d failed | %d stills" % [checks,failures,captured])
	get_tree().quit(1 if failures else 0)


func _place(at:Vector2i)->void:
	d.rope.center=Dive.center_of(at)
	d._update_position()
	d._reveal(at)
	d.view.cam=d.view._target()
	d.view._focus=d.view.cam


func _encounter(n:int,at:Vector2i)->void:
	var boss:=n<=16
	var key:="B%03d"%n if boss else "E%03d"%n
	var f=d.fauna
	f.mobs.clear()
	f.clear_aftermath()
	d.view._effects.clear()
	d.hint_time=0
	Game.s.bag.clear()
	d.caches.clear()
	Game.s.boss_dead=false
	var m:Dictionary
	if boss:
		Game.s.warden=key
		f.wyrm=f.Wyrm.new() if n==14 else f.Wardens.new(key)
		m=f.add("boss",at)
		f.guardian=m
	else:
		m=Elites.spawn(f,n,at)
	var initial:int=m.hp
	f.tick(DT)
	check(m.wake and m.hp==initial,key+" wake event has no life or damage adjustment")
	var cues:Array=f.aftermath.gates.cues
	check(cues.size()==1 and cues[0].code==n,key+" has exactly one family reveal")
	if cues.is_empty():return
	var saved:Array=f.packed()
	f.aftermath.gates.arrive(m)
	check(cues.size()==1 and saved==f.packed(),key+" no duplicate cue or serialized changes")
	d.view._focus=d.view._target()
	_step(27 if boss else 13)
	await _shot(key+"-1")
	check(f.aftermath.events.is_empty(),key+" no phantom corpse during presentation")
	var kills:=int(Game.s.stats.get("kills",0))
	m.hp=0
	f._defeat(m)
	f._defeat(m)
	check(not f.mobs.has(m) and Game.s.stats.kills==kills+1,key+" one kill and no target")
	check(f.aftermath.events.size()==1,key+" one defeat event")
	check(cues.is_empty() if boss else (cues.size()==1 and cues[0].who==null),key+" entrance is cancelled on defeat")
	var total:=117
	if boss:
		var event:Dictionary=f.aftermath.events[0]
		total=ceili(event.life/DT)+2
		check(event.code==n and event.life>=2.1 and event.life<=3.60,key+" resident-specific lifespan")
		check(event.variant==(0 if n==14 else n) and event.drop>=0,key+" posed body copied")
		check(f.aftermath.focus>0,key+" retains camera")
	_step(25 if boss else 12)
	await _shot(key+"-2")
	_step(32 if boss else 20)
	await _shot(key+"-3")
	if boss:
		_step(total-57-6)
		check(f.aftermath.events.size()==1 and f.aftermath.events[0].phase==4,key+" final echo after the old cutoff")
		_step(6)
	else:_step(60)
	check(f.aftermath.events.is_empty() and f.aftermath.focus==0 and cues.is_empty(),key+" no remaining cue")
	if n in [4,14,58]:await _shot(key+"-4")
	if not boss:
		# A fallen elite outlasts the surrounding den's sparks.
		_step(104)
		check(f.aftermath.remains.bodies.is_empty(),key+" physical remains expired")


func _step(count:int)->void:
	for j in count:
		d.elapsed+=DT
		d._tick_timers(DT)
		d.fauna.tick(DT)
		d.view.tick(DT)
		d.hud.tick(DT)


func _shot(label:String)->void:
	if shots.is_empty():return
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	check(image.save_png(shots.path_join(label+".png"))==OK,"Recorded "+label)
	captured+=1


func _den(i:int)->void:
	var f=d.fauna
	var key:="H%03d"%(i+1)
	f.mobs.clear()
	f.clear_aftermath()
	d.view._effects.clear()
	d.hint_time=0
	Game.s.bag.clear()
	d.caches.clear()
	var start:=false
	if i<3:
		var room:Dictionary=d.hearth.rooms[f.dens.dens[i].room]
		check(room.origin.y>=Dens.MIN_ROOF,"Deep hall for "+key)
		room.state.open=true
		room.state.looted=true
		for x in range(11):
			for y in range(4):
				d.cave._put(room.chest.x-x*room.dir,room.chest.y-y,"air")
		_place(room.chest-Vector2i(room.dir,0))
		start=f.call_hunt()
	else:
		start=f.dens.start(f,d.actor,{"title":"逆火铸钟鳐","hint":"收绳躲横波"})
	check(start,key+" summon")
	if not start:return
	_step(15)
	var m:Dictionary=f.dens.active
	check(m.hp==m.total and m.elapsed>.18,key+" undisturbed first pose")
	await _shot(key+"-1")
	var kills:=int(Game.s.stats.get("kills",0))
	m.hp=0
	if i==3:m.fins=[0,0]
	f._defeat(m)
	f._defeat(m)
	check(not f.hunting() and Game.s.stats.kills==kills+1,key+" terminal event exactly once")
	_step(16)
	check(not (f.dens.wreck if i==3 else f.dens.ashes).is_empty(),key+" remains visible")
	await _shot(key+"-2")
	_step(49)
	check(f.dens.wreck.is_empty() and f.dens.ashes.is_empty(),key+" full expiry")
