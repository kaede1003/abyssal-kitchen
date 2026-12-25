extends "res://game/world/chapter_base.gd"
## A mother colony, a dormant upper canopy and one portable graft.
## Actual terrain determines which bank can support the two living decks.
const Art=preload("res://game/world/wild_root_art.gd")
const TILE:=20.
const TEAL:=Color("75f4d2")
const GOLD:=Color("ffcf68")
const RED:=Color("ff846f")
enum { SCION, CARRY, NURSE, RIPE }
# The living ledges are collision geometry. Restore the *actual* tip,
# never project a fully grown bridge into a freshly drilled gallery.
var branch:float:
	get:return task.get("lower",0.)
	set(x):task.lower=x
var crown:float:
	get:return task.get("upper",0.)
	set(x):task.upper=x
var flash:=0.


static func _ensure_floor(cave,x:int,y:int,kind:String="rock")->void:
	if cave==null or absi(x)>cave.half_width or y<1 or y>=cave.depth:return
	if cave.solid(x,y):return
	var idx:int=y*cave.width+cave.half_width+x
	if cave._holes.has(str(idx)):return
	var cur:String=cave._grid[idx]
	if cur=="bedrock" or cur=="gate":return
	if cave.sites!=null and cave.sites.pieces.has(Vector2i(x,y)):return
	cave._grid[idx]=kind
	if cave.volume!=null:cave.volume.place(idx)
	if cave.physics!=null:
		cave.physics.liquid.erase(idx)
		cave.physics.falling.erase(idx)
		cave.physics._awake.erase(idx)
		cave.physics.placed.erase(idx)
		cave.physics.mount[idx]=true
	cave._changed(idx)


func setup(d)->void:
	super.setup(d)
	if d==null or d.cave==null or site.is_empty():return
	var cell:=Vector2i(int(site.x),int(site.y))
	for dx in [-1,0,1]:
		_ensure_floor(d.cave,cell.x+dx,cell.y+1)


func valid()->bool:
	if task.is_empty():return true
	if not task.get("returning") is bool or task.size()!=8+int(task.returning):return false
	if not task.get("arm") is int or absi(task.arm) not in range(2,7):return false
	if not task.get("rise") is int or task.rise not in range(3,6):return false
	if not task.get("phase") is int or task.phase not in range(RIPE+1):return false
	if not task.get("flags") is int or task.flags not in range(4):return false
	for k in ["lower","upper","bee"]:
		if not (task.get(k) is int or task.get(k) is float) or not is_finite(task[k]):return false
		if task[k]<0 or task[k]>span():return false
	if task.phase<NURSE and crown!=0:return false
	if task.phase<NURSE and task.flags:return false
	if task.phase==RIPE and task.flags!=3:return false
	if site.variant==1:
		if task.flags==2:return false
		if not task.flags and task.bee!=0:return false
		if task.flags==3 and task.bee<span()-5.:return false
	elif task.bee!=0:return false
	if task.returning:return task.phase==RIPE and task.get("choice") is int and task.choice in [0,1]
	return not task.has("choice")


func live()->bool:
	return not task.is_empty() and not task.returning


func side()->int:
	return signi(task.arm)


func span()->float:
	return absi(task.arm)*TILE


func top()->Vector2:
	return anchor+Vector2.UP*task.rise*TILE


func point(x:float,upper:=true)->Vector2:
	return (top() if upper else anchor)+Vector2.RIGHT*x*side()


func offset(p:Vector2)->float:
	return (p.x-anchor.x)*side()


func node(d,i:int)->Vector2:
	var x:=span()*(.32 if i==0 else .78)
	if site.variant==2:
		x+=sin(d.elapsed*3.2+i*PI)*minf(14.,span()*.15)
	return point(x)


func rooted(d,i:int)->bool:
	return offset(node(d,i))<=crown+9. and visible(d,node(d,i))


func visible(d,p:Vector2,rock:=false)->bool:
	var cell:Vector2i=d.tile_at(p)
	var index:int=cell.y*d.cave.width+cell.x+d.cave.half_width
	if index<0 or index>=d.sight.visible.size() or not d.sight.visible[index]:return false
	return d.surveyed(cell) and (rock or not d.cave.solid(cell.x,cell.y))


func near(d,p:Vector2,r:=22.)->bool:
	return d.actor.distance_squared_to(p)<=r*r and visible(d,p) and d.fauna._visible(d.actor,p)


func _touch(d,p:Vector2,pointer:Vector2,r:=22.)->bool:
	return (not pointer.is_finite() or p.distance_to(pointer)<=16.) and near(d,p,r)


func _layout(d)->Dictionary:
	var best:={}
	var score:=-INF
	for rise in range(3,6):
		for dir:int in [-1,1]:
			var hazard:=0.
			for i in range(1,7):
				var blocked:=false
				for y in [site.y,site.y-rise]:
					var cell:=Vector2i(site.x+i*dir,y)
					var kind:String=d.cave.tile(cell.x,cell.y)
					if d.cave.sites.pieces.has(cell) or kind=="gate" or (d.cave.solid(cell.x,cell.y) and d.cave.hardness(cell.x,cell.y)<=0.):
						blocked=true
						break
					if kind in ["swamp","lava"]:hazard+=4.
					if kind=="water":hazard+=.38
				if blocked:break
				var rank:=float(i)-hazard-.12*absf(rise-4)
				if i>=2 and rank>score:
					score=rank
					best={"arm":i*dir,"rise":rise,"phase":SCION,"flags":0,"bee":0.,"lower":0.,"upper":0.,"returning":false}
	return best


func open_end(d,upper:bool)->float:
	var y:int=site.y-(task.rise if upper else 0)
	for i in range(absi(task.arm)+1):
		var x:int=site.x+side()*i
		if d.cave.solid(x,y) or not d.surveyed(Vector2i(x,y)):return maxf(0.,i*TILE-10.)
	return span()


func _pulse(d,p:Vector2,col:Color)->void:
	flash=.42
	d.view.ring(p,col,21,.32)
	d.view.burst(p,col,12,45.)
	Sound.fx("bell" if col!=RED else "break")


func use(d,pointer:=Vector2.INF)->bool:
	if d.hp<=0 or d.recovering or task.get("returning",false):return false
	if task.is_empty():
		if not _touch(d,anchor,pointer,39.):return false
		task=_layout(d)
		if task.is_empty():return false
		_pulse(d,anchor,TEAL)
		return true
	if task.phase==SCION and _touch(d,point(span(),false),pointer) and open_end(d,false)>=span():
		task.phase=CARRY
		_pulse(d,point(span(),false),GOLD)
		return true
	if task.phase==RIPE:
		var choice:=-1
		if _touch(d,anchor,pointer):choice=0
		elif _touch(d,point(span()),pointer):choice=1
		if choice>=0:
			var p:=anchor if choice==0 else point(span())
			d.view.ring(p,TEAL,46,.52)
			d.view.burst(p,GOLD,24,74.)
			complete(d,choice)
			return true
	return false


func rail(d,drop:float)->float:
	if task.is_empty() or drop<=0.:return drop
	var x:=offset(d.actor)
	if x< -9.:return drop
	for upper in [true,false]:
		if upper and task.phase<NURSE:continue
		if x>(crown if upper else branch)+9.:continue
		var gap:float=(top().y if upper else anchor.y)+10.-d.FOOT.y-d.actor.y
		if gap>=-.01 and gap<drop:return maxf(0.,gap)
	return drop


func lamp(d)->void:
	if not live() or task.phase!=NURSE or task.flags&1:return
	if site.variant==0 and rooted(d,0) and near(d,node(d,0),29.):
		task.flags|=1
		_pulse(d,node(d,0),TEAL)
	if site.variant==1 and near(d,top(),28.):
		task.flags=1
		_pulse(d,top(),GOLD)


func _prune(d,aim:Vector2,reach:float)->void:
	if not live() or task.phase!=NURSE or site.variant==1:return
	for i in 2:
		if task.flags&(1<<i) or (site.variant==0 and not i):continue
		var p:=node(d,i)
		if not rooted(d,i) or not near(d,p,reach):continue
		var v:Vector2=p-d.actor
		if v.dot(aim)<0. or absf(v.cross(aim))>8.:continue
		task.flags|=1<<i
		_pulse(d,p,RED)
		break


func on_drill(d,aim:Vector2,_dt:float)->void:
	_prune(d,aim,32.)


func on_shot(d,aim:Vector2,travel:=0.)->void:
	if site.variant==2:_prune(d,aim,minf(88.,travel))


func on_blade(d,aim:Vector2,travel:float)->void:
	_prune(d,aim,minf(39.,travel))


# Both larvae announce the bite before opening their mandibles. Their
# phases are tied to world time, so a reload cannot reroll a strike.
func threat(d,i:int)->float:
	return clampf((fposmod(d.elapsed+i*1.15,2.3)-1.7)/.48,0.,1.)


func _pests(d)->void:
	for i in 2:
		if task.flags&(1<<i) or threat(d,i)<1.:continue
		var p:=node(d,i)
		if rooted(d,i) and near(d,p,22.) and d.invincible<=0.:
			d.view.ring(p,RED,21.,.24)
			d.hurt(7.,p,"蛀虫啃咬")
			return


func _escort(d,dt:float)->void:
	if task.flags!=1:return
	var bee:=point(task.bee)
	var along:=offset(d.actor)
	# A shot near the pollinator sends it home along the exposed root.
	# Returning to it and walking calmly is enough to recover the trail.
	if d.firing>0. and near(d,bee,55.):
		task.bee=maxf(0.,task.bee-125.*dt)
		return
	if near(d,bee,55.) and along>=task.bee-4. and absf(d.actor.y-top().y)<25.:
		var edge:=minf(crown,along+10.)
		task.bee=maxf(task.bee,minf(edge,task.bee+dt*94.))
		if task.bee>=span()-5.:
			task.flags=3
			_pulse(d,point(span()),GOLD)


func tick(d,dt:float)->void:
	flash=maxf(0.,flash-dt)
	if not live() or d.hp<=0 or d.recovering:return
	var tip:=maxf(0.,offset(d.actor))+24.
	branch=minf(open_end(d,false),maxf(branch,minf(tip,branch+dt*180.)))
	if task.phase==CARRY and d.climbing and near(d,top(),15.):
		task.phase=NURSE
		_pulse(d,top(),TEAL)
	if task.phase<NURSE:return
	crown=minf(open_end(d,true),maxf(crown,minf(tip,crown+dt*180.)))
	if task.phase!=NURSE:return
	if site.variant==1:_escort(d,dt)
	elif site.variant==2:_pests(d)
	if task.flags==3 and crown>=span() and near(d,point(span()),22.):
		task.phase=RIPE
		_pulse(d,point(span()),TEAL)


func tip(d,p:Vector2)->String:
	if task.is_empty():
		return site.title+"  ·  E 唤醒菌床\n"+site.hint if visible(d,anchor) and p.distance_to(anchor)<17. else ""
	if task.returning:return ""
	if not visible(d,p,true):return ""
	if absf(p.y-anchor.y)<17. and p.distance_to(anchor)<18.:
		if task.phase==RIPE:return "E 留种  ·  培育孢灯"
		if task.phase==SCION:return "沿菌丝凿通"+("西侧" if side()<0 else "东侧")+"菌床，取下金穗"
		return "沿井收绳，接上高处的菌伞" if task.phase==CARRY else "照料上层菌树"
	if p.distance_to(point(span(),false))<18.:
		return "E 取穗  ·  回井口收绳嫁接" if task.phase==SCION else "金穗已取"
	if p.distance_to(top())<19. and task.phase==CARRY:return "收绳穿过菌苞，让金穗扎根"
	if task.phase<NURSE or absf(p.y-top().y)>20. or offset(p)<-15. or offset(p)>span()+16.:return ""
	if task.phase==RIPE:return "E 采鲜  ·  带回主厨食材" if offset(p)>span()-22. else "回母床留种，或在大伞采鲜"
	if task.flags==3:return "到达伞尖，让菌褶张开"
	match site.variant:
		0:return "L 点灯催开蓝芽  ·  对准赤瘤钻除"
		1:return "停火，留在授粉蜂附近领它穿过花道" if task.flags else "在井口上层按 L 唤醒授粉蜂"
		_:return "贴身钻除蛀虫，或用直射武器捕杀"


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if absf(anchor.x-cam.x-240.)<480. and absf(anchor.y-cam.y-135.)<300.:Art.paint(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if live():Art.foreground(self,d,c,cam,t)
