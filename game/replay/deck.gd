extends Control
## The only bridge between the live game, the tape reader and the transport.
## Playback uses a detached copy of the campaign. No event can choose a script
## or a resource, and the live screen is restored with its original references.
const Tape=preload("res://game/replay/tape.gd")
const Capture=preload("res://game/replay/capture.gd")
const Library=preload("res://game/replay/library.gd")
const Actions=preload("res://game/replay/actions.gd")
const SPEEDS:=[.25,.5,1.,2.,4.,8.]
const DT:=1./60.
var main
var panel:Control
var reader:=Tape.new()
var recorder:Capture
var recording:=false
var armed:=false
var playing:=false
var paused:=false
var finished:=false
var opened:=false
var speed:=1.
var info:Dictionary={}
var index:=-1
var position_ticks:=0
var record_ticks:=0
var error:=""
var pointer:=Vector2.INF
var buttons:=0
var _point_age:=0.
var injecting:=false
var frame:=0
var _bank:=0.
var _part:Dictionary={}
var _head:=0
var _held:=""
var _control:Array=[]
var _backup:Dictionary={}
var _was_processing:=false
var _quit_at_end:=false
var _verify:=false
var _jump_pending:=-1
var _seek_target:=-1
var _seek_was_paused:=false


func mark_encounter(kind:String,label:String,dedupe_key:String="")->bool:
	if not recording or not recorder:return false
	return recorder.mark(kind,label,dedupe_key)


func setup(owner_game)->void:
	main=owner_game
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	process_mode=Node.PROCESS_MODE_ALWAYS
	process_physics_priority=20
	z_index=150
	size=Vector2(1440,810)
	panel=Library.new()
	add_child(panel)
	panel.setup(self)
	call_deferred("_arguments")


func _arguments()->void:
	var path:=""
	var part:=1
	var rate:=1.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--replay="):path=arg.trim_prefix("--replay=")
		if arg.begins_with("--chapter="):part=int(arg.trim_prefix("--chapter="))
		if arg.begins_with("--speed="):rate=float(arg.trim_prefix("--speed="))
		if arg=="--quit-after-replay":_quit_at_end=true
		if arg=="--verify-replay" and DisplayServer.get_name()=="headless":_verify=true
	if path.is_empty():return
	if open_replay(path,part-1):
		set_speed(rate)
	else:
		push_error(error)
		if _quit_at_end:get_tree().quit(2)
		else:open_library()


func open_library()->void:
	if opened or main.changing:return
	if playing:
		stop_playback()
		return
	if is_instance_valid(main.credits_view):main.close_credits()
	if is_instance_valid(main.menu):main.close_menu()
	if Game.play_clock:Game.play_clock.suspend()
	main.pad.clear()
	main.pad.process_mode=Node.PROCESS_MODE_DISABLED
	get_tree().paused=true
	opened=true
	panel.library()


func close_library()->void:
	if not opened:return
	panel.hide_library()
	opened=false
	main.pad.process_mode=Node.PROCESS_MODE_INHERIT
	get_tree().paused=false
	panel.refresh()


func start_recording()->bool:
	if playing or recording or armed or main.changing:return false
	error=""
	record_ticks=0
	armed=true
	# Reopen the normal checkpoint when starting in the middle of a scene.
	# Both the player and the tape will then start with identical transient
	# physics state, including the initial visibility mask and rope knots.
	if Game.playing and main.phase!="title":
		if main.phase=="dive" and main.screen.recovering:
			close_library()
			return true
		if main.screen.has_method("sync_save"):main.screen.sync_save()
		main._mount(main.phase)
		if not recording:return false
	close_library()
	return true


func mounting(phase:String)->void:
	if playing:return
	if phase=="title":
		if recording:autosave()
		return
	if armed:
		armed=false
		recording=true
		recorder=Capture.new()
	if not recording:return
	_stamp()
	if not recorder.seal() or not recorder.begin(phase):
		_record_error()
		return
	Game.replay_sink=recorder


func mounted()->void:
	if not recording:return
	_was_processing=main.screen.is_processing()
	# Use the simulation clock for service and flight while recording.
	# Subnodes still render normally.
	if main.phase!="dive":main.screen.set_process(false)


func _stop_recording()->void:
	Game.replay_sink=null
	armed=false
	recording=false
	if is_instance_valid(main.screen) and main.phase!="dive":
		main.screen.set_process(_was_processing)
	panel.refresh()


func _record_error()->void:
	error=recorder.failed
	_stop_recording()
	recorder.writer.close()
	Game.notice(error)


func save_recording(path:String,title:String)->bool:
	if not armed and not recording:return false
	error=""
	if path.is_empty():
		if recorder:recorder.cancel()
		if recording:_stop_recording()
		armed=false
		panel.refresh()
		return true
	if not recording:return false
	if title.strip_edges().is_empty() or title.length()>128:
		error="请输入录像名称"
		return false
	if not path.is_absolute_path() or path.get_extension().to_lower()!="akrep" or FileAccess.file_exists(path):
		error="请选择新的 .akrep 文件名"
		return false
	_stamp()
	var success:=recorder.export_to(path,title.strip_edges())
	if not success:
		error=recorder.failed
		if not recorder.part.is_empty():
			recorder.failed=""
			return false
	_stop_recording()
	return success


func autosave()->void:
	if not recording:return
	var title:="航行记录 "+Time.get_datetime_string_from_system(false,true).replace(":","-")
	var path:="user://replays/"+title+"-"+str(Time.get_ticks_usec())+".akrep"
	if save_recording(path,title):Game.notice("录像已保存到录像舱")


func _physics_process(_dt:float)->void:
	if recording:
		if not recorder.failed.is_empty():
			_record_error()
			return
		if not get_tree().paused and Game.s.phase==main.phase:
			recorder.fixed_step(main.screen)
			record_ticks=recorder.ticks()


func _release(source:Capture)->void:
	if source:source.ui_origin=false


func _input(e:InputEvent)->void:
	if injecting or not main.running:return
	if opened:return
	var key:bool=e is InputEventKey and e.pressed and not e.echo
	if playing:
		if key:
			match e.keycode:
				KEY_F8,KEY_ESCAPE:stop_playback()
				KEY_SPACE:toggle_pause()
				KEY_R:jump(0)
				KEY_LEFT:jump(index-1)
				KEY_RIGHT:jump(index+1)
				KEY_M:
					if is_instance_valid(panel) and is_instance_valid(panel.transport):
						panel.transport.jump_next_marker()
				KEY_EQUAL,KEY_PLUS,KEY_KP_ADD:set_speed(SPEEDS[mini(SPEEDS.find(speed)+1,SPEEDS.size()-1)])
				KEY_MINUS,KEY_KP_SUBTRACT:set_speed(SPEEDS[maxi(SPEEDS.find(speed)-1,0)])
		if e is InputEventMouse and panel.owns_pointer(e.position):return
		get_viewport().set_input_as_handled()
		return
	if key and e.keycode==KEY_F8:
		get_viewport().set_input_as_handled()
		open_library()
		return
	if not recording or get_tree().paused or main.changing:return
	if e is InputEventMouse and panel.owns_pointer(e.position):return
	# Joypad navigation is translated by Controller into viewport events.
	# Held movement and stick aim are captured by the field itself.
	if e is InputEventKey or e is InputEventMouse:
		recorder.ui_origin=true
		call_deferred("_release",recorder)
		Actions.capture(recorder,e)


func _get_part(i:int)->Dictionary:
	var part:=reader.get_part(i)
	if part.is_empty():
		error=reader.error
		return {}
	for e in part.events:
		if not Actions.valid(part.phase,e[1],e[2]):
			error="无法识别第 %d 段的操作 · %s"%[i+1,e[1]]
			return {}
	return part


func open_replay(path:String,first:=0)->bool:
	if playing or armed or recording or main.changing:return false
	error=""
	if not reader.open(path):
		error=reader.error
		return false
	if first<0 or first>=reader.info.parts.size():
		reader.close()
		error="录像中没有这个章节"
		return false
	var part:=_get_part(first)
	if part.is_empty():
		reader.close()
		return false
	close_library()
	if Game.play_clock:Game.play_clock.suspend()
	_backup={"s":Game.s,"playing":Game.playing,"settings":Game.settings,"fleet":Game.fleet,
		"last_save":main.last_save,"screen":main.screen,"phase":main.phase,"clock":Game.play_clock,
		"slot":Game.slot,"last_slot":Game.last_slot,"ok":Game.last_save_ok,"queue":main.queue}
	if is_instance_valid(main.displayed_toast):main.displayed_toast.hide()
	main.queue=[] as Array[String]
	main.pad.clear()
	main.pad.process_mode=Node.PROCESS_MODE_DISABLED
	main.remove_child(main.screen)
	main.screen=null
	Game.replay_playing=true
	Game.play_clock=null
	Game.playing=true
	Game.settings=Game.settings.duplicate()
	Game.fleet=Game.fleet.duplicate()
	playing=true
	info=reader.info
	speed=1.
	_load(part,first)
	return true


func _load(part:Dictionary,i:int)->void:
	index=i
	_part=part
	frame=0
	_head=0
	_held="hold"
	_control=[]
	_bank=0.
	paused=false
	finished=false
	_jump_pending=-1
	_seek_target=-1
	pointer=Vector2.INF
	_point_age=0.
	queue_redraw()
	buttons=0
	position_ticks=0
	for j in i:position_ticks+=int(info.parts[j].ticks)
	var extra:Dictionary=part.get("extra",{})
	for k in ["motion","hints","large_text"]:
		if extra.get(k) is bool:Game.settings[k]=extra[k]
	Game.s=part.state
	Game._prepare_biomes()
	main._mount(part.phase)
	# Disable only the simulation root. UI descendants still animate.
	main.screen.set_process(false)
	main.screen.set_physics_process(false)
	if part.phase=="base":main.screen.view.set_process(false)
	get_tree().paused=false
	panel.refresh()
	if _verify or _quit_at_end:print("PLAY ",i+1," ",part.phase," ",part.title," ",part.ticks," ticks")


func jump(i:int)->void:
	if not playing or i<0 or i>=info.parts.size():return
	var part:=_get_part(i)
	if part.is_empty():
		_fail(error)
		return
	error=""
	_load(part,i)


func jump_to_tick(part_idx:int,target_tick:int)->void:
	if not playing or part_idx<0 or part_idx>=info.parts.size():return
	var keep_paused:=paused
	jump(part_idx)
	if not playing or index!=part_idx:return
	var goal:=clampi(target_tick,0,maxi(0,int(_part.ticks)-1))
	if goal<=0:
		paused=keep_paused
		get_tree().paused=paused
		panel.refresh()
		return
	if goal<=1200:
		while playing and not finished and _jump_pending<0 and frame<goal:
			_step()
		if playing and not finished:
			paused=keep_paused
			get_tree().paused=paused
		panel.refresh()
	else:
		_seek_target=goal
		_seek_was_paused=keep_paused
		paused=false
		get_tree().paused=false
		panel.refresh()


func set_speed(x:float)->void:
	if x in SPEEDS:speed=x
	panel.refresh()


func toggle_pause()->void:
	_seek_target=-1
	if finished:jump(0)
	else:paused=not paused
	get_tree().paused=paused
	panel.refresh()


func stop_playback(reopen:=true)->void:
	if not playing:return
	playing=false
	_point_age=0.
	queue_redraw()
	paused=false
	get_tree().paused=false
	finished=false
	_jump_pending=-1
	_seek_target=-1
	reader.close()
	_part={}
	info={}
	index=-1
	main.remove_child(main.screen)
	main.screen.queue_free()
	main.screen=_backup.screen
	main.phase=_backup.phase
	main.queue=_backup.queue
	main.last_save=_backup.last_save
	Game.s=_backup.s
	Game.slot=_backup.slot
	Game.last_slot=_backup.last_slot
	Game.last_save_ok=_backup.ok
	Game.fleet=_backup.fleet
	Game.settings=_backup.settings
	Game.play_clock=_backup.clock
	Game.playing=_backup.playing
	Game.replay_playing=false
	if Game.playing:Game._prepare_biomes()
	main.add_child(main.screen)
	main.move_child(main.screen,0)
	main.pad.process_mode=Node.PROCESS_MODE_INHERIT
	_backup={}
	Sound.music("space" if main.phase in ["ending","landing"] else main.phase)
	panel.refresh()
	if reopen:open_library()


func send_input(e:InputEvent)->void:
	# Inject only into the game's own viewport. Neither the archive nor its
	# file dialog may receive a pointer or shortcut recorded during play.
	injecting=true
	if e is InputEventMouse:
		_point_age=.64
		queue_redraw()
	var old:=panel.visible
	panel.hide()
	get_viewport().push_input(e,true)
	panel.visible=old
	injecting=false


func _dispatch()->bool:
	var list:Array=_part.events
	while _head<list.size() and list[_head][0]<=frame:
		var item:Array=list[_head]
		_head+=1
		var op:String=item[1]
		if op in ["hold","d","recall"]:
			_held=op
			_control=item[2]
		elif Game.s.phase==main.phase and not Actions.apply(self,op,item[2]):
			_fail("第 %d 段的操作未能重现 · %s · %d"%[index+1,op,frame])
			return false
	return true


# Verify outcomes without replacing any simulated position, damage or reward.
# A version-compatible but divergent chapter must not be passed off as a win.
func _stamp()->void:
	if not recorder or recorder.part.is_empty() or not is_instance_valid(main.screen):return
	if main.phase=="dive" and recorder.part.phase=="dive":
		var d=main.screen
		recorder.part.extra["field_end"]=[d.actor.x,d.actor.y,d.hp,d.oxygen,d.elapsed]


func _matched()->bool:
	var extra:Dictionary=_part.get("extra",{})
	var screen=main.screen
	if _part.phase=="dive":
		if extra.has("field_end"):
			var ref=extra.field_end
			if not ref is Array or ref.size()!=5:return false
			var actual:=[screen.actor.x,screen.actor.y,screen.hp,screen.oxygen,screen.elapsed]
			for n in actual.size():
				if not (ref[n] is int or ref[n] is float) or absf(actual[n]-ref[n])>.025:return false
		if extra.has_all(["haul","elapsed","hp","depth"]):
			if not (extra.hp is int or extra.hp is float) or not (extra.elapsed is int or extra.elapsed is float):return false
			return Game.s.phase=="base" and Game.s.debrief.get("haul")==extra.haul and (
				is_equal_approx(screen.elapsed,extra.elapsed) and is_equal_approx(screen.hp,extra.hp) and screen.deepest==extra.depth)
	elif _part.phase=="dinner" and extra.get("driver","")=="story" and extra.has("report"):
		return screen.shift.d.report==extra.report
	return true


func _step()->void:
	if not _dispatch():return
	if Game.s.phase==main.phase:Game.PlanetSky.advance(Game.s)
	var screen=main.screen
	if Game.s.phase==main.phase:
		if main.phase=="dive":
			match _held:
				"d":Actions.Dive.step(screen,_control)
				"recall":Actions.Dive.recall(screen)
		elif main.phase=="dinner" and _part.get("extra",{}).get("driver","")=="story":
			Actions.Story.tick(screen)
		elif screen.has_method("_process"):screen._process(DT)
		if main.phase=="base" and screen.view.has_method("_process"):screen.view._process(DT)
	frame+=1
	position_ticks+=1
	if frame<_part.ticks or not _dispatch():return
	if not _matched():
		_fail("第 %d 段的回放结果与原记录不一致"%[index+1])
		return
	if index+1<info.parts.size():
		_jump_pending=index+1
		return
	finished=true
	paused=true
	get_tree().paused=true
	if _verify or _quit_at_end:print("REPLAY COMPLETE ",info.title," · ",info.parts.size()," segments · ",position_ticks," ticks")
	if _quit_at_end:main.quit_game(true)


func _fail(reason:String)->void:
	error=reason
	paused=true
	get_tree().paused=true
	finished=true
	_seek_target=-1
	if _quit_at_end:
		push_error(reason)
		get_tree().quit(2)


func _process(dt:float)->void:
	if not playing:return
	if _point_age>0.:
		if not paused:_point_age=maxf(0.,_point_age-dt)
		queue_redraw()
	if _seek_target>=0:
		var budget:=600
		while budget>0 and playing and not finished and _jump_pending<0 and frame<_seek_target:
			_step()
			budget-=1
		if frame>=_seek_target or finished or _jump_pending>=0 or not playing:
			_seek_target=-1
			if playing and not finished:
				paused=_seek_was_paused
				get_tree().paused=paused
		panel.refresh()
		return
	if not paused:
		if _jump_pending>=0:
			jump(_jump_pending)
			return
		_bank+=minf(.25,dt)*60.*speed
		var n:=600 if _verify else mini(floori(_bank),60)
		if not _verify:_bank-=n
		for i in n:
			if not playing or paused or _jump_pending>=0:break
			_step()
		# A refresh can span zero, one or several transport ticks. Only the
		# diner canvas needs the remainder; commands stay on the 60 Hz grid.
		if not _verify and playing and main.phase=="dinner":
			main.screen.room.present_replay(clampf(_bank,0.,1.)*DT)
	panel.refresh()


func _draw()->void:
	if not playing or _point_age<=0. or not pointer.is_finite():return
	var color:=Color("ffd38b" if buttons else "83efd7",minf(1.,_point_age*6.))
	draw_arc(pointer,9 if buttons else 13,0,TAU,24,Color("081020",color.a),5.)
	draw_arc(pointer,9 if buttons else 13,0,TAU,24,color,2.)
	draw_circle(pointer,2.25,color)


func _exit_tree()->void:
	if recorder:recorder.writer.close()
	reader.close()
	if is_instance_valid(_backup.get("screen")):_backup.screen.free()
	if Game.replay_sink==recorder:Game.replay_sink=null
