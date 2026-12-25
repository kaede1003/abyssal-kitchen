extends RefCounted
## Each incident spans a physically excavated stretch of one real cable
## shaft. Completed missions travel with the planet's atlas, not the rig.
const Art=preload("res://game/world/abyss_trials_art.gd")
const Districts=preload("res://game/core/districts.gd")
const Cave=preload("res://game/world/caverns.gd")
const Catalog=preload("res://game/core/catalog.gd")
const IDS:=["bellows","skiff","seam","whale"]
const PORTS:=[1,5,11,20]
const X:=[40,-80,60,-100]
const Y:=[61,80,127,179]
const TITLES:=["逆潮泵井","驳船拦截","断层缝针","鲸落航道"]
const HINTS:=[
	"按住 W 喷气穿过青阀，下落穿过金阀。第二次上行继续用喷气给涡轮增压。再打开两侧泄压阀。",
	"移入光圈，沿虚线用脉冲枪射爆红雷。上下交替，再搜救两舱货物。",
	"在井道两侧寻找金楔。移动到同一高度，朝楔子水平钻进。顺着裂纹找三枚缝合芯。",
	"沿井道护送幼鲸上浮。紫色水母带调暗引路灯，青色藻带开灯，沿途停火，寻找两处鲸歌珊瑚。"]
const NOTES:=[
	"井底的积水退去。远岸渡口又响起了汽笛。",
	"驳船卸下最后一批补给。船上只剩一封寄给主厨的信。",
	"两岸的断层合拢了。岩纹里，是远古航行者的回声。",
	"小鲸最后一次绕过你的灯，向海面游去。"]
const PRIZES:=["chip","pearls","relic","cinder"]
const AMOUNT:=[2,2,2,3]
const ICONS:=["oxygen","pulse","drill","moon"]
const HUB:=[4,3,4,4]
const BRANCHES:=[2,2,3,2]
const STAGES:=[6,5,7,6]
const TERMINALS:=["泄压阀","货舱","缝合芯","鲸歌珊瑚"]
const BELLOWS:=[4,1,5,0]
const SHOTS:=[0,4,1]
const MINES:=[3,1,4]
const WEDGES:=[0,3,6,2]
const WAVES:=[3,7,11,16]
var task:Dictionary={}
var current:Dictionary={}
var anchor:=Vector2.ZERO


static func manifest(s:Dictionary)->Array:
	if not s.get("world",{}).get("journey",false) or not s.world.has("atlas"):return []
	var rows:=[]
	var local:bool=s.world.atlas.get("required",false)
	for i in IDS.size():
		var roll:=posmod(hash(Vector3i(s.seed_id,i,3795)),65536)
		var port:int=PORTS[i] if local else [1,5,10,17][i]+roll%[4,4,6,7][i]
		var x:int=X[i] if local else [40,-40,60,-60,80,-80,100,-100][(roll>>3)%8]
		var size:=Cave.dimensions(Districts.seed_for(s,port),false)
		var y:=mini(Y[i],size.y-5)
		var reward:String=Catalog.ITEMS[PRIZES[i]][0]+" ×"+str(AMOUNT[i])
		rows.append({"id":IDS[i],"port":port,"x":x,"y":y,"title":TITLES[i],"hint":HINTS[i],
			"prize":PRIZES[i],"amount":AMOUNT[i],"reward":reward,"note":NOTES[i],"icon":ICONS[i],
			"kind":i,"variant":0 if local else (roll>>8)%4,"done":s.world.atlas.get("trials",{}).has(IDS[i])})
	return rows


static func valid(s:Dictionary)->bool:
	var atlas:Variant=s.world.get("atlas",{})
	if not atlas is Dictionary or not atlas.get("trials",{}) is Dictionary:return false
	for id in atlas.get("trials",{}):
		var day:Variant=atlas.trials[id]
		if id not in IDS or not day is int or day<1 or day>s.day:return false
	var save:Variant=s.dive.get("trials",{})
	if not save is Dictionary:return false
	if save.is_empty():return true
	if s.phase!="dive" or not save.get("stage") is int or not save.get("dim") is bool or not save.get("returning") is bool:return false
	for key in ["charge","age"]:
		var number:Variant=save.get(key)
		if not (number is int or number is float) or not is_finite(number) or number<0:return false
	for item in manifest(s):
		if item.port!=s.world.get("district") or item.done or save.get("id")!=item.id:continue
		var end:int=STAGES[item.kind]
		if not save.get("branches") is Array or save.branches.size()!=BRANCHES[item.kind]:return false
		for branch in save.branches:
			if not branch is Array or branch.size()!=2 or not branch[0] is int or not branch[1] is int:return false
			if absi(branch[0])>10 or branch[1] not in range(32):return false
		if not save.get("armed") is bool or (save.armed and (item.id!="skiff" or save.stage<3 or save.returning)):return false
		if save.stage<0 or save.stage>end or save.returning!=(save.stage==end):return false
		if save.charge>=1 or (save.charge!=0 and (item.id!="seam" or save.stage>=HUB[item.kind])):return false
		return not save.dim or item.id=="whale"
	return false


func setup(d,save:Dictionary)->void:
	task={}
	current={}
	for item in manifest(Game.s):
		if not item.done and item.port==Game.s.world.district:
			current=item
			anchor=d.center_of(Vector2i(item.x,item.y))
			if save.get("id")==item.id:task=save.duplicate(true)
			break


func packed()->Dictionary:
	return task.duplicate(true)


func land(game,dead:bool)->void:
	if dead or task.is_empty() or not task.returning or current.is_empty():return
	var s:Dictionary=game.s
	if s.phase!="dive" or s.world.district!=current.port or task.stage!=STAGES[current.kind]:return
	var record:Dictionary=s.world.atlas.get_or_add("trials",{})
	if record.has(current.id):return
	record[current.id]=s.day
	game.give(current.prize,current.amount)
	game.log_line(current.title+"  ·  "+current.note)
	game.notice(current.title+"  ·  "+current.reward)
	task={}
	current={}


func active()->bool:
	return not task.is_empty() and not task.returning


func _seen(d,p:Vector2)->bool:
	var cell:Vector2i=d.tile_at(p)
	if not d.surveyed(cell) or d.cave.solid(cell.x,cell.y):return false
	var k:int=cell.y*d.cave.width+cell.x+d.cave.half_width
	return k>=0 and k<d.sight.visible.size() and d.sight.visible[k]!=0


func _in_range(d,p:Vector2,r:float)->bool:
	return d.actor.distance_squared_to(p)<=r*r and _seen(d,p) and d.fauna._visible(d.actor,p)


func outlying()->bool:
	return active() and task.stage>=HUB[current.kind]


# Follow the strata already generated on this planet. Prefer mineral seams
# with a walkable floor, never cut through vaults or replace site objects.
# A player may have mined out the original wall, so choose on activation,
# then save the exact cells even if drilling changes their support.
func _branches(d)->Array:
	var route:=[]
	var bias:=1 if current.variant%2==0 else -1
	for branch in BRANCHES[current.kind]:
		var side_:int=bias*(1 if branch%2==0 else -1)
		var base:int=[0,2,2,15][current.kind]+branch*4
		var best:=[0,base+3]
		var best_score:=-INF
		for offset in 4:
			var y:int=current.y-base-offset
			if d.cave.solid(current.x,y):continue
			var score:=0.
			for k in range(1,8):
				var x:int=current.x+side_*k
				var tile:String=d.cave.tile(x,y)
				if tile.begins_with("site_") or tile in ["gate","lava","sand"]:break
				if d.cave.solid(x,y) and d.cave.hardness(x,y)<0:break
				score+=1.6 if d.cave.solid(x,y+1) else -.8
				if d.cave.solid(x,y):score+=.83
				if tile in Cave.DEPOSITS:score+=1.6
				if k>=5 or (k>=3 and best[0]==0):
					if score>best_score or (k>=5 and absi(best[0])<5):
						best=[side_*k,base+offset]
						best_score=score
		route.append(best)
	return route


func marker()->Vector2:
	if not active():return anchor
	if outlying():
		var branch:Array=task.branches[task.stage-HUB[current.kind]]
		return anchor+Vector2(branch[0],-branch[1])*Cave.TILE
	var height:int
	match current.id:
		"bellows":
			height=BELLOWS[task.stage]
			if task.stage==0:height+=current.variant%2
		"skiff":height=SHOTS[task.stage]
		"seam":height=WEDGES[task.stage]
		"whale":height=WAVES[task.stage]+current.variant
	return anchor+Vector2.UP*height*Cave.TILE


func side()->int:
	return 1 if (task.stage+current.variant)%2==0 else -1


func dark()->bool:
	return (task.stage+current.variant)%2==0


func mine()->Vector2:
	return anchor+Vector2.UP*MINES[task.stage]*Cave.TILE+Vector2.RIGHT*(4.*sin(task.age*2.7+current.variant))


func prompt()->String:
	if task.is_empty():return HINTS[current.kind]
	if task.returning:return "已完成  ·  平安返航后交付"
	if outlying():
		var offset:Array=task.branches[task.stage-HUB[current.kind]]
		var x:int=current.x+offset[0]
		var locator:String=("东" if x>0 else "西")+str(absi(x))+"  ·  "+str(current.y-offset[1])+" 米"
		var caption:String=TERMINALS[current.kind]
		if task.armed:caption="击破护舱雷"
		if current.id=="whale":caption+=" · 低照" if dark() else " · 明灯"
		return caption+"  ·  "+locator
	match current.id:
		"bellows":return ["喷气穿青阀","下落穿金阀","喷气增压穿青阀","回落至泵井"][task.stage]
		"skiff":return "光圈内向下射击" if task.stage==1 else "光圈内向上射击"
		"seam":return "向右钻入金楔" if side()==1 else "向左钻入金楔"
		"whale":return "紫潮  ·  引路灯调暗" if dark() else "青藻  ·  引路灯调亮"
	return ""


func _control()->String:
	match current.id:
		"bellows":return "W 喷气上升  ·  空格跳跃"
		"skiff":return "右键瞄准射击  ·  使用主射法"
		"seam":return "按住左键对准金楔"
		"whale":return "L 切换引路灯  ·  W 喷气上升"
	return ""


func _open_branch(d)->bool:
	var spot:=marker()
	if not _in_range(d,spot,27.):return false
	if task.armed:
		d.hint("先向护舱雷直射",1.2)
	elif current.id=="whale" and task.dim!=dark():
		d.hint("引路灯太亮" if dark() else "打开引路灯",1.3)
	else:_pass(d,spot)
	return true


func tip(d,pointer:Vector2)->String:
	if outlying() and pointer.distance_to(marker())<16:
		if _seen(d,marker()):return prompt()+"\n"+("直射破雷" if task.armed else "E 接通")
		if d.surveyed(d.tile_at(marker())):return prompt()+"\n凿开岩壁"
	if current.is_empty():return ""
	if pointer.distance_to(anchor)<15 and _seen(d,anchor):
		return current.title+"  ·  "+("E 接通" if task.is_empty() else prompt())+"\n"+HINTS[current.kind]+"\n"+_control()
	if active() and pointer.distance_to(marker())<19 and _seen(d,marker()):return prompt()+"\n"+_control()
	return ""


func use(d,pointer:=Vector2.INF)->bool:
	if current.is_empty() or d.hp<=0 or d.recovering:return false
	if outlying() and (not pointer.is_finite() or pointer.distance_to(marker())<16):
		return _open_branch(d)
	if not task.is_empty():return false
	if pointer.is_finite() and pointer.distance_to(anchor)>16:return false
	if not _in_range(d,anchor,25.):return false
	task={"id":current.id,"stage":0,"age":0.,"charge":0.,"dim":false,"returning":false,"branches":_branches(d),"armed":false}
	d.view.ring(anchor,Art.TINT[current.kind],40,.43)
	d.hint(current.title+"  ·  "+prompt(),2.3)
	Sound.fx("seal")
	return true


func _fail(d,reason:String)->void:
	task={}
	d.hint(reason+"  ·  回到"+current.title+"重试",2.2)
	Sound.fx("deny")


func _pass(d,p:Vector2)->void:
	task.stage+=1
	task.charge=0.
	task.returning=task.stage==STAGES[current.kind]
	task.armed=outlying() and current.id=="skiff"
	var tint:Color=Art.TINT[current.kind]
	d.view.ring(p,tint,45 if task.returning else 26,.44)
	d.view.burst(p,tint,25 if task.returning else 12,46)
	Sound.fx("win" if task.returning else "bell")
	d.hint(current.title+"  ·  "+prompt(),2.6 if task.returning else 1.4)


func on_shot(d,direction:Vector2)->void:
	if not active() or current.id!="skiff":return
	if outlying():
		if not task.armed:return
	elif not _in_range(d,marker(),20.):return
	var stats:Dictionary=d.weapon_stats()
	if d.projectiles.modes.has(stats.id):
		d.hint("红雷需要直射，切回主射法",1.6)
		return
	var p:=marker() if outlying() else mine()
	if not _in_range(d,p,stats.reach):return
	# Project the discharge onto a six-pixel mine. A fixed angle alone
	# would let distant shots pass several sprite-widths beside the target.
	var vector:Vector2=p-d.actor
	if vector.dot(direction)<0 or absf(vector.cross(direction))>6.:return
	d.view.beam(d.actor,p,Art.TINT[1],1.8,.17)
	if outlying():
		task.armed=false
		d.view.burst(p,Art.CORAL,20,63.)
		Sound.fx("break")
		d.hint("货舱脱险  ·  靠近回收",1.5)
	else:_pass(d,p)


func on_drill(d,aim:Vector2,dt:float)->void:
	if not active() or current.id!="seam" or outlying():return
	var p:=marker()
	if not _in_range(d,p,16.) or aim.x*side()<.86:return
	if (d.actor.x-p.x)*side()>8.:return
	# The cutting head on the side of the shaft remains interactive if
	# the rock behind it has already been dug out on a previous visit.
	task.charge+=dt*(5.+Game.attr("drill"))
	if task.charge>=1.:_pass(d,p+Vector2.RIGHT*side()*9.)


func lamp(d)->void:
	if not active() or current.id!="whale":return
	task.dim=not task.dim
	d.view.ring(d.actor,Art.TINT[3],14 if task.dim else 24,.24)
	Sound.fx("click")


func tick(d,dt:float)->void:
	if not active() or d.hp<=0 or d.recovering:return
	task.age+=dt
	if absf(d.actor.x-anchor.x)>245 or d.actor.y>anchor.y+150 or d.actor.y<anchor.y-(660 if current.id=="whale" else 380):
		_fail(d,"离开现场")
		return
	if outlying():
		if current.id=="whale" and d.firing>0:_fail(d,"幼鲸受惊")
		elif task.armed and _in_range(d,marker(),13.):d.hurt(8.,marker(),"护舱雷")
		return
	if current.id=="bellows":
		if not _in_range(d,marker(),17.):return
		match task.stage:
			0:if d.climbing or (d.suspended and d.vel.y<0) or d.vel.y< -12.:_pass(d,marker())
			2:if d.suspended and d.vel.y<0:_pass(d,marker())
			_:if not d.climbing and d.vel.y>16:_pass(d,marker())
	elif current.id=="whale":
		if d.firing>0:
			_fail(d,"幼鲸受惊")
			return
		if d.actor.y>marker().y+5:return
		if task.dim!=dark() or absf(d.actor.x-anchor.x)>17:
			_fail(d,"错过引路光")
		elif _in_range(d,marker(),15.):_pass(d,marker())


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if not current.is_empty():Art.paint(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if active():Art.foreground(self,d,c,cam,t)
