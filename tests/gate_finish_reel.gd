extends "res://tests/depth_events.gd"
## Replay the actual final checkpoint twice. Pass one locates the killing
## blow, pass two renders the same input pilot and verifies the trajectory
## at every 60 Hz tick. Neither the original file nor the world is patched.
## --door=/absolute/B001/last.sav --movie=/absolute/B001.mp4 --hd --stride=2
const Driver=preload("res://tests/hunt_inputs.gd")
const Recorder=preload("res://tests/story_recorder.gd")
const BEFORE:=46
const AFTER:=96 # Longest finale is 3.60 s, retain the final embers.
const LIMIT:=60*120
var film=Recorder.new()
var door:=""
var movie:=""
var expected:=""
var trajectory:Array=[]
var impact:=0


func _load_checkpoint()->bool:
	if is_instance_valid(d):d.free()
	var copy:=ProjectSettings.globalize_path(Game.storage._path(3))
	if not check(DirAccess.copy_absolute(door,copy)==OK,"Copy unmodified checkpoint to isolated folder"):return false
	if not check(Game.read_slot(3) and not Game.storage.recovered,"Load actual final checkpoint"):return false
	if not check(Game.s.phase=="dive" and not Game.s.boss_dead and Game.count("core",true)==0,"Unfinished fight"):return false
	mount()
	var m:Dictionary=d.fauna.guardian
	if not check(d.hp>0. and d.fauna.boss_active and m.has("press_age") and m.hp>0 and m.hp<=400,"Active gate under 401 HP"):return false
	if expected.is_empty():expected=Game.s.warden
	if not check(Game.s.warden==expected and m.get("warden","B014")==expected,"Correct guardian"):return false
	print("REEL DOCK ",expected," ",d.fauna.boss_name()," seed ",Game.s.seed_id," clock ",d.elapsed," boss ",m.hp," pilot ",d.hp," at ",d.actor)
	return true


func _state()->Array:
	var m:Dictionary=d.fauna.guardian
	return [d.actor,d.hp,d.oxygen,m.get("hp",0),m.get("p",Vector2.ZERO),Game.s.boss_dead]


func _cleared()->bool:
	return d.hp>0 and Game.s.boss_dead and not d.fauna.boss_active and d.fauna.guardian.is_empty() and Game.s.world.guardian_hp==0 and Game.count("core",true)==1


func _body()->bool:
	for event in d.fauna.aftermath.events:
		if event.kind=="boss" and not event.shell:return true
	return false


func _locate()->bool:
	if not _load_checkpoint():return false
	trajectory.append(_state())
	while impact<LIMIT and d.hp>0 and d.fauna.boss_active and not Game.s.boss_dead and d.card.is_empty():
		Driver.run(d,DT)
		impact+=1
		trajectory.append(_state())
	if not check(_cleared() and _body(),"Lethal attack, living pilot, one core and real remains"):return false
	print("REEL PROBE ",expected," hit tick ",impact," fight ",snappedf(impact*DT,.001)," clock ",d.elapsed," hp ",d.hp," air ",d.oxygen)
	return check(impact>=roundi(BEFORE*60./Recorder.FPS),"Checkpoint includes the complete lead-in")


func _record()->void:
	if not _load_checkpoint():return
	var tick:=0
	var shot:=false
	var start:float=d.elapsed
	if not check(_state()==trajectory[0],"Identical start"):return
	film.mark(expected+" · "+d.fauna.boss_name())
	for frame in BEFORE+AFTER:
		var target:=impact+roundi((frame-BEFORE)*60./Recorder.FPS)
		while tick<target:
			Driver.run(d,DT)
			tick+=1
			if tick<=impact and _state()!=trajectory[tick]:
				check(false,"Replay diverged at tick "+str(tick))
				return
		if frame==0:
			if not check(d.fauna.boss_active and d.hud._has_boss(),"Visible live encounter"):return
			print("REEL START ",expected," tick ",tick," boss ",d.fauna.guardian.hp," hp ",d.hp)
		if frame==BEFORE:
			if not check(tick==impact and _cleared() and _body(),"Killing blow and death animation"):return
			film.mark(expected+" · 击破")
			print("REEL IMPACT ",expected," tick ",tick," frame ",frame," clock ",d.elapsed," core ",Game.count("core",true))
		var fresh:bool=frame%film.stride==0
		if fresh:
			d.view.queue_redraw()
			d.hud.queue_redraw()
		await film.sample()
		if film.done():return
		if film.recording and not shot and fresh and frame>=16 and frame<BEFORE:
			var p:Vector2=d.fauna.guardian.p-d.view.cam
			if Rect2(28,35,424,195).has_point(p) or frame>=BEFORE-6:
				var image:=get_viewport().get_texture().get_image()
				check(image.save_png(movie.get_basename()+".png")==OK,"Save live encounter still")
				shot=true
				print("REEL STILL ",expected," frame ",frame," boss ",d.fauna.guardian.hp," pilot ",d.hp," pos ",d.actor)
	check(not film.recording or shot,"Captured live fight")
	check(_cleared() and not _body(),"One core, pilot survives entire death sequence")
	check(absf(d.elapsed-start-tick*DT)<.001,"No skipped simulation time")
	check(film.frames==BEFORE+AFTER and film.renders==ceili(float(film.frames)/film.stride),"Real-time frame cadence")
	print("REEL END ",expected," hp ",d.hp," clock ",d.elapsed," core ",Game.count("core",true)," ticks after impact ",tick-impact)


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://gate-reel-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--door="):door=arg.trim_prefix("--door=")
		if arg.begins_with("--movie="):movie=arg.trim_prefix("--movie=")
		if arg.begins_with("--expect="):expected=arg.trim_prefix("--expect=")
	if check(door.is_absolute_path() and FileAccess.file_exists(door),"Existing checkpoint"):
		if check(film.open(self) and film.enabled,"--movie or --estimate required"):
			if _locate():await _record()
			check(await film.close(),film.error)
	if is_instance_valid(d):d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("GATE FINISH REEL · ",expected," · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
