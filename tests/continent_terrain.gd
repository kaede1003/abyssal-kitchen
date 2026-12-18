extends SceneTree
## godot --headless --script tests/continent_terrain.gd
## -- --stress samples each of the 35 endless dimension combinations.
const Cave = preload("res://game/world/caverns.gd")
const Tether = preload("res://game/world/dive_tether.gd")
const Habitats = preload("res://game/world/habitats.gd")
const Wildlife = preload("res://game/field/life_habitat.gd")
const Land = preload("res://game/world/continent_terrain.gd")
var tests := 0
var failures := 0
var summary := {}
var maps := 0
var signature := {}
var combinations := {}
var rooms := 0
var devices := 0
var longest := 0
var label := ""


func verify(ok: bool, condition: String) -> void:
	tests += 1
	if not ok:
		failures += 1
		summary[condition] = summary.get(condition,0)+1
		if failures <= 24:
			print("FAIL ", label, "  ", condition)


func at(c,p: Vector2i) -> int:
	return p.y*c.width+c.half_width+p.x


func routes(c) -> PackedInt32Array:
	# Conservative ascent costs. No diagonal shortcuts or damage, including
	# at the sealed vault. A closed puzzle is traversable after its switches.
	var stride: int = c.width
	var grid: PackedStringArray = c._grid
	var neighbors := PackedInt32Array([1,-1,stride,-stride])
	var dist := PackedInt32Array()
	dist.resize(grid.size())
	dist.fill(9999)
	var queue := PackedInt32Array()
	for x in c.stops:
		var start: int = x+c.half_width
		queue.append(start)
		dist[start] = 1
	var cursor := 0
	while cursor < queue.size():
		var i := queue[cursor]
		cursor += 1
		for dx in neighbors:
			var j := i+dx
			if j<0 or j>=grid.size() or dist[j] != 9999:
				continue
			if grid[j] in ["bedrock","lava","swamp","gate"]:
				continue
			dist[j]=dist[i]+1
			queue.append(j)
	return dist


func deposits(c, dist: PackedInt32Array) -> void:
	var mat := {}
	var lonely := {}
	var signature_cells := PackedByteArray()
	var grid: PackedStringArray = c._grid
	var stride: int = c.width
	for i in grid.size():
		var kind := grid[i]
		signature_cells.append(int(kind in Cave.PASSABLE))
		if kind not in Cave.DEPOSITS:
			continue
		mat[kind] = mini(mat.get(kind,9999),dist[i])
		if grid[i-1]!=kind and grid[i+1]!=kind and grid[i-stride]!=kind and grid[i+stride]!=kind:
			lonely[kind]=Vector2i(i%stride-c.half_width,i/stride)
	if not lonely.is_empty() and failures<20:
		print("  isolated ",lonely)
	verify(lonely.is_empty(),"isolated mineral")
	verify(not signature.has(hash(signature_cells)),"duplicate land mass")
	signature[hash(signature_cells)]=true
	for kind in Cave.DEPOSITS:
		verify(mat.get(kind,9999)<=32,"missing supply "+kind)
	for x in c.stops:
		verify(c.tile(x,1)=="cap" and c.tile(x,2)=="ore","landing shoulder")
	verify(grid.count("air")*4>grid.size(),"exploration space")
	verify(grid.count("water")>c.width*2,"ocean")
	verify(grid.count("swamp")>=20 and grid.count("lava")>=20,"hazard pools")
	verify(grid.count(Land.MARKER)==0,"unresolved mineral tag")


func halls(c, dist: PackedInt32Array) -> void:
	var ids := {}
	var intro := false
	for room in c.sites.rooms:
		rooms += 1
		var cost: int = dist[at(c,room.chest)]
		longest = maxi(longest,cost)
		verify(cost<=c.depth+24 and dist[at(c,room.entry)]<=c.depth+24,"ruin access")
		verify(not ids.has(room.id),"duplicate ruin")
		ids[room.id] = true
		if room.id=="R001":
			intro = room.entry==Vector2i(-4,6) and room.micro
		for part in room.parts:
			if part.tile!="":
				verify(c.tile(part.p.x,part.p.y)==part.tile,"overwritten ruin part")
			if part.kind=="lever":
				verify(not c.solid(part.p.x,part.p.y),"lever obstructed")
		if room.mode=="sluice":
			verify(c.tile(room.plug.x,room.plug.y-1)=="water","lost sluice")
		if room.mode=="weight":
			verify(c.tile(room.weight.x,room.weight.y)=="dense","lost weight")
	verify(intro and ids.size()==32,"full atlas present")
	verify(c.gate.x in [-20,-10,10,20] and c.gate.y==c.depth-24,"guardian placement")
	verify(dist[at(c,c.gate+Vector2i.UP)]<=c.ceiling+2,"approach to lock")
	for u in range(-9,10):
		for v in range(10):
			var kind: String = c.tile(c.gate.x+u,c.gate.y+v)
			if v==0 and absi(u)<=2:
				verify(kind=="gate","gate")
			elif absi(u)==9 or v in [0,9]:
				verify(kind=="bedrock","guardian wall")
			else:
				verify(kind=="air","arena obstruction")
	for dx in [-7,-3,6]:
		var x: int = c.gate.x + dx * signi(c.gate.x)
		verify(c.tile(x,c.ceiling+10)=="air" and c.tile(x,c.ceiling+11) in Cave.DEPOSITS,"service corridor")


func geology(c,story: bool) -> void:
	var expected := Cave.dimensions(c.seed_id,story)
	verify(c.continental and expected==Vector2i(c.width,c.depth),"dimensions")
	verify(c.half_width*2+1==c.width and c._grid.size()==c.width*(c.depth+1),"stride")
	verify(c.tile(-c.half_width,c.depth/2)=="bedrock" and c.tile(c.half_width+1,2)=="bedrock","side limit")
	verify(c.stops==Cave.docks(c.half_width) and c.stops.size()>=13,"winch access")
	var profile := Habitats.layers(c.seed_id)
	verify(profile.zones.size()==16 and profile.starts.size()==17,"stacked biomes")
	combinations[hash(profile.zones)] = true
	for climate in 8:
		for z in range(1,17):
			var anchor := Habitats.anchor(z,c.seed_id,climate)
			verify(Habitats.zone_at(anchor.x,anchor.y,c.seed_id,climate)==z,"habitat "+str(z))
	for band in 16:
		var view := 0
		var floor_height := 0
		for x in range(-c.half_width+1,c.half_width):
			for y in range(profile.starts[band]+1,profile.starts[band+1]):
				if not c.solid(x,y) and not c.solid(x,y-1):
					view+=1
					if c.solid(x,y+1):
						floor_height+=1
					break
		verify(view*3 > c.width*2,"short gallery "+str(band))
		verify(floor_height>=1,"standing room")
	var dist:=routes(c)
	deposits(c,dist)
	halls(c,dist)
	verify(c.spawns.size()>=60,"unoccupied galleries")
	for m in c.spawns:
		verify(c.tile(m.x,m.y)=="air" and m.x not in c.stops,"blocked spawn")
		for p:Vector2i in c.mainland.elites:
			verify(absi(p.x-m.x)>6 or absi(p.y-m.y)>4,"ordinary enemy in elite arena")
	for p:Vector2i in c.mainland.elites:
		for x in range(p.x-5,p.x+6):
			verify(c.solid(x,p.y+1),"elite platform missing")
			for y in range(p.y-3,p.y+1):
				verify(c.tile(x,y)=="air","elite body obstruction")
	for p:Vector2i in c.mainland.points:
		verify(c.tile(p.x,p.y)=="air" and c.solid(p.x,p.y+1),"harvest point")
	var amber:Vector2i=c.mainland.points[1]
	var wet:=amber.x-6*signi(amber.x)
	verify(c.tile(wet,73)=="swamp" and Habitats.zone_at(wet,73,c.seed_id,0)==12,"toxic branch")


func mechanisms(c) -> void:
	c.step(.21)
	for d in c.mainland.devices:
		devices+=1
		verify(c.tile(d.source.x,d.source.y)==d.kind and c.hardness(d.release.x,d.release.y)>0,"device at rest")
		c.dig(d.release.x,d.release.y)
	c.step(.42)
	for d in c.mainland.devices:
		if d.kind=="dense":
			verify(c.tile(d.source.x,d.source.y)!="dense","weight still attached")
		else:
			var seen := false
			for k in range(1,5):
				if c.tile(d.release.x,d.release.y+k)==d.kind:
					seen=true
			verify(seen,"reservoir did not pour")


func reel(c, p: Vector2i, max_length: int) -> void:
	# Use the expedition's real body dimensions and tether. This exercises
	# the diagonally cut elbow where a square turn would waste the last metre.
	var x:=roundi(p.x/20.0)*20
	for y in range(p.y-2):
		if c.solid(x,y):
			c.dig(x,y)
	var rope:=Tether.new()
	var anchor:=Vector2((x+.5)*20,-9)
	rope.setup(c,anchor,max_length,[])
	var joint:=Vector2((x+.5)*20,(p.y-2.5)*20)
	var end:=Vector2((p.x+.5)*20,(p.y+.5)*20)
	verify(rope.clear(anchor,joint) and rope.clear(joint,end),"cable obstruction "+str(p))
	rope._move_to(joint)
	rope._move_to(end)
	verify(rope.center.distance_to(end)<.01 and rope.length<=max_length*20,"short cable "+str(p))


func revisit(c, state: Dictionary, story: bool) -> void:
	c.dig(c.gate.x,c.gate.y)
	for i in 3:
		reel(c,c.mainland.elites[i],[52,100,100][i])
		reel(c,c.mainland.points[i],[52,100,220][i])
	c.sync_save()
	var grid_hash:=hash(c._grid)
	var saved: Dictionary=JSON.parse_string(JSON.stringify(state,"",false,true))
	var same:=Cave.new()
	same.setup(c.seed_id,c.biome,1,saved)
	verify(c.mainland.points==same.mainland.points and c.mainland.elites==same.mainland.elites,"moved landmarks on reload")
	verify(hash(same._grid)==grid_hash,"changed geology on reload")
	verify(same.tile(same.gate.x,same.ceiling)=="air","gate closed on reload")


func inspect(key:int,story:bool) -> void:
	var c:=Cave.new()
	var s:={"continent":Habitats.Routes.chart(story)}
	label=str(key)
	c.setup(key,posmod(key,3),1,s)
	maps+=1
	if story:
		var roster:=Wildlife.new().reserve(c,[],0,{})
		var first:=false
		for m in roster:
			if m.id=="C001":
				first=m.x==-2 and m.y==6
			verify(not (m.x in [1,2] and m.y==6),"occupied tutorial plant")
		verify(first,"first crop")
	geology(c,story)
	mechanisms(c)
	revisit(c,s,story)
	if maps%5==0:
		print("Maps ", maps," · ",failures," failures")


func _initialize() -> void:
	inspect(42,true)
	var dimensions := {}
	for key in range(10000,14000):
		var size:=Cave.dimensions(key,false)
		if not dimensions.has(size):
			dimensions[size]=key
	verify(dimensions.size()==35,"endless dimensions")
	if "--stress" in OS.get_cmdline_user_args():
		for key in dimensions.values():
			inspect(key,false)
	else:
		for size in [Vector2i(225,144),Vector2i(289,168),Vector2i(353,192)]:
			inspect(dimensions[size],false)
	verify(combinations.size()>=4,"endless combination")
	var original:=Cave.new()
	original.setup(42,0,1,{})
	verify(original.width==97 and original.depth==80 and original.ceiling==44 and not original.continental,"legacy world")
	verify(Habitats.zone_at(0,5,42,0)==1 and Habitats.zone_at(3,6,42,0)==2,"legacy habitat reset")
	print("CONTINENT · ",maps," maps · ",rooms," rooms · ",devices," devices · longest ",longest," m")
	print("CONTINENT · ",tests," checks · ",failures," failures · ",summary)
	quit(int(failures>0))
