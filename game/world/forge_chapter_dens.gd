extends "res://game/world/deep_hunt.gd"
## One additional trophy encounter shares the single hunt slot, weapon
## colliders and boss bar. Actor fields use the standard fauna serializer.
const BellArt=preload("res://game/world/forge_chapter_art.gd")
const BODY:=192
const FIN:=88
const WIDE:=46.
const BAND:=15.
const HAMMER:=107.
const RAIL:=78.
const SAFE:=Color("7ffbd4")
const HEAT:=Color("ff714b")
const GLOW:=Color("ffda8d")
var result:=-1
var wreck:Dictionary={}


func setup(f)->void:
	super.setup(f)
	# The planet may have cleared all of its ordinary dens already.
	if active.is_empty():
		for m:Dictionary in f.mobs:
			if m.get("hunt")=="forge":
				active=m
				break
	if active.get("hunt")=="forge":
		if not _legal(active):leave(f)
		else:_fit(f,active)


func _legal(m:Dictionary)->bool:
	if not m.get("phase") in ["wind","stagger","cross","blast","echo","heart","recover"]:return false
	if not m.get("fins") is Array or m.fins.size()!=2:return false
	for piece in m.fins:
		if not piece is int or piece<0 or piece>FIN:return false
	for key in ["timer","duration","elapsed","guard_time","hit","lane","shelf","left","right"]:
		if not (m.get(key) is float or m.get(key) is int) or not is_finite(m[key]):return false
	if not m.get("lock") in [0,1] or not m.get("side") in [-1,1]:return false
	if m.duration<=0 or m.timer<0 or m.timer>m.duration or m.elapsed<0:return false
	if m.left<0 or m.right<0 or m.left>RAIL or m.right>RAIL:return false
	if m.has("launch_y") and (not (m.launch_y is float or m.launch_y is int) or not is_finite(m.launch_y)):return false
	if m.has("hard_stop") and not m.hard_stop is bool:return false
	if not m.get("force") is int or m.force<=0 or not m.get("hp") is int:return false
	if m.get("total")!=BODY+2*FIN or m.hp<=0 or m.hp>m.total:return false
	if m.fins==[0,0]:return m.hp<=BODY and m.phase in ["blast","echo","heart","recover"]
	if m.fins[m.lock]<=0 or m.phase in ["blast","echo","heart"]:return false
	return m.hp==BODY+m.fins[0]+m.fins[1]


func ringing()->bool:
	return running() and active.get("hunt")=="forge"


func leave(f)->void:
	if active.get("hunt")!="forge":
		super.leave(f)
		return
	# During save reconstruction the fauna exists before the view does.
	var position:Variant=active.get("p")
	f.mobs.erase(active)
	active={}
	if position is Vector2 and is_instance_valid(f.dive.view):f.dive.view.burst(position,HEAT,18,50)


func _span(f,origin:Vector2,side:int)->float:
	var reach:=0.
	for length in range(4,93,4):
		var p:=origin+Vector2(length*side,0)
		if not f._free(p) or not f._visible(origin,p):break
		reach=length
	return minf(RAIL,reach-6.) if reach>10 else 0.


func start(f,origin:Vector2,site:Dictionary)->bool:
	var d=f.dive
	if running() or f.boss_active or not d.hearth.task.is_empty() or d.recovering:return false
	var shelf:=0.
	var left:=0.
	var right:=0.
	# Prefer a natural ledge. The two fins unfold horizontally there. Where
	# a cave is narrow they fold vertically along the excavated winch line.
	for n in [1,2,0,3]:
		var center:Vector2=origin+Vector2.UP*(n*20)
		if not f._free(center) or not f._visible(origin,center):continue
		var lo:=_span(f,center,-1)
		var hi:=_span(f,center,1)
		if lo+hi>left+right:
			shelf=-n*20
			left=lo
			right=hi
	if maxf(left,right)<46.:
		shelf=-52.
		left=0.
		right=0.
		if not f._visible(origin,origin+Vector2.UP*76) or not f._free(origin+Vector2.UP*52):return false
	var m:Dictionary=f.add("hunt",d.tile_at(origin))
	m.hunt="forge"
	m.hunt_title=site.title
	m.hunt_hint=site.hint
	m.trait_name="双鳍铸锁"
	m.wake=true
	m.total=BODY+FIN*2
	m.hp=m.total
	m.fins=[FIN,FIN]
	m.home=origin
	m.shelf=shelf
	m.left=left
	m.right=right
	m.side=1 if right>=left else -1
	m.lock=0
	m.elapsed=0.
	m.guard_time=0.
	m.hit=0.
	m.force=roundi(29*f._difficulty)
	m.lane=0.
	m.p=origin+Vector2(_end(m,m.side),shelf)
	_fit(f,m)
	result=-1
	active=m
	_aim(m,d,"wind")
	d.view.ring(m.p,HEAT,43,.43)
	d.view.burst(m.p,GLOW,22,61.)
	d.view.quake(2.4)
	return true


static func _end(m:Dictionary,side:int)->float:
	return m.right if side>0 else -m.left


static func socket(m:Dictionary,i:int)->Vector2:
	var k:float=m.elapsed*3.7
	var s:=1. if i==0 else -1.
	if m.left+m.right==0.:return m.p+Vector2(3.5*sin(k)*s,s*(19.+2.*cos(k)))
	var span:float=m.down if i==0 else m.up
	return m.p+Vector2((-13.+4.*sin(k))*m.side,(13.5+2.*sin(k*1.42))*s*span)


func _fit(f,m:Dictionary)->void:
	# A generated one-cell tunnel can otherwise bury the upper resonator
	# inside an unbreakable roof. Fold that fin toward the open rail. The
	# same pivot drives the sprite, auto-aim, manual shots and explosions.
	m.down=1.
	m.up=1.
	if m.left+m.right==0. or m.fins==[0,0]:return
	for i in 2:
		if m.fins[i]<=0:continue
		var key:="down" if i==0 else "up"
		for bend in [1.,.61,.28]:
			m[key]=bend
			if f._visible(m.p,socket(m,i)):break


func target_parts(m:Dictionary)->Array[Vector3]:
	if m.get("hunt")!="forge":return super.target_parts(m)
	var points:Array[Vector3]=[]
	if m.phase=="stagger":
		var p:=socket(m,m.lock)
		points.append(Vector3(p.x,p.y,6.4))
	else:points.append(Vector3(m.p.x,m.p.y,10.0))
	return points


func _begin(m:Dictionary,state:String,seconds:float)->void:
	m.erase("hard_stop")
	m.phase=state
	m.duration=seconds
	m.timer=seconds


func _aim(m:Dictionary,d,state:String)->void:
	m.target=d.actor
	_begin(m,state,1.03 if state=="wind" else (.83 if state=="blast" else .74))
	Voice.play(Voice.FORGE,"windup",m.p,d.actor,-2.)


# The first beat still requires a dodge. On the return beat a fresh
# close-range swing can catch the bronze shell before its hammer falls.
func parry_echo(f, m: Dictionary, contact: Vector2) -> bool:
	if not is_same(active, m) or not ringing() or not BellArt.can_parry(m): return false
	if not contact.is_finite() or contact.distance_to(m.p) > 1.0: return false
	if not f._target_visible(m, contact) or not f.rhythm.spend_edge(): return false
	var d = f.dive
	_begin(m, "heart", 2.02)
	d.view.accent("counter", contact, d.actor.direction_to(contact), GLOW, .36)
	d.view.ring(m.p, SAFE, 38, .32)
	d.hud.float_text(contact + Vector2.UP * 21, "反击", GLOW)
	Sound.fx("riposte")
	return true


func damage(f,m:Dictionary,amount:int,at:Vector2,source:Vector2)->void:
	if m.get("hunt")!="forge":
		super.damage(f,m,amount,at,source)
		return
	if not ringing() or not is_same(active,m) or not at.is_finite() or amount<=0:return
	if not f._target_visible(m,at,source):return
	var d=f.dive
	var fin:bool=m.phase=="stagger"
	var center:Vector2=socket(m,m.lock) if fin else m.p
	if at.distance_squared_to(center)>1.:return
	if not fin and m.phase!="heart":
		if m.guard_time<=0.:
			m.guard_time=.73
			d.view.burst(at,GLOW,7,43.)
			d.hud.float_text(at+Vector2.UP*16,"躲过钟摆" if m.fins!=[0,0] else "避开回响",GLOW)
			Voice.play(Voice.FORGE,"impact",at,d.actor,-4.,"armor")
		return
	var n:=mini(amount,m.fins[m.lock] if fin else m.hp)
	if n<=0:return
	m.hp-=n
	m.hit=.15
	d.hud.float_text(at+Vector2.UP*10,str(n),SAFE)
	d.view.burst(at,SAFE,10,68.)
	d.view.quake(1.2)
	if m.hp>0:Voice.play(Voice.FORGE,"impact",at,d.actor,-8.,"armor")
	if fin:
		m.fins[m.lock]-=n
		if m.fins[m.lock]==0:
			d.view.quake(3.9)
			d.view.burst(at,GLOW,26,103.)
			d.view.ring(at,SAFE,46,.31)
			Voice.play(Voice.FORGE,"break",at,d.actor)
			if m.fins[1-m.lock]>0:
				m.lock=1-m.lock
				_sweep(m,d)
			else:
				m.trait_name="心炉回响"
				d.hud.float_text(at+Vector2.UP*23,"心炉开裂",GLOW)
				_aim(m,d,"blast")
	elif m.hp<=0:f._defeat(m)


func _sweep(m:Dictionary,d)->void:
	m.lane=m.p.x
	m.launch_y=m.p.y
	m.side=-m.side
	_begin(m,"cross",.62)
	d.view.ring(m.p,HEAT,26,.26)
	Voice.play(Voice.FORGE,"dash",m.p,d.actor,-2.)


func _chisel(d,at:Vector2,end:Vector2,dir:int)->bool:
	# Only supports in the hammer's travel can break. Never drill through
	# mineral veins, ruins or the next depth seal.
	if absf(at.x-end.x)>=HAMMER:return false
	# _trace returns one pixel before the first occupied sample.
	return d.break_support(d.tile_at(end+Vector2(dir,0)))


func _flash(f,m:Dictionary,d)->void:
	var stroke:bool=m.phase=="wind"
	var at:Vector2=m.target
	var missed:=false
	var chipped:=false
	if stroke:
		# The comb races left and right along the targeted depth. Solid
		# cover blocks the wave. A winch lift of one cell evades it.
		missed=absf(d.actor.y-at.y)>BAND or absf(d.actor.x-at.x)>HAMMER or not f._visible(at,d.actor)
		for way in [-1,1]:
			var end:Vector2=f._trace(at,Vector2.RIGHT*way,HAMMER)
			d.view.beam(at,end,HEAT,3.,.24)
			d.view.burst(end,GLOW,8,58.)
			if _chisel(d,at,end,way):chipped=true
	else:
		missed=at.distance_to(d.actor)>WIDE or not f._visible(at,d.actor)
		d.view.ring(at,HEAT,WIDE,.27)
		d.view.burst(at,HEAT,21,98.)
	d.view.quake(2.8 if stroke else 4.1)
	Voice.play(Voice.FORGE,"slash" if stroke else "attack",at,d.actor)
	if not missed:
		d.hurt(m.force if stroke else m.force+6,m.p,m.hunt_title)
		_begin(m,"recover",.44)
	elif m.phase=="blast":
		# The second pulse locks on the pilot's new position, so reeling
		# once and holding still never exposes the heart.
		_aim(m,d,"echo")
	else:
		_begin(m,"stagger" if stroke else "heart",1.56 if stroke else 1.32)
		d.view.ring(m.p,SAFE,30,.38)
		Voice.play(Voice.FORGE,"impact",m.p,d.actor,-5.)
	if chipped:m.hard_stop=true


func tick(f,dt:float,in_vault:bool)->void:
	if not wreck.is_empty():
		wreck.age+=dt
		if wreck.age>.91:wreck={}
	if not ringing():
		super.tick(f,dt,in_vault)
		return
	var m:=active
	var d=f.dive
	if in_vault or m.home.distance_to(d.actor)>193 or not f.mobs.has(m):
		leave(f)
		return
	f.combat=true
	m.elapsed+=dt
	m.hit=maxf(0.,m.hit-dt)
	m.guard_time=maxf(0.,m.guard_time-dt)
	m.timer=maxf(0.,m.timer-dt)
	var destination:Vector2=m.home+Vector2(_end(m,m.side),m.shelf)
	if m.phase=="cross":
		var progress:=smoothstep(.02,.98,1.-m.timer/m.duration)
		var approach:float=0. if m.left+m.right==0. else m.side*(1.-cos(m.elapsed*2.3))*5.
		destination.x=lerpf(m.lane,destination.x-approach,progress)
		destination.y=lerpf(m.get("launch_y",destination.y),destination.y+sin(m.elapsed*2.9)*4.1,progress)
	else:
		destination.y+=sin(m.elapsed*2.9)*4.1
		if m.left+m.right>0:destination.x-=m.side*(1.-cos(m.elapsed*2.3))*5.
	if f._free(destination) and f._visible(m.p,destination):m.p=destination
	_fit(f,m)
	if m.timer>0.:return
	if m.phase in ["wind","blast","echo"]:_flash(f,m,d)
	elif m.phase=="stagger":_sweep(m,d)
	else:_aim(m,d,"blast" if m.fins==[0,0] else "wind")


func defeat(f,m:Dictionary)->void:
	if m.get("hunt")!="forge":
		super.defeat(f,m)
		return
	if not is_same(active,m) or m.hp>0 or m.fins!=[0,0]:return
	active={}
	var d=f.dive
	result=0 if d.actor.y<m.home.y-19. else 1
	wreck={"p":m.p,"age":0.}
	d.view.burst(m.p,HEAT,44,134.)
	d.view.burst(m.p,SAFE,27,95.)
	d.view.ring(m.p,SAFE,74,.72)
	d.view.ring(m.p,GLOW,46,.32)
	d.view.quake(5.4)
	Game.inc("kills")
	d.issue_ammo("elite",d.actor)
	d.hud.float_text(m.p+Vector2.UP*22,"冷锻" if result==0 else "回火",result_color())
	Voice.play(Voice.FORGE,"death",m.p,d.actor)


func result_color()->Color:
	return SAFE if result==0 else HEAT


func paint(f,c:CanvasItem,cam:Vector2,t:float)->void:
	super.paint(f,c,cam,t)
	if ringing():BellArt.danger(f,c,active,cam,t)
	if not wreck.is_empty():BellArt.shatter(c,wreck.p-cam,wreck.age,result_color())
