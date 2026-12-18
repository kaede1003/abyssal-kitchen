extends Node
## Real mine camera with a frozen clock. Optional screenshots via
## godot res://tests/district_art.tscn -- out=/path shots=live,shrine,ruin0
## godot res://tests/district_art.tscn -- out=/path fields=2,7,14,23
## Only live is the standard view. Cutaways below remove fog and HUD for
## matching distant panelling, ground relief, and sites between builds.
const Horizon=preload("res://game/world/horizon.gd")
const Profile=preload("res://game/world/cavern_sculpt.gd")
const Terrain=preload("res://game/world/cavern_art.gd")
const Dive=preload("res://game/world/expedition.gd")
const Habitat=preload("res://game/world/habitats.gd")
var d
var checks:=0
var errors:=0
var out:=""
var selected:PackedStringArray=[]
var fields:PackedStringArray=[]


func _check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(note)


func _snap(tag:String)->void:
	if out.is_empty() or (not selected.is_empty() and not tag in selected):return
	d.view.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var shot:=get_viewport().get_texture().get_image()
	_check(shot.save_png(out.path_join(tag+".png"))==OK,"Capture "+tag)
	print(tag, " ",shot.get_size()," ",d.view.cam)
	if tag=="shrine":
		d.view.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		_check(shot.get_data()==get_viewport().get_texture().get_image().get_data(),"Repeat frame is stable")


func _prospect(zone:int)->Vector2i:
	var mine=d.cave
	var ideal:=Habitat.anchor(zone,mine.seed_id,0)
	var cell:=ideal
	var best:=-INF
	for y in range(maxi(6,ideal.y-4),mini(mine.depth-6,ideal.y+5)):
		for x in range(ideal.x-19,ideal.x+20):
			if mine.solid(x,y) or Habitat.zone_at(x,y,mine.seed_id,0)!=zone:continue
			var weight:=-ideal.distance_to(Vector2i(x,y))*.8
			for i in range(x-9,x+10,2):
				for j in range(y-5,y+6):
					if mine.tile(i,j)=="air":weight+=1
					elif not mine.solid(i,j):weight+=.52
					elif mine.tile(i,j).begins_with("site_"):weight-=1.2
			if weight>best:
				cell=Vector2i(x,y)
				best=weight
	return cell


func _profile()->void:
	var b:=Terrain.Block.new()
	b.kind="rock"
	b.cell=Vector2i(12,19)
	for mask in 16:
		b.above=bool(mask&1)
		b.below=bool(mask&2)
		b.left=bool(mask&4)
		b.right=bool(mask&8)
		b.variation=mask*4167
		var shape:=PackedVector2Array(Profile.polygon(b))
		var extra:=(int(b.above)+int(b.below))*(int(b.left)+int(b.right))
		_check(shape.size()==4+extra,"Only exposed corners are cut")
		var solid:=true
		for pt in [Vector2(1,10),Vector2(10,1),Vector2(19,10),Vector2(10,19)]:
			solid=solid and Geometry2D.is_point_in_polygon(pt,shape)
		_check(solid,"All collision face centres retain their artwork")
	b.socket=true
	_check(Profile.polygon(b)==Profile.QUAD,"Socket stays complete")
	b.socket=false
	b.cracked=true
	_check(Profile.polygon(b)==Profile.QUAD,"Cracked face stays complete")
	var sky:=Horizon.new()
	sky._seed=42
	var deep:=sky.weights(Vector2(74,1140))
	for index in Game.Districts.TOTAL:
		sky.district=index
		sky.theme=Game.Districts.THEMES[index]
		if index>0:
			var well:=sky.weights(Vector2(10,110))
			_check(well.get(sky.theme,0.0)>=.88,"District visible at well %d"%index)
		_check(sky.weights(Vector2(74,1140))==deep,"Deep region preserved %d"%index)
		for y in range(7,31):
			var mix:=sky.weights(Vector2(100,y*20))
			var strength:=0.0
			for v:float in mix.values():strength+=v
			_check(absf(strength-1)<.00002,"No light seam at field %d depth %d"%[index,y])


func _load_field(index:int)->void:
	Game.new_game("story",42)
	Game.go("base")
	if index>0:
		Game.s.repaired=3
		_check(Game.move_district(index),"Travel to %d"%index)
	_check(Game.start_dive(),"Start expedition")
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	for i in 145:
		d.advance(1./60,0,true,false,Vector2.DOWN)
		if d.grounded and d.depth>=6:break


func _show_interface(on:bool)->void:
	d.hud.visible=on
	# The scanner has no GPU nodes in headless CI.
	for id in ["SurveyFilter","UndergroundFrame"]:
		var layer=d.view.get_node_or_null(id)
		if layer:layer.visible=on


func _cutaway()->void:
	_show_interface(false)
	d.seen.fill(1)
	d.sight.visible.fill(1)


func _study()->void:
	var seen:=PackedByteArray(d.seen)
	var lit:=PackedByteArray(d.sight.visible)
	var original:Vector2=d.view.cam
	var grid:=hash(d.cave._grid)
	var saved:=hash(Game.s.world)
	await _snap("live")
	_cutaway()
	await _snap("shrine")
	for z in [3,4,5,7,8,10,11,15,16]:
		var id:="zone%02d"%z
		if not selected.is_empty() and id not in selected:continue
		var spot:=_prospect(z)
		d.view.cam=Vector2(spot)*20-Vector2(230,125)
		await _snap(id)
	var used:={}
	for room in d.cave.sites.rooms:
		if room.micro or used.has(room.culture):continue
		used[room.culture]=true
		d.view.cam=Vector2(room.area.get_center())*20-Vector2(240,135)
		await _snap("ruin%d"%room.culture)
	d.view.cam=original
	d.seen=seen
	d.sight.visible=lit
	_show_interface(true)
	_check(hash(d.cave._grid)==grid,"Nothing redrawn changes the rock face")
	_check(hash(Game.s.world)==saved,"Rendering cannot modify world progress")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out=") and DisplayServer.get_name()!="headless":out=arg.trim_prefix("out=")
		if arg.begins_with("fields="):fields=arg.trim_prefix("fields=").split(",")
		if arg.begins_with("shots="):selected=arg.trim_prefix("shots=").split(",")
	if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
	_profile()
	if fields.is_empty():
		_load_field(0)
		await _study()
		d.free()
	else:
		for id in fields:
			var index:=int(id)
			_load_field(index)
			_cutaway()
			await _snap("district%02d"%index)
			if d.cave._art:
				var sky=d.cave._art._depth.atmosphere.horizon
				_check(sky.district==index and sky.theme==Game.s.world.theme,"Travel applies correct palette")
			d.free()
	await Sound.shutdown()
	print("DISTRICT ART · %d checks | %d failed"%[checks,errors])
	get_tree().quit(1 if errors else 0)
