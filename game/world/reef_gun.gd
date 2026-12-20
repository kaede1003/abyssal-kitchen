extends RefCounted
## A tide effect is an after-hit, not a projectile. Nothing here calls attack,
## emits a primary ray or touches a mechanism, crop or material directly.
const NAMES:=["缠足","补刺","侧折","震退","镜藻网","潮汐环","棱刺叉","连爆刺"]
const DETAILS:=[
	"软藻缠住目标，延缓下一次攻击。",
	"向目标身后补出一支直刺。",
	"向一侧折射，追击侧翼敌人。",
	"推开目标，震到最近的邻敌。",
	"藻网牵住侧翼敌人，向命中点拉拢。",
	"藻潮缠住附近两敌，拖慢反攻。",
	"棱镜分叉，左右各寻一名敌人。",
	"先向前补刺，再从刺尖跳向邻敌。"]
const CAP:=12
const LIFE:=.42
const MAX_FX:=4
const REACH:=[0.,64.,68.,45.,68.,52.,68.,56.]
const SHARE:=[0.,.28,.24,.18,.22,.14,.24,.29]
var flares:Array=[]


static func mode(parts:Vector2i)->int:
	if parts.x not in [-1,0,1] or parts.y not in [-1,0,1]:return -1
	if parts.y==-1:return parts.x
	if parts.x==-1:return 2+parts.y
	return 4+parts.x*2+parts.y


static func title(parts:Vector2i)->String:
	var i:=mode(parts)
	return NAMES[i] if i>=0 else "普通脉冲"


static func detail(parts:Vector2i)->String:
	var i:=mode(parts)
	return DETAILS[i] if i>=0 else "装入核心或回路后，直射命中触发潮铳。"


static func suffix(s:Dictionary,id:String)->String:
	if id!="pulse" or not s.has("reef_arm"):return ""
	var parts:=Vector2i(s.reef_arm.get("core",-1),s.reef_arm.get("circuit",-1))
	if mode(parts)<0:return ""
	return "\n直射  ·  "+title(parts)+"    "+detail(parts)


static func _ordinary(m:Dictionary)->bool:
	return not m.get("elite",0) and m.kind not in ["hunt","boss"] and not m.has("hunt") and not m.has("sand_air") and m.state not in ["tunnel","burrow"]


static func _previous(seen:Array,m:Dictionary)->bool:
	for body in seen:
		if is_same(body,m):return true
	return false


static func _control(m:Dictionary,pull:Vector2,tangle:bool)->void:
	if m.hp<=0 or not _ordinary(m) or m.state in ["charge","strike","dig","stun"]:return
	if tangle:
		# Shorter than even an overdriven pulse interval: never stack delay
		# or erase a committed attack on a held trigger.
		m.cool=maxf(m.cool,.13)
		m.vel*=.15
	if not pull.is_zero_approx():m.vel=(m.vel+pull).limit_length(116.)


static func _fits(delta:Vector2,axis:Vector2,i:int,hop:int)->bool:
	var forward:=axis.dot(delta)
	var side:=axis.cross(delta)
	match i:
		1:return forward>0 and absf(side)<=10.
		2,4:return absf(side)>=maxf(8.,absf(forward))
		6:return forward>0 and (side if hop else -side)>=maxf(6.,forward*.25)
		7:return (forward>0 and absf(side)<=14.) if hop==0 else true
	return true


static func _pick(f,from:Vector2,axis:Vector2,i:int,hop:int,seen:Array,reach_sq:float)->Dictionary:
	var best:Dictionary={}
	var near:float=42. if i==7 and hop==1 else REACH[i]
	for other in f.mobs:
		if other.hp<=0 or not _ordinary(other) or _previous(seen,other):continue
		var p:Vector2=other.p
		var delta:=p-from
		var distance:=delta.length()
		if distance<=.01 or distance>near or not _fits(delta,axis,i,hop):continue
		# No banking round corners, beyond the actual weapon range or into
		# fog. The fork's second hop must clear both the shooter and the hop.
		if f.dive.actor.distance_squared_to(p)>reach_sq:continue
		if not f._target_visible(other,p) or not f._visible(from,p):continue
		best=other
		near=distance
	return best


static func _harm(f,m:Dictionary,from:Vector2,request:int)->int:
	# The production path applies guard, vulnerability, knockback, death
	# and its single loot roll. Budget for vulnerability *before* the hit.
	var factor:=2 if m.exposed>0. or m.get("cracked",false) else 1
	var amount:=floori(float(request)/factor)
	if amount<=0 or m.hp<=0:return 0
	var hp:int=m.hp
	var p:Vector2=m.p
	f._damage(m,amount,true,false,false,p,from)
	if m.hp<=0:f.rhythm.defeat(f.dive,m,p)
	return hp-int(m.hp)


func strike(f,gun:Dictionary,confirmed:Array,parts:Vector2i)->void:
	var i:=mode(parts)
	if i<0 or confirmed.is_empty() or f.boss_active or gun.id!="pulse" or gun.has("mode"):return
	var hit:Dictionary=confirmed[0]
	var body:Dictionary=hit.m
	if not _ordinary(body):return
	var origin:Vector2=hit.at
	var axis:Vector2=hit.axis
	if axis.is_zero_approx():axis=f.dive.actor.direction_to(origin)
	if axis.is_zero_approx():return
	var power:int=gun.power
	var budget:=mini(CAP,floori(.5*power))
	var seen:=[]
	for contact in confirmed:seen.append(contact.m)
	var lines:=PackedVector2Array()
	var from:=origin
	var recoil:=axis*88. if i==3 else Vector2.ZERO
	_control(body,recoil,i in [0,4,5])
	var count:=0 if i==0 else (2 if i in [5,6,7] else 1)
	var loss:=0
	for hop in count:
		if loss>=budget:break
		var other:=_pick(f,from,axis,i,hop,seen,gun.reach*gun.reach)
		if other.is_empty():
			if i==6:continue
			break
		seen.append(other)
		var target:Vector2=other.p
		var share:float=.19 if i==7 and hop==1 else SHARE[i]
		var change:=_harm(f,other,from,mini(budget-loss,roundi(power*share)))
		if change<=0:continue
		loss+=change
		var force:=Vector2.ZERO
		if i==4:force=target.direction_to(origin)*102.
		if i==3:force=origin.direction_to(target)*82.
		_control(other,force,i in [4,5])
		lines.append_array([from,target])
		if i==7:from=target
	if flares.size()>=MAX_FX:flares.pop_front()
	flares.append({"mode":i,"p":origin,"axis":axis,"lines":lines,"loss":loss,"age":0.})


func tick(_d,dt:float)->void:
	for j in range(flares.size()-1,-1,-1):
		flares[j].age+=dt
		if flares[j].age>LIFE:flares.remove_at(j)


func paint(_d,c:CanvasItem,cam:Vector2,_t:float)->void:
	for e in flares:
		preload("res://game/world/reef_gun_art.gd").paint(c,cam,e,e.age/LIFE)
