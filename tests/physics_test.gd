extends SceneTree
## Pure world regressions. No scene, renderer, autoload or test-only solver.
## godot --headless --script tests/physics_test.gd [-- --stress]

const Cave = preload("res://game/world/caverns.gd")
const Cable = preload("res://game/world/dive_tether.gd")
const DT := 1.0 / 60.0
const FULL := Cave.Strata.FULL
var errors := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors <= 18:
			push_error(label)


func chamber(rows: Array, world: Dictionary = {}) -> RefCounted:
	# # is an immutable boundary. x increases to the right, y downward.
	var c := Cave.new()
	c.seed_id = 102
	c.day = 1
	c.gate = Vector2i(34,44)
	c.vault = c.gate + Vector2i(0,8)
	c._grid.resize(Cave.WIDTH * (Cave.DEPTH + 1))
	c._grid.fill("bedrock")
	c._world = world
	c._holes = world.get("tunnels", {})
	var codes := {".":"air","r":"rock","d":"dense","o":"stone","w":"water","s":"swamp","l":"lava","#":"bedrock","g":"gate"}
	for y in rows.size():
		for x in rows[y].length():
			c._put(x,y,codes[rows[y][x]])
	c.volume = Cave.Relief.new(c._grid, Cave.WIDTH, c.gate, c.seed_id)
	c.physics = Cave.Strata.new()
	var saved: Dictionary = world.get("strata", {})
	c._restore(c.physics.protected_cells(saved))
	c.physics.setup(c, saved)
	c.sync_save()
	return c


func mass(c) -> Dictionary:
	var a := {"water":0,"lava":0,"swamp":0}
	for i in c.physics.liquid:
		var units: int = c.physics.liquid[i]
		var kind: String = c._grid[i]
		if not a.has(kind) or units < 1 or units > FULL or c.physics.falling.has(i):
			return {}
		a[kind] += units
	# Reconstruct the initial species budgets, not just remaining liquid.
	var spent:Dictionary=c.physics.reaction.measures
	a.water+=spent.tainted+spent.boiled
	a.swamp+=spent.toxic_vapour-spent.tainted
	a.lava+=spent.cooled
	return a


func save(c) -> Dictionary:
	c.sync_save()
	return JSON.parse_string(JSON.stringify(c._world,"",false,true))


func fingerprint(c) -> int:
	c.sync_save()
	return hash([c._grid,JSON.stringify(c._world.strata, "", true, true)])


func _supports() -> void:
	var rows := ["#########", "#.......#", "#..rd...#", "#.rroddr#", "#.......#", "#.......#", "#.......#", "#########"]
	# The ledge is actually braced at both ends. A diagonal corner does not
	# count, and native ore torn away with the cluster becomes gangue.
	rows[3] = "#rrroddr#"
	var c := chamber(rows)
	c.dig(1,3)
	c.step(DT)
	check(c.physics.falling.is_empty() and c.tile(3,2)=="rock", "The remaining lateral brace carries the whole ledge")
	c.dig(7,3)
	var e: Array = c.step(DT)
	check(c.physics.falling.size()==7 and e.size()==7, "Both braces gone, actual component leaves together")
	check(c.tile(4,3)=="air" and c.falling_at(4,3)=="rock", "Detached dedicated vein is not a harvestable item")
	check((c.volume.column(5,3)&7)==0, "Collision and visible front layer clear together")
	c.step(1.6)
	check(c.tile(4,6)=="dense" and c.tile(5,6)=="dense" and c.tile(6,6)=="dense", "Three dense drops land without crumbling")
	check(c.physics.placed.size()==3 and c.physics.falling.is_empty(),"Brittle material leaves no extra solid")
	check((c.volume.column(5,6)&7)==7, "Dense face comes back at its new position")
	var copy := chamber(rows,save(c))
	check(fingerprint(c)==fingerprint(copy), "Post-impact world deserialises exactly")
	var stacked := chamber(["#######","#..d..#","#..d..#","#..r..#","#.....#","#.....#","#..r..#","#######"])
	# A thin ceiling contact is real support, including in a narrow channel.
	stacked.dig(3,3)
	stacked.step(.5)
	check(stacked.tile(3,1)=="dense", "Bedrock above anchors the formation")
	var diagonal := chamber(["#######","#.....#","#.dr..#","#..r..#","#..r..#","#######"])
	diagonal.dig(3,3)
	diagonal.step(.7)
	check(diagonal.tile(2,4)=="dense","A corner alone cannot carry a hanging slab")


func _flow() -> void:
	for tag in ["w","s","l"]:
		var name: String = {"w":"water","s":"swamp","l":"lava"}[tag]
		var rows := ["#########", "#qqq#...#", "#qqq#...#", "##r##...#", "#...#...#", "#...#...#", "#...r...#", "#########"]
		for y in rows.size():
			rows[y] = rows[y].replace("q",tag)
		var c := chamber(rows)
		var before := mass(c)
		c.step(1.0)
		check(c.tile(2,4)=="air" and before[name]==6*FULL, name+" remains sealed")
		c.dig(2,3)
		c.step(.25)
		check(c.fluid_level(2,1)<1 and c.tile(2,4)==name, name+" gravity starts a jet through an actual opening")
		for tick in 150:
			c.step(DT)
			if tick % 10 == 0:
				check(mass(c)==before, name+" conserved during runoff")
		check(c.fluid_level(2,6)>.99 and c.tile(5,6)=="air", name+" no leak across partition")
		c.dig(4,6)
		c.step(3.75)
		check(c.tile(6,6)==name and c.fluid_level(2,6)<1.0, name+" equalises across excavated lateral opening")
		check(absf(c.fluid_level(1,6)-c.fluid_level(7,6))<.035, name+" levels to a flat surface")
		check(mass(c)==before, name+" conserved during redistribution")
		var line: float = 140.0-c.fluid_level(2,6)*20.0
		check(c.fluid_at(Vector2(50,line-.25))=="air" and c.fluid_at(Vector2(50,line+.25))==name, name+" contact at the rendered surface")
		var copy := chamber(rows,save(c))
		check(fingerprint(c)==fingerprint(copy) and mass(copy)==before, name+" reloaded without replenishing the source")
	var u := chamber(["#######","#w###.#","#w###.#","#w###.#","#w###.#","#wwwww#","#######"])
	u.step(4.0)
	check(u.tile(5,3)=="water" and u.tile(5,2)=="air" and mass(u).water==9*FULL, "Hydraulic head through a U bend")
	var v := chamber(["#########","#w#s#l#.#","#w#s#l#.#","#.......#","#.......#","#########"])
	var before := mass(v)
	v.step(7.0)
	check(mass(v)==before and not before.is_empty(), "Conserve individual species through cooling and contamination")
	var speed := []
	for k in ["w","s","l"]:
		var line := chamber(["###","#"+k+"#","#.#","#.#","#.#","###"])
		line.step(.05)
		speed.append(line.fluid_level(1,2))
	check(speed[0]>speed[1] and speed[1]>speed[2] and speed[2]>0, "Water, slurry and magma have different viscosity")


func _reaction() -> void:
	# The water does not jump a divider, turn an entire lake toxic in
	# one frame or release the same gas twice after reloading a crust.
	var channel:=["#########","#swwww#w#","#########"]
	var c:=chamber(channel)
	var source:=mass(c)
	for x in range(2,6):
		var event:Array=c.step(3*DT)
		check(c.tile(x,1)=="swamp" and event.size()==1 and event[0][0]=="taint","Reach poison front %d"%x)
		check(c.tile(7,1)=="water" and mass(c)==source,"No poison through a divider")
		if x==3:c=chamber(channel,save(c))
		if x<5:check(c.tile(x+1,1)=="water","Bounded spread")
	check(c.step(.5).is_empty(),"Settled mixture does not convert twice")
	for mix in [["w","steam"],["s","fume"]]:
		for side in [false,true]:
			var rows:=["#####","#.%s.#" % mix[0],"##l##","#####"]
			if side:rows=["#####","#%sl##" % mix[0],"#####"]
			var hot:=Vector2i(2,1 if side else 2)
			var field=chamber(rows)
			var before:=mass(field)
			var events:Array=field.step(.05)
			check(events.size()==1 and events[0][0]==mix[1],"Correct vapour at actual face")
			check(field.tile(hot.x,hot.y)=="obsidian" and field.solid(hot.x,hot.y),"Glass occupies the former lava")
			check(field.hardness(hot.x,hot.y)>0 and mass(field)==before,"Mineable and conservative")
			var restored=chamber(rows,save(field))
			check(fingerprint(restored)==fingerprint(field),"Complete glass save")
			check(restored.step(.4).is_empty(),"No duplicate emission on reload")
			restored.dig(hot.x,hot.y)
			check(restored.physics.reaction.stone.is_empty() and not restored.solid(hot.x,hot.y),"Drilling removes reaction data")
			var cleared=chamber(rows,save(restored))
			check(cleared.tile(hot.x,hot.y)!="obsidian","Removed crust stays removed")
	var drip_rows:=["#####","#lws#","#####"]
	var drip=chamber(drip_rows)
	# A small first dose boils, the next wetting front finishes the quench.
	drip.physics.liquid[drip.width+drip.half_width+2]=12
	drip.step(3*DT)
	check(drip.tile(1,1)=="lava" and drip.physics.reaction.tempered.size()==1,"Heat budget on a partial quench")
	drip=chamber(drip_rows,save(drip))
	drip.step(.5)
	check(drip.tile(1,1)=="obsidian" and drip.physics.reaction.tempered.is_empty(),"Repeated drips finish cooling after reload")
	var spill:=chamber(["#######","#.....#","#..dr##","#.....#","#.....#","#.www.#","#######"])
	var initial:=mass(spill)
	spill.dig(4,2)
	var threw:=false
	var overtopped:=false
	for frame in 90:
		for e in spill.step(DT):
			if e[0]=="splash" and e[2]=="water" and e[3]>0:threw=true
		overtopped=overtopped or spill.tile(2,4)=="water" or spill.tile(4,4)=="water"
		check(mass(spill)==initial,"Closed impact budget")
	check(threw and overtopped,"Falling mass expels real liquid sideways")


func _plug() -> void:
	var c := chamber(["#######","#.....#","#..dr##","#.....#","###.###","#ww.ww#","###.###","#######"])
	var before := mass(c)
	c.dig(4,2)
	c.step(1.0)
	check(c.tile(3,6)=="dense" and mass(c)==before, "Sinking rock displaces water without deleting it")
	# The open water cell directly under the keystone is an entire sealed
	# one-cell pocket. Displacement must go to the vacated cell above.
	var sealed := chamber(["#####","#...#","#.dr#","#.w.#","#####"])
	sealed.dig(3,2)
	sealed.step(1.3)
	check(mass(sealed).water==FULL and sealed.tile(2,3)=="dense","No liquid lost at solidification")
	var wall := chamber(["#########","#...d...#","#...r...#","#...r...#","#www....#","#########"])
	wall.dig(4,3)
	wall.step(1.0)
	check(mass(wall).water==3*FULL,"Solid interfaces conserve volume")


func _cistern() -> void:
	var count := 64 if "--stress" in OS.get_cmdline_user_args() else 12
	var timings := []
	for r in count:
		var seed_id := 42+r*7183
		var c := Cave.new()
		c.setup(seed_id,r%3,1,{})
		var before := mass(c)
		var start := Time.get_ticks_usec()
		c.dig(3,6)
		c.step(DT)
		timings.append(Time.get_ticks_usec()-start)
		check(c.physics.falling.size()==10 and c.falling_at(6,6)=="dense", "Visible starter cistern @%d"%seed_id)
		c.step(23*DT)
		var copy := Cave.new()
		copy.setup(seed_id,r%3,1,save(c))
		check(fingerprint(c)==fingerprint(copy), "Save in flight preserves sub-tile position @%d"%seed_id)
		for j in 100:
			c.step(DT)
			copy.step(DT)
			if j%19==0:
				check(mass(c)==before and fingerprint(c)==fingerprint(copy), "Continuation deterministic @%d t%d"%[seed_id,j])
		check(c.tile(6,9)=="dense" and c.solid(6,9), "Usable solid ledge @%d"%seed_id)
		check(c.tile(5,8)=="water" and c.tile(5,4)=="air", "Cistern drains into first pit @%d"%seed_id)
		c.dig(6,10)
		c.step(0.23)
		copy.setup(seed_id,r%3,2,save(c))
		check(copy.falling_at(6,9)=="dense" and mass(copy)==before, "Falling plug carries over to the next day")
		copy.step(2.0)
		check(copy.tile(6,13)=="dense" and mass(copy)==before,"Second landing and water total @%d"%seed_id)
		var final_state := save(copy)
		for day in range(3,6):
			copy.setup(seed_id,r%3,day,final_state)
			copy.step(1.0)
			check(copy.tile(6,9)!="dense" and copy.tile(6,13)=="dense" and mass(copy)==before,"No duplication overnight @%d"%seed_id)
			final_state = save(copy)
		check(not copy.can_break_support(4,14) and not copy.can_break_support(c.gate.x,44),"Monsters cannot break structural bolts or seals")
	timings.sort()
	print("Cistern first tick ",count," seeds, median ",timings[count/2]," µs, max ",timings[-1]," µs")


func _tether() -> void:
	var c := chamber(["##.####","##....#","##....#","##....#","#######"])
	var rope := Cable.new()
	rope.setup(c,Vector2(50,-9),20,[])
	for tick in 80:rope.move_axis(1,1)
	for tick in 60:rope.move_axis(0,1)
	var old := rope.center
	check(old.x>100.0 and old.y>65.0,"Test tether bends through the shaft")
	c.physics.install(c,3*Cave.WIDTH+Cave.HALF_WIDTH+3,"dense")
	rope.protect()
	check(rope.fits(rope.center) and rope.center.distance_to(old)<.2,"Detour preserves diver position")
	c.physics.install(c,3*Cave.WIDTH+Cave.HALF_WIDTH+5,"dense")
	check(rope.protect() and rope.fits(rope.center),"A block on the diver releases to nearby space")
	c.physics.install(c,Cave.HALF_WIDTH+2,"dense")
	rope.protect()
	check(rope.fits(rope.center) and rope.center.y > 40.0,"Closing the only shaft keeps diver free of solid rock without yank-back")
	c._put(2,0,"air")
	var clear := true
	for i in 120:
		rope.reel(4)
		clear = clear and rope.fits(rope.center)
	check(clear and rope.length<.01 and rope.center.distance_to(rope.anchor)<.01,"Emergency route returns to the anchor")


func _initialize() -> void:
	_supports()
	_flow()
	_reaction()
	_plug()
	_cistern()
	_tether()
	print("PHYSICS · %d checks | %d failed" % [checks, errors])
	quit(1 if errors else 0)
