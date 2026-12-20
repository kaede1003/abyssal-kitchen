extends "res://tests/depth_events.gd"
## All four trials begin from the same surface save. Hold S for 50 m,
## never healing. Delayed reactions start exactly twelve ticks after the
## corresponding warning, using the standard reel or jet input.
const Convoy=preload("res://game/world/convoy.gd")
const Chime=preload("res://game/world/fall_chime.gd")
const DELAY:=12
var morning:=""
var results:={}


class Counted extends Chime:
	var calls:=0
	func _ring()->void:
		calls+=1


class Deck extends RefCounted:
	func rail(_d,drop:float)->float:return minf(17.,drop)


func _prepare()->bool:
	if morning.is_empty():
		Game.new_game("story",42)
		Game.go("base")
		Game.s.repaired=2
		Game.s.protection={"bit":7,"lamp":3,"rod":3,"shell":3,"mask":3}
		for id in Game.s.gear:Game.s.gear[id]=4
		Expedition.Arsenal.fit(Game.s,"pulse",[],3)
		Game.s.world.atlas.chapters={"6":{"day":1,"choice":0}}
		Game.Keepsakes.learn(Game.s,6,0)
	else:
		var src:=FileAccess.open_compressed(morning,FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
		if not check(src!=null,"Real pre-convoy morning"):return false
		var run:Dictionary=src.get_var()
		src.close()
		var slot:=FileAccess.open(Game.storage._path(1),FileAccess.WRITE)
		slot.store_buffer(run.save)
		slot.close()
		if not check(Game.read_slot(1) and not Game.storage.recovered and run.stage==7,"Load earned equipment"):return false
		print("FALL MORNING ",Game.s.day," ",run.id)
	if not check(Game.move_district(Convoy.PORT),"Move to the convoy shaft"):return false
	Game.s.site_x=Convoy.X
	return check(Game.storage.write(2,Game.s,true),"Save the unchanged morning")


func _probe()->void:
	# Preview a single real pre-impact frame without advancing physics.
	var cue:=Counted.new()
	var point:Vector2=d.fall_chime.contact
	var cell:Vector2i=d.tile_at(point)
	var index:int=cell.y*d.cave.width+d.cave.half_width+cell.x
	var was_fx:float=Game.settings.fx
	Game.settings.fx=0.
	cue.tick(d)
	check(cue.active and not cue.calls,"FX mute keeps the visual hint")
	Game.settings.fx=was_fx
	cue=Counted.new()
	Game.settings.hints=false
	cue.tick(d)
	check(not cue.active and not cue.calls,"No cue with hints disabled")
	Game.settings.hints=true
	var before:int=d.sight.visible[index]
	d.sight.visible[index]=0
	cue.tick(d)
	check(not cue.active,"Survey memory is not live visibility")
	d.sight.visible[index]=before
	var seen_before:int=d.seen[index]
	d.seen[index]=0
	cue.tick(d)
	check(not cue.active,"No hint over an unexplored tile")
	d.seen[index]=seen_before
	var old:float=d.fall_distance
	d.fall_distance=5.*d.TILE-(point.y-d.actor.y-d.FOOT.y)
	cue.tick(d)
	check(not cue.active,"Exactly five metres is safe")
	d.fall_distance=old
	var normal:float=d.rope.max_length
	d.rope.max_length=d.rope.length+7.
	cue.tick(d)
	check(not cue.active,"Taut cable before the ground")
	d.rope.max_length=normal
	var liquid:String=d.exposure
	for kind in ["water","swamp","lava"]:
		d.exposure=kind
		cue.tick(d)
		check(not cue.active,"No warning while in "+kind)
	d.exposure=liquid
	d.saga.parts[-1]=Deck.new()
	cue.tick(d)
	check(not cue.active,"Ignore a rock beneath a lift deck")
	d.saga.parts.erase(-1)
	check(cue.calls==0,"No warning sounds for safe states")
	for i in 40:cue.tick(d)
	check(cue.active and cue.calls==1,"One chime per fall")


func _run(mode:String)->void:
	if not check(Game.read_slot(2) and not Game.storage.recovered and Game.start_dive(),"Start at the same winch"):return
	mount()
	Game.settings.hints=mode!="off"
	var noticed:=[]
	var harm:=[]
	var respond:=[]
	var last:=0
	var next:=-1
	var state:=Counted.new()
	for i in 1400:
		if d.hp<=0 or d.depth>=50:break
		var hp:float=d.hp
		if next==i and mode in ["reel","jet"] and d.vel.y>0. and not d.grounded:
			respond.append(i)
			next=-1
			if mode=="jet":
				d.jet_tap()
				d.advance(DT)
			else:d.advance(DT,0,false,true)
		elif d.jet_burst>0.:
			d.advance(DT)
		else:d.advance(DT,0,true,false,Vector2.DOWN)
		if d.hp<hp:
			harm.append(int(hp-d.hp))
			print("HIT ",mode," ",i+1," depth ",d.depth," hp ",d.hp)
		state.tick(d,Vector2.DOWN,DT)
		if state.calls>last:
			check(d.fall_chime.active,"Live and instrumented forecasts agree")
			noticed.append(i+1)
			next=i+1+DELAY
			print("CUE ",mode," ",i+1," depth ",d.depth," falling ",d.fall_distance," floor ",d.fall_chime.contact)
			if mode=="ignore" and noticed.size()==1:_probe()
		if mode=="reel" and not shots.is_empty() and i+1==next-7 and noticed.size()==1:
			await RenderingServer.frame_post_draw
			check(get_viewport().get_texture().get_image().save_png(shots.path_join("fall-chime.png"))==OK,"Save warning frame")
		last=state.calls
	results[mode]={"ticks":roundi(d.elapsed/DT),"seconds":snappedf(d.elapsed,.001),"hp":d.hp,
		"fuel":snappedf(d.jet_fuel,.001),"damage":harm,"notices":noticed,"inputs":respond}
	print("FALL RESULT ",mode," ",JSON.stringify(results[mode]))
	check(d.hp>0 and d.depth==50,"Reach the same depth")
	check(state.calls==noticed.size(),"Just one warning per continuous fall")
	if mode in ["reel","jet"]:
		check(noticed.size()==2 and respond.size()==2,"Respond to both hazardous falls")
		for j in respond.size():check(respond[j]-noticed[j]==DELAY,"Human reaction delay")
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://chime-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--morning="):morning=arg.trim_prefix("--morning=")
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	Game.settings.master=1.
	Game.settings.fx=1.
	if _prepare():
		for mode in (["reel"] if not shots.is_empty() else ["off","ignore","reel","jet"]):
			await _run(mode)
		if results.size()==4:
			check(results.off.damage==[75,64] and results.off.notices.is_empty(),"Reproduce both unassisted impacts")
			check(results.ignore.damage==results.off.damage and results.ignore.ticks==results.off.ticks,"Presentation never changes motion or damage")
			check(results.reel.damage.is_empty() and results.jet.damage.is_empty(),"Reel or jet can arrest both impacts")
			print("M10_FALL ",JSON.stringify(results))
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("FALL CHIME · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
