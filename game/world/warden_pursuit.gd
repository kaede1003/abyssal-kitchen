extends RefCounted
## Continental gate hunters. Motion uses the open chamber left by the player;
## there is no invisible contact damage. The body travels with the warning,
## and every damaging beat still goes through DiveWardens.resolve.
const FORM := ["", "perch", "rush", "burrow", "perch", "perch", "tide", "wing",
	"rush", "tide", "wing", "rush", "tide", "wing", "", "burrow", "burrow"]
const HINT := {
	"rush":"横移会引来截击。收绳越过冲锋，撞墙后追打露出的背甲。",
	"perch":"吊索收紧时横移躲扑击。先看落点，再看两侧余震。",
	"wing":"翼尖在岩面折射。离开交点，留意回折的第二束。",
	"tide":"浪线跟随水位。越过浪尖后避开水柱，退水时防搁浅扑击。",
	"burrow":"地裂沿脚印追来。避开拱起的地面，借岩台挡住冲击。",
}
const HALF := Vector2(14, 14)
const RIM := Vector2(132, 134)


static func hint(m:Dictionary)->String:
	if m.get("hunt_move","")=="":return ""
	if m.get("hunt_ground","")=="lava":return "熔柱会越过堤岸。先让过落点，等地面喷发后再下绳。"
	return HINT.get(m.get("hunt_form",""),"")


# Clip the torso separately from the weapon. Neither a newly broken
# pillar nor a reload can increase the range of a committed dash.
static func _travel(d,a:Vector2,end:Vector2)->Vector2:
	if d.rope.clear(a,end,HALF):return end
	var lo:=0.
	var hi:=1.
	for n in 7:
		var mid:=(lo+hi)*.5
		if d.rope.clear(a,a.lerp(end,mid),HALF):lo=mid
		else:hi=mid
	return a.lerp(end,lo)


static func _inside(o:Vector2,p:Vector2)->Vector2:
	return p.clamp(o-RIM,o+Vector2(RIM.x,-31))


# Only live fluid counts. Sampling from the top also handles a drained
# or partially refilled bed. Resolve at the fractional surface, not its cell.
static func _shore(d,x:float)->Dictionary:
	var base:Vector2i=d.cave.vault
	var col:=floori(x/20.)
	for row in range(base.y-6,base.y+1):
		var kind:String=d.cave.tile(col,row)
		if kind not in ["water","lava","swamp"]:continue
		var fill:float=d.cave.fluid_level(col,row)
		if fill>.08:
			return {"y":20.*(row+1.-fill),"kind":kind}
	return {}


static func _steer(b,d,m:Dictionary,dt:float)->void:
	var o:Vector2=b.origin
	var p:Vector2=d.actor
	var a:Vector2=m.p
	var aim:Vector2=p+Vector2(clampf(d.vel.x*.25,-32,32),clampf(d.vel.y*.16,-20,20))
	var later:bool=m.hp*2<=m.total
	var flank:float=m.hunt_side
	var advance:=clampf(1.-m.cool/1.36,0,1)
	var target:=aim
	var speed:=154.
	match m.hunt_form:
		"rush":
			# Cross behind a retreating player, then lower for a run-up.
			target.x+=flank*(52+39*advance)
			target.y=lerpf(aim.y,o.y-35,advance*.68) if b.no==2 else aim.y-7
			if b.no==11:target.y-=37*sin(advance*PI)
			speed=186.
		"perch":
			target.x+=flank*lerpf(73,13,advance)
			target.y=o.y-126+sin(advance*TAU)*9
			if b.no==4:target.x-=flank*32*sin(advance*PI)
			if b.no==5:target.y+=28*(1.-advance)
		"wing":
			target.x+=flank*(61+25*sin(advance*PI))
			target.y=o.y-83+(44 if aim.y<o.y-76 else -44)*cos(advance*PI)
			if b.no==7:target.y=lerpf(aim.y-39,o.y-103,advance)
			if b.no==13:target.x+=flank*30*sin(advance*TAU)
			speed=205.
		"burrow":
			target.x+=flank*(73.-52*advance)
			target.y=o.y-37
			if b.no==16:target.y-=49*(1.-advance)
			if b.no==15:target.x+=flank*52
		"tide":
			target.x+=flank*(60+20*cos(advance*TAU))
			var wet:=_shore(d,a.x)
			var line:float=wet.get("y",o.y-37)
			target.y=line-12+sin(advance*TAU)*(21 if b.no==9 else 7)
			if b.no==12:target.x+=flank*16
			speed=172.
	target=_inside(o,target)
	var motion:=a.direction_to(target)*minf(speed*(1.16 if later else 1.),a.distance_to(target)*8.)
	# Round the end of obstacles instead of vibrating against a corner.
	if not d.rope.clear(a,a+motion.limit_length(21),HALF):
		var pivot:=o+Vector2(0,-91)
		var bypass:=Vector2(a.x,pivot.y)
		if absf(a.y-pivot.y)<6 or not d.rope.clear(a,bypass,HALF):bypass=pivot
		motion=a.direction_to(bypass)*minf(speed,a.distance_to(bypass)*9.)
	var v:=Vector2(m.hunt_vx,m.hunt_vy).move_toward(motion,dt*1120)
	m.p=_travel(d,a,_inside(o,a+v*dt))
	v=(m.p-a)/dt
	m.hunt_vx=v.x
	m.hunt_vy=v.y
	if absf(m.p.x-p.x)>15:m.hunt_face=signf(p.x-m.p.x)


static func idle(b,d,m:Dictionary,dt:float)->void:
	if not m.has("hunt_form"):
		m.hunt_form=FORM[b.no]
		m.hunt_side=-b.face
		m.hunt_face=b.face
		m.hunt_vx=0.
		m.hunt_vy=0.
		m.hunt_move=""
		m.hunt_ground=""
		m.hunt_turn=0
	if m.state in ["rebound","resonance"]:
		m.hunt_phase=m.state
	else:
		m.hunt_phase="track"
		if dt>0 and not (m.get("hunt_stun",false) and m.counter>.8):_steer(b,d,m,dt)
	b.face=m.hunt_face


static func _lane(b,f,m:Dictionary,a:Vector2,end:Vector2,r:float,delay:float,key:String)->Vector2:
	var tip:Vector2=f._trace(a,end-a,a.distance_to(end))
	b._cap(m,a,tip,r,delay,key)
	return tip


static func _step(b,f,m:Dictionary,end:Vector2,time:float)->void:
	var last:Array=m.hunt_path.back()
	var tip:=_travel(f.dive,Vector2(last[0],last[1]),_inside(b.origin,end))
	m.hunt_path.append([tip.x,tip.y,time])


static func _rush(b,f,m:Dictionary,p:Vector2,alt:bool)->void:
	var a:Vector2=m.p
	var ray:=a.direction_to(p)
	if ray.is_zero_approx():ray=Vector2(b.face,0)
	var tip:=_lane(b,f,m,a,p+ray*105,17,.24,"shell" if b.no==2 else "shadow")
	var blocked:bool=f._support_at(tip,ray)!=f.dive.NONE
	m.hunt_ground="cover" if blocked else "corridor"
	m.hunt_move="ram" if not alt else "reversal"
	_step(b,f,m,tip,.41)
	if blocked:
		# A pillar arrests the charge and exposes the attacker. Even if
		# the impact breaks it, no return stroke was reserved beyond it.
		m.hunt_stun=true
		return
	if alt or b.no==11:
		var bend:=a+Vector2(0,-38 if p.y>b.origin.y-75 else 38)
		var back:=_lane(b,f,m,tip,_inside(b.origin,bend),12,.56,"shadow" if b.no==11 else "frost")
		_step(b,f,m,back,.75)
	if m.phase2:
		_lane(b,f,m,p,p,19,.83,"eclipse" if b.no==11 else "clock")


# A physical anchor is sought from the target towards the wall, never
# from a fixed tile beyond it. Fracturing a shelf changes the next cast.
static func _perch(b,f,m:Dictionary,p:Vector2,alt:bool)->void:
	var a:Vector2=m.p
	var hook:Vector2=f._trace(a,Vector2.UP,155)
	# The open descent shaft is not an anchor. Swing from its nearer lip.
	if hook.y<b.origin.y-162:
		hook=f._trace(a,Vector2(-b.face*.57,-1.),minf(154,a.y-b.origin.y+161))
	hook=hook.move_toward(a,1.)
	m.hunt_ground="ceiling"
	m.hunt_move="swoop" if not alt else "snare"
	var bend:=p+Vector2(35*b.face if alt else 0.,28)
	var tip:=_lane(b,f,m,a,bend,15,.23,"tongue" if b.no==1 else "vine")
	_step(b,f,m,tip,.38)
	if alt:
		_lane(b,f,m,hook,p,10,.55,"drip" if b.no==5 else "vine")
		_step(b,f,m,a,.72)
	if m.phase2 or b.no==4:
		for side:int in [-1,1]:
			var edge:=tip+Vector2(side*58,-14 if b.no==1 else 0)
			_lane(b,f,m,tip,edge,12,.65,"vine" if b.no==4 else "shell")


static func _wing(b,f,m:Dictionary,p:Vector2,alt:bool)->void:
	var a:Vector2=m.p
	var side:float=-b.face if alt else b.face
	var wall:Vector2=f._trace(p,Vector2(side,-.45 if p.y>b.origin.y-82 else .45),355.)
	var mirror:=wall.move_toward(p,2.)
	var point:=_lane(b,f,m,a,mirror,10,0,"chord")
	m.hunt_ground="wall"
	m.hunt_move="bank" if not alt else "crosswind"
	_step(b,f,m,point,.37)
	var tip:=_lane(b,f,m,point,p+point.direction_to(p)*48,12,.39,"bolt" if b.no==13 else "frost")
	if b.no==7:
		_lane(b,f,m,tip,tip,21,.66,"berry")
	if m.phase2:
		var deflect:=Vector2(-side*61,-47 if p.y>b.origin.y-78 else 47)
		_lane(b,f,m,tip,tip+deflect,11,.73,"bolt" if b.no==13 else "chord")


static func _burrow(b,f,m:Dictionary,p:Vector2,alt:bool)->void:
	var a:Vector2=m.p
	var foot:Vector2=f._trace(p,Vector2.DOWN,180)
	var side:float=1. if p.x>a.x else -1.
	var kind:="sand" if b.no==3 else ("magma" if b.no==15 else "chord")
	var source:Vector2=f._trace(a,Vector2.DOWN,135)
	m.hunt_ground="ledge" if foot.y<b.origin.y-8 else "floor"
	m.hunt_move="breach" if not alt else "fault"
	if b.no==15:
		# A drained bank can no longer fire. The other side still works
		# until the player drills its obsidian plug. A cinder rises over
		# the lip before falling back down, unless a roof absorbs it.
		var first:=side if alt else -side
		for bank:float in [first,-first]:
			var x:float=b.origin.x+bank*139
			var wet:=_shore(f.dive,x)
			if wet.get("kind","")!="lava":continue
			source=Vector2(x,wet.y+1)
			m.hunt_ground="lava"
			break
	source.y-=3
	foot.y-=3
	if m.hunt_ground=="lava":
		var crown:=Vector2(source.x+(foot.x-source.x)*.29,b.origin.y-86)
		var top:=_lane(b,f,m,source,crown,11,0,"shell")
		if top.distance_to(crown)<.2:_lane(b,f,m,top,foot,10,.21,"cinder")
	else:
		_lane(b,f,m,source,foot,12,0,kind)
	_step(b,f,m,foot,.38)
	var peak:=Vector2(foot.x,minf(p.y-16,foot.y-50))
	var tip:=_lane(b,f,m,foot,peak,15,.39,"sand" if b.no==3 else "bolt")
	_step(b,f,m,tip,.58)
	if alt or m.phase2:
		var offset:=Vector2(side*(45 if alt else -45),0)
		var next:Vector2=f._trace(p,offset,offset.length())
		var drill:Vector2=f._trace(next,Vector2.DOWN,155)
		_lane(b,f,m,drill,drill+Vector2.UP*68,11,.72,"sand")
	if b.no==16:
		_lane(b,f,m,a,a,19,.83,"clock")


static func _tide(b,f,m:Dictionary,p:Vector2,alt:bool)->void:
	var a:Vector2=m.p
	var water:=_shore(f.dive,p.x)
	m.hunt_ground=water.get("kind","dry")
	if water.is_empty():
		var dry:=_lane(b,f,m,a,p+a.direction_to(p)*42,15,.2,"suction")
		_step(b,f,m,dry,.41)
		m.hunt_move="strand"
		return
	m.hunt_move="breach_wave" if not alt else "rip"
	var y:float=water.y-4.
	var side:float=signf(p.x-a.x) if absf(p.x-a.x)>4 else b.face
	var near:=Vector2(a.x,y)
	var fall:=Vector2(p.x,y)
	var shore:=_lane(b,f,m,near,fall+Vector2(side*58,0),15,.21,"poison" if b.no==12 else "surf")
	_step(b,f,m,shore,.4)
	var spray:=_lane(b,f,m,fall,p+Vector2(side*18 if alt else 0.,-37),12,.46,"bone" if b.no==12 else "spray")
	if b.no==9 or alt:_step(b,f,m,spray,.61)
	if m.phase2:
		_lane(b,f,m,shore,near+Vector2(0,-30),10,.75,"shell")


static func lock(b,m:Dictionary)->void:
	if not m.has("gate_pool"):return
	# A slot restored during an older attack finishes its original cast.
	m.hunt_phase="lock"
	m.hunt_move=""
	m.hunt_ground=""
	m.hunt_path=[]
	m.hunt_stun=false
	m.hunt_vx=0.
	m.hunt_vy=0.
	m.hunt_face=b.face


static func prepare(b,f,m:Dictionary)->bool:
	if not m.has("gate_pool") or not m.has("hunt_form"):return false
	m.hunt_turn+=1
	if int(m.hunt_turn)%2:
		# The additional volleys must not pin a guardian to one parity:
		# polarity, spores and ordered drops need both directions.
		if b.no in [3,5,7,12,13]:m.flow=1 if int(m.hunt_turn)%4==1 else -1
		return false
	var alt:=int(m.hunt_turn)%4==0
	var p:Vector2=f.dive.actor
	# Use the runner's last direction to intercept rather than continuously
	# tracking through the windup. A deliberate reversal always remains open.
	if alt:
		var lead:Vector2=f.dive.vel.limit_length(138.)*.23
		if lead.length()<5:lead=Vector2(m.get("hunt_evade",1.)*26,0)
		p=f._trace(p,lead,lead.length())
	m.hunt_path=[[m.p.x,m.p.y,0.]]
	match m.hunt_form:
		"rush":_rush(b,f,m,p,alt)
		"perch":_perch(b,f,m,p,alt)
		"wing":_wing(b,f,m,p,alt)
		"burrow":_burrow(b,f,m,p,alt)
		"tide":_tide(b,f,m,p,alt)
	m.duration=maxf(1.03,m.duration*(.92 if alt else 1.04))
	m.timer=m.duration
	return true


static func action(b,d,m:Dictionary)->void:
	if not m.has("hunt_form"):return
	b.face=m.hunt_face
	if m.state!="strike":return
	m.hunt_phase="impact"
	if m.hunt_move=="":
		m.p=_travel(d,Vector2(m.anchor_x,m.anchor_y),_inside(b.origin,m.p))
		return
	var time:=float(m.window)-float(m.timer)
	var previous:Array=m.hunt_path[0]
	for i in range(1,m.hunt_path.size()):
		var next:Array=m.hunt_path[i]
		var u:=smoothstep(previous[2],next[2],time)
		m.p=Vector2(previous[0],previous[1]).lerp(Vector2(next[0],next[1]),u)
		if u<1:return
		previous=next


static func finish(f,m:Dictionary)->void:
	if not m.has("hunt_form"):return
	var dx:float=f.dive.actor.x-m.target.x
	m.hunt_evade=signf(dx) if absf(dx)>10 else -m.hunt_side
	if m.get("hunt_stun",false):
		m.counter=1.32
		f.dive.view.ring(m.p,Color("82ffe3"),36,.32)
		f.dive.view.quake(2.7)
	m.hunt_side=-m.hunt_side
	m.hunt_move=""
	m.hunt_phase="track"
	m.hunt_path=[]
