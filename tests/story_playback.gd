extends Node
## Verify indexed playback through the real screens and normal 60 Hz
## inputs. --skip-gate leaves the full-length gate to the combat suite.
## Run in an isolated test process, e.g. -- --reel=/absolute/movie.akrep
const Tape=preload("res://game/replay/tape.gd")
const Commands=preload("res://game/replay/actions.gd")
const Story=preload("res://game/replay/story_track.gd")
const Dive=preload("res://game/replay/dive_track.gd")
const Scenes:={
	"base":preload("res://game/screen/camp.gd"),
	"dive":preload("res://game/world/expedition.gd"),
	"dinner":preload("res://game/food/dinner.gd"),
	"intro":preload("res://game/screen/comic.gd"),
	"ending":preload("res://game/screen/comic.gd"),
	"credits":preload("res://game/screen/credits.gd"),
	"space":preload("res://game/screen/chart.gd"),
	"landing":preload("res://game/screen/comic.gd")}
var reel:=Tape.new()
var trace:=""
var main:={}
var left:=0
var right:=0
var checked:=0
var counts:={}
var skip_gate:=false


func _ready()->void:
	Game.test_mode=true
	Game.replay_playing=true
	Sound.set_levels(0,0,0)
	var file:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--reel="):file=a.trim_prefix("--reel=")
		if a.begins_with("--first-scene="):left=int(a.trim_prefix("--first-scene="))
		if a.begins_with("--last-scene="):right=int(a.trim_prefix("--last-scene="))
		if a=="--skip-gate":skip_gate=true
	var ok:=reel.open(file)
	if ok:
		if right==0:right=reel.info.parts.size()
		ok=left>=0 and right<=reel.info.parts.size() and left<right
	if ok:
		for i in range(left,right):
			var part:=reel.get_part(i)
			trace=str(i)+" "+part.get("title","?")
			if part.is_empty():ok=false;break
			if skip_gate and part.phase=="dive" and part.extra.get("goal")==144:
				print("SKIP full gate ",trace)
				continue
			if not _run(part):
				ok=false
				break
			checked+=1
			counts[part.phase]=int(counts.get(part.phase,0))+1
			print("MATCH ",trace," ",part.ticks," ticks")
			await get_tree().process_frame
	if not ok:push_error("Playback mismatch "+trace+" "+reel.error)
	if is_instance_valid(main.get("screen")):main.screen.free()
	reel.close()
	await Sound.shutdown()
	print("STORY PLAYBACK · ",checked," scenes · ",counts," · ",int(not ok)," failed")
	get_tree().quit(int(not ok))


func _run(part:Dictionary)->bool:
	Game.s=part.state
	var phase:String=part.phase
	var view=Scenes[phase].new()
	main={"screen":view,"phase":phase}
	view.size=Vector2(1440,810)
	add_child(view)
	view.set_process(false)
	view.set_physics_process(false)
	var motion:=[]
	var next:=0
	var events:Array=part.events
	for frame in range(part.ticks+1):
		var recall:=false
		while next<events.size() and events[next][0]==frame:
			var e:Array=events[next]
			next+=1
			if not Commands.valid(phase,e[1],e[2]):
				trace+=" invalid "+str(e)
				return false
			match e[1]:
				"d":motion=e[2]
				"recall":recall=true
				_:
					if not Commands.apply(self,e[1],e[2]):
						trace+=" command "+str(e)
						return false
		# The landing key removes the route before the last visual frame.
		# Deck stops ticking this screen as soon as the active phase changes.
		if frame==part.ticks:break
		if Game.s.phase!=phase:continue
		match phase:
			"dive":
				if recall:Dive.recall(view)
				elif not motion.is_empty():Dive.step(view,motion)
				else:return false
			"base":
				view._process(1./60.)
				view.view._process(1./60.)
			"dinner":Story.tick(view)
			_:view._process(1./60.)
	if next!=events.size():return false
	match phase:
		"dive":
			if Game.s.phase!="base" or Game.s.debrief.get("dead",true) or Game.s.debrief.haul!=part.extra.haul or not is_equal_approx(view.hp,part.extra.hp) or not is_equal_approx(view.elapsed,part.extra.elapsed) or view.deepest!=part.extra.depth:
				trace+=" expected "+str(part.extra)+" got "+str([Game.s.phase,Game.s.debrief,view.hp,view.elapsed,view.deepest])
				return false
		"dinner":
			if view.stage!="report" or view.shift.d.report!=part.extra.report:
				trace+=" expected "+str(part.extra.report)+" got "+str([view.stage,view.shift.d.report])
				return false
		"space":
			if Game.s.phase!="landing":return false
	view.free()
	return true
