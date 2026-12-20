extends Control
## The physics fixtures use a real generated district, an isolated winch
## near each sample, a level-four suit and a full drill. Natural terrain,
## valves, hazard collisions, payouts, ship movement and storage remain live.
const Laws=preload("res://game/world/planet_laws.gd")
const Dive=preload("res://game/world/expedition.gd")
const Cavern=preload("res://game/world/caverns.gd")
const Chart=preload("res://game/screen/chart.gd")
const UI=preload("res://game/ui/ui.gd")
const DT:=1./60
var d
var shots:=""
var failed:=0
var checks:=0
var longest:=0


func check(ok:bool,what:String)->bool:
	checks+=1
	if not ok:
		failed+=1
		push_error(what)
	return ok


func snapshot(tag:String)->void:
	if shots.is_empty():return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(tag+".png"))==OK,"Capture "+tag)


func matrix()->void:
	var profiles:={}
	var placements:={}
	for key in range(1000,3048):
		var p:=Laws.profile(key)
		check(p==Laws.profile(key),"Reproducible planet")
		check(p["trait"]!=p.other and p.other in range(6) and p["trait"] in range(6),"Two different families")
		check(p.current in range(4) and p.gravity==Laws.GRAVITY[p.current],"Orbital rules")
		check(p.name.contains(Laws.NAMES[p.other]) and Laws.hint(key).contains(Laws.ORBITS[p.current]),"Visible forecast")
		for i in [p["trait"],p.other]:
			check(Laws.terrain(p,2,p.bank if i==p["trait"] else -p.bank)==i,"Upper shelf")
			check(Laws.terrain(p,15,p.bank if i==p["trait"] else -p.bank)!=i,"Lower shelf")
		profiles[Vector3i(p["trait"],p.other,p.current)]=true
		placements[hash(p)]=true
	check(profiles.size()==120 and placements.size()>900,"Broad generation")
	print("PROFILE TEST · ",profiles.size()," pair/orbit combinations · ",placements.size()," placement profiles · 2048 seeds")


# Scan from real winches. The test allows drilling through stone, ignores
# rope wrapping and enemy motion, and forbids crossing hot fluid and doors.
func reachable(c,targets:Array)->void:
	var stride:int=c.width
	var grid:PackedStringArray=c._grid
	var cost:=PackedInt32Array()
	cost.resize(grid.size())
	cost.fill(-1)
	var edges:=[-1,1,stride,-stride]
	var open:Array[int]=[]
	for x in c.stops:
		var index:int=x+c.half_width
		open.append(index)
		cost[index]=0
	var front:=0
	while front<open.size():
		var i:=open[front]
		front+=1
		if cost[i]>=154:continue
		for off:int in edges:
			var j:=i+off
			if j<0 or j>=grid.size() or cost[j]>=0 or j/stride>=132:continue
			if grid[j] in ["gate","bedrock","site_door","lava","swamp","sand","dense"]:continue
			cost[j]=cost[i]+1
			open.append(j)
	for p:Vector2i in targets:
		var n:=cost[p.y*stride+p.x+c.half_width]
		check(n>0,"No safe diggable path "+str(c.seed_id)+" "+str(p))
		longest=maxi(longest,n)


func paths()->void:
	var sizes:={}
	for key in range(1000,3000):
		var size:=Cavern.dimensions(key,false)
		if sizes.has(size):continue
		sizes[size]=key
		Game.new_game("endless",key)
		var c:=Cavern.new()
		c.setup(Game.cave_seed(),Game.s.biome,1,Game.s.world)
		var targets:=[]
		for family in [c.laws["trait"],c.laws.other]:
			var mark:Array=Game.s.world.law_marks.get(str(family),[])
			if not check(mark.size()==2,"Missing sample "+str(family)+" on "+str(key)):continue
			var p:=Vector2i(mark[0],mark[1])
			check(p.y>=Laws.MIN_DEPTH[family] and p.y<132,"Depth "+str(key)+" "+str(p))
			check(not c.solid(p.x,p.y),"Passable origin")
			targets.append(p)
		reachable(c,targets)
		if sizes.size()==35:break
	check(sizes.size()==35,"All map dimensions")
	print("PATHS · ",sizes.size()," maps · longest ",longest," cells")


func _mount()->void:
	d=Dive.new()
	UI.place(self,d,UI.RECT)
	d.set_physics_process(false)
	d.fauna.mobs.clear()


func _place(tile:Vector2i)->void:
	var point:=Dive.center_of(tile)
	var top:=tile
	while top.y>0 and not d.cave.solid(top.x,top.y-1):top.y-=1
	d.rope.setup(d.cave,Dive.center_of(top),220,[[point.x,point.y]])
	d._braked=false
	d.vel=Vector2.ZERO
	d.grounded=true
	d._update_position()
	d.view._focus=d.view._target()
	d.view.cam=d.view._focus.round()
	d._reveal(tile)


func drill(p:Vector2i)->void:
	var limit:=180
	var press:int=0
	while press<limit and d.cave.solid(p.x,p.y):
		var direction:Vector2=d.actor.direction_to(Dive.center_of(p))
		if d.find_tile(direction)!=p:break
		d.advance(DT,0,false,false,direction)
		press+=1
	check(press>0 and not d.cave.solid(p.x,p.y),"Mine the intended seam "+str(p)+" at "+str(d.actor))


func _visit(family:int)->void:
	var key:=1000
	while Laws.profile(key)["trait"]!=family:key+=1
	Game.new_game("endless",key)
	Game.go("base")
	Game.s.gear.rope=4
	Game.s.gear.oxygen=4
	Game.s.gear.armor=4
	Game.s.gear.drill=4
	Game.s.protection={"bit":8,"mask":3,"rod":0,"lamp":3,"shell":3}
	check(Game.start_dive(),"Visit planet")
	_mount()
	var marks:Dictionary=Game.s.world.law_marks
	var offer:Array=marks.get(str(family),[])
	if not check(offer.size()==2,"Offer "+str(key)+" "+str(family)):
		d.free()
		return
	var cell:=Vector2i(offer[0],offer[1])
	var site:Dictionary={}
	for node in d.cave.law_sites:
		if node.cell==cell:site=node
		if node.kind==family and node.cell.y<Laws.MIN_DEPTH[family]:
			Laws._claim(d,node)
			check(not Laws._taken(d.cave,family),"Too shallow")
	check(not site.is_empty() and Laws.intact(d.cave,site),"Intact challenge")
	check(Laws.guide(Game.s,family).contains(Laws.CHALLENGES[family]),"Clear instructions")
	check(d.ambience.tip(d,cell).contains(Laws.NAMES[family]),"Hover in place")
	for shop in d.shops.sites:
		check(absi(shop.x-cell.x)>=7 or absi(shop.y-cell.y)>=5,"No overlapping shops")
	_place(cell)
	if family in [Laws.WIND,Laws.BLOOM,Laws.LIGHTNING,Laws.MAGMA,Laws.SAND] and not shots.is_empty():
		_place(cell+Vector2i(-2,0))
		d.advance(DT)
		if family==Laws.LIGHTNING:d.elapsed=Laws.PERIOD-site.phase-.18
		await snapshot("law-"+str(family))
		_place(cell)
	check(d.cave.gravity==Laws.profile(key).gravity,"Actual gravity")
	var stock:=Game.count(Laws.GIFTS[family],true)
	d.jet_fuel=.25
	d.oxygen=d.air_max-85
	d.hp=d.hp_max-35
	var health:float=d.hp
	var air:float=d.oxygen
	d.advance(DT)
	print("SAMPLE · ",key," ",family," ",site.cell," ",d.actor)
	if family==Laws.LIGHTNING:d.elapsed=Laws.PERIOD-site.phase-.18
	if family==Laws.TIDE:await snapshot("law-"+str(family))
	match family:
		Laws.WIND:
			d._jump_buffer=.14
			for i in 30:d.advance(DT)
			check(d.jet_fuel>.35 and d.actor.y<Dive.center_of(cell).y-34,"Updraft")
		Laws.TIDE:
			for i in 28:d.advance(DT,0,true)
			check(d.oxygen>air and d.intake=="water","Oxygen bubbles")
		Laws.BLOOM:
			for i in 20:d.advance(DT)
			check(d.hp>health,"Peaceful regeneration")
			for face in [-1,1]:drill(cell+Vector2i(face,1))
			d.advance(DT)
			d.advance(DT,0,false,false,Vector2.ZERO,Vector2.RIGHT)
			for i in 2:d.advance(DT)
			check(d.ambience.gas.has(cell),"Firing agitates spores")
		Laws.LIGHTNING:
			for i in 16:d.advance(DT)
			check(d.hp<health and not Laws._taken(d.cave,family),"Defenceless crew takes damage")
			Game.s.protection.rod=1
			d.elapsed=Laws.PERIOD-site.phase-.09
			for i in 14:d.advance(DT)
			check(d.jet_fuel==d.JET_CAPACITY,"Lightning rod")
		Laws.MAGMA,Laws.SAND:
			var plug:Vector2i=site.anchor
			var before:float=d.cave.hardness(plug.x-1,plug.y)
			_place(cell+Vector2i(1,0))
			drill(plug)
			check(not Laws.intact(d.cave,site),"Roof pierced")
			if family==Laws.MAGMA:check(d.cave.hardness(plug.x-1,plug.y)>before,"No permanent hot rock bonus")
			var before_spill:float=d.hp
			if family==Laws.MAGMA:d.jet_fuel=d.JET_CAPACITY
			for i in 43:
				if family==Laws.MAGMA and i==2:d.jet_held=true
				d.advance(DT,1 if i<32 else 0)
			d.jet_held=false
			check(d.hp>=before_spill and d.debris.buried<=0,"Sidestep the initial release")
			if family==Laws.MAGMA:
				check(d.cave.tile(plug.x,plug.y+1)=="lava" or d.cave.tile(cell.x,cell.y)=="lava","Flow through open cap")
			else:check(d.cave.tile(cell.x,cell.y)=="sand" or d.cave.falling_at(cell.x,cell.y)=="sand","Falling sand")
			await snapshot("release-"+str(family))
	check(Laws._taken(d.cave,family) and Game.count(Laws.GIFTS[family],true)==stock+1,"Collect "+str(family)+" "+str(d.actor))
	Laws._claim(d,site)
	check(Game.count(Laws.GIFTS[family],true)==stock+1,"No repeat")
	d.sync_save()
	d.free()
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Reload sampling ledger")
	check(Game.s.world.atlas.get("law_discoveries",{}).get(str(family),0)==1,"Planet claim persists")
	check(Game.Research.progress(Game.s)==0,"No study during dive")
	Game.finish_dive(false,site.cell.y)
	check(Game.Research.progress(Game.s)==3 and Game.s.discoveries.has("law/"+str(family)),"Debrief one terrain family")
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Keep field results")
	Game.Journey.collect(Game)
	check(Game.Research.progress(Game.s)==3,"No repeat study on reload")
	Game.s.evening=false
	check(Game.move_district(3),"Move to a second district")
	check(Game.s.world.law_seed==key and Laws.guide(Game.s,family).contains("已采获"),"Same planet, same claim")


func orbit_rules()->void:
	for orbit in 4:
		var key:=1405
		while Laws.profile(key).current!=orbit:key+=1
		Game.new_game("endless",key)
		Game.go("base")
		Game.start_dive()
		_mount()
		var cave=d.cave
		_place(Vector2i(0,4))
		d.advance(DT)
		check(absf(d.vel.y-Laws.GRAVITY[orbit]*DT)<.01,"Actual air acceleration "+str(orbit))
		_place(Vector2i(0,6))
		d.jet_fuel=.2
		for frame in 18:d.advance(DT)
		check(d.grounded and ((d.jet_fuel>.55)==(orbit==1)),"Heavy orbit recharge")
		check(not d.ambience.vents.is_empty(),"Real oxygen stops")
		for v in d.ambience.vents:
			var base:int=42+int(v.y)/4
			check(v.capacity==base*(2 if orbit==2 else 1),"Vent capacity")
		check(is_equal_approx(Laws.hardness(cave,0,6,"crystal"),.73 if orbit==3 else 1.),"Crystal drill bonus")
		check(Laws.hardness(cave,0,6,"stone")==1.,"No free stone")
		d.free()


func chart()->void:
	Game.new_game("endless",51)
	Game.go("base")
	Game.s.fuel=12
	Game.launch()
	Game.finish_takeoff()
	if not check(Game.s.phase=="space","Chart from ship"):return
	var page:=Chart.new()
	UI.place(self,page,UI.RECT)
	page.set_process(false)
	page._focus()
	page.pointer=page.sector.planet(2)
	page._tick(.1)
	var expected:=Chart.landing_rules(Game.s,2)
	check(expected==Laws.profile(Game.s.routes[2].seed_id),"Landing forecast")
	check(Chart.landing_rules(Game.s,Game.s.solar.home)==Laws.profile(51),"Local star retains its own rules")
	Game.s.routes[3].seen=true
	Game.s.solar.archive["3"]={"world":{"journey":true}}
	check(Chart.landing_rules(Game.s,3).is_empty(),"Old planet does not advertise new geology")
	Game.s.routes[3].seen=false
	Game.s.solar.archive.erase("3")
	await snapshot("forecast")
	page.free()
	check(Game.fly_to(2) and Game.advance_flight(9.) and Game.land(2),"Arrival")
	check(Game.s.world.law_seed==Game.s.seed_id,"New planet identity")
	Game.go("base")
	Game.start_dive()
	_mount()
	check(d.cave.laws==expected,"Forecast agrees with arrival")
	d.free()


func legacy()->void:
	Game.new_game("story",42)
	var c:=Cavern.new()
	c.setup(Game.cave_seed(),Game.s.biome,1,Game.s.world)
	check(c.laws.is_empty() and c.law_sites.is_empty() and c.gravity==392.,"Crash planet has no new geography")
	Game.new_game("endless",51)
	Game.s.world.erase("law_seed")
	c.setup(Game.cave_seed(),Game.s.biome,1,Game.s.world)
	check(c.laws.is_empty() and c.law_sites.is_empty() and c.gravity==392.,"Older continent remains unchanged")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	theme=UI.make_theme()
	Game.storage.folder="user://laws-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	if "--paths" in OS.get_cmdline_user_args():
		paths()
	else:
		matrix()
		legacy()
		for i in 6:await _visit(i)
		orbit_rules()
		await chart()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("PLANET LAWS · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))
