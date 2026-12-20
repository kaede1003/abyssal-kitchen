extends "res://game/world/reef_base.gd"
## The high and low galleries use unmodified cave cells. Two old ceramic
## pipes carry finite fronts through those galleries: cutting a solid face
## restores the feed, without writing fake water or lava into the map.
const Art=preload("res://game/world/reef_kiln_art.gd")
const TILE:=20.
const FLAME:=Color("ff8145")
const BRINE:=Color("6eecff")
const GLAZE:=Color("a1ffe6")
const CLAY:=Color("ffe78a")
const MIN_HEAT:=.42
const MAX_HEAT:=.80
const DOUSE:=.54
const DIAL_OFFSET:=Vector2(-32,-33)
const PREVIEW_OFFSET:=Vector2(32,-33)
enum { HOT, COLD }
var opened_at:=-INF


func setup(d)->void:
	# This is a visor readout. Keep it above the survey mask so a
	# one-cell shaft cannot cut off the needle or the clay silhouette.
	# The physical pipes, wheels and nozzles still run under the mask.
	if DisplayServer.get_name()=="headless":return
	var panel:=Node2D.new()
	panel.name="KilnGlass"
	panel.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	panel.scale=d.view.scale
	d.hud.add_child(panel)
	panel.draw.connect(_instruments.bind(d,panel))
	d.hud.draw.connect(panel.queue_redraw)


func _instruments(d,c:CanvasItem)->void:
	if task.is_empty() or d.recovering or d.hp<=0. or not d.card.is_empty():return
	if not primed() or not near(d,anchor,38.):return
	var point:Vector2=anchor-d.view.cam
	if live():Art.instruments(self,d,c,point,d.elapsed)
	elif d.elapsed-opened_at<1.8:Art.reveal(self,c,point,d.elapsed-opened_at)


func live()->bool:
	return not task.is_empty() and not task.get("returning",false)


func valid()->bool:
	if task.is_empty():return true
	if not task.get("returning") is bool or not task.get("valve") is bool:return false
	if task.size()!=14+int(task.returning):return false
	for k in ["variant","high","low","hot_span","cold_span","feed"]:
		if not task.get(k) is int:return false
	if task.variant!=site.variant or task.high not in range(8,12) or task.low not in range(4,7):return false
	if absi(task.hot_span) not in range(3,10) or absi(task.cold_span) not in range(3,10):return false
	if task.hot_span*task.cold_span>=0 or task.feed not in range(4):return false
	for k in ["hot","cold","heat","shape","flow","clay"]:
		if not (task.get(k) is float or task.get(k) is int) or not is_finite(task[k]):return false
	if task.clay<0. or task.clay>1. or (task.clay==1.)!=opened(HOT):return false
	for i in 2:
		if not opened(i) and level(i)!=0.:return false
		if level(i)<0. or level(i)>length_px(i):return false
	if task.heat<0. or task.heat>1. or absf(task.shape)>1. or task.flow<0. or task.flow>DOUSE:return false
	if not primed() and (task.heat!=0 or task.shape!=0 or task.valve or task.flow>0):return false
	if task.variant and task.valve:return false
	if task.flow>0. and (task.valve or absf(task.shape)<1.):return false
	if task.returning:return task.flow==DOUSE and task.get("choice")==int(task.shape>0.)
	return not task.has("choice") and task.flow<DOUSE


static func layout(cave,root:Vector2i,variant:int)->Dictionary:
	# Prefer a connected pottery gallery with some real excavation and
	# a foothold. The high supply and its opposite low side swap in
	# pressure-driven kilns, so the player visits them in a different order.
	var high_score:=-INF
	var found:={}
	for side:int in [-1,1]:
		var selected:=[]
		var score:=0.
		for top:int in [1,0]:
			var best:=-INF
			var pick:=Vector2i.ZERO
			var sign_x:=side if top else -side
			for h:int in (range(8,12) if top else range(4,7)):
				var quality:float=-.31*absf(h-(10 if top else 5))
				var y:int=root.y-h
				for w in range(1,10):
					var x:=root.x+sign_x*w
					var kind:String=cave.tile(x,y)
					if cave.sites.pieces.has(Vector2i(x,y)) or kind=="gate":break
					if cave.solid(x,y) and cave.hardness(x,y)<=0:break
					quality+=.60 if cave.solid(x,y) else .38
					if kind in ["lava","swamp","sand"]:quality-=2.
					if cave.solid(x,y+1):quality+=.13
					if w>=3 and quality>best:
						best=quality
						pick=Vector2i(w*sign_x,h)
			if pick==Vector2i.ZERO:break
			score+=best
			selected.append(pick)
		if selected.size()!=2 or score<=high_score:continue
		if variant:
			var pump:=root+Vector2i(side,0)
			if cave.sites.pieces.has(pump) or (cave.solid(pump.x,pump.y) and cave.hardness(pump.x,pump.y)<=0):continue
		high_score=score
		found={"high":selected[0].y,"low":selected[1].y,
			"hot_span":selected[variant].x,"cold_span":selected[1-variant].x}
	return found


func opened(i:int)->bool:
	return (task.feed&(1<<i))!=0


func span(i:int)->int:
	return task.hot_span if i==HOT else task.cold_span


func rise(i:int)->int:
	return task.high if i==task.variant else task.low


func elbow(i:int)->Vector2:
	return anchor+Vector2.UP*TILE*rise(i)


func head(i:int)->Vector2:
	return elbow(i)+Vector2.RIGHT*TILE*span(i)


func plate()->Vector2:
	return anchor+Vector2.RIGHT*TILE*signi(task.cold_span)


func level(i:int)->float:
	return task.hot if i==HOT else task.cold


func length_px(i:int)->float:
	return (absi(span(i))+rise(i))*TILE


func pipe(i:int,distance:float)->Vector2:
	var width:=absi(span(i))*TILE
	return head(i).move_toward(elbow(i),distance)+Vector2.DOWN*maxf(0.,distance-width)


func visible(d,p:Vector2)->bool:
	var cell:Vector2i=d.tile_at(p)
	if d.cave.solid(cell.x,cell.y) or not d.surveyed(cell):return false
	var index:int=cell.y*d.cave.width+cell.x+d.cave.half_width
	return index>=0 and index<d.sight.visible.size() and d.sight.visible[index]!=0


func near(d,p:Vector2,r:=30.)->bool:
	return d.actor.distance_squared_to(p)<=r*r and visible(d,p) and d.fauna._visible(d.actor,p)


func obstruction(d,i:int)->Vector2:
	# Nearest to the central shaft first, not the far side of a wall.
	for n in range(1,absi(span(i))+1):
		var p:=elbow(i)+Vector2.RIGHT*(n*signi(span(i))*TILE)
		var cell:Vector2i=d.tile_at(p)
		if d.cave.solid(cell.x,cell.y):return p
	return Vector2.INF


func primed()->bool:
	return task.hot>=length_px(HOT) and task.cold>=length_px(COLD)


func feeding(d)->bool:
	if task.variant==0:return task.valve
	return near(d,plate(),12.) and absf(d.actor.y-anchor.y)<7.


func workable()->bool:
	return task.heat>=MIN_HEAT and task.heat<=MAX_HEAT


func _cue(d,p:Vector2,tint:Color,sound:="seal")->void:
	d.view.ring(p,tint,27,.34)
	d.view.burst(p,tint,11,43.)
	Sound.fx(sound)


func _hints()->String:
	var control:="E 开关火闸" if site.variant==0 else "踩亮侧方风箱升温，离开降温"
	return control+"  ·  橙温区拉坯\n横钻压釉镜，向上钻开鸣腔。成形后 L 淬火。"


func tip(d,p:Vector2)->String:
	if task.get("returning",false):return ""
	if live() and primed() and near(d,anchor,38.):
		if p.distance_to(anchor+DIAL_OFFSET)<15.:return "橙区可塑形。冲到红区尽头会炸坯。\n"+_hints()
		if p.distance_to(anchor+PREVIEW_OFFSET)<14.:
			if absf(task.shape)>=1.:return site.choices[int(task.shape>0.)]+"  ·  橙温区按 L 淬火"
			return _hints()
	if visible(d,anchor) and p.distance_to(anchor)<17.:
		if task.is_empty():return site.title+"  ·  靠近开窑\n上探两层，近钻熔封，直射泉阀。\n"+_hints()
		if task.feed!=3:return "循双管上探  ·  贴近钻开熔封，直射蓝色泉阀"
		if not primed():return "沿管道检查，钻开挡流的岩石"
		return _hints()
	if not live():return ""
	if task.variant and visible(d,plate()) and p.distance_to(plate())<13.:
		return "逆压风箱  ·  站在风箱上升温，移回轮盘拉坯"
	for i in 2:
		if not visible(d,head(i)) or p.distance_to(head(i))>16.:continue
		if opened(i):return "熔管已通" if i==HOT else "泉管已通"
		return "熔封  ·  贴近，用钻头磨开" if i==HOT else "泉阀  ·  瞄准蓝芯，脉冲枪直射"
	return ""


func use(d,pointer:=Vector2.INF)->bool:
	if task.get("returning",false) or d.hp<=0 or d.recovering or not near(d,anchor,33.):return false
	if pointer.is_finite() and pointer.distance_to(anchor)>16.:return false
	if task.is_empty():
		var plan:=layout(d.cave,d.tile_at(anchor),site.variant)
		if plan.is_empty():
			_cue(d,anchor,FLAME,"deny")
			return true
		task=plan.merged({"variant":site.variant,"feed":0,"clay":0.,"hot":0.,"cold":0.,
			"heat":0.,"shape":0.,"valve":false,"flow":0.,"returning":false})
		_cue(d,anchor,CLAY)
		return true
	if task.variant==0 and primed() and task.flow==0.:
		task.valve=not task.valve
		_cue(d,anchor,FLAME if task.valve else BRINE,"servo")
		return true
	return false


func on_drill(d,aim:Vector2,dt:float)->void:
	if not live() or task.flow>0:return
	if not opened(HOT) and near(d,head(HOT),33.):
		var rel:Vector2=head(HOT)-d.actor
		if rel.length()>10. and (rel.dot(aim)<=0 or absf(rel.cross(aim))>11.):return
		task.clay=minf(1.,task.clay+dt*2.8)
		if task.clay>=1.:
			task.feed|=1
			_cue(d,head(HOT),FLAME,"break")
		return
	if not primed() or not near(d,anchor,25.) or not workable():return
	var sign_press:=1. if aim.y<-.76 else (-1. if absf(aim.x)>.76 else 0.)
	if sign_press==0.:return
	var previous:float=task.shape
	task.shape=clampf(previous+sign_press*dt*1.82,-1.,1.)
	if absf(task.shape)>=1. and absf(previous)<1.:_cue(d,anchor,CLAY,"bell")


func on_shot(d,direction:Vector2,travel:=0.)->void:
	if not live() or opened(COLD) or travel<=0. or d.projectiles.modes.has(d.weapon_stats().id):return
	var target:=head(COLD)
	var dist:Vector2=target-d.actor
	if dist.dot(direction)<=0. or dist.dot(direction)>travel+.001 or absf(dist.cross(direction))>9.:return
	if not near(d,target,d.weapon_stats().reach):return
	task.feed|=2
	_cue(d,target,BRINE)


func lamp(d)->void:
	if not live() or task.flow>0. or not primed() or not near(d,anchor,28.):return
	if not workable() or absf(task.shape)<1.:
		_cue(d,anchor,FLAME,"deny")
		return
	task.valve=false
	task.flow=.001
	_cue(d,anchor,BRINE,"hiss")


func _feed(d,i:int,dt:float)->void:
	if not opened(i):return
	var front:=level(i)
	var max_length:=length_px(i)
	if front>=max_length:return
	var falling:=maxf(0.,front-absi(span(i))*TILE)
	var next:=minf(max_length,front+dt*((152. if i==HOT else 215.)+sqrt(450.*falling)))
	var position:=pipe(i,next)
	var cell:Vector2i=d.tile_at(position)
	if d.cave.solid(cell.x,cell.y):return
	if i==HOT:task.hot=next
	else:task.cold=next
	if next>=max_length:_cue(d,anchor,FLAME if i==HOT else BRINE,"servo")


func rail(d,drop:float)->float:
	if not live() or drop<=0.:return drop
	for i in [HOT,COLD,-1]:
		var p:=anchor if i<0 else elbow(i)
		var gap:float=p.y+10.-d.FOOT.y-d.actor.y
		if gap<-.01 or gap>=drop:continue
		var width:=0. if i<0 else span(i)*TILE
		var side:float=d.actor.x-anchor.x
		var lip:=33. if i<0 else 9.
		if side>=minf(0.,width)-lip and side<=maxf(0.,width)+lip:return maxf(0.,gap)
	return drop


func tick(d,dt:float)->void:
	if task.is_empty():
		if near(d,anchor,32.):use(d)
		return
	if not live() or d.hp<=0 or d.recovering:return
	if task.flow>0.:
		task.flow=minf(DOUSE,task.flow+dt)
		task.heat=maxf(0.,task.heat-2.1*dt)
		if task.flow>=DOUSE:
			_cue(d,anchor,GLAZE)
			opened_at=d.elapsed
			complete(d,int(task.shape>0))
		return
	_feed(d,HOT,dt)
	_feed(d,COLD,dt)
	if not primed():return
	var burning:=feeding(d)
	var before:float=task.heat
	task.heat=clampf(before+dt*(.54 if burning else -.092),0.,1.)
	if before<1. and task.heat>=1.:
		task.valve=false
		task.heat=.27
		task.shape=0.
		d.view.quake(1.9)
		_cue(d,anchor,FLAME,"blast")


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	Art.paint(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if live():Art.foreground(self,d,c,cam,t)
