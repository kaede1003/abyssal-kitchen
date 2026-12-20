extends "res://tests/warden_pursuit.gd"
## Controlled geometry makes exact support, crest height and floor removal
## measurable. warden_route and free_guard_voyage exercise the full Dive.
const Traverse=preload("res://game/world/warden_traversal.gd")
const Motion=Traverse.Motion
const Rig=preload("res://game/world/warden_rig.gd")


func _ready()->void:
	Game.test_mode=true
	Game.new_scenario("endless",43)
	Game.s.clues=3
	Sound.set_levels(0,0,0)
	_curves()
	for n in range(1,17):
		if n!=14:_track(n)
	for n in [2,4,15]:_dig(n)
	await Sound.shutdown()
	print("WARDEN FOOTING · ",checks," checks | ",failed," failed")
	get_tree().quit(int(failed>0))


func _curves()->void:
	var names:={"rest":true}
	for n in range(1,17):
		names[Motion.STEP[n]]=true
		names[Motion.CAST[n]]=true
	for name in names:
		var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Motion.DIR+name+".motion3.json"))
		var loaded:=Motion.clip(name)
		var points:=0
		var segments:=0
		check(loaded.size()==data.Meta.CurveCount,"Channel count")
		for curve in data.Curves:
			var a:Array=curve.Segments
			var v:PackedFloat32Array=loaded[Motion.CHANNELS[curve.Id]]
			points+=1
			for i in range(2,a.size(),7):
				var start:float=a[i-2]
				var span:float=a[i+5]-start
				check(a[i]==1 and absf(a[i+1]-start-span/3.)<.000001 and absf(a[i+3]-start-2.*span/3.)<.000001,"Restricted Bézier")
				check(is_equal_approx(Motion.value(v,a[i+5]),float(a[i+6])),"Exact key")
				points+=3
				segments+=1
			if data.Meta.Loop:check(is_equal_approx(Motion.value(v,0.),Motion.value(v,1.)),"Seamless cycle")
		check(segments==data.Meta.TotalSegmentCount and points==data.Meta.TotalPointCount,"Motion3 metadata")


func _track(n:int)->void:
	var f=_setup(n,1)
	var b=f.wyrm
	var d=f.dive
	var m:Dictionary=f.guardian
	d.actor=b.origin+Vector2(-56,-9)
	var grounded:=0
	var pose_types:={}
	var stride:=0.
	var foot_frames:=0
	var planted:=0
	var foot_lift:=0.
	var walking_frames:=0
	var apex:=0.
	var before:Vector2=m.p
	for tick in 171:
		m.cool=maxf(0.,2.6-tick*DT)
		if tick==82:
			m.hunt_side=-m.hunt_side
			d.actor.x=b.origin.x-91. if n==8 else d.actor.x+117.
		d.elapsed+=DT
		b.pose(d,m,DT)
		var g:Dictionary=m.gait
		pose_types[g.action]=true
		check(g.feet.size()==5 and g.motion.size()==6,"Five independent probes, six animation inputs")
		check(m.p.is_finite() and d.clear(before,m.p,Traverse.STEP),"No tunnelling through walls")
		stride+=absf(m.p.x-before.x)
		before=m.p
		if g.grounded:
			grounded+=1
			if g.speed>3.:walking_frames+=1
			check(absf(m.p.y+Traverse.SOLE[n]*g.scale-g.floor)<1.1,"Physical support")
			if tick%4==0 and n in [1,2,4,8,11,15]:
				var s:=Rig.cues(b,m)
				for id in Rig.group(n):
					var r:=Rig.skeleton(id,s)
					var joints:=Rig.solve(id,s,d.elapsed,m.p,b.face)
					check(r.feet.size()>=2,"Separate hinged legs")
					var contact:=false
					for leg in r.feet.values():
						var toe:Vector2=joints[leg[1]]*r.tip[leg[1]]
						check(toe.y<=g.floor+.1,"Sole stays above the rock")
						if absf(toe.y-g.floor)<.5:contact=true
						foot_lift=maxf(foot_lift,g.floor-toe.y)
					foot_frames+=1
					if contact:planted+=1
		elif g.action=="leap":
			apex=maxf(apex,g.floor-m.p.y-Traverse.SOLE[n])
			# A frog launches with both feet instead of alternating steps.
			if n==1:
				var s:=Rig.cues(b,m)
				var r:=Rig.skeleton(n,s)
				var joints:=Rig.solve(n,s,d.elapsed,m.p,b.face)
				for leg in r.feet.values():
					var tip:Vector2=joints[leg[1]]*r.tip[leg[1]]
					foot_lift=maxf(foot_lift,m.p.y+Traverse.SOLE[n]-tip.y)
	check(stride>8.,"Meaningful displacement")
	if n not in Traverse.AIR:check(grounded>5,"Actual landing")
	if n in [1,8]:check(apex>10. and pose_types.has("land"),"Visible jump with recovery")
	if n in [6,9,12]:
		check(pose_types.has("swim"),"Buoyant hull")
		d.layers=0
		for i in 65:b.pose(d,m,DT)
		check(not m.gait.wet and m.gait.grounded and absf(m.gait.floor-b.origin.y)<.1,"Drained shore")
	if foot_frames>0:
		check(planted>0 and walking_frames>0,"Foot contacts at terrain")
		check(foot_lift>1.,"Separate swing from stance")
	print(key," ",pose_types.keys()," contact ",grounded," planted ",planted,"/",foot_frames," lift ",snappedf(foot_lift,.1)," apex ",snappedf(apex,.1))
	d.finish()


func _dig(n:int)->void:
	var f=_setup(n,1)
	var b=f.wyrm
	var d=f.dive
	var m:Dictionary=f.guardian
	for x in range(-8,9):d.shell[d.vault+Vector2i(x,-1)]=true
	m.p=b.origin-Vector2(0,106)
	m.state="charge"
	m.anchor_x=m.p.x
	m.anchor_y=m.p.y
	m.timer=1.
	m.duration=2.
	for i in 60:b.pose(d,m,DT)
	var before:Vector2=m.p
	check(m.gait.grounded and absf(m.gait.floor-b.origin.y+40.)<.1,"Stands on shelf")
	d.shell.clear()
	b.pose(d,m,DT)
	check(not m.gait.grounded and m.gait.vy>0. and m.p.y>before.y,"Starts falling on support loss during a windup")
	for i in 45:b.pose(d,m,DT)
	check(m.gait.grounded and absf(m.p.y-before.y-40.)<.15,"Lands two tiles below the removed floor")
	var final:Vector2=m.p
	b.pose(d,m,0.)
	check(final==m.p,"A render-only tick cannot rewind a fall")
	d.finish()
