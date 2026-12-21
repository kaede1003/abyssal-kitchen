extends Node
## Upgrade path for active old encounters and partially generated charts.
const Cave=preload("res://game/world/caverns.gd")
const Dens=preload("res://game/world/deep_hunt.gd")
const Stories=preload("res://game/core/planet_stories.gd")
const Journey=preload("res://game/core/journey.gd")
var failures:=0
var checks:=0


func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)


func _old_chart()->void:
	Game.new_game("story",42)
	Game.s.world.atlas.erase("gulf")
	var c:=Cave.new()
	c.setup(Game.cave_seed(),0,1,Game.s.world,Game.s.warden)
	var shallow:Dictionary
	var deep:Dictionary
	for room in c.sites.rooms:
		if room.micro:continue
		if room.origin.y<60:shallow=room
		if room.origin.y>=80:deep=room
	var routes:=Dens.routes(Game.s)
	check(routes.size()==3 and routes.all(func(row):return row.y>=86),"Old world uses deep halls")
	var old:={"hunt":"ram","room_id":shallow.id,"hp":111}
	old.p=(Vector2(shallow.chest)+Vector2(0.5,0.5))*c.TILE
	old.home=old.p
	old.floor_y=old.p.y
	var f:={"mobs":[{"kind":"bat"},old],"dive":{"cave":c}}
	var dens:=Dens.new()
	dens.setup(f)
	check(not dens.running() and f.mobs==[{"kind":"bat"}],"Retire only the shallow encounter")
	check(not Game.s.world.has("hunt_marks"),"No unearned kill")
	deep.state.open=true
	deep.state.looted=true
	old.room_id=deep.id
	old.home=(Vector2(deep.chest)+Vector2(-4.5,0.5))*c.TILE
	old.floor_y=old.home.y
	f.mobs.append(old)
	dens.setup(f)
	check(not dens.running(),"Reject a shallow body with a deep home")
	old.p=old.home
	f.mobs.append(old)
	dens.setup(f)
	check(dens.running() and dens.active.hp==111,"Keep a legitimate deep fight at its saved HP")
	Game.s.world.hunt_marks={"ram":1}
	dens.setup(f)
	check(not dens.running() and dens.dens[0].done,"A saved trophy still suppresses a rematch")
	Game.s.world.atlas.traces={"hunt/ram":1}
	check(Journey.solved(Game.s,4),"Old flight proof remains valid")
	Game.s.world.atlas.traces={"elite/26":1,"elite/58":1,"elite/92":1}
	check(Journey.solved(Game.s,4),"Three elites remain an independent route")


func _sparse_charts()->void:
	var s:={"seed_id":51,"boss_dead":true,"debrief":{"depth":113},
		"world":{"journey":true,"district":3,"atlas":{},"continent":{"story":false}}}
	var task:=["hunt","bell",2,"旧图"]
	var ports:=[1,2,3]
	check(not Stories._satisfied(s,ports,task,false),"Uncharted districts do not qualify for substitution")
	s.world.sites={"layout":[[1,-23,93,-1,0],[2,23,90,1,0],[3,-23,79,-1,1]]}
	check(Dens.routes(s).is_empty(),"No tutorial or partly shallow room")
	s.boss_dead=false
	check(not Stories._satisfied(s,ports,task,false),"Missing chamber alone is not a win")
	var marker:={}
	Stories._describe(s,marker,ports,task)
	check(marker.y>=80 and marker.hint.contains("守卫"),"Alternative goal has an actionable deep marker")
	s.boss_dead=true
	check(Stories._satisfied(s,ports,task,false) and not s.world.has("hunt_marks"),"Accept only the gate proof")
	check(not Stories._satisfied(s,[1,2,4],task,false),"Victory in the wrong district does not count")
	s.world.sites.layout.append_array([[4,23,80,1,0],[5,-43,101,-1,2],[6,43,125,1,0]])
	s.world.sites.trail={"R006":{}}
	for seed_id in range(1,65):
		s.seed_id=seed_id
		var routes:=Dens.routes(s)
		check(routes.size()==3 and routes==Dens.routes(s),"Stable deck with deep relay as third venue")
		check(routes.all(func(row):return row.y>=86),"No shallow markers after shuffle")
		check(not Stories._satisfied(s,ports,task,false),"A valid den cannot be skipped")
	s.world.sites.layout.append([7,-63,116,-1,1])
	check(Dens.routes(s).all(func(den):return den.room!="R006"),"Keep available stations independent")
	s.world.hunt_marks={"bell":3}
	check(Stories._satisfied(s,ports,task,false),"Existing local proof is honoured")


func _ready()->void:
	Game.test_mode=true
	_old_chart()
	_sparse_charts()
	print("DEN UPGRADE · ",checks," checks | ",failures," failed")
	get_tree().quit(int(failures>0))
