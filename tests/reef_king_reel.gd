extends "res://tests/depth_events.gd"
## Four true campaign checkpoints, each replayed in Expedition.advance().
## A late dodge and a manually aimed deflection are made through the same
## weapon, rope and movement controls as a live player. No state overrides.
const Driver=preload("res://tests/reef_king_inputs.gd")
const Patterns=preload("res://game/world/reef_king_patterns.gd")
const NAMES:=["fork","lance","surge","crush"]
var recording=preload("res://tests/story_recorder.gd").new()
var folder:=""


func _sample(name:String)->void:
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(name+".png"))==OK,"Snapshot "+name)


func _play(code:String)->void:
	var file:=FileAccess.open(folder.path_join(code+".bin"),FileAccess.READ)
	if not check(file!=null,"Source "+code):return
	var saved:Dictionary=file.get_var()
	file.close()
	if not check(Game.storage.write(1,saved,true) and Game.read_slot(1) and not Game.storage.recovered,"Replay real checkpoint"):return
	mount()
	var h=d.reef.parts[3]
	var m:Dictionary=h.task
	var serial:int=m.pattern.number
	if not check(m.phase=="siege" and m.pattern.form==code,"Intended attack"):return
	var impact:=roundi((m.duration-m.clock)*60.)
	var first:=maxi(0,impact-119)
	var before:float=d.hp
	var deflected:=false
	var start:int=recording.frames
	if recording.enabled:recording.mark("reef · "+Patterns.title(h))
	for tick in range(first+150):
		if d.hp<=0 or not h.active():break
		var remaining:=impact-tick
		if m.pattern.number==serial and code=="lance" and not m.pattern.cut:
			if remaining>71:
				d.advance(DT,0,d.actor.y<h.root_pos().y-2.)
			else:
				d.advance(DT,0,false,false,Vector2.ZERO,d.actor.direction_to(Patterns.spear(h)))
				deflected=m.pattern.cut
		elif remaining>98:
			d.advance(DT,0,false,false,Vector2.ZERO,d.actor.direction_to(h.weak()))
		else:
			Driver.step(d,h.site)
		if tick<first:continue
		if recording.due(DT):await recording.sample()
		if not shots.is_empty() and remaining in [91,51,13,-9]:
			await _sample(code+"-"+str(remaining))
	print("REEL ",code," hp ",before," -> ",d.hp," cut ",deflected," frames ",recording.frames-start)
	if recording.enabled:check(recording.frames-start==60,"Sixty real frames")
	d.free()


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://reef-reel-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--checkpoints="):folder=arg.trim_prefix("--checkpoints=")
		if arg.begins_with("--only="):only=arg.trim_prefix("--only=")
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	if check(recording.open(self),"Movie encoder"):
		for code in NAMES:
			if only.is_empty() or only==code:await _play(code)
		check(await recording.close(),"Finalize film")
	if is_instance_valid(d):d.free()
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("KING REEL · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
