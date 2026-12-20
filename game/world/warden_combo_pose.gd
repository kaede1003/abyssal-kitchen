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


static func _mantis(pose:Dictionary,s:Dictionary,t:float,score:Array,clock:float)->void:
	var left:=_drive(clock,score,1)
	var right:=_drive(clock,score,2)
	var held:=maxf(left.x,right.x)
	var slam:=maxf(left.z,right.z)
	var both:=minf(left.x,right.x)
	var load:=maxf(left.x*(1.-left.y),right.x*(1.-right.y))
	var weight:=left.x*(1.-2.*left.y)-right.x*(1.-2.*right.y)
	var low:=clampf((float(s.combo.low)+3.)/56.,-.75,1.)
	var breath:=sin(t*5.7)
	var core:=transfer(clock,score)
	pose.body=[.054*weight-.058*slam+.074*(core.x-core.y),
		1.8*load-3.5*slam+4.*core.x-6.*core.y+2.1*core.z,
		2.1*load+3.1*core.x+2.8*core.y-2.1*core.z+.67*breath]
	pose.thorax=.177*weight+.09*load-.23*slam
	pose.neck=-.16*weight-.084*load+.14*slam
	pose.crown=.157*weight+.16*sin(11.*t)*(.3+.7*held)
	_arm(pose,"l",left,low,0.,t)
	_arm(pose,"r",right,low,2.,t)
	pose.wing_l=[.14*load+.21*both-.21*slam+.061*sin(14.*t),1.4,0.]
	pose.wing_r=-.17*load-.16*both+.27*slam-.062*sin(14.*t-.25)
	pose.hem_l=.22*weight-.18*load
	pose.hem_r=.23*weight+.19*load
	pose.tail=.16*weight+.21*load-.25*slam-.19*transfer(clock-.095,score).y
	var step:=sin(s.gait.phase)*smoothstep(18.,135.,s.gait.speed)
	pose.foot_l=.14*step-.084*weight+.12*load
	pose.foot_r=-.16*step+.091*weight-.15*load
	pose.spur_l=-.1*load+.12*step
	pose.spur_r=.11*load-.14*step
	pose.heel_l=.09*weight+.21*step
	pose.heel_r=-.086*weight-.17*step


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
		# Dip the chest and sweep the extended antler through the ground
		# before the second spring. The planted hooves are solved last.
		pose.body=[.128*wind-.235*hit+.05*flash+.061*core.z,4.*wind-8.*core.y+2.*core.z,
			4.*core.x+5.*hit-3.*core.z]
		pose.neck=.16*wind-.56*hit-.18*flash
		pose.face=-.14*wind-.12*hit
		pose.antler=.17*wind-.35*hit
		pose.horn=.08*wind-.13*hit
		var pin:=Vector2(-20.,-100.)*(125./669.)
		var drift:Vector2=(pin.rotated(-pose.neck)-pin)*.78
		pose.mane=[-pose.neck+.12*hit+.09*flash,drift.x,drift.y]
		pose.tail=.26*wind+.32*lag.y-.19*lag.z+.25*flash
		pose.tassel=-.21*hit-.27*flash+.09*sin(10.*t)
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
