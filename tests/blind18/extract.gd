extends Node
## Restore just the four pre-dive states from M17's published Voyage.akrep.
## Old commands and old end-of-dive metrics never reach an approach run.
const Tape:=preload("res://game/replay/tape.gd")
const Bench:=preload("res://tests/blind18/bench.gd")
# The public replay merges consecutive base segments. Raw trace indices stay in the filenames.
const PARTS:={206:133,207:137,208:202,181:207}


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
	if not ok:push_error("Expected --tape=<M17 Voyage.akrep> --joined=<empty directory> "+tape.error)
	await Sound.shutdown()
	get_tree().quit(int(not ok))


func _extract(tape,folder:String)->bool:
	if not str(tape.info.game_version).begins_with("0.17."):return false
	var selected:={}
	for goal in Bench.FIRST:
		var index:int=Bench.FIRST[goal]
		var block:Dictionary=tape.get_part(PARTS[goal])
		if block.get("phase")!="dive" or block.extra.get("goal")!=goal or block.state.world.size()!=5:return false
		var path:=folder.path_join("%04d-dive.json"%index)
		if FileAccess.file_exists(path):return false
		selected[path]={"state":block.state,"extra":{"goal":goal}}
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:return false
	for path in selected:
		var f:=FileAccess.open(path,FileAccess.WRITE)
		if not f or not f.store_string(JSON.stringify(selected[path],"",false,true)):return false
		f.close()
		print("APPROACH FIXTURE ",selected[path].extra.goal," ",path)
	return true
