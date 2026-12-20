extends RefCounted
## Full exposures share the same origin as the collision rig. Locomotion
## advances in ground distance, a jump in vertical velocity, a blow in
## milliseconds relative to first contact. The renderer owns no counters.
const Travel=preload("res://game/world/warden_traversal.gd")
const Blow=preload("res://game/world/warden_fracture.gd")
const STEPS:=48
const ARC:=32
const LIFT:=[.18,.94]
const MODES:=["stride","bound","shatter"]


static func species(n:int)->int:
	return 11 if n==111 else n


static func overhead(n:int)->bool:
	return n in [3,4,8]


static func airborne(n:int)->bool:
	return n in [1,2,3,4,8,11,111,15]


static func times(n:int,style:String)->PackedInt32Array:
	var out:=PackedInt32Array()
	if style=="stride":
		for i in STEPS:out.append(i)
	elif style=="bound":
		for i in ARC+1:out.append(i)
	else:
		var no:=species(n)
		var start:=-roundi(1000.*Blow.HIT[no])
		var second:=roundi(1000.*Blow.FOLLOW.get(no,0.))
		for i in range(ceili(start*.06),floori((second+265)*.06)+1):
			var ms:=roundi(i*1000./60.)
			if ms< -140 and i%2 and ms>start:continue
			if ms>second+136 and i%2:continue
			if absi(ms-second)>=6:out.append(ms)
		for k in [start,0,second,second+265]:
			if not out.has(k):out.append(k)
		out.sort()
	return out


static func clock(style:String,tick:int)->float:
	# Oscillate secondary parts around a common rest pose. The two ends
	# of a stride have the same tangent as well as the same phase.
	match style:
		"stride":return .42+.175*sin(TAU*tick/STEPS)
		"bound":return .42+.26*sin(PI*tick/ARC)
		_:return .42+.12*cos(tick*.007)


static func exposure(n:int,style:String,tick:int,level:int)->Dictionary:
	var no:=species(n)
	var g:=Travel._state({"p":Vector2.ZERO},no)
	g.grounded=no not in Travel.AIR
	g.action="idle"
	var s:={"gait":g,"x":0.,"height":0.,"walk":0.,"open":0.,"q":0.,"hit":0.,"spin":0.}
	if style=="shatter":
		var lift:float=LIFT[level] if overhead(n) else .18
		s.crush={"no":no,"clock":Blow.HIT[no]+tick*.001,"hit":Blow.HIT[no],
			"follow":Blow.FOLLOW.get(no,0.),"face":-1.,"lift":lift,
			"x":-Travel.REACH[no],"y":-Travel.HIGH[no]*lift,"tiles":[]}
	else:
		g.speed=Travel.SPEED[no]
		g.signed_phase=true
		g.phase=TAU*tick/STEPS
		g.action="walk" if g.grounded else "fly"
		if no in Travel.AQUATIC:g.action="swim"
		if style=="bound":
			var u:=tick/float(ARC)
			g.grounded=false
			g.action="leap" if u<.5 else "fall"
			g.phase=TAU*u
			g.vy=lerpf(-230.,230.,u)
			g.floor+=43.*sin(PI*u)
		g.motion=Travel.Motion.sample(no,g,clock(style,tick))
	return s


static func select(n:int,s:Dictionary,m:Dictionary)->void:
	var g:Dictionary=s.gait
	if s.has("crush"):
		var r:Dictionary=s.crush
		s.take={"style":"shatter","tick":1000.*(r.clock-r.hit),"level":int(overhead(n) and r.lift>.68)}
	elif m.state in ["idle","walk","recover","rest","cool"] and not s.has("carapace"):
		if airborne(n) and not g.grounded and g.action in ["leap","fall"]:
			s.take={"style":"bound","tick":ARC*clampf((g.vy+230.)/460.,0.,1.),"level":0}
		elif g.speed>1. or g.action in ["fly","climb","swim","perch"]:
			var u:float=g.phase/TAU
			# Wing beats and fin strokes continue while hovering in place.
			if n in Travel.AIR or n in Travel.AQUATIC:u+=g.t*(.89 if n in [10,13] else .32)
			s.take={"style":"stride","tick":posmod(roundi(u*STEPS),STEPS),"level":0}
