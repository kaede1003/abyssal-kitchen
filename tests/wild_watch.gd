extends "res://tests/story_campaign.gd"
## Replay a single genuine campaign departure, optionally stopping at recall.
## --wild-slots=/run/wilds --wild-start=2 --pick=1 --dive-only
## Index 0..3. Add --action-only to skip the approach too.
var dive_only:=false
var action_only:=false


func _campaign()->bool:
	var index:=-1
	var pick:=0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--wild-start="):index=int(arg.trim_prefix("--wild-start="))
		if arg.begins_with("--pick="):pick=int(arg.trim_prefix("--pick="))
		if arg=="--action-only":action_only=true
		if arg=="--dive-only":dive_only=true
	dive_only=dive_only or action_only
	if not _check(index in range(4) and pick in [0,1],"Choose a habitat and its ending"):return false
	var slots=WildInputs.snapshots(self)
	slots.first=index+1
	if not _check(slots.folder.is_absolute_path() and slots.resume(self),"Resume the pre-habitat save"):return false
	sections.last=1
	return await WildInputs.visit(self,index,pick,true)


func _enter(shaft:int)->bool:
	var show:=film.enabled
	if dive_only:film.enabled=false
	var ok:=await super._enter(shaft)
	film.enabled=show
	return ok


func _reach(d,item:Dictionary,station:bool)->bool:
	var show:=film.enabled
	if action_only:film.enabled=false
	var ok:=await super._reach(d,item,station)
	film.enabled=show
	return ok
