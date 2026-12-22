extends Node
## godot --resolution 1440x810 res://tests/dive_lesson.tscn -- out=/tmp/first-dive
const Dive=preload("res://game/world/expedition.gd")
const Lesson=preload("res://game/world/dive_lesson.gd")
const Step=Lesson.Step
const DT:=1./60.
var d
var shots:=""
var checks:=0
var failures:=0


func check(ok:bool,text:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(text)


func _click(point:Vector2)->void:
	var p:Vector2=(get_viewport().get_screen_transform()*point).round()
	var motion:=InputEventMouseMotion.new()
	motion.position=p
	motion.global_position=p
	get_viewport().push_input(motion,false)
	for held in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
		event.position=p
		event.global_position=p
		event.pressed=held
		get_viewport().push_input(event,false)


func _press(key:Key)->void:
	var event:=InputEventKey.new()
	event.keycode=key
	event.pressed=true
	get_viewport().push_input(event,true)


func _capture(id:String)->void:
	if shots.is_empty() or DisplayServer.get_name()=="headless":return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(get_viewport().get_texture().get_image().save_png(shots.path_join(id+".png"))==OK,"Capture "+id)


func _ready()->void:
	Game.test_mode=true
	Game.settings.motion=false
	Game.settings.hints=true
	Game.settings.autopause=false
	Game.settings.large_text=false
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):shots=arg.trim_prefix("out=")
	if not shots.is_empty():DirAccess.make_dir_recursive_absolute(shots)
	L10n._activate("zh_CN")
	Game.new_game("story",42)
	Game.go("base")
	Game.start_dive()
	d=Dive.new()
	d.size=Vector2(1440,810)
	add_child(d)
	d.set_physics_process(false)
	await get_tree().process_frame
	var lesson:RefCounted=d.hud._lesson
	var controls:Dictionary=d.hud._regions
	var area:Rect2=controls["return"].get_rect()
	var tab:=preload("res://game/replay/transport.gd").DIVE_TAB
	check(not area.intersects(tab) and not d.hud.BOSS.intersects(tab),"Folded replay tab clears return and guardian")
	check(area==Lesson.HOME and not area.intersects(controls.map.get_rect()),"The map has its own hit area")
	check(not area.intersects(d.hud.BOSS),"Space for the encounter bar")
	check(lesson.visible and lesson.step==Step.MOVE,"First dive movement cue")
	await _capture("01-move")
	for pos in [Vector2(120,758),area.get_center(),area.end-Vector2(33,30)]:
		_click(pos)
		check(d.card=="return" and not d._left_held and not d.recovering,"Every part opens return confirmation")
		d.handle_back()
	_press(KEY_R)
	check(d.card=="return","Keyboard opens the same preview")
	d.handle_back()
	var visited:=[]
	for frame in 780:
		var dig:bool=d.depth<12
		d.advance(DT,0,dig,false,Vector2.DOWN if dig else Vector2.ZERO)
		var step:int=lesson.step
		if step in [Step.MINE,Step.CARGO,Step.RETURN] and step not in visited:
			visited.append(step)
			check(lesson.visible,"Live cue "+str(step))
			await _capture(["","02-mine","03-haul","04-return"][step])
		if step==Step.RETURN:break
	check(visited==[Step.MINE,Step.CARGO,Step.RETURN],"Live descent through all cues "+str(visited))
	check(not Game.s.bag.is_empty(),"Unmodified pickup "+str(Game.s.bag))
	Game.settings.hints=false
	d.hud.tick(.2)
	check(not lesson.visible and controls["return"].tooltip_text.is_empty(),"Hints off")
	Game.settings.hints=true
	d.fauna.boss_active=true
	d.hud.tick(.2)
	check(d.hud._in_battle and not lesson.visible,"Boss takes priority over lesson")
	await _capture("05-battle-layout")
	d.fauna.boss_active=false
	d.hud.tick(.2)
	check(lesson.visible,"Cues recover after an interruption")
	Game.settings.large_text=true
	var table:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://game/i18n/dive_lesson.json"))
	for locale in L10n.CODES:
		L10n._activate(locale)
		for source:String in table:
			check(L10n.t(source)==(source if locale=="zh_CN" else table[source][L10n.CODES.find(locale)-1]),"Translation "+locale+" "+source)
		d.hud.tick(0.)
		if locale=="ru":await _capture("06-large")
	L10n._activate("zh_CN")
	Game.settings.large_text=false
	d.hud.tick(6.1)
	check(not lesson.visible and lesson.step==Step.DONE,"Return cue expires")
	var low:=Lesson.new()
	var length:float=d.rope.length
	d.rope.length=d.rope.reach+d.rope.reserve-1.
	low.tick(d,DT,false)
	check(low.short_line and low.step==Step.RETURN,"Short rope skips to return")
	d.rope.length=length
	_press(KEY_R)
	await _capture("07-confirm")
	_press(KEY_ENTER)
	check(d.recovering,"Confirmation still required")
	for i in 80:
		d._physics_process(DT)
		if d.finished:break
	check(Game.s.phase=="base" and Game.s.stats.get("dives",0)==1,"Live return")
	d.free()
	Game.s.evening=false
	Game.start_dive()
	var second:=Lesson.new()
	second.tick(null,DT,false)
	check(not second.visible and second.step==Step.DONE,"Not repeated on the next dive")
	await Sound.shutdown()
	print("RETURN ",get_window().size," · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
