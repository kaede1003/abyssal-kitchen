extends Node
## Motion proof. The gate is breached by normal drilling, then two attempts
## use the very same saved frame. One only fires, one actively follows
## the joints. This script can also run headless without an encoder.
const Dive=preload("res://game/world/expedition.gd")
const Pilot=preload("res://tests/hunt_inputs.gd")
const STEP:=1.0/60
const FPS:=24
var d
var output:=""
var plan:="both"
var recording:=false
var encoder:Dictionary
var movie:FileAccess
var frame_count:=0
var failed:=false
var initial_seed:=43
var stem:=""


func _mount() -> void:
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)


func _ready() -> void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):output=arg.trim_prefix("--out=")
		if arg.begins_with("--plan="):plan=arg.trim_prefix("--plan=")
		if arg.begins_with("--seed="):initial_seed=int(arg.trim_prefix("--seed="))
	recording=not output.is_empty() and DisplayServer.get_name()!="headless"
	if recording:DirAccess.make_dir_recursive_absolute(output)
	Game.new_scenario("story",initial_seed)
	Game.s.gear.rope=3
	Game.s.clues=3
	Game.s.site_x=-10 if Dive.Caverns.vault_column(initial_seed)<0 else 10
	Game.go("base")
	Game.start_dive()
	_mount()
	for step in 1320:
		if d.fauna.boss_active:break
		d.advance(STEP,0,true,false,Vector2.DOWN)
	if not d.fauna.boss_active:
		push_error("Could not reach guardian from the shaft")
		failed=true
	else:
		d.swap_weapon()
		d.sync_save()
		var snapshot:Dictionary=Game.s.duplicate(true)
		for scenario in ["hold","hunt"]:
			if plan not in [scenario,"both"]:continue
			d.free()
			Game.s=snapshot.duplicate(true)
			_mount()
			await _encounter(scenario)
	d.free()
	await Sound.shutdown()
	get_tree().quit(1 if failed else 0)


func _open_stream() -> void:
	var dest:=output.path_join(stem+".mp4")
	encoder=OS.execute_with_pipe("ffmpeg",PackedStringArray(["-hide_banner","-v","error",
		"-threads","1","-filter_threads","1","-f","rawvideo","-pix_fmt","rgba",
		"-video_size","960x540","-framerate",str(FPS),"-i","pipe:0","-an",
		"-vf","scale=in_w:in_h:out_color_matrix=bt709,format=yuv420p","-colorspace","bt709",
		"-threads","1","-c:v","libx264","-crf","23","-preset","veryfast","-movflags","+faststart","-y",dest]),true)
	if not encoder.has("stdio"):
		failed=true
		push_error("ffmpeg not available")
		return
	movie=encoder.stdio


func _sample() -> void:
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	if image.get_size()!=Vector2i(960,540): image.resize(960,540,Image.INTERPOLATE_LANCZOS)
	if image.get_format()!=Image.FORMAT_RGBA8:image.convert(Image.FORMAT_RGBA8)
	movie.store_buffer(image.get_data())
	frame_count+=1


func _encounter(scenario:String) -> void:
	var still:=scenario=="hold"
	stem="wyrm-"+scenario
	frame_count=0
	if recording:
		_open_stream()
		if failed:return
	for tick in 68:d.advance(STEP)
	var start:Vector2=d.actor
	var travelled:=0.0
	var broken:=0
	var pulses:=0
	var was_locked:=false
	var previous:=d.actor as Vector2
	var ending:=-1
	for tick in 2550:
		if ending>=0:
			if tick-ending>(26 if still else 111): break
			if not still:d.advance(STEP)
		else:
			if still:
				d.advance(STEP,0,false,false,Vector2.ZERO,d.fauna.assist(Vector2.RIGHT),true)
			else:
				Pilot.run(d,STEP,false)
			var guard:Dictionary=d.fauna.guardian
			travelled+=previous.distance_to(d.actor)
			previous=d.actor
			if not guard.is_empty():
				var count:int=guard.plates.count(0)
				if count>broken:
					broken=count
					print(stem," #",frame_count," t ",tick," shed ",count," hp ",guard.hp)
				var locked:bool=guard.state=="resonance"
				if locked and not was_locked:
					pulses+=1
					print(stem," #",frame_count," t ",tick," resonance ",pulses)
				was_locked=locked
			if d.hp<=0 or Game.s.boss_dead:
				ending=tick
				print(stem," #",frame_count," t ",tick," end ",Game.s.boss_dead," HP ",d.hp)
		if recording and floori(tick*FPS/60.0)>=frame_count:
			await _sample()
	if recording:
		movie.close()
		var limit:=Time.get_ticks_msec()+8000
		while OS.is_process_running(encoder.pid) and Time.get_ticks_msec()<limit:
			await get_tree().process_frame
		if OS.get_process_exit_code(encoder.pid)!=0:failed=true
		encoder.stderr.close()
		encoder={}
	# Water currents, gravity and knockback can move a pilot even with no
	# steering. Verify the stationary policy fails to break resonance.
	var ok:bool=(d.hp<=0 and not Game.s.boss_dead and broken==6 and pulses>=2 and d.fauna.guardian.ward==1) if still else (d.hp>0 and Game.s.boss_dead and broken==6 and pulses>0 and travelled>30 and Game.count("core",true)==1)
	print("SHOWCASE ",scenario," frames ",frame_count," path ",snappedf(travelled,0.01)," from ",start," break ",broken," won ",Game.s.boss_dead," hp ",d.hp," result ",ok)
	if not ok:failed=true
