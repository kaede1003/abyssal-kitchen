extends "res://tests/gate_ceremony.gd"
## 12-second art comparison, recorded at 24 fps. Real wake, pose, death and
## cleanup. The test supplies plate contacts and forces the terminal event.
## This is NOT an input replay, a combat clear, or a duration sample.
const UI=preload("res://game/ui/ui.gd")
var folder:=""
var frame_count:=0


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames=") and DisplayServer.get_name()!="headless":
			folder=arg.trim_prefix("--frames=")
			DirAccess.make_dir_recursive_absolute(folder)
	Game.new_scenario("endless",43)
	Game.s.gear.rope=3
	Game.s.clues=3
	Game.s.site_x=-10
	Game.go("base")
	check(Game.start_dive(),"Start test stage")
	_mount()
	var marker:=UI.outline(UI.label(self,"演出对照  ·  脚本触发",Rect2(32,117,394,40),21,UI.CREAM),5)
	for n in [14,4,11]:
		await _take(n)
	marker.free()
	d.free()
	await Sound.shutdown()
	print("GATE STAGE · %d checks | %d failed | %d frames"%[checks,failures,frame_count])
	get_tree().quit(1 if failures else 0)


func _take(n:int)->void:
	var f=d.fauna
	f.clear_aftermath()
	f.mobs.clear()
	d.view._effects.clear()
	d.hint_time=0
	Game.s.bag.clear()
	Game.s.boss_dead=false
	Game.s.warden="B%03d"%n
	d.vel=Vector2.ZERO
	_place(d.cave.vault+Vector2i(2,0))
	f.wyrm=f.Wyrm.new() if n==14 else f.Wardens.new(Game.s.warden)
	var m:Dictionary=f.add("boss",d.cave.vault)
	f.guardian=m
	d._aim(d.actor.direction_to(m.p))
	f.tick(DT)
	check(m.wake,"Live reveal triggered")
	d.view._focus=d.view._target()
	d.view.cam=d.view._focus.round()
	var length:=108 if n==14 else 90
	for k in length:
		if n==14 and k in [12,20,28,36,44,52]:
			var prior:int=m.plates.count(0)
			# Select a posed, visible contact at a fixed beat. Do not make
			# up a detached section when the game denies the contact.
			for hit:Vector3 in f.wyrm.hits:
				var point:=Vector2(hit.x,hit.y)
				var section:int=f.wyrm.section(point)
				if section<0 or m.plates[section]<=0:continue
				f._damage(m,int(m.plates[section]),false,true,false,point)
				if m.plates.count(0)>prior:break
			check(m.plates.count(0)==prior+1,"Scripted break %d"%prior)
		if k==length-47:
			if n==14:check(m.plates.count(0)==6,"All six stages visible")
			m.hp=0
			f._defeat(m)
			print(Game.s.warden," scripted _defeat at frame ",frame_count)
		# Alternate 2 and 3 simulation steps, retaining a 60 Hz pose clock.
		_step(2+k%2)
		if not folder.is_empty():
			await RenderingServer.frame_post_draw
			var image:=get_viewport().get_texture().get_image()
			check(image.save_jpg(folder.path_join("%04d.jpg"%frame_count),.98)==OK,"Record stage frame")
		frame_count+=1
	check(f.aftermath.events.is_empty(),"No remains after the cut")
	check(d.invincible==0.0,"Hero hit reaction recovers before the next comparison")
