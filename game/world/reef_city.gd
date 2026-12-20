extends "res://game/world/reef_base.gd"
## Two public gates feed two independent secret streets. A single workshop
## can power either street using a recovered counterweight. When both are
## operating the capstan already balances and either key will start it.
const Art=preload("res://game/world/reef_city_art.gd")
const TILE:=20.
const TEAL:=Color("74f9d7")
const GOLD:=Color("ffce7e")
const DUSK:=Color("c9a4ff")
const MURAL:=["日轮","弯月","潮星"]
var flash:=0.
var flared:=Vector2.ZERO
var tapping:=false


func live()->bool:
	return not task.is_empty() and not task.returning


func dual()->bool:
	return site.kelp>=0 and site.kiln>=0


func charged()->bool:
	return task.gate>=0 and task.weight==2


func workshop(i:int)->int:
	return site.kelp if i==0 else site.kiln


func keyhole(i:int)->Vector2:
	return anchor+Vector2.RIGHT*(2*i-1)*task.entrance[i]*TILE


func axis(i:int)->Vector2:
	return anchor+Vector2.DOWN*task.layer[i]*TILE


func mural(i:int)->Vector2:
	return axis(i)+Vector2.RIGHT*(2*i-1)*task.span[i]*TILE


func shrine(i:int,j:int)->Vector2:
	return axis(i)+Vector2.RIGHT*(2*i-1)*roundi(task.span[i]*(j+1)*.25)*TILE


func true_vault(i:int)->Vector2:
	return shrine(i,task.signs[i])


func known(i:int)->bool:
	return (task.chart&(1<<i))!=0


func breached(i:int)->bool:
	return (task.freed&(1<<i))!=0


func visible(d,p:Vector2,solid:=false)->bool:
	var cell:Vector2i=d.tile_at(p)
	var index:int=cell.y*d.cave.width+cell.x+d.cave.half_width
	if index<0 or index>=d.sight.visible.size() or not d.sight.visible[index]:return false
	return d.surveyed(cell) and (solid or not d.cave.solid(cell.x,cell.y))


func near(d,p:Vector2,r:=22.)->bool:
	return d.actor.distance_squared_to(p)<=r*r and visible(d,p) and d.fauna._visible(d.actor,p)


func _touch(d,p:Vector2,pointer:Vector2,r:=22.)->bool:
	return (not pointer.is_finite() or pointer.distance_to(p)<=15.) and near(d,p,r)


func valid()->bool:
	if task.is_empty():return false
	if not task.get("returning") is bool or task.size()!=11+int(task.returning):return false
	for k in ["layer","span","entrance","signs"]:
		if not task.get(k) is Array or task[k].size()!=2:return false
		for value in task[k]:
			if not value is int:return false
	for i in 2:
		if absi(task.layer[i]) not in range(2,7) or task.span[i] not in range(7,19):return false
		if task.signs[i] not in range(3) or task.entrance[i] not in range(2,10):return false
	for k in ["gate","weight","chart","freed","cargo"]:
		if not task.get(k) is int:return false
	if task.gate not in [-1,0,1] or (task.gate>=0 and workshop(task.gate)<0):return false
	if task.weight not in range(3) or (dual() and task.weight!=2):return false
	if task.chart not in range(4) or (task.chart and not charged()):return false
	if task.freed not in range(4) or task.freed&task.chart!=task.freed:return false
	if task.cargo not in [-1,0,1] or (task.cargo>=0 and not breached(task.cargo)):return false
	if not (task.get("press") is float or task.get("press") is int):return false
	if not is_finite(task.press) or task.press<0. or task.press>=1.:return false
	if task.returning:return task.cargo>=0 and task.get("choice") is int and task.choice==task.cargo
	return not task.has("choice")


# Place the archive in a real traversable stratum on each side of the
# winch. The two wings may be at different heights. No room is excavated
# here. Player cuts, ruined walls and all fluids keep their physics.
static func _reach(c,base:Vector2i,side:int,max_span:int)->int:
	for k in range(1,max_span+1):
		var p:=base+Vector2i(side*k,0)
		if absi(p.x)>=c.half_width-1 or c.sites.pieces.has(p) or c.tile(p.x,p.y)=="gate":return k-1
		if c.solid(p.x,p.y) and c.hardness(p.x,p.y)<=0:return k-1
	return max_span


static func plan(c,p:Vector2i,variant:int)->Dictionary:
	var entrance:=[]
	var layer:=[]
	var span:=[]
	var signs:=[]
	var roll:=RandomNumberGenerator.new()
	roll.seed=hash(Vector2i(c.seed_id,8572))
	for side:int in [-1,1]:
		var n:=_reach(c,p,side,roll.randi_range(6,9))
		if n<2:return {}
		entrance.append(n)
		var best:=-INF
		var widest:=0
		var height:=0
		for dy:int in [-5,-4,-3,-6,-2,3,2,4]:
			var row:=p+Vector2i(0,dy)
			var distance:=_reach(c,row,side,18)
			if distance<7:continue
			var score:=distance+roll.randf()+6.*int((dy>0)==bool(variant))
			for k in range(1,distance+1):
				var material:String=c.tile(p.x+side*k,row.y)
				if material in ["swamp","sand"]:score-=1.1
				elif material=="lava":score-=3.
				elif material in ["air","water"]:score+=.18
			if score>best:
				best=score
				height=dy
				widest=distance
		if widest<7:return {}
		layer.append(height)
		span.append(widest)
		signs.append(roll.randi_range(0,2))
	return {"entrance":entrance,"span":span,"layer":layer,"signs":signs,"gate":-1,
		"weight":0,"chart":0,"freed":0,"cargo":-1,"press":0.,"returning":false}


func _pulse(d,p:Vector2,hue:Color,sound:="bell")->void:
	flash=.43
	flared=p
	d.view.ring(p,hue,29,.43)
	d.view.burst(p,hue,11,35.)
	Sound.fx(sound)


func unlock(d,i:int)->void:
	if task.gate!=-1 or workshop(i)<0:return
	task.gate=i
	task.press=0.
	_pulse(d,keyhole(i),TEAL if i==0 else GOLD,"seal")


func _break(d,i:int)->void:
	task.freed|=1<<i
	task.press=0.
	d.view.quake(1.6)
	_pulse(d,true_vault(i),DUSK,"break")


func _spare()->int:
	return 0 if site.kelp<0 else 1


func use(d,pointer:=Vector2.INF)->bool:
	if not live() or d.hp<=0 or d.recovering:return false
	if not charged():
		if task.gate<0 and site.kelp==0 and _touch(d,keyhole(0),pointer):
			unlock(d,0)
			return true
		if not dual():
			if task.weight==0 and _touch(d,keyhole(_spare()),pointer):
				task.weight=1
				_pulse(d,keyhole(_spare()),DUSK,"servo")
				return true
			if task.weight==1 and _touch(d,anchor,pointer):
				task.weight=2
				_pulse(d,anchor,TEAL,"seal")
				return true
		return false
	if task.cargo>=0 and _touch(d,anchor,pointer,17.) and absf(d.actor.x-anchor.x)<=9.:
		_pulse(d,anchor,TEAL if task.cargo==0 else GOLD)
		complete(d,task.cargo)
		return true
	for i in 2:
		if _touch(d,mural(i),pointer):
			task.chart|=1<<i
			_pulse(d,mural(i),TEAL if i==0 else GOLD)
			return true
		if not known(i):continue
		for j in 3:
			var p:=shrine(i,j)
			if not _touch(d,p,pointer,20.):continue
			if j!=task.signs[i]:
				_pulse(d,p,Color("ff8f77"),"deny")
				return true
			if not breached(i):return false
			task.cargo=i
			_pulse(d,p,TEAL if i==0 else GOLD,"seal")
			return true
	return false


func on_shot(d,direction:Vector2,travel:=0.)->void:
	if not live() or task.gate!=-1 or site.kiln!=1 or travel<=0 or not is_finite(travel):return
	var p:=keyhole(1)
	var ray:Vector2=p-d.actor
	if not near(d,p,minf(travel+6.,110.)) or not direction.is_finite() or direction.is_zero_approx():return
	var dir:=direction.normalized()
	if ray.dot(dir)<=0 or ray.dot(dir)>travel+.001 or absf(ray.cross(dir))>6.:return
	d.view.beam(d.actor,p,GOLD,1.8,.22)
	unlock(d,1)


func lamp(d)->void:
	if live() and task.gate<0 and site.kiln==0 and near(d,keyhole(1),23.):unlock(d,1)


func on_drill(d,aim:Vector2,dt:float)->void:
	if not live():return
	if task.gate==-1:
		var left:bool=site.kelp==1 and aim.x<-.78 and near(d,keyhole(0),23.)
		var right:bool=site.kiln==1 and aim.y<-.78 and near(d,keyhole(1),23.)
		if not left and not right:return
		tapping=true
		task.press+=dt*(2.45 if left else 1.25)
		if task.press>=1.:unlock(d,0 if left else 1)
	elif site.variant==1 and aim.y>.8:
		for i in 2:
			if not known(i) or breached(i) or not near(d,true_vault(i),18.):continue
			tapping=true
			task.press+=dt*2.6
			if task.press>=1.:_break(d,i)
			return


func rail(d,drop:float)->float:
	if not live() or drop<=0:return drop
	var x:float=d.actor.x-anchor.x
	var side:=int(x>0)
	if absf(x)<=TILE*task.entrance[side]+9:
		var gap:float=anchor.y+TILE*.5-d.FOOT.y-d.actor.y
		if gap>=-.012 and gap<drop:drop=maxf(0.,gap)
	if charged():
		for i in 2:
			if (i!=side and absf(x)>8) or absf(x)>task.span[i]*TILE+9:continue
			var gap:float=axis(i).y+TILE*.5-d.FOOT.y-d.actor.y
			if gap>=-.012 and gap<drop:drop=maxf(0.,gap)
	return drop


func tick(d,dt:float)->void:
	flash=maxf(0.,flash-dt)
	if task.is_empty():
		if d.hp>0 and not d.recovering and near(d,anchor,32.):
			task=plan(d.cave,Vector2i(site.x,site.y),site.variant)
			if task.is_empty():return
			if dual():task.weight=2
			_pulse(d,anchor,TEAL)
		return
	if not live():return
	if not tapping:task.press=maxf(0.,task.press-1.6*dt)
	tapping=false
	if site.variant==0 and d.suspended:
		for i in 2:
			if known(i) and not breached(i) and near(d,true_vault(i),19.):
				_break(d,i)
				break


func gate_hint(i:int)->String:
	if workshop(i)<0:return "E 取配重，带回井心安装"
	if i==0:return "软藻  ·  E 接上活根" if site.kelp==0 else "刺种  ·  向西钻开荆锁"
	return "釉镜  ·  L 折光开门" if site.kiln==0 else "鸣腔  ·  直射铜钟，或贴近向上钻"


func tip(d,p:Vector2)->String:
	if not live():return ""
	if p.distance_to(anchor)<15 and visible(d,anchor):
		if task.cargo>=0:return "E 交付  ·  "+("潮灵护身" if task.cargo==0 else "王印调弩")
		if task.weight==1:return "E 安装配重"
		return site.title+"\n"+site.hint
	for i in 2:
		if not charged() and p.distance_to(keyhole(i))<14 and visible(d,keyhole(i),true):return gate_hint(i)
		if not charged():continue
		var goal:="西棺  ·  救潮灵" if i==0 else "东龛  ·  取王印"
		if p.distance_to(mural(i))<16 and visible(d,mural(i),true):return goal+"\nE 在碑尾拓印"
		for j in 3:
			var q:=shrine(i,j)
			if p.distance_to(q)>14 or not visible(d,q,true):continue
			if not known(i):return "先到廊尽头拓印  ·  "+goal
			if j!=task.signs[i]:return "暗纹  ·  另寻"+MURAL[task.signs[i]]
			if breached(i):return "E "+goal+"，带回井心"
			return MURAL[j]+("  ·  喷气顶开悬门" if site.variant==0 else "  ·  向下钻开沉门")
	return ""


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if live() and absf(anchor.x-cam.x-240)<650 and absf(anchor.y-cam.y-135)<340:
		Art.paint(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if live() and absf(anchor.y-cam.y-135)<340:Art.foreground(self,d,c,cam,t)
