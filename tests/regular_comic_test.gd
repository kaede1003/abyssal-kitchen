extends Node
const Comic=preload("res://game/food/regular_comic.gd")
var checks:=0
var errors:=0
var closed:=0
var shots:=""

func check(v:bool,label:String)->void:
	checks+=1
	if not v:
		errors+=1
		push_error(label)

func _new(kind:String)->Control:
	var c:=Comic.new()
	add_child(c)
	c.closed.connect(func():closed+=1)
	c.play(kind)
	c.set_process(false)
	return c

func _ready()->void:
	Game.test_mode=true
	Game.new_game("story",831)
	Sound.set_levels(0,0,0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name()!="headless":
			shots=arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	var motion:bool=Game.settings.motion
	var snapshot:Dictionary=Game.s.duplicate(true)
	for kind in ["moss","mole","slug"]:
		for animated in [true,false]:
			Game.settings.motion=animated
			var c=_new(kind)
			var before:=closed
			for i in 3:
				c._process([1.67,2.37,3.35][i])
				check(c.ink.frames.size()==i+1,"Incoming frames on "+kind)
				for j in 3:check(c.frames[j].visible==(j<=i),"No early reveal")
				if animated and not shots.is_empty():
					await RenderingServer.frame_post_draw
					var img:=get_viewport().get_texture().get_image()
					check(img.save_png(shots.path_join("%s-%d.png"%[kind,i+1]))==OK,"Save frame")
			c._process(1.5)
			c.finish()
			check(closed==before+1 and c.is_queued_for_deletion(),"One close at the end")
			check(Game.s==snapshot,"Read-only playback")
			await get_tree().process_frame
	for key in [KEY_ESCAPE,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER,KEY_NONE]:
		var before:=closed
		var c=_new("moss")
		if key==KEY_NONE:
			c.skip.pressed.emit()
		else:
			var e:=InputEventKey.new()
			e.keycode=key
			e.pressed=true
			c._input(e)
		check(closed==before+1 and c.is_queued_for_deletion(),"Early skip")
		await get_tree().process_frame
	var previous:=closed
	var replay=_new("slug")
	check(replay.process_mode==PROCESS_MODE_ALWAYS,"Playback during a paused dinner")
	var repeat:=InputEventKey.new()
	repeat.keycode=KEY_SPACE
	repeat.pressed=true
	repeat.echo=true
	replay._input(repeat)
	check(closed==previous,"Ignore the held activation key")
	replay._process(5.8)
	replay.play("mole")
	check(replay.kind=="mole" and replay.ink.frames.size()==1 and is_zero_approx(replay.at),"A replay starts at the first frame")
	replay.play("unknown")
	check(closed==previous+1 and replay.is_queued_for_deletion(),"Invalid replay releases the modal")
	await get_tree().process_frame
	Game.settings.motion=motion
	await Sound.shutdown()
	print("REGULAR COMIC · %d checks | %d failed"%[checks,errors])
	get_tree().quit(int(errors>0))
