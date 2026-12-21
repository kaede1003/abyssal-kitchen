extends "res://tests/depth_events.gd"
## Native fieldwork via the real campaign winches. The suit, gear and map
## are known to the pilot. No shortcuts through rock or health edits.
const Tales=preload("res://game/core/planet_stories.gd")
var seconds:=0.


func _walk(family:int)->void:
	var star:=1000
	while Events.Laws.profile(star)["trait"]!=family:star+=1
	Game.new_game("endless",star)
	Game.go("base")
	var port:int
	var bit:int
	var info:={}
	for j in Tales.STEPS[family].size():
		var task:Array=Tales.STEPS[family][j]
		if task[0]!="event" or task[1]!=Events.NATIVES[family]:continue
		bit=1<<j
		Tales._describe(Game.s,info,Tales._route(Game.s)[0],task)
		port=info.port
		break
	if not check(port>0 and Game.move_district(port),"Navigate to story port"):return
	Game.s.site_x=info.x
	Game.s.protection={"bit":8,"lamp":3,"rod":3,"shell":3,"mask":3}
	for id in Game.s.gear:Game.s.gear[id]=4
	if not check(Game.start_dive(),"Start real sortie"):return
	mount()
	var item:Dictionary=d.depth_events.nodes.filter(func(x):return x.id==Events.NATIVES[family])[0]
	check(item.native and item.y==info.y and item.shaft==info.x,"Marker matches local variant")
	if item.id=="lens" and Game.s.world.atlas.get("crosscut",false):
		check(preload("res://tests/blind17/runner.gd").play(d,118),"Follow both native mirror needles")
	elif approach(item):
		for n in 1000:
			if d.depth_events.task.is_empty() or d.hp<=0:break
			Pilot.step(d,item)
	var completed:bool=d.hp>0 and Game.s.world.get("expeditions",{}).has(item.id)
	if check(completed,"Solve "+item.title+" with inputs"):
		d.sync_save()
		Game.finish_dive(false,d.deepest)
		var stamp:int=Game.s.world.atlas.get("local_tales",{}).get(str(family),0)
		check((stamp&bit)!=0,"First safe return accepted by local story")
		check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Persist physical achievement")
		check(Tales.entries(Game.s)[0].step>=1,"See progress in story journal")
	print("FIELD · star ",star," area ",port," ",item.title," ",info.x,"/",info.y," map ",d.cave.width,"x",d.cave.depth," · ",snappedf(d.elapsed,.01)," s · hp ",snappedf(d.hp,.1)," completed ",completed)
	seconds+=d.elapsed
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://native-walk-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for i in 6:
		if OS.get_cmdline_user_args().is_empty() or str(i) in OS.get_cmdline_user_args():_walk(i)
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("STORY FIELD · ",snappedf(seconds,.01)," s · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
