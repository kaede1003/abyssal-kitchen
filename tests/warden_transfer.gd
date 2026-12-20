extends "res://tests/warden_patterns.gd"
## Drive the same move through simulation time, including the transition
## from charge to strike. Freeze idle breathing for joint comparisons.
const Rig=preload("res://game/world/warden_rig.gd")
const Travel=preload("res://game/world/warden_traversal.gd")
const Poses=preload("res://game/world/warden_combo_pose.gd")
const Wyrm=preload("res://game/art/wyrm_motion.gd")


func _sample(n:int,age:float,dir:float,style:="")->Array[Transform2D]:
	var id:=11 if n==111 else n
	var b:={"no":id,"fraction":minf(1.,1.+age)}
	var m:={"state":"strike" if age>=0. else "charge","timer":.36-age if age>=0. else -age,
		"p":Vector2.ZERO,"hp":100,"total":100,"duration":1.,"window":.36,"lanes":[{"delay":0.}]}
	if not style.is_empty():m.combo={"clock":age,"style":style,"low":4.,"flash":0.}
	var g:=Travel._state(m,id)
	g.grounded=true
	var s:=Rig.cues(b,m)
	var bones:=Rig.solve(n,s,.42,m.p,dir)
	var rig:=Rig.rig(n,true)
	for foot in rig.feet:
		var toe:int=rig.feet[foot][1]
		if n==4 and rig.bones[foot]=="arm":continue
		if n==8 and rig.feet[foot][5]:continue
		var sole:Vector2=bones[toe]*rig.tip[toe]
		check(absf(sole.y-g.floor)<.002,"Support "+rig.bones[foot])
	for bone in bones:check(bone.is_finite(),"Finite transform")
	check(absf(bones[0].x.length()-1.)<.0002 and absf(bones[0].y.length()-1.)<.0002,"Rigid chest")
	return bones


func _move(n:int,dir:float)->void:
	key="B%03d"%n
	var neutral:=_sample(n,-1.,dir)
	var brace:=_sample(n,-.19,dir)
	var contact:=_sample(n,0.,dir)
	var rebound:=_sample(n,.19,dir)
	var rest:=_sample(n,.36,dir)
	var travel:=brace[0].origin.distance_to(contact[0].origin)
	var r:=Rig.rig(n,true)
	var moving:=0
	for j in range(1,brace.size()):
		var a:Vector2=brace[0].affine_inverse()*brace[j]*r.tip[j]
		var b:Vector2=contact[0].affine_inverse()*contact[j]*r.tip[j]
		if a.distance_to(b)>.55:moving+=1
	check(moving>=2,"Distal motion independent of torso")
	check(travel>4.,"Weight transfer")
	check(rebound[0].origin.distance_to(contact[0].origin)>1.,"Recovery")
	check(rest[0].is_equal_approx(neutral[0]),"Return to neutral")
	var prev:=neutral[0]
	for tick in range(-59,22):
		var now:=_sample(n,tick/60.,dir)[0]
		check(now.origin.distance_to(prev.origin)<6.1,"Continuous body travel %d"%tick)
		prev=now
	if dir==1.:print(key," weight %.2f px, "%travel,moving," moving joints")


func _ready()->void:
	Game.test_mode=true
	for n in Rig.CastPose.WEIGHT:
		for dir in [-1.,1.]:_move(n,dir)
	for style in Poses.SCORES:
		key=style
		var score:Array=Poses.SCORES[style]
		var n:int={"shears":3,"pursue":3,"talons":13,"frost":8}[style]
		var rest:=_sample(n,-1.,1.,style)
		var end:float=score[-1][0]+score[-1][1]+.34
		var last:=_sample(n,end,1.,style)
		for i in last.size():check(last[i].is_equal_approx(rest[i]),"Complete release")
		for strike in score:
			var before:=_sample(n,strike[0]-.12,1.,style)
			var contact:=_sample(n,strike[0]+strike[1]*.55,1.,style)
			check(before[0].origin.distance_to(contact[0].origin)>3.,"Body moves for every combo hit")
	key="timing"
	var m:={"state":"strike","window":1.,"timer":.8,"lanes":[{"delay":.53},{"delay":.20},{"delay":.20}]}
	var s:={}
	Rig.CastPose.cues(m,s,1.)
	check(is_equal_approx(s.hit,1.),"Contact, independent of lane order")
	m.timer=.47
	Rig.CastPose.cues(m,s,1.)
	check(s.hit>.4 and s.hit<.8,"Second impulse")
	m.timer=0.
	Rig.CastPose.cues(m,s,1.)
	check(s.hit==0. and s.q==0.,"End of volley")
	var w:={"state":"strike","timer":.26}
	check(Wyrm.stroke(w,0).y>Wyrm.stroke(w,5).y,"Drill before tail")
	w.timer=.145
	check(Wyrm.stroke(w,0).y<Wyrm.stroke(w,5).y,"Wave reaches tail")
	w.timer=0.
	for plate in 6:check(Wyrm.stroke(w,plate).is_zero_approx(),"Finish wave")
	print("WARDEN TRANSFER · ",checks," checks | ",failed," failed")
	await Sound.shutdown()
	get_tree().quit(int(failed>0))
