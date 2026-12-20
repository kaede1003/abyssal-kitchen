extends RefCounted
## Body-local coordinates face left. All rotations are joint rotations.
## The actor stays on its measured soles while the shoulders and head lead.



static func phase(r:Dictionary,second:=false)->Vector3:
	var time:float=r.clock-r.hit-(r.follow if second else 0.)
	var wind:=smoothstep(-float(r.hit),-.117,time)*(1.-smoothstep(-.117,.012,time))
	var hit:=smoothstep(-.117,.0,time)*(1.-smoothstep(.056,.274,time))
	var recoil:=smoothstep(.043,.132,time)*(1.-smoothstep(.132,.286,time))
	return Vector3(wind,hit,recoil)


static func _blade(p:Dictionary,r:Dictionary,far:bool)->void:
	var hand:="r" if far else "l"
	var v:=phase(r,far)
	var wrist_time:float=r.clock-r.hit-(r.follow if far else 0.)
	var sweep:=smoothstep(-.133,.0,wrist_time)
	var weight:=smoothstep(-float(r.hit),-.132,wrist_time)*(1.-smoothstep(.072,.282,wrist_time))
	# The upper limbs cross at different heights. Each blade swings rigidly
	# about its wrist, independent of its forearm and the pivot of the other.
	var rest:=Vector3(.429,-1.133,1.30) if far else Vector3(2.546,-1.558,2.035)
	var lifted:=Vector3(-.64,-1.24,.16) if far else Vector3(3.96,-2.25,4.46)
	var contact:=Vector3(-2.26,-2.18,2.31) if far else Vector3(2.79,-2.06,2.70)
	var cut:=lifted.lerp(contact,sweep)
	cut.z+=clampf(float(r.lift)*.89,-.46,.61)*sweep
	cut.z+=(.45 if far else -.43)*v.z
	var delta:=(cut-rest)*weight
	p["sickle_"+hand]=delta.x-(float(p.thorax)+float(p.body[0]))*weight
	p["hook_"+hand]=delta.y-delta.x
	p["blade_"+hand]=delta.z-delta.y
	p["barb_"+hand]=0.


static func impact(r:Dictionary,second:bool)->Vector2:
	if second:
		for tile in r.tiles:
			if tile[5]==1:return Vector2(tile[0]*20+10,tile[1]*20+10)
	return Vector2(r.x,r.y)


static func tip(sk,n:int,second:bool,high:bool)->Vector2:
	var pixel:=Vector2(246.,31.) if high else Vector2(100.,174.)
	if n==3:pixel=Vector2(518.,408.) if second else Vector2(25.,409.)
	return (pixel-sk.center)*sk.unit


# Apply the stone contact in render space. The same hand can hit a low
# outcrop or a high lintel. Rotate the chain about its joints, preserving
# all segment lengths and fading back to the authored follow-through.
static func align_blades(sk,bones:Array[Transform2D],s:Dictionary,center:Vector2)->void:
	var r:Dictionary=s.crush
	for far in [false,true]:
		var time:float=r.clock-r.hit-(r.follow if far else 0.)
		if time<=-.128 or time>=.146:continue
		var blend:=smoothstep(-.128,-.006,time)*(1.-smoothstep(.026,.146,time))
		var hand:="_r" if far else "_l"
		var blade:int=sk.bones.find("blade"+hand)
		var elbow:int=sk.parent[blade]
		var shoulder:int=sk.parent[elbow]
		var joints:=[blade,elbow,shoulder]
		var target:=center+impact(r,far)-Vector2(s.x,s.height)
		var end:Vector2=bones[blade]*tip(sk,3,far,false)
		var pivots:=PackedVector2Array()
		for k in joints:pivots.append(bones[k]*sk.pivot[k])
		var bends:=Vector3.ZERO
		for step in 7:
			for i in 3:
				var a:=pivots[i]
				var delta:=clampf((end-a).angle_to(target-a),-.52,.52)
				bends[i]+=delta
				end=a+(end-a).rotated(delta)
				for j in i:pivots[j]=a+(pivots[j]-a).rotated(delta)
			if end.distance_squared_to(target)<.24:break
		var turn:=Transform2D.IDENTITY
		for i in [2,1,0]:
			var id:int=joints[i]
			var axis:Vector2=turn*bones[id]*sk.pivot[id]
			turn=Transform2D(bends[i]*blend,axis).translated_local(-axis)*turn
			bones[id]=turn*bones[id]
		var barb:int=sk.bones.find("barb"+hand)
		bones[barb]=turn*bones[barb]


static func apply(n:int,p:Dictionary,s:Dictionary)->void:
	var r:Dictionary=s.crush
	var one:=phase(r)
	var two:=phase(r,true)
	var a:=one.x
	var hit:=one.y
	var recoil:=one.z
	var drive:=hit-.36*recoil
	var pull:=a-drive
	var lift:float=r.lift
	var angles:Dictionary={}
	var shift:=Vector2(4.*a-7.*drive,2.*a-lift*5.*hit)
	match n:
		1:
			angles={"spine":.18*pull,"stem":-.36*a+.49*hit,"bulb":-.5*pull,"jaw":-.44*a,
				"tongue":.31*pull,"tip":-.36*drive,"crown":-.24*pull}
		2:
			shift=Vector2(7.*a-11.*drive,4.*a-5.*drive)
			angles={"shell":.19*pull,"neck":-.18*a+.37*hit,"jaw":-.22*a+.08*recoil}
		3:
			var brace:=maxf(a,two.x)
			var twist:=hit-two.y
			shift=Vector2(3.*brace-9.*maxf(hit,two.y),2.*brace-2.*twist)
			p.body[0]=.071*twist
			p.thorax=.135*a-.24*twist
			p.neck=-.085*a+.19*twist
			_blade(p,r,false)
			_blade(p,r,true)
			angles={"crown":-.18*twist,"hem_l":-.23*brace+.31*twist,"hem_r":.24*brace+.34*twist,
				"wing_l":-.33*twist,"wing_r":.31*twist,"tail":.25*brace-.32*twist}
		4:
			shift=Vector2(8.*a-12.*drive,4.*a-6.*drive)
			angles={"chest":.22*pull,"neck":-.17*pull,"jaw":-.26*hit,"crown":-.24*pull,
				"bough_l":.31*drive,"bough_r":-.23*drive,"fruit_l":.44*pull,"fruit_r":-.46*pull}
		5:
			angles={"spine":.29*pull,"coil":-.34*pull,"neck":.29*pull,"jaw":-.32*hit,
				"face":-.21*pull+.14*lift,"tail":.37*pull,"horn":.12*drive}
		6:
			angles={"body":.13*pull,"shell":-.18*pull,"neck":-.32*pull,"jaw":-.27*hit,
				"bow":.34*drive,"mast":.26*pull,"pennant":-.44*drive}
		7:
			shift=Vector2(-6.*drive,-14.*a-5.*drive-6.*lift*hit)
			angles={"rim_l":.41*pull,"rim_r":-.41*pull,"whip_l":.71*pull,"whip_r":-.72*pull,
				"curl_l":-.43*hit,"curl_r":.44*hit,"train":.31*drive}
		8:
			# Set the rear hooves, tuck the chin, drive horizontally with
			# the brow lowered, then lever the rack up out of the stone.
			var dip:float=smoothstep(0.,r.hit-.132,r.clock)*(1.-smoothstep(.031,.169,r.clock-r.hit))
			var lift_out:=clampf(lift,.0,1.)*hit
			# For a low ceiling roll the tines upwards instead of butting air.
			var rear:=smoothstep(.54,.96,lift)*hit
			dip*=1.-rear
			shift=Vector2(7.*a-14.*hit+3.*recoil,4.*dip-8.*lift_out-3.*recoil-14.*rear)
			angles={"body":-.115*dip+.081*recoil,"neck":-.68*dip+.24*lift_out+.23*recoil+.26*rear,
				"face":-.21*dip+.17*recoil,"antler":-.53*dip+.24*lift_out+.12*recoil-.37*rear,
				"horn":-.08*dip+.18*recoil,"ear":-.34*a+.21*drive,
				"tail":-.4*a+.31*drive,"tassel":.32*pull,"tip":.35*drive}
			# The rear of the mane lies across the saddle. Compensate the
			# neck at this joint so the coat does not pull the flank up.
			var neck:float=angles.neck
			var root:=Vector2(-20.,-100.)*(125./669.)
			var drift:Vector2=(root.rotated(-neck)-root)*.77
			p.mane=[p.mane-neck+.095*a-.075*drive,drift.x,drift.y]
		9:
			shift=Vector2(8.*a-14.*drive,4.*a-5.*hit)
			angles={"body":.17*pull,"chin":-.39*a-.09*hit,"fin":.51*pull,"tail":-.4*pull,
				"fluke":-.34*drive,"town":-.11*pull}
		10:
			angles={"wing_l":-.54*pull,"wing_r":.54*pull,"fan_l":.34*drive,"fan_r":-.34*drive,
				"cusp_l":.29*pull,"cusp_r":-.29*pull,"gown":.24*pull}
		11,111:
			var wolf:=one if n==11 else two
			shift=Vector2(5.*wolf.x-13.*wolf.y,3.*wolf.x-7.*wolf.y)
			angles={"body":.21*(wolf.x-wolf.y),"muzzle":-.38*wolf.x+.16*wolf.y,
				"flow":.48*wolf.x,"mane":-.32*wolf.y,"fire":.37*wolf.y}
		12:
			angles={"back":.26*pull,"upper":.24*pull,"fore":-.33*pull,"oar":-.86*pull,
				"lantern":.82*pull,"cloak":.24*drive,"skull":-.12*pull}
		13:
			shift=Vector2(5.*a-14.*drive,-7.*a+10.*drive)
			angles={"wing":.52*pull,"quills":.24*pull,"talon":.64*pull,"claws":-.4*pull,
				"talon_far":.28*pull,"ribbon":-.46*drive}
		15:
			shift=Vector2(7.*a-10.*maxf(hit,two.y),-5.*maxf(a,two.x)+6.*maxf(hit,two.y))
			angles={"body":.14*pull,"far":1.05*a+.67*hit,"hammer":.38*a+.12*hit,"arm":-.89*two.x+1.35*two.y,
				"piston":.44*two.x+.21*two.y,"anvil":-.33*two.x-.18*two.y,"smoke":-.36*drive}
		16:
			angles={"housing":-.24*pull,"swing":-1.37*pull,"ruby":.23*pull,
				"moon":.81*pull,"sun":-.81*pull,"banner_l":-.33*drive,"banner_r":.23*hit}
	for bone in angles:
		if p[bone] is Array:p[bone][0]+=angles[bone]
		else:p[bone]+=angles[bone]
	p.body[1]+=shift.x
	p.body[2]+=shift.y
