extends RefCounted
## A beat is [start of swing, cutting time, hand mask]. The first windup
## begins during the approach. Both the renderer and collision sampler
## evaluate the same channels, including the pauses between the strokes.
const SCORES := {
	"shears":[[.19,.185,1],[.54,.168,2],[1.16,.25,3]],
	"pursue":[[.32,.20,3],[.97,.16,2],[1.27,.154,1],[1.92,.22,3]],
	"frost":[[.31,.23,1],[1.21,.205,1]],
	"talons":[[.28,.18,1],[.74,.18,2],[1.23,.23,3]]
}


static func _drive(clock:float,score:Array,mask:int)->Vector3:
	var power:=0.
	var arc:=0.
	var coverage:=0.
	for i in score.size():
		var row:Array=score[i]
		if (int(row[2])&mask)==0:continue
		var before:=.76 if i==0 else .28
		var side:=clock-float(row[0])
		var f:=smoothstep(-before,-.038,side)
		var recover:=1.-smoothstep(row[1]+.032,row[1]+.295,side)
		var w:=f*recover
		if w<=0.:continue
		# Overlap between the previous recovery and the next backswing
		# must pass through the intermediate angles, never switch hands
		# mid-frame. During an actual cut the earlier beat is finished.
		arc+=w*smoothstep(.0,row[1],side)
		power+=w
		coverage=1.-(1.-coverage)*(1.-w)
	if power==0.:return Vector3.ZERO
	arc/=power
	return Vector3(coverage,arc,sin(arc*PI))


## A different phase for each link, with the hips leading the wrist.
## X = brace, Y = drive through the target, Z = catch the returning weight.
static func transfer(clock:float,score:Array)->Vector3:
	var out:=Vector3.ZERO
	for row in score:
		var t:=clock-float(row[0])
		var end:float=row[1]
		var brace:=smoothstep(-.46,-.12,t)*(1.-smoothstep(-.12,.013,t))
		var push:=smoothstep(-.115,end*.5,t)*(1.-smoothstep(end*.76,end+.164,t))
		var settle:=smoothstep(end-.016,end+.137,t)*(1.-smoothstep(end+.137,end+.32,t))
		out=out.max(Vector3(brace,push,settle))
	return out


static func _arm(pose:Dictionary,side:String,lift:Vector3,low:float,lead:float,t:float) -> void:
	# Source bind angles. The long forearm must turn the wrist without
	# folding the blade; all three remaining bends are shoulder-relative.
	var left:=side=="l"
	var base:=Vector3(2.546,-1.558,2.035) if left else Vector3(.429,-1.133,1.30)
	var load:=Vector3(3.59,-2.33,4.33) if left else Vector3(-.7,-1.51,.48)
	var cut:=Vector3(2.18,-3.30-1.03*low,1.13) if left else Vector3(1.97,-3.01-.83*low,3.85)
	var lift_hand:=lift.x
	var u:=lift.y
	var drive:=load.lerp(cut,u)
	drive.y-=.56*lift.z*low
	drive.z+=.32*low*lift.z*(1. if left else -1.)
	var r:=base.lerp(drive,lift_hand)-base
	var rest:=1.-lift_hand
	var lean:=float(pose.thorax)+float(pose.body[0])
	pose["sickle_"+side]=r.x-lean*lift_hand+.078*rest*sin(4.*t+lead)
	pose["hook_"+side]=r.y-r.x+.14*rest*cos(4.3*t+lead)
	pose["blade_"+side]=r.z-r.y+.08*rest*sin(5.*t+lead)
	pose["barb_"+side]=0.


## A spur is a rigid spear below its knee. Bend the lower link to the
## sampled floor instead of letting the diagonal body drive spear it.
## The opposite side folds up for the passing step.
static func _spur(p:Dictionary,s:Dictionary,left:bool,step:float)->void:
	var g:Dictionary=s.gait
	if not g.grounded:return
	var limb:float=p.foot_l if left else p.foot_r
	var side:=1. if left else -1.
	var unit:=99./558.
	var hip:=(Vector2(-59,114) if left else Vector2(4,128))*unit
	var thigh:=(Vector2(-79,-33) if left else Vector2(81,10))*unit
	var shaft:=(Vector2(-87,232) if left else Vector2(111,193))*unit
	var rotation:float=p.body[0]
	var root:=Vector2(p.body[1],p.body[2])
	var knee:=root+(hip+thigh.rotated(limb)).rotated(rotation)
	var ground_y:float=(g.get("floor",s.height+61.*g.scale)-s.height)/g.scale
	var height:=clampf(ground_y,50.,66.)-knee.y-8.7*maxf(0.,side*step)
	# The stilt starts to change direction before it reaches full extension.
	var a:=asin(clampf(height/shaft.length(),.24,.982))
	var bend:float=(PI-a if left else a)-shaft.angle()-rotation-limb
	if left:p.spur_l=bend
	else:p.spur_r=bend

static func _mantis(pose:Dictionary,s:Dictionary,_t:float,score:Array,clock:float)->void:
	var left:=_drive(clock,score,1)
	var right:=_drive(clock,score,2)
	var slam:=maxf(left.z*left.x,right.z*right.x)
	var both:=minf(left.x,right.x)
	var load:=maxf(left.x*(1.-left.y),right.x*(1.-right.y))
	var weight:=left.x*(1.-2.*left.y)-right.x*(1.-2.*right.y)
	var low:=clampf((float(s.combo.low)+3.)/56.,-.75,1.)
	var core:=transfer(clock,score)
	var lag:=transfer(clock-.085,score)
	var lunge:=0.
	var cross:=0.
	var step:=0.
	# A diagonal pass, the other shoulder's riposte, then both arms
	# accelerate through the low target. The pelvis always leads.
	for i in score.size():
		var entry:Array=score[i]
		var elapsed:float=clock-entry[0]
		var duration:float=entry[1]
		var hand:float=1. if entry[2]==1 else (-1. if entry[2]==2 else .0)
		var accent:=smoothstep(-.23,-.085,elapsed)*(1.-smoothstep(-.06,duration*.43,elapsed))
		var drive:=smoothstep(-.087,duration*.52,elapsed)*(1.-smoothstep(duration*.81,duration+.21,elapsed))
		var snap:=smoothstep(duration*.51,duration,elapsed)*(1.-smoothstep(duration+.04,duration+.27,elapsed))
		var finisher:=i==score.size()-1
		lunge+=drive*(1.28 if finisher else .93)
		cross+=hand*(accent-.81*drive+.21*snap)
		step+=(hand if hand!=0. else (-1. if finisher else .84))*(accent-.67*drive)
	# Keep both sharp edges on the intended trajectory while transferring
	# weight from the coiled hind legs to the planted front leg.
	pose.body=[.066*weight-.077*slam+.086*(core.x-core.y)+.034*cross,
		2.6*load-2.6*slam+4.7*core.x-6.8*lunge+3.6*core.z,
		1.5*load+3.7*core.x+3.4*lunge-3.*core.z-2.2*cross]
	pose.thorax=.164*weight+.107*load-.226*slam+.077*cross
	pose.neck=-.18*weight-.11*load+.176*slam-.07*cross
	pose.crown=.18*weight+.175*lag.x-.17*lag.y+.11*lag.z
	_arm(pose,"l",left,low,0.,clock)
	_arm(pose,"r",right,low,2.,clock)
	pose.wing_l=[.187*load+.23*both-.27*slam+.16*lag.z+.073*cross,1.4,0.]
	pose.wing_r=-.18*load-.19*both+.31*slam-.17*lag.z+.082*cross
	pose.hem_l=.225*weight-.22*load+.14*lag.y
	pose.hem_r=.238*weight+.21*load-.16*lag.y
	pose.tail=.15*weight+.231*load-.19*slam-.215*lag.y+.128*lag.z
	pose.foot_l=.23*step-.081*weight+.145*load
	pose.foot_r=-.251*step+.093*weight-.14*load
	pose.spur_l=-.125*load+.164*step-.156*lag.y
	pose.spur_r=.116*load-.177*step+.157*lag.y
	pose.heel_l=.085*weight+.256*step+.13*lag.y
	pose.heel_r=-.082*weight-.22*step-.14*lag.y
	_spur(pose,s,true,step)
	_spur(pose,s,false,step)


static func _strike(no:int,pose:Dictionary,s:Dictionary,t:float,score:Array,clock:float)->void:
	if no==3:
		_mantis(pose,s,t,score,clock)
		return
	var action:=_drive(clock,score,3)
	var wind:=action.x*(1.-action.y)
	var hit:=action.x*action.y
	var flash:float=s.combo.flash
	var core:=transfer(clock,score)
	var lag:=transfer(clock-.105,score)
	if no==8:
		# The first lunge is a deliberate rear, with a long gather. The
		# returning lunge plants the other foot and drives lower and sooner.
		var reply:=smoothstep(.66,.919,clock)
		var gather:=wind*(1.-core.y)
		var stride:=sin(PI*action.y)*action.x
		var force:=1.+.13*reply
		var spring:=core.x+flash*.4
		pose.body=[.17*gather-.207*hit+.09*flash+.086*core.z-.044*stride*reply,
			6.5*gather-9.4*core.y*force+4.3*core.z,
			2.8*spring-3.8*gather+5.4*hit+2.1*stride*reply-3.6*core.z]
		pose.neck=.17*wind-.568*hit-.13*flash-.09*stride*reply
		pose.face=-.12*wind-.1*hit+.053*core.z
		pose.ear=-.31*gather+.25*lag.y-.21*lag.z
		pose.antler=.168*wind-.346*hit+.115*lag.z-.064*stride*reply
		pose.horn=.08*wind-.13*hit
		var pin:=Vector2(-20.,-100.)*(125./669.)
		var drift:Vector2=(pin.rotated(-pose.neck)-pin)*.78
		pose.mane=[-pose.neck+.139*hit+.11*flash,drift.x,drift.y]
		pose.tail=.3*wind+.31*lag.y-.288*lag.z+.21*flash
		pose.tassel=-.29*hit-.32*flash+.18*lag.z
		pose.tip=.32*core.x-.28*lag.y+.19*lag.z
	else:
		var near:=_drive(clock,score,1)
		var far:=_drive(clock,score,2)
		pose.body=[.16*wind-.22*hit+.15*flash+.072*core.z,4.*wind-9.*core.y+1.5*core.z,
			6.*core.y-5.*core.x-4.*core.z-2.*flash]
		pose.wing=-.38*wind+.51*hit+.24*flash+.064*sin(11.*t)
		pose.quills=-.27*wind+.15*hit-.35*flash
		pose.far=.31*wind-.45*hit-.42*flash
		pose.talon=near.x*(1.16-1.86*near.y)
		pose.talon_far=far.x*(.93-1.64*far.y)
		pose.claws=near.x*(.33-.57*near.y)
		pose.bill=.15*hit-.11*wind
		pose.crest=.086*wind-.12*hit
		pose.stream=.16*wind-.53*flash+.18*hit
		pose.ribbon=-.35*flash+.19*sin(8.*t)+.32*lag.y-.18*lag.z


static func apply(no:int,pose:Dictionary,s:Dictionary,t:float)->void:
	var score:Array=SCORES[s.combo.style]
	var clock:float=s.combo.clock
	var end:float=score[-1][0]+score[-1][1]
	var blend:=smoothstep(-.84,-.42,clock)*(1.-smoothstep(end+.15,end+.335,clock))
	if blend<=0.:return
	var previous:Dictionary=pose.duplicate() if blend<1. else {}
	_strike(no,pose,s,t,score,clock)
	if blend==1.:return
	# Blend local joint angles/offsets, never interpolate a skinned image.
	for key in pose:
		var a:Variant=previous.get(key,0.)
		var b:Variant=pose[key]
		if b is Array or a is Array:
			var from:Array=a if a is Array else [a,0.,0.]
			var to:Array=b if b is Array else [b,0.,0.]
			pose[key]=[lerpf(from[0],to[0],blend),lerpf(from[1],to[1],blend),lerpf(from[2],to[2],blend)]
		else:pose[key]=lerpf(a,b,blend)
