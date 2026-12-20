extends "res://game/world/reef_base.gd"
## Only a deliberate interaction wakes this roost. Five stable brood IDs
## persist on the ordinary fauna. Cleared IDs are retained even on retreat.
const ALL:=31
const RANGE:=27.
const HONEY:=Color("ffce77")
const MINT:=Color("87ffec")
const PURPLE:=Color("be9bff")
var team:Array=[]
var last_launch:=0.


func setup(d)->void:
	team=d.fauna.mobs


func valid()->bool:
	if task.is_empty():return true
	if not task.get("opened") is bool:return false
	if not task.get("live") is int or task.live<0 or task.live>ALL:return false
	if not (task.get("cut") is float or task.get("cut") is int) or not is_finite(task.cut) or task.cut<0 or task.cut>1:return false
	if task.get("returning",false):return task.cut==1. and task.live==0 and task.get("choice")==0
	return not task.has("choice")


static func valid_save(s:Dictionary)->bool:
	var run:Variant=s.dive.get("reef",{}).get("4",{})
	if not run is Dictionary or not s.dive.get("foes",[]) is Array:return false
	var live:=0
	for m in s.dive.get("foes",[]):
		if not m is Dictionary or not m.has("reef_bat"):continue
		if not m.reef_bat is int or m.reef_bat not in range(5):return false
		if m.get("kind")!="bat" or not m.get("hp") is int or m.hp<=0:return false
		var bit:=1<<int(m.reef_bat)
		if live&bit:return false
		live|=bit
	if run.is_empty():return live==0
	var cleared:int=s.world.get("atlas",{}).get("nest_cleared",0)
	if run.get("live")!=live or (live&cleared)!=0:return false
	if run.get("opened",false) and (cleared&7)!=7:return false
	if not run.get("opened",false) and live&24:return false
	if (cleared&24) and (cleared&7)!=7:return false
	return cleared==ALL or (run.get("cut")==0 and not run.get("returning",false))


func bank(game)->void:
	if task.is_empty() or task.live==0:return
	var left:=0
	for m in team:
		if m.has("reef_bat") and m.hp>0:left|=1<<int(m.reef_bat)
	var down:=int(task.live)&~left
	if down:
		var atlas:Dictionary=game.s.world.atlas
		atlas.nest_cleared=int(atlas.get("nest_cleared",0))|down
	task.live=left


func _cleared()->int:
	return Game.s.world.atlas.get("nest_cleared",0)


func _seen(d)->bool:
	if d.cave.solid(site.x,site.y) or not d.surveyed(Vector2i(site.x,site.y)):return false
	var k:int=site.y*d.cave.width+d.cave.half_width+site.x
	return k<d.sight.visible.size() and d.sight.visible[k]!=0


func _here(d)->bool:
	return d.actor.distance_squared_to(anchor)<=RANGE*RANGE and _seen(d) and d.fauna._visible(d.actor,anchor)


func _hatch(d)->void:
	var missing:=(ALL if task.opened else 7)&~(_cleared()|int(task.live))
	if missing==0:return
	# Prefer the natural side vault. A narrow shaft still works. Never
	# carve a room or overlap a newly hatched bat with an existing one.
	var side:int=1 if site.variant else -1
	var cells:=[Vector2i(2*side,-2),Vector2i(-side*2,-3),Vector2i(side*3,-1),
		Vector2i(-side*3,-1),Vector2i(side*2,1)]
	if task.opened:cells=[Vector2i(0,-1),Vector2i(0,-7)]+cells
	for j in range(2,9):cells.append(Vector2i(0,-j))
	for offset:Vector2i in cells:
		if missing==0:break
		var cell:=Vector2i(site.x,site.y)+offset
		var p:Vector2=d.center_of(cell)
		if d.actor.distance_to(p)<29 or not d.fauna._free(p) or not d.fauna._visible(anchor,p):continue
		var full:=false
		for other in team:
			if other.p.distance_squared_to(p)<17.*17.:
				full=true
				break
		if full:continue
		var i:=0
		while (missing&(1<<i))==0:i+=1
		var m:Dictionary=d.fauna.add("bat",cell)
		m.reef_bat=i
		m.wake=true
		m.cool=.24+.12*i
		task.live|=1<<i
		missing&=~(1<<i)
		d.view.burst(p,PURPLE,6,44)


func use(d,pointer:=Vector2.INF)->bool:
	if d.hp<=0 or d.recovering or task.get("returning",false):return false
	if pointer.is_finite() and not _pointed(pointer):return false
	if not _here(d):return false
	if task.is_empty():
		task={"live":0,"cut":0.,"opened":false,"returning":false}
		_hatch(d)
		d.view.ring(anchor,PURPLE,44,.45)
		Sound.fx("charge")
	elif task.cut>=1. and _cleared()==ALL:
		d.view.burst(anchor,HONEY,18,57)
		complete(d,0)
	else:d.hint("晶翼蝠还在守巢" if _cleared()!=ALL else "晶丝未断",1.2)
	return true


func tick(d,dt:float)->void:
	if task.is_empty():return
	var was:int=_cleared()
	bank(Game)
	if was!=_cleared() and pod_ready():d.hint("晶粉向上飘了  ·  4 m",1.8)
	if d.actor.distance_squared_to(anchor)>180.*180.:
		# Release only surviving guardians, never simulate a kill.
		for m in team.duplicate():
			if m.has("reef_bat"):team.erase(m)
		task={}
		return
	last_launch=maxf(0,last_launch-dt)
	if last_launch<=0. and not pod_ready() and (int(task.live)|_cleared())!=ALL:
		_hatch(d)
		last_launch=.28


func on_drill(d,aim:Vector2,dt:float)->void:
	if pod_ready() and aim.dot(pod_direction())>.84 and d.actor.distance_to(pod())<22. and d.fauna._visible(d.actor,pod()):
		task.opened=true
		_hatch(d)
		d.view.burst(pod(),HONEY,15,65)
		Sound.fx("bell")
		return
	if task.is_empty() or task.cut>=1. or _cleared()!=ALL or aim.y>-.90 or not _here(d):return
	task.cut=minf(1.,task.cut+dt/.24)
	if task.cut>=1.:
		Sound.fx("bell")
		d.view.burst(anchor-Vector2(0,12),MINT,14,48)


func tip(d,p:Vector2)->String:
	if pod_ready() and p.distance_to(pod())<26 and d.surveyed(d.tile_at(pod())):
		return "孵化囊  ·  靠近后向%s钻开"%("右" if site.variant else "左")
	if task.get("returning",false) or not _pointed(p) or not _seen(d):return ""
	if task.is_empty():return "晶翼巢  ·  E 惊巢，远离可撤退" if _cleared()!=ALL else "晶翼巢  ·  E 检查晶丝"
	if pod_ready():return "向上收绳 4 米，横钻孵化囊。"
	if _cleared()!=ALL:return "晶翼巢  ·  清除晶翼蝠，井道太窄可向上开道。"
	return "晶翼巢  ·  E 收取晶翅" if task.cut>=1. else "晶翼巢  ·  在巢边向上钻断晶丝"


func pod()->Vector2:
	return anchor-Vector2(0,80)


func pod_direction()->Vector2:
	return Vector2.RIGHT if site.variant else Vector2.LEFT


func pod_ready()->bool:
	return not task.is_empty() and not task.opened and _cleared()!=ALL and (_cleared()&7)==7


func roost()->Vector2:
	return anchor+Vector2(0,8)


func _pointed(p:Vector2)->bool:
	return p.distance_to(anchor)<=16. or p.distance_to(roost())<=23.


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if pod_ready() and d.surveyed(d.tile_at(pod())):
		var at:=pod()-cam+pod_direction()*13.
		preload("res://game/world/reef_nest_art.gd").pod(c,at,pod_direction(),t)
	if not _seen(d):return
	preload("res://game/world/reef_nest_art.gd").paint(self,c,cam,t)
