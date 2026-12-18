extends RefCounted
## Counterpoint to the local guardian's native attacks. Marked lanes are
## consumed by the ordinary warden collision and stage at exactly these times.
const Hunters=preload("res://game/world/district_hunters.gd")
const Art=preload("res://game/world/warden_stage.gd")
const TACTICS:=[
	"破甲后地锋对冲。收绳越过低浪，等余震过去再落地。",
	"破甲后花荚追着旧脚印绽开。收绳上攀可避开花丛。",
	"破甲后留意两侧反射。离开交点，别站在最后一根雷柱下。",
]


static func advice()->String:
	if Hunters.district()<=0:return ""
	return "\n"+TACTICS[Hunters.theme()]


static func prepare(b,f,m:Dictionary)->bool:
	m.erase("fury")
	var rank:=Hunters.district()
	if rank<=0 or not m.phase2 or m.get("ward",0)!=2:return false
	# Alternate with the guardian's own second phase. This is a separate
	# counter so a save just before the armour breaks always gets the tell.
	m.fury_count=int(m.get("fury_count",0))+1
	if m.fury_count%2==0:return false
	var school:=Hunters.theme()
	m.fury=school
	m.duration=maxf(m.duration,1.10 if rank<16 else 1.0)
	m.timer=m.duration
	var p:Vector2=f.dive.actor
	var origin:Vector2=b.origin
	var x:=clampf(p.x,origin.x-139,origin.x+139)
	var sign_x:=1 if x<origin.x else -1
	var low:=origin.y-17
	var dt:=.34 if rank>=16 else .43
	match school:
		0:
			var a:=Vector2(x,low)
			for side in [-1,1]:
				var edge:=Vector2(origin.x+side*159,low)
				b._cap(m,edge,a,16,0 if side==sign_x else dt,"sand")
			if rank>=8:b._cap(m,a,Vector2(x,low-33),10,2*dt,"sand")
		1:
			var trail:=signf(f.dive.vel.x)
			if is_zero_approx(trail):trail=sign_x
			var y:=clampf(p.y,origin.y-126,low)
			for i in (4 if rank>=8 else 3):
				var pos:=Vector2(x+trail*[0,38,-38,76][i],y)
				if absf(pos.x-origin.x)>145:continue
				b._cap(m,pos,pos,21,i*dt*.73,"berry")
		2:
			var target:=Vector2(x,clampf(p.y,origin.y-121,low))
			for i in 2:
				var mirror:=origin+Vector2((1-2*i)*sign_x*139,-131+30*i)
				b._cap(m,mirror,target,10,dt*i,"frost")
			if rank>=8:b._drop(m,x,low,11,dt*2,"bolt")
	# Don't highlight a route on the far side of cover, even if a second
	# lane will later break the column. A fresh obstruction can still stop it.
	for lane in m.lanes:
		var span:Array[Vector2]=b.capsule(f,lane)
		lane.u=span[1].x
		lane.v=span[1].y
	return true


static func recoil(m:Dictionary,face:float,progress:float)->Vector2:
	match int(m.fury):
		0:return Vector2(face*14,-13)*sin(progress*TAU)
		1:return Vector2(11*sin(progress*TAU),-19*sin(PI*progress))
		_:return Vector2(-face*16*sin(PI*progress),7*sin(progress*TAU*2))


static func draw(c:CanvasItem,m:Dictionary,p:Vector2,t:float)->void:
	if not m.has("fury") or m.state not in ["charge","strike"]:return
	var shade:Color=Hunters.COLORS[m.fury]
	var windup:bool=m.state=="charge"
	var q:=clampf(1.0-m.timer/maxf(.01,m.duration if windup else m.window),0,1)
	var radius:=lerpf(48,29,q) if windup else lerpf(29,69,q)
	var color:=Color(shade,1 if windup else 1-q)
	for i in 5:
		var axis:=TAU*i/5+t*(1.4 if windup else 3.2)
		var tip:=p+Vector2.from_angle(axis)*radius
		Art.halo(c,tip,14,shade,.63*color.a)
		Art.gem(c,tip,2.8,color,axis)
		c.draw_arc(p,radius,axis-.37,axis-.10,9,color,1.3)
