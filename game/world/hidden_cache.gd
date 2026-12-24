extends RefCounted
## Once per district, a buried trail starts at a real winch and runs along a
## seam. Its four signs never change terrain, solved rooms or creature slots.
const Catalog=preload("res://game/core/catalog.gd")
const Art=preload("res://game/world/depth_event_art.gd")
enum { LIFT, PULL, STRIKE, TURN }
const DEPTHS:=[22,42,60,74,88,100,112,124,140,152,166,178,192,206,220,234,248,266,282,298,312,326,342,356]
# These are recovered notes, one per harbour. A second landing never
# randomises an already read note. The paired field signals still vary.
const LETTERS:=[
	["迟到的饭盒","饭盒底刻着两只小脚印。原来第一位客人是跳豆雀。"],
	["小灯匠的帽檐","红帽檐补了六次。第七次换成了矿灯，再也不怕走错夜路。"],
	["沙燕寄盐","盐粒裹在翅羽里。抖一抖，今天的汤就有了海的味道。"],
	["碎掉的音叉","旧矿工用它敲碗。哪一只碗的回音最长，哪一只留给守夜人。"],
	["苔毯下的银匙","一根细藤缠着汤匙。它也跟着学会了搅拌。"],
	["空舱浮签","潮水把菜单泡掉了，只留下一行字。鱼汤要多放葱。"],
	["风声收据","纸背画了一面风帆。那年风太大，一篮面包飞过了山。"],
	["霜糖印模","印模是小蹄子的形状。冻原兽闻到糖味，排着队来认领。"],
	["鲸骨笛","吹响第一声，洞顶就落了雨。第二声，水里有人回应。"],
	["红木年轮","两把匙共用一根木柄。树还活着的时候就长成了这样。"],
	["蘑菇驿站","夜班的萤虫把蘑菇当路灯。运菜的车跟着它走。"],
	["灰烬中的铜哨","矿道打通那天，没人听见庆祝的哨声。大家都在喝汤。"],
	["蓝烟茶罐","罐盖上粘着一片滤网。开盖前，先让雾散一会。"],
	["老船票","纸上有三个孔，换过两次船。最后一次进了船上的厨房。"],
	["火花石臼","沿着石臼磨了一圈。辛香料和火星一起飞起来。"],
	["月面煎锅","锅底打了一个补丁。从舷窗望去，正好和月亮重叠。"],
	["绳结家书","水洗走了墨水。母亲用七个绳结记下一周的食谱。"],
	["钴蓝搪瓷杯","孩子们轮流把耳朵贴在杯口，听蓝晶深处的潮汐。"],
	["雾中药匣","药方写在糖纸上。最后一行叮嘱，别让病人空腹。"],
	["倒挂的餐钟","齿轮都反着转，开饭的钟却一直很准。"],
	["琥珀种子","种子在透明树脂里睡了一千年。剥开后露出一颗新芽。"],
	["熄火的炉钩","曾在熔岩上烤面包的铁钩，如今只用来挂一双小手套。"],
	["灯塔账页","最后一笔收入是一颗霜糖。离港的小船换走了一锅热粥。"],
	["流星接风宴","一张从未寄出的请柬。背面写着，无论几点回来，都有热饭。"]]
const METHODS:=["贴近浮种，喷气升起","靠近缆结，收绳拉紧","向鸣晶挥刀或开火","走到照影旁，朝来路回头"]
const SIGNS:=["D116","A013","O028","C002"]
const TINT:=[Color("78efb9"),Color("7bd7ff"),Color("ffc47a"),Color("caa7ff")]
const GOLD:=Color("ffd281")
var task:Dictionary={}
var row:Dictionary={}
var start:=Vector2i.ZERO

static func _supply(distance:int)->Dictionary:
	# Replacement value grows with the planned trip (depth plus crosscut),
	# not time spent or repeated drills. No elites, seals or gem grants.
	if distance<68:return {"ore":1,"stone":2}
	if distance<120:return {"ore":2,"crystal":1}
	if distance<160:return {"ore":2,"crystal":2}
	if distance<240:return {"chip":1,"crystal":2}
	if distance<284:return {"chip":2,"crystal":1}
	if distance<336:return {"chip":2,"relic":1}
	return {"chip":3,"relic":1}

static func entry(s:Dictionary)->Dictionary:
	var w:Dictionary=s.world
	if not w.get("journey",false) or not w.has("atlas"):return {}
	var port:int=w.district
	var roll:=RandomNumberGenerator.new()
	roll.seed=hash(Vector3i(s.seed_id,port,29143))
	# Story difficulty follows harbour unlocks. Endless routes mix bands
	# within each group, keeping an immediately accessible first outing.
	var depth:int=DEPTHS[port]
	if w.has("law_seed") and port:
		var lower:=1 if port<8 else (8 if port<16 else 16)
		depth=DEPTHS[lower+posmod(port-lower+s.seed_id,8-int(lower==1))]
	var well:int=roll.randi_range(2,4)*20*(1 if roll.randf()<.5 else -1)
	# Keep the active escape capsule or pumping station unambiguous.
	if port in [0,1,2,5,9,11,20,23]:well=well/absi(well)*60 if absi(well)!=60 else 40
	if port==11:well=-60
	var first:int=posmod(w.theme+port+roll.randi_range(0,3),4)
	var second:=posmod(first+roll.randi_range(1,3),4)
	var span:=roll.randi_range(9,11) if not port else roll.randi_range(12,16)+int(depth/14)
	var reward:=_supply(depth+span)
	var words:PackedStringArray=[]
	for k in reward:words.append(Catalog.ITEMS[k][0]+" ×"+str(reward[k]))
	var done:bool=w.atlas.get("hidden_caches",{}).has(str(port))
	var title:String=LETTERS[port][0]
	return {"id":"cache/"+str(port),"title":title,"icon":"relic","port":port,"x":well,"y":depth,"done":done,
		"steps":[first,second],"span":span,"max_y":depth+2,"reach":depth+span+4,"goods":reward,"reward":"  ".join(words),
		"hint":"触碰金罗盘，横穿岩层。"+METHODS[first]+"，再"+METHODS[second]+"。",
		"note":LETTERS[port][1]}

static func valid(s:Dictionary)->bool:
	var marks:Variant=s.world.get("atlas",{}).get("hidden_caches",{})
	if not marks is Dictionary:return false
	for id in marks:
		if not id is String or not id.is_valid_int() or str(int(id))!=id or int(id) not in range(24):return false
		if not marks[id] is int or marks[id]<1:return false
	var save:Variant=s.dive.get("hidden",{})
	if not save is Dictionary:return false
	if save.is_empty():return true
	if s.phase!="dive":return false
	var info:=entry(s)
	if info.is_empty() or info.done or not save.get("id") is String or save.id!=info.id:return false
	if not save.get("seed") is int or save.seed!=s.seed_id:return false
	for field in ["step","span","slope","side"]:
		if not save.get(field) is int:return false
	return save.step in range(1,5) and save.side in [-1,1] and save.slope in [-1,0,1,2] and save.span>=9 and save.span<=info.span

func setup(_d,save:Dictionary)->void:
	task=save.duplicate()
	row=entry(Game.s)
	if not row.is_empty():start=Vector2i(row.x,row.y)

func packed()->Dictionary:
	return task.duplicate()

static func mark(origin:Vector2i,path:Dictionary,index:int)->Vector2i:
	if not index:return origin
	var dx:=roundi(index*path.span/3.0)
	return origin+Vector2i(path.side*dx,roundi(index*path.slope/3.0))

func target()->Vector2i:
	return mark(start,task,mini(3,task.get("step",0)))

# Prefer natural side passages, exposed veins and abandoned masonry. Do not
# claim a path through an iron door, a solid vault, or a stationary mechanism.
# Summing costs here only when activated keeps idle districts inexpensive.
static func plan(cave,info:Dictionary)->Dictionary:
	var origin:=Vector2i(info.x,info.y)
	var score:=INF
	var result:={}
	for side in [-1,1]:
		for slope in [0,1,-1,2]:
			var path:={"side":side,"slope":slope}
			var cost:float=0.
			for j in range(1,info.span+1):
				var x:int=origin.x+side*j
				if absi(x)>cave.half_width-3:break
				for v in range(mini(0,slope),maxi(0,slope)+1):
					var y:int=origin.y+v
					var tile:String=cave.tile(x,y)
					if tile=="gate" or (cave.solid(x,y) and cave.hardness(x,y)<0.):cost=INF
					elif tile in ["lava","swamp","sand"]:cost+=4.
					elif tile.begins_with("site_"):cost+=2.
					elif tile!="air":cost+=.32
				if not is_finite(cost):break
				if j<9:continue
				var rank:float=cost+(info.span-j)*2.8
				if rank>=score+5:continue
				path.span=j
				for index in range(1,4):
					var p:=mark(origin,path,index)
					if cave.sites.pieces.has(p):rank=INF
					if cave.tile(p.x,p.y) in ["lava","swamp"]:rank+=8.
					if cave.solid(p.x,p.y):rank+=.8
					if cave.solid(p.x,p.y+1):rank-=.6
				var last:=mark(origin,path,3)
				for delta in [Vector2i.DOWN,Vector2i.UP,Vector2i(side,0)]:
					var n:Vector2i=last+delta
					if cave.sites.pieces.has(n) or cave.tile(n.x,n.y) in ["ore","crystal","relic","chip"]:rank-=1.
				if rank<score:
					result=path.duplicate()
					score=rank
	return result

func _seen(d,p:Vector2i)->bool:
	if not d.surveyed(p):return false
	var i:int=p.y*d.cave.width+p.x+d.cave.half_width
	return i>=0 and i<d.sight.visible.size() and d.sight.visible[i]!=0

func _close(d,p:Vector2i,r:float)->bool:
	if d.field_kit and not d.field_kit.allows(d,p,true):return false
	var point:Vector2=d.center_of(p)
	return d.actor.distance_squared_to(point)<=r*r and _seen(d,p) and not d.cave.solid(p.x,p.y) and d.fauna._visible(d.actor,point)

func _action()->String:
	if task.is_empty():return "E 追踪旧矿工的遗藏"
	if task.step==4:return "遗藏封装完毕，平安返航"
	if task.step==3:return "E 打开遗藏"
	return METHODS[row.steps[task.step-1]]

func _signal(d,at:Vector2)->void:
	var next:=target()
	var x:int=next.x-d.tile_at(d.actor).x
	var text:=_action()
	if task.step<4:text=("向东" if x>0 else "向西")+str(absi(x))+" 格  ·  "+text
	d.hint(text,2.7)
	d.view.ring(at,GOLD,21,.4)
	d.view.burst(at,GOLD,7,38.)
	Sound.fx("pickup" if task.step==4 else "bell")

func use(d,pointer:=Vector2.INF)->bool:
	if row.is_empty() or row.done or d.recovering or d.hp<=0 or task.get("step",0)==4:return false
	var p:=target()
	var at:Vector2=d.center_of(p)
	if pointer.is_finite() and pointer.distance_to(at)>12:return false
	if not _close(d,p,30.):return false
	if task.is_empty():
		task=plan(d.cave,row)
		if task.is_empty():
			d.hint("矿道被封，先打通两侧岩层。")
			return true
		task.id=row.id
		task.seed=Game.s.seed_id
		task.step=1
	elif task.step==3:task.step=4
	else:
		d.hint(_action(),1.8)
		return true
	_signal(d,at)
	return true

func tick(d,_dt:float)->void:
	if task.is_empty() or task.step>2 or d.recovering or d.hp<=0:return
	var p:=target()
	var kind:int=row.steps[task.step-1]
	if not _close(d,p,36. if kind==STRIKE else 25.):return
	var at:Vector2=d.center_of(p)
	match kind:
		LIFT:
			if not d.suspended or d.vel.y>=0:return
		PULL:
			if not d.climbing:return
		STRIKE:
			# Only a genuinely discharged, aimed shot or a close swing counts.
			if d.firing<=0 or d.firing<d.firing_duration-.00001:return
			var v:Vector2=at-d.actor
			if v.dot(d.aim)<0 or absf(v.cross(d.aim))>7.:return
			if not d.weapon_stats().ranged and v.length()>22.:return
		TURN:
			if d.facing!=-task.side or d.firing>0:return
	task.step+=1
	_signal(d,at)

func land(game,dead:bool)->void:
	if dead or task.get("step",0)!=4 or game.s.phase!="dive":return
	if not game.s.world.has("atlas") or task.seed!=game.s.seed_id or row.port!=game.s.world.district:return
	var earned:Dictionary=game.s.world.atlas.get_or_add("hidden_caches",{})
	var sector:=str(row.port)
	if earned.has(sector):return
	earned[sector]=game.s.day
	for item in row.goods:game.give(item,row.goods[item])
	game.log_line(row.title+"  ·  "+row.reward)
	row.done=true
	task={}

func tip(d,pointer:Vector2)->String:
	if row.is_empty() or row.done or task.get("step",0)==4:return ""
	var p:=target()
	if pointer.distance_to(d.center_of(p))>13. or not _seen(d,p):return ""
	return row.title+"  ·  "+("先凿开岩层" if d.cave.solid(p.x,p.y) else _action())


func _ink()->Color:
	if task.is_empty() or task.step>=3:return GOLD
	return TINT[row.steps[task.step-1]]

# Depth masking comes from the expedition's normal visibility pass. Hidden
# stone only catches a glint until the player has excavated the actual tile.
func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if row.is_empty() or row.done or task.get("step",0)==4:return
	var p:=target()
	var pos:Vector2=d.center_of(p)-cam
	if not Art.WINDOW.has_point(pos) or not _seen(d,p):return
	var ink:=_ink()
	var wave:=sin(t*3.5)
	if d.cave.solid(p.x,p.y):
		Art._halo(c,pos,ink,10.)
		Art._spark(c,pos,ink)
		return
	var stage:int=task.get("step",0)
	var sprite:="A018"
	var w:=17.
	if stage in [1,2]:
		sprite=SIGNS[row.steps[stage-1]]
		w=15.
	elif stage==3:sprite="A004"
	Art._halo(c,pos,ink,18.+wave)
	Art._icon(c,sprite,pos+Vector2(0,wave*1.2),w)
	for i in 4:
		var ray:=Vector2.from_angle(i*PI*.5+t*.46)
		var at:=pos+ray*(10.+wave)
		Art._dot(c,at,Vector2(2.,2.),Art.INK)
		Art._dot(c,at,Vector2.ONE,ink)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if task.is_empty() or task.step==4:return
	var origin:Vector2=d.actor-cam
	var delta:Vector2=d.center_of(target())-d.actor
	var near:=delta.length()<30.
	var ink:=_ink()
	# The compass needle points to the next scent only, never the treasure
	# behind it. No landmark or terrain silhouettes show through the fog.
	if near:
		var at:Vector2=origin+Vector2(0,-22.)
		if task.step<3:
			var kind:int=row.steps[task.step-1]
			if kind==TURN:delta=Vector2(-task.side,0)
			elif kind in [PULL,LIFT]:delta=Vector2.UP
			else:delta=delta.normalized()
		else:delta=Vector2.DOWN
		origin=at-delta.normalized()*18.
	if delta.is_zero_approx():return
	var axis:=delta.normalized()
	var normal:=axis.orthogonal()
	var point:=origin+axis*(18.+sin(t*5.)*1.4)
	for i in range(4):
		var at:=point-axis*i
		for side in [-1,1]:
			var q:Vector2=at+normal*i*side
			Art._dot(c,q,Vector2(3.,3.),Art.INK)
	for i in range(4):
		for side in [-1,1]:
			var q:Vector2=point-axis*i+normal*i*side
			Art._dot(c,q,Vector2.ONE,ink)
