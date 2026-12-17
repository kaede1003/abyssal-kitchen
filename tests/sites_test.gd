extends SceneTree
## Pure map and mechanism coverage. The companion sites_walk.tscn exercises
## movement, combat and controls without relocating the player.
const Cave=preload("res://game/world/caverns.gd")
const Tether=preload("res://game/world/dive_tether.gd")
const DT:=1.0/60
var errors:=0
var checks:=0


class DummyView:
	func ring(_a,_b,_c,_d):pass
	func burst(_a,_b,_c,_d):pass
	func quake(_a):pass


class Probe:
	const NONE:=Vector2i(-999,-999)
	const FOOT:=Vector2(0,9)
	var cave
	var rope:=Tether.new()
	var actor:=Vector2(10,-9)
	var view:=DummyView.new()
	var items:Dictionary={}
	var museum:Array=[]
	func _init(field):
		cave=field
		rope.setup(field,actor,84,[])
	func get_node_or_null(path:String):
		return self if path=="/root/Game" else null
	func record_ruin(id:String):museum.append(id)
	func center_of(cell:Vector2i):return (Vector2(cell)+Vector2(.5,.5))*20
	func tile_at(pos:Vector2):return Vector2i((pos/20).floor())
	func award(id:String,n:int,_p:Vector2):items[id]=int(items.get(id,0))+n
	func hint(_a,_b):pass
	func go(cell:Vector2i):
		actor=center_of(cell)+Vector2.DOWN
	func drill(cell:Vector2i,blast:=false):
		cave.sites.mined(self,cell,blast)
		cave.dig(cell.x,cell.y)
	func wait(n:int):
		for i in n:
			cave.step(DT)
			cave.sites.tick(self,DT)


func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		if errors<15:push_error(label)


func start(planet:int,world:Dictionary={},day:=1) -> RefCounted:
	var c:=Cave.new()
	c.setup(planet,posmod(planet,3),day,world)
	return c


func packed(c) -> Dictionary:
	c.sync_save()
	return JSON.parse_string(JSON.stringify(c._world,"",false,true))


func _geology() -> void:
	var ids:Dictionary={}
	var modes:Dictionary={}
	var trials:=128 if "--stress" in OS.get_cmdline_user_args() else 40
	for i in trials:
		var planet:=hash(Vector2i(739*i,88))
		var c=start(planet)
		var map=c.sites
		check(map.rooms.size()==11,"Eleven intact sites @%d"%i)
		var seen:Dictionary={}
		var cultures:Dictionary={}
		var n:=0
		for room in map.rooms:
			ids[room.id]=true
			modes[room.mode]=true
			cultures[room.culture]=true
			check(not seen.has(room.id),"Unique room reward @%d"%i)
			seen[room.id]=true
			var valid:bool=room.culture in [0,1,2,3] and room.area.end.x<=48 and room.area.position.x>=-47
			for part in room.parts:
				n+=1
				var p:Vector2i=part.p
				valid=valid and map.pieces[p]==part and not abs(p.x) in [0,10,20]
				if part.tile!="":valid=valid and c.tile(p.x,p.y)==part.tile
			check(valid,"Parts and collision agree "+str(room.id))
			check(c.hardness(room.chest.x,room.chest.y)>0 and c.hardness(room.doors[0].x,room.doors[0].y)<0,"Chests break, closed gates latch")
		check(n==map.pieces.size(),"No two fixtures occupy one cell @%d"%i)
		check(cultures.size()==4,"All four civilizations present @%d"%i)
		for x in [0,10,20,-10,-20]:
			check(c.tile(x,1)=="cap" and c.tile(x,2)=="ore","Original guarantee survives")
		var original:=hash(c._grid)
		var copy=start(planet,packed(c))
		check(hash(copy._grid)==original,"First visit and reload match @%d"%i)
	check(ids.size()==32 and modes.size()==5,"All 32 catalogue records and all five distinct mechanisms can occur")
	print("Field survey ",trials," planets, ",ids.size()," unique records, ",modes.keys())


func _mechanisms() -> void:
	var exercised:Dictionary={}
	for i in range(8):
		var c=start(42+i)
		var d:=Probe.new(c)
		d.wait(12)
		for room in c.sites.rooms:
			check(not room.state.open,"No automatic opening of "+str(room.id))
			var goal:Vector2i=room.chest
			# Test line of sight independently of the range cap.
			if room.micro:
				d.drill(room.entry)
				d.go(room.entry)
				check(not c.sites.use(d,goal),"Closed door blocks a chest only two cells away")
			else:
				check(not c.sites.use(d,goal),"Distant chest cannot be used through a wall")
			match room.mode:
				"lever":
					check(c.sites.use(d,room.lever),"Pull shrine lever")
				"weight":
					d.go(room.plate)
					d.wait(4)
					check(not room.state.open,"The light chef cannot trigger a heavy plate")
					d.go(room.release)
					check(c.sites.use(d,room.release),"Release pin")
					d.wait(5)
					check(not room.state.open,"Door waits for a real falling weight")
					d.wait(41)
					check(c.tile(room.plate.x,room.plate.y)=="dense","Fallen keystone landed on the actual plate")
				"step":
					d.go(room.plate)
					d.wait(1)
					check(room.state.open,"Foot pressure opens the door")
				"lamps":
					d.go(room.first)
					check(c.sites.use(d,room.first) and not room.state.open,"One lantern alone is not enough")
					check(not c.sites.use(d,room.first),"One lamp cannot count twice")
					d.go(room.second)
					check(c.sites.use(d,room.second),"Close the last segment of the circuit")
				"sluice":
					d.drill(room.plug,true)
					check(not room.state.open,"Dry rotor cannot be signalled by breaking the plug alone")
					d.wait(32)
					check(c.fluid_level(room.rotor.x,room.rotor.y)>0 or room.state.open,"Actual water reaches wheel")
			exercised[room.mode]=true
			var passable:bool=room.state.open
			for p in room.doors:passable=passable and not c.solid(p.x,p.y)
			check(passable,"Open physical passage "+str(room.id))
			d.go(goal-Vector2i(room.dir,0))
			check(c.sites.use(d,goal),"Reach and open physical chest "+str(room.id))
			var original:=hash(d.items)
			d.drill(goal,true)
			check(not c.sites.use(d,goal) and hash(d.items)==original,"No second payout "+str(room.id))
		check(d.museum.size()==11,"Each opened chest records a find exactly once")
		var reload=start(42+i,packed(c),3)
		var copy:=Probe.new(reload)
		copy.wait(35)
		for room in reload.sites.rooms:
			copy.go(room.chest-Vector2i(room.dir,0))
			check(room.state.open and room.state.looted and not reload.sites.use(copy,room.chest),"Cross-day room state "+str(room.id))
		check(copy.items.is_empty() and copy.museum.is_empty(),"No duplicate contents after day change")
	check(exercised.size()==5,"Ran all switches")


func _alternative() -> void:
	var c=start(42)
	var d:=Probe.new(c)
	var room:Dictionary=c.sites.rooms[1]
	var wall:Vector2i=room.chest+Vector2i.LEFT
	check(c.tile(wall.x,wall.y)=="site_wall","Breakable outside wall")
	d.drill(wall)
	check(d.items.is_empty() and not c.solid(wall.x,wall.y),"Ordinary masonry is terrain, not a collectible")
	d.go(wall)
	check(not room.state.open and c.sites.use(d,room.chest),"Digging behind the door can bypass the mechanism")
	check(not room.state.open and room.state.looted and d.museum==["R005"],"Bypass does not falsely mark the waterwheel active")
	var count:=hash(d.items)
	d.drill(room.crate,true)
	check(hash(d.items)!=count,"Direct blast breaks a real supply crate")
	count=hash(d.items)
	d.drill(room.crate,true)
	check(hash(d.items)==count,"Destroyed crate pays once")
	var old:=packed(c)
	old.erase("sites")
	var legacy=start(42,old)
	check(not legacy.solid(wall.x,wall.y) and not legacy.solid(room.chest.x,room.chest.y),"Pre-migration tunnels are preserved")
	var legacy2=start(42,packed(legacy))
	check(hash(legacy._grid)==hash(legacy2._grid),"No retrofit drift on reload")


func _initialize() -> void:
	_geology()
	_mechanisms()
	_alternative()
	print("SITES · ",checks," checks | ",errors," failed")
	quit(1 if errors else 0)
