extends "res://game/world/chapter_base.gd"
## The host rock is never stamped over. Two existing strata are selected
## on activation and kept in the save, even after the pilot opens a tunnel.
const SITES:=[
	{"port":4,"x":-20,"y":112,"title":"月弧育珠","hint":"沿绳上探，给月苔采光。凿通折返光路，按菌冠颜色调灯，回母贝育珠。","note":"第一盏珍珠灯，送给了晚归的矿工。","icon":"pearls","choices":["海蓝珠","日珀珠"],"endings":["把海蓝珠挂在舱口。最后一批矿工踩着蓝光回来，靴跟上结了薄霜。","日珀珠煨暖了灶边的菌床。夜里摘下的第一朵菇，带着阳光的味道。"]},
	{"port":6,"x":-10,"y":156,"title":"雾林伏猎","hint":"戴面具取香，凿通猎道。隔着食茧花用脉冲枪直射电甲虫，诱它撞破花壳。","note":"食茧花退开了，雾林里重新响起翅膀的嗡鸣。","icon":"antitoxin","choices":["采茧","放飞"],"endings":["取下带电的茧丝，缠在鱼篓上。三尾银鳗循着微光游进来。","松开茧丝，小蛾领你绕过毒雾。一枚古老的路标藏在林子尽头。"]}]
const Outfit=preload("res://game/core/outfit.gd")
const Ink=preload("res://game/world/canopy_chapter_art.gd")
const BLUE:=Color("72e8ff")
const GOLD:=Color("ffbc5d")
const LIME:=Color("9df88e")
const VIOLET:=Color("dd91ff")
const TELL:=.76
const RANGE:=29.
const CELL:=20.
const END:=5


func valid()->bool:
	if task.is_empty():return true
	for k in ["stage","span","rise","phase","tint","warm"]:
		if not task.get(k) is int:return false
	for k in ["age","wind","px","py","ex","ey"]:
		if not (task.get(k) is int or task.get(k) is float) or not is_finite(task[k]):return false
	if task.stage not in range(1,END+1) or task.phase not in [0,1,2] or task.tint not in [0,1] or task.warm not in [0,1]:return false
	if absi(task.span) not in range(4,11) or task.rise not in range(4,11) or task.age<0 or task.wind<0 or task.wind>TELL:return false
	if not task.get("hit") is bool or not task.get("struck") is bool:return false
	if task.get("returning",false)!=(task.stage==END):return false
	if task.stage==END and task.get("choice",-1)!=task.tint:return false
	if task.size()!=(16 if task.stage==END else 14):return false
	if task.stage!=END and task.has("choice"):return false
	if task.phase and (site.index!=3 or not (task.stage==3 or (task.stage==4 and task.phase==2))):return false
	if (task.phase==1)!=(task.wind>0):return false
	if task.phase!=2 and task.hit:return false
	if task.struck and task.stage<4:return false
	if site.index==3 and task.stage>=4 and not task.struck:return false
	if site.index==2 and (task.struck or (task.stage==3 and task.tint!=task.warm)):return false
	for k in ["px","py","ex","ey"]:
		if absf(task[k])>340.:return false
		if (site.index==2 or task.stage<3) and task[k]!=0:return false
	return true


static func plan(cave,item:Dictionary)->Vector2i:
	# At least four cells of clearable gallery on one side of the winch.
	# Both bends stay inside the current drill tier, including on small maps.
	var best:=Vector2i.ZERO
	var rank:=-INF
	for side in [-1,1]:
		for h in range(4,11):
			var score:float=-absf(h-7)*.4
			for w in range(1,10 if item.index==3 else 11):
				var x:int=item.x+side*w
				var y:int=item.y-h
				var ok:=true
				for dy in [-1,0]:
					for row in ([y+dy,int(item.y)+dy] if item.index==2 else [y+dy]):
						var tile:String=cave.tile(x,row)
						if (cave.solid(x,row) and cave.hardness(x,row)<0) or tile=="gate":ok=false
						if tile in ["lava","sand","swamp"]:score-=2.
						elif tile.begins_with("site_"):score-=1.4
						elif tile=="water":score-=.28
						elif not cave.solid(x,row):score+=.18
				if not ok:break
				score+=.65 if cave.solid(x,y+1) else .14
				if w<4:continue
				var cost:=0.
				if item.index==2:
					for k in range(h+1):
						var tile:String=cave.tile(x,y+k)
						if cave.solid(x,y+k) and cave.hardness(x,y+k)<0:ok=false
						if tile in ["swamp","lava","sand"]:cost+=2.
						if tile.begins_with("site_"):cost+=1.7
				if not ok:continue
				if cave.sites.pieces.has(Vector2i(x,y)):continue
				if cave.sites.pieces.has(Vector2i(x,item.y)):continue
				var value:float=score-cost+w*.7
				if value>rank:
					rank=value
					best=Vector2i(w*side,h)
	return best


func active()->bool:
	return not task.is_empty() and not task.get("returning",false)


func corner(i:int)->Vector2:
	if task.is_empty() or i==0:return anchor
	if i==1:return anchor+Vector2(0,-task.rise*CELL)
	if i==2:return anchor+Vector2(task.span*CELL,-task.rise*CELL)
	return anchor+Vector2(task.span*CELL,0) if site.index==2 else corner(1).lerp(corner(2),.52)


func marker()->Vector2:
	if not active():return anchor
	if site.index==3 and task.stage==3:return corner(1)
	return corner(task.stage%4 if site.index==2 else mini(task.stage,3))


func seen(d,p:Vector2)->bool:
	var cell:Vector2i=d.tile_at(p)
	if not d.surveyed(cell) or d.cave.solid(cell.x,cell.y):return false
	var n:int=cell.y*d.cave.width+cell.x+d.cave.half_width
	return n>=0 and n<d.sight.visible.size() and d.sight.visible[n]!=0


func near(d,p:Vector2)->bool:
	return d.actor.distance_squared_to(p)<=RANGE*RANGE and seen(d,p) and d.fauna._visible(d.actor,p)


func blocker(d,leg:int)->Vector2:
	var a:=corner(leg)
	var b:=corner((leg+1)%4)
	var dir:=a.direction_to(b)
	for i in range(1,roundi(a.distance_to(b)/CELL)+1):
		var at:=a+dir*CELL*i
		var cell:Vector2i=d.tile_at(at)
		if d.cave.solid(cell.x,cell.y):return at
	return Vector2.INF


func light_stop(d)->Vector2:
	if site.index!=2 or not active() or task.stage==1:return Vector2.INF
	for leg in range(1,task.stage):
		var at:=blocker(d,leg)
		if at.is_finite():return at
	return Vector2.INF


func color()->Color:
	if task.is_empty():return BLUE if site.index==2 else VIOLET
	return [BLUE,GOLD][task.tint] if site.index==2 else [VIOLET,LIME][task.tint]


func prompt()->String:
	if task.is_empty():return site.hint
	if task.get("returning",false):return "平安返航"
	if site.index==2:
		match task.stage:
			1:return "收绳，在月苔处接通光路"
			2:return "L 调成菌冠的颜色  ·  E 折射"
			3:return "凿穿下层岩板，E 唤醒珠藻"
			4:return "母贝  ·  L 换珠色，E 收下"+site.choices[task.tint]
	else:
		match task.stage:
			1:return "收绳至雾花，E 沾上香粉"
			2:return "横穿食茧花，E 给甲虫巢撒香粉"
			3:return "退回雾花，直射甲虫"
			4:return "花壳已开  ·  L 切换，E "+site.choices[task.tint]
	return ""


func _signal(d,at:Vector2)->void:
	d.view.ring(at,color(),32,.4)
	d.view.burst(at,color(),16,48.)
	Sound.fx("seal")
	d.hint(prompt(),2.5)


func tip(d,p:Vector2)->String:
	if active():
		if site.index==3 and task.stage==3 and p.distance_to(beetle())<15. and seen(d,beetle()):
			return "电甲虫  ·  用脉冲枪直射，诱它撞向花苞"
		if site.index==2 and task.stage==2 and p.distance_to(marker())<17. and seen(d,marker()):
			return "折光菌  ·  "+("海蓝" if task.warm==0 else "琥珀")+"色菌冠\n"+prompt()
	if p.distance_squared_to(marker())>17.*17. or not seen(d,marker()):return ""
	return site.title+"  ·  "+("E 接通\n" if task.is_empty() else "")+prompt()


func use(d,pointer:=Vector2.INF)->bool:
	if task.get("returning",false) or d.hp<=0 or d.recovering:return false
	var p:=marker()
	if pointer.is_finite() and pointer.distance_to(p)>16.:return false
	if not near(d,p):return false
	if task.is_empty():
		if site.index==3 and Outfit.level(Game.s,"mask")<1:
			d.hint("有毒香粉  ·  先装防毒面具")
			Sound.fx("deny")
			return true
		var route:=plan(d.cave,site)
		if route==Vector2i.ZERO:
			d.hint("两侧岩层受阻，先打通旁路。")
			return true
		task={"stage":1,"rise":route.y,"span":route.x,"phase":0,"tint":0,
			"warm":1-posmod(hash(Vector2i(Game.s.seed_id,site.port)),2),
			"age":0.,"wind":0.,"px":0.,"py":0.,"ex":0.,"ey":0.,"hit":false,"struck":false}
		_signal(d,p)
		return true
	if site.index==2:
		if light_stop(d).is_finite():
			d.hint("光束被挡住了，沿着断光处开凿。")
			Sound.fx("deny")
			return true
		if task.stage==2 and task.tint!=task.warm:
			d.hint("菌冠只接收"+("蓝光" if task.warm==0 else "金光")+"  ·  L 调色")
			Sound.fx("deny")
			return true
	elif task.stage==3 or task.phase!=0:
		d.hint(prompt())
		return true
	task.stage+=1
	if task.stage==END:
		d.view.ring(p,color(),52,.5)
		d.view.burst(p,color(),36,75.)
		complete(d,task.tint)
	else:_signal(d,p)
	return true


func lamp(d)->void:
	if not active() or not near(d,marker()):return
	if task.stage==4 or (site.index==2 and task.stage==2):
		task.tint=1-task.tint
		_signal(d,marker())


func beetle()->Vector2:
	if task.phase==2:return anchor+Vector2(task.px,task.py)
	return corner(2)


func aim_point()->Vector2:
	return anchor+Vector2(task.ex,task.ey)


func on_shot(d,direction:Vector2,travel:=0.)->void:
	if not active() or site.index!=3 or task.stage!=3 or task.phase!=0:return
	var from_hive:Vector2=d.actor-corner(2)
	if from_hive.length()>d.weapon_stats().reach or not seen(d,corner(2)):return
	if from_hive.dot(direction)>=0 or absf(from_hive.cross(direction))>10.:return
	if not d.fauna._visible(d.actor,corner(2)):return
	if from_hive.length()>312.:return
	if d.projectiles.modes.has(d.weapon_stats().id):
		d.hint("V 切换为直射模式，再瞄准甲虫。")
		return
	if -from_hive.dot(direction)>travel+.001:return
	task.phase=1
	task.wind=TELL
	task.px=corner(2).x-anchor.x
	task.py=corner(2).y-anchor.y
	var diff:Vector2=d.actor-anchor
	task.ex=clampf(diff.x,-320.,320.)
	task.ey=clampf(diff.y,-320.,320.)
	Sound.fx("charge")


func _rush(d,dt:float)->void:
	if task.phase==1:
		task.wind=maxf(0.,task.wind-dt)
		if task.wind>0:return
		task.phase=2
		Sound.fx("shoot")
	var a:=beetle()
	var b:=a.move_toward(aim_point(),dt*236.)
	if not d.fauna._visible(a,b):
		task.phase=0
		task.hit=false
		d.view.burst(a,VIOLET,12,45.)
		d.hint("甲虫撞壁了。凿通猎道再引它。")
		return
	task.px=b.x-anchor.x
	task.py=b.y-anchor.y
	var hit:=Geometry2D.get_closest_point_to_segment(corner(3),a,b)
	if not task.struck and hit.distance_to(corner(3))<=15.:
		task.struck=true
		task.stage=4
		d.view.burst(corner(3),GOLD,28,76.)
		d.view.ring(corner(3),GOLD,48,.45)
		d.view.quake(3.)
		Sound.fx("break")
		d.hint(prompt(),2.1)
	if not task.hit and d.actor.distance_to(b)<15.:
		task.hit=true
		d.hurt(19.0,a,"电甲虫")
	if b.distance_to(aim_point())<.1:
		task.phase=0
		task.hit=false
		d.view.burst(b,VIOLET,9,34.)
		if not task.struck:d.hint("让花苞夹在你和虫巢之间，再引一次。")


# The flower unrolls a load-bearing frond along the cleared charge path.
# Its position derives from the existing impact receipt, including reloads.
func rail(d,drop:float)->float:
	# On irregular terrain there may be no floor beneath a refracted beam.
	# Its lit section is a one-way shelf, cut short by the first obstruction.
	if site.index==2 and drop>0. and active() and task.stage in [2,4]:
		var leg:int=task.stage-1
		var start:=corner(leg)
		var gap:float=start.y+10.-d.FOOT.y-d.actor.y
		if gap<-.01 or gap>=drop:return drop
		var edge:=corner((leg+1)%4)
		var wall:=blocker(d,leg)
		if wall.is_finite():edge=wall-start.direction_to(edge)*10.
		if d.actor.x>=minf(start.x,edge.x)-8. and d.actor.x<=maxf(start.x,edge.x)+8.:
			return maxf(0.,gap)
		return drop
	if site.index!=3 or drop<=0. or not task.get("struck",false):return drop
	var pod:=corner(3)
	var from:=corner(1)
	if d.actor.x<minf(from.x,pod.x)-10. or d.actor.x>maxf(from.x,pod.x)+10.:return drop
	var gap:float=pod.y+10.-d.actor.y-d.FOOT.y
	return maxf(0.,gap) if gap>=-.01 and gap<drop else drop


func tick(d,dt:float)->void:
	if not active() or d.recovering or d.hp<=0:return
	task.age+=dt
	if task.phase:_rush(d,dt)


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	Ink.paint(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if active():Ink.foreground(self,d,c,cam,t)
