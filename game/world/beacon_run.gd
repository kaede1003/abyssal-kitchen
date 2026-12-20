extends "res://game/world/chapter_base.gd"
## A return path etched into the actual cavern. Every bend and every
## intervening cell has to pass light, including after a later collapse.
const Art=preload("res://game/world/beacon_run_art.gd")
const TILE:=20.
var ripple:=0.
var flash:=Vector2.ZERO
var grinding:=false
var lit:=false


func visible(d,p:Vector2,solid:=false)->bool:
	var cell:Vector2i=d.tile_at(p)
	var index:int=cell.y*d.cave.width+cell.x+d.cave.half_width
	if index<0 or index>=d.sight.visible.size() or not d.sight.visible[index]:return false
	return d.surveyed(cell) and (solid or not d.cave.solid(cell.x,cell.y))


func near(d,p:Vector2,r:=22.)->bool:
	return d.actor.distance_squared_to(p)<=r*r and visible(d,p) and d.fauna._visible(d.actor,p)


func _touch(d,p:Vector2,pointer:Vector2)->bool:
	return (not pointer.is_finite() or p.distance_to(pointer)<=15.) and near(d,p)


func _pulse(d,p:Vector2,tint:=Art.JADE)->void:
	ripple=.45
	flash=p
	d.view.ring(p,tint,22,.35)
	d.view.burst(p,tint,8,31.)
	Sound.fx("bell" if tint==Art.JADE else "servo")


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if absf(anchor.x-cam.x-240)<490 and absf(anchor.y-cam.y-135)<340:
		Art.paint(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if not task.is_empty() and absf(anchor.y-cam.y-135)<340:
		Art.foreground(self,d,c,cam,t)


func running()->bool:
	return not task.is_empty() and not task.returning


func valid()->bool:
	if task.is_empty():return true
	if not task.get("returning") is bool:return false
	if not task.get("arm") is int or absi(task.arm) not in range(2,9):return false
	if not task.get("rise") is int or task.rise not in range(3,6):return false
	if not task.get("bend") is bool or not task.get("lock") is bool:return false
	if task.lock and not task.bend:return false
	if not task.get("charge") is float and not task.get("charge") is int:return false
	if not is_finite(task.charge) or task.charge<0 or task.charge>=1.:return false
	if task.charge>0 and (task.lock or not task.bend):return false
	if task.returning:return task.size()==7 and task.lock and task.get("choice") is int and task.choice in [0,1]
	return task.size()==6


# The winch stays put. Turn the tower towards the wider seam, never cut
# into an occupied ruin. A dry landing is preferred to a flooded shelf.
func _fit(d)->Dictionary:
	var best:={}
	var score:=-INF
	for side:int in [-1,1]:
		for h in [4,3,5]:
			var wet:=0
			for x in range(1,9):
				var safe:=true
				var column:=true
				for y in range(h+1):
					var q:=Vector2i(site.x+x*side,site.y-y)
					var tile:String=d.cave.tile(q.x,q.y)
					if tile=="gate" or d.cave.sites.pieces.has(q) or (d.cave.solid(q.x,q.y) and d.cave.hardness(q.x,q.y)<=0.):
						if y==0 or y==h:safe=false
						column=false
					if y in [0,h] and tile in ["swamp","lava"]:wet+=1
				if not safe:break
				if x<2 or not column:continue
				var rank:=x-absf(h-4)*.65-wet*.58
				if rank>score:
					best={"arm":x*side,"rise":h,"bend":false,"lock":false,"charge":0.,"returning":false}
					score=rank
	return best


func shaft(upper:bool)->Vector2:
	return anchor-Vector2(0,TILE*task.rise if upper else 0.)


func pivot(upper:bool)->Vector2:
	return shaft(upper)+Vector2(TILE*task.arm,0)


func chart()->bool:
	return site.map==0


func path()->Array[Vector2]:
	var upper:=chart()
	return [shaft(upper),pivot(upper),pivot(not upper),shaft(not upper)]


# Clip even at the first cell: e.g., sand can settle over a previously
# aligned prism. A new pass immediately carries light once it's cleared.
func obstruction(d,a:Vector2,b:Vector2)->Vector2:
	var cell:Vector2i=d.tile_at(a)
	var end:Vector2i=d.tile_at(b)
	var step:Vector2i=(end-cell).sign()
	for i in range(1+absi(end.x-cell.x)+absi(end.y-cell.y)):
		if d.cave.solid(cell.x,cell.y):return d.center_of(cell)
		cell+=step
	return Vector2.INF


func first_block(d)->Vector2:
	var points:=path()
	for i in (3 if task.lock else (2 if task.bend else 1)):
		var p:=obstruction(d,points[i],points[i+1])
		if p.is_finite():return p
	return Vector2.INF


func ready(d)->bool:
	return task.lock and not first_block(d).is_finite()


func rail(d,drop:float)->float:
	if not running() or drop<=0:return drop
	var along:float=(d.actor.x-anchor.x)*signi(task.arm)
	if along< -9 or along>absi(task.arm)*TILE+9:return drop
	for upper:bool in [true,false]:
		var gap:float=shaft(upper).y+TILE*.5-d.FOOT.y-d.actor.y
		if gap>=-.012 and gap<drop:return maxf(0.,gap)
	return drop


func prompt(d)->String:
	if task.is_empty():return site.title+"  ·  E 接通"
	var side:="东" if task.arm>0 else "西"
	if not task.bend:
		return "收绳上行，转动"+side+"侧高镜" if chart() else "沿下层往"+side+"，装回棱镜"
	if not task.lock:
		return "沿光下钻，到底朝井口钻开配重" if chart() else "沿光上行，从高镜往下射穿暗锁"
	if first_block(d).is_finite():return "凿开挡光的岩层，让光回到井口"
	return "井口按 E 接应  ·  上层幼鲸，下层重舱"


func use(d,pointer:=Vector2.INF)->bool:
	if d.hp<=0 or d.recovering:return false
	if task.is_empty():
		if not _touch(d,anchor,pointer):return false
		task=_fit(d)
		if task.is_empty():
			d.hint("两侧镜廊封闭",1.4)
			return true
		_pulse(d,anchor,Art.GOLD)
		d.hint(prompt(d),2.4)
		return true
	if not running():return false
	if not task.lock and _touch(d,pivot(chart()),pointer):
		if obstruction(d,shaft(chart()),pivot(chart())).is_finite():
			d.hint("先凿通引光槽",1.5)
			return true
		task.bend=not task.bend
		task.charge=0.
		_pulse(d,pivot(chart()),Art.JADE if task.bend else Art.CORAL)
		d.hint(prompt(d),2.2)
		return true
	for upper:bool in [false,true]:
		if not _touch(d,shaft(upper),pointer):continue
		if ready(d):
			_pulse(d,shaft(upper))
			complete(d,int(upper))
		else:d.hint(prompt(d),2.)
		return true
	return false


func _release(d)->void:
	task.lock=true
	task.charge=0.
	_pulse(d,pivot(not chart()))
	d.view.quake(1.7)
	lit=ready(d)
	d.hint(prompt(d),2.4)


func _coupled(d)->bool:
	return running() and task.bend and not task.lock and near(d,pivot(not chart()),24.) and not first_block(d).is_finite()


func on_shot(d,direction:Vector2,travel:=0.)->void:
	if chart() or not _coupled(d) or direction.y<.8:return
	var ray:Vector2=pivot(false)-d.actor
	if absf(ray.cross(direction))>6. or ray.dot(direction)>travel+.001:return
	if not near(d,pivot(false),travel+6.):return
	d.view.beam(d.actor,pivot(false),Art.JADE,1.5,.21)
	_release(d)


func on_drill(d,aim:Vector2,dt:float)->void:
	if not _coupled(d):return
	if chart():
		if aim.x*signi(task.arm)>-.72:return
	# A physical latch remains reachable when the pulse pack is empty.
	elif aim.y<.8:return
	grinding=true
	task.charge+=dt*(1.75 if chart() else .86)
	if task.charge>=1.:_release(d)


func tick(d,dt:float)->void:
	ripple=maxf(0.,ripple-dt)
	if running() and not grinding:task.charge=maxf(0.,task.charge-1.8*dt)
	grinding=false
	# A final rock can break after the weight. Replace the old excavation
	# cue as soon as the light reaches the transponders.
	if running() and task.lock and d.actor.distance_to(anchor)<225.:
		var connected:bool=ready(d)
		if connected!=lit:
			lit=connected
			d.hint(prompt(d),2.4)


func tip(d,p:Vector2)->String:
	if task.get("returning",false):return ""
	if task.is_empty():
		if p.distance_to(anchor)>15 or not visible(d,anchor):return ""
		return prompt(d)+("\n星图显示上层镜道" if chart() else "\n拆下的棱镜能修复下层镜道")
	for upper:bool in [false,true]:
		if p.distance_to(shaft(upper))<14 and visible(d,shaft(upper)):
			if ready(d):return "E 接应幼鲸" if upper else "E 牵引重舱"
			return prompt(d)
		var mirror:=pivot(upper)
		if p.distance_to(mirror)>16 or not visible(d,mirror,true):continue
		if not visible(d,mirror):return "凿开镜座"
		if task.lock:return prompt(d)
		if upper==chart():return "E 翻转折光镜" if chart() else ("E 取下棱镜" if task.bend else "E 装回棱镜")
		return "朝井口钻开配重" if chart() else "向下直射暗锁，或用钻头拆开"
	return ""
