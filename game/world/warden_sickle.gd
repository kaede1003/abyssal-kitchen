extends RefCounted
## B003. Each shoulder, thorned forearm and cutting edge has 31 baked
## orthographic views. The model turns on the axis between two hinges.
## Its tip never leaves that axis. The collision sampler uses the same
## projection as the pigment, even during a high or low fracture cut.
const ART=preload("res://game/art/keepers/B003_sickles.png")
const Combo=preload("res://game/world/warden_combo_pose.gd")
const Fracture=preload("res://game/world/warden_fracture_pose.gd")
const FRAME:=Vector2(368,236)
const CELLS:=[Rect2(232,136,136,64),Rect2(0,136,232,100),Rect2(0,0,368,136)]
const CENTERS:=[Vector2(28,29),Vector2(25,49),Vector2(32,42)]
const PARTS:=[["sickle_l","hook_l","blade_l"],["sickle_r","hook_r","blade_r"]]
const ENDS:=[Vector2(25,409),Vector2(518,408)]
const VIEWS:=31
const TURN:=PI/36.


static func replaced(r,root:int)->bool:
	var name:String=r.bones[root]
	return name in PARTS[0] or name in PARTS[1]


## Return the selected camera indices for shoulder, forearm and wrist.
## Windup shows the broad enamel. The wrist turns over during the cut
## and the elbow rolls the other way to follow through.
static func views(s:Dictionary,t:float,hand:int)->Vector3i:
	var side:=1. if hand==0 else -1.
	var breath:=t*3.7+hand*1.7
	var shoulder:=.31*sin(breath+.71)
	var elbow:=.27*cos(breath)
	var wrist:=.21*sin(breath-.85)
	var draw:=0.
	var cut:=0.
	var snap:=0.
	if s.has("combo"):
		var combo:Dictionary=s.combo
		var drive:=Combo._drive(combo.clock,Combo.SCORES[combo.style],1<<hand)
		draw=drive.x*(1.-drive.y)
		cut=drive.x*drive.y
		snap=drive.z*drive.x
		wrist+=.43*float(combo.flash)*side
	elif s.has("crush"):
		var beat:=Fracture.phase(s.crush,hand==1)
		draw=beat.x
		cut=beat.y
		snap=sin(PI*smoothstep(-.128,.018,float(s.crush.clock)-s.crush.hit-hand*s.crush.follow))-.59*beat.z
	else:
		var beat:Dictionary=s.get("beat",{})
		draw=beat.get("load",s.get("q",0.))
		cut=beat.get("impact",s.get("hit",0.))
		snap=.52*float(beat.get("lag",draw))
		wrist-=.32*float(s.get("open",0.))
	var effort:=clampf(draw+cut,0.,1.)
	var rotation:=Vector3(shoulder,elbow,wrist)*(1.-effort)
	rotation+=side*(Vector3(-.66,.90,-.82)*draw+Vector3(.81,-1.02,1.09)*cut+Vector3(.59,.52,1.18)*snap)
	var frames:=Vector3i((rotation/TURN).round())+Vector3i.ONE*15
	frames=frames.clampi(0,VIEWS-1)
	if s.has("outgoing"):
		var from:Dictionary=s.outgoing
		var before:=Vector3(views(from.pose,from.time,hand))
		return Vector3i(before.lerp(Vector3(frames),from.weight).round())
	return frames


static func _axis(r,id:int,hand:int,part:int)->Vector2:
	var end:Vector2=(ENDS[hand]-r.center)*r.unit if part==2 else r.tip[id]
	return (end-r.pivot[id]).normalized()


## Refinement only on the two mine contacts. The iterative arm pose can
## stop short when the elbow folds almost flat. Constrain the wrist to
## a circle about the rock, then solve the elbow on its original side.
static func _cross(a:Vector2,b:Vector2,ra:float,rb:float,reference:Vector2)->Vector2:
	var d:=maxf(.0001,a.distance_to(b))
	var tangent:=a.direction_to(b)
	var along:=clampf((d*d+ra*ra-rb*rb)/(2.*d),-ra,ra)
	var side:=-1. if tangent.cross(reference-a)<0. else 1.
	return a+tangent*along+tangent.rotated(PI*.5)*(side*sqrt(maxf(0.,ra*ra-along*along)))


static func _rock(r,bones:Array[Transform2D],s:Dictionary,center:Vector2,hand:int)->void:
	var record:Dictionary=s.crush
	var age:float=record.clock-record.hit-hand*record.follow
	if age<=-.081 or age>=.107:return
	var blend:=smoothstep(-.081,-.006,age)*(1.-smoothstep(.022,.107,age))
	var goal:=center+Fracture.impact(record,hand==1)-Vector2(s.x,s.height)
	var points:=PackedVector2Array()
	var ids:=PackedInt32Array()
	for part in PARTS[hand]:
		var id:int=r.bones.find(part)
		ids.append(id)
		points.append(bones[id]*r.pivot[id])
	points.append(bones[ids[2]]*Fracture.tip(r,3,hand==1,false))
	var a:=points[0].distance_to(points[1])
	var b:=points[1].distance_to(points[2])
	var c:=points[2].distance_to(points[3])
	var wrist:=goal+goal.direction_to(points[2])*c
	var reach:=clampf(wrist.distance_to(points[0]),absf(a-b)+.001,a+b-.001)
	if absf(wrist.distance_to(points[0])-reach)>.0001:
		wrist=_cross(points[0],goal,reach,c,points[2])
	var elbow:=_cross(points[0],wrist,a,b,points[1])
	var targets:=[points[0],elbow,wrist,goal]
	var pivot:=points[0]
	for i in 3:
		var link:=points[i+1]-points[i]
		var rotation:=link.angle_to(targets[i+1]-targets[i])*blend
		var turn:=Transform2D(rotation,pivot).translated_local(-points[i])
		bones[ids[i]]=turn*bones[ids[i]]
		pivot+=link.rotated(rotation)


## The body squash affects the locations of the joints, never the
## curving blade. Rebuild a perpendicular basis about its hinge pair.
## Z relief belongs to the model. Only its central section is collidable.
static func align(r,bones:Array[Transform2D],s:Dictionary,t:float,center:=Vector2.ZERO)->void:
	# The long, translucent far wing follows the back of the thorax
	# when the whole chest leans past the planted feet.
	var wing:int=r.bones.find("wing_l")
	var hem:int=r.bones.find("hem_l")
	var pin:Vector2=bones[r.bones.find("thorax")]*((Vector2(238,315)-r.center)*r.unit)
	var drift:Vector2=pin-bones[wing]*r.pivot[wing]
	bones[wing]=bones[wing].translated(drift)
	bones[hem]=bones[hem].translated(drift)
	var near:int=r.bones.find("wing_r")
	var fringe:int=r.bones.find("hem_r")
	var tuck:Vector2=bones[r.bones.find("thorax")]*((Vector2(286,258)-r.center)*r.unit)-bones[near]*r.pivot[near]
	bones[near]=bones[near].translated(tuck)
	bones[fringe]=bones[fringe].translated(tuck)
	var rear:int=r.bones.find("heel_r")
	var hip:Vector2=bones[0]*((Vector2(431,494)-r.center)*r.unit)
	bones[rear]=bones[rear].translated(hip-bones[rear]*r.pivot[rear])
	for hand in 2:
		if s.has("crush"):_rock(r,bones,s,center,hand)
		var frames:=views(s,t,hand)
		for part in 3:
			var id:int=r.bones.find(PARTS[hand][part])
			var pose:=bones[id]
			var axis:=_axis(r,id,hand,part)
			var forward:=pose.basis_xform(axis)
			var width:=forward.length()*signf(pose.determinant())*cos((frames[part]-15)*TURN)
			var projected:=Transform2D(forward.angle(),Vector2(forward.length(),width),0.,pose*r.pivot[id])
			bones[id]=projected.rotated_local(-axis.angle()).translated_local(-r.pivot[id])
			if part==2:
				var barb:int=r.bones.find("barb_l" if hand==0 else "barb_r")
				bones[barb]=bones[id]


static func cell(hand:int,part:int,view:int)->Rect2:
	var n:=view+hand*VIEWS
	var rect:Rect2=CELLS[part]
	rect.position+=FRAME*Vector2(n%8,floori(n/8.))
	return rect


static func draw(c:CanvasItem,r,bones:Array[Transform2D],s:Dictionary,t:float,ink:Color,front:bool)->void:
	# The far shoulder is behind the thorax. Its long arm can still sweep
	# across the near shoulder when the second blade crosses the first.
	for hand in [1,0]:
		var frames:=views(s,t,hand)
		for part in 3:
			if front!=(hand==0 or part==2):continue
			var id:int=r.bones.find(PARTS[hand][part])
			var pose:=bones[id]
			var axis:=_axis(r,id,hand,part)
			var forward:=pose.basis_xform(axis)
			var across:=signf(pose.determinant())*(1. if hand==0 else -1.)
			var k:float=forward.length()*r.unit
			c.draw_set_transform(pose*r.pivot[id],forward.angle(),Vector2(k,across*k))
			var rect:=cell(hand,part,frames[part])
			var tone:=ink*Color(.85,.81,.92) if not front else ink
			c.draw_texture_rect_region(ART,Rect2(-CENTERS[part],rect.size),rect,tone)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
