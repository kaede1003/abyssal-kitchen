extends Node
## Hands-on hazard fixtures. Set COLLAPSE_FILM to an existing frame directory
## to record the real 60 Hz terrain and the pilot at three near-rig sites.
const Dive=preload("res://game/world/expedition.gd")
const DT:=1.0/60
var errors:=0
var checks:=0
var d
var frames:=0
var folder:=""
var film:=false
var mine
var records:={}
var victim:Dictionary

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(label)

func _mount()->void:
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	mine=d.cave

func _place(pos:Vector2i)->void:
	if is_instance_valid(d):d.free()
	Game.new_game("story")
	Game.go("base")
	Game.s.gear.rope=4
	Game.s.protection={"lamp":3,"bit":8,"rod":3,"mask":3,"shell":3}
	Game.start_dive()
	_mount()
	d.fauna.mobs.clear()
	# Horizontal rig close to the specimen, without modifying the silhouette.
	var dock:=pos+Vector2i.LEFT
	if mine.solid(dock.x,dock.y):dock=pos+Vector2i.RIGHT
	if mine.solid(dock.x,dock.y):dock=pos
	if film and pos.y>10:
		# Leave the nearby crab and the shard trajectory in full view.
		for off in [Vector2i(-3,-2),Vector2i(3,-2),Vector2i(-2,-1),Vector2i(2,-1)]:
			if d.rope.clear(d.center_of(pos),d.center_of(pos+off)):
				dock=pos+off
				break
	d.rope.setup(mine,d.center_of(dock),220,[[pos.x*20+10,pos.y*20+10]])
	d._braked=false
	d._update_position()
	d.view._focus=d.view._target()
	d.view.cam=d.view._focus.round()
	check(d.tile_at(d.actor)==pos,"Local rig at sample "+str(pos))

func _reload()->void:
	var at:Vector2=d.actor
	var anchor:Vector2=d.rope.anchor
	Game.s.site_x=floori(anchor.x/20)
	d.sync_save()
	var record:=JSON.stringify(Game.s,"",false,true)
	var s:Dictionary=Game.storage._as_ints(JSON.parse_string(record))
	check(Game.storage._valid(s),"Snapshot valid")
	# The test rig originates inside the gallery, so restore the saved
	# polyline from that test anchor instead of the normal surface landing.
	var bends:Array=s.dive.rope
	d.free()
	Game.s=s
	_mount()
	d.rope.setup(mine,anchor,220,bends)
	d._update_position()
	check(at.distance_to(d.actor)<.1,"Occupied cell retained through JSON")

func _ticks(n:int)->void:
	for j in n:
		d.elapsed+=DT
		d._tick_timers(DT)
		d._step_terrain(DT)
		d._update_position()
		d._breathe(DT)
		d.view.tick(DT)
		d.hud.tick(DT)
		if film and j%5 in [0,2]:
			await RenderingServer.frame_post_draw
			var img:=get_viewport().get_texture().get_image()
			img.save_png(folder.path_join("land%04d.png"%frames))
			frames+=1

func _sand()->void:
	_place(Vector2i(16,24))
	check(mine._grid.count("sand")>60 and mine._grid.count("icicle")>16 and mine._grid.count("spire")>8,"Strata are generated")
	check(mine.tile(16,18)=="sand" and mine.tile(16,19)=="rock","Stable sand behind the natural crust")
	victim=d.fauna.add("crab",Vector2i(15,24))
	await _ticks(15)
	for x in range(14,18):d._excavate(Vector2i(x,19),false)
	await _ticks(24)
	var n:int=mine.physics.falling.size()
	check(n>=12,"Consecutive loose cells fall through a single hole "+str(n))
	if not film:
		_reload()
		check(mine.physics.falling.size()==n,"In-flight sand survives reload")
	await _ticks(45)
	check(d.debris.buried>0 and mine.tile(16,24)=="sand","Stack buries the pilot")
	check(not d.fauna.mobs.is_empty() and d.fauna.mobs.front().has("sand_air"),"Enemy also submerged")
	var at:Vector2=d.actor
	d._step_body(DT,1,false,false)
	check(d.actor==at,"A buried pilot cannot walk out of solids")
	if not film:_reload()
	var air:float=d.oxygen
	await _ticks(80)
	check(air-d.oxygen>23,"Burial accelerates oxygen use")
	if not film:
		await _ticks(275)
		check(not d.fauna.mobs.any(func(m):return m.kind=="crab" and m.elite==0),"An unrescued enemy suffocates")
	check(d.find_tile(Vector2.UP)==Vector2i(16,24),"Drill hits burial cell")
	for k in 4:d._drill(.14)
	await _ticks(6)
	check(mine.tile(16,24)!="sand" and d.debris.buried==0,"Pilot can dig free")
	print("Sand air ",d.oxygen,"  placements ",mine.physics.placed.size(),"  buried ",d.debris.buried)

func _find_spike(target_kind: String) -> Vector2i:
	for y in range(25, mine.ceiling - 6):
		for x in range(-mine.half_width + 4, mine.half_width - 4):
			if mine.tile(x, y) == target_kind and mine.tile(x, y + 1) == "air" and mine.tile(x, y + 2) == "air":
				return Vector2i(x, y)
	return Vector2i.ZERO


func _spikes()->void:
	for target_kind in ["icicle", "spire"]:
		var pos := _find_spike(target_kind)
		var victim_y:int=pos.y+2
		_place(Vector2i(pos.x,victim_y))
		var kind:String=mine.tile(pos.x,pos.y)
		check(kind in ["icicle","spire"],"Natural spike "+str(pos))
		await _ticks(18)
		d._excavate(pos,false)
		check(mine._world.splinters.size()==3,"Three falling fragments")
		await _ticks(12)
		if not film:_reload()
		await _ticks(42 if film else 180)
		check(d.hp<d.hp_max,"Sharp tips hurt on contact")
		if not film:check(mine._world.splinters.is_empty(),"Fragments resolve on rock or body")
		print(kind," after impact ",d.hp)

func _crush()->void:
	_place(Vector2i(6,9))
	check(mine.tile(6,6)=="dense","Cistern weight")
	await _ticks(18)
	d.break_support(Vector2i(3,6))
	await _ticks(48)
	check(d.hp<d.hp_max,"Falling rocks hurt")
	check(d.actor.y<=9*20-9 and d.rope.fits(d.actor),"Dense rock lifts pilot without clipping")
	check(not d.debris.clouds.is_empty(),"Impact raises dust and spray")
	print("Cistern actor ",d.actor,"  hp ",d.hp,"  particles ",d.debris.clouds.size())
	await _ticks(62)

func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	folder=OS.get_environment("COLLAPSE_FILM")
	film=not folder.is_empty()
	await _crush()
	await _sand()
	await _spikes()
	d.free()
	await Sound.shutdown()
	print("COLLAPSE · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
