extends "res://tests/story_trace.gd"
## Optional native hunts, driven from the actual campaign checkpoint.
## Run with the same story flags and --from=7 --until=8 --checkpoints=...
## --trace-to=... --after=... before the gate. Use --den-order=102 if
## continuing after the five days hunting field guardians. The outbound
## snapshot intentionally retains the same chapter number.
const Dens=preload("res://tests/long_side_inputs.gd")


func _campaign()->bool:
	var first:=0
	var last_den:=3
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--trace-to="):dest=arg.trim_prefix("--trace-to=")
		if arg.begins_with("--trace-index="):seq=int(arg.trim_prefix("--trace-index="))
		if arg.begins_with("--first-den="):first=int(arg.trim_prefix("--first-den="))
		if arg.begins_with("--last-den="):last_den=int(arg.trim_prefix("--last-den="))
	if not _check(dest.is_absolute_path() and DirAccess.make_dir_recursive_absolute(dest)==OK,"Absolute trace directory"):return false
	if not _check(sections.resume(self),"Real campaign morning"):return false
	if not _check(first>=0 and first<last_den and last_den<=3,"Valid range of hunts"):return false
	print("DEN DAY ",Game.s.day," district ",Game.s.world.district," gear ",Game.s.gear," protection ",Game.s.protection," rope ",Game.attr("rope")," arm ",Game.s.modules)
	var ok:=await Dens.tour(self,first,last_den)
	Game.replay_sink=null
	if ok:
		_flush()
		if not _save():return false
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--after="):
				var out:=arg.trim_prefix("--after=").simplify_path()
				if not _check(out.is_absolute_path() and out!=sections.folder.simplify_path(),"Separate morning folders"):return false
				sections.folder=out
				if not _check(DirAccess.make_dir_recursive_absolute(out)==OK,"Create departure folder"):return false
				if not sections.boundary(self,sections.first):return false
	return ok


func _operate(d,site:Dictionary)->bool:
	if not site.get("chase",false):return await super._operate(d,site)
	return Dens.play(self,d,site)
