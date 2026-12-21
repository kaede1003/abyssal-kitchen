extends Node
## Measure the actual path at 60 Hz. Inputs come from story_trace.gd before any
## presentation pauses. Re-simulate on the matching game version, never alter
## the replay or the save. Consume the resulting JSON with deep_compare.py.
const Track=preload("res://game/replay/dive_track.gd")
const FORMAT:=1


class Observer:
	extends "res://game/world/expedition.gd"
	var cuts:=[]
	var step_index:=0

	func _excavate(cell:Vector2i,blast:bool)->void:
		var material:=cave.tile(cell.x,cell.y)
		var before:=int(Game.s.stats.get("mined",0))
		super._excavate(cell,blast)
		if Game.s.stats.get("mined",0)>before:
			cuts.append([step_index,cell.x-Game.s.site_x,cell.y,material,int(blast)])


func _ready()->void:
	Game.test_mode=true
	Game.replay_playing=true
	Sound.set_levels(0,0,0)
	var source:=""
	var dest:=""
	var first:=1
	var last:=9999
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--trace-to="):source=arg.trim_prefix("--trace-to=")
		if arg.begins_with("--metrics="):dest=arg.trim_prefix("--metrics=")
		if arg.begins_with("--first="):first=int(arg.trim_prefix("--first="))
		if arg.begins_with("--last="):last=int(arg.trim_prefix("--last="))
	var success:=source.is_absolute_path() and dest.is_absolute_path() and DirAccess.dir_exists_absolute(source) and DirAccess.make_dir_recursive_absolute(dest)==OK
	var matches:=0
	var reused:=0
	var skipped:=0
	if success:
		for name in DirAccess.get_files_at(source):
			if not name.ends_with("-dive.json"):continue
			var path:=source.path_join(name)
			var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
			if not raw is Dictionary:
				success=false
				break
			var part:Dictionary=Game.storage._as_ints(raw)
			if part.state.mode!="story" or part.extra.depth<=100 or part.state.day<first or part.state.day>last:
				skipped+=1
				continue
			var key:=FileAccess.get_sha256(path)
			var output:=dest.path_join(key+".json")
			if FileAccess.file_exists(output):
				var cached:Variant=JSON.parse_string(FileAccess.get_file_as_string(output))
				if not cached is Dictionary or cached.get("source_sha256")!=key or cached.get("format")!=FORMAT or cached.get("version")!=ProjectSettings.get_setting("application/config/version"):
					push_error("Invalid metrics cache. Choose a fresh --metrics directory.")
					success=false
					break
				reused+=1
				continue
			print("MEASURE ",name," day ",part.state.day," ",part.title," ",part.ticks)
			if not _measure(part,key,output):
				push_error("Replay divergence at "+path)
				success=false
				break
			matches+=1
			print("MATCH ",name)
			await get_tree().process_frame
	await Sound.shutdown()
	print("DEPTH METRICS · ",matches," replayed · ",reused," cached · ",skipped," skipped · ",int(not success)," failed")
	get_tree().quit(int(not success))


func _measure(part:Dictionary,key:String,output:String)->bool:
	if part.phase!="dive" or not Game.storage._valid(part.state):return false
	Game.s=part.state
	var d:=Observer.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_process(false)
	d.set_physics_process(false)
	var samples:=[]
	var valid:=_play(part,d,samples)
	if valid:
		var f:=FileAccess.open(output+".tmp",FileAccess.WRITE)
		var data:={"format":FORMAT,"source_sha256":key,"version":ProjectSettings.get_setting("application/config/version"),
			"day":part.state.day,"ticks":part.ticks,"path":samples,"cuts":d.cuts}
		valid=f!=null and f.store_string(JSON.stringify(data))
		if f:f.close()
		if valid:valid=DirAccess.rename_absolute(output+".tmp",output)==OK
	else:print("Expected ",part.extra," got ",[d.hp,d.elapsed,d.deepest,Game.s.debrief])
	d.free()
	return valid


func _play(part:Dictionary,d:Observer,samples:Array)->bool:
	var events:Array=part.events
	var next:=0
	var control:=[]
	var start_x:float=Game.s.site_x+.5
	for tick in range(part.ticks+1):
		if tick>0 and tick%18000==0:print("STEP ",tick," / ",part.ticks)
		d.step_index=tick
		var recall:=false
		while next<events.size() and events[next][0]==tick:
			var e:Array=events[next]
			next+=1
			if not Track.valid(e[1],e[2]):return false
			match e[1]:
				"d":control=e[2]
				"recall":recall=true
				"dive":
					if not Track.command(d,e[2]):return false
		if tick==part.ticks:break
		if Game.s.phase!="dive":continue
		if recall:
			Track.recall(d)
			continue
		if control.is_empty():return false
		var old_time:=d.elapsed
		var boss:=d.major_combat() or not d.fauna.dens.active.is_empty() or d.reef.performance()!=null
		var hp_before:=d.hp
		Track.step(d,control)
		if d.elapsed<=old_time:continue
		# Position in centimeters relative to the selected well. Depth follows
		# the HUD at feet level. Drill code 1 matches the exact M15 definition.
		var drill:=0
		if control[3]!=0 or control[4]!=0:
			drill=1 if control[0]==0 and absf(control[3])<.001 and control[4]>0 else 2
		var attack:bool=control[5]!=0 or control[6]!=0 or d.firing>0. or d.hp<hp_before
		samples.append([tick,roundi((d.actor.x/d.TILE-start_x)*100.),d.depth,int(control[0]),drill,int(attack),int(boss)])
	return next==events.size() and Game.s.phase=="base" and not Game.s.debrief.get("dead",true) and Game.s.debrief.haul==part.extra.haul and is_equal_approx(d.hp,part.extra.hp) and is_equal_approx(d.elapsed,part.extra.elapsed) and d.deepest==part.extra.depth
