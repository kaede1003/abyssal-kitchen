extends RefCounted
## One live scene per unfinished site in this district. Save only JSON
## primitives in task. Coordinates and art derive from the active chart.
var site:Dictionary={}
var anchor:=Vector2.ZERO
var task:Dictionary={}


func valid()->bool:
	return true


func setup(_d)->void:
	pass


func use(_d,_pointer:=Vector2.INF)->bool:
	return false


func tick(_d,_dt:float)->void:
	pass


func on_shot(_d,_direction:Vector2,_travel:=0.)->void:
	pass


func on_drill(_d,_aim:Vector2,_dt:float)->void:
	pass


func lamp(_d)->void:
	pass


func tip(_d,_p:Vector2)->String:
	return ""


func paint(_d,_c:CanvasItem,_cam:Vector2,_t:float)->void:
	pass


func foreground(_d,_c:CanvasItem,_cam:Vector2,_t:float)->void:
	pass


func complete(d,choice:=0,fanfare:=true)->void:
	if task.get("returning",false) or d.hp<=0 or d.recovering:return
	task.returning=true
	task.choice=choice
	d.hint(site.title+"  ·  安全返航",2.2)
	if fanfare:Sound.fx("win")


func rail(_d,drop:float)->float:
	return drop
