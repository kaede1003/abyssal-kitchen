extends Node
## Recreate the five inputs from the published M16 replay, with no old
## controller events or end-of-run metadata. Refuse to replace any file.
const Tape=preload("res://game/replay/tape.gd")
const INDEX:={126:241,206:255,207:262,208:381,181:388}


func _ready()->void:
	Game.test_mode=true
	var source:=""
	var folder:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tape="):source=arg.trim_prefix("--tape=")
		if arg.begins_with("--joined="):folder=arg.trim_prefix("--joined=")
	var tape:=Tape.new()
	var ok:=folder.is_absolute_path() and tape.open(source) and _extract(tape,folder)
	tape.close()
	if not ok:push_error("Need published M16 story .akrep and unused destination: "+tape.error)
	await Sound.shutdown()
	get_tree().quit(int(not ok))


func _extract(tape,folder:String)->bool:
	if not str(tape.info.game_version).begins_with("0.16."):return false
	var selected:={}
	for index in tape.info.parts.size():
		if tape.info.parts[index].phase!="dive":continue
		var block:Dictionary=tape.get_part(index)
		if block.is_empty():return false
		var goal:int=block.extra.get("goal",0)
		if goal not in INDEX or block.state.world.size()!=5:continue
		if selected.has(goal):return false
		selected[goal]=block.state
	if selected.size()!=INDEX.size():return false
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:return false
	for goal in selected:
		var path:=folder.path_join("%04d-dive.json"%INDEX[goal])
		if FileAccess.file_exists(path):return false
		var f:=FileAccess.open(path,FileAccess.WRITE)
		if not f or not f.store_string(JSON.stringify({"state":selected[goal],"extra":{"goal":goal}},"",false,true)):return false
		f.close()
		print("START ",goal," day ",selected[goal].day," ",path)
	return true
