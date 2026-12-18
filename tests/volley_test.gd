extends Node
## Close-up on the existing combat room. Every frame uses a regular fixed
## step and a real trigger pull. Use VOLLEY_DIR to capture at 60 Hz.
const Trial = preload("res://tests/combat_lab/trial.gd")
const CASES := [
	["blade",1.25,1,[]], ["pulse",7.5,1,[]], ["scatter",3.5,2,[]],
	["lance",7.0,3,[]], ["arc",4.5,4,[]], ["pulse",7.0,1,[]],
	["pulse",2.5,3,["ember","storm"]], ["pulse",2.5,3,["vine","ember"]],
	["lance",6.0,3,["frost","rift"]], ["scatter",3.5,2,["vine","frost"]],
	["blade",1.25,1,["ember","vine"]], ["arc",4.5,3,["vine","echo"]]
]
var errors:=0
var checks:=0
var folder:=""
var shot:=0

func check(flag:bool,why:String)->void:
	checks+=1
	if not flag:
		errors+=1
		push_error(why)

func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	folder=OS.get_environment("VOLLEY_DIR")
	for i in CASES.size():
		await _case(i)
	await Sound.shutdown()
	print("VOLLEYS · %d checks | %d failed"%[checks, errors])
	get_tree().quit(int(errors>0))

func _case(index:int)->void:
	var setup:Array=CASES[index]
	var covered:=index==5
	var d:=Trial.new()
	d.configure({"weapon":setup[0],"level":3,"target":"golem","distance":setup[1],"health":480,
		"hp_pct":41,"armor":4,"count":setup[2],"still":true,"cover":covered,"gems":setup[3]})
	add_child(d)
	# Zoom both the world and its floating numbers around the same floor.
	d.scale=Vector2.ONE*1.55
	d.position=Vector2(720,475)-Vector2(720,580)*1.55
	var saw_weapon:=false
	for step in 60:
		d.step({"shot":d.actor.direction_to(d.foe.p) if step>=10 else Vector2.ZERO})
		for event in d.view._effects:
			if event.kind!="salvo":continue
			saw_weapon=true
			check(event.id==setup[0] and event.rays.size()>=2,"Resolved shot has a visible path")
			if covered:
				check(event.rays[1].x<d.foe.p.x-20,"The beam stops before the target")
		if folder.is_empty():continue
		if OS.has_environment("VOLLEY_STILLS") and step not in [7,12,16,22]:continue
		await RenderingServer.frame_post_draw
		var img:=get_viewport().get_texture().get_image()
		var name:="fx%04d.png"%shot
		if OS.has_environment("VOLLEY_STILLS"): name="case%02d-%02d.png"%[index,step]
		check(img.save_png(folder.path_join(name))==OK,"Frame export")
		shot+=1
	check(saw_weapon,"Shot fired")
	check((d.remaining()==d.initial_target)==covered,"Only cover stops damage")
	if not setup[3].is_empty():
		check(d.gem_procs>0,"Gem effect actually triggered "+str(index))
	d.free()
