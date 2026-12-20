extends "res://game/world/chapter_base.gd"

const Art=preload("res://game/world/forge_chapter_art.gd")
const SITES:=[{"port":10,"x":-40,"y":95,"title":"逆火铸钟鳐","icon":"igniter",
	"hint":"收绳躲横波，瞄准青色鳍锁。连躲两次回响后击心炉。高位收尾冷锻，低位回火。",
	"note":"熔炉再度闪亮。铜钟腹中藏着一串鲸歌般的航标。",
	"choices":["冷锻","回火"]}]


func valid()->bool:
	if task.is_empty():return true
	if not task.get("lit") is bool or not task.lit:return false
	if task.has("returning"):
		return task.size()==3 and task.returning==true and task.get("choice") in [0,1]
	return task.size()==1


func setup(d)->void:
	if d.fauna.dens.ringing() and (task.is_empty() or task.get("returning",false)):
		d.fauna.dens.leave(d.fauna)
	if not task.get("returning",false) and not d.fauna.dens.ringing():task={}


func _visible(d)->bool:
	var cell:=Vector2i(site.x,site.y)
	if d.cave.solid(cell.x,cell.y) or not d.surveyed(cell):return false
	var i:int=cell.x+d.cave.half_width+cell.y*d.cave.width
	return i>=0 and i<d.sight.visible.size() and d.sight.visible[i]!=0


func tip(d,p:Vector2)->String:
	if not task.is_empty() or p.distance_to(anchor)>14 or not _visible(d):return ""
	return site.title+"  ·  E 敲钟\n"+site.hint


func use(d,pointer:=Vector2.INF)->bool:
	if not task.is_empty() or d.hp<=0 or d.recovering or d.actor.distance_to(anchor)>31:return false
	if pointer.is_finite() and pointer.distance_to(anchor)>14:return false
	if not _visible(d) or not d.fauna._visible(d.actor,anchor):return false
	if d.fauna.hunting() or d.fauna.boss_active or not d.hearth.task.is_empty():
		d.hint("先结束当前遭遇",1.7)
		return true
	if not d.fauna.dens.start(d.fauna,anchor,site):
		d.hint("先清出钟口上方四米",1.7)
		return true
	task={"lit":true}
	return true


func tick(d,_dt:float)->void:
	if task.is_empty() or task.get("returning",false):return
	var den=d.fauna.dens
	if den.result>=0:
		complete(d,den.result)
	elif not den.ringing():
		task={}
		d.hint("钟声消散  ·  可再次敲钟",1.6)


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	if task.is_empty() and _visible(d):Art.dial(c,anchor-cam,t)
