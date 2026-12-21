extends RefCounted
## A field event is attached to an actual tile. Only the current attempt lives
## in the dive. The chapter and prize are recorded once per site and district.
const IDS:=["rescue","tune","fossil","pollinate","forge","jet","cargo","lens"]
const TITLES:=["迷路的灯雀","听潮古钟","琥珀鱼龙","月翼传粉","熔心铸印","浮空籽","易碎的冰卵","星镜残片"]
const DEPTHS:=[12,23,36,51,68,86,107,118]
const WINCHES:=[10,-40,60,-60,0,100,-100,120]
const PRIZE:=["cap","crystal","relic","spice","chip","eel","relic","chip"]
const AMOUNT:=[2,2,1,3,1,3,1,2]
const CLUES:=[
	"护送灯雀回井口，途中别直接返航。",
	"金针扫过青弧时敲钟，连响三声。",
	"沿骨脊凿开三片琥珀，靠近取样。",
	"贴近花丛，停火等蝶儿落脚。",
	"开火蓄热，在金线内压下铸印。",
	"喷气向上穿过两团浮籽。",
	"护卵上升八米，勿开火、受击或重摔。",
	"面朝左右依次转镜，让两针指向上方。"]
const Paths=preload("res://game/world/crosscut_paths.gd")
const Laws=preload("res://game/world/planet_laws.gd")
const Art=preload("res://game/world/depth_event_art.gd")
const NATIVES:=["jet","tune","pollinate","lens","forge","fossil"]
const SPECIAL:=["逆风双籽","涨落双铃","月翼归巢","雷光星谱","余烬退火","双翼砂蛹"]
const METHODS:=[
	"喷气升空接青籽，松开喷气下落接金籽。",
	"金针扫过青弧时敲钟，每响一声反向。",
	"靠近花心，停火，再退开三米让蝶归巢。",
	"左镜会带动右镜。先后调节，让两针朝右。",
	"开火烧红后停火，冷却到金区压印。",
	"从蛹心向两侧开掘，分三处取样。"]
const Catalog=preload("res://game/core/catalog.gd")
var task:Dictionary={}
var current:Dictionary={}
var nodes:Array=[]


static func entries(s:Dictionary)->Array:
	var w:Dictionary=s.world
	if not w.get("journey",false):return []
	var first:bool=w.get("district",0)==0 and w.get("continent",{}).get("story",s.get("mode","story")=="story")
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(s.seed_id,w.get("district",0),31872))
	var order:=IDS.duplicate()
	var shafts:=WINCHES.duplicate() if first else [-100,-80,-60,-40,40,60,80,100]
	if not first:
		for j in range(7,0,-1):
			var k:=rng.randi_range(0,j)
			var home:int=shafts[j]
			shafts[j]=shafts[k]
			shafts[k]=home
			# Keep each pair inside its equipment tier. A new district may
			# move a lens sideways, never up to a starter drill's reach.
			if j<2 or j%2==0:continue
			k=rng.randi_range(j-1,j)
			var id:String=order[j]
			order[j]=order[k]
			order[k]=id
	var result:=[]
	var laws:Dictionary=Laws.profile(w.law_seed) if w.has("law_seed") else {}
	for j in 8:
		var id:String=order[j]
		var kind:=IDS.find(id)
		var prize:String=PRIZE[kind]
		var reward:String=Catalog.ITEMS[prize][0]+" ×"+str(AMOUNT[kind])
		var variant:=0 if first else rng.randi_range(0,7)
		var clue:String=CLUES[kind]
		var pick:int=NATIVES.find(id)
		var native:bool=not laws.is_empty() and pick in [laws["trait"],laws.other]
		if native:clue=METHODS[pick]
		elif variant&1 and kind==0:clue="护送灯雀回井口，不要开火惊动它。"
		elif variant&1 and kind==6:clue="护卵上升八米，勿喷气、受击或重摔。"
		if w.get("atlas",{}).get("crosscut",false):
			if id=="cargo":clue=L10n.t("沿冰桥取卵，回井上升八米。勿喷气或跌撞。" if variant&1 else "沿冰桥取卵，回井上升八米。勿开火或跌撞。")
			if id=="lens":clue=L10n.t("先转井口镜，再沿光轨调远镜。双针朝右。" if native else "先转井口镜，再沿光轨调远镜。双针朝上。")
		result.append({"id":id,"title":SPECIAL[pick] if native else TITLES[kind],"x":shafts[j],"y":DEPTHS[j],"shaft":shafts[j],
			"done":w.get("expeditions",{}).has(id),"clue":clue,"hint":clue+"  ·  "+reward,
			"kind":kind,"reward":reward,"prize":prize,"variant":variant,"native":native})
	return result


static func cell(item:Dictionary)->Vector2i:
	return Vector2i(item.x,item.y)


func setup(_d,save:Dictionary)->void:
	nodes=entries(Game.s)
	task={}
	current={}
	if save.is_empty():return
	for item in nodes:
		if not item.done and item.id==save.get("id",""):
			for key in ["age","hp","stage","heat","a","b","low"]:
				var n:Variant=save.get(key)
				if not (n is int or n is float) or not is_finite(n):return
			if save.stage not in [0,1,2] or save.a not in range(4) or save.b not in range(4):return
			if save.age<0 or save.heat<0 or save.heat>1:return
			if save.has("reach"):
				if not Game.s.world.get("atlas",{}).get("crosscut",false) or item.id not in ["cargo","lens"]:return
				if not save.reach is int or absi(save.reach)<4 or absi(save.reach)>Paths.MAX_RUN:return
				if save.stage>(1 if item.id=="cargo" else 0):return
			current=item
			task=save.duplicate(true)
			return


func _visible(d,p:Vector2i)->bool:
	if not d.surveyed(p):return false
	var k:int=p.x+d.cave.half_width+p.y*d.cave.width
	return k>=0 and k<d.sight.visible.size() and d.sight.visible[k]!=0


func _reachable(d,pos:Vector2i,click:Vector2,dist:float)->bool:
	var p:Vector2=d.center_of(pos)
	if click.is_finite() and click.distance_squared_to(p)>169:return false
	if d.actor.distance_squared_to(p)>dist*dist or not _visible(d,pos):return false
	if d.cave.solid(pos.x,pos.y):return false
	return d.fauna._visible(d.actor,p)


func _station(d,click:Vector2)->Dictionary:
	for item:Dictionary in nodes:
		if item.done:continue
		if _reachable(d,cell(item),click,33.0):return item
	return {}


func _begin(d,item:Dictionary)->void:
	current=item
	task={"id":item.id,"stage":0,"hp":d.hp,"low":d.actor.y,"age":0.,"heat":0.,
		"a":1+posmod(item.variant,3),"b":1+posmod(item.variant+1,3)}
	if item.native and item.id=="lens":
		task.a=2
		task.b=3
	if item.id in ["cargo","lens"] and Game.s.world.get("atlas",{}).get("crosscut",false):
		var width:=Paths.branch(d.cave,cell(item))
		if width:task.reach=width
	d.view.ring(d.center_of(cell(item)),Art.TINT[item.kind],27,.45)
	Sound.fx("seal")
	d.hint(item.title+"  ·  "+item.clue,3.1)


func _lose(d,reason:String)->void:
	current={}
	task={}
	d.hint(reason+"  ·  可原地重试",1.75)
	Sound.fx("deny")


func _stamp(d,p:Vector2)->void:
	task.stage+=1
	d.view.ring(p,Art.TINT[current.kind],22,.4)
	d.view.burst(p,Art.TINT[current.kind],10,35.)
	Sound.fx("bell")


func _finish(d)->void:
	var item:=current
	current={}
	task={}
	var book:Dictionary=Game.s.world.get_or_add("expeditions",{})
	if item.is_empty() or book.has(item.id):return
	book[item.id]=Game.s.day
	item.done=true
	d.view.ring(d.actor,Art.TINT[item.kind],46,.5)
	d.view.burst(d.actor,Art.TINT[item.kind],20,48.)
	d.hint(item.title+"  ·  已完成",2.2)
	d.award(item.prize,AMOUNT[item.kind],d.actor)
	Game.log_line(item.title+"  ·  "+item.reward)
	Sound.fx("win")


func fossil()->Vector2i:
	var side:=1 if current.variant%2==0 else -1
	return cell(current)+Vector2i(side*([1,-1,-2][task.stage] if current.native else task.stage+1),0)


func tone()->float:
	var speed:=1.9+.14*int(current.variant/2)
	var reverse:bool=bool(current.variant&1)
	if current.native and task.stage==1:reverse=not reverse
	return fposmod(task.age*speed*(-1 if reverse else 1),TAU)


func goal()->float:
	return fposmod((task.stage+1)*1.78+current.variant*.6,TAU)


func _answer(d,p:Vector2)->void:
	match task.id:
		"tune":
			if absf(angle_difference(tone(),goal()))<=.54:
				_stamp(d,p)
				if task.stage==3:_finish(d)
			else:
				task.stage=0
				Sound.fx("deny")
				d.hint("钟声散了  ·  金针与青弧相合时再敲",1.8)
		"forge":
			if current.native and task.stage==0:d.hint("先把炉心烧红",1.5)
			elif task.heat>=.58 and task.heat<=.88:_finish(d)
			else:
				d.hint("还需蓄热" if task.heat<.58 else "等它冷却到金区",1.4)
				Sound.fx("deny")
		"lens":
			if d.facing<0:
				task.a=(task.a+1)%4
				if current.native:task.b=(task.b+1)%4
			else:task.b=(task.b+1)%4
			Sound.fx("servo")
			var target:=1 if current.native else 0
			if task.a==target and task.b==target:_finish(d)
		_:d.hint(current.clue,1.65)


func remote()->Vector2i:
	return cell(current)+Vector2i(task.reach,0)


func _in_line(d)->bool:
	var at:=cell(current)
	for i in range(absi(task.reach)+1):
		if d.cave.solid(at.x+i*signi(task.reach),at.y):return false
	return true


func _operate(d,far:bool)->void:
	if task.id=="cargo":
		if not far or task.stage:
			d.hint(current.clue,2.)
			return
		task.low=d.actor.y
		task.hp=d.hp
		_stamp(d,d.center_of(remote()))
		d.hint(L10n.t("冰卵入舱，回井收绳"),1.6)
		return
	if far:task.b=(task.b+1)%4
	else:
		task.a=(task.a+1)%4
		if current.native:task.b=(task.b+1)%4
	d.view.ring(d.center_of(remote() if far else cell(current)),Art.TINT[current.kind],22,.4)
	Sound.fx("servo")
	var target:=1 if current.native else 0
	if task.a==target and task.b==target:
		if _in_line(d):_finish(d)
		else:d.hint(L10n.t("光路被挡住了，凿通镜廊"),1.8)


func use(d,pointer:=Vector2.INF)->bool:
	if nodes.is_empty() or d.recovering or d.hp<=0:return false
	if task.get("id")=="fossil" and _reachable(d,fossil(),pointer,36):
		_stamp(d,d.center_of(fossil()))
		if task.stage==3:_finish(d)
		return true
	if task.has("reach") and _reachable(d,remote(),pointer,25.):
		_operate(d,true)
		return true
	var item:=_station(d,pointer)
	if item.is_empty():return false
	if task.is_empty():_begin(d,item)
	elif task.id==item.id and task.has("reach"):_operate(d,false)
	elif task.id==item.id:_answer(d,d.center_of(cell(item)))
	else:return false
	return true


func tip(d,pointer:Vector2)->String:
	if nodes.is_empty():return ""
	if task.has("reach") and _visible(d,remote()) and pointer.distance_to(d.center_of(remote()))<=13:
		return current.title+"  ·  "+L10n.t("点击或按 E")+"\n"+current.clue
	if task.get("id")=="fossil":
		var spot:=fossil()
		if _visible(d,spot) and pointer.distance_to(d.center_of(spot))<=12:
			return "凿开琥珀" if d.cave.solid(spot.x,spot.y) else "骨片  ·  E 取样"
	for item:Dictionary in nodes:
		if item.done or pointer.distance_squared_to(d.center_of(cell(item)))>169:continue
		var p:=cell(item)
		if not _visible(d,p):continue
		if d.cave.solid(p.x,p.y):return "岩层里有微光  ·  凿开调查"
		var control:="点击或按 E"
		var branch:bool=Game.s.world.get("atlas",{}).get("crosscut",false)
		if item.id=="lens" and not branch:control+="，按朝向转镜"
		elif item.id=="rescue" or (item.id=="cargo" and not branch):control+="，按 W 收绳"
		elif item.id=="jet":control+="，按 F 喷气"
		return item.title+"  ·  "+control+"\n"+item.hint
	return ""


func tick(d,dt:float)->void:
	if task.is_empty() or d.recovering or d.hp<=0:return
	task.age+=dt
	var p:Vector2=d.center_of(cell(current))
	var delta:Vector2=d.actor-p
	if task.has("reach"):
		# Cancel only when the entire route is abandoned. The shaft,
		# outlying instrument and the return ascent all belong to one job.
		var edge:Vector2=d.center_of(remote())
		var nearest:=Geometry2D.get_closest_point_to_segment(d.actor,p,edge)
		if d.actor.distance_to(nearest)>220.:
			_lose(d,"离开了现场")
			return
		if task.id=="lens":
			var target:=1 if current.native else 0
			if task.a==target and task.b==target and _in_line(d):_finish(d)
			return
		if task.stage==0:return
	elif task.id not in ["rescue","cargo"] and delta.length_squared()>110*110:
		_lose(d,"离开了现场")
		return
	match task.id:
		"rescue":
			if current.variant&1 and d.firing>0:_lose(d,"灯雀受惊")
			elif d.actor.y<=1 and d.climbing:_finish(d)
		"cargo":
			var fracture:bool=d.suspended if current.variant&1 else d.firing>0
			task.low=minf(float(task.low),d.actor.y)
			if fracture or d.hp+.01<task.hp or d.actor.y-task.low>62:
				if task.has("reach"):
					task.stage=0
					d.view.burst(d.actor,Art.TINT[current.kind],14,41.)
					Sound.fx("deny")
					d.hint(L10n.t("冰卵碎裂，回冰巢重取"),1.8)
				else:_lose(d,"冰卵裂开了")
			elif delta.y<= -160 and (not task.has("reach") or absf(delta.x)<=27.):_finish(d)
		"pollinate":
			if d.firing>0 or d.drill_cell!=d.NONE:
				task.stage=0
				task.heat=0.
			elif task.stage==1:
				if delta.length()>=53:_finish(d)
			elif delta.length()<=31:
				task.heat=minf(1.,task.heat+dt*.8)
				if task.heat>=1.:
					if current.native:
						_stamp(d,p)
						d.hint("花心已开  ·  退开三米",2.0)
					else:_finish(d)
			else:task.heat=maxf(0.,task.heat-dt*.25)
		"forge":
			if d.firing>0 and delta.length()<40 and d.fauna._visible(d.actor,p):
				task.heat=minf(1.,task.heat+dt*3.1)
			else:task.heat=maxf(0.,task.heat-dt*.27)
			if task.heat>=.97 and not task.stage:_stamp(d,p)
		"jet":
			var y:float=-2.0*d.TILE*(task.stage+1)
			var exit:bool=task.stage==1 and current.native
			if exit:y=-d.TILE
			if absf(delta.x)>19 or absf(delta.y-y)>12:return
			if not d.fauna._visible(p,d.actor):return
			if exit:
				if d.suspended or d.vel.y<=0:return
			elif not d.suspended or d.vel.y>=0:return
			_stamp(d,d.actor)
			if task.stage>=2:_finish(d)


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if not nodes.is_empty():Art.paint(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if not task.is_empty():Art.foreground(self,d,c,cam,t)


func rail(d,drop:float)->float:
	if not task.has("reach"):return drop
	var p:Vector2=d.center_of(cell(current))
	var x:float=(d.actor.x-p.x)*signi(task.reach)
	if x< -8 or x>absi(task.reach)*d.TILE+8:return drop
	return Paths.rail(d,p,drop)


# Before the far end is uncovered, the player sees only the direction
# in which the exposed bridge runs and how to line up vertically.
func _along_bridge(d,hub:Vector2)->Vector2i:
	if _visible(d,remote()):return Paths.bearing(d.actor,d.center_of(remote()))
	return Vector2i(signi(task.reach),Paths.bearing(d.actor,hub).y)


func signal_view(d,goal_depth:int)->Dictionary:
	var id:="cargo" if goal_depth==107 else "lens"
	if Game.s.world.get("expeditions",{}).has(id):return {"done":true}
	if task.get("id")!=id:return {}
	var hub:=cell(current)
	var site:Vector2=d.center_of(hub)
	if id=="cargo":
		if not task.has("reach") or task.stage:
			var direction:=Paths.bearing(d.actor,site)
			direction.y=-1 if direction.x==0 else 0
			return {"phase":"carry","compass":direction}
		return {"phase":"nest","compass":_along_bridge(d,site),
			"use":_reachable(d,remote(),Vector2.INF,25.)}
	var target:=1 if current.native else 0
	var far:bool=task.has("reach") and task.a==target and task.b!=target
	var endpoint:=remote() if far else hub
	var bearing:=_along_bridge(d,site) if far else Paths.bearing(d.actor,site)
	var focus:=Vector2i(1 if far else -1,0) if task.has("reach") else Vector2i.ZERO
	return {"phase":"lens","compass":bearing,"stars":task.a+4*task.b+80*target,
		"use":_reachable(d,endpoint,Vector2.INF,25.),"aim":focus}
