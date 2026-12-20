extends "res://game/world/chapter_base.gd"
## Each juvenile swims independently along a clearable branch of the
## migration route. A flock accelerates together but stragglers matter.
const Art=preload("res://game/world/wild_shoal_art.gd")
const CELL:=20.
const COUNT:=4
const GOLD:=Color("ffbc62")
const MINT:=Color("79ffd9")
const ICE:=Color("77cafa")
const CORAL:=Color("ff806b")
enum { TRIBUTARIES, MERGE, DIVE, HARBOUR }
enum { LANTERN, SURF, HUNTER }


func live()->bool:
	return not task.is_empty() and not task.returning


func valid()->bool:
	if task.is_empty():return true
	for key in ["west","east","height","phase","banked","side","variant"]:
		if not task.get(key) is int:return false
	if task.variant!=site.variant or task.height not in range(4,11):return false
	for key in ["west","east"]:
		if task[key] not in range(3,10):return false
	if task.phase not in range(4) or task.side not in [-1,0,1] or task.banked not in range(4):return false
	if not task.get("returning") is bool or not task.get("swimmers") is Array:return false
	if task.size()!=10+int(task.returning):return false
	if task.returning and (task.phase!=HARBOUR or task.get("choice") not in [0,1]):return false
	if (task.phase==TRIBUTARIES)!=(task.banked!=3):return false
	if task.side and (task.phase!=TRIBUTARIES or home(task.side)):return false
	var count:=COUNT if task.side else (2*COUNT if task.phase==DIVE else 0)
	if task.swimmers.size()!=count:return false
	if not task.get("hunter") is float and not task.get("hunter") is int:return false
	if not is_finite(task.hunter) or task.hunter<0. or task.hunter>2.:return false
	if task.hunter>0. and (task.variant!=HUNTER or task.side==0):return false
	for fish in task.swimmers:
		if not fish is Array or fish.size()!=2:return false
		for value in fish:
			if not (value is int or value is float) or not is_finite(value):return false
		if fish[0]<0 or fish[0]>length_px() or absf(fish[1])>160.:return false
	return true


static func plan(cave,root:Vector2i)->Dictionary:
	var high:=-INF
	var best:={}
	for distance in range(4,11):
		var row:=root.y-distance
		var scores:=[]
		var score:float=-absf(distance-7)*.37
		for side:int in [-1,1]:
			var width:=0
			for i in range(1,10):
				var x:=root.x+i*side
				var tile:String=cave.tile(x,row)
				if (cave.solid(x,row) and cave.hardness(x,row)<=0.) or tile=="gate":break
				if cave.sites.pieces.has(Vector2i(x,row)):break
				width=i
				score+=.53 if cave.solid(x,row) else .28
				if tile=="water":score+=.12
				if tile in ["lava","swamp","sand"]:score-=2.3
			scores.append(width)
		if mini(scores[0],scores[1])<3:continue
		score+=mini(scores[0],scores[1])*.73
		if score>high:
			high=score
			best={"height":distance,"west":scores[0],"east":scores[1]}
	return best


func fork()->Vector2:
	return anchor+Vector2.UP*task.height*CELL


func span(side:int)->float:
	return side*CELL*(task.east if side>0 else task.west)


func nest(side:int)->Vector2:
	return fork()+Vector2.RIGHT*span(side)


func home(side:int)->bool:
	return (task.banked&(1 if side<0 else 2))!=0


func axis()->Vector2:
	return Vector2.DOWN if task.phase==DIVE else Vector2.LEFT*task.side


func length_px()->float:
	return task.height*CELL if task.phase==DIVE else absf(span(task.side))


func source()->Vector2:
	return fork() if task.phase==DIVE else nest(task.side)


func head()->float:
	var s:=0.
	for fish in task.swimmers:s+=fish[0]
	return s/maxi(1,task.swimmers.size())


func hunter_at()->Vector2:
	var progress:=1.-clampf(task.hunter/1.24,0.,1.)
	return fork().lerp(source(),.2+progress*.74)


func visible(d,p:Vector2)->bool:
	var cell:Vector2i=d.tile_at(p)
	if not d.surveyed(cell) or d.cave.solid(cell.x,cell.y):return false
	var n:int=cell.y*d.cave.width+d.cave.half_width+cell.x
	return n>=0 and n<d.sight.visible.size() and d.sight.visible[n]!=0


func near(d,p:Vector2,r:=27.)->bool:
	return p.distance_squared_to(d.actor)<r*r and visible(d,p) and d.fauna._visible(d.actor,p)


func blocked(d,side:int)->Vector2:
	var n:int=task.west if side<0 else task.east
	for i in range(1,n+1):
		var p:=fork()+Vector2.RIGHT*side*CELL*i
		var cell:Vector2i=d.tile_at(p)
		if d.cave.solid(cell.x,cell.y):return p
	return Vector2.INF


func instruction()->String:
	match site.variant:
		SURF:return "逆潮群怕光  ·  贴着鱼尾驱赶，别游到它们前面"
		HUNTER:return "猎潮群  ·  先直射红鳍，带鱼苗跟灯游"
	return "夜航群追光  ·  在鱼群前方引路，别离开太远"


func tip(d,p:Vector2)->String:
	if task.get("returning",false):return ""
	if visible(d,anchor) and p.distance_to(anchor)<16.:
		if task.is_empty():return "飞鳍洄湾  ·  E 探访\n"+instruction()+"\n"+site.hint
		if task.phase==HARBOUR:return "回到洄湾  ·  朝左 E 留种，朝右 E 采鲜"
		return "上探浮藻带  ·  在东西鱼巢按 L\n"+instruction()
	if not live():return ""
	if task.hunter>0 and p.distance_to(hunter_at())<18. and visible(d,hunter_at()):
		return "赤喙猎手  ·  直射或挥刃驱赶"
	if p.distance_to(fork())<19. and visible(d,fork()):
		if task.phase==MERGE:return "双群汇流  ·  按 L 带回井下的洄湾\n"+instruction()
		return "汇流口  ·  分别引来两群鱼苗\n"+instruction()
	for side:int in [-1,1]:
		if home(side) or p.distance_to(nest(side))>17. or not visible(d,nest(side)):continue
		return ("西巢" if side<0 else "东巢")+"  ·  L 唤鱼\n"+instruction()
	if not task.swimmers.is_empty() and p.distance_to(source()+axis()*head())<23.:return instruction()
	return ""


func _cue(d,p:Vector2,hue:Color,sound:="bubble")->void:
	d.view.burst(p,hue,14,42.)
	d.view.ring(p,hue,25,.34)
	Sound.fx("seal" if sound=="bubble" and d.cave.fluid_at(p)=="air" else sound)


func use(d,pointer:=Vector2.INF)->bool:
	if task.get("returning",false) or d.hp<=0 or d.recovering or not near(d,anchor,34.):return false
	if pointer.is_finite() and pointer.distance_to(anchor)>16.:return false
	if task.is_empty():
		var route:=plan(d.cave,d.tile_at(anchor))
		if route.is_empty():
			_cue(d,anchor,CORAL,"deny")
			return true
		task=route.merged({"phase":TRIBUTARIES,"variant":site.variant,"side":0,
			"banked":0,"hunter":0.,"swimmers":[],"returning":false})
		_cue(d,anchor,MINT,"seal")
		return true
	if task.phase!=HARBOUR:return false
	_cue(d,anchor,GOLD if d.facing>0 else MINT)
	complete(d,int(d.facing>0))
	return true


func lamp(d)->void:
	if not live() or d.hp<=0 or d.recovering:return
	if task.phase==MERGE and near(d,fork()):
		task.phase=DIVE
	elif task.phase==TRIBUTARIES and task.side==0:
		var side:=1 if d.actor.x>anchor.x else -1
		if home(side) or not near(d,nest(side)):return
		if blocked(d,side).is_finite():
			_cue(d,nest(side),CORAL,"deny")
			return
		task.side=side
		if site.variant==HUNTER:task.hunter=1.86
	else:return
	for i in (2*COUNT if task.phase==DIVE else COUNT):
		task.swimmers.append([float(i)*2.1,24.])
	_cue(d,source(),ICE if task.side>0 else GOLD,"seal")


func _drive_away(d,direction:Vector2,travel:float,wide:bool)->void:
	if not live() or task.hunter<=0.:return
	var p:=hunter_at()
	var rel:Vector2=p-d.actor
	if not visible(d,p) or not d.fauna._visible(d.actor,p):return
	if wide:
		if rel.length()>travel+8. or rel.normalized().dot(direction)<.32:return
	elif rel.dot(direction)<=0. or rel.dot(direction)>travel+.01 or absf(rel.cross(direction))>12.:return
	task.hunter=0.
	_cue(d,p,CORAL,"break")


func on_shot(d,direction:Vector2,travel:=0.)->void:
	_drive_away(d,direction,travel,false)


func on_blade(d,direction:Vector2,travel:float)->void:
	_drive_away(d,direction,travel,true)


func _scatter(d,dt:float)->void:
	task.hunter=maxf(0.,task.hunter-dt)
	if task.hunter>0.:return
	var p:=hunter_at()
	task.side=0
	task.swimmers.clear()
	if d.actor.distance_to(p)<25.:d.hurt(14.,p,"赤喙猎手")
	_cue(d,p,CORAL,"deny")


func _swim(d,dt:float)->void:
	var from:=source()
	var heading:=axis()
	var reach:=length_px()
	var pos:Vector2=d.actor-from
	var beam:=heading.dot(pos)
	var cross:=absf(heading.cross(pos))
	var mean:=head()
	var school:int=task.swimmers.size()
	var safe:=0
	var surf:bool=site.variant==SURF
	for i in school:
		var fish:Array=task.swimmers[i]
		var s:float=fish[0]
		if s>=reach:
			safe+=1
			continue
		var delta:=beam-s
		var speed:=0.
		# The lamp must actually illuminate this juvenile. A cave-in or
		# swimming too far ahead can split the school without resetting it.
		var at:=from+heading*s
		if cross<=36. and absf(delta)<94. and d.fauna._visible(d.actor,at):
			if surf:
				speed=clampf((47.-absf(delta))*3.6,0.,139.)*(1. if delta<9. else -1.)
			else:
				speed=clampf((delta+18.)*4.2,-43.,138.)
		var separate:=0.
		for j in school:
			if j==i:continue
			var gap:float=s-task.swimmers[j][0]
			if absf(gap)<8.:separate+=signf(gap)*(8.-absf(gap))*2.
		var desired:=clampf(speed+clampf((mean-s)*1.8+separate,-18.,18.),-70.,151.)
		var velocity:=move_toward(float(fish[1]),desired,dt*530.)
		var next:=clampf(s+velocity*dt,0.,reach)
		if not d.rope.clear(at,from+heading*next,Vector2(2,2)):
			fish[1]=0.
			continue
		fish[1]=velocity
		fish[0]=reach if next>reach-9. else next
		if fish[0]>=reach:safe+=1
	if safe!=school:return
	task.swimmers.clear()
	if task.phase==DIVE:
		task.phase=HARBOUR
		_cue(d,anchor,MINT,"bell")
	else:
		task.banked|=1 if task.side<0 else 2
		task.side=0
		if task.banked==3:task.phase=MERGE
		_cue(d,fork(),MINT,"bell")


func rail(d,drop:float)->float:
	if not live() or drop<=0.:return drop
	var target:=fork() if task.phase in [TRIBUTARIES,MERGE] else anchor
	var x:float=d.actor.x-anchor.x
	if x<span(-1)-9 or x>span(1)+9 or (task.phase>=DIVE and absf(x)>18.):return drop
	var gap:float=target.y+10.-d.FOOT.y-d.actor.y
	return maxf(0.,gap) if gap>=-.012 and gap<drop else drop


func tick(d,dt:float)->void:
	if not live() or d.hp<=0 or d.recovering:return
	if task.hunter>0.:_scatter(d,dt)
	elif not task.swimmers.is_empty():_swim(d,dt)


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	Art.paint(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if live():Art.foreground(self,d,c,cam,t)
