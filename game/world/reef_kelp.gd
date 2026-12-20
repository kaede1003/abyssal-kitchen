extends "res://game/world/reef_base.gd"
## A single living corral. The salt snail rides the current in wet pens,
## and rolls from direct shell impacts on reefs stranded above the tide.
const Art=preload("res://game/world/reef_kelp_art.gd")
const TILE:=20.
const REEF:=Color("79ffd1")
const THORN:=Color("ff9262")
const PEARL:=Color("fce69a")
const TIDE:=78.
const KICK:=141.
const DRAG:=240.
const NET_RADIUS:=17.
enum { SURVEY, GRAZE, PENNED, CARRY }
var ripple:=0.


func active()->bool:
	return not task.is_empty() and not task.returning


func side()->int:
	return signi(task.arm)


func span()->float:
	return TILE*absi(task.arm)


func point(x:float)->Vector2:
	return anchor+Vector2.RIGHT*side()*x


func offset(p:Vector2)->float:
	return (p.x-anchor.x)*side()


func crop(i:int)->float:
	return TILE*roundf(absi(task.arm)*(.30 if not i else .68))


func snail()->Vector2:
	return point(task.pos)


func pool()->Vector2:
	return anchor+Vector2.UP*60.


func valid()->bool:
	if task.is_empty():return true
	if not task.get("returning") is bool or task.size()!=8+int(task.returning):return false
	if not task.get("phase") is int or task.phase not in range(CARRY+1):return false
	if not task.get("arm") is int or absi(task.arm) not in range(4,11):return false
	if not task.get("net") is int or task.net not in [-1,0,1]:return false
	if not task.get("curl") is bool or not task.get("species") is int or task.species!=site.variant:return false
	for k in ["pos","speed"]:
		if not (task.get(k) is float or task.get(k) is int) or not is_finite(task[k]):return false
	if task.pos<0. or task.pos>span() or absf(task.speed)>(KICK if site.variant else TIDE):return false
	if task.phase==SURVEY:
		if task.pos!=span() or task.speed!=0 or task.curl:return false
	elif task.net<0:return false
	if task.curl and (task.phase!=GRAZE or site.variant):return false
	if task.phase==GRAZE and not site.variant:
		if not task.speed or (not task.curl and absf(task.speed)!=TIDE):return false
	if task.phase>=PENNED and (task.speed!=0 or task.pos!=crop(task.net)):return false
	return not task.returning or (task.phase==CARRY and task.get("choice") is int and task.choice==task.net)


func visible(d,p:Vector2,rock:=false)->bool:
	var q:Vector2i=d.tile_at(p)
	var i:int=q.y*d.cave.width+q.x+d.cave.half_width
	if i<0 or i>=d.sight.visible.size() or not d.sight.visible[i]:return false
	return d.surveyed(q) and (rock or not d.cave.solid(q.x,q.y))


func near(d,p:Vector2,r:=26.)->bool:
	return p.distance_squared_to(d.actor)<=r*r and visible(d,p) and d.fauna._visible(d.actor,p)


# A straight grazing lane along the longest safe bank. The old walls
# remain in place until a drill actually reaches them.
func _fit(d)->int:
	var result:=0
	var best:=-INF
	for dir:int in [-1,1]:
		var rank:=0.
		for i in range(1,11):
			var cell:=Vector2i(site.x+i*dir,site.y)
			var kind:String=d.cave.tile(cell.x,cell.y)
			if d.cave.sites.pieces.has(cell) or kind=="gate" or (d.cave.solid(cell.x,cell.y) and d.cave.hardness(cell.x,cell.y)<0.):break
			rank+=1.
			if kind=="water":rank+=.22
			if kind in ["swamp","lava"]:rank-=2.5
			if i>=4 and rank>best:
				best=rank
				result=i*dir
	return result


func blocked(d)->Vector2:
	for i in range(absi(task.arm)+1):
		if d.cave.solid(site.x+i*side(),site.y):return point(i*TILE)
	return Vector2.INF


func _pulse(d,p:Vector2,col:Color)->void:
	ripple=.4
	d.view.burst(p,col,10,34.)
	d.view.ring(p,col,21.,.36)
	Sound.fx("bell" if col!=THORN else "servo")


func _begin(d)->void:
	var arm:=_fit(d)
	if not arm:return
	task={"arm":arm,"phase":SURVEY,"net":-1,"pos":absf(arm)*TILE,"speed":0.,"curl":false,"returning":false,"species":site.variant}
	_pulse(d,anchor,REEF)


func _finish(d)->void:
	d.view.ring(d.actor,REEF if task.net==0 else THORN,42,.46)
	d.view.burst(d.actor,PEARL,24,62.)
	complete(d,task.net)


func _touch(d,p:Vector2,pointer:Vector2)->bool:
	return near(d,p) and (not pointer.is_finite() or pointer.distance_to(p)<=15.)


func use(d,pointer:=Vector2.INF)->bool:
	if not active() or d.hp<=0 or d.recovering:return false
	if task.phase<=GRAZE:
		var closest:=-1
		var delta:=INF
		for i in 2:
			var p:=point(crop(i))
			if _touch(d,p,pointer) and p.distance_squared_to(d.actor)<delta:
				delta=p.distance_squared_to(d.actor)
				closest=i
		if closest<0:return false
		if task.net!=closest:
			task.net=closest
			_pulse(d,point(crop(closest)),REEF if not closest else THORN)
		return true
	if task.phase==PENNED and task.net==0 and _touch(d,snail(),pointer):
		task.phase=CARRY
		_pulse(d,snail(),REEF)
		return true
	if task.phase==CARRY and task.net==1 and _touch(d,anchor,pointer):
		_finish(d)
		return true
	return false


func _aimed(d,p:Vector2,aim:Vector2,reach:float)->bool:
	if not near(d,p,reach):return false
	var diff:Vector2=p-d.actor
	return diff.dot(aim)>0. and absf(diff.cross(aim))<9.


func on_drill(d,aim:Vector2,_dt:float)->void:
	if not active() or task.net<0:return
	if task.phase==SURVEY:
		if not blocked(d).is_finite() and _aimed(d,snail(),aim,34.):
			task.phase=GRAZE
			task.speed=0. if site.variant else -TIDE
			_pulse(d,snail(),PEARL)
	elif task.phase==PENNED and task.net==1:
		if _aimed(d,snail(),aim,31.):
			task.phase=CARRY
			_pulse(d,snail(),THORN)
	elif task.phase==GRAZE and aim.x*side()<-.45:
		# The outer lip can also be levered inward with an empty gun.
		_kick(d,aim,32.)


func _kick(d,aim:Vector2,reach:float)->void:
	if not active() or task.phase!=GRAZE or not site.variant:return
	if not _aimed(d,snail(),aim,reach):return
	task.speed=KICK*(1. if aim.x*side()>0. else -1.)
	d.view.quake(.75)
	_pulse(d,snail(),THORN)


func on_shot(d,aim:Vector2,travel:=0.)->void:
	_kick(d,aim,minf(110.,travel))


func on_blade(d,aim:Vector2,travel:float)->void:
	_kick(d,aim,minf(40.,travel))


func lamp(d)->void:
	if not active() or task.phase!=GRAZE or site.variant or task.curl:return
	if not near(d,snail(),66.):return
	task.curl=true
	_pulse(d,snail(),REEF)


func stopping_point()->float:
	return clampf(task.pos+task.speed*absf(task.speed)/(2.*DRAG),0.,span())


func _capture(d)->void:
	task.phase=PENNED
	task.pos=crop(task.net)
	task.speed=0.
	task.curl=false
	_pulse(d,snail(),PEARL)


func _move(d,dt:float)->void:
	if task.speed==0.:return
	var x:float=task.pos+task.speed*dt
	if x<0. or x>span():
		x=clampf(x,0.,span())
		task.speed=-task.speed
	var ray:Vector2i=d.tile_at(point(clampf(x+signf(task.speed)*5.,0.,span())))
	if d.cave.solid(ray.x,ray.y):
		task.speed=-task.speed
		task.curl=false
		return
	task.pos=x
	var penned:=absf(x-crop(task.net))<=NET_RADIUS
	if site.variant:
		if penned:_capture(d)
		else:task.speed=move_toward(task.speed,0.,37.*dt)
	elif task.curl:
		task.speed=move_toward(task.speed,0.,DRAG*dt)
		if task.speed!=0.:return
		if penned:_capture(d)
		else:
			task.curl=false
			task.speed=TIDE if task.pos<crop(task.net) else -TIDE
			d.view.burst(snail(),THORN,9,33.)


func tick(d,dt:float)->void:
	ripple=maxf(0.,ripple-dt)
	if d.recovering or d.hp<=0:return
	if task.is_empty():
		if near(d,anchor,30.):_begin(d)
		return
	if not active():return
	if task.phase==GRAZE:_move(d,dt)
	elif task.phase==CARRY and task.net==0 and d.climbing and near(d,pool(),17.):_finish(d)


func rail(d,drop:float)->float:
	if task.is_empty() or drop<=0.:return drop
	var x:=offset(d.actor)
	if x< -9. or x>span()+9.:return drop
	var gap:float=anchor.y+10.-d.actor.y-d.FOOT.y
	return maxf(0.,gap) if gap>=-.01 and gap<drop else drop


func tip(d,p:Vector2)->String:
	if not active() or not visible(d,p,true):return ""
	if p.distance_to(anchor)<18.:
		if task.phase==CARRY:return "回收软藻  ·  收绳至上方保育舱" if not task.net else "E 封存刺种"
		return site.title+"\n"+site.hint
	if task.phase==CARRY and not task.net and p.distance_to(pool())<16.:return "收绳送入保育舱"
	if absf(p.y-anchor.y)>19. or offset(p)<0. or offset(p)>span()+17.:return ""
	if task.phase==PENNED:return "E 托起活藻，再沿井收绳" if not task.net else "朝向棘壳，凿下刺种"
	if task.phase==GRAZE and p.distance_to(snail())<19.:
		return "直射或挥刀推动盐螺，碰壁会反弹" if site.variant else "L 闪光缩壳  ·  让金色落点停在网内"
	for i in 2:
		if absf(offset(p)-crop(i))<15.:
			return ("青藻  ·  培育软藻" if not i else "棘藻  ·  采集刺种")+"\n"+("围网已展开" if task.net==i else "E 把围网搬到这里")
	if task.phase==SURVEY:return "先在一处藻床架网" if task.net<0 else "凿通牧道，钻开钙壳"
	return "直射螺壳，撞入围网" if site.variant else "L 让盐螺滑停在围网内"


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if absf(anchor.x-cam.x-240.)<535. and absf(anchor.y-cam.y-135.)<210.:Art.paint(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if active():Art.foreground(self,d,c,cam,t)
