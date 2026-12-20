extends RefCounted
## Optional observer for story_campaign. Runs on the same simulation, never
## edits a save. --estimate walks the same views without sending pixels.
## --movie=/absolute/file.mp4 --tempo=1.0 --preview=10 (preview exits at
## the next safe morning and does not claim a completed campaign).
const UI=preload("res://game/ui/ui.gd")
const FPS:=24
var dimensions:=Vector2i(960,540)
const MAX_SECONDS:=1200
const CAP:=140000000
var enabled:=false
var recording:=false
var preview:=0
var frames:=0
var renders:=0
var tempo:=1.0
var stride:=1
var _repeat:=0
var _last:=PackedByteArray()
var error:=""
var _file:=""
var _owner:Node
var _pipe:FileAccess
var _encoder:Dictionary
var _index:FileAccess
var _due:=0.0
var _start:=0

func open(host:Node)->bool:
	_owner=host
	for arg in OS.get_cmdline_user_args():
		if arg=="--hd":dimensions=Vector2i(1280,720)
		elif arg=="--high-res":dimensions=Vector2i(1440,810)
		elif arg=="--estimate":enabled=true
		elif arg.begins_with("--movie="):_file=arg.trim_prefix("--movie=")
		elif arg.begins_with("--stride="):stride=clampi(int(arg.trim_prefix("--stride=")),1,5)
		elif arg.begins_with("--tempo="):tempo=clampf(float(arg.trim_prefix("--tempo=")),.5,8.)
		elif arg.begins_with("--preview="):preview=clampi(int(arg.trim_prefix("--preview=")),1,MAX_SECONDS)*FPS
	recording=not _file.is_empty()
	enabled=enabled or recording
	if not enabled:return preview==0
	_start=Time.get_ticks_msec()
	Game.settings.motion=true
	Game.settings.hints=true
	if not recording:return true
	if DisplayServer.get_name()=="headless" or not _file.is_absolute_path() or _file.get_extension().to_lower()!="mp4":
		error="Movie needs a display and an absolute .mp4 path"
		return false
	if DirAccess.make_dir_recursive_absolute(_file.get_base_dir())!=OK:
		error="Cannot create movie directory"
		return false
	_index=FileAccess.open(_file+".tsv",FileAccess.WRITE)
	if not _index:
		error="Cannot write movie index"
		return false
	_index.store_line("frame\tseconds\tplanet\tday\tdistrict\tscene")
	_encoder=OS.execute_with_pipe("ffmpeg",PackedStringArray([
		"-nostdin","-hide_banner","-loglevel","error","-threads","1","-filter_threads","1",
		"-f","rawvideo","-pix_fmt","rgba","-video_size","%dx%d"%[dimensions.x,dimensions.y],"-framerate","24","-i","pipe:0","-an",
		"-vf","scale=in_w:in_h:out_color_matrix=bt709,format=yuv420p","-colorspace","bt709",
		"-c:v","libx264","-threads","1","-preset","veryfast","-crf","19","-maxrate","2500k" if dimensions.x>960 else "860k","-bufsize","4500k" if dimensions.x>960 else "1450k",
		"-movflags","+faststart","-y",_file]),true)
	if not _encoder.has("stdio"):
		error="Cannot launch ffmpeg"
		return false
	_pipe=_encoder.stdio
	return true

func done()->bool:
	return not error.is_empty() or (preview>0 and frames>=preview)

func mark(scene:String)->void:
	if not enabled or done():return
	_due=0
	_repeat=0
	if _index:
		_index.store_line("%d\t%.3f\t%s\t%d\t%d\t%s"%[frames,frames/float(FPS),Game.s.planet,Game.s.day,Game.s.world.get("district",0),scene])
		_index.flush()

func mount(script:Script):
	var view=script.new()
	view.size=UI.RECT.size
	view.theme=UI.make_theme()
	_owner.add_child(view)
	view.set_process(false)
	return view

func total(seconds:float)->int:
	return maxi(1,roundi(seconds*FPS/tempo))

# Accumulate real game time at 60 Hz. Only render when the target 24 Hz
# timeline needs a frame. Hold still panels on the encoder side of Godot.
func due(dt:float,speed:float=1.)->bool:
	if not enabled or done():return false
	_due+=dt*FPS/(tempo*speed)
	if _due<1.0-0.00001:return false
	_due-=1.
	return true

func hold(seconds:float)->void:
	await sample(total(seconds),true)

func sample(copies:int=1,exact:=false)->void:
	if not enabled or done():return
	if preview>0:copies=mini(copies,preview-frames)
	if frames+copies>MAX_SECONDS*FPS and recording:
		error="Movie exceeds twenty minutes. Raise --tempo after --estimate."
		return
	frames+=copies
	var fresh:=copies>1 or exact or _repeat<1
	if fresh:
		_repeat=0 if exact else stride-1
		renders+=1
	else:_repeat-=1
	if not recording:
		# Let pending UI nodes leave the tree, also during a headless run.
		if fresh and renders%60==0:await _owner.get_tree().process_frame
		return
	if fresh:
		await RenderingServer.frame_post_draw
		var image:=_owner.get_viewport().get_texture().get_image()
		if image.get_size()!=dimensions:image.resize(dimensions.x,dimensions.y,Image.INTERPOLATE_LANCZOS)
		if image.get_format()!=Image.FORMAT_RGBA8:image.convert(Image.FORMAT_RGBA8)
		_last=image.get_data()
	for copy in copies:
		if not _pipe.store_buffer(_last):
			error="Encoder stopped at frame %d"%frames
			return

func close()->bool:
	if not enabled:return true
	if _index:_index.close()
	if _pipe:
		_pipe.close()
		var deadline:=Time.get_ticks_msec()+60000
		while OS.is_process_running(_encoder.pid) and Time.get_ticks_msec()<deadline:
			await _owner.get_tree().process_frame
		if OS.is_process_running(_encoder.pid):
			OS.kill(_encoder.pid)
			error="ffmpeg did not finalize"
		elif OS.get_process_exit_code(_encoder.pid)!=0:
			error="ffmpeg reported an encoding failure"
		_encoder.stderr.close()
		var out:=FileAccess.open(_file,FileAccess.READ)
		if out==null or out.get_length()<1024 or out.get_length()>CAP:error="Movie missing or outside size budget"
		if out:out.close()
	print("CAMPAIGN MOVIE · %.2f seconds · %d frames · %d renders · wall %.1f s · "%[frames/float(FPS),frames,renders,(Time.get_ticks_msec()-_start)*.001],error if not error.is_empty() else (_file if recording else "estimate"))
	return error.is_empty()
