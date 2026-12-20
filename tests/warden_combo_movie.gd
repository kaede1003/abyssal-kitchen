extends "res://tests/gate_showcase_tape.gd"
## Isolated arrival copies. Select an attack order for the second take,
## then run unmodified 60 Hz expedition inputs until the recovery ends.
## --entries=/path/to/entries [--movie=/path/to/Combo.mp4] [--shots=...]
var encoder:Dictionary={}
var stream:FileAccess
var samples:=0


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=true
	Game.storage.folder="user://combo-observer-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--entries="):folder=arg.trim_prefix("--entries=")
		if arg.begins_with("--movie="):movie=arg.trim_prefix("--movie=")
		if arg.begins_with("--shots="):shots=arg.trim_prefix("--shots=")
	if not shots.is_empty():DirAccess.make_dir_recursive_absolute(shots)
	if not movie.is_empty():
		encoder=OS.execute_with_pipe("ffmpeg",PackedStringArray([
			"-hide_banner","-loglevel","error","-nostdin","-f","rawvideo","-pix_fmt","rgba",
			"-video_size","1440x810","-framerate","60","-i","pipe:0","-an","-c:v","libx264",
			"-vf","scale=in_w:in_h:out_color_matrix=bt709,format=yuv420p","-colorspace","bt709",
			"-threads","4","-preset","veryfast","-crf","16","-movflags","+faststart","-y",movie]),true)
		if check(encoder.has("stdio"),"Start FFmpeg"):stream=encoder.stdio
	for take in [[3,0],[3,1],[8,0],[13,0],[3,2]]:
		if failures>0:break
		await _chapter(take[0],take[1])
	if stream:
		stream.close()
		while OS.is_process_running(encoder.pid):await get_tree().process_frame
		check(OS.get_process_exit_code(encoder.pid)==0,"Finalize video")
		encoder.stderr.close()
	Game.replay_sink=null
	if is_instance_valid(d):d.free()
	await Sound.shutdown()
	print("COMBO MOVIE · ",samples," frames, ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))


func _sample(code:String)->void:
	if not stream and (shots.is_empty() or code.is_empty()):return
	d.view.queue_redraw()
	d.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	var pic:=get_viewport().get_texture().get_image()
	if not code.is_empty() and not shots.is_empty():
		check(pic.save_png(shots.path_join(code+".png"))==OK,"Capture "+code)
	if stream:
		if pic.get_format()!=Image.FORMAT_RGBA8:pic.convert(Image.FORMAT_RGBA8)
		if not check(pic.get_size()==Vector2i(1440,810) and stream.store_buffer(pic.get_data()),"Frame encoded"):return
		samples+=1


func _chapter(no:int,take:int)->void:
	expected="B%03d"%no
	if not _load():return
	Game.replay_sink=null
	var m:Dictionary=d.fauna.guardian
	if take==1:m.combo_count=1
	var scene:=expected+"-"+str(take)
	var saved:={}
	var begun:=false
	var done:=0
	var name_key:=""
	var previous:float=d.hp
	var total:=0
	var guarded:=false
	if take==2:key(KEY_Q)
	for i in 510:
		var steer:=0
		var step:=-1 if take==1 or no==13 else 1
		if i>=56 and i<86:steer=step
		if i>=90 and i<120:steer=-step
		if take==1 and m.has("combo") and m.combo.clock>1.6:steer=step
		if done>0:steer=step
		var shot:=Vector2.ZERO
		if (done>0 or global_shot(i,take,m)) and d.strike_cooldown<=DT:
			shot=d.fauna.assist(Vector2.ZERO)
		d.advance(DT,steer,false,false,Vector2.ZERO,shot,not shot.is_zero_approx())
		if failures>0 or d.hp<=0.:break
		guarded=guarded or m.get("brace",false)
		if d.hp<previous:
			print(scene," contact ",snappedf(m.get("combo",{}).get("clock",-9.),.01)," ",previous-d.hp," ",d.actor," ",m.p)
			total+=1
		previous=d.hp
		if not m.has("combo"):
			if not begun and m.cool>.39:continue
			if begun:done+=1
		else:
			begun=true
			name_key=m.combo.style
		if done>30:break
		var cue:=""
		if m.has("combo"):
			var clock:float=m.combo.clock
			for t in [-.18,.12,.26,.33,.46,.62,.76,.97,1.28,1.37,1.97]:
				if clock>=t and not saved.has(t):
					saved[t]=true
					cue=scene+"-"+str(roundi(t*100.))
					break
		await _sample(cue)
	check(begun and done>0 and d.hp>0.,scene+" survives full combo")
	if take==2:check(guarded,scene+" blade parry")
	print("COMBO CLIP ",scene," ",name_key," hits ",total," hp ",d.hp," frames ",samples," guard ",guarded)


func global_shot(tick:int,take:int,m:Dictionary)->bool:
	if take==2:return m.state=="charge" and m.timer<=.32
	return tick==37 or tick==65
