extends Node
## The local rig can be attached to a real vent or to the bank of a
## controlled reaction basin. Only the dividers are opened by the test.
const Dive=preload("res://game/world/expedition.gd")
const Cave=preload("res://game/world/caverns.gd")
const DT:=1.0/60
var checks:=0
var errors:=0
var d
var frames:=0
var folder:=""

func check(value:bool,why:String)->void:
	checks+=1
	if not value:
		push_error(why)
		errors+=1

func place(tile:Vector2i)->void:
	var point:=Dive.center_of(tile)
	var top:=tile
	while top.y>0 and not d.cave.solid(top.x,top.y-1):top.y-=1
	d.rope.setup(d.cave,Dive.center_of(top),220,[[point.x,point.y]])
	d._braked=false
	d._update_position()
	d.view._focus=d.view._target()
	d.view.cam=d.view._focus.round()
	d._reveal(tile)

func attach()->void:
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	d.fauna.mobs.clear()

func begin()->void:
	if is_instance_valid(d):d.free()
	Game.new_game("story")
	Game.go("base")
	Game.s.gear.rope=4
	Game.s.protection={"bit":8,"lamp":3}
	Game.start_dive()
	attach()

func record(k:int)->void:
	if folder.is_empty() or k%5 not in [0,2]:return
	d.view.tick(DT)
	d.hud.tick(DT)
	await RenderingServer.frame_post_draw
	var shot:=get_viewport().get_texture().get_image()
	shot.save_png(folder.path_join("air%04d.png"%frames))
	frames+=1

func _vent()->void:
	begin()
	var wells:Array=d.ambience.vents
	print("Natural oxygen vents ",wells.size())
	check(wells.size()>=20,"Oxygen reachable across the planet")
	var v:Dictionary={}
	for station in wells:
		if station.y<55 and d.cave.tile(station.x+1,station.y)=="air" and d.cave.tile(station.x+1,station.y-1)=="air" and d.cave.solid(station.x+1,station.y+1) and d.ambience.usable(d.cave,station):
			v=station
			break
	if v.is_empty():v=wells[0]
	var tile:=Vector2i(v.x+1,v.y)
	print("Refill at ",tile)
	place(tile)
	d.oxygen=23
	var amount:float=v.left
	for i in 106:
		d.elapsed+=DT
		d._breathe(DT)
		d.ambience.tick(d,DT)
		await record(i)
	check(d.oxygen>55 and v.left<amount-35,"Oxygen amount increases and reserve falls")
	var remains:float=v.left
	d.sync_save()
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Valid vent save")
	d.free()
	attach()
	place(tile)
	check(is_equal_approx(d.ambience.vents[wells.find(v)].left,remains),"No refill by loading")
	for i in 200:d.ambience.tick(d,DT)
	check(d.ambience.vents[wells.find(v)].left==0 and not d.ambience.filling,"Finite output")
	d._finish(false)
	d.free()
	Game.start_dinner()
	Game.finish_dinner({"served":3})
	Game.start_dive()
	attach()
	check(d.ambience.vents[wells.find(v)].left==amount,"Recharges after dinner")

func _basin()->void:
	begin()
	var c=d.cave
	c._grid.fill("rock")
	c._put(0,0,"bedrock")
	for x in range(-14,19):
		for y in range(12+absi(x)/7,18):c._put(x,y,"air")
	for y in [18,19]:
		for x in range(-11,-7):c._put(x,y,"swamp")
		for x in range(-6,1):c._put(x,y,"water")
	c._put(2,18,"lava")
	# A floor-to-ceiling wall separates a safe alcove from the pool.
	for y in range(11,18):c._put(6,y,"rock")
	c.volume=Cave.Relief.new(c._grid,c.width,c.gate,c.seed_id)
	c.physics=Cave.Strata.new()
	c.physics.native_roots(c)
	c.physics.setup(c,{})
	c._art=null
	c.sites.rooms.clear()
	c.sites.pieces.clear()
	d.shops.sites.clear()
	d.ambience.vents.clear()
	d.life.actors.clear()
	d.flora=null
	var species:Dictionary={}
	for spec in Game.Records.db().monsters:
		if spec.body=="水生" and spec.id!="C145":
			species=spec
			break
	var sample:Dictionary=d.life.Motion.actor({"x":-3,"y":19,"phase":125,"side":1,"freshwater":true},species)
	d.life.actors.append(sample)
	place(Vector2i(3,17))
	# Keep the observation chamber visible for mixing and mortality close-ups.
	if not folder.is_empty():
		d.view.get_node("SurveyFilter").visible=false
		d.view.get_node("UndergroundFrame").visible=false
		d.seen.fill(1)
		d.sight.visible.fill(1)
	for k in 390:
		if k==48:c.dig(-7,18)
		if k==166:c.dig(1,18)
		d.elapsed+=DT
		d._tick_timers(DT)
		d._step_terrain(DT)
		d._update_position()
		d.life.tick(d,DT)
		d.ambience.tick(d,DT)
		if k==35:check(d.life.actors.size()==1,"Swimmer alive before breach")
		if k==128:
			check(c.tile(-3,19)=="swamp","Mixing reaches the freshwater cell")
			check(d.life.actors.is_empty() and d.ambience.fish.size()>0,"Poison reaches an actual swimming specimen")
			check(not Game.s.world.life.taken.has(species.id) and Game.s.world.life.casualties.has(species.id),"No free sample or kill credit")
		await record(k)
	print("Mixing ",c.physics.reaction.measures," HP ",d.hp)
	check(c.tile(2,18)=="obsidian" and d.ambience.poisoned and d.hp<d.hp_max,"Toxic quench injures the nearby pilot")
	check(not d.ambience.gas.has(Vector2i(7,17)),"Solid wall blocks gas")
	var hp:float=d.hp
	Game.s.protection.mask=1
	for i in 180:
		d._tick_timers(DT)
		d.ambience.tick(d,DT)
	check(d.ambience.filtering and d.hp==hp,"Mask stops direct damage")
	var restored:=preload("res://game/world/cave_air.gd").new()
	var before:float=d.ambience.sources.front().left
	d.sync_save()
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Active gas save")
	restored.setup(d)
	check(restored.gas.has(Vector2i(3,17)) and is_equal_approx(restored.sources.front().left,before),"Loading restores the original cloud lifetime")
	Game.s.protection.mask=0
	for i in 1400:
		d._tick_timers(DT)
		restored.tick(d,DT)
		if d.hp<=0:break
	check(d.hp<=0 and d.death_cause=="毒雾侵蚀","Exposure can kill an unprotected pilot")

func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://air-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	folder=OS.get_environment("AIR_SHOTS")
	for tank in range(1,5):
		for y in range(9,193):
			check(Dive.air_rate(y,tank)>Dive.air_rate(y-1,tank),"Deeper costs more")
			if tank>1:check(Dive.air_rate(y,tank)<Dive.air_rate(y,tank-1),"Regulator offsets pressure")
	await _vent()
	await _basin()
	d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("CAVE AIR · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
