extends RefCounted
## Morning boundaries for replaying one verified campaign in parts.
## --estimate --checkpoints=/absolute/folder creates the reference run.
## --movie=/absolute/part.mp4 --checkpoints=/same/folder --from=3 --until=5
## loads the exact morning and checks both outgoing saves against that run.
## With --append, a new boundary can be recorded in the same pass. Existing
## boundaries are still checked. A mismatch retains both files and fails.
var log_prefix:=""
var end:=6
const METRICS:=["days_mined","shift_time","depth_time","cores","spent","sales","dishes",
	"bought","harvested","saves","initial","local_meals","deep_brew","local_days",
	"_first","_shown","_travelled"]
var first:=0
var last:=6
var folder:=""
var compare:=false
var append:=false

func configure(recording:bool,chapters:=false)->bool:
	end=10 if chapters else 7
	last=end
	compare=recording
	for arg in OS.get_cmdline_user_args():
		if arg=="--verify":compare=true
		if arg=="--append":append=true
		if arg.begins_with("--checkpoints="):folder=arg.trim_prefix("--checkpoints=")
		elif arg.begins_with("--from="):first=arg.trim_prefix("--from=").to_int()
		elif arg.begins_with("--until="):last=arg.trim_prefix("--until=").to_int()
	if first<0 or last>end or first>=last:return false
	if folder.is_empty():return first==0 and last==end and not append
	return folder.is_absolute_path() and DirAccess.make_dir_recursive_absolute(folder)==OK

func _file(at:int)->String:
	return folder.path_join("morning-%02d.bin"%at)

func _keys(pilot)->Array:
	return METRICS+pilot._clock_keys() if pilot.has_method("_clock_keys") else METRICS


func _ledger(pilot)->Dictionary:
	var values:Dictionary={}
	for key in _keys(pilot):values[key]=pilot.get(key)
	return values

func _identity()->String:
	var data:Dictionary=Game.s.duplicate()
	data.erase("saved_at")
	return JSON.stringify(data,"",true,true).sha256_text()

func resume(pilot)->bool:
	var snap:=FileAccess.open_compressed(_file(first),FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
	if not snap:return false
	var run:Variant=snap.get_var()
	snap.close()
	if not run is Dictionary or run.get("stage")!=first or not run.get("pilot") is Dictionary:return false
	for key in _keys(pilot):
		if not run.pilot.has(key):return false
	if not run.get("save") is PackedByteArray:return false
	var out:=FileAccess.open(Game.storage._path(1),FileAccess.WRITE)
	if not out:return false
	out.store_buffer(run.save)
	out.close()
	if not Game.read_slot(1) or Game.storage.recovered or _identity()!=run.id:return false
	if Game.s.seed_id!=42 or Game.s.mode!="story" or Game.s.phase!="base" or Game.s.evening:return false
	for key in _keys(pilot):pilot.set(key,run.pilot[key])
	print(log_prefix+"RESUME ",first," · day ",Game.s.day," · ",run.id)
	return true

func boundary(pilot,at:int)->bool:
	print(log_prefix+"MORNING ",at," · day ",Game.s.day," · ",pilot.film.frames," frames · ",pilot.film.renders," renders")
	if folder.is_empty():return true
	# The timing runner stops at orbit, before the next landing.
	if not (at==end and pilot.has_method("_clock_keys") and Game.s.phase=="space"):
		if Game.s.phase!="base" or Game.s.evening:return false
	var id:=_identity()
	var values:=_ledger(pilot)
	if compare and not (append and not FileAccess.file_exists(_file(at))):
		var reference:=FileAccess.open_compressed(_file(at),FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
		if not reference:return false
		var run:Variant=reference.get_var()
		reference.close()
		if not run is Dictionary or run.get("id")!=id or run.get("pilot")!=values:
			if run is Dictionary:
				var actual_copy:=FileAccess.open(_file(at)+".actual.sav",FileAccess.WRITE)
				if actual_copy:
					actual_copy.store_buffer(FileAccess.get_file_as_bytes(Game.storage._path(1)))
					actual_copy.close()
				var raw:String=run.save.get_string_from_utf8()
				var actual:Dictionary=Game.s.duplicate()
				var reference_state:Dictionary=Game.storage._as_ints(JSON.parse_string(raw.substr(raw.find("\n")+1)))
				actual.erase("saved_at")
				reference_state.erase("saved_at")
				_diff("",reference_state,actual)
				_diff("pilot",run.pilot,values)
			push_error("Replay differs on morning %d, got %s"%[at,id])
			return false
		print(log_prefix+"MATCH ",at," · ",id)
		return true
	var data:=FileAccess.get_file_as_bytes(Game.storage._path(1))
	if data.is_empty():return false
	var snap:=FileAccess.open_compressed(_file(at),FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
	if not snap:return false
	var ok:=snap.store_var({"stage":at,"id":id,"save":data,"pilot":values})
	snap.close()
	if ok:print(log_prefix+"CHECKPOINT ",at," · ",id)
	return ok


var _issues:=0
func _diff(label:String,left:Variant,right:Variant)->void:
	if _issues>15 or left==right:return
	if left is Dictionary and right is Dictionary:
		for key in left:_diff(label+"."+str(key),left[key],right.get(key))
		for key in right:
			if not left.has(key):_diff(label+"."+str(key),null,right[key])
	elif left is Array and right is Array and left.size()==right.size():
		for i in left.size():_diff(label+"["+str(i)+"]",left[i],right[i])
	else:
		_issues+=1
		print("REPLAY DIFF ",label," ",str(left).left(150)," -> ",str(right).left(150))
