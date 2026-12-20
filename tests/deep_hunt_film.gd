extends "res://tests/deep_hunt_test.gd"
## The six takes share the same rescue gear and temporary test winch
## as deep_hunt_test. Camera offsets only apply when drawing the image.
const Recorder=preload("res://tests/story_recorder.gd")
const UI=preload("res://game/ui/ui.gd")
const NOTES:=["跃过冲锋  ·  趁角撞墙时反击","退潮避开  ·  涨潮贴身","跃击翼晶  ·  躲过光束后反击"]
var film:=Recorder.new()
var marker:Label
var camera:Vector2
var panel_name:=""

func _cue(id:String)->void:
	# mark() resets pacing. Preserve the fractional clock by using the
	# actual simulation frame index below, independently of cue density.
	film.mark(id)


func _take_frame()->void:
	var old:Vector2=d.view.cam
	d.view.cam=(old.lerp(camera,.83)).round()
	d.sight.project(d.view.cam)
	d.view.queue_redraw()
	await film.sample()
	d.view.cam=old
	d.sight.project(old)


func _take(k:int,idle:bool)->void:
	_init_trial()
	var den:Dictionary=d.fauna.dens.dens[k]
	if not _enter_trial(den,false):
		d.free()
		return
	var m:Dictionary=d.fauna.dens.active
	var flag:String="定点连射" if idle else NOTES[k]
	panel_name="site "+den.id+(" idle" if idle else " strike")
	_cue(panel_name)
	marker=UI.outline(UI.label(self,flag,Rect2(34,126,629,51),24,Color("ffc990") if idle else Color("98ffe5")),5)
	camera=Vector2(m.den_x-238,m.floor_y-177)
	elapsed_frames=0
	for j in 180 if idle else 1200:
		if not d.fauna.hunting() or d.hp<=0:break
		var phase:String=m.phase
		var prior:float=d.strike_cooldown
		var lift:float=d.vel.y
		var boss:int=m.hp
		var player:float=d.hp
		_attack(m,idle)
		if d.hp<player:_cue("hurt")
		if d.strike_cooldown>prior:_cue("shoot")
		if boss>m.hp:_cue("hit")
		if lift>=0 and d.vel.y< -90:_cue("jump")
		if phase!=m.phase:_cue(m.phase)
		if floori((j+1)*24./60.)>floori(j*24./60.):
			await _take_frame()
	print(panel_name,"  ",elapsed_frames/60.," s   ",m.hp,"   ",d.hp)
	if idle:
		check(m.hp>0,"Still alive on idle controls")
	else:
		check(m.hp==0 and d.hp>0,"Confirmed victory")
		_cue("victory")
		for j in 50:
			d.advance(STEP)
			if floori((j+1)*24./60.)>floori(j*24./60.):await _take_frame()
	marker.free()
	d.free()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.storage.folder="user://deep-film-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):mode=arg.trim_prefix("--only=")
	if film.open(self):
		check(mode.is_empty() or mode in Trials.IDS,"Valid hunt selection")
		for k in 3:
			if not mode.is_empty() and Trials.IDS[k]!=mode:continue
			if errors:break
			await _take(k,true)
			await _take(k,false)
		check(await film.close(),"Save video "+film.error)
	else:check(false,film.error)
	for path in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(path))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("HUNT FILM · ",checks," checks | ",errors," failed")
	get_tree().quit(int(errors>0))
