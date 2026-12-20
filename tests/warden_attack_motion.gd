extends Node
## Source poses before packing. These checks deliberately bypass recorded
## takes so a stale atlas cannot hide a regression in a shoulder or a toe.
const Rig=preload("res://game/world/warden_rig.gd")
const Combo=preload("res://game/world/warden_combo_pose.gd")
const Travel=preload("res://game/world/warden_traversal.gd")
var errors:=0
var checks:=0
var socket_gap:=0.
var miss:=0.
var peak:=0.
var reach:=0.
var max_hoof_error:=0.


func _check(ok:bool,reason:String)->void:
	checks+=1
	if ok:return
	if errors<10:push_error(reason)
	errors+=1


func _state(n:int,age:float,slope:float=0.,style:="",low:=48.)->Dictionary:
	var m:={"p":Vector2.ZERO,"duration":1.,"window":.42,"state":"charge" if age<0. else "strike",
		"timer":-age if age<0. else .42-age,"lanes":[{"delay":0.}]}
	var g:=Travel._state(m,n)
	g.grounded=true
	g.angle=atan(slope)
	for j in 5:g.feet.append(g.floor+(j-2)*.5*g.span*slope)
	var s:={"gait":g,"q":0.,"hit":0.,"open":0.,"spin":0.,"x":0.,"height":0.,"walk":0.}
	if style.is_empty():
		Rig.CastPose.cues(m,s,minf(1.,1.+age))
	else:
		var drive:=Combo.transfer(age,Combo.SCORES[style])
		s.q=drive.x
		s.hit=drive.y
		s.combo={"style":style,"clock":age,"flash":0.,"low":low}
	return s


func _orchard(face:float,slope:float)->void:
	var r:=Rig.rig(4,true)
	var arm:=r.bones.find("arm")
	var toe:int=r.feet[arm][1]
	var radius:float=r.pivot[arm].distance_to(r.tip[toe])
	var last:=Vector2.ZERO
	var maximum_delta:=0.
	for tick in range(-120,43):
		var time:=tick/120.
		var s:=_state(4,time,slope)
		var bones:=Rig.solve(4,s,.52,Vector2.ZERO,face)
		var shoulder:Vector2=bones[r.parent[arm]]*r.pivot[arm]
		var hand:Vector2=bones[toe]*r.tip[toe]
		var painted:=Rig.Actions.mount(4,r,bones,arm)
		var delta:=painted.origin.distance_to(shoulder)
		if s.beat.load>.43:
			socket_gap=maxf(socket_gap,delta)
			_check(delta<.001 and absf(hand.distance_to(shoulder)-radius)<.001,"Fist detached from overhead socket")
		_check((painted*(r.tip[toe]-r.pivot[arm])).distance_to(hand)<.001,"Knuckles drift off bone")
		if tick>-120:maximum_delta=maxf(maximum_delta,last.distance_to(hand))
		last=hand
		var ground:=Rig.Stride.ground(s.gait,hand.x)
		if tick==0:
			miss=maxf(miss,absf(ground-hand.y))
			_check(absf(ground-hand.y)<.12,"Knuckles contact the ledge on release")
			_check(hand.x*face>37.,"Impact must drive past the supporting arm")
		if tick== -24:
			peak=maxf(peak,-hand.y)
			_check(hand.y< -61.,"Fist clears canopy")
		for id in r.feet:
			if id==arm:continue
			var pin:int=r.feet[id][1]
			var foot:Vector2=bones[pin]*r.tip[pin]
			_check(absf(foot.y-Rig.Stride.ground(s.gait,foot.x))<.001,"Free hand and hind legs support the trunk")
	_check(maximum_delta<25.,"No one-tick reversal in the hammer arc")


func _hart(face:float,slope:float)->void:
	var r:=Rig.rig(8,true)
	var fore:=r.bones.find("foot_near")
	var rear:=r.bones.find("foot_far")
	var first:=0.
	var second:=0.
	for tick in range(-24,100):
		var s:=_state(8,tick/60.,slope,"frost")
		var bones:=Rig.solve(8,s,.2,Vector2.ZERO,face)
		var height:={}
		for leg in r.feet:
			var pin:int=r.feet[leg][1]
			var tip:Vector2=bones[pin]*r.tip[pin]
			var lift:=Rig.Stride.ground(s.gait,tip.x)-tip.y
			height[leg]=lift
			_check(lift>-.001,"Hoof penetrated floor")
			if not r.feet[leg][5]:
				max_hoof_error=maxf(max_hoof_error,absf(lift))
				_check(absf(lift)<.001,"Planted haunch lost support")
		if tick==12:first=height[fore]-height[rear]
		if tick==66:second=height[rear]-height[fore]
		if tick in [31,83]:
			_check(absf(height[fore])+absf(height[rear])<.002,"Forelegs must land before the strike finishes")
	_check(minf(first,second)>5.,"Lead leg must change on counter-charge")


func _mantis(style:String,low:float)->void:
	var r:=Rig.rig(3,true)
	for beat in Combo.SCORES[style]:
		var time:float=beat[0]+.53*beat[1]
		var s:=_state(3,time,0.,style,low)
		var bones:=Rig.solve(3,s,.4,Vector2.ZERO,-1.)
		var other:=Rig.solve(3,s,16.3,Vector2.ZERO,-1.)
		var before:=Rig.solve(3,_state(3,beat[0]-.092,0.,style,low),.4,Vector2.ZERO,-1.)
		var travel:=bones[0].origin.distance_to(before[0].origin)
		reach=maxf(reach,travel)
		_check(travel>5.,"Hips have to drive every swing")
		for hand in 2:
			if not (1<<hand)&beat[2]:continue
			var end:=r.bones.find("barb_l" if hand==0 else "barb_r")
			var point:Vector2=bones[end]*r.tip[end]
			var repeat:Vector2=other[end]*r.tip[end]
			_check(point.distance_to(repeat)<.001,"Active blade contact must be clock independent")
			_check(point.distance_to(before[end]*r.tip[end])>34.,"Blade motion independent of torso")
		for name in ["spur_l","spur_r"]:
			var id:=r.bones.find(name)
			var tip:Vector2=bones[id]*r.tip[id]
			_check(tip.y<s.gait.floor+.01,"Stilt under floor")


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0.,0.,0.)
	for face in [-1.,1.]:
		for slope in [0.,-.08,.08]:
			_orchard(face,slope)
			_hart(face,slope)
	for style in ["pursue","shears"]:
		for low in [-24.,10.,48.]:_mantis(style,low)
	print("B004 raised hand ",peak," px · shoulder gap ",socket_gap," px · landing miss ",miss," px")
	print("B008 hoof miss ",max_hoof_error," px · B003 maximum lunge ",reach," px")
	print("WARDEN ATTACK MOTION · ",checks," checks | ",errors," failed")
	await Sound.shutdown()
	get_tree().quit(int(errors>0))
