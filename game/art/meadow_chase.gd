extends RefCounted
## Native 1440 x 810 credits stage. The playhead is the only state, so
## seeking, looping, and stepping through the credits give the same pose.
const Robot=preload("res://game/art/robot.gd")
const Chef=preload("res://game/art/chef_live2d.gd")
const Atlas=Robot.Atlas
const PAPER:=Color("fff4d3")
const INK:=Color("271b32")
const EDGE:=Color("553343")
const LAMP:=Color("9cfff2")
const SCALE:=1.64
const GROUND:=630.
const PERIOD:=24.
const TURN:=6.36
## Stage-space anchors, evaluated by paint() for the current credit frame.
var butterfly:=Vector2.ZERO
var net_mouth:=Vector2.ZERO
var gaze:=Vector2.ZERO
var crown:=Vector2.ZERO

const PATH:=[
	[0.,936,0],[2.18,936,0],[2.62,930,0],[3.05,948,0],[4.68,1065,0],
	[5.25,1094,0],[5.66,1108,0],[5.96,1113,0],[6.38,1108,0],
	[7.12,1108,0],[7.54,1115,0],[8.33,1081,0],[9.52,1026,0],
	[9.96,1033,0],[10.47,1011,0],[10.99,984,0],[11.23,977,0],
	[11.65,972,0],[12.19,973,0],[13.05,980,0],[13.6,985,0],
	[20.8,985,0],[21.35,975,0],[22.54,936,0],[24.,936,0]]
# The thorax is keyed independently of the eyes and the grip. Angles are
# measured along the actor's forward axis, positive toward the grass.
const ATTITUDE:=[
	[0.,0.,-.09],[.83,.015,-.18],[1.54,-.08,-.29],[2.16,.05,-.155],
	[2.56,.23,.06],[2.96,.095,-.14],[4.26,.16,-.24],[4.88,-.13,-.17],
	[5.08,-.18,-.22],[5.42,.37,-.1],[5.7,.54,.16],[6.05,.09,-.28],
	[6.26,-.075,-.4],[TURN,0.,-.25],[6.63,-.11,-.52],[6.9,-.08,-.44],
	[7.19,-.08,-.25],[7.56,.27,.06],
	[8.08,.18,-.16],[8.68,.28,-.19],[9.22,.1,-.23],[9.71,-.01,-.26],
	[10.,.26,.1],[10.28,-.09,-.19],[10.58,.24,-.27],[10.82,.81,-.11],
	[11.,1.38,-.05],[11.13,1.12,-.08],[11.29,1.43,-.03],[11.86,1.42,-.05],
	[12.18,1.18,-.14],[12.48,1.27,-.08],[12.86,.62,-.18],[13.27,-.25,.16],
	[13.61,-.14,.08],[14.61,-.215,.24],[15.28,-.22,.19],[15.75,-.23,-.24],
	[16.15,-.285,-.39],[16.72,-.24,-.22],[17.42,-.23,-.18],[18.06,-.17,.025],[18.33,-.13,-.13],
	[19.,-.12,-.15],[19.72,-.17,-.16],[20.04,-.25,-.23],[20.5,-.12,-.19],
	[20.9,.18,-.04],[21.32,.42,.08],[21.68,.09,-.12],[22.18,.14,-.09],
	[22.57,0.,-.21],[22.92,0.,-.1],[23.41,-.06,-.18],[24.,0.,-.09]]
# In flight the net leads the body, then comes to rest on the ground.
# Its lower end is in the far glove. The close glove supplies the second
# push for each sweep, breaks the fall and props up the resting pilot.
const GRIP:=[
	[0.,21,-34],[1.6,22,-38],[2.39,18,-31],[3.,22,-40],[4.,23,-39],
	[4.69,20,-52],[5.04,17,-58],[5.34,32,-42],[5.66,36,-24],
	[6.06,27,-29],[TURN,0,-42],[6.86,18,-44],[7.34,22,-38],[7.63,18,-29],
	[8.17,23,-39],[8.81,28,-38],[9.47,24,-42],[9.97,14,-40],
	[10.25,16,-54],[10.59,27,-51],[10.82,40,-29],[11.,41,-11],
	[11.19,41,-14],[11.49,40,-5],[12.18,37,-5],[12.66,27,-7],
	[13.29,16,-12],[13.7,18,-16],[20.38,18,-16],[20.82,22,-10],
	[21.22,32,-6],[21.58,27,-25],[21.88,22,-37],[22.48,19,-36],
	[22.89,0,-38],[23.36,22,-38],[24.,21,-34]]
const SHAFT:=[
	[0.,-.69,0],[1.67,-.92,0],[2.4,-.49,0],[3.,-.88,0],[4.21,-.93,0],
	[4.78,-1.51,0],[5.05,-1.87,0],[5.36,-.71,0],[5.62,.16,0],[5.9,.09,0],
	[6.14,-.62,0],[TURN,-1.571,0],[6.75,-1.26,0],[7.3,-1.02,0],
	[8.19,-.7,0],[8.85,-.55,0],[9.54,-1.05,0],[10.17,-1.65,0],
	[10.45,-1.53,0],[10.72,-.61,0],[11.,.06,0],[11.15,-.26,0],
	[11.46,-.01,0],[11.64,-.14,0],[11.88,-.066,0],[21.24,-.066,0],
	[21.71,-.9,0],[22.39,-1.26,0],[22.89,-1.571,0],[23.45,-.82,0],[24.,-.69,0]]
const FLIGHT:=[
	[0.,1108,422],[.78,1144,375],[1.64,1075,378],[2.41,1073,458],
	[3.25,1148,469],[4.21,1217,420],[4.78,1226,443],[5.31,1207,491],
	[5.64,1246,440],[5.98,1210,355],[6.31,1112,285],[6.57,970,256],
	[6.68,950,245],[6.82,967,264],[7.08,1035,346],[7.36,1018,435],
	[8.12,979,398],[8.98,912,416],[9.64,906,466],[10.22,889,476],
	[10.56,882,454],[10.83,834,402],[11.3,847,355],[12.,923,377],
	[12.81,912,454],[13.76,841,475],[14.73,834,412],[15.62,923,317],
	[16.12,898,245],[16.41,937,279],[16.91,1033,397],[17.26,1048,447],
	[17.98,1010,512],[19.8,1010,512],
	[20.34,1081,419],[21.2,1162,363],[22.,1180,408],[23.,1092,467],[24.,1108,422]]


static func _v(a:Array)->Vector2:
	return Vector2(a[1],a[2])


## Cubic Hermite sampling with a slope limiter. A pause on two identical
## marks stays absolutely still, including the dropped net and the feet.
static func _velocity(path:Array,i:int)->Vector2:
	if i<=0 or i>=path.size()-1:return Vector2.ZERO
	var a:=(_v(path[i])-_v(path[i-1]))/float(path[i][0]-path[i-1][0])
	var b:=(_v(path[i+1])-_v(path[i]))/float(path[i+1][0]-path[i][0])
	return Vector2(2.*a.x*b.x/(a.x+b.x) if a.x*b.x>0. else 0.,2.*a.y*b.y/(a.y+b.y) if a.y*b.y>0. else 0.)


static func _track(path:Array,t:float)->Vector2:
	for i in range(1,path.size()):
		if path[i][0]<t:continue
		var length:float=path[i][0]-path[i-1][0]
		var u:=clampf((t-path[i-1][0])/length,0.,1.)
		var slope:=_velocity(path,i-1)*(1.-u)-_velocity(path,i)*u
		return _v(path[i-1]).lerp(_v(path[i]),u*u*(3.-2.*u))+slope*(length*u*(1.-u))
	return _v(path.back())


static func _window(t:float,a:float,b:float,c:float,d:float)->float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))


static func _arc(t:float,a:float,b:float)->float:
	var u:=clampf((t-a)/(b-a),0.,1.)
	return 4.*u*(1.-u)


static func _bend(a:Vector2,b:Vector2,length:float,side:float)->Vector2:
	var span:=a.distance_to(b)*.5
	var reach:=sqrt(maxf(1.,length*length-span*span))
	return a.lerp(b,.5)+a.direction_to(b).orthogonal()*reach*side


const MC_LEG_S := 0.175
const MC_ARM_S := 0.165
const MC_L_THIGH := 71.3 * MC_LEG_S
const MC_L_SHIN := 85.2 * MC_LEG_S
const MC_L_ARM_UP := 86.6 * MC_ARM_S
const MC_L_ARM_FORE := 112.0 * MC_ARM_S


static func _leg(c:CanvasItem,space:Transform2D,hip:Vector2,sole:Vector2,angle:float,coat:int,far:bool)->void:
	# Exact 2-bone IK: knee bends cleanly forward (-1.0 in right-facing Y-down coords),
	# boot sole touches `sole` directly on the meadow grass with zero floating gap!
	var knee:=Chef._solve_2bone_ik(hip,sole,MC_L_THIGH,MC_L_SHIN,-1.0)
	var tint:=Color(0.80,0.82,0.88,1.0) if far else Color.WHITE
	var thigh_tex:=Chef.coat_tex(Chef.TEX_LEG_THIGH,coat,"leg_thigh")
	var boot_tex:=Chef.coat_tex(Chef.TEX_LEG_BOOT,coat,"leg_boot")
	var t_rot:=(knee-hip).angle()-Chef.THIGH_REST
	var b_rot:=(sole-knee).angle()-Chef.BOOT_REST+angle*0.32
	Chef._draw_part_piv(c,space,thigh_tex,hip,t_rot,Vector2(24.0,18.0),MC_LEG_S,tint)
	Chef._draw_part_piv(c,space,boot_tex,knee,b_rot,Vector2(38.0,19.0),MC_LEG_S,tint)


static func _arm(c:CanvasItem,space:Transform2D,from:Vector2,to:Vector2,coat:int,far:bool,bend_sign:=1.0)->void:
	# Exact 2-bone IK: bend_sign=+1.0 bends elbow naturally down/back (NEVER hyperextending into face!)
	var elbow:=Chef._solve_2bone_ik(from,to,MC_L_ARM_UP,MC_L_ARM_FORE,bend_sign)
	var tint:=Color(0.80,0.82,0.88,1.0) if far else Color.WHITE
	var up_tex:=Chef.coat_tex(Chef.TEX_ARM_UP,coat,"arm_up")
	var fore_tex:=Chef.coat_tex(Chef.TEX_ARM_FORE,coat,"arm_fore")
	var u_rot:=(elbow-from).angle()-Chef.ARM_UP_REST
	var f_rot:=(to-elbow).angle()-Chef.ARM_FORE_REST
	Chef._draw_part_piv(c,space,up_tex,from,u_rot,Vector2(38.0,26.0),MC_ARM_S,tint)
	Chef._draw_part_piv(c,space,fore_tex,elbow,f_rot,Vector2(36.0,22.0),MC_ARM_S,tint)


static func _ellipse(c:CanvasItem,at:Vector2,rx:float,ry:float,color:Color)->void:
	var points:=PackedVector2Array()
	for i in 32:
		var p:=Vector2.from_angle(TAU*i/32.)
		points.append(at+p*Vector2(rx,ry))
	c.draw_colored_polygon(points,color)

## The rim has a front and back lip. Each thread follows a meridian
## towards the loose end of the bag. The mesh hangs in world gravity,
## trails the swing and crumples on the grass when the handle is dropped.
static func _net(c:CanvasItem,frame:Transform2D,hand:Vector2,a:float,t:float,travel:float,rest:float)->Vector2:
	c.draw_set_transform_matrix(frame)
	var direction:=Vector2.from_angle(a)
	var side:=-direction.orthogonal()
	var shaft:=hand+direction*34.
	var fall:=_window(t,10.77,11.39,21.2,21.69)
	var middle:=shaft+direction*18.
	var narrow:=lerpf(10.+3.*sin(a)*sin(a),3.7,fall)
	var half:=side*narrow
	var edge:=direction*18.
	var drag:=sin(t*TAU/24.*29.)*3.+travel*.11
	var sweep:=_window(t,5.08,5.4,5.61,5.97)+_window(t,10.28,10.64,10.91,11.3)
	var bag:=middle+Vector2(.5-drag,20.)+side*14.
	bag-=side*(9.*sweep)
	bag.x-=sweep*14.
	bag.y=minf(bag.y,-rest-1.)
	bag.x=lerpf(bag.x,middle.x-18.,fall)
	var rim:=PackedVector2Array()
	for i in 41:
		var u:=TAU*i/40.
		rim.append(middle-edge*cos(u)+half*sin(u))
	# The pouch consists of narrow translucent strips, avoiding
	# self-intersection when it swings across the edge of the hoop.
	for i in 20:
		var tri:=PackedVector2Array([rim[20+i],rim[21+i],bag])
		if absf((tri[1]-tri[0]).cross(bag-tri[0]))>.01:
			c.draw_colored_polygon(tri,Color("19899b65"))
	c.draw_colored_polygon(rim.slice(0,40),Color("a6f6f947"))
	for pass_id in 2:
		var line:=Color("2e486fb0") if pass_id==0 else Color("efffffe5")
		var width:=1.65 if pass_id==0 else .78
		for i in range(0,21,4):
			var bend:=rim[i].lerp(bag,.55)+Vector2(-1.8,1.5*(1.-fall))
			var curve:=PackedVector2Array()
			for n in 9:
				var u:=n/8.
				var p:=rim[i].lerp(bend,u).lerp(bend.lerp(bag,u),u)
				p.y=minf(p.y,-rest-1.)
				curve.append(p)
			c.draw_polyline(curve,line,width,true)
		for n in range(1,5):
			var u:=n/5.
			var curve:=PackedVector2Array()
			for i in range(0,21,2):
				var p:=rim[i].lerp(bag,u)+Vector2(-1.2,1.-fall)*sin(u*PI)
				p.y=minf(p.y,-rest-1.)
				curve.append(p)
			c.draw_polyline(curve,line,width,true)
	c.draw_polyline(rim,INK,3.55,true)
	c.draw_polyline(rim,Color("cf7735"),2.1,true)
	c.draw_polyline(rim.slice(18,39),Color("ffe886"),1.45,true)
	c.draw_polyline(rim.slice(24,30),Color("fffdea"),1.,true)
	var butt:=hand-direction*9.
	c.draw_line(butt,shaft,INK,4.8,true)
	c.draw_line(butt,shaft,Color("bc6636"),3.1,true)
	c.draw_line(butt-side*.66,shaft-side*.66,Color("ffdf91"),1.,true)
	var handle:=frame*Transform2D(a,hand)
	c.draw_set_transform_matrix(handle)
	for i in [-8,7,23,31]:
		c.draw_rect(Rect2(i,-2.45,3,5),INK)
		c.draw_rect(Rect2(i,-1.55,2,3.3),Color("bbf7e7") if i!=23 else Color("ffe091"))
	c.draw_rect(Rect2(26,-3,5,6),Color("7b3038"))
	c.draw_rect(Rect2(26,-2,4,4),Color("e75038"))
	c.draw_rect(Rect2(26,-2,3,1),Color("ffb471"))
	return frame*middle


## Two pairs of independently hinged swallowtail wings. The leading
## edge folds up while the hind wing opens a fraction of a beat later.
static func _wing(c:CanvasItem,base:Transform2D,phase:float,side:float,still:float)->void:
	var wing:=lerpf(.245+.755*(.5+.5*sin(phase+.17*side)),.62+.14*sin(phase*.18),still)
	var side_axis:=Vector2(side*wing,-.44*(1.-wing))
	var fore:=Vector2(.09*side*(1.-wing),.94)
	var tail:=lerpf(.24+.76*(.5+.5*sin(phase-.56+.1*side)),.66+.12*sin(phase*.18),still)
	c.draw_set_transform_matrix(base*Transform2D(Vector2(side*tail,-.27*(1.-tail)),Vector2.DOWN,Vector2.ZERO))
	c.draw_colored_polygon(PackedVector2Array([Vector2(0,-5),Vector2(14,-10),Vector2(15,-4),Vector2(14,0),Vector2(12,2),Vector2(12,6),Vector2(9,2),Vector2(6,2),Vector2(2,0)]),INK)
	c.draw_colored_polygon(PackedVector2Array([Vector2(1,-5),Vector2(12,-8),Vector2(12,-3),Vector2(9,0),Vector2(5,-1)]),Color("ee593f"))
	c.draw_circle(Vector2(10,-2),2.6,Color("233356"))
	c.draw_circle(Vector2(10,-2),1.55,Color("58eee1"))
	c.draw_rect(Rect2(5,-1,2,1),PAPER)
	c.draw_set_transform_matrix(base*Transform2D(side_axis,fore,Vector2.ZERO))
	c.draw_colored_polygon(PackedVector2Array([Vector2(0,-6),Vector2(4,-16),Vector2(12,-22),Vector2(19,-24),Vector2(22,-22),Vector2(22,-16),Vector2(20,-13),Vector2(19,-9),Vector2(14,-5),Vector2(8,-4),Vector2(1,-3)]),Color("1b1f41"))
	var orange:=Color("ff9445") if side>0. else Color("f67440")
	c.draw_colored_polygon(PackedVector2Array([Vector2(2,-6),Vector2(6,-15),Vector2(12,-19),Vector2(17,-20),Vector2(16,-13),Vector2(12,-8),Vector2(6,-6)]),orange)
	c.draw_colored_polygon(PackedVector2Array([Vector2(4,-8),Vector2(8,-16),Vector2(14,-18),Vector2(12,-13),Vector2(8,-9)]),Color("ffe675"))
	for tip:Vector2 in [Vector2(11,-21),Vector2(18,-15),Vector2(16,-8)]:
		c.draw_line(Vector2(2,-5),tip,Color("7f3738"),.9,true)
	for dot:Vector2 in [Vector2(19,-20),Vector2(19,-16),Vector2(17,-12),Vector2(15,-9),Vector2(12,-7)]:
		c.draw_circle(dot,1.02,PAPER)
	c.draw_rect(Rect2(10,-18,2,2),Color("ffffcb"))


static func _butterfly(c:CanvasItem,t:float,perch:Vector2)->Vector2:
	var seated:=_window(t,17.2,17.88,19.84,20.42)
	var w:=TAU*t/PERIOD
	var mid:=_track(FLIGHT,t)
	# Settle at each letter so the tap and the cloud reaction line up.
	var tap:=_window(t,6.36,6.6,6.76,7.1)+_window(t,15.76,16.04,16.2,16.58)
	var p:=mid+Vector2(6.*sin(27.*w),8.*sin(35.*w)+2.8*cos(55.*w))*(1.-tap)
	p=p.lerp(perch,seated)
	var velocity:=_track(FLIGHT,fposmod(t+.036,PERIOD))-_track(FLIGHT,fposmod(t-.036,PERIOD))
	var angle:=clampf(velocity.x*.056,-.6,.6)+.11*sin(19.*w)
	var size:=1.32+.085*sin(w*3.)
	var base:=Transform2D(lerpf(angle,-.12,seated),Vector2.ONE*size,0.,p)
	var phase:=w*99.-1.7*sin(4.*w)
	# The upward part of the final beat opens both wings at each touch.
	phase-=.74*_window(t,6.23,6.68,6.69,7.24)+3.04*_window(t,15.23,16.12,16.13,17.23)
	for sign_x:float in [-1.,1.]:_wing(c,base,phase,sign_x,seated)
	c.draw_set_transform_matrix(base)
	c.draw_line(Vector2(0,0),Vector2(0,-10),INK,3.,true)
	c.draw_circle(Vector2(0,-10),2.2,INK)
	c.draw_rect(Rect2(-.6,-8.,1.,4.),Color("ffc255"))
	for sign_x:float in [-1.,1.]:
		c.draw_line(Vector2(0,-11),Vector2(sign_x*2.9,-16.5),INK,1.,true)
		c.draw_circle(Vector2(sign_x*2.9,-16.5),.86,Color("542438"))
		c.draw_line(Vector2(0,-3),Vector2(sign_x*3.,0),INK,.72,true)
	return p

static func _leaf_trail(c:CanvasItem,t:float,x:float,at:float,count:int,side:float)->void:
	for i in count:
		var u:=(t-at-.018*(i%4))/(.35+(i%5)*.069)
		if u<=0. or u>=1.:continue
		var v:=side*(16+i*13%71)
		var where:=Vector2(x+v*u,GROUND-4.*u*(1.-u)*(13+i*29%46))
		c.draw_set_transform_matrix(Transform2D(.8*i+u*7.,where))
		var tint:=Color("eeeb78" if i%3==0 else "83b948",1.-u*u)
		c.draw_colored_polygon(PackedVector2Array([Vector2(-5,1),Vector2(-1,-2),Vector2(4,-1),Vector2(0,2)]),tint)
		c.draw_line(Vector2(-4,1),Vector2(2,0),Color("fff9a9",1.-u*u),.9,true)


static func _foot(far:bool,phase:float,run:float,jump:float,crash:float,sit:float,settle:float)->Vector3:
	var u:=fposmod(phase+(.5 if far else 0.),1.)
	var arc:=clampf((u-.47)/.53,0.,1.)
	var swing:=arc*arc*arc*(10.+arc*(-15.+6.*arc))
	var pitch:=-.20*sin(TAU*arc)*run
	# Exact stride distance matches `phase = (x - 936) * facing / (43 * SCALE)` -> zero foot-sliding!
	var x:=(5.5 if far else -5.5)+run*(.235-u+swing)*43.
	var y:=-pow(maxf(0.,sin(PI*arc)),1.35)*run*9.0
	x=lerpf(x,18. if far else -15.,jump)
	y=lerpf(y,-5.5 if far else -14.,jump)
	pitch=lerpf(pitch,-.42 if far else .62,jump)
	x=lerpf(x,-14. if far else -21.,crash)
	y=lerpf(y,(-8. if far else -17.)+settle*(5. if far else 11.),crash)
	pitch=lerpf(pitch,.82 if far else .64,crash)
	# Natural 3/4 seated grass perspective: both legs extend comfortably forward within 2-bone reach,
	# heels/soles resting cleanly ON the meadow grass (y=0) with natural relaxed knee bend!
	x=lerpf(x,23.5 if far else 15.0,sit)
	y=lerpf(y,-1.5 if far else 0.5,sit)
	pitch=lerpf(pitch,-.22 if far else -.15,sit)
	return Vector3(x,y,pitch)


static func _eyes(look:int,t:float)->int:
	if t>=10.85 and t<12. or t>=13.11 and t<13.36:return 4
	for moment:float in [.52,2.28,5.91,6.9,9.67,12.33,14.44,15.32,17.58,18.12,20.27,21.52,22.89]:
		if absf(moment-t)<.063:return 4
	if t>=4.43 and t<5.56 or t>=9.88 and t<10.82:return 2
	if t>=12. and t<12.52:return 3
	if t>=18.37 and t<20.11 or t>=2.45 and t<3.7:return 1
	return look%4


func paint(c:CanvasItem,seconds:float)->void:
	var t:=fposmod(seconds,PERIOD)
	var w:=TAU*t/PERIOD
	var look:=Robot.current_look(c)
	var coat:=look/16
	var hat:=look/4%4
	var facing:=-1. if t>=TURN and t<22.89 else 1.
	var turn:=clampf(1.-minf(absf(t-TURN),absf(t-22.89))/.25,0.,1.)
	var x:=_track(PATH,t).x
	var vx:=(_track(PATH,t+.035).x-_track(PATH,t-.035).x)/.07
	var run:=smoothstep(4.,48.,absf(vx))*(1.-_window(t,10.57,10.95,13.2,13.52))
	var jump:=_arc(t,7.75,8.78)+_arc(t,10.06,11.)
	var leap:=31.*_arc(t,7.75,8.78)+47.*_arc(t,10.06,11.)+5.*_arc(t,11.,11.29)
	var fallen:=_window(t,10.72,11.,12.29,13.3)
	var folding:=_window(t,12.45,13.24,20.64,21.61)
	var sitting:=_window(t,12.85,13.38,20.47,21.53)
	var pant:=_window(t,13.31,13.97,15.21,16.21)
	var breath:=sin((t-13.4)*9.2)*pant
	var settle:=smoothstep(11.14,12.21,t)
	var brace:=_window(t,2.1,2.57,2.63,3.)
	brace+=_window(t,4.95,5.56,5.73,6.38)+_window(t,7.1,7.52,7.54,7.81)
	brace+=_window(t,8.62,8.89,8.91,9.26)+_window(t,9.57,9.95,9.99,10.16)
	var phase:=(x-936.)*facing/(43.*SCALE)
	# Standing/running hip strictly inside 2-bone IK reach so boots NEVER hover above grass shadow!
	var hip_y:=-23.6+3.8*brace-2.2*run*absf(sin(TAU*phase))+.45*sin(10.*w)
	hip_y=lerpf(hip_y,-15.5-settle*1.5,fallen)
	hip_y=lerpf(hip_y,-11.4+.6*breath,folding)
	var tilt:=_track(ATTITUDE,t)
	var body_angle:=tilt.x+.04*run*sin(phase*TAU)+.048*breath
	var head_angle:=tilt.y+.045*breath+.018*sin(9.*w)
	var hip:=Vector2(0,hip_y)
	var body:=Transform2D(body_angle,hip).translated_local(Vector2(0,-39))
	var head:=body*Transform2D(head_angle,Vector2(.64*sin(6.*w),breath*1.4))
	var root:=Transform2D(0.,Vector2(facing,1.)*SCALE,0.,Vector2(x,GROUND-leap*SCALE))
	var hold:=_track(GRIP,t)+Vector2(.2,2.)*(run*sin(TAU*phase)+.43*breath)
	# While resting on grass, far hand rests naturally forward by lap/grass
	hold=hold.lerp(Vector2(15.0,-6.5+breath*.5),sitting)
	var net_angle:=_track(SHAFT,t).x+.025*sin(w*8.)*(1.-fallen)*(1.-folding)
	var loose:=_window(t,11.12,11.57,21.11,21.41)
	var abandoned:=Vector2((x-918.)/SCALE,-3.35)
	var grip:=hold.lerp(abandoned,loose)
	var eyes:=_eyes(look,t)
	var seat:=_window(t,17.46,17.96,19.96,20.25)
	if seat>0.:head.origin.y+=.67*seat
	var view:=0 if turn>.4 else 5
	crown=root*head*Vector2([-1.,4.,-2.,0.][hat],[-29.,-26.,-27.,-26.][hat])
	gaze=root*head*Vector2(0. if view==0 else 8.,-1.)
	var shadow:=Vector2(x+facing*(fallen*23.+sitting*6.),GROUND+2.)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
	_ellipse(c,shadow,51.+18.*fallen-11.*jump,7.,Color("45703d38"))
	_ellipse(c,shadow,36.+14.*fallen-16.*jump,4.,Color("304f494c"))
	if loose>.05:_ellipse(c,Vector2(873,GROUND+1.),57.,4.,Color("41503f",.21*loose))
	for beat:float in [3.,3.46,4.,4.56,5.54,7.72,8.81,10.05,11.0,11.26,21.57,22.2]:
		if t<beat or t>beat+.85:continue
		var side:=-1. if beat<6.9 else 1.
		_leaf_trail(c,t,_track(PATH,beat).x,beat,7 if beat==11. else 3,side)
	if t>=11. and t<11.9:_leaf_trail(c,t,917.,11.,9,-1.)
	var far:=_foot(true,phase,run,jump,fallen,folding,settle)
	var near:=_foot(false,phase,run,jump,fallen,folding,settle)
	var seated_front := folding > 0.35
	_leg(c,root,body*Vector2(4.5,38.5),Vector2(far.x,far.y),far.z,coat,true)
	if not seated_front:
		_leg(c,root,body*Vector2(-4.5,38.5),Vector2(near.x,near.y),near.z,coat,false)
	net_mouth=_net(c,root,grip,net_angle,t,vx*facing,-leap)
	_arm(c,root,body*Vector2(9,23),hold,coat,true,1.0)
	c.draw_set_transform_matrix(root*body)
	var streamer:=Vector2(-39.-5.*run,17.-2.65*sin(7.*w)-6.*run)
	var mid:=Vector2(-27.-4.*run,17.+3.*sin(7.*w+.91)-5.*run)
	var hem:=PackedVector2Array([Vector2(-10,19),mid,streamer])
	c.draw_polyline(hem,INK,6.)
	c.draw_polyline(hem,Color("d74b37"),4.3)
	c.draw_polyline(PackedVector2Array([hem[0]+Vector2.UP,mid+Vector2.UP,streamer+Vector2.UP]),Color("ffd17f"),1.25)
	c.draw_line(streamer+Vector2(4,-2),streamer+Vector2(-2,-4),INK,2.6)
	c.draw_line(streamer+Vector2(4,-2),streamer+Vector2(-2,-4),Color("ff6953"),1.15)
	# Unified Live2D Chef Robot torso, jetpack, head, and swappable hat.
	var jet_tex := Chef.coat_tex(Chef.TEX_JETPACK, coat, "jetpack")
	Chef._draw_part_piv(c, root * body, jet_tex, Vector2(-13.0, 23.0), -0.06, Vector2(48.0, 66.0), 0.20, Color.WHITE)
	var torso_tex := Chef.coat_tex(Chef.TEX_TORSO, coat, "torso")
	Chef._draw_part_piv(c, root * body, torso_tex, Vector2(0.0, 41.0), 0.0, Vector2(68.0, 134.0), 0.235, Color.WHITE)
	if seated_front:
		# Draw near leg cleanly IN FRONT of the apron hem when seated so 3/4 seated perspective reads naturally!
		_leg(c,root,body*Vector2(-2.5,39.0),Vector2(near.x,near.y),near.z,coat,false)
	var expr := "hurt" if fallen > 0.4 else ("blink" if eyes == 4 else ("happy" if eyes == 1 else ("focus" if eyes == 2 else "normal")))
	var gaze_dir := Vector2(0.0 if view == 0 else 0.7, clampf((_track(FLIGHT, t).y - (GROUND - 65.0 * SCALE)) / 240.0, -0.6, 0.5))
	var head_space := root * head * Transform2D(0.0, Vector2(0.78, 0.78), 0.0, Vector2(0.0, 9.0))
	Chef.draw_head_and_hat(c, head_space, Transform2D.IDENTITY, coat, hat, eyes % 4, t, gaze_dir, expr, -body_angle * 0.25, Color.WHITE)
	var support:=_window(t,4.16,4.79,5.76,6.33)+_window(t,9.41,10.16,10.93,11.16)
	var close:=body*Vector2(-5.-11.*run*sin(TAU*phase-.59),44.-3.*run)
	close=close.lerp(hold-Vector2.from_angle(net_angle)*8.,support)
	close=close.lerp(Vector2(22.,-3.),fallen)
	# Relaxed seated hand resting softly forward on bent knee (zero behind-the-back kinked elbow!)
	close=close.lerp(Vector2(8.5,-9.5+breath*.5),sitting)
	# Gentle joyful chest-wonder gesture when butterfly perches on Chef's hat
	var wonder:=_window(t,17.84,18.4,19.55,20.16)
	close=close.lerp(Vector2(10.0,-22.0),wonder)
	_arm(c,root,body*Vector2(-7,23),close,coat,false,1.0)
	butterfly=_butterfly(c,t,crown)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
