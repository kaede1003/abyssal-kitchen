extends "res://tests/planet_sites_test.gd"
const District=preload("res://game/field/district_sites.gd")
const Keys=preload("res://tests/district_site_inputs.gd")
var opened:Array=[]
var taken:Array=[]
var kinds:Dictionary={}

func _start(area:int)->void:
	Game.new_game("story",42)
	Game.s.repaired=3
	Game.s.protection={"bit":8,"lamp":3,"rod":3,"shell":3,"mask":1}
	for key in Game.s.gear:Game.s.gear[key]=4
	Game.go("base")
	check(Game.move_district(area),"Reach area "+str(area))
	Game.s.site_x=20
	check(Game.start_dive(),"Start a district expedition")
	_mount()
	d.fauna.mobs.clear()
	opened.clear()
	taken.clear()
	d.cave.sites.solved.connect(func(id):opened.append(id))
	d.cave.sites.looted.connect(func(id):taken.append(id))

func _check_area(area:int)->void:
	_start(area)
	var summary:=District.report(Game.s.world)
	check(summary.next=="R002" and summary.cleared==0 and summary.ids.size()==4,"Visible trail")
	check(d.cave.sites.rooms.size()==32,"Retain all 32 sites")
	var depth:=0
	var names:PackedStringArray=[]
	for id in summary.ids:
		hall={}
		for room in d.cave.sites.rooms:
			if room.id==id:hall=room
		check(hall.mode=="district","Position of "+id)
		check(hall.origin.y>depth,"Ascending depth")
		depth=hall.origin.y
		var style:int=hall.station.type
		var name:String=District.NAMES[style]
		names.append(name)
		kinds[style]=true
		if id=="R002":
			check(hall.origin.x==23 and style==Game.s.world.theme,"East winch and theme")
		check(d.cave.sites.tip(hall.switches[0]).contains(name),"Hover hint")
		check(not d.cave.sites.use(d,hall.switches[0]),"Cannot operate at a distance")
		# Temporary local winches remove unrelated digging between chambers.
		# From each entrance, proceed on foot through the puzzle and chest.
		# The apron of the first shaft enters one tile above the pot.
		var start:=cell(-1,5) if id=="R002" else cell(1)
		var hook:Vector2=d.center_of(start)
		check(d.rope.fits(hook),"Clear winch at "+str(start))
		d.rope.setup(d.cave,hook,Game.attr("rope"),[])
		d.vel=Vector2.ZERO
		d.grounded=true
		d._braked=false
		d._update_position()
		d.view._focus=d.view._target()
		d.view.cam=d.view._focus.round()
		for tick in 820:
			if Keys.step(d,hall,tick):break
			if tick==54 and not shots.is_empty() and id=="R002":
				d.view.cam.y=roundf(hall.origin.y*20.0-49.0)
				await RenderingServer.frame_post_draw
				var img:=get_viewport().get_texture().get_image()
				check(img.save_png(shots.path_join("field-%02d.png"%area))==OK,"Save frame")
		var tag:="%d %s %s"%[area,id,name]
		var good:bool=hall.state.open and opened.count(id)==1
		check(good,"Door "+tag)
		check(District.report(Game.s.world).cleared==names.size(),"Seal "+tag)
		check(hall.state.looted and taken.count(id)==1,"Chest "+tag)
		if not good or not hall.state.looted:
			print("STUCK ",tag," at ",d.tile_at(d.actor)," origin ",hall.origin," state ",hall.state," goal ",hall.get("goal")," cards ",d.card," hp ",d.hp, " wet ",d.wet()," near ",d.cave.tile(hall.chest.x-hall.dir,hall.chest.y)," chest ", d.cave.tile(hall.chest.x,hall.chest.y)," pos ",d.actor)
		check(not d.cave.sites.use(d,hall.chest),"No duplicate "+tag)
		# A fresh empty backpack for the next isolated chamber.
		Game.s.bag={}
	check(District.report(Game.s.world).complete,"Four seals area "+str(area))
	print("Area ",area," "," · ".join(names)," · ",opened," ",taken)
	if area==1:
		d.sync_save()
		var trail:Dictionary=Game.s.world.sites.trail.duplicate(true)
		check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Save a field with the four seals")
		check(Game.s.world.sites.trail==trail and District.report(Game.s.world).complete,"Round trip through disk")
		Game.finish_dive(false,d.depth)
		Game.s.evening=false
		check(Game.move_district(0) and Game.move_district(area),"Leave and revisit")
		check(Game.s.world.sites.trail==trail and District.report(Game.s.world).complete,"Archived seals preserved")
	d.free()

func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://field-rooms-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	var start:=1
	var limit:=24
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--start="):start=arg.trim_prefix("--start=").to_int()
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
		if arg.begins_with("--limit="):limit=arg.trim_prefix("--limit=").to_int()+1
	for area in range(start,limit):await _check_area(area)
	if start==1 and limit==24:check(kinds.size()==16,"All sixteen themes exercised")
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("DISTRICT SITES · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
