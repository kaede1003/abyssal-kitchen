extends RefCounted
## Boundary between the simulation and the input policies. No entity objects,
## object IDs, map, route seed, loot, tile type or arbitrary hint text.
## The same signals must be on the active task's player-facing instrument.
const SWITCHES:=["use","done","on","ring"]
const LAMPS:=["stars","gear"]


static func screen(d,goal:int,choice:int,target:int,signs:Dictionary)->Dictionary:
	var solid:={}
	var here:Vector2i=d.tile_at(d.actor)
	for y in range(-3,4):
		for x in range(-3,4):
			var rel:=Vector2i(x,y)
			var at:=here+rel
			if abs(at.x)>d.cave.half_width or at.y<0 or at.y>d.cave.depth:continue
			var k:int=at.y*d.cave.width+at.x+d.cave.half_width
			if d.sight.visible[k]!=0:solid[rel]=d.cave.solid(at.x,at.y)
	return {"x":d.actor.x,"y":d.actor.y,"vx":d.vel.x,"vy":d.vel.y,"depth":d.depth,
		"face":d.facing,"target":target,"goal":goal,"choice":choice,
		"grounded":d.grounded,"wet":d.wet(),"climbing":d.climbing,"suspended":d.suspended,
		"oxygen":d.oxygen,"hp":d.hp,"hp_max":d.hp_max,"jet":d.jet_fuel,"elapsed":d.elapsed,
		"solid":solid,"sign":_panel(signs)}


static func _panel(raw:Dictionary)->Dictionary:
	var out:={}
	for k in raw:
		var v:Variant=raw[k]
		if k=="phase" and v is String:out[k]=v
		elif k in SWITCHES and v is bool:out[k]=v
		elif k in LAMPS and v is int:out[k]=v
		elif k in ["compass","aim"] and v is Vector2i and absi(v.x)<=1 and absi(v.y)<=1:out[k]=v
		else:push_error("Unsupported task instrument: "+str(k))
	return out


static func target_depth(goal:int)->int:
	if goal>=206:return preload("res://game/world/chapters.gd").manifest(Game.s)[goal-201].y
	if goal in [126,181]:return goal
	for task in preload("res://game/world/depth_events.gd").entries(Game.s):
		if task.id==("cargo" if goal==107 else "lens"):return task.y
	return 0


static func legacy(d,goal:int)->Dictionary:
	if goal in [181,126]:
		if not d.lifeboat.phase:return {}
		return {"phase":d.lifeboat._stage(),"done":d.lifeboat.returning}
	var stove=d.saga.parts[7]
	if stove.task.is_empty():return {}
	var hover:String=stove.tip(d,d.actor)
	var gear:=-1
	for i in 4:
		if hover.begins_with(["晨星","航星","归星","北辰"][i]):gear=i
	var recorded:bool=d.hint_time>0 and d.hint_text.begins_with("警报已录好")
	return {"phase":"recorded" if recorded else "wheel","gear":gear,"on":hover.contains("已亮"),
		"ring":hover.contains("穿过青环"),"done":stove.task.get("returning",false)}
