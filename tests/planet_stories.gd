extends "res://tests/planet_laws.gd"
## The law samples below use the real field fixtures in planet_laws.
## The receipt tests explicitly synthesize prior objective ledgers, not
## fights, to exercise progression, persistence and single payment.
const Tales=preload("res://game/core/planet_stories.gd")
const D=preload("res://game/core/districts.gd")
const Native=preload("res://game/world/depth_events.gd")
const Shift=preload("res://game/food/shift.gd")


func _seed_matrix()->void:
	var profiles:={}
	var shapes:={}
	var ledgers:={}
	var proofs:={}
	Game.new_game("story")
	check(Tales.entries(Game.s).is_empty(),"Crash site has no native ledger")
	Game.new_game("endless",51)
	Game.s.world.erase("law_seed")
	check(Tales.entries(Game.s).is_empty(),"Old geography stays old")
	for star in range(1000,3048):
		var state:={"mode":"endless","seed_id":star,
			"world":{"journey":true,"atlas":{},"district":0,"law_seed":star,"continent":{"story":false}}}
		var chapters:=Tales._chapters(star)
		var route:=Tales._route(state)
		profiles[str(chapters)]=true
		shapes[Cavern.dimensions(star,false)]=true
		ledgers[str(route)]=true
		check(Tales._route(state)==route,"Stable route")
		var ports:={}
		for i in 3:
			for port in route[i]:
				check(port>0 and port<24,"Allowed destination")
				ports[port]=true
			if i<2:check(D.theme(state,route[i][0])==Tales.THEMES[chapters[i]],"First puzzle follows theme")
		check(ports.size()==8,"Distinct ports")
		if not proofs.has(str(chapters)):
			proofs[str(chapters)]=true
			var rows:=Tales.entries(state)
			check(rows.size()==3 and rows[2].locked and rows[2].step==0,"Visible sealed epilogue")
			for i in 3:
				for task in Tales.STEPS[chapters[i]]:
					var marker:={}
					Tales._describe(state,marker,route[i],task)
					check(not marker.hint.is_empty(),"Every step has a field hint")
					if marker.has("x"):
						var dim:=Cavern.dimensions(D.seed_for(state,marker.port),false)
						check(marker.x in Cavern.docks(dim.x/2) and marker.get("y",0)<dim.y,"Valid projected winch and depth")
	check(profiles.size()==120 and shapes.size()==35,"Rule and size coverage")
	print("PROFILES · 2048 seeds · ",profiles.size()," rules · ",shapes.size()," sizes · ",ledgers.size()," routes")
	for id in 10:
		var cost:=0
		for goods in Tales._goods(id):
			cost+=Tales._goods(id)[goods]*Game.Catalog.ITEMS[goods][4]
		check((cost>=400 and cost<=600) if id<6 else (cost>=850 and cost<=1200),"Price band for "+str(id))


func _reload()->void:
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1) and not Game.storage.recovered,"No fallback on reload")


func _at(port:int)->void:
	Game.s.evening=false
	if port!=Game.s.world.district:check(Game.move_district(port),"Visit district "+str(port))


func _receipt(task:Array,ports:Array)->void:
	Game.s.evening=false
	if task[2]>=0:_at(ports[task[2]])
	var s:Dictionary=Game.s
	var w:Dictionary=s.world
	var arg:Variant=task[1]
	if task[0] in ["visit","dish"]:
		s.phase="dinner"
		var r:={"served":6,"aliens":1,"total":6,"earned":100,"local_meals":3,"local_dishes":{"rice":2,"grill":1}}
		if task[0]=="dish":
			var book:Dictionary=w.atlas.get_or_add("cookbook",{"story":false,"pages":{}})
			book.pages[Game.Chef.IDS[arg]]={"day":s.day,"sample":""}
		Game.finish_dinner(r)
		return
	check(Game.start_dive(),"Start receipt test")
	var depth:=120
	match task[0]:
		"law":w.atlas.get_or_add("law_discoveries",{})[str(arg)]=s.day
		"ruin":w.sites={"progress":{"R002":{"open":true,"looted":true}}}
		"event":w.get_or_add("expeditions",{})[arg]=s.day
		"hunt":w.get_or_add("hunt_marks",{})[arg]=s.day
		"elite":w.get_or_add("elites",{})[str(arg)]=s.day
		"bed":
			var crop:String=Tales.Routes.BEDS[arg]
			w.deep_harvest={crop:s.day}
			Game.carry(crop)
		"rig","flare":
			var primary:String=arg if task[0]=="rig" else "wing"
			s.field_builds={"primary":primary,"made":{primary:true}}
			if task[0]=="flare":
				s.field_builds.aux="flare"
				s.field_builds.made.flare=true
			s.dive.field_build={"cells":2}
		"pair","wild":
			s.kit="light"
			w.life={"day":s.day,"taken":{"C001":true,"C002":true}}
			Game.carry("D001")
			Game.carry("D002")
			Game.carry("cap")
		"air":s.dive.air=100.
		"ballast":
			s.kit="heavy"
			Game.carry("ore",8)
		"guard":s.boss_dead=true
	Game.finish_dive(false,depth)


func _receipts(star:int)->void:
	Game.new_game("endless",star)
	Game.go("base")
	var route:=Tales._route(Game.s)
	var chapters:=Tales._chapters(star)
	# Refuse rewards for a location on another seed or an out-of-range mask.
	var broken:Dictionary=Game.s.duplicate(true)
	broken.world.atlas.local_tales={str(chapters[2]):1}
	check(not Tales.valid(broken),"Reject premature finale")
	broken.world.atlas.local_tales={str(chapters[0]):1<<12}
	check(not Tales.valid(broken),"Reject unknown proof")
	broken.world.atlas.local_tales={"0":[]}
	check(not Tales.valid(broken),"Reject malformed story state")
	check(Game.start_dive(),"A casualty leaves all story slots empty")
	Game.s.world.atlas.law_discoveries={str(chapters[0]):Game.s.day}
	Game.finish_dive(true,75)
	check(Tales._marks(Game.s).is_empty(),"Death cannot bank a story")
	Game.s.world.atlas.erase("law_discoveries")
	for i in 3:
		var id:int=chapters[i]
		var before:float=0.
		if i<2:before=Game.attr(Tales.PERKS[id][0])
		var marker:=Tales.entries(Game.s)
		check(not marker[i].locked,"Epilogue opens after both local endings")
		if i==2:
			_receipt(Tales.STEPS[id][3],route[i])
			check(Tales.entries(Game.s)[2].step==0,"The last meal cannot be served before the fieldwork")
		for task in Tales.STEPS[id]:
			_receipt(task,route[i])
		_reload()
		var row:Dictionary=Tales.entries(Game.s)[i]
		check(row.done and row.step==row.total,"Resolve "+str(id)+" · "+str(Tales._marks(Game.s)))
		if i<2:check(Game.attr(Tales.PERKS[id][0])>before,"Regional equipment effect")
		var stock:Dictionary=Game.s.stock.duplicate()
		Game.s.evening=false
		check(Game.start_dive(),"Check replay payment")
		Game.finish_dive(false,16)
		check(Game.s.stock==stock,"No duplicate payout")
	check(Game.s.world.atlas.done.is_empty(),"Zero mandatory lighthouses")
	var previous:Dictionary=Tales._marks(Game.s).duplicate()
	Game.s.fuel=12
	check(Game.launch(),"Stories never block travel")
	Game.finish_takeoff()
	check(Game.fly_to(2) and Game.advance_flight(10.) and Game.land(2),"Change planets")
	Game.go("base")
	check(Tales._marks(Game.s).is_empty(),"Fresh planet has its own stories")
	check(Tales.value(Game.s,Tales.PERKS[chapters[0]][0],100.)==100.,"Local equipment stays behind")
	_reload()
	check(Game.launch(),"Fresh planet can leave immediately")
	Game.finish_takeoff()
	check(Game.fly_to(1) and Game.advance_flight(10.) and Game.land(1),"Return to sold restaurant")
	Game.go("base")
	_reload()
	check(Tales._marks(Game.s)==previous and Tales.entries(Game.s)[2].done,"Restore local story")
	print("LEDGER FIXTURE · ",star," · ",chapters," · routes ",route," · ",previous)


# This scan checks drillable geometry from the exact projected winch.
# Assume a mask and full drill; no rope bend simulation and no live enemies.
func _reach(c,shaft:int,goal:Vector2i)->void:
	var stride:int=c.width
	var visited:=PackedInt32Array()
	visited.resize(c._grid.size())
	visited.fill(-1)
	var start:int=shaft+c.half_width
	var target:int=goal.x+c.half_width+goal.y*stride
	var open:Array[int]=[start]
	visited[start]=0
	var head:=0
	while head<open.size():
		var i:=open[head]
		head+=1
		if i==target or visited[i]>=218:break
		for delta:int in [-1,1,-stride,stride]:
			var n:=i+delta
			if n<0 or n>=visited.size() or visited[n]!=-1:continue
			if c._grid[n] in ["gate","bedrock","site_door","lava"]:continue
			visited[n]=visited[i]+1
			open.append(n)
	var count:=visited[target]
	check(count>0,"No path from "+str(shaft)+" to "+str(goal)+" in "+str(c.seed_id))
	longest=maxi(longest,count)


func _check_port(c,ports:Array,task:Array)->bool:
	var marker:={}
	Tales._describe(Game.s,marker,ports,task)
	if not marker.has("x"):return false
	var spot:=Vector2i.ZERO
	var arg:Variant=task[1]
	match task[0]:
		"guard":
			check(marker.x==c.gate.x and marker.y==c.gate.y,"Correct departure gate")
			spot=c.gate+Vector2i.UP
		"bed":
			spot=c.mainland.points[arg]
			check(spot.y==marker.y and absi(spot.x-marker.x)<6,"Harvest projection")
		"elite":
			spot=c.mainland.elites[Tales.Routes.TROPHIES.find(arg)]
			check(spot.y==marker.y and absi(spot.x-marker.x)<6,"Hunter projection")
		"event":
			var ev:Dictionary=Native.entries(Game.s).filter(func(e):return e.id==arg)[0]
			check(ev.shaft==marker.x and ev.y==marker.y,"Exact mission marker")
			spot=Native.cell(ev)
		"ruin","hunt":
			var room:="R002"
			if task[0]=="hunt":
				room=Tales.Dens.routes(Game.s).filter(func(r):return r.id==arg)[0].room
			var hall:Dictionary=c.sites.rooms.filter(func(r):return r.id==room)[0]
			if task[0]=="ruin":
				check(hall.origin.x==23 and hall.mode=="district" and D.Trail.NAMES[hall.station.type]==arg,"Matching east rite")
			spot=hall.origin+Vector2i(-hall.dir,5 if task[0]=="ruin" else 6)
		_:return false
	_reach(c,marker.x,spot)
	return true


func _itineraries()->void:
	var endings:={}
	var sizes:={}
	var count:=0
	var total:=0
	var seeds:=[1002,1009,1012,1008,1003,1000]
	for k in seeds:endings[Tales._chapters(k)[2]]=true
	for k in range(1013,1050):
		var orbit:int=Tales._chapters(k)[2]
		if endings.has(orbit):continue
		seeds.append(k)
		endings[orbit]=true
	for star in seeds:
		Game.new_game("endless",star)
		Game.go("base")
		var route:=Tales._route(Game.s)
		var ids:=Tales._chapters(star)
		var reached:=0
		for chapter in 3:
			var ports:Array=route[chapter]
			for port in ports:
				_at(port)
				var c:=Cavern.new()
				c.setup(Game.cave_seed(),Game.s.biome,1,Game.s.world)
				sizes[Vector2i(c.width,c.depth)]=true
				count+=1
				for task in Tales.STEPS[ids[chapter]]:
					if task[2]<0 or ports[task[2]]!=port:continue
					if _check_port(c,ports,task):reached+=1
				if chapter<2 and port==ports[0]:
					var family:int=ids[chapter]
					var point:Array=Game.s.world.law_marks.get(str(family),[])
					if not check(point.size()==2,"Actual sample location"):continue
					var marker:={}
					Tales._describe(Game.s,marker,ports,["law",family,-1,""])
					_reach(c,marker.x,Vector2i(point[0],point[1]))
					reached+=1
		total+=reached
		print("PROJECTION · ",star," · ",ids," · ",reached," projected approaches")
	print("ROUTES · ",seeds.size()," planets · ",count," maps · ",sizes.size()," sizes · ",total," targets · longest ",longest)


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	theme=UI.make_theme()
	Game.storage.folder="user://tales-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	if "--routes" in OS.get_cmdline_user_args():
		_itineraries()
	else:
		_seed_matrix()
		var finales:={}
		for i in 6:
			await _visit(i)
			var row:Dictionary=Tales.entries(Game.s)[0]
			check(row.step==1,"Actual local sample enters story for "+str(i))
			var star:int=Game.s.seed_id
			finales[Tales._chapters(star)[2]]=true
			_receipts(star)
		for star in range(1013,1050):
			var orbit:int=Tales._chapters(star)[2]
			if finales.has(orbit):continue
			_receipts(star)
			finales[orbit]=true
		check(finales.size()==4,"All endings")
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("PLANET STORIES · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))
