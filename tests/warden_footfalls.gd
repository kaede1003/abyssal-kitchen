extends "res://tests/warden_pursuit.gd"
## Use the real pose step and solve each leg in world space. The reference
## formula is the previous speed-weighted support track, for comparison
## on exactly the same accelerating, braking and reversing root.
const R=preload("res://game/world/warden_rig.gd")
const S=R.Stride
const T=preload("res://game/world/warden_traversal.gd")
var worst:=0.
var supports:=0


func _speed(tick:int)->float:
	if tick<55:return smoothstep(.0,55.,tick)
	if tick<90:return 1.-smoothstep(55.,90.,tick)
	if tick<124:return 0.
	if tick<195:return -sin(PI*(tick-124)/71.)
	return sin((tick-195)*TAU/89.)


func _trace_feet(no:int,face:float)->void:
	var id:=11 if no==111 else no
	key="B%03d x%d"%[no,face]
	var b:={"no":id,"face":face}
	var d:=Basin.new()
	var p:=Vector2(210.,1060.-T.SOLE[id])
	var m:={"p":p,"state":"idle","wake":true,"round":0}
	var g:=T._state(m,id)
	g.grounded=true
	var r:=R.rig(no,true)
	var tip_ids:=S.contacts(no,r)
	var lags:=[]
	if no==3:
		for stilt in S.STILTS:lags.append(stilt[3])
	else:
		for leg in r.feet.values():lags.append(leg[3])
	var held:={}
	var old_held:={}
	var errors:=0.
	var old_error:=0.
	var count:=0
	var old_count:=0
	var lifted:=0.
	var old_phase:=0.
	var old_direction:=1.
	var max_slide:=0.
	var joined:=0
	var samples:=0
	for tick in 320:
		var before:Vector2=m.p
		var velocity:float=_speed(tick)*minf(T.SPEED[id],102.)
		m.p.x+=velocity*face*DT
		g.aim_x=m.p.x
		var start:float=g.phase
		d.elapsed+=DT
		T.pose(b,d,m,DT,before)
		var distance:float=m.p.x-before.x
		check(g.grounded,"Flat ground")
		check(absf(angle_difference(start+TAU*distance*face/g.stride,g.phase))<.00001,"Distance phase")
		if absf(distance)>.01:check(g.direction==signf(distance*face),"Reverse direction")
		var s:={"gait":g,"height":m.p.y,"x":m.p.x,"q":0.,"hit":0.,"spin":0.,"open":0.,"walk":0.}
		R.Reel.take(id,s,m)
		R.Reel.Transition.advance(m,s,DT)
		if g.speed>1.:
			check(s.has("take") and s.take.style=="stride" and R.Reel.index_of(no,s).x>=0,"Using recorded stride at tick %d"%tick)
			samples+=1
		if R.Reel.Transition.weight(s)<1.:joined+=1
		var bones:=R.solve(no,s,d.elapsed,m.p,face)
		if tick in [30,65,146,237]:
			var saved:Dictionary=JSON.parse_string(JSON.stringify(s,"",false,true))
			var replay:=R.solve(no,saved,d.elapsed,m.p,face)
			for toe in tip_ids:
				check((bones[toe]*r.tip[toe]).distance_to(replay[toe]*r.tip[toe])<.001,"Save mid-step")
		if absf(distance)>.01:old_direction=signf(distance*face)
		old_phase=fposmod(old_phase+absf(distance)/g.stride,1.)
		for j in tip_ids.size():
			var tip:Vector2=bones[tip_ids[j]]*r.tip[tip_ids[j]]
			var y:float=g.floor-tip.y
			lifted=maxf(lifted,y)
			if y<-.002:check(false,"Ground penetration at tick %d"%tick)
			# A foot is planted if both samples belong to its support phase
			# and it is resting on the surface, including a complete stop.
			if absf(y)<.002 and S.cycle(no,g,lags[j])<=S.SUPPORT[no]:
				if held.has(j):
					var slip:=absf(held[j]-tip.x)
					errors+=slip
					count+=1
					max_slide=maxf(max_slide,slip)
				held[j]=tip.x
			else:held.erase(j)
			var u:=fposmod(old_phase+lags[j]+(.29 if no==111 else 0.),1.)
			if u>S.SUPPORT[no]:
				old_held.erase(j)
				continue
			# B003 used to have no planted feet. Compare against carrying
			# the bind pose on the root, without counting its idle sway.
			var x:float=m.p.x
			if no!=3:x-=face*(u-S.SUPPORT[no]*.5)*g.stride*smoothstep(.0,25.,g.speed)*old_direction
			if old_held.has(j):
				old_error+=absf(old_held[j]-x)
				old_count+=1
			old_held[j]=x
	check(samples>200 and joined>10,"Walking clip and crossfade sampled")
	check(count>180 and lifted>3.,"Both stance and swing observed")
	check(max_slide<.002,"Maximum slide %.6f px"%max_slide)
	var label:="fixed offset" if no==3 else "previous path"
	print(key," · ",count," planted pairs · mean slip (",label,") %.6f -> %.6f px · peak %.6f px · clearance %.2f"%[
		old_error/maxi(1,old_count),errors/maxi(1,count),max_slide,lifted])
	worst=maxf(worst,max_slide)
	supports+=count
	d.finish()


func _stairs(no:int)->void:
	key="B%03d ledge"%no
	var b:={"no":no,"face":1.}
	var d:=Basin.new()
	for x in range(11,14):d.shell[Vector2i(x,52)]=true
	var m:={"p":Vector2(135.,1060.-T.SOLE[no]),"state":"idle","wake":true,"round":0}
	var g:=T._state(m,no)
	g.grounded=true
	var r:=R.rig(no,true)
	var tip_ids:=S.contacts(no,r)
	if no==15:g.phase=.42*TAU
	var raised:=0
	for tick in 104:
		var before:Vector2=m.p
		if tick<80:m.p.x+=1.
		g.aim_x=m.p.x
		d.elapsed+=DT
		T.pose(b,d,m,DT,before)
		var s:={"gait":g,"height":m.p.y,"x":m.p.x,"q":0.,"hit":0.,"spin":0.,"open":0.,"walk":0.}
		if tick>=80:
			s.crush={"no":no,"clock":float(tick-80)*DT,"hit":.3,"follow":.0,"face":1.,"lift":.7,"x":m.p.x+60.,"y":m.p.y-20.,"tiles":[]}
			m.crush=s.crush
		R.Reel.take(no,s,m)
		R.Reel.Transition.advance(m,s,DT)
		check(s.has("take") and s.take.style==("stride" if tick<80 else "shatter") and R.Reel.index_of(no,s).x>=0,"Step and break clips")
		var bones:=R.solve(no,s,d.elapsed,m.p,1.)
		for toe in tip_ids:
			var at:Vector2=bones[toe]*r.tip[toe]
			var level:=1040. if at.x>=220. and at.x<280. else 1060.
			if no==3 and tick>=101:check(absf(at.y-level)<.002,"Resting foot anchored through shatter")
			if no!=3 and tick>=80:continue
			if minf(absf(at.x-220.),absf(at.x-280.))<.002:continue
			check(at.y-level<.002,"No step penetration at %d, tip %s"%[tick,at])
			if level==1040. and absf(at.y-level)<.002:raised+=1
	check(raised>8,"Planted feet on step")
	d.finish()


func _ready()->void:
	Game.test_mode=true
	Sound.set_levels(0,0,0)
	Game.new_scenario("endless",43)
	for no in [3,8,1,2,4,11,111,15]:
		for face in [-1.,1.]:_trace_feet(no,face)
	for no in [3,8,4,15]:_stairs(no)
	await Sound.shutdown()
	print("WARDEN FOOTFALLS · ",checks," checks | ",failed," failed. ",supports," stance pairs, peak ",worst)
	get_tree().quit(int(failed>0))
