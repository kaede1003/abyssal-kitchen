extends "res://tests/forage17/benchmark.gd"
## Re-run the longer trial only up to the shorter partner's clock.
## Compare every observed displacement with the original trace. Neither
## the clock cutoff nor the check is passed to the pilot. Raw input files
## remain read-only. A missing pair or divergent prefix fails the run.


func _ready()->void:
	Game.test_mode=true
	Game.playing=true
	Sound.set_levels(0,0,0)
	var args:={}
	for opt in OS.get_cmdline_user_args():
		if opt.begins_with("--"):args[opt.get_slice("=",0)]=opt.get_slice("=",1)
	var root:String=args.get("--trace","")
	var pairs:String=args.get("--pairs","")
	var dest:String=args.get("--out","")
	var ok:=root.is_absolute_path() and pairs.is_absolute_path() and dest.is_absolute_path()
	ok=ok and dest.simplify_path()!=pairs.simplify_path() and DirAccess.make_dir_recursive_absolute(dest)==OK
	if ok:
		for key in STARTS:
			if args.has("--trial") and key!=args["--trial"]:continue
			var path:=root.path_join(key+"-dive.json")
			if not FileAccess.file_exists(path):
				ok=false
				break
			var source:Dictionary=Game.storage._as_ints(JSON.parse_string(FileAccess.get_file_as_string(path)).state)
			for relief in SEEDS:
				var id:="%s-%d"%[key,relief]
				var prefix:=pairs.path_join(id)
				var left:=_record(prefix+"-direct.json")
				var right:=_record(prefix+"-survey.json")
				if left.is_empty() or right.is_empty():
					ok=false
					break
				var trial:=right if right.seconds>=left.seconds else left
				var ticks:=roundi(minf(left.seconds,right.seconds)*60.)
				if ticks<=0 or ticks%6!=0 or trial.snapshot!=FileAccess.get_sha256(path):
					ok=false
					break
				Game.s=source.duplicate(true)
				Game.s.world.continent.relief=relief
				Game.s.world.atlas.crosscut=true
				Game._prepare_biomes()
				if not Game.storage._valid(Game.s):
					ok=false
					break
				print("PREFIX ",id," · ",ticks)
				var result:=_measure(trial,ticks)
				if result.is_empty():
					ok=false
					break
				var f:=FileAccess.open(dest.path_join(id+".json"),FileAccess.WRITE)
				ok=f!=null and f.store_string(JSON.stringify(result))
				if f:f.close()
				if not ok:break
				print("VERIFIED ",id," · ",result.seen," · ",result.deep)
				await get_tree().process_frame
			if not ok:break
	await Sound.shutdown()
	print("MATCHED TIME ",ok)
	get_tree().quit(int(not ok))


func _record(path:String)->Dictionary:
	if not FileAccess.file_exists(path):return {}
	return Game.storage._as_ints(JSON.parse_string(FileAccess.get_file_as_string(path)))


func _measure(original:Dictionary,ticks:int)->Dictionary:
	var d:=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_process(false)
	d.set_physics_process(false)
	var runner:=Runner.new()
	runner.begin(d,{"depth":original.goal},original.direct)
	var cursor:=0
	var pos:=Vector2i(-999,-999)
	while runner.frames<ticks:
		if not runner.step(d):break
		var cell:=Vector2i(d.tile_at(d.actor).x-Game.s.site_x,d.depth)
		if cell==pos:continue
		pos=cell
		if cursor>=original.route.size() or original.route[cursor]!=[runner.frames,pos.x,pos.y]:
			push_error("Different motion at frame "+str(runner.frames))
			d.free()
			return {}
		cursor+=1
	if runner.frames!=ticks or (cursor<original.route.size() and original.route[cursor][0]<=ticks):
		d.free()
		return {}
	var result:={"snapshot":original.snapshot,"ticks":ticks,"direct":original.direct,"matched":cursor,
		"relief":original.relief,"deep":d.deepest,"bands":{},"seen":0,"vertical":runner.down_ticks,"drill":runner.mined_ticks}
	for y in range(1,d.cave.depth):
		var v:=d.seen.slice(y*d.cave.width,(y+1)*d.cave.width).count(1)
		var k:=str(y/20)
		result.bands[k]=int(result.bands.get(k,0))+v
		result.seen+=v
	d.free()
	return result
