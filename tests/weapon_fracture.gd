extends "res://tests/depth_events.gd"
## Geometry is a fixture, attacks go through the live combat resolver.
const Fracture=preload("res://game/world/weapon_fracture.gd")
const Arms=preload("res://game/world/arsenal.gd")
const WALL:=Vector2i(2,8)


func _put(p:Vector2i,kind:String)->void:
	d.cave._grid[p.y*d.cave.width+p.x+d.cave.half_width]=kind


func _wall(kind:String)->void:
	d.fracture.marks.clear()
	d.projectiles.modes.clear()
	d.projectiles.cord.clear()
	d.projectiles.flights.clear()
	for y in range(4,13):
		for x in range(-1,10):
			_put(Vector2i(x,y),kind if x==WALL.x else "air")
	d.rope.center=d.center_of(Vector2i(1,WALL.y))
	d._update_position()


func _attack(id:String,rank:int,alt:=false)->void:
	Arms.fit(Game.s,id,[],rank)
	if alt:d.projectiles.modes[id]=true
	d.fauna.attack(Vector2.RIGHT,id!="blade",false)
	if alt:
		for tick in 60:
			d.projectiles.tick(d,DT,Vector2.RIGHT)
			if d.projectiles.flights.is_empty() and d.projectiles.cord.is_empty():break


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.new_game("story",42)
	Game.go("base")
	check(Game.start_dive(),"New expedition")
	mount()
	d.fauna.mobs.clear()
	d.flora=null
	var stock:Dictionary=Game.s.bag.duplicate()
	for kind in Fracture.LEVEL:
		var rank:int=Fracture.LEVEL[kind]
		_wall(kind)
		if rank>1:
			for i in 8:_attack("pulse",rank-1)
			check(d.cave.solid(WALL.x,WALL.y) and d.fracture.marks.is_empty(),"Cannot wear down "+kind+" underlevel")
		for i in 8:
			_attack("pulse",rank)
			if not d.cave.solid(WALL.x,WALL.y):break
		check(not d.cave.solid(WALL.x,WALL.y),"Cut "+kind)
	for id in Arms.WEAPONS:
		for alt in [false,true]:
			if alt and not Arms.MODES.has(id):continue
			_wall("rock")
			for i in 4:
				_attack(id,4,alt)
				if d.fracture.marks.size() or not d.cave.solid(WALL.x,WALL.y):break
			check(not d.fracture.marks.is_empty() or not d.cave.solid(WALL.x,WALL.y),"First wall contact "+id+" alt "+str(alt))
	for kind in ["ore","stone","crystal","relic","chip","site_chest","site_wall","site_door","gate","bedrock"]:
		_wall(kind)
		for i in 4:_attack("lance",4)
		check(d.cave.tile(WALL.x,WALL.y)==kind and d.fracture.marks.is_empty(),"Do not mine or open "+kind)
	_wall("rock")
	var lock:int=d.field_kit.cap
	d.field_kit.cap=WALL.y
	_attack("lance",4)
	check(d.cave.solid(WALL.x,WALL.y) and d.fracture.marks.is_empty(),"Pressure plane")
	d.field_kit.cap=lock
	_wall("rock")
	_attack("pulse",2)
	var stored:Array=d.fracture.packed(d)
	check(stored.size()==1 and Fracture.valid(stored),"Partial hit valid")
	var resumed:=Fracture.new()
	resumed.restore(d,stored)
	d.fracture=resumed
	_attack("pulse",2)
	check(d.cave.solid(WALL.x,WALL.y),"Two 15-power hits not enough")
	_attack("pulse",2)
	check(not d.cave.solid(WALL.x,WALL.y),"Third hit after reload")
	_wall("rock")
	_attack("pulse",2)
	d.elapsed+=4.
	check(d.fracture.packed(d).is_empty(),"Old cracks expire")
	for j in 2:_attack("pulse",2)
	check(d.cave.solid(WALL.x,WALL.y),"Expired cracks do not count")
	for bad in [[[2,8,"ore",1,1]],[[2,8,"rock",40,1]],[[2,8,"rock",1,NAN]],[[2,-5,"rock",1,1]],{}]:
		check(not Fracture.valid(bad),"Malformed damage state")
	_wall("rock")
	# Body between a pulse and the wall absorbs the hit.
	d.rope.center=d.center_of(Vector2i(-1,WALL.y))
	d._update_position()
	d.view.cam=d.actor-Vector2(240,135)
	var mob:Dictionary=d.fauna.add("crab",Vector2i(1,WALL.y))
	mob.hp=100
	mob.total=100
	check(d.fauna._target_exposed(mob,mob.p),"Body in live camera and light")
	_attack("pulse",3)
	check(mob.hp<100 and d.fracture.marks.is_empty(),"Body blocks wall")
	d.fauna.mobs.clear()
	_wall("dense")
	d.projectiles.modes.pulse=true
	Arms.fit(Game.s,"pulse",[],2)
	d.fauna.attack(Vector2.RIGHT,true,false)
	Arms.fit(Game.s,"blade",[],4)
	for i in 8:d.projectiles.tick(d,DT,Vector2.ZERO)
	check(d.fracture.marks.is_empty(),"Delayed projectile retains launch rank")
	check(stock==Game.s.bag and not Game.s.world.has("core_bag"),"No blast spoils or geological credit")
	d.free()
	await Sound.shutdown()
	print("WALL STRIKE · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
