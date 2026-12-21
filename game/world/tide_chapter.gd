extends "res://game/world/chapter_base.gd"
## Two self-contained, early cave expeditions. Every interaction requires
## an excavated tile, live sight and the player's actual position.
const Art=preload("res://game/world/tide_chapter_art.gd")
const SITES:=[
	{"port":0,"x":-10,"y":13,"title":"蜜帆果园","icon":"cap",
	"hint":"向上钻开花囊，接住金粉。带蜜蜂授粉，再送蜜回巢。",
	"note":"井下的老果树藏了一勺蜜，给第一位客人。",
	"choices":["暖蜜花","露水花"],
	"endings":["蜂群跟着喷气的暖风绕了三圈。回到船上，厨帽里多了一块金黄的蜂巢。",
		"一滴花露顺着绳子滚到井口。第二天，舷窗上开了一朵冰蓝色的小花。"]},
	{"port":0,"x":40,"y":28,"title":"风琴焙坊","icon":"bread",
	"hint":"凿通风道，接通进风口。拨动连杆，两端亮烤日轮酥，只亮中央烤月牙酥。",
	"note":"风琴响了，烤炉里又飘出了麦香。",
	"choices":["日轮酥","月牙酥"],
	"endings":["两边的风琴管一同唱起晨曲。井下的老矿工捧着金黄的酥饼，问现在几点了。",
		"中央的风管吹了一声长哨。夜班矿工闻着焦糖香，排着队从暗处走来。"]}
]
const TOGGLES:=[3,7,6]
const LOAVES:=[5,2]
const MAX_BUD:=7
const MAX_VENT:=9
const SUN:=Color("ffbc5d")
const DEW:=Color("76ecff")
const LEAF:=Color("7bffb5")


func garden()->bool:
	return site.index==0


func valid()->bool:
	if task.is_empty():return true
	var phase:Variant=task.get("phase")
	if not phase is int or phase not in range(4):return false
	if not task.get("returning") is bool or task.returning!=(phase==3):return false
	if not task.get("choice") is int or task.choice not in [0,1]:return false
	if garden():
		if task.size()!=8 or not task.get("left") is int or not task.get("right") is int:return false
		if task.left not in range(3,MAX_BUD+1) or task.right not in range(3,MAX_BUD+1):return false
		if not task.get("cargo") is int or task.cargo not in [-1,0,1]:return false
		if not task.get("drop") is float and not task.get("drop") is int:return false
		if not task.get("vy") is float and not task.get("vy") is int:return false
		if not is_finite(task.drop) or not is_finite(task.vy) or task.drop<0 or task.drop>80 or task.vy<0 or task.vy>110:return false
		if phase!=1 and (task.drop!=0 or task.vy!=0):return false
		if phase<=1 and task.cargo!=-1:return false
		if phase==3 and task.choice!=task.cargo:return false
	else:
		if task.size()!=6 or not task.get("mask") is int or task.mask not in range(8):return false
		if not task.get("span") is int or task.span not in range(5,MAX_VENT+1):return false
		if not task.get("side") is int or task.side not in [-1,1]:return false
		if phase==0 and task.mask!=0:return false
		if (phase>=2)!=(task.mask in LOAVES):return false
		if phase==3 and task.mask!=LOAVES[task.choice]:return false
	return phase==3 or task.choice==0


func live()->bool:
	return not task.is_empty() and not task.returning


func seen(d,p:Vector2)->bool:
	var cell:Vector2i=d.tile_at(p)
	if not d.surveyed(cell) or d.cave.solid(cell.x,cell.y):return false
	var index:int=cell.y*d.cave.width+cell.x+d.cave.half_width
	return index>=0 and index<d.sight.visible.size() and d.sight.visible[index]!=0


func close(d,p:Vector2,r:=23.)->bool:
	return d.actor.distance_squared_to(p)<=r*r and seen(d,p) and d.fauna._visible(d.actor,p)


func _touch(d,p:Vector2,pointer:Vector2,r:=23.)->bool:
	return (not pointer.is_finite() or p.distance_squared_to(pointer)<15.*15.) and close(d,p,r)


# Score the existing substrate. Prefer firm ground and real drillable rock;
# never place a second interaction over an occupied ruin or a sealed wall.
func _span(d,side:int,maximum:int)->int:
	var best:=0
	var high:=-INF
	for i in range(1,maximum+1):
		var tile:=Vector2i(site.x+i*side,site.y)
		var kind:String=d.cave.tile(tile.x,tile.y)
		if kind=="gate" or (d.cave.solid(tile.x,tile.y) and d.cave.hardness(tile.x,tile.y)<0.):break
		if d.cave.sites.pieces.has(tile):break
		var rank:=float(i)+(.65 if d.cave.solid(tile.x,tile.y+1) else 0.)
		if kind in ["swamp","lava"]:rank-=4.
		if i>best and rank>high:
			high=rank
			best=i
	return best


func _begin(d)->void:
	var next:={"phase":0,"returning":false,"choice":0}
	# The leeward bank receives less pollen. In the kiln the local wind
	# determines which intake can draw fresh air, unless a ruin blocks it.
	var bank:int=d.cave.laws.get("bank",0)
	var left:=_span(d,-1,MAX_BUD-int(bank>0)*2 if garden() else MAX_VENT)
	var right:=_span(d,1,MAX_BUD-int(bank<0)*2 if garden() else MAX_VENT)
	if garden():
		next.merge({"left":maxi(3,left),"right":maxi(3,right),"drop":0.,"vy":0.,"cargo":-1})
	else:
		var side:=1 if bank>0 else -1
		if (left if side<0 else right)<6:side=-side
		next.merge({"side":side,"span":clampi(left if side<0 else right,5,MAX_VENT),"mask":0})
	task=next
	_feedback(d,anchor,SUN)


func bud()->Vector2:
	return anchor+Vector2.UP*80.


func blossom(index:int)->Vector2:
	return anchor+Vector2.RIGHT*20.*(-task.left if index==0 else task.right)


func valve(index:int)->Vector2:
	var n:int=[2,int(task.span/2)+1,task.span][index]
	return anchor+Vector2.RIGHT*task.side*n*20.


func pollen()->Vector2:
	return bud()+Vector2.DOWN*task.drop


func obstruction(d)->Vector2i:
	for i in range(1,task.span+1):
		var cell:=Vector2i(site.x+task.side*i,site.y)
		if d.cave.solid(cell.x,cell.y):return cell
	return d.NONE


func prompt()->String:
	if task.is_empty():return site.hint
	if task.returning:return "已装箱  ·  安全返航"
	if garden():
		match task.phase:
			0:return "收绳到花囊下方，向上钻开花托"
			1:return "贴近金粉，别让它落地"
			2:
				if task.cargo>=0:return "带蜜蜂回到蜂巢，交付花蜜"
				return "西花  ·  喷气授粉     东花  ·  收绳授粉"
	else:
		match task.phase:
			0:return "向"+("西" if task.side<0 else "东")+"凿通 %d 格，接通进风口"%task.span
			1:return "日轮酥  ·  两端亮    月牙酥  ·  只亮中央"
			2:return "回到炉边烤"+("日轮酥" if task.mask==5 else "月牙酥")
	return ""


func _feedback(d,p:Vector2,col:Color)->void:
	d.view.ring(p,col,22,.32)
	d.view.burst(p,col,13,38.)
	d.hint(prompt(),2.)
	Sound.fx("bell")


func _finish(d,result:int)->void:
	task.phase=3
	complete(d,result)
	d.view.ring(anchor,LEAF,47,.5)
	d.view.burst(anchor,SUN,28,73.)


func _rotate(d,i:int)->void:
	task.mask^=TOGGLES[i]
	task.phase=2 if task.mask in LOAVES else 1
	_feedback(d,valve(i),LEAF if task.phase==2 else DEW)


func use(d,pointer:=Vector2.INF)->bool:
	if d.hp<=0 or d.recovering or task.get("returning",false):return false
	if task.is_empty():
		if not _touch(d,anchor,pointer):return false
		_begin(d)
		return true
	if garden():
		if task.cargo>=0 and _touch(d,anchor,pointer,26.):
			_finish(d,task.cargo)
			return true
		return false
	if task.phase==0:
		if not _touch(d,valve(2),pointer,28.):return false
		if obstruction(d)!=d.NONE:
			d.hint("风道被挡住了，凿开红色岩面。",1.55)
			Sound.fx("deny")
		else:
			task.phase=1
			_feedback(d,valve(2),DEW)
		return true
	if task.phase==2 and _touch(d,anchor,pointer,19.):
		if obstruction(d)==d.NONE:_finish(d,LOAVES.find(task.mask))
		else:d.hint("风道堵塞  ·  凿开红色岩面",1.65)
		return true
	var closest:=-1
	var range2:=INF
	for i in 3:
		if not _touch(d,valve(i),pointer,24.):continue
		var dist:float=d.actor.distance_squared_to(valve(i))
		if dist<range2:
			range2=dist
			closest=i
	if closest<0:return false
	_rotate(d,closest)
	return true


func on_drill(d,direction:Vector2,_dt:float)->void:
	if not garden() or not live() or task.phase!=0:return
	var p:=bud()
	if p.y>=d.actor.y or direction.y>-.76 or not close(d,p,39.):return
	if absf((p-d.actor).cross(direction))>10.:return
	task.phase=1
	_feedback(d,p,SUN)


func tick(d,dt:float)->void:
	if not live() or not garden() or d.hp<=0 or d.recovering:return
	if task.phase==1:
		task.vy=minf(110.,task.vy+dt*220.)
		task.drop=minf(80.,task.drop+task.vy*dt)
		if close(d,pollen(),19.):
			task.merge({"phase":2,"drop":0.,"vy":0.},true)
			_feedback(d,d.actor,LEAF)
		elif task.drop>=80. or d.cave.solid(d.tile_at(pollen()).x,d.tile_at(pollen()).y):
			task.merge({"phase":0,"drop":0.,"vy":0.},true)
			d.hint("花粉散了  ·  回花囊再试一次",2.2)
	elif task.phase==2 and task.cargo<0:
		for i in 2:
			if not close(d,blossom(i),23.):continue
			if (i==0 and d.suspended) or (i==1 and d.climbing):
				task.cargo=i
				_feedback(d,blossom(i),SUN if i==0 else DEW)
				break


func tip(d,p:Vector2)->String:
	if p.distance_to(anchor)<=15. and seen(d,anchor):
		if task.is_empty():return site.title+"  ·  E 接通\n"+site.hint
		if task.returning:return prompt()
		var ready:bool=task.cargo>=0 if garden() else task.phase==2 and obstruction(d)==d.NONE
		return site.title+("  ·  E 交付" if ready else "")+"\n"+prompt()
	if not live():return ""
	if garden():
		if task.phase==0 and p.distance_to(bud())<16 and seen(d,bud()):return prompt()
		if task.phase==2 and task.cargo<0:
			for i in 2:
				if p.distance_to(blossom(i))<17 and seen(d,blossom(i)):
					return "暖蜜花  ·  贴近时喷气" if i==0 else "露水花  ·  贴近时收绳"
	else:
		for i in 3:
			if p.distance_to(valve(i))>15 or not seen(d,valve(i)):continue
			if task.phase==0:return "E 打开进风口" if i==2 else "先凿通风道，接上进风口"
			return ("E 翻转全部叶片" if i==1 else "E 翻转本片与中片")+"\n"+prompt()
	return ""


# The exposed intake is also a one-way walkway. The previously drawn
# duct had no collision, so a natural fissure could swallow the operator.
func rail(d,drop:float)->float:
	if garden() or not live() or drop<=0. or not Game.Rig.enabled(Game.s):return drop
	var along:float=(d.actor.x-anchor.x)*task.side
	if along< -10. or along>task.span*20.+10.:return drop
	var gap:float=anchor.y+9.-d.FOOT.y-d.actor.y
	if gap<-.01 or gap>=drop:return drop
	var wall:=obstruction(d)
	if wall!=d.NONE and along>(absi(wall.x-site.x)-.5)*20.:return drop
	return maxf(0.,gap)


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	Art.paint(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	Art.foreground(self,d,c,cam,t)
