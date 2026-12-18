extends Node
const Dive=preload("res://game/world/expedition.gd")
const Chart=preload("res://game/world/planet_routes.gd")
var checks:=0
var failed:=0


func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		push_error(label)
		failed+=1


func inspect(seed_id:int,old:bool)->void:
	Game.new_game("endless",seed_id)
	if old:Game.s.world.continent.erase("routes")
	Game._prepare_biomes()
	var layout:=Game.local_chart()
	check(layout.is_empty()==old,"Chart revision matches local saved planet")
	var hunts:Array=Chart.FIXED_HUNTS if old else layout.hunts
	var beds:Array=Chart.FIXED_BEDS if old else layout.beds
	check(Game.start_dive(),"Start from surface")
	var d:=Dive.new()
	add_child(d)
	d.set_physics_process(false)
	check(d.cave.mainland.elites==hunts and d.harvest.beds==beds,"Terrain and harvesting use the same chart")
	var tally:={}
	for m in d.fauna.mobs:
		var rank:=int(m.get("elite",0))
		if rank==0:continue
		var k:=Chart.TROPHIES.find(rank)
		check(not tally.has(rank) and k>=0,"Exactly one encounter per depth")
		tally[rank]=true
		var p:Vector2i=hunts[k]
		check(Dive.tile_at(m.p)==p,"Actual guard position")
		check(Game.bounty(rank).contains(Chart.coordinate(p)),"Gem shop bounty position")
		check(Game.bit_source([2,4,6][k])[0].contains(Chart.coordinate(p)),"Drill material hint")
		if not old:check(Game.clue_text(k+1).contains(Chart.coordinate(p)),"Local dinner rumor")
	check(tally.size()==3,"All three guards present")
	for i in 3:
		check(Game.item_tip(Chart.BEDS[i]).begins_with(Chart.coordinate(beds[i])+" 格"),"Warehouse bed location")
	check(Game.bit_source(5)[0].contains(Chart.coordinate(beds[1])),"Amber retrieval hint")
	d.sync_save()
	d.free()
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Persist chart")
	check(Game.local_chart()==layout,"Reload keeps chart revision")
	print("Routes ",seed_id," old ",old," hunts ",hunts," beds ",beds)


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://routes-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for key in [51,46,56]:
		inspect(key,false)
		inspect(key,true)
	# Test real world dimensions without drawing or generating every cell.
	var signatures:={}
	var valid:=true
	for key in range(1000,2000):
		var w:=Dive.Caverns.dimensions(key,false).x
		var map:=Chart.prepare(key,w,Chart.REVISION)
		signatures[hash([map.hunts,map.beds])]=true
		var wells:=Dive.Caverns.docks(w/2)
		for p:Vector2i in map.hunts+map.beds:
			var x:=roundi(p.x/20.0)*20
			if not x in wells or absi(p.x-x)>4 or absi(p.x)>w/2-10:valid=false
	check(valid and signatures.size()>960,"Varied maps and all targets reachable from actual winches")
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	print("ROUTES · ",signatures.size()," distinct charts | ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))
