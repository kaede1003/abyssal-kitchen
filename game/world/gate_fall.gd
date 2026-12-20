extends RefCounted
## Final poses of the sixteen vault residents. Distances use cave pixels,
## except for joint offsets which use the same 128×112 atlas as WardenRig.
const Rig=preload("res://game/world/warden_rig.gd")


static func arc(start:float,end:float,u:float)->float:
	return sin(PI*clampf((u-start)/(end-start),0.,1.))


static func path(e:Dictionary,u:float)->Vector2:
	var land:=smoothstep(.23,e.burst,u)
	var recoil:=arc(.0,.22,u)
	var after:=smoothstep(e.burst,.85,u)
	var drop:float=e.drop
	var face:float=e.face
	var offset:=Vector2.ZERO
	match e.code:
		1:offset=Vector2(-6*recoil,drop*land-10*arc(.23,.48,u))
		2:offset=Vector2(-45*smoothstep(.0,.51,u),drop*land-21*arc(.03,.48,u)-6*arc(.48,.64,u))
		3:offset=Vector2(3*sin(u*86)*arc(.15,.5,u),drop*land-5*recoil+25*after)
		4:offset=Vector2(9*arc(.02,.42,u),drop*land-16*arc(.1,.48,u)-9*arc(.48,.71,u))
		5:offset=Vector2(-12*arc(.05,.43,u)+14*land,drop*land-19*arc(.07,.49,u))
		6:offset=Vector2(19*arc(.0,.47,u)-24*after,drop*land-11*arc(.04,.48,u)+13*after)
		7:offset=Vector2(15*sin(8*u)*smoothstep(.04,.58,u),6*recoil-38*smoothstep(.13,.61,u)-19*after)
		8:offset=Vector2(-15*recoil-8*land,drop*land-18*arc(.04,.42,u))
		9:
			var breach:=arc(.11,.58,u)
			offset=Vector2(36*breach-12*after,drop*land*land-31*breach+38*after)
		10:offset=Vector2(15*sin(11*u)*arc(.01,.75,u),-19*arc(.03,.54,u)+drop*after)
		11:offset=Vector2(2*recoil,-11*arc(.13,.59,u)-6*after)
		12:offset=Vector2(23*smoothstep(.05,.73,u),drop*land-7*arc(.12,.49,u)+24*after)
		13:offset=Vector2(-20*arc(.07,.47,u)+27*land,drop*land-32*arc(.06,.48,u)-7*arc(.48,.61,u))
		14:
			var boot:=arc(.13,.58,u)
			offset=Vector2(-16*recoil+18*boot-5*after,drop*land*land-14*boot-7*arc(.58,.72,u))
		15:offset=Vector2(3*sin(104*u)*arc(.09,.58,u),drop*land-9*arc(.37,.58,u))
		16:offset=Vector2(0,9*arc(.0,.24,u)-24*smoothstep(.14,.58,u))
	offset.x*=face
	return e.p+offset


static func body(e:Dictionary,p:Vector2,u:float)->Transform2D:
	var anticipation:=arc(.06,e.burst,u)
	var release:=smoothstep(e.burst-.08,e.burst+.12,u)
	var slam:=arc(e.burst-.03,e.burst+.11,u)
	var settle:=smoothstep(.04,e.burst,u)
	var late:=smoothstep(e.burst,.92,u)
	var v:=Vector2.ONE
	var a:=0.
	match e.code:
		1:v=Vector2(1.+.13*anticipation+.19*slam-.37*late,1.+.10*anticipation-.35*release)
		2:a=-PI*1.17*settle+.31*arc(.48,.68,u)
		3:
			a=.18*anticipation-.21*release
			v.y-=.28*release
		4:
			v=Vector2(1.-.1*anticipation+.24*slam,1.+.12*anticipation-.31*slam-.14*release)
			a=.09*sin(26*u)*anticipation
		5:a=-.42*anticipation+.31*release
		6:a=.28*anticipation-.23*release
		7:v=Vector2(1.+.11*anticipation-.53*release,1.-.17*anticipation+.09*release)
		8:
			a=-.13*anticipation+.25*release
			v.y-=.24*release
		9:a=-.49*arc(.08,.39,u)+.59*arc(.34,.68,u)
		10:a=.29*sin(9*u)*anticipation
		11:a=.14*anticipation
		12:a=.17*sin(16*u)*anticipation+.34*late
		13:
			a=-.22*anticipation+.56*arc(.29,.57,u)
			v.y-=.26*release
		15:v=Vector2(1.+.13*anticipation+.06*slam,1.-.22*anticipation-.23*release)
		16:
			a=.56*arc(.05,.23,u)-TAU*smoothstep(.2,.58,u)+.52*late
			v*=1.-.23*arc(.29,.60,u)
	var initial:float=(.017*sin(e.clock*2.9+e.code)-e.power*.036+e.hit*.065)*e.face
	var angle:float=e.face*a+initial*(1.-smoothstep(.0,.11,u))
	if e.code==2:
		# Continue rolling from the real impact pose, including a hit
		# midway through the live curled-shell attack.
		angle+=e.roll+(wrapf(-e.roll,-PI,PI))*settle
	var scale:=1.19 if e.code in [7,8,10,13,16] else 1.12
	return Transform2D(angle,Vector2(-e.face*scale,scale)*v,0.,p)


static func joint(e:Dictionary,key:String,anchor:Vector2,u:float)->Transform2D:
	var side:=1. if anchor.x>=0. else -1.
	var ready:=arc(.075,e.burst,u)
	var beat:=smoothstep(.025,e.burst,u)
	var pop:=smoothstep(e.burst-.03,e.burst+.13,u)
	var fall:=smoothstep(e.burst,.89,u)
	var air:=arc(e.burst-.02,.86,u)
	var carry:=1.-smoothstep(.0,.15,u)
	var q:float=e.power*carry
	var hit:float=e.hit*carry
	var a:=Rig._angle(key,side,e.clock,e.power,e.hit)*carry
	var v:=Vector2.ONE
	var j:=Vector2.ZERO
	# Preserve the exact wind-up offsets of the live cutout on frame zero.
	match key:
		"jaw":j.y=3*q+4*hit
		"crown","furnace":j.y=-3*q+2*hit
		"canopy":j.y=-3*q+1.5*sin(e.clock*4.3)*carry
		"antler":j.y=-2.5*q
		"wing","fin":
			if key=="wing":j.y=-2.5*q
			v.x+=(.13*sin(7.2*e.clock-(1.25 if key=="fin" else 0.))-.13)*carry+.08*q
		"paw","claw","sickle":j.x=side*(q*2.2+hit*4.4)
		"twin":j.x=-q*4.5
	match e.code:
		1:
			if key=="crown":
				j.y-=7*ready+31*fall
				a+=sin(u*33)*.16*ready+.3*fall
			if key=="jaw":
				j.y+=11*ready
				a+=.19*ready-.28*pop
		2:
			if key=="neck":j+=Vector2(22,-4)*beat
			if key=="foot":a-=1.12*beat
			if key=="shell":
				a+=.12*ready+1.63*fall
				j+=Vector2(29*fall,35*air-5*fall)
		3:
			if key=="sickle":
				a+=side*(.67*ready-1.46*pop)
				j+=Vector2(side*42*fall,12*pop-24*air)
			if key=="jaw":a+=.11*sin(u*85)*ready
		4:
			if key=="paw":a+=side*(-.83*ready+.48*pop)
			if key=="crown":
				a-=.38*fall
				j+=Vector2(-12*fall,-38*air-16*fall)
			if key=="jaw":j.y+=6*ready
		5:
			if key=="neck":a+=.61*ready-.82*pop
			if key=="foot":j.y-=13*beat
			if key=="tail":a+=.72*sin(u*18)*arc(.09,.72,u)
		6:
			if key=="neck":j+=Vector2(17,-10)*beat
			if key=="tail":a-=.95*beat
			if key=="shell":
				a-=TAU*1.22*fall
				j+=Vector2(42*fall,-54*air+11*fall)
		7:
			if key=="canopy":
				v+=Vector2(.16*ready,-.24*ready+.21*pop)
				j.y+=12*ready-13*pop
			if key=="tail":a+=side*(.32*sin(29*u)*ready+.52*pop)
		8:
			if key=="ear":a+=side*(.23*ready+.91*pop)
			if key=="antler":
				var delayed:=smoothstep(.41+.055*side,.79+.055*side,u)
				a+=side*(-.14*ready+1.9*delayed)
				j+=Vector2(side*64*delayed,-32*sin(PI*delayed)+31*delayed)
		9:
			if key=="tail":a+=.7*sin(16*u)*arc(.05,.68,u)
			if key=="fin":a-=.69*arc(.16,.59,u)
			if key=="jaw":
				j.y+=6*ready
				a+=.36*ready-.17*pop
		10:
			if key in ["wing","fin"]:
				var upper:=key=="wing"
				var flex:=sin(41*u)*ready
				v.x*=1.+.29*flex-.48*arc(.31,.5,u)
				a+=side*(.26*flex+(.51 if upper else -.35)*pop)
				j+=Vector2(side*(61 if upper else 44),-57 if upper else 29)*fall
		11:
			var twin:=key=="twin"
			var orbit:=Vector2.from_angle(TAU*.64*fall)*Vector2(51,33)*arc(.28,.9,u)
			j+=orbit*(-1 if twin else 1)
			a+=(-1. if twin else 1.)*(.28*ready+.85*fall)
			if key=="antler":j+=Vector2(17*pop,-22*pop)
		12:
			if key=="raft":
				a-=.56*fall
				j+=Vector2(-34*fall,-20*fall-12*air)
			if key=="sickle":a+=1.48*pop
			if key=="paw":a-=.54*ready
		13:
			if key=="wing":
				a+=side*(sin(53*u)*.46*ready+.97*pop)
				j+=Vector2(side*51*fall,-21*air)
			if key=="tail":a-=side*(.58*ready-.49*pop)
		15:
			if key=="claw":
				j+=Vector2(side*37*fall,-15*air)
				a+=side*(-.6*ready+.72*pop)
			if key=="furnace":
				var blow:=smoothstep(.52,.85,u)
				a+=.48*blow
				j+=Vector2(-19*blow,9*ready-79*sin(blow*PI*.72)-15*blow)
		16:
			if key=="iris":
				a+=TAU*smoothstep(.15,.58,u)
				v*=1.+.27*pop-.82*fall
				j.y-=42*fall
	return Transform2D(a,v,0.,anchor+j)
