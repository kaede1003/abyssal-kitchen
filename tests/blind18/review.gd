extends "res://tests/depth_events.gd"
## Combine only the captured decisions. Each input clip already completed
## and replayed the mission from its own independent pre-entry save.
const Tape=preload("res://game/replay/tape.gd")
const Capture=preload("res://game/replay/capture.gd")
const FILES:=["Moons","Train","Stove","Crew"]
var output:=""


func _join(folder:String)->void:
	var parts:=[]
	for name in FILES:
		var reader:=Tape.new()
		if not check(reader.open(folder.path_join(name+".akrep")),reader.error):return
		parts.append(reader.get_part(0))
		reader.close()
	var packed:=Tape.new()
	var path:=output.path_join("Exploration.akrep")
	if not check(packed.create(path,"顺流探井 · 四处深层机关",parts[0].state.seed_id),packed.error):return
	for part in parts:
		if not check(packed.append(part),packed.error):return
	if not check(packed.finish(),packed.error):return
	if not check(packed.open(path),packed.error):return
	for i in parts.size():
		check(packed.get_part(i)==parts[i],"Keep the full original state and controls")
	print("EXPLORATION ",packed.info)
	packed.close()


func _demo()->void:
	var recorder:=Capture.new()
	var evidence:=[]
	for rank in [1,2,4]:
		Game.new_game("story",107)
		Game.s.world.continent.relief=107
		Game.s.site_x=-40
		Game.s.gear.pulse=rank
		Game.go("base")
		check(Game.start_dive(),"Launch")
		check(recorder.begin("dive"),"Record")
		recorder.part.title="脉冲枪 · %d 级"%rank
		mount()
		Game.replay_sink=recorder
		key(KEY_Q)
		var changed:int=Game.s.stats.get("mined",0)
		for tick in 420:
			d.advance(DT,0,false,false,Vector2.ZERO,Vector2.DOWN if tick>=45 and tick<340 else Vector2.ZERO)
		var count:int=Game.s.stats.get("mined",0)-changed
		print("PULSE ",rank," hit ",count," depth ",d.depth," at ",d.actor," floor ",d.cave.tile(Game.s.site_x,d.depth))
		evidence.append([d.actor,d.hp,d.cave._grid.duplicate(),Game.s.stats.duplicate()])
		check((count==0 if rank==1 else count>0),"Rank matters on this outcrop")
		Game.replay_sink=null
		check(recorder.seal(),"Seal")
		d.free()
	if failures:
		recorder.cancel()
		return
	var path:=output.path_join("Fracture.akrep")
	if not check(recorder.export_to(path,"同一井口 · 武器破岩对照"),recorder.failed):return
	var tape:=Tape.new()
	if not check(tape.open(path),"Review"):return
	Game.replay_playing=true
	for i in 3:
		var clip:=tape.get_part(i)
		Game.s=clip.state
		Game._prepare_biomes()
		mount()
		var idx:=0
		var held:=[]
		for frame in clip.ticks:
			while idx<clip.events.size() and clip.events[idx][0]==frame:
				var row:Array=clip.events[idx]
				if row[1]=="d":held=row[2]
				elif row[1]=="dive":Expedition.Track.command(d,row[2])
				idx+=1
			Expedition.Track.step(d,held)
		check([d.actor,d.hp,d.cave._grid,Game.s.stats]==evidence[i],"Same shot damage and physical openings")
		d.free()
	Game.replay_playing=false
	tape.close()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):output=arg.trim_prefix("--out=")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--clips="):_join(arg.trim_prefix("--clips="))
		if arg=="--walls":_demo()
	await Sound.shutdown()
	print("REVIEW · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
