extends "res://tests/depth_events.gd"
## Cinematic preview of the real gate controller, not an endurance proof.
## The only difficulty change is the enemy health budget in the throwaway
## instance. All movement, attacks, broken plates, damage, drops and finale
## events use normal Expedition input and 60 Hz simulation.
## --door=/path/B001/entry.sav --expect=B001 --movie=/path/B001.mp4 --hd
## --estimate --events=/path/B001.events.tsv runs without the renderer.
const Driver=preload("res://tests/hunt_inputs.gd")
const Recorder=preload("res://tests/story_recorder.gd")
const Finale=preload("res://game/world/gate_remains.gd")
const FPS:=Recorder.FPS
const MAX_TICKS:=60*75
const GIANTS:=["B009","B014","B015","B016"]
var film=Recorder.new()
var door:=""
var movie:=""
var report:=""
var expected:=""
var compact_hp:=0
var segment_hp:=40
var lead:=0.
var shots_done:={}
var track:Array[Dictionary]=[]
var changes:Array[Dictionary]=[]
var impact:=-1
var duration:=0.
var peak:=0.
var initial_clock:=0.
var before:=0
var frames:=0
var tilt:=Vector2.ZERO
var last_center:=Vector2.ZERO
var body_at:=Vector2.ZERO
var brief:=false
var opening:=0
var begin:=0.

func _load()->bool:
	if is_instance_valid(d):d.free()
	var dest:=ProjectSettings.globalize_path(Game.storage._path(2))
	if not check(DirAccess.copy_absolute(door,dest)==OK,"Isolated copy of the entry save"):return false
	if not check(Game.read_slot(2) and not Game.storage.recovered,"Read the genuine entry"):return false
	if not check(Game.s.phase=="dive" and not Game.s.boss_dead and Game.count("core",true)==0,"Unfinished dive, no core"):return false
	mount()
	var m:Dictionary=d.fauna.guardian
	if expected.is_empty():expected=Game.s.warden
	if not check(d.hp>0. and d.fauna.boss_active and m.has("gate_pool") and m.hp==m.total,"Full live boss before preview"):return false
	if not check(Game.s.warden==expected and m.get("warden","B014")==expected,"Matching guardian"):return false
	if expected=="B014" and begin==0.:begin=3.4
	if lead<=0:lead=160./FPS if expected in GIANTS else 138./FPS
	var original:int=m.hp
	if expected=="B014":
		m.plate_hp=segment_hp
		m.plates=m.plates.duplicate()
		m.plates.fill(m.plate_hp)
		m.skull_hp=compact_hp if compact_hp>0 else 46
		m.total=m.plates.size()*m.plate_hp+m.skull_hp
		m.hp=m.total
	else:
		# Start after resonance so the short cut features the charged
		# regional pursuit rather than sixteen copies of the same shield.
		m.hp=compact_hp if compact_hp>0 else 1170
		m.total=m.hp*2
		m.ward=2
	last_center=m.p
	body_at=m.p
	tilt=Vector2.ZERO
	print("PREVIEW ",expected," ",d.fauna.boss_name()," seed ",Game.s.seed_id," true pool ",original,
		" preview HP ",m.hp,"/",m.total," ward ",m.ward," player ",d.hp," at ",d.actor)
	return true


func _remains()->Dictionary:
	for e in d.fauna.aftermath.events:
		if e.kind=="boss" and not e.shell:return e
	return {}


func _state()->Dictionary:
	var m:Dictionary=d.fauna.guardian
	var e:=_remains()
	if not m.is_empty():
		last_center=m.p
		body_at=m.p
	elif not e.is_empty():
		last_center=e.p
		body_at=Finale.center(e,clampf(e.age/e.life,0.,1.))
	return {"pilot":d.actor,"hp":d.hp,"air":d.oxygen,"boss":m.get("hp",0),"at":last_center,"body":body_at,"cue":e.get("phase",0),
		"state":m.get("state",""),"form":m.get("hunt_form",""),"move":m.get("hunt_move",""),
		"hunt":m.get("hunt_phase",""),"ground":m.get("hunt_ground",""),"pattern":m.get("pattern",""),
		"plates":m.get("plates",[]).count(0),"age":e.get("age",-1.),"won":Game.s.boss_dead}


func _mark(tick:int,kind:String,title:String,q:Dictionary,hero:=false)->void:
	var point:Vector2=q.pilot if hero else q.body
	changes.append({"tick":tick,"type":kind,"name":title,"x":point.x,"y":point.y,"hp":q.hp,
		"boss_hp":q.boss,"form":q.form,"ground":q.ground})


func _cleared()->bool:
	return d.hp>0 and Game.s.boss_dead and not d.fauna.boss_active and d.fauna.guardian.is_empty() and Game.s.world.guardian_hp==0 and Game.count("core",true)==1


func _note(tick:int,old:Dictionary,q:Dictionary,fired:bool,parried:bool)->bool:
	if fired:_mark(tick,"shot",str(Game.s.weapon),q,true)
	if parried:_mark(tick,"parry","reflect",q,true)
	if q.hp+.001<old.hp:_mark(tick,"hurt","pilot",q,true)
	if q.boss<old.boss:_mark(tick,"hit",str(old.boss-q.boss),q)
	if q.plates>old.plates:_mark(tick,"plate",str(q.plates),q)
	if q.hunt!="" and (old.hunt!=q.hunt or old.move!=q.move):
		_mark(tick,"hunt",str(q.hunt)+"/"+str(q.move),q)
	if q.state!=old.state and q.state in ["charge","strike","resonance","rebound"]:
		var info:String=str(q.move) if q.move!="" else str(q.pattern)
		_mark(tick,q.state,info,q)
	if q.won and not old.won:
		var e:=_remains()
		if not check(fired and old.boss>0 and q.boss==0 and _cleared() and not e.is_empty(),"Player hit kills the real boss"):return false
		impact=tick
		duration=e.life
		peak=e.get("burst",.48)
		_mark(tick,"kill",expected,q)
		print("SHOWCASE IMPACT ",expected," tick ",impact," hp ",d.hp," air ",d.oxygen,
			" life ",duration," peak ",peak," core ",Game.count("core",true))
	if q.cue>old.cue:
		var code:=int(expected.substr(1))
		for k in range(old.cue,q.cue):
			_mark(tick,"fx",Finale.SCORE[code][k],q)
			if k==2:
				_mark(tick,"burst",expected,q)
				if code==9:_mark(tick,"fx","landing",q)
				if code==16:_mark(tick,"fx","ion_snap",q)
	if old.age>=0. and q.age<0.:_mark(tick,"fade",expected,q)
	return true


func _simulate()->bool:
	if not _load():return false
	initial_clock=d.elapsed
	var last:=_state()
	track.append(last)
	_mark(0,"rise",d.fauna.boss_name(),last)
	for tick in range(1,MAX_TICKS+1):
		if d.hp<=0. or not d.card.is_empty() or d.recovering:break
		var charge:float=d.strike_cooldown
		var shield:float=d.reflector.cooldown
		Driver.run(d,DT)
		var q:=_state()
		track.append(q)
		if not _note(tick,last,q,d.strike_cooldown>charge,d.reflector.cooldown>shield):return false
		last=q
		if impact>0 and tick>=impact+ceili((duration+.60)*60.):break
	return check(impact>0 and _cleared() and _remains().is_empty(),"Player survives to the end of the full death sequence")


func _plan()->bool:
	if not _simulate():return false
	before=mini(floori(impact*DT*FPS),roundi(lead*FPS))
	# If a roaming worm takes too long to catch, preserve its coiled
	# entrance and the entire final pursuit. Simulate all ticks between
	# the two shots, with a documented edit in the cue sheet.
	if begin>0.:
		opening=roundi(begin*FPS)
		if opening+before+FPS>=floori(impact*DT*FPS):
			before=roundi(impact*DT*FPS)
			opening=0
		else:
			before+=opening
			_mark(_tick(opening),"cut","pursuit",track[_tick(opening)])
	if _tick(0)>0:_mark(_tick(0),"rise",d.fauna.boss_name(),track[_tick(0)])
	frames=before+ceili((duration+.50)*FPS)
	_mark(_tick(frames-1),"end",expected,track[_tick(frames-1)])
	print("SHOWCASE PLAN ",expected," in ",_tick(0)," impact ",before," frames ",frames," duration ",frames/float(FPS))
	return true


func _tick(frame:int)->int:
	if frame<opening:return roundi(frame*60./FPS)
	if frame==0 and begin>0:return 0
	return maxi(0,impact+roundi((frame-before)*60./FPS))


func _export()->void:
	var file:FileAccess
	if not report.is_empty():
		file=FileAccess.open(report,FileAccess.WRITE)
		if not check(file!=null,"Write cue sheet"):return
		file.store_line("frame\tseconds\ttick\ttype\tname\tx\ty\thp\tboss_hp\tform\tground")
	changes.sort_custom(func(a,b):return a.tick<b.tick)
	for entry:Dictionary in changes:
		var frame:=before+roundi((entry.tick-impact)*DT*FPS)
		if opening>0 and entry.tick<_tick(opening):
			frame=roundi(entry.tick*DT*FPS)
			if frame>=opening:continue
		if entry.tick<_tick(0) or frame<0 or frame>=frames:continue
		if entry.type in ["rise","cut","charge","strike","hunt","kill","burst","fade","end"]:
			print("SHOWCASE CUE ",expected," ",frame," ",entry.type," ",entry.name," ",entry.form," ",entry.ground)
		if file:
			file.store_line("%d\t%.5f\t%d\t%s\t%s\t%.2f\t%.2f\t%.3f\t%d\t%s\t%s"%[
				frame,frame/float(FPS),entry.tick,entry.type,entry.name,entry.x,entry.y,
				entry.hp,entry.boss_hp,entry.form,entry.ground])
	if file:file.close()


# An observer camera only. Restore view.cam before the next gameplay tick
# so screen-space aim, visibility, and every AI decision stay unmodified.
func _camera(tick:int)->Vector2:
	var q:=track[tick]
	var actor:Vector2=q.pilot
	var boss:Vector2=Vector2(q.at).lerp(q.body,.51)
	var heavy:=expected in GIANTS
	var point:=Vector2.ZERO
	var count:=0
	for offset in range(-12,15,2):
		var sample:=track[clampi(tick+offset,0,track.size()-1)]
		var weight:=.22 if sample.won else .44
		point+=Vector2(sample.at).lerp(sample.pilot,weight)
		count+=1
	point=point/count-Vector2(240.,140.)
	var landing:=smoothstep(-.22,.43,(tick-impact)*DT)
	point=point.lerp(boss-Vector2(240.,121. if expected=="B014" else 146.),landing*.70)
	if not tilt.is_zero_approx():point=tilt.lerp(point,.43)
	var xpad:=96. if heavy else 78.
	var upper:=119. if heavy else 99.
	var shake:Vector2=d.view.cam-Vector2(d.view._focus).round()
	point.x=_balance(point.x,actor.x,boss.x,480.,29.,451.,xpad,480.-xpad)
	point.y=_balance(point.y,actor.y,boss.y,270.,48.,225.,upper,176. if heavy else 182.)
	tilt=point
	return (point+shake*.58).round()


func _balance(p:float,actor:float,boss:float,span:float,low:float,high:float,first:float,last:float)->float:
	var a:=maxf(actor-high,boss-last)
	var b:=minf(actor-low,boss-first)
	if a>b:
		a=maxf(actor-span+17.,boss-span+61.)
		b=minf(actor-23.,boss-68.)
	if a>b:return (a+b)*.5
	return clampf(p,a,b)


func _still(frame:int)->void:
	var tag:=""
	if opening>0 and frame<opening:
		if frame<opening*.36:return
		tag="-chase"
	elif frame>=before+roundi(duration*peak*FPS):tag="-burst"
	elif frame>=before+roundi(duration*.24*FPS):tag="-finale"
	elif frame>=before:return
	elif frame>=before*.4:
		if track[_tick(frame)].state!="strike" and frame<before*.67:return
	else:return
	if shots_done.has(tag):return
	shots_done[tag]=true
	var image:=get_viewport().get_texture().get_image()
	check(image.save_png(movie.get_basename()+tag+".png")==OK,"Save "+tag+" keyframe")


func _record()->void:
	if not _load():return
	if not check(_state()==track[0],"Same starting trajectory"):return
	var tick:=0
	var clipped:=0
	var absent:=0
	var native_out:=0
	var native_dead:=0
	film.mark(expected+" · "+d.fauna.boss_name())
	for frame in frames:
		while tick<_tick(frame):
			Driver.run(d,DT)
			tick+=1
			if _state()!=track[tick]:
				check(false,"Replay divergence at tick "+str(tick))
				return
		if opening>0 and frame==opening:
			tilt=Vector2.ZERO
			film.mark(expected+" · 追击")
		if frame==before:
			if not check(_cleared() and not _remains().is_empty(),"Verified terminal frame"):return
			film.mark(expected+" · 击破")
		if frame==before+roundi(duration*peak*FPS):film.mark(expected+" · 余震")
		var native:Vector2=d.view.cam
		if not Rect2(42,56,396,156).has_point(track[tick].body-native):
			native_out+=1
			if frame>=before:native_dead+=1
		d.view.cam=_camera(tick)
		if not Rect2(45,54,390,165).has_point(track[tick].body-d.view.cam):clipped+=1
		if not Rect2(0,0,480,270).has_point(d.actor-d.view.cam):absent+=1
		d.view.queue_redraw()
		d.hud.queue_redraw()
		await film.sample()
		d.view.cam=native
		if film.done():return
		if film.recording and frame%film.stride==0: _still(frame)
	print("SHOWCASE FRAMING ",expected," native edge ",native_out," native end ",native_dead," guardian clipped ",clipped," pilot outside ",absent)
	check(clipped==0,"Boss remains framed")
	check(absent==0,"Pilot remains framed")
	check(not film.recording or shots_done.has_all(["","-burst","-finale"]),"Combat, body and shock frames")
	check(_cleared() and _remains().is_empty(),"Cleanup and exactly one core")
	check(absf(d.elapsed-initial_clock-tick*DT)<.001,"No gameplay time omitted in replay")
	check(film.frames==frames and film.renders==ceili(float(frames)/film.stride),"Frame cadence")


func _ready()->void:
	Game.test_mode=true
	Game.storage.folder="user://guardian-showcase-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Game.storage.folder)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--door="):door=arg.trim_prefix("--door=")
		if arg.begins_with("--movie="):movie=arg.trim_prefix("--movie=")
		if arg.begins_with("--events="):report=arg.trim_prefix("--events=")
		if arg.begins_with("--expect="):expected=arg.trim_prefix("--expect=")
		if arg.begins_with("--preview-hp="):compact_hp=arg.trim_prefix("--preview-hp=").to_int()
		if arg.begins_with("--segment-hp="):segment_hp=clampi(int(arg.trim_prefix("--segment-hp=")),1,200)
		if arg.begins_with("--lead="):lead=arg.trim_prefix("--lead=").to_float()
		if arg=="--plan-only":brief=true
	if report.is_empty() and not movie.is_empty():report=movie.get_basename()+".events.tsv"
	if check(door.is_absolute_path() and FileAccess.file_exists(door),"Absolute path to entry.sav"):
		if check(film.open(self) and film.enabled and not (brief and film.recording),"--movie or --estimate"):
			if _plan():
				_export()
				if not brief:await _record()
			check(await film.close(),film.error)
	if is_instance_valid(d):d.free()
	for file in DirAccess.get_files_at(Game.storage.folder):DirAccess.remove_absolute(Game.storage.folder.path_join(file))
	DirAccess.remove_absolute(Game.storage.folder)
	await Sound.shutdown()
	print("GATE SHOWCASE · ",expected," · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
