extends "res://game/world/chapter_base.gd"
## A submerged galley with a single working return tube. Its four coupled
## gears sit on the same real shaft as the cooker. No terrain is cleared.
const Art=preload("res://game/world/trench_chapter_art.gd")
const SITES:=[{"port":18,"x":60,"y":169,"title":"昨日的餐桌","icon":"feast",
	"hint":"翻轮也会翻动相邻齿轮。点亮四颗星，把警报或晚餐送往昨天。",
	"note":"失事前收到的信号，竟然来自这间古老的机械厨房。",
	"choices":["回传警报","送去晚餐"],
	"endings":["昨天的你收到了警报。船绕过碎石带，小小的餐馆却留在星图上。",
		"昨日的餐盘空了。失事前的求救声里，多了一句「再来一碗」。"]}]
const LINKS:=[3,7,14,12]
const FULL:=15
const HEIGHT:=80.
const SEED_HEIGHT:=135.
const SPOON:=[Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP,Vector2.RIGHT]
const STARS:=["晨星","航星","归星","北辰"]
const RECIPE:=["星酵汤","深海釜饭","流火蟹串"]
const DISH:=["soup","rice","skewer"]
var flavour:=0
var glint:=0.0
var last_gear:=-1
var sending:=0.0
var side:=1


func setup(d)->void:
	flavour=posmod(d.cave.seed_id,3)
	# Project into the larger cavity beside the shaft. Do not open a
	# chamber by replacing ore, fluid, or the player's excavations.
	var bias:=0
	for dir:int in [-1,1]:
		for x in range(1,4):
			for y in range(-2,1):
				if not d.cave.solid(site.x+x*dir,site.y+y):bias+=dir
	side=-1 if bias<0 else 1


func booth()->Vector2:
	return anchor+Vector2(45*side,-15)


func _stove_at(p:Vector2)->bool:
	return p.distance_to(anchor)<=20. or Rect2(booth()-Vector2(29,26),Vector2(58,49)).has_point(p)


func valid()->bool:
	if task.is_empty():return true
	if not task.get("stars") is int or task.stars<0 or task.stars>FULL:return false
	if not task.get("caught") is bool or not task.get("returning") is bool:return false
	if not task.get("packet") is int or task.packet not in [-1,0,1]:return false
	if not task.get("stir") is int or task.stir<0 or task.stir>SPOON.size():return false
	if task.stir>0 and not task.caught:return false
	if task.stars!=FULL and (task.caught or task.packet!=-1):return false
	if task.packet==1 and task.stir!=SPOON.size():return false
	if task.stir==SPOON.size() and task.packet!=1:return false
	if task.returning:return task.packet>=0 and task.get("choice")==task.packet
	return not task.has("choice")


func wheel(i:int)->Vector2:
	return anchor-Vector2(0,40+60*i)


func visible(d,p:Vector2)->bool:
	var cell:Vector2i=d.tile_at(p)
	if d.cave.solid(cell.x,cell.y) or not d.surveyed(cell):return false
	var k:int=d.cave.width*cell.y+cell.x+d.cave.half_width
	return k>=0 and k<d.sight.visible.size() and d.sight.visible[k]!=0


func _near(d,p:Vector2,r:float)->bool:
	return d.actor.distance_squared_to(p)<=r*r and visible(d,p) and d.fauna._visible(d.actor,p)


func _signal(d)->bool:
	return _near(d,anchor-Vector2(0,HEIGHT),15.) and (d.climbing or d.suspended) and d.actor.y<anchor.y


func _initial(d)->int:
	# Different gears are jammed on each planet. Scramble by a legal
	# sequence rather than relying on random puzzle solvability.
	var pattern:int=[11,13,14,15][posmod(hash(Vector2i(d.cave.seed_id,931)),4)]
	var bits:=FULL
	for i in 4:
		if pattern&(1<<i):bits^=LINKS[i]
	return bits


func _prompt()->String:
	if task.is_empty():return "E 接通年代炉"
	if task.stars!=FULL:return "靠近齿轮按 E，翻动本轮和相邻轮。点亮四颗星。"
	if task.packet>=0:return SITES[0].choices[task.packet]+"  ·  在炉心按 E 发送"
	var cooking:="炉边用钻头按右、下、左、上、右搅拌" if task.caught else "下落接住星酵，再回炉搅拌"
	return "警报 · 收绳过青环，用脉冲枪向炉心直射\n晚餐 · "+cooking


func tip(d,p:Vector2)->String:
	if task.get("returning",false):return ""
	if _stove_at(p) and visible(d,anchor):
		return site.title+"  ·  "+_prompt()
	if task.is_empty():return ""
	if task.stars!=FULL:
		for i in 4:
			var at:=wheel(i)
			if p.distance_to(at)<17 and visible(d,at):
				return STARS[i]+"  ·  "+("已亮" if task.stars&(1<<i) else "熄灭")+"\n"+_prompt()
	else:
		var ring:=anchor-Vector2(0,HEIGHT)
		var seed_at:=anchor-Vector2(0,SEED_HEIGHT)
		if p.distance_to(ring)<19 and visible(d,ring):
			return "回传警报  ·  沿绳上升穿过青环，用脉冲枪向下直射炉心。"
		if not task.caught and p.distance_to(seed_at)<19 and visible(d,seed_at):
			return RECIPE[flavour]+"  ·  下落接住星酵，回炉用钻头顺时针搅拌。"
	return ""


func use(d,pointer:=Vector2.INF)->bool:
	if d.hp<=0 or d.recovering or task.get("returning",false):return false
	if not task.is_empty() and task.stars!=FULL:
		for i in 4:
			var p:=wheel(i)
			if pointer.is_finite() and pointer.distance_to(p)>17:continue
			if not _near(d,p,18.):continue
			task.stars^=LINKS[i]
			glint=.53
			last_gear=i
			for j in 4:
				if absi(j-i)<=1 and visible(d,wheel(j)):
					d.view.ring(wheel(j),Art.MINT if task.stars&(1<<j) else Art.BRASS,18,.26)
			Sound.fx("bell" if task.stars==FULL else "servo")
			if task.stars==FULL:
				d.hint("昨晚的最后一单  ·  回传警报，或送去晚餐",2.8)
				d.view.burst(p,Art.MINT,15,64)
			return true
	if pointer.is_finite() and not _stove_at(pointer):return false
	if not _near(d,anchor,23.):return false
	if task.is_empty():
		task={"stars":_initial(d),"caught":false,"stir":0,"packet":-1,"returning":false}
		Sound.fx("charge")
		d.view.ring(anchor,Art.BRASS,42,.45)
		d.hint("沉没的厨房  ·  沿绳向上，点亮四颗星",2.4)
	elif task.packet>=0:
		var packet:int=task.packet
		var color:Color=Art.MINT if packet==0 else Art.BRASS
		d.view.ring(anchor,color,72,.82)
		d.view.quake(2.4)
		d.view.burst(anchor,color,26,74)
		sending=d.elapsed+1.35
		complete(d,packet)
	else:
		d.hint(("星酵已备好  ·  回传警报，或送去晚餐" if task.caught else "回传警报，或送去晚餐") if task.stars==FULL else "齿轮相连  ·  点亮四颗星",2.0)
	return true


func tick(d,dt:float)->void:
	glint=maxf(0.,glint-dt)
	if task.is_empty() or task.stars!=FULL or task.caught or d.recovering:return
	var seed_at:=anchor-Vector2(0,SEED_HEIGHT)
	if not d.climbing and not d.suspended and d.vel.y>8. and _near(d,seed_at,16.):
		task.caught=true
		d.view.burst(seed_at,Art.BRASS,10,39)
		d.hint("星酵入锅  ·  回炉顺时针搅拌",2.0)
		Sound.fx("pickup")


func on_shot(d,direction:Vector2,travel:=0.)->void:
	if task.is_empty() or task.stars!=FULL or not _signal(d):return
	var item:Dictionary=d.weapon_stats()
	if not item.ranged or d.projectiles.modes.has(item.id):return
	var to:Vector2=anchor-d.actor
	if to.length()>item.reach or to.dot(direction)<=0. or absf(to.cross(direction))>7.5:return
	if to.dot(direction)>travel+.001 or not d.fauna._visible(d.actor,anchor):return
	task.packet=0
	task.stir=0
	d.view.beam(d.actor,anchor,Art.MINT,2.6,.23)
	d.view.ring(anchor,Art.MINT,30,.45)
	d.hint("警报已录好  ·  炉心确认",1.8)
	Sound.fx("seal")


func on_drill(d,aim:Vector2,_dt:float)->void:
	if not task.get("caught",false) or task.packet==1 or not _near(d,anchor,30.):return
	# A held direction advances at most one section. Aligning the four
	# highlights and closing the circle works with mouse, stick or J+WASD.
	if aim.dot(SPOON[task.stir])<.955:return
	task.stir+=1
	d.view.burst(anchor+aim*16,Art.BRASS,4,34)
	if task.stir==SPOON.size():
		task.packet=1
		d.hint(RECIPE[flavour]+"  ·  炉心确认",1.8)
		Sound.fx("cook")
		d.view.ring(anchor,Art.BRASS,34,.36)
	else:Sound.fx("select")


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	Art.paint(self,d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	Art.foreground(self,d,c,cam,t)
