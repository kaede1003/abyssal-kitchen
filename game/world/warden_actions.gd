extends RefCounted
## Physical joints set the mounting point. The cel changes the view of the
## attached object at that point; it never scales the illustration to fit.
const Sheet=preload("res://game/world/warden_cels.gd")
const Score=preload("res://game/world/warden_combo_pose.gd")
const Fracture=preload("res://game/world/warden_fracture_pose.gd")
const FOLDER:="res://game/art/keepers/frames/"


static func key(no:int,bone:String)->String:
	return "B%03d_"%no+bone


static func texture(stem:String)->Texture2D:
	return load(FOLDER+stem+".png")


static func sample(no:int,part:String,s:Dictionary,t:float)->int:
	if s.has("take"):
		var track=preload("res://game/world/warden_reel.gd")
		var id:=track.index_of(no,s)
		if id.x>=0:
			t=track.clock(s.take.style,id.y)
			s=track.phase(no,s.take.style,id.y,s.take.level)
	var name:=key(no,part)
	var count:int=Sheet.DATA[name][0]
	if no==14:return posmod(roundi(s.get("turn",0.)),count)
	var wind:float=s.get("q",0.)
	var hit:float=s.get("hit",0.)
	var flow:=0.
	var far:=part in ["far","wing_r","fan_r"]
	var g:Dictionary=s.get("gait",{})
	var stride:=sin(float(g.get("phase",0.)))*smoothstep(3.,86.,g.get("speed",0.))
	if s.has("combo"):
		var combo:Dictionary=s.combo
		var beat:=Score._drive(combo.clock,Score.SCORES[combo.style],2 if far else 1)
		wind=beat.x*(1.-beat.y)
		hit=beat.x*beat.y
		flow=beat.z*beat.x+.31*combo.flash
	elif s.has("crush"):
		var beat:=Fracture.phase(s.crush,no==15 and part=="arm")
		wind=beat.x
		hit=beat.y
		flow=beat.z
	elif s.has("beat"):
		wind=s.beat.load
		hit=s.beat.impact
		flow=s.beat.lag-wind
	var rest:=1.-clampf(wind+hit,0.,1.)
	var turn:=.0
	match no:
		1:turn=.28*sin(3.3*t)*rest-.68*wind+.96*hit+.37*stride
		4:turn=.31*stride-.93*wind+.94*hit-.33*flow
		5:turn=.38*sin(4.2*t)*rest+.93*wind-.78*hit+.25*flow
		6:turn=.22*cos(3.6*t)*rest-.88*wind+.81*hit+.33*flow
		7:turn=.42*sin(4.6*t)*rest+.85*wind-hit+.35*flow
		8:turn=.24*stride+.12*sin(3.2*t)*rest-.88*wind+.79*hit-.26*flow
		9:turn=.32*sin(3.7*t)*rest+.97*wind-.73*hit
		10:
			var hind:=part.begins_with("fan")
			var wing:=sin(t*8.4-(.68 if hind else .0))
			turn=(.24+wing*.44)*rest+.96*wind-.42*hit+(.49 if hind else -.12)*flow
		11,111:
			var trail:=sin(t*6.3+(1.4 if no==111 else 0.))
			turn=(trail*.48+.32*stride)*rest+.94*wind-.89*hit
		12:turn=.19*sin(2.6*t)*rest-.82*wind+.97*hit+.3*flow
		13:
			var flap:=sin(8.1*t-(.33 if far else 0.))
			turn=(.19+.47*flap)*rest+.93*wind-.63*hit+.25*flow
		15:turn=(.19*stride*rest-.86*wind+.95*hit-.31*flow)*(-1. if far else 1.)
		16:turn=.36*sin(3.14*t)*rest+.91*wind-hit+.35*flow
	var target:=roundi(clampf((turn+1.)*.5,0.,1.)*(count-1))
	if s.has("outgoing"):
		var from:Dictionary=s.outgoing
		return roundi(lerpf(sample(no,part,from.pose,from.time),target,from.weight))
	return target


static func frame(stem:String,index:int)->Rect2:
	var data:Array=Sheet.DATA[stem]
	var size:=Vector2(data[2],data[3])
	return Rect2(size*Vector2(index%int(data[1]),floori(index/float(data[1]))),size)


static func mount(no:int,r,bones:Array[Transform2D],id:int)->Transform2D:
	var anchor:Vector2=r.pivot[id]
	var joint:=bones[id]
	# Keep the ape's fist on the solved end of its two-link arm even when
	# the knuckles bear weight on an uneven ledge.
	if no==4 and r.feet.has(id):
		var toe:int=r.feet[id][1]
		var finger:Vector2=r.tip[toe]
		var end:=bones[toe]*finger
		var origin:=joint*anchor
		var axis:Vector2=(finger-anchor).normalized()
		var mirror:=signf(joint.determinant())
		var scale:=bones[0].x.length()
		var turn:=Transform2D((end-origin).angle(),Vector2(scale,mirror*scale),0.,end)
		return turn.rotated_local(-axis.angle()).translated_local(anchor-finger)
	var scale:=1. if no!=14 else joint.x.length()
	return Transform2D(joint.x.angle(),Vector2(scale,signf(joint.determinant())*scale),0.,joint*anchor)


static func socket(no:int,part:String,r,bones:Array[Transform2D],s:Dictionary,t:float)->Vector2:
	var stem:=key(no,part)
	var i:=sample(no,part,s,t)*2
	var path:Array=Sheet.SOCKETS[stem]
	var local:=Vector2(path[i],path[i+1])*float(r.unit)
	return mount(no,r,bones,r.bones.find(part))*local


## The far hammer's socket is hidden behind the furnace in the source
## illustration. When the upper arm swings clear it exposes the connecting
## rod between the frame and the first toothed wheel of the gauntlet.
static func kiln_link(c:CanvasItem,r,bones:Array[Transform2D],ink:Color)->void:
	var arm:int=r.bones.find("far")
	var hinge:Vector2=bones[0]*((Vector2(184,299)-r.center)*r.unit)
	var axle:Vector2=mount(15,r,bones,arm)*((Vector2(93,370)-Vector2(124,271))*r.unit)
	var axis:=hinge.direction_to(axle)
	var across:=axis.orthogonal()
	c.draw_line(hinge,axle,Color("190f24")*ink,13.)
	for side in [-1.,1.]:
		var offset:Vector2=across*3.2*side
		c.draw_line(hinge+offset,axle+offset,Color("583343")*ink,4.5)
		c.draw_line(hinge+offset-across,axle+offset-across,Color("df8145")*ink,1.35)
	c.draw_line(hinge,axle,Color("f9a644")*ink,1.1)
	for u in [.23,.61]:
		var at:Vector2=hinge.lerp(axle,u)
		c.draw_line(at-across*7.,at+across*7.,Color("211629")*ink,4.)
		c.draw_line(at-across*6.,at+across*6.,Color("92534b")*ink,2.)
		c.draw_line(at-across*6.,at-across*2.,Color("ffe889")*ink,1.5)


static func paint(c:CanvasItem,no:int,r,skin,bones:Array[Transform2D],s:Dictionary,t:float,ink:Color)->void:
	var part:String=r.bones[skin.root]
	var index:=sample(no,part,s,t)
	var data:Array=Sheet.DATA[skin.cel]
	var rect:=frame(skin.cel,index)
	var unit:float=r.unit/data[6]
	var offset:=Vector2(data[4],data[5])*unit
	c.draw_set_transform_matrix(mount(no,r,bones,skin.root))
	c.draw_texture_rect_region(skin.views,Rect2(-offset,rect.size*unit),rect,ink)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
