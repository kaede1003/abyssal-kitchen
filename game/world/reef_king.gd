extends "res://game/world/reef_base.gd"
## A walking city. Its tethers span a natural gallery in the breached
## district. Everything including the two bells uses the real shot segment.
const Art=preload("res://game/world/reef_king_art.gd")
const Fire=preload("res://game/world/weapon_fire.gd")
const Impact=preload("res://game/art/impact_art.gd")
const CLAW:=88
const WALL:=198
const HP:=CLAW+WALL+1
const MINT:=Color("76ffce")
const SKY:=Color("86ebff")
const GOLD:=Color("ffcf79")
const HOT:=Color("ff5851")
const STAGES:={"channel":"潮道","orb":"寻潮","escort":"护送潮灵","bell":"王印双钟","pin":"碎螯",
	"charge":"裂堤","ebb":"回潮","siege":"投石雨","split":"蜕壳"}
var flash:=0.
var absorbed:=0.
var clang:=0.
var end_time:=-10.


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
	if task.cut<0 or task.cut>.43 or (task.phase!="split" and task.cut>0):return false
	if site.city==0 and (task.phase=="bell" or task.bell!=0):return false
	if site.city==1 and (task.phase in ["orb","escort"] or task.bubble):return false
	if task.phase=="bell" and task.bell not in [0,1]:return false
	if site.city==1 and task.phase not in ["channel","bell"] and task.bell!=2:return false
	if task.phase=="channel" and task.bell!=0:return false
	if task.phase in ["orb","escort","bell","channel"] and (task.claw!=CLAW or task.wall!=WALL):return false
	if task.phase=="pin" and task.claw==0:return false
	if task.phase=="ebb" and site.variant!=1:return false
	if task.phase in ["siege","split"] and task.claw!=0:return false
	if (task.phase=="split")!=(task.wall==0):return false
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
	Sound.fx("roar")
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
		"pin":return "直射或挥刃，打断发亮的螯钳。"
		"charge":return "收绳跃过横扫，再下落。"
		"ebb":return "回潮扑向井壁，向下潜入横道。"
		"siege":return "投石落空会震开胸甲，击中你则合拢。瞄准绿光。"
	return "贴近钻青锁放生，或点射、挥刃击红核取材。"


func tip(d,p:Vector2)->String:
	if not active():return ""
	for q in [root_pos(),king(),beacon(),weak(),latch()]:
		if p.distance_to(q)<24 and clear(d,q):
			var mode:="\nV 切回直射，或使用热能刃。" if d.weapon_stats().has("mode") else ""
			return site.title+" · "+tip_line()+mode
	return ""


func meter()->Dictionary:
	if not active() or task.phase=="channel":return {}
	return {"hp":task.claw+task.wall+1,"total":HP,"hunt_title":site.title,"hunt":"reef_king",
		"trait_name":("胸甲震开" if exposed() else "引石落空") if task.phase=="siege" else STAGES[task.phase],"hunt_hint":tip_line()}


func _begin(stage:String,span:float)->void:
	task.phase=stage
	task.clock=0.
	task.duration=span
	task.struck=false


func _pin(d)->void:
	_begin("pin",3.2)
	d.view.burst(weak(),SKY,16,78.)
	d.view.ring(weak(),MINT,32,.4)
	Sound.fx("seal")


func _charge(d)->void:
	# An underpowered blade can need a second pass. Resume from the
	# actual claw position instead of jumping back to the far bank.
	task.lock_x=task.x
	_begin("charge",1.77)
	d.view.ring(king(),HOT,35,.38)
	d.view.quake(2.4)
	Sound.fx("charge")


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
	_begin("siege",1.17 if task.wall>=95 else .96)
	var origin:=root_pos()
	task.lock_x=d.actor.x-origin.x
	task.lock_y=d.actor.y-origin.y
	Sound.fx("charge")


func _impact(d,p:Vector2,r:float)->void:
	d.view.burst(p,HOT,20,112.)
	d.view.ring(p,GOLD,r,.29)
	d.view.quake(3.6)
	Sound.fx("blast")
	if d.actor.distance_to(p)<=r:_hurt(d,p,38)


func _advance(d)->void:
	match task.phase:
		"orb","escort","bell":
			# A sleeping giant never opens itself. Playing for time brings
			# an aimed stone, not a free transition.
			_impact(d,target(),19.)
			task.clock=0.
			task.struck=false
		"pin":_charge(d)
		"charge":
			d.view.quake(4.)
			d.view.burst(king(),GOLD,31,114.)
			Sound.fx("blast")
			if site.variant==1:
				_begin("ebb",1.06)
				Sound.fx("charge")
			elif task.claw>0:_pin(d)
			else:_mark(d)
		"ebb":
			if d.actor.y<root_pos().y-22 and absf(d.actor.x-root_pos().x)<27:
				_hurt(d,pos(0,-20.),41)
			d.view.beam(root_pos(),pos(0,-116.),SKY,6.,.28)
			d.view.burst(root_pos(),SKY,26,114.)
			d.view.quake(3.)
			Sound.fx("blast")
			if task.claw>0:_pin(d)
			else:_mark(d)
		"siege":
			var open_before:=exposed()
			_impact(d,target(),27.)
			# A missed stone yanks the winch open. Absorbing the hit
			# with the escort shield still leaves the breastplate closed.
			task.exposed=d.actor.distance_to(target())>27.
			if exposed()!=open_before:
				var tone:=MINT if exposed() else GOLD
				d.view.burst(weak(),tone,19,82.)
				d.view.ring(weak(),tone,27,.33)
				d.hud.float_text(weak()+Vector2.UP*22,"破绽" if exposed() else "合甲",tone)
				Sound.fx("break2" if exposed() else "servo")
			_mark(d)


func tick(d,dt:float)->void:
	if task.is_empty():
		if d.hp>0 and not d.recovering and not d.fauna.boss_active and not d.fauna.hunting() and near(d,anchor,30.):_wake(d)
		return
	if not active() or d.recovering:return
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
	task.clock=minf(task.duration,task.clock+dt)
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
			if k>.03 and near(d,king(),24.):_hurt(d,king(),44)
		"siege":
			task.march+=dt
			task.x=lerpf(13.,task.span-18.,.5-.5*cos(task.march*2.25))
		"split":
			task.x=move_toward(task.x,task.span*.62,dt*135.)
			return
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
	if not active() or d.hp<=0 or d.recovering or task.phase not in ["bell","pin","siege","split"]:return
	if not direction.is_finite() or direction.is_zero_approx() or travel<=0 or not is_finite(travel):return
	var gun:Dictionary=d.weapon_stats()
	if gun.has("mode") or gun.ranged==blade:return
	var p:=weak()
	var axis:=direction.normalized()
	if not _contact(d,axis,minf(travel,gun.reach),p,7.8 if task.phase=="bell" else 9.4,blade):return
	if task.phase=="siege" and not exposed():
		if clang<=0.:
			clang=.53
			d.view.burst(p,GOLD,8,49.)
			Sound.fx("hit")
			d.hud.float_text(p+Vector2.UP*13,"格挡",GOLD)
		return
	if task.phase=="bell":
		task.bell+=1
		task.clock=0.
		d.view.ring(p,GOLD,29,.32)
		Sound.fx("bell")
		if task.bell==2:
			task.wall-=44
			d.view.beam(p,king(),GOLD,3.5,.26)
			d.hud.float_text(p+Vector2.UP*12,"反戈 44",GOLD)
			_pin(d)
		return
	if task.phase=="split":
		if task.clock<.55 or not d.fauna.rhythm.spend_edge():return
		_finish(d,1)
		return
	var pin:bool=task.phase=="pin"
	var n:=mini(task.claw if pin else task.wall,gun.power)
	if n<=0:return
	if pin:task.claw-=n
	else:task.wall-=n
	flash=.15
	d.hud.float_text(p+Vector2.UP*13,str(n),MINT)
	d.view.burst(p,MINT,9,89.)
	d.view.quake(1.3)
	Sound.fx("hit")
	Impact.hit(d.view,p,axis,gun.id,n,true,false)
	if pin and task.claw==0:
		d.view.burst(p,GOLD,38,114.)
		Sound.fx("break2")
		_charge(d)
	elif not pin and task.wall==0:
		d.view.ring(king(),MINT,55,.42)
		d.view.burst(p,SKY,26,92.)
		d.view.quake(4.)
		_begin("split",1.)
		Sound.fx("seal")


func _finish(d,pick:int)->void:
	end_time=d.elapsed
	var p:=king()
	var shade:=MINT if pick==0 else HOT
	d.view.burst(p,shade,41,127.)
	d.view.ring(p,GOLD,75,.57)
	d.view.ring(p,shade,53,.42)
	d.view.quake(5.5)
	if pick==1:
		Game.inc("kills")
		d.view.burst(p,GOLD,42,145.)
		Sound.fx("blast")
	else:Sound.fx("bell")
	complete(d,pick)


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
	if active():Art.draw(self,d,c,cam,t)
	elif task.get("returning",false) and d.elapsed-end_time<.86:
		Art.after(c,king()-cam,task.side,(d.elapsed-end_time)/.86,task.choice==0)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if active():Art.front(self,d,c,cam,t)
