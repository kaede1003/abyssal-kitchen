extends Node
## Mount a real ending when supplied, or use a fresh story to exercise the
## default branch. Tests intentionally advance past the old 22-second exit.
const Credits=preload("res://game/screen/credits.gd")
const UI=preload("res://game/ui/ui.gd")
var shots:=""
var failed:=false


func _ready()->void:
	Game.test_mode=true
	Game.replay_playing=true
	Game.new_game("story",42)
	Game.s.phase="credits"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):shots=arg.trim_prefix("--shots=")
		if arg.begins_with("--ending="):
			var record:Variant=JSON.parse_string(FileAccess.get_file_as_string(arg.trim_prefix("--ending=")))
			Game.s=Game.storage._as_ints(record.state)
			Game._prepare_biomes()
	if not shots.is_empty():DirAccess.make_dir_recursive_absolute(shots)
	var screen:=Credits.new()
	screen.theme=UI.make_theme()
	screen.size=Vector2(1440,810)
	Game.settings.motion=true
	add_child(screen)
	screen.set_process(false)
	var crew:Dictionary={}
	for role in screen.CREW:crew[role[1]]=true
	_check(crew.size()==6,"Crew members should have unique names")
	var first:Image
	_check(screen.meadow.sky.slides.size()==12,"All passages")
	for step in [0.,1.9,5.45,6.68,9.89,10.82,14.4,16.12,18.9,21.32,26.,30.,34.,37.7,42.,46.,48.]:
		screen._process(step-screen.t)
		await get_tree().process_frame
		_check(Game.s.phase=="credits" and is_equal_approx(screen.meadow.seconds,fposmod(step,24.)),"Loop at "+str(step))
		if not shots.is_empty() and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			var image:=get_viewport().get_texture().get_image()
			_check(image.save_png(shots.path_join("pose-%04d.png"%roundi(step*100.)))==OK,"Write still")
			if step==0.:first=image
			if step==48.:_check(first.get_data()==image.get_data(),"The same pose after a second loop")
	Game.settings.motion=false
	screen._process(.5)
	var held:=screen.meadow.seconds
	screen._process(6.)
	_check(held==screen.meadow.seconds,"Motion preference")
	var accept:=InputEventKey.new()
	accept.pressed=true
	accept.keycode=KEY_ENTER
	screen._unhandled_input(accept)
	_check(Game.s.phase=="space" and Game.s.mode=="endless","Enter starts endless navigation")
	print("CREDITS LOOP · ",not failed)
	await Sound.shutdown()
	get_tree().quit(int(failed))


func _check(ok:bool,label:String)->void:
	if not ok:
		failed=true
		push_error(label)
