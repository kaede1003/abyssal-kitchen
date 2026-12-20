extends "res://game/world/chapter_base.gd"
## The flower is rooted in the first reachable lateral gallery. Its bees
## expose a predator's crown. Feeding on them repairs the breast sac.
const Art=preload("res://game/world/wild_crown_art.gd")
const Fire=preload("res://game/world/weapon_fire.gd")
const Impact=preload("res://game/art/impact_art.gd")
const Voice=preload("res://game/audio/side_audio.gd")
const NAME:="花背刃枭"
const CROWN:=74
const SAC:=154
const SCENT:=21.
const RADIUS:=23.
const HIVE_RADIUS:=15.
const HIVE_STUN:=2.86
const GREEN:=Color("78ffbc")
const GOLD:=Color("ffca6c")
const RED:=Color("ff5658")
const PURPLE:=Color("cb91ff")
const ATTACKS:={"moth":"引雷蛾","lure":"循香","pounce":"扑巢","return":"回旋","break":"破冠","quill":"飞翎","sac":"花囊","feed":"捕食"}
const FINISH:=["pod","carry"]
var flash:=0.
var warn:=0.


func active()->bool:
	return not task.is_empty() and not task.returning


func combat()->bool:
	return active() and task.phase in ATTACKS


func valid()->bool:
	if task.is_empty():return true
	if not task.get("phase") is String or not task.get("returning") is bool:return false
	var phase:String=task.phase
	if phase not in ["trail","beetles"] and phase not in FINISH and phase not in ATTACKS:return false
	for key in ["crown","sac","bugs","side","span","rise"]:
		if not task.get(key) is int:return false
	if task.side not in [-1,1] or task.span not in [60,80] or task.rise not in [0,20,40,60,80,100]:return false
	for key in ["age","duration","clock","aim","cut"]:
		if not (task.get(key) is int or task.get(key) is float) or not is_finite(task[key]):return false
	if task.age<0 or task.duration<=0 or task.duration>8 or task.clock<0 or task.clock>task.duration:return false
	if task.aim<0 or task.aim>task.span or task.cut<0 or task.cut>.45:return false
	if task.has("flyback") or task.has("flight_start"):
		if phase not in ["lure","pounce"] or task.get("flyback")!=.43:return false
		if not (task.get("flight_start") is int or task.get("flight_start") is float):return false
		if not is_finite(task.flight_start) or task.flight_start<0. or task.flight_start>task.span:return false
	if task.crown<0 or task.crown>CROWN or task.sac<0 or task.sac>SAC or task.bugs<0 or task.bugs>3:return false
	if (phase in ["trail","beetles"])!=(task.bugs>0):return false
	if phase in ["quill","sac","feed"] and task.crown>0:return false
	if task.has("rescued") and (not task.rescued is bool or not task.rescued or phase!="sac"):return false
	if phase!="carry" and task.cut!=0:return false
	if phase in ["trail","beetles","moth"] and (task.sac!=SAC or task.crown!=CROWN):return false
	if phase=="moth" and site.variant!=1:return false
	if phase=="return" and site.variant!=2:return false
	if phase=="break" and task.crown==0:return false
	if (phase in FINISH)!=(task.sac==0) or (task.sac==0 and task.crown>0):return false
	if task.returning:return phase=="carry" and task.get("choice") in [0,1] and (task.choice==1)==(task.cut>=.45)
	return not task.has("choice")


func visible(d,p:Vector2)->bool:
	var cell:Vector2i=d.tile_at(p)
	if not d.surveyed(cell) or d.cave.solid(cell.x,cell.y):return false
	var i:int=cell.y*d.cave.width+cell.x+d.cave.half_width
	return i>=0 and i<d.sight.visible.size() and d.sight.visible[i]!=0


func close(d,p:Vector2,r:float)->bool:
	return d.actor.distance_to(p)<=r and visible(d,p) and d.fauna._visible(d.actor,p)


func _path(d,a:Vector2,b:Vector2)->bool:
	return d.rope.clear(a,b,Vector2(6.,7.))


func _discover(d)->void:
	var side:=1
	var span:=60
	var rise:=0
	var best:=-INF
	# Select a real ledge, preferring a clear canopy over the flower. A
	# prospect behind loose material stays hidden until drilled open.
	for n in 6:
		var base:=anchor-Vector2(0,n*20)
		if not _path(d,anchor,base):break
		for face:int in [1,-1]:
			var distance:=0
			var score:float=-n*4
			for j in range(1,5):
				var p:=base+Vector2(j*20*face,0)
				var cell:Vector2i=d.tile_at(p)
				if d.cave.solid(cell.x,cell.y):
					if d.cave.hardness(cell.x,cell.y)<0:break
					score-=7.
				if not d.cave.solid(cell.x,cell.y-1):score+=1.
				score+=1.
				distance+=20
				if distance>=60 and score>best:
					best=score
					span=distance
					side=face
					rise=n*20
	task={"phase":"trail","returning":false,"side":side,"span":span,"rise":rise,
		"clock":0.,"duration":1.,"age":0.,"aim":0.,"cut":0.,"bugs":3,"crown":CROWN,"sac":SAC}


func base()->Vector2:
	return anchor+Vector2.UP*task.rise


func at(x:float,h:=0.)->Vector2:
	return base()+Vector2(task.side*x,h)


func nest()->Vector2:
	return at(task.span)


func pod()->Vector2:
	return at(task.span*.55+sin(task.age*3.3)*5.,sin(task.age*4.7)*3.)


func progress()->float:
	return clampf(task.clock/task.duration,0.,1.)


func bug(i:int)->Vector2:
	return at(task.span-18.-i*19.+sin(task.age*4.+i)*4.,sin(task.age*5.+i)*4.)


func moth()->Vector2:
	return at(task.span*.43+sin(task.age*5.)*7.,-2.+3.*cos(task.age*6.))


func target()->Vector2:
	return at(task.aim)


func hunter()->Vector2:
	var k:=progress()
	var bob:=sin(task.age*4.)*3.2
	if task.get("flyback",0.)>0. and task.clock<task.flyback:
		var perch:=8.+(sin(task.age*2.1)*6. if task.phase=="lure" else 0.)
		return at(lerpf(task.flight_start,perch,smoothstep(0.,task.flyback,task.clock)),bob)
	match task.phase:
		"lure","moth":return at(8.+sin(task.age*2.1)*6.,bob)
		"pounce":return at(lerpf(8.,float(task.span),smoothstep(.51,1.,k)),bob)
		"return":return at(lerpf(float(task.span),0.,smoothstep(.34,1.,k)),bob)
		"break":
			if site.variant==2:
				# After the return lunge the bees drive the exposed crest
				# back across the branch instead of snapping to the nest.
				return at(lerpf(0.,task.span-8.+sin(task.age*2.5)*4.,smoothstep(0.,.39,task.clock)),bob)
		"feed":return at(lerpf(task.span-8.,1.,k*k),bob)
		"sac":
			if task.get("rescued",false):
				var perch:float=task.span-8.+sin(task.age*2.5)*4.
				return at(lerpf(task.aim,perch,smoothstep(0.,.46,task.clock)),bob)
	return at(task.span-8.+sin(task.age*2.5)*4.,bob)


func weak()->Vector2:
	var sign_x:float=1. if task.phase=="feed" else -1.
	return hunter()+Vector2(sign_x*task.side*(13. if task.crown>0 else 6.),-3. if task.crown>0 else 2.)


func hint()->String:
	if task.is_empty():return "循蜂声探查侧洞，寻找花巢。"
	match task.phase:
		"trail":return "沿花藤深入侧洞，在花旁惊出寄甲。"
		"beetles":return "除掉两只寄甲，救出蜂群。"
		"moth":return "雷蛾引雷，先用武器打断。"
		"lure":return "靠近花巢引枭扑向蜜蜂，闪开红圈。"
		"pounce","return":return "避开扑击和回旋，再瞄准发光部位。" if site.variant==2 else "闪开红圈，引刃枭扑向蜂群。"
		"quill":return "离开落羽标记，再击胸前花囊。"
		"break":return "瞄准发光头冠，破坏护羽。"
		"sac":return "蜂群困住了刃枭，瞄准花囊。" if task.get("rescued",false) else "趁它翻身，击破花囊。"
		"feed":return "赶回藤根绿圈，护蜂打断疗伤。也可以追击花囊。"
		"pod":return "接住花藤上飘落的种荚。"
	return "送种荚回藤根留种，或在花旁朝外钻取采鲜。"


func meter()->Dictionary:
	if not combat():return {}
	var label:String=ATTACKS[task.phase]
	if task.phase=="feed":label="回藤根护蜂"
	if task.get("rescued",false):label="蜂群反扑"
	return {"hunt":"crown","hunt_title":NAME,"plumage":site.variant,"crest":task.crown>0,
		"cue":1. - task.clock / task.duration, "vulnerable":task.phase in ["break","sac","feed"],"hp":task.crown+task.sac,"total":CROWN+SAC,
		"trait_name":label,"hunt_hint":hint()}


func tip(d,p:Vector2)->String:
	if task.is_empty():
		return site.title+" · "+hint() if p.distance_to(anchor)<18 and visible(d,anchor) else ""
	if not active():return ""
	if combat():return NAME if p.distance_to(hunter())<21 and visible(d,hunter()) else ""
	for point in [base(),nest(),hunter(),pod()]:
		if point.distance_to(p)<21 and visible(d,point):
			var ending:="" if task.phase=="carry" else "\n带回种荚留种，或在花旁钻开采鲜。"
			return site.title+" · "+hint()+ending
	return ""


func _begin(phase:String,span:=1.)->void:
	# The next pounce can be armed on the very next tick if the pilot
	# stays in the scent. Continue the return on its stationary wind-up
	# instead of jumping back across the branch in a single frame.
	var fly:bool=phase in ["lure","pounce"] and task.phase in ATTACKS
	var from:float=(hunter().x-base().x)*task.side if fly else 0.
	task.erase("flyback")
	task.erase("flight_start")
	if fly and from>18.:
		task.flight_start=from
		task.flyback=.43
	task.erase("rescued")
	task.phase=phase
	task.clock=0.
	task.duration=span


func _pounce(d)->void:
	task.aim=task.span
	_begin("pounce",1.15)
	Voice.play(Voice.OWL,"dash",hunter(),d.actor)


func _stun(d)->void:
	_begin("break" if task.crown>0 else "sac",2.16)
	d.view.burst(hunter(),GOLD,18,70.)
	d.view.ring(hunter(),GREEN,34,.35)
	Voice.play(Voice.OWL,"impact",hunter(),d.actor,-3.)


func _hurt(d,at_point:Vector2,power:int,rad:=RADIUS)->bool:
	d.view.ring(at_point,RED,rad,.26)
	d.view.burst(at_point,GOLD,19,93.)
	d.view.quake(3.1)
	Voice.play(Voice.OWL,"slash" if task.phase in ["pounce","return"] else "attack",at_point,d.actor,-1. if power>30 else -5.)
	if not close(d,at_point,rad):return false
	d.hurt(power,at_point,NAME)
	return true


func _quill(d)->void:
	task.aim=clampf((d.actor.x-base().x)*task.side,0.,task.span)
	_begin("quill",1.12)
	Voice.play(Voice.OWL,"windup",hunter(),d.actor,-2.)


func _guard_hive(d)->void:
	# The root is at the entrance to the excavated side gallery. A bee
	# swarm can drive the predator back only along an open route.
	task.aim=clampf((hunter().x-base().x)*task.side,0.,task.span)
	_begin("sac",HIVE_STUN)
	task.rescued=true
	d.view.ring(base(),GREEN,HIVE_RADIUS,.27)
	d.view.ring(weak(),GOLD,26.,.35)
	d.hud.float_text(base()+Vector2.UP*13,"护蜂",GREEN)
	Sound.fx("bell")


func _transition(d)->void:
	match task.phase:
		"beetles":
			_hurt(d,nest(),16,19.)
			_begin("beetles",2.)
		"moth":
			if close(d,moth(),120.):
				d.view.beam(moth(),d.actor,PURPLE,2.4,.22)
				_hurt(d,d.actor,22)
			_begin("moth",1.9)
		"lure":
			# Refusing to enter the scent draws a feather volley instead.
			_hurt(d,hunter(),22,32.)
			_begin("lure",2.5)
		"pounce","return":
			if _hurt(d,target(),43):
				_begin("lure",2.5)
			elif site.variant==2 and task.phase=="pounce":
				task.aim=0.
				_begin("return",1.)
				Voice.play(Voice.OWL,"dash",hunter(),d.actor)
			else:_stun(d)
		"break","sac":_begin("lure",2.5)
		"quill":
			if _hurt(d,target(),36):_begin("lure",2.5)
			else:_stun(d)
		"feed":
			task.sac=mini(SAC,task.sac+48)
			d.view.ring(base(),GREEN,35,.5)
			d.hud.float_text(base()+Vector2.UP*11,"食蜜 +48",GREEN)
			_begin("lure",2.5)


func tick(d,dt:float)->void:
	if task.is_empty():
		if d.hp>0 and not d.recovering and close(d,anchor,29.):_discover(d)
		return
	if not active() or d.recovering:return
	if d.actor.distance_to(anchor)>245.:
		if task.phase not in FINISH:task={}
		return
	task.age+=dt
	flash=maxf(0.,flash-dt)
	warn=maxf(0.,warn-dt)
	if task.phase=="trail":
		if close(d,nest(),22.) and _path(d,base(),nest()) and not d.fauna.hunting() and not d.fauna.boss_active:
			_begin("beetles",2.1)
			d.view.burst(nest(),GREEN,14,48.)
			Voice.play(Voice.OWL,"windup",nest(),d.actor,-4.)
		return
	if task.phase=="pod":
		if close(d,pod(),12.):
			_begin("carry")
			d.view.ring(pod(),GREEN,26,.33)
			Sound.fx("pickup")
		return
	if task.phase=="carry":
		if close(d,base(),18.):
			d.view.ring(base(),GREEN,34.,.44)
			d.view.burst(base(),GREEN,24,60.)
			Sound.fx("bell")
			complete(d,0)
		return
	d.fauna.combat=true
	if task.phase=="lure" and close(d,nest(),SCENT):
		_pounce(d)
		return
	if task.phase=="feed" and close(d,base(),HIVE_RADIUS) and _path(d,base(),hunter()):
		_guard_hive(d)
		return
	task.clock=minf(task.duration,task.clock+dt)
	if task.clock>=task.duration:_transition(d)


func on_drill(d,aim:Vector2,dt:float)->void:
	if not active() or task.phase!="carry" or not close(d,nest(),22.) or aim.x*task.side<.7:return
	task.cut=minf(.45,task.cut+dt)
	if task.cut>=.45:
		d.view.burst(nest(),GOLD,22,64.)
		Sound.fx("break")
		complete(d,1)


func rail(d,drop:float)->float:
	if not active():return drop
	var rise:float=base().y-d.actor.y
	var offset:float=(d.actor.x-base().x)*task.side
	if task.phase=="trail" and offset<2. and d.vel.x*task.side<3.:return drop
	if offset< -14. or offset>task.span+13. or rise<0.:return drop
	if not _path(d,base(),d.actor):return drop
	return minf(drop,rise)


func _hit(d,dir:Vector2,span:float,p:Vector2,r:float,blade:bool)->float:
	if not visible(d,p) or not d.fauna._visible(d.actor,p):return -1.
	if not Rect2(d.view.cam,Vector2(480,270)).has_point(p):return -1.
	if blade:
		var delta:Vector2=p-d.actor
		var axis:=dir.rotated(clampf(dir.angle_to(delta),-Fire.BLADE_HALF,Fire.BLADE_HALF))
		var edge:Vector2=d.actor+axis*clampf(delta.dot(axis),0.,span)
		if delta.dot(dir)<=0 or edge.distance_to(p)>r or not d.fauna._visible(d.actor,edge):return -1.
		return delta.length()
	var dist:=Fire.intersection(d.actor,dir,span,p,r)
	if dist<0. or not d.fauna._visible(d.actor,d.actor+dir*dist):return -1.
	return dist


func _attack(d,direction:Vector2,travel:float,blade:bool)->void:
	if not active() or d.hp<=0 or d.recovering or direction.is_zero_approx() or not direction.is_finite():return
	var gun:Dictionary=d.weapon_stats()
	if gun.has("mode"):
		if warn<=0.:
			warn=1.55
			d.hint("V 切回直射，或换热能刃",1.4)
		return
	if travel<=0 or not is_finite(travel) or gun.ranged==blade:return
	var ray:=direction.normalized()
	var span:=minf(travel,gun.reach)
	var insect:bool=task.phase=="beetles"
	var lightning:bool=task.phase=="moth"
	if not insect and not lightning and task.phase not in ["break","sac","feed"]:return
	var best:=INF
	var marker:=-1
	var strike:=Vector2.ZERO
	for i in (2 if insect else 1):
		if insect and not (task.bugs&(1<<i)):continue
		var p:=bug(i) if insect else (moth() if lightning else weak())
		var hit:=_hit(d,ray,span,p,6.5 if insect or lightning else 9.2,blade)
		if hit>=0. and hit<best:
			best=hit
			marker=i
			strike=p
	if marker<0:return
	Impact.hit(d.view,strike,ray,gun.id,gun.power,true,false)
	if insect or lightning:
		d.view.burst(strike,PURPLE if lightning else GREEN,13,72.)
		d.view.quake(1.4)
		Voice.play(Voice.OWL,"break",strike,d.actor,-4.)
		if insect:task.bugs&=~(1<<marker)
		if task.bugs==0:
			_begin("moth" if insect and site.variant==1 else "lure",2.15)
			Voice.play(Voice.OWL,"windup",hunter(),d.actor,-1.)
		return
	var crown:bool=task.crown>0
	var loss:=mini(task.crown if crown else task.sac,gun.power)
	if crown:task.crown-=loss
	else:task.sac-=loss
	flash=.13
	d.view.burst(strike,GOLD if crown else GREEN,3,59.)
	d.view.quake(1.2)
	d.hud.float_text(strike+Vector2.UP*11,str(loss),GREEN)
	if task.sac>0:Voice.play(Voice.OWL,"impact",strike,d.actor,-8.,"armor")
	if crown and task.crown==0:
		d.view.ring(hunter(),GOLD,42,.29)
		d.view.quake(3.8)
		Voice.play(Voice.OWL,"break",hunter(),d.actor)
		_quill(d)
	elif task.sac==0:
		var center:=hunter()
		d.view.ring(center,GREEN,62,.56)
		d.view.ring(center,GOLD,38,.31)
		d.view.quake(5.2)
		d.view.burst(center,RED,40,130.)
		Voice.play(Voice.OWL,"death",center,d.actor)
		Game.inc("kills")
		_begin("pod")
	elif task.phase=="sac" and task.sac<=66 and not task.get("rescued",false):
		_begin("feed",1.82)
		Voice.play(Voice.OWL,"windup",hunter(),d.actor,-1.)


func on_shot(d,direction:Vector2,travel:=0.)->void:
	_attack(d,direction,travel,false)


func on_blade(d,direction:Vector2,travel:float)->void:
	_attack(d,direction,travel,true)


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if not Rect2(-140,-60,760,480).has_point(anchor-cam):return
	if active():Art.draw(self,d,c,cam,t)
	elif task.is_empty() and visible(d,anchor):Art.scouts(c,anchor-cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if active():Art.front(self,d,c,cam,t)
