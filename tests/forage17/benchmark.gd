extends Node
## Paired field trials. Completely separate driver and evaluator.
const Runner:=preload("res://tests/forage17/runner.gd")
const Dive:=preload("res://game/world/expedition.gd")
const Layers:=preload("res://game/world/habitats.gd")
const Strata:=preload("res://game/core/crosscut.gd")
const STARTS:={"0002":16,"0173":82,"0241":146,"0388":181}
const CORE_DEPTH:={"0002":5,"0173":63,"0241":103,"0388":163}
const SEEDS:=[107,923,3793,7617]


func _ready()->void:
	Game.test_mode=true
	Game.playing=true
	Sound.set_levels(0,0,0)
	var source:=""
	var dest:=""
	var limit:=SEEDS.size()
	var trial:=""
	var core_test:=false
	var check_only:=false
	var subset:=PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--trace="):source=arg.trim_prefix("--trace=")
		if arg.begins_with("--out="):dest=arg.trim_prefix("--out=")
		if arg.begins_with("--count="):limit=int(arg.trim_prefix("--count="))
		if arg.begins_with("--trial="):trial=arg.trim_prefix("--trial=")
		if arg=="--core-test":core_test=true
		if arg=="--check-only":check_only=true
		if arg.begins_with("--seeds="):subset=arg.trim_prefix("--seeds=").split(",")
	var boundary:bool=preload("res://tests/forage17/observation_test.gd").new().check()
	if check_only or not boundary:
		print("Observation boundary ",boundary)
		await Sound.shutdown()
		get_tree().quit(int(not boundary))
		return
	var ok:=DirAccess.dir_exists_absolute(source) and dest.is_absolute_path() and DirAccess.make_dir_recursive_absolute(dest)==OK
	if ok:
		for key in STARTS:
			if not trial.is_empty() and key!=trial:continue
			var path:=source.path_join(key+"-dive.json")
			var state:Dictionary=Game.storage._as_ints(JSON.parse_string(FileAccess.get_file_as_string(path)).state)
			if state.phase!="dive" or not state.bag.is_empty() or not state.world.get("seen","").is_empty():
				push_error("Not an unopened field: "+path)
				ok=false
				break
			for relief in SEEDS.slice(0,limit):
				if not subset.is_empty() and not subset.has(str(relief)):continue
				for straight in [true,false]:
					if core_test and straight:continue
					var name:="%s-%d-%s"%[key,relief,"direct" if straight else "survey"]
					print("START ",name)
					Game.s=state.duplicate(true)
					Game.s.world.continent.relief=relief
					Game.s.world.atlas.crosscut=true
					Game._prepare_biomes()
					if not Game.storage._valid(Game.s):
						push_error("Invalid input "+name)
						ok=false
						break
					var target:int=CORE_DEPTH[key] if core_test else STARTS[key]
					var result:=_run(target,straight,Strata.span(target/20) if core_test else 0)
					if core_test and not result.cores.has(str(target/20)):ok=false
					result.snapshot=FileAccess.get_sha256(path)
					result.source=key
					result.relief=relief
					result.version=ProjectSettings.get_setting("application/config/version")
					print("END ",name," ",result.why," depth ",result.deep," width ",result.width," seconds ",result.seconds,
							" hp ",result.hp," air ",result.air," haul ",result.haul," new ",result.samples," cores ",result.cores)
					var f:=FileAccess.open(dest.path_join(name+".json"),FileAccess.WRITE)
					var wrote:=f!=null and f.store_string(JSON.stringify(result))
					ok=ok and wrote and result.valid
					if f:f.close()
					await get_tree().process_frame
	await Sound.shutdown()
	get_tree().quit(int(not ok))


func _press(d,key:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=key
	e.pressed=true
	d._unhandled_input(e)


func _run(target:int,direct:bool,span:int)->Dictionary:
	var old:Dictionary=Game.s.world.atlas.get("assays",{}).duplicate(true)
	var old_stock:Dictionary=Game.s.stock.duplicate(true)
	var old_sup:Dictionary=Game.s.consumables.duplicate(true)
	var d:=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_process(false)
	d.set_physics_process(false)
	var runner:=Runner.new()
	runner.begin(d,{"depth":target,"span":span},direct)
	var route:=[]
	var last:=Vector2i(-999,-999)
	var low:=0
	var high:=0
	while runner.step(d):
		var pos:=Vector2i(d.tile_at(d.actor).x-Game.s.site_x,d.depth)
		if pos!=last:
			route.append([runner.frames,pos.x,pos.y])
			last=pos
			low=mini(low,pos.x)
			high=maxi(high,pos.x)
	var result:={"rates":[Strata.yield_for(0),Strata.yield_for(1),Strata.yield_for(2)],"goal":target,"day":Game.s.day,"district":Game.s.world.district,"x":Game.s.site_x,
		"map":[d.cave.width,d.cave.depth],"direct":direct,"deep":d.deepest,"width":high-low,"why":runner.policy.stop,
		"hp":roundi(d.hp),"air":roundi(d.oxygen),"seconds":runner.frames/60.,"drill":runner.mined_ticks,
		"vertical":runner.down_ticks,"route":route,"gear":Game.s.gear,"cap":d.field_kit.cap,"shaft":Game.cave_seed()}
	# Use the full survey canvas excluding the surface and final bedrock
	# row. Count even unreachable interior rock, not just walkable tiles.
	var biome:={}
	var bands:={}
	var field:=Game.cave_seed()
	for y in range(1,d.cave.depth):
		var band:=y/20
		if not bands.has(band):bands[band]=[0,0]
		for x in range(-d.cave.half_width,d.cave.half_width+1):
			var zone:=Layers.zone_at(x,y,field,Game.s.climate)
			if not biome.has(zone):biome[zone]=[0,0]
			var discovered:=int(d.seen[y*d.cave.width+x+d.cave.half_width]!=0)
			biome[zone][0]+=discovered
			biome[zone][1]+=1
			bands[band][0]+=discovered
			bands[band][1]+=1
	result.cores=Game.s.world.get("core_bag",{}).duplicate(true)
	result.biome=biome
	result.bands=bands
	if d.card!="death":_press(d,KEY_R)
	_press(d,KEY_ENTER)
	for k in 90:
		if d.finished:break
		d._physics_process(Runner.DT)
	result.samples={}
	for key in Game.s.world.atlas.get("assays",{}):
		if not old.has(key):result.samples[key]=Game.s.world.atlas.assays[key]
	result.consumed={}
	for item in old_sup:result.consumed[item]=old_sup[item]-Game.s.consumables.get(item,0)
	result.stock={}
	for item in Game.s.stock:
		var added:int=Game.s.stock[item]-old_stock.get(item,0)
		if added!=0:result.stock[item]=added
	result.haul=Game.s.debrief.haul
	result.dead=Game.s.debrief.dead
	result.valid=Game.storage._valid(Game.s) and Game.s.phase=="base" and Game.s.evening
	for key in result.cores:
		if not result.dead and not Game.s.world.atlas.get("cores",{}).has(key):result.valid=false
	d.free()
	return result
