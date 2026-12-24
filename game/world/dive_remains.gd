extends RefCounted
## Purely visual, one-way body simulation. Copy a few scalar pose values at
## the lethal frame. Never retain a mob, add a collider, drop loot, write
## a save, or use the encounter's RNG. The ordinary hit event expires first.
const MAX_BODIES:=18
const FIELD:=Rect2(-52,-60,584,390)
const LIGHT:=["bat","slime","skater"]
const TONES:={"crab":Color("ffc386"),"mole":Color("ffd465"),"bat":Color("bd9bff"),
	"slime":Color("b8f883"),"golem":Color("ff8d53"),"hound":Color("fd735b"),
	"sun_tail":Color("ffbc55"),"fruit_ape":Color("f995eb"),"skater":Color("a3eeff")}
const RADIUS:={"crab":7.,"mole":8.,"bat":5.5,"slime":4.,"golem":9.,"hound":6.,
	"sun_tail":6.,"fruit_ape":7.,"skater":6.}
# Rest angle in radians and height of the pivot above the ground in
# world pixels. For asymmetric art the second pose is a hit from behind.
const POSES:={
	"crab":[Vector2(3.04,7.05)],"bat":[Vector2(1.69,5.67)],
	"mole":[Vector2(1.32,10.2),Vector2(1.58,10.1)],
	"slime":[Vector2(.03,4.)],"golem":[Vector2(1.53,9.)],
	"hound":[Vector2(3.14,8.9)],"sun_tail":[Vector2(2.7,10.2),Vector2(2.62,9.)],
	"fruit_ape":[Vector2(1.66,9.85),Vector2(2.86,9.2)],
	"skater":[Vector2(2.56,9.18),Vector2(2.26,9.7)]}
const ELITE:={26:Color("7ee6ff"),58:Color("ffca56"),92:Color("ff8a46")}
const STEP:=1./60.
var bodies:Array[Dictionary]=[]


func spawn(d,m:Dictionary,origin:Vector2,crush:bool)->void:
	if not TONES.has(m.kind):return
	var elite:int=m.get("elite",0)
	if bodies.size()>=MAX_BODIES:
		var first:=bodies.find_custom(func(b):return b.elite==0)
		if first<0 and not elite:return
		bodies.remove_at(maxi(0,first))
	var axis:=origin.direction_to(m.p) if origin.is_finite() else Vector2.ZERO
	var sign_x:=signf(axis.x) if absf(axis.x)>.08 else -float(m.facing)
	var profiles:Array=POSES[m.kind]
	var pose:Vector2=profiles[1 if profiles.size()>1 and sign_x*m.facing>0 else 0]
	var scale:=1.66 if elite else 1.
	var radius:float=RADIUS[m.kind]*scale
	var top:Vector2=m.p+Vector2(0,7.-radius)
	if m.kind=="bat":top.y+=roundf(2.*sin(d.elapsed*7.+m.home.x))
	var heavy:bool=m.kind in ["mole","golem"] or elite>0
	var impulse:Vector2=Vector2(axis.x*61.,-58.+axis.y*44.)+m.vel*.32
	if heavy:impulse*=.67
	if crush:impulse=Vector2(sign_x*9.,64.)
	if not Game.settings.motion:impulse=Vector2.ZERO
	var span:=3.02 if elite else 2.36
	var seed_id:=posmod(hash(Vector2i(roundi(top.x),roundi(top.y)+17*elite)),517)
	bodies.append({"p":top,"v":impulse.limit_length(136.),"radius":radius,
		"kind":m.kind,"side":int(m.facing),"elite":elite,"scale":scale,
		"tier":int(m.get("tier",0)),"rare":bool(m.has("pack_id")),
		"turn":sign_x*pose.x,"pivot":pose.y,"origin":top,"seed":seed_id,
		"tint":ELITE.get(elite,TONES[m.kind]),"heavy":heavy,"crush":crush,
		"age":0.,"ground":false,"touch":-1.,"splash":-1.,"wet":"air","soak":"air",
		"rest":Vector2.ZERO,"foam":Vector2.ZERO,"bounce":false,
		"life":span if Game.settings.motion else 1.05})


static func _solid(cave,p:Vector2)->bool:
	return cave.solid(floori(p.x/20.),floori(p.y/20.))


static func _step(cave,b:Dictionary,dt:float,motion:bool)->void:
	var p:Vector2=b.p
	var v:Vector2=b.v
	var r:float=b.radius
	var sample:String=cave.fluid_at(p+Vector2(0,r*.35))
	if sample!=b.wet:
		if sample!="air" and b.splash<0:
			b.splash=b.age
			b.foam=p
			if v.y>0.:v.y*=.55
		if sample!="air":b.soak=sample
		if sample=="lava":b.life=minf(b.life,b.age+1.06)
		elif sample=="swamp":b.life=minf(b.life,b.age+1.69)
		b.wet=sample
	var gravity:float=cave.gravity
	if sample!="air":
		var lift:bool=b.kind in LIGHT and not b.elite
		gravity*=(-.82 if lift else .32)
		v*=exp(-dt*(6.6 if sample=="swamp" else 4.1))
	else:
		v.x*=exp(-dt*(11. if b.ground else 2.05))
	if not motion:v.x=0.
	v.y=clampf(v.y+gravity*dt,-153.,176.)
	var xstep:=v.x*dt
	if not _solid(cave,p+Vector2(xstep+signf(xstep)*minf(r*.78,7.),0.)):
		p.x+=xstep
	else:v.x*=-.25
	var probe:=p+Vector2(0,v.y*dt+signf(v.y)*r)
	var collision:=_solid(cave,probe)
	b.ground=collision and v.y>=0.
	if b.ground:
		p.y=floorf(probe.y/20.)*20.-r-.01
		if b.touch<0:
			b.touch=b.age
			b.rest=p+Vector2.DOWN*r
		if not b.bounce and v.y>39. and motion and sample=="air" and not b.crush:
			b.bounce=true
			v.y*=-.12 if b.heavy else (-.48 if b.kind=="slime" else -.26)
			b.ground=false
		else:v.y=0.
	elif collision:
		v.y=maxf(0.,-v.y*.16)
	else:p.y+=v.y*dt
	b.p=p
	b.v=v


func advance(d,dt:float)->void:
	if bodies.is_empty():return
	for i in range(bodies.size()-1,-1,-1):
		var b:=bodies[i]
		b.age+=dt
		if b.age>=b.life:
			bodies.remove_at(i)
			continue
		# Small steps prevent tunneling even in the combat lab's fast mode.
		# Drop excess motion on a stalled frame, while real expiry still runs.
		if b.age<.05 and Game.settings.motion:continue
		var left:=minf(dt,.10)
		while left>.00001:
			_step(d.cave,b,minf(left,STEP),Game.settings.motion)
			left-=STEP
		if _solid(d.cave,b.p):bodies.remove_at(i)


func display(layer:Node2D,cam:Vector2)->void:
	var drawn:=0
	for b in bodies:
		var p:Vector2=b.p-cam
		if not FIELD.has_point(p):continue
		if drawn==layer.get_child_count():
			layer.add_child(preload("res://game/world/remains_sprite.gd").new())
		layer.get_child(drawn).place(b,p)
		drawn+=1
	for i in range(drawn,layer.get_child_count()):
		var model:=layer.get_child(i)
		if model.visible:
			model.hide()
			model.event={}
