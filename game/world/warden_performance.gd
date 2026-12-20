extends RefCounted
## Poses are sampled by both the hit model and the renderer, including the
## instant of a kill. The first motion is slow. Weight changes direction
## before contact and loose parts follow the leading joint into recovery.
const Stride=preload("res://game/world/warden_stride.gd")


## Work in simulation seconds relative to contact, including the last
## fraction of the wind-up. Lane damage is resolved *on* the release
## frame. The hips start first, the weapon catches up, loose parts trail.
## Group simultaneous lanes and give later volleys smaller separate beats.
static func cues(m:Dictionary,s:Dictionary,progress:float)->void:
	if m.state not in ["charge","strike","resonance"] or s.has("combo") or s.has("carapace") or s.has("crush"):return
	var special:bool=m.state=="resonance"
	var duration:=maxf(.01,m.get("duration",1.))
	var age:float=float(m.window)-m.timer if m.state=="strike" else -duration*(1.-progress)
	var first:=0.
	var accents:=Vector3.ZERO
	var latest:=-1.
	var volley:float=0.
	if special:
		age=.33-float(m.timer)
		duration=maxf(.1,duration-.33)
		s.open=1.-smoothstep(0.,.87,1.+age/duration)
	else:
		var lanes:Array=m.get("lanes",[])
		if not lanes.is_empty():
			first=lanes[0].delay
			for lane in lanes:first=minf(first,lane.delay)
			for lane in lanes:
				var delay:float=lane.delay-first
				if delay<.145:continue
				var dt:float=age-lane.delay
				if dt<-.14 or dt>.31:continue
				var a:=smoothstep(-.14,-.072,dt)*(1.-smoothstep(-.072,.0,dt))
				var b:=smoothstep(-.072,.0,dt)*(1.-smoothstep(.028,.214,dt))
				var c:=smoothstep(.06,.19,dt)*(1.-smoothstep(.19,.31,dt))
				accents=accents.max(Vector3(a,b,c))
				if dt>=0. and delay>latest:
					latest=delay
					volley=signf(cos(delay*9.))*b
	var impact_time:=age-first
	var u:=clampf(1.+impact_time/(duration+first),0.,1.)
	var cast:=smoothstep(.03,.79,u)
	var drop:=smoothstep(-.175,-.018,impact_time)
	var release:=smoothstep(-.128,0.,impact_time)
	var recover:=smoothstep(.04,.285,impact_time)
	var after:=smoothstep(.076,.205,impact_time)*(1.-smoothstep(.205,.348,impact_time))
	var drive:=cast*(1.-drop)
	var load:=cast*(1.-release)
	var impact:=release*(1.-recover)
	var lag:=smoothstep(.22,.89,u)*(1.-smoothstep(-.067,.079,impact_time))
	var follow:=smoothstep(-.049,.076,impact_time)*(1.-smoothstep(.093,.326,impact_time))
	var reach:=drop*(1.-smoothstep(.031,.257,impact_time))
	var echo:=.47 if m.has("storm") else .56
	s.q=maxf(load,echo*accents.x)
	s.hit=maxf(impact,echo*accents.y)
	s.beat={"load":s.q,"impact":s.hit,"age":age,
		"lag":lag+.43*accents.x,"wind":drive+.39*accents.x,
		"lead":reach+.44*accents.y,"follow":maxf(follow,echo*accents.y),
		"return":maxf(after,.52*accents.z),"volley":volley,
		"alt":m.has("tactic") or m.get("hunt_move","")!="",
		"storm":m.has("storm") or special,"side":float(m.get("flow",1))}


## x/y in local pixels (left is forward), roll in radians. The second
## wolf takes the weight a beat later. Floating and swimming species lift
## against their strokes. A planted animal lowers its hips instead.
const WEIGHT:={
	1: [Vector3(4,4,.095),Vector3(-7,-1,-.124),Vector3(1,-2,.042)],
	3: [Vector3(6,6,.141),Vector3(-11,3,-.16),Vector3(2,-2,.062)],
	4: [Vector3(2,4,.028),Vector3(-5,4,-.081),Vector3(1,-3,.035)],
	5: [Vector3(7,5,.12),Vector3(-10,-6,-.16),Vector3(3,1,.058)],
	6: [Vector3(3,4,.105),Vector3(-7,-3,-.128),Vector3(2,2,.039)],
	7: [Vector3(4,-6,-.083),Vector3(-6,10,.109),Vector3(1,-4,-.047)],
	8: [Vector3(6,3,.052),Vector3(-9,4,-.112),Vector3(1,-3,.042)],
	9: [Vector3(2,5,-.052),Vector3(-4,-4,.064),Vector3(1,2,-.036)],
	10:[Vector3(4,7,.124),Vector3(-7,-10,-.145),Vector3(2,3,.057)],
	11:[Vector3(4,3,.046),Vector3(-7,-2,-.058),Vector3(1,2,.043)],
	111:[Vector3(3,3,.085),Vector3(-6,-1,-.067),Vector3(1,1,.052)],
	12:[Vector3(4,2,.085),Vector3(-5,3,-.11),Vector3(2,-1,.053)],
	13:[Vector3(3,-5,.086),Vector3(-6,8,-.09),Vector3(1,-3,.04)],
	15:[Vector3(3,3,.04),Vector3(-4,6,-.078),Vector3(2,-2,.04)],
	16:[Vector3(5,-5,.107),Vector3(-8,7,-.121),Vector3(2,-3,.039)]
}


static func _transfer(no:int,p:Dictionary,b:Dictionary)->void:
	if not WEIGHT.has(no):return
	var track:Array=WEIGHT[no]
	var wind:float=b.wind
	var lead:float=b.lead
	if no==111:
		wind=b.lag
		lead=b.follow
	var shift:Vector3=track[0]*wind+track[1]*lead+track[2]*float(b["return"])
	# Torsion switches direction on the answering stroke.
	shift.z+=.043*float(b.volley)*float(b.side)
	p.body[0]+=shift.z
	p.body[1]+=shift.x
	p.body[2]+=shift.y


## The free hand swings about the *moving* shoulder, not the body's
## centre. A chest turn leads the arm. The boughs catch up after the fist
## has already struck, then recoil in the opposite direction.
static func _orchard(p:Dictionary,b:Dictionary)->void:
	var a:float=b.load
	var h:float=b.impact
	var wind:float=b.wind
	var lead:float=b.lead
	var tail:float=b.follow
	var rebound:float=b["return"]
	var lag:float=b.lag
	var tuck:=sin(PI*a)*(1.-h)
	var lift:=smoothstep(.26,1.,wind)
	var drive:=maxf(lead,tail)
	var emphasis:=smoothstep(0.,.33,maxf(maxf(a,drive),rebound))
	var planted:float=clampf(a-h,-1.,1.)
	var body:Array=p.body
	body[0]=lerpf(body[0],.128*wind-.124*lead+.061*rebound,emphasis)
	body[1]=lerpf(body[1],6.4*wind-10.2*lead-2.4*tail+2.8*rebound,emphasis)
	body[2]=lerpf(body[2],4.5*tuck-4.7*lift+5.7*lead+3.3*tail-3.4*rebound,emphasis)
	var chest:Array=p.chest
	chest[0]=lerpf(chest[0],.23*wind-.153*lead-.054*tail+.06*rebound,emphasis)
	chest[2]=lerpf(chest[2],-2.8*lift+1.8*lead,emphasis)
	var angles:={"neck":-.11*wind+.14*lead-.13*tail,"jaw":-.29*lag+.09*tail,
		"crown":-.16*lag+.21*h-.18*rebound,
		"bough_l":-.29*lag+.23*tail-.12*rebound,"bough_r":.24*lag-.25*tail+.17*rebound,
		"fruit_l":.31*planted+.16*lag+.21*rebound,"fruit_r":-.39*lag+.44*tail-.22*rebound}
	for key in angles:p[key]=lerpf(p[key],angles[key],emphasis)

static func apply(no:int,p:Dictionary,s:Dictionary,t:float)->void:
	if not s.has("beat"):return
	var b:Dictionary=s.beat
	if no==4:
		_orchard(p,b)
		return
	_transfer(no,p,b)
	var a:float=b.load
	var h:float=b.impact
	var z:float=b.lag
	var force:=a-h
	var whip:float=z-b.follow*.8+.18*b["return"]
	var twist:=1. if not b.alt else -1.
	var surge:=0.
	if b.storm and b.age>=0.:
		surge=sin(b.age*TAU*2.8)*smoothstep(0.,.18,b.age)*(1.-smoothstep(.83,1.34,b.age))
	var angles:Dictionary
	match no:
		1:
			p.body[1]+=5.*a-9.*h
			angles={"spine":.16*force,"crown":-.21*whip,"jaw":-.21*z+.09*h,
				"stem":twist*.36*force,"bulb":.49*whip,"tongue":.32*a-.18*h,"tip":-.46*whip}
		3:
			angles={"thorax":.18*force,"neck":-.15*force,"crown":.22*whip,
				"sickle_l":-.61*a+.48*h,"sickle_r":.56*z-.49*h,
				"hook_l":.39*force,"hook_r":-.33*whip,"blade_l":-.4*force,"blade_r":.42*whip,
				"wing_l":.31*force,"wing_r":-.34*whip,"tail":.37*whip}
		5:
			angles={"spine":-.16*force,"coil":.24*force,"neck":.21*force,
				"throat":-.12*whip,"jaw":-.23*z,"antler":-.17*whip,"loop":-.49*whip,"crest":.29*force}
		6:
			p.body[1]+=6.*force
			angles={"shell":twist*.14*force,"neck":-.24*force,"jaw":-.19*z,
				"mast":.24*whip,"stern":-.17*force,"pennant":.38*whip,"sail":-.26*force}
		7:
			p.body[2]+=7.*a-9.*h+surge*3.
			var jet:=whip*(1.55 if b.storm else 1.)+.31*surge
			angles={"rim_l":-.28*jet,"rim_r":.28*jet,"tail_l":-.38*force,"tail_r":.38*force,
				"whip_l":.53*jet,"whip_r":-.53*jet,"curl_l":.41*z,"curl_r":-.41*z}
		8:
			angles={"neck":.32*twist*force,"face":.16*whip,"ear":-.47*z,"tail":.38*force,"tassel":.43*whip}
		9:
			p.body[1]+=7.*force
			angles={"chin":-.29*z+.07*h,"brow":.11*a,"tail":-.34*force,"fluke":-.34*whip,
				"fin":.37*whip,"fin_tip":.32*force,"far":-.44*force,"town":-.11*whip}
		10:
			var spread:float=.28*force*(1.56 if b.storm else 1.)-.13*surge
			angles={"wing_l":-spread,"wing_r":spread,"cusp_l":-.29*whip,"cusp_r":.29*whip,
				"fan_l":.24*force,"fan_r":-.24*force,"royal":-.24*force,"silk":.29*whip}
		11,111:
			var sign_body:=1. if no==11 else -1.
			angles={"mane":-.32*force,"muzzle":.26*z,"flow":sign_body*.47*whip,"fire":.37*force}
		12:
			p.body[1]+=4.*a-5.*h
			angles={"back":.21*force,"upper":.24*force,"fore":-.32*force,"oar":-.47*force,
				"lantern":.48*whip,"cloak":.23*whip,"skull":-.22*whip}
		13:
			angles={"wing":-.45*force,"far":.43*force,"talon":.36*force,"talon_far":.29*whip,
				"bill":-.16*z,"claws":-.33*force,"quills":-.27*whip}
		15:
			# Counter-rotate the piston. The other arm stays at the hip
			# until the last wind-up beat, then drives the second hammer.
			p.body[1]+=7.*a-8.*h
			p.body[2]+=6.*h-4.*a
			p.arm[2]-=7.*a
			angles={"body":.104*force,"arm":-.76*a+.14*h,"piston":.34*whip,
				"anvil":-.32*force,"far":(.94 if b.alt else .54)*z-.14*h,
				"hammer":.38*a-.22*h,"kettle":.13*whip,"smoke":-.31*whip}
		16:
			var torque:=.59*force+.27*surge
			p.moon[1]-=6.*a
			p.sun[1]+=6.*a
			angles={"housing":-.28*force,"swing":torque,"ruby":-.31*whip,
				"sun":.68*force,"moon":-.68*force,"banner_l":.29*whip,"banner_r":-.22*force}
	for bone in angles:Stride._bend(p,bone,angles[bone])
