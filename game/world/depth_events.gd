extends RefCounted
## A field event is attached to an actual tile. Only the current attempt lives
## in the dive. The chapter and prize are recorded once per site and district.
const IDS:=["rescue","tune","fossil","pollinate","forge","jet","cargo","lens"]
const TITLES:=["迷路的灯雀","听潮古钟","琥珀鱼龙","月翼传粉","熔心铸印","浮空籽","易碎的冰卵","星镜残片"]
const DEPTHS:=[28,56,92,134,184,238,294,344]
const WINCHES:=[10,-40,60,-60,0,100,-100,120]
const PRIZE:=["cap","crystal","crystal","spice","chip","eel","relic","chip"]
const AMOUNT:=[2,2,2,3,1,3,1,2]
const CLUES:=[
	"护送灯雀回井口，途中别直接返航。",
	"激活周边三座潮音机关印，点亮古钟共鸣。",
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
	"依序点亮三座潮音机关印，唤醒双铃共鸣。",
	"靠近花心，停火，再退开三米让蝶归巢。",
	"左镜会带动右镜。先后调节，让两针朝右。",
	"开火烧红后停火，冷却到金区压印。",
	"从蛹心向两侧开掘，分三处取样。"]
const Catalog=preload("res://game/core/catalog.gd")
const CARGO_SHELL_MAX:=3
const CARGO_SHELL_GRACE:=1.0
const CARGO_MIN_RUN:=17
const CARGO_MAX_RUN:=20
var task:Dictionary={}
var current:Dictionary={}
var nodes:Array=[]
var _fail_counts:Dictionary={}
var _last_reach:Dictionary={}


func _cargo_shell_cap()->int:
	return CARGO_SHELL_MAX+(1 if int(_fail_counts.get("cargo",0))>=2 else 0)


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
			"done":w.get("expeditions",{}).has(id),"clue":clue,"hint":clue+"   "+reward,
			"kind":kind,"reward":reward,"prize":prize,"variant":variant,"native":native})
	return result


static func cell(item:Dictionary)->Vector2i:
	return Vector2i(item.x,item.y)


static func tune_seals(item:Dictionary)->Array[Vector2i]:
	var origin:=cell(item)
	var flip:=-1 if bool(int(item.get("variant",0))&1) else 1
	return [
		origin+Vector2i(-2*flip,0),
		origin+Vector2i(2*flip,0),
		origin+Vector2i(0,-2)
	]


func next_tune_seal()->Vector2i:
	if current.is_empty() or task.get("id","")!="tune":return Vector2i.ZERO
	var seals:=tune_seals(current)
	var lit:Array=task.get("seals",[0,0,0])
	for i in seals.size():
		if i>=lit.size() or int(lit[i])==0:
			return seals[i]
	return seals[0]


static func _ensure_floor(cave,x:int,y:int)->void:
	if cave==null or absi(x)>cave.half_width or y<1 or y>=cave.depth:return
	if cave.solid(x,y):return
	var idx:int=y*cave.width+cave.half_width+x
	if cave._holes.has(str(idx)):return
	var cur:String=cave._grid[idx]
	if cur=="bedrock" or cur=="gate":return
	if cave.sites!=null and cave.sites.pieces.has(Vector2i(x,y)):return
	cave._grid[idx]="rock"
	if cave.volume!=null:cave.volume.place(idx)
	if cave.physics!=null:
		cave.physics.liquid.erase(idx)
		cave.physics.falling.erase(idx)
		cave.physics._awake.erase(idx)
		cave.physics.placed.erase(idx)
		cave.physics.mount[idx]=true
	cave._changed(idx)


func setup(d,save:Dictionary)->void:
	nodes=entries(Game.s)
	task={}
	current={}
	_fail_counts={}
	_last_reach={}
	if d!=null and d.cave!=null:
		for item in nodes:
			if item.done or int(item.kind)==5:continue
			if not d.cave.solid(int(item.x),int(item.y)+1):
				_ensure_floor(d.cave,int(item.x),int(item.y)+1)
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
			if task.has("reach"):
				_last_reach[item.id]=int(task.reach)
			if item.id=="cargo":
				if float(task.low)>200.0 or float(task.low)<0.0:
					task.low=0.0
				if task.has("reach"):
					var smax:int=clampi(int(task.get("shell_max",CARGO_SHELL_MAX)),1,6)
					task["shell_max"]=smax
					task["shell"]=clampi(int(task.get("shell",smax)),1,smax)
					task["grace"]=clampf(float(task.get("grace",0.0)),0.0,5.0)
			if item.id=="tune":
				var s_arr:Variant=task.get("seals",null)
				if not (s_arr is Array) or s_arr.size()!=3:
					task.seals=[0,0,0]
					for k in mini(3,int(task.stage)):
						task.seals[k]=1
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


func _cargo_remote_cell(d,item:Dictionary)->Vector2i:
	if item.is_empty() or item.id!="cargo" or not Game.s.world.get("atlas",{}).get("crosscut",false):
		return d.NONE
	var reach:int=int(_last_reach.get("cargo",0))
	if reach==0:
		reach=Paths.branch(d.cave,cell(item),CARGO_MIN_RUN,CARGO_MAX_RUN)
		if reach!=0:_last_reach["cargo"]=reach
	if reach==0:return d.NONE
	return cell(item)+Vector2i(reach,0)


func _begin(d,item:Dictionary,preset_reach:=0)->void:
	current=item
	task={"id":item.id,"stage":0,"hp":d.hp,"low":0.0,"age":0.,"heat":0.,
		"a":1+posmod(item.variant,3),"b":1+posmod(item.variant+1,3)}
	if item.id=="tune":
		task.seals=[0,0,0]
		# Resonate open the ancient shrine alcoves around the bell so all 3 mechanism seals are immediately clear!
		var origin:=cell(item)
		for seal in tune_seals(item):
			var mid:=Vector2i((origin.x+seal.x)/2,(origin.y+seal.y)/2)
			for spot in [mid,seal]:
				var k:String=d.cave.tile(spot.x,spot.y)
				if d.cave.solid(spot.x,spot.y) and k!="bedrock" and k!="gate":
					d.cave.dig(spot.x,spot.y)
		if d.has_method("sight_update"):d.sight_update()
		elif d.view:d.view.queue_redraw()
	if item.native and item.id=="lens":
		task.a=2
		task.b=3
	if item.id in ["cargo","lens"] and Game.s.world.get("atlas",{}).get("crosscut",false):
		var width:int=preset_reach if preset_reach!=0 else (Paths.branch(d.cave,cell(item),CARGO_MIN_RUN,CARGO_MAX_RUN) if item.id=="cargo" else Paths.branch(d.cave,cell(item)))
		if width:
			task.reach=width
			_last_reach[item.id]=width
			if item.id=="cargo":
				var smax:=_cargo_shell_cap()
				task["shell_max"]=smax
				task["shell"]=smax
				task["grace"]=0.0
	d.view.ring(d.center_of(cell(item)),Art.TINT[item.kind],27,.45)
	Sound.fx("seal")
	if item.id=="cargo" and not task.has("reach") and int(_fail_counts.get("cargo",0))>=2:
		d.hint("已稳固冰卵护托 · 再次尝试更不易碎裂",3.1)
	else:
		d.hint(item.title+"   "+item.clue,3.1)


func _lose(d,reason:String)->void:
	if not task.is_empty():
		var failed_id:=str(task.get("id",""))
		if not failed_id.is_empty():
			_fail_counts[failed_id]=int(_fail_counts.get(failed_id,0))+1
	current={}
	task={}
	d.hint(reason+" · 可原地按 E 再次挑战",2.4)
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


func _trigger_tune_seal(d,idx:int,seal:Vector2i)->void:
	var lit:Array=task.get("seals",[0,0,0])
	if lit.size()<3:lit=[0,0,0]
	if int(lit[idx])!=0:return
	if current.native:
		# Native variant: harmonic sequence I -> II -> III (gentle hint, never resets progress!)
		var expected:=0
		for k in 3:
			if int(lit[k])==0:
				expected=k
				break
		if idx!=expected:
			Sound.fx("deny")
			d.hint("请先点亮第 %d 座潮音机关印" % (expected+1),1.6)
			return
	lit[idx]=1
	task.seals=lit
	_stamp(d,d.center_of(seal))
	var rem:=3-int(task.stage)
	if rem<=0:
		_finish(d)
	else:
		d.hint("机关共鸣 %d / 3   还剩 %d 座潮音机关印" % [int(task.stage),rem],1.8)


func _answer(d,p:Vector2)->void:
	match task.id:
		"tune":
			# Pressing E on the central bell pulses guidance along conduits toward remaining seals (no penalty!)
			var rem:=3-int(task.stage)
			d.view.ring(p,Art.TINT[current.kind],30,.42)
			Sound.fx("seal")
			d.hint("还需激活周边 %d 座潮音机关印（靠近按 E 或点击）" % maxi(1,rem),2.0)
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
		var smax:=_cargo_shell_cap()
		task.low=0.0
		task.hp=d.hp
		task["shell_max"]=smax
		task["shell"]=smax
		task["grace"]=0.0
		_stamp(d,d.center_of(remote()))
		if int(_fail_counts.get("cargo",0))>=2:
			d.hint(L10n.t("已稳固冰卵护托 · 再次尝试更不易碎裂"),2.8)
		else:
			d.hint(L10n.t("冰卵入舱，回井上浮"),1.6)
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
	if task.get("id")=="tune":
		var seals:=tune_seals(current)
		var lit:Array=task.get("seals",[0,0,0])
		var bell_d:float=d.actor.distance_to(d.center_of(cell(current)))
		for i in seals.size():
			if i<lit.size() and int(lit[i])!=0:continue
			if _reachable(d,seals[i],pointer,32.0):
				var seal_d:float=d.actor.distance_to(d.center_of(seals[i]))
				if pointer.is_finite() or seal_d<bell_d:
					_trigger_tune_seal(d,i,seals[i])
					return true
	if task.get("id")=="fossil" and _reachable(d,fossil(),pointer,36):
		_stamp(d,d.center_of(fossil()))
		if task.stage==3:_finish(d)
		return true
	if task.has("reach") and _reachable(d,remote(),pointer,25.):
		_operate(d,true)
		return true
	var item:=_station(d,pointer)
	if item.is_empty():
		if task.is_empty() and Game.s.world.get("atlas",{}).get("crosscut",false):
			for cand:Dictionary in nodes:
				if cand.done or cand.id!="cargo":continue
				var nest:=_cargo_remote_cell(d,cand)
				if nest!=d.NONE and _reachable(d,nest,pointer,33.0):
					_begin(d,cand,int(_last_reach.get("cargo",0)))
					if task.has("reach"):_operate(d,true)
					return true
		return false
	if task.is_empty():_begin(d,item)
	elif task.id==item.id and task.has("reach"):_operate(d,false)
	elif task.id==item.id:_answer(d,d.center_of(cell(item)))
	else:return false
	return true


func tip(d,pointer:Vector2)->String:
	if nodes.is_empty():return ""
	if task.get("id")=="tune":
		var seals:=tune_seals(current)
		var lit:Array=task.get("seals",[0,0,0])
		for i in seals.size():
			var sc:Vector2i=seals[i]
			if _visible(d,sc) and pointer.distance_to(d.center_of(sc))<=14:
				if i<lit.size() and int(lit[i])!=0:return "潮音机关印 %d   已共鸣" % (i+1)
				return "潮音机关印 %d   靠近按 E 或点击激活" % (i+1)
	if task.has("reach") and _visible(d,remote()) and pointer.distance_to(d.center_of(remote()))<=13:
		return current.title+"   "+L10n.t("点击或按 E")+"\n"+current.clue
	if task.is_empty() and Game.s.world.get("atlas",{}).get("crosscut",false):
		for cand:Dictionary in nodes:
			if cand.done or cand.id!="cargo":continue
			var nest:=_cargo_remote_cell(d,cand)
			if nest!=d.NONE and _visible(d,nest) and pointer.distance_to(d.center_of(nest))<=13:
				return cand.title+"   "+L10n.t("点击或按 E")+"\n"+cand.clue
	if task.get("id")=="fossil":
		var spot:=fossil()
		if _visible(d,spot) and pointer.distance_to(d.center_of(spot))<=12:
			return "凿开琥珀" if d.cave.solid(spot.x,spot.y) else "骨片   E 取样"
	for item:Dictionary in nodes:
		if item.done or pointer.distance_squared_to(d.center_of(cell(item)))>169:continue
		var p:=cell(item)
		if not _visible(d,p):continue
		if d.cave.solid(p.x,p.y):return "岩层里有微光   凿开调查"
		var control:="点击或按 E"
		var branch:bool=Game.s.world.get("atlas",{}).get("crosscut",false)
		if item.id=="lens" and not branch:control+="，按朝向转镜"
		elif item.id=="rescue" or (item.id=="cargo" and not branch):control+="，按 W 喷气上升"
		elif item.id=="jet":control+="，按 W 喷气"
		return item.title+"   "+control+"\n"+item.hint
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
		var leash:=280.0 if task.id=="cargo" else 220.0
		if d.actor.distance_to(nearest)>leash:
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
			elif d.actor.y<=1 and (d.climbing or d.suspended or d.grounded):_finish(d)
		"cargo":
			var fracture:bool=d.suspended if current.variant&1 else d.firing>0
			var drop_margin:=100.0 if int(_fail_counts.get("cargo",0))>=2 else 76.0
			var heavy_fall:=false
			if d.suspended or d.rope.taut or d.wet() or d.climbing:
				task.low=0.0
			elif not d.grounded:
				task.low=maxf(float(task.low),float(d.fall_distance))
			else:
				heavy_fall=float(task.low)>drop_margin
				task.low=0.0
			if d.hp>float(task.hp):task.hp=d.hp
			var hit_dmg:bool=d.hp+.01<float(task.hp)
			var shock:bool=fracture or hit_dmg or heavy_fall
			if task.has("reach"):
				var grace:=maxf(0.0,float(task.get("grace",0.0))-dt)
				task["grace"]=grace
				if grace>0.0:
					task.hp=d.hp
				elif shock:
					var smax:int=int(task.get("shell_max",_cargo_shell_cap()))
					var left:int=int(task.get("shell",smax))-1
					task.hp=d.hp
					task.low=0.0
					if left>0:
						task["shell"]=left
						task["grace"]=CARGO_SHELL_GRACE
						d.view.burst(d.actor,Art.TINT[current.kind],8,28.)
						Sound.fx("break")
						d.hint("%s (%d/%d)" % [L10n.t("冰卵护壳受损"),left,smax],1.9)
					else:
						_fail_counts["cargo"]=int(_fail_counts.get("cargo",0))+1
						var next_max:=_cargo_shell_cap()
						task.stage=0
						task["shell_max"]=next_max
						task["shell"]=next_max
						task["grace"]=0.0
						d.view.burst(d.actor,Art.TINT[current.kind],14,41.)
						Sound.fx("deny")
						d.hint(L10n.t("冰卵碎裂 · 回到冰巢可无限次重取挑战"),2.4)
				if task.stage>0 and delta.y<= -160.0 and absf(delta.x)<=44.0:
					_finish(d)
			else:
				if shock:_lose(d,"冰卵裂开了")
				elif delta.y<= -160.0:_finish(d)
		"pollinate":
			if d.firing>0 or d.drill_cell!=d.NONE:
				if task.stage>0 or float(task.heat)>0.15:
					_fail_counts["pollinate"]=int(_fail_counts.get("pollinate",0))+1
					d.hint("月翼受惊 · 停火即可重新吸引",1.8)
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
