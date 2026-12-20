extends Node
## Capture a range of an indexed replay with the actual game renderer.
## godot --write-movie voyage.avi --fixed-fps 30 res://tests/voyage_movie.tscn
## -- --film-source=/abs/voyage.akrep --first=0 --last=10
## Source ticks are always 60 Hz. Only intermediate renders can be omitted.
var source:=""
var first:=0
var last:=2147483647
var rate:=1
var fps:=30
var frames:=0
var paced:=false


func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	Game.test_mode=true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--film-source="):source=arg.trim_prefix("--film-source=")
		if arg=="--paced":paced=true
		if arg.begins_with("--first="):first=int(arg.trim_prefix("--first="))
		if arg.begins_with("--last="):last=int(arg.trim_prefix("--last="))
		if arg.begins_with("--rate="):rate=int(arg.trim_prefix("--rate="))
	var args:=OS.get_cmdline_args()
	if args.has("--fixed-fps"):fps=int(args[args.find("--fixed-fps")+1])
	_capture.call_deferred()


func _capture()->void:
	var app=preload("res://game/main.tscn").instantiate()
	add_child(app)
	var deck=app.replay
	deck.set_process(false)
	Engine.max_fps=0
	if not deck.open_replay(source,first) or rate<1 or fps<1 or fps>60 or first>last:
		push_error("Invalid film range or source: "+deck.error)
		get_tree().quit(1)
		return
	last=mini(last,deck.info.parts.size()-1)
	for index in range(first,last+1):
		if index!=first:deck.jump(index)
		if deck.index!=index or not deck.error.is_empty():break
		deck.panel.hide()
		var part:Dictionary=deck._part
		print("SHOT ",index," ",frames," ",part.ticks," ",part.phase," ",part.title)
		var bank:=0
		while deck.frame<part.ticks and not deck.finished and deck._jump_pending<0:
			bank+=60*(_pace(part,deck.frame) if paced else rate)
			var steps:=mini(floori(float(bank)/fps),part.ticks-deck.frame)
			bank%=fps
			for j in steps:
				deck._step()
				if deck.finished:break
			deck.panel.hide()
			frames+=1
			await get_tree().process_frame
		if not deck.error.is_empty():break
		print("VERIFIED ",index," ",frames," ",Time.get_ticks_msec())
	var ok:bool=deck.error.is_empty() and deck.index==last
	if not ok:push_error("Playback failed: "+deck.error)
	# MovieWriter captures after processing. Keep the final gameplay
	# surface mounted until the last requested frame has been drawn.
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
	deck.stop_playback(false)
	await Sound.shutdown()
	print("MOVIE ",frames," frames · ",first,"..",last," · ",ok)
	get_tree().quit(0 if ok else 1)


# Keep unique actions, the first service, and every finishing blow at 1x.
# Only shorten recurring counters, evening service and long siege cycles.
func _pace(part:Dictionary,tick:int)->int:
	var day:int=part.state.day
	var left:int=part.ticks-tick
	match part.phase:
		"base":
			if day<3:return 1
			return 2 if day<9 or part.title.contains("船坞") else 3
		"dinner":
			if day<2:return 1
			if tick<120 or left<104:return 2
			return 4 if day<9 else 7
		"dive":
			if part.ticks>18000:
				if tick<660 or left<1400 or (tick%15000)<500:return 1
				return 9
			return 1
	return 1
