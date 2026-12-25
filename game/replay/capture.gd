extends RefCounted
## One mutable scene in RAM, older scenes already compressed on disk.
## Consecutive identical drill/weapon commands share one time span.
const Tape=preload("res://game/replay/tape.gd")
const DiveTrack=preload("res://game/replay/dive_track.gd")
var writer:=Tape.new()
var part:Dictionary={}
var ui_origin:=false
var failed:=""
var temp:=""
var _held:=["hold",[]]
var _field_tick:=false
var _seen_markers:Dictionary={}


func begin(phase:String)->bool:
	if temp.is_empty():
		temp="user://replays/.voyage-%d-%d.akrep"%[OS.get_process_id(),Time.get_ticks_usec()]
		if not writer.create(temp,"航行记录",int(Game.s.seed_id)):
			failed=writer.error
			return false
	part={"title":"第 %d 天 · %s"%[Game.s.day,Game.PHASE_NAMES[phase]],"phase":phase,
		"state":Game.s.duplicate(true),"ticks":0,"events":[],
		"extra":{"motion":Game.settings.motion,"hints":Game.settings.hints,"large_text":Game.settings.large_text}}
	_held=["hold",[]]
	_field_tick=false
	_seen_markers.clear()
	return true


func mark(kind:String,label:String,dedupe_key:String="")->bool:
	if part.is_empty() or not failed.is_empty():return false
	if kind not in ["boss","elite"]:return false
	var clean:=label.strip_edges().left(120)
	if clean.is_empty():return false
	if not dedupe_key.is_empty() and _seen_markers.has(dedupe_key):return false
	var extra:Dictionary=part.extra
	if not extra.has("markers") or not extra["markers"] is Array:
		extra["markers"]=[]
	var list:Array=extra["markers"]
	if list.size()>=Tape.MAX_MARKERS:return false
	if not dedupe_key.is_empty():_seen_markers[dedupe_key]=true
	list.append({"tick":int(part.ticks),"kind":kind,"label":clean})
	return true


func seal()->bool:
	if part.is_empty():return failed.is_empty()
	part.ticks=maxi(part.ticks,1)
	if not writer.append(part):
		failed=writer.error
		return false
	part={}
	return true


func ticks()->int:
	return int(writer.info.get("total",0))+int(part.get("ticks",0))


func event(op:String,data:Array)->void:
	if part.is_empty() or not failed.is_empty():return
	var queue:Array=part.events
	if op in ["d","recall","hold"]:
		if _held[0]!=op or _held[1]!=data:
			_held=[op,data]
			queue.append([part.ticks,op,data])
		part.ticks+=1
		_field_tick=true
	elif op=="move" and not queue.is_empty() and queue.back()[0]==part.ticks and queue.back()[1]=="move":
		queue.back()[2]=data
	else:
		queue.append([part.ticks,op,data])
	if queue.size()>Tape.MAX_EVENTS:failed="本段操作过多，无法写入录像"


func fixed_step(screen)->void:
	if part.is_empty():return
	if part.phase=="dive":
		# Menus take real time but do not advance oxygen or enemies.
		if not _field_tick:event("hold",[])
		_field_tick=false
		DiveTrack.sample_encounters(screen,self)
	else:
		part.ticks+=1
		if screen.has_method("_process"):screen._process(1./60.)


func cancel()->void:
	writer.close()
	part={}
	_seen_markers.clear()
	if not temp.is_empty() and FileAccess.file_exists(temp):DirAccess.remove_absolute(temp)
	temp=""


func export_to(path:String,title:String)->bool:
	if not path.is_absolute_path() or path.begins_with("res://") or path.get_extension().to_lower()!="akrep":
		failed="请选择 .akrep 文件"
		return false
	var dest:=ProjectSettings.globalize_path(path).simplify_path()
	if DirAccess.make_dir_recursive_absolute(dest.get_base_dir())!=OK or FileAccess.file_exists(dest):
		failed="无法写入，请选择新文件名"
		return false
	if not seal() or not writer.finish(title):
		if failed.is_empty():failed=writer.error
		return false
	var stage:=dest+".new-%d"%Time.get_ticks_usec()
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(temp),stage)==OK and DirAccess.rename_absolute(stage,dest)==OK:
		cancel()
		return true
	if FileAccess.file_exists(stage):DirAccess.remove_absolute(stage)
	# Keep the completed tape in the user's library even if the external
	# path disappeared, e.g. an unplugged USB drive during export.
	var recovery:="user://replays/航行备份-%d.akrep"%Time.get_ticks_usec()
	if DirAccess.rename_absolute(temp,recovery)==OK:temp=recovery
	failed="外部写入失败，录像保存在 "+ProjectSettings.globalize_path(temp)
	return false
