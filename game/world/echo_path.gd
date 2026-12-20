extends "res://game/world/chapter_base.gd"
## Echo walk. The escort advances with the player. Patrols respond to a
## crossing with the wrong light, never to a countdown or elapsed time.
const Ink=preload("res://game/world/echo_path_art.gd")
const TILE:=20.
const DIM:=Color("998cee")
const BRIGHT:=Color("ffcc74")
const SAFE:=Color("7cf7ca")
const ALERT:=Color("ff785e")
var alarm:=0.
var seen:=Vector2.ZERO
var grinding:=false
var bracing:=false


static func valid_checkpoint(data:Dictionary)->bool:
	if data.size()!=3:return false
	for key in ["step","arm","rise"]:
		if not data.get(key) is int:return false
	return data.step in range(1,4) and absi(data.arm) in range(6,21) and data.rise in range(3,7)


func checkpoint()->Dictionary:
	if task.is_empty() or task.step<1:return {}
	return {"step":task.step,"arm":task.arm,"rise":task.rise}


func active()->bool:
	return not task.is_empty() and not task.get("returning",false)


func whale()->bool:
	return site.cargo==1


func valid()->bool:
	if task.is_empty():return true
	for k in ["step","arm","rise","pattern","roof"]:
		if not task.get(k) is int:return false
	for k in ["pos","charge","rivet"]:
		if not (task.get(k) is float or task.get(k) is int) or not is_finite(task[k]):return false
	for k in ["dim","stalled","returning"]:
		if not task.get(k) is bool:return false
	if task.size()!=11+int(task.returning) or task.pattern not in range(8) or task.step not in range(4):return false
	if not valid_checkpoint({"arm":task.arm,"rise":task.rise,"step":maxi(task.step,1)}):return false
	if task.roof not in range(4) or (task.step==0 and task.roof>1):return false
	if task.rivet<0 or task.rivet>=1. or (task.rivet>0 and task.step>=2):return false
	if task.pos<stop(task.step) or task.pos>stop(task.step+1):return false
	if task.charge<0. or task.charge>=1.:return false
	if task.charge>0 and (whale() or task.step!=1 or not moored()):return false
	if task.stalled and (moored() or gate()!=task.pos or mask_at(task.pos)==int(task.dim)):return false
	if task.returning:return task.step==3 and moored() and task.get("choice")==2
	return not task.has("choice")


# Keep the gallery inside seams that really can be drilled. Prefer the
# wider arc and avoid plunging the escort into lava on a second planet.
static func plan(cave,cell:Vector2i,dock:int)->Dictionary:
	var best:={}
	var high:=-INF
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector2i(cave.seed_id,9284))
	var fav:=rng.randi_range(3,6)
	for side:int in [-1,1]:
		for rise in range(3,7):
			var weight:=1.5 if (side>0)==bool(dock) else 0.
			weight-=.6*absi(rise-fav)
			for span in range(1,21):
				var edge:=true
				var wall:=true
				for k in range(rise+1):
					var p:=Vector2i(cell.x+span*side,cell.y-k)
					var tile:String=cave.tile(p.x,p.y)
					if tile=="gate" or cave.sites.pieces.has(p) or (cave.solid(p.x,p.y) and cave.hardness(p.x,p.y)<=0):
						wall=false
						if k==0 or k==rise:edge=false
					if k==0 or k==rise:
						if tile=="lava":weight-=7.
						elif tile in ["sand","swamp"]:weight-=1.4
						elif tile=="water":weight-=.28
				if not edge:break
				weight+=1.
				if not wall or span<6:continue
				if weight>high:
					high=weight
					best={"arm":side*span,"rise":rise,"step":0}
	return best


func direction()->int:
	return signi(task.arm)


func call_side()->int:
	return direction()*(1 if task.pattern&1 else -1)


func width()->float:
	return absi(task.arm)*TILE


func height()->float:
	return task.rise*TILE


func stop(i:int)->float:
	match i:
		0:return 0.
		1:return floorf(absi(task.arm)*.5)*TILE
		2:return width()
		3:return width()+height()
	return 2.*width()+height()


func axis()->Vector2:
	if task.step==2:return Vector2.UP
	return Vector2.RIGHT*direction()*(1 if task.step<2 else -1)


func point(at:float)->Vector2:
	if at<=width():return anchor+Vector2.RIGHT*direction()*at
	if at<stop(3):return anchor+Vector2(direction()*width(),width()-at)
	return anchor+Vector2(direction()*(stop(4)-at),-height())


func goal()->Vector2:
	return point(stop(task.step+1))


func load_at()->Vector2:
	return point(task.pos)


func moored()->bool:
	return task.pos==stop(task.step+1)


# The order of the last two shutters changes with the planet. The first
# pressure curtain always requires silence and the generator needs light.
func windows()->Array[float]:
	return [
		stop(1)*.5,
		(stop(1)+width())*.5,
		width()+height()*.5,
		stop(3)+width()*(.22 if task.pattern&2 else .36),
		stop(3)+width()*(.66 if task.pattern&2 else .79)]


func mask_at(x:float)->int:
	var i:=windows().find(x)
	if i<0:return -1
	if i<3:return int(i!=1)
	return int((i==3)==bool(task.pattern&4))


func gate()->float:
	for x in windows():
		if x>=task.pos and x<stop(task.step+1):return x
	return INF


func visible(d,p:Vector2,solid:=false)->bool:
	var cell:Vector2i=d.tile_at(p)
	var index:int=cell.y*d.cave.width+cell.x+d.cave.half_width
	if index<0 or index>=d.sight.visible.size() or not d.sight.visible[index]:return false
	return d.surveyed(cell) and (solid or not d.cave.solid(cell.x,cell.y))


func near(d,p:Vector2,r:=24.)->bool:
	return d.actor.distance_squared_to(p)<=r*r and visible(d,p) and d.fauna._visible(d.actor,p)


func rail(d,drop:float)->float:
	if not active() or drop<=0:return drop
	var s:float=(d.actor.x-anchor.x)*direction()
	if s< -9 or s>width()+9:return drop
	for y:float in [anchor.y,anchor.y-height()]:
		var gap:float=y+10.-d.FOOT.y-d.actor.y
		if gap>=-.012 and gap<drop:return maxf(0.,gap)
	return drop


func _side(x:int)->String:
	return "东" if x>0 else "西"


func prompt()->String:
	if not active():return "回声栈道"
	if task.stalled:return "靠近货物按 L 避开红色声波" if mask_at(task.pos)==1 else "靠近货物按 L 给金色线圈供光"
	match task.step:
		0:
			if moored():return "避难棚  ·  E 合闸"
			if not task.roof:return "可向上钻设护网，再往"+_side(direction())+"护送"
			return "向"+_side(direction())+"护送，红帘按 L 遮光"
		1:
			if not moored():
				if not task.roof&2:return "棚下向上钻可设护网  ·  金环按 L 开灯"
				return "穿过金线圈  ·  L 开灯，沿桥护送"
			return "朝"+_side(call_side())+"按 L 唤鲸声引开螳虾" if whale() else "朝"+_side(call_side())+"钻松共鸣锤引开螳虾"
		2:return "E 扣上桥锁" if moored() else "L 遮光  ·  向上开凿，喷气带货上桥"
	return "E 把货物送入暗港" if moored() else "上层回井  ·  红帘遮光，金环亮灯"


func _cue(d,p:Vector2,text:String,tint:=SAFE)->void:
	d.view.ring(p,tint,25,.39)
	d.view.burst(p,tint,10,33.)
	d.hint(text,2.6)
	Sound.fx("seal" if tint==SAFE else "servo")


func _next(d)->void:
	var q:=goal()
	if task.step==3:
		d.view.burst(q,SAFE,20,83.)
		complete(d,2)
		return
	task.step+=1
	task.charge=0.
	task.rivet=0.
	_cue(d,q,prompt())


func use(d,pointer:=Vector2.INF)->bool:
	if d.hp<=0 or d.recovering or task.get("returning",false):return false
	if task.is_empty():
		if not near(d,anchor,29.) or (pointer.is_finite() and pointer.distance_to(anchor)>17.):return false
		var saved:Dictionary=site.get("echo",{})
		task=saved.duplicate() if valid_checkpoint(saved) else plan(d.cave,d.tile_at(anchor),site.dock)
		if task.is_empty():
			d.hint("栈道塌方  ·  可在井口拦截螳虾",1.7)
			return false
		task.merge({"pattern":posmod(hash(Vector2i(d.cave.seed_id,site.dock+918)),8),"dim":false,
			"pos":stop(task.step),"roof":0,"rivet":0.,"charge":0.,"stalled":false,"returning":false})
		var title:="回声栈道  ·  "+prompt()
		if task.step>0:title="前往"+_side(direction())+"侧"+("上层" if task.step==3 else "下层")+"避难棚接应"
		_cue(d,anchor,title)
		return true
	if near(d,goal()) and (not pointer.is_finite() or pointer.distance_to(goal())<=16.):
		if not moored():d.hint("先带"+("幼鲸" if whale() else "重舱")+"抵达  ·  "+prompt(),2.4)
		elif task.step==1:d.hint(prompt(),1.8)
		else:_next(d)
		return true
	return false


func lamp(d)->void:
	if not active():return
	if not near(d,load_at(),54.):
		d.hint("靠近护送目标再控灯",1.4)
		return
	if task.step==1 and moored() and whale() and near(d,goal()):
		if d.facing!=call_side():
			d.hint(prompt(),1.7)
			return
		d.view.beam(goal(),goal()+Vector2.RIGHT*call_side()*24.,DIM,2.,.3)
		_next(d)
		return
	task.dim=not task.dim
	task.stalled=false
	_cue(d,load_at(),"静默罩" if task.dim else "引航灯",DIM if task.dim else BRIGHT)


# A cable net catches actual loose rocks one cell above the lower
# walkway. It lasts for the dive, even when the convoy has departed.
func setup(d)->void:
	if task.is_empty():return
	var mid:=roundi(stop(1)/TILE)
	for i in range(1,absi(task.arm)):
		if (i<=mid+1 and task.roof&1) or (i>=mid-1 and task.roof&2):
			var cell:int=(site.y-1)*d.cave.width+d.cave.half_width+site.x+i*direction()
			d.cave.physics.canopy[cell]=true


func station()->Vector2:
	return point(stop(task.step))


func can_brace(d)->bool:
	return active() and task.step<2 and not (task.roof&(1<<task.step)) and near(d,station(),30.)


func on_drill(d,aim:Vector2,dt:float)->void:
	if aim.y<-.8 and can_brace(d):
		bracing=true
		task.rivet+=dt*3.1
		if task.rivet>=1.:
			task.rivet=0.
			task.roof|=1<<task.step
			setup(d)
			_cue(d,station(),"护网锁定  ·  "+prompt())
		return
	if not active() or whale() or task.step!=1 or not moored() or not near(d,goal()):return
	if aim.x*call_side()<.76:return
	grinding=true
	task.charge+=dt*1.9
	if task.charge>=1.:
		d.view.quake(2.)
		_next(d)


func tick(d,dt:float)->void:
	alarm=maxf(0.,alarm-dt)
	if not active():return
	if not grinding:task.charge=maxf(0.,task.charge-1.7*dt)
	grinding=false
	if not bracing:task.rivet=maxf(0.,task.rivet-3.*dt)
	bracing=false
	if moored() or task.stalled:return
	var p:=load_at()
	if not near(d,p,58.):return
	var advance:float=(d.actor-p).dot(axis())+4.
	if near(d,goal(),19.):advance=stop(task.step+1)-task.pos
	if advance<=0.:return
	var at:=minf(stop(task.step+1),task.pos+minf(advance,170.*dt))
	var next:=gate()
	var fail:=next<=at and int(task.dim)!=mask_at(next)
	if fail:at=next
	if not visible(d,point(at)):return
	task.pos=at
	if fail:
		task.stalled=true
		seen=load_at()
		alarm=.84
		d.view.quake(2.6)
		Sound.fx("roar")
		_cue(d,seen,prompt(),ALERT)
	elif moored():_cue(d,load_at(),prompt())


func tip(d,p:Vector2)->String:
	if not active():return ""
	if (p.distance_to(load_at())<18 and visible(d,load_at())) or (p.distance_to(goal())<18 and visible(d,goal())):
		return prompt()
	for w in windows():
		if p.distance_to(point(w))<=12 and visible(d,point(w)):
			return "声波帘  ·  L 遮光" if mask_at(w)==1 else "感应线圈  ·  L 开灯"
	return ""


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if not task.is_empty() and absf(anchor.y-cam.y-135)<350:Ink.paint(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if active() and absf(anchor.y-cam.y-135)<350:Ink.foreground(self,d,c,cam,t)
