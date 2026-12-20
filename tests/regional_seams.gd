extends SceneTree
## Compare material opportunity, not time or inventory. The same grids are
## sampled in straight shafts and six cells either side at matching depths.
## Each well is a separate prospect. Adjacent wells may reach common walls.
## This is an upper bound. Terrain, danger, carrying and travel cost all
## lower the actual yields. The playable route is tested by long_conches.
const Cave=preload("res://game/world/caverns.gd")
const Seams=preload("res://game/world/seams.gd")
const HIGH:=["crystal","chip","relic"]
const DEPTHS:=[24,52,100,144]
var failed:=0
var cases:=0
var out:FileAccess


func check(ok:bool,message:String)->void:
	cases+=1
	if not ok:
		failed+=1
		if failed<=12:push_error(message)


func _grid(c,key:int,story:bool,revision:int)->void:
	var layout:={"version":1,"story":story}
	if not story:layout.routes=2
	if revision:layout.relief=revision
	var state:={"continent":layout,"journey":true}
	if not story:state.law_seed=key
	c.setup(key,key%3,1,state)


func _profile(c,which:String)->Array:
	var counts:={}
	var lights:={}
	var rich:=0
	var lonely:=0
	var stray:=0
	var early_clusters:=0
	var sides:={}
	var body:=PackedInt32Array()
	var direct:=[]
	var flank:=[]
	for _depth in DEPTHS:
		direct.append([0,0,0])
		flank.append([0,0,0])
	for x in c.stops:sides[x]=0
	for y in range(1,c.depth):
		for x in range(-c.half_width,c.half_width+1):
			var kind:String=c.tile(x,y)
			if kind not in Seams.MATERIALS:continue
			var rare:bool=kind in HIGH
			var depth:=0
			while depth<DEPTHS.size() and y>DEPTHS[depth]:depth+=1
			counts[kind]=counts.get(kind,0)+1
			body.append(y*c.width+x+c.half_width)
			body.append(Seams.MATERIALS.find(kind))
			if rare:rich+=1
			if kind=="crystal":lights[x]=true
			var alone:=true
			for step:Vector2i in Seams.AXES:
				if c.tile(x+step.x,y+step.y)==kind:
					alone=false
					break
			if alone:lonely+=1
			# Scripted planetary landmarks stamp individual tokens *after*
			# vein growth. Count them in supply and singleton totals, but
			# test lens shape and horizon limits only for natural ore.
			var cell:=Vector2i(x,y)
			var staged:bool=c.mainland._supports.has(cell) or c.mainland._samples.has(cell)
			if alone and not staged:stray+=1
			if which=="new" and not staged:
				if kind=="chip":check(y>=38,"Shallow electronics")
				if kind=="relic":check(y>=46,"Shallow antiquities")
				if kind=="crystal" and y<20:
					check(y>=11 and absi(x)<=9,"Crystal nursery escaped")
					early_clusters+=1
			if depth==DEPTHS.size():continue
			var price:int=preload("res://game/core/catalog.gd").ITEMS[kind][4]
			for shaft:int in c.stops:
				if x==shaft:
					direct[depth][0]+=1
					direct[depth][1]+=int(rare)
					direct[depth][2]+=price
				elif absi(x-shaft)<=6:
					flank[depth][0]+=1
					flank[depth][1]+=int(rare)
					flank[depth][2]+=price
					if kind=="crystal" and y<=52:sides[shaft]+=1
	var near:=0
	for n in sides.values():
		if n>=3:near+=1
	check(counts.size()==Seams.MATERIALS.size(),"All materials present")
	check(c.tile(0,1)=="cap" and c.tile(0,2)=="ore","First meal and copper")
	check(rich>100 and lights.size()>40,"Enough viable districts")
	if which=="new":
		check(direct[0][1]+direct[1][1]==0,"Straight shallow shafts cannot supply late tech")
		check(near>=3,"At least three possible blue frontages by 52 m")
		check(stray==0,"%d unconnected natural cells on %d"%[stray,c.seed_id])
		check(early_clusters>=3,"An accessible starter lens on %d"%c.seed_id)
	if out:
		for i in DEPTHS.size():
			out.store_csv_line(PackedStringArray([which,c.seed_id,c.relief_seed,c.width,c.depth,c.stops.size(),
				DEPTHS[i],direct[i][0],direct[i][1],direct[i][2],flank[i][0],flank[i][1],flank[i][2],rich,
				near,lonely,body.size()/2,hash(body),stray,early_clusters]))
	return [hash(body),direct,flank,rich,near]


func _initialize()->void:
	var n:=32 if "--stress" in OS.get_cmdline_user_args() else 8
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--csv="):
			out=FileAccess.open(arg.trim_prefix("--csv="),FileAccess.WRITE)
			if out==null:
				quit(1)
				return
			out.store_csv_line(["profile","seed","relief","width","depth","shafts","interval_end",
				"shaft","shaft_rare","shaft_buy_value","side","side_rare","side_buy_value",
				"rare_all","blue_faces_by_52","singletons","total","layout_hash","unconnected_natural","starter_crystal"])
	var seen:={}
	var old_line:=0
	var new_line:=0
	var old_price:=0
	var new_price:=0
	var old_total:=0
	var new_total:=0
	for i in n:
		var key:=42 if i<2 else (1+posmod(hash(Vector2i(i,884)),99999998))
		var shape:=(1+posmod(hash(Vector2i(i,39)),99999998)) if i==1 else key
		var c=Cave.new()
		_grid(c,key,i<2,0)
		var old:=_profile(c,"old")
		_grid(c,key,i<2,shape)
		var cur:=_profile(c,"new")
		check(not seen.has(cur[0]),"Vary lodes across seeds")
		seen[cur[0]]=true
		if i<3:
			var record:=hash(c._grid)
			_grid(c,key,i<2,shape)
			check(record==hash(c._grid),"Reproducible terrain and placement")
		old_line+=old[1][0][0]
		new_line+=cur[1][0][0]
		old_price+=old[1][0][2]
		new_price+=cur[1][0][2]
		old_total+=old[3]
		new_total+=cur[3]
		print("PAIR ",key," ",shape," shallow ",old[1][0]," -> ",cur[1][0]," lateral crystal options ",cur[4])
	check(new_line<old_line,"Reduce initial direct shaft volume")
	check(new_price*2<old_price,"Halve initial direct shaft replacement value")
	check(new_total<old_total,"Reduce global high-tier supply")
	print("REGIONAL SEAMS · %d planets | %d checks | %d failed"%[n,cases,failed])
	if out:out.close()
	quit(int(failed>0))
