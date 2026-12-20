extends "res://tests/warden_patterns.gd"
## Measure whole-body continuity at a hard stop and through a saved join.
const Rig=preload("res://game/world/warden_rig.gd")
const Reel=Rig.Reel
const Step=Reel.Motion
const Join=Reel.Transition
const DT:=1./60.
var raw_motion:=0.
var mixed_motion:=0.


func _ready()->void:
	Game.test_mode=true
	for n in [1,2,3,4,5,6,7,8,9,10,11,12,13,15,16]:
		for face in [-1.,1.]:
			for mode in ["cast","shatter"]:
				run(n,face,mode)
	print("ENTRY total hard cut ",raw_motion," px, first blended tick ",mixed_motion," px")
	check(raw_motion>10. and mixed_motion<raw_motion*.2,"Reduced boundary displacement")
	await Sound.shutdown()
	print("WARDEN TRANSITION · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))


func run(n:int,face:float,mode:String)->void:
	key="B%03d / %s / %d"%[n,mode,face]
	var b:={"face":face,"fraction":0.,"no":n}
	var m:={"p":Vector2.ZERO,"state":"idle","hp":100,"total":100,"timer":1.,"duration":1.,"window":.48}
	var g:Dictionary=Step.exposure(n,"stride",11,0).gait
	m.gait=g
	var first:=Rig.cues(b,m)
	Join.advance(m,first,DT)
	check(first.take.style=="stride","Distance sampling")
	var start:=Rig.solve(n,first,0.,m.p,face)
	var r:=Rig.rig(n,true)
	if mode=="shatter":
		m.crush=Step.exposure(n,"shatter",-roundi(1000.*Step.Blow.HIT[n]),0).crush
		m.crush.x*=-face
	else:
		m.state="charge"
		if n==2:m.carapace={"fold":0.}
		if n in [3,8]:
			m.combo={"style":"pursue" if n==3 else "frost","clock":-1.,"low":10.}
	g.speed=0.
	for i in 15:
		if m.has("crush"):m.crush.clock+=DT
		else:
			m.timer-=DT
			b.fraction+=DT
			if m.has("combo"):m.combo.clock=-m.timer
			if n==2:m.carapace.fold=b.fraction
		var s:=Rig.cues(b,m)
		Join.advance(m,s,DT)
		var bones:=Rig.solve(n,s,i*DT,m.p,face)
		if i==0:
			check(Join.weight(s)<.15,"Step carried into anticipation")
			var raw:=Reel.solve(n,r,s,m.p,face)
			var point:Vector2=Vector2(-18.,-12.)
			raw_motion+=(start[0]*point).distance_to(raw[0]*point)
			mixed_motion+=(start[0]*point).distance_to(bones[0]*point)
		if i==2:
			var restored:Dictionary=JSON.parse_string(JSON.stringify(s,"",false,true))
			var fresh:=Rig.solve(n,restored,i*DT,m.p,face)
			for j in bones.size():
				check((bones[j]*r.tip[j]).distance_to(fresh[j]*r.tip[j])<.003,"Restore through seam")
		if i==14:check(Join.weight(s)==1.,"Settled before impact")
	# Return to a still stance from the last recovery exposure.
	if mode=="shatter":
		m.crush.clock=m.crush.hit+m.crush.follow+.255
	else:
		m.state="strike"
		m.timer=.14
		if m.has("combo"):m.combo.clock=3.
		if m.has("carapace"):m.carapace.fold=.02
	Join.advance(m,Rig.cues(b,m),DT)
	m.erase("crush")
	m.erase("combo")
	m.erase("carapace")
	m.state="idle"
	g.action="idle"
	var previous:=0.
	for i in 16:
		var rest:=Rig.cues(b,m)
		Join.advance(m,rest,DT)
		var u:=Join.weight(rest)
		check(u>=previous and (i>0 or u<.15),"Smooth full recovery")
		previous=u
		for bone in Rig.solve(n,rest,i*DT,m.p,face):check(bone.is_finite(),"Finite recovery")
	check(previous==1. and not g.has("join"),"Transient pose released")
