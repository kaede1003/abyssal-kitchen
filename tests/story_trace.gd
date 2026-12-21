extends "res://tests/story_campaign.gd"
## Capture one fresh run. Use a new, absolute output folder for each route.
## godot --headless --fixed-fps 60 res://tests/story_trace.tscn -- --chapters \
##   --convoy --crossroads --wilds --all-hands --trace-to=/tmp/story
## Then run story_pack.tscn -- --trace-to=/tmp/story --output=/tmp/story.akrep
## For a short check, capture --checkpoints=/tmp/test --until=1 and pack
## with --prefix=11. No capture changes the live game's active profile.

var dest:=""
var seq:=0
var current:Dictionary={}
var goal_no:=0
var place:=""
var last:Array=[]
var ui_origin:=false


func _campaign()->bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--trace-to="):dest=arg.trim_prefix("--trace-to=")
		if arg.begins_with("--trace-index="):seq=int(arg.trim_prefix("--trace-index="))
	if not _check(dest.is_absolute_path() and DirAccess.make_dir_recursive_absolute(dest)==OK,"Absolute trace directory"):return false
	if not _check(not film.enabled and Game.replay_sink==null,"Record one input stream at a time"):return false
	var ok:=await super._campaign()
	Game.replay_sink=null
	_flush()
	return ok


func _flush()->void:
	if current.is_empty():return
	var path:=dest.path_join("%04d-%s.json"%[seq,current.phase])
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if not _check(f!=null and f.store_string(JSON.stringify(current,"",false,true)),"Record "+path):return
	f.close()
	print("TRACE ",seq," ",current.phase," ",current.title," day ",current.state.day," ticks ",current.ticks," ops ",current.events.size())
	seq+=1
	current={}
	last=[]


func _part(title:String,ticks:int,metadata:Dictionary={})->void:
	_flush()
	current={"title":title,"phase":Game.s.phase,"state":Game.s.duplicate(true),"events":[],"ticks":ticks,"extra":metadata}


func event(op:String,data:Array)->void:
	if op!="d" or last!=data:current.events.append([current.ticks,op,data])
	last=data if op=="d" else []
	if op in ["d","recall"]:current.ticks+=1


func _note(label:String,args:Array=[])->void:
	match label:
		"goal":
			goal_no=args[0]
			place=args[1].get("title",args[2].get("title","井下 %d"%goal_no))
		"camp":_part("启程",100,{"shaft":args[0]})
		"buy","upgrade","repair","fuel","launch","materials","tune","rig","merchant","rover_craft","rover_mount","talk","chop","surface_hunt":
			_part(label,80,{"action":label,"args":args})
		"dive":
			_part(place,0,{"goal":goal_no})
			Game.replay_sink=self
		"banked":
			Game.replay_sink=null
			current.extra.merge({"haul":args[0],"hp":args[1],"elapsed":args[2],"depth":args[3]})
			_flush()
			_part("返航",90)
		"dinner":_part("晚市",0,{"dish":args[0],"course":args[1],"tasting":args[2]})
		"report":
			current.extra.report=args[0].duplicate(true)
			_flush()
		"credits","space","end":_part(label,600)


func _cutscene()->void:
	_part(Game.s.phase,600)
	await super._cutscene()


func _start_shift(shift:Shift)->void:
	current.extra.selected=shift.d.special
	super._start_shift(shift)


func _service_tick(shift:Shift,index:int)->void:
	super._service_tick(shift,index)
	current.ticks+=12
