extends Node
## godot --resolution 1440x810 res://tests/wind_art.tscn -- out=/tmp/wind
const Dive=preload("res://game/world/expedition.gd")
const Art=preload("res://game/world/wind_art.gd")
var checks:=0
var failures:=0
var shots:=""


func check(ok:bool,text:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(text)


func _capture(id:String)->void:
	if shots.is_empty() or DisplayServer.get_name()=="headless":return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(id+".png"))==OK,"Capture "+id)


func _ready()->void:
	Game.test_mode=true
	Game.settings.hints=true
	Game.settings.autopause=false
	Sound.set_levels(0,0,0)
	var voyage:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("voyage="):voyage=arg.trim_prefix("voyage=")
		if arg.begins_with("out="):shots=arg.trim_prefix("out=")
	if not shots.is_empty():DirAccess.make_dir_recursive_absolute(shots)
	L10n._activate("zh_CN")
	if voyage.is_empty():
		Game.new_game("story",107)
		Game.s.site_x=-100
		Game.go("base")
		Game.start_dive()
	else:
		Game.s=Game.storage._as_ints(JSON.parse_string(FileAccess.get_file_as_string(voyage)).state)
		Game.s.world.atlas.gulf=true
		Game.playing=true
		Game._prepare_biomes()
	var d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	await get_tree().process_frame
	check("hollows" in d.cave and not d.cave.hollows.is_empty(),"Story wind hollows are generated")
	if not failures:
		await _inlet(d)
	d.queue_free()
	await Sound.shutdown()
	check(checks>=12,"All phases of the wind test ran")
	print("Wind art: ",checks," checks, ",failures," failures")
	get_tree().quit(int(failures>0))


func _inlet(d)->void:
	var branch:Dictionary=d.cave.hollows[0]
	var cells:Array=branch.cells
	check(cells.size()>=2,"Generated wind hollow has at least two cells")
	var mouth:Vector2i=cells[0]
	var next_cell:Vector2i=cells[1]
	d.cave._put(mouth.x,mouth.y,"air")
	d.cave._put(next_cell.x,next_cell.y,"air")
	for c:Vector2i in [mouth,next_cell]:
		var idx:int=c.y*d.cave.width+c.x+d.cave.half_width
		if idx>=0 and idx<d.sight.visible.size():d.sight.visible[idx]=1
	d.rope.setup(d.cave,Dive.center_of(mouth),Game.attr("rope"),[])
	d.current.setup(d,{})
	var p:=Dive.center_of(next_cell)
	check(d.current.near(d).is_empty(),"Wind current near() is disabled")
	check(d.current.flow(d)==0,"Wind current flow() is disabled")
	check(Art.prompt(d).is_empty(),"No [A]/[D] key prompt rendered on hollow")
	check(Art.tip(d,p).is_empty(),"No wind hover tooltip on air hollow")
	await _capture("01-entry")
	var before:String=d.cave.tile(next_cell.x,next_cell.y)
	for medium in ["water","swamp"]:
		d.cave._put(next_cell.x,next_cell.y,medium)
		check(Art.tip(d,p).is_empty(),"No wind hover tooltip on "+medium)
	d.cave._put(next_cell.x,next_cell.y,before)
	L10n._activate("en")
	check(Art.tip(d,p).is_empty(),"No localized wind tooltip")
	L10n._activate("zh_CN")
	var dir:int=int(branch.side)
	for tick in 20:d.advance(1./60.,dir)
	check(not d.current.riding(),"Steering toward hollow never starts wind glide")
	check(Art.prompt(d).is_empty(),"Still no prompt after steering")
	for tick in 20:d.advance(1./60.,-dir)
	check(not d.current.riding(),"Steering away never starts wind glide")
