extends "res://game/world/chapter_base.gd"
## The low-gravity dock follows a clearable seam above the winch. A brake
## holds the last good position if the sling slips. No terrain is replaced.
const Ink=preload("res://game/world/tow_run_art.gd")
const CELL:=20.
const CYAN:=Color("77edff")
const AMBER:=Color("ffcb69")
const RED:=Color("ff7368")
const MINT:=Color("89ffd0")
enum { HOIST, CROSS, RECEIPT }


func whale()->bool:
	return site.cargo==1


func live()->bool:
	return not task.is_empty() and not task.get("returning",false)


func valid()->bool:
	if task.is_empty():return true
	for k in ["phase","cargo","rise","west","east","call","dock"]:
		if not task.get(k) is int:return false
	for k in ["lift","x","speed","stress"]:
		if not (task.get(k) is float or task.get(k) is int) or not is_finite(task[k]):return false
	if not task.get("hold") is bool or not task.get("returning") is bool:return false
	if task.size()!=13+int(task.returning) or task.cargo!=site.cargo or task.phase not in [HOIST,CROSS,RECEIPT]:return false
	if task.rise not in range(5,12) or task.west not in range(3,10) or task.east not in range(3,10):return false
	if task.stress<0. or task.stress>=1. or absf(task.speed)>166.:return false
	if task.lift<0. or task.lift>height() or task.x< -task.west*CELL or task.x>task.east*CELL:return false
	if task.call not in [-1,0,1] or task.dock not in [-1,0,1]:return false
	if task.call!=0 and (not whale() or task.phase!=CROSS):return false
	if task.hold and (task.phase==RECEIPT or task.speed!=0. or task.call!=0):return false
	if task.phase==HOIST:
		if task.x!=0. or task.speed<0 or task.lift>=height():return false
	elif task.lift!=height():return false
	if task.phase==RECEIPT:
		if task.dock==0 or task.speed!=0. or task.x!=span(task.dock) or task.stress!=0.:return false
		if task.returning:return task.get("choice")==int(task.dock>0)
	elif task.dock!=0 or task.returning:return false
	return not task.has("choice")


static func plan(cave,point:Vector2i)->Dictionary:
	# Reserve both outcomes, preferring existing galleries with a little
	# crust to open. The deck itself is just a one-way landing surface.
	var best:={}
	var high:=-INF
	for rise in range(5,12):
		var row:=point.y-rise
		var widths:=[]
		var quality:float=-.38*absf(rise-8)
		for side:int in [-1,1]:
			var width:=0
			for i in range(1,10):
				var x:=point.x+side*i
				var tile:String=cave.tile(x,row)
				if tile=="gate" or (cave.solid(x,row) and cave.hardness(x,row)<=0):break
				if cave.sites.pieces.has(Vector2i(x,row)):break
				quality+=.73 if cave.solid(x,row) else .24
				if tile in ["lava","swamp","sand"]:quality-=2.2
				if tile=="water":quality-=.34
				width=i
			widths.append(width)
		if mini(widths[0],widths[1])<3:continue
		quality+=mini(widths[0],widths[1])*.7
		if quality>high:
			high=quality
			best={"rise":rise,"west":widths[0],"east":widths[1]}
	return best


func height()->float:
	return CELL*task.rise


func span(side:int)->float:
	return CELL*side*(task.east if side>0 else task.west)


func pulley()->Vector2:
	return anchor+Vector2.UP*height()


func dock(side:int)->Vector2:
	return pulley()+Vector2.RIGHT*span(side)


func load_at()->Vector2:
	if task.is_empty():return anchor
	return anchor+Vector2(task.x,-task.lift)


func visible(d,p:Vector2)->bool:
	var cell:Vector2i=d.tile_at(p)
	if not d.surveyed(cell) or d.cave.solid(cell.x,cell.y):return false
	var k:int=cell.y*d.cave.width+d.cave.half_width+cell.x
	return k>=0 and k<d.sight.visible.size() and d.sight.visible[k]!=0


func near(d,p:Vector2,r:=27.)->bool:
	return d.actor.distance_squared_to(p)<=r*r and visible(d,p) and d.fauna._visible(d.actor,p)


func blocked(d,side:int)->Vector2:
	var span_cells:int=task.east if side>0 else task.west
	for i in range(1,span_cells+1):
		var pos:=pulley()+Vector2.RIGHT*(side*CELL*i)
		var cell:Vector2i=d.tile_at(pos)
		if d.cave.solid(cell.x,cell.y):return pos
	return Vector2.INF


func lane(d)->int:
	return 1 if d.actor.x>=anchor.x else -1


func prompt()->String:
	if task.is_empty():return "E 接上吊索" if not whale() else "E 打开育鲸舱"
	if task.returning:return "交接完成"
	if task.phase==RECEIPT:return "带回执回到下方井心，E 签收"
	if task.hold:
		if whale():return "靠近幼鲸按 L 安抚" if task.phase==HOIST else "凿通一侧泊位，在泊位按 L 引鲸"
		return "脱钩  ·  靠近重舱按 E 重新挂索"
	if task.phase==HOIST:
		return "收绳带幼鲸升到浮桥，别把它落下" if whale() else "收绳吊起重舱，索芯变红就松手"
	if whale():return "引鲸入泊，再按 E 交接"
	return "横向凿通一侧泊位，拖舱到灯下交接"


func tip(d,p:Vector2)->String:
	if task.get("returning",false):return ""
	if p.distance_to(anchor)<16 and visible(d,anchor):return site.title+"  ·  "+prompt()
	if task.is_empty():return ""
	if p.distance_to(load_at())<16 and visible(d,load_at()):return prompt()
	if task.phase==CROSS:
		for s:int in [-1,1]:
			if p.distance_to(dock(s))<16 and visible(d,dock(s)):
				return ("西泊" if s<0 else "东泊")+"  ·  "+("E 交接" if moored(s) else prompt())
	return ""


func _cue(d,p:Vector2,hue:Color,text:String,sound:="seal")->void:
	d.view.ring(p,hue,27,.38)
	d.view.burst(p,hue,12,44.)
	d.hint(text,2.4)
	Sound.fx(sound)


func moored(side:int)->bool:
	return absf(span(side)-task.x)<=11. and not task.hold


func _touch(d,p:Vector2,pointer:Vector2)->bool:
	return (not pointer.is_finite() or p.distance_to(pointer)<=17.) and near(d,p)


func use(d,pointer:=Vector2.INF)->bool:
	if d.recovering or d.hp<=0 or task.get("returning",false):return false
	if task.is_empty():
		if not _touch(d,anchor,pointer):return false
		var route:=plan(d.cave,d.tile_at(anchor))
		if route.is_empty():
			d.hint("两侧岩层封死，先清开上方横道。")
			return true
		task=route.merged({"cargo":site.cargo,"phase":HOIST,"lift":0.,"x":0.,"speed":0.,
			"stress":0.,"hold":whale(),"call":0,"dock":0,"returning":false})
		_cue(d,anchor,CYAN if whale() else AMBER,prompt())
		return true
	if task.phase==RECEIPT:
		if not _touch(d,anchor,pointer) or absf(d.actor.x-anchor.x)>8.:return false
		complete(d,int(task.dock>0))
		d.view.burst(anchor,MINT,23,69.)
		return true
	if task.hold and not whale() and _touch(d,load_at(),pointer):
		task.hold=false
		_cue(d,load_at(),AMBER,prompt(),"servo")
		return true
	if task.phase!=CROSS:return false
	var s:=lane(d)
	if not _touch(d,dock(s),pointer):return false
	if not moored(s) or blocked(d,s).is_finite():
		d.hint("先凿通漂浮轨道" if blocked(d,s).is_finite() else prompt())
		return true
	task.phase=RECEIPT
	task.dock=s
	task.call=0
	task.x=span(s)
	task.speed=0.
	task.stress=0.
	_cue(d,dock(s),MINT,prompt(),"bell")
	return true


func lamp(d)->void:
	if not live() or not whale() or d.hp<=0 or d.recovering:return
	if task.phase==HOIST:
		if not task.hold or not near(d,load_at()):return
		task.hold=false
		_cue(d,load_at(),CYAN,prompt())
	elif task.phase==CROSS:
		var s:=lane(d)
		if not near(d,dock(s)):
			d.hint("到泊位的引航灯下再按 L")
			return
		if blocked(d,s).is_finite():
			d.hint("幼鲸过不去，凿开桥上的岩石。")
			return
		task.call=s
		task.hold=false
		_cue(d,dock(s),CYAN,prompt(),"bubble")


func _tension(d,gap:float,dt:float)->bool:
	var limit:=64. if whale() else 44.
	var red:=gap>limit
	var before:float=task.stress
	task.stress=clampf(before+dt*(2.65 if red else -4.),0.,1.)
	if before<.16 and task.stress>=.16:
		d.view.ring(load_at(),RED,18,.24)
		Sound.fx("alarm")
	if task.stress<1.:return false
	task.stress=0.
	task.hold=true
	task.speed=0.
	task.call=0
	_cue(d,load_at(),RED,prompt(),"deny")
	return true


func _hoist(d,dt:float)->void:
	var gap:float=load_at().y-d.actor.y
	if _tension(d,maxf(gap,absf(d.actor.x-anchor.x)),dt):return
	# The ratchet holds on release. A calf swims faster once it can see
	# the pilot's lamp, while the ballast cannot keep up with a hard reel.
	var goal:=clampf((gap-4.)*(8. if whale() else 5.8),0.,157. if whale() else 82.)
	task.speed=move_toward(task.speed,goal,dt*(580. if whale() else 360.))
	var next:=minf(height(),task.lift+task.speed*dt)
	if not d.rope.clear(load_at(),anchor+Vector2.UP*next,Vector2(4,4)):
		task.speed=0.
		return
	task.lift=next
	if next<height():return
	task.phase=CROSS
	task.speed=0.
	task.stress=0.
	task.hold=whale()
	_cue(d,pulley(),CYAN if whale() else AMBER,prompt(),"bell")


func _drift(d,dt:float)->void:
	var pos:=load_at()
	if not whale() and _tension(d,pos.distance_to(d.actor),dt):return
	var target:float=span(task.call) if whale() else clampf(d.actor.x-anchor.x,span(-1),span(1))
	var gap:float=target-task.x
	var cap:=154. if whale() else 108.
	task.speed=move_toward(task.speed,clampf(gap*(9. if whale() else 6.),-cap,cap),dt*(650. if whale() else 460.))
	var next:=clampf(task.x+task.speed*dt,span(-1),span(1))
	if not d.rope.clear(pos,pulley()+Vector2.RIGHT*next,Vector2(5,5)):
		task.speed=0.
		return
	task.x=next


func rail(d,drop:float)->float:
	if not live() or task.phase==HOIST or drop<=0.:return drop
	var x:float=d.actor.x-anchor.x
	if x<span(-1)-8. or x>span(1)+8.:return drop
	var gap:float=pulley().y+10.-d.FOOT.y-d.actor.y
	return maxf(0.,gap) if gap>=-.012 and gap<drop else drop


func tick(d,dt:float)->void:
	if not live() or task.hold or task.phase==RECEIPT or d.recovering or d.hp<=0:return
	if task.phase==HOIST:_hoist(d,dt)
	else:_drift(d,dt)


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	Ink.paint(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if live():Ink.foreground(self,d,c,cam,t)
