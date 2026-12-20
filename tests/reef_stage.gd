extends "res://tests/reef_king.gd"
## Art fixture. Start at a real dock. For each ending enter the split phase
## without replaying the siege, then actually drill the latch or fire at
## the core. The full battle lives in reef_king.tscn.
const Stage=preload("res://game/world/reef_king_stage.gd")
const Film=preload("res://tests/story_recorder.gd")
var film=Film.new()
var cues:FileAccess
var low:=false


func _play(kind:int,h)->void:
	var title:String=["rise","release","collapse"][kind+1]
	var hp:float=d.hp
	var air:float=d.oxygen
	var xy:Vector2=d.actor
	var when:float=d.elapsed
	var age:float=h.task.age
	var seconds:=Stage.duration(kind)
	var duration:=ceili(seconds*Film.FPS)
	if not check(d.reef.performance()==h,"Playing "+title):return
	print("STAGE ",title," dock ",d.actor," from ",h.king()," low ",low," clock ",when)
	film.mark(title)
	if cues:
		var offset:float=film.frames/float(Film.FPS)
		if kind>=0:
			cues.store_line("%.4f\t%s"%[offset,"bell" if kind==0 else "blast"])
			cues.store_line("%.4f\twin"%offset)
		for beat in Stage.MARKS[kind+1]:
			cues.store_line("%.4f\t%s"%[offset+beat[0],beat[1]])
	for j in duration:
		var capture:=not shots.is_empty() and (j in [2,15,27,40,47,58,68,74,80,90,100,110,123,135])
		if film.recording or capture:
			# When the curtain fills the cockpit, no cave pixel reaches
			# the viewport. Avoid submitting hidden terrain on software GL.
			d.view.visible=Stage._edge(kind,j/float(Film.FPS))<.42
			d.view.queue_redraw()
			d.hud.queue_redraw()
		if film.enabled:await film.sample()
		if capture:
			if not film.recording:await RenderingServer.frame_post_draw
			var file:=shots.path_join("%s_%03d.png"%[title,j])
			check(get_viewport().get_texture().get_image().save_png(file)==OK,"Snapshot "+file)
		d.advance(1./Film.FPS)
	check(not h.cinema(),"Finished "+title)
	check(absf(d.elapsed-when-seconds)<.05,"Performance duration "+title)
	check(d.actor==xy and d.hp==hp and d.oxygen==air and h.task.age==age,"No battle time during "+title)
	check(h.active()==(kind<0) and (kind<0 or h.task.choice==kind),"Outcome "+title)


func _branches(site:Dictionary)->void:
	if not check(film.open(self),"Prepare capture"):return
	for arg in OS.get_cmdline_user_args():
		if arg=="--low":low=true
		if arg.begins_with("--movie="):
			cues=FileAccess.open(arg.trim_prefix("--movie=")+".cues",FileAccess.WRITE)
	Game.settings.motion=not low
	for kind in [-1,0,1]:
		if kind>=0:
			d.free()
			if not check(Game.read_slot(1),"Reload dock"):break
			mount()
		var h=d.reef.parts[3]
		for i in 1200:
			if h.entering():break
			Driver.step(d,site)
		if not check(h.entering(),"Enter the bay"):break
		if kind>=0:
			key(KEY_SPACE)
			if not check(not h.cinema() and h.active(),"Skip the opening"):break
			h.task.wall=0
			h.task.claw=0
			if site.city==1:h.task.bell=2
			h._begin("split",1.)
			site.pick=kind
			for i in 1200:
				if h.finale():break
				Driver.step(d,site)
			if not check(h.finale() and h.task.choice==kind,"Resolve the split"):break
			if OS.get_cmdline_user_args().has("--skip-end"):
				var picked:Dictionary=h.task.duplicate(true)
				key(KEY_ENTER)
				check(not h.cinema() and picked==h.task and h.task.returning,"Skip keeps exactly one outcome")
				continue
		await _play(kind,h)
	if cues:cues.close()
	check(await film.close(),film.error)
