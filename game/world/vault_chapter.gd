extends "res://game/world/chapter_base.gd"
## The cut rock IS the switch. A buried mirror can't receive light and a
## wagon stops at the face of each solid tile until the player clears it.
const Paths=preload("res://game/world/crosscut_paths.gd")
const Art=preload("res://game/world/vault_chapter_art.gd")
const Rail=preload("res://game/world/rail_recovery.gd")
const SITES:=[
	{"port":13,"x":40,"y":121,"title":"双月星盘","hint":"凿通两翼，转轮让月影重合金星。近轮转一格，远轮转两格。回到主轴选留星图或拆镜。","note":"双月重合，船坞穹顶浮起一片消失百年的星海。","icon":"crystal","choices":["留星图","拆星镜"]},
	{"port":15,"x":-60,"y":134,"title":"余烬列车","hint":"直射一侧轨灯发车，凿通轨道，到站钻开车闸。去上层换轨，射另一盏灯送火。","note":"轨道重新发烫。月轮坑的第一班列车捎来了一袋热栗子。","icon":"cinder","choices":["送铸坊","送古库"]}]
const TILE:=20.
const CLEARANCE:=5.
const SPEED:=75.
enum { CHOOSE, OUTBOUND, BRAKE, RETURN, LIFT, RISE, SIGNAL, INBOUND, ARRIVED }
var flare:=0.
var struck:=-1
var grinding:=false


func moons()->bool:
	return site.index==5


func matches_switch(w:Dictionary)->bool:
	if not w.get("atlas",{}).get("crosscut",false) and maxi(task.arms[0],task.arms[1])>9:return false
	var way:=Rail.direction(w)
	return way==0 or (task.stage>=SIGNAL and task.way==way)


func retained()->int:
	if moons() or task.get("returning",false):return 0
	return Rail.direction(Game.s.world)


func reroute()->Vector2:
	# The player has already opened this stretch of the lower track.
	# Keep the reset key out of the central E radius.
	return anchor+Vector2.RIGHT*retained()*2.*TILE


func running()->bool:
	return not task.is_empty() and not task.returning


func valid()->bool:
	if task.is_empty():return true
	if not task.get("returning") is bool:return false
	if not task.get("arms") is Array or task.arms.size()!=2:return false
	var raised:=moons() and task.has("lift")
	var max_width:=Paths.MAX_RUN if raised or not moons() else 7
	for width in task.arms:
		if not width is int or width<2 or width>max_width:return false
	if raised:
		if not task.lift is int or task.lift not in range(3,7):return false
		if not task.get("conduit") is Array or task.conduit.size()!=2:return false
		for i in 2:
			if not task.conduit[i] is int or task.conduit[i]<0 or task.conduit[i]>task.arms[i]:return false
	if task.returning:
		if not task.get("choice") is int or task.choice not in [0,1]:return false
	elif task.has("choice"):return false
	if task.size()!=(5 if moons() else 7)+int(task.returning)+2*int(raised):return false
	if moons():
		for key in ["face","goal"]:
			if not task.get(key) is Array or task[key].size()!=2:return false
			for phase in task[key]:
				if not phase is int or phase<0 or phase>3:return false
		if not task.get("mask") is int or task.mask not in range(4):return false
		if raised:
			for i in 2:
				if task.mask&(1<<i) and task.conduit[i]!=task.arms[i]:return false
		return not task.returning or aligned()
	if not task.get("stage") is int or task.stage not in range(ARRIVED+1):return false
	if not task.get("lift") is int or task.lift not in range(3,7):return false
	if not task.get("way") is int or task.way not in [-1,1]:return false
	for key in ["charge","travel"]:
		if not (task.get(key) is float or task.get(key) is int) or not is_finite(task[key]) or task[key]<0:return false
	if task.charge>=1. or (task.charge!=0 and task.stage!=BRAKE):return false
	if task.travel>0 and (not travelling() or task.travel>=length_px()):return false
	return not task.returning or (task.stage==ARRIVED and task.choice==int(task.way>0))


# Fit one contiguous span on each side of the existing shaft. Do not carve
# the terrain or occupy a ruin simply to make this side route possible.
static func layout(c,pos:Vector2i,discs:bool)->Dictionary:
	var plan:={}
	var best:=-INF
	for height in ([0] if discs else [3,4,5,6]):
		var arms:=[]
		var score:float=-height
		for side:int in [-1,1]:
			var limit:=7 if discs else 9
			var length:=Paths.span(c,pos,side,limit)
			if height:length=mini(length,Paths.span(c,pos+Vector2i.UP*height,side,limit))
			arms.append(length)
			score+=length*5.
			if height:
				for k in range(1,length+1):
					var x:int=pos.x+k*side
					if c.solid(x,pos.y-height+1):score+=.42
					if c.tile(x,pos.y-height) in ["swamp","lava","sand"]:score-=.32
		if mini(arms[0],arms[1])>=2 and score>best:
			best=score
			plan={"arms":arms,"returning":false}
			if height:plan.lift=height
	return plan


func visible(d,p:Vector2,solid:=false)->bool:
	var cell:Vector2i=d.tile_at(p)
	var index:int=cell.y*d.cave.width+cell.x+d.cave.half_width
	if index<0 or index>=d.sight.visible.size() or not d.sight.visible[index]:return false
	return d.surveyed(cell) and (solid or not d.cave.solid(cell.x,cell.y))


func near(d,p:Vector2,radius:=28.)->bool:
	return d.actor.distance_squared_to(p)<=radius*radius and visible(d,p) and d.fauna._visible(d.actor,p)


func _start(d)->bool:
	var hub:=Vector2i(site.x,site.y)
	if Game.s.world.get("atlas",{}).get("crosscut",false):
		task=Paths.vault(d.cave,hub,moons())
	if task.is_empty():task=layout(d.cave,hub,moons())
	if task.is_empty():
		d.hint("井道两侧仍被封锁",1.3)
		return true
	if moons():
		if task.has("lift"):task.conduit=[0,0]
		var rng:=RandomNumberGenerator.new()
		rng.seed=hash(Vector2i(Game.s.seed_id,1428))
		# Matrix [[1,2],[2,1]] is its own inverse modulo four. Both
		# non-zero inputs are necessary even when one dial starts aligned.
		var a:=rng.randi_range(1,3)
		var b:=rng.randi_range(1,3)
		# Both dials must still be visited and the light must cross the rock.
		if "current" in d and d.current.prepared:
			a=1
			b=1
		task.face=[rng.randi_range(0,3),rng.randi_range(0,3)]
		task.goal=[(task.face[0]+a+2*b)%4,(task.face[1]+2*a+b)%4]
		task.mask=0
	else:
		var way:=retained()
		task.stage=SIGNAL if way else CHOOSE
		task.way=way if way else -1
		task.travel=0.
		task.charge=0.
	d.view.ring(anchor,Art.GOLD,42,.5)
	d.hint(prompt(),2.4)
	Sound.fx("seal")
	return true


func wing(side:int,upper:=false)->Vector2:
	return anchor+Vector2(side*task.arms[int(side>0)],-task.get("lift",0) if upper or moons() else 0)*TILE


func aligned()->bool:
	return task.mask==3 and task.face==task.goal


# The tether sweep assumes a clear starting cell and normalises the
# endpoints left-to-right. A blocked left mirror or a falling rock in the
# trolley's way must still break the path. All our paths follow tile axes.
func _open(d,a:Vector2,b:Vector2)->bool:
	var first:Vector2i=d.tile_at(a)
	var last:Vector2i=d.tile_at(b)
	var step:Vector2i=(last-first).sign()
	while true:
		if d.cave.solid(first.x,first.y):return false
		if first==last:return true
		first+=step
	return false


func channel(d,side:int)->bool:
	if moons() and task.has("lift"):
		var index:=int(side>0)
		return task.conduit[index]==task.arms[index]
	return _open(d,anchor,wing(side))


# The raised bridge lays a light guide as each exposed span is crossed.
# Falling sand behind the player must not extinguish an installed guide.
func _lay_conduit(d)->void:
	var p:=top()
	if absf(d.actor.y-p.y)>TILE:return
	for side:int in [-1,1]:
		var i:=int(side>0)
		var through:float=(d.actor.x-p.x)*side+28.
		while task.conduit[i]<task.arms[i] and (task.conduit[i]+1)*TILE<=through:
			var next:=p+Vector2(side*TILE*(task.conduit[i]+1),0)
			if not visible(d,next):break
			task.conduit[i]+=1


func can_roll(d,distance:float)->bool:
	var path:=axis()
	var track:=cart()
	return _open(d,track-path*CLEARANCE,track+path*(distance+CLEARANCE-.001))


func _turn(d,side:int)->void:
	var i:=int(side>0)
	var where:=wing(side)
	if not channel(d,side):
		d.hint(L10n.t("光路被挡住了，凿通镜廊"),1.8)
		Sound.fx("deny")
		return
	task.mask|=1<<i
	task.face[i]=(task.face[i]+1)%4
	task.face[1-i]=(task.face[1-i]+2)%4
	flare=.36
	struck=i
	d.view.ring(where,Art.CYAN,23,.32)
	Sound.fx("bell" if task.goal[i]==task.face[i] else "click")
	d.hint(prompt(),1.8)


func _finish(d,where:Vector2,choice:int)->void:
	d.view.ring(where,Art.CYAN,55,.54)
	d.view.burst(where,Art.GOLD,25,64.)
	d.view.quake(2.1)
	complete(d,choice)


func _touch(d,p:Vector2,pointer:Vector2)->bool:
	return (not pointer.is_finite() or p.distance_to(pointer)<=16.) and near(d,p)


func use(d,pointer:=Vector2.INF)->bool:
	if d.hp<=0 or d.recovering:return false
	if task.is_empty():
		if not _touch(d,anchor,pointer):return false
		return _start(d)
	if not running():return false
	if moons():
		if _touch(d,anchor,pointer):
			if aligned() and channel(d,-1) and channel(d,1):_finish(d,anchor,int(d.facing>0))
			else:d.hint(prompt(),2.3)
			return true
		for side:int in [-1,1]:
			if _touch(d,wing(side),pointer):
				_turn(d,side)
				return true
	elif retained() and (not pointer.is_finite() or pointer.distance_to(reroute())<14.) and near(d,reroute(),17.):
		# Only the lower red handle starts a new service. Repeated E at
		# the hub and shooting the old signal must leave the route intact.
		var handle:=reroute()
		Game.s.world.atlas.erase(Rail.KEY)
		task.stage=CHOOSE
		task.way=-1
		task.travel=0.
		task.charge=0.
		d.view.ring(handle,Art.FIRE,30.,.35)
		d.view.burst(handle,Art.GOLD,12,36.)
		d.hint("列车回到下层  ·  "+prompt(),2.)
		Sound.fx("servo")
		return true
	elif task.stage==LIFT and _touch(d,top(),pointer):
		_advance(d,top())
		return true
	elif task.stage==ARRIVED and _touch(d,cart(),pointer):
		_finish(d,cart(),int(task.way>0))
		return true
	return false


# Boots rest on the top of the rail. Holding down passes through both
# decks. Leave the planks intact after delivery until the player returns.
func rail(d,drop:float)->float:
	if not task.has("lift") or drop<=0.:return drop
	var x:float=d.actor.x-anchor.x
	if x< -task.arms[0]*TILE-8 or x>task.arms[1]*TILE+8:return drop
	if not moons() or absf(x)<=9.:drop=Paths.rail(d,anchor,drop)
	return Paths.rail(d,top(),drop)


func top()->Vector2:
	return anchor+Vector2.UP*TILE*task.lift


func lamp_at(side:int)->Vector2:
	return (top() if task.stage==SIGNAL else anchor)+Vector2.RIGHT*side*TILE


func travelling()->bool:
	return task.stage in [OUTBOUND,RETURN,RISE,INBOUND]


func length_px()->float:
	if task.stage==RISE:return task.lift*TILE
	return task.arms[int(task.way<0 if task.stage==INBOUND else task.way>0)]*TILE


func cart()->Vector2:
	var v:Vector2=Vector2.RIGHT*task.way*task.travel
	match task.stage:
		CHOOSE,LIFT:return anchor
		OUTBOUND:return anchor+v
		BRAKE,RETURN:return wing(task.way)-v
		RISE:return anchor+Vector2.UP*task.travel
		SIGNAL,INBOUND:return top()-v
	return wing(-task.way,true)


func axis()->Vector2:
	if task.stage==RISE:return Vector2.UP
	return Vector2.RIGHT*task.way*(1 if task.stage==OUTBOUND else -1)


func _advance(d,where:Vector2)->void:
	task.stage+=1
	task.travel=0.
	task.charge=0.
	d.view.ring(where,Art.GOLD,22,.27)
	d.hint(prompt(),2.)
	Sound.fx("bell" if task.stage in [ARRIVED,BRAKE,SIGNAL,LIFT] else "servo")


func on_shot(d,direction:Vector2,travel:=0.)->void:
	if moons() or not running() or task.stage not in [CHOOSE,SIGNAL]:return
	var stats:Dictionary=d.weapon_stats()
	# Choose the lamp intersected first. A shot from outside the pair
	# can approach a west signal from the west as well as from the hub.
	var side:=0
	var reach:float=minf(stats.reach,80.)
	for which:int in [-1,1]:
		var p:=lamp_at(which)
		if not near(d,p,reach):continue
		var v:Vector2=p-d.actor
		if v.dot(direction)<=0. or absf(v.cross(direction))>5.:continue
		reach=v.length()
		side=which
	if not side:return
	if d.projectiles.modes.has(stats.id):
		d.hint("轨灯只接收直射，切回主射法",1.6)
		return
	var lamp_pos:=lamp_at(side)
	if (lamp_pos-d.actor).dot(direction)>travel+.001:return
	if task.stage==SIGNAL and side==task.way:
		d.hint("沿反向轨道送火",1.5)
		return
	if task.stage==CHOOSE:task.way=side
	d.view.beam(d.actor,lamp_pos,Art.FIRE,1.9,.18)
	_advance(d,lamp_pos)


func on_drill(d,aim:Vector2,dt:float)->void:
	if moons() or not running() or task.stage!=BRAKE:return
	if aim.x*task.way<.68 or not near(d,cart(),24.):return
	if (d.actor.x-cart().x)*task.way>8.:return
	grinding=true
	task.charge+=dt*(1.8+.55*Game.attr("drill"))
	if task.charge>=1.:
		d.view.burst(cart(),Art.FIRE,18,49.)
		Sound.fx("break")
		_advance(d,cart())


func tick(d,dt:float)->void:
	flare=maxf(0.,flare-dt)
	if not running():return
	if moons():
		if task.has("conduit"):_lay_conduit(d)
		return
	var bearings:bool="current" in d and d.current.prepared
	if task.stage==BRAKE and not grinding and not bearings:task.charge=maxf(0.,task.charge-2.*dt)
	grinding=false
	if not travelling():return
	var distance:=minf(SPEED*dt*(1.35 if bearings else 1.),length_px()-task.travel)
	if not can_roll(d,distance):return
	task.travel+=distance
	if length_px()-task.travel<.001:_advance(d,cart())


func prompt()->String:
	if task.is_empty():return site.title
	if task.returning:return "安全返航"
	if moons():
		if aligned():return "回主轴  ·  朝左留星图，朝右拆星镜"
		if task.has("lift"):return L10n.t("向上收绳，两翼凿通  ·  近轮转一格，远轮转两格")
		return "月影对齐金星  ·  近轮一格，远轮两格"
	match task.stage:
		CHOOSE:return "射西灯送铸坊，射东灯送古库"
		BRAKE:return "贴近车头，向"+("左" if task.way<0 else "右")+"钻开车闸"
		LIFT:return "收绳至上方扳道机，接通升降梯"
		SIGNAL:
			var lamp:="东" if task.way<0 else "西"
			if retained():return "收绳上层，直射"+lamp+"灯  ·  下层红柄可重发"
			return "清轨后直射"+lamp+"灯"
		ARRIVED:return "到站  ·  靠近车厢交付火种"
		_:return "凿开轨道上的障碍"


func tip(d,p:Vector2)->String:
	if task.get("returning",false):return ""
	var way:=retained()
	if p.distance_to(anchor)<=15 and visible(d,anchor):
		if way:
			var branch:String=site.choices[int(way>0)]
			if task.is_empty():return site.title+"  ·  E 续程\n已换轨，"+branch+"。下层红柄可重新发车。"
			return branch+"  ·  "+prompt()
		return site.title+"  ·  E 接通\n"+site.hint if task.is_empty() else prompt()+"\n"+site.hint
	if task.is_empty():return ""
	if moons():
		for side:int in [-1,1]:
			if p.distance_to(wing(side))<=15 and visible(d,wing(side),true):
				return "E 转动月轮\n"+prompt() if visible(d,wing(side)) else "凿开镜廊"
	else:
		if way and p.distance_to(reroute())<=14 and visible(d,reroute(),true):
			return "E 重新发车\n放弃上层进度，回下层重选路线。" if visible(d,reroute()) else "凿开红色回车柄"
		if task.stage in [CHOOSE,SIGNAL]:
			for side:int in [-1,1]:
				if p.distance_to(lamp_at(side))<=11 and visible(d,lamp_at(side),true):
					return "先凿开轨灯" if not visible(d,lamp_at(side)) else prompt()+"\n主射法直射灯芯"
		if p.distance_to(cart())<=16 and visible(d,cart()):return prompt()
		if p.distance_to(top())<=15 and visible(d,top()):return prompt()
	return ""


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if absf(anchor.x-cam.x-240)<Paths.MAX_RUN*TILE+300 and absf(anchor.y-cam.y-135)<360:
		Art.paint(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if running():Art.foreground(self,d,c,cam,t)


# The instrument is also read by the controller for automated play. It
# reports painted lamps only, never a distance, terrain, seed or entity.
func signal_view(d)->Dictionary:
	if task.is_empty():return {}
	if task.returning:return {"done":true}
	var dial:={"phase":"dial","compass":Vector2i.ZERO,"use":false,"aim":Vector2i.ZERO}
	if moons():
		var junction:=top() if task.has("lift") else anchor
		dial.compass=Paths.bearing(d.actor,junction)
		# The boots need one pixel of clearance to step onto a drilled
		# ledge. Keep showing UP until they are above the top rail.
		if task.has("lift") and absf(d.actor.x-junction.x)<=9. and d.actor.y>junction.y+1.:
			dial.compass.y=-1
		for point:Vector2 in [anchor,wing(-1),wing(1)]:
			if near(d,point,35.):
				dial.stars=task.face[0]+4*task.face[1]+16*task.goal[0]+64*task.goal[1]
				if point!=anchor:
					dial.aim=Vector2i(signf(point.x-anchor.x),0)
					dial.use=near(d,point) and channel(d,dial.aim.x)
				break
		if aligned():
			dial.phase="home"
			if dial.compass.x==0:dial.compass=Paths.bearing(d.actor,anchor)
			dial.use=near(d,anchor) and channel(d,-1) and channel(d,1)
		return dial
	dial.phase=["dispatch","track","brake","back","switch","lift","signal","track","deliver"][task.stage]
	var upper:bool=task.stage>=LIFT
	var hub:=top() if upper else anchor
	dial.compass=Paths.bearing(d.actor,hub)
	if task.stage==LIFT:dial.use=near(d,top())
	if task.stage in [OUTBOUND,BRAKE,INBOUND,ARRIVED]:
		var side:int=task.way if task.stage<RETURN else -task.way
		dial.aim=Vector2i(side,0)
		if visible(d,cart()):dial.compass=Paths.bearing(d.actor,cart(),11.)
		else:dial.compass.x=side
		if task.stage==ARRIVED:dial.use=near(d,cart())
	elif task.stage==SIGNAL:dial.aim=Vector2i(-task.way,0)
	return dial
