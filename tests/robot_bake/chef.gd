extends "res://tests/robot_bake/pixel.gd"
## Chef automaton. All anchors are shared by the modular shell, crown and feelers.
const COLORS = {
	"glass0":"080e22","glass1":"0c1d37","glass2":"113451","glass3":"11556b","glass4":"257d8c","glass5":"58aec0","glass6":"a5eef2",
	"led0":"116573","led1":"179698","led2":"22dabe","led3":"75ffdc","led4":"ddfff2",
	"e0":"5b4153","e1":"826173","e2":"a18b8c","e3":"cfb091","e4":"efcca2","e5":"ffeac1","e6":"fff8dc",
	"cu0":"432336","cu1":"723439","cu2":"a95136","cu3":"cb723e","cu4":"ef9851","cu5":"ffc66e","cu6":"ffe8a9"
}
var hat := "fold"
var sensor := "auto"
var mood := "open"
var hue := "citrus"
var seconds := 0.0
var spinning:=false
var crown_rate:=TAU

const STRIDE_HALF := 17.5
const STANCE_FRAC := 0.44
const SWING_LIFT := 10.5

func walk_foot(u: float) -> Vector3:
	# Exact C0-continuous 2-step gait around shared centerline (x = +1.0):
	# - Stance [0.0, STANCE_FRAC): constant backward ground velocity -> 0% foot-sliding!
	# - Swing  [STANCE_FRAC, 1.0): smoothstep forward sweep + parabolic knee lift + ankle roll
	var p := fposmod(u, 1.0)
	var fx := 0.0
	var fy := 64.0
	var pitch := 0.0
	if p < STANCE_FRAC:
		var s := p / STANCE_FRAC
		fx = lerpf(STRIDE_HALF, -STRIDE_HALF, s)
		fy = 64.0
		if s < 0.16:
			pitch = lerpf(-0.22, 0.0, s / 0.16)
		elif s > 0.78:
			pitch = lerpf(0.0, 0.28, (s - 0.78) / 0.22)
		else:
			pitch = 0.0
	else:
		var w := (p - STANCE_FRAC) / (1.0 - STANCE_FRAC)
		var ease_w := w * w * (3.0 - 2.0 * w)
		fx = lerpf(-STRIDE_HALF, STRIDE_HALF, ease_w)
		fy = 64.0 - pow(sin(w * PI), 0.85) * SWING_LIFT
		if w < 0.22:
			pitch = lerpf(0.28, 0.34, w / 0.22)
		elif w < 0.74:
			pitch = lerpf(0.34, -0.06, (w - 0.22) / 0.52)
		else:
			pitch = lerpf(-0.06, -0.22, (w - 0.74) / 0.26)
	return Vector3(1.0 + fx, fy, pitch)


func draw_pose(mode:String, t:float):
	palette(INK)
	palette(COLORS)
	apply_hue()
	seconds=t
	var beat:=t*TAU
	var swing:=sin(beat)
	var bob := swing * 1.15
	begin(61,36)
	match mode:
		"front":
			begin(0,0,0,true)
			tether(-25,25,0.0)
			end()
			leg(-6,39+bob,-8,64,false,true)
			leg(6,39+bob,8,64,false,false)
			begin(0,bob)
			pack(11,25,true)
			body(false)
			arm(12,23,20,29,26,19,-1,true)
			head(false,0.035*swing)
			drill(-20,34,-0.91+0.03*swing,true)
			arm(-12,23,-17,30,-20,34,1)
			end()
		"walk":
			# Symmetrical, ground-pinned 2-step run/walk cycle with 2-bone knee IK,
			# smooth double-frequency bob (highest at passing, lowest at weight contact),
			# purposeful forward lean, and opposing arm/drill inertia.
			var f_far := walk_foot(t + 0.5)
			var f_near := walk_foot(t)
			var double_beat := beat * 2.0
			var w_bob := -1.1 - 2.2 * cos(double_beat - 0.32)
			var lean := 0.075 + 0.024 * sin(double_beat)
			var drive := sin(beat)
			tether(-26, 26.5 + w_bob * 0.7, sin(beat - 0.8) * 1.4)
			leg_ik(2.0, 38.0 + w_bob, f_far.x, f_far.y, true, false, f_far.z)
			leg_ik(-2.0, 38.0 + w_bob, f_near.x, f_near.y, false, false, f_near.z)
			begin(1.2, w_bob, lean)
			pack(-16, 25, false)
			arm(9, 23, 13.0 - 4.5 * drive, 29.5 + 1.2 * absf(drive), 18.0 - 7.5 * drive, 34.0 - 2.5 * drive, -1)
			body(true)
			head(true, -lean * 0.72 + 0.032 * sin(double_beat - 0.75))
			var hand := Vector2(9.5 + 3.8 * drive, 34.5 + 1.4 * sin(double_beat - 0.5))
			drill(hand.x, hand.y, 0.14 + 0.055 * sin(beat - 0.35))
			arm(-7, 23, -5.5 + 2.0 * drive, 32.0 + 0.8 * drive, hand.x, hand.y, 1)
			end()
		"stand":
			var breath := sin(beat) * 1.15
			tether(-26, 27.0 + breath * 0.5, breath * 0.4)
			leg_ik(4.0, 39.0 + breath, 7.0, 64.0, true, false, 0.0)
			leg_ik(-4.0, 39.0 + breath, -6.0, 64.0, false, false, 0.0)
			begin(0.0, breath)
			pack(-16, 25, false)
			arm(9, 23, 13.0, 30.0 + breath * 0.4, 17.5, 35.0 + breath * 0.5, -1)
			body(true)
			head(true, -0.025 * swing)
			var hand := Vector2(9.0 + 1.2 * swing, 35.0 + breath * 0.6)
			drill(hand.x, hand.y, 0.58 + 0.045 * swing)
			arm(-7, 23, -5.0, 33.0, hand.x, hand.y, 1)
			end()
		"jump":
			var lift := sin(beat) * 1.4
			tether(-26, 19.0 + lift * 0.6, lift)
			leg_ik(3.0, 38.0 + lift * 0.4, 14.5, 51.5 + lift, true, false, 0.24)
			leg_ik(-3.0, 38.5 + lift * 0.4, -14.5, 61.0 - lift, false, false, 0.36)
			begin(0.5, -1.5 + lift * 0.5, -0.05)
			pack(-17, 23, false)
			arm(10, 23, 20.5, 20.0 - lift * 0.6, 27.0, 11.5 - lift, -1, true)
			body(true)
			head(true, -0.08 + 0.03 * swing)
			var x := -16.5 + 1.8 * swing
			drill(x, 35.0 + lift * 0.5, 0.16 + 0.08 * swing, true)
			arm(-8, 23, -13.0, 31.0, x, 35.0 + lift * 0.5, 1)
			end()
		"rope":
			var rope_x:=23
			l("k",[rope_x,-31,rope_x,2,rope_x-1,18,rope_x+1,40,rope_x,66],5)
			l("g2",[rope_x,-31,rope_x,2,rope_x-1,18,rope_x+1,40,rope_x,66],3)
			l("g5",[rope_x-1,-31,rope_x-1,2,rope_x-2,18,rope_x,40,rope_x-1,66])
			for j in range(14):
				var yy:=roundi(fposmod(t*14,7))-30+j*7
				l("g0",[rope_x-1,yy,rope_x+1,yy+2])
				dot("g6",rope_x-1,yy+2)
			leg_ik(4,38,12,57+swing*5,true,false,0.18)
			leg_ik(-5,38,-6,59-swing*5,false,false,0.22)
			pack(-17,24,false)
			arm(10,23,17,18,rope_x,11-8*swing,-1)
			body(true)
			head(true,-0.12)
			arm(-7,23,6,26,rope_x,21+8*swing,1)
			o("g0",23,40,4,5,"k")
			o("d1",23,40,3,4)
			b("g4",22,37,3,4)
			l("d0",[11,38,18,42,23,44],3)
			l("g4",[11,38,18,42,23,44])
		"dig":
			mood="focus"
			spinning=true
			var push:=1.4*sin(beat*2.0)
			tether(-25,29,2.0)
			leg_ik(4,39,14.5,64,true,false,0.0)
			leg_ik(-4,39,-14.5,64,false,false,0.0)
			begin(2.0+push,2.5,0.07)
			pack(-15,24,false)
			arm(9,23,15,31,26,30,-1)
			body(true)
			head(true,0.1+0.02*push)
			var hand:=Vector2(11.0+push,31.0)
			drill(hand.x,hand.y,-0.01)
			arm(-8,23,-1,31,hand.x,hand.y,1)
			end()
			for j in 7:
				var phase:=fposmod(t*2+j*0.357,1.0)
				var xx:=52+roundi(cos(j*7)*phase*10)
				var yy:=30+roundi((j%2*2-1)*phase*14)
				if j%3==0:
					b("d4",xx,yy,3,2)
					dot("d6",xx,yy)
				else:
					dot("g5",xx,yy)
					dot("w",xx,yy-1)
			spark(roundi(51+push),29,"g5",2+roundi(absf(push)))
		"cook":
			mood="happy"
			var cook_bob := sin(beat * 2.0) * 1.15
			leg_ik(4,39+cook_bob,9,64,true,false,0.0)
			leg_ik(-4,39+cook_bob,-8,64,false,false,0.0)
			begin(-5,cook_bob,0.03*sin(beat))
			arm(9,23,13,27,19,22,-1)
			body(true)
			apron()
			head(true,0.04+0.065*swing)
			var pan:=Vector2(8+2.2*swing,32-2.2*swing)
			stir(pan.x,pan.y,t)
			arm(-8,23,-3,31,pan.x,pan.y,1)
			end()
		"serve":
			mood="wink"
			var serve_bob := swing * 1.0
			leg(-6,39+serve_bob,-7,64,false,true)
			leg(6,39+serve_bob,9,64,false,false)
			begin(-6,serve_bob)
			body(false)
			apron()
			arm(-12,23,-19,32,-11,36,1)
			arm(12,23,21,31,31,23,-1)
			head(false,-0.05+0.04*swing)
			plate(40,19,t)
			end()
	end()

func apron():
	p("e3",[-7,34,8,33,9,42,10,48,1,50,-9,48,-7,43],"l1")
	p("e5",[-5,35,7,35,8,43,9,47,2,48,-7,46])
	p("e6",[-4,35,1,35,0,42,-6,45])
	l("e2",[-6,42,1,43,7,42])
	l("o3",[-7,46,0,47,8,46])
	b("l5",-2,39,6,3)
	b("cu1",-2,38,6,1)
	dot("g6",2,39)

func stir(x:float,y:float,t:float):
	var u:=fposmod(t,1.0)
	var lift:=maxf(0,4*u*(1-u))
	var tilt:=cos(u*TAU)*0.19-0.14
	begin(x,y,tilt)
	p("d1",[-2,-1,15,-3,15,1,-2,2],"k")
	l("d6",[-1,-1,13,-2])
	b("l3",1,-1,8,3)
	b("l5",1,-1,8,1)
	o("d3",29,-3,17,4,"k")
	p("d2",[12,-3,45,-3,42,3,37,7,26,8,19,6,15,2],"k")
	p("d3",[13,-2,42,-1,39,3,34,5,21,4,16,1])
	l("d6",[14,-3,18,-1,27,0,38,-1,44,-3])
	l("d5",[17,1,23,4,32,5])
	l("o2",[21,6,27,7,37,6])
	l("o5",[25,7,33,7])
	for i in 4:
		var phase:=u*PI*2+i
		var xx:=19+i*6+roundi(sin(phase)*1.5)
		var yy:=-5-roundi(lift*(12+i*5))
		begin(xx,yy,phase*0.45-0.8)
		match i:
			0:
				p("t3",[-4,-2,-2,-4,2,-4,4,-2,4,0,-4,0],"t0")
				l("t6",[-2,-3,1,-3])
				b("e5",-1,0,3,3)
			1:
				p("r3",[-5,0,-1,-4,3,-3,4,0,2,2,-2,3],"r0")
				l("r6",[-4,0,-1,-3,1,-3])
				l("m4",[2,-3,4,-5,6,-5])
			2:
				p("m4",[-4,2,-4,-1,-2,-3,3,-3,5,-5,4,0,1,2],"m1")
				l("m6",[-3,1,3,-2])
			3:
				p("o3",[-4,-2,0,-4,3,-2,4,1,0,3,-3,0],"l1")
				b("o6",-2,-2,3,2)
		end()
	for i in 12:
		var v:=fposmod(t+i*0.16,1.0)
		var xx:=roundi(16+i*2+sin(v*6)*2)
		var yy:=roundi(-2-v*(15+8*lift))
		if i%3==0:
			l("e4",[xx,yy,xx+1,yy-2,xx,yy-3])
		else:
			dot("g5" if i%2 else "r4",xx,yy)
	end()

func plate(x:float,y:float,t:float):
	begin(x,y)
	p("l2",[-17,0,17,0,15,3,-15,3],"k")
	l("g5",[-16,1,16,1])
	o("e4",0,-6,15,5,"k")
	p("t2",[-15,-6,14,-6,11,-2,6,0,-7,0,-12,-2],"k")
	l("t4",[-13,-5,-8,-3,7,-3,12,-5])
	l("e6",[-13,-6,-4,-5,4,-5,12,-6])
	o("g3",0,-8,12,3)
	for i in 4:
		var xx:=i*5-8
		o("o2",xx,-9,3,3,"r0")
		l("o6",[xx-2,-10,xx,-11,xx+2,-10])
	p("e5",[-7,-10,-9,-16,-6,-19,-2,-17,-1,-12,5,-12,6,-9],"l0")
	p("t4",[-10,-16,-10,-18,-6,-21,-3,-20,0,-17,0,-15],"t0")
	l("t6",[-9,-18,-6,-20,-4,-20])
	p("r4",[2,-10,5,-15,9,-13,8,-10],"r0")
	l("m4",[4,-14,5,-18,7,-17,9,-20,10,-16])
	b("g6",7,-12,3,2)
	for i in 3:
		var k:=fposmod(t+i*0.3,1.0)
		var xx:=roundi(-7+i*7+2*cos(k*TAU))
		var yy:=roundi(-21-k*10)
		l("e4",[xx,yy,xx+1,yy-2,xx-1,yy-4])
	spark(-14,-13,"g6",2)
	spark(14,-19,"w",1)
	end()

const SHELLS={
	"citrus":["682436","9b2e32","c84026","e65822","ff762b","ff9430","ffc052","ffdb85"],
	"lagoon":["143442","11495a","136677","118995","1bb4b2","42d2c8","89eed8","ccffef"],
	"berry":["632141","942747","bc395e","de527e","fa6f99","ff97b6","ffc1d4","ffe5e3"],
	"mist":["302352","47356d","604a99","785cc4","967cec","b59af7","d5bcff","f3dfff"],
	"leaf":["1c3d3f","225548","317148","469550","72be52","94d95e","bbee8a","ecf9b1"],
	"gold":["6a322d","924222","b9631f","df8d16","ffb421","ffdc42","ffec86","fff5b4"]
}

func apply_hue():
	for i in 8:
		_palette["o"+str(i)] = Color(SHELLS[hue][i])

func tether(x:int,y:int,shake:float):
	begin(x,y)
	var u:=roundi(sin(seconds*TAU)*1.5+shake)
	var path:=[4,-2,-3,1,-5,5,-6,9,-7+u,13,-8+u,17,-8+u,20]
	l("k",path,5)
	l("g2",path,3)
	l("g5",path)
	for i in range(2,path.size()-2,2):
		var a:=Vector2(path[i-2],path[i-1])
		var z:=Vector2(path[i],path[i+1])
		var at:=a.lerp(z,0.43)
		l("g0",[at.x-1,at.y-1,at.x+1,at.y+1],2)
		dot("g6",at.x+1,at.y-1)
	begin(-8+u,20,0.13*u)
	b("k",-3,-2,7,6)
	b("g2",-2,-1,5,4)
	b("g5",-2,-1,4,1)
	b("g4",-2,2,4,1)
	l("k",[-1,3,-3,6,-2,10,1,11,4,9,4,6,2,3],4)
	l("cu2",[-1,3,-3,6,-2,10,1,11,4,9,4,6,2,3],2)
	l("g5",[-2,4,-4,6,-3,9,-1,11,1,11])
	l("cu5",[3,5,3,8])
	dot("e6",-3,5)
	dot("e6",2,0)
	end()
	end()

func pack(x:int,y:int,flip:bool):
	begin(x,y,0,flip)
	p("l2",[-10,-8,-7,-12,7,-12,11,-8,11,11,7,15,-5,15,-9,11],"k")
	p("l3",[-9,-7,-7,-10,5,-11,8,-9,7,10,4,12,-6,11,-8,7],"l0")
	p("l4",[-8,-9,-6,-11,5,-11,9,-8,5,-6,-8,-6],"l1")
	l("l6",[-7,-10,-3,-10,1,-11])
	b("cu1",-7,-8,3,22)
	b("cu3",-6,-8,1,20)
	b("cu5",-7,-6,1,2)
	p("l1",[-12,-6,-8,-8,-4,-7,-3,7,-6,10,-11,8],"k")
	b("l4",-11,-6,6,12)
	b("l3",-10,-5,5,12)
	b("t1",-10,-3,3,6)
	b("t5",-10,-2,2,4)
	b("t7",-10,-2,1,2)
	b("g2",-11,5,5,2)
	o("d0",-2,2,10,11,"k")
	o("cu3",-2,2,9,10,"cu0")
	o("l1",-2,2,8,9,"g5")
	o("g3",-2,2,7,8,"cu2")
	o("g2",-2,2,6,7,"cu1")
	o("g4",-2,2,5,6,"g5")
	o("cu2",-2,2,4,5,"cu0")
	o("d2",-2,2,3,4,"k")
	o("t1",-2,2,2,2,"d4")
	b("t5",-3,1,2,2)
	dot("t7",-3,1)
	l("cu5",[-11,0,-10,-3,-6,-7,-3,-8])
	dot("w",-8,-5)
	l("cu1",[-10,7,-6,11,0,11])
	for i in 5:
		var a := i*1.26
		var px := roundi(7*cos(a))-2
		var py := roundi(8*sin(a))+2
		dot("cu0",px,py)
		dot("g5",px,py-1)
	p("l2",[-9,10,-7,12,2,13,4,15,-5,16,-9,14],"k1")
	l("l4",[-7,12,-3,13,1,13])
	b("cu3",-7,13,2,2)
	end()

func body(side:bool):
	if side:
		begin(-8,19,0.19)
		p("g2",[2,-1,-12,-4,-19,-4,-23,-2,-19,0,-22,3,-14,2,-8,3,0,4],"k")
		p("g4",[-18,-3,-9,-2,0,1,-9,1,-15,0,-20,1])
		l("g6",[-18,-3,-14,-3,-10,-2])
		end()
	p("d1",[-6,13,7,13,8,23,-7,23],"k")
	b("d4",-5,14,12,4)
	l("d2",[-6,17,5,18])
	# Orange enameled body shell and ivory apron above the hip hinge.
	p("l0",[-10,33,10,32,11,39,7,44,-8,44,-12,39],"k")
	p("d2",[-8,36,8,36,8,41,5,43,-6,43,-9,40])
	b("d3",-7,40,13,1)
	p("o2",[-13,21,-8,17,7,17,13,21,14,29,11,37,6,39,-9,38,-14,33],"k")
	p("o4",[-13,22,-8,18,5,19,11,21,13,26,11,34,6,36,-10,34,-13,30])
	p("o5",[-12,22,-5,18,8,20,11,24,5,23,-5,26,-10,29,-13,26])
	p("o3",[-12,30,-8,31,-3,26,4,28,11,26,12,31,9,34,4,36,-11,34])
	l("o6",[-11,22,-7,19,0,19])
	l("o7",[-10,23,-7,21])
	l("o0",[-11,32,-8,34,-5,34])
	l("l1",[9,23,11,30,9,35])
	begin(5 if side else 0,0)
	p("o3",[-5,21,5,21,6,31,4,34,-5,34,-6,30],"o2")
	p("o4",[-5,21,5,21,5,30,3,33,-3,33,-5,31])
	l("o6",[-4,23,4,23])
	l("o2",[-1,24,-1,33])
	p("e3",[-6,35,5,35,7,40,5,44,-6,43,-7,40],"l0")
	p("e5",[-5,36,4,36,5,40,3,42,-5,41])
	l("e6",[-5,40,-5,39])
	l("e2",[-4,40,-1,41,5,40])
	dot("cu2",-5,41)
	dot("cu2",4,41)
	l("g1",[-3,31,4,25],2)
	l("e5",[-3,30,3,25])
	o("cu2",3,25,2,2,"cu1")
	o("e5",3,25,1,1)
	dot("w",2,24)
	for y in [27,31]:
		dot("g0",3,y)
		dot("g5",2,y)
		dot("o6",-4,y)
	end()
	p("l2",[-13,33,-7,34,9,34,12,32,11,37,5,39,-8,38,-12,37],"k")
	l("l5",[-10,34,-7,35,8,35,11,33])
	l("l3",[-11,36,5,37])
	begin(6 if side else 1,36)
	b("g0",-4,-2,8,5)
	b("g3",-3,-2,6,5)
	b("l1",-2,-1,4,3)
	b("g5",-2,-2,4,1)
	b("g4",0,0,3,1)
	dot("w",-3,-2)
	end()
	begin(-4 if side else -8,37)
	p("l3",[-4,-2,3,-3,4,3,1,5,-4,4],"k")
	p("l4",[-3,-1,2,-2,3,0,0,2,-3,1],"l1")
	dot("g6",0,1)
	l("l5",[-3,-1,1,-2])
	end()
	l("l0",[-10,19,-7,22,-6,31,-7,34],3)
	l("l4",[-10,19,-7,22,-6,31,-7,34])
	b("g3",-8,26,4,3)
	b("l1",-7,27,2,1)
	dot("g6",-8,26)
	if not side:
		l("l0",[9,19,7,22,6,32],3)
		l("l4",[8,19,6,22,5,31])
		b("g3",5,25,4,3)
		b("l1",6,26,2,1)
		dot("g6",5,25)
	p("g2",[-10,15,-4,17,7,16,10,14,12,17,8,21,1,23,-6,21,-10,19],"k")
	p("g4",[-9,16,-2,18,7,17,10,15,8,19,2,20,-5,19])
	l("g6",[-9,16,-5,17,1,18,7,17])
	l("g3",[-6,20,1,22,7,20])
	begin(5 if side else 0,21)
	p("g3",[0,-1,2,0,5,1,6,5,2,4,0,1,-2,5,-5,6,-4,3,-3,0],"g0")
	l("g5",[-4,5,-2,1,-1,0])
	l("g4",[1,0,3,1,5,4])
	o("g4",0,-1,2,2,"g1")
	dot("g6",0,-2)
	end()

func metal_joint(x:int,y:int,r:int):
	o("d2",x,y,r,r,"k")
	o("d4",x,y,r-1,r-1)
	o("d1",x,y,r-2,r-2)
	dot("d6",x-1,y-1)
	dot("t5",x,y)

func strut(x:float,y:float,x2:float,y2:float,r:int):
	l("k",[x,y,x2,y2],r+2)
	l("d2",[x,y,x2,y2],r)
	l("d4",[x-1,y,x2-1,y2],maxi(1,r-3))
	l("d6",[x-2,y,x2-2,y2])

func leg(x:int,y:float,fx:float,fy:float,far:bool,flip:bool,bend:int=0):
	var kx:=roundi(lerpf(x,fx,0.48)+2+bend)
	var ky:=roundi((y+fy)*0.5)-1
	strut(x,y,kx,ky,7)
	strut(kx,ky,fx,fy-4,6)
	begin(kx,ky,0,flip)
	p("u1",[-5,-9,4,-10,6,-5,5,-2,3,0,-5,0,-6,-4],"k")
	p("u2",[-4,-8,2,-8,5,-5,2,-4,-4,-4])
	l("u3",[-4,-7,-3,-5,0,-5])
	l("d0",[-6,-3,-2,-3,1,-4])
	metal_joint(0,0,4)
	p("cu1",[1,-3,5,-3,6,0,4,3,1,3,-1,0],"k1")
	p("o4",[1,-2,4,-2,5,-1,4,2,1,1])
	l("o6",[1,-2,3,-2])
	end()
	boot(roundi(fx),roundi(fy),flip,far)

func leg_ik(hx:float, hy:float, fx:float, fy:float, far:bool, flip:bool, pitch:float=0.0):
	# True 2-bone analytic IK keeping thigh & shin lengths rigid and knee always bending naturally forward (+X).
	var hip := Vector2(hx, hy)
	var ankle := Vector2(fx, fy - 5.0)
	var to_ankle := ankle - hip
	var dist := to_ankle.length()
	var l1 := 14.2
	var l2 := 14.2
	var clamped := clampf(dist, 4.0, l1 + l2 - 0.35)
	var dir := to_ankle / maxf(0.001, dist)
	var cos_a := clampf((l1 * l1 + clamped * clamped - l2 * l2) / (2.0 * l1 * clamped), -1.0, 1.0)
	var sin_a := sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
	# Forward perpendicular vector: in screen coords (+X right, +Y down), (dir.y, -dir.x) points right (+X) when dir points down (+Y).
	var bend_sign := -1.0 if flip else 1.0
	var perp := Vector2(dir.y * bend_sign, -dir.x * bend_sign)
	var knee := hip + dir * (l1 * cos_a) + perp * (l1 * sin_a)
	var thigh_ang := atan2(knee.y - hip.y, knee.x - hip.x) - PI * 0.5
	strut(hip.x, hip.y, knee.x, knee.y, 7)
	strut(knee.x, knee.y, ankle.x, ankle.y, 6)
	begin(knee.x, knee.y, clampf(thigh_ang * 0.55, -0.45, 0.45), flip)
	p("u1",[-5,-9,4,-10,6,-5,5,-2,3,0,-5,0,-6,-4],"k")
	p("u2",[-4,-8,2,-8,5,-5,2,-4,-4,-4])
	l("u3",[-4,-7,-3,-5,0,-5])
	l("d0",[-6,-3,-2,-3,1,-4])
	metal_joint(0,0,4)
	p("cu1",[1,-3,5,-3,6,0,4,3,1,3,-1,0],"k1")
	p("o4",[1,-2,4,-2,5,-1,4,2,1,1])
	l("o6",[1,-2,3,-2])
	end()
	boot(roundi(fx), roundi(fy), flip, far, pitch)

func boot(x:int,y:int,flip:bool,far:bool,pitch:float=0.0):
	var pivot_x := 0.0
	if pitch < -0.02:
		pivot_x = -6.0 # Heel-strike pivots around back heel corner so sole never dips below ground
	elif pitch > 0.02:
		pivot_x = 10.5 # Toe-off pivots around front toe tip so sole never dips below ground
	var dir_sign := -1.0 if flip else 1.0
	begin(x + pivot_x * dir_sign, y, pitch * dir_sign, flip)
	begin(-pivot_x, 0.0)
	p("l1",[-7,-7,-6,-12,4,-12,6,-7,10,-5,11,-3,10,-1,4,0,-7,0],"k")
	p("l3",[-6,-10,3,-10,5,-6,2,-3,-5,-4])
	p("e3",[-6,-12,4,-12,5,-9,3,-7,-6,-7],"l0")
	p("e5",[-5,-11,3,-11,3,-8,-5,-9])
	l("e6",[-5,-11,1,-11])
	dot("e1",1,-10)
	dot("cu3",-4,-9)
	l("l5",[-3,-7,2,-7])
	b("l0",-7,-8,12,3)
	b("l4",-5,-8,9,1)
	o("cu2",-4,-7,2,2,"l0")
	dot("g6",-5,-8)
	dot("cu0",-4,-7)
	p("e2",[2,-7,7,-7,10,-5,11,-2,3,-2,1,-3],"k1")
	p("e4" if far else "e5",[3,-6,7,-6,9,-4,9,-3,3,-3])
	l("w",[3,-5,4,-6,6,-6])
	dot("e2",8,-4)
	p("e3",[-6,-5,-3,-5,0,-4,0,-2,-6,-2],"k1")
	l("e5",[-5,-4,-3,-4])
	p("d2",[-7,-3,0,-3,3,-2,11,-3,11,-1,7,0,-6,0],"k")
	l("cu3",[-6,-2,0,-2,3,-1,9,-2])
	for i in [-5,-2,5,9]:
		dot("d0",i,-1)
	end()
	end()

func shoulder(x:float,y:float,mirror:bool):
	begin(x,y,0,mirror)
	p("o1",[-7,-1,-5,-5,0,-6,4,-4,6,0,4,5,-1,6,-6,4],"k")
	p("o3",[-6,-1,-4,-4,1,-5,4,-3,4,1,2,3,-4,3])
	p("o5",[-6,0,-4,-4,0,-5,3,-3,0,-2,-3,0])
	l("o7",[-5,-2,-3,-4,-1,-4])
	l("l0",[-6,3,-1,4,4,3])
	l("e4",[-6,1,-2,2,4,1])
	b("e6",-5,1,3,1)
	dot("l1",1,-1)
	dot("o6",2,-1)
	end()

func arm(x:int,y:int,ex:float,ey:float,hx:float,hy:float,side:int,wave:bool=false):
	strut(x,y,ex,ey,6)
	metal_joint(roundi(ex),roundi(ey),4)
	shoulder(x,y,side<0)
	strut(ex,ey,hx,hy,5)
	begin(lerpf(ex,hx,0.5),lerpf(ey,hy,0.5),atan2(hy-ey,hx-ex))
	p("cu2",[-4,-3,-1,-4,3,-3,4,2,2,4,-4,3],"k")
	p("e4",[-3,-2,-1,-3,2,-2,2,2,-3,2])
	l("e6",[-3,-2,1,-2])
	l("cu1",[2,-3,3,2])
	l("d1",[-3,1,1,1])
	l("t4",[-2,1,0,1])
	end()
	if wave:
		begin(hx,hy,0.25*sin(seconds*TAU))
		for i in 3:
			var q:=i*3-3
			l("k",[q,-2,q*1.35,-7+(i%2)*-1],4)
			l("e4",[q,-1,q*1.35,-7+(i%2)*-1],2)
			dot("w",q*1.35-1,-7-i%2)
		l("k",[-3,0,-7,-3],4)
		l("e3",[-3,0,-7,-3],2)
		p("d2",[-5,-2,4,-3,4,1,2,4,-3,4,-5,1],"k")
		o("t3",0,0,3,3,"d0")
		o("t6",0,0,1,1)
		end()
	else:
		begin(hx,hy,0,side<0)
		p("d1",[-5,-1,-3,-4,1,-4,4,-1,4,2,2,4,-3,4,-5,2],"k")
		p("e3",[-4,-1,-2,-3,0,-3,2,-1,2,2,-3,2])
		l("e6",[-3,0,-2,-2,0,-2])
		b("d1",0,-1,3,1)
		b("d1",0,1,3,1)
		l("cu2",[-2,3,1,3])
		end()

func drill(x:float,y:float,angle:float,flip:bool=false):
	begin(x,y,angle,flip)
	p("d2",[-3,-7,4,-5,2,4,0,6,-4,5],"k")
	p("cu1",[9,-11,15,-13,39,-6,16,1,10,-1],"k")
	p("cu3",[14,-12,35,-6,14,-2])
	p("cu5",[14,-10,35,-6,15,-5])
	l("g6",[15,-10,24,-8])
	for i in 4:
		var q:=17+i*5+(posmod(floori(seconds*20),4) if spinning else 0)
		var half:=6-i
		l("cu0",[q,-6-half,q-2,-4,q-1,-6+half],2)
		l("cu2",[q+1,-6-half,q-1,-5,q,-6+half])
		l("cu5",[q+1,-6-half,q-1,-7,q,-5])
		dot("w",q,-6-half)
	l("cu6",[32,-7,37,-6])
	p("cu1",[-7,-11,-2,-14,9,-14,13,-11,13,-1,9,2,-5,1,-8,-2],"k")
	p("cu3",[-6,-11,0,-13,8,-13,12,-10,12,-2,8,0,-6,-2])
	p("o4",[-6,-11,-3,-12,6,-12,7,-2,-5,-2,-7,-4])
	l("o6",[-6,-10,-3,-12,5,-12])
	p("d2",[-7,-9,4,-9,5,-4,-7,-4],"k1")
	b("t2",-6,-8,10,4)
	b("t4",-6,-7,9,2)
	b("t6",-5,-7,7,1)
	b("d0",-3,-9,1,6)
	b("d0",1,-9,1,6)
	b("cu2",6,-13,3,14)
	b("cu5",6,-12,2,6)
	b("g0",10,-11,3,11)
	b("g4",10,-11,2,9)
	b("g6",10,-10,2,3)
	b("d0",13,-11,2,11)
	b("d4",13,-10,1,8)
	dot("w",-4,-11)
	dot("d7",7,-9)
	dot("g6",7,-1)
	end()

func head(profile:bool=false,tilt:float=0):
	begin(0,0,tilt)
	var bias:=6 if profile else 0
	# Far coupling, articulated antenna and the ovoid shell.
	if not profile:
		ear(19,1,true)
	else:
		ear(17,1,true)
	aerial(profile)
	p("e2",[-20,-3,-19,-10,-15,-14,-8,-16,6,-16,13,-14,17,-11,20,-5,20,5,17,11,12,15,4,17,-9,16,-16,13,-19,8],"k")
	p("e4",[-19,-5,-18,-10,-14,-13,-8,-15,6,-15,13,-13,17,-9,19,-4,18,4,15,10,11,13,6,14,-8,14,-14,11,-18,7])
	p("e6",[-18,-7,-15,-12,-8,-15,5,-15,11,-13,13,-11,8,-9,-8,-6,-12,5,-15,6,-18,2])
	l("w",[-18,-6,-16,-10,-14,-12,-10,-13])
	l("e1",[-16,9,-11,13,-7,14,9,14,14,11])
	l("e3",[-15,8,-9,12,-5,13,8,13,14,10])
	l("e0",[-18,-1,-17,-7,-12,-11,-9,-11])
	begin(bias,0)
	faceplate(profile)
	end()
	if profile:
		l("cu0",[-17,-5,-16,-10,-12,-12,-7,-12])
		l("cu4",[-17,-4,-15,-9,-11,-11])
		b("e1",-16,11,5,1)
		b("e6",-15,10,3,1)
		for i in 3:
			l("e0",[-8+i*2,10,-7+i*2,12])
			dot("e5",-6+i*2,12)
		ear(-11,1)
	else:
		ear(-19,1)
	# Service scratches and a riveted jaw.
	var zero := 4 if profile else 0
	begin(zero,0)
	p("d2",[-7,13,8,13,6,16,-5,16],"k1")
	b("d4",-5,14,11,1)
	b("e3",-4,14,9,1)
	b("cu2",-2,14,5,2)
	b("cu4",-2,14,4,1)
	dot("cu6",-2,14)
	l("e6",[-11,10,-9,11,-7,11])
	dot("e6",9,11)
	dot("e1",10,10)
	end()
	crown(profile)
	end()

func faceplate(profile:bool):
	# Stepped baked reflections follow the curved glass, outside the LED field.
	var left:= -14
	var right:=14 if profile else 17
	p("cu1",[left-2,-1,left-1,-6,left+2,-9,-7,-11,6,-11,right-4,-10,right-1,-7,right+1,-3,right,5,right-2,9,right-7,12,-7,12,left+1,9,left-2,5],"k1")
	p("cu5",[left-1,-3,left+2,-8,-7,-10,6,-10,right-4,-9,right-1,-6,right,-2,right-1,5,right-3,9,right-8,11,-6,11,left+2,8,left-1,5])
	p("glass0",[left,-4,left+3,-8,-6,-9,6,-9,right-4,-8,right-1,-5,right,0,right-1,5,right-4,8,8,10,-6,10,left+2,7,left,4],"k")
	p("glass2",[left+1,-4,left+4,-7,-6,-8,6,-8,right-4,-7,right-2,-4,right-1,0,right-2,5,right-5,8,7,9,-6,9,left+3,7,left+1,3])
	p("glass1",[-11,-1,-9,-5,-3,-7,6,-7,right-5,-6,right-3,-2,right-3,4,10,7,6,8,-5,8,-10,6])
	p("glass0",[-9,0,-6,-5,0,-6,7,-5,right-5,-3,right-4,2,right-6,5,6,7,-6,7,-9,5])
	p("glass3",[left+1,-4,-9,-7,-5,-8,3,-8,-4,-6,-8,-4,-11,-1,-12,3,-13,1])
	p("glass4",[-12,-4,-9,-6,-5,-7,-9,-4,-12,0])
	l("glass5",[-12,-3,-10,-5,-7,-6])
	l("glass6",[-11,-4,-10,-5])
	dot("w",-9,-5)
	l("glass4",[right-2,-3,right-1,-1,right-1,2,right-2,4])
	l("glass3",[right-4,6,9,8,5,9])
	dot("glass6",right-2,-2)
	dot("glass5",right-2,-1)
	l("cu4",[-8,10,-5,11,7,11,10,10])
	l("cu6",[-10,9,-8,10,-6,10])
	var near := -2 if profile else -5
	var far := 8 if profile else 7
	expression(near,far,profile)

func expression(near:int,far:int,profile:bool):
	var blink := fposmod(seconds,3.8)>3.68 or mood=="blink"
	for side in 2:
		var flip:=side==1
		var ex:=far if flip else near
		begin(ex,0,0,flip)
		# A one-pixel copper smile-light on each cheek.
		l("o3",[-4,5,-2,5])
		dot("o6",-4,5)
		if blink or (mood=="wink" and flip):
			l("led1",[-2,2,2,2],2)
			l("led3",[-2,1,1,1])
		elif mood=="happy":
			l("led1",[-3,2,0,-1,3,2],3)
			l("led3",[-3,1,-1,-1,1,-1,3,1],2)
			l("led4",[-2,0,-1,-1,1,-1])
		elif mood=="focus":
			p("led0",[-3,-2,2,0,2,3,0,4,-2,3])
			p("led3",[-2,0,1,1,1,3,-1,3,-2,2])
			l("led4",[-2,0,1,1])
			l("led3",[-3,-4,2,-2])
		else:
			p("led0",[-3,0,-2,-2,1,-3,2,-1,2,2,1,4,-2,4,-3,3])
			p("led2",[-2,-1,-1,-2,1,-2,1,3,-1,4,-2,3])
			p("led3",[-2,-1,-1,-2,1,-2,1,2,0,3,-1,3,-2,2])
			b("led4",-1,-2,2,3)
			dot("w",0,-2)
			if not profile or not flip:
				l("led1",[-3,-4,0,-5,2,-5])
				l("led3",[-2,-5,0,-5])
		end()
	var cx := 4 if profile else 1
	if mood=="happy":
		p("led1",[cx-3,4,cx+3,4,cx+1,7,cx-1,7])
		l("led3",[cx-2,4,cx+2,4])
		b("led2",cx-1,6,3,1)
	elif mood=="focus":
		l("led2",[cx-2,5,cx+1,5])
	else:
		l("led1",[cx-2,5,cx-1,6,cx+1,6,cx+2,5])
		l("led3",[cx-2,4,cx-1,5,cx+1,5,cx+2,4])

func ear(x:int,y:int,far:bool=false):
	begin(x,y,0,far)
	o("e2",0,0,6 if not far else 4,8,"k")
	o("e5",0,-1,5 if not far else 3,6)
	o("cu1",-1,0,5 if not far else 3,6,"k1")
	o("cu4",-1,-1,4 if not far else 2,5)
	o("cu2",-1,0,3,4)
	l("cu6",[-4,-3,-3,-4,-1,-5,0,-5])
	l("cu5",[-5,0,-5,-2])
	o("d0",-1,0,2,3)
	o("t2",-1,0,1,2)
	b("t5",-2,-1,2,2)
	dot("t7",-2,-1)
	l("cu5",[-2,5,1,4])
	dot("e6",3,4)
	end()

func aerial(profile:bool):
	var pick:String = {"fold":"probe","pilot":"foil","beret":"bud","miner":"radio"}[hat] if sensor=="auto" else sensor
	var bob:=sin(seconds*TAU)
	match pick:
		"foil":
			for side:int in [1,-1]:
				begin(side*17,-4,side*0.06*bob,side>0)
				p("cu2",[-6,-3,-9,-7,-10,-15,-8,-19,-6,-16,0,-11,2,-3],"k")
				p("e5",[-7,-4,-9,-10,-9,-16,-7,-15,-1,-9,-1,-3])
				p("t3",[-6,-5,-7,-10,-7,-13,-3,-9,-2,-4],"t1")
				l("t6",[-6,-10,-5,-8,-5,-6])
				p("e3",[-4,-1,-11,-3,-15,-10,-10,-8,-5,-6,-1,-2],"k")
				l("e6",[-13,-8,-9,-6,-5,-3])
				end()
		"bud":
			begin(-17,-7,-0.45+0.13*bob)
			l("k",[0,0,0,-13],4)
			l("cu2",[0,0,0,-12],2)
			p("m3",[0,-10,-6,-11,-10,-16,-10,-18,-4,-17,-1,-15],"m0")
			p("m5",[-2,-13,-5,-16,-9,-17,-6,-14])
			p("m4",[0,-12,1,-18,5,-21,8,-20,6,-15,3,-13],"m0")
			l("m6",[1,-14,3,-18,6,-20])
			o("g2",0,-11,2,2,"g0")
			dot("g6",-1,-12)
			end()
		"radio":
			begin(-20,-1,0.1*bob)
			l("k",[-3,-1,-5,-22],4)
			l("u4",[-3,-3,-5,-22],2)
			b("r0",-7,-23,5,4)
			b("r4",-6,-23,3,3)
			dot("e6",-6,-23)
			p("d3",[-7,-3,-8,-11,-4,-14,0,-11,2,-4,0,0],"k")
			l("o5",[-6,-10,-5,-6],2)
			b("t6",-4,-12,3,1)
			end()
		_:
			begin(-17,-7)
			begin(0,0,-0.46+0.12*bob)
			l("k",[0,-2,0,-13],4)
			l("cu2",[0,-2,0,-13],2)
			l("cu5",[-1,-6,-1,-11])
			o("cu2",0,-13,3,3,"k")
			o("cu3",0,-15,3,3,"k1")
			o("g5",-1,-16,1,1)
			dot("w",-1,-17)
			end()
			end()

func crown(profile:bool):
	match hat:
		"pilot": pilot_cap(profile)
		"beret": beret(profile)
		"miner": mining_cap(profile)
		_: toque(profile)

func pilot_lens(x:int,y:int,a:float):
	begin(x,y,a)
	o("l0",0,0,8,7,"k")
	o("cu3",0,0,7,6)
	o("t1",0,0,6,5,"cu0")
	o("t3",0,0,5,4)
	p("glass1",[-4,1,-2,3,3,2,5,-1,4,2,2,4,-2,4])
	p("t4",[-4,0,-2,-3,0,-4,3,-3,-2,1,-3,3])
	p("t5",[-4,1,-1,-3,1,-3,-2,0,-3,2])
	l("t7",[-4,0,-2,-3,0,-4])
	l("t6",[0,2,3,0])
	dot("w",-2,-2)
	l("cu5",[-6,-3,-4,-5,0,-6])
	l("cu2",[-3,5,3,5,5,4])
	dot("cu6",6,-2)
	end()

func pilot_cap(profile:bool):
	begin(1 if profile else 0,-14)
	p("l2",[-19,5,-18,-2,-13,-9,-7,-12,3,-13,11,-10,16,-6,19,1,15,5,7,1,-6,1,-12,3],"k")
	p("l4",[-17,-1,-13,-8,-6,-11,2,-12,10,-9,14,-6,9,-4,-8,-4])
	l("l5",[-13,-6,-10,-9,-4,-11,3,-11])
	l("l2",[-4,-11,-3,-6])
	l("e3",[-16,3,-8,0,5,0,15,3],3)
	l("e6",[-16,2,-8,-1,5,-1,15,2])
	l("k",[-19,2,-10,-4,12,-4,16,0],4)
	l("cu3",[-19,2,-10,-4,12,-4,16,0],2)
	if profile:
		pilot_lens(12,-4,0.08)
		pilot_lens(-1,-5,-0.15)
		b("g3",-14,-3,3,4)
	else:
		pilot_lens(9,-4,0.16)
		pilot_lens(-7,-4,-0.12)
	b("cu3",0,-5,3,2)
	b("g5",0,-5,3,1)
	end()

func beret(profile:bool):
	begin(-1 if profile else -2,-14,-0.12)
	p("o1",[-20,1,-22,-3,-18,-8,-13,-10,-6,-11,2,-13,9,-12,16,-9,20,-3,16,1,5,3,-7,2,-13,5,-18,4],"k")
	p("o3",[-21,-3,-17,-8,-8,-9,0,-12,8,-11,14,-9,18,-5,17,-2,5,-1,-6,-1,-14,1])
	p("o4",[-20,-3,-13,-8,-5,-9,0,-11,9,-10,13,-8,9,-8,3,-5,-6,-5,-12,-3,-17,-2])
	p("o5",[-18,-5,-12,-8,-6,-8,-12,-6,-14,-3])
	l("o6",[-16,-6,-12,-7,-9,-7])
	l("o2",[-19,0,-14,2,-9,-2,-7,-2])
	l("o5",[0,-8,5,-9,9,-9])
	l("o1",[12,-9,13,-6,16,-4])
	b("g2",0,-14,3,2)
	b("g5",0,-14,2,1)
	l("k",[-14,4,-3,1,7,1,16,0],3)
	l("cu2",[-15,2,-5,0,7,-1,17,-1])
	p("g4",[9,-10,11,-6,15,-5,12,-3,13,1,9,-1,6,1,6,-3,3,-5,7,-6],"g0")
	p("g6",[9,-9,10,-5,13,-5,9,-3,6,-5,8,-5])
	dot("w",9,-6)
	end()

func mining_cap(profile:bool):
	begin(-1 if profile else 0,-15)
	p("g0",[-19,3,-18,-2,-15,-7,-10,-10,-4,-11,6,-11,13,-8,17,-3,18,3],"k")
	p("g3",[-17,1,-16,-4,-12,-8,-5,-10,6,-10,12,-7,16,-3,17,1])
	p("g4",[-16,-2,-14,-6,-7,-9,4,-9,11,-6,13,-2,8,-1,-6,-1])
	l("g5",[-14,-4,-12,-7,-5,-9])
	l("g6",[-11,-6,-8,-8,-5,-8])
	p("g2",[-5,0,-5,-9,-3,-12,2,-12,5,-9,5,0],"g1")
	p("g4",[-4,-1,-4,-9,-1,-11,1,-11,3,-9,3,0])
	l("g6",[-3,-2,-3,-8,-2,-10])
	l("d1",[-17,0,-10,-2,9,-2,17,0],3)
	for i in range(4):
		l("o5",[-15+i*4,-1,-13+i*4,-3])
	p("g3",[-21,3,-15,1,-7,0,10,0,20,2,22,4,14,4,8,3,-8,3,-16,5,-20,5],"k")
	l("g6",[-18,3,-10,1,9,1,17,3])
	var lamp:=8 if profile else 1
	o("d1",lamp,-3,7,7,"k")
	o("d4",lamp,-3,6,6)
	o("t3",lamp,-3,5,5,"t0")
	o("t5",lamp,-3,4,4)
	o("t7",lamp-1,-3,3,3)
	o("w",lamp-1,-4,2,2)
	l("d7",[lamp-5,-6,lamp-3,-8,lamp,-9])
	end()

func toque(profile:bool):
	begin(-3 if profile else -1,-15,-0.09+sin(seconds*crown_rate)*0.035)
	# Cream enamel shell with folded seams and a copper buckle.
	p("e2",[-10,3,-12,0,-15,-2,-16,-5,-15,-9,-11,-11,-7,-10,-4,-14,1,-15,6,-13,8,-11,12,-11,15,-9,16,-6,15,-3,12,-1,11,2,4,4,-5,4],"k")
	p("e4",[-14,-3,-15,-6,-13,-9,-10,-10,-7,-9,-4,-13,2,-14,6,-12,7,-9,11,-10,14,-8,15,-5,13,-3,10,-1,8,1,-8,1,-11,-2])
	p("e5",[-14,-5,-14,-8,-11,-10,-8,-9,-6,-7,-4,-12,-1,-14,4,-13,7,-10,7,-8,11,-10,14,-8,13,-5,10,-3,7,-5,5,-2,2,-4,0,-1,-4,-3,-6,-1,-9,-4,-12,-3])
	p("e6",[-14,-7,-11,-10,-8,-9,-6,-6,-4,-12,-1,-14,3,-13,5,-10,3,-5,0,-5,-2,-3,-4,-7,-7,-4,-9,-6,-12,-4])
	p("w",[-13,-8,-11,-9,-9,-9,-11,-7,-12,-5])
	p("w",[-4,-9,-2,-13,1,-13,3,-11,0,-11,-3,-7])
	p("e6",[7,-7,10,-10,13,-8,11,-6,8,-5])
	dot("w",11,-9)
	l("e3",[-11,-4,-9,-2,-8,0])
	l("e3",[-3,-3,-2,0])
	l("e3",[4,-5,3,-1])
	l("e1",[11,-3,9,0])
	p("o1",[-11,0,-2,1,6,0,11,-1,11,2,4,4,-6,4,-10,3],"k1")
	l("o4",[-9,2,-4,3,4,3,10,1])
	l("o5",[-10,1,-4,2,4,2,10,0])
	l("cu5",[-8,1,-3,2])
	o("cu1",3,2,3,3,"k1")
	o("g4",3,2,2,2)
	b("t1",2,1,3,2)
	dot("t6",2,1)
	dot("w",3,0)
	end()
