extends "res://tests/continent_terrain.gd"
## Compare actual solid/passable cells rather than the planner's paths.
## --proof=/absolute/path writes the original tiles and compact cross sections.
## Render the side-by-side offline comparison with tools/review/karst.py.
var proof:=""
var compared:=0
var before:=0.
var after:=0.
var silhouettes:={}
var story_mask:=PackedByteArray()


# The historic terrain test expects every late resource at or above 32 m
# and a planted cap/ore at every well. Here inspect geometry independently
# of which materials the regional deposit pass assigns to each wall.
func deposits(c,_dist:PackedInt32Array)->void:
	var mask:=PackedByteArray()
	mask.resize(c._grid.size())
	for i in mask.size():mask[i]=int(c._grid[i] in Cave.PASSABLE)
	var signature_id:=hash(mask)
	verify(not silhouettes.has(signature_id),"identical terrain for two relief seeds")
	silhouettes[signature_id]=true
	verify(c._grid.count("air")*4>mask.size(),"insufficient standing space")
	verify(c._grid.count("water")>c.width*2,"no deep water")
	verify(c._grid.count("lava")>=20 and c._grid.count("swamp")>=20,"dry hazards")
	verify(c._grid.count(Land.MARKER)==0,"unresolved support block")
	if c.seed_id==42:
		if not story_mask.is_empty():
			var different:=0
			for i in mask.size():different+=int(mask[i]!=story_mask[i])
			verify(different>mask.size()/5,"story seed only recoloured tiles")
		story_mask=mask


func _measure(c,tag:String)->float:
	var occupancy:=PackedFloat64Array()
	var image:=Image.create(c.width,c.depth,false,Image.FORMAT_RGB8)
	for y in range(0,c.depth):
		var opened:=0
		for x in c.width:
			var kind:String=c._grid[y*c.width+x]
			opened+=int(kind in Cave.PASSABLE)
			if not proof.is_empty():
				var color:=Color("252638")
				match kind:
					"air":color=Color("abe7e0")
					"water":color=Color("468ce3")
					"swamp":color=Color("b9d64e")
					"lava":color=Color("ef6533")
					_:
						if kind.begins_with("site_"):color=Color("e49e55")
				image.set_pixel(x,y,color)
		if y>8:occupancy.append(float(opened)/c.width)
	if not proof.is_empty():
		DirAccess.make_dir_recursive_absolute(proof)
		var stem:=proof.path_join(label+"-"+tag)
		verify(image.save_png(stem+".png")==OK,"section export")
		var out:=FileAccess.open(stem+".json",FileAccess.WRITE)
		if out:
			out.store_string(JSON.stringify({"stops":c.stops,"width":c.width,"depth":c.depth,
				"seed":c.seed_id,"story":c._world.continent.story,"relief":c._world.continent.get("relief",0),
				"grid":Array(c._grid),"starts":c.mainland.starts,"zones":c.mainland.zones}))
			out.close()
		verify(out!=null,"tile export")
	var mean:=0.
	for f in occupancy:mean+=f/occupancy.size()
	var variance:=0.
	for f in occupancy:variance+=(f-mean)*(f-mean)/occupancy.size()
	return sqrt(variance)


func _sample(seed_id:int,story:bool,relief:int)->void:
	label="%d-%d"%[seed_id,relief]
	var chart:=Habitats.Routes.chart(story)
	chart.erase("relief")
	var old:=Cave.new()
	old.setup(seed_id,0,1,{"continent":chart.duplicate()})
	var c:=Cave.new()
	chart.relief=relief
	var state:={"continent":chart}
	c.setup(seed_id,0,1,state)
	verify(c.relief_seed>0 and old.relief_seed==0,"compatibility selection")
	var a:=_measure(old,"legacy")
	var b:=_measure(c,"karst")
	before+=a
	after+=b
	compared+=1
	var changed:=0
	for i in c._grid.size():
		changed+=int((old._grid[i] in Cave.PASSABLE)!=(c._grid[i] in Cave.PASSABLE))
	verify(changed>c._grid.size()/5,"too little topological change")
	print(label,"  row occupancy stddev %.3f -> %.3f, changed %d cells"%[a,b,changed])
	geology(c,story)
	mechanisms(c)
	for i in c.mainland.elites.size():
		reel(c,c.mainland.elites[i],[52,100,100][i])
		reel(c,c.mainland.points[i],[52,100,220][i])
	c.sync_save()
	var persisted:=state.duplicate(true)
	var loaded:=Cave.new()
	loaded.setup(seed_id,0,1,persisted)
	verify(c.mainland.halls==loaded.mainland.halls,"ruins moved on load")
	verify(hash(c._grid)==hash(loaded._grid),"moved caves after excavation")


func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--proof="):proof=arg.trim_prefix("--proof=")
	_sample(42,true,42)
	_sample(42,true,5413)
	_sample(42,true,18614)
	if "--stress" in OS.get_cmdline_user_args():
		var sizes:={}
		for key in range(10000,14000):
			var size:=Cave.dimensions(key,false)
			if sizes.has(size):continue
			sizes[size]=key
			_sample(key,false,key)
			if sizes.size()==35:break
		verify(sizes.size()==35,"planet size coverage")
	else:
		for key in [1,9,52,10000]:_sample(key,false,key)
	verify(after<before*.8,"striping persists across seeds")
	print("KARST · %d maps · row occupancy stddev %.3f -> %.3f · %d checks · %d failed "%[compared,before/compared,after/compared,tests,failures],summary)
	quit(int(failures>0))
