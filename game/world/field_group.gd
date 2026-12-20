extends RefCounted
## Shared dispatch for physical sites. Only active tasks enter a save.
var parts:Dictionary={}


func packed()->Dictionary:
	var data:={}
	for i in parts:
		if not parts[i].task.is_empty():data[str(i)]=parts[i].task.duplicate(true)
	return data


func use(d,pointer:=Vector2.INF)->bool:
	for part in parts.values():
		if not part.task.get("returning",false) and part.use(d,pointer):return true
	return false


func tip(d,p:Vector2)->String:
	for part in parts.values():
		if part.task.get("returning",false):continue
		var text:String=part.tip(d,p)
		if not text.is_empty():return text
	return ""


func paint(d,c:CanvasItem,cam:Vector2,t:float)->void:
	for part in parts.values():part.paint(d,c,cam,t)


func foreground(d,c:CanvasItem,cam:Vector2,t:float)->void:
	for part in parts.values():part.foreground(d,c,cam,t)


func tick(d,dt:float)->void:
	for part in parts.values():
		if d.hp>0 and not part.task.get("returning",false):part.tick(d,dt)


func lamp(d)->void:
	for part in parts.values():
		if not part.task.get("returning",false):part.lamp(d)


func on_shot(d,direction:Vector2,travel:=0.)->void:
	for part in parts.values():
		if not part.task.get("returning",false):part.on_shot(d,direction,travel)


func on_drill(d,aim:Vector2,dt:float)->void:
	for part in parts.values():
		if not part.task.get("returning",false):part.on_drill(d,aim,dt)


func rail(d,drop:float)->float:
	for part in parts.values():drop=part.rail(d,drop)
	return drop
