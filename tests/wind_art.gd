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
	check(checks>=16,"All phases of the wind test ran")
	print("Wind art: ",checks," checks, ",failures," failures")
	get_tree().quit(int(failures>0))


func _inlet(d)->void:
	var dir:=0
	for tick in 680:
		dir=d.current.flow(d)
		if dir!=0:break
		d.advance(1./60.,0,true,false,Vector2.DOWN)
	check(dir!=0,"Reach a wind passage")
	if dir==0:return
	var cue:=Art.prompt(d)
	check(not cue.is_empty() and cue.side==dir,"Cue matches control")
	if cue.is_empty():return
	var cell:Vector2i=cue.cell
	var p:=Dive.center_of(cell)
	var key:="A" if dir<0 else "D"
	check(key in Art.tip(d,p),"Local wind key on hover")
	await _capture("01-entry")
	Game.settings.hints=false
	check(Art.tip(d,p).is_empty(),"Respect hint preferences")
	Game.settings.hints=true
	var k:int=cell.y*d.cave.width+cell.x+d.cave.half_width
	d.sight.visible[k]=0
	check(Art.tip(d,p).is_empty(),"No hover for remembered passages")
	d.sight.visible[k]=1
	var before:String=d.cave.tile(cell.x,cell.y)
	d.cave._put(cell.x,cell.y,"rock")
	check(Art.tip(d,p).is_empty(),"No hover through rock")
	d.cave._put(cell.x,cell.y,"lava")
	check(Art.tip(d,p).is_empty(),"No ride into lava")
	d.cave._put(cell.x,cell.y,"water")
	check("水下暗流" in Art.tip(d,p),"Water current cue")
	d.cave._put(cell.x,cell.y,"swamp")
	check("注意防毒" in Art.tip(d,p),"Toxic current warning")
	d.cave._put(cell.x,cell.y,before)
	L10n._activate("en")
	check("Hold "+key in Art.tip(d,p) and "drill" in Art.tip(d,p),"Localized control and mining tip")
	L10n._activate("zh_CN")
	for tick in 40:d.advance(1./60.,dir)
	check(d.current.riding(),"Board the displayed wind")
	check(Art.prompt(d).is_empty(),"No controls while riding")
	await _capture("02-ride")
	d.advance(1./60.,0)
	check(not d.current.riding(),"Release to exit")
	var resume:=Art.prompt(d)
	check(not resume.is_empty() and resume.side==d.current.flow(d),"Re-entry shows correct key")
	await _capture("03-stop")
	if not resume.is_empty():
		d.advance(1./60.,resume.side)
		check(d.current.riding(),"Re-board after release")
