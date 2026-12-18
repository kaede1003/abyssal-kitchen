extends Node
## Controlled field samples on the full terrain. The loot probes reposition
## the rig locally. The separate long descent uses only down + drill inputs.
const Dive=preload("res://game/world/expedition.gd")
const Camp=preload("res://game/screen/camp.gd")
var d
var errors:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		push_error(label)
		errors+=1

func mount()->void:
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	check(d.cave.width==257 and d.cave.depth==160 and d.seen.size()==257*161,"Full terrain")
	check(d.sight.visible.size()==d.seen.size(),"Whole chart fits")
	check(d.cave.gate.y==Game.gate_depth(),"Ship computer and gate agree")

func shot(tag:String)->void:
	if not "--shots" in OS.get_cmdline_user_args():return
	d.view._focus=d.view._target()
	d.view.tick(1.0/60)
	d.hud.tick(1.0/60)
	for i in 2:await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS").path_join(tag+".png"))

var frames:=0
func record()->void:
	if not "--film" in OS.get_cmdline_user_args():return
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	image.save_png(OS.get_environment("SHOTS").path_join("shaft%04d.png"%frames))
	frames+=1

func _ready()->void:
	Game.storage.folder="user://deep-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Game.test_mode=true
	Game.new_game("story")
	Game.go("base")
	var camp:=Camp.new()
	add_child(camp)
	var stops:=camp.stops()
	check(stops.size()==15,"All winches")
	for leg in [[-1,7,-120],[1,14,120],[-1,7,0]]:
		for k in leg[1]:camp._drive(leg[0])
		check(Game.s.site_x==leg[2],"Dock range")
	camp.free()
	Game.s.gear.rope=4
	Game.s.gear.drill=4
	Game.s.gear.armor=4
	# Reaching bit 7 through the normal workshop already requires a
	# filter to harvest the amber used for bit 5. Wear it in the shaft.
	Game.s.protection={"bit":7,"lamp":3,"rod":3,"shell":3,"mask":1}
	Game.s.site_x=-20
	Game.start_dive()
	mount()
	if d.cave.depth<100:
		get_tree().quit(1)
		return
	# The same grid stays alive throughout the descent. Remove encounters
	# to isolate shaft physics from combat and leave the sealed gate intact.
	var field=d.cave
	d.fauna.mobs.clear()
	var last:=0
	for k in 3600:
		d.advance(1.0/60,0,true,false,Vector2.DOWN)
		if k%8==0:await record()
		if d.depth>=last+30:
			last=d.depth
			print("Winch ",d.depth,"m after ",k," ticks, hp ",d.hp)
			await shot("depth"+str(last))
		if d.depth>=d.cave.ceiling or d.hp<=0:break
	print("Stopped at ",d.actor," depth ",d.depth," exposure ",d.exposure," health ",d.hp)
	check(d.depth==d.cave.ceiling and field==d.cave,"Drill directly to the sealed gate")
	d.toggle_card("map")
	await shot("map")
	if "--film" in OS.get_cmdline_user_args():
		for i in 24:await record()
	d.toggle_card("map")
	var old:PackedByteArray=d.seen.duplicate()
	d.sync_save()
	check(Game.storage.write(1,Game.s,true) and Game.read_slot(1),"Deep save")
	d.free()
	mount()
	check(old==d.seen,"Explored cells survive load")
	for i in 3:
		var p:Vector2i=d.harvest.beds[i]
		var id:String=d.harvest.IDS[i]
		Game.s.bag={}
		check(not d.cave.solid(p.x,p.y),"Exposed bed "+id)
		d.rope.setup(d.cave,d.center_of(p),220,[])
		d._update_position()
		await shot(id)
		if i==1:
			Game.s.protection.erase("mask")
			check(d.harvest.use(d,p) and Game.count(id,true)==0 and d.harvest.available(i),"No mask, no amber")
			Game.s.protection.mask=1
		Game.s.bag={"stone":16}
		check(d.harvest.use(d,p) and Game.count(id,true)==0 and d.harvest.available(i),"Full pack")
		Game.s.bag={}
		check(d.harvest.use(d,p) and Game.count(id,true)>0 and not d.harvest.available(i),"Physical pickup "+id)
		check(not d.harvest.use(d,p),"No duplicate pickup")
	d._finish(false)
	d.free()
	check(Game.count("cinder")==3,"Return rare food")
	Game.start_dinner()
	Game.finish_dinner({"served":1})
	Game.start_dive()
	mount()
	for i in 3:check(d.harvest.available(i),"New day regrowth")
	d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("DEEP RUN · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
