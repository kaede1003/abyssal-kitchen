extends Node2D
## Validate the authored strikes and contact positions. Optional --shots=DIR
## draws the same body routines used by the live dock and city encounters.
const Frames=preload("res://game/art/side/siege/siege_frames.gd")
const Shrimp=preload("res://game/world/intercept_run.gd")
const King=preload("res://game/world/reef_king.gd")
var failures:=0
var checks:=0
var proofs:=""
var painting:=false

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)


func _check_strikes()->void:
	var shrimp:=Shrimp.new()
	shrimp.site={"rail":0,"dock":0}
	for duration in [.81,.93,.96]:
		var m:={"phase":"dive","clock":0.,"duration":duration}
		shrimp.task=m
		var steps:={}
		var window:=false
		for i in 61:
			m.clock=duration*i/60.
			var f:=Frames.prawn(m,false)
			steps[f]=true
			check(Frames.prawn(m,true)==f+84,"Separate damaged sails")
			if shrimp.parry_window():window=true
		check(window and steps.size()==28,"The slam spans the whole parry window")
		for s in [-1,1]:
			var high:=Frames.hand(36,s)
			var strike:=Frames.hand(50,s)
			check(strike.y-high.y>33. and absf(strike.x)<6.,"Hammer crosses the nose")
	var h:=King.new()
	for move:String in King.Patterns.MOVES:
		h.task={"phase":"siege","pattern":{"form":move,"cut":false},"duration":3.,"clock":2.999,"age":6.}
		h.release_pose=0
		var impact:=Frames.crab(h)
		check(impact%24==15 and impact>24,"Contact on "+move)
		h.release_pose=Frames.cast(h.task)
		h.release_age=h.task.age
		h.task.clock=0.
		h.task.age+=.28
		check(Frames.crab(h)>impact and Frames.crab(h)<impact+9,"Recover into next move")
		h.task.age+=1.
		check(Frames.crab(h)<24,"Recovery ends")
		h.task.pattern.cut=true
		h.task.clock=2.999
		check(Frames.crab(h)<24,"Interrupted stroke does not fire")


func _check_feet()->void:
	for i in 6:
		for dir in [-1,1]:
			var last:=Vector2.INF
			var lifted:=0
			for j in 100:
				var x:float=dir*j*.32
				var toe:=Frames.foot(x,i,8.,1.)+Vector2(x,0.)
				if toe.y<7.99:lifted+=1
				elif last.y==8. and toe.y==8.:check(absf(last.x-toe.x)<.001,"Sliding foot")
				last=toe
			check(lifted>10 and lifted<80,"Walking stride")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0.,0.,0.)
	_check_strikes()
	_check_feet()
	check(Frames.Sockets.PRAWN.size()==192 and Frames.Sockets.CITADEL.size()==252,"Socket count")
	check(Frames.texture(0).get_size()==Vector2(3168,4032),"Sail bank")
	check(Frames.texture(1).get_size()==Vector2(3600,4032),"City bank")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):proofs=arg.trim_prefix("--shots=")
	if not proofs.is_empty() and DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(proofs)
		scale=Vector2.ONE*2.5
		painting=true
		queue_redraw()
		await RenderingServer.frame_post_draw
		check(get_viewport().get_texture().get_image().save_png(proofs.path_join("motions.png"))==OK,"Pose sheet")
	print("SIEGE FRAMES · ",checks," checks | ",failures," failed")
	await Sound.shutdown()
	get_tree().quit(int(failures>0))


func _draw()->void:
	if not painting:return
	draw_rect(Rect2(0,0,576,324),Color("10192b"))
	var shrimp:=Shrimp.new()
	shrimp.site={"rail":0,"dock":0}
	var h:=King.new()
	for col in 5:
		var pose:float=[.04,.44,.68,.94,.99][col]
		var x:=59.+115.*col
		for row in 2:
			shrimp.task={"phase":"dive","clock":pose,"duration":1.,"turn":row,"hp":320 if row==0 else 88}
			if col==4:
				shrimp.task.phase="roll"
				shrimp.task.clock=.44
			var slide:=Frames.prawn(shrimp.task,row==1)
			Shrimp.Art._fight(self,Vector2(x,42.+78.*row),shrimp,pose,slide)
		for row in 2:
			var p:=Vector2(x+10,219.+80.*row)
			draw_line(p+Vector2(-56,9),p+Vector2(42,9),Color("3e6271"),1.5)
			h.task={"phase":"charge","clock":pose*1.77,"duration":1.77,"side":1,"claw":100,
				"age":pose,"span":125,"x":45.,"rise":0}
			if row==1:
				h.task.phase="siege"
				h.task.pattern={"form":"crush","cut":false,"band":2,"start":13.,"end":78.}
				h.task.clock=h.task.duration-1.22*(1.-pose)
				h.task.claw=0
			if col==4:
				h.release_pose=Frames.cast(h.task)
				h.release_age=pose-.33
				h.task.clock=.33
			else:h.release_pose=0
			King.Art._beast(h,self,p,pose)
