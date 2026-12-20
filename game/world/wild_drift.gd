extends "res://game/world/chapter_base.gd"
## The skeleton carries amber along the arched spine. Position on the
## pressure rail applies torque, gravity rolls amber and buoyancy reverses
## it. A borehole cored below the heart can be flooded, buried or reopened.
const Ink=preload("res://game/world/wild_drift_art.gd")
const TILE:=20.
const GOLD:=Color("ffcc77")
const DEW:=Color("8af4ff")
const BLOOM:=Color("93efb8")
const SNAP:=16.
const SPEED:=133.
var cutting:=false
var chime:=0.
var shimmer:=0.


func live()->bool:
	return not task.is_empty() and not task.get("returning",false)


func visible(d,p:Vector2,solid:=false)->bool:
	var cell:Vector2i=d.tile_at(p)
	var index:int=cell.y*d.cave.width+cell.x+d.cave.half_width
	if index<0 or index>=d.sight.visible.size() or not d.sight.visible[index]:return false
	return d.surveyed(cell) and (solid or not d.cave.solid(cell.x,cell.y))


func near(d,p:Vector2,r:=22.)->bool:
	return d.actor.distance_squared_to(p)<=r*r and visible(d,p) and d.fauna._visible(d.actor,p)


func valid()->bool:
	if task.is_empty():return true
	for k in ["west","east","head","seal","locks","focus","well"]:
		if not task.get(k) is int:return false
	if task.west not in range(2,10) or task.east not in range(2,10) or task.head not in [-1,1]:return false
	if task.well not in range(2,5) or task.seal not in range(4) or task.locks not in range(4) or task.focus not in [0,1]:return false
	if not task.get("returning") is bool or not task.get("heart") is bool:return false
	if task.size()!=16+int(task.returning):return false
	for k in ["grade","omega","cut","x","v","x2","v2"]:
		if not (task.get(k) is int or task.get(k) is float) or not is_finite(task[k]):return false
	if absf(task.grade)>1. or absf(task.omega)>8. or task.cut<0 or task.cut>=1.:return false
	if task.seal&2 and task.cut>0.:return false
	for i in 2:
		if pos(i)<bound(-1) or pos(i)>bound(1) or absf(speed(i))>SPEED:return false
	if task.seal!=3 and (task.locks!=0 or task.focus or task.x or task.v or task.x2 or task.v2):return false
	if site.variant!=2 and (task.locks==2 or task.focus or task.x2 or task.v2):return false
	if task.locks!=3 and (task.heart or (site.variant==2 and task.locks&(1<<task.focus))):return false
	if task.locks==3 and (task.v!=0 or task.v2!=0):return false
	if site.variant==2:
		for k in 2:
			if task.locks&(1<<k) and not is_equal_approx(pos(k),target(k)):return false
			if k!=task.focus and speed(k)!=0:return false
	elif task.locks==3 and not is_equal_approx(task.x,target(1)):return false
	if task.returning:return task.heart and task.get("choice") is int and task.choice in [0,1]
	return not task.has("choice")


static func _reach(c,origin:Vector2i,dir:Vector2i,limit:int)->int:
	for i in range(1,limit+1):
		var p:=origin+dir*i
		if c.sites.pieces.has(p) or c.tile(p.x,p.y)=="gate" or (c.solid(p.x,p.y) and c.hardness(p.x,p.y)<=0):return i-1
	return limit


func _begin(d)->void:
	var origin:=Vector2i(site.x,site.y)
	var west:=_reach(d.cave,origin,Vector2i.LEFT,9)
	var east:=_reach(d.cave,origin,Vector2i.RIGHT,9)
	var well:=_reach(d.cave,origin,Vector2i.DOWN,3+int(site.variant==2))
	if mini(well,mini(east,west))<2:return
	var head:int=1 if (d.cave.seed_id%2==0)==(site.variant!=1) else -1
	task={"west":west,"east":east,"well":well,"head":head,"seal":0,"cut":0.,"locks":0,
		"focus":0,"grade":0.,"omega":0.,"heart":false,"x":0.,"v":0.,"x2":0.,"v2":0.,"returning":false}
	d.view.ring(anchor,DEW,31,.54)


func end(side:int)->Vector2:
	return anchor+Vector2.RIGHT*side*TILE*(task.east if side>0 else task.west)


func bound(side:int)->float:
	return (end(side).x-anchor.x)*.87


func core()->Vector2:
	return anchor+Vector2.DOWN*TILE*task.well


func lifted()->bool:
	return site.variant==1 or (site.variant==2 and task.focus==1)


func target_id()->int:
	return task.focus if site.variant==2 else int(task.locks>0)


func target(i:int)->float:
	# In a paired spiral the heavy pearl must run to the outer socket
	# and the buoyant one to the inner socket on the same fluke. Swapping
	# focus therefore calls for a real change of weight across the spine.
	if site.variant==2 and i==1:return bound(-task.head)*.28
	var dir:int=task.head*(1 if i==1 else -1)
	return dir*minf(absf(bound(dir))*.64,67. if site.variant==1 or site.variant==2 and i==1 else 94.)


func pos(i:int)->float:
	return task.x2 if i else task.x


func speed(i:int)->float:
	return task.v2 if i else task.v


func spine(x:float)->Vector2:
	return anchor+Vector2(x,x*task.grade*.039)


func bead(i:int)->Vector2:
	return spine(pos(i))


func with_load(d)->bool:
	var dx:float=d.actor.x-anchor.x
	return dx>=-task.west*TILE-10 and dx<=task.east*TILE+10 and absf(d.actor.y-anchor.y)<24 and near(d,anchor,240.)


func rail(d,drop:float)->float:
	if not live() or drop<=0:return drop
	var x:float=d.actor.x-anchor.x
	if x< -task.west*TILE-8 or x>task.east*TILE+8:return drop
	var gap:float=anchor.y+TILE*.5-d.FOOT.y-d.actor.y
	return maxf(0.,gap) if gap>=-.012 and gap<drop else drop


func clear(d,side:int)->bool:
	for i in range(1,1+(task.east if side>0 else task.west)):
		if d.cave.solid(site.x+i*side,site.y):return false
	return not d.cave.solid(site.x,site.y)


func _flash(d,p:Vector2,color:Color)->void:
	d.view.ring(p,color,22,.37)
	d.view.burst(p,color,13,42.)
	Sound.fx("bell")
	chime=.54


func _touch(d,p:Vector2,pointer:Vector2)->bool:
	return (not pointer.is_finite() or p.distance_to(pointer)<16) and near(d,p)


func use(d,pointer:=Vector2.INF)->bool:
	if not live() or d.hp<=0 or d.recovering:return false
	var tail:=end(-task.head)
	if not (task.seal&1) and _touch(d,tail,pointer) and clear(d,-task.head):
		task.seal|=1
		_flash(d,tail,DEW)
		return true
	if task.locks!=3:return false
	if not task.heart:
		if not _touch(d,core(),pointer) or not d.rope.clear(anchor,core(),Vector2.ONE):return false
		task.heart=true
		_flash(d,core(),BLOOM)
		return true
	for pick in 2:
		var dock:=tail if pick==0 else end(task.head)
		if _touch(d,dock,pointer):
			_flash(d,dock,BLOOM if pick==0 else GOLD)
			complete(d,pick)
			return true
	return false


func on_drill(d,aim:Vector2,dt:float)->void:
	if not live() or task.seal&2 or aim.x*task.head<.72:return
	var jaw:=end(task.head)
	if not near(d,jaw,23.) or (d.actor.x-jaw.x)*task.head>7 or not clear(d,task.head):return
	cutting=true
	task.cut+=dt*2.24
	if task.cut>=1.:
		task.cut=0.
		task.seal|=2
		_flash(d,jaw,GOLD)
		d.view.quake(1.8)


func ready(d)->bool:
	if task.seal!=3 or task.locks==3 or not with_load(d):return false
	var mark:=target(target_id())
	var p:=bead(task.focus)
	return absf(p.x-anchor.x-mark)<=SNAP and visible(d,p) and visible(d,spine(mark)) and d.fauna._visible(d.actor,p)


func lamp(d)->void:
	if not live() or task.seal!=3 or task.locks==3 or not with_load(d):return
	var j:=target_id()
	if not ready(d):
		if site.variant==2 and task.locks==0:
			task.v=0.
			task.v2=0.
			task.focus=1-task.focus
			_flash(d,bead(task.focus),DEW)
		else:
			task.v*=-.3
			Sound.fx("click")
		return
	task.locks|=1<<j
	if task.focus:task.x2=target(j)
	else:task.x=target(j)
	task.v=0.
	task.v2=0.
	if site.variant==2 and task.locks!=3:task.focus=1-j
	_flash(d,spine(target(j)),BLOOM)
	if task.locks==3:
		shimmer=.83
		d.view.quake(2.)
		Sound.fx("seal")


func _balance(d,dt:float)->void:
	# A damped pivot rather than a timed animation. Walking back over the
	# fulcrum changes acceleration before the moving pearl reverses.
	var pressure:=0.
	if with_load(d):
		pressure=clampf((d.actor.x-anchor.x)/58.,-1.,1.)
		if d.wet():pressure*=.79
	task.omega=clampf(task.omega+(pressure-task.grade)*88.*dt-task.omega*13.*dt,-8.,8.)
	task.grade=clampf(task.grade+task.omega*dt,-1.,1.)
	if task.locks==3:return
	var i:int=task.focus
	var x:=pos(i)
	var v:=speed(i)
	var force:float=task.grade*(-485. if lifted() else 560.)
	var drag:=1.55 if d.wet() else 1.09
	v=clampf((v+force*dt)/(1.+drag*dt),-SPEED,SPEED)
	var next:=x+v*dt
	if next<bound(-1) or next>bound(1):
		next=clampf(next,bound(-1),bound(1))
		v*=-.46
	if d.cave.solid(d.tile_at(spine(next)).x,site.y):
		next=x
		v*=-.41
	if i:
		task.x2=next
		task.v2=v
	else:
		task.x=next
		task.v=v


func tick(d,dt:float)->void:
	if task.is_empty():
		if d.hp>0 and not d.recovering and near(d,anchor,35.):_begin(d)
		return
	chime=maxf(0.,chime-dt)
	shimmer=maxf(0.,shimmer-dt)
	if not live():return
	if not cutting:task.cut=maxf(0.,task.cut-2.*dt)
	cutting=false
	if task.seal==3:_balance(d,dt)


func prompt()->String:
	if task.is_empty():return site.title
	if task.seal!=3:return "向外钻开鲸颚  ·  E 松开尾锚"
	if task.locks!=3:
		if site.variant==2:return "重珠顺坡，浮珠逆坡  ·  L 换珠或入环锁定"
		return ("浮珠逆坡上升" if lifted() else "走向一侧压低鲸骨")+"  ·  亮环内按 L"
	if not task.heart:return "从中间下潜，按 E 取鲸心"
	return "E 交还鲸心  ·  尾鳍留种，鲸颚采鲜"


func tip(d,p:Vector2)->String:
	if task.get("returning",false):return ""
	if p.distance_to(anchor)<17 and visible(d,anchor):return site.title if task.is_empty() else site.title+"  ·  "+prompt()
	if task.is_empty():return ""
	for side:int in [-1,1]:
		var q:=end(side)
		if p.distance_to(q)<18 and visible(d,q,true):
			if not visible(d,q):return "凿出鲸骨"
			if task.heart:return "E 采鲜" if side==task.head else "E 留种"
			if side==task.head and not (task.seal&2):return "向鲸颚外侧钻开骨钉"
			if side!=task.head and not (task.seal&1):return "E 松开尾锚"
			return prompt()
	if task.locks==3 and p.distance_to(core())<16 and visible(d,core(),true):return prompt()
	if task.seal==3 and task.locks!=3:
		for point:Vector2 in [bead(task.focus),spine(target(target_id()))]:
			if p.distance_to(point)<14 and visible(d,point):return prompt()
	return ""


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if absf(anchor.x-cam.x-240)<490 and absf(anchor.y-cam.y-135)<300:Ink.paint(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if live() and absf(anchor.y-cam.y-135)<300:Ink.foreground(self,d,c,cam,t)
