extends "res://game/world/reef_base.gd"
## A walking city. Its tethers span a natural gallery in the breached
## district. Everything including the two bells uses the real shot segment.
const Art=preload("res://game/world/reef_king_art.gd")
const Fire=preload("res://game/world/weapon_fire.gd")
const Impact=preload("res://game/art/impact_art.gd")
const Stage=preload("res://game/world/reef_king_stage.gd")
const Patterns=preload("res://game/world/reef_king_patterns.gd")
const Voice=preload("res://game/audio/side_audio.gd")
# One shared meter. Even an all-hit 135 DPS build needs 624 seconds
# after the twin bells. No clock or minimum round count gates damage.
const CLAW:=4320
const WALL:=82080
const SALVO:=2160
const ARMOR_LIMIT:=135.
const MARK_RADIUS:=24.
const MARK_TIME:=6.6
const HP:=CLAW+WALL+1
const MINT:=Color("76ffce")
const SKY:=Color("86ebff")
const GOLD:=Color("ffcf79")
const HOT:=Color("ff5851")
const STAGES:={"channel":"潮道","orb":"寻潮","escort":"护送潮灵","bell":"王印双钟","pin":"碎螯",
	"charge":"裂堤","ebb":"回潮","siege":"投石雨","split":"蜕壳"}
# Transient recoil lives outside the validated task and never gates damage.
var release_pose:=0
var release_age:=-1.
var flash:=0.
var absorbed:=0.
var clang:=0.
var end_time:=-10.
var ending:=false


func setup(_d)->void:
	if not task.is_empty() and not task.has("intro"):
		# M12 saves used 88 claw + 198 shell. Preserve broken parts,
		# spent bells and the fraction remaining within each part.
		task.claw=ceili(CLAW*task.claw/88.)
		task.wall=ceili(WALL*task.wall/198.)
		_setup_clock()
		if task.phase not in ["channel","bell","orb"]:task.intro=Stage.duration(-1)
		if task.phase=="siege":Patterns.begin(self,_d)


func _setup_clock()->void:
	task.merge({"intro":0.,"hits":0,"output":0.,"dodges":0,
		"pressure":0.,"anchor_x":0.,"anchor_y":0.,"air_bonus":0.})


func entering()->bool:
	return active() and task.phase in ["orb","bell"] and task.intro<Stage.duration(-1)


func finale()->bool:
	return ending


func cinema()->bool:
	return ending or entering()


func skip()->void:
	if ending:ending=false
	elif entering():task.intro=Stage.duration(-1)


func show(d,dt:float)->void:
	var kind:int=task.choice if ending else -1
	var age:float=(d.elapsed-end_time) if ending else (task.intro+dt)
	var limit:=Stage.duration(kind)
	var last:=age-dt
	Stage.cue(self,d,kind,-.001 if last<.00001 else last,minf(age,limit))
	if ending:
		if age>=limit:ending=false
	else:task.intro=minf(age,limit)


func active()->bool:
	return not task.is_empty() and not task.returning


func valid()->bool:
	if task.is_empty():return true
	if not task.get("phase") is String or not STAGES.has(task.phase):return false
	for key in ["returning","bubble","struck"]:
		if not task.get(key) is bool:return false
	for key in ["claw","wall","bell","side","span","rise"]:
		if not task.get(key) is int:return false
	for key in ["age","clock","duration","march","x","lock_x","lock_y","cut"]:
		if not (task.get(key) is int or task.get(key) is float) or not is_finite(task[key]):return false
	if task.has("exposed") and (not task.exposed is bool or (task.exposed and task.phase not in ["siege","split"])):return false
	if task.side not in [-1,1] or task.span not in [80,100,120] or task.rise not in [0,20,40,60]:return false
	if task.claw<0 or task.claw>CLAW or task.wall<0 or task.wall>WALL:return false
	if task.duration<=0 or task.duration>10. or task.clock<0 or task.clock>task.duration:return false
	if task.march<0 or task.age<0 or task.x<0 or task.x>task.span:return false
	if task.has("marching") and not task.marching is bool:return false
	if task.has("pace"):
		if not (task.pace is float or task.pace is int) or not is_finite(task.pace) or task.pace<0. or task.pace>1.:return false
	if task.cut<0 or task.cut>.43 or (task.phase!="split" and task.cut>0):return false
	if site.city==0 and (task.phase=="bell" or task.bell!=0):return false
	if site.city==1 and (task.phase in ["orb","escort"] or task.bubble):return false
	if task.phase=="bell" and task.bell not in [0,1]:return false
	if site.city==1 and task.phase not in ["channel","bell"] and task.bell!=2:return false
	if task.phase=="channel" and task.bell!=0:return false
	if task.phase in ["orb","escort","bell","channel"]:
		if task.claw!=(CLAW if task.has("intro") else 88) or task.wall!=(WALL if task.has("intro") else 198):return false
	if task.phase=="pin" and task.claw==0:return false
	if task.phase=="ebb" and site.variant!=1:return false
	if task.phase in ["siege","split"] and task.claw!=0:return false
	if (task.phase=="split")!=(task.wall==0):return false
	if task.has("intro"):
		for key in ["intro","pressure","anchor_x","anchor_y","output","air_bonus"]:
			if not (task.get(key) is float or task.get(key) is int) or not is_finite(task[key]):return false
		for key in ["hits","dodges"]:
			if not task.get(key) is int or task[key]<0:return false
		if task.intro<0 or task.intro>Stage.duration(-1) or task.pressure<0 or task.pressure>MARK_TIME:return false
		if task.output<0 or task.air_bonus<0 or not Patterns.valid(self):return false
	elif task.claw>88 or task.wall>198:return false
	if task.returning:return task.phase=="split" and task.get("choice") in [0,1] and (task.choice==0)==(task.cut>=.43)
	return not task.has("choice")


func clear(d,p:Vector2)->bool:
	var cell:Vector2i=d.tile_at(p)
	if not d.surveyed(cell) or d.cave.solid(cell.x,cell.y):return false
	var id:int=cell.x+d.cave.half_width+cell.y*d.cave.width
	return id>=0 and id<d.sight.visible.size() and d.sight.visible[id]!=0


func near(d,p:Vector2,r:float)->bool:
	return d.actor.distance_to(p)<=r and clear(d,p) and d.fauna._visible(d.actor,p)


func _wake(d)->void:
	release_pose=0
	var score:=-INF
	var side:=1
	var rise:=0
	var span:=80
	for j in 4:
		var root:=anchor+Vector2.UP*j*20
		if not d.rope.clear(root,anchor,Vector2(6.,7.)):break
		for dir:int in [1,-1]:
			var rating:float=-8*j
			for k in range(1,7):
				var cell:Vector2i=d.tile_at(root)+Vector2i(dir*k,0)
				if d.cave.solid(cell.x,cell.y):
					if d.cave.hardness(cell.x,cell.y)<0:break
					rating-=30.
				else:rating+=2.
				if not d.cave.solid(cell.x,cell.y-1):rating+=.7
				if k>=4 and rating>score:
					score=rating
					side=dir
					span=20*k
					rise=20*j
	task={"returning":false,"phase":"channel","claw":CLAW,"wall":WALL,"bell":0,
		"side":side,"span":span,"rise":rise,"age":0.,"clock":0.,"duration":1.,"cut":0.,
		"march":0.,"x":span-19.,"lock_x":0.,"lock_y":0.,"bubble":false,"struck":false}
	_setup_clock()
	Voice.play(Voice.CITADEL,"windup",root_pos(),d.actor)
	d.view.ring(root_pos(),SKY,49,.62)
	d.view.quake(2.)
	_ready_bay(d)


func root_pos()->Vector2:
	return anchor+Vector2.UP*task.rise


func pos(x:float,y:=0.)->Vector2:
	return root_pos()+Vector2(task.side*x,y)


func _ready_bay(d)->void:
	if d.rope.clear(root_pos(),pos(task.span),Vector2(6.,7.)):
		_begin("orb" if site.city==0 else "bell",6.)


func progress()->float:
	return task.clock/task.duration


func spirit()->Vector2:
	return pos(sin(task.age*4.)*3.,-59.+6.*sin(task.age*2.4))


func beacon()->Vector2:
	if task.phase=="orb" or (task.phase=="bell" and task.bell==0):return spirit()
	if task.phase=="escort":return pos(task.span*.38)
	return pos(task.x-10.,-3.)


func king()->Vector2:
	return pos(task.x,sin(task.age*3.)*2.)


func latch()->Vector2:
	return pos(task.x-20.,0.)


func target()->Vector2:
	return root_pos()+Vector2(task.lock_x,task.lock_y)


func weak()->Vector2:
	if task.phase=="bell":return beacon()
	if task.phase=="pin":return pos(task.x-18.+6.*sin(task.age*4.2),sin(task.age*4.5)*4.)
	if task.phase=="siege":return pos(task.x-7.,4.*sin(task.age*5.))
	return pos(task.x+8.,-2.)


func exposed()->bool:
	return task.get("exposed",false)


func tip_line()->String:
	match task.phase:
		"channel":return "钻开螯足所指的横道。"
		"orb":return "收绳接住上方潮灵，再把它送到螯前。"
		"escort":return "带潮灵入青环。潮灵替你抵挡一次攻击。"
		"bell":return "击响井上金钟，调遣城弩。" if task.bell==0 else "击响背钟，令城弩反击。"
		"pin":return "移动射击或挥刃断螯，离开潮压圈。命中与闪避可补氧。"
		"charge":return "收绳跃过横扫，再下落。"
		"ebb":return "回潮扑向井壁，向下潜入横道。"
		"siege":return Patterns.hint(self)
	return "贴近钻青锁放生，或点射、挥刃击红核取材。"


func tip(d,p:Vector2)->String:
	if not active():return ""
	for q in [root_pos(),king(),beacon(),weak(),latch()]:
		if p.distance_to(q)<24 and clear(d,q):
			if task.phase in ["pin","charge","ebb","siege"]:return site.title
			var mode:="\nV 切回直射，或使用热能刃。" if d.weapon_stats().has("mode") else ""
			return site.title+" · "+tip_line()+mode
	return ""


func meter()->Dictionary:
	if not active() or entering() or task.phase=="channel":return {}
	return {"hp":task.claw+task.wall+1,"total":HP,"hunt_title":site.title,"hunt":"reef_king",
		"cue":1. - progress(), "vulnerable":task.phase == "pin" or exposed(),
		"riposte":task.phase == "siege" and Patterns.riposte(self),
		"trait_name":Patterns.title(self) if task.phase=="siege" else ("潮压将至" if task.pressure>=5. else STAGES[task.phase]),"hunt_hint":tip_line()}


func _begin(stage:String,span:float)->void:
	task.phase=stage
	task.clock=0.
	task.duration=span
	task.struck=false


func _pin(d)->void:
	_begin("pin",7.1)
	d.view.burst(weak(),SKY,16,78.)
	d.view.ring(weak(),MINT,32,.4)
	Voice.play(Voice.CITADEL,"impact",weak(),d.actor,-5.)


func _charge(d)->void:
	# An underpowered blade can need a second pass. Resume from the
	# actual claw position instead of jumping back to the far bank.
	task.lock_x=task.x
	_begin("charge",1.77)
	d.view.ring(king(),HOT,35,.38)
	d.view.quake(2.4)
	Voice.play(Voice.CITADEL,"dash",king(),d.actor)


func _hurt(d,p:Vector2,n:int)->void:
	if task.struck or not d.fauna._visible(d.actor,p):return
	task.struck=true
	if task.bubble:
		task.bubble=false
		absorbed=.42
		d.view.burst(d.actor,SKY,26,72.)
		d.view.ring(d.actor,MINT,38,.39)
		d.hud.float_text(d.actor+Vector2.UP*14,"潮灵护盾",SKY)
		Sound.fx("seal")
	else:d.hurt(n,p,site.title)


func _mark(d)->void:
	task.pressure=0.
	Patterns.begin(self,d)


func dodge_reward(d)->void:
	if d.hp<=0 or d.recovering:return
	task.dodges+=1
	task.air_bonus+=d.support.dodge(d,true,3. if task.phase=="siege" else 2.)
	d.view.ring(d.actor,SKY,15.,.25)
	if task.dodges%5==1:d.hud.float_text(d.actor+Vector2.UP*14,"潮息",SKY)


func _pressure(d,dt:float)->void:
	var origin:=Vector2(task.anchor_x,task.anchor_y)
	if task.pressure<=0. or d.actor.distance_to(origin)>MARK_RADIUS:
		task.anchor_x=d.actor.x
		task.anchor_y=d.actor.y
		task.pressure=0.
	var last:float=task.pressure
	task.pressure+=dt
	if last<5. and task.pressure>=5.:
		Voice.play(Voice.CITADEL,"windup",origin,d.actor,-2.)
	if task.pressure<MARK_TIME:return
	task.pressure=0.
	d.view.ring(origin,HOT,55.,.42)
	d.view.burst(origin,HOT,36,109.)
	d.view.quake(5.)
	Voice.play(Voice.CITADEL,"attack",origin,d.actor)
	if task.bubble:
		task.bubble=false
		absorbed=.42
		d.view.ring(d.actor,MINT,38,.39)
	else:d.hurt(400.,origin,"潮压震爆")


func _impact(d,p:Vector2,r:float)->void:
	d.view.burst(p,HOT,20,112.)
	d.view.ring(p,GOLD,r,.29)
	d.view.quake(3.6)
	Voice.play(Voice.CITADEL,"impact",p,d.actor)
	if d.actor.distance_to(p)<=r:_hurt(d,p,115)


func _advance(d)->void:
	if task.phase in ["charge","ebb","siege"]:
		release_pose=Art.Frames.cast(task)
		release_age=task.age
	match task.phase:
		"orb","escort","bell":
			# A sleeping giant never opens itself. Playing for time brings
			# an aimed stone, not a free transition.
			_impact(d,target(),19.)
			task.clock=0.
			task.struck=false
		"pin":_charge(d)
		"charge":
			if not task.struck and d.actor.y<root_pos().y-21.:dodge_reward(d)
			d.view.quake(4.)
			d.view.burst(king(),GOLD,31,114.)
			Voice.play(Voice.CITADEL,"impact",king(),d.actor)
			if site.variant==1:
				_begin("ebb",1.06)
				Voice.play(Voice.CITADEL,"windup",king(),d.actor,-3.)
			elif task.claw>0:_pin(d)
			else:_mark(d)
		"ebb":
			if d.actor.y<root_pos().y-22 and absf(d.actor.x-root_pos().x)<27:
				_hurt(d,pos(0,-20.),126)
			d.view.beam(root_pos(),pos(0,-116.),SKY,6.,.28)
			d.view.burst(root_pos(),SKY,26,114.)
			d.view.quake(3.)
			Voice.play(Voice.CITADEL,"attack",root_pos(),d.actor)
			if task.claw>0:_pin(d)
			else:_mark(d)
		"siege":Patterns.resolve(self,d)


func tick(d,dt:float)->void:
	if task.is_empty():
		if d.hp>0 and not d.recovering and not d.fauna.boss_active and not d.fauna.hunting() and near(d,anchor,30.):_wake(d)
		return
	if not active() or entering() or d.recovering:return
	if d.actor.distance_to(anchor)>222.:
		task={}
		return
	task.age+=dt
	flash=maxf(0.,flash-dt)
	absorbed=maxf(0.,absorbed-dt)
	clang=maxf(0.,clang-dt)
	if task.phase=="channel":
		_ready_bay(d)
		return
	d.fauna.combat=true
	if task.phase in ["pin","charge","ebb"]:_pressure(d,dt)
	if d.hp<=0:return
	task.clock=minf(task.duration,task.clock+dt)
	var old_x:float=task.x
	if task.phase in ["orb","escort","bell"] and task.clock<task.duration-1.24:
		task.lock_x=d.actor.x-root_pos().x
		task.lock_y=d.actor.y-root_pos().y
	match task.phase:
		"orb":
			if near(d,spirit(),14.):
				task.bubble=true
				_begin("escort",7.)
				d.view.burst(d.actor,SKY,17,66.)
				Sound.fx("pickup")
		"escort":
			if near(d,beacon(),15.):_pin(d)
		"pin":
			task.x=move_toward(task.x,task.span-19.,dt*64.)
		"charge":
			var k:=smoothstep(.55,.98,progress())
			task.x=lerpf(task.lock_x,13.,k)
			if k>.03 and near(d,king(),24.):_hurt(d,king(),132)
		"siege":
			Patterns.tick(self,d,dt)
		"split":
			task.x=move_toward(task.x,task.span*.62,dt*135.)
			task.marching=false
			return
	task.marching=absf(task.x-old_x)>.01
	# The deck can reverse even on a nominally stationary coil shot.
	# Weight the walking legs by real travel, not the pattern's endpoints.
	var speed:=absf(task.x-old_x)/maxf(.001,dt)
	task.pace=move_toward(task.get("pace",0.),smoothstep(0.,24.,speed),dt*12.)
	if task.clock>=task.duration:_advance(d)


func _contact(d,axis:Vector2,span:float,p:Vector2,r:float,blade:bool)->bool:
	if not clear(d,p) or not d.fauna._visible(d.actor,p) or not Rect2(d.view.cam,Vector2(480,270)).has_point(p):return false
	if blade:
		var v:Vector2=p-d.actor
		var ray:=axis.rotated(clampf(axis.angle_to(v),-Fire.BLADE_HALF,Fire.BLADE_HALF))
		var edge:Vector2=d.actor+ray*clampf(v.dot(ray),0.,span)
		return v.dot(axis)>0 and edge.distance_to(p)<=r and d.fauna._visible(d.actor,edge)
	var dist:=Fire.intersection(d.actor,axis,span,p,r)
	return dist>=0 and d.fauna._visible(d.actor,d.actor+axis*dist)


func _attack(d,direction:Vector2,travel:float,blade:bool)->void:
	if not active() or entering() or d.hp<=0 or d.recovering or task.phase not in ["bell","pin","siege","split"]:return
	if not direction.is_finite() or direction.is_zero_approx() or travel<=0 or not is_finite(travel):return
	var gun:Dictionary=d.weapon_stats()
	if gun.has("mode") or gun.ranged==blade:return
	var p:=weak()
	var axis:=direction.normalized()
	if task.phase=="siege" and Patterns.intercept(self,d,axis,minf(travel,gun.reach),blade):return
	if not _contact(d,axis,minf(travel,gun.reach),p,7.8 if task.phase=="bell" else 9.4,blade):return
	if task.phase=="siege" and not exposed():
		if clang<=0.:
			clang=.53
			d.view.burst(p,GOLD,8,49.)
			Voice.play(Voice.CITADEL,"impact",p,d.actor,-4.,"armor")
			d.hud.float_text(p+Vector2.UP*13,"格挡",GOLD)
		return
	if task.phase=="bell":
		task.bell+=1
		task.clock=0.
		d.view.ring(p,GOLD,29,.32)
		Sound.fx("bell")
		if task.bell==2:
			task.wall-=SALVO
			d.view.beam(p,king(),GOLD,3.5,.26)
			d.hud.float_text(p+Vector2.UP*12,"反戈 %d"%SALVO,GOLD)
			_pin(d)
		return
	if task.phase=="split":
		if task.clock<.55 or not d.fauna.rhythm.spend_edge():return
		_finish(d,1)
		return
	var pin:bool=task.phase=="pin"
	# The centre pellet has already passed the wall and range checks.
	# Only pellets whose own rays reach the socket contribute to this hit.
	var power:=int(gun.power)
	if gun.id=="scatter":
		for pellet in int(gun.count):
			if pellet==int(gun.count)/2:continue
			var delta:=lerpf(-gun.spread,gun.spread,float(pellet)/(gun.count-1))
			if _contact(d,axis.rotated(delta),gun.reach,p,9.4,false):power+=int(gun.power)
	var limit:=floori(ARMOR_LIMIT*gun.cooldown)
	var n:=mini(task.claw if pin else task.wall,mini(power,limit))
	if n<=0:return
	task.hits+=1
	task.output+=float(gun.cooldown)
	task.air_bonus+=d.support.hit(d,gun.cooldown)
	if gun.heal>0 and d.siphon_timer<=0:
		d.hp=minf(d.hp_max,d.hp+gun.heal)
		d.siphon_timer=1.35
	if pin:task.claw-=n
	else:task.wall-=n
	flash=.15
	d.hud.float_text(p+Vector2.UP*13,str(n),MINT)
	d.view.burst(p,MINT,9,89.)
	d.view.quake(1.3)
	Voice.play(Voice.CITADEL,"impact",p,d.actor,-8.,"armor")
	Impact.hit(d.view,p,axis,gun.id,n,true,false)
	if pin and task.claw==0:
		d.view.burst(p,GOLD,38,114.)
		Voice.play(Voice.CITADEL,"break",p,d.actor)
		_charge(d)
	elif not pin and task.wall==0:
		d.view.ring(king(),MINT,55,.42)
		d.view.burst(p,SKY,26,92.)
		d.view.quake(4.)
		_begin("split",1.)
		Voice.play(Voice.CITADEL,"break",king(),d.actor)


func _finish(d,pick:int)->void:
	end_time=d.elapsed
	ending=true
	var p:=king()
	var shade:=MINT if pick==0 else HOT
	d.view.burst(p,shade,41,127.)
	d.view.ring(p,GOLD,75,.57)
	d.view.ring(p,shade,53,.42)
	d.view.quake(5.5)
	if pick==1:
		Game.inc("kills")
		d.view.burst(p,GOLD,42,145.)
		Voice.play(Voice.CITADEL,"death",p,d.actor)
	else:Sound.fx("bell")
	complete(d,pick,pick==0)


func on_shot(d,direction:Vector2,travel:=0.)->void:
	_attack(d,direction,travel,false)


func on_blade(d,direction:Vector2,travel:float)->void:
	_attack(d,direction,travel,true)


func on_drill(d,aim:Vector2,dt:float)->void:
	if not active() or task.phase!="split" or task.clock<.55 or not near(d,latch(),27.):return
	var v:Vector2=latch()-d.actor
	if v.length()>6 and aim.dot(v.normalized())<.73:return
	task.cut=minf(.43,task.cut+dt)
	if task.cut>=.43:_finish(d,0)


func rail(d,drop:float)->float:
	if not active() or d.actor.y>root_pos().y:return drop
	var x:float=(d.actor.x-root_pos().x)*task.side
	if x< -18 or x>task.span+10:return drop
	return minf(drop,root_pos().y-d.actor.y)


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if cinema():
		Stage.draw(self,d,c,cam,task.choice if ending else -1,d.elapsed-end_time if ending else task.intro)
	elif active():Art.draw(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if cinema():
		if c!=d.hud:return
		Stage.front(self,d,c,cam,task.choice if ending else -1,d.elapsed-end_time if ending else task.intro)
	elif active():
		Art.front(self,d,c,cam,t)
		if task.pressure>=5.:
			var p:=Vector2(task.anchor_x,task.anchor_y)-cam
			c.draw_circle(p,MARK_RADIUS,Color(HOT,.14))
			c.draw_arc(p,MARK_RADIUS,0,TAU,32,HOT,1.5)
			c.draw_arc(p,MARK_RADIUS*(MARK_TIME-task.pressure)/(MARK_TIME-5.),0,TAU,32,GOLD,1.)
